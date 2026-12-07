fb.actor = function(n) { return _root.game["p"+n]; };
fb.hp = function(n) { return this.actor(n).mc.hp; };
fb.meter = function(n) { return this.actor(n).mc.ql; };
fb.action = function() { return this.actor(1).mc._currentframe; };
fb.applyGame = function() {
  for (var n = 1; n <= 2; n++) {
    var o = this.actor(n).mc;
    this.observeHP(o,"hp",n);
    if (this.flags["hp"+n] && o.hp > 0) o.hp = _root.maxhp;
    if (this.flags["meter"+n] && o.hp > 0) o.ql = 300;
  }
  if (this.pending && this.tick >= this.at) {
    if (typeof(_root.gostg) != "function") { _root.gotoAndPlay(6); this.at=this.tick+18; return; }
    _root.modo = 2; _root.p1cpu = false; _root.p2cpu = !this.dual;
    _root.p1selt = "一护"; _root.p2selt = ["鸣人","佐助","剑八","小李"][this.choice];
    _root.p1sf = "织姬"; _root.p2sf = "我爱罗"; _root.curStage = "现世";
    _root.rounds = 1; _root.p1ws = 1; _root.p2ws = 1; _root.gamePaused=false;
    _root.gotoAndStop("游戏场景"); this.pending=false;
  }
};
fb.route = function(n,dual) {
  n=Number(n); if (n<0 || n>3 || Math.floor(n)!=n) return false;
  this.choice=n; this.routeState=n; this.dual=dual==true; this.pending=true; this.at=this.tick+4;
  // Leave the previous fight first so its load sequence and display clips are torn down.
  if (_root._currentframe>=56) _root.gotoAndStop("选人画面");
  return true;
};
