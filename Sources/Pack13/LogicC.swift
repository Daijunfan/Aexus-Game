import Foundation
import OldGamesArcadeCore

enum LogicC {
    static let games: [Cartridge] = [
        Cartridge("pack13-09", "数墙", "Nurikabe", "数字逻辑", "左键涂海，右键圈定岛屿。所有海格须相连，不可形成 2×2 海面；每个岛只含一个等于面积的数字。", make: { CIslands($0) }, demo: { CDemo.input($0, size: 5, cells: [2, 7, 8, 13]) }),
        Cartridge("pack13-10", "点灯", "Akari", "数字逻辑", "点击白格装灯或拆灯，右键作排除标记。照亮全场，灯光不可互照，黑墙数字指定相邻灯数。", make: { CLamps($0) }, demo: { CDemo.input($0, size: 5, cells: [0, 7, 16]) }),
        Cartridge("pack13-11", "不等号", "Futoshiki", "数字逻辑", "点击空格逐次填数，右键倒选。每行每列放齐各个数字，所有尖角朝向较小一侧。", make: { CInequality($0) }, demo: { CDemo.input($0, size: 4, cells: [1, 1, 2, 3]) }),
        Cartridge("pack13-12", "摩天楼", "Skyscrapers", "数字逻辑", "点击建筑地基升高楼层，右键降低。行列楼高各不相同，路口数字是从该侧可看到的楼数。", make: { CSkyline($0) }, demo: { CDemo.input($0, size: 4, cells: [1, 1, 2, 2]) })
    ]
}

private enum CDemo {
    static func input(_ tick: Int, size: Int, cells: [Int]) -> InputFrame {
        guard tick >= 4, (tick - 4) % 22 == 0 else { return InputFrame() }
        let k = (tick - 4) / 22
        guard cells.indices.contains(k) else { return InputFrame() }
        let p = cells[k], d = 320.0 / Double(size)
        return InputFrame(held: [.click], pressed: [.click],
                          x: 116 + (Double(p % size) + 0.5) * d,
                          y: 106 + (Double(p / size) + 0.5) * d)
    }
}

// Shared input, navigation and board geometry. Each puzzle implements its own rules and rendering.
private class CDesk: ArcadeGame {
    let level: Int
    let n: Int
    let title: String
    let caption: String
    let accent: UInt32
    let sheet: UInt32
    let instructions: [String]
    var cells: [Int]
    var givens: [Int]
    var ripple = 0
    var strikes = 0
    var cursor = 0
    var outcome: Outcome = .playing
    var feedback = ""
    var history: [[Int]] = []
    let x0 = 116.0, y0 = 106.0
    let ink: UInt32 = 0x132B3C
    var d: Double { 320 / Double(n) }
    var score: Int { max(0, cells.indices.filter { cells[$0] != givens[$0] }.count * 12 + (outcome == .won ? 300 : 0) - strikes * 4) }
    var stateKey: String { "\(level)/\(strikes)/\(outcome.rawValue)/" + cells.map(String.init).joined(separator: ",") }

    init(level: Int, n: Int, title: String, caption: String, accent: UInt32, sheet: UInt32, instructions: [String]) {
        self.level = level
        self.n = n
        self.title = title
        self.caption = caption
        self.accent = accent
        self.sheet = sheet
        self.instructions = instructions
        cells = Array(repeating: 0, count: n*n)
        givens = cells
    }

    static func tier(_ level: Int) -> Int { min(3, max(1, level)) }
    func nearby(_ i: Int) -> [Int] {
        var result = [Int]()
        if i % n > 0 { result.append(i - 1) }
        if i % n < n - 1 { result.append(i + 1) }
        if i >= n { result.append(i - n) }
        if i + n < n*n { result.append(i + n) }
        return result
    }
    func origin(_ i: Int) -> (Double, Double) { (x0 + Double(i % n)*d, y0 + Double(i / n)*d) }
    func cellAt(_ x: Double, _ y: Double) -> Int? {
        guard x >= x0, y >= y0, x < x0+320, y < y0+320 else { return nil }
        return Int((y-y0)/d)*n + Int((x-x0)/d)
    }
    func check() -> String? { nil }
    func change(_ i: Int, back: Bool) {}
    func paint(_ c: Canvas) {}
    func legend(_ c: Canvas) {}
    func summary() -> String { "" }
    func undo() {
        if let previous = history.popLast() { cells = previous; feedback = "已撤回上一步" }
    }
    func reset() {
        cells = givens
        history.removeAll()
        strikes = 0
        ripple = 0
        cursor = 0
        outcome = .playing
        feedback = ""
    }
    func submit() {
        if let reason = check() {
            strikes += 1
            feedback = reason
            if strikes >= 3 { outcome = .lost }
        } else {
            outcome = .won
        }
    }
    func step(_ input: InputFrame) {
        ripple = max(0, ripple-1)
        let p = input.pressed
        if outcome != .playing {
            if p.contains(.click) || p.contains(.action) { reset() }
            return
        }
        if p.contains(.left) { cursor = max(0, cursor - (cursor % n > 0 ? 1 : 0)) }
        if p.contains(.right) { cursor = min(n*n-1, cursor + (cursor % n < n-1 ? 1 : 0)) }
        if p.contains(.up) { cursor = cursor >= n ? cursor-n : cursor }
        if p.contains(.down) { cursor = cursor+n < n*n ? cursor+n : cursor }
        let click = p.contains(.click), secondary = p.contains(.secondary)
        if click && input.x >= 520 && input.x < 900 && input.y >= 425 && input.y < 463 {
            if input.x < 680 { submit() } else if input.x < 791 { undo() } else { reset() }
            return
        }
        if p.contains(.p2Action) { submit(); return }
        if p.contains(.p2Alt) { undo(); return }
        if click || secondary {
            guard let i = cellAt(input.x, input.y) else { return }
            cursor = i
        }
        if click || secondary || p.contains(.action) || p.contains(.alt) {
            let before = cells
            change(cursor, back: secondary || p.contains(.alt))
            if cells != before {
                ripple = 24
                history.append(before)
                if history.count > 256 { history.removeFirst() }
                feedback = ""
                if check() == nil { outcome = .won }
            }
        }
    }
    func button(_ c: Canvas, _ x: Double, _ width: Double, _ label: String, _ bright: Bool) {
        c.rect(x, 425, width, 38, bright ? accent : 0x263D4B)
        c.text(label, x+13, 433, 16, bright ? ink : 0xE5ECEC)
    }
    func draw(_ c: Canvas) {
        P13Art.page(c, title, "LOGIC JOURNAL   /   \(n) × \(n)", accent, level)
        c.rect(73, 76, 406, 393, 0x081926)
        c.rect(78, 72, 398, 392, sheet)
        paint(c)
        let (x,y) = origin(cursor)
        if ripple > 0 {
            let alpha = Double(ripple)/90
            c.rect(x+3,y+3,d-6,d-6,0xFFFFFF,alpha)
        }
        let span = d*0.19
        for dx in [0.0, 1.0] {
            for dy in [0.0, 1.0] {
                let u = x+4+dx*(d-8), v = y+4+dy*(d-8)
                c.line(u,v,u+(dx == 0 ? span : -span),v,2.3,0xF07057)
                c.line(u,v,u,v+(dy == 0 ? span : -span),2.3,0xF07057)
            }
        }
        c.text(caption, 521, 87, 20, accent)
        legend(c)
        for (i, line) in instructions.enumerated() {
            c.text(line, 520, 215+Double(i)*27, 15, 0xE9F0EB)
        }
        c.text(summary(), 521, 330, 17, accent)
        c.text("核验余量  \(max(0, 3-strikes)) / 3", 521, 359, 15, 0xD7E1E2)
        if !feedback.isEmpty { c.text(feedback, 521, 386, 14, 0xFFC98F) }
        button(c, 520, 153, "核验答案", true)
        button(c, 680, 105, "撤销", false)
        button(c, 791, 109, "重置", false)
        c.text("方向键选格    主键填写    副键反选", 520, 476, 13, 0xC6D3D5)
        if outcome != .playing { P13Art.result(c, outcome, "R 重新挑战    回车继续") }
    }
}

// Nurikabe: flood-fill both topologies and measure each numbered island independently.
private final class CIslands: CDesk {
    var labels = [Int: Int]()
    init(_ difficulty: Int) {
        let t = CDesk.tier(difficulty)
        super.init(level: t, n: t+4, title: "数墙", caption: "潮汐群岛  /  TIDAL ATLAS",
                   accent: 0x82DCCF, sheet: 0xD6E3CA,
                   instructions: ["岛上的数字就是陆地面积，每岛只容一个数字。", "所有海水须上下左右相通，且没有 2×2 海面。", "左键铺海，右键标陆。空白格核验时视为陆地。"])
        switch t {
        case 1: labels = [1:2, 4:3, 12:1, 21:3, 23:3]
        case 2: labels = [6:2, 3:3, 5:2, 14:4, 18:4, 23:3]
        default: labels = [1:3, 4:1, 6:1, 14:5, 18:1, 20:3, 30:1, 47:5, 42:1, 44:1]
        }
        cursor = 0
    }
    override func change(_ i: Int, back: Bool) {
        guard labels[i] == nil else { return }
        let value = back ? 2 : 1
        cells[i] = cells[i] == value ? 0 : value
    }
    private func component(_ first: Int, sea: Bool, seen: inout Set<Int>) -> [Int] {
        var queue = [first], head = 0
        seen.insert(first)
        while head < queue.count {
            let i = queue[head]
            head += 1
            for j in nearby(i) where (cells[j] == 1) == sea && seen.insert(j).inserted {
                queue.append(j)
            }
        }
        return queue
    }
    override func check() -> String? {
        let seas = cells.indices.filter { cells[$0] == 1 }
        guard let first = seas.first else { return "尚未画出海域" }
        for i in seas where i%n < n-1 && i/n < n-1 {
            if cells[i+1] == 1 && cells[i+n] == 1 && cells[i+n+1] == 1 { return "海中出现了 2×2 的深水区" }
        }
        var seen = Set<Int>()
        if component(first, sea: true, seen: &seen).count != seas.count { return "仍有一片海域与主海域隔绝" }
        for i in cells.indices where !seen.contains(i) {
            let group = component(i, sea: false, seen: &seen)
            let clues = group.compactMap { labels[$0] }
            if clues.count != 1 { return "每座岛都需要恰好一个数字" }
            if clues.first != group.count { return "岛屿面积与数字不符" }
        }
        return nil
    }
    override func summary() -> String { "\(labels.count) 座岛屿     \(cells.filter { $0 == 1 }.count) 格海水" }
    override func paint(_ c: Canvas) {
        for i in cells.indices {
            let (x,y) = origin(i)
            let water = cells[i] == 1
            c.rect(x+1,y+1,d-2,d-2, water ? 0x286876 : 0xF5EACD)
            if water {
                for v in [0.34,0.62] {
                    let u = x+d*0.18, h = y+d*v
                    c.line(u,h,u+d*0.15,h-d*0.06,1.8,0x8CCCCC)
                    c.line(u+d*0.15,h-d*0.06,u+d*0.3,h,1.8,0x8CCCCC)
                    c.line(u+d*0.3,h,u+d*0.48,h-d*0.04,1.8,0x8CCCCC)
                }
            } else if let clue = labels[i] {
                c.circle(x+d/2,y+d/2,d*0.34,0xCAD7A1)
                c.circle(x+d/2,y+d/2,d*0.25,0xDFE7B2)
                c.text("\(clue)",x+d*0.36,y+d*0.23,d*0.43,0x284C41)
            } else if cells[i] == 2 {
                c.line(x+d*0.32,y+d*0.62,x+d*0.48,y+d*0.36,2.4,0x64875E)
                c.line(x+d*0.48,y+d*0.36,x+d*0.66,y+d*0.62,2.4,0x64875E)
            }
        }
    }
    override func legend(_ c: Canvas) {
        c.rect(521, 132, 326, 52, 0x1B525D)
        for i in 0..<13 {
            let x = 531.0+Double(i)*24
            c.line(x,164,x+8,160,2,0x88C9C5)
            c.line(x+8,160,x+17,164,2,0x88C9C5)
        }
        for (x, r) in [(573.0,17.0),(687.0,22.0),(772.0,14.0)] {
            c.circle(x,151,r,0xC0D096)
            c.circle(x+2,148,r*0.62,0xDEE5B9)
        }
    }
}

// Each wall plan admits a single valid light placement. An unnumbered wall uses -1.
private final class CLamps: CDesk {
    var walls = [Int: Int]()
    init(_ difficulty: Int) {
        let t = CDesk.tier(difficulty)
        super.init(level: t, n: t+4, title: "点灯", caption: "灯房夜班  /  LIGHTHOUSE",
                   accent: 0xFFD77A, sheet: 0x283944,
                   instructions: ["灯光可沿直线穿过白格，遇墙停止。", "灯与灯不能互照；标数墙的邻灯数须恰好相等。", "左键开关灯泡，右键打叉排除。点亮全部白格。"])
        let plans: [[Int: Int]] = [
            [1:-1, 6:-1, 8:3, 10:0, 12:-1, 17:3, 20:-1, 21:2],
            [7:0, 22:3, 24:-1, 25:-1, 32:2, 34:0, 35:0],
            [9:-1, 12:1, 14:0, 21:2, 27:1, 32:-1, 34:-1, 36:-1, 38:-1, 43:-1, 46:0, 47:2]
        ]
        walls = plans[t-1]
    }
    func rays(_ i: Int) -> [Int] {
        var result = [Int]()
        let row = i/n, col = i%n
        for (dx,dy) in [(0,-1),(0,1),(-1,0),(1,0)] {
            var x = col+dx, y = row+dy
            while x >= 0 && x < n && y >= 0 && y < n {
                let j = y*n+x
                if walls[j] != nil { break }
                result.append(j)
                x += dx
                y += dy
            }
        }
        return result
    }
    private func lighting() -> Set<Int> {
        var lit = Set<Int>()
        for i in cells.indices where cells[i] == 1 {
            lit.insert(i)
            lit.formUnion(rays(i))
        }
        return lit
    }
    override func change(_ i: Int, back: Bool) {
        guard walls[i] == nil else { return }
        let mark = back ? 2 : 1
        cells[i] = cells[i] == mark ? 0 : mark
    }
    override func check() -> String? {
        for i in cells.indices where cells[i] == 1 {
            if rays(i).contains(where: { cells[$0] == 1 }) { return "同一条光路上有两盏灯" }
        }
        for (i,need) in walls where need >= 0 {
            if nearby(i).filter({ cells[$0] == 1 }).count != need { return "标数墙周围的灯数不符" }
        }
        return lighting().count == n*n - walls.count ? nil : "仍有走廊处在阴影里"
    }
    override func summary() -> String { "已照亮 \(lighting().count) / \(n*n-walls.count)     灯泡 \(cells.filter { $0 == 1 }.count)" }
    override func paint(_ c: Canvas) {
        let light = lighting()
        for i in cells.indices {
            let (x,y) = origin(i), a = x+d/2, b = y+d/2
            if let need = walls[i] {
                c.rect(x+1,y+1,d-2,d-2,0x182431)
                c.line(x+5,y+4,x+d-5,y+4,2,0x445665)
                if need >= 0 {
                    let satisfied = nearby(i).filter { cells[$0] == 1 }.count == need
                    c.text("\(need)",x+d*0.34,y+d*0.19,d*0.48,satisfied ? 0xA6E3AE : 0xE2E8E3)
                }
                continue
            }
            let lit = light.contains(i)
            c.rect(x+1,y+1,d-2,d-2,lit ? 0xEADCA5 : 0x51616D)
            c.circle(a,b,d*0.045,lit ? 0xC6B77B : 0x6E8190)
            if cells[i] == 1 {
                let bad = rays(i).contains(where: { cells[$0] == 1 })
                c.circle(a,b-d*0.05,d*0.32,bad ? 0xD46F66 : 0xF3CA5E)
                c.circle(a,b-d*0.085,d*0.21,0xFFF8C5)
                c.rect(a-d*0.095,b+d*0.085,d*0.19,d*0.15,0x785C40)
                c.line(a-d*0.08,b+d*0.19,a+d*0.08,b+d*0.19,2,0xB1936B)
            } else if cells[i] == 2 {
                c.line(a-d*0.13,b-d*0.13,a+d*0.13,b+d*0.13,2,0xA88271)
                c.line(a+d*0.13,b-d*0.13,a-d*0.13,b+d*0.13,2,0xA88271)
            }
        }
    }
    override func legend(_ c: Canvas) {
        for i in 0..<8 {
            let x = 521.0+Double(i)*39
            c.rect(x,132,37,50,(i == 4 || i == 7) ? 0x273744 : 0xEAD493)
            if i == 1 || i == 6 {
                c.circle(x+18,153,14,0xF4C960)
                c.circle(x+18,151,9,0xFFFAAD)
                c.rect(x+14,161,8,7,0x725239)
            }
        }
    }
}

private class CQuadrat: CDesk {
    let design: [Int]
    let fixed: Set<Int>
    init(_ difficulty: Int, skyline: Bool) {
        let t = CDesk.tier(difficulty)
        let schemes = ["4321341212432134", "3451245231521432135413425", "631254523146412365145632364521256413"]
        design = schemes[t-1].compactMap { $0.wholeNumberValue }
        let anchors = skyline ? [[8], [8,17], [8,17,33]] : [[8], [8,17], [17,24,33]]
        fixed = Set(anchors[t-1])
        super.init(level: t, n: t+3, title: skyline ? "摩天楼" : "不等号",
                   caption: skyline ? "城市天际线  /  SKYLINE" : "墨迹格纸  /  FUTOSHIKI",
                   accent: skyline ? 0x9CD5EB : 0xF0C780, sheet: skyline ? 0xC6DEDF : 0xECDEBE,
                   instructions: skyline ?
                   ["一行一列内，每种高度的楼都恰好一座。", "从边缘向内看，高楼会挡住后面较矮的楼。", "路口数字给出可见楼数；点击升高，右键降低。"] :
                   ["在每行每列中，各写入 1 至棋盘边长一次。", "尖角指向较小数，开口一侧必须是较大数。", "点击依次加一，右键减一。再次循环可擦除。"])
        for i in fixed where design.indices.contains(i) { givens[i] = design[i] }
        cells = givens
    }
    override func change(_ i: Int, back: Bool) {
        guard !fixed.contains(i) else { return }
        cells[i] = (cells[i]+(back ? n : 1)) % (n+1)
    }
    func line(_ idx: Int, vertical: Bool) -> [Int] {
        (0..<n).map { vertical ? $0*n+idx : idx*n+$0 }
    }
    func latinStatus() -> String? {
        if cells.contains(0) { return "仍有空格，尚未填写完毕" }
        for j in 0..<n {
            for axis in [false,true] {
                let values = line(j, vertical: axis).map { cells[$0] }
                if Set(values).count != n { return axis ? "这一列出现相同的数字" : "这一行出现相同的数字" }
            }
        }
        return nil
    }
    func duplicate(_ i: Int) -> Bool {
        guard cells[i] > 0 else { return false }
        return (line(i/n, vertical: false) + line(i%n, vertical: true)).contains {
            $0 != i && cells[$0] == cells[i]
        }
    }
}

private final class CInequality: CQuadrat {
    var edges = [(Int,Int)]()
    init(_ difficulty: Int) {
        super.init(difficulty, skyline: false)
        for i in cells.indices {
            var candidates = [Int]()
            if i%n < n-1 { candidates.append(i+1) }
            if i+n < n*n { candidates.append(i+n) }
            for j in candidates where (i*11+j*7+level-1)%9 < 3 { edges.append((i,j)) }
        }
    }
    private func edgeFail(_ i: Int, _ j: Int) -> Bool {
        guard cells[i] != 0 && cells[j] != 0 else { return false }
        return design[i] < design[j] ? cells[i] >= cells[j] : cells[i] <= cells[j]
    }
    override func check() -> String? {
        if let why = latinStatus() { return why }
        if edges.contains(where: { edgeFail($0.0,$0.1) }) { return "一处不等号的大小关系相反" }
        return nil
    }
    override func summary() -> String {
        let satisfied = edges.filter { cells[$0.0] > 0 && cells[$0.1] > 0 && !edgeFail($0.0,$0.1) }.count
        return "关系成立  \(satisfied) / \(edges.count)"
    }
    override func paint(_ c: Canvas) {
        for i in cells.indices {
            let (x,y) = origin(i)
            c.rect(x+3.5,y+3.5,d-7,d-7,fixed.contains(i) ? 0xE1CBA2 : 0xFFF6DB)
            c.line(x+d*0.23,y+d*0.78,x+d*0.77,y+d*0.78,1.2,0xDACAA4)
            if cells[i] != 0 {
                c.text("\(cells[i])",x+d*0.35,y+d*0.19,d*0.49,duplicate(i) ? 0xBD4938 : (fixed.contains(i) ? 0x795732 : 0x375E66))
            }
        }
        for (i,j) in edges {
            let (x1,y1) = origin(i), (x2,y2) = origin(j)
            let cx = (x1+x2+d)/2, cy = (y1+y2+d)/2
            let side = d*0.06, polarity = design[i] < design[j] ? -1.0 : 1.0
            let col: UInt32 = edgeFail(i,j) ? 0xC34839 : 0x705437
            c.circle(cx,cy,side*2.8,0xECDEBE)
            if j == i+1 {
                c.line(cx+polarity*side,cy,cx-polarity*side,cy-side*1.3,2.4,col)
                c.line(cx+polarity*side,cy,cx-polarity*side,cy+side*1.3,2.4,col)
            } else {
                c.line(cx,cy+polarity*side,cx-side*1.3,cy-polarity*side,2.4,col)
                c.line(cx,cy+polarity*side,cx+side*1.3,cy-polarity*side,2.4,col)
            }
        }
    }
    override func legend(_ c: Canvas) {
        c.rect(521,132,323,51,0xDED0AB)
        for j in 0..<13 { let x=528.0+Double(j)*25; c.line(x,135,x,180,1,0xC6B790) }
        c.text("1  <  3  >  2",542,137,29,0x4E4D3C)
        c.text("大小关系",723,151,16,0x705737)
    }
}

private final class CSkyline: CQuadrat {
    init(_ difficulty: Int) { super.init(difficulty, skyline: true) }
    private func visible(_ indices: [Int], on heights: [Int]) -> Int {
        var count = 0, top = 0
        for i in indices where heights[i] > top {
            top = heights[i]
            count += 1
        }
        return count
    }
    private func aligned(_ indices: [Int]) -> Bool {
        indices.allSatisfy { cells[$0] > 0 } && visible(indices, on: cells) == visible(indices, on: design)
    }
    override func check() -> String? {
        if let why = latinStatus() { return why }
        for i in 0..<n {
            for axis in [false,true] {
                let a = line(i, vertical: axis)
                if !aligned(a) || !aligned(Array(a.reversed())) { return "街口可见的楼数与标牌不符" }
            }
        }
        return nil
    }
    override func summary() -> String {
        var ok = 0
        for i in 0..<n {
            for axis in [false,true] {
                let a = line(i, vertical: axis)
                if aligned(a) { ok += 1 }
                if aligned(Array(a.reversed())) { ok += 1 }
            }
        }
        return "视线吻合  \(ok) / \(4*n)"
    }
    private func sign(_ c: Canvas, _ cx: Double, _ cy: Double, _ a: [Int]) {
        c.circle(cx,cy,11,aligned(a) ? 0x358271 : 0x3D626C)
        c.text("\(visible(a,on: design))",cx-4.3,cy-9,14,0xF6FBEB)
    }
    override func paint(_ c: Canvas) {
        for i in cells.indices {
            let (x,y) = origin(i), h = cells[i]
            c.rect(x+1,y+1,d-2,d-2,0xAEC4C0)
            c.rect(x+4,y+4,d-8,d-8,h == 0 ? 0xD9E7D6 : 0xCDDECC)
            if h == 0 {
                c.line(x+d*0.35,y+d*0.67,x+d*0.65,y+d*0.67,1.6,0xA2B6A9)
                continue
            }
            let bx = x+d*0.22, baseY = y+d*0.82
            let bh = d*(0.20+Double(h)*0.46/Double(n))
            let bw = d*0.48
            let bad = duplicate(i)
            c.rect(bx+bw,baseY-bh-d*0.06,d*0.10,bh,0x476773)
            c.rect(bx,baseY-bh,bw,bh,bad ? 0xB56257 : (fixed.contains(i) ? 0x526E83 : 0x528795))
            c.rect(bx,baseY-bh-3,bw+1,3,0xC2E4D7)
            for floor in 0..<h {
                let yWin = baseY-Double(floor+1)*(bh/Double(h))+2
                c.rect(bx+bw*0.76,yWin,bw*0.12,2,0xF5E5A2)
            }
            c.text("\(h)",bx+1.5,baseY-min(d*0.35,bh),min(d*0.30,bh-2),0xFFFFED)
        }
        for i in 0..<n {
            let row = line(i,vertical: false), col = line(i,vertical: true)
            let a = x0+(Double(i)+0.5)*d, b = y0+(Double(i)+0.5)*d
            sign(c,x0-17,b,row)
            sign(c,x0+337,b,Array(row.reversed()))
            sign(c,a,y0-16,col)
            sign(c,a,y0+337,Array(col.reversed()))
        }
    }
    override func legend(_ c: Canvas) {
        c.rect(521,127,326,59,0x385967)
        c.circle(804,144,10,0xEEC889)
        let heights = [16,23,15,36,30,46,24,33,17]
        for (i,h) in heights.enumerated() {
            let x = 530+Double(i)*34, y = 182.0-Double(h)
            c.rect(x,y,29,Double(h),0x7CA8AA)
            for level in 0..<(h/9) { c.rect(x+4,y+3+Double(level)*8,16,2,0xD9E4BC) }
        }
    }
}
