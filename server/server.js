const express = require("express"),
  { MongoClient } = require("mongodb"),
  { refresh } = require("./feed");
const app = express();
const mongoUri = process.env.MONGODB_URI || "mongodb://127.0.0.1:27017";
const port = Number(process.env.PORT || 3000);
let db,
  cache = { items: [], updated: 0 },
  failed = false;
// The VS Code Flutter launch uses a fixed development origin.
app.use((req, res, next) => {
  const origin = req.headers.origin;
  if (
    origin &&
    !["http://127.0.0.1:8080", "http://localhost:8080"].includes(origin)
  )
    return res.sendStatus(403);
  if (origin) res.set("Access-Control-Allow-Origin", origin);
  res.set("Access-Control-Allow-Headers", "Content-Type, Authorization");
  res.set("Access-Control-Allow-Methods", "GET, POST, PUT, OPTIONS");
  if (req.method === "OPTIONS") return res.sendStatus(204);
  next();
});
app.use(express.json({ limit: "250kb" }));
app.use("/api", (req, res, next) => {
  res.set("Cache-Control", "no-store");
  if (req.method !== "GET" && !req.is("application/json"))
    return res.sendStatus(403);
  next();
});
app.get("/api/deals", (req, res) =>
  res.json({ ...cache, failed, mongo: !!db }),
);
const accounts = require("./accounts");
accounts.registerRoutes(
  app,
  () => db,
  () => ({ ...cache, failed }),
);
app.use((err, req, res, next) => {
  res
    .status(err.status === 400 ? 400 : 500)
    .json({ error: "Request failed. Check the server and database." });
});
async function poll() {
  try {
    const feed = await refresh();
    cache = feed;
    failed = false;
    console.log(feed.items.length, "Jumia offers");
    if (db)
      await db
        .collection("feeds")
        .replaceOne({ _id: "jumia" }, feed, { upsert: true });
  } catch (e) {
    failed = true;
    console.warn("Refresh failed. Keeping previous offers.", e.message);
  }
}
async function start() {
  if (mongoUri) {
    const client = new MongoClient(mongoUri, {
      serverSelectionTimeoutMS: 5000,
    });
    try {
      await client.connect();
      const database = client.db("local_deals");
      const last = await database.collection("feeds").findOne({ _id: "jumia" });
      if (last)
        cache = {
          items: last.items.filter(
            (d) =>
              d.store === "Jumia" && /^https:\/\/www\.jumia\.ma\//.test(d.url),
          ),
          updated: last.updated,
        };
      await accounts.init(database);
      db = database;
      console.log("MongoDB connected");
    } catch (e) {
      await client.close();
      console.warn(
        "MongoDB unavailable. Accounts disabled, Jumia browsing only.",
      );
    }
  }
  app.listen(port, "127.0.0.1", () =>
    console.log("Backend ready at http://127.0.0.1:" + port),
  );
  poll();
  setInterval(poll, 15 * 60 * 1000);
}
start();
