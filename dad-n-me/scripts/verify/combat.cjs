'use strict';
const {create,ROOT}=require('./harness.cjs');
const fs=require('node:fs'),path=require('node:path');
const mode=process.argv.includes('--original')?'original':'god';
const outIndex=process.argv.indexOf('--out');
const out=outIndex>=0 ? path.resolve(process.argv[outIndex+1]) : path.join(ROOT,'.work','combat-'+mode);
(async()=>{
 const h=await create({mode,out});const samples=[],checkpoints=new Set(),poses=new Set(),groups=new Set();
 let navigator=require('./navigator.cjs'),memory={};
 let minimum=150,previous='',lastChange=0,stuck=0,escapeUntil=0,escapeDir='ArrowDown',escapeSide='ArrowRight',lastSig='',repeatSince=0,nextLog=0;
 try{
  await h.step(120);await h.click(175,180);await h.step(1000);await h.shot('title');
  await h.keys(['a']);await h.step(3);await h.keys([]);await h.step(400);
  if(h.state.hp!==150||h.state.scene!==3)throw Error('Original start did not reach gameplay');
  await h.shot('opening');
  let startX=h.state.x,waitForHits=false,bossShots=new Set();
  for(let n=0;n<70000;n+=4){
   const s=h.state;
   if(typeof s.hp==='number'){minimum=Math.min(minimum,s.hp);if(mode==='god'&&s.hp!==150)throw Error('God mode lost health: '+s.hp)}
   if(s.scene===5){await h.keys([]);await h.step(250);await h.shot('ending');break}
   if(s.scene===6)break;
   if(typeof s.checkpoint==='number'&&!checkpoints.has(s.checkpoint)){
    checkpoints.add(s.checkpoint);await h.shot('checkpoint-'+s.checkpoint);
    console.log(JSON.stringify({mode,step:n,checkpoint:s.checkpoint,hp:s.hp,kills:s.kills,goal:s.goal}));
   }
   poses.add(s.pose);groups.add(s.group);
   if(n%120===0)samples.push({step:n,...s});
   const signature=[s.checkpoint,s.kills,s.x,s.y].join(',');
   if(signature===previous)stuck+=4;else stuck=0;previous=signature;
   let enemies=[];
   for(let i=1;i<=24;i++){
    if(s['e'+i+'alive']===true&&s['e'+i+'hp']>0&&typeof s['e'+i+'x']==='number')
     enemies.push({i,x:s['e'+i+'x'],y:s['e'+i+'y'],hp:s['e'+i+'hp'],nohit:s['e'+i+'nohit'],type:s['e'+i+'type'],name:s['e'+i+'name']});
   }
   enemies.sort((a,b)=>Math.abs(a.x-s.x)+Math.abs(a.y-s.y)*3-(Math.abs(b.x-s.x)+Math.abs(b.y-s.y)*3));
   const horse=s.checkpoint===1&&s.rider>0?{i:0,x:s.hx,y:s.hy,name:'horse'}:null;
   const e=horse??enemies[0],keys=[];
   if(e?.name===101 && Math.abs(e.x-s.x)<190 && Math.abs(e.y-s.y)<35){
    const band=Math.ceil(e.hp/100);if(!bossShots.has(band)){bossShots.add(band);await h.shot('sunchips-'+band)}
   }
   if(e){
    let dx=e.x-s.x,dy=e.y-s.y;
    if(Math.abs(dy)>7)keys.push(dy>0?'ArrowDown':'ArrowUp');
    if(Math.abs(dx)>48 || (Math.abs(dx)>4 && Math.sign(dx)!==Math.sign(s.face)))keys.push(dx>0?'ArrowRight':'ArrowLeft');
    const received=h.hits.filter(x=>x.player===true).length;
    // Allow the first dangerous opponent to execute authored attacks before fighting.
    waitForHits=(e.name===100||e.type>=2)&&received<4&&Math.abs(dx)<80&&Math.abs(dy)<15;
    if(!waitForHits && Math.abs(dx)<120&&Math.abs(dy)<25 && (n%12)<4)keys.push(n%72<48?'a':'s');
    if(waitForHits)keys.length=0;
   }else{
    keys.push('ArrowRight');
    if(s.y>240)keys.push('ArrowUp');
    if(s.y<180)keys.push('ArrowDown');
   }
   const navSig=[s.checkpoint,s.kills,e?.i??0,Math.round(s.x/75),Math.round(s.y/75)].join('/');
   if(navSig!==lastSig){lastSig=navSig;repeatSince=n}
   if(n>=escapeUntil && (stuck>60 || n-repeatSince>200) && (!e||Math.abs(e.x-s.x)>85) && !waitForHits){
    escapeUntil=n+116;escapeDir=s.y<330?'ArrowDown':'ArrowUp';escapeSide=e&&e.x<s.x?'ArrowLeft':'ArrowRight';
    if(n>=nextLog){await h.shot('navigation-'+n);nextLog=n+2000}
    stuck=0;repeatSince=n;
   }
   if(n<escapeUntil){keys.length=0;const left=escapeUntil-n;if(left>55)keys.push(escapeDir);else keys.push(escapeSide);if(left<50 && n%16<4)keys.push('s')}
   if(n%600===0)fs.writeFileSync(path.join(out,'live.json'),JSON.stringify({n,state:s,keys,enemy:e}));
   if(n%120===0){delete require.cache[require.resolve('./navigator.cjs')];navigator=require('./navigator.cjs')}
   const adjusted=navigator({n,s,e,keys,memory});await h.keys(adjusted);await h.step(4);
   if(mode==='original'&&h.hits.filter(x=>x.player===true).length>=4){await h.shot('damaged');break}
   if(n%1800===0&&n>0){console.log(JSON.stringify({step:n,hp:s.hp,x:s.x,y:s.y,kills:s.kills,goal:s.goal,target:e,hits:h.hits.filter(x=>x.player===true).length}));}
  }
  await h.keys([]);await h.shot('final');
  const result={mode,metadata:h.meta,minimumHP:Math.min(minimum,...h.hits.filter(x=>x.player).map(x=>x.hp)),final:h.state,checkpoints:[...checkpoints],playerHits:h.hits.filter(x=>x.player===true),
   enemyHits:h.hits.filter(x=>x.player===false).length,poses:[...poses],attackGroups:[...groups],moved:Math.abs(h.state.x-startX)>20,ending:h.state.scene===5,
   requests:h.requests,external:h.external,errors:h.errors,steps:h.stepNo};
  fs.writeFileSync(path.join(out,'result.json'),JSON.stringify(result,null,2));
  fs.writeFileSync(path.join(out,'samples.json'),JSON.stringify(samples));
  fs.writeFileSync(path.join(out,'hits.json'),JSON.stringify(h.hits));
  fs.writeFileSync(path.join(out,'inputs.json'),JSON.stringify(h.input));
  console.log(JSON.stringify({mode,minimumHP:Math.min(minimum,...h.hits.filter(x=>x.player).map(x=>x.hp)),hits:result.playerHits.length,kills:result.final.kills,ending:result.ending,checkpoints:result.checkpoints}));
  if(result.external.length||result.errors.length||!result.moved)throw Error('Runtime/input check failed');
  if(mode==='god'&&(!result.ending||result.checkpoints.length!==12||result.playerHits.length<4||result.playerHits.some(x=>x.hp!==150)))throw Error('Incomplete campaign or health regression');
  if(mode==='original'&&(result.playerHits.length<4||result.minimumHP>=150))throw Error('Original damage control failed');
 }catch(e){fs.writeFileSync(path.join(out,'failure.json'),JSON.stringify({error:String(e),state:h.state,hits:h.hits.slice(-30)}));throw e}
 finally{await h.close()}
})().catch(e=>{console.error(e);process.exit(1)});
