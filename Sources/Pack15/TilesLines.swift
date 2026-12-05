import Foundation
import OldGamesArcadeCore

final class LinesGarden: ArcadeGame {
    private let stage: Int
    private var dice: TilesDice
    private var board = Array(repeating:0,count:81), forecast: [Int] = []
    private var focus = 40, picked: Int?, blooms = 0
    private var trail: [Int] = [], glow = 0
    private var status = "沿空格移动一颗彩球"
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    init(_ level: Int) {
        let s = min(3,max(1,level))
        stage = s; dice = TilesDice(506+s)
        for col in 0..<4 { board[27+col] = 1 }
        board[40] = 1
        for _ in 0..<(3+s*3) {
            let cells = board.indices.filter { board[$0] == 0 && $0 != 31 && $0 != 30 && $0 != 32 }
            if !cells.isEmpty { let i = cells[dice.next(cells.count)]; board[i] = 2+dice.next(s+2) }
        }
        forecast = (0..<3).map { _ in dice.next(4+s)+1 }
    }
    private func path(_ a: Int, _ b: Int) -> [Int] {
        guard board[b] == 0 else { return [] }
        var queue = [a], back = [a:a], k = 0
        while k < queue.count {
            let i = queue[k]; k += 1
            if i == b {
                var route = [i], p = i
                while p != a, let parent = back[p] { route.append(parent); p = parent }
                return Array(route.reversed())
            }
            for j in tileNeighbors(i,9,9) where board[j] == 0 && back[j] == nil {
                back[j] = i; queue.append(j)
            }
        }
        return []
    }
    private func harvest() -> Bool {
        var gone = Set<Int>(), made = 0
        for i in board.indices where board[i] > 0 {
            let col = board[i], x = i%9, y = i/9
            for (dx,dy) in [(1,0),(0,1),(1,1),(-1,1)] {
                let px = x-dx, py = y-dy
                if (0..<9).contains(px), (0..<9).contains(py), board[py*9+px] == col { continue }
                var run: [Int] = [], a = x, b = y
                while (0..<9).contains(a), (0..<9).contains(b), board[b*9+a] == col {
                    run.append(b*9+a); a += dx; b += dy
                }
                if run.count >= 5 { gone.formUnion(run); made += 1 }
            }
        }
        for i in gone { board[i] = 0 }
        if made > 0 { blooms += made; score += 10*gone.count + 20*max(0,gone.count-5); status = "成线  +\(gone.count*10)" }
        return made > 0
    }
    private func choose(_ i: Int) {
        if board[i] != 0 {
            picked = picked == i ? nil : i; status = "选择一个空位"; return
        }
        guard let start = picked else { return }
        let route = path(start,i)
        guard !route.isEmpty else { status = "此路不通"; return }
        trail = route; glow = 54
        board[i] = board[start]; board[start] = 0; picked = nil
        if !harvest() {
            status = "新长出三颗彩球"
            for col in forecast {
                let free = board.indices.filter { board[$0] == 0 }
                if free.isEmpty { break }
                board[free[dice.next(free.count)]] = col
            }
            forecast = (0..<3).map { _ in dice.next(4+stage)+1 }
            _ = harvest()
        }
        if blooms >= stage*2+1 { outcome = .won }
        else if !board.contains(0) { outcome = .lost }
    }
    var stateKey: String { board.map { String($0) }.joined() + "/\(blooms)/\(picked ?? -1)" }
    func step(_ input: InputFrame) {
        if glow > 0 { glow -= 1 }
        guard outcome == .playing else { return }
        focus = tileNudge(input,focus,9,9)
        if input.pressed.contains(.click), let i = tileCell(input,174,70,48,9,9) { focus = i; choose(i) }
        else if input.pressed.contains(.action) { choose(focus) }
    }
    private func ball(_ c: Canvas, _ x: Double, _ y: Double, _ col: Int, _ r: Double) {
        c.circle(x+1,y+3,r,0x152735); c.circle(x,y,r,tileInk(col)); c.circle(x-r/3,y-r/3,r*0.26,0xffffff,0.75)
        for j in 0..<col {
            let a = Double(j) * 2 * Double.pi / Double(col)
            c.circle(x+cos(a)*r*0.39,y+sin(a)*r*0.39,1.5,0x263c4a,0.8)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x132634); c.rect(0,0,135,540,0x1c3445)
        for j in 0..<15 { let y = 20+Double(j)*34; c.line(0,y,133,y-32,1,0x315467) }
        c.text("彩 球",24,72,27,0xf2f3d9); c.text("连 珠",24,112,27,0xf2f3d9)
        c.text("COLOR",26,191,15,0x8ecaba); c.text("LINES",26,214,15,0x8ecaba)
        c.text("连线温室  /  第 \(stage) 区",174,22,23,0xe4ebd7)
        c.rect(169,65,442,442,0x547174)
        for i in board.indices {
            let x = 174+Double(i%9)*48, y = 70+Double(i/9)*48
            c.rect(x,y,47,47,(i+i/9)%2 == 0 ? 0x253e4a : 0x2c4652)
            c.circle(x+24,y+24,1.5,0x81a7aa)
            if board[i] > 0 { ball(c,x+24,y+24,board[i],17) }
            if i == picked || i == focus { tilesFrame(c,x+2,y+2,43,43,i == picked ? 0xffdf86 : 0x9ccdc6) }
        }
        if glow > 0 {
            for i in trail { c.circle(174+(Double(i%9)+0.5)*48,70+(Double(i/9)+0.5)*48,3,0xffe397,Double(glow)/54) }
        }
        c.text("下一轮",671,95,20,0xa6cbbb)
        for (k,col) in forecast.enumerated() { ball(c,697+Double(k)*53,161,col,18) }
        c.line(670,213,902,213,1,0x698d88)
        c.text("已完成连线",671,240,17,0xa6cbbb)
        c.text("\(blooms) / \(stage*2+1)",671,270,39,0xffe5ad)
        c.text("得分   \(score)",671,345,22,0xe4ebd7)
        c.text(status,671,421,17,0xa6cbbb)
        tilesResult(c,outcome)
    }
}
