import Foundation
import OldGamesArcadeCore

final class DropClinic: ArcadeGame {
    private struct Cell {
        let color: Int
        let virus: Bool
        let bond: Int
    }
    let level: Int
    var score = 0
    var outcome: Outcome = .playing
    private var board = Array<Cell?>(repeating:nil,count:128)
    private var x = 3, y = 0, turn = 0, serial = 1
    private var colors = [1,2], next = [3,2], clock = 0
    private var chain = 0, flash = 0, hits = Set<Int>()
    private var controls = DropControls()
    private var rng: DropRandom
    private let directions = [(1,0),(0,-1),(-1,0),(0,1)]

    init(_ challenge: Int) {
        level = min(3,max(1,challenge))
        rng = DropRandom(seed:UInt64(1919+level))
        for col in 0..<8 {
            for layer in 0..<level where (col+layer)%3 != 2 {
                let row = 15-layer*2-(col%2)
                let color = (col + col/3 + 2*layer)%3 + 1
                board[row*8+col] = Cell(color:color,virus:true,bond:0)
            }
        }
        // A three-virus column teaches the effect of a vertical red half.
        for row in 13...15 { board[row*8] = Cell(color:1,virus:true,bond:0) }
    }
    private var remaining: Int { board.compactMap { $0 }.filter { $0.virus }.count }
    var stateKey: String {
        let field = board.map { node -> String in
            guard let n=node else { return "." }
            return "\(n.color)/\(n.virus ? -1 : n.bond)"
        }.joined(separator:",")
        return "\(field)|\(x),\(y),\(turn)|\(colors)|\(score)"
    }
    private func pair(_ col:Int,_ row:Int,_ dir:Int) -> [(Int,Int)] {
        [(col,row),(col+directions[dir].0,row+directions[dir].1)]
    }
    private func fits(_ col:Int,_ row:Int,_ dir:Int) -> Bool {
        for (xx,yy) in pair(col,row,dir) {
            guard (0..<8).contains(xx), (0..<16).contains(yy), board[yy*8+xx] == nil else { return false }
        }
        return true
    }
    private func move(_ dx:Int,_ dy:Int) -> Bool {
        guard fits(x+dx,y+dy,turn) else { return false }
        x += dx; y += dy; return true
    }
    private func rotate() {
        let d=(turn+1)%4
        for (dx,dy) in [(0,0),(0,1),(-1,0),(1,0),(0,-1)] where fits(x+dx,y+dy,d) {
            x += dx; y += dy; turn=d; return
        }
    }
    private func scan() {
        hits = dropMatches(board.map { $0?.color ?? 0 },8,16,4)
        if !hits.isEmpty { chain += 1; flash=25; return }
        if remaining == 0 { outcome = .won; return }
        colors=next; next=[rng.color(3),rng.color(3)]
        x=3; y=0; turn=0; clock=0
        if !fits(x,y,turn) { outcome = .lost }
    }
    private func gravity() {
        var moved = true
        while moved {
            moved = false
            var visited = Set<Int>()
            for i in (0..<board.count).reversed() {
                guard let n = board[i], !n.virus, visited.insert(n.bond).inserted else { continue }
                let parts = board.indices.filter { board[$0]?.bond == n.bond }
                let canFall = parts.allSatisfy { p in
                    let below = p+8
                    return below < 128 && (board[below] == nil || board[below]?.bond == n.bond)
                }
                if canFall {
                    for p in parts.reversed() { board[p+8]=board[p]; board[p]=nil }
                    moved=true
                }
            }
        }
    }
    private func lock() {
        for (k,position) in pair(x,y,turn).enumerated() {
            board[position.1*8+position.0]=Cell(color:colors[k],virus:false,bond:serial)
        }
        serial += 1; chain=0; scan()
    }
    func step(_ input:InputFrame) {
        guard outcome == .playing else { return }
        controls.tick(input)
        if flash > 0 {
            flash -= 1
            if flash == 0 {
                for p in hits {
                    score += (board[p]?.virus == true ? 200 : 20)*chain
                    board[p]=nil
                }
                gravity(); scan()
            }
            return
        }
        if controls.tap(.left,input) { _ = move(-1,0) }
        if controls.tap(.right,input) { _ = move(1,0) }
        if input.pressed.contains(.click), let dest = dropCell(input.x,start:367,size:25,count:8) {
            while x != dest { if !move(x < dest ? 1 : -1,0) { break } }
        }
        if !input.pressed.isDisjoint(with:[.up,.action,.click]) { rotate() }
        if !input.pressed.isDisjoint(with:[.alt,.secondary]) {
            while move(0,1) { score += 1 }
            lock(); return
        }
        clock += 1
        if clock >= (input.held.contains(.down) ? 4 : 77-level*13) || input.pressed.contains(.down) {
            clock=0; if !move(0,1) { lock() }
        }
    }
    private func virus(_ c: Canvas,_ xx:Double,_ yy:Double,_ r:Double,_ col:Int) {
        let pigment = DropArt.pigment(col)
        for j in 0..<7 {
            let a=Double(j)*2*Double.pi/7
            c.line(xx+cos(a)*r*0.6,yy+sin(a)*r*0.6,xx+cos(a)*r*1.10,yy+sin(a)*r*1.10,r*0.19,pigment)
        }
        c.circle(xx,yy,r*0.85,pigment)
        c.circle(xx-r*0.28,yy-r*0.14,r*0.20,0xfff9e6); c.circle(xx+r*0.27,yy-r*0.14,r*0.20,0xfff9e6)
        c.circle(xx-r*0.22,yy-r*0.11,r*0.11,0x10273a); c.circle(xx+r*0.21,yy-r*0.11,r*0.11,0x10273a)
        c.line(xx-r*0.25,yy+r*0.38,xx+r*0.25,yy+r*0.29,r*0.11,0x253243)
    }
    private func pill(_ c: Canvas,_ xx:Double,_ yy:Double,_ col:Int) {
        c.circle(xx,yy,11.4,0x1e344b); c.circle(xx,yy-1,10.6,DropArt.pigment(col))
        c.line(xx-5,yy-5,xx-1,yy-7,2.7,0xffffff,0.83)
        if col == 2 { c.circle(xx,yy+2,2.0,0x2e5689) }
        if col == 3 { c.line(xx-3,yy+2,xx+3,yy+2,1.5,0xa07229) }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x123844)
        for j in 0..<12 { c.line(0,Double(j)*49,960,Double(j)*49,1,0x22505c) }
        for j in 0..<22 { c.line(Double(j)*49,0,Double(j)*49,540,1,0x22505c) }
        c.text("VIRUS LAB",51,63,37,0xdff6e7); c.text("胶 囊 诊 疗 室",55,117,18,0x95dbce)
        c.rect(58,181,235,140,0x0b2837); c.rect(63,186,225,130,0x173f4b)
        for i in 0..<3 { virus(c,101+74*Double(i),244,23,1+i) }
        c.text("培养皿   /   观察中",97,282,14,0xa4d9cb)
        c.rect(429,36,76,64,0x9bd7d6); c.rect(435,36,64,72,0x10293c)
        c.line(426,37,509,37,6,0xd3e9df)
        c.rect(358,83,218,416,0xa5d5d4); c.rect(362,87,210,408,0x436a7d)
        c.rect(367,91,200,400,0x101c32)
        for i in board.indices {
            let cx=379.5+Double(i%8)*25, cy=103.5+Double(i/8)*25
            c.circle(cx,cy,0.8,0x85ada8,0.45)
            guard let n=board[i] else { continue }
            if n.virus { virus(c,cx,cy,10.7,n.color) }
            else {
                for delta in [-8,8,-1,1] {
                    let j=i+delta
                    guard board.indices.contains(j), abs(i%8-j%8) <= 1, board[j]?.bond == n.bond else { continue }
                    c.line(cx,cy,cx+12.5*Double(j%8-i%8),cy+12.5*Double(j/8-i/8),18,DropArt.pigment(n.color))
                }
                pill(c,cx,cy,n.color)
            }
            if hits.contains(i),flash%10 < 6 { c.circle(cx,cy,11,0xffffff,0.60) }
        }
        if flash == 0, outcome == .playing {
            let pts=pair(x,y,turn)
            for (k,p) in pts.enumerated() {
                let cx=379.5+25*Double(p.0), cy=103.5+25*Double(p.1)
                let q=pts[1-k]
                c.line(cx,cy,cx+12.5*Double(q.0-p.0),cy+12.5*Double(q.1-p.1),18,DropArt.pigment(colors[k]))
                pill(c,cx,cy,colors[k])
            }
        }
        c.text("下一剂",637,105,18,0xa3e0cb)
        c.line(651,161,679,161,18,0xaeccd0); pill(c,651,161,next[0]); pill(c,677,161,next[1])
        DropArt.value(c,"病毒剩余","\(remaining)",637,219,0xa3e0cb)
        DropArt.value(c,"研究得分","\(score)",637,313,0xa3e0cb)
        c.text("实验组  0\(level)",57,414,19,0xa4d9cb)
        DropArt.veil(c,outcome,"病毒全部清除","瓶口已被胶囊堵住")
    }
}
