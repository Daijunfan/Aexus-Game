import flash.display.MovieClip;
import flash.events.Event;
import flash.events.MouseEvent;
import flash.external.ExternalInterface;

@:native("classesAS3.GameLoop")
extern class FombiesOriginal extends MovieClip {
    public function new():Void;
}
class FombiesLive extends FombiesOriginal {
    public var aimPX:Float=325;
    public var aimPY:Float=283;
    public var harborBits:Int=0;
    var gameRoot:Dynamic;
    var masks:Array<Int>=[0,0];
    var prev:Array<Int>=[0,0];
    var owned:Array<Array<Bool>>;
    var reserve:Float=0;
    var pending:Int=-1;
    var wantsShop:Bool=false;
    var sequence:Int=0;
    var token:Int;
    var cooldown:Array<Int>=[0,0];
    var started:Bool=false;
    public function new(){
        super();
        gameRoot=this;
        token=Std.random(1000000000)+1;
        owned=[for(i in 0...2) [for(j in 0...12) j==0]];
        gameRoot.gameState=8;
        addEventListener(Event.ENTER_FRAME,update,false,20);
        stage.addEventListener(MouseEvent.MOUSE_MOVE,pointer);
        ExternalInterface.addCallback("harborFlags",flags);
        ExternalInterface.addCallback("harborRoom",room);
        ExternalInterface.addCallback("harborInput",input);
        ExternalInterface.addCallback("harborShop",function(){wantsShop=true;return true;});
        ExternalInterface.addCallback("harborState",state);
    }
    function pointer(e:MouseEvent){aimPX=mouseX;aimPY=mouseY;}
    function input(a:Int,b:Int):Bool{masks=[a,b];return true;}
    function room(n:Int):Bool{
        if(n<0||n>=40)return false;
        pending=n+1;return true;
    }
    function flags(n:Int):Int{
        var g:Dynamic=gameRoot.GameMain;
        if((n&2)!=0 && (harborBits&2)==0){reserve=g.gold;g.gold=999999;}
        if((n&2)==0 && (harborBits&2)!=0){g.gold=reserve;}
        harborBits=n&7;moneyLabel();return harborBits;
    }
    function moneyLabel(){
        var g:Dynamic=gameRoot.GameMain;
        if(gameRoot.weaponScreen!=null){gameRoot.weaponScreen.shop.myMoneyTxt.text=(harborBits&2)!=0 ? "Unlimited" : "$"+g.gold;}
        else if(g.statsMc!=null){g.statsMc.setMoney();}
    }
    function state():String{
        var g:Dynamic=gameRoot.GameMain;
        var s=token+"|"+sequence+"|"+harborBits+"|"+g.levelNumber+"|"+g.energy+"|"+g.gold+"|"+(gameRoot.weaponScreen!=null?"shop":"battle")+"|"+aimPX+","+aimPY;
        if(g.crossHairMc2!=null)s+="|"+g.crossHairMc2.x+","+g.crossHairMc2.y;else s+="|-";
        for(i in 0...2){
            var record:Dynamic=gameRoot.playersArray[i],p:Dynamic=record.playerObject;
            s+="|"+record.gunTypeIndex+","+record.bulletsUsed+","+(p==null?"-":p.currentAmmo)+","+record.bulletsArray[record.gunTypeIndex];
        }
        return s;
    }
    function begin(level:Int){
        var g:Dynamic=gameRoot.GameMain;g.levelNumber=level;
        g.setupGame();gameRoot.gameState=3;
        if(gameRoot.playersArray[1].playerObject==null)g.setupPlayer2();
        gameRoot.stage.addEventListener(MouseEvent.MOUSE_DOWN,gameRoot.mouseLeftClick);
        gameRoot.stage.addEventListener(MouseEvent.MOUSE_UP,gameRoot.mouseLeftUpClick);
        started=true;
    }
    function update(e:Event){
        sequence++;
        var g:Dynamic=gameRoot.GameMain;
        if(!started){
            if(framesLoaded<3)return;
            gotoAndStop(3);
            begin(pending<1?1:pending);pending=-1;
        }
        var shop:Dynamic=gameRoot.weaponScreen;
        if(wantsShop && pending<0){
            if(shop!=null)wantsShop=false;else if(gameRoot.playersArray[0].playerObject!=null && g.levelNumber<40)g.levelComplete();
        }
        if(pending>0){
            if(shop!=null && shop.parent!=null){
                g.levelNumber=pending-1;pending=-1;wantsShop=false;gameRoot.weaponScreenDone();
            }else if(shop==null && gameRoot.playersArray[0].playerObject!=null){
                if(g.levelNumber>=40)g.levelNumber=39;
                g.levelComplete();
            }
        }
        if(shop==null && gameRoot.gameState==3 && g.crossHairMc!=null && g.crossHairMc.stage!=null && gameRoot.playersArray[0].playerObject!=null && gameRoot.playersArray[1].playerObject==null)g.setupPlayer2();
        if((harborBits&2)!=0 && g.gold!=999999){
            if(g.gold>999999)reserve+=g.gold-999999;
            g.gold=999999;moneyLabel();
        }
        for(i in 0...2){
            var record:Dynamic=gameRoot.playersArray[i],p:Dynamic=record.playerObject;
            owned[i][Std.int(record.gunTypeIndex)]=true;
            if(shop!=null || gameRoot.gameState!=3 || p==null){prev[i]=masks[i];continue;}
            var mask=masks[i],edge=mask & ~prev[i];prev[i]=mask;
            var dx=((mask>>1)&1)-(mask&1),dy=((mask>>3)&1)-((mask>>2)&1);
            if(i==0){
                aimPX=Math.max(4,Math.min(756,aimPX+dx*7));
                aimPY=Math.max(4,Math.min(475,aimPY+dy*7));
            }else{
                p.keyDX=dx<0?"left":dx>0?"right":"";
                p.keyDY=dy<0?"up":dy>0?"down":"";
            }
            if((edge&96)!=0){
                var dir=(edge&64)!=0?1:-1,old=Std.int(record.gunTypeIndex);
                for(j in 1...13){
                    var w=(old+j*dir+24)%12;
                    if(owned[i][w] && w!=old){
                        record.gunTypeIndex=w;p.gunTypeIndex=w;p.mC.gotoAndStop(w+1);p.reload();
                        if(g.statsMc!=null)g.statsMc.setAmmo(p);
                        break;
                    }
                }
            }
            if((harborBits&4)!=0 && (p.reloading || p.currentAmmo<=0)){
                p.reloading=false;p.animMc.gotoAndStop(1);p.currentAmmo=gameRoot.GameData.gunData[p.gunTypeIndex][5];
            }
            cooldown[i]--;
            if((mask&16)!=0 && cooldown[i]<=0){
                if((harborBits&4)!=0 && p.animMc.currentFrame==3)p.animMc.gotoAndStop(1);
                p.fireGun();cooldown[i]=(harborBits&4)!=0?2:6;
            }
        }
    }
    public static function main(){}
}
