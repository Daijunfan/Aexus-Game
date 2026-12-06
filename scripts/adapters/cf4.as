fb.actor = function(n) { return n == 1 ? _root.gameworld.man : this.enemy; };
fb.hp = function(n) { return n == 1 ? _root.manhp : this.enemy.hp; };
fb.meter = function(n) { return _root["弹夹内子弹"]; };
fb.action = function() { return _root.gameworld.man["身体"]._currentframe; };
fb.applyGame = function() {
  var r = _root;
  if (r.gameworld.man != undefined) {
    this.observeHP(r,"manhp",1);
    if (this.flags.hp1 && r.manhp > 0) r.manhp = Math.max(r.manhp,100);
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
      if (typeof(r.setman) != "function") r.gotoAndStop(6);
      this.phase = 1; this.at = this.tick + 3; return;
    }
    if (r.manhp == undefined) {
      r.allkilled = 0; r.manhp = 100; r["武器槽1"] = "无"; r["武器槽2"] = "无";
      r["武器槽4"] = "grenade"; r["武器槽4_弹夹内子弹"] = 1; r["武器槽4_子弹数"] = 2;
      r["刀种"] = 1; r["刀威力"] = 25; r.money = 0; r["主线任务解锁"] = 1;
    }
    if (r["武器槽1"] == "无" || r["武器槽1"] == undefined) {
      r["武器槽1"]="m9"; r["武器槽1_弹夹内子弹"]=12; r["武器槽1_子弹数"]=36;
    }
    r["关卡名称"] = "ss0" + (this.choice+1); r.levelmoney = 0;
    r.gotoAndStop(r["关卡名称"]); this.pending = false;
  }
};
fb.route = function(n) {
  n = Number(n);
  if (n < 0 || n > 8 || Math.floor(n) != n) return false;
  this.choice = n; this.routeState = n; this.phase = 0; this.pending = true; this.at = this.tick+1;
  return true;
};
