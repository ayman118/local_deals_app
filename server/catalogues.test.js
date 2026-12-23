const {test}=require("node:test");
const assert=require("node:assert/strict");
const {cities}=require("./fixtures");
const {directory}=require("./catalogues");
test("every city resolves its own Glovo stores and national catalogues",()=>{
  assert.equal(directory("__proto__"),null);
  for(const city of cities){
    const {local,sites,url}=directory(city);
    assert.ok(sites.some(x=>x.name==="Jumia Maroc"));
    assert.equal(local[0].name,"Marjane Market");
    assert.equal(local[1].name,"Carrefour Market");
    for(const item of local){
      assert.match(item.id,/^[a-zA-Z0-9_-]+$/);
      assert.equal(new URL(item.url).origin,"https://glovoapp.com");
      assert.equal(item.url.split("/stores/")[0],url.split("/categories/")[0]);
    }
  }
});
test("ten additional shops in all cities",()=>{

  for(const city of cities){
    const {additional,sites}=directory(city);
    assert.equal(new Set(additional.map(s=>s.name)).size,10);
    assert.ok(additional.every(s=>s.url.startsWith("https://")&&!sites.some(t=>t.name===s.name)));
  }
});
