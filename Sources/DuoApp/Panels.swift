import AppKit

@MainActor
final class SidePanel:NSPanel {
    static func make(_ view:Guide,maxHeight:Double)->SidePanel{
        let sz=NSSize(width:360,height:min(view.bounds.height,maxHeight))
        let p=SidePanel(contentRect:NSRect(origin:.zero,size:sz),styleMask:[.titled,.closable,.nonactivatingPanel,.utilityWindow],backing:.buffered,defer:false)
        p.appearance=NSAppearance(named:.darkAqua)
        p.title=view.mode == .keys ? "双人键位与武器":"实时辅助与选关"
        p.isReleasedWhenClosed=false;p.becomesKeyOnlyIfNeeded=true;p.hidesOnDeactivate=false
        let scroll=NSScrollView(frame:NSRect(origin:.zero,size:sz))
        scroll.hasVerticalScroller=true;scroll.scrollerStyle = .overlay;scroll.drawsBackground=false;scroll.documentView=view
        p.contentView=scroll;return p
    }
    override var canBecomeKey:Bool{false}
    override var canBecomeMain:Bool{false}
}
enum GuideMode {case keys, assist}
@MainActor
final class Guide:NSView {
    let mode:GuideMode,game:Harbor
    let fombies:Bool
    var supply:(()->Void)?
    var movie:Bool
    var change:((Int)->Void)?,jump:((Int)->Void)?
    var bits:Int,actions=[Hit](), selection:Int?
    init(_ mode:GuideMode,_ game:Harbor,_ movie:Bool,_ bits:Int,edition:String="boxhead"){
        self.mode=mode;self.game=game;self.movie=movie;self.bits=bits;fombies=movie && edition=="fombies"
        super.init(frame:NSRect(x:0,y:0,width:360,height:mode == .keys ? 757:(fombies ? 1485:541)))
    }
    required init?(coder:NSCoder){fatalError()}
    override var isFlipped:Bool{true}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
    override func mouseDown(with e:NSEvent){
        let pt=convert(e.locationInWindow,from:nil)
        actions.first(where:{$0.frame.contains(pt)})?.action()
    }
    func cap(_ key:String,_ x:Double,_ y:Double,_ w:Double=30){
        Art.box(x,y+2,w,25,"111E27",4);Art.box(x,y,w,24,"50616A",4);Art.box(x+1,y+1,w-2,21,"344650",3)
        let f=NSFont.monospacedSystemFont(ofSize:12,weight:.semibold)
        let width=(key as NSString).size(withAttributes:[.font:f]).width
        Art.text(key,x+(w-width)/2,y+4,12,"F2EFE1",.semibold,mono:true)
    }
    func player(_ i:Int,_ y:Double){
        let c=i==0 ? Art.ember:Art.mint
        Art.box(18,y,324,149,"23353F",10)
        Art.box(30,y+12,38,26,i==0 ? "624739":"294F4F",5);Art.text("P"+String(i+1),38,y+16,13,c,.bold,mono:true)
        Art.text(i==0 ? "左侧键区":"右侧键区",80,y+14,16,Art.cream,.semibold)
        let labels=i==0 ? ["W","A","S","D"]:["↑","←","↓","→"]
        for j in 0..<4 {cap(labels[j],34+Double(j*34),y+48)}
        Art.text(fombies ? "移动准星":"移动",184,y+51,14,"C5D3D0")
        cap(i==0 ? "F":"↵",34,y+81,41);Art.text("攻击",90,y+83,14,"C5D3D0")
        cap(i==0 ? "Q":"[",34,y+114);cap(i==0 ? "E":"]",69,y+114);Art.text("上一把 / 下一把武器",113,y+116,14,"C5D3D0")
    }
    override func draw(_ dirtyRect:NSRect){
        actions=[];Art.box(0,0,bounds.width,bounds.height,"182731")
        Art.text(mode == .keys ? "FIELD MANUAL":"LIVE ASSIST",20,17,12,Art.mint,.semibold,mono:true)
        Art.text(mode == .keys ? "双人键位":"实时辅助",18,41,32,Art.cream,.heavy)
        if mode == .keys{
            player(0,98);player(1,259)
            Art.box(18,422,324,131,"23353F",10);Art.text("双手柄",33,436,17,Art.cream,.bold)
            Art.text("左摇杆或十字键移动，A 或 RT 攻击。",33,469,14,"CAD6D2")
            Art.text("LB / RB 切换武器，Menu 暂停。",33,495,14,"CAD6D2")
            Art.text(movie ? "两只已连接手柄分别控制 P1、P2。":"补给站用左右选择，A 购买，Y 出发。",33,521,14,Art.mint)
            Art.box(18,566,324,172,"23353F",10);Art.text("武器与补给",33,580,17,Art.cream,.bold)
            let rows=fombies ? ["守住甜甜圈摊，瞄准变异动物或飞起的金币。","关间商店可分别购买武器、弹药或强化。","在战斗中可轮换本局已购枪械。","共享摊位耐久，P 暂停，C 辅助，K 键位。"] : movie ? ["原作靠连续击杀解锁武器和强化。","手枪可反复点射，乌兹适合按住扫射。","补给箱补充弹药；没有金币商店。","P 暂停，C 打开辅助，K 打开键位。"]:["手枪点射，霰弹枪近距离散射。","冲锋枪连射，步枪对付重型感染者。","弹匣打空自动装填，靠近倒地队友救援。","补给站 Tab 换人，1–6 购买，↵ 出发。"]
            for (j,s) in rows.enumerated(){Art.text(s,33,617+Double(j*26),13,"C7D4D1")}
        }else{
            let names=["双人无限生命",movie && !fombies ? "开放全部武器":"无限金币", "无限弹药"]
            let details=[fombies ? "保护两人共用的摊位耐久":"两名队员同时生效",movie && !fombies ? "原作无货币，临时领取整套武器":"购买物品时保留小队赏金",movie ? "弹药补满，解除射击等待":"免消耗，跳过装填等待"]
            for i in 0..<3 {
                let y=97+Double(i*65),on=bits & (1<<i) != 0
                Art.box(18,y,324,56,"23353F",8);Art.text(names[i],32,y+7,16,Art.cream,.semibold);Art.text(details[i],32,y+32,12,"A5B9B9")
                Art.box(282,y+15,45,25,on ? "488B78":"48575F",13);Art.ellipse(on ? 304:285,y+18,19,19,on ? "DCF6DE":"B9C8C5")
                actions.append(Hit(frame:NSRect(x:18,y:y,width:324,height:56),action:{self.bits ^= 1<<i;self.change?(self.bits);self.needsDisplay=true}))
            }
            if fombies{
                Art.box(18,300,324,36,"355951",6);Art.text("进入原作补给商店    →",31,308,14,Art.cream,.semibold)
                actions.append(Hit(frame:NSRect(x:18,y:300,width:324,height:36),action:{self.supply?()}))
            }
            Art.text(fombies ? "选择防守关卡" : (movie ? "原作合作房间":"战役选关"),20,fombies ? 348:304,18,Art.cream,.bold)
            let rooms=fombies ? (1...40).map{"关卡 "+String($0)} : movie ? ["房间 01","房间 02","房间 03","房间 04"]:Stage.all.map(\.name)
            for (i,name) in rooms.enumerated(){
                let x=18+Double(i%2)*165,y=(fombies ? 389.0:345.0)+Double(i/2)*53
                let selected=movie ? selection==i : game.phase != .lobby && game.stage==i
                Art.box(x,y,155,43,selected ? "385D58":"2C404A",7)
                Art.text(String(format:"%02d",i+1),x+10,y+14,12,Art.mint,.semibold,mono:true);Art.text(name,x+38,y+10,15,Art.cream,.semibold)
                actions.append(Hit(frame:NSRect(x:x,y:y,width:155,height:43),action:{self.selection=i;self.jump?(i);self.needsDisplay=true}))
            }
            Art.text(fombies ? "点选关卡后，小队携原有装备转场。" : (movie ? "点击房间进入新的双人战场。":"选关后保留本局资金及已购装备。"),20,fombies ? 1463:506,12,"ADC2BE")
        }
    }
}
