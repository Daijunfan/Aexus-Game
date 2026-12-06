// Versioned local companion. Only the checked, bundled movie registers these callbacks.
_root.createEmptyMovieClip("__harbor",99001);
var bridge = _root.__harbor;
bridge.bits = 0;
bridge.pending = -1;
bridge.sequence = 0;
bridge.token = 1 + Math.floor(Math.random()*1000000000);
bridge.flags = function(n) {
    this.bits = Math.floor(n) & 7;
    this.apply();
    return this.bits;
};
bridge.room = function(n) {
    if(n < 0 || n > 3 || Math.floor(n) != n) return false;
    this.pending = n;
    this.transition = false;
    return true;
};
bridge.apply = function() {
    var ps = CMain._this.mcWorld.mThing_Collection.mPlayerThings;
    for(var i in ps) {
        var p = ps[i];
        if(p.mWeapon_Current == undefined) continue;
        var safe = (this.bits & 1) != 0;
        if(safe) {
            if(p.__normalFlags == undefined) p.__normalFlags = p.mAffectFlags;
            p.mAffectFlags = Thing.Affect.CThing_Affect.mAffect_PlayerLineOfSight;
        } else if(p.__normalFlags != undefined) {
            p.mAffectFlags = p.__normalFlags;
            delete p.__normalFlags;
        }
        for(var k in p.mWeapons) {
            var slot = p.mWeapons[k];
            if((this.bits & 2) != 0 && !slot.mActive) {
                p.NewWeapon(k);
                slot.__loan = true;
            } else if((this.bits & 2) == 0 && slot.__loan) {
                if(p.mWeapon_Current == slot.mThing) p.SelectWeapon("pistol");
                slot.mActive = false;
                delete slot.__loan;
            }
            var g = slot.mThing;
            if(g == undefined) continue;
            if((this.bits & 4) != 0) {
                if(g.__ammo == undefined) g.__ammo = g.mAmmo;
                g.mAmmo = g.mTotalAmmo;
                g.mFireRateCount = 0;
            } else if(g.__ammo != undefined) {
                g.mAmmo = g.__ammo;
                delete g.__ammo;
            }
        }
    }
};
bridge.state = function() {
    var w = CMain._this.mcWorld;
    var out = this.token+"|"+this.sequence+"|"+this.bits+"|"+w.mWorldLibLink+"|"+w.mTick;
    for(var i in w.mThing_Collection.mPlayerThings) {
        var p=w.mThing_Collection.mPlayerThings[i];
        var g=p.mWeapon_Current;
        var count=0;
        for(var k in p.mWeapons) if(p.mWeapons[k].mActive) count++;
        out+="|"+p.mPlayerIndex+","+p.mPosition.mX+","+p.mPosition.mY+","+p.mLife+","+p.mAffectFlags+","+g.mNameID+","+g.mAmmo+","+count+","+g.mFireRateCount;
    }
    return out;
};
bridge.onEnterFrame = function() {
    this.sequence++;
    var main=CMain._this;
    if(this.pending>=0 && CMain.mInput!=undefined && main!=undefined) {
        if(!this.transition) {
            main.SetState("State_SelectWorld_Coop");
            this.transition=true;
        } else if(main.mcScreen.mMode=="Coop" && main.mcScreen.mNormal && main.mcWorld==undefined) {
            main.mcScreen.LoadLevel(this.pending);
            this.pending=-1;
        }
    }
    this.apply();
};
flash.external.ExternalInterface.addCallback("harborFlags",bridge,bridge.flags);
flash.external.ExternalInterface.addCallback("harborRoom",bridge,bridge.room);
flash.external.ExternalInterface.addCallback("harborState",bridge,bridge.state);
