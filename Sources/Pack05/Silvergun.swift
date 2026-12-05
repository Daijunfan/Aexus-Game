import Foundation
import OldGamesArcadeCore

private let sgColors: [UInt32] = [0xff645f, 0x68c8ff, 0xffd15f]

private struct SGTarget {
    var p: FlightVector
    let home: Double
    let color, family, slot: Int
    var hp: Int
    var finishingGun: Int?
    var flash = 0
}

final class SilvergunMission: ArcadeGame, ArcadeAudioSource {
    private var synth = FlightSynth()
    func drainAudioEvents() -> [ArcadeTone] { synth.take() }
    private var player = FlightVector(344,444)
    private var targets: [SGTarget] = []
    private var beams: [FlightShot] = [], hostile: [FlightShot] = []
    private var fx = FlightFX()
    private let start: Int
    private var sector = 0, wave = 0, time = 0, shotDelay = 0, invincible = 0
    private var hull = 4, gun = 0, altTicks = 0, edge = 32, slash = 0
    private var chain = 0, lastColor = -1
    private var mastery = [0,0,0]
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ level: Int) { start = min(3, max(1, level)) - 1; restart() }
    private func restart() {
        synth = FlightSynth(); sector = start; wave = 0; time = 0; player = FlightVector(344,444)
        beams = []; hostile = []; fx = FlightFX(); shotDelay = 0; invincible = 90
        hull = 4; gun = 0; altTicks = 0; edge = 32; slash = 0
        chain = 0; lastColor = -1; mastery = [0,0,0]; score = 0; outcome = .playing
        formation()
    }
    private func formation() {
        targets = []
        let count = wave == 2 ? 5 : 7 + sector
        for n in 0..<count {
            let family = wave == 2 && n == 2 ? 2 : (n + wave + sector) % 4 == 0 ? 1 : 0
            let x = 95.0 + Double(n % 5) * 126
            let y = 96.0 + Double(n / 5) * 63 + (wave == 2 ? Double(abs(2-n))*16 : 0)
            targets.append(SGTarget(p: FlightVector(x,y), home:x, color:(n/2 + wave) % 3,
                                    family:family, slot:n, hp:family == 2 ? 34 + sector*6 : 3 + family*2))
        }
    }
    var stateKey: String {
        let grid = targets.map { "\($0.slot).\($0.hp)" }.joined(separator:"/")
        return "\(sector),\(wave)|\(Int(player.x)),\(Int(player.y))|\(gun),\(edge),\(hull),\(score),\(chain)|\(beams.count)|\(grid)"
    }
    private func fire() {
        synth.note([494.0,740.0,330.0][gun],0.055,0.09,gun+1)
        let rank = mastery[gun] >= 5 ? 2 : 1
        switch gun {
        case 0:
            for side in [-1.0,1.0] {
                beams.append(FlightShot(p:FlightVector(player.x+side*6,player.y-14),vx:0,vy:-6.9,kind:0,power:rank))
            }
            shotDelay = 10
        case 1:
            let aim = targets.min { $0.p.distance(player) < $1.p.distance(player) }?.p ?? FlightVector(player.x,50)
            let d = max(1, aim.distance(player))
            beams.append(FlightShot(p:player,vx:(aim.x-player.x)*5.8/d,vy:(aim.y-player.y)*5.8/d,kind:1,power:rank+1))
            shotDelay = 14
        default:
            for vx in [-2.4,0,2.4] { beams.append(FlightShot(p:player,vx:vx,vy:-4.6,kind:2,power:rank)) }
            shotDelay = 15
        }
    }
    private func retire() {
        let dead = targets.filter { $0.hp <= 0 }
        for e in dead {
            chain = lastColor == e.color ? chain + 1 : 1; lastColor = e.color
            score += 90 * (1 + min(6,chain/3)) + 120 * e.family
            if let credit = e.finishingGun { mastery[credit] += 1 }
            synth.note(chain % 3 == 0 ? 880 : 185,0.09,0.13,chain % 3 == 0 ? 1:3)
            edge = min(72,edge+4)
            fx.burst(e.p,sgColors[e.color],18)
        }
        targets.removeAll { $0.hp <= 0 }
    }
    private func missiles() {
        for n in beams.indices.reversed() {
            if beams[n].kind == 1 {
                let p = beams[n].p
                if let e = targets.filter({ $0.hp > 0 }).min(by: { $0.p.distance(p) < $1.p.distance(p) }) {
                    let current = atan2(beams[n].vy,beams[n].vx)
                    let target = atan2(e.p.y-p.y,e.p.x-p.x)
                    let error = atan2(sin(target-current),cos(target-current))
                    let next = current + min(0.105,max(-0.105,error))
                    beams[n].vx = 5.8*cos(next); beams[n].vy = 5.8*sin(next)
                }
            }
            beams[n].advance()
            let b = beams[n]
            if let j = targets.firstIndex(where: { $0.hp > 0 && $0.p.distance(b.p) < ($0.family == 2 ? 34 : 20) }) {
                targets[j].hp -= b.power; targets[j].finishingGun = b.kind; targets[j].flash = 5; fx.burst(b.p,sgColors[b.kind],3)
                beams.remove(at:n)
            } else if b.outside { beams.remove(at:n) }
        }
        for j in hostile.indices.reversed() {
            hostile[j].advance()
            let b = hostile[j], d = player.distance(b.p)
            if slash > 0 && d < 120 {
                fx.burst(b.p,0x90f9ff,5); hostile.remove(at:j); score += 5
            } else if d < 9 && invincible == 0 {
                hull -= 1; invincible = 120; chain = 0; fx.burst(player,0xff975f,20); hostile.remove(at:j)
                if hull == 0 { outcome = .lost }
            } else if b.outside { hostile.remove(at:j) }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { restart() }; return }
        time += 1; fx.tick(); invincible = max(0,invincible-1); shotDelay = max(0,shotDelay-1)
        flightMove(&player,input,speed:2.7,x:32...660,y:72...507)
        if input.held.contains(.alt) || input.pressed.contains(.alt) { altTicks = min(90,altTicks + 1) }
        else if altTicks > 0 {
            if altTicks >= 22 && edge >= 24 { slash = 35; edge -= 24; synth.note(148,0.24,0.18,3) }
            else if altTicks < 22 { gun = (gun+1)%3 }
            altTicks = 0
        }
        if input.held.contains(.action) || input.pressed.contains(.action), shotDelay == 0 { fire() }
        for n in targets.indices {
            let e = targets[n], t = Double(time) * (0.009 + Double(sector)*0.0015) + Double(e.slot) * 0.65
            targets[n].p.x = e.home + sin(t) * Double(22 + sector * 6)
            let mid = 100.0 + Double(e.slot / 5) * 62.0
            targets[n].p.y = mid + sin(t * 0.6) * 12 + (e.family == 1 ? (1 + sin(t)) * 56 : 0)
            targets[n].flash = max(0,e.flash-1)
            if slash > 0 && (slash % 8 == 0) && player.distance(targets[n].p) < 128 { targets[n].hp -= 4; targets[n].finishingGun = nil; targets[n].flash = 6 }
            let period = 192 - sector*20 - wave*10
            if (time + e.slot * 29) % period == 0 {
                let q = targets[n].p, d = max(1,q.distance(player))
                let dx = (player.x-q.x)/d, dy = (player.y-q.y)/d
                let angles: [Double] = e.family == 2 ? [-0.32,0,0.32] : [0]
                for a in angles {
                    hostile.append(FlightShot(p:q,vx:2*(dx*cos(a)-dy*sin(a)),vy:2*(dy*cos(a)+dx*sin(a)),kind:e.color))
                }
            }
        }
        missiles(); slash = max(0,slash-1); retire()
        if targets.isEmpty && outcome == .playing {
            wave += 1; hostile.removeAll()
            if wave == 3 { sector += 1; wave = 0; hull = min(4,hull+1) }
            if sector == 3 { outcome = .won } else { formation() }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101a2e)
        for i in 0..<8 {
            let y = Double((i * 80 + time / 3) % 620) - 80
            let x = Double((i*139)%520) + 52
            flightSprite(c,FlightVector(x,y),0,1,[(-110,0),(-48,-29),(74,-29),(122,-3),(64,12),(-52,12)],0x263347)
            c.line(x-45,y-25,x+74,y-25,2,0x46515d)
            for k in 0..<7 { c.rect(x-43+Double(k*15),y-10,8,3,0x97734d) }
        }
        for e in targets {
            let tint = e.flash > 0 ? UInt32(0xffffff) : sgColors[e.color]
            let s = e.family == 2 ? 1.8 : 0.85 + Double(e.family)*0.25
            flightSprite(c,e.p,0,s,[(-24,-6),(-11,-12),(0,-7),(11,-12),(24,-6),(17,10),(5,4),(0,16),(-5,4),(-17,10)],0x929daa)
            flightSprite(c,e.p,0,s,[(-15,-6),(0,-11),(15,-6),(8,2),(0,10),(-8,2)],tint)
            c.circle(e.p.x,e.p.y,4*s,0x263647)
        }
        for b in beams {
            let col = sgColors[b.kind]
            c.line(b.p.x,b.p.y,b.p.x-b.vx*2.8,b.p.y-b.vy*2.8,b.kind == 1 ? 5 : 3,col)
            c.circle(b.p.x,b.p.y,2,0xf5fffb)
        }
        for b in hostile { c.circle(b.p.x,b.p.y,5,0xf65c95); c.circle(b.p.x,b.p.y,2.1,0xffe9b8) }
        if invincible / 7 % 2 == 0 {
            flightSprite(c,player,0,1,[(-26,10),(-15,0),(-14,-14),(-7,-7),(0,-23),(7,-7),(14,-14),(15,0),(26,10),(19,15),(5,9),(0,14),(-5,9),(-19,15)],0xd1d5cc)
            flightSprite(c,player,0,1,[(-20,9),(-9,0),(0,-18),(9,0),(20,9),(7,5),(0,11),(-7,5)],0xb93e32)
            c.circle(player.x,player.y-4,4,0x99edff)
        }
        if slash > 0 {
            let a = Double(slash)*0.24
            for n in 0..<8 {
                let phi = a - Double(n)*0.08
                c.line(player.x,player.y,player.x+cos(phi)*118,player.y+sin(phi)*118,4,0x7ffaff,1-Double(n)*0.1)
            }
        }
        fx.draw(c)
        c.rect(694,0,266,540,0x15212b); c.rect(694,0,3,540,0xd7a35f)
        c.text("RADIANT",721,27,27,0xffe6bd); c.text("SILVERGUN",721,58,27,0xffe6bd)
        c.text("STONE-LIKE  /  \(min(3,sector+1)) · \(wave+1)",723,118,16,0xaac2ca)
        for n in 0..<3 {
            let y = 173.0+Double(n)*43
            c.rect(721,y,209,32,n == gun ? 0x364652 : 0x202f3d)
            c.rect(721,y,4,32,sgColors[n])
            c.text(["VULCAN","HOMING","SPREAD"][n],732,y+5,15,sgColors[n])
            c.text(mastery[n] >= 5 ? "II" : "I",902,y+5,15,0xffffff)
        }
        c.text("RADIANT SWORD",722,322,14,0xa3e3eb); flightMeter(c,723,349,205,Double(edge)/72,0x7adce7)
        c.text("HULL  \(hull)     CHAIN  \(chain)",722,385,16,0xfbe6ba)
        c.text("SCORE   \(score)",722,425,18,0xeae8dc)
        c.text("副键轻点换枪 · 长按松开挥剑",722,482,14,0xb0c4c8)
    }
}
