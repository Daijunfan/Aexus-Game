// Attached once to the original AVM1 timeline. Commands use the same movie instance.
var rgModes = {};
var rgKind = "";
var rgTicks = 0;
var rgDirect = 0;
function rgState(){
  var r=_root;
  return [rgTicks,r._currentframe,r.life_left,r.bomb_left,r.slug_left,r.stages,r.mslughealth._currentframe,r.score,r.chopperhealth,r.main.player.gun_amr[r.main.player.gun_point][0],r.main.player._x,r.main.player._y,r.main.player.live,r.main.player.yspeed,r.stages_section,r.player_life].join("|");
}
function rgStage(n){
  var r=_root;
  rgDirect=40;
  if(rgKind=="commando"){
    if(typeof(r.play_game)!="function")r.gotoAndStop(10);
    r.gotoAndStop("m"+n+"_game");
    if(r.stages!=n || r.main.player==undefined)r.play_game(n,1);
  }else if(rgKind=="commando-2"){
    if(typeof(r.play_game)!="function")return false;
    r.gotoAndStop("m"+n+"_play");
    r.play_game(n,1);
  }else{
    r.gotoAndStop(rgKind=="rampage"?344:(n==1?380:410));
  }
  return true;
}
function rgUpdate(){
  rgTicks++;
  var r=_root;
  if(rgDirect>0){
    rgDirect--;
    if(r.main.mission_start!=undefined && typeof(r.level_start)=="function"){
      if(rgKind=="commando"){
        var entryFrames=[0,94,205,299,553];r.main.mission_start.gotoAndPlay(entryFrames[r.stages]);
      }else{
        r.main.mission_start.removeMovieClip();if(r.main.player==undefined)r.level_start();
      }
      rgDirect=0;
    }
  }
  if(rgKind=="commando" || rgKind=="commando-2"){
    if(rgModes.life && r.life_left!=undefined){r.life_left=100;if(r.player_life!=undefined)r.player_life=10;if(typeof(r.lives)=="number")r.lives=9;}
    if(rgModes.ammo){
      if(rgKind=="commando" && r.bomb_left!=undefined){r.slug_left=999;r.bomb_left=99;}
      else{var slots=r.main.player.gun_amr;for(var i in slots){if(slots[i][1]>0)slots[i][0]=slots[i][1];}}
    }
    if(rgModes.hit){
      for(var containerIndex=0;containerIndex<2;containerIndex++){
      var container=containerIndex==0?r.main:r.main.enemies;
      for(var name in container){
        var e=container[name];
        if(typeof(e)=="movieclip" && e!=r.main.player && typeof(e.blood)=="number" && e.blood>1){e.blood=1;for(var j=1;j<=4;j++){var part=e["g"+j];if(part.blood>1)part.blood=1;}}
      }}
    }
  }else if(rgKind=="rampage" || rgKind=="rampage-2"){
    if(rgModes.life && r.mslughealth!=undefined){r.mslughealth.gotoAndStop(1);if(r.tarmahealth!=undefined)r.tarmahealth=100;}

    if(rgModes.hit){
      var fields=["chopperhealth","tank1health","tank2health","tank3health","truck1health","truck2health","harrierhealth"];
      for(var j=0;j<fields.length;j++){var k=fields[j];if(r[k]>1)r[k]=1;}
    }
  }
}
function rgControl(kind,k,v){
  rgKind=kind;
  if(k=="menu"){
    _root.gotoAndStop(kind=="commando"||kind=="commando-2"?"game_start":(kind=="rampage"?84:117));
    return true;
  }
  if(k=="stage")return rgStage(Number(v));
  if(k=="life" || k=="ammo" || k=="hit"){rgModes[k]=Boolean(v);rgUpdate();return true;}
  return false;
}
// Diagnostic readback deliberately changes an existing game field, then observes
// the same live object with the update enabled and disabled.
function rgAudit(k){
  var r=_root;var o;var field;var low=2;var want;
  if(k=="life"){
    if(rgKind=="rampage" || rgKind=="rampage-2"){
      var meter=r.mslughealth;
      if(meter==undefined)return "missing meter";
      rgModes.life=true;meter.gotoAndStop(2);rgUpdate();var on=meter._currentframe;
      rgModes.life=false;meter.gotoAndStop(2);rgUpdate();var off=meter._currentframe;
      meter.gotoAndStop(1);return (on==1 && off==2)?"ok":"meter "+on+" "+off;
    }
    o=r;field="life_left";want=100;
  }else if(k=="ammo"){
    if(rgKind=="commando"){o=r;field="bomb_left";want=99;}
    else{var p=r.main.player;for(var n in p.gun_amr){if(p.gun_amr[n][1]>2){o=p.gun_amr[n];field=0;want=o[1];break;}}}
  }else{
    if(rgKind=="commando"){o=r.enemysAction01("敌人_普通士兵",r.main.player._x+170,r.main.player._y,5,0,-1,-100);field="blood";}
    else if(rgKind=="commando-2"){o=r.enemysAction01("德军_普通士兵",r.main.player._x+170,r.main.player._y,5,1,-1,1,-100);field="blood";}
    else{o=r;field="chopperhealth";}
    want=1;low=7;
  }
  if(o==undefined || typeof(o[field])!="number")return "missing "+k;
  var saved=o[field];rgModes[k]=true;o[field]=low;rgUpdate();var on=o[field];
  rgModes[k]=false;o[field]=low;rgUpdate();var off=o[field];o[field]=saved;
  return on==want && off==low ? "ok" : "on="+on+",off="+off+",expected="+want;
}
flash.external.ExternalInterface.addCallback("rgAudit",this,rgAudit);
flash.external.ExternalInterface.addCallback("rgControl",this,rgControl);
flash.external.ExternalInterface.addCallback("rgState",this,rgState);
setInterval(rgUpdate,40);
