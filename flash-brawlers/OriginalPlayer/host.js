"use strict";
const params = new URLSearchParams(location.search);
const id = params.get("game");
const silent = params.has("silent");
const diagnostic = params.has("audit");
window.RufflePlayer = {config: {
  publicPath:"./player/", autoplay:"on", splashScreen:false, unmuteOverlay:"hidden", polyfills:false,
  allowScriptAccess:true, openUrlMode:"deny", allowNetworking:"all", contextMenu:"off",
  backgroundExecutionMode:"mainThread", preferredRenderer:"canvas", letterbox:"on", logLevel:"warn",
  gamepadButtonMapping:{}, warnOnUnsupportedContent:false
}};
const host = window.brawler = {ready:false, loads:0, id, log:[], keys:new Map(), owners:new Map()};
const notify = (kind, data) => window.webkit?.messageHandlers?.brawler?.postMessage({kind,data});
async function movie(folder) {
  const [swf, edits] = await Promise.all([fetch(folder+"original.swf").then(x=>x.arrayBuffer()),fetch(folder+"bridge.json").then(x=>x.json())]);
  const bytes = new Uint8Array(swf);
  const body = bytes[0] === 67 ? new Uint8Array(await new Response(new Blob([bytes.subarray(8)]).stream().pipeThrough(new DecompressionStream("deflate"))).arrayBuffer()) : bytes.subarray(8);
  const tail = [];
  let end = 0;
  for(const [offset,count,b64] of edits) {
    if(offset < end || offset+count > body.length) throw Error("桥接数据与原片不匹配");
    tail.push(body.subarray(end,offset),Uint8Array.from(atob(b64),c=>c.charCodeAt(0)));
    end=offset+count;
  }
  tail.push(body.subarray(end));
  const out=new Uint8Array(8+tail.reduce((n,part)=>n+part.length,0));
  out.set([70,87,83,bytes[3]]);
  new DataView(out.buffer).setUint32(4,out.length,true);
  let at=8; for(const part of tail){out.set(part,at);at+=part.length;}
  return out;
}
const duel = ["wing","bvn"].includes(id);
const shooter = ["cf4","cf5"].includes(id);
const a1 = ["KeyW","KeyS","KeyA","KeyD","KeyJ","KeyK","KeyL","KeyU","KeyI","KeyO"];
const a2 = ["ArrowUp","ArrowDown","ArrowLeft","ArrowRight","Numpad1","Numpad2","Numpad3","Numpad4","Numpad5","Numpad6"];
const target = duel ? a1 : shooter ? ["KeyW","KeyS","KeyA","KeyD","Fire","KeyR","Space","Digit1","Digit2","Digit4"] : ["KeyW","KeyS","KeyA","KeyD","KeyB","KeyN","KeyM","Space","KeyI","KeyO"];
const physical = new Map(a1.map((c,i)=>[c,target[i]]));
for(let i=0;i<a2.length;i++) physical.set(a2[i],duel?a2[i]:null);
for(const c of new Set(target)){if(c!=="Fire"&&!physical.has(c))physical.set(c,c);}
const synthetic=new WeakSet();
function dispatch(code,down){
  if(code==="Fire"){host.pointer(down?"pointerdown":"pointerup");return;}
  let key=code, n=0, location=0;
  if(/^F[0-9]+$/.test(code)){n=111+Number(code.slice(1));} else if(code.startsWith("Key")) {key=code.slice(3).toLowerCase();n=key.toUpperCase().charCodeAt(0);}
  else if(code.startsWith("Numpad")) {key=code.slice(6);n=96+Number(key);location=3;}
  else if(code.startsWith("Digit")) {key=code.slice(5);n=48+Number(key);}
  else {n={ArrowLeft:37,ArrowUp:38,ArrowRight:39,ArrowDown:40,Space:32,Enter:13,Escape:27}[code];if(code==="Space")key=" ";}
  const event=new KeyboardEvent(down?"keydown":"keyup",{key,code,location,keyCode:n,which:n,bubbles:true,cancelable:true,composed:true});
  synthetic.add(event);host.player.dispatchEvent(event);
}
host.hold=(owner,code,down)=>{
  if(down){
    if(!code || host.owners.has(owner))return;
    host.owners.set(owner,code);const count=host.keys.get(code)||0;
    host.keys.set(code,count+1);if(!count)dispatch(code,true);
  } else {
    code=host.owners.get(owner); if(!code)return;
    host.owners.delete(owner);const count=host.keys.get(code)-1;
    if(count)host.keys.set(code,count);else{host.keys.delete(code);dispatch(code,false);}
  }
};
for(const type of ["keydown","keyup"]) window.addEventListener(type,e=>{
  if(synthetic.has(e)||!host.ready||e.metaKey||e.ctrlKey||!physical.has(e.code))return;
  e.preventDefault();e.stopImmediatePropagation();host.hold("kbd/"+e.code,physical.get(e.code),type==="keydown");
},true);
host.release=prefix=>{for(const key of [...host.owners.keys()])if(key.startsWith(prefix||""))host.hold(key,null,false);};
window.addEventListener("blur",()=>host.release());
host.pad=(slot,control,down)=>{
  if(slot===2&&!duel)return;
  host.hold("pad"+slot+"/"+control,(slot===1?target:a2)[control],down);
};
host.aim={x:.65,y:.50};
host.pointer=type=>{
  if(!host.player)return;
  const el=host.player.shadowRoot?.querySelector("canvas")||host.player;
  const rect=el.getBoundingClientRect();
  const event=new PointerEvent(type,{pointerId:1,pointerType:"mouse",isPrimary:true,button:type==="pointermove"?-1:0,buttons:type==="pointerdown"?1:0,clientX:rect.x+rect.width*host.aim.x,clientY:rect.y+rect.height*host.aim.y,bubbles:true,composed:true,cancelable:true});
  el.dispatchEvent(event);
};
window.addEventListener("pointermove",e=>{if(e.isTrusted && innerWidth && innerHeight)host.aim={x:e.clientX/innerWidth,y:e.clientY/innerHeight};});
host.stick=(x,y)=>{if(shooter&&Math.hypot(x,y)>.15){host.aim={x:.5+x*.45,y:.5-y*.45};host.pointer("pointermove");}};
let legacyState, ack, proofReply;
host.proof=(first=false)=>id!=="cf2"?host.api.callExternalInterface("fbVerify",first):new Promise((resolve,reject)=>{
 const timer=setTimeout(()=>reject(Error("诊断无响应")),1500);
 proofReply=s=>{clearTimeout(timer);resolve(s);};
 dispatch("F11",true);dispatch("F11",false);
});
async function command6(code,result) {
  if(ack)throw Error("上一条指令仍在执行");
  const done=new Promise((resolve,reject)=>{const timer=setTimeout(()=>{ack=null;reject(Error("原片未确认指令"));},1000);ack=()=>{clearTimeout(timer);ack=null;resolve(result);};});
  dispatch("F"+code,true);dispatch("F"+code,false);
  return done;
}
host.state=()=>id==="cf2"?legacyState:host.api.callExternalInterface("fbState");
host.flag=(k,v)=>id==="cf2"?command6(1+["hp1","meter1","ko1"].indexOf(k)*2+(v?0:1),v):host.api.callExternalInterface("fbSet",k,v);
host.stage=(n,dual=false)=>id==="cf2"?command6(7+n,true):host.api.callExternalInterface("fbStage",n,dual);
window.addEventListener("DOMContentLoaded",async()=>{
 try {
  if(!["cf2","cf3","cf4","cf5","bvn","wing"].includes(id))throw Error("未知游戏");
  const folder=new URL("movies/"+id+"/",location.href).href;
  const player=window.RufflePlayer.newest().createPlayer();
  host.player=player;player.tabIndex=0;document.querySelector("main").append(player);
  const api=host.api=player.ruffle();api.volume=silent?0:1;
  host.loads++; await api.load({data:await movie(folder),swfFileName:folder+"original.swf",base:folder,parameters:{brawlerAudit:diagnostic?"1":"0"}});
  api.volume=silent?0:1;
  api.traceObserver=s=>{s=String(s);if(s.startsWith("FB6STATE|")){legacyState=s.slice(9);return;}if(s.startsWith("FB6PROOF|")){proofReply?.(s.slice(9));return;}if(s.startsWith("FB6ACK|")){ack?.();return;}if(diagnostic){host.log.push(s);if(host.log.length>30)host.log.shift();}};
  player.focus();
  let tries=0;
  const wait=setInterval(()=>{
    if(typeof host.state()==="string"){
      clearInterval(wait);host.ready=true;
      if(!diagnostic&&!params.has("original"))Promise.resolve(host.stage(0,false)).then(()=>notify("ready",id)).catch(e=>notify("error",String(e)));
      else notify("ready",id);
    }
    else if(++tries>400){clearInterval(wait);host.error="战斗桥接未就绪";notify("error",host.error);}
  },50);
 }catch(e){host.error=String(e);document.querySelector("#error").textContent=host.error;notify("error",host.error);}
});
