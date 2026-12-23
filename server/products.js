const cheerio = require("cheerio");
const {createHash}=require("node:crypto");
const {directory}=require("./catalogues");
const jumia=require("./feed");

function https(value,base){
  try{
    if(!value)return "";
    const u=new URL(value,base);
    if(u.protocol!=="https:" || u.username || u.password)return "";
    return u.href;
  }catch{return "";}
}
function amount(value){
  const part=value?.match(/\d[\d\s.,]*/)?.[0].replace(/\s/g,"");
  if(!part)return NaN;
  const m=part.match(/[.,](\d{2})$/);
  return m ? Number(part.slice(0,-3).replace(/[.,]/g,"")+"."+m[1]) : Number(part.replace(/[.,]/g,""));
}
function image(card,url){
  const img=card.find("img").first();
  for(const attr of ["data-src","data-original","data-lazy-src","src","srcset"]){
    const src=https(img.attr(attr)?.split(/[ ,]/)[0],url);
    if(src)return src;
  }
  return "";
}
function sale(source,name,price,old,img,link,currency="MAD"){
  name=name?.replace(/\s+/g," ").trim();
  if(!name || name.length>250 || !(price>0 && old>price && old<1e8))return;
  const url=https(link,source.url);
  if(!url || new URL(url).hostname.replace(/^www\./,"")!==new URL(source.url).hostname.replace(/^www\./,""))return;
  const id="p"+createHash("sha256").update(JSON.stringify([source.key,source.city||url===source.url?name:url.split("?")[0]])).digest("hex").slice(0,24);
  return {id,name,store:source.name,cat:source.cat,city:source.city,price,old,img,url,currency};
}

function local(html,source){
  const $=cheerio.load(html);
  $("script,style,noscript").remove();
  const results=[];
  $("h3,h4,[data-test-id='product-name']").each((_,el)=>{
    const name=$(el).text().replace(/\s+/g," ").trim();
    if(!name)return;
    for(const parent of $(el).parents().slice(0,7).toArray()){
      const card=$(parent);
      if(card.find("h3,h4").length>1)break;
      const text=card.text().replace(/\s+/g," ").split(name).at(-1);
      const values=[...text.matchAll(/(?<![-\d,.])(\d+(?: \d{3})*[,.]\d{2})\s*(?:MAD|DHS?)(?![A-Za-z])/gi)].map(m=>amount(m[1]));
      if(values.length!==2)continue;
      const item=sale(source,name,values[0],values[1],image(card,source.url),source.url);
      if(item){
        if(!item.img)item.img=image(card.parent().find("h3,h4").length===1?card.parent():card,source.url);
        if(/shampoo|crème|sérum|parfum|dentifrice|savon/i.test(name))item.cat="Beauté";
        else if(/lessive|vaisselle|détergent|javel|nettoyant/i.test(name))item.cat="Maison";
        results.push(item);
      }
      break;
    }
  });
  return results;
}

function shop(html,source){
  const $=cheerio.load(html);
  const results=[];
  const cards=$("article.product-miniature,.js-product-miniature,.product-miniature,.product-container,.product-item,li.product,.wd-product,.type-product,.product-small,.product-card,.product-grid-item,[data-id-product],.product");
  cards.each((_,el)=>{
    const card=$(el);
    const title=card.find(".product-title,.product-name,.wd-entities-title,.woocommerce-loop-product__title,.product-item-link,h2,h3,h4").first();
    const anchor=title.closest("a").add(title.find("a")).first();
    const target=anchor.attr("href")||card.find("a[href]").first().attr("href")||card.attr("href");
    const name=title.text().trim()||card.find("img").first().attr("alt");
    const old=amount(card.find(".regular-price,.old-price,.price-old,del,s,.price--compare").first().text());
    const salePrice=card.find("ins,.current-price .price,.special-price,.price-new").first();
    const basic=card.find(".price:not(.old-price):not(.regular-price),[itemprop=price]").not("del *,s *").first();
    const price=amount(salePrice.text()||basic.attr("content")||basic.text());
    if(/out of stock|rupture de stock/i.test(card.text()))return;
    const product=sale(source,name,price,old,image(card,source.url),target);
    if(product)results.push(product);
  });
  // Some storefronts emit plain price spans without a product-card class.
  $("h2,h3,h4").each((_,el)=>{
    const name=$(el).text().trim();
    for(const parent of $(el).parents().slice(0,6).toArray()){
      const card=$(parent);
      if(card.find("h2,h3,h4").length>1)break;
      if(/out of stock|rupture de stock/i.test(card.text()))break;
      const raw=card.text().replace(/\s+/g," ");
      const values=[...raw.matchAll(/(?<![-\d.,])(\d[\d ,.]*)\s*(?:MAD|DHS?)(?![a-z])/gi)].map(m=>amount(m[1]));
      if(values.length!==2)continue;
      const [price,old]=source.key==="setupgame"?values.reverse():values;
      const target=card.find("a[href]").first().attr("href")||card.attr("href")||card.closest("a").attr("href");
      const product=sale(source,name,price,old,image(card,source.url),target);
      if(product)results.push(product);
      break;
    }
  });
  return results;
}
function steam(html,source){
  const $=cheerio.load(html),results=[];
  $("a.search_result_row").each((_,el)=>{
    const row=$(el);
    const current=row.find(".discount_final_price").text();
    if(!current.includes("$") || /(?:CDN|HK|A|NZ|S|R)\$/i.test(current))return;
    const item=sale(source,row.find(".title").text(),amount(current),
      amount(row.find(".discount_original_price").text()),image(row,source.url),row.attr("href"),"USD");
    if(item)results.push(item);
  });
  return results;
}
const web=[
  {key:"jumia",name:"Jumia",load:async()=> (await jumia.refresh()).items},
  {key:"decathlon",name:"Decathlon",url:"https://www.decathlon.ma/promotions",cat:"Sports"},
  {key:"mapara",name:"Mapara",url:"https://mapara.ma/promotions",cat:"Beauté"},
  {key:"ultrapc",name:"UltraPC",url:"https://www.ultrapc.ma/promotions",cat:"Tech"},
  {key:"setupgame",name:"Setup Game",url:"https://setupgame.ma/",cat:"Tech"},
  {key:"iris",name:"Iris.ma",url:"https://www.iris.ma/",cat:"Tech"},
  {key:"steam",name:"Steam",url:"https://store.steampowered.com/search/?specials=1&cc=ma&l=french",cat:"Tech",parse:steam},
];
function citySources(city){
  return directory(city)?.local.map(s=>({...s,city,key:"glovo:"+city+":"+s.id,cat:"Épicerie",parse:local}))||[];
}
async function download(source){
  if(source.load)return source.load();
  const response=await fetch(source.url,{signal:AbortSignal.timeout(8500),headers:{"Accept-Language":"fr-MA,fr;q=0.9"}});
  if(!response.ok)throw Error("HTTP "+response.status);
  const items=(source.parse||shop)(await response.text(),source);
  const distinct=new Map();
  for(const item of items)if(!distinct.has(item.id))distinct.set(item.id,item);
  return [...distinct.values()].slice(0,30);
}

// Round-robin keeps one large retailer from occupying the entire first screen.
function mix(groups){
  const out=[];
  for(let i=0;groups.some(group=>group.length>i);i++){
    for(const group of groups)if(group[i])out.push(group[i]);
  }
  return out;
}
function createCatalog(db,loader=download){
  const records=new Map(),tasks=new Map(),retry=new Map();
  for(const row of db.prepare("SELECT * FROM feeds").all()){
    records.set(row.source,JSON.parse(row.data));
  }
  const ttl=15*60*1000;
  function read(key){
    const feed=records.get(key);
    return feed && Date.now()-feed.updated<24*3600000?feed.items.map(item=>({...item,archive:!!feed.archive||Date.now()-feed.updated>=ttl,updated:feed.updated})): [];
  }
  function ensure(source){
    const {key}=source;
    if(tasks.has(key))return tasks.get(key);
    const last=records.get(key);
    if((retry.get(key)||0)>Date.now() || (last && !last.archive && Date.now()-last.updated<ttl))return;
    const task=Promise.resolve().then(()=>loader(source)).then(items=>{
      if(!items.length)throw Error("Aucune remise vérifiable");
      const feed={items,updated:Date.now()};
      db.prepare("INSERT OR REPLACE INTO feeds VALUES (?,?)").run(key,JSON.stringify(feed));
      records.set(key,feed);
      retry.delete(key);
    }).catch(e=>{
      console.warn(key,e.message);
      retry.set(key,Date.now()+60000);
    }).finally(()=>tasks.delete(key));
    tasks.set(key,task);
    return task;
  }
  function all(){
    const items=[...records.keys()].flatMap(read);
    return {items,updated:Math.max(0,...items.map(d=>d.updated)),failed:retry.size>0};
  }
  async function page(city,selected){
    const choices=citySources(city);
    const chosen=selected?choices.filter(s=>s.id===selected):choices.slice(0,3);
    if(!chosen.length)return null;
    const sources=[...chosen,...web];
    const pending=sources.map(ensure).filter(Boolean);
    // Serve cached offers immediately during revalidation.
    if(pending.length && !chosen.some(s=>read(s.key).length)){
      let timer;
      await Promise.race([Promise.all(pending),new Promise(resolve=>{timer=setTimeout(resolve,3200);})]);
      clearTimeout(timer);
    }
    const hidden=new Set(db.prepare("SELECT id FROM hidden").all().map(r=>r.id));
    const groups=sources.map(s=>read(s.key).filter(d=>!hidden.has(d.id)));
    const status=sources.map((s,i)=>({name:s.name,local:!!s.city,count:groups[i].length,
      loading:tasks.has(s.key),failed:retry.has(s.key),updated:records.get(s.key)?.updated||0}));
    return {items:mix(groups),sources:status,failed:status.some(s=>s.failed)};
  }
  return {page,all};
}
module.exports={sale,createCatalog,local,shop,steam,web,citySources,mix,amount};
