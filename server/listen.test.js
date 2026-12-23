const test = require("node:test");
const assert = require("node:assert/strict");
const listen = require("./listen");

test("Firefox opens once on a free port when the requested port is busy", { timeout: 5000 }, async t => {
  const start = port => new Promise(resolve => {
    const server = listen((req,res) => res.end(), port, true, resolve);
    t.after(() => server.close());
  });
  const busy = await start(0);
  const actual = await start(busy);
  assert.ok(actual > 0);
  assert.notEqual(actual, busy);
});
