// Compiled into the first frame of each AVM1 movie. The callback and the
// gameplay hooks share this exact object across timeline and level changes.
if (_global.tankClassicTrainer == undefined) {
    var tc = {};
    _global.tankClassicTrainer = tc;
    tc.mask = 0;
    tc.fields = {};
    tc.epoch = 0;
    tc.watchValue = function(slot, owner, key, bit, rule, fixed) {
        if ((this.mask & bit) == 0 || owner == undefined || typeof(owner[key]) != "number") return;
        var held = this.fields[slot];
        if (held != undefined && held.owner == owner && held.key == key && held.rule == rule && held.fixed == fixed) {
            held.epoch = this.epoch;
            return;
        }
        if (held != undefined) this.release(slot);
        var rec = {owner:owner, key:key, original:owner[key], rule:rule, fixed:fixed, epoch:this.epoch};
        this.fields[slot] = rec;
        owner.watch(key,function(prop, before, after) {
            if (rule == "protect") return Math.max(before,after);
            if (rule == "kill") return after < before && before > 0 ? 0 : after;
            if (rule == "block") return 0;
            return fixed;
        });
        if (rule == "fixed" || rule == "block") owner[key] = fixed;
    };
    tc.release = function(slot) {
        var rec = this.fields[slot];
        rec.owner.unwatch(rec.key);
        if (rec.rule == "fixed") rec.owner[rec.key] = rec.original;
        delete this.fields[slot];
    };
    tc.wrap = function(owner, key, wrapper) {
        if (typeof(owner[key]) != "function" || owner[key].tcWrapped) return;
        var orig = owner[key];
        var fn = function() { return wrapper.call(this,orig,arguments); };
        fn.tcWrapped = true;
        owner[key] = fn;
    };
    tc.step = function() {
        this.epoch++;
        GAME_LOGIC
        for (var slot in this.fields) {
            if (this.fields[slot].epoch != this.epoch) this.release(slot);
        }
    };
    tc.configure = function(bits) {
        if (bits >= 0 && bits <= 7) { this.mask = bits; this.step(); }
        return this.mask;
    };
    flash.external.ExternalInterface.addCallback("tankConfigure",tc,tc.configure);
    setInterval(tc,"step",20);
}
