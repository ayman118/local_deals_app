const express=require("express");
const app = express();
const firefox = process.argv.includes("--firefox");
if (firefox) {
  app.use(express.static(require("node:path").join(__dirname, "../build/web"), {
    setHeaders: res => res.set("Cache-Control", "no-cache"),
  }));
}
const port = Number(process.env.PORT || 3000);
const db = require("./database")();
const catalog=require("./products").createCatalog(db);
app.use(express.json({ limit: "250kb" }));
app.use("/api", (req, res, next) => {
  res.set("Cache-Control", "no-store");
  if (req.method !== "GET" && !req.is("application/json"))
    return res.sendStatus(403);
  next();
});
require("./catalogues").register(app);
app.get("/api/deals",async(req,res)=>{
  const data=await catalog.page(req.query.city || "Casablanca",req.query.shop);
  if(!data)return res.sendStatus(400);
  res.json(data);
});
app.get("/api/stores",require("./stores"));
require("./accounts").registerRoutes(app,()=>db,catalog.all);
app.use((err, req, res, next) => {
  res
    .status(err.status === 400 ? 400 : 500)
    .json({ error: "Erreur du serveur. Réessayez." });
});
require("./listen")(app, port, firefox, (activePort) => {
    const url = "http://127.0.0.1:" + activePort;
    console.log("DealDrop : " + url);
    if (firefox) {
      const { spawn } = require("node:child_process");
      const path = require("node:path");
      const exe = [process.env.ProgramFiles,process.env["ProgramFiles(x86)"],process.env.LOCALAPPDATA]
        .filter(Boolean).map(root => path.join(root,"Mozilla Firefox","firefox.exe"))
        .find(file=>require("node:fs").existsSync(file)) || "firefox.exe";
      const browser = spawn(exe, ["-new-tab",url], {stdio:"ignore",detached:true});
      browser.on("error",()=>console.warn("Ouvrez cette adresse dans Firefox : " + url));
      browser.unref();
    }

});
