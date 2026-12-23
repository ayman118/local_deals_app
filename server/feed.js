const cheerio = require("cheerio");
const pages = [
  "electronique",
  "fashion-mode",
  "mlp-promotions",
  "sports-loisirs",
  "maison-cuisine-jardin",
  "epicerie",
];
function category(s) {
  if (/beauty|fragrance/i.test(s)) return "Beauty";
  if (/fashion|clothing|shoe/i.test(s)) return "Fashion";
  if (/sport/i.test(s)) return "Sports";
  if (/grocery|supermarket|food/i.test(s)) return "Groceries";
  if (/phone|comput|electronic|gaming|tablet/i.test(s)) return "Tech";
  return "Home";
}
function parse(html) {
  const $ = cheerio.load(html),
    result = new Map();
  $("article.prd").each((i, node) => {
    const a = $(node).find("a.core").first();
    const priceOf = (selector) =>
      Number(
        a
          .find(selector)
          .first()
          .text()
          .split(" D")[0]
          .replace(/[^0-9.]/g, ""),
      );
    const price = priceOf(".prc"),
      old = priceOf(".old"),
      sku = a.attr("data-gtm-id"),
      name = a.find(".name").text().trim();
    const img = a.find("img").attr("data-src") || a.find("img").attr("src"),
      path = a.attr("href");
    if (
      !/^[A-Za-z0-9_-]+$/.test(sku || "") ||
      !name ||
      !/^\/[-\w.]+\.html$/.test(path) ||
      !/^https:\/\/ma\.jumia\.is\//.test(img) ||
      !(old > price && price > 0)
    )
      return;
    result.set(sku, {
      id: "j" + sku,
      name,
      store: "Jumia",
      cat: category(a.attr("data-gtm-category")),
      price,
      old,
      img,
      url: "https://www.jumia.ma" + path,
    });
  });
  return [...result.values()];
}
async function loadPage(page) {
  const source = "https://www.jumia.ma/" + page + "/";
  const res = await fetch(source, { signal: AbortSignal.timeout(12000) });
  if (!res.ok) throw Error("Retailer returned " + res.status);
  const items = parse(await res.text());
  if (!items.length) throw Error("No discounted products found");
  return items.slice(0, 12);
}
async function refresh() {
  const results = await Promise.allSettled(pages.map(loadPage));
  const unique = new Map();
  for (const result of results) {
    if (result.status === "fulfilled")
      for (const deal of result.value) unique.set(deal.id, deal);
  }
  if (!unique.size) throw Error("No Jumia pages available");
  return { items: [...unique.values()], updated: Date.now() };
}
module.exports = { parse, refresh };
