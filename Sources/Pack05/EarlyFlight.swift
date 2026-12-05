import Foundation
import CoreGraphics
import OldGamesArcadeCore

// All encounters use forward distance and cross-track distance. The projector
// also turns the Salamander playfield when the living corridor changes axis.
private struct FlightPoint {
    var s: Double
    var t: Double
    init(_ s: Double, _ t: Double) { self.s = s; self.t = t }
}
private struct FlightTarget {
    var p: FlightPoint
    var rail: Double
    var phase: Int
    var hp: Int
    var model: Int
    var age = 0
}
private struct FlightBolt {
    var p: FlightPoint
    var ds: Double
    var dt: Double
    var power: Int
    var hue: UInt32
}
private struct FlightCargo {
    var p: FlightPoint
    var kind: Int
    var age = 0
}
private struct FlightFlash {
    let p: FlightPoint
    var age = 0
    let hue: UInt32
}
private class FlightMission: ArcadeGame, ArcadeAudioSource {
    private var tones: [ArcadeTone] = []
    func cue(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        // Headless scenes never drain events. Always retain a small, recent queue.
        if tones.count >= 12 { tones.removeFirst() }
        tones.append(ArcadeTone(frequency,duration,volume,voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let ready = tones
        tones.removeAll(keepingCapacity: true)
        return ready
    }
    let level: Int
    var hero = FlightPoint(88, 215)
    var foes: [FlightTarget] = []
    var rounds: [FlightBolt] = [], enemyRounds: [FlightBolt] = []
    var cargo: [FlightCargo] = [], flashes: [FlightFlash] = []
    var frame = 0, kills = 0, armor = 3, safe = 0, cooldown = 0
    var launchedBoss = false
    var score = 0
    var outcome = Outcome.playing
    init(_ level: Int) { self.level = min(3, max(1, level)) }
    var vertical: Bool { false }
    var accent: UInt32 { 0x83f2eb }
    var craftColor: UInt32 { 0xd7e6f2 }
    var hullColor: UInt32 { 0x4d5975 }
    var encounter: String { "" }
    var equipment: String { "" }
    var extraState: String { "" }
    var bossHP: Int { 18 + level * 7 }
    var speed: Double { 2.65 }
    var stateKey: String {
        let targets = foes.map { "\(Int($0.p.s)),\(Int($0.p.t)),\($0.hp)" }.joined(separator: "/")
        return "\(Int(hero.s)):\(Int(hero.t)):\(armor):\(score):\(kills):\(rounds.count):\(cargo.count):\(outcome.rawValue):\(extraState):\(targets)"
    }
    func start() -> Self {
        hero = FlightPoint(90,215); armor = 3; score = 0; kills = 0
        frame = 0; safe = 100; cooldown = 0; launchedBoss = false
        foes = []; rounds = []; enemyRounds = []; cargo = []; flashes = []
        outcome = .playing
        tones.removeAll(keepingCapacity: true)
        prepare()
        return self
    }
    func prepare() {}
    func director() {}
    func handle(_ input: InputFrame) {}
    func pickup(_ kind: Int) {}
    func defeated(_ target: FlightTarget) {}
    func stageArt(_ c: Canvas) {}
    func foreArt(_ c: Canvas) {}
    func enemyArt(_ c: Canvas, _ target: FlightTarget) { jet(c,target.p,-1,0xe29a56,0x532e3b) }
    func heroArt(_ c: Canvas) { jet(c,hero,1,craftColor,hullColor) }
    func moveFoe(_ foe: inout FlightTarget) {
        foe.p.s -= 1.0
        foe.p.t = min(420,max(10,foe.rail + sin(Double(foe.age+foe.phase) * 0.028) * 27))
    }
    func directed(_ from: FlightPoint, spread: Double = 0, speed: Double = 1.75) {
        let angle = atan2(hero.t-from.t, hero.s-from.s) + spread
        enemyRounds.append(FlightBolt(p: from, ds: cos(angle)*speed, dt: sin(angle)*speed, power: 1, hue: 0xff8e59))
    }
    func add(_ s: Double, _ t: Double, _ model: Int, _ hp: Int = 1, phase: Int = 0) {
        foes.append(FlightTarget(p: FlightPoint(s,t), rail: t, phase: phase, hp: hp, model: model))
    }
    func shoot(_ p: FlightPoint, _ ds: Double, _ dt: Double, _ power: Int, _ hue: UInt32) {
        rounds.append(FlightBolt(p:p,ds:ds,dt:dt,power:power,hue:hue))
    }
    func grant(_ p: FlightPoint, _ kind: Int) { cargo.append(FlightCargo(p:p,kind:kind)) }
    func canHit(_ foe: FlightTarget) -> Bool { true }
    func fireBoss(_ foe: FlightTarget) {
        if foe.age % max(48,100-level*11) == 0 {
            for k in -level...level { directed(foe.p,spread:Double(k)*0.20) }
        }
    }
    func hurt() {
        guard safe == 0, outcome == .playing else { return }
        flashes.append(FlightFlash(p: hero,hue: 0xffdf99)); armor -= 1
        cue(armor == 0 ? 64 : 102,0.22,0.21,3)
        safe = 165
        if armor <= 0 { outcome = .lost }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        frame += 1; safe = max(0,safe-1); cooldown = max(0,cooldown-1)
        let buttons = input.held.union(input.pressed)
        let dx = (buttons.contains(.right) ? 1.0 : 0.0) - (buttons.contains(.left) ? 1.0 : 0.0)
        let dy = (buttons.contains(.down) ? 1.0 : 0.0) - (buttons.contains(.up) ? 1.0 : 0.0)
        let stride = speed / (dx != 0 && dy != 0 ? 1.4142 : 1)
        hero.s = min(655,max(12,hero.s+(vertical ? -dy : dx)*stride))
        hero.t = min(419,max(11,hero.t+(vertical ? dx : dy)*stride))
        director(); handle(input)
        if !launchedBoss && frame >= 1460 {
            launchedBoss = true
            add(675,215,9,bossHP)
        }
        for i in foes.indices {
            var e = foes[i]
            guard e.hp > 0 else { continue }
            e.age += 1
            if e.model == 9 {
                e.p.s = max(555,e.p.s-0.65)
                e.p.t = 215+sin(Double(e.age)*0.011) * (105+Double(level)*12)
                fireBoss(e)
            } else {
                moveFoe(&e)
                if (e.age+e.phase) % (250-level*29) == 115 && e.p.s > 80 { directed(e.p) }
            }
            foes[i] = e
            if abs(e.p.s-hero.s) < (e.model == 9 ? 39 : 13) && abs(e.p.t-hero.t) < (e.model == 9 ? 35 : 12) { hurt() }
        }
        for i in rounds.indices {
            rounds[i].p.s += rounds[i].ds; rounds[i].p.t += rounds[i].dt
            let r = rounds[i]
            if let j = foes.firstIndex(where: { foe in
                foe.hp > 0 && canHit(foe) && abs(foe.p.s-r.p.s) < (foe.model == 9 ? 41 : 14) && abs(foe.p.t-r.p.t) < (foe.model == 9 ? 34 : 14)
            }) {
                foes[j].hp -= r.power
                rounds[i].p.s = 999
                flashes.append(FlightFlash(p:r.p,hue:r.hue))
            }
        }
        for e in foes where e.hp <= 0 {
            kills += 1; score += e.model == 9 ? 3000 : 100*(1+max(0,e.model))
            flashes.append(FlightFlash(p:e.p,hue:accent))
            if e.model == 9 { if armor > 0 { outcome = .won } } else { defeated(e) }
        }
        foes.removeAll { $0.hp <= 0 || $0.p.s < -55 || $0.p.t < -80 || $0.p.t > 510 }
        rounds.removeAll { $0.p.s > 720 || $0.p.s < -20 || $0.p.t < -10 || $0.p.t > 440 }
        for i in enemyRounds.indices {
            enemyRounds[i].p.s += enemyRounds[i].ds; enemyRounds[i].p.t += enemyRounds[i].dt
            if hypot(hero.s-enemyRounds[i].p.s,hero.t-enemyRounds[i].p.t) < 9 {
                enemyRounds[i].p.s = -100; hurt()
            }
        }
        enemyRounds.removeAll { $0.p.s < -15 || $0.p.s > 710 || $0.p.t < -12 || $0.p.t > 442 }
        for i in cargo.indices {
            cargo[i].age += 1; cargo[i].p.s -= 1.05
            if hypot(hero.s-cargo[i].p.s,hero.t-cargo[i].p.t) < 25 {
                pickup(cargo[i].kind); score += 45; cargo[i].p.s = -100
            }
        }
        cargo.removeAll { $0.p.s < -22 }
        for i in flashes.indices { flashes[i].age += 1 }
        flashes.removeAll { $0.age >= 23 }
    }
    func screen(_ p: FlightPoint) -> (Double, Double) {
        vertical ? (118+p.t*1.68,505-p.s*0.67) : (25+p.s*1.33,60+p.t*1.01)
    }
    func mark(_ c: Canvas,_ p: FlightPoint,_ r: Double,_ hue: UInt32,_ alpha: Double = 1) {
        let (x,y) = screen(p); c.circle(x,y,r,hue,alpha)
    }
    func stroke(_ c: Canvas,_ a: FlightPoint,_ b: FlightPoint,_ w: Double,_ hue: UInt32,_ alpha: Double = 1) {
        let (x,y) = screen(a); let (u,v) = screen(b); c.line(x,y,u,v,w,hue,alpha)
    }
    func polygon(_ c: Canvas, _ origin: FlightPoint, _ coords: [(Double,Double)], _ hue: UInt32) {
        guard let first = coords.first else { return }
        let (x,y) = screen(FlightPoint(origin.s+first.0,origin.t+first.1))
        c.context.beginPath(); c.context.move(to: CGPoint(x:x,y:y))
        for (ds,dt) in coords.dropFirst() {
            let (u,v) = screen(FlightPoint(origin.s+ds,origin.t+dt))
            c.context.addLine(to: CGPoint(x:u,y:v))
        }
        c.context.closePath(); c.context.setFillColor(c.color(hue)); c.context.fillPath()
    }
    func jet(_ c: Canvas,_ p: FlightPoint,_ sign: Double,_ light: UInt32,_ dark: UInt32) {
        polygon(c,p,[(-13*sign,-4),(-19*sign,-16),(2*sign,-10),(19*sign,0),(2*sign,10),(-19*sign,16),(-13*sign,4)],dark)
        polygon(c,p,[(-14*sign,-4),(-6*sign,-5),(1*sign,-13),(-2*sign,-4),(17*sign,0),(-2*sign,4),(1*sign,13),(-6*sign,5),(-14*sign,4)],light)
        mark(c,FlightPoint(p.s+4*sign,p.t),3,0x76dce9)
    }
    func cargoArt(_ c: Canvas,_ item: FlightCargo) {
        let p = item.p
        mark(c,p,11,0x112633); mark(c,p,8,item.kind % 2 == 0 ? 0xff725c : 0x65ccff)
        mark(c,p,3,0xfff2c9)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x0b1720); stageArt(c)
        for e in foes { enemyArt(c,e) }
        for item in cargo { cargoArt(c,item) }
        for bolt in rounds {
            stroke(c,FlightPoint(bolt.p.s-bolt.ds*1.8,bolt.p.t-bolt.dt*1.8),bolt.p,bolt.power > 1 ? 4.8 : 3,bolt.hue)
        }
        for bolt in enemyRounds { mark(c,bolt.p,5,bolt.hue); mark(c,bolt.p,2.8,0xffedb5) }
        if safe == 0 || frame % 14 < 9 || frame < 2 { heroArt(c) }
        for spark in flashes {
            for j in 0..<7 {
                let angle = Double(j)*0.8976
                let r = Double(spark.age)*1.25
                mark(c,FlightPoint(spark.p.s+cos(angle)*r,spark.p.t+sin(angle)*r),max(1,4-Double(spark.age)*0.14),spark.hue)
            }
        }
        foreArt(c)
        c.rect(0,0,960,40,0x09131e); c.rect(0,38,960,2,accent)
        c.text(encounter,20,7,18,0xf6f5e9)
        c.text("STAGE 0\(level)",435,10,13,accent)
        c.text("SCORE  \(score)",570,10,13,0xf6f5e9)
        c.text("HULL",795,10,13,0xe1eaf1)
        for n in 0..<max(0,armor) { c.rect(845+Double(n)*22,13,16,10,accent) }
        c.rect(0,505,960,35,0x101b26)
        if outcome == .playing { c.text(equipment,20,512,14,0xe9ecdf) }
        if let b = foes.first(where: { $0.model == 9 }) {
            c.rect(718,517,215,7,0x37424f); c.rect(718,517,215*Double(max(0,b.hp))/Double(bossHP),7,accent)
        }
        if outcome != .playing {
            let result = outcome == .won ? "任务完成" : "机体损毁"
            c.text("\(result)    击破 \(kills)    R 重飞本关",20,512,14,accent)
        }
    }
}

private final class ThunderField: FlightMission {
    var blue = false, rank = 1, bombs = 3, flare = 0
    override var vertical: Bool { true }
    override var accent: UInt32 { 0xffc26d }
    override var craftColor: UInt32 { 0xfe6152 }
    override var hullColor: UInt32 { 0x732d40 }
    override var encounter: String { ["雷电  /  稻田防线","雷电  /  港湾要塞","雷电  /  黄昏矿区"][level-1] }
    override var extraState: String { "\(blue):\(rank):\(bombs)" }
    override var equipment: String { "\(blue ? "蓝色激光" : "红色散射")  Lv.\(rank)     炸弹 ×\(bombs)     同色补给升阶，异色补给换装" }
    override func prepare() {
        blue = false; rank = 1; bombs = 3; flare = 0
        add(540,180,2,3); add(480,250,1,1); add(590,300,1,1)
        grant(FlightPoint(204,215),0)
    }
    override func director() {
        if flare > 0 { flare -= 1 }
        if !launchedBoss && frame % (105-level*9) == 0 {
            let n = frame / (105-level*9)
            let t = Double(55+(n*83+level*29)%320)
            add(680,t,n%4 == 0 ? 2 : n%2,n%4 == 0 ? 3 : 1,phase:n*9)
            if level >= 2 { add(710,430-t,1,phase:n*11) }
        }
        for i in cargo.indices where cargo[i].age > 0 && cargo[i].age % 120 == 0 {
            cargo[i].kind = 1 - cargo[i].kind
        }
    }
    override func fireBoss(_ e: FlightTarget) {
        let sweep = e.age % 180
        if sweep < 80 && sweep % (17-level) == 0 {
            let arc = (Double(sweep)-40)*0.016
            for side in [-1.0,1.0] {
                let barrel = FlightPoint(e.p.s-28,e.p.t+25*side)
                enemyRounds.append(FlightBolt(p:barrel,ds:-2.3,dt:sin(arc)*side*1.7,power:1,hue:0xffaa72))
            }
        }
        if sweep == 122 { directed(e.p,speed:2.8+Double(level)*0.2) }
    }
    override func moveFoe(_ e: inout FlightTarget) {
        if e.model == 2 { e.p.s -= 0.64 }
        else { e.p.s -= 1.45; e.p.t = e.rail + sin(Double(e.age+e.phase)*0.018)*(e.model == 1 ? 52 : 15) }
    }
    override func handle(_ i: InputFrame) {
        if i.pressed.contains(.alt) && bombs > 0 {
            cue(65.4,0.36,0.28,3); bombs -= 1; flare = 55; safe = max(safe,100); enemyRounds.removeAll()
            for n in foes.indices { foes[n].hp -= foes[n].model == 9 ? 7 : 6 }
        }
        if i.held.union(i.pressed).contains(.action) && cooldown == 0 {
            cue(blue ? 660 : 187,blue ? 0.067 : 0.043,0.11,blue ? 3 : 2)
            cooldown = blue ? 11 : 14
            if blue {
                shoot(hero,10.5,0,rank+1,0x67dfff)
                if rank >= 3 { shoot(FlightPoint(hero.s,hero.t+8),10.5,0,2,0x75a6ff) }
            } else {
                for k in -rank...rank { shoot(hero,7.8-0.14*Double(abs(k)),Double(k)*0.52,1,0xff9470) }
            }
        }
    }
    override func defeated(_ e: FlightTarget) { if e.model == 2 || kills % 6 == 0 { grant(e.p,kills%2) } }
    override func pickup(_ kind: Int) {
        cue(kind == 1 ? 784 : 523,0.13,0.17,1)
        if (kind == 1) == blue { rank = min(4,rank+1) } else { blue = kind == 1 }
        if rank == 4 { bombs = min(5,bombs+1) }
    }
    override func stageArt(_ c: Canvas) {
        let ground: [UInt32] = [0x426147,0x375766,0x694f48]
        let field: [UInt32] = [0x597645,0x527570,0x856855]
        c.rect(0,38,960,467,ground[level-1])
        let scroll = Double(frame % 220)*0.49
        for row in -2..<5 {
            for col in 0..<8 {
                let y = Double(row)*107.8+scroll
                c.rect(Double(col)*124+4,y+3,116,98,(row+col)%2 == 0 ? ground[level-1] : field[level-1])
                for line in 0..<5 { c.rect(Double(col)*124+7,y+Double(line)*18,111,2,0xcccd9a,0.18) }
            }
        }
        for j in -1..<7 {
            let y = Double(j)*85+Double(frame%170)*0.5
            let x = 130+sin(Double(j-frame/170)*0.95)*56
            c.line(x,y,x-18,y+85,28,0x233f51); c.line(x,y,x-18,y+85,3,0x7ba4a5)
        }
        for i in 0..<5 {
            let y = Double((i*139 + frame/2)%590)-60
            let x = Double(605+(i*39)%210)
            c.rect(x+4,y+5,42,23,0x273e38); c.rect(x,y,42,23,0x949b88); c.rect(x,y,42,5,0xd0c8a0)
        }
    }
    override func enemyArt(_ c: Canvas,_ e: FlightTarget) {
        if e.model == 9 || e.model == 2 {
            let m = e.model == 9 ? 2.6 : 1.0, p = e.p
            polygon(c,p,[(-15*m,-9*m),(-12*m,-13*m),(16*m,-12*m),(18*m,10*m),(-12*m,13*m)],0x293c3e)
            for k in [-1.0,1.0] {
                stroke(c,FlightPoint(p.s-12*m,p.t+k*10*m),FlightPoint(p.s+14*m,p.t+k*10*m),4*m,0x9d9c79)
            }
            mark(c,p,8*m,0x787d60)
            stroke(c,p,FlightPoint(p.s-20*m,p.t),3*m,0xdfd7ac)
        } else { jet(c,e.p,-1,0xe7ca86,0x5a4654) }
    }
    override func foreArt(_ c: Canvas) {
        if flare > 0 {
            let r = Double(55-flare)*11
            let (x,y) = screen(hero)
            c.circle(x,y,r,0xffe093,Double(flare)/160)
            c.circle(x,y,r*0.56,0xf68d64,Double(flare)/140)
        }
    }
}
private final class PacificLoop: FlightMission {
    var reserve = 3, loop = 0, wings = 0
    var squadrons: [Int:Int] = [:]
    override var vertical: Bool { true }
    override var accent: UInt32 { 0xffdd90 }
    override var encounter: String { ["1942  /  珊瑚海","1942  /  群岛空域","1942  /  海峡拦截"][level-1] }
    override var extraState: String { "\(reserve):\(loop):\(wings)" }
    override var equipment: String { "筋斗 ×\(reserve)      僚机 \(wings)/2      击破同队全部红机获得增援徽章" }
    override var speed: Double { loop > 0 ? 3.6 : 2.4 }
    override func prepare() {
        reserve = 3; loop = 0; wings = 0; squadrons = [:]
        for j in 0..<4 { add(406+Double(j)*40,205,2,1,phase:0) }
    }
    override func director() {
        loop = max(0,loop-1)
        guard !launchedBoss else { return }
        if frame % 245 == 0 {
            let id = frame/245
            for j in 0..<4 { add(674+Double(j)*31,Double(76+(id*41)%245),2,phase:id*100) }
        }
        if frame % (143-level*12) == 0 {
            let n = frame/(143-level*12)
            add(685,Double(37+(n*103)%346),1,2,phase:n)
        }
    }
    override func moveFoe(_ e: inout FlightTarget) {
        if e.model == 2 {
            e.p.s -= 1.55
            e.p.t = e.rail + sin((e.p.s-400)*0.010)*48
        } else {
            let k = min(1.0,Double(e.age)/155)
            e.p.s -= 1.25+k
            e.p.t += min(1.3,max(-1.3,(hero.t-e.p.t)*0.012))*(1-k)
        }
    }
    override func handle(_ i: InputFrame) {
        if i.pressed.contains(.alt) && reserve > 0 && loop == 0 {
            cue(494,0.24,0.18,0); loop = 96; safe = max(safe,loop); reserve -= 1
        }
        if i.held.union(i.pressed).contains(.action) && cooldown == 0 && loop == 0 {
            cue(wings == 0 ? 138 : 185,0.033,0.15,2)
            cooldown = 12
            for side in [-1.0,1.0] { shoot(FlightPoint(hero.s,hero.t+side*5),7.4,0,1,0xffde8d) }
            for k in 0..<wings { shoot(FlightPoint(hero.s-10,hero.t+(k == 0 ? -29 : 29)),7.4,0,1,0xf1f4b4) }
        }
    }
    override func fireBoss(_ e: FlightTarget) {
        if e.age % (120-level*11) == 1 {
            for n in -2...2 {
                let wing = FlightPoint(e.p.s-12,e.p.t+Double(n)*15)
                enemyRounds.append(FlightBolt(p:wing,ds:-1.95,dt:Double(n)*0.18,power:1,hue:0xffba86))
            }
        }
        if e.age % 270 == 115 && foes.count < 10 {
            add(620,max(45,e.p.t-70),1,2); add(630,min(385,e.p.t+70),1,2)
        }
    }
    override func defeated(_ e: FlightTarget) {
        if e.model == 2 {
            squadrons[e.phase,default:0] += 1
            if squadrons[e.phase] == 4 { grant(e.p,0); score += 600 }
        }
    }
    override func pickup(_ kind: Int) { cue(698,0.16,0.18,1); wings = min(2,wings+1); reserve = min(4,reserve+1) }
    override func stageArt(_ c: Canvas) {
        c.rect(0,40,960,465,0x245c75)
        for n in 0..<80 {
            let x = Double((n*149)%951)
            let y = Double((n*83+frame/3)%506)
            c.line(x,y,x+Double(4+n%8),y+1,1.4,0x7bb7b9,0.48)
        }
        for n in 0..<4 {
            let p = FlightPoint(Double(744-(n*219+frame/3)%900),Double([20,390,45,355][n]))
            let rim: [(Double,Double)] = [(-65,-22),(-48,-41),(8,-36),(63,-12),(48,22),(1,47),(-38,20)]
            let bands: [(Double,UInt32)] = [(1,0x66abb0),(0.85,0xd7c38b),(0.73,0x527b52),(0.49,0x3e6650)]
            for (factor,tint) in bands {
                polygon(c,p,rim.map { ($0.0*factor,$0.1*factor) },tint)
            }
        }
        let ship = FlightPoint(670-Double((frame/2+200)%850),110)
        polygon(c,ship,[(-56,-11),(37,-11),(54,-4),(52,8),(-54,12)],0x253d4c)
        polygon(c,ship,[(-50,-8),(39,-8),(48,0),(41,8),(-50,8)],0xaa9a7a)
        stroke(c,FlightPoint(ship.s-42,ship.t),FlightPoint(ship.s+34,ship.t),2,0xe5d4ae)
    }
    func prop(_ c: Canvas,_ p: FlightPoint,_ sign: Double,_ size: Double,_ body: UInt32) {
        let a = size*sign
        polygon(c,p,[(-19*a,-2*size),(-15*a,-10*size),(-11*a,-10*size),(-12*a,-3*size),(2*a,-3*size),(-2*a,-21*size),(3*a,-21*size),(9*a,-3*size),(17*a,0),(9*a,3*size),(3*a,21*size),(-2*a,21*size),(2*a,3*size),(-12*a,3*size),(-11*a,10*size),(-15*a,10*size),(-19*a,2*size)],body)
        mark(c,FlightPoint(p.s+4*a,p.t),3.2*size,0x253c4f)
        stroke(c,FlightPoint(p.s+17*a,p.t-5*size),FlightPoint(p.s+17*a,p.t+5*size),1.4,0xf9e7ab)
    }
    override func enemyArt(_ c: Canvas,_ e: FlightTarget) {
        prop(c,e.p,-1,e.model == 9 ? 2.7 : 0.79,e.model == 2 ? 0xe87753 : 0xd1c9a1)
        if e.model == 9 {
            for k in [-1.0,1.0] { mark(c,FlightPoint(e.p.s,e.p.t+k*28),7,0x974743) }
        }
    }
    override func heroArt(_ c: Canvas) {
        if loop > 0 {
            let turn = Double(96-loop)*Double.pi/48
            mark(c,hero,13,0xb3e4eb,0.25)
            prop(c,FlightPoint(hero.s+sin(turn)*19,hero.t),cos(turn),1,0xf1d48e)
        } else { prop(c,hero,1,1,0xe7d59f) }
        for j in 0..<wings { prop(c,FlightPoint(hero.s-11,hero.t+(j == 0 ? -29 : 29)),1,0.62,0xe1c585) }
    }
}

private final class LivingTunnel: FlightMission {
    var satellites = 0, laser = false, pulse = 0
    var trail: [FlightPoint] = []
    override var vertical: Bool {
        let axis = (frame / 540 + (level == 2 ? 1 : 0)) % 2
        return launchedBoss ? level == 2 : axis == 1
    }
    override var accent: UInt32 { 0xf68daf }
    override var encounter: String {
        ["沙罗曼蛇  /  胞壁深处","沙罗曼蛇  /  火焰心室","沙罗曼蛇  /  突变神经"][level-1]
    }
    override var extraState: String { "\(satellites):\(laser):\(vertical)" }
    override var equipment: String {
        "\(vertical ? "纵向轴" : "横向轴")     子机 \(satellites)/3      \(laser ? "贯通激光" : "离子枪")       蓝晶换激光，粉晶获得子机"
    }
    override func prepare() {
        satellites = 0; laser = false; pulse = 0
        trail = Array(repeating: hero,count:53)
        grant(FlightPoint(155,215),0); grant(FlightPoint(405,215),1)
        for j in 0..<4 { add(380+Double(j)*43,220+Double(j)*5,1,phase:j*15) }
    }
    func borders(_ s: Double) -> (Double,Double) {
        let w = (s+Double(frame)*0.74) * 0.014
        let drift = sin(w*0.54)*39
        let pin = 12*Double(level)+14*(1+sin(w*0.63)) + (level == 3 ? 11*cos(w*2.4) : 0)
        return (25+pin+drift,404-pin+drift+9*sin(w))
    }
    override func director() {
        let bounds = borders(hero.s)
        if hero.t < bounds.0+3 || hero.t > bounds.1-3 {
            hurt(); hero.t = min(bounds.1-8,max(bounds.0+8,hero.t))
        }
        trail.append(hero); if trail.count > 53 { trail.removeFirst() }
        if !launchedBoss && frame % (130-level*14) == 0 {
            let n = frame / (130-level*14)
            add(678,Double(113+(n*41)%190),n%3,n%3 == 0 ? 3 : 1,phase:n*11)
        }
        if !launchedBoss && frame % 540 == 0 { cue(262,0.24,0.16,3); safe = max(44,safe) }
    }
    override func handle(_ i: InputFrame) {
        pulse = max(0,pulse-1)
        if i.held.union(i.pressed).contains(.action) && cooldown == 0 {
            cue(laser ? 880 : 330,laser ? 0.104 : 0.052,0.12,3)
            cooldown = laser ? 19 : 14; pulse = laser ? 9 : 0
            let guns = [hero]+(0..<satellites).compactMap { k -> FlightPoint? in
                let n = 36-k*15
                return trail.indices.contains(n) ? trail[n] : nil
            }
            for p in guns {
                if laser {
                    let path = foes.indices.filter { foes[$0].p.s > p.s && abs(foes[$0].p.t-p.t) < (foes[$0].model == 9 ? 30 : 12) }
                    for n in path { foes[n].hp -= 1 }
                } else { shoot(p,7.2,0,1,0xffa4bd); shoot(FlightPoint(p.s,p.t+4),7.0,0,1,0xdebce6) }
            }
        }
    }
    override func moveFoe(_ e: inout FlightTarget) {
        e.p.s -= e.model == 0 ? 1.1 : 1.8
        if e.model == 0 {
            let edge = borders(e.p.s)
            e.p.t = e.phase % 2 == 0 ? edge.0+8 : edge.1-8
        } else { e.p.t = e.rail+sin(Double(e.age+e.phase)*0.027)*47 }
    }
    override func fireBoss(_ e: FlightTarget) {
        if e.age % (45-level*4) == 0 {
            for n in 0..<7 {
                let a = Double(n)*2*Double.pi/7 + Double(e.age)*0.011
                enemyRounds.append(FlightBolt(p:e.p,ds:cos(a)*1.6,dt:sin(a)*1.6,power:1,hue:0xf598bf))
            }
        }
        if e.age % 200 == 110 {
            directed(e.p,spread:-0.11,speed:2.9); directed(e.p,spread:0.11,speed:2.9)
        }
    }
    override func pickup(_ kind: Int) {
        cue(kind == 0 ? 587 : 740,0.17,0.17,0)
        if kind == 0 { satellites = min(3,satellites+1) } else { laser = true }
    }
    override func defeated(_ e: FlightTarget) { if kills%3 == 0 || e.model == 0 { grant(e.p,kills%2) } }
    override func stageArt(_ c: Canvas) {
        c.rect(0,39,960,466,0x201729)
        for n in 0..<46 {
            let s = Double(695-(n*53+frame/4)%720)
            let p = FlightPoint(s,Double((n*151)%430))
            mark(c,p,Double(2+n%6),0x74445f,0.55)
            mark(c,p,1.5,0xad7392)
        }
        let top: UInt32 = level == 2 ? 0xa44d38 : 0x834761
        let inner: UInt32 = level == 2 ? 0xef9564 : 0xd38195
        for i in 0..<36 {
            let s = Double(i-1)*20
            let a = borders(s), b = borders(s+20)
            let z = FlightPoint(0,0)
            polygon(c,z,[(s,-16),(s,a.0),(s+20,b.0),(s+20,-16)],top)
            polygon(c,z,[(s,447),(s,a.1),(s+20,b.1),(s+20,447)],top)
            stroke(c,FlightPoint(s,a.0),FlightPoint(s+20,b.0),3.6,inner)
            stroke(c,FlightPoint(s,a.1),FlightPoint(s+20,b.1),3.6,inner)
            mark(c,FlightPoint(s+10,a.0-14),5,0x5c354e)
            mark(c,FlightPoint(s+13,a.1+10),3.8,inner)
        }
    }
    override func enemyArt(_ c: Canvas,_ e: FlightTarget) {
        let p = e.p
        if e.model == 9 {
            for j in 0..<13 {
                let a = Double(j)*0.483+sin(Double(e.age)*0.026)*0.12
                let tip = FlightPoint(p.s+cos(a)*49,p.t+sin(a)*43)
                stroke(c,p,tip,5,0xc47180); mark(c,tip,5,0xf4bd9c)
            }
            mark(c,p,37,0x88435f); mark(c,p,29,0xdc8191); mark(c,p,20,0x623654); mark(c,p,12,0xffd0ac)
        } else {
            for j in 0..<4 {
                let a = Double(j)*1.57+Double(e.age)*0.046
                stroke(c,p,FlightPoint(p.s+cos(a)*14,p.t+sin(a)*14),3,0xc76f84)
            }
            mark(c,p,9,e.model == 0 ? 0xb3416a : 0x92729d); mark(c,p,4,0xffdeb9)
        }
    }
    override func cargoArt(_ c: Canvas,_ item: FlightCargo) {
        let p = item.p
        polygon(c,p,[(13,0),(0,-8),(-12,0),(0,8)],item.kind == 0 ? 0xff87b0 : 0x81dffa)
        mark(c,p,3.5,0xfff7e1)
    }
    override func heroArt(_ c: Canvas) {
        jet(c,hero,1,0xe6dfed,0xa64c64)
    }
    override func foreArt(_ c: Canvas) {
        var guns = [hero]
        for k in 0..<satellites {
            let n = 36-k*15
            if trail.indices.contains(n) {
                let p = trail[n]
                mark(c,p,8,0xe88a9e,0.8); mark(c,p,4.5,0xffe9cf); guns.append(p)
            }
        }
        if pulse > 0 {
            for p in guns {
                stroke(c,p,FlightPoint(692,p.t),5,0x63c7ff,0.7)
                stroke(c,p,FlightPoint(692,p.t),1.8,0xe5ffff)
            }
        }
    }
}
private final class VicViper: FlightMission {
    var cursor = -1, thrusters = 0, options = 0, shield = 0
    var missile = false, doubleGun = false, beam = false
    var history: [FlightPoint] = []
    let labels = ["SPEED","MISSILE","DOUBLE","LASER","OPTION","SHIELD"]
    override var encounter: String { ["宇宙巡航机  /  火山带","宇宙巡航机  /  巨像群","宇宙巡航机  /  机械要塞"][level-1] }
    override var accent: UInt32 { 0x6ce5f6 }
    override var speed: Double { 2.05+Double(thrusters)*0.50 }
    override var equipment: String { "能量选择      \(cursor >= 0 && cursor < labels.count ? labels[cursor] : "待机")       副动作键确认      子机 ×\(options)    护盾 \(shield)" }
    override var extraState: String { "\(cursor):\(thrusters):\(options):\(shield):\(missile):\(doubleGun):\(beam)" }
    override func prepare() {
        cursor = -1; thrusters = 0; options = 0; shield = 0
        missile = false; doubleGun = false; beam = false; history = Array(repeating: hero,count:45)
        grant(FlightPoint(148,215),0)
        for j in 0..<5 { add(357+Double(j)*37,203,1,phase:0) }
    }
    override func pickup(_ kind: Int) {
        cursor = (cursor+1) % 6
        cue(392+Double(cursor)*49,0.095,0.16,1)
    }
    override func hurt() {
        if shield > 0 && safe == 0 {
            cue(247,0.14,0.18,0); shield -= 1; safe = 74
        } else { super.hurt() }
    }
    override func canHit(_ foe: FlightTarget) -> Bool { foe.model != 9 || foe.age%200 < 124 }
    override func fireBoss(_ e: FlightTarget) {
        let phase = e.age%200
        if phase >= 125 && phase < 166 && phase%6 == 0 {
            for rail in [-1.0,1.0] {
                let barrel = FlightPoint(e.p.s-36,e.p.t+24*rail)
                enemyRounds.append(FlightBolt(p:barrel,ds:-3.1,dt:0,power:1,hue:0xc6e5ff))
            }
        }
        if phase == 68 { for j in -1...1 { directed(e.p,spread:Double(j)*0.18,speed:1.85) } }
    }
    func terrain(_ s: Double) -> Double {
        let world = s+Double(frame)*0.65
        let cycle = (world+170).truncatingRemainder(dividingBy: 470)
        switch level {
        case 1: return 416-max(0,98-abs(cycle-205)*0.70)
        case 2: return cycle > 185 && cycle < 250 ? 325 : 407
        default: return cycle < 130 ? 331 : (cycle < 230 ? 371 : 408)
        }
    }
    override func director() {
        history.append(hero); if history.count > 45 { history.removeFirst() }
        let floor = terrain(hero.s)
        if hero.t > floor-4 { hurt(); hero.t = floor-9 }
        if !launchedBoss && frame % (145-level*15) == 0 {
            let id = frame/(145-level*15)
            if id % 3 == 0 {
                for j in 0..<4 { add(685+Double(j)*27,Double(63+(id*29)%181),1,phase:id) }
            } else { add(680,Double(80+(id*121)%240),id%2 == 0 ? 0 : 2,2,phase:id) }
        }
    }
    override func moveFoe(_ e: inout FlightTarget) {
        e.p.s -= e.model == 2 ? 0.75 : 1.53
        switch e.model {
        case 2: e.p.t = terrain(e.p.s)-12
        case 1: e.p.t = e.rail + sin(e.p.s*0.017+Double(e.phase))*32
        default: e.p.t += max(-0.8,min(0.8,(hero.t-e.p.t)*0.02))
        }
    }
    override func handle(_ input: InputFrame) {
        if input.pressed.contains(.alt) && cursor >= 0 {
            cue(659+Double(cursor)*55,0.19,0.18,3)
            switch cursor {
            case 0: thrusters = min(3,thrusters+1)
            case 1: missile = true
            case 2: doubleGun = true; beam = false
            case 3: beam = true; doubleGun = false
            case 4: options = min(2,options+1)
            case 5: shield = 4
            default: break
            }
            cursor = -1
        }
        if input.held.union(input.pressed).contains(.action) && cooldown == 0 {
            cue(beam ? 988 : 392,beam ? 0.064 : 0.034,0.12,beam ? 3 : 2)
            cooldown = beam ? 11 : 15
            var mounts = [hero]
            for k in 0..<options {
                let seat = 26-18*k
                if history.indices.contains(seat) { mounts.append(history[seat]) }
            }
            for p in mounts {
                shoot(p,beam ? 11 : 7.3,0,beam ? 3 : 1,beam ? 0x71ddff : 0xffc88c)
                if doubleGun { shoot(p,6.4,-3.7,1,0xffc88c) }
                if missile { shoot(p,4.0,2.3,2,0xf9a580) }
            }
        }
    }
    override func defeated(_ e: FlightTarget) {
        if e.model == 2 || kills % 3 == 0 { grant(e.p,0) }
    }
    override func stageArt(_ c: Canvas) {
        c.rect(0,39,960,466,0x101a30)
        for n in 0..<95 {
            let x = Double(959-(n*179+frame/(n%3+1))%960)
            c.rect(x,Double(40+(n*137)%462),Double(n%3+1),Double(n%2+1),n%3 == 0 ? 0xc0baba : 0x697598)
        }
        let (x,y) = screen(FlightPoint(572,89))
        c.circle(x,y,47,0x453c62); c.circle(x-11,y-9,31,0x514268)
        for j in 0..<38 {
            let s = Double(j-1)*20
            let a = terrain(s), b = terrain(s+20)
            let stone: UInt32 = level == 1 ? 0x754c45 : (level == 2 ? 0x526269 : 0x475673)
            polygon(c,FlightPoint(0,0),[(s,a),(s+20,b),(s+20,450),(s,450)],stone)
            stroke(c,FlightPoint(s,a),FlightPoint(s+20,b),3,level == 1 ? 0xe8a56d : 0x9fbbaf)
            if level == 2 && a < 350 {
                mark(c,FlightPoint(s+7,a+12),3.5,0x92dece)
            } else if level == 3 {
                stroke(c,FlightPoint(s+3,a+14),FlightPoint(s+17,b+14),1.5,0xc6a677)
            }
        }
        for j in labels.indices {
            let a = Double(j)*93+23
            c.rect(a,45,88,18,j == cursor ? 0xc8b67a : 0x293343)
            c.text(labels[j],a+7,46,11,j == cursor ? 0x172130 : 0xacbbc8)
        }
    }
    override func enemyArt(_ c: Canvas,_ e: FlightTarget) {
        if e.model == 9 {
            polygon(c,e.p,[(-47,-24),(-28,-37),(37,-34),(53,-9),(49,22),(22,34),(-33,35),(-46,25),(-20,10),(-20,-10)],0x8396ad)
            for k in [-1.0,1.0] {
                stroke(c,FlightPoint(e.p.s-27,e.p.t+k*27),FlightPoint(e.p.s+34,e.p.t+k*23),6,0x3e556d)
                mark(c,FlightPoint(e.p.s+17,e.p.t+k*20),4,0xffb379)
            }
            mark(c,e.p,15,0x233d57); mark(c,e.p,8,canHit(e) ? 0x71e9eb : 0x5c6778)
            if !canHit(e) { stroke(c,FlightPoint(e.p.s-20,e.p.t-13),FlightPoint(e.p.s-20,e.p.t+13),6,0xeaac77) }
        } else if e.model == 2 {
            polygon(c,e.p,[(-13,9),(-8,-9),(4,-14),(14,9)],0x85a5ad)
            stroke(c,e.p,FlightPoint(e.p.s-12,e.p.t-5),3.5,0xffac7c)
        } else { jet(c,e.p,-1,e.model == 1 ? 0xfb886d : 0xdcb083,0x783f55) }
    }
    override func heroArt(_ c: Canvas) {
        let p = hero
        polygon(c,p,[(-19,-13),(-11,-13),(0,-6),(17,-6),(22,-4),(5,-2),(17,0),(4,3),(20,6),(-1,7),(-13,15),(-18,14),(-13,5),(-19,3)],0xcecad1)
        stroke(c,FlightPoint(p.s-13,p.t+2),FlightPoint(p.s+5,p.t+1),3.5,0x507f9b)
        mark(c,FlightPoint(p.s+3,p.t-2),3.5,0x9de6ff)
        if shield > 0 {
            let q = FlightPoint(p.s+22,p.t)
            mark(c,q,14,0x65cff4,0.40); mark(c,q,8,0xa0e6ff,0.45)
        }
    }
    override func foreArt(_ c: Canvas) {
        for k in 0..<options {
            let seat = 26-18*k
            if history.indices.contains(seat) {
                mark(c,history[seat],8,0xfc9f62); mark(c,history[seat],4,0xffe7a1)
            }
        }
    }
}
let earlyFlight: [Cartridge] = [
    Cartridge("pack05-01","雷电","Raiden","飞行射击","方向键移动，主动作连射，副动作投弹。捡红色补给升级散射，蓝色补给切换激光。击破陆上要塞。",make:{ ThunderField($0).start() },demo:{ n in
        let keys: Set<Button> = n < 39 ? [.action,.up] : (n < 84 ? [.action,.right] : [.action])
        return InputFrame(held:keys,pressed:n == 87 ? [.alt] : [])
    }),
    Cartridge("pack05-02","1942","1942","飞行射击","方向键飞行，主动作开火，副动作有限筋斗躲弹。歼灭整队红机，回收徽章让僚机入列。",make:{ PacificLoop($0).start() },demo:{ n in
        let keys: Set<Button> = n < 29 ? [.action,.left] : (n < 72 ? [.action,.up] : [.action,.right])
        return InputFrame(held:keys,pressed:n == 77 ? [.alt] : [])
    }),
    Cartridge("pack05-03","沙罗曼蛇","Salamander","飞行射击","方向键飞行，主动作射击。回收子机与激光晶体，换轴后沿新航向躲避搏动的胞壁。",make:{ LivingTunnel($0).start() },demo:{ n in
        let keys: Set<Button> = n < 42 ? [.action,.right] : (n < 78 ? [.action,.up] : [.action])
        return InputFrame(held:keys)
    }),
    Cartridge("pack05-04","宇宙巡航机","Gradius","飞行射击","方向键移动，主动作开火。每枚胶囊点亮下一格，用副动作确认速度、导弹、双枪、激光、子机或护盾。",make:{ VicViper($0).start() },demo:{ n in
        let keys: Set<Button> = n < 55 ? [.right,.action] : [.down,.action]
        return InputFrame(held:keys,pressed:n == 27 ? [.alt] : [])
    })
]
