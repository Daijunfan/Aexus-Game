"use strict";
const profiles = {
  contra: { lives:[50,51], gun:170, shield:176, level:48, guns:{M:1,F:2,S:3,L:4} },
  "super-c": { lives:[83,84], gun:184, shield:212, level:80, guns:{M:1,S:2,L:3,F:4} },
  "contra-force": { lives:[179,180,181,182], shield:1992, level:117 }
};

function createCartridge(id, bytes, draw, sound) {
  const nes = new jsnes.NES({onFrame:draw, onAudioSample:sound || (()=>{}), emulateSound:!!sound});
  nes.loadROM(Array.from(bytes, b => String.fromCharCode(b)).join(""));
  const p = profiles[id], force = id === "contra-force";
  let ram=nes.cpu.mem, checkpoints=[];
  const state = {life:false, shield:false, gun:"", frames:0};
  function refresh() {
    if (state.life) for (const a of p.lives) ram[a]=force ? 30 : 29;
    if (state.gun && p.guns) for(let i=0;i<2;i++) ram[p.gun+i]=p.guns[state.gun];
    if (state.shield) {
      if(force) for(let i=0;i<2;i++)ram[p.shield+i]=80+(state.frames>>2&7);
      else for(let i=0;i<2;i++) ram[p.shield+i]=64+(state.frames>>2&7);
    }
  }
  function frame(){refresh();nes.frame();state.frames++;refresh();}
  function command(k,v) {
    if(k==="life" || k==="shield") {
      state[k]=!!v;
      if(k==="shield"&&!v){ram[p.shield]=0;ram[p.shield+1]=0;}
    } else if(k==="gun" && p.guns && (v===""||v in p.guns)) state.gun=v;
    else if(k==="stock"){for(const a of p.lives)ram[a]=force?30:29;}
    else if(k==="stage") {
      if(!Number.isInteger(v)||v<1||v>(force?5:8))return false;
      ram[p.level]=v-1;
      if(id==="contra"){const lives=p.lives.map(a=>ram[a]),weapons=[ram[p.gun],ram[p.gun+1]];
        const started=ram[0x18]===5&&ram[0x1c]===0;
        const seed=structuredClone(checkpoints[ram[34]===1?1:0]);
        nes.cpu.fromJSON(seed.cpu);nes.mmap.fromJSON(seed.mmap);nes.ppu.fromJSON(seed.ppu);
        ram=nes.cpu.mem;ram[p.level]=v-1;
        if(started)for(let i=0;i<2;i++){ram[p.lives[i]]=lives[i];ram[p.gun+i]=weapons[i];}}
      if(id==="super-c"){ram[0x18]=3;ram[0x1f]=0;ram[0x39]=0;ram[0x3b]=0;}
      if(force){
        if(ram[0x44]!==4 && checkpoints[0]){
          const seed=structuredClone(checkpoints[0]);nes.cpu.fromJSON(seed.cpu);nes.mmap.fromJSON(seed.mmap);nes.ppu.fromJSON(seed.ppu);ram=nes.cpu.mem;ram[p.level]=v-1;
        }
        ram[0x20]=3;ram[0x44]=2;
        for(const a of [0xbd,0x359,0x341,0x21,0x22,0x76,0x343,0x74,0x53c,0x53d,0x53e,0x53f])ram[a]=0;
      }
    } else return false;
    refresh();return true;
  }
  return {nes,p,state,frame,command,get ram(){return ram;},setCheckpoints(v){checkpoints=v;}};
}

async function runNES(id, bytes) {
  const canvas=document.createElement("canvas");canvas.id="nes";canvas.width=256;canvas.height=240;stage.replaceChildren(canvas);
  const ctx=canvas.getContext("2d",{alpha:false}), img=ctx.createImageData(256,240),pixels=new Uint32Array(img.data.buffer);
  let audio=null, muted=!!(window.rgSilent||window.rgStartMuted), read=0,write=0;
  const samples=[new Float32Array(16384),new Float32Array(16384)];
  function audioStart(){
    if(window.rgSilent||muted)return;
    if(!audio){
      audio=new AudioContext({sampleRate:44100});const out=audio.createScriptProcessor(1024,0,2);
      out.onaudioprocess=e=>{for(let i=0;i<1024;i++){const ok=read!==write;for(let j=0;j<2;j++)e.outputBuffer.getChannelData(j)[i]=!muted&&ok?samples[j][read]:0;if(ok)read=(read+1)&16383;}};out.connect(audio.destination);
    }
    if(audio.state==="suspended")audio.resume().catch(()=>{});
  }
  const cart=createCartridge(id,bytes,a=>{for(let i=0;i<a.length;i++)pixels[i]=0xff000000|a[i];ctx.putImageData(img,0,0);},window.rgSilent?null:(l,r)=>{if(audio&&!muted){samples[0][write]=l;samples[1][write]=r;write=(write+1)&16383;if(write===read)read=(read+1)&16383;}});
  if(id==="contra"||id==="contra-force"){
    const names=id==="contra"?["contra-1","contra-2"]:["force"];
    const seeds=await Promise.all(names.map(async n=>{
      const response=await fetch("trainers/"+n+".gz");
      return new Response(response.body.pipeThrough(new DecompressionStream("gzip"))).json();
    }));
    cart.setCheckpoints(seeds);
  }
  const bindings=[{KeyJ:1,KeyK:0,KeyW:4,KeyS:5,KeyA:6,KeyD:7,Enter:3,Tab:2},{Slash:1,Period:0,ArrowUp:4,ArrowDown:5,ArrowLeft:6,ArrowRight:7,Backspace:3,ShiftRight:2}];
  const keys=new Set(),pads=[0,0],last=[0,0],buttons=[6,7,4,5,0,1,3,2];
  function sync(){
    for(let p=0;p<2;p++){
      let mask=0;for(const [k,b] of Object.entries(bindings[p]))if(keys.has(k))mask|=1<<b;
      buttons.forEach((b,i)=>{if(pads[p]&(1<<i))mask|=1<<b;});
      for(let i=0;i<8;i++)if((last[p]^mask)&(1<<i))cart.nes[mask&(1<<i)?"buttonDown":"buttonUp"](p+1,i);
      last[p]=mask;
    }
  }
  for(const t of ["keydown","keyup"])window.addEventListener(t,e=>{if(e.metaKey||!bindings.some(b=>e.code in b))return;e.preventDefault();if(t==="keydown"){keys.add(e.code);audioStart();}else keys.delete(e.code);sync();});
  window.rgInput={setController(p,m){if(p===0||p===1){pads[p]=m;sync();if(m)audioStart();}},setFocus(v){if(!v){keys.clear();pads.fill(0);sync();}}};
  let previous=0,remain=0;
  function tick(time){remain+=Math.min(100,previous?time-previous:17);previous=time;while(remain>=1000/60.0988){cart.frame();remain-=1000/60.0988;}requestAnimationFrame(tick);}
  requestAnimationFrame(tick);
  return {canvas,cart,command:cart.command, frames:()=>cart.state.frames,setMuted(v){muted=!!v||!!window.rgSilent;window.rgAudioBridge?.setMuted(muted);if(!muted)audioStart();}, inputState:()=>last.slice()};
}
if(typeof module!=="undefined")module.exports={createCartridge};
