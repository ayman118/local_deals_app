const byCity = require("./retailers.json");

const additional = [
  ["Steam","https://store.steampowered.com/specials/?l=french","Tech"],
  ["Alibaba","https://french.alibaba.com/","Tout"],
  ["AliExpress","https://fr.aliexpress.com/","Tout"],
  ["Temu","https://www.temu.com/ma","Tout"],
  ["Amazon","https://www.amazon.com/","Tout"],
  ["Etsy","https://www.etsy.com/fr/","Maison","Mode"],
  ["Epic Games Store","https://store.epicgames.com/fr/","Tech"],
  ["iHerb","https://ma.iherb.com/","Beauté","Épicerie","Sports"],
  ["Iris.ma","https://www.iris.ma/","Tech"],
  ["Gaming Codes","https://www.gamingcodes.ma/","Tech"],
];
const national = [
  ["Jumia Maroc","https://www.jumia.ma/","Tout"],
  ["Marjane Mall","https://www.marjanemall.ma/","Tout"],
  ["Decathlon","https://www.decathlon.ma/","Sports"],
  ["Kiabi","https://kiabi.ma/","Mode"],
  ["Mapara","https://mapara.ma/","Beauté"],
  ["IKEA","https://www.ikea.com/ma/fr/","Maison"],
  ["Electroplanet","https://www.electroplanet.ma/","Tech","Maison"],
  ["UltraPC","https://www.ultrapc.ma/","Tech"],
  ["Setup Game","https://setupgame.ma/","Tech"],
  ["Biougnach","https://www.biougnach.ma/","Tech","Maison"],
  ["Bringo by Carrefour","https://www.bringo.ma/fr_MA/","Épicerie"],
];
function directory(city) {
  if(typeof city!=="string" || !Object.hasOwn(byCity,city)) return null;
  const {url,shops}=byCity[city];
  const local=Object.entries(shops).map(([id,name])=>({
    id,name,url:url.split("/categories/")[0]+"/stores/"+id,cats:["Épicerie"]
  }));
  const priority=name=>name==="Marjane Market"?0:name==="Carrefour Market"?1:/Marjane|Carrefour/.test(name)?2:3;
  local.sort((a,b)=>priority(a.name)-priority(b.name)||a.name.localeCompare(b.name,"fr"));
  const sites=national.map(([name,url,...cats])=>({name,url,cats}));
  if(!["Fès","Meknès"].includes(city)){
    sites.push({name:"Aswak Assalam",url:"https://aswakassalam.com/Shop/",cats:["Épicerie","Maison"]});
  }
  return {url,local,sites,additional:additional.map(([name,url,...cats])=>({name,url,cats}))};
}

function register(app){
  app.get("/api/catalogues",(req,res)=>{
    const result=directory(req.query.city);
    if(!result)return res.sendStatus(400);
    res.json(result);
  });
}
module.exports={register,directory};
