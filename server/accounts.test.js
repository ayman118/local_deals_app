const test = require("node:test");
const assert = require("node:assert/strict");
const express = require("express");
const { randomUUID } = require("node:crypto");
const { registerRoutes, createUser } = require("./accounts");

test(
  "account isolation, session checks and admin permissions",
  async (t) => {
    const db = require("./database")(":memory:");
    t.after(()=>db.close());
    const app = express();
    app.use(express.json());
    registerRoutes(
      app,
      () => db,
      () => ({
        items: [{ id: "j1", name: "From feed", store: "Jumia" },{id:"p42",city:"Rabat",name:"Promotion locale",store:"Carrefour Market"}],
        updated: 0,
        failed: false,
      }),
    );
    const server = app.listen(0, "127.0.0.1");
    await new Promise((r) => server.once("listening", r));
    t.after(() => server.close());
    const request = process.env.IN_PROCESS ? require("./inject")(app) : (path, token, body, method = body ? "POST" : "GET") =>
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
    profile.saved = ["j1","p42"];
    profile.inbox=["p42"];
    profile.seen=["p42@10.00"];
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
    assert.equal(again.state.saved[1].city,"Rabat");
    assert.equal(again.state.inbox[0].id,"p42");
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
    assert.equal((await request("admin/visibility",again.token,{})).status,403);
    assert.equal((await request("admin/visibility",admin.token,{city:"Rabat",id:"j1",visible:false})).status,204);
    db.prepare("UPDATE users SET role='user' WHERE email=?").run(admin.user.email);
    assert.equal((await request(debug, admin.token)).status, 403);
    assert.equal((await request("auth/logout", again.token, {})).status, 204);
    assert.equal((await request("profile", again.token)).status, 401);
  },
);
