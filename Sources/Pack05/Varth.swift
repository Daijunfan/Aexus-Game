import Foundation
import OldGamesArcadeCore

private struct VEnemy {
    var p: FlightVector
    var hp: Int
    let formation, index: Int
    let entryX: Double
    var age = 0
}
private struct VCache {
    var p: FlightVector
    let pod: Bool
}

final class VarthConvoy: ArcadeGame, ArcadeAudioSource {
    private var synth = FlightSynth()
    func drainAudioEvents() -> [ArcadeTone] { synth.take() }
    private let entry: Int
    private var region = 0, clock = 0, wave = 0, scheduled = 0, bossSent = false
    private var pilot = FlightVector(367,435), enemies: [VEnemy] = [], caches: [VCache] = []
    private var shots: [FlightShot] = [], flak: [FlightShot] = []
    private var fx = FlightFX()
    private var pods = 1, smart = false, shieldHeading = -Double.pi/2
    private var hull = 4, invincible = 96, cooldown = 0, bomb = 50.0, flare = 0, blocked = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    private let names = ["DELTA MARSH","IRON CHANNEL","NIGHT REACTOR"]
    init(_ level: Int) { entry = min(3,max(1,level))-1; reset() }
    private func reset() {
        synth = FlightSynth(); region = entry; pilot = FlightVector(367,435); pods = 1; smart = false; shieldHeading = -.pi/2
        hull = 4; invincible = 96; cooldown = 0; bomb = 50; flare = 0; blocked = 0
        fx = FlightFX(); score = 0; outcome = .playing; beginSector()
    }
    private func beginSector() {
        clock = 0; wave = 0; scheduled = 0; bossSent = false
        enemies = []; caches = [VCache(p:FlightVector(367,350),pod:true)]
        shots = []; flak = []
        group()
    }
    private func group() {
        let type = (wave+region)%3
        let n = type == 2 ? 3 : 5
        for k in 0..<n {
            let x = 125.0 + Double(k)*((type == 2) ? 200.0 : 108.0)
            let y = 65.0-Double(abs(k-(n/2))*26)
            enemies.append(VEnemy(p:FlightVector(x,y),hp:type == 2 ? 9:3,formation:type,index:k,entryX:x))
        }
        scheduled += 1
    }
    private var mounts: [FlightVector] {
        (0..<pods).map { n in
            let angle = shieldHeading + (pods == 1 ? 0 : (n == 0 ? -0.54:0.54))
            return FlightVector(pilot.x+cos(angle)*30,pilot.y+sin(angle)*30)
        }
    }
    var stateKey: String {
        let remaining = enemies.map { "\($0.formation):\($0.hp)" }.joined(separator:",")
        return "\(region),\(wave),\(Int(pilot.x)),\(Int(pilot.y))|\(pods),\(smart),\(hull),\(Int(bomb)),\(blocked),\(score)|\(shots.count)|\(remaining)"
    }
    private func steer(_ input: InputFrame) {
        if input.pressed.contains(.alt) { smart.toggle(); synth.note(smart ? 587:392,0.105,0.12,1) }
        let before = pilot
        flightMove(&pilot,input,speed:smart ? 2.35 : 3.0,x:32...698,y:62...508)
        bomb = min(100,bomb+before.distance(pilot)*0.014)
        var target = -Double.pi/2
        if smart, let close = flak.min(by: { $0.p.distance(pilot) < $1.p.distance(pilot) }), close.p.distance(pilot)<210 {
            target = atan2(close.p.y-pilot.y,close.p.x-pilot.x)
        }
        let delta = atan2(sin(target-shieldHeading),cos(target-shieldHeading))
        shieldHeading += max(-0.07,min(0.07,delta))
        if input.pressed.contains(.down) && (input.held.contains(.alt) || input.pressed.contains(.alt)) && bomb >= 50 {
            synth.note(82,0.34,0.22,3); bomb -= 50; flare = 32; invincible = max(invincible,55)
            for b in flak.prefix(24) { fx.burst(b.p,0xbefbea,4) }; flak.removeAll()
            for j in enemies.indices { enemies[j].hp -= 9 }
        }
        if (input.held.contains(.action) || input.pressed.contains(.action)) && cooldown == 0 {
            synth.note(smart ? 262:311,0.045,0.085,2)
            shots.append(FlightShot(p:pilot,vx:0,vy:-6.4,kind:0,power:2))
            for m in mounts {
                let dx = (m.x-pilot.x)/30, dy = (m.y-pilot.y)/30
                shots.append(FlightShot(p:m,vx:smart ? dx*4.8:dx*1.6,vy:smart ? dy*5.8:-5.8,kind:1))
            }
            cooldown = smart ? 13:9
        }
    }
    private func advanceFleet() {
        for j in enemies.indices {
            guard enemies[j].hp > 0 else { continue }
            var e = enemies[j]; e.age += 1
            let t = Double(e.age)
            switch e.formation {
            case 0:
                e.p.y += 0.68; e.p.x = e.entryX+sin(t*0.017+Double(e.index))*32
            case 1:
                e.p.y += 0.59; e.p.x = e.entryX+sin(t*0.013+Double(e.index)*0.62)*69
            case 2:
                e.p.y += 0.38; e.p.x = e.entryX+sin(t*0.005)*12
            default:
                e.p.y = min(122,e.p.y+0.8); e.p.x = 365+sin(t*0.012)*Double(126+region*29)
            }
            if e.age % (e.formation == 3 ? 74-region*9 : 174-region*14) == (e.index*21)%55 {
                let d = max(1,e.p.distance(pilot))
                let dx = (pilot.x-e.p.x)/d, dy = (pilot.y-e.p.y)/d
                let fan: [Double] = e.formation == 3 ? [-0.47,-0.23,0,0.23,0.47] : (e.formation == 2 ? [-0.12,0.12] : [0])
                for a in fan {
                    flak.append(FlightShot(p:e.p,vx:(dx*cos(a)-dy*sin(a))*1.9,vy:(dx*sin(a)+dy*cos(a))*1.9,kind:e.formation))
                }
            }
            enemies[j] = e
            if e.p.distance(pilot) < (e.formation == 3 ? 33 : 18) { hit() }
        }
    }
    private func hit() {
        guard invincible == 0 else { return }
        hull -= 1; pods = max(0,pods-1); invincible = 140
        fx.burst(pilot,0xff924e,23)
        if hull == 0 { outcome = .lost }
    }
    private func resolve() {
        for j in shots.indices.reversed() {
            shots[j].advance(); let b = shots[j]
            if let k = enemies.firstIndex(where: { $0.hp > 0 && $0.p.distance(b.p)<($0.formation == 3 ? 44:19) }) {
                enemies[k].hp -= b.power; fx.burst(b.p,0xf9d88a,3); shots.remove(at:j)
            } else if b.outside || b.p.x > 732 { shots.remove(at:j) }
        }
        let podLocations = mounts
        for j in flak.indices.reversed() {
            flak[j].advance(); let b = flak[j]
            if podLocations.contains(where:{ $0.distance(b.p)<(smart ? 18:14) }) {
                synth.note(784,0.065,0.12,1); blocked += 1; bomb = min(100,bomb+1.4); score += 5
                fx.burst(b.p,0x7be7da,5); flak.remove(at:j)
            } else if pilot.distance(b.p)<9 {
                hit(); flak.remove(at:j)
            } else if b.outside || b.p.x > 740 { flak.remove(at:j) }
        }
        var cleared = false
        for j in enemies.indices.reversed() {
            let e = enemies[j]
            if e.hp <= 0 {
                score += e.formation == 3 ? 1100 : 100+e.formation*40
                fx.burst(e.p,0xffa865,18)
                if e.formation == 3 { cleared = true }
                else if e.index == 2 { caches.append(VCache(p:e.p,pod:true)) }
                else if e.index == 0 { caches.append(VCache(p:e.p,pod:false)) }
                enemies.remove(at:j)
            } else if e.p.y>560 { enemies.remove(at:j) }
        }
        for j in caches.indices.reversed() {
            caches[j].p.y += 0.69
            let cache = caches[j]
            if pilot.distance(cache.p)<22 {
                synth.note(cache.pod ? 988:660,0.16,0.16,0)
                if cache.pod { pods = min(2,pods+1) } else { bomb = min(100,bomb+25) }
                score += 80; fx.burst(cache.p,0x97f2ca,10); caches.remove(at:j)
            } else if cache.p.y>550 { caches.remove(at:j) }
        }
        guard outcome == .playing else { return }
        if cleared {
            region += 1; hull = min(4,hull+1)
            if region >= 3 { outcome = .won } else { beginSector() }
        } else if !bossSent && (enemies.isEmpty || clock % 520 == 0) {
            wave += 1
            if scheduled < 3 { group() } else {
                bossSent = true
                enemies.append(VEnemy(p:FlightVector(366,-35),hp:75+region*25,formation:3,index:0,entryX:366))
            }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        clock += 1; cooldown = max(0,cooldown-1); flare = max(0,flare-1); invincible = max(0,invincible-1)
        fx.tick(); steer(input); advanceFleet(); resolve()
    }
    private func terrain(_ c: Canvas) {
        let n = min(2,region)
        let ground: UInt32 = [UInt32(0x394f43),0x535950,0x243444][n]
        let road: UInt32 = [UInt32(0x355769),0x35434a,0x313e57][n]
        c.rect(0,0,960,540,ground)
        for k in 0..<15 {
            let raw = (clock/4)%48, y = Double(k*48+raw)-90
            let i = k-clock/192
            let x1 = 330+sin(Double(i)*0.32)*125, x2 = 330+sin(Double(i+1)*0.32)*125
            flightFace(c,[FlightVector(x1-68,y),FlightVector(x1+68,y),FlightVector(x2+68,y+48),FlightVector(x2-68,y+48)],road)
            c.line(x1+68,y,x2+68,y+48,4,0x83917d,0.7)
            let bank = (i%2 == 0 ? 73.0:551.0)+cos(Double(i)*0.76)*35
            c.rect(bank+4,y+16,51,21,0x1e3435)
            c.rect(bank,y+12,51,21,n == 2 ? 0x505d6a : 0x7e8266)
            for j in 0..<4 { c.rect(bank+4+Double(j*11),y+16,6,4,n == 2 ? 0xeab472:0x48574d) }
        }
    }
    func draw(_ c: Canvas) {
        terrain(c)
        for cache in caches {
            flightSprite(c,cache.p,.pi/4,1,[(-8,-8),(8,-8),(8,8),(-8,8)],cache.pod ? 0x69dcb1:0xe7a854)
            c.text(cache.pod ? "P":"B",cache.p.x-4,cache.p.y-8,12,0x102e35)
        }
        for e in enemies {
            if e.formation == 2 {
                c.rect(e.p.x-15,e.p.y-18,30,35,0x222e2b); c.rect(e.p.x-10,e.p.y-16,20,31,0xa1a178)
                c.circle(e.p.x,e.p.y,9,0x515f49)
                let d = max(1,e.p.distance(pilot))
                c.line(e.p.x,e.p.y,e.p.x+(pilot.x-e.p.x)*22/d,e.p.y+(pilot.y-e.p.y)*22/d,4,0xd6c79d)
            } else {
                let s = e.formation == 3 ? 2.5 : 0.85
                flightSprite(c,e.p,0,s,[(-25,-6),(-12,-12),(-7,-8),(0,-16),(7,-8),(12,-12),(25,-6),(24,5),(7,3),(0,14),(-7,3),(-24,5)],e.formation == 3 ? 0xca9970:0xbe8470)
                c.rect(e.p.x-3*s,e.p.y-10*s,6*s,20*s,0x45474b)
                c.circle(e.p.x,e.p.y+2*s,3.5*s,0xffc980)
                if e.formation == 3 { flightMeter(c,e.p.x-40,e.p.y-44,80,Double(e.hp)/Double(75+min(region,2)*25),0xffc485) }
            }
        }
        for b in shots { c.line(b.p.x,b.p.y,b.p.x-b.vx*2,b.p.y-b.vy*2,3,b.kind == 0 ? 0xffdb78:0x84f2db) }
        for b in flak { c.circle(b.p.x,b.p.y,4.7,0xf36e68); c.circle(b.p.x,b.p.y,2.2,0xffe6ba) }
        if invincible/8%2 == 0 {
            flightSprite(c,pilot,0,1,[(-24,9),(-14,0),(-10,-15),(-6,-8),(0,-24),(6,-8),(10,-15),(14,0),(24,9),(19,14),(5,9),(0,14),(-5,9),(-19,14)],0xc2d9cf)
            flightSprite(c,pilot,0,1,[(-10,8),(0,-20),(10,8),(0,3)],0x387f7f)
            c.circle(pilot.x,pilot.y-5,4,0x243c54)
        }
        for p in mounts {
            c.line(pilot.x,pilot.y,p.x,p.y,1.5,0x7fecce,0.6)
            flightSprite(c,p,shieldHeading + .pi/2,1,[(-9,3),(-7,-8),(0,-12),(7,-8),(9,3),(0,10)],0xc6d7c2)
            c.circle(p.x,p.y,4.8,smart ? 0xffb75b : 0x42beaa)
        }
        fx.draw(c)
        if flare > 0 { c.rect(0,0,730,540,0xefe6ab,Double(flare)/95) }
        c.rect(731,0,229,540,0x192a29); c.rect(731,0,3,540,0xe8be7d)
        c.text("VARTH",754,29,34,0xf5d49b); c.text(names[min(2,region)],756,86,17,0x99cfbc)
        c.text("OPERATION   0\(min(3,region+1))",756,142,15,0xe6dfc7)
        c.text(bossSent ? "FLAGSHIP" : "FLIGHT   \(scheduled) / 3",756,177,15,0xe6dfc7)
        c.text("POD UNIT   × \(pods)",756,239,18,0xe4f0d7)
        c.text(smart ? "SMART  /  自动迎弹" : "FRONT  /  集中火力",756,274,15,0x84d9c4)
        flightMeter(c,757,334,174,bomb/100,0xe3bd75); c.text("BOMB    \(Int(bomb))%",756,305,15,0xe5d9b7)
        c.text("HULL   \(hull)    BLOCK   \(blocked)",756,375,14,0xbecfc0)
        c.text("SCORE   \(score)",756,412,18,0xf6e4bd)
        c.text("副键切舱 · 按住副键再按下",754,469,14,0xb1c9b9); c.text("消耗半槽投弹",755,495,14,0xb1c9b9)
    }
}
