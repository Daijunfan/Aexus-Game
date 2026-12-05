import Foundation
import OldGamesArcadeCore

private enum GroveSite: String {
    case village = "村落", forge = "工坊", tower = "哨塔"
}

private struct Grove {
    let x: Double
    let y: Double
    let site: GroveSite
    var side: Int
    var count: Int
}

private struct March {
    let from: Int
    let to: Int
    let side: Int
    let strength: Int
    let duration: Int
    var age: Int
}

private final class MushroomGarden: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    var score = 0
    var outcome = Outcome.playing
    private var groves: [Grove]
    private let roads: [(Int, Int)]
    private var marches: [March] = []
    private var tick = 0
    private var focus = 0
    private var origin: Int? = 0
    private var portion = 1
    private let fractions = [25, 50, 75, 100]
    private var captures = 0
    private var shimmer: [Int: Int] = [:]
    private var hint = "选择道路相连的目的地"

    init(_ difficulty: Int) {
        level = min(3, max(1, difficulty))
        let layout: [(Double, Double, GroveSite, Int, Int)]
        switch level {
        case 1:
            layout = [(121,290,.village,1,46),(322,208,.village,0,8),(310,372,.forge,0,7),(524,278,.tower,0,12),(686,168,.forge,0,9),(685,372,.village,0,10),(842,271,.village,2,34)]
            roads = [(0,1),(0,2),(1,2),(1,3),(2,3),(3,4),(3,5),(4,5),(4,6),(5,6)]
        case 2:
            layout = [(115,274,.village,1,49),(278,155,.forge,0,10),(285,370,.village,0,10),(464,184,.tower,0,15),(478,385,.village,0,9),(648,270,.tower,0,11),(795,148,.forge,2,7),(833,370,.village,2,30)]
            roads = [(0,1),(0,2),(1,3),(2,4),(3,4),(3,5),(4,5),(5,6),(5,7),(6,7)]
        default:
            layout = [(106,282,.village,1,56),(245,162,.village,0,8),(250,390,.tower,1,9),(404,270,.forge,0,12),(540,151,.village,0,12),(543,389,.village,2,9),(680,276,.tower,0,14),(796,153,.forge,0,12),(844,366,.village,2,30)]
            roads = [(0,1),(0,2),(1,3),(2,3),(1,4),(2,5),(3,4),(3,5),(4,6),(5,6),(4,7),(6,7),(6,8),(7,8),(5,8)]
        }
        groves = layout.map { Grove(x:$0.0, y:$0.1, site:$0.2, side:$0.3, count:$0.4) }
    }

    var stateKey: String {
        let holdings = groves.map { "\($0.side).\($0.count)" }.joined(separator: ",")
        let troops = marches.map { "\($0.from)>\($0.to).\($0.side).\($0.strength).\($0.age / 8)" }.joined(separator: ",")
        return "\(holdings)|\(troops)|\(captures)|\(outcome.rawValue)"
    }

    private func adjacent(_ a: Int, _ b: Int) -> Bool {
        roads.contains { ($0.0 == a && $0.1 == b) || ($0.0 == b && $0.1 == a) }
    }

    private func send(_ from: Int, _ to: Int, _ percent: Int) {
        guard from != to, adjacent(from,to), groves[from].side != 0, groves[from].count >= 2 else { return }
        let home = groves[from], target = groves[to]
        let count = min(home.count - 1, max(1, home.count * percent / 100))
        let mills = groves.filter { $0.side == home.side && $0.site == .forge }.count
        groves[from].count -= count
        if home.side == 1 { chimes.play(.launch) }
        let strength = count + (home.side != target.side ? count * mills / 4 : 0)
        let duration = max(40, Int(hypot(home.x-target.x, home.y-target.y) / 1.9))
        marches.append(March(from:from, to:to, side:home.side, strength:strength, duration:duration, age:0))
    }

    private func order(_ index: Int) {
        if let from = origin, from != index, groves[from].side == 1, adjacent(from,index) {
            send(from, index, fractions[portion])
            origin = nil
            hint = "队伍已出发 · 选择下一支队伍的出发村"
            return
        }
        if groves[index].side == 1 {
            origin = index
            hint = "已选村庄 · 选择相邻目的地"
        } else { hint = "需要沿林间小路派遣" }
    }

    private func rival() {
        var best: (Int, Int, Double)?
        for i in groves.indices where groves[i].side == 2 && groves[i].count >= 9 {
            for j in groves.indices where adjacent(i,j) {
                let g = groves[j]
                let inbound = marches.filter { $0.to == j && $0.side == 2 }.reduce(0) { $0 + $1.strength }
                var value = Double(groves[i].count * 2 / 3 - g.count - inbound)
                if g.side == 2 {
                    guard groves[i].count > g.count + 15,
                          groves.indices.contains(where: { adjacent(j,$0) && groves[$0].side != 2 }) else { continue }
                    value -= 10
                } else {
                    if g.side == 1 { value += 5 }
                    if g.site == .forge { value += 5 }
                    if g.site == .tower { value -= 4 }
                }
                if value > -8, value > (best?.2 ?? -.infinity) { best = (i,j,value) }
            }
        }
        if let best { send(best.0,best.1,68) }
    }

    private func arrive(_ m: March) {
        let target = groves[m.to]
        shimmer[m.to] = tick
        if target.side == m.side {
            groves[m.to].count = min(140,target.count + m.strength)
        } else {
            let damage = target.site == .tower ? max(1,m.strength * 4 / 5) : m.strength
            if damage > target.count {
                groves[m.to].side = m.side
                groves[m.to].count = damage - target.count
                if m.side == 1 { captures += 1; score += 100; chimes.play(.claim) }
                else if target.side == 1 { chimes.play(.strike) }
                if origin == m.to && m.side != 1 { origin = nil }
            } else { groves[m.to].count -= damage }
        }
    }

    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if input.pressed.contains(.alt) || input.pressed.contains(.secondary) { portion = (portion + 1) % fractions.count }
        if input.pressed.contains(.left) || input.pressed.contains(.up) { focus = (focus + groves.count - 1) % groves.count }
        if input.pressed.contains(.right) || input.pressed.contains(.down) { focus = (focus + 1) % groves.count }
        if input.pressed.contains(.action) { order(focus) }
        if input.pressed.contains(.click) {
            if input.y > 471, input.x > 685 { portion = (portion + 1) % fractions.count }
            else if let i = groves.indices.min(by: { hypot(groves[$0].x-input.x,groves[$0].y-input.y) < hypot(groves[$1].x-input.x,groves[$1].y-input.y) }),
                    hypot(groves[i].x-input.x,groves[i].y-input.y) <= 48 { focus = i; order(i) }
        }
        if tick % 52 == 0 {
            for i in groves.indices where groves[i].side != 0 {
                let rate = groves[i].site == .village ? 2 : 1
                if groves[i].count < 100 { groves[i].count = min(100, groves[i].count + rate) }
            }
        }
        if tick % (300 - level * 40) == 0 { rival() }
        for i in marches.indices { marches[i].age += 1 }
        let finished = marches.filter { $0.age >= $0.duration }
        marches.removeAll { $0.age >= $0.duration }
        for m in finished { arrive(m) }
        let ally = groves.contains { $0.side == 1 } || marches.contains { $0.side == 1 }
        let foe = groves.contains { $0.side == 2 } || marches.contains { $0.side == 2 }
        if !foe { outcome = .won; score += 500; chimes.play(.win) }
        else if !ally { outcome = .lost; chimes.play(.loss) }
    }

    private func tint(_ side: Int) -> UInt32 {
        switch side { case 1: return 0xffba62; case 2: return 0xec738b; default: return 0x9ac3ad }
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x102e2a)
        for k in 0..<8 { c.rect(0,82+Double(k)*48,960,48,k % 2 == 0 ? 0x21463b : 0x23483e) }
        for k in 0..<113 {
            let x = Double((97*k+23)%960), y = 102 + Double((59*k)%355)
            c.line(x,y,x+2,y-5,2,0x6d9571,0.34)
            c.line(x+2,y,x+5,y-3,1,0x81ad81,0.34)
        }
        for (a,b) in roads {
            let p = groves[a], q = groves[b]
            c.line(p.x,p.y,q.x,q.y,10,0x152f2b)
            c.line(p.x,p.y,q.x,q.y,6,0xa68e61,0.68)
        }
        for (i,g) in groves.enumerated() {
            let x = g.x, y = g.y, ink = tint(g.side)
            if origin == i { c.circle(x,y,45,0xffe2a6,0.26) }
            if i == focus { c.circle(x,y,41,ink,0.38) }
            if let stamp = shimmer[i], tick-stamp < 42 { c.circle(x,y,42+Double(tick-stamp)/4,ink,0.2) }
            c.circle(x,y+3,33,0x17332d); c.circle(x,y,32,0x435849)
            switch g.site {
            case .village:
                c.rect(x-11,y-12,22,25,0xefd8ad)
                c.circle(x,y-16,20,ink); c.rect(x-21,y-14,42,7,ink)
                c.circle(x-7,y-23,4,0xfff0c8); c.circle(x+8,y-18,3,0xfff0c8)
                c.rect(x-4,y+2,8,12,0x54483a)
            case .forge:
                c.rect(x-16,y-13,32,28,0xb99270); c.rect(x+4,y-30,9,20,0x917a65)
                c.line(x-20,y-10,x-3,y-23,7,ink); c.line(x-3,y-23,x+17,y-10,7,ink)
                c.circle(x,y+4,7,0x784031); c.circle(x,y+5,4,0xffbc58)
            case .tower:
                c.rect(x-12,y-23,24,38,0xc7bd95)
                for n in 0..<3 { c.rect(x-15+Double(n)*11,y-28,7,10,ink) }
                c.rect(x-3,y-12,6,11,0x34423a)
            }
            c.rect(x-24,y+20,48,22,0x172d28); c.circle(x-16,y+31,3,ink)
            c.text("\(g.count)",x-9,y+21,15,0xffefcd)
        }
        for m in marches {
            let a = groves[m.from], b = groves[m.to]
            let f = Double(m.age)/Double(m.duration)
            for n in 0..<min(6,1+m.strength/3) {
                let s = max(0,f-Double(n)*0.027), x = a.x+(b.x-a.x)*s, y = a.y+(b.y-a.y)*s
                let hop = sin(Double(m.age+n*5)*0.23)*2
                c.circle(x,y+hop,3,tint(m.side)); c.rect(x-1,y+hop+2,2,3,0xffedc5)
            }
        }
        let titles = ["蕨叶渡口","双塔河湾","月下三岔口"]
        c.rect(0,0,960,80,0x112e28); c.text("蘑菇战争",26,9,29,0xffe5ae)
        c.text(titles[level-1]+"   /   橙方占领所有敌村",28,48,16,0xb7d0ac)
        c.text("村落增兵    工坊强化远征    哨塔减伤",573,27,17,0xd6d6a8)
        c.rect(0,466,960,74,0x102c27); c.text(hint,28,475,17,0xffdf9a)
        c.text("方向键选村 · 主键派遣 · 副键切换比例",28,505,14,0xb4cab1)
        c.rect(701,480,230,42,0x365446); c.text("派遣兵力     \(fractions[portion])%",719,489,19,0xffdd9e)
        if outcome != .playing {
            c.rect(295,214,370,100,0x152c27); c.text(outcome == .won ? "林地已统一" : "最后的村落已失守",341,239,30,0xffdd9e)
        }
    }
}

enum GroveCard {
    static let card = Cartridge("pack07-09","蘑菇战争","Mushroom Wars","战场策略","选择己方村庄后点相邻目标。方向键切换村庄，主键派遣，副键调整比例。工坊增强远征军，哨塔减伤。", make: { MushroomGarden($0) }, demo: { frame in
        if frame == 3 { return InputFrame(pressed:[.click],x:322,y:208) }
        if frame == 75 { return InputFrame(pressed:[.click],x:121,y:290) }
        if frame == 83 { return InputFrame(pressed:[.click],x:310,y:372) }
        return InputFrame()
    })
}
