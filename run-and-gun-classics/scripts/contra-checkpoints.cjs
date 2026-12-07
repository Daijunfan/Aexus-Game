// Capture the original US cartridge after it has initialized the chosen player count,
// exactly one frame before it reads the level header. No reset occurs in the player.
const fs=require("node:fs"),zlib=require("node:zlib");
const {NES}=require("../Engine/nes/jsnes.min.js");
const rom=fs.readFileSync("Engine/games/contra.nes").toString("latin1");
for(const players of [1,2]){
  const nes=new NES({emulateSound:false});nes.loadROM(rom);
  for(let t=0;t<=449;t++){
    if(t===120||t===350)nes.buttonDown(1,3);
    if(t===122||t===352)nes.buttonUp(1,3);
    if(players===2&&t===320)nes.buttonDown(1,2);
    if(players===2&&t===322)nes.buttonUp(1,2);
    nes.frame();
  }
  const ram=nes.cpu.mem;
  if(ram[24]!==5||ram[44]!==0||ram[34]!==players-1)throw Error("Unexpected level entry point");
  const {cpu,mmap,ppu}=nes.toJSON();
  fs.writeFileSync("Engine/trainers/contra-"+players+".gz",zlib.gzipSync(JSON.stringify({cpu,mmap,ppu}),{level:9}));
}
