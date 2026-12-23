// Opt-in, temporary test server. Never opens the desktop accounts database.
const express=require("express");
const os=require("node:os");
const crypto=require("node:crypto");
const path=require("node:path");
const {rateLimit}=require("express-rate-limit");
const ips=Object.values(os.networkInterfaces()).flat().filter(i=>
 i.family==="IPv4"&&!i.internal&&/^(?:10\.|192\.168\.|172\.(?:1[6-9]|2\d|3[01])\.)/.test(i.address));
if(!ips.length)throw Error("Connectez le PC et le téléphone au même réseau Wi-Fi privé.");
const db=require("./database")(":memory:");
const catalog=require("./products").createCatalog(db);
const app=express();
const code=String(crypto.randomInt(10000000,100000000));
const token=crypto.randomBytes(24).toString("hex");
app.get("/pair",rateLimit({windowMs:60000,limit:10}), (req,res)=>{
 res.set("Cache-Control","no-store");
 if(req.query.code!==code)return res.status(403).send("Code incorrect. Revenez en arrière.");
 res.cookie("ddphone",token,{httpOnly:true,sameSite:"lax",maxAge:3600000});
 res.redirect(303,"/");
});
app.use((req,res,next)=>{
 if(!req.headers.cookie?.split(/;\s*/).includes("ddphone="+token))return res.status(403).send("Veuillez reconnecter le téléphone.");
 if(req.get("Origin") && req.get("Origin")!== "http://"+req.get("Host"))return res.sendStatus(403);
 next();
});
app.use(express.static(path.join(__dirname,"../build/web"),{index:"index.html",maxAge:0}));
app.use(express.json({limit:"250kb"}));
app.use("/api",(req,res,next)=>{res.set("Cache-Control","no-store");next();});
require("./catalogues").register(app);
app.get("/api/deals",async(req,res)=>{
 const data=await catalog.page(req.query.city||"Casablanca",req.query.shop);
 if(!data)return res.sendStatus(400);
 res.json(data);
});
app.get("/api/stores",require("./stores"));
require("./accounts").registerRoutes(app,()=>db,catalog.all);
console.log("Test Wi-Fi privé. Utilisez un compte temporaire, sans mot de passe personnel.");
console.log("Code de connexion : "+code+"  (Ctrl+C pour arrêter)");
for(const {address} of ips){
 app.listen(3187,address,err=>console.log(err?err.message:"Adresse IP du PC : "+address));
}
