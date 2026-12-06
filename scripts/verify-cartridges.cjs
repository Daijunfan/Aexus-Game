const assert=require("node:assert/strict");
const fs=require("node:fs"),zlib=require("node:zlib"),crypto=require("node:crypto");
global.jsnes=require("../Engine/nes/jsnes.min.js");
const {createCartridge}=require("../Engine/nes.js");
for(const [id,count] of [["contra",8],["super-c",8],["contra-force",5]]){
  let pixels;
  const cart=createCartridge(id,fs.readFileSync("Engine/games/"+id+".nes"),a=>{pixels=a;});
  const files=id==="contra"?["contra-1","contra-2"]:id==="contra-force"?["force"]:[];
  cart.setCheckpoints(files.map(name=>JSON.parse(zlib.gunzipSync(fs.readFileSync("Engine/trainers/"+name+".gz")))));
  for(let t=0;t<380;t++){if(t===110||t===235)cart.nes.buttonDown(1,3);if(t===113||t===238)cart.nes.buttonUp(1,3);cart.frame();}
  const fingerprints=new Set(),originalCPU=cart.nes.cpu;
  for(let i=1;i<=count;i++){
    assert.equal(cart.command("stage",i),true);
    cart.command("life",true);cart.command("shield",true);
    if(cart.p.guns)cart.command("gun","S");
    for(let t=0;t<610;t++){
      if(t===355)cart.nes.buttonDown(1,7);if(t===435)cart.nes.buttonUp(1,7);
      if(t%14===0)cart.nes.buttonDown(1,1);if(t%14===6)cart.nes.buttonUp(1,1);
      cart.frame();
    }
    assert.equal(cart.nes.cpu,originalCPU);assert.equal(cart.ram[cart.p.level],i-1);
    if(id==="contra")assert.equal(cart.ram[44],4);
    if(id==="super-c")assert.equal(cart.ram[56],3);
    if(id==="contra-force")assert.equal(cart.ram[68],4);
    if(cart.p.guns)assert.equal(cart.ram[cart.p.gun],cart.p.guns.S);
    assert(new Set(pixels).size>=7);const lit=pixels.filter(v=>((v&255)+(v>>8&255)+(v>>16&255))>85).length;assert(lit>1500,id+" stage "+i+" lit "+lit);
    const pixelBytes=Buffer.from(Uint32Array.from(pixels).buffer);
    fingerprints.add(crypto.createHash("sha256").update(pixelBytes).digest("hex"));
  }
  assert.equal(fingerprints.size,count);assert.equal(cart.command("stage",count+1),false);
  console.log("PASS",id,count,"distinct playable stages; same CPU");
}
