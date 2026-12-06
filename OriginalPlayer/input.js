"use strict";
(() => {
 const physical=new Set(),active=new Set(),synthetic=new WeakSet();let masks=[0,0],focused=true;
 const keys={ArrowLeft:["ArrowLeft",37],ArrowRight:["ArrowRight",39],ArrowUp:["ArrowUp",38],ArrowDown:["ArrowDown",40],
  KeyA:["a",65],KeyD:["d",68],KeyW:["w",87],KeyS:["s",83],KeyQ:["q",81],KeyE:["e",69],KeyP:["p",80],
  Enter:["Enter",13],Space:[" ",32],Slash:["/",191],Comma:[",",188],Period:[".",190]};
 function layout(){
  const f="Slash";
  return {KeyW:"ArrowUp",KeyS:"ArrowDown",KeyA:"ArrowLeft",KeyD:"ArrowRight",KeyF:f,Space:f,KeyQ:"Comma",KeyE:"Period",
   ArrowUp:"KeyW",ArrowDown:"KeyS",ArrowLeft:"KeyA",ArrowRight:"KeyD",Enter:"Space",Numpad0:"Space",BracketLeft:"KeyQ",Numpad1:"KeyQ",BracketRight:"KeyE",Numpad2:"KeyE",KeyP:"KeyP"};
 }
 function emit(code,down){
  const el=window.duoHost?.player;if(!el)return;const [key,n]=keys[code],ev=new KeyboardEvent(down?"keydown":"keyup",{key,code,keyCode:n,which:n,bubbles:true,composed:true,cancelable:true});
  synthetic.add(ev);el.dispatchEvent(ev);
 }
 function sync(){
  const map=layout(),wanted=new Set();
  if(window.duoHost?.edition==="fombies"){
   const rows=[["KeyA","KeyD","KeyW","KeyS","KeyF","KeyQ","KeyE"],["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","Enter","BracketLeft","BracketRight"]];
   const bits=rows.map((keys,i)=>!focused?0:keys.reduce((v,k,j)=>v|(physical.has(k)?1<<j:0),masks[i]));
   if(focused && physical.has("Space"))bits[0]|=16;
   if(focused && physical.has("Numpad0"))bits[1]|=16;
   if(focused && physical.has("Numpad1"))bits[1]|=32;
   if(focused && physical.has("Numpad2"))bits[1]|=64;
   window.duoHost.player?.ruffle().callExternalInterface("harborInput",bits[0],bits[1]);
   const pause=(focused && (physical.has("KeyP")||masks.some(m=>m&128)));
   if(pause!==active.has("KeyP")){emit("KeyP",pause);if(pause)active.add("KeyP");else active.delete("KeyP")}
   return;
  }
  if(focused){for(const k of physical)if(map[k])wanted.add(map[k]);
   const pads=[["KeyA","KeyD","KeyW","KeyS","KeyF","KeyQ","KeyE","KeyP"],["ArrowLeft","ArrowRight","ArrowUp","ArrowDown","Enter","BracketLeft","BracketRight","KeyP"]];
   masks.forEach((m,i)=>pads[i].forEach((k,b)=>{if(m&(1<<b))wanted.add(map[k])}));}
  for(const k of [...active])if(!wanted.has(k)){emit(k,false);active.delete(k)}
  for(const k of wanted)if(!active.has(k)){emit(k,true);active.add(k)}
 }
 function reset(){physical.clear();masks=[0,0];sync()}
 for(const kind of ["keydown","keyup"])window.addEventListener(kind,e=>{
  if(synthetic.has(e)||e.metaKey||e.ctrlKey||e.altKey||!(e.code in layout()))return;
  e.preventDefault();e.stopImmediatePropagation();if(!focused)return;
  if(kind==="keydown")physical.add(e.code);else physical.delete(e.code);sync();
 },true);
 window.addEventListener("blur",reset);document.addEventListener("visibilitychange",()=>{if(document.hidden)reset()});
 window.duoInput={setFocus(v){focused=!!v;reset()},setControllers(a,b){masks=[a|0,b|0];sync()},state(){return [...active].sort()}};
})();
