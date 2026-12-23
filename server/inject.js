// Exercise Express middleware without opening a client socket.
const {IncomingMessage,ServerResponse}=require("node:http");
const {Socket}=require("node:net");
module.exports=app=>(path,token,body,method=body?"POST":"GET")=>new Promise((resolve,reject)=>{
  const socket=new Socket();
  Object.defineProperty(socket,"remoteAddress",{value:"127.0.0.1"});
  const req=new IncomingMessage(socket);
  req.method=method;
  req.url="/api/"+path;
  const data=JSON.stringify(body||{});
  req.headers={"content-type":"application/json","content-length":String(Buffer.byteLength(data)),authorization:"Bearer "+(token||"")};
  req.push(Buffer.from(data));
  req.push(null);
  const res=new ServerResponse(req);
  res.end=chunk=>resolve({status:res.statusCode,json:()=>JSON.parse(String(chunk))});
  app(req,res,reject);
});
