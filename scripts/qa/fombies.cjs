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
  await page.goto(origin+"/index.html?edition=fombies");
  await page.waitForFunction(()=>{window.advance(1);return window.duoHost?.ready||window.duoHost?.error},{timeout:45000,polling:20});
  async function step(n){for(let i=0;i<n;i+=10){await page.evaluate(k=>window.advance(k),Math.min(10,n-i));await new Promise(r=>setTimeout(r,2))}}
  const state=()=>page.evaluate(()=>window.duoHost.state());
  const read=async()=>{let a=String(await state()).split("|");return {token:a[0],tick:+a[1],bits:+a[2],level:+a[3],life:+a[4],gold:+a[5],phase:a[6],aim:[a[7],a[8]],players:a.slice(9).map(v=>v.split(",").map(Number))}};
  const flags=n=>page.evaluate(v=>window.duoHost.flags(v),n);
  const action=(name,n=0)=>page.evaluate(([k,x])=>window.duoHost.player.ruffle().callExternalInterface(k,x),[name,n]);
  async function press(keys,n){for(const k of keys)await page.keyboard.down(k);await step(n);for(const k of keys)await page.keyboard.up(k);await step(6)}
  await step(420);const start=await read();console.log("start",JSON.stringify(start));
  await press(["KeyD","ArrowLeft","KeyF","Enter"],45);const moved=await read();console.log("moved",JSON.stringify(moved));
  assert.ok(moved.aim.every((xy,i)=>xy!==start.aim[i]));
  assert.ok(moved.players.every((p,i)=>p[1]>start.players[i][1] && p[3]<start.players[i][3]));
  await flags(7);const boosted=await read();
  await page.evaluate(()=>window.duoInput.setControllers(17,18));await step(26);await page.evaluate(()=>window.duoInput.setControllers(0,0));
  const pads=await read();assert.ok(pads.players.every((p,i)=>p[1]>boosted.players[i][1] && p[3]===boosted.players[i][3]));
  assert.ok(pads.aim.every((v,i)=>v!==boosted.aim[i]));assert.equal(pads.gold,999999);
  await step(180);assert.equal((await read()).life,boosted.life,"shared health while under attack");await page.screenshot({path:path.join(root,"assets/fombies.png")});
  await flags(0);await press(["KeyF","Enter"],35);const normal=await read();
  assert.ok(normal.players.every((p,i)=>p[3]<pads.players[i][3]));assert.ok(normal.gold<999999);
  await flags(7);await action("harborShop");await step(220);
  console.log("shop",JSON.stringify(await read()));assert.equal((await read()).phase,"shop");
  await page.screenshot({path:path.join(work,"fom-shop.png")});
  await page.mouse.click(561,451);await step(60);
  await page.screenshot({path:path.join(work,"fom-guns.png")});
  async function click(x,y){await page.mouse.click(x,y);await step(10)}
  await click(466,238);await click(710,532);
  await click(96,433);await click(617,111);await click(710,532);
  const bought=await read();console.log("bought",JSON.stringify(bought));
  assert.ok(bought.players.every(p=>p[0]>0));assert.equal(bought.gold,999999);
  await page.screenshot({path:path.join(root,"assets/fombies-shop.png")});
  await flags(0);const restored=await read();assert.ok(restored.gold<999999);
  assert.equal(await action("harborRoom",7),true);await step(320);
  const next=await read();console.log("next",JSON.stringify(next));
  assert.equal(next.phase,"battle");assert.equal(next.level,8);assert.equal(next.token,start.token);
  assert.ok(next.players.every((p,i)=>p[0]===bought.players[i][0] && p[2]>0));
  await press(["KeyQ","BracketLeft"],15);const sidearms=await read();assert.ok(sidearms.players.every(p=>p[0]===0));
  await press(["KeyE","BracketRight"],12);assert.ok((await read()).players.every((p,i)=>p[0]===bought.players[i][0]));
  await flags(1);assert.equal(await action("harborRoom",39),true);await step(425);
  const last=await read();assert.equal(last.level,40);assert.equal(last.phase,"battle");
  assert.equal(last.token,start.token);
  const stagesChecked=[];
  for(let i=0;i<40;i++){
   assert.equal(await action("harborRoom",i),true);let s;
   for(let attempt=0;attempt<12;attempt++){await step(30);s=await read();if(s.level===i+1&&s.phase==="battle"&&s.players.length===2&&s.players.every(p=>p[2]>0))break}
   assert.ok(s.level===i+1&&s.phase==="battle"&&s.players.length===2&&s.players.every(p=>p[2]>0),"stage "+(i+1));
   assert.equal(s.token,start.token);stagesChecked.push(s.level);
  }
  await flags(0);
  assert.equal(await page.evaluate(()=>window.duoHost.loadCount),1);assert.deepEqual(errors,[]);
  fs.writeFileSync(path.join(root,"verification/fombies.json"),JSON.stringify({start,moved,boosted,pads,normal,bought,restored,next,sidearms,last,stagesChecked,loads:1,errors},null,2)+"\n");
  const errorsNow=await page.evaluate(()=>window.duoDiagnostics);assert.deepEqual(errorsNow,[]);
 }finally{if(browser)await browser.close();server.closeAllConnections();await new Promise(r=>server.close(r))}
}
main().catch(e=>{console.error(e);process.exitCode=1});
