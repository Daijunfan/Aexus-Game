import Foundation
import OldGamesArcadeCore

private struct Cell: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    static func + (a: Self, b: Self) -> Self { Self(a.x + b.x, a.y + b.y) }
    func distance(_ other: Self) -> Int { abs(x - other.x) + abs(y - other.y) }
    static let east = Cell(1, 0), west = Cell(-1, 0), north = Cell(0, -1), south = Cell(0, 1)
    static let directions: [Self] = [.east, .south, .west, .north]
}

private struct TileMap {
    static let width = 15, height = 9
    var tiles = Array(repeating: Character("#"), count: TileMap.width * TileMap.height)
    init(_ rows: [String] = []) {
        for (y, row) in rows.prefix(Self.height).enumerated() {
            for (x, c) in row.prefix(Self.width).enumerated() { self[Cell(x, y)] = c }
        }
    }
    subscript(_ p: Cell) -> Character {
        get {
            guard (0..<Self.width).contains(p.x), (0..<Self.height).contains(p.y) else { return "#" }
            return tiles[p.y * Self.width + p.x]
        }
        set {
            guard (0..<Self.width).contains(p.x), (0..<Self.height).contains(p.y) else { return }
            tiles[p.y * Self.width + p.x] = newValue
        }
    }
    var key: String { String(tiles) }
    func sees(_ a: Cell, _ b: Cell, radius: Int) -> Bool {
        let dx = b.x - a.x, dy = b.y - a.y
        guard dx * dx + dy * dy <= radius * radius else { return false }
        let n = max(abs(dx), abs(dy))
        if n > 1 {
            for i in 1..<n {
                let f = Double(i) / Double(n)
                let point = Cell(a.x + Int((Double(dx) * f).rounded()), a.y + Int((Double(dy) * f).rounded()))
                if self[point] == "#" { return false }
            }
        }
        return true
    }
    func route(from a: Cell, to b: Cell, blocked: Set<Cell>) -> Cell? {
        var queue: [(Cell, Cell)] = [], seen: Set<Cell> = [a]
        for dir in Cell.directions {
            let p = a + dir
            if self[p] != "#", !blocked.contains(p) { queue.append((p, p)); seen.insert(p) }
        }
        var head = 0
        while head < queue.count {
            let (p, first) = queue[head]; head += 1
            if p == b { return first }
            for dir in Cell.directions {
                let q = p + dir
                if self[q] != "#", !blocked.contains(q), seen.insert(q).inserted { queue.append((q, first)) }
            }
        }
        return nil
    }
}

private struct DungeonInput {
    private var delay = 0
    mutating func direction(_ f: InputFrame, at p: Cell) -> Cell? {
        delay = max(0, delay - 1)
        if f.pressed.contains(.click), (32..<662).contains(f.x), (72..<450).contains(f.y) {
            let target = Cell(Int((f.x - 32) / 42), Int((f.y - 72) / 42))
            let dx = target.x - p.x, dy = target.y - p.y
            if abs(dx) > abs(dy) { return dx > 0 ? .east : .west }
            if dy != 0 { return dy > 0 ? .south : .north }
        }
        for (b, d) in [(Button.left, Cell.west), (.right, .east), (.up, .north), (.down, .south)] {
            if f.pressed.contains(b) || (delay == 0 && f.held.contains(b)) {
                delay = 16; return d
            }
        }
        return nil
    }
}

private enum Plate: Int {
    case tower, sewer, rogue, shiren
    var accent: UInt32 {
        switch self { case .tower: return 0xFFCD63; case .sewer: return 0x78E7B7; case .rogue: return 0xC1DA74; case .shiren: return 0xF5A46D }
    }
    var stone: UInt32 { [UInt32(0x51466C), 0x375855, 0x253A31, 0x725243][rawValue] }
    var floor: UInt32 { [UInt32(0x302A42), 0x213937, 0x172520, 0x41332C][rawValue] }
    func frame(_ c: Canvas, _ name: String, _ legend: String, _ stage: Int) {
        c.rect(0, 0, 960, 540, 0x101516)
        c.rect(0, 0, 960, 58, 0x1F2829)
        c.rect(32, 17, 5, 26, accent)
        c.text(name, 48, 11, 25, 0xFFF6D9)
        c.text(legend, 243, 22, 13, accent)
        c.text("CHALLENGE  0\(stage)", 794, 22, 13, accent)
        c.rect(28, 68, 638, 386, stone)
        c.rect(680, 68, 250, 386, 0x202725)
        c.rect(696, 89, 42, 3, accent)
    }
    func ground(_ c: Canvas, _ p: Cell, _ tile: Character, _ seen: Bool = true) {
        let x = 32 + Double(p.x)*42, y = 72 + Double(p.y)*42
        if tile == "#" {
            c.rect(x, y, 42, 42, 0x151A1B)
            if self == .rogue {
                c.text("▒", x+10, y+7, 22, stone)
            } else {
                c.rect(x+1, y+1, 40, 14, stone)
                c.rect(x+1, y+17, 17, 17, stone)
                c.rect(x+20, y+17, 21, 17, stone)
                c.line(x+3, y+2, x+38, y+2, 1, accent, 0.28)
            }
        } else {
            c.rect(x, y, 42, 42, floor)
            if self == .rogue { c.circle(x+21, y+23, 1.3, stone) }
            else {
                c.rect(x+1, y+1, 40, 39, stone, (p.x + p.y).isMultiple(of: 2) ? 0.19 : 0.11)
                c.line(x+5, y+36, x+13, y+36, 1, accent, 0.12)
            }
        }
        if !seen { c.rect(x,y,42,42,0x080C0E,0.68) }
    }
    func icon(_ c: Canvas, _ p: Cell, _ tile: Character) {
        let x = 53 + Double(p.x)*42, y = 93 + Double(p.y)*42
        switch tile {
        case "k":
            c.circle(x-5,y-4,7,0xFAD361); c.circle(x-5,y-4,3,floor)
            c.line(x,y,x+10,y+10,4,0xFAD361); c.line(x+6,y+8,x+10,y+4,3,0xFAD361)
        case "D":
            c.rect(x-14,y-17,28,34,0xB08443); c.rect(x-10,y-14,20,28,0x60452E)
            c.circle(x+5,y,3,0xFFCD63)
        case "+", "p", "?":
            c.rect(x-3,y-12,6,7,0xD4D4A7); c.circle(x,y+4,9,tile == "?" ? 0xA886CE : 0xDE6577)
            c.rect(x-5,y,3,3,0xFFECCF)
        case "a", "s", "b":
            c.line(x-7,y+8,x+10,y-12,4,0xD8E8F1); c.line(x-9,y+3,x-2,y+10,4,0xE0AB64)
            c.line(x-10,y+12,x-6,y+8,3,0x9D6D4C)
        case "d":
            c.circle(x,y,10,0x6CD6E0); c.line(x-6,y+1,x,y+7,2,0xD5FFFF)
        case ">", "<":
            for i in 0..<4 { let j = Double(i); c.rect(x-13+j*3,y+8-j*5,26-j*4,4,accent) }
        case "F":
            c.rect(x-12,y-8,24,13,0xAB895D); c.rect(x-9,y+6,5,7,0xAC794D); c.rect(x+5,y+6,5,7,0xAC794D)
            c.line(x-7,y-10,x+5,y-14,4,0xD6E1DD)
        case "^":
            for i in -1...1 { let dx = Double(i)*7; c.line(x+dx,y+7,x+dx+2,y-5,3,0xE9B398) }
        case "*", "o":
            c.circle(x,y+1,9,tile == "*" ? 0xFFC351 : 0xC6B8A7); c.rect(x-4,y-3,4,3,0xFFF0C4)
        case "f":
            c.circle(x,y,10,0xCB944F); c.line(x-5,y-2,x-2,y+2,2,0xF7D59C)
        default: break
        }
    }
    func actor(_ c: Canvas, _ p: Cell, _ kind: Character) {
        let x = 53 + Double(p.x)*42, y = 93 + Double(p.y)*42
        c.rect(x-11,y+12,22,3,0x111616)
        if self == .rogue {
            c.text(String(kind),x-10,y-17,26,kind == "@" ? 0xFFE1A4 : 0xE28A78); return
        }
        if kind == "@" {
            c.rect(x-7,y-10,14,13,0xF4CEAB); c.rect(x-9,y+4,18,11,accent); c.rect(x+3,y-5,2,2,0x292830)
            if self == .shiren {
                c.rect(x-15,y-11,30,4,0xE8B76D); c.rect(x-10,y-15,20,5,0xD4984E)
                c.rect(x-5,y-18,10,4,0xFAD08C); c.rect(x-8,y+4,16,4,0x587C93)
            } else {
                c.rect(x-10,y-13,19,7,stone); c.rect(x-8,y-16,13,5,accent)
                c.line(x+10,y+9,x+13,y-5,3,0xCBDADB)
            }
        } else {
            let boss = kind == "B", color: UInt32 = boss ? 0xB45581 : (kind == "g" ? 0x78B66E : 0xCC8B6E)
            c.circle(x,y+2,boss ? 14 : 10,color)
            c.rect(x-9,y-9,4,6,color); c.rect(x+6,y-9,4,6,color)
            c.rect(x-6,y,3,4,0xFFE06F); c.rect(x+4,y,3,4,0xFFE06F)
            if boss { c.line(x-9,y-9,x-13,y-15,4,0xEACCA3); c.line(x+9,y-9,x+13,y-15,4,0xEACCA3) }
        }
    }
    func panel(_ c: Canvas, _ rows: [(String,String)], note: String, help: String, outcome: Outcome) {
        for (i,r) in rows.prefix(6).enumerated() {
            let y = 106 + Double(i)*49
            c.text(r.0,698,y,12,0xA5B3A7); c.text(r.1,698,y+15,17,0xF4E9D2)
        }
        c.text(note,32,466,17,accent)
        c.text(outcome == .playing ? help : (outcome == .won ? "挑战完成 · 回车进入下一关 · R 重开" : "冒险结束 · 回车或 R 重开"),32,501,14,0xC0CDC7)
    }
}

private let towerMaps = [
    ["###############","#..k..#a...k..#","#.###.#.###.#.#","#.+...D.g...#.#","###.#####.###.#","#...d...#.D.B>#","#.#####.#.###.#","#..a..g...+...#","###############"],
    ["###############","#...k.#..d..+.#","#.###.D.###.#.#","#.a...#...g.#.#","###.#####.#.#D#","#.k...g...#.#B#","#.#####.###.#>#","#..+..a...d...#","###############"],
    ["###############","#..d..#a..k...#","###.#.D.###.#.#","#.k.#.#..g..#.#","#.###.#####.#D#","#...g...a...#B#","#.###.###.#.#>#","#.k.+...d.#...#","###############"]
]

private protocol DungeonSounds: ArcadeAudioSource {
    var pending: [ArcadeTone] { get set }
}

extension DungeonSounds {
    func cue(_ frequency: Double, _ duration: Double, _ voice: Int, _ volume: Double = 0.15) {
        if pending.count == 6 { pending.removeFirst() }
        pending.append(ArcadeTone(frequency, duration, volume, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let events = pending
        pending.removeAll(keepingCapacity: true)
        return events
    }
}

private final class TowerTrial: ArcadeGame, DungeonSounds {
    var pending: [ArcadeTone] = []
    var score = 0, outcome: Outcome = .playing
    let stage: Int
    var map: TileMap, hero = Cell(1,1), hp = 90, attack = 9, armor = 3, keys = 0, seals = 0
    var input = DungeonInput(), note = "拿钥匙开铜门。战斗前可查看预估损血。"
    init(_ level: Int) { stage = min(3,max(1,level)); map = TileMap(towerMaps[stage-1]) }
    var stateKey: String { "\(hero)-\(hp)-\(attack)-\(armor)-\(keys)-\(seals)-\(map.key)" }
    func cost(_ boss: Bool) -> Int? {
        let strike = attack - (boss ? 7 : 3)
        guard strike > 0 else { return nil }
        let life = boss ? 34 + 3*stage : 14 + 2*stage
        return max(0,(life-1)/strike) * max(0,(boss ? 14 : 8) + stage - armor)
    }
    func step(_ f: InputFrame) {
        if outcome != .playing {
            if f.pressed.contains(.action) {
                map = TileMap(towerMaps[stage-1]); hero = Cell(1,1); hp = 90; attack = 9; armor = 3
                keys = 0; seals = 0; score = 0; outcome = .playing; note = "塔门再启。"
            }
            return
        }
        guard let dir = input.direction(f, at: hero) else { return }
        let dest = hero + dir, tile = map[dest]
        switch tile {
        case "#": return
        case "D":
            guard keys > 0 else { note = "这道门需要一把铜钥匙。"; return }
            cue(146.8,0.12,2); keys -= 1; note = "铜门开启。"
        case "k": cue(880,0.09,0); keys += 1; note = "钥匙 +1"
        case "+": hp += 27; note = "红药恢复 27 点生命。"
        case "a": cue(587.3,0.15,1); attack += 3; note = "剑之纹章 · 永久攻击 +3"
        case "d": cue(698.5,0.15,1); armor += 2; note = "蓝宝石 · 永久防御 +2"
        case "g", "B":
            guard let loss = cost(tile == "B") else { note = "伤害无法穿透护甲。"; return }
            cue(tile == "B" ? 98 : 196,0.13,2); hp = max(0,hp-loss)
            if hp == 0 { outcome = .lost; note = "这场战斗损伤过重。"; return }
            if tile == "B" { seals += 1 }
            score += tile == "B" ? 100 : 20; note = "击破守卫 · 损失 \(loss) 生命"
        case ">":
            guard seals > 0 else { note = "楼梯封印需要击破紫角守卫。"; return }
            cue(1046.5,0.22,0); outcome = .won; score += hp; note = "通往塔顶的楼梯亮起。"
        default: break
        }
        hero = dest
        if tile != ">" { map[dest] = "." }
    }
    func draw(_ c: Canvas) {
        let art = Plate.tower
        art.frame(c,"魔塔","TOWER OF THE SORCERER",stage)
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y), t = map[p]; art.ground(c,p,t)
            if t == "B" || t == "g" { art.actor(c,p,t) } else { art.icon(c,p,t) }
        } }
        art.actor(c,hero,"@")
        art.panel(c,[("生命","\(hp) HP"),("永久属性","剑 \(attack)    盾 \(armor)"),("铜钥匙","\(keys)"),("普通守卫损血","\(cost(false) ?? 999) HP"),("紫角守卫损血","\(cost(true) ?? 999) HP"),("目标","夺印后登上石阶")],note:note,help:"方向键 / 点击相邻方向移动 · 触碰敌人即结算整场战斗",outcome:outcome)
    }
}

private struct Foe {
    var p: Cell
    let kind: Character
    var hp: Int
    var awake = false
    var stamp: String { "\(p.x),\(p.y),\(kind),\(hp),\(awake)" }
}

private let sewerMaps = [
    ["###############","#..p..#..g..s.#","#.###...###.#.#","#...g.#.....#.#","#.##.###.##.#.#","#..s.....p#...#","##.##.###.#.#.#","#..d....g...B>#","###############"],
    ["###############","#.p..g#..s...p#","#.##..#.###.#.#","#..s....#...#.#","##.###.##.###.#","#..d.#...g.#..#","#.##.#.###.#B.#","#...g...p....>#","###############"],
    ["###############","#...p.#..s....#","#.###.#.###.#.#","#.s...g..#..#.#","#.#.###..#g##.#","#.#...d#.#...p#","#.###..#..##.##","#...g..p....B>#","###############"]
]

private final class PixelTrial: ArcadeGame, DungeonSounds {
    var pending: [ArcadeTone] = []
    let stage: Int
    var map = TileMap(), hero = Cell(1,1), input = DungeonInput()
    var enemies: [Foe] = [], remembered: Set<Cell> = []
    var hp = 30, sword = 3, shield = 0, potions = 1, turns = 0, score = 0
    var outcome: Outcome = .playing, note = "探索潮湿的石廊，视野之外仍有响动。"
    init(_ level: Int) { stage = min(3,max(1,level)); reset() }
    func reset() {
        map = TileMap(sewerMaps[stage-1]); hero = Cell(1,1); enemies = []; remembered = []
        hp = 30; sword = 3; shield = 0; potions = 1; turns = 0; score = 0; outcome = .playing
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y), t = map[p]
            if t == "g" || t == "B" { enemies.append(Foe(p:p,kind:t,hp:t == "B" ? 10 + stage : 4 + stage)); map[p] = "." }
        } }
        reveal()
    }
    func reveal() {
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y)
            if map.sees(hero,p,radius:4) { remembered.insert(p) }
        } }
    }
    var stateKey: String { "\(hero)-\(hp)-\(sword)-\(shield)-\(potions)-\(map.key)-\(enemies.map(\.stamp))" }
    func step(_ f: InputFrame) {
        if outcome != .playing { if f.pressed.contains(.action) { reset() }; return }
        if f.pressed.contains(.action) {
            guard potions > 0, hp < 30 else { note = "药水留给受伤时饮用。"; return }
            cue(523.3,0.18,0); potions -= 1; hp = min(30,hp + 15); note = "饮下绯红药剂。"
        } else if f.pressed.contains(.alt) {
            note = "守住阵脚。"; if turns.isMultiple(of: 3) { hp = min(30,hp + 1) }
        } else if let d = input.direction(f,at:hero) {
            let q = hero + d, t = map[q]
            guard t != "#" else { return }
            if let i = enemies.firstIndex(where: { $0.p == q }) {
                cue(164.8,0.075,3); enemies[i].hp -= sword
                note = "斩击命中 · 伤害 \(sword)"
                if enemies[i].hp <= 0 { score += enemies[i].kind == "B" ? 100 : 20; enemies.remove(at:i) }
            } else {
                hero = q
                switch t {
                case "p": cue(659.3,0.08,0); potions += 1; note = "收起一瓶红药。"
                case "s": cue(392,0.12,1); sword += 2; note = "装备磨利的短剑，攻击 +2。"
                case "d": cue(311.1,0.12,1); shield += 2; note = "拾起龟壳盾，格挡 +2。"
                case ">":
                    if !enemies.contains(where: { $0.kind == "B" }) { score += hp; outcome = .won; note = "带着战利品逃出下水道。"; return }
                    note = "紫色守卫守护着水闸。"
                default: break
                }
                if t != ">" { map[q] = "." }; reveal()
            }
        } else { return }
        turns += 1
        for i in enemies.indices {
            let foe = enemies[i]
            if map.sees(foe.p,hero,radius:foe.kind == "B" ? 3 : 4) { enemies[i].awake = true }
            guard enemies[i].awake else { continue }
            if foe.p.distance(hero) == 1 {
                let damage = max(1,(foe.kind == "B" ? 5 : 2) + stage/2 - shield - (f.pressed.contains(.alt) ? 2 : 0))
                hp = max(0,hp-damage)
            } else if foe.kind == "B" || turns.isMultiple(of:2) {
                let occupied = Set(enemies.enumerated().compactMap { idx, e in idx == i ? nil : e.p })
                if let q = map.route(from:foe.p,to:hero,blocked:occupied), q != hero { enemies[i].p = q }
            }
        }
        if hp == 0 { outcome = .lost; note = "最后一支火把熄灭了。" }
    }
    func draw(_ c: Canvas) {
        let art = Plate.sewer; art.frame(c,"像素地牢","PIXEL DUNGEON  /  SEWERS",stage)
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y), visible = map.sees(hero,p,radius:4)
            guard remembered.contains(p) else { c.rect(32+Double(x)*42,72+Double(y)*42,42,42,0x101819); continue }
            art.ground(c,p,map[p],visible); if visible { art.icon(c,p,map[p]) }
        } }
        for e in enemies where map.sees(hero,e.p,radius:4) {
            art.actor(c,e.p,e.kind); let x = 39 + Double(e.p.x)*42, y = 74 + Double(e.p.y)*42
            c.rect(x,y,28,3,0x372829); c.rect(x,y,28*Double(e.hp)/Double(e.kind == "B" ? 10+stage : 4+stage),3,0xEC947F)
        }
        art.actor(c,hero,"@")
        art.panel(c,[("探险者生命","\(hp) / 30"),("装备","攻击 \(sword)   格挡 \(shield)"),("绯红药水","\(potions) 瓶"),("已测绘","\(remembered.count) 格"),("回合","\(turns)"),("任务","击败守卫并找到水闸")],note:note,help:"方向键移动或近战 · 主键喝药 · 副键防御等待一回合",outcome:outcome)
    }
}

private struct RogueDice {
    var state: UInt64
    mutating func roll(_ n: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 33) % UInt64(max(1,n)))
    }
}

private final class RogueTrial: ArcadeGame, DungeonSounds {
    var pending: [ArcadeTone] = []
    let stage: Int
    var map = TileMap(), hero = Cell(1,1), input = DungeonInput()
    var dice = RogueDice(state:1), enemies: [Foe] = [], seen: Set<Cell> = []
    var hp = 24, food = 74, depth = 1, turns = 0, score = 0, scrolls = 1
    var satchel: [Int] = [], known: Set<Int> = [], effects = [0,1,2], power = 3, hidden = 0
    var note = "你是 @。探索房间，找到通往深处的 >。", outcome: Outcome = .playing
    init(_ level: Int) { stage = min(3,max(1,level)); reset() }
    func reset() {
        depth = 1; hp = 24; food = 74; turns = 0; score = 0; scrolls = 1
        satchel = []; known = []; outcome = .playing; power = 3; hidden = 0
        dice = RogueDice(state:UInt64(stage * 157 + 29))
        effects = [0,1,2]; for i in 0..<2 { let j = i + dice.roll(3-i); effects.swapAt(i,j) }
        generate()
    }
    func generate() {
        map = TileMap(); seen = []; enemies = []
        var centers: [Cell] = []
        for row in 0..<2 { for col in 0..<3 {
            let x = 1 + 5*col + dice.roll(2), y = 1 + 4*row
            let w = min(14-x,2 + dice.roll(2)), h = 2 + dice.roll(2)
            for yy in y..<(y+h) { for xx in x..<(x+w) { map[Cell(xx,yy)] = "." } }
            centers.append(Cell(x+w/2,y+h/2))
        } }
        let order = [0,1,2,5,4,3]
        for i in 1..<order.count {
            let a = centers[order[i-1]], b = centers[order[i]]
            for x in min(a.x,b.x)...max(a.x,b.x) { map[Cell(x,a.y)] = "." }
            for y in min(a.y,b.y)...max(a.y,b.y) { map[Cell(b.x,y)] = "." }
        }
        let a = centers[1], b = centers[4]
        for y in min(a.y,b.y)...max(a.y,b.y) { map[Cell(a.x,y)] = "." }
        for x in min(a.x,b.x)...max(a.x,b.x) { map[Cell(x,b.y)] = "." }
        hero = centers[0]; map[centers[3]] = ">"
        map[centers[1]] = "f"; map[centers[2]] = "?"; map[centers[4]] = "*"; map[centers[5]] = "f"
        var floors: [Cell] = []
        for y in 1..<8 { for x in 1..<14 { let p = Cell(x,y); if p != hero, map[p] == "." { floors.append(p) } } }
        for item: Character in ["?","?","*","f","i"] {
            if !floors.isEmpty { let q = floors.remove(at:dice.roll(floors.count)); map[q] = item }
        }
        for i in 0..<(1+depth) {
            let distant = floors.filter { $0.distance(hero) >= 5 }
            guard !distant.isEmpty else { break }
            let p = distant[dice.roll(distant.count)]
            enemies.append(Foe(p:p,kind:i.isMultiple(of:2) ? "B" : "S",hp:3+stage+depth)); floors.removeAll { $0 == p }
        }
        reveal()
    }
    func reveal() {
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y); if map.sees(hero,p,radius:4) { seen.insert(p) }
        } }
    }
    var stateKey: String { "\(hero)-\(depth)-\(food)-\(hp)-\(map.key)-\(satchel)-\(known.sorted())-\(enemies.map(\.stamp))" }
    let labels = ["蓝釉","茶色","烟紫"], remedies = ["治疗","巨力","隐身"]
    func step(_ f: InputFrame) {
        if outcome != .playing { if f.pressed.contains(.action) { reset() }; return }
        if f.pressed.contains(.alt) {
            guard let vial = satchel.first, !known.contains(vial), scrolls > 0 else { note = "鉴定需要卷轴与未识别的药瓶。"; return }
            cue(740,0.12,1); known.insert(vial); scrolls -= 1; note = "\(labels[vial]) = \(remedies[effects[vial]])"
        } else if f.pressed.contains(.action) {
            guard !satchel.isEmpty else { note = "背包里没有药瓶。"; return }
            let vial = satchel.removeFirst(); cue(349.2,0.13,0); known.insert(vial)
            switch effects[vial] { case 0: hp = min(24,hp+12); case 1: power += 1; default: hidden = 9 }
            note = "\(labels[vial])药剂：\(remedies[effects[vial]])生效。"
        } else if let d = input.direction(f,at:hero) {
            let q = hero + d, t = map[q]; guard t != "#" else { return }
            if let index = enemies.firstIndex(where: { $0.p == q }) {
                cue(130.8,0.065,2); enemies[index].hp -= power + dice.roll(3)
                if enemies[index].hp <= 0 { enemies.remove(at:index); score += 15 }
            } else {
                hero = q
                switch t {
                case ">":
                    if depth >= stage + 1 { outcome = .won; score += 100; note = "你携护符重返地表。"; return }
                    cue(110,0.22,2); depth += 1; generate(); note = "穿入第 \(depth) 层，一张新的迷宫展开。"
                case "f": cue(233.1,0.055,3); food = min(99,food + 30); note = "吃下干粮，饱食度回升。"
                case "*": cue(932.3,0.09,0); score += 35; note = "沉甸甸的金币袋。"
                case "?": let v = dice.roll(3); satchel.append(v); note = "拾得\(labels[v])药瓶。"
                case "i": scrolls += 1; note = "读到一卷鉴定符文。"
                default: break
                }
                if t != ">" { map[q] = "." }; reveal()
            }
        } else { return }
        turns += 1; food = max(0,food-1)
        if food == 0 { hp -= 1 }
        if hidden > 0 { hidden -= 1 }
        else {
            for i in enemies.indices where enemies[i].p.distance(hero) <= 5 {
                let foe = enemies[i]
                if foe.p.distance(hero) == 1 { hp -= foe.kind == "S" ? 2 : 1 }
                else if (turns + i).isMultiple(of:foe.kind == "S" ? 2 : 3) {
                    let blocks = Set(enemies.enumerated().compactMap { idx,e in idx == i ? nil : e.p })
                    if let p = map.route(from:foe.p,to:hero,blocked:blocks), p != hero { enemies[i].p = p }
                }
            }
        }
        if hp <= 0 { hp = 0; outcome = .lost; note = food == 0 ? "饥饿终结了冒险。" : "护符仍在地底等待。" }
    }
    func draw(_ c: Canvas) {
        let art = Plate.rogue; art.frame(c,"盗贼","ROGUE  /  THE AMULET",stage)
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y); guard seen.contains(p) else { c.rect(32+Double(x)*42,72+Double(y)*42,42,42,0x090F0D); continue }
            let tile = map[p], visible = map.sees(hero,p,radius:4); art.ground(c,p,tile,visible)
            if visible, tile != ".", tile != "#" {
                let glyph: String
                switch tile { case "?": glyph = "!"; case "f": glyph = "%"; case "i": glyph = "?"; default: glyph = String(tile) }
                c.text(glyph,46+Double(x)*42,75+Double(y)*42,25,art.accent)
            }
        } }
        for e in enemies where map.sees(hero,e.p,radius:4) { art.actor(c,e.p,e.kind) }
        art.actor(c,hero,"@")
        let bottle = satchel.first.map { labels[$0] + (known.contains($0) ? " · " + remedies[effects[$0]] : " · 未鉴定") } ?? "空"
        art.panel(c,[("层数 / 目标","\(depth) / \(stage+1)"),("生命 / 饱食","\(hp) HP    \(food)"),("药瓶队首",bottle),("药瓶 / 鉴定卷","\(satchel.count) 瓶    \(scrolls) 卷"),("力量 / 隐身","\(power)    \(hidden) 回合"),("金钱与战利品","\(score)")],note:note,help:"方向键移动 · 主键喝队首药瓶 · 副键鉴定 · % 干粮   ! 药瓶   ? 卷轴",outcome:outcome)
    }
}

private let bambooMaps = [
    ["###############","#..o...#..s...#","#.###..#.#.##.#","#.s.g..t...o..#","#.###.###.##..#","#..F..#t..g...#","#.##..#.###.#.#","#...o..t...B.>#","###############"],
    ["###############","#..s#..o..#..>#","#...#.#.#.#B#.#","#.o.g.#.t...#.#","###.#.#.#.###.#","#F..#...#..o..#","#.#.###.#.###.#","#...s.g.t.t...#","###############"],
    ["###############","#.o..#..s...F.#","#.##.#.###..#.#","#..s.t..g.#...#","#.#.#.###.#.###","#...#.t.o..B.>#","#.###.##t.###.#","#..g...o...t..#","###############"]
]

private final class ShirenTrial: ArcadeGame, DungeonSounds {
    var pending: [ArcadeTone] = []
    let stage: Int
    var map = TileMap(), hero = Cell(1,1), facing = Cell.east, input = DungeonInput()
    var enemies: [Foe] = [], exposed: Set<Cell> = [], trail: [Cell] = []
    var hp = 34, rocks = 3, blade = 3, spare = 0, turn = 0, delay = 0, score = 0
    var note = "穿过竹林，带两把刀到锻台合成，或远投石弹。", outcome: Outcome = .playing
    init(_ level: Int) { stage = min(3,max(1,level)); reset() }
    func reset() {
        map = TileMap(bambooMaps[stage-1]); hero = Cell(1,1); facing = .east; enemies = []; exposed = []; trail = []
        hp = 34; rocks = 3; blade = 3; spare = 0; turn = 0; delay = 0; score = 0; outcome = .playing
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y), t = map[p]
            if t == "B" || t == "g" { enemies.append(Foe(p:p,kind:t,hp:t == "B" ? 15+stage : 5+stage)); map[p] = "." }
        } }
    }
    var stateKey: String { "\(hero)-\(facing)-\(hp)-\(rocks)-\(blade)-\(spare)-\(map.key)-\(exposed.count)-\(enemies.map(\.stamp))" }
    func hit(_ i: Int, damage: Int) {
        cue(155.6,0.085,2); enemies[i].hp -= damage; enemies[i].awake = true
        if enemies[i].hp <= 0 { score += enemies[i].kind == "B" ? 80 : 20; enemies.remove(at:i); note = "妖怪烟消云散。" }
        else { note = "命中妖怪 · \(damage) 伤害" }
    }
    func step(_ f: InputFrame) {
        if delay > 0 { delay -= 1 }
        if outcome != .playing { if f.pressed.contains(.action) { reset() }; return }
        let dir = input.direction(f,at:hero)
        if f.pressed.contains(.alt) || f.pressed.contains(.secondary) {
            if map[hero] == "F", spare > 0 {
                cue(784,0.2,1); blade += 3 * spare; spare = 0; note = "合成成功！刀刃得到永久强化。"
            } else {
                var found = 0
                for y in 0..<9 { for x in 0..<15 {
                    let p = Cell(x,y)
                    if map[p] == "t", p.distance(hero) <= 3, exposed.insert(p).inserted { found += 1 }
                } }
                note = found == 0 ? "竹杖探地，附近没有新的陷阱。" : "识破 \(found) 处陷阱，现可安全跨过。"
            }
        } else if f.pressed.contains(.action) || (dir != nil && f.held.contains(.action)) {
            if let dir { facing = dir }
            guard rocks > 0 else { note = "石袋已空。"; return }
            cue(440,0.065,3); rocks -= 1; trail = []; delay = 35; var p = hero + facing
            while map[p] != "#" {
                trail.append(p)
                if let i = enemies.firstIndex(where: { $0.p == p }) { hit(i,damage:6); break }
                let next = p + facing
                if map[next] == "#" { if map[p] == "." { map[p] = "r" }; note = "石弹落地，可以捡回。"; break }
                p = next
            }
        } else if let dir {
            facing = dir
            let q = hero + dir, tile = map[q]
            guard tile != "#" else { return }
            if let i = enemies.firstIndex(where: { $0.p == q }) { hit(i,damage:blade) }
            else {
                hero = q
                switch tile {
                case "s": spare += 1; note = "拾得旧刀 · 站上锻台按副键合成。"; map[q] = "."
                case "o","r": rocks += tile == "o" ? 3 : 1; note = "收入投石袋。"; map[q] = "."
                case "t":
                    if exposed.contains(q) { note = "你跨过了已标记的机关。" }
                    else { cue(82.4,0.16,3); hp -= 3+stage; note = "触发地刺！先探查可以拆解机关。" }
                    map[q] = "."
                case "F": note = "山间锻台 · 按副键合成备刀。"
                case ">":
                    if !enemies.contains(where: { $0.kind == "B" }) { outcome = .won; score += max(0,hp); note = "竹门开启，旅途仍在继续。"; return }
                    note = "出口被角鬼的妖气封住。"
                default: break
                }
            }
        } else { return }
        turn += 1
        for i in enemies.indices {
            let e = enemies[i]
            if map.sees(e.p,hero,radius:4) { enemies[i].awake = true }
            guard enemies[i].awake else { continue }
            if e.p.distance(hero) == 1 { hp -= e.kind == "B" ? 4+stage/2 : 2 }
            else if turn.isMultiple(of:2) {
                let blocks = Set(enemies.enumerated().compactMap { idx,foe in idx == i ? nil : foe.p })
                if let q = map.route(from:e.p,to:hero,blocked:blocks), q != hero { enemies[i].p = q }
            }
        }
        if hp <= 0 { hp = 0; outcome = .lost; note = "草笠落入竹影，再出发吧。" }
    }
    func draw(_ c: Canvas) {
        let art = Plate.shiren; art.frame(c,"不可思议迷宫","SHIREN  /  BAMBOO PASS",stage)
        for y in 0..<9 { for x in 0..<15 {
            let p = Cell(x,y), t = map[p]; art.ground(c,p,t)
            if t == "#" {
                let gx = 39 + 42*Double(x), gy = 76 + 42*Double(y)
                for i in 0..<3 { let offset = Double(i)*12; c.line(gx+offset,gy+30,gx+offset+3,gy,3,0x75815A); c.line(gx+offset,gy+15,gx+offset+4,gy+15,2,0xB2A26E) }
            } else if t == "t" { if exposed.contains(p) { art.icon(c,p,"^") } }
            else { art.icon(c,p,t == "r" ? "o" : t) }
        } }
        for e in enemies { art.actor(c,e.p,e.kind) }
        art.actor(c,hero,"@")
        let x = 53 + Double(hero.x)*42, y = 93 + Double(hero.y)*42
        c.circle(x+Double(facing.x)*15,y+Double(facing.y)*15,2.5,0xFADBAD)
        if delay > 0 { for (i,p) in trail.enumerated() {
            c.circle(53+Double(p.x)*42,93+Double(p.y)*42,i+1 == trail.count ? 5 : 2,0xFFEDBB,Double(delay)/35)
        } }
        art.panel(c,[("风来人","\(hp) / 34 HP"),("主刀 / 素材","锋利 \(blade)   备刀 \(spare)"),("投石袋","\(rocks) 枚"),("机关标记","\(exposed.count) 处"),("山路守卫","\(enemies.count) 只"),("行程","\(turn) 手")],note:note,help:"方向键移动 · 主键沿朝向掷石，可同按方向瞄准 · 副键探路 / 在锻台合成",outcome:outcome)
    }
}

enum P18A {
    static let games: [Cartridge] = [
        Cartridge("pack18-01","魔塔","Tower of the Sorcerer","地牢与角色扮演","方向键移动。先收集钥匙、剑与宝石，查看预估损血。打败紫角守卫后登上楼梯。",make:{ TowerTrial($0) },demo:{ frame in
            let b: Button = frame < 53 ? .right : .down
            return InputFrame(held:[b],pressed:frame == 0 || frame == 53 ? [b] : [])
        }),
        Cartridge("pack18-02","像素地牢","Pixel Dungeon","地牢与角色扮演","方向键探索迷雾与近战。主键喝药，副键格挡。夺取装备，击败水闸守卫。",make:{ PixelTrial($0) },demo:{ frame in
            let b: Button = frame < 70 ? .right : .down
            return InputFrame(held:[b],pressed:frame == 0 || frame == 70 ? [b] : [])
        }),
        Cartridge("pack18-03","盗贼","Rogue","地牢与角色扮演","探索生成的地下层，以食物维持体力。主键喝药，副键用卷轴鉴定。经楼梯取回护符。",make:{ RogueTrial($0) },demo:{ frame in
            let route: [Button] = [.left,.right,.right,.right,.up,.down,.down,.right]
            let b = route[min(7,max(0,frame)/15)]
            return InputFrame(held:[b],pressed:frame.isMultiple(of:15) ? [b] : [])
        }),
        Cartridge("pack18-04","不可思议迷宫","Shiren the Wanderer","地牢与角色扮演","撞击近战，主键投石。副键探查陷阱，站上锻台可合成备刀。击败角鬼后离开。",make:{ ShirenTrial($0) },demo:{ frame in
            if frame == 75 { return InputFrame(pressed:[.action]) }
            return InputFrame(held:frame < 68 ? [.right] : [.down])
        })
    ]
}
