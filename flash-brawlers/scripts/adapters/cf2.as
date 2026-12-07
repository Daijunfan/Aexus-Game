fb.actor = function(n) { return n == 1 ? _root.gameworld.boy1 : this.enemy; };
fb.hp = function(n) { return n == 1 ? 151-_root.xuecao._currentframe : this.enemyHP.hp; };
fb.meter = function(n) { return n == 1 ? this.hp(1) : undefined; };
fb.action = function() { return _root.gameworld.boy1.hit._currentframe; };
fb.applyGame = function() {
  var w = _root.gameworld;
  if (this.flags.hp1 && _root.xuecao._currentframe > 1) _root.xuecao.gotoAndStop(1);
  for (var k in w) {
    var o = w[k];
    if (typeof(o) == "movieclip" && o != w.boy1) {
      var t = typeof(o.hp.hp) == "number" ? o.hp : o;
      if (typeof(t.hp) == "number" && t.hp > 0) {
        this.observeHP(t,"hp",2);
        this.enemyHP = t;
        this.enemy = o;
      }
    }
  }
  if (this.pending && this.tick >= this.at) {
    this.pending = false;
    var frames = [255,391,486,668];
    _root.deadmen = [0,22,34,57][this.choice];
    _root.gotoAndPlay(frames[this.choice]);
  }
};
fb.route = function(n) {
  n = Number(n);
  if (n < 0 || n >= 4 || Math.floor(n) != n) return false;
  this.choice = n; this.routeState = n; this.pending = true; this.at = this.tick + 5;
  if (_root.boy1xspeed == undefined) _root.gotoAndStop(23);
  return true;
};


fb.onKeyDown = function() {
  var code=Key.getCode();
  var names=["hp1","meter1","ko1"];
  if (code>=112 && code<=117) this.setFlag(names[Math.floor((code-112)/2)],(code-112)%2==0);
  else if(code>=118 && code<=121) this.route(code-118);
  else if(code==122 && this.verify!=undefined){trace("FB6PROOF|"+this.verify());return;}
  else return;
  this.serial++;
  trace("FB6ACK|"+this.serial);
};
fb.serial=0;
Key.addListener(fb);
fb.sample=function() { trace("FB6STATE|"+this.inspect()); };
fb.sampleTimer=setInterval(fb,"sample",60);

fb.specialCost=function(clip){
  if (this.flags.meter1 || this.flags.hp1) return;
  var f=_root.xuecao._currentframe;
  if (f<=138) _root.xuecao.gotoAndStop(f+10);
  else clip._parent.gotoAndStop(_root.havegun==1 ? 22 : 1);
};
