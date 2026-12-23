const crypto = require("node:crypto");
const derive = require("node:util").promisify(crypto.scrypt);
const jwt = require("jsonwebtoken");
const { rateLimit } = require("express-rate-limit");
const { ObjectId } = require("mongodb");
const { testFeed, cities, categories } = require("./fixtures");

// A fresh server key deliberately ends all sessions on server restart.
const key = crypto.randomBytes(32);
const issuer = "dealdrop-api",
  audience = "dealdrop-app";
function normalize(email) {
  if (typeof email !== "string") return "";
  email = email.trim().toLowerCase();
  return email.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
    ? email
    : "";
}
function hash(password, salt) {
  return derive(password, salt, 64, {
    N: 131072,
    r: 8,
    p: 1,
    maxmem: 192 * 1024 * 1024,
  });
}
async function createUser(db, email, password, role = "user") {
  const salt = crypto.randomBytes(16).toString("hex");
  const digest = (await hash(password, salt)).toString("hex");
  const user = { email, salt, digest, role, createdAt: new Date() };
  await db.collection("users").insertOne(user);
  return user;
}
async function init(db) {
  await db.collection("users").createIndex({ email: 1 }, { unique: true });
}
function info(u) {
  return { email: u.email, role: u.role };
}
function registerRoutes(app, getDb, getFeed) {
  const limiter = rateLimit({
    windowMs: 60000,
    limit: 15,
    standardHeaders: true,
    legacyHeaders: false,
    message: { error: "Please wait one minute before trying again." },
  });
  app.use(["/api/auth", "/api/profile", "/api/admin"], (req, res, next) => {
    req.db = getDb();
    if (!req.db)
      return res
        .status(503)
        .json({
          error: "MongoDB is unavailable. Start MongoDB and restart the API.",
        });
    next();
  });
  for (const action of ["register", "login"]) {
    app.post("/api/auth/" + action, limiter, async (req, res) => {
      const email = normalize(req.body?.email),
        password = req.body?.password;
      if (
        !email ||
        typeof password !== "string" ||
        password.length < 12 ||
        password.length > 128
      )
        return res
          .status(400)
          .json({
            error: "Use a valid email and a password of 12–128 characters.",
          });
      const users = req.db.collection("users");
      let u;
      if (action === "register") {
        if (
          Object.hasOwn(req.body, "role") ||
          email.endsWith("@dealdrop.local")
        )
          return res
            .status(400)
            .json({ error: "Use a personal email. Roles cannot be selected." });
        try {
          u = await createUser(req.db, email, password);
        } catch (e) {
          if (e.code === 11000)
            return res
              .status(409)
              .json({ error: "Email unavailable. Try signing in." });
          throw e;
        }
      } else {
        u = await users.findOne({ email });
        const candidate = await hash(
          password,
          u?.salt || "00000000000000000000000000000000",
        );
        if (
          !u ||
          !crypto.timingSafeEqual(candidate, Buffer.from(u.digest, "hex"))
        )
          return res
            .status(401)
            .json({ error: "Incorrect email or password." });
      }
      const jti = crypto.randomUUID();
      await users.updateOne({ _id: u._id }, { $set: { jti } });
      const token = jwt.sign({}, key, {
        subject: u._id.toString(),
        jwtid: jti,
        issuer,
        audience,
        algorithm: "HS256",
        expiresIn: "1h",
      });
      const state = await readState(req.db, u._id);
      res.json({ token, user: info(u), state });
    });
  }
  async function requireUser(req, res, next) {
    const raw = /^Bearer (\S+)$/.exec(req.get("Authorization") || "")?.[1];
    let claims;
    try {
      claims = jwt.verify(raw, key, {
        algorithms: ["HS256"],
        issuer,
        audience,
        maxAge: "1h",
      });
      if (
        typeof claims.sub !== "string" ||
        !ObjectId.isValid(claims.sub) ||
        typeof claims.jti !== "string" ||
        !Number.isInteger(claims.exp)
      )
        throw Error();
    } catch {
      return res.sendStatus(401);
    }
    req.user = await req.db
      .collection("users")
      .findOne(
        { _id: new ObjectId(claims.sub), jti: claims.jti },
        { projection: { email: 1, role: 1, jti: 1 } },
      );
    if (!req.user) return res.sendStatus(401);
    next();
  }
  app.get("/api/auth/me", requireUser, (req, res) => res.json(info(req.user)));
  app.post("/api/auth/logout", requireUser, async (req, res) => {
    await req.db
      .collection("users")
      .updateOne(
        { _id: req.user._id, jti: req.user.jti },
        { $unset: { jti: "" } },
      );
    res.sendStatus(204);
  });
  app.get("/api/profile", requireUser, async (req, res) =>
    res.json(await readState(req.db, req.user._id)),
  );
  app.put("/api/profile", requireUser, async (req, res) => {
    const b = req.body;
    if (
      !cities.includes(b?.city) ||
      !Number.isInteger(b.min) ||
      b.min < 0 ||
      b.min > 90 ||
      !Array.isArray(b.cats) ||
      !b.cats.length ||
      b.cats.length > categories.length ||
      !b.cats.every((c) => categories.includes(c)) ||
      !["saved", "inbox", "seen"].every(
        (k) =>
          Array.isArray(b[k]) && b[k].length <= (k === "seen" ? 1000 : 150),
      ) ||
      !b.seen.every(
        (s) => typeof s === "string" && /^j[\w-]{1,120}@[0-9.]{1,24}$/.test(s),
      )
    )
      return res.sendStatus(400);
    const old = await readState(req.db, req.user._id);
    const map = new Map(
      [...(old?.saved || []), ...(old?.inbox || []), ...getFeed().items].map(
        (d) => [d.id, d],
      ),
    );
    // Only accept identifiers. All product data comes from the retailer feed.
    const pick = (ids) => [...new Set(ids)].map((id) => map.get(id));
    const saved = pick(b.saved),
      inbox = pick(b.inbox);
    if ([...saved, ...inbox].some((d) => !d)) return res.sendStatus(400);
    const state = {
      city: b.city,
      min: b.min,
      cats: b.cats,
      saved,
      inbox,
      seen: b.seen,
      unread: b.unread === true,
    };
    await req.db
      .collection("profiles")
      .updateOne({ _id: req.user._id }, { $set: { state } }, { upsert: true });
    res.sendStatus(204);
  });
  app.use("/api/admin", requireUser, (req, res, next) =>
    req.user.role === "admin" ? next() : res.sendStatus(403),
  );
  app.get("/api/admin/debug", async (req, res) => {
    const feed = getFeed();
    if (!cities.includes(req.query.city)) return res.sendStatus(400);
    res.json({
      count: feed.items.length,
      updated: feed.updated,
      failed: feed.failed,
      users: await req.db.collection("users").countDocuments(),
      items: testFeed(req.query.city),
    });
  });
}
async function readState(db, id) {
  return (await db.collection("profiles").findOne({ _id: id }))?.state || null;
}
module.exports = { registerRoutes, init, createUser };
