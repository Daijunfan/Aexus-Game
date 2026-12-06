// Used only by the headless native self-test. Invoke the original menu callbacks.
window.nativeCheck = async function(edition) {
  const sleep = ms => new Promise(ok => setTimeout(ok,ms));
  const wait = async test => {
    const deadline=Date.now()+18000;
    while(Date.now()<deadline){if(test())return;await sleep(80)}
    throw Error("Timed out in " + JSON.stringify(temple.status()));
  };
  try {
    await wait(()=>temple.status()?.scene==="title");
    const nodes=temple.unlock();
    if(edition<5)temple.player.templeChoose(-1);
    else{
      const g=templeGame,t=g.progress.get("temples").find(t=>t.id==="forest") || g.progress.get("temples")[0];
      g.state.getCurrentState().startTemple(t);
    }
    await wait(()=>temple.status()?.scene==="map");
    if(edition<5){
      await sleep(500);temple.player.templeChoose(edition===4?1:0);
    }else{
      const g=templeGame,cur=g.state.getCurrentState();
      await wait(()=>cur.startLevel || cur.buttons?.startLevel);
      const target=cur.startLevel?cur:cur.buttons,t=g.currentTemple||cur.templeData;
      target.startLevel({data:t.levels.find(r=>r.id===1)||t.levels[0]});
    }
    await wait(()=>temple.status()?.xy?.every(Number.isFinite));
    if(edition>=5)await wait(()=>templeGame.level?.levelStarted && !templeGame.physics.box2d.paused);
    await sleep(600);const before=temple.status().xy;
    temple.pads((edition===4?1:2)|16);await sleep(550);temple.pads(0);
    const after=temple.status().xy;
    if(![0,2].every(i=>Math.abs(before[i]-after[i])>0.015))throw Error("Stationary characters "+JSON.stringify([before,after]));
    temple.setShield(true);if(!temple.status().shield)throw Error("Shield was not applied");
    temple.setShield(false);
    window.nativeResult={title:true,map:true,level:true,nodes,before,after};
  }catch(e){window.nativeResult={error:String(e)}}
};
