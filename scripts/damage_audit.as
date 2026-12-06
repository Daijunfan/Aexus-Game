// Only registered in silent diagnostic sessions. Exercise original health objects in a live fight.
fb.verify = function(first) {
  var log = [];
  var duel = typeof(this.damageSide) == "function";
  var sides = duel ? 2 : 1;
  for (var s=1; s<=sides; s++) {
    var key="hp"+s;
    this.setFlag(key,false); var a=this.hp(s);
    this.auditHit(s); this.applyGame(); var b=this.hp(s);
    this.setFlag(key,true); var c=this.hp(s);
    this.auditHit(s); this.applyGame(); var d=this.hp(s);
    this.setFlag(key,false); var e=this.hp(s);
    this.auditHit(s); this.applyGame(); var f=this.hp(s);
    log.push("life"+s+":"+[a,b,c,d,e,f].join(","));
  }
  if (this.auditSpend != undefined) {
    for (var s=1; s<=sides; s++) {
      var key="meter"+s;
      this.setFlag(key,true); var a=this.meter(s);
      this.auditSpend(s); this.applyGame(); var b=this.meter(s);
      this.setFlag(key,false); var c=this.meter(s);
      this.auditSpend(s); this.applyGame(); var d=this.meter(s);
      log.push("meter"+s+":"+[a,b,c,d].join(","));
    }
  }
  if (duel) {
    var side = first == true ? 2 : 1; var key = side == 1 ? "ko2" : "ko1";
    this.setFlag(key,true); var a=this.hp(side);
    this.auditHit(side); var b=this.hp(side);
    this.setFlag(key,false);
    log.push(key+":"+a+","+b);
  } else {
    var e=this.auditEnemy();
    var a=e.hp;
    this.setFlag("ko1",true); e.hp=e.hp-1; var b=e.hp;
    this.setFlag("ko1",false);
    log.push("ko1:"+a+","+b);
  }
  return log.join(";");
};
