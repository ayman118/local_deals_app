const {cities}=require("./fixtures");
const centers=[[33.573,-7.59],[34.02,-6.84],[31.63,-8.01],[35.76,-5.81],[30.42,-9.59],[34.03,-5],[33.89,-5.55],[34.68,-1.91]];
const cache=new Map();
const pending=new Map();
async function lookup(city,center){
  const query='[out:json][timeout:10];nwr(around:12000,'+center.join(",")+')["shop"~"^(supermarket|mall|convenience|department_store)$"]["name"];out center 250;';
  const response=await fetch("https://overpass-api.de/api/interpreter",{
    method:"POST",body:new URLSearchParams({data:query}),signal:AbortSignal.timeout(12000),
    headers:{"User-Agent":"DealDrop/1.0 (university project)"}
  });
  if(!response.ok) throw Error();
  const data=await response.json();
  if(data.remark) throw Error();
  const items=data.elements.map(e=>({
    name:e.tags["name:fr"]||e.tags.name,
    address:e.tags["addr:street"]||e.tags["addr:suburb"]||"",
    url:"https://www.openstreetmap.org/"+e.type+"/"+e.id
  })).sort((a,b)=>Number(/marjane/i.test(b.name))-Number(/marjane/i.test(a.name))||a.name.localeCompare(b.name,"fr"));
  cache.set(city,{items,at:Date.now()});
  return items;
}
module.exports=async (req,res)=>{
  const city=req.query.city,center=centers[cities.indexOf(city)];
  if(!center)return res.sendStatus(400);
  const last=cache.get(city);
  if(last && Date.now()-last.at<86400000)return res.json({items:last.items});
  try{
    if(!pending.has(city))pending.set(city,lookup(city,center).finally(()=>pending.delete(city)));
    return res.json({items:await pending.get(city)});
  }catch{
    if(last)return res.json({items:last.items,stale:true});
    return res.sendStatus(503);
  }
};
