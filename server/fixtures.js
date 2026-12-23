const fs = require("node:fs"),
  path = require("node:path");
const cities = [
    "Casablanca",
    "Rabat",
    "Marrakech",
    "Tangier",
    "Agadir",
    "Fez",
    "Meknes",
    "Oujda",
  ],
  categories = ["Tech", "Fashion", "Beauty", "Sports", "Home", "Groceries"];
const rows = [
  [101, "AirPods Max", "TechHub", "Tech", 4900, 35],
  ["90x0", "Puma Future Rider", "SportZone", "Fashion", 900, 40],
  [10, "Gucci Bloom", "Beauty Club", "Beauty", 1200, 25],
  [106, "Apple Watch Series 4", "GadgetWorld", "Tech", 2400, 45],
  [172, "Cobalt Tote Bag", "StyleStation", "Fashion", 480, 30],
  [140, "Basketball Pro", "SportZone", "Sports", 250, 50],
  [43, "Hanging Egg Chair", "Casa Home", "Home", 2200, 30],
  [34, "Nescafé Gold", "FreshMart", "Groceries", 90, 20],
  ["88x0", "Air Jordan 1", "Sneaker Lab", "Fashion", 1600, 25],
  [100, "Apple AirPods", "TechHub", "Tech", 1300, 30],
  [7, "Chanel Coco Noir", "Beauty Club", "Beauty", 1500, 20],
  [175, "Ivory Backpack", "StyleStation", "Fashion", 400, 45],
  [52, "Nonstick Wok", "Casa Home", "Home", 380, 35],
  [147, "Classic Football", "SportZone", "Sports", 200, 25],
  [16, "Red Apples · 1 kg", "FreshMart", "Groceries", 24, 25],
  [103, "HomePod mini", "TechHub", "Tech", 1200, 40],
  [85, "Flannel Shirt", "StyleStation", "Fashion", 350, 30],
  [152, "Tennis Racket", "SportZone", "Sports", 800, 40],
  [78, "MacBook Pro 14″", "TechHub", "Tech", 18000, 20],
  [91, "Off-White Sneakers", "Sneaker Lab", "Fashion", 1500, 50],
  [93, "Leather Strap Watch", "StyleStation", "Fashion", 600, 25],
  [33, "Mulberries · 250 g", "FreshMart", "Groceries", 40, 30],
];
function testFeed(city) {
  const n = cities.indexOf(city);
  return rows.flatMap(([photo, name, store, cat, old, off], i) => {
    if (n && i > 0 && (i + n) % 4 === 0 && ["Fashion", "Tech"].includes(cat))
      return [];
    const discount = off + (n ? ((n + i * 2) % 5) * 5 : 0);
    const img = fs.readFileSync(
      path.join(__dirname, "test-images", photo + ".webp"),
      "base64",
    );
    return [
      {
        id: "s" + n + "-" + i,
        name,
        store,
        cat,
        old,
        city,
        price: (old * (100 - discount)) / 100,
        img,
      },
    ];
  });
}
module.exports = { cities, categories, testFeed };
