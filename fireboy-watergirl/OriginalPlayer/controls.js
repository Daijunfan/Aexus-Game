"use strict";
window.temple = {
  shield: false,
  setShield(on) {
    this.shield = !!on;
    return this.player ? this.player.templeShield?.(this.shield) : this.shield;
  },
  unlock() {
    if (this.player) return this.player.templeUnlock();
    const game = window.templeGame;
    if (!game?.progress) return 0;
    localStorage.setItem("unlocked-" + game.gameConfig.id, "1");
    game.config.devUnlock = true;
    game.config.devSkipTutorial = true;
    game.progress.process();
    const t = game.currentTemple;
    if (game.state.current === "levelMenu" && t) game.state.start("levelMenu", true, false, t);
    return game.progress.get("temples").reduce((sum,t) => sum+t.levels.length,0);
  },
  status() {
    if (this.player) return this.player.templeStatus?.();
    const g = window.templeGame;
    if (!g) return null;
    const level = g.state.getCurrentState();
    const scene = ({menu:"title",singleMenu:"title",multiMenu:"title",levelMenu:"map"})[g.state.current] || g.state.current;
    const result = {scene, shield:this.shield, state:g.state.current};
    if (level?.pers1?.body && level?.pers2?.body) result.xy=[level.pers1.body.x,level.pers1.body.y,level.pers2.body.x,level.pers2.body.y];
    if(g.progress?.get("temples")) {
      const rooms=g.progress.get("temples").flatMap(t=>t.levels);
      result.total=rooms.length;
      result.unlocked=rooms.filter(room=>!room.locked && !room.softLocked && room.state>=1).length;
    }
    return result;
  }
};
(() => {
  const keys=[["ArrowLeft",37],["ArrowRight",39],["ArrowUp",38],["a",65],["d",68],["w",87]];
  const physical=new Set();
  let pads=0;
  function key(target,entry,down){
    const [k,num]=entry, code=num>=65?"Key"+k.toUpperCase():k;
    target.dispatchEvent(new KeyboardEvent(down?"keydown":"keyup",{key:k,code,keyCode:num,which:num,bubbles:true,composed:true,cancelable:true}));
  }
  for(const type of ["keydown","keyup"])window.addEventListener(type,e=>{
    if(!e.isTrusted)return;
    const i=keys.findIndex(k=>k[1]===e.keyCode);
    if(i<0)return;
    if(type==="keydown")physical.add(i);else physical.delete(i);
    if(type==="keyup" && pads & (1<<i))e.stopImmediatePropagation();
  },true);
  temple.pads=mask=>{
    const target=temple.player || window;
    keys.forEach((k,i)=>{if(((mask^pads)&(1<<i)) && !physical.has(i))key(target,k,!!(mask&(1<<i)))});
    pads=mask;
  };
  temple.release=()=>{temple.pads(0);for(const i of physical)key(temple.player||window,keys[i],false);physical.clear()};
  window.addEventListener("blur",temple.release);
})();
