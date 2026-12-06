import AppKit
import GameController

struct Hit {
    let frame:NSRect, action:()->Void
}
@MainActor
final class Surface:NSView {
    let game:Harbor
    var onKeys:(()->Void)?,onAssist:(()->Void)?,onMovie:((String)->Void)?,onLobby:(()->Void)?
    var edition="boxhead"
    var movie=false,paused=false, keyBits=[0,0],padBits=[0,0],held=Set<UInt16>()
    var slots:[GCController?]=[nil,nil], actions=[Hit](), stageArt=[Int:NSImage]()
    private var timer:Timer?,previous=0.0,accum=0.0,padEdges=[0,0]
    var shopCursor=1,muted=false
    var sound:HarborSound?
    var onMute:(()->Void)?
    init(game:Harbor){self.game=game;super.init(frame:NSRect(x:0,y:0,width:1120,height:640))}
    required init?(coder:NSCoder){fatalError()}
    override var isFlipped:Bool{true}
    override var acceptsFirstResponder:Bool{true}
    var fit:Double{min(bounds.width/1120,bounds.height/640)}
    var ox:Double{(bounds.width-1120*fit)/2}
    var oy:Double{(bounds.height-640*fit)/2}
    func animate(){
        timer?.invalidate();previous=ProcessInfo.processInfo.systemUptime
        let t=Timer(timeInterval:Harbor.step,target:self,selector:#selector(frameTick),userInfo:nil,repeats:true)
        t.tolerance=0.0004;RunLoop.main.add(t,forMode:.common);timer=t
    }
    func stop(){timer?.invalidate();timer=nil}
    func clear(){held=[];keyBits=[0,0];padBits=[0,0];padEdges=[0,0];game.masks=[0,0]}
    @objc func frameTick(){
        let now=ProcessInfo.processInfo.systemUptime,dt=now-previous;previous=now
        guard !movie,window?.isVisible==true else{return}
        if window?.isKeyWindow==true {samplePads()}else{clear()}
        guard !paused else{return}
        let shots=game.heroes.map(\.shots),oldPhase=game.phase
        accum+=min(dt,0.10)
        while accum>=Harbor.step{game.masks=zip(keyBits,padBits).map{$0 | $1};game.tick();accum-=Harbor.step}
        if !muted && sound != nil {
            for i in 0..<2 where game.heroes[i].shots>shots[i]{sound?.play(game.heroes[i].gun,player:i)}
            if oldPhase == .combat && game.phase == .shop{sound?.play(4)}
        }
        if oldPhase != game.phase || game.phase == .combat || game.noticeTime>0 || game.phase == .shop {needsDisplay=true}
    }
    func samplePads(){
        let list=GCController.controllers().filter{$0.extendedGamepad != nil}
        for i in 0..<2 where !list.contains(where:{$0 === slots[i]}){slots[i]=nil}
        for c in list where !slots.contains(where:{$0 === c}){if let i=slots.firstIndex(where:{$0==nil}){slots[i]=c}}
        for i in 0..<2 {
            guard let p=slots[i]?.extendedGamepad else{padBits[i]=0;padEdges[i]=0;continue}
            let x=p.leftThumbstick.xAxis.value,y=p.leftThumbstick.yAxis.value
            let states=[x < -0.35 || p.dpad.left.isPressed,x>0.35 || p.dpad.right.isPressed,y>0.35 || p.dpad.up.isPressed,y < -0.35 || p.dpad.down.isPressed,p.buttonA.isPressed || p.rightTrigger.isPressed,p.leftShoulder.isPressed,p.rightShoulder.isPressed,p.buttonMenu.isPressed,p.buttonY.isPressed]
            let bits=states.enumerated().reduce(0){$1.element ? $0 | (1<<$1.offset):$0}
            let edge=bits & ~padEdges[i];padEdges[i]=bits;padBits[i]=bits
            if game.phase == .lobby && edge&16 != 0{game.start();needsDisplay=true}
            else if game.phase == .shop {
                if edge&3 != 0{shopCursor=(shopCursor+(edge&1 != 0 ? 5:1))%6}
                if edge&16 != 0{game.shopPlayer=i;_=game.purchase(shopCursor)}
                if edge&256 != 0{game.advance()}
            } else if edge&128 != 0 && game.phase == .combat{paused.toggle();needsDisplay=true}
        }
    }
    static let bindings:[[UInt16:Int]]=[
        [0:1,2:2,13:4,1:8,3:16,49:16,12:32,14:64],
        [123:1,124:2,126:4,125:8,36:16,76:16,82:16,33:32,83:32,30:64,84:64]]
    func key(_ code:UInt16,_ down:Bool,_ repeated:Bool=false){
        if down{held.insert(code)}else{held.remove(code)}
        keyBits=Self.bindings.map{map in held.reduce(0){$0 | (map[$1] ?? 0)}}
        guard down && !repeated else{return}
        switch code{
        case 46:onMute?()
        case 40:onKeys?()
        case 8:onAssist?()
        case 35 where game.phase == .combat:paused.toggle()
        case 36 where game.phase == .lobby:game.start()
        case 48 where game.phase == .shop:game.shopPlayer=1-game.shopPlayer
        case 36 where game.phase == .shop:game.advance()
        case 18,19,20,21,23,22:
            if game.phase == .shop,let j=[18,19,20,21,23,22].firstIndex(of:Int(code)){_=game.purchase(j)}
        default:break
        }
        needsDisplay=true
    }
    override func keyDown(with e:NSEvent){if !e.modifierFlags.contains(.command){key(e.keyCode,true,e.isARepeat)}else{super.keyDown(with:e)}}
    override func keyUp(with e:NSEvent){key(e.keyCode,false)}
    override func mouseDown(with e:NSEvent){
        let v=convert(e.locationInWindow,from:nil),pt=NSPoint(x:(v.x-ox)/fit,y:(v.y-oy)/fit)
        if let hit=actions.reversed().first(where:{$0.frame.contains(pt)}){hit.action();needsDisplay=true}
    }
    func button(_ name:String,_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ style:Int=0,_ act:@escaping ()->Void){
        let fill=style==1 ? Art.ember:(style==2 ? "29524F":"25343D")
        Art.box(x,y,w,h,fill,7);Art.text(name,x+12,y+(h-19)/2,14,style==1 ? "19262A":"E7F0E9",.semibold)
        actions.append(Hit(frame:NSRect(x:x,y:y,width:w,height:h),action:act))
    }
    func background(){
        let n=game.stage
        if stageArt[n]==nil {
            let im=NSImage(size:NSSize(width:1120,height:554),flipped:true){_ in Art.scene(n);return true}
            stageArt[n]=im
        }
        stageArt[n]?.draw(in:NSRect(x:0,y:0,width:1120,height:554),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
    }
    override func draw(_ dirtyRect:NSRect){
        Art.color("101A22").setFill();bounds.fill();actions=[]
        Art.scoped(ox,oy,fit,fit){
            if !movie {
                if game.phase == .lobby {lobby()}
                else {
                    background();actors();hud()
                    if game.phase == .shop {shop()}
                    if game.phase == .fallen || game.phase == .rescued {ending()}
                    if paused{Art.box(0,52,1120,588,"0B1820",0,0.71);Art.text("已暂停",487,264,44,Art.cream,.bold);button("继续行动   P",478,347,153,40,1){self.paused=false}}
                }
            }
            Art.box(0,0,1120,52,"132029");Art.box(0,51,1120,1,"41515A")
            Art.poly([V(24,34),V(34,14),V(40,14),V(32,34)],Art.ember)
            Art.poly([V(35,34),V(45,14),V(51,14),V(43,34)],Art.mint)
            Art.text("双人英雄",62,13,19,Art.cream,.bold)
            Art.text(movie ? (edition=="fombies" ? "FOMBIES   /   2010":"BOXHEAD   /   2PLAY ROOMS"):"EMBER HARBOR   /   CO-OP",162,19,11,"9BAEAD",.medium,mono:true)
            button(muted ? "声音：关":"声音：开",660,9,96,34){self.onMute?()}
            if movie || game.phase != .lobby {button("返回大厅",770,9,92,34){self.onLobby?()}}
            button("实时辅助",874,9,96,34){self.onAssist?()}
            button("双人键位",982,9,108,34){self.onKeys?()}
        }
    }
    func lobby(){
        background()
        Art.box(0,52,1120,500,"0E1B25",0,0.12)
        Art.poly([V(0,52),V(578,52),V(469,554),V(0,554)],"172630",0.96)
        Art.poly([V(575,52),V(583,52),V(474,554),V(466,554)],"E5A76E",0.7)
        Art.text("双人合作战役   /   LOCAL CO-OP",47,91,13,Art.mint,.semibold,mono:true)
        Art.text("余烬港",41,132,83,Art.cream,.black)
        Art.text("EMBER HARBOR",47,240,34,Art.ember,.heavy,mono:true)
        Art.box(48,300,55,3,Art.ember)
        Art.text("守住码头，带搭档撤到灯塔。",48,327,23,Art.cream,.semibold)
        Art.text("每清空一处街区，补给站就会开放。",49,371,16,"C2CFCC")
        Art.text("共用赏金，分别配枪。靠近倒地的队友可以救援。",49,399,15,"B0C2C1")
        button("开始双人战役    →",48,466,196,48,1){self.paused=false;self.game.start()}
        Art.figure(V(744,481),0,-1,3.3,1.2,1)
        Art.figure(V(842,460),1,1,3.08,3,3)
        Art.figure(V(1048,385),2,-1,1.12,0.8)
        Art.figure(V(986,357),3,-1,0.9,2)
        Art.box(0,554,1120,86,"192832");Art.box(0,554,1120,2,"597070")
        Art.text("Flash 原作",22,580,16,Art.mint,.bold)
        Art.box(132,568,1,56,"41535C")
        Art.text("FOMBIES",153,566,21,Art.cream,.bold,mono:true)
        Art.text("双人守摊 · 40 关 · 关间枪店",153,602,14,"B6C5C2")
        button("游玩   →",408,575,102,40,2){self.onMovie?("fombies")}
        Art.box(535,568,1,56,"41535C")
        Art.text("BOXHEAD  /  2PLAY ROOMS",558,566,20,Art.cream,.bold,mono:true)
        Art.text("僵尸危机 · 合作房间 · 连杀解锁",558,602,14,"B6C5C2")
        button("游玩   →",984,575,106,40,2){self.onMovie?("boxhead")}
    }
    func actors(){
        var order=game.walkers.map{($0.pos.y,$0.id,false)}
        order+=game.heroes.indices.map{(game.heroes[$0].pos.y,$0,true)}
        for (_,id,hero) in order.sorted(by:{$0.0<$1.0}){
            if hero{
                let h=game.heroes[id],c=id==0 ? Art.ember:Art.mint
                if h.hp<=0 {Art.ellipse(h.pos.x-14,h.pos.y-7,31,12,c);Art.text("救援 "+String(Int(h.revive/1.4*100))+"%",h.pos.x-22,h.pos.y-32,12,c,.bold);continue}
                Art.figure(h.pos,id,h.face,1.02,h.stride,h.gun,h.flash>0)
                Art.box(h.pos.x-14,h.pos.y-78,28,16,"172630",4);Art.text("P"+String(id+1),h.pos.x-9,h.pos.y-78,11,c,.bold,mono:true)
            }else if let z=game.walkers.first(where:{$0.id==id}){
                let near=game.heroes.min{($0.pos-z.pos).length<($1.pos-z.pos).length}!
                Art.figure(z.pos,z.kind+2,near.pos.x>=z.pos.x ? 1:-1,0.97,Double(game.ticks)*0.081+Double(z.id),0,false,z.wound>0)
            }
        }
        for b in game.bolts {let end=b.p-b.v.unit*15;Art.line(end.x,end.y,b.p.x,b.p.y,b.team==0 ? "FFD195":"A9F8E3",2.4)}
        for f in game.flecks {Art.box(f.p.x,f.p.y,3,2,f.tone==0 ? Art.ember:Art.mint)}
    }
    func hud(){
        let s=Stage.all[game.stage]
        Art.box(20,68,298,71,"152630",7,0.93);Art.box(20,77,3,51,Art.ember)
        Art.text("街区 "+s.code+"  /  "+s.district,34,77,11,Art.mint,.medium,mono:true);Art.text(s.name,34,98,25,Art.cream,.bold)
        Art.box(897,67,203,66,"152630",7,0.93);Art.text("已清除",912,77,12,"BFCDCB",.medium)
        Art.text(String(format:"%02d  /  %02d",game.kills,game.quota),912,96,22,Art.cream,.bold,mono:true)
        Art.box(0,554,1120,86,"15232D");Art.box(0,554,1120,2,"617477")
        for i in 0..<2 {
            let x=Double(i*397+24),h=game.heroes[i],c=i==0 ? Art.ember:Art.mint
            Art.text("P"+String(i+1),x,570,26,c,.bold,mono:true);Art.text(Gun.all[h.gun].title,x+55,571,18,Art.cream,.semibold)
            Art.text(h.reload>0 && !game.assist.ammo ? "换弹中" : (game.assist.ammo ? "∞":"\(h.rounds[h.gun]) / \(Gun.all[h.gun].clip)"),x+207,574,14,c,.semibold,mono:true)
            Art.box(x+55,608,219,5,"3C4B51",2);Art.box(x+55,608,219*h.hp/100,5,c,2)
        }
        Art.text("小队赏金",858,569,13,"A7BABD",.medium)
        Art.text(game.assist.cash ? "∞":"₵  "+String(game.wallet),856,589,23,Art.cream,.bold,mono:true)
    }
    func shop(){
        Art.box(0,52,1120,588,"101D26",0,0.84)
        Art.box(119,73,882,544,"20313A",13);Art.box(119,73,882,4,Art.ember)
        Art.text("FIELD SUPPLY   /   街区 "+Stage.all[game.stage].code+" 已肃清",148,96,13,Art.mint,.bold,mono:true)
        Art.text("补给站",145,124,43,Art.cream,.heavy)
        Art.text("小队赏金   "+(game.assist.cash ? "∞":"₵ "+String(game.wallet)),716,134,21,Art.ember,.bold)
        for i in 0..<2 {button("为 P"+String(i+1)+" 配装",149+Double(i*136),192,124,35,game.shopPlayer==i ? 2:0){self.game.shopPlayer=i}}
        for n in 0..<6 {
            let x=149+Double(n%3)*277,y=246+Double(n/3)*106,h=game.heroes[game.shopPlayer]
            let title=n<4 ? Gun.all[n].title:(n==4 ? "火力强化":"护甲强化")
            let rank=n==4 ? h.damage:h.armor
            let detail=n<4 ? (h.owns[n] ? (h.gun==n ? "已装备":"点击装备"):"₵ "+String(Gun.all[n].price)) : (rank==3 ? "已满级":"LV \(rank) / 3   ·   ₵ \(70+rank*55)")
            Art.box(x,y,255,89,"30434C",7);Art.text(n<4 ? Gun.all[n].code:(n==4 ? "DMG":"ARM"),x+14,y+10,12,Art.mint,.bold,mono:true)
            Art.text(title,x+14,y+30,19,Art.cream,.bold);Art.text(detail,x+14,y+59,14,Art.ember,.semibold)
            if shopCursor==n{Art.box(x,y+10,3,64,Art.ember)}
            actions.append(Hit(frame:NSRect(x:x,y:y,width:255,height:89),action:{self.shopCursor=n;_=self.game.purchase(n)}))
        }
        Art.text(game.noticeTime>0 ? game.notice:"点击物品购买或装备，Tab 切换队员。",149,484,15,Art.cream)
        button(game.stage==5 ? "全队撤离   →":"前往下一街区   →",737,531,210,46,1){self.game.advance()}
    }
    func ending(){
        Art.box(0,52,1120,588,"15232D",0,0.86)
        Art.text(game.phase == .rescued ? "全队成功撤离":"小队失联",390,206,50,Art.cream,.heavy)
        Art.text("清除感染者  "+String(game.totalKills),456,297,21,Art.mint,.semibold)
        button("重新开始战役",462,380,185,46,1){self.game.start()}
    }
}
