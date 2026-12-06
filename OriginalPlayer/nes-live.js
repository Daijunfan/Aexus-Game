// Battle City and the two 32 KiB derivatives share the battle loop and tile RAM.
// Only redirect the saved return from that loop's wait-for-vblank subroutine.
window.makeTankNesTrainer = function (nes, entry, initialGod) {
    const ram = nes.cpu.mem;
    const groups = entry.liveOptions;
    const enabled = new Set(initialGod ? groups.map(item => item.id).filter(id => id !== "clock") : []);
    const previous = new Map();
    const walls = [0x72d, 0x72e, 0x72f, 0x730, 0x74d, 0x750, 0x76d, 0x770];
    const stageLimit = entry.stageLimit || 0;
    let pendingStage = 0;
    let freezeFrames = 0;
    let appliedFrames = 0;

    function setByte(id, address, value) {
        if (!previous.has(address)) previous.set(address, { id, value: ram[address] });
        ram[address] = value;
    }
    function tile(address, value) {
        ram[address] = value;
        nes.ppu.mirroredWrite(address + 0x1c00, value);
    }
    function set(id, on) {
        if (!groups.some(option => option.id === id)) return false;
        if (on) {
            enabled.add(id);
            if (id === "clock") freezeFrames = 600;
        } else {
            enabled.delete(id);
            if (id === "clock") freezeFrames = 0;
            for (const [address, old] of previous) {
                if (old.id !== id) continue;
                if (walls.includes(address) || address === 0x7f3 || address === 0x7f4) tile(address, old.value);
                else if (address === 0xa8 || address === 0xa9) ram[address] = (ram[address] & ~0x60) | (old.value & 0x60);
                else ram[address] = old.value;
                previous.delete(address);
            }
        }
        return true;
    }
    function inBattleLoop() {
        const sp = nes.cpu.REG_SP;
        return [0xd8f7, 0xd8f9].includes(nes.cpu.REG_PC) &&
            ram[sp + 1] === 0xfb && ram[sp + 2] === 0xc1 && ram[0x68] === 0x80;
    }
    function jump(stage) {
        if (!Number.isInteger(stage) || stage < 1 || stage > stageLimit) return false;
        pendingStage = stage;
        return true;
    }
    function tick() {
        if (stageLimit && !inBattleLoop()) return;
        if (pendingStage) {
            const sp = nes.cpu.REG_SP;
            ram[0x85] = pendingStage;
            ram[0x4b] = 0;
            ram[0x4c] = 1;
            if (entry.id === "battle-city-1985") ram[0x46] = 0;
            ram[sp + 1] = 0x58;
            ram[sp + 2] = 0xc1;
            for (const [address, old] of previous) {
                if (old.id === "life1" || old.id === "life2" || address === 0x101 || address === 0x102) continue;
                previous.delete(address);
            }
            pendingStage = 0;
            return;
        }
        if (!enabled.size) return;
        appliedFrames++;
        for (const cheat of entry.nesCheats) {
            if (!enabled.has(cheat.group)) continue;
            const address = Number(cheat.address);
            if (stageLimit && ((cheat.player && !ram[0x50 + cheat.player]) || address === 0x45)) continue;
            const current = ram[address];
            if (cheat.mode === "ifNonZero" && !current) continue;
            if (current < cheat.value) setByte(cheat.group, address, cheat.value);
        }
        if (enabled.has("fire") && stageLimit) {
            for (let p = 0; p < 2; p++) {
                if (ram[0x51+p] && (ram[0xa8+p] & 0x60) !== 0x60)
                    setByte("fire", 0xa8+p, ram[0xa8+p] | 0x60);
            }
        }
        if (enabled.has("base")) {
            setByte("base", 0x45, 20);
            for (const [address, value] of [[0x7f3, 0x3f], [0x7f4, (ram[0x7f4] & 0xcc) | 0x33]]) {
                if (ram[address] !== value) {
                    setByte("base", address, value);
                    tile(address, value);
                }
            }
            for (const address of walls) {
                if (ram[address] === 0x10) continue;
                setByte("base", address, 0x10);
                tile(address, 0x10);
            }
        }
        if (enabled.has("clock")) {
            setByte("clock", 0x100, 10);
            if (--freezeFrames === 0) set("clock", false);
        }
    }
    const state = () => ({ enabled: Array.from(enabled), active: enabled.size > 0,
        count: enabled.size, appliedFrames, stage: stageLimit ? ram[0x85] : 0,
        stageLimit, pendingStage, freezeFrames });
    return { tick, jump, set, state, preset(on) {
        for (const {id} of groups) set(id, on && id !== "clock");
    }};
};
