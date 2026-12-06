'use strict';
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),crypto=require('node:crypto');
const puppeteer=require('puppeteer-core');
const ROOT=path.resolve(__dirname,'../..');
function installPump(){
 window.dadSilent=true;
 // Chrome is hardware-muted; retain Web Audio for streaming timeline synchronization.
 const nativeRAF=window.requestAnimationFrame.bind(window),nativeNow=performance.now.bind(performance);
 const callbacks=new Map();let next=0,virtual=false,now=nativeNow(),lines=[];
 const pendingAudio=new Map();
 Object.defineProperty(BaseAudioContext.prototype,'currentTime',{configurable:true,get(){return (virtual?now:nativeNow())/1000}});
 AudioBufferSourceNode.prototype.start=function(when=0,offset=0,duration){const length=duration??Math.max(0,(this.buffer?.duration??0)-offset);pendingAudio.set(this,Math.max(when,this.context.currentTime)+length)};
 AudioBufferSourceNode.prototype.stop=function(){pendingAudio.delete(this)};
 const RealDate=Date,epoch=RealDate.now()-now;
 window.Date=class extends RealDate{constructor(...args){super(...(args.length?args:[virtual?epoch+now:RealDate.now()]))}static now(){return virtual?epoch+now:RealDate.now()}};
 function dispatch(stamp){now=stamp;for(const [node,due] of [...pendingAudio])if(due<=now/1000){pendingAudio.delete(node);node.dispatchEvent(new Event('ended'))}for(const id of [...callbacks.keys()]){const fn=callbacks.get(id);if(fn){callbacks.delete(id);fn.call(window,stamp)}}}
 window.requestAnimationFrame=fn=>{callbacks.set(++next,fn);return next};
 window.cancelAnimationFrame=id=>callbacks.delete(id);
 Object.defineProperty(performance,'now',{configurable:true,value:()=>virtual?now:nativeNow()});
 function live(stamp){if(!virtual){dispatch(stamp);nativeRAF(live)}}nativeRAF(live);
 window.audit={start(){const api=window.dadHost.player.ruffle();api.volume=0;api.traceObserver=x=>{if(x.startsWith('DAD_'))lines.push(x)};virtual=true},
  step(n=1){for(let i=0;i<n;i++)dispatch(now+1000/45);const batch=lines;lines=[];return batch}};
}
function parse(line){
 return Object.fromEntries(line.split(' ').slice(1).map(s=>{const i=s.indexOf('=');const v=s.slice(i+1);return[s.slice(0,i),v==='true'?true:v==='false'?false:Number.isFinite(+v)&&v!==''?+v:v]}));
}
async function create({mode='original',observed=true,movie=null,player=path.join(ROOT,'OriginalPlayer'),out=path.join(ROOT,'.work')}={}){
 const external=[],errors=[],requests=[];fs.mkdirSync(out,{recursive:true});
 const server=http.createServer((req,res)=>{
  let name=new URL(req.url,'http://localhost').pathname;let file=path.resolve(player,'.'+name);
  if(!file.startsWith(path.resolve(player)+path.sep)){res.writeHead(403);return res.end()}
  if(observed&&name==='/'+mode+'.swf')file=path.join(ROOT,'.work',mode+'-observed.swf');
  if(movie&&name==='/'+mode+'.swf')file=movie;
  if(name==='/')file=path.join(player,'index.html');
  try{const data=fs.readFileSync(file);const ext=path.extname(file);res.writeHead(200,{'Content-Type':({'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.swf':'application/x-shockwave-flash'})[ext]||'application/octet-stream'});
   if(ext==='.swf')requests.push({url:name,sha256:crypto.createHash('sha256').update(data).digest('hex')});res.end(data)
  }catch(e){res.writeHead(404);res.end()}
 });
 await new Promise(r=>server.listen(0,'127.0.0.1',r));const origin='http://127.0.0.1:'+server.address().port;
 const browser=await puppeteer.launch({headless:true,executablePath:process.env.CHROME_PATH||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  args:['--mute-audio','--disable-background-networking','--disable-component-update','--no-first-run','--disable-features=MediaRouter']});
 const page=await browser.newPage();await page.setViewport({width:640,height:480,deviceScaleFactor:2});
 await page.evaluateOnNewDocument(installPump);await page.setRequestInterception(true);
 page.on('request',r=>{if(r.url().startsWith(origin)||r.url().startsWith('data:')||r.url().startsWith('blob:'))r.continue();else{external.push(r.url());r.abort()}});
 page.on('pageerror',e=>errors.push(String(e)));page.on('popup',async p=>{errors.push('unexpected popup');await p.close()});
 await page.goto(origin+'/index.html?manual=1&mode='+mode,{waitUntil:'load'});
 await page.waitForFunction(()=>window.dadHost?.ready||window.dadHost?.error,{timeout:60000});
 await page.waitForFunction(()=>window.dadHost?.player?.ruffle().metadata?.width>0,{timeout:60000});
 const meta=await page.evaluate(()=>{if(window.dadHost.error)throw Error(window.dadHost.error);window.audit.start();return window.dadHost.player.ruffle().metadata});
 let latest={},hits=[],stepNo=0;const input=[];
 async function step(n=1){for(let i=0;i<n;){const count=Math.min(4,n-i);const lines=await page.evaluate(count=>window.audit.step(count),count);stepNo+=count;i+=count;for(const l of lines){if(l.startsWith('DAD_OBS'))latest=parse(l);else if(l.startsWith('DAD_HIT'))hits.push({...parse(l),step:stepNo})}}return latest}
 async function click(x,y){await page.mouse.move(x,y);await page.mouse.down();await step(2);await page.mouse.up();await step(2);input.push({step:stepNo,click:[x,y]})}
 const held=new Set();
 async function keys(list){for(const k of [...held])if(!list.includes(k)){await page.keyboard.up(k);held.delete(k)}for(const k of list)if(!held.has(k)){await page.keyboard.down(k);held.add(k)}input.push({step:stepNo,keys:list})}
 async function shot(name){await page.screenshot({path:path.join(out,name+'.png')})}
 async function close(){try{await browser.close()}finally{await new Promise(r=>server.close(r))}}
 return {page,browser,meta,external,errors,requests,input,hits,step,click,keys,shot,close,get state(){return latest},get stepNo(){return stepNo}};
}
module.exports={create,ROOT,parse};
if(require.main===module)(async()=>{const h=await create();try{await h.step(150);await h.shot('menu');console.log(JSON.stringify({meta:h.meta,state:h.state,errors:h.errors,external:h.external}))}finally{await h.close()}})().catch(e=>{console.error(e);process.exit(1)});
