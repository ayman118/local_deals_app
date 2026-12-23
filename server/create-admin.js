// Run only from a trusted local terminal. No HTTP route can grant this role.
const { MongoClient } = require("mongodb");
const { randomBytes } = require("node:crypto");
const { init, createUser } = require("./accounts");
async function run() {
  const client = new MongoClient(
    process.env.MONGODB_URI || "mongodb://127.0.0.1:27017",
    { serverSelectionTimeoutMS: 5000 },
  );
  const email = "ayman@dealdrop.local";
  try {
    await client.connect();
    const db = client.db("local_deals");
    await init(db);
    const password = randomBytes(21).toString("base64url");
    await createUser(db, email, password, "admin");
    console.log(
      "Admin created. Store this password privately. It is shown only once.",
    );
    console.log(email);
    console.log(password);
  } catch (e) {
    console.error(
      e.code === 11000
        ? "Admin email already exists. No account was changed."
        : "Admin creation failed. Check MongoDB and server/.env.",
    );
    process.exitCode = 1;
  } finally {
    await client.close();
  }
}
run();
