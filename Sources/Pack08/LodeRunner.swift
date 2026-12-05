import Foundation
import OldGamesArcadeCore

let cartridge04 = Cartridge("pack08-04", "淘金者", "Lode Runner", "迷宫街机",
    "方向键攀梯、沿绳移动，主键向前挖坑，副键向后挖坑。收齐黄金后爬到发光的逃生口。",
    make: { GoldVault($0) }, demo: { frame in
        InputFrame(held: frame < 66 ? [.right] : [], pressed: frame == 66 ? [.action] : [])
    })

private final class GoldVault: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    private struct Guard {
        var cell: Int
        var stuck = 0
    }
    private let width = 24
    private let tier: Int
    private var brick = Set<Int>(), ladder = Set<Int>(), rope = Set<Int>()
    private var bars = Set<Int>(), holes: [Int: Int] = [:]
    private var guards: [Guard] = []
    private var runner = 0, facing = 1, tick = 0, cooldown = 0
    private var lives = 3, grace = 0, mined = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    private var exitColumn: Int { tier == 2 ? 2 : 21 }
    var stateKey: String { "\(runner):\(bars.sorted()):\(holes.keys.sorted()):\(guards.map(\.cell)):\(lives):\(outcome)" }

    init(_ level: Int) { tier = min(3, max(1, level)); setup() }

    private func setup() {
        notes.removeAll(keepingCapacity: true)
        brick = []; ladder = []; rope = []; bars = []; holes = [:]; guards = []
        runner = 11 * width + 2; facing = 1; tick = 0; cooldown = 0
        lives = 3; grace = 120; mined = 0; score = 0; outcome = .playing
        for y in [3,6,9,12] {
            for x in 0..<width { brick.insert(y * width + x) }
        }
        for floor in 0..<3 {
            let y = 2 + floor * 3
            let a = 2 + (floor * 4 + tier * 2) % 9
            let b = 16 + (floor + tier * 2) % 6
            for x in [a,b] {
                for h in y...y+3 {
                    ladder.insert(h * width + x); brick.remove(h * width + x)
                }
            }
            let gap = 9 + (floor + tier) % 5
            for x in gap...gap+tier {
                if !ladder.contains((y+1)*width+x) { brick.remove((y+1)*width+x) }
            }
            for x in gap-1...min(width-1,gap+tier+1) { rope.insert(y * width + x) }
            for x in [1 + (tier+floor)%3, 11+floor, 21-floor] { bars.insert(y * width+x) }
        }
        for x in [5, 15+min(3,tier)] { bars.insert(11*width+x) }
        guards = [Guard(cell: 2*width+16), Guard(cell: 8*width+22)]
        if tier > 1 { guards.append(Guard(cell: 5*width+9)) }
        if tier > 2 { guards.append(Guard(cell: 11*width+21)) }
    }
    private func solid(_ cell: Int) -> Bool { brick.contains(cell) && holes[cell] == nil }
    private func moves(_ cell: Int) -> [Int] {
        let x = cell % width, y = cell / width, below = cell + width
        let onLadder = ladder.contains(cell)
        if y < 12 && !solid(below) && !onLadder && !ladder.contains(below) && !rope.contains(cell) { return [below] }
        var options: [Int] = []
        if onLadder && y > 0 && !solid(cell-width) { options.append(cell-width) }
        if y < 12 && !solid(below) { options.append(below) }
        if x > 0 && !solid(cell-1) { options.append(cell-1) }
        if x < width-1 && !solid(cell+1) { options.append(cell+1) }
        return options
    }
    private func chase(_ start: Int) -> Int {
        var queue: [(Int,Int)] = moves(start).map { ($0,$0) }, seen = Set([start]), index = 0
        while index < queue.count {
            let (cell, first) = queue[index]; index += 1
            if cell == runner { return first }
            guard seen.insert(cell).inserted else { continue }
            for candidate in moves(cell) where !seen.contains(candidate) { queue.append((candidate,first)) }
        }
        return start
    }
    private func loseLife() {
        lives -= 1; tone(lives == 0 ? 82 : 158,0.27,2)
        if lives <= 0 { outcome = .lost; return }
        runner = 11 * width + 2; grace = 200
        for i in guards.indices { guards[i] = Guard(cell: (2 + 3 * (i % 3))*width + 20) }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { setup() }; return }
        tick += 1; grace = max(0, grace-1); cooldown = max(0, cooldown-1)
        for cell in Array(holes.keys) {
            let ttl = (holes[cell] ?? 0) - 1
            if ttl <= 0 {
                holes.removeValue(forKey: cell)
                if runner == cell { loseLife() }
                for i in guards.indices where guards[i].cell == cell {
                    guards[i] = Guard(cell: 2*width+20); score += 45
                }
            } else { holes[cell] = ttl }
        }
        if input.held.contains(.right) { facing = 1 } else if input.held.contains(.left) { facing = -1 }
        if input.pressed.contains(.action) || input.pressed.contains(.alt) {
            let dx = input.pressed.contains(.alt) ? -facing : facing
            let adjacent = runner + dx, target = adjacent + width
            if (0..<width).contains(runner % width + dx) && runner / width < 12 &&
                !solid(adjacent) && solid(target) && !ladder.contains(adjacent) {
                holes[target] = 450; tone(104,0.12,2)
            }
        }
        if cooldown == 0 {
            let options = moves(runner)
            let key = input.held.union(input.pressed)
            var dest = runner
            if options == [runner+width] { dest = runner+width }
            else if key.contains(.up) { dest -= width }
            else if key.contains(.down) { dest += width }
            else if key.contains(.left) { dest -= 1 }
            else if key.contains(.right) { dest += 1 }
            if options.contains(dest) { runner = dest; cooldown = 12 }
        }
        if bars.remove(runner) != nil {
            mined += 1; score += 100; tone(650+Double(mined%4)*90,0.09)
            if bars.isEmpty { for y in 0...2 { ladder.insert(y*width+exitColumn) } }
        }
        if bars.isEmpty && runner == exitColumn { outcome = .won; tone(998,0.32); score += lives * 150; return }
        if tick % (31 - tier * 3) == 0 {
            for i in guards.indices {
                if guards[i].stuck > 0 {
                    guards[i].stuck -= 1
                    if guards[i].stuck == 0 { guards[i].cell = max(0,guards[i].cell-width) }
                    continue
                }
                let next = chase(guards[i].cell)
                if !guards.indices.contains(where: { $0 != i && guards[$0].cell == next }) {
                    guards[i].cell = next
                    if holes[next] != nil { guards[i].stuck = 13; tone(178,0.12,1) }
                }
            }
        }
        if grace == 0 && guards.contains(where: { $0.cell == runner && $0.stuck == 0 }) { loseLife() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101523); c.rect(72,55,816,441,0x293248)
        c.rect(96,64,768,416,0x111827)
        for y in 0..<13 { for x in 0..<width {
            let p = y * width + x, sx = 96+Double(32*x), sy = 64+Double(32*y)
            if solid(p) {
                c.rect(sx+1,sy+1,30,30,0x8d493d); c.rect(sx+1,sy+2,30,3,0xcd7850)
                c.rect(sx+1,sy+14,30,2,0x422e34); c.rect(sx+14,sy+1,2,13,0x51333a)
                c.rect(sx+5,sy+16,2,14,0x57333a)
            } else if let ttl = holes[p], ttl < 100 {
                c.rect(sx+2,sy+26,28,5,0x98583e)
            }
            if rope.contains(p) {
                c.line(sx,sy+7,sx+32,sy+7,3,0xc49969)
                c.line(sx+7,sy+5,sx+11,sy+10,2,0xe9c98b)
            }
            if ladder.contains(p) {
                let col: UInt32 = bars.isEmpty && x == exitColumn && y < 3 ? 0x9cffbc : 0x6cc7bb
                c.rect(sx+7,sy,3,32,col); c.rect(sx+22,sy,3,32,col)
                for k in [5,17,29] { c.rect(sx+9,sy+Double(k),15,2,col) }
            }
            if bars.contains(p) {
                c.rect(sx+4,sy+23,23,5,0xbd752b); c.rect(sx+6,sy+19,19,6,0xffc74f)
                c.rect(sx+12,sy+13,11,7,0xffe88e); c.rect(sx+13,sy+14,7,2,0xffffc6)
            }
        }}
        func actor(_ cell: Int, _ isPlayer: Bool) {
            let x = 112 + Double(cell%width*32), y = 80 + Double(cell/width*32)
            let coat: UInt32 = isPlayer ? 0x56bcea : 0xe05250
            let stride = Double((cell%2)*4)
            c.rect(x-7,y-4,14,13,coat); c.rect(x-6,y-13,12,10,0xffcd91)
            c.rect(x-8,y-14,16,4,isPlayer ? 0xecba4d : 0x777687)
            c.rect(x+2,y-10,4,3,0x252e41); c.line(x-3,y+8,x-6-stride,y+14,4,0xa5b8c8)
            c.line(x+3,y+8,x+7+stride,y+14,4,0xa5b8c8)
        }
        for g in guards { actor(g.cell,false) }
        if grace == 0 || (tick/10)%2 == 0 { actor(runner,true) }
        c.text("淘金者  /  LODE RUNNER",76,14,24,0xffce75)
        c.text("GOLD  \(mined) / \(mined+bars.count)      LIFE  \(lives)      VAULT  0\(tier)",495,22,16,0xc0d9df)
        let hint = outcome == .playing ? (bars.isEmpty ? "黄金已全数取回 · 攀上绿色出口梯" : "沿梯绳收金条 · 主键向前挖，副键向后挖") : (outcome == .won ? "逃出金库！  R 重开" : "被守卫截获  ·  R 重开")
        c.text(hint,98,501,16,0xe1e7eb)
    }
}
