import Foundation
import OldGamesArcadeCore

enum P01BionicCard {
    static let card = Cartridge("pack01-15","生化尖兵","Bionic Commando","横版射击",
        "左右移动或荡绳加速。副键发射抓钩，再按松钩；绳上按上收绳、按下放绳。行动键射击守军和终点继电器，穿过闸门。点击锚点可指定抓钩目标。",
        make:{ BionicSpan($0) },demo:{ t in
            var h: Set<Button> = [.right,.action]
            var p: Set<Button> = []
            if t == 35 { p.insert(.alt) }
            if (48..<98).contains(t) { h.insert(.up) }
            return InputFrame(held:h,pressed:p)
        })
}

private struct SpanDeck { let a: Double, b: Double, y: Double }
private struct SpanSentry { var x: Double, y: Double; var hp: Int, timer: Int }

private final class BionicSpan: ArcadeGame, ArcadeAudioSource {
    private var audio = P01Notes()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }
    let level: Int
    var decks: [SpanDeck] = [], hooks: [P01Point] = []
    var sentries: [SpanSentry] = []
    var x = 82.0, y = 389.0, vx = 0.0, vy = 0.0, angle = 0.0, omega = 0.0, rope = 160.0
    var hook: Int?, floor: Int? = 0
    var face = 1, life = 5, checkpoint = 0, gate = 3, cool = 0, inv = 0, tick = 0
    var bolts: [P01Bolt] = [], sparks: [P01Bolt] = []
    var outcome = Outcome.playing, score = 0
    init(_ n: Int) { level=min(3,max(1,n)); reset() }
    var stateKey: String {
        "\(Int(x)),\(Int(y)),\(hook ?? -1),\(Int(rope)),\(life),\(gate),\(checkpoint),\(sentries.map(\.hp)),\(bolts.count)"
    }
    func reset() {
        x=82; y=389; vx=0; vy=0; angle=0; omega=0; hook=nil; floor=0; checkpoint=0
        rope=160; audio=P01Notes(); life=5; gate=3; cool=0; inv=0; tick=0; face=1; score=0; outcome = .playing
        decks=[SpanDeck(a:0,b:272,y:389)]; hooks.removeAll(); sentries.removeAll(); bolts.removeAll(); sparks.removeAll()
        for j in 0..<(3+level) {
            guard let prev=decks.last else { return }
            let gap=Double(107+level*9+(j%3)*9)
            let start=prev.b+gap, top=Double([368,399,352,385,361,389][(j+level-1)%6])
            decks.append(.init(a:start,b:start+212+Double((j*19)%51),y:top))
            hooks.append(.init(x:prev.b+gap*0.52,y:min(top,prev.y)-154-Double((j%2)*14)))
            if j%2 == 0 || j == level+2 { sentries.append(.init(x:start+141,y:top,hp:2,timer:125+j*13)) }
        }
    }
    var endX: Double { (decks.last?.b ?? 250)-30 }
    var relayY: Double { (decks.last?.y ?? 389)-44 }
    var cam: Double { p01Clamp(x-289,0,max(0,endX-843)) }
    func attach(_ i: InputFrame, pointer: Bool) {
        let targetX=pointer ? i.x+cam : x+Double(face)*100, targetY=pointer ? i.y : y-163
        var best: (Int,Double)?
        for (j,a) in hooks.enumerated() {
            let distance=hypot(x-a.x,y-21-a.y)
            guard distance<283, distance>32, a.y < y-28 else { continue }
            let rank=hypot(a.x-targetX,a.y-targetY)
            if rank < (best?.1 ?? .infinity) { best=(j,rank) }
        }
        guard let j=best?.0 else { return }
        let a=hooks[j]
        rope=hypot(x-a.x,y-21-a.y)
        angle=atan2(x-a.x,y-21-a.y)
        omega=(vx*cos(angle)-vy*sin(angle))/max(44,rope)
        hook=j; floor=nil; audio.note(936,0.075,0.13,2)
    }
    func hit(fall: Bool) {
        if !fall && inv>0 { return }
        life -= 1
        if life <= 0 { outcome = .lost; return }
        inv=105
        if fall {
            let d=decks[checkpoint]; x=d.a+49; y=d.y; vx=0; vy=0; floor=checkpoint; hook=nil
            sparks.removeAll()
        }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        tick+=1; cool=max(0,cool-1); inv=max(0,inv-1)
        let drive=(i.held.contains(.right) ? 1 : 0)-(i.held.contains(.left) ? 1 : 0)
        if drive != 0 { face=drive }
        if i.pressed.contains(.alt) || i.pressed.contains(.click) {
            if hook != nil { hook=nil; audio.note(557,0.055,0.11,2) } else { attach(i,pointer:i.pressed.contains(.click)) }
        }
        let oldY=y
        if let j=hook {
            let a=hooks[j]
            let delta=(i.held.contains(.down) ? 1.65 : 0)-(i.held.contains(.up) ? 1.65 : 0)
            rope=p01Clamp(rope+delta,50,275)
            omega=p01Clamp((omega - 0.19*sin(angle)/rope + Double(drive)*0.00016)*0.996,-0.044,0.044)
            angle=p01Clamp(angle+omega,-1.47,1.47)
            let nx=a.x+rope*sin(angle), ny=a.y+rope*cos(angle)+21
            vx=nx-x; vy=ny-y; x=nx; y=ny
        } else {
            if floor != nil { vx=Double(drive)*2.25; vy=0 }
            else { vx=p01Clamp(vx*0.996+Double(drive)*0.075,-5.5,5.5); vy=min(9,vy+0.153) }
            x=p01Clamp(x+vx,12,endX+20); y+=vy
            if let f=floor, x < decks[f].a || x > decks[f].b { floor=nil }
        }
        if y >= oldY, let f=decks.firstIndex(where:{ x >= $0.a && x <= $0.b && oldY <= $0.y+0.1 && y >= $0.y }) {
            // Releasing on the far bank plants both boots; a cable can skim its starting roof.
            if hook == nil || f != checkpoint {
                if f>checkpoint { checkpoint=f; score+=200; audio.note(393,0.14,0.13,0) }
                y=decks[f].y; floor=f; vy=0; hook=nil
            }
        }
        if y>540 { hit(fall:true); return }
        if cool == 0, i.held.contains(.action) || i.pressed.contains(.action) {
            let startY=y-28; var dir=P01Point(x:Double(face),y:0)
            if let g=sentries.filter({ $0.hp>0 && ($0.x-x)*Double(face)>0 && abs($0.x-x)<410 }).min(by:{abs($0.x-x)<abs($1.x-x)}) {
                dir=p01Vector(g.x-x,g.y-30-startY)
            } else if abs(x-endX)<436 { dir=p01Vector(endX-x,relayY-startY) }
            bolts.append(.init(x:x+dir.x*14,y:startY,dx:dir.x*8,dy:dir.y*8)); cool=18; audio.note(229,0.034,0.08,3)
        }
        var live:[P01Bolt]=[]
        for var b in bolts {
            b.x+=b.dx; b.y+=b.dy
            if let j=sentries.firstIndex(where:{ $0.hp>0 && abs($0.x-b.x)<17 && abs($0.y-26-b.y)<24 }) {
                sentries[j].hp-=1; score+=40
            } else if gate>0, hypot(b.x-endX,b.y-relayY)<24 { gate-=1; score+=90; audio.note(gate==0 ? 988 : 185,0.12,0.15,1) }
            else if abs(x-b.x)<685, (0...520).contains(b.y) { live.append(b) }
        }
        bolts=live; live.removeAll(keepingCapacity:true)
        for j in sentries.indices where sentries[j].hp>0 && abs(sentries[j].x-x)<390 {
            sentries[j].timer-=1
            if sentries[j].timer<=0 {
                let g=sentries[j]; let v=p01Vector(x-g.x,y-24-g.y+30)
                sparks.append(.init(x:g.x,y:g.y-30,dx:2.25*v.x,dy:2.25*v.y)); sentries[j].timer=175-12*level
            }
        }
        for var b in sparks {
            b.x+=b.dx; b.y+=b.dy
            if abs(b.x-x)<12, abs(b.y-y+25)<21 { hit(fall:false) }
            else if abs(x-b.x)<600, (0...525).contains(b.y) { live.append(b) }
        }
        sparks=live
        if life>0, gate==0, x>endX-13, floor==decks.count-1 { outcome = .won; score+=1000 }
    }
    func draw(_ c: Canvas) {
        let offset=cam, accent: UInt32=[0xF4B759,0x99E1BE,0xE4B5FF][level-1]
        c.rect(0,0,960,540,0x34485D); c.circle(754-offset*0.045,128,62,0xE7A574)
        for j in 0..<17 {
            let a=Double(j)*108-offset*0.18-95, high=Double((j*83)%112)
            p01Polygon(c,[.init(x:a-80,y:353),.init(x:a+48,y:152+high),.init(x:a+159,y:353)],0x526579)
        }
        for j in 0..<22 {
            let a=Double(j)*87-offset*0.39-77, high=Double((j*43)%92)
            c.rect(a,289-high,53,200,0x384C58); c.rect(a+10,273-high,18,24,0x384C58)
            c.line(a+18,277-high,a+22,241-high,2,0x384C58)
            for k in 0..<4 { c.rect(a+4,304-high+Double(k)*13,43,4,0x61736E) }
        }
        c.rect(0,446,960,94,0x293C48)
        for j in 0..<38 {
            let u=(Double(j)*83-offset*0.54+Double(tick%300)*0.12).truncatingRemainder(dividingBy:1060)
            c.rect(u,Double(453+(j*37)%52),33,2,0x74918F,0.68)
        }
        for d in decks where d.b >= offset-12 && d.a <= offset+970 {
            let a=d.a-offset,b=d.b-offset
            c.rect(a,d.y,b-a,15,0xAA7556); c.rect(a,d.y,b-a,4,0xFFE0A3)
            c.rect(a+8,d.y+15,13,105,0x2A323B); c.rect(b-22,d.y+15,13,105,0x2A323B)
            c.line(a+15,d.y+90,b-14,d.y+17,5,0x604B46)
            c.line(a+15,d.y+17,b-14,d.y+90,5,0x604B46)
        }
        for (j,a) in hooks.enumerated() where abs(a.x-offset-480)<628 {
            let u=a.x-offset
            c.line(u-68,a.y-68,u-120,decks[j].y,7,0x323F46); c.line(u-68,a.y-68,u,a.y-17,7,0xD1A46B)
            c.line(u-87,a.y-2,u-1,a.y-17,4,0x4C4342); c.line(u,a.y-16,u,a.y,4,0xD4CBC0)
            c.circle(u,a.y,10,0x213C46); c.circle(u,a.y,7,accent); c.circle(u,a.y,3,0x304352)
        }
        let tx=endX-offset
        c.rect(tx-16,relayY-26,33,70,0x263644); c.rect(tx-11,relayY-15,22,23,gate==0 ? 0x75E3B3 : 0xDC6758)
        for j in 0..<gate { c.rect(tx-9+Double(j)*7,relayY+16,4,10,accent) }
        let sx=x-offset
        if let j=hook {
            c.line(sx,y-21,hooks[j].x-offset,hooks[j].y,4,0x172A36)
            c.line(sx,y-21,hooks[j].x-offset,hooks[j].y,1.7,0xFFDB82)
        }
        for g in sentries where g.hp>0 && abs(g.x-offset-480)<520 {
            p01Sprite(c,["..ggg...","..gyy...","..gss...","..ggg...",".gggg...","ngginnn.","..nnn...","..g.g...",".nn.nn.."],x:g.x-offset,y:g.y,size:4,facing:g.x>x ? -1 : 1,
                      colors:["g":0x758968,"y":0xEEE7A2,"s":0x4A4A46,"n":0x30333C,"i":0xBDB9A1])
        }
        if inv%12 < 8 {
            p01Sprite(c,["..rrr...","..rrss..","..nsss..","...ss...",".bgggb..","ibgggii.","i.ggg.i.","..nnn...","..b.b...","..b.bb..",".nn.nnn."],x:sx,y:y,size:4.2,facing:face,
                      colors:["r":0xC75D46,"s":0xF7CF9F,"n":0x283847,"b":0x597DA6,"g":0x87975D,"i":0xDFB36A])
        }
        for b in bolts { c.line(b.x-offset-b.dx,b.y-b.dy,b.x-offset,b.y,3,0xFFFAB3) }
        for b in sparks { c.circle(b.x-offset,b.y,4,0xF49368) }
        c.rect(0,505,960,35,0x172836)
        c.text(hook == nil ? "抓钩待命" : "绳长  \(Int(rope))",20,511,15,accent)
        c.text("桥段  \(checkpoint+1)/\(decks.count)     继电器  \(gate)     得分  \(score)",367,512,15,0xF0E2C5)
        p01Panel(c,"生化尖兵  /  BIONIC COMMANDO","缆索突击队      耐久  \(life)       行动区  0\(level)",accent)
        p01Outcome(c,outcome,"闸门已开启，队员撤离","缆索信号中断",accent)
    }
}
