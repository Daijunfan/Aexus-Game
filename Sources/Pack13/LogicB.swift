import Foundation
import OldGamesArcadeCore

enum LogicB {
    static let games: [Cartridge] = [
        Cartridge("pack13-05", "数和", "Kakuro", "数字逻辑", "点白格，再点数字。斜线上方为横和，下方为纵和，每段不重数。方向键移动，主键／副键调数。", make: { BKakuro($0) }, demo: { t in
            if t == 4 { return BDesk.tap(155, 164) }
            if t == 17 { return BDesk.tap(797, 339) }
            if t == 49 { return InputFrame(pressed: [.right]) }
            return t == 58 ? BDesk.tap(797, 390) : InputFrame()
        }),
        Cartridge("pack13-06", "四则数独", "KenKen", "数字逻辑", "点击方格与数盘填数。每行列不重数，粗线笼区要得到左上角算式。方向键移动，主键／副键调数。", make: { BKenKen($0) }, demo: { t in
            if t == 3 { return InputFrame(pressed: [.right]) }
            if t == 16 { return BDesk.tap(745, 339) }
            if t == 31 { return InputFrame(pressed: [.down]) }
            return t == 64 ? BDesk.tap(797, 339) : InputFrame()
        }),
        Cartridge("pack13-07", "数桥", "Hashiwokakero", "数字逻辑", "依次点两座相望的岛建桥。重复连接切换单桥、双桥与拆除。所有岛需连通，桥不可相交。方向键选岛，主键选定。", make: { BHashi($0) }, demo: { t in
            if t == 3 || t == 41 { return InputFrame(pressed: [.action]) }
            return t == 18 ? InputFrame(pressed: [.right]) : InputFrame()
        }),
        Cartridge("pack13-08", "数回", "Slitherlink", "数字逻辑", "点相邻圆点之间的边绘线；副键标叉。数字表示四周的线段数，所有线段需构成一个环。方向键选边。", make: { BSlither($0) }, demo: { t in
            if t == 6 { return BDesk.tap(255, 210) }
            return t == 46 ? BDesk.tap(330, 210) : InputFrame()
        })
    ]
}

private class BDesk: ArcadeGame {
    let level: Int
    let title: String
    let subtitle: String
    let accent: UInt32
    let paper: UInt32 = 0xe9e4d5
    let ink: UInt32 = 0x1d2c38
    let quiet: UInt32 = 0xafc0c9
    var outcome: Outcome = .playing
    var misses = 0
    var hint = ""
    var score: Int { 0 }
    var stateKey: String { "" }
    init(_ level: Int, _ title: String, _ subtitle: String, _ accent: UInt32) {
        self.level = min(3, max(1, level))
        self.title = title
        self.subtitle = subtitle
        self.accent = accent
    }
    static func tap(_ x: Double, _ y: Double) -> InputFrame { InputFrame(pressed: [.click], x: x, y: y) }
    func valid() -> Bool { false }
    func reset() {}
    func play(_ f: InputFrame) {}
    func paint(_ c: Canvas) {}
    func info(_ c: Canvas, _ heading: String, _ lines: [String]) {
        c.text(heading, 610, 106, 26, accent)
        for (i, line) in lines.enumerated() {
            c.text(line, 611, 153 + 29 * Double(i), 16, 0xe0e6e6)
        }
    }
    func step(_ f: InputFrame) {
        let click = f.pressed.contains(.click)
        if outcome != .playing {
            if f.pressed.contains(.action) || click {
                misses = 0; outcome = .playing; hint = ""; reset()
            }
            return
        }
        if (click && f.x >= 610 && f.x < 898 && f.y >= 457 && f.y < 496) || f.pressed.contains(.p2Action) {
            if valid() { outcome = .won }
            else {
                misses += 1
                hint = "约束未满足，继续检查棋盘"
                if misses >= 3 { outcome = .lost }
            }
            return
        }
        play(f)
        if !f.pressed.isEmpty && valid() { outcome = .won }
    }
    func draw(_ c: Canvas) {
        P13Art.page(c, title, subtitle, accent, level)
        c.rect(586, 77, 337, 428, 0x152c38)
        c.rect(586, 77, 4, 428, accent)
        paint(c)
        c.text(hint.isEmpty ? "校验机会  \(3-misses) / 3" : hint, 611, 424, 15, 0xe8c47b)
        c.rect(610, 457, 288, 39, 0x294450)
        c.text("提交校验     CHECK", 628, 465, 17, 0xe7efeb)
        P13Art.result(c, outcome, outcome == .won ? "谜题已解开 · 回车继续 / R 重开" : "校验机会用尽 · R 重开")
    }
}

private class BDigits: BDesk {
    var size = 0
    var values: [Int] = []
    var active: [Bool] = []
    var fixed: Set<Int> = []
    var cursor = 0
    var limit = 9
    var ox = 0.0
    var oy = 0.0
    var cell = 0.0
    override var stateKey: String { "\(values)|\(misses)|\(outcome.rawValue)" }
    override var score: Int { values.indices.filter { active[$0] && values[$0] > 0 && !fixed.contains($0) }.count * 10 }
    func emptyBoard(_ width: Int, limit: Int, cell: Double, x: Double, y: Double) {
        size = width; self.limit = limit; self.cell = cell; ox = x; oy = y
        values = Array(repeating: 0, count: width*width)
        active = Array(repeating: true, count: values.count); fixed = []; cursor = 0
    }
    func center(_ id: Int) -> (Double, Double) {
        (ox + (Double(id % size)+0.5)*cell, oy + (Double(id/size)+0.5)*cell)
    }
    func set(_ v: Int) {
        guard values.indices.contains(cursor), active[cursor], !fixed.contains(cursor) else { return }
        values[cursor] = v; hint = ""
    }
    func digitCheck(_ ids: [Int], total: Int) -> Bool {
        let numbers = ids.map { values[$0] }
        return !numbers.contains(0) && Set(numbers).count == numbers.count && numbers.reduce(0,+) == total
    }
    override func play(_ f: InputFrame) {
        let erase = f.pressed.contains(.secondary)
        if erase || f.pressed.contains(.click) {
            let column = (f.x-ox)/cell, row = (f.y-oy)/cell
            if column >= 0 && column < Double(size) && row >= 0 && row < Double(size) {
                let id = Int(row)*size + Int(column)
                guard active[id], !erase || !fixed.contains(id) else { return }
                cursor = id
                if erase { set(0) }
                return
            }
            if erase { return }
            for v in 0...limit {
                let x = 613.0 + Double(v%5)*55
                let y = 325.0 + Double(v/5)*44
                if f.x >= x && f.x < x+48 && f.y >= y && f.y < y+36 { set(v); return }
            }
        }
        for (key,dr,dc) in [(Button.left,0,-1),(.right,0,1),(.up,-1,0),(.down,1,0)] where f.pressed.contains(key) {
            var r = cursor/size + dr, col = cursor%size + dc
            while (0..<size).contains(r) && (0..<size).contains(col) {
                if active[r*size+col] { cursor = r*size+col; break }
                r += dr; col += dc
            }
        }
        if f.pressed.contains(.action) { set((values[cursor]+1)%(limit+1)) }
        if f.pressed.contains(.alt) { set((values[cursor]+limit)%(limit+1)) }
    }
    func palette(_ c: Canvas) {
        for v in 0...limit {
            let x = 613.0 + Double(v%5)*55, y = 325.0 + Double(v/5)*44
            c.rect(x, y, 48, 36, values[cursor] == v ? accent : 0x304956)
            c.text(v == 0 ? "擦" : "\(v)", x+16, y+4, 21, values[cursor] == v ? ink : 0xf1efe5)
        }
    }
}

private final class BKakuro: BDigits {
    private struct Run { let ids: [Int]; let total: Int; let across: Bool }
    private var runs: [Run] = []
    init(_ level: Int) { super.init(level, "数和", "KAKURO   /   交叉加法", 0xe6bd79); reset() }
    override func reset() {
        let masks = [
            ["11011","11111","01110","11111","11011"],
            ["111111","111111","110011","110011","111111","111111"],
            ["1100111","1100111","1111111","0011100","1111111","1110011","1110011"]
        ]
        let locks = [[12,15,9,11,6,23],[16,18,25,13,7,10],[20,29,28,31,32,36,33,15,47,42,18,11,7,19,12]]
        let mask = masks[level-1], n = mask.count
        let side = min(57, 397.0/Double(n+1))
        emptyBoard(n, limit: 9, cell: side, x: 60+side, y: 83+side)
        active = mask.joined().map { $0 == "1" }
        let digits = [3,8,1,6,2,9,4,7,5]
        let answer = values.indices.map { i in
            digits[((i/n)*(level == 2 ? 2 : 4) + i%n + 2*(level-1)) % 9]
        }
        fixed = Set(locks[level-1])
        for i in fixed { values[i] = answer[i] }
        runs = []
        for i in values.indices where active[i] {
            for across in [true,false] {
                let stride = across ? 1 : n
                let boundary = across ? i%n == 0 : i<n
                if !boundary && active[i-stride] { continue }
                var ids = [i], next = i+stride
                while next < values.count && (!across || next%n != 0) && active[next] {
                    ids.append(next); next += stride
                }
                runs.append(Run(ids: ids, total: ids.reduce(0) { $0+answer[$1] }, across: across))
            }
        }
    }
    override func valid() -> Bool { runs.allSatisfy { digitCheck($0.ids,total:$0.total) } }
    override func paint(_ c: Canvas) {
        info(c, "交叉总和", ["横段看左方提示，纵段看上方。","每段用 1–9，数字不能重复。","金色数字是已知线索。"])
        for r in -1..<size {
            for col in -1..<size {
                let x = ox+Double(col)*cell, y = oy+Double(r)*cell, i = max(0,r*size+col)
                if r >= 0 && col >= 0 && active[i] {
                    c.rect(x+1,y+1,cell-2,cell-2,i == cursor ? 0xb9e1d6 : paper)
                    if values[i] != 0 { c.text("\(values[i])",x+cell*0.32,y+cell*0.13,cell*0.52,fixed.contains(i) ? 0x986028 : ink) }
                } else {
                    c.rect(x+1,y+1,cell-2,cell-2,0x30414a)
                    let h = runs.first { g in g.across && g.ids.first.map { $0/size == r && $0%size == col+1 } == true }
                    let v = runs.first { g in !g.across && g.ids.first.map { $0/size == r+1 && $0%size == col } == true }
                    if h != nil || v != nil {
                        c.line(x+3,y+3,x+cell-3,y+cell-3,1,0x82949b)
                        if let h { c.text("\(h.total)",x+cell*0.48,y+1,cell*0.29,0xffdd94) }
                        if let v { c.text("\(v.total)",x+3,y+cell*0.53,cell*0.29,0xffdd94) }
                    }
                }
            }
        }
        let current = runs.filter { $0.ids.contains(cursor) }
        for (j,g) in current.enumerated() {
            let sum = g.ids.reduce(0) { $0+values[$1] }
            c.text("\(g.across ? "横" : "纵")   \(sum) / \(g.total)",611+Double(j)*142,263,21,accent)
        }
        palette(c)
    }
}

private final class BKenKen: BDigits {
    private struct Cage {
        let ids: [Int]
        let op: String
        let target: Int
        func value(_ numbers: [Int]) -> Int {
            guard let low = numbers.min(), let high = numbers.max(), low > 0 else { return -1 }
            switch op {
            case "+": return numbers.reduce(0,+)
            case "×": return numbers.reduce(1,*)
            case "−": return high-low
            default: return high % low == 0 ? high/low : -1
            }
        }
    }
    private var cages: [Cage] = []
    private var regions: [Int] = []
    init(_ level: Int) { super.init(level, "四则数独", "KENKEN   /   笼格算术", 0xf29782); reset() }
    override func reset() {
        let n = level+2, side = min(96, 360.0/Double(n))
        emptyBoard(n,limit:n,cell:side,x:285-Double(n)*side/2,y:282-Double(n)*side/2)
        let layouts: [[([Int],String,Int)]] = [
            [([0,1],"+",3),([2,5],"÷",3),([3,6],"−",1),([4,7,8],"×",6)],
            [([0,4],"+",3),([1,2],"−",1),([3,7],"÷",4),([5,6,10],"×",12),([8,9],"−",1),([11,15],"−",1),([12,13,14],"+",7)],
            [([0,1,5],"+",5),([2,3],"−",1),([4,9],"÷",5),([6,7],"×",12),([8,13],"−",4),([10,15],"×",12),([11,12],"−",1),([14,19,24],"+",9),([16,17,22],"+",8),([18,23],"−",1),([20,21],"−",4)]
        ]
        cages = layouts[level-1].map { Cage(ids:$0.0,op:$0.1,target:$0.2) }
        regions = Array(repeating:0,count:n*n)
        for (g,cage) in cages.enumerated() { for i in cage.ids { regions[i] = g } }
    }
    override func valid() -> Bool {
        guard !values.contains(0) else { return false }
        for line in 0..<size {
            let row = (0..<size).map { values[line*size+$0] }
            let column = (0..<size).map { values[$0*size+line] }
            if Set(row).count != size || Set(column).count != size { return false }
        }
        return cages.allSatisfy { cage in cage.value(cage.ids.map { values[$0] }) == cage.target }
    }
    override func paint(_ c: Canvas) {
        info(c,"算式笼格",["每行、每列各出现一次 1–\(size)。","同一粗线区域共享一道算式。","减法和除法均以大数在前。"])
        let colors: [UInt32] = [0xffe4c3,0xd6e2d0,0xe7cfca,0xd1e1ea]
        for i in values.indices {
            let (mx,my) = center(i), x = mx-cell/2, y = my-cell/2
            let g = regions[i], cage = cages[g]
            c.rect(x,y,cell,cell,colors[g%colors.count])
            if i == cursor { c.rect(x+4,y+4,cell-8,cell-8,0xe6a174,0.45) }
            c.line(x,y,x+cell,y,1,ink,0.3); c.line(x,y,x,y+cell,1,ink,0.3)
            if i < size || regions[i-size] != g { c.line(x+1,y+1,x+cell-1,y+1,3,ink) }
            if i%size == 0 || regions[i-1] != g { c.line(x+1,y+1,x+1,y+cell-1,3,ink) }
            if i/size == size-1 || regions[i+size] != g { c.line(x+1,y+cell-1,x+cell-1,y+cell-1,3,ink) }
            if i%size == size-1 || regions[i+1] != g { c.line(x+cell-1,y+1,x+cell-1,y+cell-1,3,ink) }
            if cage.ids.first == i { c.text("\(cage.target)\(cage.op)",x+6,y+3,cell*0.20,ink) }
            if values[i] > 0 { c.text("\(values[i])",mx-cell*0.13,my-cell*0.22,cell*0.45,ink) }
        }
        let cage = cages[regions[cursor]]
        c.text("所选区域    \(cage.target)\(cage.op)    ·    \(cage.ids.count) 格",611,266,19,accent)
        palette(c)
    }
}

private final class BHashi: BDesk {
    private struct Island { let x: Int; let y: Int }
    private struct Span { let a: Int; let b: Int; var bridges: Int }
    private var islands: [Island] = []
    private var spans: [Span] = []
    private var demand: [Int] = []
    private var cursor = 0
    private var anchor: Int?
    private var xyScale = 1.0, originX = 0.0, originY = 0.0
    override var score: Int { islands.indices.filter { degree($0) == demand[$0] }.count*30 }
    override var stateKey: String { "\(spans.map { $0.bridges })|\(misses)|\(outcome.rawValue)" }
    init(_ level: Int) { super.init(level,"数桥","HASHIWOKAKERO   /   海图测绘",0x6bd8bc); reset() }
    override func reset() {
        let maps: [[(Int,Int)]] = [
            [(0,0),(2,0),(4,0),(0,2),(2,2),(4,2)],
            [(0,0),(2,0),(4,0),(0,2),(4,2),(0,4),(2,4),(4,4)],
            [(0,0),(2,0),(4,0),(6,0),(0,2),(4,2),(6,2),(0,4),(2,4),(6,4),(0,6),(2,6),(4,6),(6,6)]
        ]
        let charts: [[(Int,Int,Int)]] = [
            [(0,1,2),(1,2,2),(0,3,2),(1,4,2),(2,5,1),(3,4,1)],
            [(0,1,1),(1,2,2),(0,3,1),(3,5,2),(5,6,1),(6,7,1),(4,7,2),(1,6,1)],
            [(0,1,1),(1,2,1),(2,3,2),(0,4,2),(2,5,1),(3,6,1),(4,7,1),(6,9,2),(7,8,2),(7,10,2),(8,11,1),(9,13,2),(10,11,2),(11,12,2),(12,13,1),(5,12,2)]
        ]
        islands = maps[level-1].map { Island(x:$0.0,y:$0.1) }
        demand = Array(repeating:0,count:islands.count)
        for (a,b,n) in charts[level-1] { demand[a] += n; demand[b] += n }
        spans = []
        for a in islands.indices {
            for b in islands.indices where b > a {
                let u = islands[a], v = islands[b]
                if u.x == v.x {
                    if !islands.contains(where: { $0.x == u.x && $0.y > min(u.y,v.y) && $0.y < max(u.y,v.y) }) {
                        spans.append(Span(a:a,b:b,bridges:0))
                    }
                } else if u.y == v.y && !islands.contains(where: { $0.y == u.y && $0.x > min(u.x,v.x) && $0.x < max(u.x,v.x) }) {
                    spans.append(Span(a:a,b:b,bridges:0))
                }
            }
        }
        let maxX = islands.map { $0.x }.max() ?? 4, maxY = islands.map { $0.y }.max() ?? 4
        xyScale = min(399/Double(maxX),310/Double(maxY))
        originX = 293-Double(maxX)*xyScale/2; originY = 284-Double(maxY)*xyScale/2
        anchor = nil; cursor = 0
    }
    private func degree(_ i: Int) -> Int { spans.filter { $0.a == i || $0.b == i }.reduce(0) { $0+$1.bridges } }
    private func coords(_ i: Int) -> (Double, Double) {
        (originX+Double(islands[i].x)*xyScale, originY+Double(islands[i].y)*xyScale)
    }
    private func cross(_ s: Span, _ t: Span) -> Bool {
        let a = islands[s.a], b = islands[s.b], c = islands[t.a], d = islands[t.b]
        if a.y == b.y && c.x == d.x {
            return c.x > min(a.x,b.x) && c.x < max(a.x,b.x) && a.y > min(c.y,d.y) && a.y < max(c.y,d.y)
        }
        if a.x == b.x && c.y == d.y {
            return a.x > min(c.x,d.x) && a.x < max(c.x,d.x) && c.y > min(a.y,b.y) && c.y < max(a.y,b.y)
        }
        return false
    }
    private func choose(_ i: Int, erase: Bool) {
        cursor = i
        guard let start = anchor else { anchor = i; return }
        if i == start { anchor = nil; return }
        guard let k = spans.firstIndex(where: { ($0.a == start && $0.b == i) || ($0.b == start && $0.a == i) }) else {
            hint = "须选直线相望的邻岛"; anchor = i; return
        }
        let s = spans[k]
        if !erase && s.bridges == 0 && spans.contains(where: { $0.bridges > 0 && cross(s,$0) }) {
            hint = "航道相交，此处不能架桥"; anchor = nil; return
        }
        if erase || s.bridges == 2 { spans[k].bridges = 0 }
        else if degree(i) < demand[i] && degree(start) < demand[start] { spans[k].bridges += 1 }
        else if s.bridges > 0 { spans[k].bridges = 0 }
        else { hint = "岛上接口已满"; anchor = nil; return }
        hint = ""; anchor = nil
    }
    override func valid() -> Bool {
        guard islands.indices.allSatisfy({ degree($0) == demand[$0] }) else { return false }
        var seen: Set<Int> = [0], queue = [0]
        while let i = queue.popLast() {
            for s in spans where s.bridges > 0 && (s.a == i || s.b == i) {
                let j = s.a == i ? s.b : s.a
                if seen.insert(j).inserted { queue.append(j) }
            }
        }
        return seen.count == islands.count
    }
    override func play(_ f: InputFrame) {
        if f.pressed.contains(.click) || f.pressed.contains(.secondary) {
            for i in islands.indices {
                let (x,y) = coords(i)
                if hypot(x-f.x,y-f.y) <= 27 { choose(i,erase:f.pressed.contains(.secondary)); return }
            }
        }
        for (key,dx,dy) in [(Button.left,-1,0),(.right,1,0),(.up,0,-1),(.down,0,1)] where f.pressed.contains(key) {
            let p = islands[cursor]
            var best = cursor, distance = Int.max
            for s in spans where s.a == cursor || s.b == cursor {
                let target = s.a == cursor ? s.b : s.a, q = islands[target]
                let x = q.x-p.x, y = q.y-p.y, d = abs(x)+abs(y)
                if x*dx+y*dy > 0 && x*dy-y*dx == 0 && d < distance { best = target; distance = d }
            }
            cursor = best
        }
        if f.pressed.contains(.action) { choose(cursor,erase:false) }
        if f.pressed.contains(.alt) { anchor = nil }
    }
    override func paint(_ c: Canvas) {
        c.rect(48,78,495,427,0x104150)
        for y in stride(from: 91, to: 501, by: 15) {
            for x in stride(from: 55, to: 540, by: 20) {
                let xx = Double(x)+3*sin(Double(y+x)), yy = Double(y)
                c.line(xx,yy,xx+5,yy-1,1,0x519c9e,0.40)
            }
        }
        for s in spans where s.bridges > 0 {
            let (ax,ay) = coords(s.a), (bx,by) = coords(s.b)
            for offset in (s.bridges == 2 ? [-5.0,5.0] : [0.0]) {
                let dx = ax == bx ? offset : 0, dy = ay == by ? offset : 0
                c.line(ax+dx,ay+dy,bx+dx,by+dy,6,0x745841)
                c.line(ax+dx,ay+dy,bx+dx,by+dy,3,0xf1c381)
            }
        }
        for i in islands.indices {
            let (x,y) = coords(i), done = degree(i) == demand[i]
            if anchor == i || cursor == i { c.circle(x,y,26,anchor == i ? 0xf5a95a : 0x74cbbb) }
            c.circle(x,y,21,0x233942); c.circle(x,y-1,18,done ? 0x92cb9d : 0xf1dab0)
            c.text("\(demand[i])",x-7,y-15,23,ink)
        }
        info(c,"群岛航道",["两岛只能沿直线相望。","反复连同一对岛可加倍或拆桥。","全部满足桥数后须并入同一片网。"])
        c.text("岛屿    \(islands.count)",611,280,22,accent)
        c.text("当前岛    \(degree(cursor)) / \(demand[cursor]) 座桥",611,323,18,0xd7eae3)
        c.text(anchor == nil ? "先选择起点岛" : "再选择一座邻岛",611,363,16,quiet)
    }
}

private final class BSlither: BDesk {
    private struct Edge { let a: Int; let b: Int; var mark: Int }
    private var n = 0
    private var edges: [Edge] = []
    private var clues: [Int] = []
    private var cellEdges: [[Int]] = []
    private var cursor = 0
    private var side = 1.0, startX = 0.0, startY = 0.0
    init(_ level: Int) { super.init(level,"数回","SLITHERLINK   /   环线档案",0x83c7e6); reset() }
    override var stateKey: String { "\(edges.map { $0.mark })|\(misses)|\(outcome.rawValue)" }
    override var score: Int { edges.reduce(0) { $0+($1.mark == 1 ? 5 : 0) } }
    override func reset() {
        let sheets = [
            ["0000","0110","0111","0010"],
            ["00100","01110","11100","01110","00010"],
            ["011000","011100","001110","011110","011110","000100"]
        ]
        // A filled island defines a closed sample boundary. Interior zeroes must
        // reach the outside so that the required walk is a single circuit.
        let sheet = sheets[level-1]
        n = sheet.count
        let body = sheet.joined().map { $0 == "1" }
        let vertices = n+1, horizontal = n*vertices
        edges = []
        for r in 0...n { for col in 0..<n {
            let a = r*vertices+col
            edges.append(Edge(a:a,b:a+1,mark:0))
        } }
        for r in 0..<n { for col in 0...n {
            let a = r*vertices+col
            edges.append(Edge(a:a,b:a+vertices,mark:0))
        } }
        func filled(_ r: Int, _ col: Int) -> Bool {
            (0..<n).contains(r) && (0..<n).contains(col) && body[r*n+col]
        }
        let hiddenClues = [[1,4,7,11],[1,4,7,11,14,17,21,24],[1,4,7,11,14,17,21,24,27,30,31,34]]
        let hidden = Set(hiddenClues[level-1])
        clues = []; cellEdges = []
        for r in 0..<n { for col in 0..<n {
            let center = filled(r,col)
            let number = [(r-1,col),(r+1,col),(r,col-1),(r,col+1)].filter { filled($0.0,$0.1) != center }.count
            let blank = hidden.contains(r*n+col)
            clues.append(blank ? -1 : number)
            cellEdges.append([r*n+col,(r+1)*n+col,horizontal+r*vertices+col,horizontal+r*vertices+col+1])
        } }
        side = min(75,354.0/Double(n)); startX = 292-side*Double(n)/2; startY = 285-side*Double(n)/2
        cursor = 0
    }
    private func pt(_ i: Int) -> (Double,Double) {
        (startX+Double(i%(n+1))*side,startY+Double(i/(n+1))*side)
    }
    private func mid(_ k: Int) -> (Double,Double) {
        let e = edges[k], (ax,ay) = pt(e.a), (bx,by) = pt(e.b)
        return ((ax+bx)/2,(ay+by)/2)
    }
    private func localCount(_ i: Int) -> Int { cellEdges[i].filter { edges[$0].mark == 1 }.count }
    override func valid() -> Bool {
        for i in clues.indices where clues[i] >= 0 && localCount(i) != clues[i] { return false }
        var adjacent = Array(repeating: [Int](),count:(n+1)*(n+1))
        for e in edges where e.mark == 1 { adjacent[e.a].append(e.b); adjacent[e.b].append(e.a) }
        guard let first = adjacent.firstIndex(where: { !$0.isEmpty }),
              adjacent.allSatisfy({ $0.isEmpty || $0.count == 2 }) else { return false }
        var reached: Set<Int> = [first], stack = [first]
        while let v = stack.popLast() {
            for w in adjacent[v] where reached.insert(w).inserted { stack.append(w) }
        }
        return reached.count == adjacent.filter { !$0.isEmpty }.count
    }
    private func toggle(_ k: Int,_ mark: Int) {
        cursor = k; edges[k].mark = edges[k].mark == mark ? 0 : mark; hint = ""
    }
    override func play(_ f: InputFrame) {
        if f.pressed.contains(.click) || f.pressed.contains(.secondary) {
            var best = cursor, shortest = side*0.49
            for k in edges.indices {
                let (x,y) = mid(k), d = hypot(x-f.x,y-f.y)
                if d < shortest { best = k; shortest = d }
            }
            if shortest < side*0.49 { toggle(best,f.pressed.contains(.secondary) ? 2 : 1) }
            return
        }
        if f.pressed.contains(.right) { cursor = (cursor+1)%edges.count }
        if f.pressed.contains(.left) { cursor = (cursor+edges.count-1)%edges.count }
        if f.pressed.contains(.down) || f.pressed.contains(.up) {
            let (x,y) = mid(cursor), sign = f.pressed.contains(.down) ? 1.0 : -1.0
            var shortest = Double.greatestFiniteMagnitude, best = cursor
            for k in edges.indices {
                let (a,b) = mid(k), dy = (b-y)*sign
                if dy > 0 {
                    let distance = abs(a-x)+dy*1.01
                    if distance < shortest { best = k; shortest = distance }
                }
            }
            cursor = best
        }
        if f.pressed.contains(.action) { toggle(cursor,1) }
        if f.pressed.contains(.alt) { toggle(cursor,2) }
    }
    override func paint(_ c: Canvas) {
        c.rect(47,78,496,425,0xdde5e5)
        c.rect(54,85,482,411,0xf0ede2)
        for i in clues.indices where clues[i] >= 0 {
            let x = startX+(Double(i%n)+0.5)*side, y = startY+(Double(i/n)+0.5)*side
            let total = localCount(i)
            let color: UInt32 = total > clues[i] ? 0xc74735 : total == clues[i] ? 0x317875 : ink
            c.text("\(clues[i])",x-side*0.12,y-side*0.25,side*0.40,color)
        }
        for (k,e) in edges.enumerated() {
            let (ax,ay) = pt(e.a), (bx,by) = pt(e.b), (x,y) = mid(k)
            c.line(ax,ay,bx,by,e.mark == 1 ? 7 : 1,e.mark == 1 ? 0x267fa0 : 0xc1c8c5)
            if e.mark == 2 {
                c.line(x-4,y-4,x+4,y+4,2,0xb57f68); c.line(x-4,y+4,x+4,y-4,2,0xb57f68)
            }
            if k == cursor { c.circle(x,y,4,0xd78a45) }
        }
        for i in 0..<((n+1)*(n+1)) { let (x,y) = pt(i); c.circle(x,y,3.7,ink) }
        info(c,"单环巡线",["数字是该格四边的线段总数。","环线不可分叉，也不可提前闭合。","空白格不限制边数，右键可标叉。"])
        let given = clues.indices.filter { clues[$0] >= 0 }
        let met = given.filter { localCount($0) == clues[$0] }.count
        c.text("已满足提示",611,275,17,quiet)
        c.text("\(met) / \(given.count)",611,307,31,accent)
        c.line(613,377,653,377,6,0x63b5d4)
        c.text("环线",669,364,17,0xe1ece9)
        c.text("×   排除",758,364,17,0xe1ece9)
    }
}
