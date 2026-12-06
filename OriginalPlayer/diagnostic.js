(function installPump(){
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
})();
Object.defineProperties(document,{hidden:{get:()=>false},visibilityState:{get:()=>"visible"}});
Object.defineProperty(window,"devicePixelRatio",{get:()=>1});
window.dadDisplayTick=()=>{if(window.dadHost?.player?.ruffle().metadata){if(!window.dadClockStarted){window.audit.start();window.dadClockStarted=true}window.audit.step(3)}};
