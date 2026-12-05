import Foundation
import OldGamesArcadeCore

// Original vector art, 120 Hz fixed-step controls.
private protocol BFInstruments: ArcadeAudioSource {
    var pendingTones: [ArcadeTone] { get set }
}
private extension BFInstruments {
    func note(_ hz: Double, _ length: Double, _ gain: Double, _ voice: Int) {
        if pendingTones.count < 12 { pendingTones.append(ArcadeTone(hz,length,gain,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let batch=pendingTones
        pendingTones.removeAll(keepingCapacity:true)
        return batch
    }
}
private struct BFPellet {
    var x: Double, y: Double, dx: Double, dy: Double
    var damage: Int = 1
    mutating func fly() { x += dx; y += dy }
    var gone: Bool { x < -40 || x > 1000 || y < -50 || y > 590 }
}
private func bfAxis(_ input: InputFrame, _ neg: Button, _ pos: Button) -> Double {
    (input.held.contains(pos) ? 1.0 : 0.0) - (input.held.contains(neg) ? 1.0 : 0.0)
}
private func bfClamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, x)) }
private func bfStage(_ level: Int) -> Int { min(3, max(1, level)) }
private func bfMeter(_ c: Canvas, _ x: Double, _ y: Double, _ width: Double, _ ratio: Double, _ color: UInt32) {
    c.rect(x,y,width,6,0x2a3546); c.rect(x,y,width*bfClamp(ratio,0,1),6,color)
}
private func bfPanel(_ c: Canvas, _ name: String, _ subtitle: String, _ tint: UInt32, _ rows: [(String,String)], _ state: Outcome) {
    c.rect(714,0,246,540,0x101826); c.rect(714,0,3,540,tint)
    c.text(subtitle,740,34,12,tint); c.text(name,740,61,27,0xf0f5fa)
    for (i,row) in rows.enumerated() {
        let y=129.0+Double(i)*68
        c.rect(740,y-10,190,1,0x314052); c.text(row.0,740,y,12,0x96a9c0)
        c.text(row.1,740,y+18,19,0xe8f1fa)
    }
    if state != .playing { c.text(state == .won ? "作战成功   ·   R 重开" : "作战失败   ·   R 重开",740,488,16,tint) }
}
private func bfStars(_ c: Canvas, _ tick: Int) {
    for n in 0..<88 {
        let x=Double((n*317+23)%710), y=Double((n*149+tick/(2+n%4))%540)
        c.rect(x,y,n%5 == 0 ? 3 : 1.5,2,n%4 == 0 ? 0xe1bc78 : 0x7f95cf)
    }
}

let bossFlight: [Cartridge] = [
    Cartridge("pack05-09","大蜜蜂","Galaga","飞行射击","左右移动，动作键射击。被蓝色牵引束俘获后，用备用机击落出列的蜂王，可救回战机组成双机。",make:{ BeeRescue($0) },demo:{ t in
        InputFrame(held:t < 35 ? [.left,.action] : [.action])
    }),
    Cartridge("pack05-10","战国ACE","Sengoku Ace","飞行射击","方向键飞行，动作键发射式符。按住副键聚气，松开召唤火鸟。近身击破可补充护符。",make:{ ShrineRaid($0) },demo:{ t in
        var h: Set<Button> = [.action]; if t < 55 { h.insert(.up) }; if t < 80 { h.insert(.alt) }; return InputFrame(held:h)
    }),
    Cartridge("pack05-11","怒首领蜂","DoDonPachi","飞行射击","轻点动作键扇射，长按转为集中激光；激光持续命中重甲可维持连击。副键释放蜂弹。",make:{ ChainRaid($0) },demo:{ t in
        var h: Set<Button> = t > 28 || t%9 < 4 ? [.action] : []
        if t < 25 { h.insert(.right) }; return InputFrame(held:h, pressed:t < 29 && t%9 == 0 ? [.action] : [])
    }),
    Cartridge("pack05-12","太空战斗机","Darius","飞行射击","方向移动，动作键水平射击，副键投弹。拆毁机械鱼的武装与核心后，在右侧上下门选择航路。",make:{ SilverHawkDive($0) },demo:{ t in
        var h: Set<Button> = [.action,.alt]; if t < 50 { h.insert(.right) }; if t < 25 { h.insert(.up) }; return InputFrame(held:h)
    })
]

private struct BeeUnit {
    let slot: Int
    var hp: Int, dive = -1, originX = 0.0, targetX = 0.0
    var queen: Bool { slot == 2 || slot == 5 }
}
private final class BeeRescue: ArcadeGame, BFInstruments {
    var pendingTones: [ArcadeTone] = []
    let stage: Int
    var score=0, outcome=Outcome.playing
    private var tick=0, cooldown=0, reserve=2, shield=0, captor: Int?, twin=false
    private var x=354.0, swarm=[BeeUnit](), shots=[BFPellet](), bombs=[BFPellet]()
    init(_ level: Int) { stage=bfStage(level); reset() }
    private func reset() {
        pendingTones.removeAll(keepingCapacity:true)
        tick=0; cooldown=0; reserve=2; shield=0; captor=nil; twin=false; x=354
        score=0; outcome = .playing; shots=[]; bombs=[]
        swarm=(0..<(8*(2+stage))).map { BeeUnit(slot:$0,hp:$0==2 || $0==5 ? 3 : 1) }
    }
    var stateKey: String { "\(Int(x))/\(reserve)/\(captor ?? -1)/\(twin)/\(score)/\(shots.count)/\(swarm.map{ $0.hp })" }
    private func home(_ slot: Int) -> (Double,Double) {
        let col=Double(slot%8)-3.5
        return (355+col*(52+4*sin(Double(tick)/112))+32*sin(Double(tick)/144),76+Double(slot/8)*43)
    }
    private func pos(_ b: BeeUnit) -> (Double,Double) {
        let (hx,hy)=home(b.slot)
        guard b.dive >= 0 else { return (hx,hy) }
        let t=Double(b.dive)
        if b.queen {
            if t<80 { return (b.originX+(b.targetX-b.originX)*t/80,hy+(222-hy)*t/80) }
            if t<235 { return (b.targetX,222) }
            let p=bfClamp((t-235)/95,0,1)
            return (b.targetX+(hx-b.targetX)*p,222+(hy-222)*p)
        }
        let p=t/211
        return (b.originX+(b.targetX-b.originX)*sin(.pi*p)+80*sin(2 * .pi*p),hy+390*sin(.pi*p))
    }
    private func wound() {
        if shield>0 { return }
        if twin { twin=false } else if reserve>0 { reserve-=1 } else { outcome = .lost }
        note(98,0.15,0.12,3); bombs.removeAll(); shield=140
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        tick+=1; cooldown=max(0,cooldown-1); shield=max(0,shield-1)
        x=bfClamp(x+bfAxis(i,.left,.right)*3,26,684)
        if cooldown==0 && (i.held.contains(.action) || i.pressed.contains(.action)) {
            for offset in twin ? [-12.0,12.0] : [0.0] { shots.append(BFPellet(x:x+offset,y:473,dx:0,dy:-5.5)) }; cooldown=19; note(twin ? 1120 : 880,0.035,0.065,0)
        }
        if tick%440==80, let k=swarm.firstIndex(where:{ $0.queen && $0.dive<0 && ($0.slot == captor || captor == nil) }) {
            swarm[k].originX=home(swarm[k].slot).0; swarm[k].targetX=x; swarm[k].dive=0
        }
        if tick%(155-20*stage)==1 {
            let available=swarm.indices.filter { !swarm[$0].queen && swarm[$0].dive<0 }
            if !available.isEmpty {
                let k=available[(tick/50)%available.count]; swarm[k].originX=home(swarm[k].slot).0
                swarm[k].targetX=x; swarm[k].dive=0
            }
        }
        for k in swarm.indices where swarm[k].dive >= 0 {
            swarm[k].dive+=1
            let b=swarm[k], (bx,by)=pos(b)
            if b.queen && b.dive==208 && abs(bx-x)<57 && captor == nil && shield==0 && !twin {
                if reserve>0 { note(155,0.19,0.12,1); reserve-=1; captor=b.slot; shield=110; x=bx>352 ? 145 : 565 } else { outcome = .lost }
            }
            if !b.queen && abs(bx-x)<15 && abs(by-484)<19 { wound() }
            if b.dive>(b.queen ? 330 : 211) { swarm[k].dive = -1 }
        }
        if tick%(96-stage*13)==0 && !swarm.isEmpty {
            let b=swarm[(tick/20)%swarm.count], (bx,by)=pos(b)
            bombs.append(BFPellet(x:bx,y:by,dx:bfClamp((x-bx)/150,-1.5,1.5),dy:2.2+Double(stage)*0.25))
        }
        for k in shots.indices.reversed() {
            shots[k].fly(); let s=shots[k]
            if let j=swarm.firstIndex(where:{ b in let (a,z)=pos(b); return abs(a-s.x)<17 && abs(z-s.y)<16 }) {
                swarm[j].hp-=1
                if swarm[j].hp<=0 {
                    let b=swarm.remove(at:j)
                    if b.slot==captor { if b.dive>=0 { twin=true; score+=1000; note(1568,0.14,0.15,2) } else { reserve+=1 }; captor=nil }
                    note(b.queen ? 262 : 392,0.07,0.11,1); score += b.queen ? 300 : (b.dive>=0 ? 160 : 80)
                }
                shots.remove(at:k)
            } else if s.gone { shots.remove(at:k) }
        }
        for k in bombs.indices { bombs[k].fly() }
        let hit=bombs.contains { abs($0.x-x)<12 && abs($0.y-485)<15 }
        bombs.removeAll { $0.gone }; if hit { wound() }
        if swarm.isEmpty && outcome == .playing { outcome = .won }
    }
    private func fighter(_ c: Canvas,_ x: Double,_ y: Double,_ ink: UInt32) {
        c.rect(x-3,y-17,6,31,ink); c.rect(x-13,y+4,26,7,ink)
        c.rect(x-15,y,4,15,ink); c.rect(x+11,y,4,15,ink); c.rect(x-2,y-7,4,9,0x43acff)
        c.rect(x-7,y+11,4,7,0xff4941); c.rect(x+3,y+11,4,7,0xff4941)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x060914); bfStars(c,tick)
        for b in swarm {
            let (a,z)=pos(b), color:UInt32=b.queen ? 0x64ded0 : (b.slot/8%2==0 ? 0xff7740 : 0xc3a4fa)
            let flap=Double((tick/14+b.slot)%2)*5
            if b.queen && b.dive>=80 && b.dive<=208 && captor == nil {
                for n in -4...4 { c.line(a,z+15,a+Double(n)*15,505,3,0x53e8e5,0.34) }
            }
            if b.slot==captor { fighter(c,a,z-22,0xff705a) }
            c.rect(a-5,z-10,10,21,color); c.rect(a-13,z-6+flap,7,12,color)
            c.rect(a+6,z-6+flap,7,12,color); c.rect(a-17,z-11+flap,4,9,color)
            c.rect(a+13,z-11+flap,4,9,color); c.rect(a-6,z-3,12,4,0xffef9a)
            if b.queen { c.rect(a-4,z-15,8,6,0xd6ff93) }
        }
        for s in shots { c.rect(s.x-2,s.y-6,4,13,0xe9fcff) }; for b in bombs { c.circle(b.x,b.y,3.6,0xff6f80) }
        if shield%12<8 { if twin { fighter(c,x-12,485,0xd0dfff); fighter(c,x+12,485,0xf7edce) } else { fighter(c,x,485,0xf7edce) } }
        bfPanel(c,"大蜜蜂","STAR COMMAND  /  09",0x65dddc,[("编队","第 \(stage) 区"),("得分","\(score)"),("备用机","\(reserve)"),("作战状态",twin ? "双机并联" : captor == nil ? "迎击蜂群" : "营救被俘战机"),("剩余敌机","\(swarm.count)")],outcome)
    }
}

private struct ShrineFoe {
    let id: Int, chief: Bool
    var x: Double, y: Double, hp: Int, age=0
}
private final class ShrineRaid: ArcadeGame, BFInstruments {
    var pendingTones: [ArcadeTone] = []
    let stage: Int
    var score=0, outcome=Outcome.playing
    private var tick=0, cast=0, charge=0, hp=3, inv=0, next=0, wards=0
    private var x=354.0,y=445.0, phoenix=0, birdX=0.0, birdY=0.0
    private var foes=[ShrineFoe](), paper=[BFPellet](), curses=[BFPellet]()
    init(_ level: Int) { stage=bfStage(level); reset() }
    private var limit: Int { 9+stage*3 }
    private func reset() {
        pendingTones.removeAll(keepingCapacity:true)
        score=0; outcome = .playing; tick=0; cast=0; charge=0; hp=3; inv=0; next=0; wards=0
        x=354; y=445; phoenix=0; foes=[]; paper=[]; curses=[]
        spawn()
    }
    private func spawn() {
        let leader=next==limit, lane=Double((next*3+stage)%7)
        foes.append(ShrineFoe(id:next,chief:leader,x:leader ? 353 : 104+lane*83,y:next==0 ? 109 : -15,hp:leader ? 38+stage*8 : 3+stage))
        next+=1
    }
    var stateKey: String { "\(Int(x)),\(Int(y)),\(hp),\(score),\(charge),\(phoenix),\(wards),\(foes.map{$0.hp}),\(paper.count)" }
    private func damage() {
        guard inv==0 else {return}; note(131,0.13,0.13,3); inv=140
        if wards>0 { wards-=1 } else { hp-=1; if hp==0 { outcome = .lost } }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        tick+=1; cast=max(0,cast-1); inv=max(0,inv-1)
        let speed=charge>0 ? 2.1 : 3.3
        x=bfClamp(x+bfAxis(i,.left,.right)*speed,21,690)
        y=bfClamp(y+bfAxis(i,.up,.down)*speed,38,513)
        if i.held.contains(.alt) { charge=min(120,charge+1); if charge==42 { note(831,0.095,0.11,2) } }
        else if charge>0 {
            if charge>=42 { note(349,0.20,0.16,1); note(698,0.13,0.09,2); birdX=x; birdY=y-13; phoenix=charge; curses.removeAll { abs($0.x-x)<Double(charge) && abs($0.y-y)<135 } }
            charge=0
        }
        if (i.held.contains(.action) || i.pressed.contains(.action)) && cast==0 {
            for d in [-1.0,1.0] { paper.append(BFPellet(x:x+8*d,y:y-12,dx:d*0.24,dy:-6)) }; cast=17; note(659,0.045,0.06,2)
        }
        if tick%(147-stage*12)==0 && next<=limit { spawn() }
        if phoenix>0 { birdY-=4.3; if birdY < -45 { phoenix=0 } }
        for k in foes.indices {
            foes[k].age+=1; let b=foes[k], t=Double(b.age)
            if b.chief {
                foes[k].y=min(93,b.y+1); foes[k].x=354+230*sin(t/120)
            } else {
                let sway=(b.id%2==0 ? 1.0 : -1.0)
                foes[k].x=bfClamp(b.x+sway*cos(t/52)*(0.9+Double(stage)*0.2),25,685)
                foes[k].y+=0.62+Double(stage)*0.08
            }
            let f=foes[k]
            if f.age%(f.chief ? 72-stage*6 : 141-stage*15)==45 {
                let angle=atan2(y-f.y,x-f.x)
                for j in (f.chief ? -3 : -1)...(f.chief ? 3 : 1) {
                    let a=angle+Double(j)*(stage==3 ? 0.27 : 0.20)
                    curses.append(BFPellet(x:f.x,y:f.y,dx:cos(a)*2.1,dy:sin(a)*2.1))
                }
            }
            if phoenix>0 && abs(f.x-birdX)<Double(phoenix)*0.72 && abs(f.y-birdY)<22 && tick%3==0 { foes[k].hp-=3 }
            if abs(f.x-x)<22 && abs(f.y-y)<18 { damage() }
        }
        for k in paper.indices.reversed() {
            paper[k].fly(); let s=paper[k]
            if let j=foes.firstIndex(where:{ abs($0.x-s.x)<($0.chief ? 35 : 18) && abs($0.y-s.y)<18 }) { foes[j].hp-=1; paper.remove(at:k) }
            else if s.gone { paper.remove(at:k) }
        }
        for f in foes where f.hp<=0 {
            score+=f.chief ? 1200 : 110
            if hypot(f.x-x,f.y-y)<135 { wards=min(2,wards+1); score+=180; note(1047,0.13,0.11,2) }
            if f.chief && outcome == .playing { outcome = .won; note(523,0.2,0.14,2) }
        }
        foes.removeAll { $0.hp<=0 || $0.y>565 }
        for k in curses.indices { curses[k].fly() }
        if curses.contains(where:{ hypot($0.x-x,$0.y-y)<9 }) { damage() }
        curses.removeAll { $0.gone }
    }
    private func torii(_ c: Canvas,_ a: Double,_ b: Double,_ w: Double) {
        c.rect(a-w*0.33,b,w*0.10,w*0.57,0x9c3b30); c.rect(a+w*0.23,b,w*0.10,w*0.57,0x9c3b30)
        c.rect(a-w*0.47,b+w*0.10,w*0.94,w*0.07,0xd66a44)
        c.line(a-w*0.5,b-4,a-w*0.38,b,6,0x553c37); c.rect(a-w*0.4,b-2,w*0.8,8,0x553c37)
        c.line(a+w*0.38,b,a+w*0.5,b-4,6,0x553c37)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xd5c9a9)
        for j in 0..<17 {
            let yb=Double((j*38+tick/4)%645)-70, center=355+92*sin((yb-Double(tick/4))/116)
            c.line(center-106,yb,center+106,yb,41,0x83ada6)
            c.line(center-71,yb+7,center-21,yb+7,2,0xc0d0b6)
            let a=Double((j*239+23)%696)
            for n in 0..<3 { c.circle(a+Double(n)*6,yb-Double(n)*5,12,0x78846b) }
        }
        torii(c,119,Double((tick/3+51)%730)-90,120); torii(c,591,Double((tick/3+413)%730)-90,104)
        for f in foes {
            let s=f.chief ? 1.8 : 1.0
            for d in [-1.0,1.0] { c.line(f.x+d*5*s,f.y-2*s,f.x+d*24*s,f.y-13*s,7*s,0x58423c) }
            c.circle(f.x,f.y,13*s,0xa23e31); c.circle(f.x,f.y-2*s,8*s,0xf5dfbc)
            c.line(f.x-7*s,f.y-5*s,f.x-2*s,f.y-2*s,3*s,0x573840)
            c.line(f.x+7*s,f.y-5*s,f.x+2*s,f.y-2*s,3*s,0x573840)
            if f.chief { torii(c,f.x,f.y-39,62) }
        }
        for s in paper { c.rect(s.x-3,s.y-8,6,14,0xffefb4); c.rect(s.x-1,s.y-4,2,5,0xba3d29) }
        for b in curses { c.circle(b.x,b.y,5,0x763e70); c.circle(b.x-1,b.y-1,2,0xe6bdff) }
        if phoenix>0 {
            let span=Double(phoenix)*0.7
            for d in [-1.0,1.0] { for n in 0..<5 { let f=Double(n)/5; c.line(birdX,birdY+4+f*9,birdX+d*span*(1-f*0.4),birdY-17+f*28,7, n%2==0 ? 0xff8c26 : 0xffcc54) } }
            c.circle(birdX,birdY-3,10,0xffe87b)
        }
        if inv%12<8 {
            for d in [-1.0,1.0] { c.line(x,y-3,x+d*24,y+8,8,0x86423a); c.line(x+d*9,y+1,x+d*23,y+6,3,0xf9c776) }
            c.line(x,y-16,x,y+13,9,0x3f5552); c.circle(x,y-5,5,0xf5dbb3)
            if charge>0 { c.circle(x,y-17,4+Double(charge)/12,0xffce47,0.78) }
        }
        bfPanel(c,"战国ACE","SHRINE SQUADRON  /  10",0xe6ac63,[("空域",["河谷","山门","天守"][stage-1]),("战功","\(score)"),("机体 · 护符","\(hp)  /  \(wards)"),("火鸟聚气",charge>=42 ? "可释放" : "\(charge * 100 / 120)%"),("迎击队列","\(min(next,limit)) / \(limit)")],outcome)
        bfMeter(c,740,385,179,Double(charge)/120,0xf5ad50)
    }
}

private struct ChainTarget {
    let id: Int, armor: Bool, base: Double
    var x: Double, y: Double, hp: Int, age=0
}
private final class ChainRaid: ArcadeGame, BFInstruments {
    var pendingTones: [ArcadeTone] = []
    let stage: Int
    var score=0, outcome=Outcome.playing
    private var tick=0, age=0, lock=0, chain=0, maxChain=0, timer=0, stock=2, hp=3, inv=0, count=0, flash=0
    private var x=351.0,y=444.0,beamTop=0.0
    private var tanks=[ChainTarget](), shrapnel=[BFPellet](), tracers=[BFPellet]()
    private var total: Int { 24+stage*8 }
    init(_ level: Int) { stage=bfStage(level); reset() }
    private func reset() {
        pendingTones.removeAll(keepingCapacity:true)
        score=0; outcome = .playing; tick=0; age=0; lock=0; chain=0; maxChain=0; timer=0; stock=2; hp=3; inv=0; count=0; flash=0
        x=351; y=444; beamTop=0; tanks=[]; shrapnel=[]; tracers=[]
        for n in 0..<4 { spawn(100+Double(n%2)*43) }
    }
    private func spawn(_ sy: Double) {
        let tank=count%5==3 || count==total-1
        let a=Double((count*127+305)%590)+60
        tanks.append(ChainTarget(id:count,armor:tank,base:a,x:a,y:sy,hp:tank ? 13+stage*3 : 2+stage)); count+=1
    }
    var stateKey: String { "\(Int(x))/\(Int(y))/\(age>=18)/\(hp)/\(stock)/\(score)/\(chain)/\(tanks.map{$0.hp})/\(tracers.count)" }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        tick+=1; lock=max(0,lock-1); timer=max(0,timer-1); inv=max(0,inv-1); flash=max(0,flash-1)
        if timer==0 { chain=0 }
        age=i.held.contains(.action) ? min(30,age+1) : 0
        let beam=age>=18, speed=beam ? 1.55 : 3.6
        if age==18 { note(220,0.13,0.10,1) }
        x=bfClamp(x+bfAxis(i,.left,.right)*speed,21,688); y=bfClamp(y+bfAxis(i,.up,.down)*speed,38,511)
        if !beam && (age>0 || i.pressed.contains(.action)) && lock==0 {
            for n in -2...2 { tracers.append(BFPellet(x:x+Double(n)*4,y:y-14,dx:Double(n)*1.35,dy:-5.8)) }; lock=8; note(495,0.028,0.055,0)
        }
        if beam {
            let indices=tanks.indices.filter { tanks[$0].y<y && abs(tanks[$0].x-x)<(tanks[$0].armor ? 35 : 23) }
            if let j=indices.max(by:{tanks[$0].y<tanks[$1].y}) {
                beamTop=tanks[j].y
                if tick%4==0 { tanks[j].hp-=1; if tanks[j].armor && chain>0 { timer=100 } }
            } else { beamTop=0 }
        }
        if i.pressed.contains(.alt) && stock>0 {
            note(82,0.22,0.17,3); stock-=1; shrapnel=[]; flash=28; inv=max(inv,85)
            for j in tanks.indices { tanks[j].hp-=8 }
        }
        if tick%(82-stage*8)==0 && count<total { spawn(-12) }
        for j in tanks.indices {
            tanks[j].age+=1; let e=tanks[j]
            tanks[j].y+=e.armor ? 0.36 : 0.82
            tanks[j].x=e.base+sin(Double(e.age)/52+Double(e.id))*Double(e.armor ? 6 : 35)
            if e.age%(e.armor ? 81 : 138)==42 && e.y>0 {
                let axis=atan2(y-e.y,x-e.x)
                let spread=e.armor ? 2+stage : stage-1
                for n in -spread...spread {
                    let a=axis+Double(n)*(e.armor ? 0.16 : 0.25)
                    shrapnel.append(BFPellet(x:e.x,y:e.y,dx:cos(a)*2,dy:sin(a)*2))
                }
            }
        }
        for k in tracers.indices.reversed() {
            tracers[k].fly(); let s=tracers[k]
            if let j=tanks.firstIndex(where:{ abs($0.x-s.x)<($0.armor ? 24 : 14) && abs($0.y-s.y)<18 }) {
                tanks[j].hp-=1; tracers.remove(at:k)
            } else if s.gone { tracers.remove(at:k) }
        }
        for e in tanks where e.hp<=0 { chain+=1; timer=105; maxChain=max(maxChain,chain); score+=chain*(e.armor ? 120 : 45); note([392.0,494,587,784][(chain-1)%4],0.055,0.10,2) }
        if tanks.contains(where:{$0.y>548 && $0.armor && $0.hp>0}) { hp=max(0,hp-1) }
        tanks.removeAll { $0.hp<=0 || $0.y>548 }
        for k in shrapnel.indices { shrapnel[k].fly() }
        if inv==0 && shrapnel.contains(where:{ hypot($0.x-x,$0.y-y)<7.5 }) {
            note(110,0.14,0.13,3); hp=max(0,hp-1); inv=120; timer=0; shrapnel=[]; stock=min(3,stock+1)
        }
        shrapnel.removeAll { $0.gone }
        if hp==0 { outcome = .lost } else if count>=total && tanks.isEmpty { outcome = score>=total*16 ? .won : .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x28352f)
        for j in 0..<10 {
            let by=Double((j*71+tick/3)%710)-100
            for a in [32.0,239.0,478.0] {
                c.rect(a,by,128,54,0x3d4c42); c.rect(a+4,by+4,117,39,0x485849)
                for n in 0..<6 { c.rect(a+Double(n)*17+8,by+11,10,4,0x33423b) }
            }
            c.rect(198,by,5,60,0x938662)
        }
        for e in tanks {
            if e.armor {
                for d in [-1.0,1.0] { c.rect(e.x+d*16-4,e.y-17,8,37,0x171d21) }
                c.rect(e.x-14,e.y-15,28,30,0xbb9350); c.circle(e.x,e.y,10,0x6c643f)
                let a=atan2(y-e.y,x-e.x); c.line(e.x,e.y,e.x+cos(a)*25,e.y+sin(a)*25,5,0xddb977)
            } else {
                for d in [-1.0,1.0] { c.line(e.x,e.y+3,e.x+d*19,e.y-11,6,0xe39954) }
                c.line(e.x,e.y-12,e.x,e.y+12,8,0x854748); c.rect(e.x-2,e.y+4,4,5,0xffdf8a)
            }
        }
        for s in tracers { c.line(s.x,s.y,s.x-s.dx*2,s.y+10,3,0xffd957) }
        if age>=18 { c.rect(x-8,beamTop,16,max(0,y-12-beamTop),0x54d5ff,0.64); c.rect(x-2,beamTop,4,max(0,y-12-beamTop),0xebffff) }
        for b in shrapnel { c.circle(b.x,b.y,5.5,0x73246c); c.circle(b.x,b.y,3.3,0xff9be8); c.circle(b.x-0.8,b.y-1,1.4,0xffffff) }
        if inv%12<8 {
            for d in [-1.0,1.0] { c.line(x,y+6,x+d*18,y+13,7,0xc64135); c.rect(x+d*18-2,y-4,4,18,0xecd79c) }
            c.line(x,y-15,x,y+11,9,0xebe9cf); c.rect(x-3,y-7,6,8,0x4e9095); c.circle(x,y,2.5,0xff284a)
        }
        if flash>0 { c.circle(x,y,Double(29-flash)*29,0xffdf93,Double(flash)/48) }
        bfPanel(c,"怒首领蜂","CHAIN ATTACK  /  11",0xf8c650,[("蜂巢区域","0\(stage)"),("战果","\(score)"),("当前 · 最高连击","\(chain)  /  \(maxChain)"),("机体 · 蜂弹","\(hp)  /  \(stock)"),("队列","\(count) / \(total)")],outcome)
        bfMeter(c,740,318,179,Double(timer)/105,0x6ad8fc)
    }
}

private struct HawkModule {
    let ox: Double, oy: Double, kind: Int
    var hp: Int
}
private final class SilverHawkDive: ArcadeGame, BFInstruments {
    var pendingTones: [ArcadeTone] = []
    let stage: Int
    var score=0, outcome=Outcome.playing
    private var zone=0, route=0, path="A", choose=false, tick=0, age=0, gun=0, rack=0, hp=4, inv=0
    private var x=140.0,y=273.0
    private var modules=[HawkModule](), shots=[BFPellet](), torpedoes=[BFPellet](), volley=[BFPellet]()
    init(_ level: Int) { stage=bfStage(level); reset() }
    private var model: Int { (stage-1+route+zone)%3 }
    private var fishX: Double { 689+40*cos(Double(age)/133) }
    private var fishY: Double { 305+(model==2 ? 115 : 80)*sin(Double(age)/137) }
    private func armor() {
        let hp=5+stage+zone*2
        modules=[
            HawkModule(ox:-87,oy:0,kind:0,hp:hp*2),
            HawkModule(ox:-7,oy:-48,kind:1,hp:hp),
            HawkModule(ox:24,oy:43,kind:2,hp:hp),
            HawkModule(ox:94,oy:0,kind:3,hp:hp)
        ]
    }
    private func reset() {
        pendingTones.removeAll(keepingCapacity:true)
        zone=0; route=0; path="A"; choose=false; tick=0; age=0; gun=0; rack=0; hp=4; inv=0
        x=140; y=273; shots=[]; torpedoes=[]; volley=[]; score=0; outcome = .playing; armor()
    }
    var stateKey: String { "\(Int(x)):\(Int(y)):\(hp):\(path):\(choose):\(modules.map{$0.hp}):\(shots.count):\(torpedoes.count):\(score)" }
    private func walkGates() {
        guard x>839 && (y<228 || y>345) else { return }
        route=2*route+(y<228 ? 0 : 1); zone+=1
        let letters=[["A"],["B","C"],["D","E","F","G"]]
        if letters.indices.contains(zone), letters[zone].indices.contains(route) { path += "·"+letters[zone][route] }
        note(y<228 ? 659 : 494,0.16,0.11,2); x=142; y=277; age=0; inv=130; hp=min(4,hp+1); choose=false; shots=[]; torpedoes=[]; armor()
    }
    private func enemyFire() {
        for m in modules where m.hp>0 {
            let mx=fishX+m.ox,my=fishY+m.oy
            switch m.kind {
            case 0:
                if age%(96-stage*9)==1 {
                    let a=atan2(y-my,x-mx)
                    for n in -(1+model)...(1+model) {
                        let angle=a+Double(n)*0.14
                        volley.append(BFPellet(x:mx,y:my,dx:cos(angle)*2.5,dy:sin(angle)*2.5))
                    }
                }
            case 1:
                if age%136<3 { volley.append(BFPellet(x:mx,y:my,dx:-2.4,dy:-1.7+Double(age%3)*0.8)) }
            case 2:
                if age%157==5 {
                    for n in 0..<4 { volley.append(BFPellet(x:mx,y:my+Double(n)*7,dx:-1.9,dy:0.3+Double(n)*0.5)) }
                }
            default:
                if age%185==37 { volley.append(BFPellet(x:mx,y:my,dx:-3.6,dy:0)) }
            }
        }
    }
    private func impact(_ s: BFPellet) -> Bool {
        guard !choose else {return false}
        let fx=fishX, fy=fishY
        if let j=modules.firstIndex(where:{ m in
            m.hp>0 && abs(s.x-fx-m.ox)<(m.kind==0 ? 28 : 21) && abs(s.y-fy-m.oy)<(m.kind==0 ? 24 : 17)
        }) {
            modules[j].hp=max(0,modules[j].hp-s.damage); if modules[j].hp==0 { score+=300; note(147,0.15,0.15,3) }; return true
        }
        return false
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        tick+=1; age+=1; gun=max(0,gun-1); rack=max(0,rack-1); inv=max(0,inv-1)
        x=bfClamp(x+bfAxis(i,.left,.right)*3.15,23,choose ? 927 : 551)
        y=bfClamp(y+bfAxis(i,.up,.down)*3.15,89,512)
        if choose { walkGates(); return }
        if (i.held.contains(.action) || i.pressed.contains(.action)) && gun==0 {
            shots.append(BFPellet(x:x+21,y:y,dx:6.9,dy:0)); gun=12; note(740,0.032,0.055,2)
        }
        if (i.held.contains(.alt) || i.pressed.contains(.alt)) && rack==0 {
            torpedoes.append(BFPellet(x:x+6,y:y+11,dx:4.3,dy:-0.65,damage:4)); rack=33; note(185,0.07,0.08,1)
        }
        enemyFire()
        for k in shots.indices.reversed() {
            shots[k].fly(); let s=shots[k]; if s.gone || impact(s) { shots.remove(at:k) }
        }
        for k in torpedoes.indices.reversed() {
            torpedoes[k].dy=min(3.8,torpedoes[k].dy+0.035); torpedoes[k].fly()
            let b=torpedoes[k]; if b.gone || impact(b) { torpedoes.remove(at:k) }
        }
        for k in volley.indices { volley[k].fly() }
        if inv==0 && volley.contains(where:{ hypot($0.x-x,$0.y-y)<11 }) {
            note(92,0.16,0.12,3); hp-=1; inv=135; volley=[]; if hp==0 { outcome = .lost }
        }
        volley.removeAll { $0.gone }
        if modules.allSatisfy({$0.hp==0}) && outcome == .playing {
            note(294,0.24,0.15,2); score+=900+hp*75; volley=[]; shots=[]; torpedoes=[]
            if zone==2 { outcome = .won } else { choose=true }
        }
    }
    private func fish(_ c: Canvas) {
        let a=fishX,b=fishY
        let metals:[UInt32]=[0x5baaaf,0xd18a5c,0x9785bc]
        let tint=metals[model]
        for j in 0..<11 {
            let u=Double(j)/10, px=a-77+u*166
            let h=(18+28*sin(u * .pi))*(model==1 ? 1.2 : 1)
            c.line(px,b-h,px,b+h,18,0x233d4c)
            c.line(px,b-h+4,px,b+h-6,14,tint)
            c.line(px-4,b-h+4,px+4,b-h+12,3,0xc5d5c9)
            c.line(px,b+2,px+5,b+8,2,0x3c6271)
        }
        for d in [-1.0,1.0] {
            let offset=d*(model==2 ? 71.0 : 47.0)
            for j in 0..<6 {
                let u=Double(j)/6
                c.line(a+85,b+d*4,a+142-u*16,b+offset*(1-u)+d*7,6,tint)
            }
        }
        c.circle(a-68,b-14,8,0x284250); c.circle(a-69,b-15,4,0xffc663)
        if model==2 { c.line(a-81,b-5,a-145,b-12,6,tint) }
        for m in modules {
            let mx=a+m.ox,my=b+m.oy
            if m.hp>0 {
                c.circle(mx,my, m.kind==0 ? 17 : 13,0x273746)
                c.circle(mx,my, m.kind==0 ? 11 : 8,m.kind==0 ? 0xff9f4f : 0xedcf97)
                c.circle(mx-2,my-3,3,0xfff0bc)
                if m.kind != 0 { c.line(mx-2,my,mx-21,my-3,5,0xb8bbab) }
            } else { c.line(mx-6,my-5,mx+6,my+5,4,0x42464a); c.line(mx-5,my+5,mx+6,my-4,3,0x42464a) }
        }
    }
    func draw(_ c: Canvas) {
        let deeps:[UInt32]=[0x092739,0x2d263e,0x15333b], glints:[UInt32]=[0x43819c,0x836a91,0x508e87]
        let deep=deeps[model], glow=glints[model]
        c.rect(0,0,960,540,deep)
        for j in 0..<50 {
            let ax=Double((j*193+100000-(tick/(2+j%3))%1000)%1000)-20
            let by=Double((j*127)%465)+75
            c.circle(ax,by,Double(2+j%5),glow,0.33)
            c.circle(ax+0.5,by+1,Double(1+j%4),deep)
        }
        for j in 0..<26 {
            let ax=Double(j*44-(tick/4)%44), h=Double((j*37)%52)
            c.line(ax,540,ax+8,532-h,12,glow,0.48)
            c.line(ax+2,525-h/2,ax-9,517-h/2,5,glow,0.48)
        }
        if choose {
            for (j,label) in ["上层航道","深水航道"].enumerated() {
                let py=j==0 ? 150.0 : 405.0
                c.rect(842,py-57,111,114,glow,0.48); c.line(857,py-38,884,py,5,0x92efe1); c.line(884,py,857,py+38,5,0x92efe1)
                c.text(label,883,py-8,14,0xd6f9ed)
            }
        } else { fish(c) }
        for s in shots { c.line(s.x,s.y,s.x-22,s.y,4,0xa0f5ff); c.circle(s.x,s.y,3,0xffffff) }
        for b in torpedoes { c.line(b.x-6,b.y-2,b.x+4,b.y+2,6,0xffc369) }
        for v in volley { c.circle(v.x,v.y,5.5,0xf07974); c.circle(v.x-1,v.y-1,2.5,0xffe9bb) }
        if inv%12<8 {
            c.line(x-21,y,x-35,y,5,0x6acaf5); c.line(x-14,y-11,x+11,y,7,0xe56b57)
            c.line(x-14,y+11,x+11,y,7,0xe56b57); c.line(x-18,y,x+21,y,8,0xe0e7e7)
            c.line(x-3,y-3,x+8,y-3,4,0x54919d)
        }
        c.rect(0,0,960,67,0x102233); c.rect(0,65,960,2,glow)
        c.text("DARIUS",23,10,22,0xe4ede8); c.text("深海舰队",24,39,13,0x86c7cb)
        c.text("航路  \(path)",169,23,18,0xd6eadb)
        let title=choose ? "航道选择" : ["铁甲鳞王","堡垒鲷","长吻剑鱼"][model]
        c.text(title,403,12,18,0xf1d4ac)
        bfMeter(c,403,42,172,Double(modules.reduce(0){$0+$1.hp})/Double((5+stage+zone*2)*5),0xf0a465)
        c.text("装甲  \(hp)",638,20,18,0xdcece0); c.text("得分  \(score)",795,20,18,0xdcece0)
        if outcome != .playing {
            c.rect(750,484,193,39,0x102233); c.text(outcome == .won ? "舰队突破   ·   R 重开" : "银鹰沉没   ·   R 重开",763,492,16,0xf5d79a)
        }
    }
}
