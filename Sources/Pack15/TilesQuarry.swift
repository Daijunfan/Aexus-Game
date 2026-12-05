import Foundation
import OldGamesArcadeCore

final class QuarryGame: ArcadeGame {
    private let stage, w, h: Int
    private var grid: [Int], focus: Int, record = 0, lastBonus = 0
    private var dust: [(Int,Int)] = [], age = 0
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    init(_ level: Int) {
        let s = min(3,max(1,level))
        stage = s; w = [12,12,14][s-1]; h = [8,10,10][s-1]
        grid = Array(repeating:0,count:w*h); focus = w*(h-1)
        var dice = TilesDice(330+s)
        // A mixture of horizontal and vertical dominoes makes each opening deal approachable.
        for y in stride(from:0,to:h,by:2) {
            for x in stride(from:0,to:w,by:2) {
                let a = 1+dice.next(s+2), b = 1+dice.next(s+2), i = y*w+x
                grid[i] = a; grid[i+w+1] = b
                if dice.next(2) == 0 { grid[i+1] = a; grid[i+w] = b }
                else { grid[i+1] = b; grid[i+w] = a }
            }
        }
        grid[(h-1)*w] = 1; grid[(h-1)*w+1] = 1; grid[(h-2)*w] = 1
    }
    private var side: Double { h == 8 ? 45 : 37 }
    private var top: Double { h == 8 ? 102 : 93 }
    private func compact() {
        var packed = Array(repeating:0,count:grid.count), target = 0
        for x in 0..<w {
            let blocks = (0..<h).map { grid[$0*w+x] }.filter { $0 != 0 }
            guard !blocks.isEmpty else { continue }
            for (k,v) in blocks.enumerated() { packed[(h-blocks.count+k)*w+target] = v }
            target += 1
        }
        grid = packed
    }
    private func dig(_ i: Int) {
        guard grid.indices.contains(i), grid[i] != 0 else { return }
        let group = tileFlood(i,grid,w,h)
        guard group.count >= 2 else { return }
        dust = group.map { ($0,grid[$0]) }; age = 34
        for j in group { grid[j] = 0 }
        record = max(record,group.count); lastBonus = 5*group.count + (group.count-2)*(group.count-2)
        score += lastBonus
        compact()
        if grid.allSatisfy({$0 == 0}) { score += 1000; outcome = .won; return }
        if !grid.indices.contains(where: { i in
            grid[i] != 0 && tileNeighbors(i,w,h).contains(where: { grid[$0] == grid[i] })
        }) { outcome = .lost }
    }
    var stateKey: String { grid.map { String($0) }.joined() + "/\(score)" }
    func step(_ input: InputFrame) {
        if age > 0 { age -= 1 }
        guard outcome == .playing else { return }
        focus = tileNudge(input,focus,w,h)
        if input.pressed.contains(.click), let i = tileCell(input,71,top,side,w,h) { focus = i; dig(i) }
        else if input.pressed.contains(.action) { dig(focus) }
    }
    private func gem(_ c: Canvas, _ kind: Int, _ x: Double, _ y: Double) {
        let d = side-3, col = tileInk(kind), m = d/2
        c.rect(x,y,d,d,0x191929); c.rect(x+1,y+1,d-2,d-5,col)
        c.line(x+3,y+3,x+d-4,y+3,2,0xffffff,0.65)
        c.line(x+d-4,y+6,x+d-4,y+d-6,2,0x101220,0.3)
        let cx = x+m, cy = y+m-1
        switch kind {
        case 1: c.line(cx-7,cy,cx,cy-7,2,0x713c55); c.line(cx,cy-7,cx+7,cy,2,0x713c55); c.line(cx+7,cy,cx,cy+7,2,0x713c55); c.line(cx,cy+7,cx-7,cy,2,0x713c55)
        case 2: c.circle(cx,cy,8,0x34718b); c.circle(cx,cy,5,col)
        case 3: c.line(cx-6,cy+5,cx,cy-7,2,0x986a36); c.line(cx,cy-7,cx+6,cy+5,2,0x986a36); c.line(cx+6,cy+5,cx-6,cy+5,2,0x986a36)
        case 4: c.line(cx-7,cy,cx+7,cy,3,0x53754b); c.line(cx,cy-7,cx,cy+7,3,0x53754b)
        default: tilesFrame(c,cx-5,cy-5,10,10,0x715c86)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x282138)
        for k in 0..<18 {
            let x = Double(k*59), up = Double(350-(k*23)%78)
            c.line(x,540,x+41,up,9,0x51405a); c.line(x+41,up,x+67,540,6,0x392e49)
        }
        c.text("同色消除",62,20,29,0xffdba7); c.text("SAME GAME   /   矿晶采掘",214,34,16,0xb5a6c5)
        c.rect(60,top-9,Double(w)*side+20,Double(h)*side+18,0x181725)
        let region = grid[focus] == 0 ? Set<Int>() : tileFlood(focus,grid,w,h)
        for i in grid.indices {
            let x = 71+Double(i%w)*side, y = top+Double(i/w)*side
            if grid[i] != 0 {
                gem(c,grid[i],x,y)
                if region.count > 1 && region.contains(i) { tilesFrame(c,x+2,y+2,side-8,side-10,0xffedce) }
            }
            if i == focus { tilesFrame(c,x,y,side-2,side-2,0xffffff) }
        }
        if age > 0 {
            let phase = Double(34-age)/34
            for (i,col) in dust {
                let x = 71+(Double(i%w)+0.5)*side, y = top+(Double(i/w)+0.5)*side
                for j in 0..<4 {
                    let a = Double(j)*1.57 + Double(i%7)
                    c.circle(x+cos(a)*phase*24,y+sin(a)*phase*24+14*phase*phase,3,tileInk(col),1-phase)
                }
            }
        }
        c.text(["紫晶矿脉","辉石断层","熔岩深井"][stage-1],670,103,30,0xffe0ba)
        c.line(671,159,906,159,2,0xbd917e)
        c.text("本局得分",671,188,16,0xcbb9c7); c.text("\(score)",671,213,39,0xffedcf)
        c.text("最大矿簇   \(record)",671,294,19,0xe4cbb9)
        c.text("上次采得   +\(lastBonus)",671,329,19,0xe4cbb9)
        c.text("余下矿晶   \(grid.filter { $0 != 0 }.count)",671,365,19,0xe4cbb9)
        c.text("采空矿井可获额外 1000 分",671,426,16,0xdcbca6)
        tilesResult(c,outcome)
    }
}
