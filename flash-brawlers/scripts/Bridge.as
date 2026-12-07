// Compiled as an additional first-frame action. All original movie scripts still run.
if (_global.fb == undefined) {
  var fb = {};
  _global.fb = fb;
  fb.tick = 0;
  fb.frames = 0;
  var clock = _root.createEmptyMovieClip("__brawlersFrameClock",1048560);
  clock.onEnterFrame=function(){_global.fb.frames++;};
  fb.flags = {};
  fb.setFlag = function(name, value) {
    if (name != "hp1" && name != "hp2" && name != "meter1" && name != "meter2" && name != "ko1" && name != "ko2") return false;
    this.flags[name] = value == true;
    this.update();
    return this.flags[name];
  };
  fb.damageWatch = function(prop, oldValue, newValue, side) {
    var flags = _global.fb.flags;
    if (typeof(oldValue) == "number" && oldValue > 0 && newValue < oldValue) {
      if (side > 0 && flags["hp" + side]) return oldValue;
      if (flags[side == 1 ? "ko2" : "ko1"]) return 0;
    }
    return newValue;
  };
  fb.observeHP = function(obj, prop, side) {
    if (typeof(obj[prop]) != "number" || obj.__fbGuard == true) return;
    obj.__fbGuard = obj.watch(prop, this.damageWatch, side);
  };
  fb.inspect = function() {
    this.contacted=true;
    var r = _level0;
    var a = this.actor(1);
    var b = this.actor(2);
    return [this.tick,r._currentframe,this.hp(1),this.hp(2),this.meter(1),this.meter(2),a._x,a._y,a._currentframe,b._x,b._currentframe,this.action(),this.routeState,this.frames].join("|");
  };
  fb.update = function() {
    this.tick++;
    this.applyGame();
  };
  // EDITION_ADAPTER
  // AUDIT
  flash.external.ExternalInterface.addCallback("fbSet",fb,fb.setFlag);
  flash.external.ExternalInterface.addCallback("fbState",fb,fb.inspect);
  flash.external.ExternalInterface.addCallback("fbStage",fb,fb.route);
  fb.bindAgain=function(){
    if(this.contacted){clearInterval(this.bindTimer);return;}
    flash.external.ExternalInterface.addCallback("fbSet",this,this.setFlag);
    flash.external.ExternalInterface.addCallback("fbState",this,this.inspect);
    flash.external.ExternalInterface.addCallback("fbStage",this,this.route);
  };
  fb.bindTimer=setInterval(fb,"bindAgain",250);
  fb.timer = setInterval(fb,"update",25);
}
