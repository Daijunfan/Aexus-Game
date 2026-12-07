"use strict";
const args=new URLSearchParams(location.search);
const edition=args.get("edition");
window.RufflePlayer={config:{publicPath:"./player/",autoplay:"on",unmuteOverlay:"hidden",splashScreen:false,polyfills:false,allowScriptAccess:true,allowNetworking:"all",openUrlMode:"deny",contextMenu:"off",letterbox:"on",quality:"high",preferredRenderer:"wgpu-webgl",logLevel:"warn"}};
addEventListener("DOMContentLoaded",async()=>{
  if(!/^[1-4]$/.test(edition))throw Error("Unknown temple");
  const player=temple.player=RufflePlayer.newest().createPlayer();
  document.querySelector("main").append(player);
  const api=player.ruffle();
  api.volume=(window.templeSilent || args.has("test"))?0:1;
  await api.load({url:"editions/"+edition+"/local.swf",parameters:{edition,test:args.has("test")?"1":"0"}});
  player.tabIndex=0;player.focus();
});
