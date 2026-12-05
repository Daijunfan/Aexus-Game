import Foundation
import OldGamesArcadeCore

final class ShelterGrid: ArcadeGame, BastionSound {
    let chips = BastionChips()
    private struct Node {
        let p: BPoint
        var model = 0 // Empty, chain gun, mortar.
        var hull = 0, delay = 0, shots = 0
        var target = BPoint(0,0)
    }
    private struct Bug {
        let id: Int, lane: Int, armored: Bool
        var p: BPoint
        var hp: Int
        var waypoint = 1
    }
    private let level: Int
    private var nodes: [Node] = [], routes: [[BPoint]] = [], bugs: [Bug] = []
    private let core = BPoint(843,280)
    private var selected = 0, model = 1, charge = 22, integrity = 75
    private var spawned = 0, tick = 0, salvos = 0
    private var burst = BPoint(0,0), burstTicks = 0
    private(set) var outcome: Outcome = .playing
    private(set) var score = 0
    private var quota: Int { 18+level*5 }
    init(_ stage: Int) { level = max(1,min(3,stage)); reset() }
    private func reset() {
        _ = chips.drain()
        let shift = Double(level-1)*22
        nodes = [BPoint(263,248), BPoint(317,356), BPoint(487,338), BPoint(492,165),
                 BPoint(627,239), BPoint(691,358), BPoint(793,188)].map { Node(p:$0) }
        routes = [[BPoint(-18,163),BPoint(220,185),BPoint(357,251+shift),BPoint(522,252),BPoint(711,289),core],
                  [BPoint(-18,414),BPoint(201,373-shift),BPoint(379,403),BPoint(531,382),BPoint(698,311),core],
                  [BPoint(332,80),BPoint(374,184),BPoint(514,221),BPoint(658,184),BPoint(747,242),core]]
        bugs = []; selected = 0; model = 1; charge = 22; integrity = 75; spawned = 0; tick = 0
        salvos = 0; burstTicks = 0; outcome = .playing; score = 0
    }
    private func service(_ i: Int) {
        guard nodes.indices.contains(i) else { return }
        if nodes[i].model == 0 {
            let cost = model == 1 ? 8 : 13
            if charge >= cost { nodes[i].model = model; nodes[i].hull = 52; charge -= cost; chips.cue(392,0.10,0.13,1) }
        } else if nodes[i].hull < 52 && charge >= 3 { nodes[i].hull = min(52,nodes[i].hull+32); charge -= 3; chips.cue(740,0.11,0.1,0) }
    }
    var stateKey: String {
        "\(charge)/\(integrity)/\(model)/\(score)/" + nodes.map { "\($0.model):\($0.hull):\($0.shots)" }.joined(separator:",") + "/\(bugs.map(\.hp))"
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if !f.pressed.isDisjoint(with:[.action,.click]) { reset() }; return
        }
        tick += 1; burstTicks = max(0,burstTicks-1)
        if tick % 180 == 0 { charge = min(99,charge+1) }
        if !f.pressed.isDisjoint(with:[.alt,.secondary]) { model = 3-model }
        if !f.pressed.isDisjoint(with:[.right,.down]) { selected = (selected+1)%nodes.count }
        if !f.pressed.isDisjoint(with:[.left,.up]) { selected = (selected+nodes.count-1)%nodes.count }
        if f.pressed.contains(.click) {
            let p=bPointer(f)
            if p.y >= 480 && p.x > 618 { model = p.x < 775 ? 1 : 2 }
            else if let i = nodes.indices.min(by:{nodes[$0].p.distance(p)<nodes[$1].p.distance(p)}), nodes[i].p.distance(p) < 33 {
                selected = i; service(i)
            }
        } else if f.pressed.contains(.action) { service(selected) }
        let gap = max(71,151-level*10-spawned/6)
        if (tick == 1 || tick%gap == 0) && spawned < quota {
            let lane = level == 1 ? (spawned/4)%2 : level == 2 ? spawned%2 : (spawned/2)%3
            let armored = spawned%5 == 4 || (level == 3 && spawned%7 == 3)
            bugs.append(Bug(id:spawned,lane:lane,armored:armored,p:routes[lane][0],hp:armored ? 12 : 6))
            spawned += 1
        }
        for i in nodes.indices where nodes[i].model > 0 {
            nodes[i].delay = max(0,nodes[i].delay-1)
            guard nodes[i].delay == 0 else { continue }
            let mortar = nodes[i].model == 2
            let range = mortar ? 197.0 : 154.0
            guard let j = bugs.indices.filter({bugs[$0].hp > 0 && bugs[$0].p.distance(nodes[i].p) < range}).max(by:{ bugs[$0].waypoint < bugs[$1].waypoint }) else { continue }
            let at = bugs[j].p
            nodes[i].target = at; nodes[i].shots += 1; salvos += 1
            if mortar {
                for k in bugs.indices where bugs[k].p.distance(at) <= 64 { bugs[k].hp -= 6 }
                chips.cue(71,0.15,0.18,3)
                nodes[i].delay = 142; burst = at; burstTicks = 19
            } else {
                bugs[j].hp -= bugs[j].armored ? 1 : 2
                chips.cue(248,0.035,0.09,2)
                nodes[i].delay = 34
            }
        }
        for i in bugs.indices.reversed() {
            if bugs[i].hp <= 0 {
                charge = min(99,charge + (bugs[i].armored ? 4 : 2)); score += 25
                bugs.remove(at:i); continue
            }
            let p=bugs[i].p
            if let j = nodes.indices.first(where:{ nodes[$0].model > 0 && nodes[$0].p.distance(p) < 69 }) {
                // Breachers peel away from the march to disable adjacent equipment.
                if (tick+bugs[i].id*11)%75 == 0 {
                    nodes[j].hull -= bugs[i].armored ? 14 : 6
                    if nodes[j].hull <= 0 { nodes[j].model = 0; nodes[j].hull = 0 }
                }
                if bugs[i].armored { continue }
            }
            let route=routes[bugs[i].lane], n=bugs[i].waypoint
            if route.indices.contains(n) {
                let speed = bugs[i].armored ? 0.55 : 0.83 + Double(level)*0.07
                bugs[i].p.approach(route[n],speed:speed)
                if bugs[i].p.distance(route[n]) < 1 { bugs[i].waypoint += 1 }
            } else {
                integrity -= bugs[i].armored ? 14 : 7; bugs.remove(at:i)
            }
        }
        if integrity <= 0 { outcome = .lost }
        else if spawned == quota && bugs.isEmpty { outcome = .won; score += integrity*4 }
    }
    private func hex(_ c: Canvas, _ at: BPoint, _ radius: Double, _ color: UInt32) {
        bPoly(c,(0..<6).map { n in
            let a=Double(n)*Double.pi/3
            return BPoint(at.x+cos(a)*radius,at.y+sin(a)*radius)
        },color)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x253a3d)
        for i in 0..<94 {
            let p=BPoint(Double((i*149)%963),Double(79+(i*127)%387))
            hex(c,p,Double(5+(i*3)%16),i%3 == 0 ? 0x344b4b : 0x2b4042)
        }
        for route in routes.prefix(level == 3 ? 3 : 2) {
            for (a,b) in zip(route,route.dropFirst()) {
                c.line(a.x,a.y,b.x,b.y,28,0x4b514a); c.line(a.x,a.y,b.x,b.y,19,0x5b5a4d)
            }
        }
        for (i,n) in nodes.enumerated() {
            let p=n.p
            c.line(core.x,core.y,p.x,p.y,1,0x6ba59e,0.45)
            hex(c,p,31,i == selected ? 0xffce6a : 0x83afa0)
            hex(c,p,27,0x314d52)
            for k in 0..<3 { c.circle(p.x-11+Double(k)*11,p.y+16,2,0x86d8bc) }
            if n.model == 0 {
                c.line(p.x-8,p.y,p.x+8,p.y,2,0x6cbaa1); c.line(p.x,p.y-8,p.x,p.y+8,2,0x6cbaa1)
            } else {
                let a = n.shots == 0 ? Double.pi : atan2(n.target.y-p.y,n.target.x-p.x)
                hex(c,p,17,n.model == 1 ? 0x789693 : 0x99774f)
                c.circle(p.x,p.y,10,n.model == 1 ? 0x384f53 : 0x685344)
                let dx=cos(a),dy=sin(a)
                c.line(p.x,p.y,p.x+dx*23,p.y+dy*23,n.model == 1 ? 5 : 10,0xd0c9aa)
                if n.model == 1 && n.delay > 28 {
                    c.line(p.x+dx*23,p.y+dy*23,n.target.x,n.target.y,2,0xb5f5c7)
                }
                bBar(c,BPoint(p.x-18,p.y+32),36,Double(n.hull)/52,0x9be3ad)
            }
        }
        hex(c,core,45,0x546f71); hex(c,core,34,0x172e35); hex(c,core,22,0x63c6bf); hex(c,core,12,0xd4f3cc)
        for m in bugs {
            let p=m.p, s=m.armored ? 1.4 : 1.0
            let leg=sin(Double(tick)*0.15+Double(m.id))*3
            for d in [-1.0,1.0] {
                for i in -1...1 {
                    let off=Double(i)*6
                    c.line(p.x+off,p.y+d*3*s,p.x+off-3+leg,p.y+d*12*s,2,0x171f24)
                }
            }
            c.circle(p.x-3,p.y,8*s,m.armored ? 0x943e39 : 0xc9824b)
            c.circle(p.x+5*s,p.y,5*s,0x533c36)
            c.circle(p.x+6*s,p.y-2*s,2,0xffdda1)
            if m.armored { c.line(p.x-7,p.y-4,p.x,p.y-4,2,0xf6ae77) }
        }
        if burstTicks > 0 {
            c.circle(burst.x,burst.y,Double(20-burstTicks)*2.8,0xfabe6c,Double(burstTicks)/35)
            c.circle(burst.x,burst.y,Double(burstTicks),0xffdd92,0.65)
        }
        bTop(c,"最后庇护所",["采掘站 07","双线矿谷","裂隙反应堆"][level-1],"能量 \(charge)    堆芯 \(max(0,integrity))    虫群 \(spawned)/\(quota)",0x95dcc4)
        c.rect(0,480,960,60,0x17272c)
        c.text("选中节点 \(selected+1)    受损时点按维修  −3 能量",24,496,17,0xc8e0d2)
        c.rect(620,490,148,37,model == 1 ? 0x577b69 : 0x344a47)
        c.rect(780,490,155,37,model == 2 ? 0x836747 : 0x484b43)
        c.text("机炮   8",652,497,17,0xffedcc); c.text("迫击炮   13",803,497,17,0xffedcc)
        bResult(c,outcome,score)
    }
}