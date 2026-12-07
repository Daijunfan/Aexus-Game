// Headless Chromium, real Ruffle input and a local-only file server.
const fs=require("node:fs"), path=require("node:path"), http=require("node:http");
const puppeteer=require(process.env.PUPPETEER_CORE||"puppeteer-core");
const root=path.resolve(__dirname,".."), base=path.join(root,"OriginalPlayer");
const out=path.resolve(process.env.PROBE_OUT||path.join(root,".work/probe"));
fs.mkdirSync(out,{recursive:true});
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const mime={html:"text/html",js:"text/javascript",wasm:"application/wasm",json:"application/json",swf:"application/x-shockwave-flash",mp3:"audio/mpeg"};
const server=http.createServer((req,res)=>{
  const name=path.resolve(base,"."+decodeURI(new URL(req.url,"http://localhost").pathname));
  if(!name.startsWith(base+path.sep)||!fs.existsSync(name)){res.writeHead(404).end();return;}
  res.setHeader("Content-Type",mime[name.split(".").pop()]||"application/octet-stream");fs.createReadStream(name).pipe(res);
});
async function test(browser,origin,id){
 const page=await browser.newPage(), log=[],missing=[],external=[];
 const save=()=>fs.writeFileSync(path.join(out,id+".json"),JSON.stringify({id,log,missing,external},null,2));
 await page.setViewport({width:id==="cf4"?600:800,height:id==="cf4"?600:520,deviceScaleFactor:2});
 await page.setRequestInterception(true);
 page.on("request",req=>{const u=req.url();if(u.startsWith(origin)||/^(blob:|data:)/.test(u))req.continue();else {external.push(u);req.abort();}});
 page.on("response",r=>{if(r.status()>=400)missing.push(r.url());});
 page.on("pageerror",e=>log.push(["pageerror",String(e).slice(0,200)]));
 try{
  await page.goto(origin+"/index.html?game="+id+(process.env.ENTRY==="1"?"&silent=1":"&silent=1&audit=1"));
  await page.waitForFunction(()=>window.brawler?.ready,{timeout:28000});
  const state=()=>page.evaluate(()=>brawler.state());
  log.push(["initial",await state()]);
  if(process.env.ENTRY==="1"){
    await page.waitForFunction(()=>{const s=brawler.state().split("|");return Number(s[2])>0 && Number.isFinite(parseFloat(s[6])) && s[12]==="0";},{timeout:35000});
    const ownership=await page.evaluate(()=>{
      const game=brawler, dual=["wing","bvn"].includes(game.id);
      const keyboard = down=>window.dispatchEvent(new KeyboardEvent(down?"keydown":"keyup",{code:"KeyD",key:"d",bubbles:true,cancelable:true}));
      keyboard(true);game.pad(1,3,true);game.pad(2,2,true);
      const shared=game.keys.get("KeyD")===2, second=game.keys.has("ArrowLeft")===dual;
      keyboard(false);const first=game.keys.get("KeyD")===1;
      game.release("pad2/");const separate=game.keys.get("KeyD")===1&&!game.keys.has("ArrowLeft");
      game.pad(1,3,false);
      const up=game.keys.size===0&&game.owners.size===0;
      game.pad(1,3,true);window.dispatchEvent(new Event("blur"));
      return {shared,second,first,separate,up,blur:game.keys.size===0&&game.owners.size===0};
    });
    if(!Object.values(ownership).every(Boolean))throw Error("输入去重回归失败");
    log.push(["normal-entry",await state(),ownership,await page.evaluate(()=>brawler.loads)]);return;
  }
  if(process.env.SWEEP==="1"){
    const catalog=JSON.parse(fs.readFileSync(path.join(base,"catalog.json")));
    const names=catalog.find(x=>x.id===id).stages;
    const ranges={cf2:[[255,375],[376,453],[454,632],[633,779]],cf4:[186,197,207,217,226,233,240,246,253],cf5:[150,155,161,166,171,176,183,189,195]};
    for(let n=0;n<names.length;n++){
      const accepted=await page.evaluate(n=>brawler.stage(n,true),n); const start=Date.now();
      if(!accepted)throw Error("选关未确认 "+n);
      await sleep(id==="wing"?2100:id==="bvn"?1400:550);
      let ok=false,sample=[],moves;
      while(Date.now()-start<16000){
        sample=(await state()).split("|");const frame=Number(sample[1]);
        const expected=ranges[id]?.[n];
        const frameOK=Array.isArray(expected)?(frame>=expected[0]&&frame<=expected[1]):frame===(expected??({cf3:195,wing:24,bvn:56}[id]));
        ok=Number(sample[12])===n&&frameOK&&Number(sample[2])>0&&Number.isFinite(parseFloat(sample[6]));
        if(ok&&id==="wing"){
          moves=await page.evaluate(()=>brawler.api.callExternalInterface("fbMoves",2));
          ok=String(moves).split("|")[0]===["Iori","Ryu","Terry","Kula","Kyo","K","Moriya","Mai","Chunli","Orochi","Igniz"][n];
        }
        if(ok)break;await sleep(180);
      }
      log.push(["route",n,names[n],ok,sample.join("|"),moves||""]);save();
    }
    return;
  }
  await page.evaluate(n=>brawler.stage(n,true),id==="cf5"?2:0);
  const duel=["wing","bvn"].includes(id);
  const shooter=["cf4","cf5"].includes(id);
  await page.waitForFunction(()=>{const s=brawler.state().split("|");return Number(s[2])>0 && Number.isFinite(parseFloat(s[6]));},{timeout:30000});
  if(duel)await sleep(4600);
  const beforeMove=await state();log.push(["enter",beforeMove]);
  const startX=Number(beforeMove.split("|")[6]);
  await page.keyboard.down("d");
  try {await page.waitForFunction(x=>Math.abs(Number(brawler.state().split("|")[6])-x)>2,{timeout:9000},startX);}
  finally{await page.keyboard.up("d");}
  log.push(["move",await state()]);
  if(duel){const before=await state();const x=Number(before.split("|")[9]);
    await page.keyboard.down("ArrowLeft");
    try {await page.waitForFunction(x=>Math.abs(Number(brawler.state().split("|")[9])-x)>2,{timeout:4500},x);}
    finally{await page.keyboard.up("ArrowLeft");}
    log.push(["p2-move",before,await state()]);
  }
  await page.screenshot({path:path.join(out,id+"-start.png")});
  await sleep(450); const preAttack=await state();await page.keyboard.down("j");await sleep(170);
  log.push(["attack",preAttack,await state()]);await page.screenshot({path:path.join(out,id+".png")});await page.keyboard.up("j");
  if(id==="cf2"||id==="cf3"){
    const cost=[];
    for(const free of [false,true,false]){
      await page.evaluate(v=>brawler.flag("meter1",v),free);
      await sleep(1800);const pre=await state();await page.keyboard.down("l");await sleep(250);await page.keyboard.up("l");
      await sleep(100);cost.push([free,pre,await state()]);
    }
    log.push(["special-cost",cost]);
  }
  for(const name of (["wing","bvn"].includes(id)?["hp1","hp2","meter1","meter2","ko1","ko2"]:["hp1","meter1","ko1"])){
    const a=await page.evaluate(k=>brawler.flag(k,true),name); await sleep(110);
    log.push([name,a,await state(),await page.evaluate(k=>brawler.flag(k,false),name)]);
  }
  const t0=Date.now(), f0=Number((await state()).split("|")[13]);
  await sleep(3000);const f1=Number((await state()).split("|")[13]);
  log.push(["frames-per-second",Number((1000*(f1-f0)/(Date.now()-t0)).toFixed(2)),await page.evaluate(()=>brawler.api.metadata.frameRate)]);
  log.push(["damage-proof",await page.evaluate(first=>brawler.proof(first),process.env.KO_SIDE==="1")]);
  log.push(["finish",await page.evaluate(()=>({state:brawler.state(),loads:brawler.loads,trace:brawler.log,held:brawler.keys.size}))]);
 }catch(e){log.push(["error",String(e),await page.evaluate(()=>({error:brawler?.error,state:brawler?.state?.(),context:brawler?.api?.callExternalInterface("fbContext"),log:brawler?.log,meta:brawler?.api?.metadata,bridge:typeof brawler?.player?.fbState})).catch(()=>null)]);await page.screenshot({path:path.join(out,id+".png")}).catch(()=>{});}
 finally{if(log.some(x=>x[0]==="error"||x[0]==="pageerror"||(x[0]==="route"&&!x[3]))||external.length||missing.length)process.exitCode=1;save();console.log(id,JSON.stringify(log.filter(x=>["damage-proof","move","error","attack"].includes(x[0])).slice(-5)),missing,external);await page.close();}
}
(async()=>{await new Promise(r=>server.listen(0,"127.0.0.1",r));
const browser=await puppeteer.launch({executablePath:process.env.CHROME||"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",headless:true,userDataDir:path.join(out,"profile"),args:["--mute-audio","--disable-background-networking","--disable-sync","--disable-component-update","--disable-renderer-backgrounding","--disable-background-timer-throttling","--disable-backgrounding-occluded-windows","--no-first-run"]});
try{const args=process.argv.slice(2);for(const id of args)await test(browser,"http://127.0.0.1:"+server.address().port,id);}
finally{await browser.close();server.close();}
})().catch(e=>{console.error(e);process.exitCode=1;server.close();});
