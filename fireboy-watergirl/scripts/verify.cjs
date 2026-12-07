// Run one isolated, muted Chrome process against a temporary loopback server.
const http=require("node:http"),fs=require("node:fs"),path=require("node:path"),assert=require("node:assert/strict"),pp=require("puppeteer-core");
const root=path.resolve(process.env.TEMPLE_RESOURCES || path.join(__dirname,"../OriginalPlayer"));
const out=path.resolve(process.env.TEMPLE_REPORT || path.join(__dirname,"../.forge/audit"));
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const mime={html:"text/html",js:"text/javascript",json:"application/json",wasm:"application/wasm",png:"image/png",mp3:"audio/mpeg",fnt:"text/xml",xml:"text/xml",swf:"application/x-shockwave-flash"};
async function main(){
 fs.mkdirSync(out,{recursive:true});
 const server=http.createServer((req,res)=>{
   const file=path.resolve(root,"."+decodeURIComponent(new URL(req.url,"http://localhost").pathname));
   if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){res.writeHead(404).end();return}
   res.setHeader("Content-Type",mime[path.extname(file).slice(1)]||"application/octet-stream");
   fs.createReadStream(file).pipe(res);
 });
 await new Promise(ok=>server.listen(0,"127.0.0.1",ok));
 const base="http://127.0.0.1:"+server.address().port;
 const browser=await pp.launch({executablePath:process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",headless:true,args:["--mute-audio","--autoplay-policy=no-user-gesture-required","--disable-background-networking","--disable-background-timer-throttling","--disable-renderer-backgrounding","--use-angle=metal"]});
 let failed=false;
 try {
   for(const n of (process.argv.slice(2).length?process.argv.slice(2):["1","2","3","4","5","6"]).map(Number)){
    const ctx=await browser.createBrowserContext(),p=await ctx.newPage(),errors=[],outside=[];
    p.setDefaultTimeout(18000);p.on("pageerror",e=>errors.push(e.stack));p.on("console",m=>{if(m.type()==="error" || /Error dispatching event|Error running AVM2|Unhandled (?:Error|exception)|panicked at/i.test(m.text()))errors.push(m.text())});
    await p.setRequestInterception(true);p.on("request",r=>{if(r.url().startsWith(base+"/")||/^(data|blob):/.test(r.url()))r.continue();else{outside.push(r.url());r.abort()}});
    p.on("response",r=>{if(r.status()>=400)errors.push(r.status()+" "+r.url())});
    const rec={edition:n,errors,outside},flash=n<5, width=flash?640:800, height=flash?480:600;
    let phase="startup";
    const scene=async s=>p.waitForFunction(s=>window.temple?.status()?.scene===s,{polling:100},s);
    const state=()=>p.evaluate(()=>temple.status());
    const capture=async name=>{await p.screenshot({path:path.join(out,n+"-"+name+".png")})};
    const point=async id=>{const pt=await p.evaluate(id=>temple.player.templePoint(id),id);console.log(n,"click",id,pt);await p.mouse.move(pt.x,pt.y);await sleep(150);await p.mouse.click(pt.x,pt.y,{delay:180})};
    try {
      await p.setViewport({width,height,deviceScaleFactor:2});
      await p.goto(base+(flash?"/stage.html?edition="+n+"&test":"/editions/"+n+"/index.html?test"));
      await scene("title");await sleep(750);rec.title=await state();await capture("title");
      if(process.env.TEMPLE_FRESH_SAVE==="1"){
        phase="clean first launch";
        const first=Date.now();rec.initialUnlocked=rec.title.unlocked;
        if(flash){
          await point(-1);await scene("map");await sleep(650);rec.map=await state();
          await point(n===4?29:n===2||n===3?17:0);
        }else{
          // Canvas positions in an 800 × 600 viewport, in CSS pixels.
          await p.mouse.click(400,n===5?381:343,{delay:100});
          await p.waitForFunction(()=>temple.status().scene!=="title",{timeout:4500});
          if(n===6){await scene("tutorialPrompt");await p.waitForFunction(()=>templeGame.state.getCurrentState().menu?.gotoTutorial);await p.evaluate(()=>templeGame.state.getCurrentState().menu.gotoTutorial())}
        }
        await scene("level");await p.waitForFunction(()=>temple.status()?.xy?.every(Number.isFinite));
        if(!flash)await p.waitForFunction(()=>templeGame.level?.levelStarted && !templeGame.physics.box2d.paused);
        rec.timeFromTitleInputMs=Date.now()-first;
        await sleep(550);rec.before=await state();
        if(process.env.TEMPLE_FOUR_KEYS==="1"){
          const four=["ArrowRight","KeyD","ArrowUp","KeyW"];
          const firstXY=(await state()).xy;for(const k of four)await p.keyboard.down(k);
          await sleep(195);const combined=(await state()).xy;
          for(const k of four.reverse())await p.keyboard.up(k);
          rec.fourKeys={firstXY,combined};
          assert.ok([0,2].every(i=>Math.abs(firstXY[i]-combined[i])>.025 && firstXY[i+1]-combined[i+1]>.025),"Both characters move and jump on the same four-key chord");
          await sleep(850);
        }
        const jumps=[];for(const [fire,ice] of [["ArrowRight","KeyD"],["ArrowLeft","KeyA"]]){
          const a=(await state()).xy;await p.keyboard.down(fire);await p.keyboard.down(ice);await sleep(420);await p.keyboard.up(fire);await p.keyboard.up(ice);let b=(await state()).xy;jumps.push([b[0]-a[0],b[2]-a[2]]);
        }
        rec.displacements=jumps;assert.ok([0,1].every(i=>jumps.some(d=>Math.abs(d[i])>.025)));
      }else{
        phase="map";
        if (flash) await point(-1);
        else await p.evaluate(n=>{temple.unlock();const g=templeGame,t=g.progress.get("temples").find(t=>t.id==="forest") || g.progress.get("temples")[0];g.state.getCurrentState().startTemple(t)},n);
        await scene("map");await sleep(600);await capture("map");rec.map=await state();
        phase="unlock";
        await p.evaluate(()=>temple.unlock());await sleep(350);rec.unlocked=await state();assert.equal(rec.unlocked.unlocked,rec.unlocked.total);
        phase="level";
        if(flash)await point(n===4?1:0);
        else await p.evaluate(()=>{const g=templeGame, cur=g.state.getCurrentState(),t=g.currentTemple||cur.templeData;(cur.startLevel?cur:cur.buttons).startLevel({data:t.levels.find(x=>x.id===1)||t.levels[0]})});
        await scene("level");await p.waitForFunction(()=>temple.status()?.xy?.every(Number.isFinite));if(!flash)await p.waitForFunction(()=>templeGame.level?.levelStarted && !templeGame.physics.box2d.paused);await sleep(500);
        await capture("level");rec.before=await state();phase="keyboard";
        const arrow=n===4?"ArrowLeft":"ArrowRight";await p.keyboard.down(arrow);await p.keyboard.down("KeyD");await sleep(440);await p.keyboard.up("KeyD");await p.keyboard.up(arrow);await sleep(60);rec.after=await state();
        assert.ok([0,2].every(i=>Math.abs(rec.after.xy[i]-rec.before.xy[i])>0.025),"Both bodies must move");
        phase="controller input";await p.evaluate(n=>temple.pads((n===4?2:1)|8),n);await sleep(350);await p.evaluate(()=>temple.pads(0));rec.pads=await state();
        assert.ok([0,2].every(i=>Math.abs(rec.pads.xy[i]-rec.after.xy[i])>0.025),"Both controller slots must move");
        phase="hazards";rec.hazards=[];
        for(const shield of [true,false,true]){
          await p.evaluate(s=>temple.setShield(s),shield);
          let result;
          if(flash)result=await p.evaluate(()=>[["water","firelegs"],["fire","waterlegs"],["black","firelegs"],["black","waterlegs"]].map(([fluid,legs])=>({fluid,legs,...temple.player.templeContact(fluid,legs)})));
          else result=await p.evaluate(()=>{const lv=templeGame.state.getCurrentState();return [lv.pers1,lv.pers2].flatMap(ch=>[ch.char==="fb"?5:6,7].map(fluid=>{const old=ch._doKill;ch._doKill=()=>{};ch.liquidTouched(fluid);const death=!!ch.dying;ch.dying=false;ch._doKill=old;return {fluid,legs:ch.char==="fb"?"firelegs":"waterlegs",available:true,fire:ch.char==="fb"&&death,water:ch.char==="wg"&&death}}))});
          rec.hazards.push({shield,result});
          assert.ok(result.filter(x=>x.available).length===4,"Missing live contact fixtures");
          for(const item of result.filter(x=>x.available))assert.equal(!!(item.legs==="firelegs"?item.fire:item.water),!shield,"Hazard must respect live switch");
        }
        assert.equal((await state()).scene,"level");
        phase="saved unlock and late room";
        await p.reload({waitUntil:"load"});await scene("title");
        const resumed=await state();rec.saved=resumed;
        assert.equal(resumed.unlocked,resumed.total,"Unlocked map must survive a new session");
        if(flash)await point(-1);
        else await p.evaluate(()=>{const g=templeGame;g.state.getCurrentState().startTemple(g.progress.get("temples").at(-1))});
        await scene("map");await sleep(800);
        if(flash)await point(resumed.total-1);
        else await p.evaluate(()=>{const g=templeGame,cur=g.state.getCurrentState(),t=g.currentTemple||cur.templeData;(cur.startLevel?cur:cur.buttons).startLevel({data:t.levels.at(-1)})});
        await scene("level");await p.waitForFunction(()=>temple.status()?.xy?.every(Number.isFinite));rec.late=await state();
      }
      assert.deepEqual(outside,[]);assert.deepEqual(errors,[]);
      rec.pass=true;
    } catch(e){rec.failure=phase+": "+e.message;rec.last=await state().catch(String);await capture("failure").catch(()=>{});failed=true}
    console.log(n,rec.pass||rec.failure,JSON.stringify(rec.last||{}),JSON.stringify(errors.slice(0,4)).slice(0,1600),JSON.stringify(outside));
    fs.writeFileSync(path.join(out,n+".json"),JSON.stringify(rec,null,2));await ctx.close();
   }
 } finally {await browser.close();server.closeAllConnections();server.close();}
 if(failed)process.exitCode=1;
}
main().catch(e=>{console.error(e);process.exitCode=1});
