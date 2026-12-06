package {
    import flash.display.Sprite;
    import flash.events.Event;
    import flash.events.MouseEvent;
    import flash.external.ExternalInterface;
    import flash.geom.Point;

    public class TempleBridge extends Sprite {
        private static const english:Object = {"tut_1_1": "Move Water Girl with AWD.", "tut_1_2": "Fire Boy moves with the arrow keys.", "tut_1_3": "Never mix fire and water!!!", "tut_1_4": "Green goo kills them both.", "tut_1_5": "Levers stay the way", "tut_1_6": "you leave them\u2026", "tut_1_7": "Buttons, however,", "tut_1_8": "have to be held down.", "tut_1_9": "You can interact", "tut_1_10": "with objects.", "tut_1_11": "(By the way, that green gem is the pause button!)", "tut_1_12": "Don't forget to grab some diamonds!", "tut_1_13": "Open the doors by standing in front of them.", "word_1_1": "AWD", "word_1_2": "Arrows", "word_1_3": "Water", "word_1_4": "Fire", "tut_2_1": "Shine the light on the receivers to activate the platforms.", "tut_2_2": "Push the mirrored boxes to redirect the light\u2026", "tut_2_3": "Some mirrors can rotate 90\u00b0.", "tut_2_4": "Some mirrors are more accurate than others\u2026", "tut_2_5": "Good Luck!", "tut_3_1": "Fire Boy slides on snow and ice, but Water Girl is slowed down.", "tut_3_2": "Fire Boy, however, can't climb snowy slopes.", "tut_3_3": "Neither of them can jump on ice!", "tut_3_4": "The blue light freezes the water.", "tut_3_5": "The red light melts it.", "tut_3_6": "This button is on a timer. Hurry up before the door closes!", "tut_4_1": "Use crystal portals to teleport.", "tut_4_2": "That's it!", "tut_4_3": "Some portals need to be activated.", "tut_4_4": "Portals can also teleport objects.", "tut_4_5": "Pay attention to the color of each portal: black links to black, and white links to white.", "word_4_5_1": "white", "word_4_5_2": "black", "menu_play": "Play", "menu_moreGames": "More Games", "menu_walk": "Tutorial", "menu_ice": "Ice Temple", "menu_light": "Light Temple", "menu_forest": "Forest Temple", "menu_credits": "Credits", "instr_1": "Move Water Girl with AWD.", "instr_2": "Fire Boy moves with the arrow keys.", "instr_3": "In this world, the object is to reach the exits as quickly as possible, grabbing all diamonds.", "instr_4": "This world is very similar, but here the trick is to move the characters at the same time.", "instr_5": "In this world the object is to grab the silver diamond and reach the exits.", "levelselect_mainMenu": "Main Menu", "levelselect_showNumbers": "Number Levels", "levelselect_showTimes": "Show Time", "levelselect_beginners": "Beginners", "levelselect_quality": "Quality", "levelselect_music": "Music", "levelselect_crystalTutorial": "Crystal Tutorial", "pause_retryLevel": "Try Again", "pause_resume": "Resume", "pause_mainMenu": "Main Menu", "score_time": "Time", "score_rank": "Rank", "score_continue": "Continue", "gameover_gameOver": "Game Over", "gameover_backToMenu": "Back"};
        public static function localized(key:String):String {return english[key] || key;}
        private static var game:Object;
        public static var mortal:Boolean = true;
        private static var edition:int;
        public static function install(root:Object):void {
            game = root;
            root.addEventListener(Event.ENTER_FRAME, ready);
        }
        private static function ready(e:Event):void {
            if (game.framesLoaded < game.totalFrames) return;
            game.removeEventListener(Event.ENTER_FRAME, ready);
            edition = int(game.loaderInfo.parameters.edition);
            game.stage.frameRate = 25;
            trace("Temple bridge starting, external="+ExternalInterface.available);
            if (ExternalInterface.available) {
                ExternalInterface.addCallback("templeStatus", status);
                ExternalInterface.addCallback("templeShield", shield);
                ExternalInterface.addCallback("templeUnlock", unlock);
                ExternalInterface.addCallback("templePoint", point);
                if (game.loaderInfo.parameters.test == "1") {
                    ExternalInterface.addCallback("templeContact", contact);
                    ExternalInterface.addCallback("templeChoose", choose);
                }
            }
            if (edition==2) game.kongregate={stats:{submit:function(...ignored):void{}}};
            if (edition==4) {
                var branding:Object=game.loaderInfo.applicationDomain.getDefinition("com.spilgames.bs::BrandingManager") as Class;
                game.brandingManager=branding.getInstance();
            }
            game.GameReady();
        }
        private static function shield(on:Boolean):Boolean {
            mortal = !on;
            return on;
        }
        private static function visible(obj:Object):Boolean {
            return obj != null && obj.parent != null;
        }
        private static function unlock():int {
            var stats:Array = game.The_cookie.data.stats;
            for (var i:int=0; i<stats.length; i++) if (stats[i]<0) stats[i]=0;
            if (game.The_cookie.hasOwnProperty("flush") || "flush" in game.The_cookie)
                game.The_cookie.flush();
            if (visible(game.m_mainMenu)) {
                game.removeChild(game.m_mainMenu);
                game.CreateMainMenu();
            }
            return stats.length;
        }
        private static function status():Object {
            var stats:Array = game.The_cookie.data.stats;
            var count:int;
            for each (var s:* in stats) if (s>=0) count++;
            var g:Object = game.m_level;
            var state:String = visible(g) ? "level" : visible(game.m_mainMenu) ? "map" : visible(game.m_introMenu) ? "title" : "transition";
            var o:Object = {scene:state, unlocked:count, total:stats.length, shield:!mortal, stageWidth:game.stage.stageWidth, stageHeight:game.stage.stageHeight};
            if (state=="level" && g.pers1 && g.pers2) {
                var a:Object = g.pers1.GetPosition(), b:Object = g.pers2.GetPosition();
                o.xy=[a.x,a.y,b.x,b.y]; o.dead=[g.myContactListener.deadFire,g.myContactListener.deadWater];
            }
            return o;
        }
        private static function choose(id:int):void {
            var target:Object=id<0 ? game.m_introMenu.Buttons.Starter : edition==4 ? game.m_nodeTree["node_"+id] : game.m_mainMenu["b_"+game.Translation[id]];
            target.dispatchEvent(new MouseEvent(MouseEvent.CLICK,true));
        }
        private static function point(id:int):Object {
            var target:Object;
            if (id<0) target=game.m_introMenu.Buttons.Starter;
            else if (edition==4) target=game.m_nodeTree["node_"+id];
            else target=game.m_mainMenu["node_"+(id+1)];
            if (!target) return null;
            if (id>=0) { var at:Point=target.localToGlobal(new Point(0,0)); return {x:at.x,y:at.y}; }
            var bounds:Object=target.getBounds(game.stage);
            return {x:bounds.x+bounds.width/2, y:bounds.y+bounds.height/2};
        }
        // The test uses the game's own Box2D contact listener and fixtures from the live room.
        private static function contact(fluid:String, legs:String):Object {
            var lv:Object=game.m_level, body:Object=lv.m_world.GetBodyList();
            var liquid:Object, foot:Object, shape:Object, spare:Object;
            while (body) {
                shape=body.GetShapeList();
                while (shape) {
                    if (spare==null && shape.GetUserData()==null) spare=shape;
                    if (shape.GetUserData() === fluid) liquid=shape;
                    if (shape.GetUserData() === legs) foot=shape;
                    shape=shape.GetNext();
                }
                body=body.GetNext();
            }
            var present:Boolean=liquid!=null;
            // Some first rooms contain no pools. Reuse a fixture for a synchronous
            // contact callback and immediately restore its original user data.
            if (!liquid) liquid=spare;
            if (!liquid || !foot) return {available:false};
            var saved:*=liquid.GetUserData();
            if (!present) liquid.SetUserData(fluid);
            var C:Class=game.loaderInfo.applicationDomain.getDefinition("Box2D.Collision::b2ContactPoint") as Class;
            var evt:Object=new C(); evt.shape1=liquid;evt.shape2=foot;
            try { lv.myContactListener.Add(evt); } finally { if (!present) liquid.SetUserData(saved); }
            var result:Object={available:true, originalFixture:present, fire:lv.myContactListener.deadFire,water:lv.myContactListener.deadWater};
            lv.myContactListener.deadFire=false; lv.myContactListener.deadWater=false;
            return result;
        }
    }
}
