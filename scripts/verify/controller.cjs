'use strict';
const {create,ROOT}=require('./harness.cjs'),fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
(async()=>{const h=await create({mode:'original'});try{
 await h.step(120);await h.click(175,180);await h.step(1000);await h.keys(['a']);await h.step(3);await h.keys([]);await h.step(400);
 const mask=async v=>h.page.evaluate(v=>window.dadInput.setController(v),v);
 const x=h.state.x;await mask(2);await h.step(26);await mask(0);await h.step(4);const moved=h.state.x-x;
 assert(moved>20);let poses=[],groups=[],idle=h.state.pose;
 await mask(48);for(let i=0;i<8;i++){await h.step(1);poses.push(h.state.pose);groups.push(h.state.group)}await mask(0);
 assert(poses.some(p=>p!==idle));assert.equal(h.external.length,0);assert.equal(h.errors.length,0);
 fs.writeFileSync(path.join(ROOT,'evidence/controller.json'),JSON.stringify({test:'Synthetic mask through native-to-Ruffle JS controller interface; no physical controller',moved,lightHeavyMask:48,idle,poses,groups,external:h.external,errors:h.errors},null,2));console.log({moved,idle,poses,groups});
}finally{await h.close()}})().catch(e=>{console.error(e);process.exit(1)});
