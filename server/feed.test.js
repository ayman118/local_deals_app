const { test } = require("node:test");
const assert = require("node:assert/strict");
const { parse } = require("./feed");
const listing = (
  value = "1,250.50",
  path = "/test.html",
) => `<article class="prd"><a class="core" href="${path}" data-gtm-id="ABC" data-gtm-category="Electronics">
<img data-src="https://ma.jumia.is/1.jpg"><span class="name">TV</span>
<div class="prc">${value} Dhs</div><div class="old">2,000.00 Dhs</div></a></article>`;
test("reads DH prices and deduplicates products", () => {
  const deals = parse(listing() + listing());
  assert.equal(deals.length, 1);
  assert.equal(deals[0].price, 1250.5);
  assert.equal(deals[0].old, 2000);
  assert.equal(deals[0].cat, "Tech");
});
test("ignores non-sales, missing prices and external links", () => {
  assert.deepEqual(
    parse(
      listing("2000") + listing("") + listing("10", "//other.host/test.html"),
    ),
    [],
  );
});
