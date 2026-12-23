const test = require("node:test");
const assert = require("node:assert/strict");
const stores = require("./stores");
test("city lookup, Marjane ranking, cache and upstream failure",async t=>{
  let calls=0;
  t.mock.method(global,"fetch",async (url,{body})=>{
    calls++;
    if(calls>1)throw Error();
    assert.match(body.get("data"),/34.02,-6.84/);
    return {ok:true,json:async()=>({elements:[
      {type:"node",id:1,tags:{name:"Autre"}},
      {type:"way",id:2,tags:{name:"Marjane"}}
    ]})};
  });
  const get=city=>stores({query:{city}},{json:v=>v,sendStatus:n=>n});
  assert.equal(await get("unknown"),400);
  assert.equal((await get("Rabat")).items[0].name,"Marjane");
  assert.equal((await get("Rabat")).items[0].url,"https://www.openstreetmap.org/way/2");
  assert.equal(calls,1);
  assert.equal(await get("Tanger"),503);
});
