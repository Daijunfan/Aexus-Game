"use strict";
window.RufflePlayer=window.RufflePlayer||{};
window.RufflePlayer.config={
 publicPath:"./player/",autoplay:"on",unmuteOverlay:"hidden",splashScreen:false,polyfills:false,
 allowScriptAccess:true,allowNetworking:"all",openUrlMode:"deny",contextMenu:"off",
 letterbox:"on",quality:"high",backgroundColor:"#0e1820",preferredRenderer:"wgpu-webgl",backgroundExecutionMode:"none",
 urlRewriteRules:[[/^https?:\/\/server\.cpmstar\.com\/.*$/,new URL("./empty.swf",location.href).href]]
};
window.duoDiagnostics=[];
for(const method of ["log","error"]){
 const send=console[method].bind(console);
 console[method]=(...args)=>{
   if(method==="error" || /%cERROR%c/.test(String(args[0])))window.duoDiagnostics.push(String(args[0]));
   send(...args);
 };
}
window.addEventListener("error",e=>window.duoDiagnostics.push(e.message));
window.addEventListener("unhandledrejection",e=>window.duoDiagnostics.push(String(e.reason)));
window.addEventListener("DOMContentLoaded",async()=>{
 const edition=new URLSearchParams(location.search).get("edition")==="fombies"?"fombies":"boxhead";
 const host=window.duoHost={edition,ready:false,traces:[],loadCount:0};
 try{
  const player=window.RufflePlayer.newest().createPlayer();
  player.tabIndex=0;document.getElementById("stage").appendChild(player);
  const api=player.ruffle();let muted=!!(window.duoSilent||window.duoStartMuted);
  function setMuted(v){muted=!!(v||window.duoSilent);api.volume=muted?0:1;return muted}
  Object.assign(host,{player,setMuted,flags:n=>api.callExternalInterface("harborFlags",n),
    room:n=>api.callExternalInterface("harborRoom",n),state:()=>api.callExternalInterface("harborState")});
  setMuted(muted);host.loadCount++;
  await api.load({url:"./editions/"+edition+"/live.swf",allowScriptAccess:true});
  let pendingRoom=edition==="boxhead"?0:null,pendingFlags=0;
  host.selectRoom=n=>{pendingRoom=n};
  host.setFlags=n=>{pendingFlags=n};
  function deliver(){
   if(pendingFlags!==null && host.flags(pendingFlags)===pendingFlags)pendingFlags=null;
   if(pendingRoom!==null && host.room(pendingRoom)===true)pendingRoom=null;
   requestAnimationFrame(deliver);
  }
  requestAnimationFrame(deliver);
  setMuted(muted);player.focus();host.ready=true;
 }catch(e){host.error=String(e);document.getElementById("stage").textContent="无法载入游戏 · "+host.error}
});
