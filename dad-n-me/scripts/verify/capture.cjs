'use strict';
const {create,ROOT}=require('./harness.cjs'),fs=require('node:fs'),path=require('node:path');
(async()=>{
 const out=path.join(ROOT,'.work/release-captures'),h=await create({observed:false,out});
 try{
  await h.step(120);await h.click(175,180);await h.step(1000);await h.shot('title');
  await h.keys(['a']);await h.step(3);await h.keys([]);await h.step(400);await h.shot('arrival');
  await h.keys(['ArrowRight']);await h.step(112);await h.keys([]);await h.step(4);await h.shot('park');
  await h.keys(['ArrowDown']);await h.step(4);await h.keys([]);await h.step(2);
  await h.keys(['a','s']);await h.step(5);await h.shot('uppercut');await h.keys([]);await h.step(20);
  if(h.meta.width!==640||h.meta.height!==480||h.external.length||h.errors.length||h.requests.length!==1||
     h.requests[0].sha256!=='7c53c5df5da6908d402b3b31f361fd6e96ce5ed621f8b9ce13232df3183788d0')throw Error('Release capture verification failed');
  fs.writeFileSync(path.join(ROOT,'evidence/release-capture.json'),JSON.stringify({mode:'original',viewport:[640,480],scale:2,metadata:h.meta,requests:h.requests,external:h.external,errors:h.errors,inputs:h.input},null,2));
 }finally{await h.close()}
})().catch(e=>{console.error(e);process.exit(1)});
