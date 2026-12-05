import Foundation
import OldGamesArcadeCore

private struct Square14: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func offset(_ dx: Int, _ dy: Int) -> Self { Self(x + dx, y + dy) }
}

private func tier14(_ level: Int) -> Int { min(3, max(1, level)) }
private func key14(_ input: InputFrame) -> Square14? {
    if input.pressed.contains(.left) { return Square14(-1, 0) }
    if input.pressed.contains(.right) { return Square14(1, 0) }
    if input.pressed.contains(.up) { return Square14(0, -1) }
    if input.pressed.contains(.down) { return Square14(0, 1) }
    return nil
}

private func gridPoint14(_ input: InputFrame, _ x: Double, _ y: Double, _ pitch: Double,
                         _ width: Int, _ height: Int) -> Square14? {
    let i = (input.x-x)/pitch, j = (input.y-y)/pitch
    guard i >= 0, i < Double(width), j >= 0, j < Double(height) else { return nil }
    return Square14(Int(i), Int(j))
}

private class Chip14: ArcadeAudioSource {
    private var tones = [ArcadeTone]()
    func tone(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        if tones.count >= 8 { tones.removeFirst() }
        tones.append(ArcadeTone(frequency, duration, volume, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let batch = tones
        tones.removeAll(keepingCapacity: true)
        return batch
    }
}

private struct Seed14 {
    var bits: UInt32
    mutating func pick(_ n: Int) -> Int {
        bits = bits &* 1664525 &+ 1013904223
        return Int(bits >> 8) % max(n, 1)
    }
}

enum SliderGames {
    static let all: [Cartridge] = [
        Cartridge("pack14-01", "俄罗斯方块", "Tetris", "方块拼图",
            "左右移动，上旋转，下加速，动作键硬降，辅助键暂存。消除指定行数。",
            make: { Blocks14($0) }, demo: { tick in
                let keys: [Int:Button] = [4:.left, 13:.up, 20:.action, 35:.alt, 44:.right, 60:.action, 78:.right, 96:.action]
                guard let key = keys[tick] else { return InputFrame() }
                return InputFrame(held:[key],pressed:[key])
            }),
        Cartridge("pack14-02", "推箱子", "Sokoban", "方块拼图",
            "用方向键行走，把木箱推上所有铜环。箱子只能推，辅助键撤回一步。",
            make: { Warehouse14($0) }, demo: { tick in
                let keys: [Int:Button] = [4:.right,20:.down,36:.right,54:.up]
                guard let key = keys[tick] else { return InputFrame() }
                return InputFrame(held:[key],pressed:[key])
            }),
        Cartridge("pack14-03", "华容道", "Klotski", "方块拼图",
            "点棋子或按动作键轮选，方向键滑动。让曹操到达底部中央的出口。辅助键撤步。",
            make: { Pass14($0) }, demo: { tick in
                if tick == 5 { return InputFrame(pressed:[.click], x:377, y:426) }
                if tick == 22 { return InputFrame(pressed:[.left]) }
                if tick == 34 { return InputFrame(pressed:[.click], x:451, y:426) }
                if tick == 58 { return InputFrame(pressed:[.right]) }
                return InputFrame()
            }),
        Cartridge("pack14-04", "数字华容道", "Fifteen Puzzle", "方块拼图",
            "点击空位旁的数字，或用方向键移动空位。将 1 到 15 按行排好。",
            make: { Enamel14($0) }, demo: { tick in
                if tick == 8 { return InputFrame(pressed:[.left]) }
                if tick == 33 { return InputFrame(pressed:[.up]) }
                return InputFrame()
            })
    ]
}

private final class Blocks14: Chip14, ArcadeGame {
    let level: Int
    let shapes = [
        [Square14(-1,0),Square14(0,0),Square14(1,0),Square14(2,0)],
        [Square14(0,0),Square14(1,0),Square14(0,1),Square14(1,1)],
        [Square14(-1,0),Square14(0,0),Square14(1,0),Square14(0,-1)],
        [Square14(-1,0),Square14(0,0),Square14(0,-1),Square14(1,-1)],
        [Square14(-1,-1),Square14(0,-1),Square14(0,0),Square14(1,0)],
        [Square14(-1,-1),Square14(-1,0),Square14(0,0),Square14(1,0)],
        [Square14(1,-1),Square14(-1,0),Square14(0,0),Square14(1,0)]
    ]
    let inks: [UInt32] = [0x46dbe1,0xf5cf58,0xb995fa,0x76d890,0xf57785,0x709ceb,0xf6a36b]
    var grid = Array(repeating: -1, count: 200)
    var bag = [Int](), held: Int?, canHold = true
    var kind = 0, turn = 0, x = 4, y = 1, lines = 0, timer = 0, lateral = 0, lock = 0, score = 0
    var outcome: Outcome = .playing
    var rng = Seed14(bits: 0)
    init(_ level: Int) { self.level = tier14(level); super.init(); reset() }
    var goal: Int { 3 + level * 2 }
    func reset() {
        grid = Array(repeating: -1,count:200); bag = []; held = nil; canHold = true
        rng = Seed14(bits:UInt32(763 + level)); lines = 0; score = 0; outcome = .playing
        if level > 1 {
            for r in (20-level)..<20 {
                let hole = (r * 3 + level) % 8
                for col in 0..<10 where col != hole && col != hole+1 { grid[r*10+col] = (r+col)%7 }
            }
        }
        spawn(pop())
    }
    func refill() {
        var batch = Array(0..<7)
        for i in (1...6).reversed() { let j = rng.pick(i+1); batch.swapAt(i,j) }
        bag += batch
    }
    func pop() -> Int {
        if bag.count < 2 { refill() }
        return bag.removeFirst()
    }
    func spawn(_ piece: Int) {
        kind = piece; x = 4; y = 1; turn = 0; timer = 0; lock = 0; lateral = 0
        if !fits(x,y,turn) { outcome = .lost; tone(82,0.3,0.16,2) }
    }
    func cells(_ col: Int,_ row: Int,_ angle: Int) -> [Square14] {
        shapes[kind].map { p in
            var a = p
            if kind != 1 { for _ in 0..<angle { a = Square14(-a.y,a.x) } }
            return a.offset(col,row)
        }
    }
    func fits(_ col: Int,_ row: Int,_ angle: Int) -> Bool {
        cells(col,row,angle).allSatisfy { p in
            p.x >= 0 && p.x < 10 && p.y >= 0 && p.y < 20 && grid[p.y*10+p.x] < 0
        }
    }
    func land() {
        guard fits(x,y,turn) else { outcome = .lost; return }
        for p in cells(x,y,turn) { grid[p.y*10+p.x] = kind }
        var surviving = [Int]()
        for r in 0..<20 {
            let row = grid[(r*10)..<(r*10+10)]
            if row.contains(-1) { surviving.append(contentsOf: row) }
        }
        let count = (200-surviving.count)/10
        tone(count == 0 ? 109 : 320+Double(count)*121, count == 0 ? 0.045 : 0.17, 0.15, 1)
        lines += count; score += 10 + [0,100,300,500,800][min(4,count)] * level
        grid = Array(repeating:-1,count:count*10) + surviving
        if lines >= goal { outcome = .won; return }
        canHold = true; spawn(pop())
    }
    var stateKey: String { "\(grid)|\(kind),\(x),\(y),\(turn)|\(held ?? -1)|\(bag)|\(lines)" }
    func step(_ input: InputFrame) {
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if input.pressed.contains(.alt), canHold {
            let old = held; held = kind; canHold = false; tone(277,0.06,0.12,1); spawn(old ?? pop()); return
        }
        let dir = (input.held.contains(.right) || input.pressed.contains(.right) ? 1 : 0)
                - (input.held.contains(.left) || input.pressed.contains(.left) ? 1 : 0)
        if dir == 0 { lateral = 0 } else {
            if lateral == 0 || input.pressed.contains(.left) || input.pressed.contains(.right) {
                if fits(x+dir,y,turn) { x += dir }
            }
            lateral = (lateral+1)%12
        }
        if input.pressed.contains(.up) {
            let next = (turn+1)%4
            for shift in [0,-1,1,-2,2] where fits(x+shift,y,next) { x += shift; turn = next; tone(554,0.032,0.1,0); break }
        }
        if input.pressed.contains(.action) {
            while fits(x,y+1,turn) { y += 1; score += 2 }
            land(); return
        }
        timer += 1
        if timer >= (input.held.contains(.down) ? 3 : max(14,85-level*13-lines*2)) {
            timer = 0; if fits(x,y+1,turn) { y += 1 }
        }
        if fits(x,y+1,turn) { lock = 0 } else { lock += 1; if lock >= 30 { land() } }
    }
    func block(_ c: Canvas,_ a: Double,_ b: Double,_ size: Double,_ k: Int) {
        c.rect(a+1,b+1,size-2,size-2,inks[k])
        c.rect(a+3,b+3,size-6,2,0xffffff,0.58)
        c.rect(a+size-5,b+5,2,size-9,0x081629,0.35)
        c.rect(a+3,b+size-5,size-6,2,0x081629,0.42)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x111929)
        for n in 0..<12 { let px = Double(n)*91; c.line(px,0,px-130,540,1,0x24334b) }
        c.text("七 形 研 究 所",56,67,19,0x83d8dc)
        c.text("TETRIS",52,95,45,0xf3fafc)
        c.text("LINE CLEAR",57,207,14,0x82a5b6)
        c.text("\(lines) / \(goal)",53,223,39,0xedf7fc)
        c.text("SCORE   \(score)",56,297,19,0x93ced8)
        c.rect(327,22,242,496,0x263b52)
        c.rect(333,28,230,483,0x0b1220)
        let ox = 333.0, oy = 36.0, s = 23.0
        for row in 0..<20 { for col in 0..<10 {
            let a = ox+Double(col)*s, b = oy+Double(row)*s
            c.rect(a,b,22,22,0x121e2e)
            let k = grid[row*10+col]
            if k >= 0 { block(c,a,b,s,k) }
        }}
        if outcome == .playing {
            var drop = y
            while fits(x,drop+1,turn) { drop += 1 }
            for p in cells(x,drop,turn) {
                let a = ox+Double(p.x)*s, b = oy+Double(p.y)*s
                c.rect(a+2,b+2,19,19,inks[kind],0.45); c.rect(a+4,b+4,15,15,0x172536)
            }
            for p in cells(x,y,turn) { block(c,ox+Double(p.x)*s,oy+Double(p.y)*s,s,kind) }
        }
        for (i,piece) in [bag.first,held].enumerated() {
            let b = 70.0+Double(i)*138
            c.rect(622,b,245,105,0x203044)
            c.text(i == 0 ? "NEXT   /   下一个" : "HOLD   /   暂存",637,b+8,14,0xb5d4df)
            if let k = piece { for p in shapes[k] {
                block(c,716+Double(p.x)*19,b+61+Double(p.y)*19,19,k)
            }}
        }
        c.text("← →   移动       ↑   旋转",619,370,17,0xc6d6e1)
        c.text("动作   硬降      辅助   暂存",619,408,17,0xc6d6e1)
    }
}

private final class Warehouse14: Chip14, ArcadeGame {
    let level: Int
    var walls = Set<Square14>(), docks = Set<Square14>(), crates = Set<Square14>()
    var man = Square14(0,0), width = 0, height = 0, moves = 0, pushes = 0, pace = 0
    var history = [(Square14, Set<Square14>, Int)]()
    var outcome: Outcome = .playing
    init(_ level: Int) { self.level = tier14(level); super.init(); reset() }
    func reset() {
        let maps = [
            ["#########", "#   . . #", "# @$    #", "#     $ #", "#       #", "#########"],
            ["##########", "#  .   . #", "#  $ # $ #", "#    #   #", "# @ $    #", "#  #   . #", "#        #", "##########"],
            ["###########", "# .    .  #", "# $ ##    #", "#   ## $  #", "#   @     #", "# . $ # $ #", "#     # . #", "#         #", "###########"]
        ]
        walls = []; docks = []; crates = []; history = []; moves = 0; pushes = 0; pace = 0; outcome = .playing
        let map = maps[level-1]
        width = map.first?.count ?? 0; height = map.count
        for (y,row) in map.enumerated() { for (x,ch) in row.enumerated() {
            let p = Square14(x,y)
            switch ch {
            case "#": walls.insert(p)
            case ".": docks.insert(p)
            case "$": crates.insert(p)
            case "@": man = p
            default: break
            }
        }}
    }
    var filled: Int { crates.intersection(docks).count }
    var score: Int { filled*250 + (outcome == .won ? max(0,500-moves) : 0) }
    var stateKey: String { "\(man.x),\(man.y)|\(crates.map { $0.x+$0.y*width }.sorted())|\(moves)" }
    func open(_ p: Square14) -> Bool {
        p.x >= 0 && p.y >= 0 && p.x < width && p.y < height && !walls.contains(p)
    }
    func step(_ input: InputFrame) {
        if input.pressed.contains(.alt), let old = history.popLast() {
            man = old.0; crates = old.1; pushes = old.2; moves -= 1; outcome = .playing; return
        }
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        pace = max(0,pace-1)
        var dir = key14(input)
        if dir == nil, pace == 0 { dir = key14(InputFrame(pressed:input.held)) }
        guard let d = dir else { return }
        pace = 15
        let next = man.offset(d.x,d.y), beyond = next.offset(d.x,d.y)
        guard open(next), !crates.contains(next) || (open(beyond) && !crates.contains(beyond)) else { return }
        history.append((man,crates,pushes)); if history.count > 512 { history.removeFirst() }
        if crates.remove(next) != nil {
            crates.insert(beyond); pushes += 1
            tone(docks.contains(beyond) ? 528 : 137, docks.contains(beyond) ? 0.13 : 0.055,0.13,2)
            if !docks.contains(beyond),
               (!open(beyond.offset(-1,0)) || !open(beyond.offset(1,0))),
               (!open(beyond.offset(0,-1)) || !open(beyond.offset(0,1))) { outcome = .lost }
        } else { tone(96,0.025,0.055,2) }
        man = next; moves += 1
        if filled == docks.count { outcome = .won; tone(792,0.20,0.13,0) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x182b2c); c.rect(0,0,960,53,0x243e3d)
        c.text("港 区 货 运    /    仓库 \(level)",31,13,21,0xffe3aa)
        let s = min(58.0,min(602.0/Double(width),436.0/Double(height)))
        let ox = 29+(602-Double(width)*s)/2, oy = 63+(450-Double(height)*s)/2
        c.rect(ox-5,oy-5,Double(width)*s+10,Double(height)*s+10,0x0b1519)
        for row in 0..<height { for col in 0..<width {
            let p = Square14(col,row), x = ox+Double(col)*s, y = oy+Double(row)*s
            if walls.contains(p) {
                c.rect(x,y,s,s,0x445557)
                for n in 0..<3 {
                    c.line(x,y+Double(n)*s/3,x+s,y+Double(n)*s/3,2,0x27383c)
                    let join = x+(n%2 == 0 ? 0.27 : 0.74)*s
                    c.line(join,y+Double(n)*s/3,join,y+Double(n+1)*s/3,2,0x27383c)
                }
            } else {
                c.rect(x,y,s-1,s-1,(row+col)%2 == 0 ? 0x4b6a64 : 0x48655f)
                c.circle(x+4,y+4,1.2,0x78958a)
            }
            if docks.contains(p) {
                c.circle(x+s/2,y+s/2,s*0.33,0xe3bb6e); c.circle(x+s/2,y+s/2,s*0.24,0x43645b)
                c.line(x+s*0.33,y+s/2,x+s*0.67,y+s/2,2,0xe3bb6e)
            }
            if crates.contains(p) {
                c.rect(x+3,y+5,s-5,s-6,0x2b2821)
                c.rect(x+3,y+3,s-7,s-8,docks.contains(p) ? 0xa7b887 : 0xbd8853)
                c.rect(x+7,y+7,s-15,s-16,0x805737)
                c.line(x+8,y+s-9,x+s-10,y+9,4,0xcd9b65)
                c.circle(x+7,y+7,1.4,0x442c25); c.circle(x+s-9,y+s-10,1.4,0x442c25)
            }
            if p == man {
                c.circle(x+s*0.52,y+s*0.64,s*0.29,0x24393c)
                c.circle(x+s/2,y+s*0.51,s*0.23,0xe7a67a)
                c.circle(x+s/2,y+s*0.37,s*0.22,0xf4c248)
                c.rect(x+s*0.23,y+s*0.41,s*0.55,s*0.08,0xe6a439)
                c.circle(x+s*0.59,y+s*0.53,s*0.031,0x382821)
            }
        }}
        c.rect(656,85,267,349,0xe5d5af)
        for i in 0..<10 { c.circle(670+Double(i)*25,98,3,0x786e56) }
        c.text("CARGO MANIFEST",677,120,22,0x594d38)
        c.line(677,159,898,159,1,0x9d8a68)
        c.text("货位签收",678,177,18,0x6a644c); c.text("\(filled) / \(docks.count)",677,202,39,0x334c41)
        c.text("步数    \(moves)",680,278,18,0x544f3d); c.text("推箱    \(pushes)",680,310,18,0x544f3d)
        c.text("辅助键可撤回上一步",678,380,16,0x6a644c)
    }
}

private struct Resign14 {
    var armed = false
    mutating func handle(_ input: InputFrame, outcome: inout Outcome) -> Bool {
        guard outcome == .playing, !input.pressed.isEmpty else { return false }
        let hit = input.pressed.contains(.click) && input.x >= 692 && input.x < 930 && input.y >= 472 && input.y < 512
        guard hit else { armed = false; return false }
        if armed { outcome = .lost }
        armed.toggle()
        return true
    }
    func draw(_ c: Canvas) {
        c.rect(692,472,238,40,armed ? 0x903f37 : 0x46483f)
        c.text(armed ? "再次点击确认认负" : "认负并结束本关",710,480,17,0xffebc5)
    }
}

private final class Pass14: Chip14, ArcadeGame {
    let level: Int
    let widths = [2,1,1,1,1,2,1,1,1,1], heights = [2,2,2,2,2,1,1,1,1,1]
    let names = ["曹操","张飞","赵云","黄忠","马超","关羽","兵","兵","兵","兵"]
    var pieces = [Int](), selected = 0, moves = 0, history = [([Int],Int)]()
    var resignation = Resign14()
    var outcome: Outcome = .playing
    init(_ level: Int) { self.level = tier14(level); super.init(); reset() }
    func reset() {
        resignation = Resign14()
        let maps = [
            [9,0,3,8,11,1,5,6,17,18],
            [4,12,10,13,7,0,2,3,15,18],
            [1,0,3,8,11,9,13,14,16,19]
        ]
        pieces = maps[level-1]; selected = 0; moves = 0; history = []; outcome = .playing
    }
    var score: Int { outcome == .won ? max(100,2000-moves*3) : 30*(pieces[0]/4) }
    var stateKey: String { "\(pieces)|\(selected)|\(moves)" }
    func occupies(_ k: Int,_ x: Int,_ y: Int) -> Bool {
        let a = pieces[k]%4, b = pieces[k]/4
        return x >= a && x < a+widths[k] && y >= b && y < b+heights[k]
    }
    func slide(_ d: Square14) {
        let x = pieces[selected]%4+d.x, y = pieces[selected]/4+d.y
        guard x >= 0, y >= 0, x+widths[selected] <= 4, y+heights[selected] <= 5 else { return }
        for a in x..<(x+widths[selected]) { for b in y..<(y+heights[selected]) {
            if pieces.indices.contains(where:{ $0 != selected && occupies($0,a,b) }) { return }
        }}
        history.append((pieces,selected)); if history.count > 512 { history.removeFirst() }
        pieces[selected] = 4*y+x; moves += 1
        tone(selected == 0 ? 165 : (selected < 6 ? 220 : 330),0.07,0.12,2)
        if pieces[0] == 13 { outcome = .won; tone(660,0.22,0.14,0) }
    }
    func step(_ input: InputFrame) {
        if resignation.handle(input, outcome: &outcome) {
            if outcome == .lost { tone(146,0.2,0.12,1) }
            return
        }
        if input.pressed.contains(.alt), let old = history.popLast() {
            pieces = old.0; selected = old.1; moves -= 1; outcome = .playing; return
        }
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if input.pressed.contains(.action) { selected = (selected+1)%pieces.count }
        if input.pressed.contains(.click), let p = gridPoint14(input,276,62,76,4,5) {
            if let k = pieces.indices.first(where:{ occupies($0,p.x,p.y) }) { selected = k }
            else {
                let x = pieces[selected]%4, y = pieces[selected]/4
                if (y..<(y+heights[selected])).contains(p.y) && p.x == x-1 { slide(Square14(-1,0)) }
                else if (y..<(y+heights[selected])).contains(p.y) && p.x == x+widths[selected] { slide(Square14(1,0)) }
                else if (x..<(x+widths[selected])).contains(p.x) && p.y == y-1 { slide(Square14(0,-1)) }
                else if (x..<(x+widths[selected])).contains(p.x) && p.y == y+heights[selected] { slide(Square14(0,1)) }
            }
        }
        if let d = key14(input) { slide(d) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x241d23)
        for i in 0..<16 { c.line(0,Double(i)*38,960,Double(i)*38,1,0x332a2b) }
        c.text("赤 壁",52,79,30,0xe9d4a1)
        c.text("HUA RONG",52,127,19,0xb6a17a)
        c.line(54,164,188,164,2,0xa67c46)
        c.text("华",69,229,44,0xcdad75); c.text("容",69,290,44,0xcdad75); c.text("道",69,351,44,0xcdad75)
        c.rect(261,47,334,410,0x826344); c.rect(269,55,318,394,0x543d2a)
        c.rect(276,62,304,380,0x302d2b)
        c.rect(353,441,150,17,0xe5b966)
        c.text("南 门",404,463,17,0xf7dda4)
        for i in pieces.indices {
            let x = 276+Double(pieces[i]%4)*76, y = 62+Double(pieces[i]/4)*76
            let w = Double(widths[i])*76, h = Double(heights[i])*76
            let base: UInt32 = i == 0 ? 0x9e4c3e : (i < 6 ? 0x486461 : 0x74684b)
            c.rect(x+2,y+2,w-4,h-4,selected == i ? 0xffd980 : 0x2c221e)
            c.rect(x+5,y+5,w-10,h-10,base)
            c.line(x+11,y+11,x+w-12,y+11,1,0xf5d9ad,0.57)
            c.line(x+11,y+11,x+11,y+h-12,1,0xf5d9ad,0.39)
            c.circle(x+w/2,y+h/2,min(w,h)*0.28,0x17191b,0.18)
            if i >= 1 && i <= 4 {
                for (n,ch) in names[i].enumerated() { c.text(String(ch),x+w/2-12,y+h/2-29+Double(n)*28,24,0xf9e6be) }
            } else {
                c.text(names[i],x+w/2-Double(names[i].count)*13,y+h/2-17,26,0xf9e6be)
            }
        }
        let titles = ["南门撤兵","调虎离山","横刀立马"]
        c.text(titles[level-1],637,104,30,0xf6e1ae)
        c.text("当前棋子    \(names[selected])",638,177,19,0xbcd4bf)
        c.text("行棋          \(moves) 步",638,217,19,0xe4c89b)
        c.text("点击选择，再点相邻空格。",635,303,17,0xd5c4ac)
        c.text("也可用方向键移动棋子。",635,340,17,0xd5c4ac)
        c.text("让曹操从南门脱身。",635,395,18,0xf3ce8b)
        if outcome == .playing { resignation.draw(c) }
    }
}

private final class Enamel14: Chip14, ArcadeGame {
    let level: Int
    let target = Array(1...15) + [0]
    var board = [Int](), blank = 15, moves = 0, history = [Int]()
    var tween = 0, from = 0, to = 0
    var resignation = Resign14()
    var outcome: Outcome = .playing
    init(_ level: Int) { self.level = tier14(level); super.init(); reset() }
    func reset() {
        resignation = Resign14()
        board = target; blank = 15; history = []; moves = 0; tween = 0; outcome = .playing
        var previous = -1, rng = Seed14(bits: UInt32(2003*level))
        for _ in 0..<[9,48,104][level-1] {
            let options = board.indices.filter { $0 != previous && distance($0,blank) == 1 }
            guard !options.isEmpty else { break }
            let k = options[rng.pick(options.count)]
            previous = blank; board.swapAt(blank,k); blank = k
        }
        while blank%4 < 3 { let k = blank+1; board.swapAt(blank,k); blank = k }
        while blank/4 < 3 { let k = blank+4; board.swapAt(blank,k); blank = k }
        if board == target {
            for k in [14,10,11,15] { board.swapAt(blank,k); blank = k }
        }
    }
    func distance(_ a: Int,_ b: Int) -> Int { abs(a%4-b%4)+abs(a/4-b/4) }
    var correct: Int { board.indices.filter { board[$0] > 0 && board[$0] == $0+1 }.count }
    var score: Int { correct*70 + (outcome == .won ? max(100,900-moves*2) : 0) }
    var stateKey: String { "\(board)|\(moves)" }
    func move(_ k: Int, undo: Bool = false) {
        guard board.indices.contains(k), distance(k,blank) == 1 else { return }
        if !undo { history.append(blank); if history.count > 512 { history.removeFirst() } }
        from = k; to = blank; tween = 11; board.swapAt(k,blank); blank = k
        moves += undo ? -1 : 1; outcome = board == target ? .won : .playing
        let aligned = board[to] == to+1
        tone(undo ? 222 : (aligned ? 740 : 392),aligned ? 0.10 : 0.035,0.10,0)
    }
    func step(_ input: InputFrame) {
        if resignation.handle(input, outcome: &outcome) {
            if outcome == .lost { tone(146,0.2,0.12,1) }
            return
        }
        tween = max(0,tween-1)
        if input.pressed.contains(.alt), let k = history.popLast() { move(k,undo:true); return }
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if input.pressed.contains(.click), let p = gridPoint14(input,281,76,86,4,4) { move(p.y*4+p.x); return }
        if let d = key14(input) {
            let a = blank%4+d.x, b = blank/4+d.y
            if (0..<4).contains(a), (0..<4).contains(b) { move(b*4+a) }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xefe1c5)
        for i in 0..<12 {
            let b = 9.0+Double(i)*49
            c.line(0,b,960,b-3,2,0xa28158,0.12)
        }
        c.text("POCKET",42,75,27,0x445851); c.text("FIFTEEN",40,109,33,0x445851)
        c.line(43,165,220,165,2,0xb08c5c)
        c.text("随身数字盘",42,182,20,0x705b46)
        let labels = ["入门","远行","收藏家"]
        c.text("第 \(level) 盘 · \(labels[level-1])",42,260,17,0x705b46)
        c.rect(259,61,389,388,0xb79b70); c.rect(257,55,391,388,0x566b62)
        c.rect(264,62,377,374,0xa2a88d); c.rect(277,72,352,352,0x323f3b)
        for x in [270.0,633.0] { for y in [67.0,429.0] {
            c.circle(x,y,3.5,0xc2ae7a); c.line(x-1.5,y+1.5,x+1.5,y-1.5,1,0x685f48)
        }}
        for k in board.indices where board[k] > 0 {
            let v = board[k]
            let f = (k == to ? Double(tween)/11 : 0)
            let t = f*f*(3-2*f)
            let px = Double(k%4)+Double(from%4-k%4)*t
            let py = Double(k/4)+Double(from/4-k/4)*t
            let x = 281+86*px, y = 76+86*py
            c.rect(x+2,y+3,82,81,0x263933); c.rect(x+1,y+1,81,79,0xe1cfaa)
            c.rect(x+3,y+3,77,73,0xf6e8cc)
            c.line(x+7,y+8,x+74,y+8,1,0xffffff)
            let ink: UInt32 = v%2 == 1 ? 0x993c32 : 0x374f50
            c.text("\(v)",x+(v >= 10 ? 19 : 29),y+14,38,ink)
            if v == k+1 { c.circle(x+70,y+65,3,0x7b9e70) }
        }
        c.text("归位图",700,84,20,0x4d6055)
        for k in 0..<16 {
            let x = 700.0+Double(k%4)*37, y = 125.0+Double(k/4)*35
            c.rect(x,y,34,32,k == 15 ? 0xb4b398 : 0xded1b3)
            if k < 15 { c.text("\(k+1)",x+7,y+4,16,0x545545) }
        }
        c.text("归位   \(correct) / 15",700,299,20,0x536350); c.text("步数   \(moves)",700,340,20,0x536350)
        c.text("方向键移动空位",699,404,16,0x75634d)
        c.text("辅助键撤步",699,435,16,0x75634d)
        if outcome == .playing { resignation.draw(c) }
    }
}
