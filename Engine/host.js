"use strict";
window.RufflePlayer={config:{publicPath:"./player/",autoplay:"on",unmuteOverlay:"hidden",splashScreen:false,polyfills:false,openUrlMode:"deny",allowScriptAccess:true,contextMenu:"off",letterbox:"on",preferredRenderer:new URLSearchParams(location.search).get("game")==="commando-2"?"wgpu-webgl":"canvas",backgroundExecutionMode:window.rgSilent?"mainThread":"none",forceScale:true,scale:"showAll",quality:"high",logLevel:"error"}};
if(window.rgSilent){
  const context=HTMLCanvasElement.prototype.getContext;
  HTMLCanvasElement.prototype.getContext=function(type,options,...args){
    if(type==="webgl" || type==="webgl2")options=Object.assign({},options,{preserveDrawingBuffer:true});
    return context.call(this,type,options,...args);
  };
}
const stage=document.getElementById("stage");
async function binary(path){const r=await fetch(path);if(!r.ok)throw Error(path+" "+r.status);return new Uint8Array(await r.arrayBuffer());}
async function mountMovie(original,trainer,id){
  let body=original.subarray(8);
  if(original[0]===67)body=new Uint8Array(await new Response(new Blob([body]).stream().pipeThrough(new DecompressionStream("deflate"))).arrayBuffer());
  if(id==="brutal-2"){
    const slots=await(await fetch("trainers/ammo.json")).json();
    for(const x of slots.changes){
      if(!x.before.every((v,i)=>body[x.offset+i]===v))throw Error("弹药字段版本不符");
      body.set(x.after,x.offset);
    }
  }
  const view=new DataView(body.buffer,body.byteOffset,body.byteLength);
  let offset=Math.ceil(((body[0]>>3)*4+5)/8)+4;
  while(offset<body.length){
    const h=view.getUint16(offset,true);if((h>>6)===1)break;
    const n=h&63;offset+=n===63?6+view.getUint32(offset+2,true):2+n;
  }
  if(offset>=body.length)throw Error("缺少原版时间轴");
  const movie=new Uint8Array(8+body.length+trainer.length);
  movie.set(original.slice(0,8));movie[0]=70; movie[3]=Math.max(movie[3],8);
  new DataView(movie.buffer).setUint32(4,movie.length,true);
  movie.set(body.subarray(0,offset),8);movie.set(trainer,8+offset);movie.set(body.subarray(offset),8+offset+trainer.length);
  return movie;
}
const flashKeys={brutal:["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","KeyZ","KeyX","Enter",""],"brutal-2":["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","KeyA","KeyS","Enter","KeyD"],rampage:["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","ControlLeft","Space","Enter","ShiftLeft"],"rampage-2":["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","KeyA","KeyS","Enter","KeyD"],commando:["KeyA","KeyD","KeyW","KeyS","","Space","Enter",""],"commando-2":["KeyA","KeyD","KeyW","KeyS","","KeyE","Enter","KeyQ"]};
async function runFlash(id,bytes,avm){
  const movie=await mountMovie(bytes,await binary("trainers/"+avm+".bin"),id);
  const player=window.RufflePlayer.newest().createPlayer();stage.replaceChildren(player);
  const api=player.ruffle();let previous=0,frames=0;
  if(window.rgSilent||window.rgStartMuted)api.volume=0;
  await api.load({data:movie,swfFileName:id+".swf",allowScriptAccess:true});
  if(window.rgSilent||window.rgStartMuted)api.volume=0;
  function count(){frames++;requestAnimationFrame(count);}requestAnimationFrame(count);
  const canvas=player.shadowRoot.querySelector("canvas");
  const mouseGame=id.startsWith("commando");
  let aimX=.62, aimY=.53, firing=false;
  function pointer(press,dx=0,dy=0){
    const bounds=canvas.getBoundingClientRect();
    aimX=Math.max(.005,Math.min(.995,aimX+dx));aimY=Math.max(.005,Math.min(.995,aimY+dy));
    const options={bubbles:true,composed:true,isPrimary:true,pointerType:"mouse",pointerId:1,
      clientX:bounds.left+bounds.width*aimX,clientY:bounds.top+bounds.height*aimY,buttons:press?1:0};
    canvas.dispatchEvent(new PointerEvent("pointermove",{...options,button:-1}));
    if(press!==firing)canvas.dispatchEvent(new PointerEvent(press?"pointerdown":"pointerup",{...options,button:0}));
    firing=press;
  }
  window.rgInput={aim(x,y){if(mouseGame)pointer(firing,x*.014,-y*.014);},setController(p,m){if(p!==0)return;
    if(mouseGame && !!(m&(16|1024))!==firing)pointer(!!(m&(16|1024)));
    flashKeys[id].forEach((code,i)=>{if(!code||!((m^previous)&(1<<i)))return;const down=!!(m&(1<<i));
      const key=code.startsWith("Key")?code.slice(3).toLowerCase():code;
      const keyCode={ArrowLeft:37,ArrowRight:39,ArrowUp:38,ArrowDown:40,Enter:13,Space:32,ShiftLeft:16,ControlLeft:17}[code]||code.charCodeAt(3);
      player.dispatchEvent(new KeyboardEvent(down?"keydown":"keyup",{key,code,keyCode,which:keyCode,bubbles:true,composed:true}));});
    previous=m;},setFocus(v){if(!v)this.setController(0,0);}};
  player.focus();
  const call=(name,...args)=>api.callExternalInterface(name,...args);
  const boot=performance.now();
  while(performance.now()-boot<10000){
    try{if(typeof call("rgState")==="string" && call("rgControl",id,"stage",1)===true)break;}catch{}
    await new Promise(resolve=>setTimeout(resolve,60));
  }
  return {player,canvas,audit:k=>call("rgAudit",k),frames:()=>frames,command:(k,v)=>call("rgControl",id,k,v),gameState:()=>call("rgState"),setMuted:v=>{api.volume=(v||window.rgSilent)?0:1;window.rgAudioBridge?.setMuted(!!v);}};
}
window.addEventListener("DOMContentLoaded",async()=>{
  const host=window.rgHost={ready:false,session:Math.random().toString(36).slice(2)};
  try{
    const id=new URLSearchParams(location.search).get("game"),catalog=await(await fetch("catalog.json")).json(),g=catalog.find(e=>e.id===id);
    const bytes=await binary("games/"+id+"."+g.engine);
    Object.assign(host,g.engine==="nes"?await runNES(id,bytes):await runFlash(id,bytes,g.avm));
    host.ready=true;
  }catch(e){host.error=String(e?.stack||e);stage.textContent="无法载入游戏 · "+e;}
});
