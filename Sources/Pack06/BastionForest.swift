import Foundation
import OldGamesArcadeCore

final class ForestDance: ArcadeGame, BastionSound {
    let chips = BastionChips()
    private struct Tree {
        let p: BPoint
        let flute: Bool
        var tower = false
        var xp = 0
        var delay = 0
    }
    private struct Crawler {
        var p: BPoint
        var next = 1
        var hp: Int
        let flying: Bool
        let pace: Double
    }
    private struct Coin { let p: BPoint; var ttl = 960 }
    private let level: Int
    private var road: [BPoint] = []
    private var trees: [Tree] = []
    private var crawlers: [Crawler] = []
    private var coins: [Coin] = []
    private var guardian = BPoint(222,292)
    private var goal: BPoint?
    private var buildOnArrival = false
    private var tick = 0, spawned = 0, purse = 10, babies = 5
    private var beamFrom = BPoint(0,0), beamTo = BPoint(0,0), beamTicks = 0
    private(set) var outcome: Outcome = .playing
    private(set) var score = 0
    private var quota: Int { 14 + 4 * level }
    init(_ level: Int) { self.level = max(1,min(level,3)); reset() }
    private func reset() {
        _ = chips.drain()
        let bend = Double(level - 1) * 42
        road = [BPoint(-20,225),BPoint(188,225),BPoint(295,373-bend),BPoint(480,373-bend),BPoint(568,178+bend),BPoint(722,178+bend),BPoint(865,313)]
        trees = [Tree(p:BPoint(222,292),flute:false),Tree(p:BPoint(352,308-bend),flute:true),
                 Tree(p:BPoint(457,416-bend),flute:false),Tree(p:BPoint(560,271),flute:true),
                 Tree(p:BPoint(655,231+bend),flute:false),Tree(p:BPoint(765,298),flute:true)]
        guardian = trees[0].p; goal = nil; buildOnArrival = false
        crawlers = []; coins = []; purse = 10; babies = 5; tick = 0; spawned = 0
        score = 0; outcome = .playing; beamTicks = 0
    }
    var stateKey: String {
        "\(Int(guardian.x)),\(Int(guardian.y))/\(purse)/\(babies)/\(score)/" + trees.map { "\($0.tower):\($0.xp)" }.joined(separator:",") + "/\(crawlers.map(\.hp))"
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if !f.pressed.isDisjoint(with:[.action,.click]) { reset() }; return
        }
        tick += 1; beamTicks = max(0,beamTicks-1)
        if f.pressed.contains(.click) {
            let p = bPointer(f)
            if (79...468).contains(p.y) {
                goal = BPoint(max(12,min(948,p.x)),p.y); buildOnArrival = true
            }
        }
        if !f.held.isDisjoint(with:[.left,.right,.up,.down]) {
            goal = nil; buildOnArrival = false; guardian.move(f.held,speed:2.45)
        } else if let dest = goal {
            guardian.approach(dest,speed:2.65)
            if guardian.distance(dest) < 1 { goal = nil }
        }
        if let idx = trees.indices.min(by:{ trees[$0].p.distance(guardian) < trees[$1].p.distance(guardian) }),
           trees[idx].p.distance(guardian) < 37 {
            let request = f.pressed.contains(.action) || (goal == nil && buildOnArrival)
            if request && !trees[idx].tower && purse >= 4 {
                trees[idx].tower = true; purse -= 4; chips.cue(523,0.12,0.13,0)
            }
            if goal == nil { buildOnArrival = false }
            if trees[idx].tower && (f.held.contains(.action) || f.held.contains(.click)) {
                let oldXP = trees[idx].xp
                trees[idx].xp = min(480,oldXP+1)
                if trees[idx].xp/240 != oldXP/240 { chips.cue(784,0.19,0.16,0) }
            }
        }
        // During the second and third expeditions, winged moths cut across the central bend.
        if (tick == 1 || tick % max(142,238-level*20) == 0) && spawned < quota {
            let flying = level > 1 && spawned % (6-level) == 2
            crawlers.append(Crawler(p:road[0],hp:(flying ? 3 : 4) + spawned/8,flying:flying,pace:flying ? 0.79 : 0.63 + Double(level)*0.045))
            spawned += 1
        }
        for i in trees.indices where trees[i].tower {
            trees[i].delay = max(0,trees[i].delay-1)
            let rank = trees[i].xp/240
            let range = (trees[i].flute ? 169.0 : 133.0) + Double(rank)*17
            if trees[i].delay == 0, let j = crawlers.firstIndex(where:{ $0.hp > 0 && $0.p.distance(trees[i].p) < range && (trees[i].flute || !$0.flying) }) {
                let damage = (trees[i].flute ? 1 : 2) + rank
                crawlers[j].hp -= damage
                chips.cue(trees[i].flute ? 659 : 285,0.06,0.08,trees[i].flute ? 0 : 1)
                beamFrom = trees[i].p; beamTo = crawlers[j].p; beamTicks = 10
                trees[i].delay = (trees[i].flute ? 60 : 88) - rank*7
            }
        }
        for j in crawlers.indices.reversed() {
            if crawlers[j].hp <= 0 {
                coins.append(Coin(p:crawlers[j].p)); score += 30; purse += 1
                crawlers.remove(at:j); continue
            }
            let n = crawlers[j].next
            if road.indices.contains(n) {
                let pace = crawlers[j].pace
                crawlers[j].p.approach(road[n],speed:pace)
                if crawlers[j].p.distance(road[n]) < 1 {
                    crawlers[j].next = (crawlers[j].flying && n == 1) ? 4 : n+1
                }
            } else { babies -= 1; crawlers.remove(at:j) }
        }
        for i in coins.indices.reversed() {
            coins[i].ttl -= 1
            if coins[i].p.distance(guardian) < 44 { purse += 2; coins.remove(at:i) }
            else if coins[i].ttl <= 0 { coins.remove(at:i) }
        }
        if babies <= 0 { outcome = .lost }
        else if spawned == quota && crawlers.isEmpty { outcome = .won; score += babies*100 }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x52885d)
        for i in 0..<180 {
            let x=Double((i*181+13)%960), y=Double(69+(i*101)%407)
            c.line(x,y,x+3,y-5,2,0x8fbd70,0.65)
        }
        for (a,b) in zip(road,road.dropFirst()) {
            c.line(a.x,a.y,b.x,b.y,49,0x426447)
            c.line(a.x,a.y,b.x,b.y,40,0xc8b682)
            c.line(a.x-2,a.y-3,b.x-2,b.y-3,24,0xd9c994)
        }
        let hut = BPoint(876,297)
        c.rect(hut.x-24,hut.y-5,49,45,0xc7814b)
        bPoly(c,[BPoint(829,298),BPoint(868,247),BPoint(923,298)],0x633f33)
        bPoly(c,[BPoint(837,292),BPoint(870,253),BPoint(913,292)],0xe59955)
        for i in 0..<max(0,babies) {
            let x=832+Double(i)*16
            c.circle(x,350,7,0x272a2c); c.circle(x,346,6,0xf8db95); c.rect(x-4,345,8,3,0x523f32)
        }
        for t in trees {
            let x=t.p.x,y=t.p.y
            c.circle(x+3,y+7,22,0x2f6149)
            c.rect(x-7,y-19,14,27,0x624737)
            if t.tower {
                let pop: UInt32 = t.flute ? 0x8de3db : 0xffcc61
                c.rect(x-16,y-32,32,34,0x704734)
                c.rect(x-11,y-28,22,24,0xb38051)
                c.rect(x-19,y-36,38,8,pop)
                if t.flute {
                    for d in -1...1 { c.rect(x+Double(d*9)-2,y-53-Double(d*3),5,21,pop) }
                } else {
                    c.line(x-14,y-51,x+9,y-34,4,pop); c.line(x-14,y-20,x+9,y-34,4,pop)
                    c.line(x-14,y-51,x-14,y-20,1,pop)
                }
                bBar(c,BPoint(x-16,y+12),32,Double(t.xp)/480,pop)
            } else {
                for (dx,dy) in [(-13,-21),(13,-24),(0,-40)] {
                    c.circle(x+Double(dx),y+Double(dy),19,t.flute ? 0x276852 : 0x37673c)
                    c.circle(x+Double(dx)-3,y+Double(dy)-5,12,t.flute ? 0x64ac85 : 0x86a851)
                }
            }
        }
        for e in crawlers {
            let p=e.p; let bounce=sin(Double(tick)*0.13+p.x)*3
            if e.flying {
                c.circle(p.x-11,p.y-9+bounce,10,0xfccbb0); c.circle(p.x+11,p.y-9+bounce,10,0xffdaa7)
            }
            for d in [-9,9] { c.line(p.x+Double(d),p.y,p.x+Double(d)*1.4,p.y+8+bounce,3,0x323541) }
            c.circle(p.x,p.y-4,12,e.flying ? 0x97619a : 0x473c55)
            c.rect(p.x-7,p.y-8,4,3,0xffde8c); c.rect(p.x+3,p.y-8,4,3,0xffde8c)
        }
        for coin in coins { c.circle(coin.p.x,coin.p.y,6,0xf6ba41); c.circle(coin.p.x-1,coin.p.y-1,3,0xffe895) }
        if beamTicks > 0 { c.line(beamFrom.x,beamFrom.y-30,beamTo.x,beamTo.y,3,0xffeead,0.8) }
        let dancing = trees.contains { $0.tower && $0.xp > 0 && $0.p.distance(guardian) < 37 }
        let x=guardian.x,y=guardian.y - (dancing ? abs(sin(Double(tick)*0.071))*4 : 0)
        c.circle(x,y-3,14,0x244739); c.rect(x-10,y-22,20,18,0xf3c66b)
        c.rect(x-8,y-17,16,5,0x3f392f); c.rect(x-3,y-7,6,3,0xca6740)
        bPoly(c,[BPoint(x-14,y-22),BPoint(x-7,y-41),BPoint(x,y-29),BPoint(x+9,y-42),BPoint(x+14,y-22)],0x96dc9e)
        bTop(c,"像素垃圾怪兽",["苔石村","飞蛾浅滩","暮色山隘"][level-1],"幼崽 \(max(0,babies))    金币 \(purse)    入侵 \(spawned)/\(quota)",0x92dca1)
        bFooter(c,"建塔 4 金  ·  金叶树筑弩塔，蓝叶树筑对空笛塔  ·  按住主键跳舞",0xffd778)
        bResult(c,outcome,score)
    }
}