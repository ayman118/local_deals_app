const {test}=require("node:test");
const assert=require("node:assert/strict");
const {shop,steam,local,citySources,web,createCatalog,amount}=require("./products");
const open=require("./database");

const html='<main><h3>Promotions</h3><div><img src="https://cdn.example/product.jpg"><section><i>-2,00 MAD</i><h3>Lait 1 L</h3><span>10,00\u00a0MAD</span><span>12,00 MAD</span></section></div><div><h3>Riz</h3>22,00 MAD</div><aside>7,00 MAD</aside></main>';
test("local offers exclude full price products and delivery fees, with stable city-specific IDs",()=>{
 const a=local(html,citySources("Fès")[0]),b=local(html,citySources("Rabat")[0]);
 assert.equal(a.length,1);
 assert.equal(a[0].price,10);
 assert.equal(a[0].old,12);
 assert.equal(a[0].store,"Marjane Market");
 assert.equal(a[0].city,"Fès");
 assert.equal(a[0].img,"https://cdn.example/product.jpg");
 assert.notEqual(a[0].id,b[0].id);
 assert.equal(a[0].id,local(html.replace("10,00","9,00"),citySources("Fès")[0])[0].id);
});
test("retailer layouts and currencies",()=>{
 const target=k=>web.find(x=>x.key===k);
 const a=shop('<article class="product-miniature"><h3><a href="/sku">Chaussures</a></h3><span class="price">200,00 MAD</span><span class="regular-price">399,00 MAD</span></article>',target("decathlon"));
 assert.equal(a[0].price,200);
 assert.equal(a[0].url,"https://www.decathlon.ma/sku");
 const b=shop('<div><h3><a href="/gpu">GPU</a></h3>10,149.00 MAD 9,399.00 MAD</div>',target("setupgame"));
 assert.equal(b[0].price,9399);
 assert.equal(amount("1 234,99 MAD"),1234.99);
 const [game]=steam('<a class="search_result_row" href="/app/45/"><span class="title">Game</span><div class="discount_original_price">$20.00</div><div class="discount_final_price">$8.00</div></a>',target("steam"));
 assert.equal(game.currency,"USD");
 assert.equal(game.price,8);
});
test("mixed feed handles a failed source, branch selection, offline restart and moderation",async t=>{
 const db=open(":memory:");
 t.after(()=>db.close());
 const loader=async s=>{
   if(s.city)return local(html,s);
   if(s.key==="jumia")throw Error("offline");
   return [{id:s.key,name:"Offer",store:s.name,price:10,old:15}];
 };
 const catalog=createCatalog(db,loader);
 const feed=await catalog.page("Rabat");
 assert.equal(feed.failed,true);
 assert.equal(feed.items.filter(d=>d.city).length,3);
 assert.equal(new Set(feed.items.filter(d=>!d.city).map(d=>d.store)).size,6);
 assert.equal(await catalog.page("Rabat","missing"),null);
 const only=await catalog.page("Fès",citySources("Fès")[1].id);
 assert.deepEqual(only.items.filter(d=>d.city).map(d=>d.store),["Carrefour Market"]);
 db.prepare("INSERT INTO hidden VALUES (?)").run(only.items.find(d=>d.city).id);
 const cached=createCatalog(db,async()=>[]);
 assert.equal((await cached.page("Fès",citySources("Fès")[1].id)).items.some(d=>d.city),false);
 assert.equal((await cached.page("Rabat")).items.filter(d=>d.city).length,3);
});
