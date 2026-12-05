import Foundation
import OldGamesArcadeCore

final class ForceBattle: ArcadeGame, ArcadeAudioSource {
    private var chimes = CampaignChimes()
    func drainAudioEvents() -> [ArcadeTone] { chimes.take() }

    private struct Tile: Hashable {
        var x, y: Int
        func distance(_ other: Tile) -> Int { abs(x-other.x) + abs(y-other.y) }
        var neighbors: [Tile] { [Tile(x:x+1,y:y),Tile(x:x-1,y:y),Tile(x:x,y:y+1),Tile(x:x,y:y-1)] }
    }
    private enum Job { case knight, archer, priest, goblin, captain }
    private struct Unit {
        var job: Job, pos: Tile, hp: Int, full: Int, ally: Bool, used = false
        var title: String {
            switch job { case .knight: return "剑士"; case .archer: return "弓手"; case .priest: return "祭司"; case .goblin: return "斧兵"; case .captain: return "敌将" }
        }
        var range: ClosedRange<Int> { job == .archer ? 2...3 : 1...1 }
        var move: Int { job == .priest || job == .captain ? 3 : 4 }
        var strength: Int {
            switch job { case .knight: return 6; case .archer: return 5; case .priest: return 3; case .goblin: return 4; case .captain: return 6 }
        }
    }
    private enum Phase { case select, walk, target, enemy }
    private let level: Int
    private var party = [Unit]()
    private var terrain = [String]()
    private var phase: Phase = .select
    private var cursor = Tile(x:1,y:3), origin = Tile(x:1,y:3)
    private var selected: Int?, enemyQueue = [Int]()
    private var repeatIn = 0, enemyDelay = 0, round = 1, mana = 4
    private var note = "选取亮色队员，向东击败敌将"
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    var stateKey: String {
        "\(round):\(mana):\(cursor.x),\(cursor.y):\(phase)|" +
        party.map { "\($0.hp),\($0.pos.x),\($0.pos.y),\($0.used)" }.joined(separator:"/")
    }
    init(_ index: Int) { level = min(3,max(1,index)); reset() }
    private func reset() {
        switch level {
        case 1: terrain = ["..ff....ff","....f.....","..f....f..","..........","....ff....","......f...","ff.....ff."]
        case 2: terrain = ["...~...fff","...~..f...","...=......",".f.~...f..","...~...f..","...=......","...~.fff.."]
        default: terrain = ["..ff...##.","..f...f...","...##.....","....f.....","....###...",".....f....",".....ff..."]
        }
        func make(_ job: Job, _ x: Int, _ y: Int, _ hp: Int, _ ally: Bool) -> Unit {
            Unit(job:job,pos:Tile(x:x,y:y),hp:hp,full:hp,ally:ally)
        }
        party = [make(.knight,1,3,23,true),make(.archer,1,2,15,true),make(.priest,1,4,16,true),
                 make(.goblin,5,3,9+level,false),make(.goblin,7,1,9+level,false),make(.captain,8,3,15+level*2,false)]
        if level >= 2 { party.append(make(.archer,8,5,11,false)) }
        if level == 3 { party.append(make(.goblin,6,6,10,false)) }
        chimes = CampaignChimes(); selected = nil; cursor = party[0].pos; origin = cursor; enemyQueue = []
        phase = .select; round = 1; mana = 4; repeatIn = 0; enemyDelay = 0
        outcome = .playing; score = 0; note = "选取亮色队员，向东击败敌将"
    }
    private func ground(_ t: Tile) -> UInt8 {
        guard terrain.indices.contains(t.y), (0..<10).contains(t.x) else { return 35 }
        let row = terrain[t.y].utf8
        guard let index = row.index(row.startIndex,offsetBy:t.x,limitedBy:row.endIndex),index != row.endIndex else { return 35 }
        return row[index]
    }
    private func occupant(_ t: Tile) -> Int? { party.firstIndex { $0.hp > 0 && $0.pos == t } }
    private func reach(_ index: Int) -> [Tile:Int] {
        let unit = party[index]
        var cost = [unit.pos:0], queue = [unit.pos], head = 0
        while head < queue.count {
            let p = queue[head]; head += 1
            guard let previous = cost[p] else { continue }
            for to in p.neighbors {
                let kind = ground(to)
                if kind == 35 || kind == 126 { continue }
                if let there = occupant(to), there != index { continue }
                let total = previous + (kind == 102 ? 2 : 1)
                if total <= unit.move && total < cost[to,default:Int.max] {
                    cost[to] = total; queue.append(to)
                }
            }
        }
        return cost
    }
    private func attack(_ source: Int, _ target: Int) {
        let a = party[source], b = party[target]
        let shield = ground(b.pos) == 102 ? 2 : 0
        let guardBonus = b.ally && b.job != .knight && party.contains { $0.job == .knight && $0.hp > 0 && $0.pos.distance(b.pos) == 1 } ? 1 : 0
        chimes.emit(a.job == .archer ? 587.33 : (a.ally ? 220 : 146.83),0.11,a.job == .archer ? 1 : 3)
        let damage = max(1,a.strength - shield - guardBonus)
        party[target].hp = max(0,b.hp-damage)
        note = "\(a.title)攻击\(b.title) · \(damage) 伤害"
        if a.ally { score += damage }
        if party[target].hp == 0 {
            if !b.ally { score += 30 }
            if b.job == .captain { outcome = .won; score += 100 }
            if b.job == .knight { outcome = .lost }
        }
    }
    private func finish(_ index: Int) {
        party[index].used = true; selected = nil
        guard outcome == .playing else { return }
        if let next = party.firstIndex(where:{ $0.ally && $0.hp > 0 && !$0.used }) {
            phase = .select; cursor = party[next].pos
        } else {
            enemyQueue = party.indices.filter { !party[$0].ally && party[$0].hp > 0 }
            enemyDelay = 30; phase = .enemy; note = "敌军行动中"
        }
    }
    private func enemyStep() {
        guard let who = enemyQueue.first else {
            round += 1; phase = .select
            if round > 30 { outcome = .lost; note = "援军抵达"; return }
            for i in party.indices { party[i].used = false }
            if let lead = party.first(where:{ $0.ally && $0.hp > 0 }) { cursor = lead.pos }
            if round % 3 == 0 { mana = min(5,mana + 1) }
            note = "新回合 · 选择队员"; return
        }
        enemyQueue.removeFirst(); enemyDelay = 46
        let unit = party[who]
        let friends = party.indices.filter { party[$0].ally && party[$0].hp > 0 }
        guard !friends.isEmpty else { outcome = .lost; return }
        let destinations = reach(who)
        var best = unit.pos, bestValue = Int.min, victim: Int?
        for p in destinations.keys.sorted(by:{ ($0.y,$0.x) < ($1.y,$1.x) }) {
            for j in friends {
                let distance = p.distance(party[j].pos), canHit = unit.range.contains(distance)
                let hitValue = canHit ? 80 + max(0,19-party[j].hp) : 0
                let forest = ground(p) == 102 ? 3 : 0
                let value = hitValue - distance*5 + forest - destinations[p,default:0]
                if value > bestValue {
                    bestValue = value; best = p; victim = canHit ? j : nil
                }
            }
        }
        party[who].pos = best; cursor = best
        if let target = victim { attack(who,target) } else { note = "\(unit.title)向我方推进" }
    }
    private func confirm() {
        switch phase {
        case .select:
            guard let i = occupant(cursor), party[i].ally && !party[i].used else { note = "请选择尚未行动的友军"; return }
            chimes.emit(349.23,0.055,1); selected = i; origin = cursor; phase = .walk; note = "蓝格可达 · 选格后再确认"
        case .walk:
            guard let i = selected, reach(i)[cursor] != nil else { note = "地形或单位阻挡了去路"; return }
            chimes.emit(440,0.055,1); party[i].pos = cursor; phase = .target
            note = party[i].job == .priest ? "选友军治疗或选邻敌攻击 · 副键待机" : "选择射程内敌人 · 副键待机"
        case .target:
            guard let i = selected else { return }
            if cursor == party[i].pos { finish(i); return }
            guard let j = occupant(cursor) else { note = "请选择目标，副键待机"; return }
            let distance = party[i].pos.distance(cursor)
            if party[j].ally && party[i].job == .priest && distance <= 2 && mana > 0 && party[j].hp < party[j].full {
                chimes.emit(698.46,0.22,1); mana -= 1; party[j].hp = min(party[j].full,party[j].hp+9)
                note = "祭司施放治疗"; finish(i)
            } else if !party[j].ally && party[i].range.contains(distance) {
                attack(i,j); finish(i)
            } else { note = "目标不在有效范围内" }
        case .enemy: break
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        if phase == .enemy { enemyDelay -= 1; if enemyDelay <= 0 { enemyStep() }; return }
        repeatIn = max(0,repeatIn-1)
        let keys = input.held.union(input.pressed)
        let dx = (keys.contains(.right) ? 1 : 0) - (keys.contains(.left) ? 1 : 0)
        let dy = (keys.contains(.down) ? 1 : 0) - (keys.contains(.up) ? 1 : 0)
        if (repeatIn == 0 || !input.pressed.isDisjoint(with:[.left,.right,.up,.down])) && (dx != 0 || dy != 0) {
            cursor = Tile(x:min(9,max(0,cursor.x+dx)),y:min(6,max(0,cursor.y+(dx == 0 ? dy : 0)))); repeatIn = 16
        }
        if input.pressed.contains(.alt) {
            if let i = selected,phase == .target { finish(i) }
            else if phase == .walk { selected = nil; phase = .select; cursor = origin }
            return
        }
        if input.pressed.contains(.click) {
            guard (34..<654).contains(input.x),(83..<454).contains(input.y) else { return }
            cursor = Tile(x:Int((input.x-34)/62),y:Int((input.y-83)/53)); confirm()
        } else if input.pressed.contains(.action) { confirm() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x182934)
        c.text("光明力量",32,16,27,0xfbe5ad)
        c.text("SHINING FORCE",190,26,15,0xa0baba)
        c.text("第 \(round) 回合",692,26,18,0xebd598)
        c.rect(30,79,628,379,0xa69a78)
        let movement = selected.map { phase == .walk ? reach($0) : [:] } ?? [:]
        for row in 0..<7 {
            for column in 0..<10 {
                let t = Tile(x:column,y:row), kind = ground(t)
                let x = 34 + Double(column)*62, y = 83 + Double(row)*53
                let grass: UInt32 = (row+column)%2 == 0 ? 0x78905e : 0x819767
                let tint: UInt32 = kind == 35 ? 0x5b6868 : (kind == 126 ? 0x487d93 : (kind == 61 ? 0xa78b64 : grass))
                c.rect(x,y,61,52,tint)
                if kind == 102 {
                    for k in 0..<3 { CampaignArt.sprite(c,x+12+Double(k)*17,y+24+Double(k%2)*9,2,CampaignArt.pine,[0x385e4d,0x527c59,0x62503c]) }
                } else if kind == 126 || kind == 61 {
                    for k in 0..<4 { c.line(x+5,y+8+Double(k)*11,x+55,y+8+Double(k)*11,2,kind == 61 ? 0x705b45 : 0x68a2ad) }
                } else if kind == 35 {
                    c.rect(x+5,y+11,29,30,0x778782); c.rect(x+26,y+5,24,22,0x9ca49a)
                } else {
                    c.line(x+7,y+41,x+10,y+36,1.5,0x5a794f); c.line(x+41,y+11,x+44,y+7,1.5,0x5a794f)
                }
                if movement[t] != nil { c.rect(x+1,y+1,60,51,0x4cc3ed,0.34) }
                if phase == .target,let i = selected {
                    let d = party[i].pos.distance(t)
                    if party[i].range.contains(d) { c.rect(x+1,y+1,60,51,0xf8a157,0.34) }
                    else if party[i].job == .priest && d == 2 { c.rect(x+1,y+1,60,51,0x88d99e,0.3) }
                }
            }
        }
        for unit in party where unit.hp > 0 {
            let x = 65+Double(unit.pos.x)*62, y = 126+Double(unit.pos.y)*53
            let rows: [String]
            switch unit.job { case .knight: rows = CampaignArt.knight; case .archer: rows = CampaignArt.bow; case .priest: rows = CampaignArt.mage; case .goblin: rows = CampaignArt.beast; case .captain: rows = CampaignArt.lord }
            let color: UInt32 = unit.ally ? (unit.used ? 0x526875 : 0x346da6) : 0x9a484c
            CampaignArt.sprite(c,x,y,3.6,rows,[color,unit.ally ? 0xa1cada : 0xcc8966,0xffdcac,0xf4d690,0x50516b,0x554139],flip:!unit.ally)
            CampaignArt.meter(c,x-18,y+2,36,Double(unit.hp)/Double(unit.full),unit.ally ? 0x73d8c4 : 0xff986a)
        }
        let xx = 35+Double(cursor.x)*62, yy = 84+Double(cursor.y)*53
        for corner in [(0.0,0.0,1.0,1.0),(58.0,0.0,-1.0,1.0),(0.0,49.0,1.0,-1.0),(58.0,49.0,-1.0,-1.0)] {
            let x = xx+corner.0, y = yy+corner.1
            c.line(x,y,x+12*corner.2,y,3,0xffefaa); c.line(x,y,x,y+10*corner.3,3,0xffefaa)
        }
        c.text(["草原会战","双桥争夺","山口伏击"][level-1],692,91,22,0xffe2a1)
        c.text("作战目标  击败敌将",692,134,16,0xe3dbc5)
        c.text("治疗次数  \(mana)",692,168,16,0x9ad9c8)
        for (i,u) in party.prefix(3).enumerated() {
            let y = 226+Double(i)*49
            c.text("\(u.title)    \(u.hp) / \(u.full)",692,y,16,u.used ? 0x98a6a1 : 0xecdfc1)
            CampaignArt.meter(c,692,y+22,184,Double(u.hp)/Double(u.full),0x71bfaa)
        }
        if let j = occupant(cursor) {
            c.text("注视  \(party[j].title)  HP \(party[j].hp)",692,399,15,0xffd896)
        } else { c.text(ground(cursor) == 102 ? "森林  伤害减免 2" : "光标  \(cursor.x+1) · \(cursor.y+1)",692,399,15,0xc6ceb7) }
        c.text(note,32,480,19,0xe6d9ad)
        CampaignArt.ending(c,outcome,"敌将败退，战役胜利","光明军撤退")
    }
}
