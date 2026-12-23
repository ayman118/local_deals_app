// Run only from a trusted local terminal. No HTTP route can grant this role.
const { randomBytes } = require("node:crypto");
const { createUser } = require("./accounts");
async function run() {
  const db = require("./database")();
  const email = "ayman@dealdrop.local";
  try {
    const password = randomBytes(21).toString("base64url");
    await createUser(db, email, password, "admin");
    console.log(
      "Admin created. Store this password privately. It is shown only once.",
    );
    console.log(email);
    console.log(password);
  } catch (e) {
    console.error(
      e.errcode === 2067
        ? "Admin email already exists. No account was changed."
        : "Admin creation failed. Check SQLite.",
    );
    process.exitCode = 1;
  } finally {
    db.close();
  }
}
run();
