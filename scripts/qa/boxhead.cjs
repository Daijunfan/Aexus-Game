'use strict';
const fs=require("node:fs"), path=require("node:path"),http=require("node:http"),assert=require("node:assert/strict");
const root=path.resolve(__dirname,"../.."), work=path.join(root,".work");
const puppeteer=require(path.join(work,"node_modules/puppeteer-core"));
async function main(){
 const dir=path.join(root,"OriginalPlayer");
 const server=http.createServer((req,res)=>{
  const file=path.resolve(dir,"."+new URL(req.url,"http://localhost").pathname);
  if(!file.startsWith(dir+"/")||!fs.existsSync(file)||!fs.statSync(file).isFile()){res.writeHead(404).end();return}
  res.setHeader("Content-Type",({".js":"text/javascript",".html":"text/html",".wasm":"application/wasm",".swf":"application/x-shockwave-flash"})[path.extname(file)]||"application/octet-stream");
  fs.createReadStream(file).pipe(res);
 });
 await new Promise(r=>server.listen(0,"127.0.0.1",r));
 const origin="http://127.0.0.1:"+server.address().port,errors=[];
 let browser;
 try {
  browser=await puppeteer.launch({executablePath:"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",headless:true,userDataDir:fs.mkdtempSync(path.join(work,"qa-profile-")),args:["--enable-unsafe-swiftshader","--mute-audio","--disable-background-timer-throttling","--disable-renderer-backgrounding"]});
  const page=await browser.newPage();
  await page.setViewport({width:800,height:600,deviceScaleFactor:2});
  await page.setRequestInterception(true);
  page.on("request",r=>{if(r.url().startsWith(origin+"/")||/^(data|blob):/.test(r.url()))r.continue();else{errors.push("external request "+r.url());r.abort()}});
  page.on("pageerror",e=>errors.push(e.message));
  page.on("console",m=>{if(m.type()==="error" || /%cERROR%c/.test(m.text()))errors.push(m.text())});
  await page.evaluateOnNewDocument(()=>{
   window.duoSilent=true;
   const callbacks=new Map();let id=0,now=500;
   window.requestAnimationFrame=f=>{callbacks.set(++id,f);return id};window.cancelAnimationFrame=i=>callbacks.delete(i);
   Object.defineProperty(performance,"now",{configurable:true,value:()=>now});
   window.advance=n=>{for(let i=0;i<n;i++){now+=20;for(const j of Array.from(callbacks.keys())){const f=callbacks.get(j);if(f){callbacks.delete(j);f(now)}}}};
  });
  await page.goto(origin+"/index.html");
  await page.waitForFunction(()=>{window.advance(1);return window.duoHost?.ready||window.duoHost?.error},{timeout:45000,polling:20});
  async function step(n){for(let i=0;i<n;i+=10){await page.evaluate(k=>window.advance(k),Math.min(10,n-i));await new Promise(r=>setTimeout(r,2))}}
  const state=()=>page.evaluate(()=>window.duoHost.state());
  const data=async()=>{let [token,sequence,flags,room,tick,...players]=String(await state()).split("|");return {token,sequence:+sequence,flags:+flags,room,tick:+tick,players:players.map(s=>s.split(",")).sort((a,b)=>a[0]-b[0])}};
  const flags=n=>page.evaluate(v=>window.duoHost.flags(v),n);
  const room=n=>page.evaluate(v=>window.duoHost.room(v),n);
  await step(360);console.log("menu",await state());assert.equal(await room(0),true);
  async function live(index){for(let i=0;i<65;i++){await step(30);const s=await data();if(s.room==="ROOM_Single_000"+(index+1)&&s.players.length===2&&s.players[0][5]==="pistol")return s}throw Error("room timeout "+await state())}
  const before=await live(0);console.log("initial",JSON.stringify(before));await step(250);
  const initial=await data();
  for(const k of ["KeyD","ArrowLeft","KeyF","Enter"])await page.keyboard.down(k);
  await step(12);for(const k of ["KeyD","ArrowLeft","KeyF","Enter"])await page.keyboard.up(k);
  const moved=await data();
  assert.notEqual(moved.players[0][1],initial.players[0][1],"P1 movement");
  assert.notEqual(moved.players[1][1],initial.players[1][1],"P2 movement");
  const restore=await data();
  assert.equal(await flags(7),7);await step(6);const boosted=await data();
  assert.ok(boosted.players.every(p=>+p[7]===10));
  assert.ok(boosted.players.every((p,i)=>p[4]!==restore.players[i][4]));
  for(const k of ["KeyE","BracketRight"])await page.keyboard.down(k);
  await step(10);for(const k of ["KeyE","BracketRight"])await page.keyboard.up(k);await step(5);
  const armed=await data();console.log("armed",JSON.stringify(armed));
  assert.ok(armed.players.every(p=>p[5]!=="pistol"),"concurrent weapon change");
  for(const k of ["KeyF","Enter"])await page.keyboard.down(k);await step(18);
  for(const k of ["KeyF","Enter"])await page.keyboard.up(k);await step(4);
  const fired=await data();assert.ok(fired.players.every((p,i)=>p[6]===armed.players[i][6] && +p[8]===0));
  for(let i=0;i<20&&(await data()).tick<220;i++)await step(12);
  const priorPads=await data();
  await page.evaluate(()=>window.duoInput.setControllers(8,4));await step(10);
  await page.evaluate(()=>window.duoInput.setControllers(0,0));const pads=await data();
  assert.ok(pads.players.every((p,i)=>p[2]!==priorPads.players[i][2]),"two controller axes");
  await page.screenshot({path:path.join(root,"assets/boxhead.png")});
  assert.equal(await flags(0),0);await step(6);const normal=await data();
  assert.ok(normal.players.every((p,i)=>p[4]===restore.players[i][4]&&p[7]===restore.players[i][7]));
  await flags(2);await step(4);
  for(const key of ["KeyE","BracketRight"])await page.keyboard.down(key);await step(8);
  for(const key of ["KeyE","BracketRight"])await page.keyboard.up(key);
  const finite=await data();
  for(const key of ["KeyF","Enter"])await page.keyboard.down(key);await step(18);
  for(const key of ["KeyF","Enter"])await page.keyboard.up(key);
  const spent=await data();assert.ok(spent.players.every((p,i)=>+p[6]<+finite.players[i][6]),"two finite magazines");
  await flags(0);assert.equal(normal.token,before.token);assert.ok(normal.tick>moved.tick);
  assert.equal(await room(2),true);const other=await live(2);
  assert.equal(other.token,before.token);assert.equal(await page.evaluate(()=>window.duoHost.loadCount),1);
  const stagesChecked=[];
  for(let i=0;i<4;i++){assert.equal(await room(i),true);const s=await live(i);assert.equal(s.token,before.token);stagesChecked.push(s.room)}
  assert.deepEqual(errors,[]);assert.deepEqual(await page.evaluate(()=>window.duoDiagnostics),[]);
  fs.writeFileSync(path.join(root,"verification/boxhead.json"),JSON.stringify({before:initial,moved,boosted,armed,fired,pads,normal,finite,spent,other,stagesChecked,loadCount:1,errors},null,2)+"\n");
 }finally{if(browser)await browser.close();server.closeAllConnections();await new Promise(r=>server.close(r))}
}
main().catch(e=>{console.error(e);process.exitCode=1});
