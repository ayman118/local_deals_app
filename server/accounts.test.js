const test = require("node:test");
const assert = require("node:assert/strict");
const express = require("express");
const { MongoClient } = require("mongodb");
const { randomUUID } = require("node:crypto");
const { init, registerRoutes, createUser } = require("./accounts");
const { testFeed, cities } = require("./fixtures");
test("fixtures stay separate from Jumia", () => {
  const fixtures = cities.flatMap(testFeed);
  assert.equal(fixtures.length, 158);
  assert.ok(
    fixtures.every((d) => d.img && d.price < d.old && d.store !== "Jumia"),
  );
});
test(
  "account isolation, session checks and admin permissions",
  { skip: !process.env.TEST_MONGO_URI },
  async (t) => {
    const client = new MongoClient(process.env.TEST_MONGO_URI);
    await client.connect();
    const db = client.db("dealdrop_test_" + randomUUID().replaceAll("-", ""));
    t.after(async () => {
      await db.dropDatabase();
      await client.close();
    });
    await init(db);
    const app = express();
    app.use(express.json());
    registerRoutes(
      app,
      () => db,
      () => ({
        items: [{ id: "j1", name: "From feed", store: "Jumia" }],
        updated: 0,
        failed: false,
      }),
    );
    const server = app.listen(0, "127.0.0.1");
    await new Promise((r) => server.once("listening", r));
    t.after(() => server.close());
    const request = (path, token, body, method = body ? "POST" : "GET") =>
      fetch("http://127.0.0.1:" + server.address().port + "/api/" + path, {
        method,
        body: body ? JSON.stringify(body) : undefined,
        headers: {
          "Content-Type": "application/json",
          Authorization: "Bearer " + (token || ""),
        },
      });
    const debug = "admin/debug?city=Rabat",
      password = randomUUID();
    const user = { email: "person@example.test", password };
    assert.equal((await request(debug)).status, 401);
    assert.equal((await request("profile")).status, 401);
    assert.equal(
      (await request("auth/register", null, { ...user, role: "admin" })).status,
      400,
    );
    assert.equal(
      (
        await request("auth/register", null, {
          ...user,
          email: "ayman@dealdrop.local",
        })
      ).status,
      400,
    );
    const a = await (await request("auth/register", null, user)).json();
    assert.equal(a.user.role, "user");
    assert.equal((await request(debug, a.token)).status, 403);
    assert.equal((await request("auth/me", a.token + "x")).status, 401);
    assert.equal(
      (await request("auth/login", null, { ...user, password: randomUUID() }))
        .status,
      401,
    );
    const profile = {
      city: "Rabat",
      min: 25,
      cats: ["Tech"],
      saved: ["s1-0"],
      seen: [],
      inbox: [],
    };
    assert.equal(
      (await request("profile", a.token, profile, "PUT")).status,
      400,
    );
    profile.saved = ["j1"];
    assert.equal(
      (await request("profile", a.token, profile, "PUT")).status,
      204,
    );
    const b = await (
      await request("auth/register", null, {
        ...user,
        email: "other@example.test",
      })
    ).json();
    assert.equal(await (await request("profile", b.token)).json(), null);
    const again = await (await request("auth/login", null, user)).json();
    assert.equal(again.state.saved[0].name, "From feed");
    assert.equal((await request("auth/me", a.token)).status, 401);
    await createUser(db, "ayman@dealdrop.local", password, "admin");
    const admin = await (
      await request("auth/login", null, {
        email: "ayman@dealdrop.local",
        password,
      })
    ).json();
    const sandbox = await (await request(debug, admin.token)).json();
    assert.ok(sandbox.items.length > 0);
    assert.equal(sandbox.users, 3);
    await db
      .collection("users")
      .updateOne({ email: admin.user.email }, { $set: { role: "user" } });
    assert.equal((await request(debug, admin.token)).status, 403);
    assert.equal((await request("auth/logout", again.token, {})).status, 204);
    assert.equal((await request("profile", again.token)).status, 401);
  },
);
