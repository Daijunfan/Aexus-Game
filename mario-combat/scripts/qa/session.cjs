'use strict';
// Manager-owned muted headless driver. The shipped bytes are served locally;
// observer replacement is opt-in and is SHA-256 bound in every report.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),crypto=require('node:crypto');
const modules=process.env.MARIO_QA_MODULES||path.resolve(__dirname,'../../Discussion/.tools/qa/node_modules');
const puppeteer=require(path.join(modules,'puppeteer-core'));
const {PNG}=require(path.join(modules,'pngjs'));
const root=path.resolve(process.argv[2]||path.join(__dirname,'../../OriginalPlayer'));
const port=Number(process.argv[3]||19382);
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
let browser,page,context,state={},trace=[],inputs=[],last={},held=new Set(),override=null,errors=[],external=[],clock=0,sourceBinding={};
function pump(){
 const raf=window.requestAnimationFrame.bind(window),realNow=performance.now.bind(performance);
 let virtual=false,now=realNow(),next=0,fps=60,lines=[];
 const callbacks=new Map();
 function dispatch(t){now=t;for(const id of [...callbacks.keys()]){let f=callbacks.get(id);if(f){callbacks.delete(id);f.call(window,t)}}}
 window.requestAnimationFrame=f=>{callbacks.set(++next,f);return next};
 window.cancelAnimationFrame=id=>callbacks.delete(id);
 Object.defineProperty(performance,'now',{configurable:true,value:()=>virtual?now:realNow()});
 function live(t){if(!virtual){dispatch(t);raf(live)}}raf(live);
 window.__marioQA={start(){const h=window.marioHost,a=h.player.ruffle();fps=a.metadata.frameRate;h.player.focus();a.volume=0;a.traceObserver=l=>lines.push(l);virtual=true;return {fps,edition:h.edition,mode:h.mode,source:h.source,volume:a.volume,metadata:a.metadata}},step(n){for(let i=0;i<n;i++)dispatch(now+1000/fps);const r=lines;lines=[];return r}};
}
function parse(line){const out={};for(const token of line.split(/\s+/).slice(1)){const j=token.indexOf('=');if(j<0)continue;let v=token.slice(j+1);out[token.slice(0,j)]=v==='true'?true:v==='false'?false:Number.isFinite(Number(v))&&v!==''?Number(v):v}return out}
function ingest(lines){for(const line of lines){trace.push({tick:clock,line});if(line.startsWith('QA_STATE')||line.startsWith('QA_OBSERVER_V1')||line.startsWith('MARIO_OBS_V1'))last=parse(line)}if(trace.length>80000)trace.splice(0,trace.length-80000);return lines.filter(l=>l.startsWith('QA_')||l.startsWith('MARIO_'))}
async function step(n=1){if(!page)throw Error('No session');let lines=[];for(let left=n;left>0;){const chunk=Math.min(left,120);clock+=chunk;lines.push(...ingest(await page.evaluate(c=>window.__marioQA.step(c),chunk)));left-=chunk}return {tick:clock,last,events:lines.slice(-20),count:lines.length}}
async function keys(next){const set=new Set(next);for(const k of held)if(!set.has(k))await page.keyboard.up(k);for(const k of set)if(!held.has(k))await page.keyboard.down(k);held=set;inputs.push({tick:clock,op:'keys',keys:next})}
async function click(x,y){await page.mouse.move(x,y);await page.mouse.down();await step(2);await page.mouse.up();inputs.push({tick:clock,op:'click',x,y});return step(3)}
async function snapshot(dest){
 fs.mkdirSync(path.dirname(dest),{recursive:true});const bytes=await page.screenshot({path:dest});
 const p=PNG.sync.read(bytes),colors=new Set();let lum=0;
 for(let i=0;i<p.data.length;i+=Math.max(4,4*Math.floor(p.data.length/80000))){colors.add((p.data[i]>>4)*256+(p.data[i+1]>>4)*16+(p.data[i+2]>>4));lum+=p.data[i]+p.data[i+1]+p.data[i+2]}
 return {file:dest,width:p.width,height:p.height,colors:colors.size,sha256:hash(bytes),nonblank:colors.size>12,lum};
}
async function load(c){
 if(context){await context.close();page=null;context=null}
 held=new Set();trace=[];inputs=[];last={};errors=[];external=[];clock=0;sourceBinding={};
 const cat=JSON.parse(fs.readFileSync(path.join(root,'catalog.json'),'utf8')).games;
 const game=cat.find(g=>g.id===c.edition);if(!game)throw Error('Unknown edition '+c.edition);
 const mode=c.mode||'original',route=game[mode]||('games/'+game.id+'/'+mode+'.swf');
 const movie=c.movie?path.resolve(c.movie):path.join(root,route);
 override={route:'/'+route,movie};
 state={edition:game.id,mode,observer:Boolean(c.movie),source:movie,sha256:hash(fs.readFileSync(movie)),canonicalSha256:hash(fs.readFileSync(path.join(root,route)))};
 context=await browser.createBrowserContext();
  page=await context.newPage();
 await page.setViewport({width:game.width,height:game.height,deviceScaleFactor:2});
 await page.evaluateOnNewDocument(pump);
 await page.evaluateOnNewDocument(()=>{window.marioSilent=true;window.marioStartMuted=true});
 page.on('pageerror',e=>errors.push(String(e)));
 page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 page.on('popup',p=>{external.push('popup');p.close().catch(()=>{})});
 await page.setRequestInterception(true);
 page.on('request',r=>{if(r.url().startsWith('http://127.0.0.1:'+port+'/')||r.url().startsWith('data:')||r.url().startsWith('blob:'))r.continue().catch(()=>{});else{external.push(r.url());r.abort().catch(()=>{})}});
 const routeHost=c.fallback?'/__qa/fallback':'/index.html';
 await page.goto('http://127.0.0.1:'+port+routeHost+'?edition='+game.id+'&mode='+mode,{waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>window.marioHost?.error||(window.marioHost?.ready&&window.marioHost.player.ruffle().metadata),{timeout:45000,polling:30});
 const error=await page.evaluate(()=>window.marioHost.error);if(error)throw Error(error);
 const binding=await page.evaluate(()=>window.__marioQA.start());
 if(binding.volume!==0||binding.edition!==game.id||binding.mode!==mode)throw Error('Wrong host binding');
 state={...state,binding};await step(4);return {...state,last,errors,external,sourceBinding};
}
async function command(c){
 switch(c.op){
 case 'load':return load(c);
 case 'step':return step(c.frames||1);
 case 'realtime':{const frames=c.frames||60,dt=1000/state.binding.fps;let out;for(let i=0;i<frames;i++){const t=Date.now();out=await step(1);await new Promise(r=>setTimeout(r,Math.max(0,dt-(Date.now()-t))))}return out;}
 case 'keys':await keys(c.keys||[]);return step(c.frames||1);
 case 'click':return click(c.x,c.y);
 case 'tap':await keys([c.key]);await step(c.frames||2);await keys([]);return step(2);
 case 'move':await page.mouse.move(c.x,c.y);if(c.down)await page.mouse.down();if(c.up)await page.mouse.up();inputs.push({tick:clock,...c});return step(c.frames||1);
  case 'type':await page.keyboard.type(c.text);inputs.push({tick:clock,...c});return step(2);
 case 'snapshot':return snapshot(c.path);
 case 'state':return {...state,tick:clock,last,errors,external,traceCount:trace.length,sourceBinding,traces:trace.slice(-(c.limit||15))};
 case 'traces':return c.prefix?trace.filter(t=>t.line.startsWith(c.prefix)):trace;
 case 'evaluate':return page.evaluate(c.js);
 case 'save':{const report={...state,tick:clock,last,errors,external,sourceBinding,inputs,trace};fs.mkdirSync(path.dirname(c.path),{recursive:true});fs.writeFileSync(c.path,JSON.stringify(report,null,2)+'\n');return {path:c.path,traceCount:trace.length}}
 case 'sequence':{const r=[];for(const a of c.actions)r.push(await command(a));return r}
 case 'quit':setTimeout(async()=>{await browser.close();server.close();process.exit(0)},100);return {closed:true};
 default:throw Error('Unknown op '+c.op)
 }
}
const mime={'.js':'text/javascript','.json':'application/json','.wasm':'application/wasm','.html':'text/html','.png':'image/png','.swf':'application/x-shockwave-flash'};
function fallback(url){const p=new URL(url,'http://x').searchParams,g=JSON.parse(fs.readFileSync(path.join(root,'catalog.json'))).games.find(g=>g.id===p.get('edition')),mode=p.get('mode');return '<!doctype html><style>html,body{margin:0;width:100%;height:100%;overflow:hidden;background:#080a10}ruffle-player{width:100%;height:100%}</style><body><script src="/player/ruffle.js"></script><script>window.RufflePlayer.config={autoplay:"on",unmuteOverlay:"hidden",splashScreen:false,logLevel:"error",allowNetworking:"none",openUrlMode:"deny",backgroundExecutionMode:"continue",preferredRenderer:"canvas"};const p=window.RufflePlayer.newest().createPlayer();document.body.appendChild(p);window.marioHost={player:p,edition:'+JSON.stringify(g.id)+',mode:'+JSON.stringify(mode)+',source:'+JSON.stringify(g[mode])+',ready:false};p.ruffle().load({url:'+JSON.stringify('/'+g[mode])+',autoplay:"on"}).then(()=>{p.ruffle().volume=0;marioHost.ready=true}).catch(e=>marioHost.error=String(e));</script>'}
const server=http.createServer(async(req,res)=>{
 try{
 if(req.url==='/__qa/command'&&req.method==='POST'){let body='';for await(const b of req)body+=b;const v=await command(JSON.parse(body));res.writeHead(200,{'Content-Type':'application/json'});res.end(JSON.stringify(v));return}
 const url=new URL(req.url,'http://x');
 if(url.pathname==='/__qa/fallback'){res.writeHead(200,{'Content-Type':'text/html'});res.end(fallback(req.url));return}
 if(url.pathname==='/favicon.ico'){res.writeHead(204).end();return}
 const rel=decodeURIComponent(url.pathname).slice(1)||'index.html';
 let file=path.resolve(root,rel);if(!file.startsWith(root+'/'))throw Error('outside root');
 if(override&&url.pathname===override.route)file=override.movie;
 if(!fs.existsSync(file)){res.writeHead(404).end();return}
 const bytes=fs.readFileSync(file);
 if(override&&url.pathname===override.route)sourceBinding={file,sha256:hash(bytes),bytes:bytes.length};
 res.writeHead(200,{'Content-Type':mime[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});res.end(bytes);
 }catch(e){res.writeHead(500,{'Content-Type':'application/json'});res.end(JSON.stringify({error:String(e),stack:e.stack}))}
});
(async()=>{browser=await puppeteer.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true,args:['--mute-audio','--disable-background-networking','--disable-component-update','--disable-sync','--no-first-run','--disable-default-apps','--disable-renderer-backgrounding','--disable-background-timer-throttling']});server.listen(port,'127.0.0.1',()=>console.log(JSON.stringify({ready:true,port,root,pid:process.pid})))})().catch(e=>{console.error(e);process.exit(1)});
