const { DatabaseSync } = require("node:sqlite");
const path = require("node:path");
module.exports = function open(file = path.join(__dirname,"dealdrop.sqlite")) {
  const db = new DatabaseSync(file);
  db.exec(`
    PRAGMA busy_timeout=5000;
    CREATE TABLE IF NOT EXISTS users (
      _id TEXT PRIMARY KEY, email TEXT UNIQUE NOT NULL, salt TEXT, digest TEXT,
      role TEXT CHECK(role IN ('admin','user')), jti TEXT, state TEXT
    );
    CREATE TABLE IF NOT EXISTS feeds (source TEXT PRIMARY KEY, data TEXT NOT NULL);
    CREATE TABLE IF NOT EXISTS hidden (id TEXT PRIMARY KEY);
  `);
  return db;
};
