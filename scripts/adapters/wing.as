fb.actor = function(n) { return _level0["P"+n+"_role"]; };
fb.hp = function(n) { return this.actor(n).life; };
fb.meter = function(n) { return this.actor(n).superPoint; };
fb.action = function() { return this.actor(1).mc._currentframe; };
fb.applyGame = function() {
  var r = _level0;
  // The canvas player cannot copy this game's bitmap-drawn scenery reliably.
  // Preserve its original movie clips and use the original controller's clip-scroll path.
  var camera = _global.Stage_control2.prototype;
  if (typeof(camera.init) == "function" && camera.init != this.sceneInit) {
    this.originalSceneInit = camera.init;
    this.sceneInit = function(w,h,bg) {
      for (var i=0;i<bg.bgArray.length;i++) {
        if (bg.bgArray[i].mc != undefined) bg.bgArray[i].isBmd=false;
      }
      _global.fb.originalSceneInit.call(this,w,h,bg);
      if (this.bg_base != undefined) this.bg_base.width=this.bg_base._width;
    };
    camera.init = this.sceneInit;
  }
  if (typeof(r.lifeControl) == "function" && r.lifeControl != this.wrapped) {
    this.originalDamage = r.lifeControl;
    this.wrapped = function(obj) {
      var b = _global.fb;
      var side = obj.target == _level0.P1_role ? 1 : 2;
      if (b.flags["hp" + side]) return;
      if (b.flags[side == 1 ? "ko2" : "ko1"]) {
        var lp = _level0["LP_P"+side];
        lp.lifeBar_num = 1; obj.d_rate = 10000;
      }
      b.originalDamage.call(_level0,obj);
    };
    r.lifeControl = this.wrapped;
  }
  for (var n=1;n<=2;n++) {
    var lp = r["LP_P"+n]; var actor = this.actor(n);
    if (this.flags["meter"+n] && actor.life>0 && lp.powerPoint_max>0) {
      actor.superPoint=lp.powerPoint_max; lp.powerPoint_num=lp.powerPoint_max;
      lp.powerBar_mc.point_mc.gotoAndStop(lp.powerPoint_max+1);
      lp.powerBar_mc.gotoAndStop("max");
    }
  }
  if (this.pending && this.tick>=this.at) {
    if (typeof(r.resetData)!="function") { r.gotoAndStop(11); this.at=this.tick+8; return; }
    if (this.phase==0) {
      if (r.battleStarted || r.char_mc != undefined) {
        stopAllSounds(); r.char_mc.removeMovieClip();r.stage_mc.removeMovieClip();r.element_mc.removeMovieClip();
        r.bgEff_mc.removeMovieClip();r.bgEff2_mc.removeMovieClip();r.fgEff_mc.removeMovieClip();
        r.resetData(); r.restScoreData(); r._x=0; r._y=0;
      }
      r.player_type="1PVS2P"; r.P1_type="player"; r.P2_type=this.dual ? "player" : "cpu";
      r.roundNum=1; r.stageID=0; r.lifeBar_num=2; r.isLoadStage=false; r.isLoadMusic=false; r.bgID=["nest","bridge","kof12","ice","kof12","roofFW","bridge","greatwall","chunjie","gg","gg"][this.choice];
      r.gotoAndStop("charSelect"); this.phase=1; this.at=this.tick+5; return;
    }
    if(this.phase==2){
      if(r._currentframe==32)r.gotoAndPlay(33);
      this.phase=3;this.at=this.tick+24;return;
    }
    if(this.phase==3){
      if(r._currentframe>=32){r.charSelect_mc.removeMovieClip();r.gotoAndPlay("vs");}
      this.pending=false;return;
    }
    var enemy=["Iori","Ryu","Terry","Kula","Kyo","K","Moriya","Mai","Chunli","Orochi","Igniz"][this.choice];
    r.selectOK({char_p1:"Kyo",char_p2:enemy,mode_p1:1,mode_p2:1,mode2_p1:"normal",mode2_p2:"normal"});
    this.phase=2;this.at=this.tick+5;
  }
};
fb.route=function(n,dual) {
  n=Number(n); if (n<0 || n>10 || Math.floor(n)!=n) return false;
  this.choice=n; this.routeState=n; this.dual=dual==true; this.phase=0; this.pending=true; this.at=this.tick+2; return true;
};
