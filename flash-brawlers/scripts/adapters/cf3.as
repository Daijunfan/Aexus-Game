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
    _root.deadmen = 0; this.story(this.choice);
    _root.gotoAndStop("gameworld");
  }
};
fb.route = function(n) {
  n = Number(n);
  if (n < 0 || n >= 5 || Math.floor(n) != n) return false;
  this.choice = n; this.routeState = n; this.pending = true; this.at = this.tick + 5;
  if (_root._currentframe == 195) _root.gotoAndStop(194);
  if (_root.boy1xspeed == undefined) _root.gotoAndStop(13);
  return true;
};
fb.story = function(i) {
  if (i == 0) {
    _root.num_diren01 = 5;
    _root.num_diren02 = 0;
    _root.num_gunman = 0;
    _root.num_stronger01 = 1;
    _root.num_stronger02 = 0;
    _root.num_stronger03 = 0;
    _root.num_bad_boss01 = 1;
    _root.num_bad_boss02 = 0;
    _root.num_bad_boss03 = 0;
    _root.num_bad_boy = 0;
    _root.num_bad_pig = 0;
    _root.num_bad_king = 0;
    _root.num_bad_police = 0;
    _root.beijing_waht = "beijing_01";
    _root.levelmoney = 1000;
    _root.kind_guanka = "story1";
  }
  if (i == 1) {
    _root.num_diren01 = 5;
    _root.num_diren02 = 0;
    _root.num_gunman = 0;
    _root.num_stronger01 = 1;
    _root.num_stronger02 = 1;
    _root.num_stronger03 = 1;
    _root.num_bad_boss01 = 1;
    _root.num_bad_boss02 = 1;
    _root.num_bad_boss03 = 0;
    _root.num_bad_boy = 0;
    _root.num_bad_pig = 0;
    _root.num_bad_king = 0;
    _root.num_bad_police = 0;
    _root.beijing_waht = "beijing_01";
    _root.levelmoney = 3000;
    _root.kind_guanka = "story2";
  }
  if (i == 2) {
    _root.num_diren01 = 0;
    _root.num_diren02 = 5;
    _root.num_gunman = 5;
    _root.num_stronger01 = 0;
    _root.num_stronger02 = 0;
    _root.num_stronger03 = 0;
    _root.num_bad_boss01 = 0;
    _root.num_bad_boss02 = 0;
    _root.num_bad_boss03 = 1;
    _root.num_bad_boy = 0;
    _root.num_bad_pig = 0;
    _root.num_bad_king = 0;
    _root.num_bad_police = 0;
    _root.beijing_waht = "beijing_02";
    _root.levelmoney = 4000;
    _root.kind_guanka = "story3";
  }
  if (i == 3) {
    _root.num_diren01 = 0;
    _root.num_diren02 = 0;
    _root.num_gunman = 6;
    _root.num_stronger01 = 0;
    _root.num_stronger02 = 0;
    _root.num_stronger03 = 0;
    _root.num_bad_boss01 = 0;
    _root.num_bad_boss02 = 0;
    _root.num_bad_boss03 = 0;
    _root.num_bad_boy = 1;
    _root.num_bad_pig = 1;
    _root.num_bad_king = 1;
    _root.num_bad_police = 0;
    _root.beijing_waht = "beijing_03";
    _root.levelmoney = 5000;
    _root.kind_guanka = "story4";
  }
  if (i == 4) {
    _root.num_diren01 = 0;
    _root.num_diren02 = 0;
    _root.num_gunman = 0;
    _root.num_stronger01 = 0;
    _root.num_stronger02 = 0;
    _root.num_stronger03 = 0;
    _root.num_bad_boss01 = 0;
    _root.num_bad_boss02 = 0;
    _root.num_bad_boss03 = 0;
    _root.num_bad_boy = 0;
    _root.num_bad_pig = 0;
    _root.num_bad_king = 0;
    _root.num_bad_police = 10;
    _root.beijing_waht = "beijing_03";
    _root.levelmoney = 4000;
    _root.kind_guanka = "story5";
  }
};
