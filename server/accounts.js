const crypto = require("node:crypto");
const derive = require("node:util").promisify(crypto.scrypt);
const jwt = require("jsonwebtoken");
const { rateLimit } = require("express-rate-limit");
const { cities, categories } = require("./fixtures");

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
  const user = { _id: crypto.randomUUID(), email, role };
  db.prepare("INSERT INTO users (_id,email,salt,digest,role) VALUES (?,?,?,?,?)")
    .run(user._id,email,salt,digest,role);
  return user;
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
    message: { error: "Réessayez dans une minute." },
  });
  app.use(["/api/auth", "/api/profile", "/api/admin"], (req, res, next) => {
    req.db = getDb();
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
            error: "Adresse e-mail valide et mot de passe de 12 à 128 caractères requis.",
          });
      const db = req.db;
      let u;
      if (action === "register") {
        if (
          Object.hasOwn(req.body, "role") ||
          email.endsWith("@dealdrop.local")
        )
          return res
            .status(400)
            .json({ error: "Utilisez une adresse personnelle sans préciser de rôle." });
        try {
          u = await createUser(req.db, email, password);
        } catch (e) {
          if (e.errcode === 2067)
            return res
              .status(409)
              .json({ error: "Adresse déjà utilisée. Essayez de vous connecter." });
          throw e;
        }
      } else {
        u = db.prepare("SELECT * FROM users WHERE email=?").get(email);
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
            .json({ error: "Adresse ou mot de passe incorrect." });
      }
      const jti = crypto.randomUUID();
      db.prepare("UPDATE users SET jti=? WHERE _id=?").run(jti,u._id);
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

        typeof claims.jti !== "string" ||
        !Number.isInteger(claims.exp)
      )
        throw Error();
    } catch {
      return res.sendStatus(401);
    }
    req.user = req.db.prepare("SELECT _id,email,role,jti FROM users WHERE _id=? AND jti=?").get(claims.sub,claims.jti);
    if (!req.user) return res.sendStatus(401);
    next();
  }
  app.get("/api/auth/me", requireUser, (req, res) => res.json(info(req.user)));
  app.post("/api/auth/logout", requireUser, async (req, res) => {
    req.db.prepare("UPDATE users SET jti=NULL WHERE _id=? AND jti=?").run(req.user._id,req.user.jti);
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
        (s) => typeof s === "string" && /^[jsp][\w-]{1,120}@[0-9.]{1,24}$/.test(s),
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
    req.db.prepare("UPDATE users SET state=? WHERE _id=?").run(JSON.stringify(state),req.user._id);
    res.sendStatus(204);
  });
  app.use("/api/admin", requireUser, (req, res, next) =>
    req.user.role === "admin" ? next() : res.sendStatus(403),
  );
  app.post("/api/admin/visibility", (req,res) => {
    const {city,id,visible} = req.body || {};
    if (!cities.includes(city) || typeof visible !== "boolean" ||
        !getFeed().items.some(d => d.id === id && (!d.city||d.city===city))) return res.sendStatus(400);
    req.db.prepare(visible ? "DELETE FROM hidden WHERE id=?" :
      "INSERT OR IGNORE INTO hidden VALUES (?)").run(id);
    res.sendStatus(204);
  });
  app.get("/api/admin/debug", async (req, res) => {
    const feed = getFeed();
    if (!cities.includes(req.query.city)) return res.sendStatus(400);
    res.json({
      count: feed.items.length,
      updated: feed.updated,
      failed: feed.failed,
      users: req.db.prepare("SELECT count(*) AS n FROM users").get().n,
      hidden: req.db.prepare("SELECT id FROM hidden").all().map(row=>row.id),
      items: feed.items.filter(d=>!d.city||d.city===req.query.city),
    });
  });
}
async function readState(db, id) {
  return JSON.parse(db.prepare("SELECT state FROM users WHERE _id=?").get(id).state);
}
module.exports = { registerRoutes, createUser };
