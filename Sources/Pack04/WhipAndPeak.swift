import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum WhipAndPeak {
    static let games: [Cartridge] = [
        Cartridge("pack04-08", "恶魔城", "Castlevania", "平台冒险",
                  "左右移动，上跳跃。动作键挥鞭击碎烛台补心，副键耗一心投斧。击败钟楼守卫。", make: { Keep($0) }, demo: { t in
            InputFrame(held: [.right, .action], pressed: t == 74 ? [.alt] : [])
        }),
        Cartridge("pack04-09", "蔚蓝", "Celeste", "平台冒险",
                  "左右移动，上跳或蹬墙。方向＋动作键八向冲刺，贴墙按副键并按上下攀爬。落地或绿色水晶补冲刺，抵达山顶旗帜。", make: { Summit($0) }, demo: { t in
            if t == 41 { return InputFrame(held: [.right, .up], pressed: [.action]) }
            return InputFrame(held: [.right], pressed: t == 21 ? [.up] : [])
        }),
        Cartridge("pack04-10", "茶杯头", "Cuphead", "平台冒险",
                  "左右移动，上跳跃。按住动作键连射，上＋射击斜射。空中靠近粉红星再按上可弹反；积满一格牌后按副键发射强化弹。", make: { ToonDuel($0) }, demo: { t in
            InputFrame(held: t < 44 ? [.right, .action] : [.action], pressed: t == 58 ? [.up] : [])
        }),
        Cartridge("pack04-11", "空洞骑士", "Hollow Knight", "平台冒险",
                  "左右移动，上跳。动作键挥钉，空中下＋挥钉可从荆棘或甲壳弹起。命中蓄魂，站稳长按副键聚集回血。渡过深巢击败守卫。", make: { DeepNest($0) }, demo: { t in
            InputFrame(held: t > 62 ? [.right, .down, .action] : [.right, .action], pressed: t == 50 ? [.up] : [])
        })
    ]
}

private func direction(_ i: InputFrame) -> Double {
    (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
}

private func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, x)) }
private func stage(_ n: Int) -> Int { max(1, min(3, n)) }
private func poly(_ c: Canvas, _ pts: [(Double, Double)], _ ink: UInt32) {
    guard let start = pts.first else { return }
    let g = c.context
    g.beginPath()
    g.move(to: CGPoint(x: start.0, y: start.1))
    for p in pts.dropFirst() { g.addLine(to: CGPoint(x: p.0, y: p.1)) }
    g.closePath()
    g.setFillColor(c.color(ink))
    g.fillPath()
}
private func oval(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: UInt32) {
    c.context.setFillColor(c.color(color))
    c.context.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
}
private func terminal(_ c: Canvas, _ o: Outcome, _ win: String, _ loss: String) {
    guard o != .playing else { return }
    c.rect(241, 202, 478, 102, 0x151526, 0.94)
    c.text(o == .won ? win : loss, 271, 216, 26, 0xffecc2)
    c.text("可在游戏窗口重开本关", 271, 263, 17, 0xffecc2)
}
private struct MechanismSounds {
    private var events: [ArcadeTone] = []

    mutating func cue(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        guard events.count < 8 else { return }
        events.append(ArcadeTone(frequency, duration, volume, voice))
    }

    mutating func drain() -> [ArcadeTone] {
        let pending = events
        events.removeAll(keepingCapacity: true)
        return pending
    }
}

private struct Shot {
    var x: Double
    var y: Double
    var dx: Double
    var dy: Double
    var type: Int = 0
}

private final class Keep: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    let level: Int
    var score = 0
    var outcome = Outcome.playing
    var x = 65.0, y = 445.0, vy = 0.0, facing = 1.0
    var grounded = true, hearts = 3, hp = 6, guardHP = 8, tick = 0, whip = 0, inv = 0
    var shots = [Shot](), axes = [Shot]()
    var candles = [Double]()
    var skeletons = [Double]()
    var floor: Double { 445 }
    var guardX: Double { 813 + sin(Double(tick) / 104) * (level == 3 ? 86 : 46) }
    var guardY: Double { level == 2 ? 382 + sin(Double(tick) / 47) * 37 : 397 }
    var stateKey: String { "\(Int(x)),\(Int(y))|\(hp)|\(hearts)|\(guardHP)|\(candles)|\(skeletons.count)|\(score)" }
    init(_ n: Int) { level = stage(n); restart() }
    func restart() {
        score = 0; outcome = .playing; x = 65; y = floor; vy = 0; facing = 1; grounded = true
        hp = 6; hearts = 3; guardHP = 6 + level * 2; tick = 0; whip = 0; inv = 0
        sounds = MechanismSounds(); shots = []; axes = []; candles = [178, 348, 555]
        skeletons = level == 1 ? [386] : [348, 498]
    }
    func hurt() {
        guard inv == 0 else { return }
        hp -= 1; inv = 105
        if hp <= 0 { outcome = .lost }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { restart() }; return }
        tick += 1
        inv = max(0, inv - 1)
        whip = max(0, whip - 1)
        let d = direction(i)
        if d != 0 { facing = d }
        x = clamp(x + d * (whip > 16 && grounded ? 0.65 : 2.35), 18, 935)
        if i.pressed.contains(.up) && grounded { vy = -8.3; grounded = false }
        vy += 0.25; y += vy
        if y >= floor { y = floor; grounded = true; vy = 0 }
        if whip == 0 && (i.held.contains(.action) || i.pressed.contains(.action)) { whip = 36 }
        if i.pressed.contains(.alt) && hearts > 0 {
            sounds.cue(311, 0.09, 0.18, 1)
            hearts -= 1; axes.append(Shot(x: x, y: y - 32, dx: facing * 4.1, dy: -6.3))
        }
        if whip == 25 {
            sounds.cue(159, 0.048, 0.14, 2)
            func inReach(_ px: Double) -> Bool { let diff = (px - x) * facing; return diff > -8 && diff <= 121 }
            let before = candles.count
            candles.removeAll { inReach($0) && abs(y - floor) < 48 }
            hearts += (before - candles.count) * 3
            if before != candles.count { sounds.cue(784, 0.11, 0.17, 0) }
            let count = skeletons.count
            skeletons.removeAll { inReach($0) && abs(y - floor) < 51 }
            score += (count - skeletons.count) * 100 + (before - candles.count) * 35
            if inReach(guardX) && abs((y - 36) - guardY) < 43 { guardHP -= 1; score += 70 }
        }
        for j in skeletons.indices {
            skeletons[j] += x < skeletons[j] ? -0.43 : 0.43
            if abs(skeletons[j] - x) < 23 && y > floor - 47 { hurt() }
        }
        if abs(guardX - x) < 32 && abs(y - 25 - guardY) < 47 { hurt() }
        if tick % (180 - level * 22) == 0 {
            let aim = guardX > x ? -1.0 : 1.0
            shots.append(Shot(x: guardX, y: guardY + 13, dx: aim * (2.1 + Double(level) * 0.37), dy: 0))
            if level == 3 { shots.append(Shot(x: guardX, y: guardY - 38, dx: aim * 2.1, dy: 0)) }
        }
        for j in shots.indices {
            shots[j].x += shots[j].dx
            if abs(shots[j].x - x) < 17 && abs(shots[j].y - y + 25) < 25 { hurt() }
        }
        shots.removeAll { $0.x < -20 || $0.x > 980 }
        for j in axes.indices {
            axes[j].x += axes[j].dx; axes[j].dy += 0.12; axes[j].y += axes[j].dy
            if abs(axes[j].x - guardX) < 35 && abs(axes[j].y - guardY) < 48 {
                axes[j].y = 650; guardHP -= 2; score += 125
            }
        }
        axes.removeAll { $0.y > 550 || $0.x < -24 || $0.x > 980 }
        if guardHP <= 0 && hp > 0 { outcome = .won; score += hearts * 45 }
    }
    func draw(_ c: Canvas) {
        let violet: UInt32 = 0x342e50, gold: UInt32 = 0xe3aa58
        c.rect(0, 0, 960, 540, 0x19182f)
        c.circle(697, 143, 65, 0xdcbfab)
        for i in 0..<7 {
            let u = Double(i) * 163 - 30
            c.rect(u, 167, 40, 278, violet)
            poly(c, [(u - 10,170),(u + 20,104),(u + 50,170)], violet)
            for j in 0..<4 { c.rect(u + 13, 190 + Double(j) * 58, 7, 16, 0x776181) }
        }
        for i in 0..<8 {
            let a = Double(i) * 144
            c.line(a, 271, a + 72, 213, 7, 0x524158); c.line(a + 72, 213, a + 144, 271, 7, 0x524158)
            c.rect(a - 5, 268, 10, 177, 0x524158)
        }
        c.rect(0, floor, 960, 95, 0x3d394d)
        for i in 0..<17 { c.rect(Double(i) * 64, floor + 7, 61, 14, 0x716074); c.rect(Double(i)*64 - 32, floor + 25, 61, 16, 0x54485e) }
        for a in candles {
            c.line(a, 439, a, 411, 5, gold); c.circle(a, 403, 8, 0xfd8739); c.circle(a, 400, 4, 0xffed8e)
        }
        for e in skeletons {
            c.circle(e, 408, 10, 0xebdfc4); c.rect(e - 5, 406, 4, 4, violet)
            c.line(e, 418, e, 432, 4, 0xebdfc4)
            for j in 0..<3 { c.line(e - 7, 420 + Double(j)*4, e + 7, 420 + Double(j)*4, 2, 0xebdfc4) }
            c.line(e, 432, e - 7, 444, 3, 0xebdfc4); c.line(e, 432, e + 8, 444, 3, 0xebdfc4)
        }
        let g = guardX, h = guardY
        poly(c, [(g-12,h-13),(g-39,h-48),(g-69,h-50),(g-47,h-16),(g-28,h+12),(g-8,h+20),
                 (g+15,h+20),(g+48,h-15),(g+62,h-53),(g+36,h-41),(g+12,h-12)], 0x9b4953)
        poly(c, [(g,h-22),(g+27,h+38),(g,h+27),(g-27,h+38)], 0x523044)
        c.circle(g,h-14,13,0xe8ceaf); c.rect(g-9,h-17,18,3,0x642343)
        if inv % 16 < 10 {
            poly(c, [(x-8*facing,y-40),(x+10*facing,y-32),(x-10*facing,y-8),(x-19*facing,y-10)], 0xc65c43)
            c.rect(x-7, y-35, 15, 23, 0x946738); c.circle(x, y-42, 8, 0xe6b88b)
            c.rect(x-8,y-48,16,4,0xdc5d48); c.line(x-3,y-13,x-8,y-2,6,0xb49373); c.line(x+3,y-13,x+9,y-2,6,0xb49373)
        }
        if whip >= 16 && whip <= 27 {
            for n in 0..<13 { let a = Double(n); c.circle(x + facing*(13 + a*8.7), y-32 + sin(a/2)*3, 3, gold) }
        }
        for s in shots { c.circle(s.x,s.y,7,0xf36046); c.circle(s.x,s.y,3,0xffcf78) }
        for s in axes { c.line(s.x-6,s.y+8,s.x+5,s.y-7,4,gold); c.circle(s.x+5,s.y-6,6,0xd9dbe0) }
        c.rect(0,0,960,60,0x151423); c.text("钟楼  \(level)   ·   VAMPIRE KEEP",22,16,21,0xead3aa)
        c.text("体力 \(hp)    红心 \(hearts)",442,18,18,0xf2cb94); c.text("守卫",708,19,16,gold)
        c.rect(762,23,173,10,0x4f3c49); c.rect(762,23,173 * Double(max(0,guardHP))/Double(6+level*2),10,0xc35861)
        terminal(c,outcome,"钟声重归寂静","倒在了钟楼下")
    }
}


private struct Ledge {
    let x: Double, y: Double, w: Double, h: Double
    init(_ x: Double,_ y: Double,_ w: Double,_ h: Double) { self.x=x; self.y=y; self.w=w; self.h=h }
}
private final class Summit: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    let level: Int
    var score = 0, outcome = Outcome.playing
    var blocks = [Ledge]()
    var gems = [CGPoint]()
    var x = 60.0, y = 447.0, vx = 0.0, vy = 0.0, facing = 1.0
    var dash = true, floorContact = true, wall = 0, dashTicks = 0, stamina = 100
    var attempts = 3, best = 0, landingGrace = 0, gemMask = 0
    var stateKey: String { "\(Int(x))/\(Int(y))/\(dash)/\(attempts)/\(gemMask)/\(stamina)/\(best)" }
    init(_ n: Int) {
        level = stage(n)
        switch level {
        case 1:
            blocks = [Ledge(0,450,208,100),Ledge(264,393,122,160),Ledge(456,321,103,230),Ledge(627,253,94,300),Ledge(795,187,165,370)]
        case 2:
            blocks = [Ledge(0,450,154,100),Ledge(231,368,83,180),Ledge(394,289,77,260),Ledge(536,346,74,210),Ledge(686,247,64,300),Ledge(815,172,145,390)]
        default:
            blocks = [Ledge(0,450,145,100),Ledge(223,384,56,180),Ledge(380,269,70,285),Ledge(526,326,74,228),Ledge(678,207,69,350),Ledge(833,143,130,400)]
        }
        gems = blocks.dropFirst().dropLast().map { CGPoint(x:$0.x-18,y:$0.y-28) }
        resetClimber()
    }
    func resetClimber() { x=63; y=450; vx=0; vy=0; dash=true; floorContact=true; wall=0; dashTicks=0; stamina=100; landingGrace=8; gemMask=0 }
    func step(_ i: InputFrame) {
        guard outcome == .playing else {
            if i.pressed.contains(.action) { outcome = .playing; score=0; attempts=3; best=0; sounds = MechanismSounds(); resetClimber() }
            return
        }
        let dx = direction(i)
        if dx != 0 { facing=dx }
        if dash && i.pressed.contains(.action) {
            var a=dx
            let b = (i.held.contains(.down) ? 1.0 : 0) - (i.held.contains(.up) ? 1.0 : 0)
            if a == 0 && b == 0 { a=facing }
            let factor = (a != 0 && b != 0) ? 5.35 : 7.55
            vx=a*factor; vy=b*factor; dashTicks=17; sounds.cue(932, 0.075, 0.14, 1); dash=false; floorContact=false; landingGrace=0
        } else if dashTicks == 0 {
            vx += clamp(dx*2.75-vx,-0.38,0.38)
            vy = min(8,vy+0.235)
            if wall != 0 && i.held.contains(.alt) && stamina > 0 {
                vy = i.held.contains(.up) ? -1.7 : (i.held.contains(.down) ? 1.45 : 0)
                stamina -= 1
                vx = Double(wall)*0.6
            }
            if i.pressed.contains(.up) && (landingGrace > 0 || wall != 0) {
                vy = -6.45
                if wall != 0 && !floorContact { vx = -Double(wall)*4.6; sounds.cue(495, 0.06, 0.13, 0) }
                landingGrace=0; floorContact=false
            }
        }
        let oldX=x, oldY=y
        x=clamp(x+vx,9,951)
        wall=0
        for r in blocks where y > r.y + 1 && y-23 < r.y+r.h {
            if oldX+8 <= r.x+0.1 && x+8 >= r.x { x=r.x-8; vx=0; wall=1 }
            if oldX-8 >= r.x+r.w-0.1 && x-8 <= r.x+r.w { x=r.x+r.w+8; vx=0; wall = -1 }
        }
        floorContact=false
        y+=vy
        for r in blocks where x+7 > r.x && x-7 < r.x+r.w {
            if vy >= 0 && oldY <= r.y+0.01 && y >= r.y {
                y=r.y; vy=0; floorContact=true; dash=true; stamina=100; landingGrace=9; dashTicks=0
            } else if vy < 0 && oldY-23 >= r.y+r.h && y-23 <= r.y+r.h { y=r.y+r.h+23; vy=0; dashTicks=0 }
        }
        landingGrace=max(0,landingGrace-1); dashTicks=max(0,dashTicks-1)
        for (j,g) in gems.enumerated() where gemMask & (1 << j) == 0 {
            if abs(x-g.x)<19 && abs(y-12-g.y)<24 && !dash { dash=true; gemMask |= 1 << j; score+=100; sounds.cue(1480, 0.13, 0.16, 0) }
        }
        let height=max(0,Int(450-y))
        if height>best { score+=height-best; best=height }
        if y > 572 {
            attempts-=1
            if attempts<=0 { outcome = .lost } else { resetClimber() }
        }
        if let last=blocks.last, x>last.x+47 && floorContact && y <= last.y+1 { score+=300; outcome = .won }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x262c61)
        for j in 0..<32 { let u=Double((j*137)%940+10), v=Double((j*53)%204+55); c.circle(u,v,Double(1+j%2),0xa3cfea) }
        c.circle(725,102,34,0xf6e9cc)
        for j in 0..<6 {
            let u=Double(j)*208-75, v=Double((j*49)%92+110)
            poly(c,[(u-125,430),(u,v),(u+191,430)],0x475183)
            poly(c,[(u-30,v+53),(u,v),(u+44,v+70),(u+14,v+53),(u+3,v+64),(u-6,v+43)],0x9baec7)
        }
        for (j,r) in blocks.enumerated() {
            c.rect(r.x,r.y,r.w,r.h,0x3d315d)
            poly(c,[(r.x+2,r.y+5),(r.x+r.w,r.y+9),(r.x+r.w*0.52,r.y+75)],0x634979)
            c.rect(r.x,r.y,r.w,7,0xd9eff2); c.rect(r.x,r.y+7,r.w,4,0x80bddb)
            for t in 0..<Int(r.w/21) { let u=r.x+Double(t)*21+12; poly(c,[(u-4,r.y+9),(u+4,r.y+9),(u,r.y+Double(18+(j+t)%8))],0x9bd6e6) }
        }
        for (j,g) in gems.enumerated() where gemMask & (1 << j) == 0 {
            poly(c,[(g.x,g.y-12),(g.x+8,g.y),(g.x,g.y+12),(g.x-8,g.y)],0x78f7cc)
            c.line(g.x-3,g.y-2,g.x,g.y-7,2,0xe4fff5)
        }
        if let last=blocks.last {
            let u=last.x+57
            c.rect(u,last.y-52,3,52,0xede7db); poly(c,[(u+3,last.y-52),(u+32,last.y-48),(u+3,last.y-36)],0xf25d82)
        }
        if dashTicks>0 { for j in 1...3 { c.circle(x-Double(j)*vx*1.7,y-12-Double(j)*vy*1.7,Double(9-j),0x69c9e5,0.4) } }
        let hair: UInt32 = dash ? 0xf45a69 : 0x79d7eb
        c.circle(x-facing*11,y-12,7,hair); c.circle(x-facing*5,y-19,8,hair)
        c.rect(x-6,y-14,12,10,0x437ea4); c.circle(x+facing*2,y-19,6,0xffcdab)
        c.rect(x-6,y-25,12,4,hair); c.rect(x-7,y-4,5,4,0x342942); c.rect(x+3,y-4,6,4,0x342942)
        c.rect(0,0,960,46,0x1a2043); c.text("CELESTE  /  山脊 \(level)",20,9,20,0xe9e6ed)
        c.text("攀力 \(stamina)     余命 \(attempts)",560,11,17,0xd0deec); c.text(dash ? "冲刺就绪" : "冲刺已用",840,11,17,dash ? 0x8de2d3 : 0xb4a7cd)
        terminal(c,outcome,"抵达风雪之上","风雪吞没了山路")
    }
}


private final class ToonDuel: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    let level: Int
    var score=0, outcome=Outcome.playing
    var x=102.0, y=448.0, vy=0.0, grounded=true, hp=3, charge=0, boss=30, tick=0, reload=0, inv=0, parryGlow=0
    var incoming=[Shot](), pellets=[Shot]()
    var bossTotal: Int { 25+level*7 }
    var phase: Int { (boss*3>bossTotal*2) ? 1 : (boss*3>bossTotal ? 2 : 3) }
    var bossY: Double { 372 + sin(Double(tick)/56)*Double(5+phase*2) }
    var stateKey: String { "\(Int(x)),\(Int(y))|\(hp)|\(boss)|\(charge)|\(pellets.count)|\(score)" }
    init(_ n: Int) { level=stage(n); boss=bossTotal }
    func restart() {
        score=0; outcome = .playing; x=102; y=448; vy=0; grounded=true; hp=3; charge=0; boss=bossTotal
        tick=0; reload=0; inv=0; parryGlow=0; incoming=[]; pellets=[]; sounds = MechanismSounds()
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { restart() }; return }
        tick+=1; inv=max(0,inv-1); parryGlow=max(0,parryGlow-1); reload=max(0,reload-1)
        x=clamp(x+direction(i)*2.8,17,685)
        if i.pressed.contains(.up) {
            if grounded { vy = -7.8; grounded=false }
            else if let k=incoming.firstIndex(where: { $0.type==1 && abs($0.x-x)<46 && abs($0.y-y+23)<54 }) {
                incoming.remove(at:k); vy = -7.2; charge=min(5,charge+1); score+=90; parryGlow=23; sounds.cue(1175, 0.10, 0.18, 0)
            }
        }
        vy+=0.21; y+=vy
        if y>=448 { y=448; vy=0; grounded=true }
        if reload==0 && (i.held.contains(.action) || i.pressed.contains(.action)) {
            let diagonal=i.held.contains(.up)
            pellets.append(Shot(x:x+14,y:y-23,dx:diagonal ? 5.6 : 7.6,dy:diagonal ? -4.1 : 0))
            reload=14; sounds.cue(386, 0.033, 0.075, 1)
        }
        if charge>0 && i.pressed.contains(.alt) {
            charge-=1; sounds.cue(147, 0.19, 0.24, 2); pellets.append(Shot(x:x+20,y:y-25,dx:6.1,dy:0,type:2))
        }
        for j in pellets.indices {
            pellets[j].x+=pellets[j].dx; pellets[j].y+=pellets[j].dy
            if abs(pellets[j].x-824)<77 && abs(pellets[j].y-bossY)<86 {
                let hits=pellets[j].type==2 ? 6 : 1
                score+=hits*8; boss-=hits; pellets[j].x=1000
            }
        }
        pellets.removeAll { $0.x>976 || $0.y < -20 }
        if boss<=0 { outcome = .won; score+=hp*150; return }
        let beat=135-phase*16-level*8
        if tick%beat==0 {
            let cycle=tick/beat
            let pink=cycle%3==1
            switch level {
            case 1:
                incoming.append(Shot(x:752,y:pink ? 382 : 432,dx: -2.6-Double(phase)*0.45,dy:0,type:pink ? 1 : 0))
                if phase==3 && !pink { incoming.append(Shot(x:787,y:347,dx:-2.5,dy:0,type:2)) }
            case 2:
                incoming.append(Shot(x:clamp(x+Double((cycle%3)-1)*69,40,678),y:72,dx:0,dy:2,type:pink ? 1 : 3))
                if phase>1 { incoming.append(Shot(x:749,y:425,dx:-2.9,dy:0,type:0)) }
            default:
                let tx=x-787, ty=y-25-bossY, length=max(1,hypot(tx,ty))
                incoming.append(Shot(x:787,y:bossY,dx:tx/length*3.2,dy:ty/length*3.2,type:pink ? 1 : 4))
                if phase>1 { incoming.append(Shot(x:741,y:420,dx:-3.2,dy:-2.4,type:5)) }
            }
        }
        for j in incoming.indices {
            incoming[j].x+=incoming[j].dx; incoming[j].y+=incoming[j].dy
            if level==2 && abs(incoming[j].dx)<0.01 { incoming[j].dy=min(5.5,incoming[j].dy+0.04) }
            if incoming[j].type==5 {
                incoming[j].dy+=0.078
                if incoming[j].y>433 { incoming[j].dy = -3.9; incoming[j].y=433 }
            }
            if inv==0 && abs(incoming[j].x-x)<19 && abs(incoming[j].y-y+22)<24 {
                hp-=1; inv=106; incoming[j].y=800
                if hp<=0 { outcome = .lost }
            }
        }
        incoming.removeAll { $0.x < -27 || $0.y>560 || $0.y < -30 }
    }
    func draw(_ c: Canvas) {
        let ink:UInt32=0x392e31, cream:UInt32=0xffe7bd
        c.rect(0,0,960,540,0xf1dcae); c.circle(218,143,61,0xf5e7be)
        for i in 0..<6 {
            let a=Double(i)*208-50
            oval(c,a-80,236+Double((3*i)%5)*11,247,146,0xa4b38a)
            c.rect(a,295,7,145,0xcc9d71); c.rect(a+79,295,7,145,0xcc9d71)
        }
        c.rect(0,332,960,7,0xc09369); c.rect(0,363,960,7,0xc09369)
        c.rect(0,444,960,96,0x936851); c.rect(0,442,960,11,0x83965b)
        for i in 0..<25 { c.line(Double(i)*40-30,481,Double(i)*40+2,465,3,0xc49767) }
        let a=825.0,b=bossY, skin:UInt32=level==1 ? 0xac8054 : (level==2 ? 0xe8cf93 : 0xd88243)
        for k in 0..<2 {
            let sign = k==0 ? -1.0 : 1.0
            c.line(a+sign*42,b+1,a+sign*70,b+24,8,ink); c.circle(a+sign*75,b+18,11,cream)
        }
        if level==3 { poly(c,[(a-56,b-55),(a+59,b-54),(a+13,b+82),(a-12,b+82)],ink); poly(c,[(a-49,b-52),(a+52,b-50),(a+10,b+73)],skin) }
        else { oval(c,a-69,b-79,138,157,ink); oval(c,a-64,b-73,128,147,skin) }
        for k in 0..<3 {
            let d=Double(k-1)
            poly(c,[(a-4,b-62),(a+d*39-4,b-117+abs(d)*18),(a+d*42+11,b-112+abs(d)*18),(a+5,b-62)],0x526f50)
        }
        for k in 0..<2 {
            let e=a-26+Double(k)*40
            oval(c,e,b-38,23,34,cream); oval(c,e+3,b-24,9,17,ink)
            c.line(e-1,b-41-Double(phase)*2,e+21,b-35,4,ink)
        }
        oval(c,a-30,b+12,60,24+Double(phase)*4,ink); c.rect(a-20,b+15,39,7,cream)
        for s in incoming {
            let fill:UInt32=s.type==1 ? 0xfc76ac : (s.type==3 ? 0x75a9b1 : 0xae7050)
            c.circle(s.x,s.y,13,ink); c.circle(s.x,s.y,10,fill); c.circle(s.x-3,s.y-4,3,cream)
            if s.type==1 { c.line(s.x-4,s.y,s.x+4,s.y,2,cream); c.line(s.x,s.y-4,s.x,s.y+4,2,cream) }
        }
        for s in pellets { oval(c,s.x-7,s.y-4,s.type==2 ? 32 : 15,s.type==2 ? 15 : 8,0x54a9a7) }
        if parryGlow>0 { c.circle(x,y-22,28,0xff9bbb,0.45) }
        if inv%18<12 {
            c.line(x-5,y-14,x-10,y-2,5,ink); c.line(x+4,y-14,x+10,y-2,5,ink)
            oval(c,x-15,y-5,16,7,ink); oval(c,x+5,y-5,17,7,ink)
            oval(c,x-10,y-30,20,19,ink); c.rect(x-9,y-19,18,6,0xb74740)
            c.circle(x-11,y-35,7,ink); c.circle(x-11,y-35,4,cream)
            oval(c,x-11,y-46,27,22,ink); oval(c,x-9,y-44,23,18,cream)
            c.rect(x-11,y-48,27,4,ink); c.line(x+3,y-47,x+8,y-59,4,cream); c.line(x+5,y-52,x+7,y-56,4,0xd04842)
            c.rect(x+8,y-40,3,6,ink); c.line(x+8,y-24,x+19,y-25,5,cream)
        }
        c.rect(0,0,960,47,0x3f3534); c.text("INK GARDEN  ·  根茎剧场 \(level)",19,9,20,cream)
        c.text("HP \(hp)    扑克牌 \(charge)",423,11,17,cream); c.text("幕 \(phase)",685,11,17,cream)
        c.rect(752,18,184,11,0x6a5550); c.rect(752,18,184*Double(max(0,boss))/Double(bossTotal),11,0xe7a671)
        terminal(c,outcome,"KNOCKOUT!   花园落幕","本次演出散场")
    }
}


private final class DeepNest: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    let level:Int
    var score=0, outcome=Outcome.playing
    var x=63.0,y=443.0,vy=0.0,facing=1.0
    var hp=5,soul=0,guardHP=8, inv=0,clock=0, slash=0, cooldown=0, focusing=0
    var grounded=true, plunging=false, didHit=false, enteredFromLeft=true
    var shells=[Double](), mist=[Shot]()
    var gapStart:Double { level==2 ? 312 : 355 }
    var gapEnd:Double { gapStart + Double(116+level*29) }
    var beetle:Double { 796+sin(Double(clock)/(level==3 ? 58.0 : 81.0))*64 }
    var beetleY:Double {
        guard level>=2 else { return 412 }
        return 412-max(0,sin(Double(clock)/61))*Double(40+8*level)
    }
    var stateKey:String { "\(Int(x)),\(Int(y)),\(hp),\(soul),\(guardHP),\(shells.count),\(focusing),\(score)" }
    init(_ n:Int) { level=stage(n); restart() }
    func restart() {
        score=0; outcome = .playing; x=63; y=443; vy=0; facing=1; hp=5; soul=0; guardHP=5+level*2
        sounds = MechanismSounds(); enteredFromLeft=true; inv=0; clock=0; slash=0; cooldown=0; focusing=0; grounded=true; plunging=false; didHit=false
        shells = level==1 ? [211,625] : [199,269,633]; mist=[]
    }
    func hurt() {
        guard inv==0 else { return }
        hp-=1; inv=108; focusing=0
        if hp<=0 { outcome = .lost }
    }
    func step(_ i:InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { restart() }; return }
        clock+=1; inv=max(0,inv-1); cooldown=max(0,cooldown-1); slash=max(0,slash-1)
        if i.held.contains(.alt) && grounded && hp<5 && soul>=3 && direction(i)==0 && slash==0 {
            focusing+=1
            if focusing>=88 { hp+=1; soul-=3; focusing=0; sounds.cue(659, 0.21, 0.16, 0) }
        } else { focusing=0 }
        let d=direction(i)
        if d != 0 { facing=d }
        x=clamp(x+d*2.35,15,941)
        if i.pressed.contains(.up) && grounded { vy = -7.2; grounded=false; focusing=0 }
        if (i.held.contains(.action) || i.pressed.contains(.action)) && cooldown==0 && focusing==0 {
            slash=14; cooldown=29; plunging=i.held.contains(.down) && !grounded; didHit=false
        }
        let inGap = x>gapStart && x<gapEnd
        if !inGap && grounded { enteredFromLeft = x<=gapStart }
        vy=min(9,vy+0.215); y+=vy
        if !inGap && vy>=0 && y>=443 { grounded=true; y=443; vy=0 } else { grounded=false }
        if plunging && slash>0 && !didHit && inGap && y>=403 && y<=454 && vy>=0 {
            vy = -7.05; slash=0; didHit=true; sounds.cue(830, 0.075, 0.15, 1)
        }
        if inGap && y>448 {
            hurt(); x=(enteredFromLeft ? gapStart-16 : gapEnd+16); y=443; vy=0; grounded=true
        }
        for j in shells.indices {
            let origin = j%2==0 ? 1.0 : -1.0
            shells[j]+=sin(Double(clock)/55)*0.36*origin
        }
        func connects(_ a:Double,_ b:Double)->Bool {
            guard slash>0 && !didHit else { return false }
            if plunging { return abs(a-x)<30 && b-y > -12 && b-y<54 }
            let offset=(a-x)*facing
            return offset >= -4 && offset<69 && abs(b-y+21)<34
        }
        if let k=shells.firstIndex(where:{connects($0,426)}) {
            sounds.cue(plunging ? 830 : 415, 0.075, 0.15, 1)
            shells.remove(at:k); soul=min(9,soul+2); score+=90; didHit=true
            if plunging { vy = -7.3 }
        }
        if connects(beetle,beetleY) {
            sounds.cue(plunging ? 830 : 349, 0.075, 0.17, 1)
            guardHP-=1; soul=min(9,soul+1); score+=60; didHit=true
            if plunging { vy = -7.3 }
        }
        if shells.contains(where:{abs($0-x)<20 && abs(y-20-426)<24}) { hurt() }
        if abs(x-beetle)<32 && abs(y-20-beetleY)<35 && !(slash > 0 && plunging && didHit) { hurt() }
        if clock % (211-level*27)==0 && x>gapEnd-55 {
            mist.append(Shot(x:beetle,y:beetleY+4,dx:beetle>x ? -2.5 : 2.5,dy:0))
            if level==3 { mist.append(Shot(x:beetle,y:beetleY-36,dx:beetle>x ? -1.9 : 1.9,dy:0)) }
        }
        for j in mist.indices {
            mist[j].x+=mist[j].dx
            if abs(mist[j].x-x)<17 && abs(mist[j].y-y+22)<22 { hurt() }
        }
        mist.removeAll { $0.x < -20 || $0.x > 980 }
        if guardHP<=0 && hp>0 { outcome = .won; score+=150*hp }
    }
    func draw(_ c:Canvas) {
        let bone:UInt32=0xeee8d5, blue:UInt32=0x536c80
        c.rect(0,0,960,540,0x111c2a)
        for k in 0..<18 {
            let a=Double(k)*63+13, h=Double((k*59)%132+58)
            poly(c,[(a-31,0),(a+29,0),(a+16,h*0.65),(a+5,h)],0x243947)
            c.line(a,506,a+22,215+Double((k*27)%114),6,0x21313e)
            c.circle(a+22,215+Double((k*27)%114),5,0x70918b,0.64)
        }
        for k in 0..<37 { let a=Double((k*173)%960), b=Double((k*97)%382+66); c.circle(a,b,Double(k%3+1),0x64a4ad,0.45) }
        c.rect(0,443,gapStart,97,0x273c47); c.rect(gapEnd,443,960-gapEnd,97,0x273c47)
        c.rect(0,443,gapStart,4,0x668891); c.rect(gapEnd,443,960-gapEnd,4,0x668891)
        for j in 0..<Int((gapEnd-gapStart)/12)+1 {
            let a=gapStart+Double(j)*12
            poly(c,[(a-3,493),(a+6,440),(a+13,493)],0x748d96)
        }
        for a in shells {
            oval(c,a-15,415,30,24,0x7592a1); c.line(a-9,431,a-14,440,3,blue); c.line(a+5,432,a+11,440,3,blue)
            c.circle(a-8,424,2,bone); c.line(a+2,417,a+9,430,2,0x3b5669)
        }
        let g=beetle, b=beetleY
        oval(c,g-32,b-21,65,47,0x405774); oval(c,g-27,b-19,27,33,0x71899a)
        c.line(g-24,b-16,g-39,b-39,6,bone); c.line(g-39,b-39,g-35,b-48,4,bone)
        c.line(g-11,b-17,g-8,b-34,5,bone); c.circle(g-22,b-6,3,0xffbd76)
        for j in 0..<3 { let u=g-14+Double(j)*15; c.line(u,b+14,u-9,b+30,4,blue) }
        for s in mist { c.circle(s.x,s.y,9,0xeb9855,0.48); c.circle(s.x,s.y,4,0xffdb8f) }
        if focusing>0 { c.circle(x,y-19,14+Double(focusing)/4,0xb2e0df,0.25) }
        if inv%16<10 {
            poly(c,[(x-6,y-23),(x+6,y-24),(x+14,y-2),(x+3,y-7),(x-1,y),(x-12,y-8),(x-17,y-3)],0x50556e)
            oval(c,x-12,y-39,24,19,bone)
            c.line(x-8,y-36,x-15,y-47,5,bone); c.line(x-15,y-47,x-12,y-54,4,bone)
            c.line(x+8,y-36,x+12,y-50,5,bone); c.line(x+12,y-50,x+10,y-55,3,bone)
            oval(c,x-7,y-32,5,7,0x151d27); oval(c,x+3,y-32,5,7,0x151d27)
        }
        if slash>0 {
            if plunging { poly(c,[(x-6,y),(x+6,y),(x,y+43)],bone); c.line(x-16,y+20,x-7,y+35,2,0x9fd6dc) }
            else { poly(c,[(x+facing*8,y-24),(x+facing*65,y-21),(x+facing*8,y-16)],bone); c.line(x+facing*43,y-29,x+facing*62,y-23,2,0x9fd6dc) }
        }
        c.rect(0,0,960,54,0x101822); c.text("DEEP NEST   /   遗巢 \(level)",20,12,20,bone)
        for k in 0..<5 { c.circle(422+Double(k)*23,26,8,k<hp ? bone : 0x31404b) }
        c.text("魂 \(soul)/9",577,15,16,bone); c.text("守卫",721,15,16,bone)
        c.rect(778,22,157,8,0x32404f); c.rect(778,22,157*Double(max(guardHP,0))/Double(5+level*2),8,0xb99872)
        terminal(c,outcome,"守卫沉入梦中","面具破碎了")
    }
}
