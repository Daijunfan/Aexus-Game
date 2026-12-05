import Foundation
import OldGamesArcadeCore

enum LogicA {
    static let games: [Cartridge] = [
        Cartridge("pack13-01", "扫雷", "Minesweeper", "数字逻辑", "左击展开，右击插旗。数字周围旗数相符时再击数字可展开邻格。方向键移动，主键展开，副键标记。", make: { AMines($0) }, demo: { t in
            if t == 4 { return InputFrame(pressed: [.click], x: 185, y: 140) }
            if t == 58 { return InputFrame(pressed: [.alt]) }
            return InputFrame()
        }),
        Cartridge("pack13-02", "数独", "Sudoku", "数字逻辑", "选下方数字，再点空格落子。铅笔可做候选笔记，右击擦除。方向键移格，副键换数，主键落子。", make: { ASudoku($0) }, demo: { t in
            if t == 6 { return InputFrame(pressed: [.click], x: 315, y: 477) }
            if t == 20 { return InputFrame(pressed: [.click], x: 271, y: 106) }
            return InputFrame()
        }),
        Cartridge("pack13-03", "2048", "2048", "数字逻辑", "方向键或在棋盘拖动，一次移动中每块至多合并一次。副键撤销。合成 2048，即告胜出。", make: { AMerge($0) }, demo: { t in
            switch t {
            case 4, 68: return InputFrame(pressed: [.left])
            case 24: return InputFrame(pressed: [.down])
            case 46: return InputFrame(pressed: [.right])
            default: return InputFrame()
            }
        }),
        Cartridge("pack13-04", "数织", "Nonogram", "数字逻辑", "依行列的连续色段长度填格，段间至少一空格。左击填色，右击标叉，方向键与主副键也可操作。", make: { APicross($0) }, demo: { t in
            if t == 4 { return InputFrame(pressed: [.click], x: 389.5, y: 178.5) }
            if t == 22 { return InputFrame(pressed: [.secondary], x: 346.5, y: 178.5) }
            if t == 42 { return InputFrame(pressed: [.secondary], x: 432.5, y: 178.5) }
            return InputFrame()
        })
    ]
}

private func aLevel(_ level: Int) -> Int { min(3, max(1, level)) }

private struct AGrid {
    let x: Double, y: Double, s: Double
    let w: Int, h: Int
    func hit(_ f: InputFrame) -> Int? {
        let xx = (f.x - x) / s, yy = (f.y - y) / s
        guard xx >= 0, yy >= 0, xx < Double(w), yy < Double(h) else { return nil }
        return Int(yy) * w + Int(xx)
    }
    func pos(_ i: Int) -> (Double, Double) { (x + Double(i % w) * s, y + Double(i / w) * s) }
    func moved(_ i: Int, _ f: InputFrame) -> Int {
        let dx = (f.pressed.contains(.right) ? 1 : 0) - (f.pressed.contains(.left) ? 1 : 0)
        let dy = (f.pressed.contains(.down) ? 1 : 0) - (f.pressed.contains(.up) ? 1 : 0)
        return min(h-1, max(0, i/w + dy)) * w + min(w-1, max(0, i%w + dx))
    }
}

private struct ARandom {
    var seed: UInt64
    mutating func next(_ limit: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return limit > 0 ? Int((seed >> 32) % UInt64(limit)) : 0
    }
}

private func aOutline(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ ink: UInt32, _ edge: Double = 2) {
    c.rect(x,y,w,edge,ink); c.rect(x,y+h-edge,w,edge,ink)
    c.rect(x,y,edge,h,ink); c.rect(x+w-edge,y,edge,h,ink)
}

private func aEnd(_ c: Canvas, _ outcome: Outcome, _ dark: UInt32) {
    guard outcome != .playing else { return }
    c.rect(510,192,390,128,dark,0.96)
    aOutline(c,510,192,390,128,0xffdc95)
    c.text(outcome == .won ? "关卡完成" : "本局结束", 541,211,30,0xffffff)
    c.text("回车继续   ·   R 重开本关",541,270,18,0xffdc95)
}

private func aReplay(_ f: InputFrame) -> Bool {
    f.pressed.contains(.action) || (f.pressed.contains(.click) && (510...900).contains(f.x) && (192...320).contains(f.y))
}

// MARK: Mine survey
private final class AMines: ArcadeGame {
    let level: Int, grid: AGrid, total: Int
    var mines = Set<Int>(), flags = Set<Int>(), open = Set<Int>()
    var cursor = 0, blast: Int?, elapsed = 0
    var outcome = Outcome.playing
    var score: Int { open.count * 10 }
    var stateKey: String { "\(open.sorted())|\(flags.sorted())|\(mines.sorted())|\(outcome)" }
    init(_ selected: Int) {
        let l = aLevel(selected)
        level = l
        let w = [9,12,15][l-1], h = [8,9,10][l-1], s = [43.0,39,34][l-1]
        grid = AGrid(x: 355 - Double(w)*s/2, y: 117, s: s, w: w, h: h)
        total = [10,20,31][l-1]
    }
    func around(_ i: Int) -> [Int] {
        var result = [Int]()
        for y in max(0,i/grid.w-1)...min(grid.h-1,i/grid.w+1) {
            for x in max(0,i%grid.w-1)...min(grid.w-1,i%grid.w+1) {
                let j = y*grid.w+x
                if j != i { result.append(j) }
            }
        }
        return result
    }
    func plant(_ first: Int) {
        let excluded = Set(around(first) + [first])
        var sites = (0..<(grid.w*grid.h)).filter { !excluded.contains($0) }
        var rng = ARandom(seed: UInt64(811+level*1051+first))
        for _ in 0..<total where !sites.isEmpty {
            let j = rng.next(sites.count)
            mines.insert(sites.remove(at:j))
        }
    }
    func adjacent(_ i: Int) -> Int { around(i).filter { mines.contains($0) }.count }
    func reveal(_ start: Int) {
        guard !flags.contains(start) else { return }
        if mines.isEmpty { plant(start) }
        var stack = open.contains(start) && adjacent(start) == around(start).filter({ flags.contains($0) }).count ? around(start) : [start]
        while let i = stack.popLast() {
            if flags.contains(i) || open.contains(i) { continue }
            if mines.contains(i) { blast = i; outcome = .lost; return }
            open.insert(i)
            if adjacent(i) == 0 { stack.append(contentsOf:around(i)) }
        }
        if open.count == grid.w*grid.h-total { outcome = .won; flags = mines }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if aReplay(f) { open.removeAll(); flags.removeAll(); mines.removeAll(); blast = nil; elapsed = 0; cursor = 0; outcome = .playing }
            return
        }
        if !mines.isEmpty { elapsed = min(elapsed + 1,119880) }
        cursor = grid.moved(cursor,f)
        if f.pressed.contains(.secondary) || f.pressed.contains(.click) {
            guard let i = grid.hit(f) else { return }
            cursor = i
        }
        if f.pressed.contains(.secondary) || f.pressed.contains(.alt) {
            if !open.contains(cursor) {
                if flags.contains(cursor) { flags.remove(cursor) } else { flags.insert(cursor) }
            }
        } else if f.pressed.contains(.click) || f.pressed.contains(.action) { reveal(cursor) }
    }
    func draw(_ c: Canvas) {
        let mint: UInt32 = 0x88ecc9
        c.rect(0,0,960,540,0x101e29)
        for i in stride(from:0,to:960,by:26) { c.line(Double(i),0,Double(i),540,1,0x233742) }
        for i in stride(from:0,to:540,by:26) { c.line(0,Double(i),960,Double(i),1,0x233742) }
        c.text("扫雷  /  MINE SURVEY",44,27,29,0xdef7ed)
        c.text("FIELD BUREAU    •    SECTOR 0\(level)",46,72,13,mint)
        let s = grid.s
        for i in 0..<(grid.w*grid.h) {
            let (x,y) = grid.pos(i)
            c.rect(x+1,y+1,s-2,s-2,open.contains(i) ? 0x213342 : 0x416471)
            if !open.contains(i) { c.rect(x+1,y+1,s-2,3,0x70949a); c.rect(x+1,y+1,3,s-2,0x628a91) }
            if flags.contains(i) {
                c.line(x+s*0.42,y+s*0.24,x+s*0.42,y+s*0.79,2,0xe9f7ea)
                c.line(x+s*0.42,y+s*0.29,x+s*0.7,y+s*0.35,4,0xff996e)
                c.line(x+s*0.42,y+s*0.43,x+s*0.65,y+s*0.37,3,0xff996e)
            } else if outcome == .lost && mines.contains(i) {
                let color: UInt32 = blast == i ? 0xff6e56 : 0xb8c8cf
                for k in 0..<4 { let a = Double(k)*Double.pi/4; c.line(x+s/2-cos(a)*s*0.28,y+s/2-sin(a)*s*0.28,x+s/2+cos(a)*s*0.28,y+s/2+sin(a)*s*0.28,2,color) }
                c.circle(x+s/2,y+s/2,s*0.17,color)
            } else if open.contains(i) && adjacent(i)>0 {
                let colors: [UInt32] = [mint,0x8dceff,0x80edb4,0xff9b80,0xc9adf5,0xffcd71,0x7ee3df,0xf1cee3,0xf1ead8]
                c.text("\(adjacent(i))",x+s*0.32,y+s*0.10,s*0.61,colors[adjacent(i)])
            }
            if i == cursor { aOutline(c,x+2,y+2,s-4,s-4,0xffd27e) }
        }
        c.rect(669,113,246,342,0x182c34); c.rect(669,113,246,4,mint)
        c.text("地雷探测站",690,134,23,0xe0f9ec)
        c.text("余雷估数",692,199,15,0x98beb9); c.text("\(total-flags.count)",690,220,40,mint)
        c.text("作业时间",692,298,15,0x98beb9); c.text("\(elapsed/120) s",690,319,31,0xf5dd98)
        c.text("右击插旗  /  左击展开",690,411,16,0xc6dbdf)
        aEnd(c,outcome,0x152a34)
    }
}

// MARK: Pencil-and-paper Sudoku
private final class ASudoku: ArcadeGame {
    let level: Int
    let grid = AGrid(x:165,y:84,s:41,w:9,h:9)
    let solution: [Int], fixed: [Int]
    var board: [Int], notes = Array(repeating:0,count:81)
    var cursor = 2, digit = 1, mistakes = 0, pencil = false
    var outcome = Outcome.playing
    var score: Int { zip(board,fixed).filter { $0.0 != 0 && $0.1 == 0 }.count * 25 }
    var stateKey: String { "\(board)|\(notes)|\(mistakes)|\(outcome)" }
    init(_ selected: Int) {
        let l = aLevel(selected)
        level = l
        let answers = [
            "534678912672195348198342567859761423426853791713924856961537284287419635345286179",
            "435269781682571493197834562826195347374682915951743628519326874248957136763418259",
            "483921657967345821251876493548132976729564138136798245372689514814253769695417382"
        ]
        let puzzles = [
            "530070000600195000098000060800060003400803001700020006060000280000419005000080079",
            "000260701680070090190004500820100040004602900050003028009300074040050036703018000",
            "003020600900305001001806400008102900700000008006708200002609500800203009005010300"
        ]
        let target = answers[l-1].compactMap { $0.wholeNumberValue }
        var initial = puzzles[l-1].compactMap { $0.wholeNumberValue }
        if l == 1 {
            for i in initial.indices where i != 2 && (i % 5 == 0 || i % 7 == 0) { initial[i] = target[i] }
        }
        solution = target; fixed = initial; board = initial
        cursor = initial.firstIndex(of:0) ?? 0
    }
    func peer(_ i: Int, _ j: Int) -> Bool {
        i/9 == j/9 || i%9 == j%9 || (i/27 == j/27 && (i%9)/3 == (j%9)/3)
    }
    func enter() {
        guard fixed[cursor] == 0 else { return }
        if pencil {
            if board[cursor] == 0 { notes[cursor] ^= (1 << digit) }
            return
        }
        guard board[cursor] == 0 else { return }
        if digit != solution[cursor] {
            mistakes += 1
            if mistakes >= 3 { outcome = .lost }
            return
        }
        board[cursor] = digit; notes[cursor] = 0
        for i in 0..<81 where peer(i,cursor) { notes[i] &= ~(1 << digit) }
        if !board.contains(0) { outcome = .won }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if aReplay(f) { board = fixed; notes = Array(repeating:0,count:81); cursor = fixed.firstIndex(of:0) ?? 0; mistakes = 0; digit = 1; pencil = false; outcome = .playing }
            return
        }
        cursor = grid.moved(cursor,f)
        if f.pressed.contains(.alt) { digit = digit%9+1 }
        if f.pressed.contains(.click) {
            if (463..<509).contains(f.y) && f.x >= grid.x && f.x < grid.x+grid.s*9 { digit = Int((f.x-grid.x)/grid.s)+1; return }
            if (667...888).contains(f.x) && (305...351).contains(f.y) { pencil.toggle(); return }
            if let i = grid.hit(f) { cursor = i; enter() }
        } else if f.pressed.contains(.secondary), let i = grid.hit(f) {
            cursor = i; if fixed[i] == 0 { board[i] = 0; notes[i] = 0 }
        } else if f.pressed.contains(.action) { enter() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xede4d2)
        for y in stride(from:4,to:540,by:8) { c.line(0,Double(y),960,Double(y),1,0xe3d9c4,0.40) }
        c.rect(45,26,14,33,0xb95442)
        c.text("数独研究室",73,22,31,0x3a4247)
        c.text("PENCIL SERIES   /   0\(level)",628,36,15,0x746c59)
        let s = grid.s
        for i in 0..<81 {
            let (x,y) = grid.pos(i)
            let match = board[i] == digit
            let paper: UInt32 = i == cursor ? 0xf4ca87 : (match ? 0xeed9a9 : (peer(i,cursor) ? 0xf4eddd : 0xfff9eb))
            c.rect(x,y,s,s,paper)
            if board[i] != 0 {
                c.text("\(board[i])",x+12,y+3,26,fixed[i] != 0 ? 0x35434a : 0x147972)
            } else if notes[i] != 0 {
                for n in 1...9 where (notes[i] & (1 << n)) != 0 {
                    c.text("\(n)",x+4+Double((n-1)%3)*12,y+Double((n-1)/3)*12,10,0x657a78)
                }
            }
        }
        for k in 0...9 {
            let t = Double(k)*s, width: Double = k%3 == 0 ? 3 : 1
            let color: UInt32 = k%3 == 0 ? 0x4e544d : 0xbdb6a5
            c.line(grid.x+t,grid.y,grid.x+t,grid.y+9*s,width,color)
            c.line(grid.x,grid.y+t,grid.x+9*s,grid.y+t,width,color)
        }
        for n in 1...9 {
            let x = grid.x+Double(n-1)*s
            c.rect(x,466,s-3,40,n == digit ? 0x246e69 : 0xd9d0bd)
            c.text("\(n)",x+11,471,23,n == digit ? 0xffffff : 0x3b4846)
        }
        c.text("九宫手记",670,112,23,0x37433d)
        c.line(667,152,888,152,2,0xbb8067)
        c.text("尚余空格",667,174,16,0x796d59)
        c.text("\(board.filter { $0 == 0 }.count)",665,198,42,0x305a54)
        c.text("失误  \(mistakes) / 3",667,266,18,0x974c3d)
        c.rect(667,305,221,46,pencil ? 0x246e69 : 0xd6cbb5)
        c.text(pencil ? "铅笔标注  •  开" : "铅笔标注  •  关",686,315,18,pencil ? 0xffffff : 0x41534c)
        c.text("先选数字，再点空格",667,379,17,0x4d584d)
        c.text("右击清除该格记录",667,412,15,0x776d5c)
        aEnd(c,outcome,0x354c49)
    }
}

// MARK: Sliding powers of two
private final class AMerge: ArcadeGame {
    let level: Int
    var board = Array(repeating:0,count:16)
    var score = 0, moves = 0, undos = 0, pulse = 0, spawnIndex: Int?
    var rng = ARandom(seed: 818)
    var last: (board:[Int], score:Int, rng:ARandom, moves:Int)?
    var drag: (x:Double,y:Double)?
    var outcome = Outcome.playing
    var stateKey: String { "\(board)|\(score)|\(moves)|\(undos)|\(outcome)" }
    init(_ selected: Int) { level = aLevel(selected); reset() }
    func reset() {
        board = Array(repeating:0,count:16)
        score = 0; moves = 0; undos = 3-level; last = nil; drag = nil; pulse = 0; spawnIndex = nil
        outcome = .playing; rng = ARandom(seed:UInt64(818+level*97))
        switch level {
        case 1: board[1] = 2; board[3] = 2
        case 2: board[5] = 2; board[14] = 4
        default: board[1] = 4; board[7] = 2; board[13] = 4
        }
    }
    func slide(_ direction: Button) {
        var next = board, gain = 0
        for line in 0..<4 {
            let indices = (0..<4).map { k -> Int in
                switch direction {
                case .right: return line*4+3-k
                case .up: return k*4+line
                case .down: return (3-k)*4+line
                default: return line*4+k
                }
            }
            let values = indices.map { board[$0] }.filter { $0>0 }
            var merged = [Int](), i = 0
            while i < values.count {
                if i+1 < values.count && values[i] == values[i+1] {
                    let value = values[i]*2
                    merged.append(value); gain += value; i += 2
                } else { merged.append(values[i]); i += 1 }
            }
            for (n,j) in indices.enumerated() { next[j] = n < merged.count ? merged[n] : 0 }
        }
        guard next != board else { return }
        last = (board,score,rng,moves); board = next; score += gain; moves += 1; pulse = 14
        if board.contains(2048) { outcome = .won; return }
        let empty = board.indices.filter { board[$0] == 0 }
        if !empty.isEmpty {
            let j = empty[rng.next(empty.count)]
            board[j] = rng.next(100) < level*5+5 ? 4 : 2
            spawnIndex = j
        }
        if !board.contains(0) && !board.indices.contains(where: { i in
            (i%4<3 && board[i] == board[i+1]) || (i<12 && board[i] == board[i+4])
        }) { outcome = .lost }
    }
    func undo() {
        guard let state = last, undos > 0 else { return }
        board = state.board; score = state.score; rng = state.rng; moves = state.moves; undos -= 1
        last = nil; spawnIndex = nil; outcome = .playing; pulse = 0
    }
    func step(_ f: InputFrame) {
        if f.pressed.contains(.alt) { undo(); return }
        guard outcome == .playing else { if aReplay(f) { reset() }; return }
        pulse = max(0,pulse-1)
        for d in [Button.left,.right,.up,.down] where f.pressed.contains(d) { slide(d); return }
        if f.pressed.contains(.click) && (119...522).contains(f.x) && (80...483).contains(f.y) { drag = (f.x,f.y) }
        if let start = drag {
            let dx = f.x-start.x, dy = f.y-start.y
            if max(abs(dx),abs(dy)) >= 32 {
                slide(abs(dx)>abs(dy) ? (dx>0 ? .right : .left) : (dy>0 ? .down : .up)); drag = nil
            } else if !f.held.contains(.click) && !f.pressed.contains(.click) { drag = nil }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xf4efdf)
        c.rect(0,0,960,9,0xda8e57)
        c.text("2048",119,22,36,0x685643)
        c.text("SLIDING NUMBERS   /   0\(level)",681,34,14,0x796848)
        c.rect(119,80,404,404,0xae9b84)
        let colors: [UInt32] = [0xc4b7a0,0xf1e5c9,0xf0d6a1,0xf2ad70,0xe9915d,0xd56b52,0xca5144,0xd5aa3e,0xd29a2d,0xbf8726,0xb4771d,0x916e1f]
        for i in 0..<16 {
            let x = 126.0+Double(i%4)*99, y = 87.0+Double(i/4)*99
            let v = board[i]
            let index = v>0 ? min(colors.count-1,v.trailingZeroBitCount) : 0
            let pad = spawnIndex == i && pulse>0 ? Double(pulse)*0.25 : 0
            c.rect(x+pad,y+pad,93-2*pad,93-2*pad,colors[index])
            guard v>0 else { continue }
            let size: Double = v<100 ? 39 : (v<1000 ? 34 : 28)
            let width = Double(String(v).count)*size*0.56
            c.text("\(v)",x+(93-width)/2,y+(91-size)/2-3,size,v<=4 ? 0x65513c : 0xfff8e9)
        }
        c.text("合并工作台",633,101,26,0x71593e)
        c.line(633,147,877,147,2,0xb29b78)
        c.text("累计得分",634,176,16,0x877456); c.text("\(score)",630,199,44,0xaf662f)
        c.text("最高数字  \(board.max() ?? 0)",634,278,19,0x6a5942)
        c.text("移动次数  \(moves)",634,316,19,0x6a5942)
        c.text("剩余撤销  \(undos)",634,354,19,0x6a5942)
        c.text("方向键或拖动整盘",634,424,17,0x796746)
        aEnd(c,outcome,0x70563d)
    }
}

// MARK: Picture loom
private final class APicross: ArcadeGame {
    let level: Int, grid: AGrid, rowClues: [[Int]], colClues: [[Int]]
    var cells: [Int], cursor = 0, checks = 3
    var outcome = Outcome.playing
    var stateKey: String { "\(cells)|\(checks)|\(outcome)" }
    var score: Int { completed * 25 }
    static func runs(_ cells: [Int]) -> [Int] {
        var list = [Int](), length = 0
        for v in cells {
            if v == 1 { length += 1 }
            else if length > 0 { list.append(length); length = 0 }
        }
        if length > 0 { list.append(length) }
        return list.isEmpty ? [0] : list
    }
    init(_ selected: Int) {
        let l = aLevel(selected)
        let patterns = [
            ["...#...","..###..","#.###..","#.###.#","#####.#","..#####","..###.."],
            ["....#....","...###...","..#####..",".#######.","#########",".#..#..#.",".#######.",".##..###.",".##..###."],
            [".....#.....","....###....","....###....","...#####...","...##.##...","...#####...","..#######..",".###.#.###.","###..#..###","....#.#....",".....#....."]
        ]
        let rows = patterns[l-1].map { $0.map { $0 == "#" ? 1 : 0 } }
        level = l
        let n = rows.count, s = [43.0,35,29][l-1]
        grid = AGrid(x:239,y:157,s:s,w:n,h:n)
        cells = Array(repeating:0,count:n*n)
        rowClues = rows.map { Self.runs($0) }
        colClues = (0..<n).map { x in Self.runs(rows.map { $0[x] }) }
    }
    func rowOK(_ y: Int) -> Bool {
        let start = y*grid.w
        return Self.runs(Array(cells[start..<(start+grid.w)])) == rowClues[y]
    }
    func colOK(_ x: Int) -> Bool {
        Self.runs((0..<grid.h).map { cells[$0*grid.w+x] }) == colClues[x]
    }
    var completed: Int { (0..<grid.h).filter { rowOK($0) }.count + (0..<grid.w).filter { colOK($0) }.count }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if aReplay(f) { cells = Array(repeating:0,count:grid.w*grid.h); checks = 3; cursor = 0; outcome = .playing }
            return
        }
        cursor = grid.moved(cursor,f)
        let primary = f.pressed.contains(.click), secondary = f.pressed.contains(.secondary)
        if primary && (665...906).contains(f.x) && (355...404).contains(f.y) {
            if completed == grid.w+grid.h { outcome = .won } else { checks -= 1; if checks == 0 { outcome = .lost } }
            return
        }
        if primary || secondary {
            guard let i = grid.hit(f) else { return }
            cursor = i
        }
        if secondary || f.pressed.contains(.alt) { cells[cursor] = cells[cursor] == 2 ? 0 : 2 }
        else if primary || f.pressed.contains(.action) { cells[cursor] = cells[cursor] == 1 ? 0 : 1 }
        else { return }
        if completed == grid.w+grid.h { outcome = .won }
    }
    func draw(_ c: Canvas) {
        let inks: [UInt32] = [0x197f78,0x4e67a2,0xab5844]
        let ink = inks[level-1]
        c.rect(0,0,960,540,0xf4eadb)
        for i in stride(from:0,to:960,by:7) { c.line(Double(i),0,Double(i),540,1,0xd8c7aa,0.26) }
        c.rect(48,28,30,30,ink); c.rect(54,34,18,18,0xf4eadb); c.rect(60,40,6,6,ink)
        c.text("数织  /  PICTURE LOOM",95,23,28,0x38494b)
        c.text("图样 0\(level)",730,33,18,ink)
        let s = grid.s
        for (y,clues) in rowClues.enumerated() {
            let glyphs = clues.map { String($0) }.joined(separator:"  ")
            c.text(glyphs,grid.x-12-Double(glyphs.count)*10.1,grid.y+Double(y)*s+(s-18)/2-2,18,rowOK(y) ? ink : 0x544c44)
        }
        for (x,clues) in colClues.enumerated() {
            for (j,v) in clues.enumerated() {
                c.text("\(v)",grid.x+Double(x)*s+s/2-(v>=10 ? 9 : 5),grid.y-Double(clues.count-j)*20-3,16,colOK(x) ? ink : 0x544c44)
            }
        }
        for i in cells.indices {
            let (x,y) = grid.pos(i)
            c.rect(x,y,s,s,cells[i] == 1 ? ink : 0xfff9eb)
            if cells[i] == 1 {
                c.line(x+s*0.19,y+s*0.76,x+s*0.72,y+s*0.20,1,0xffffff,0.34)
                c.line(x+s*0.37,y+s*0.8,x+s*0.81,y+s*0.34,1,0xffffff,0.26)
            } else if cells[i] == 2 {
                c.line(x+s*0.35,y+s*0.35,x+s*0.65,y+s*0.65,2,0xa69b88)
                c.line(x+s*0.65,y+s*0.35,x+s*0.35,y+s*0.65,2,0xa69b88)
            }
        }
        for k in 0...grid.w {
            let at = Double(k)*s, w: Double = k%5 == 0 ? 2.5 : 1
            c.line(grid.x+at,grid.y,grid.x+at,grid.y+Double(grid.h)*s,w,0x8f8e7b)
            c.line(grid.x,grid.y+at,grid.x+Double(grid.w)*s,grid.y+at,w,0x8f8e7b)
        }
        let (x,y) = grid.pos(cursor)
        aOutline(c,x+2,y+2,s-4,s-4,0xf4b750,3)
        c.text("织样进度",665,133,24,0x454e49)
        c.text("\(completed) / \(grid.w+grid.h)",662,177,40,ink)
        c.text("行列数字指示连续色段",665,251,17,0x55584f)
        c.text("段与段之间至少留一格",665,283,17,0x55584f)
        c.rect(665,355,241,49,ink)
        c.text("交卷   ·   剩 \(checks) 次",689,367,19,0xfff9e8)
        c.text("右击标叉可辅助排除",665,432,16,0x726e60)
        aEnd(c,outcome,0x384c48)
    }
}
