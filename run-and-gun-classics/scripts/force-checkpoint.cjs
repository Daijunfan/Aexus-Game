const {NES}=require("../Engine/nes/jsnes.min.js"),fs=require("node:fs"),zlib=require("node:zlib");
const nes=new NES({emulateSound:false});
nes.loadROM(fs.readFileSync("Engine/games/contra-force.nes").toString("latin1"));
const start=[180,400,620,760,1000,1500],confirm=[630,770,930,1060,1200,1350];
for(let t=0;t<=1700;t++){
  for(const [button,times] of [[3,start],[0,confirm]]){
    if(times.includes(t))nes.buttonDown(1,button);
    if(times.includes(t-(button===0||t>900?4:3)))nes.buttonUp(1,button);
  }
  if(t===1200)nes.buttonDown(1,7);if(t===1250)nes.buttonUp(1,7);
  nes.frame();
}
if(nes.cpu.mem[0x44]!==4||nes.cpu.mem[0xb3]!==3)throw Error("Force roster not initialized");
const {cpu,mmap,ppu}=nes.toJSON();
fs.writeFileSync("Engine/trainers/force.gz",zlib.gzipSync(JSON.stringify({cpu,mmap,ppu}),{level:9}));
