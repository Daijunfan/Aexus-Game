import Foundation
import CoreGraphics
import OldGamesArcadeCore

private struct MFPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func near(_ p: MFPoint, _ r: Double) -> Bool {
        let dx = x - p.x, dy = y - p.y
        return dx * dx + dy * dy < r * r
    }
}
private struct MFRound {
    var p: MFPoint
    var dx: Double
    var dy: Double
    var kind: Int
    var power: Int
    init(_ p: MFPoint, _ dx: Double, _ dy: Double, _ kind: Int = 0, _ power: Int = 1) {
        self.p = p; self.dx = dx; self.dy = dy; self.kind = kind; self.power = power
    }
    mutating func move() { p.x += dx; p.y += dy }
    var onScreen: Bool { p.x >= -32 && p.x < 992 && p.y >= 32 && p.y < 556 }
}
private func mfAxis(_ i: InputFrame, _ positive: Button, _ negative: Button) -> Double {
    (i.held.contains(positive) ? 1.0 : 0.0) - (i.held.contains(negative) ? 1.0 : 0.0)
}
private func mfBound(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo, x)) }
private func mfPoly(_ c: Canvas, _ p: MFPoint, _ scale: Double, _ rgb: UInt32, _ points: [(Double, Double)]) {
    guard let first = points.first else { return }
    let g = c.context
    g.beginPath(); g.move(to: CGPoint(x: p.x + first.0 * scale, y: p.y + first.1 * scale))
    for pt in points.dropFirst() { g.addLine(to: CGPoint(x: p.x + pt.0 * scale, y: p.y + pt.1 * scale)) }
    g.closePath(); g.setFillColor(c.color(rgb)); g.fillPath()
}
private func mfStars(_ c: Canvas, _ tick: Int, _ color: UInt32, sideways: Bool = false) {
    for n in 0..<85 {
        let offset = Double(tick % 216000) * (0.25 + Double(n % 3) * 0.17)
        let x = (Double((n * 359 + n * n * 11) % 960) + (sideways ? 216000 - offset : 0)).truncatingRemainder(dividingBy: 960)
        let y = (Double((n * 83 + n * n * 7) % 540) + (sideways ? 0 : offset)).truncatingRemainder(dividingBy: 540)
        c.rect(x, y, sideways ? 2.8 : 1.7, 1.7, color, 0.3 + 0.15 * Double(n % 4))
    }
}
private class MFGame: ArcadeGame, ArcadeAudioSource {
    private var audio: [ArcadeTone] = []
    func cue(_ hz: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        if audio.count < 16 { audio.append(ArcadeTone(hz,duration,volume,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let pending = audio; audio.removeAll(keepingCapacity:true); return pending
    }
    var score = 0
    var outcome = Outcome.playing
    let sector: Int
    var tick = 0
    var hull = 3
    var invulnerable = 0
    var flares: [(MFPoint, Int, UInt32)] = []
    init(_ level: Int) { sector = min(3, max(1, level)) }
    var stateKey: String { "\(score)/\(outcome.rawValue)/\(hull)" }
    func step(_ input: InputFrame) {}
    func draw(_ c: Canvas) {}
    func advance() {
        tick += 1
        invulnerable = max(0, invulnerable - 1)
        flares = flares.compactMap { $0.1 > 1 ? ($0.0, $0.1 - 1, $0.2) : nil }
    }
    func spark(_ p: MFPoint, _ rgb: UInt32) { flares.append((p, 24, rgb)) }
    func hit(_ p: MFPoint) {
        guard outcome == .playing && invulnerable == 0 else { return }
        hull -= 1; invulnerable = 135; cue(hull == 0 ? 64 : 103,0.18,0.19,3); spark(p, 0xffa048)
        if hull <= 0 { outcome = .lost }
    }
    func panel(_ c: Canvas, _ name: String, _ detail: String, _ accent: UInt32) {
        for (p, life, rgb) in flares {
            let d = Double(25 - life)
            for n in 0..<8 {
                let a = Double(n) * .pi / 4
                c.line(p.x + cos(a)*d*0.7, p.y + sin(a)*d*0.7, p.x + cos(a)*d, p.y + sin(a)*d, 2, rgb, Double(life)/24)
            }
        }
        c.rect(0, 0, 960, 44, 0x0c1421)
        c.rect(0, 42, 960, 2, accent)
        c.text(name, 18, 9, 17, accent); c.text(detail, 305, 10, 15, 0xf2f2ed)
        c.text("S\(sector)   ◆ \(max(0,hull))   \(score)", 735, 10, 16, 0xffe5a1)

    }
}

private final class MFRType: MFGame {
    struct Crawler { var p: MFPoint; var phase: Double; var hp: Int; let base: Double }
    var ship = MFPoint(150, 285), force = MFPoint(188, 285)
    var mode = 0, charge = 0
    var swarm: [Crawler] = []
    var cannon: [MFRound] = [], plasma: [MFRound] = []
    var coreHP: Int, spawned = 0
    var baseCount: Int { 8 + sector * 2 }
    var bossActive: Bool { spawned >= baseCount && swarm.isEmpty }
    var nucleus: MFPoint { MFPoint(820, 281 + sin(Double(tick) / (90 - Double(sector)*9)) * 112) }
    var irisOpen: Bool { tick % 215 < 145 }
    override init(_ level: Int) {
        coreHP = 11 + min(3, max(1, level)) * 3
        super.init(level)
        swarm = [Crawler(p: MFPoint(680, 285), phase: 0, hp: 2, base: 285)]
        spawned = 1
    }
    func edge(_ x: Double, ceiling: Bool) -> Double {
        let t = (x + Double(tick) * 0.75) / 83
        let tooth = max(0, cos(t * 0.6 + (ceiling ? 0.0 : 2.4)))
        let wall = ceiling ? 57 + sin(t) * 9 + tooth * Double(22 + 12 * sector) : 515 + sin(t) * 8 - tooth * Double(29 + 13 * sector)
        if sector == 2 {
            let shelf = max(0, sin(t * 0.41 + (ceiling ? 0 : Double.pi)))
            return wall + (ceiling ? 1 : -1) * shelf * shelf * 76
        }
        if sector == 3 {
            let valve = pow(max(0, cos(t * 0.47)), 5) * (60 + 36 * sin(Double(tick) / 70))
            return wall + (ceiling ? valve : -valve)
        }
        return wall
    }
    override var stateKey: String {
        "\(super.stateKey)/\(Int(ship.x)),\(Int(ship.y))/\(mode)/\(Int(force.x))/\(charge)/\(coreHP)/\(swarm.count)/\(cannon.count)"
    }
    override func step(_ i: InputFrame) {
        advance()
        ship.x = mfBound(ship.x + mfAxis(i,.right,.left)*2.9, 25, 899)
        ship.y = mfBound(ship.y + mfAxis(i,.down,.up)*2.9, 60, 517)
        if ship.y < edge(ship.x,ceiling:true)+7 || ship.y > edge(ship.x,ceiling:false)-7 { hit(ship) }
        if i.pressed.contains(.alt) { mode = mode == 0 ? 1 : 2; cue(mode == 1 ? 480 : 280,0.09,0.13,1) }
        if mode == 0 { force = MFPoint(ship.x+34,ship.y) }
        if mode == 1 { force.x = min(900, force.x+6); force.y += (ship.y-force.y)*0.018 }
        if mode == 2 {
            let dx = ship.x+34-force.x, dy = ship.y-force.y, dist = max(1,hypot(dx,dy))
            if dist < 10 { mode = 0 } else { force.x += dx/dist*7; force.y += dy/dist*7 }
        }
        if i.held.contains(.action) {
            if charge == 0 { cue(250,0.04,0.09,1); cannon.append(MFRound(MFPoint(ship.x+18,ship.y),8,0)) }
            charge = min(140,charge+1)
        } else if charge > 0 {
            if charge >= 18 { cue(Double(4+charge/20)*82,0.13,0.16,1); cannon.append(MFRound(ship,9,0,1,1 + charge/22)) }
            charge = 0
        } else if i.pressed.contains(.action) { cannon.append(MFRound(ship,8,0)) }
        if tick % 35 == 0 && (mode == 1 || charge > 0) { cannon.append(MFRound(force,6.3,0,2)) }
        if spawned < baseCount && tick % (130 - sector*10) == 0 {
            let b = 150 + Double((spawned*83+sector*39)%245)
            swarm.append(Crawler(p: MFPoint(973,b), phase: Double(spawned), hp: 1+sector, base:b)); spawned += 1
        }
        for k in swarm.indices {
            swarm[k].p.x -= 1.3 + Double(sector)*0.18
            swarm[k].phase += 0.021
            swarm[k].p.y = swarm[k].base + 38*sin(swarm[k].phase)
            if swarm[k].p.near(force,26) { swarm[k].hp = 0; score += 65; spark(swarm[k].p,0xffaa54); continue }
            if swarm[k].p.near(ship,18) { hit(ship) }
            if (tick + k*19) % 150 == 0 {
                let p = swarm[k].p, dx = ship.x-p.x, dy = ship.y-p.y, dist = max(1,hypot(dx,dy))
                plasma.append(MFRound(p,dx/dist*2.1,dy/dist*2.1))
            }
        }
        swarm.removeAll { $0.hp <= 0 || $0.p.x < -25 }
        if bossActive && tick % (83 - 9*sector) == 0 {
            let p = nucleus, a = atan2(ship.y-p.y,ship.x-p.x)
            if sector >= 2 && !irisOpen {
                let spin = Double(tick % 387) / 34
                for j in 0..<8 {
                    let d = spin + Double(j) * Double.pi / 4
                    plasma.append(MFRound(p,cos(d)*1.52,sin(d)*1.52))
                }
            }
            for j in -sector...sector {
                let angle = a + Double(j)*0.16
                plasma.append(MFRound(p,cos(angle)*2.2,sin(angle)*2.2))
            }
        }
        var carried: [MFRound] = []
        for var b in cannon {
            b.move()
            if let k = swarm.firstIndex(where: { $0.hp > 0 && $0.p.near(b.p,b.kind == 1 ? 30 : 17) }) {
                swarm[k].hp -= b.power
                if swarm[k].hp <= 0 { score += 100; spark(swarm[k].p,0xe07951) }
                if b.kind != 1 { continue }
                b.power -= 1
            }
            if bossActive && nucleus.near(b.p,36) {
                if irisOpen { coreHP -= max(1,b.power); score += 25; spark(b.p,0xff8837) }
                if coreHP <= 0 && outcome == .playing { outcome = .won; score += 1600 }
                continue
            }
            if b.onScreen && b.power > 0 { carried.append(b) }
        }
        cannon = carried
        var hot: [MFRound] = []
        for var b in plasma {
            b.move()
            if force.near(b.p,18) { spark(b.p,0xffb82d) }
            else if ship.near(b.p,10) { hit(ship) }
            else if b.onScreen { hot.append(b) }
        }
        plasma = hot
    }
    override func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x0c1224); mfStars(c,tick,0x7b9fa9,sideways:true)
        for x in stride(from: 0.0,to: 960.0,by: 8.0) {
            let top = edge(x,ceiling:true), floor = edge(x,ceiling:false)
            c.rect(x,43,8,top-43,0x352742); c.rect(x,top-5,8,5,0x80545b)
            c.rect(x,floor,8,540-floor,0x332742); c.rect(x,floor,8,4,0xa25f58)
        }
        for a in swarm where a.hp > 0 {
            let p = a.p
            for j in -2...2 {
                c.line(p.x,p.y,p.x+Double(j*j*4+11),p.y+Double(j)*7+sin(a.phase)*5,3,0xd98c76)
            }
            c.circle(p.x,p.y,12,0xa44753); c.circle(p.x-5,p.y,5,0xffc83e)
        }
        if bossActive {
            let p = nucleus
            for k in 0..<15 {
                let a = Double(k)*0.37+0.45
                let x = p.x+58*cos(a), y = p.y+68*sin(a)
                c.line(x,y,x+30+15*sin(Double(tick)*0.04+a),y+15*sin(a),6,0xa65262)
                c.circle(x,y,12,0x72425b)
            }
            c.circle(p.x,p.y,39,0x66465d); c.circle(p.x-9,p.y,irisOpen ? 23 : 7,irisOpen ? 0xf7aa5d : 0xa78b87)
            c.circle(p.x-14,p.y,irisOpen ? 10 : 4,0x411b41)
        }
        for b in plasma { c.circle(b.p.x,b.p.y,5,0xe96280); c.circle(b.p.x,b.p.y,2,0xffdb84) }
        for b in cannon {
            if b.kind == 1 {
                c.line(b.p.x-29,b.p.y,b.p.x+13,b.p.y,Double(8+b.power),0x298bd8); c.line(b.p.x-19,b.p.y,b.p.x+10,b.p.y,5,0xedfdff)
            } else { c.line(b.p.x-8,b.p.y,b.p.x+3,b.p.y,3,0x95e4f3) }
        }
        if invulnerable % 16 < 10 {
            mfPoly(c,ship,1,0xd4e2e8,[(-24,-5),(-15,-6),(-21,-17),(-2,-12),(8,-4),(22,-1),(10,6),(-22,8)])
            mfPoly(c,ship,1,0x347cb0,[(-7,-7),(0,-8),(10,-2),(-6,-2)])
            c.line(ship.x-21,ship.y+3,ship.x-30-Double(tick%6),ship.y+3,5,0xfc934b)
            if charge > 17 { c.circle(ship.x+20,ship.y,Double(charge)/14,0x71d9fe,0.68) }
        }
        c.circle(force.x,force.y,15,0xc45522); c.circle(force.x,force.y,10,0xffbe43)
        c.circle(force.x+2,force.y-2,5,0xffed97)
        c.rect(force.x-9,force.y-16,16,5,0x9bb4ce); c.rect(force.x-9,force.y+11,16,5,0x9bb4ce)
        panel(c,"R-TYPE  /  BYDO", "FORCE \(mode == 0 ? "DOCKED" : mode == 1 ? "OUT" : "RECALL")    BEAM \(charge*100/140)%",0xfaab64)
    }
}

private final class MFIkaruga: MFGame {
    struct Idol {
        let home: MFPoint
        let white: Bool
        var hp: Int
        var p: MFPoint
    }
    var ship = MFPoint(480,455)
    var white = true, energy = 0, run = 0, chains = 0
    var last: Bool?, wave = 1, cooldown = 0
    var idols: [Idol] = [], rain: [MFRound] = [], bolts: [MFRound] = []
    let ivory: UInt32 = 0xf1e9c9, ink: UInt32 = 0x261934, violet: UInt32 = 0xe189e9
    override init(_ level: Int) { super.init(level); arrange() }
    func arrange() {
        for n in 0..<(6 + (wave-1)*3) {
            let row = n/6, col = n%6
            let x = 178.0 + Double(col)*117
            let y = 92.0 + Double(row)*64 + (sector == 2 ? Double(abs(col-2))*10 : Double(col%2)*14)
            let p = MFPoint(x,y)
            let alignment = sector == 3 ? (col+row+wave)%2 == 0 : ((n/3+wave)%2 == 1)
            idols.append(Idol(home:p,white:alignment,hp:3+sector,p:p))
        }
    }
    override var stateKey: String {
        "\(super.stateKey)/\(Int(ship.x))/\(Int(ship.y))/\(white)/\(energy)/\(wave)/\(chains)/\(idols.map(\.hp))/\(bolts.count)"
    }
    override func step(_ i: InputFrame) {
        advance(); cooldown = max(0,cooldown-1)
        ship.x = mfBound(ship.x+mfAxis(i,.right,.left)*2.8,48,912)
        ship.y = mfBound(ship.y+mfAxis(i,.down,.up)*2.8,69,517)
        if i.pressed.contains(.alt) { white.toggle(); cue(white ? 880 : 440,0.085,0.13,2); spark(ship,white ? ivory : violet) }
        if i.held.contains(.action) || i.pressed.contains(.action) {
            if cooldown == 0 {
                for off in [-8.0,8.0] { bolts.append(MFRound(MFPoint(ship.x+off,ship.y-10),0,-7.8,white ? 1 : 0)) }
                cooldown = 11
            }
        }
        if (i.pressed.contains(.secondary) || (energy >= 12 && i.pressed.contains(.alt))) && energy >= 3 {
            for n in 0..<energy {
                let angle = Double(n) * Double.pi*2/Double(energy)
                bolts.append(MFRound(ship,cos(angle)*4,sin(angle)*4,2,3))
            }
            cue(1175,0.19,0.18,2); energy = 0
        }
        for k in idols.indices {
            let h = idols[k].home, t = Double(tick)/110 + Double(k/3)*0.75
            idols[k].p = MFPoint(h.x + sin(t)*Double(16+8*sector),h.y + cos(t*0.7)*13)
            if idols[k].p.near(ship,20) { hit(ship) }
            let interval = 155 - 11*sector
            if (tick + k*23)%interval == 0 {
                let p = idols[k].p, aim = atan2(ship.y-p.y,ship.x-p.x)
                let n = wave == 3 || sector == 3 ? 2 : 1
                for j in -n...n {
                    let a = aim + Double(j)*0.18
                    rain.append(MFRound(p,cos(a)*2.5,sin(a)*2.5,idols[k].white ? 1 : 0))
                }
            }
        }
        var next: [MFRound] = []
        for var b in bolts {
            if b.kind == 2, let goal = idols.filter({ $0.hp > 0 }).min(by: { hypot($0.p.x-b.p.x,$0.p.y-b.p.y) < hypot($1.p.x-b.p.x,$1.p.y-b.p.y) }) {
                let dx = goal.p.x-b.p.x, dy = goal.p.y-b.p.y, d = max(1,hypot(dx,dy))
                b.dx = 0.72*b.dx + 0.28*dx/d*8; b.dy = 0.72*b.dy + 0.28*dy/d*8
            }
            b.move()
            if let k = idols.firstIndex(where: { $0.hp > 0 && $0.p.near(b.p,21) }) {
                let same = (b.kind == 1) == idols[k].white
                idols[k].hp -= b.kind == 2 ? 5 : (same ? 1 : 2)
                if idols[k].hp <= 0 {
                    let color = idols[k].white, p = idols[k].p
                    score += 90
                    if last == color { run += 1 } else { if run > 0 { chains = 0 }; run = 1 }
                    last = color
                    if run == 3 { run = 0; chains += 1; cue(784,0.10,0.15,2); score += 250 * min(8,chains) }
                    spark(p,color ? ivory : violet)
                    if same && b.kind != 2 {
                        for d in [-0.7,0.0,0.7] { rain.append(MFRound(p,d,2.7,color ? 1 : 0)) }
                    }
                }
            } else if b.onScreen { next.append(b) }
        }
        bolts = next; idols.removeAll { $0.hp <= 0 }
        var surviving: [MFRound] = []
        for var bead in rain {
            bead.move()
            if bead.p.near(ship,(bead.kind == 1) == white ? 23 : 8) {
                if (bead.kind == 1) == white { energy = min(12,energy+1); if energy%3 == 0 { cue(Double(4+energy/3)*110,0.05,0.11,2) }; score += 8; spark(bead.p,white ? ivory : violet) }
                else { hit(ship); chains = 0; run = 0 }
            } else if bead.onScreen { surviving.append(bead) }
        }
        rain = surviving
        if idols.isEmpty && outcome == .playing {
            if wave >= 3 { outcome = .won; score += 800 }
            else { wave += 1; arrange() }
        }
    }
    override func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x505963)
        for n in -1...8 {
            let y = Double(n*94+tick%188)-94
            c.line(25,y,350,y+230,17,0x3e4953); c.line(935,y,610,y+230,17,0x3e4953)
            c.rect(355,y,250,3,0x778082,0.6)
        }
        c.rect(466,45,28,495,0x38434b,0.6)
        for e in idols {
            let p = e.p, color = e.white ? ivory : ink, edge = e.white ? 0x6c929f as UInt32 : violet
            mfPoly(c,p,1.12,edge,[(-22,-10),(-8,-16),(0,-8),(8,-16),(22,-10),(14,6),(0,18),(-14,6)])
            mfPoly(c,p,0.85,color,[(-22,-10),(-8,-16),(0,-8),(8,-16),(22,-10),(14,6),(0,18),(-14,6)])
            c.circle(p.x,p.y,5,edge)
        }
        for b in bolts { c.line(b.p.x,b.p.y,b.p.x-b.dx*1.6,b.p.y-b.dy*1.6,b.kind == 2 ? 5 : 3,b.kind == 2 ? 0xffcd74 : b.kind == 1 ? ivory : violet) }
        for b in rain {
            c.circle(b.p.x,b.p.y,6.4,b.kind == 1 ? 0xadd8e4 : violet); c.circle(b.p.x,b.p.y,4.7,b.kind == 1 ? ivory : ink)
        }
        if invulnerable%16 < 10 {
            let p = ship, col = white ? ivory : ink
            c.circle(p.x,p.y,25,white ? ivory : violet,0.18)
            mfPoly(c,p,1,white ? 0x496170 : violet,[(0,-25),(9,-8),(22,2),(15,15),(6,7),(0,17),(-6,7),(-15,15),(-22,2),(-9,-8)])
            mfPoly(c,p,0.84,col,[(0,-25),(9,-8),(22,2),(15,15),(6,7),(0,17),(-6,7),(-15,15),(-22,2),(-9,-8)])
            c.circle(p.x,p.y,3,white ? 0x59b3cb : violet)
        }
        panel(c,"IKARUGA  /  斑鸠", "\(white ? "白" : "黑")   能量 \(energy)/12   连锁 \(chains)·\(run)   波次 \(wave)/3",0xebdcb8)
    }
}

private func mfStamp(_ c: Canvas, _ p: MFPoint, _ tile: Double, _ mask: [Int], _ width: Int, _ color: UInt32) {
    for (row,bits) in mask.enumerated() {
        for col in 0..<width where (bits >> (width-1-col)) & 1 == 1 {
            c.rect(p.x + (Double(col)-Double(width)/2)*tile,p.y + (Double(row)-Double(mask.count)/2)*tile,tile,tile,color)
        }
    }
}
private final class MFInvaders: MFGame {
    struct Invader { let col: Int; let row: Int }
    var armada: [Invader] = []
    var player = 480.0, ox = 0.0, oy = 0.0, heading = 1.0
    var cannon: MFRound?, drops: [MFRound] = []
    var brick: Set<Int> = []
    var stepTick = 0, march = 0, wave = 1, serial = 0
    var ufo: Double?, bonusCount = 0
    let crab = [[0x082,0x044,0x0fe,0x1bb,0x3ff,0x2fe,0x282,0x044],
                [0x082,0x244,0x2fe,0x3bb,0x3ff,0x0fe,0x082,0x101]]
    let octo = [[0x0f0,0x3fc,0x7fe,0x657,0x7ff,0x198,0x366,0x603],
                [0x0f0,0x3fc,0x7fe,0x657,0x7ff,0x198,0x264,0x18c]]
    let squid = [[0x018,0x03c,0x07e,0x0db,0x0ff,0x024,0x05a,0x0a5],
                 [0x018,0x03c,0x07e,0x0db,0x0ff,0x05a,0x081,0x042]]
    override init(_ level: Int) { super.init(level); deploy() }
    var cols: Int { 7+sector }
    func deploy() {
        armada = []; drops = []; cannon = nil
        ox = 148; oy = Double(92+(wave-1)*13); heading = 1; stepTick = 0
        for row in 0..<(3+(wave == 3 ? 1 : 0)) {
            for col in 0..<cols { armada.append(Invader(col:col,row:row)) }
        }
        brick = []
        for n in 0..<4 {
            for y in 0..<8 {
                for x in 0..<14 {
                    if (x < 2 || x > 11) && y < 2 { continue }
                    if sector == 2 {
                        if y < 3 && (x < 4 || x >= 10) { continue }
                        if y >= 5 && (x < 2 || x >= 12) { continue }
                    } else if x >= 5 && x <= 8 && y >= 5 { continue }
                    if sector == 3 && (x+2*y+n)%13 == 0 { continue }
                    brick.insert(n*112+y*14+x)
                }
            }
        }
    }
    func cell(_ id: Int) -> MFPoint {
        MFPoint(117 + Double(id/112)*211 + Double(id%14)*6,416+Double((id%112)/14)*6)
    }
    func chew(_ p: MFPoint, upwards: Bool) -> Bool {
        let shelter = Int(floor((p.x-117)/211))
        if shelter < 0 || shelter >= 4 { return false }
        let col = Int(floor((p.x-117-Double(shelter)*211)/6)), row = Int(floor((p.y-416)/6))
        if !(0..<14).contains(col) || !(0..<8).contains(row) { return false }
        let id = shelter*112+row*14+col
        guard brick.remove(id) != nil else { return false }
        let next = row + (upwards ? -1 : 1)
        if (0..<8).contains(next) {
            for x in max(0,col-1)...min(13,col+1) { brick.remove(shelter*112+next*14+x) }
        }
        return true
    }
    func spot(_ a: Invader) -> MFPoint { MFPoint(ox+Double(a.col)*55,oy+Double(a.row)*39) }
    override var stateKey: String {
        "\(super.stateKey)/\(Int(player))/\(wave)/\(armada.count)/\(brick.count)/\(cannon.map { Int($0.p.y) } ?? -1)/\(bonusCount)"
    }
    override func step(_ i: InputFrame) {
        advance(); player = mfBound(player+mfAxis(i,.right,.left)*3.2,35,925)
        if cannon == nil && (i.held.contains(.action) || i.pressed.contains(.action)) {
            cannon = MFRound(MFPoint(player,490),0,-5); cue(719,0.055,0.12,0)
        }
        stepTick += 1
        if stepTick >= max(3,5+armada.count*2/3-sector) {
            stepTick = 0; march += 1; cue([102.0,89,79,72][march%4],0.05,0.08,0)
            if armada.contains(where: { let x = spot($0).x+heading*10; return x < 32 || x > 928 }) {
                heading *= -1; oy += Double(13+sector)
            } else { ox += heading*10 }
            for a in armada {
                let p = spot(a)
                if p.y > 405 {
                    brick = brick.filter { !cell($0).near(p,21) }
                    if p.y >= 478 { outcome = .lost }
                }
            }
        }
        if tick % (112-13*sector-6*wave) == 0 && !armada.isEmpty {
            let active = Set(armada.map(\.col)).sorted()
            if !active.isEmpty {
                let col = active[(serial*7+wave)%active.count]; serial += 1
                if let a = armada.filter({ $0.col == col }).max(by: { $0.row < $1.row }) {
                    drops.append(MFRound(spot(a),0,2.25+Double(sector)*0.22,serial%2))
                }
            }
        }
        if tick % 1050 == 420 { ufo = -25 }
        if let x = ufo { ufo = x >= 996 ? nil : x+1.35 }
        if var shot = cannon {
            shot.move(); cannon = shot
            if !shot.onScreen || chew(shot.p,upwards:true) { cannon = nil }
            else if let x = ufo, abs(shot.p.x-x)<25 && abs(shot.p.y-66)<10 {
                bonusCount += 1; score += 100*(1+bonusCount%3); spark(shot.p,0xfc6867); cannon = nil; ufo = nil
            } else if let k = armada.firstIndex(where: { let p = spot($0); return abs(shot.p.x-p.x)<17 && abs(shot.p.y-p.y)<12 }) {
                score += (4-armada[k].row)*15; spark(spot(armada[k]),0xb4ffbc)
                armada.remove(at:k); cannon = nil; cue(149,0.10,0.13,3)
            }
        }
        var kept: [MFRound] = []
        for var d in drops {
            d.move()
            if chew(d.p,upwards:false) { continue }
            if abs(d.p.x-player)<15 && abs(d.p.y-497)<9 { hit(MFPoint(player,497)) }
            else if d.onScreen { kept.append(d) }
        }
        drops = kept
        if armada.isEmpty && outcome == .playing {
            if wave >= 3 { outcome = .won; score += 1000 } else { wave += 1; deploy() }
        }
    }
    override func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x040c0e)
        for y in stride(from:50,to:530,by:4) { c.rect(0,Double(y),960,1,0x0d1d1c,0.5) }
        for a in armada {
            let mask = a.row == 0 ? squid : (a.row == 1 ? crab : octo)
            mfStamp(c,spot(a),2.8,mask[march%2],a.row == 0 ? 8 : a.row == 1 ? 10 : 11,a.row == 0 ? 0xf6b3c3 : a.row == 1 ? 0xd5ebcb : 0x88dbb1)
        }
        if let x = ufo { mfStamp(c,MFPoint(x,66),3,[0x078,0x1fe,0x3ff,0x6db,0x7ff,0x186],11,0xf57173) }
        for id in brick {
            let p = cell(id); c.rect(p.x,p.y,6,6,0x6bd083)
        }
        if let b = cannon { c.rect(b.p.x-1,b.p.y-7,3,12,0xf2f3df) }
        for d in drops {
            let p = d.p, n = d.kind == 0 ? 2.0 : -2.0
            c.line(p.x-n,p.y-5,p.x+n,p.y-1,2,0xffd18b); c.line(p.x+n,p.y-1,p.x-n,p.y+5,2,0xffd18b)
        }
        if invulnerable%14 < 9 { mfStamp(c,MFPoint(player,498),3,[0x010,0x010,0x038,0x1ff,0x3ff,0x3ff],10,0x8ff39b) }
        c.rect(14,520,932,2,0x68cd7f)
        panel(c,"SPACE INVADERS", "阵列 \(wave)/3    残机 \(armada.count)    飞碟 \(bonusCount)",0x91e6ad)
    }
}

private final class MFGalaxian: MFGame {
    struct Bug {
        let id: Int, row: Int, col: Int
        var p: MFPoint
        var flight = 0, age = 0
        var start = MFPoint(0,0), aim = 0.0, wing = 0.0
        var squad = 0
    }
    var bugs: [Bug] = [], eggs: [MFRound] = []
    var laser: MFRound?, player = 480.0, wave = 1, launches = 0
    var escortKills: [Int:Int] = [:]
    var pointsFlag = "", flagLife = 0
    override init(_ level: Int) { super.init(level); flock() }
    func nest(_ row: Int,_ col: Int) -> MFPoint {
        let n = row == 0 ? 2 : 4+row
        let dx = sin(Double(tick)/108)*Double(42+8*sector)
        return MFPoint(480+(Double(col)-Double(n-1)/2)*52+dx,87+Double(row)*37)
    }
    func flock() {
        bugs = []; eggs = []; laser = nil; escortKills = [:]
        for row in 0..<(wave == 3 ? 5 : 4) {
            for col in 0..<(row == 0 ? 2 : 4+row) {
                bugs.append(Bug(id:row*20+col,row:row,col:col,p:nest(row,col)))
            }
        }
    }
    func dispatch(_ k: Int,_ squad: Int,_ offset: Double) {
        bugs[k].flight = 1; bugs[k].age = 0
        bugs[k].start = bugs[k].p
        bugs[k].wing = offset
        bugs[k].aim = mfBound(player+offset,38,922)
        bugs[k].squad = squad
    }
    func raid() {
        let waiting = bugs.indices.filter { bugs[$0].flight == 0 }
        guard !waiting.isEmpty else { return }
        launches += 1
        if launches % 3 == 1, let k = waiting.first(where: { bugs[$0].row == 0 }) {
            let x = bugs[k].p.x
            let guards = waiting.filter { bugs[$0].row == 1 }.sorted { abs(bugs[$0].p.x-x)<abs(bugs[$1].p.x-x) }
            dispatch(k,launches,0); cue(197,0.15,0.12,1)
            for (n,index) in guards.prefix(2).enumerated() { dispatch(index,launches,n == 0 ? -32 : 32) }
        } else {
            let k = waiting[(launches*7+wave)%waiting.count]; dispatch(k,launches,0)
        }
    }
    override var stateKey: String {
        "\(super.stateKey)/\(Int(player))/\(wave)/\(bugs.map(\.id))/\(laser.map { Int($0.p.y) } ?? -1)/\(escortKills.values.reduce(0,+))"
    }
    override func step(_ i: InputFrame) {
        advance(); flagLife = max(0,flagLife-1)
        player = mfBound(player+mfAxis(i,.right,.left)*3.35,24,936)
        if laser == nil && (i.held.contains(.action) || i.pressed.contains(.action)) { laser = MFRound(MFPoint(player,476),0,-6.0); cue(880,0.045,0.11,0) }
        if tick % (181-19*sector-7*wave) == 40 { raid() }
        for k in bugs.indices {
            var g = bugs[k]
            if g.flight == 0 { g.p = nest(g.row,g.col) }
            else if g.flight == 1 {
                g.age += 1
                if sector == 3 && g.age == 83 {
                    g.aim = mfBound(g.aim * 0.35 + (player + g.wing) * 0.65,38,922)
                }
                let t = Double(g.age) / Double(210-16*sector)
                if t < 0.26 {
                    let a = t / 0.26 * .pi
                    g.p = MFPoint(g.start.x + sin(a)*38*(g.start.x<480 ? -1 : 1),g.start.y - sin(a)*44 + t*49)
                } else {
                    let u = min(1,(t-0.26)/0.74), v = u*u*(3-2*u)
                    let curve = sin(u * Double.pi * (sector == 2 ? 2 : 1))*Double(45+22*sector) * (g.squad%2 == 0 ? -1 : 1)
                    g.p = MFPoint(g.start.x+(g.aim-g.start.x)*v+curve,g.start.y+13+(560-g.start.y-13)*u)
                }
                if g.age == 75 || (sector >= 2 && g.age == 117) {
                    let dx = player-g.p.x, dy = 493-g.p.y, d = max(1,hypot(dx,dy))
                    eggs.append(MFRound(g.p,dx/d*2.6,dy/d*2.6))
                }
                if t >= 1 { g.flight = 2; g.p = MFPoint(nest(g.row,g.col).x,46) }
            } else {
                let goal = nest(g.row,g.col)
                g.p.x += (goal.x-g.p.x)*0.1; g.p.y += 2.4
                if g.p.y >= goal.y { g.flight = 0 }
            }
            if g.p.near(MFPoint(player,492),18) { hit(MFPoint(player,492)) }
            bugs[k] = g
        }
        if var b = laser {
            b.move(); laser = b.onScreen ? b : nil
            if let k = bugs.firstIndex(where: { $0.p.near(b.p,16) }) {
                let target = bugs[k], dive = target.flight == 1
                var award = (5-min(4,target.row))*20
                if dive {
                    award *= 2
                    if target.row == 1 && target.wing != 0 { escortKills[target.squad,default:0] += 1 }
                    if target.row == 0 {
                        let n = escortKills[target.squad] ?? 0
                        award = n == 2 ? 800 : n == 1 ? 300 : 150
                        cue(n == 2 ? 1047 : 659,0.16,0.16,2); pointsFlag = "FLAGSHIP   +\(award)"; flagLife = 150
                    }
                }
                score += award; spark(target.p,dive ? 0xffdf68 : 0xfc8957)
                bugs.remove(at:k); laser = nil
            }
        }
        var kept: [MFRound] = []
        for var b in eggs { b.move(); if b.p.near(MFPoint(player,492),12) { hit(b.p) } else if b.onScreen { kept.append(b) } }
        eggs = kept
        if bugs.isEmpty && outcome == .playing {
            if wave == 3 { outcome = .won; score += 1200 } else { wave += 1; flock() }
        }
    }
    override func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x050a1b); mfStars(c,tick*2,0xadc5e0)
        for g in bugs {
            let p = g.p, flip = (tick/17+g.id)%2 == 0, down = g.flight == 1
            let body: UInt32 = g.row == 0 ? 0xffeb6b : g.row == 1 ? 0xf26569 : 0x6ab7f4
            let wing: UInt32 = g.row == 0 ? 0xeb565c : g.row == 1 ? 0x9f8be9 : 0x9792e6
            let s = down ? -1.0 : 1.0, span = flip ? 15.0 : 11.0
            mfPoly(c,p,s,wing,[(-3,-4),(-span,-11),(-span+1,3),(-6,8),(0,3),(6,8),(span-1,3),(span,-11),(3,-4)])
            mfPoly(c,p,s,body,[(0,-12),(5,-4),(4,6),(0,11),(-4,6),(-5,-4)])
            c.rect(p.x-2,p.y-2,4,4,0xffffff)
            if g.row == 0 { c.rect(p.x-11,p.y-5,3,10,0xfce253); c.rect(p.x+8,p.y-5,3,10,0xfce253) }
        }
        for b in eggs { c.line(b.p.x,b.p.y,b.p.x-b.dx*3,b.p.y-b.dy*3,2.5,0xfaa44b) }
        if let b = laser { c.rect(b.p.x-1.5,b.p.y-7,3,10,0xffdf66) }
        if invulnerable%16 < 9 {
            let p = MFPoint(player,492)
            mfPoly(c,p,1,0xdfebf5,[(0,-21),(4,-9),(4,-3),(18,7),(18,13),(4,8),(0,15),(-4,8),(-18,13),(-18,7),(-4,-3),(-4,-9)])
            c.rect(player-2,480,4,20,0xf45b60); c.rect(player-10,499,4,7,0x6eafe2); c.rect(player+6,499,4,7,0x6eafe2)
        }
        panel(c,"GALAXIAN  /  小蜜蜂",flagLife > 0 ? pointsFlag : "出击 \(wave)/3    敌机 \(bugs.count)    突击队 \(launches)",0xffdc62)
    }
}

let middleFlight: [Cartridge] = [
    Cartridge("pack05-05","异形战机","R-Type","飞行射击","方向键穿越生体洞窟，主键点射或长按蓄力后松开发射波动炮。副键弹出或召回 Force，挡弹并瞄准张开的核心。",make:{ MFRType($0) },demo:{ t in
        var held: Set<Button> = []
        if t < 35 { held.insert(.right) }; if (40..<66).contains(t) { held.insert(.up) }
        if t < 83 { held.insert(.action) }
        return InputFrame(held:held,pressed:t == 12 ? [.alt] : [])
    }),
    Cartridge("pack05-06","斑鸠","Ikaruga","飞行射击","方向键飞行，主键连射，副键切换黑白极性。同色吸弹、异色倍伤，连续击落三架同色机得连锁。蓄满后切换极性释放追踪束。",make:{ MFIkaruga($0) },demo:{ t in
        var held: Set<Button> = [.action]
        if t < 20 { held.insert(.left) }; if (28..<43).contains(t) { held.insert(.up) }
        return InputFrame(held:held,pressed:t == 55 ? [.alt] : [])
    }),
    Cartridge("pack05-07","太空侵略者","Space Invaders","飞行射击","左右移动，主键射击。每次仅能发射一枚炮弹，借掩体迂回，击破编队和奖励飞碟。勿让敌阵着陆。",make:{ MFInvaders($0) },demo:{ t in
        var held: Set<Button> = [.action]
        if t < 29 { held.insert(.right) }
        return InputFrame(held:held)
    }),
    Cartridge("pack05-08","小蜜蜂","Galaxian","飞行射击","左右移动，主键发射单束激光。母舰率近卫俯冲时，先消灭两只护卫，再击落母舰拿最高奖分。清空三批入侵者。",make:{ MFGalaxian($0) },demo:{ t in
        var held: Set<Button> = [.action]
        if t < 18 || (73..<91).contains(t) { held.insert(.left) }
        return InputFrame(held:held)
    })
]
