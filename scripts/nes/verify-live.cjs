"use strict";
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const crypto = require("node:crypto");
const root = path.resolve(__dirname, "../../OriginalPlayer");
const {NES} = require(path.join(root, "nes/jsnes.min.js"));
global.window = {};
require(path.join(root, "nes-live.js"));

for (const entry of require(path.join(root, "catalog.json")).games.filter(g => g.runtime === "nes")) {
    const nes = new NES({emulateSound:false});
    nes.loadROM(fs.readFileSync(path.join(root, entry.originalFile)).toString("latin1"));
    const trainer = window.makeTankNesTrainer(nes, entry, false);
    const ram = nes.cpu.mem;
    const step = (n) => { for (let i=0; i<n; i++) {trainer.tick(); nes.frame();} };
    if (!entry.stageLimit) {
        step(200);
        for (const c of entry.nesCheats) {
            const a=Number(c.address); ram[a]=1; trainer.set(c.group,true);
            trainer.tick(); assert.equal(ram[a],c.value); trainer.set(c.group,false); assert.equal(ram[a],1);
        }
        console.log(entry.id, "six RAM locks on/off"); continue;
    }
    for (let i=0;i<600;i++) {
        if ([110,165,240,315,390].includes(i)) nes.buttonDown(1,3);
        if ([112,167,242,317,392].includes(i)) nes.buttonUp(1,3);
        step(1);
    }
    assert.equal(ram[0x68],128);
    assert.equal(ram[0x52],0);
    trainer.preset(true);step(4);
    assert.equal(ram[0x51],9);assert.equal(ram[0x52],0);
    assert.equal(ram[0x72d],16);assert.equal(nes.ppu.mirroredLoad(0x232d),16);
    assert.equal(ram[0xa8]&96,96);
    trainer.set("clock",true);step(8);assert.ok(ram[0x100]>=9);trainer.set("clock",false);
    trainer.preset(false);assert.notEqual(ram[0x51],9);assert.notEqual(ram[0x72d],16);
    // Pause combat while visiting every native map, including descending/repeat jumps.
    trainer.preset(true);
    const maps=new Set();
    for (const stage of [...Array.from({length:entry.stageLimit},(_,i)=>i+1),1]) {
        assert.ok(trainer.jump(stage));
        step(160);
        assert.equal(trainer.state().pendingStage,0);assert.equal(ram[0x85],stage);
        const sp=nes.cpu.REG_SP;
        assert.deepEqual([ram[sp+1],ram[sp+2]],[0xfb,0xc1],entry.id+" stage "+stage);
        maps.add(crypto.createHash("sha256").update(Buffer.from(ram.slice(0x440,0x720))).digest("hex"));
    }
    assert.ok(maps.size>20,entry.id+" map loader");
    assert.equal(trainer.jump(0),false);assert.equal(trainer.jump(entry.stageLimit+1),false);
    console.log(entry.id, entry.stageLimit,"stages reached",maps.size,"field layouts observed");
}

// Select two players on the real title screen, then enable each tank independently.
const entry = require(path.join(root,"catalog.json")).games.find(g => g.id === "battle-city-1985");
const duo = new NES({emulateSound:false});
duo.loadROM(fs.readFileSync(path.join(root,entry.originalFile)).toString("latin1"));
const trainer = window.makeTankNesTrainer(duo,entry,false);
const advance = count => { for (let i=0; i<count; i++) { trainer.tick(); duo.frame(); } };
for (let i=0; i<515; i++) {
    if ([110,240,315,390].includes(i)) duo.buttonDown(1,3);
    if ([112,242,317,392].includes(i)) duo.buttonUp(1,3);
    if (i===125) duo.buttonDown(1,2);
    if (i===127) duo.buttonUp(1,2);
    advance(1);
}
const ram=duo.cpu.mem;
assert.deepEqual(ram.slice(0x51,0x53),[3,3]);
for (const [option,expected] of [["life1",[9,3]],["life2",[3,9]]]) {
    trainer.set(option,true); advance(4); assert.deepEqual(ram.slice(0x51,0x53),expected);
    trainer.set(option,false); assert.deepEqual(ram.slice(0x51,0x53),[3,3]);
}
trainer.set("clock",true); advance(300);
assert.ok(trainer.state().enabled.includes("clock")); advance(350);
assert.ok(!trainer.state().enabled.includes("clock"));
console.log("Battle City real two-player lives isolated; freeze expired automatically.");
