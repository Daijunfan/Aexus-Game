import flash.display.Sprite;
import flash.display.MovieClip;
import flash.events.Event;
import flash.external.ExternalInterface;
import flash.system.ApplicationDomain;

class Trainer extends Sprite {
  static var active:Trainer;
  var game:MovieClip;
  var sequel:Bool=false;
  var globals:Dynamic;
  var life=false;
  var ammo=false;
  var hit=false;
  var ticks=0;
  public function new(){
    super();
    addEventListener(Event.ADDED_TO_STAGE,attached);
  }
  function attached(_:Event){
    if(active!=null)return;
    active=this;
    game=cast root;
    try { globals=ApplicationDomain.currentDomain.getDefinition("com.megaman.framework._bd176");sequel=true; } catch(_:Dynamic) {globals=ApplicationDomain.currentDomain.getDefinition("com.megaman.framework._mv383");}
    ExternalInterface.addCallback("rgControl",control);
    ExternalInterface.addCallback("rgState",state);
    ExternalInterface.addCallback("rgAudit",function(k:String):String{try{return audit(k);}catch(e:Dynamic){return Std.string(e);}});
    stage.addEventListener(Event.ENTER_FRAME,update);
  }
  function state():String{
    var lives:Dynamic=sequel?globals._re423:globals._tv182;
    var player:Dynamic=sequel && globals._mx178!=null?globals._mx178._id147:null;
    return [Std.string(ticks),Std.string(game.currentFrame),Std.string(lives),Std.string(sequel?globals._um245:0),Std.string(sequel?globals._rm221:1),Std.string(player!=null?player._gd157:-1),Std.string(player!=null?player._tb356:-1),Std.string(sequel?globals._mx178!=null:globals._wv242!=null)].join("|");
  }
  function control(kind:String,k:String,v:Dynamic):Bool{
    switch(k){
      case "life": life=v;
      case "ammo": ammo=v;
      case "hit": hit=v;
      case "menu": game.gotoAndStop(sequel?10:11);
      case "stage":

        var old:Dynamic=sequel?globals._mx178:globals._wv242;
        var f:Dynamic=ApplicationDomain.currentDomain.getDefinition("clsFla");
        if(old!=null){if(sequel){f._mx58();old._qt300();}else{f._gf29();old._bm351();}}
        if(sequel){globals._rm221=v; game.gotoAndStop(38);}
        else {f.onLoadSound(); if(game.currentFrame==21)game.gotoAndStop(11);game.gotoAndStop(21); }
      default:return false;
    }
    return true;
  }
  function audit(k:String):String{
    var w:Dynamic=sequel?globals._mx178:globals._wv242;
    if(w==null)return "missing world";
    if(k=="ammo"){
      var player:Dynamic=w._id147;
      player._gd157=3;player._tb356=2;ammo=true;update(null);
      var on=player._gd157==99 && player._tb356==99;
      ammo=false;player._gd157=7;player._tb356=8;update(null);
      return on && player._gd157==7 && player._tb356==8?"ok":"ammo slots";
    }
    var o:Dynamic=globals, field=sequel?"_re423":"_tv182", goal=9;
    if(k=="hit"){
      field=sequel?"_be24":"_na190";goal=1;o=null;
      var units:Array<Dynamic>=sequel?w._ew147:w._sf394;
      for(e in units){if(e!=null && Reflect.hasField(e,field) && Reflect.field(e,field)>0){o=e;break;}}
      if(o==null)return "no enemy yet";
    }
    var saved=Reflect.field(o,field);
    control("",k,true);Reflect.setField(o,field,7);update(null);var on=Reflect.field(o,field);
    control("",k,false);Reflect.setField(o,field,7);update(null);var off=Reflect.field(o,field);
    Reflect.setField(o,field,saved);
    return on==goal && off==7?"ok":"on="+Std.string(on)+",off="+Std.string(off);
  }
  function update(_:Event){
    ticks++;
    if(globals==null)return;
    var w:Dynamic=sequel?globals._mx178:globals._wv242;
    if(hit && w!=null){
      var units:Array<Dynamic>=sequel?w._ew147:w._sf394;
      if(units!=null)for(e in units){
        var field=sequel?"_be24":"_na190";
        if(e!=null && Reflect.hasField(e,field) && Reflect.field(e,field)>1)Reflect.setField(e,field,1);
      }
    }
    if(life){
      if(sequel){globals._re423=9;if(w!=null)w.ui._sn264(9);}
      else {globals._tv182=9;if(w!=null)w.ui._pv109(9);}
    }
    if(sequel && ammo){
      globals._um245=99;
      var world:Dynamic=globals._mx178;
      if(world!=null && world._id147!=null){
        var player:Dynamic=world._id147;
        player._gd157=99;player._tb356=99;world.ui._aw540(99);

      }
    }
  }
}
