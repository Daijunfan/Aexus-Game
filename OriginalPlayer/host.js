"use strict";
window.RufflePlayer = window.RufflePlayer || {};
window.RufflePlayer.config = {
 publicPath:"./player/", autoplay:"on", unmuteOverlay:"hidden", splashScreen:false,
 polyfills:false, allowScriptAccess:false, allowNetworking:"internal",
 openUrlMode:"deny", contextMenu:"off", letterbox:"on", quality:"best",
 backgroundColor:"#111015", preferredRenderer:"canvas",
 backgroundExecutionMode:window.dadSilent?"mainThread":"none"
};
window.addEventListener("DOMContentLoaded",async()=>{
 const stage=document.getElementById("stage");
 const mode=new URLSearchParams(location.search).get("mode")||"original";
 const host=window.dadHost={mode,ready:false};
 try{
  if(!["original","god"].includes(mode))throw Error("未知模式");
  const automatic=new URLSearchParams(location.search).get("manual")!=="1";
  const curtain=document.getElementById("curtain");
  if(!automatic)curtain.remove();
  const source="./"+mode+".swf";
  const player=window.RufflePlayer.newest().createPlayer();player.tabIndex=0;
  stage.appendChild(player);const api=player.ruffle();
  let muted=Boolean(window.dadSilent||window.dadStartMuted);
  function setMuted(value){muted=Boolean(value||window.dadSilent);api.volume=muted?0:1;return muted}
  Object.assign(host,{player,source,setMuted,mute(){return setMuted(!muted)},
    restart(){location.reload()},suspend(){api.suspend();host.paused=true},resume(){api.resume();host.paused=false},pause(){if(api.isPlaying)api.suspend();else api.resume();host.paused=!api.isPlaying;return host.paused},
    key(key,down=true){
     const code=key.length===1?"Key"+key.toUpperCase():key;
     const keyCode={ArrowLeft:37,ArrowUp:38,ArrowRight:39,ArrowDown:40,Enter:13}[key]||key.toUpperCase().charCodeAt(0);
     player.focus();player.dispatchEvent(new KeyboardEvent(down?"keydown":"keyup",{key,code,keyCode,which:keyCode,bubbles:true,composed:true,cancelable:true}));
    }
  });
  player.addEventListener("loadedmetadata",()=>setMuted(muted),{once:true});
  setMuted(muted);await api.load({url:source});setMuted(muted);player.focus();host.ready=true;
  if(automatic){
   const sample=document.createElement("canvas");sample.width=640;sample.height=480;
   const ctx=sample.getContext("2d",{willReadFrequently:true});let held=false,last=0;
   function boot(){
    if(host.started)return;
    const canvas=player.shadowRoot?.querySelector("canvas");
    if(canvas?.width){
     ctx.drawImage(canvas,0,0,640,480);const p=ctx.getImageData(20,10,1,1).data,q=ctx.getImageData(20,95,1,1).data;
     if(p[0]>190&&p[1]<75&&p[2]<100&&q[0]>180&&q[1]>180&&q[2]<100){
      if(held)host.key("a",false);host.started=true;curtain.remove();return;
     }
    }
    const now=performance.now();
    if(now-last>180){held=!held;host.key("a",held);last=now}
    requestAnimationFrame(boot);
   }
   requestAnimationFrame(boot);
  }
 }catch(error){document.getElementById("curtain")?.remove();host.error=String(error);stage.textContent="无法载入游戏 · "+host.error;stage.id="error"}
});
