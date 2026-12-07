fb.actor = function(n) { return n == 1 ? _root.gameworld.man : this.enemy; };
fb.hp = function(n) { return n == 1 ? _root.manhp : this.enemy.hp; };
fb.meter = function(n) { return _root["弹夹内子弹"]; };
fb.action = function() { return _root.gameworld.man["身体"]._currentframe; };
fb.applyGame = function() {
  var r = _root;
  if (this.spawnAt && this.tick >= this.spawnAt) {
    var world = r.gameworld;
    if (world == undefined) {
      world = r.getInstanceAtDepth(-16383);
      if (world != undefined) r.gameworld = world;
    }
    if (world != undefined && world.man == undefined) {
      // Coordinates of the setman placement in each unmodified mission sprite.
      var x = [-908,-897,-517,-889,-509,-675,-1003,1553,-858][this.choice];
      var y = [89,-930,-1161,1134,-959,-1148,-251,1016,-1129][this.choice];
      r.setman(x,y);
    }
    if (world.man != undefined || this.tick > this.spawnAt+40) this.spawnAt = 0;
  }
  if (r.gameworld.man != undefined) {
    this.observeHP(r,"manhp",1);
    if (this.flags.hp1 && r.manhp > 0) r.manhp = Math.max(r.manhp,r["man最大hp"]);
    if (this.flags.meter1 && r["弹夹容量"] > 0) {
      r["弹夹内子弹"] = r["弹夹容量"];
      r["子弹数"] = Math.max(r["子弹数"],r["弹夹容量"]);
    }
    for (var k in r.gameworld) {
      var o = r.gameworld[k];
      if (typeof(o) == "movieclip" && typeof(o.hp) == "number" && o.hp > 0 && k != "man" && k != "npc1" && k != "npc2" && k != r["主角的车"]) {
        this.observeHP(o,"hp",2); this.enemy = o;
      }
    }
  }
  if (this.pending && this.tick >= this.at) {
    if (this.phase == 0) {
      r.gotoAndStop(10);
      this.phase = 1; this.at = this.tick + 3; return;
    }
    if (this.phase == 1 && typeof(r["重新游戏初始值"]) != "function") {
      r.gotoAndStop(17); this.phase = 2; this.at = this.tick + 3; return;
    }
    if (r.manhp == undefined) r["重新游戏初始值"]();
    if (r["武器槽1"] == "无" || r["武器槽1"] == undefined) {
      r["武器槽1"]="m9"; r["武器槽1_弹夹内子弹"]=12; r["武器槽1_子弹数"]=36;
    }
    r["关卡名称"] = "ss0" + (this.choice+1); r.levelmoney = 0;
    r.gotoAndStop(r["关卡名称"]); this.pending = false; this.spawnAt=this.tick+6;
  }
};
fb.route = function(n) {
  n = Number(n);
  if (n < 0 || n > 8 || Math.floor(n) != n) return false;
  this.spawnAt=0; this.enemy=undefined; this.choice = n; this.routeState = n; this.phase = 0; this.pending = true; this.at = this.tick+1;
  return true;
};
