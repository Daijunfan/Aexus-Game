import Foundation
import OldGamesArcadeCore

final class RelicCoreGame: RelicSounds, ArcadeGame {
    private struct Robot {
        var travel = 0.0
        var returning = false
        var carrying = false
        var health: Int
        let maxHP: Int
        let heavy: Bool
    }
    private struct Mount { let pulse: Bool; var rank = 1; var cooldown = 0 }
    private struct Loose { var travel: Double; var delay = 260 }
    private struct Arc { let a,b:RPoint; let pulse:Bool; var life = 15 }
    let level: Int
    private let route: RRoute
    private let pads: [RPoint]
    private var guns: [Int:Mount] = [:]
    private var robots: [Robot] = []
    private var loose: [Loose] = []
    private var shots: [Arc] = []
    private var bank = 5
    private var stolen = 0
    private var credits = 90
    private var sent = 0
    private var tick = 0
    private var pulse = false
    private var orbitCooldown = 0
    private var blast = RPoint(0,0)
    var score = 0
    var outcome: Outcome = .playing
    init(_ level: Int) {
        self.level = level
        let upper = level==2 ? 135.0 : 171.0
        let lower = level==3 ? 413.0 : 367.0
        route = RRoute([RPoint(40,296),RPoint(187,296),RPoint(293,upper),RPoint(399,upper),
                        RPoint(518,lower),RPoint(682,lower),RPoint(782,251),RPoint(904,251)])
        pads = [RPoint(248,278),RPoint(334,upper+68),RPoint(456,236),RPoint(562,lower-68),
                RPoint(674,lower+56),RPoint(745,274),RPoint(846,324)]
    }
    private var quota: Int { 16+level*3 }
    var stateKey: String {
        let towers = guns.keys.sorted().map { "\($0):\(guns[$0]?.rank ?? 0):\(guns[$0]?.pulse == true)" }
        return "\(credits)/\(bank)/\(stolen)/\(towers)/\(robots.map { $0.carrying })/\(loose.count)/\(score)"
    }
    private func control(_ input: InputFrame) {
        if input.pressed.contains(.alt) { pulse.toggle() }
        let cursor = RPoint(input.x,input.y)
        if input.pressed.contains(.click), let i = pads.indices.first(where:{pads[$0].distance(cursor)<34}) {
            if var gun = guns[i] {
                let cost = 12+gun.rank*10
                if gun.rank<4 && credits>=cost { gun.rank += 1; guns[i] = gun; credits -= cost }
            } else if credits >= (pulse ? 32 : 24) {
                sound(pulse ? 426 : 282,0.09,0.13,2); guns[i] = Mount(pulse:pulse); credits -= pulse ? 32 : 24
            }
        }
        if input.pressed.contains(.action) && orbitCooldown==0 {
            sound(69,0.25,0.19,2); blast = cursor; orbitCooldown = 1250
            for i in robots.indices where cursor.distance(route.at(robots[i].travel))<95 { robots[i].health -= 32 }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        control(input); tick += 1
        if orbitCooldown>0 { orbitCooldown -= 1 }
        if sent<quota && tick >= 1+sent*(121-level*6)+(sent/6)*285 {
            let heavy = sent%5==4
            let hp = 13+3*level+4*(sent/6)+(heavy ? 15 : 0)
            robots.append(Robot(health:hp,maxHP:hp,heavy:heavy)); sent += 1
        }
        for i in loose.indices.reversed() {
            if loose[i].delay>0 { loose[i].delay -= 1 }
            else { loose[i].travel += 1.95 }
            if loose[i].travel >= route.length { loose.remove(at:i); bank += 1 }
        }
        for i in robots.indices where robots[i].health>0 {
            let speed = robots[i].heavy ? 0.78 : 1.24
            if robots[i].returning { robots[i].travel -= speed*(robots[i].carrying ? 0.82 : 1.2); continue }
            robots[i].travel += speed
            if let drop = loose.firstIndex(where:{abs($0.travel-robots[i].travel)<9}) {
                loose.remove(at:drop); robots[i].carrying = true; robots[i].returning = true
            } else if robots[i].travel >= route.length {
                robots[i].travel = route.length; robots[i].returning = true
                if bank>0 { sound(610,0.12,0.13,0); bank -= 1; robots[i].carrying = true }
            }
        }
        for idx in guns.keys.sorted() {
            guard var gun = guns[idx] else { continue }
            gun.cooldown = max(0,gun.cooldown-1)
            let nearby = robots.indices.filter { robots[$0].health>0 && pads[idx].distance(route.at(robots[$0].travel)) < (gun.pulse ? 98.0 : 137.0) }
            if gun.cooldown==0, let hit = nearby.first(where:{robots[$0].carrying}) ?? nearby.first {
                let target = route.at(robots[hit].travel)
                if gun.pulse {
                    for i in nearby where route.at(robots[i].travel).distance(target)<84 { robots[i].health -= 4+gun.rank*2 }
                } else { robots[hit].health -= 2+gun.rank*2 }
                sound(gun.pulse ? 340 : 91,gun.pulse ? 0.12 : 0.04,0.085,2)
                shots.append(Arc(a:pads[idx],b:target,pulse:gun.pulse))
                gun.cooldown = gun.pulse ? 112 : 69
            }
            guns[idx] = gun
        }
        for i in robots.indices.reversed() {
            let r = robots[i]
            if r.health<=0 {
                if r.carrying { loose.append(Loose(travel:max(0,r.travel))) }
                robots.remove(at:i); score += r.heavy ? 170 : 95; credits += r.heavy ? 10 : 6
            } else if r.returning && r.travel <= 0 {
                if r.carrying { stolen += 1 }; robots.remove(at:i)
            }
        }
        for i in shots.indices { shots[i].life -= 1 }; shots.removeAll{$0.life<=0}
        if stolen>=5 { outcome = .lost } else if sent==quota && robots.isEmpty { outcome = .won }
    }
    private func hex(_ c: Canvas,_ p:RPoint,_ size:Double,_ color:UInt32) {
        c.relicPolygon((0..<6).map { i in
            let a = Double(i)*Double.pi/3
            return RPoint(p.x+size*cos(a),p.y+size*0.68*sin(a))
        },color)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101e28)
        for i in 0..<17 { let x = Double(i*80)-400; c.line(x,465,x+355,76,1,0x26404b) }
        for j in 0..<14 { let y = Double(j*33)+57; c.line(0,y,960,y,1,0x29414a) }
        for i in 0..<12 {
            let x = Double(27+i*87), y = 111+Double(i%2)*325
            c.rect(x,y,54,11,0x24363c); c.rect(x+3,y+2,20,2,0x527d7f)
        }
        route.stroke(c,45,0x0c141c); route.stroke(c,36,0x47606a); route.stroke(c,25,0x283b47)
        for d in stride(from:0.0,to:route.length,by:30.0) {
            let p = route.at(d); c.line(p.x-3,p.y,p.x+3,p.y,2,0x81b2aa)
        }
        let vault = route.at(route.length)
        c.rect(vault.x-27,vault.y-30,50,52,0x546d76); c.rect(vault.x-24,vault.y-27,43,41,0x203642)
        for n in 0..<bank { c.relicGem(vault.x-17+Double(n%3)*13,vault.y-11+Double(n/3)*17,8,0x66fff1) }
        for i in pads.indices {
            let p = pads[i]
            hex(c,RPoint(p.x,p.y+5),28,0x102128); hex(c,p,28,0x627680); hex(c,p,21,0x283e4b)
            if let g = guns[i] {
                if g.pulse {
                    c.circle(p.x,p.y-7,16,0x4c6580); c.circle(p.x,p.y-9,10,0xb9a2ff)
                    c.line(p.x-12,p.y-5,p.x-12,p.y-23,3,0x91c3de); c.line(p.x+12,p.y-5,p.x+12,p.y-23,3,0x91c3de)
                } else {
                    hex(c,RPoint(p.x,p.y-8),18,0x78939a); c.line(p.x-4,p.y-8,p.x+15,p.y-26,5,0xbfcccc)
                    c.line(p.x+3,p.y-5,p.x+22,p.y-23,5,0xbfcccc)
                }
                for k in 0..<g.rank { c.rect(p.x-10+Double(k)*6,p.y+5,4,3,0x7be7df) }
            } else { c.line(p.x-5,p.y,p.x+5,p.y,1,0x90b8c0); c.line(p.x,p.y-5,p.x,p.y+5,1,0x90b8c0) }
        }
        for core in loose { let p = route.at(core.travel); c.circle(p.x,p.y,12,0x72fff1,0.25); c.relicGem(p.x,p.y,9,0x8cfff5) }
        for r in robots {
            let p = route.at(r.travel), size = r.heavy ? 15.0 : 10.0
            let step = sin(r.travel/8)*3
            for k in 0..<3 {
                let dy = Double(k-1)*6
                c.line(p.x-3,p.y+dy,p.x-size-4,p.y+dy+step,3,0xd9a277)
                c.line(p.x+3,p.y+dy,p.x+size+4,p.y+dy-step,3,0xd9a277)
            }
            hex(c,p,size,0xca714d); c.rect(p.x-5,p.y-4,10,6,0x422e32)
            c.circle(p.x+2,p.y-2,2,0xffc39d)
            if r.carrying { c.relicGem(p.x,p.y-13,10,0x70ffe9) }
            c.rect(p.x-size,p.y-size-6,size*2*Double(max(0,r.health))/Double(r.maxHP),2,0xffbe83)
        }
        for s in shots {
            let col: UInt32 = s.pulse ? 0xc2b1ff : 0xfbdd99
            c.line(s.a.x,s.a.y-12,s.b.x,s.b.y,s.pulse ? 4 : 2,col,Double(s.life)/15)
            if s.pulse { c.circle(s.b.x,s.b.y,Double(16-s.life)*3,col,0.17) }
        }
        if orbitCooldown>1190 {
            let f = Double(orbitCooldown-1190)/60
            c.line(blast.x-80,70,blast.x,blast.y,10,0xc4efff,f)
            c.circle(blast.x,blast.y,92*(1-f),0xace7ff,f*0.35)
        }
        c.rect(0,0,960,72,0x121c27); c.rect(25,16,4,38,0x76ede2)
        c.text("DEFENSE GRID",42,12,26,0xd8f6f3); c.text("防御阵型  /  扇区 0\(level)",43,46,14,0x87b7bd)
        c.text("核心 \(5-stolen)/5     资源 \(credits)     机群 \(sent)/\(quota)",527,27,19,0xd8f6f3)
        c.rect(0,473,960,67,0x13222d)
        c.text(pulse ? "脉冲塔  32" : "双管机炮  24",27,486,21,0x92eed9)
        c.text("点击基座建造或升级    副键换型",238,491,16,0xc3d8d9)
        c.text(orbitCooldown == 0 ? "主键  ·  轨道炮就绪" : "轨道炮充能 \(1+orbitCooldown/120)s",688,489,17,0xdec8a1)
    }
}
