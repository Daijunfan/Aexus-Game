import Foundation
import OldGamesArcadeCore

// 0 = empty, 1...7 = active, 11...17 = cracked shell, 21...27 = sealed.
final class FactorDiscs: ArcadeGame {
    private let level: Int
    private var rng: UInt32
    private var grid = Array(repeating: 0, count: 49)
    private var next = [1,4,2]
    private var remaining = 0, harvest = 0, cursor = 3, cascade = 0
    private var pending = Set<Int>(), delay = 0, stage = 0
    private var banner = "Drop a number"
    var score = 0
    var outcome = Outcome.playing
    private var quota: Int { [14,22,32][level-1] }
    private var interval: Int { [10,8,6][level-1] }
    init(_ difficulty: Int) {
        level = max(1,min(3,difficulty))
        rng = UInt32(2321*level)
        remaining = [10,8,6][level-1]
        for x in [0,1,5,6] { grid[42+x] = [3,5,4,6,4,3,7][x] }
        if level > 1 { grid[35] = 22; grid[41] = 14 }
        if level == 3 { grid[36] = 25; grid[40] = 16 }
    }
    private func number() -> Int {
        rng = rng &* 1664525 &+ 1013904223
        return 1 + Int((rng >> 11) % 7)
    }
    private func neighbors(_ i: Int) -> [Int] {
        var n: [Int] = []
        if i%7>0 { n.append(i-1) }; if i%7<6 { n.append(i+1) }
        if i>=7 { n.append(i-7) }; if i<42 { n.append(i+7) }
        return n
    }
    private func matches() -> Set<Int> {
        var result = Set<Int>()
        for i in grid.indices where (1...7).contains(grid[i]) {
            let x = i%7, y = i/7
            var left = x, right = x, top = y, bottom = y
            while left>0 && grid[y*7+left-1] != 0 { left -= 1 }
            while right<6 && grid[y*7+right+1] != 0 { right += 1 }
            while top>0 && grid[(top-1)*7+x] != 0 { top -= 1 }
            while bottom<6 && grid[(bottom+1)*7+x] != 0 { bottom += 1 }
            if grid[i] == right-left+1 || grid[i] == bottom-top+1 { result.insert(i) }
        }
        return result
    }
    private func compress() {
        for x in 0..<7 {
            let a = (0..<7).map { grid[$0*7+x] }.filter { $0 != 0 }
            let pad = 7-a.count
            for y in 0..<7 { grid[y*7+x] = y<pad ? 0 : a[y-pad] }
        }
    }
    private func check() {
        pending = matches()
        if !pending.isEmpty {
            cascade += 1; delay = 18
            banner = "Chain \(cascade)   ×   \(pending.count)"
            return
        }
        if harvest >= quota { outcome = .won; return }
        if remaining == 0 {
            guard !grid[0..<7].contains(where: { $0 != 0 }) else { outcome = .lost; return }
            stage += 1; remaining = interval
            grid.removeFirst(7)
            for _ in 0..<7 { grid.append(20+number()) }
            banner = "Pressure row \(stage)"
            pending = matches()
            if !pending.isEmpty { cascade += 1; delay = 18 }
        }
        if pending.isEmpty && !grid[0..<7].contains(0) { outcome = .lost }
    }
    private func explode() {
        var wear: [Int:Int] = [:]
        for i in pending {
            for j in neighbors(i) where grid[j]>10 { wear[j,default:0] += 1 }
            grid[i] = 0
        }
        for (i,hits) in wear {
            let shell = max(0,grid[i]/10-hits)
            grid[i] = shell*10+grid[i]%10
        }
        harvest += pending.count; score += pending.count*25*cascade*cascade
        compress(); check()
    }
    // Packed columns have a single reachable landing cell directly above the stack.
    private var landingRow: Int? {
        guard grid[cursor] == 0 else { return nil }
        if let stack = (0..<7).first(where: { grid[$0*7+cursor] != 0 }) { return stack-1 }
        return 6
    }
    private func drop() {
        guard let y = landingRow else { banner = "Column full — choose another"; return }
        grid[y*7+cursor] = next.removeFirst()
        next.append(number())
        remaining -= 1; cascade = 0
        banner = "Match a run length"; check()
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        if f.pressed.contains(.left) { cursor = max(0,cursor-1) }
        if f.pressed.contains(.right) { cursor = min(6,cursor+1) }
        let click = f.pressed.contains(.click) && f.x >= 80 && f.x < 514 && f.y >= 53 && f.y <= 505
        if click { cursor = Int((f.x-80)/62) }
        if !pending.isEmpty {
            delay -= 1; if delay <= 0 { explode() }
        } else if click || !f.pressed.isDisjoint(with:[.action,.down]) { drop() }
    }
    var stateKey: String { "\(grid)/\(next)/\(cursor)/\(pending.sorted())/\(remaining)/\(harvest)" }
    private func disc(_ c:Canvas,_ x:Double,_ y:Double,_ n:Int,_ flash:Bool=false,_ radius:Double=24) {
        let colors: [UInt32] = [0x35434b,0xb3c564,0xf9b55e,0xeb8666,0x91b9c7,0xba9ccf,0x77b5a5,0xe5cb7a]
        let ring: UInt32 = n>10 ? 0x768385 : colors[n%10]
        c.circle(x,y+2,radius+1,0x141e22); c.circle(x,y,radius,flash ? 0xffffff:ring)
        c.circle(x,y,radius-4,n>10 ? 0x536267:ring)
        if n>10 {
            c.circle(x-9,y-9,2,0xa0b1ac); c.circle(x+9,y+9,2,0xa0b1ac)
            if n<20 { c.line(x-3,y-radius+2,x+5,y-3,3,0x243737); c.line(x+5,y-3,x-7,y+9,3,0x243737); c.line(x-7,y+9,x,y+radius,3,0x243737) }
        } else {
            c.text(String(n),x-radius*0.31,y-radius*0.72,radius*1.17,0x233039)
        }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x222c30)
        for i in 0..<27 { c.line(Double(i*48),0,Double(i*48-270),540,1,0x344146) }
        c.text("CHAIN FACTOR",79,12,25,0xf4ddb0)
        c.rect(75,59,444,449,0x75817a); c.rect(80,64,434,439,0x283539)
        c.rect(80+Double(cursor)*62,64,62,435,0xf0d69e,0.13)
        for i in grid.indices {
            let x = 111+Double(i%7)*62, y = 99+Double(i/7)*62
            c.circle(x,y,26,0x1e2c30)
            if grid[i] != 0 { disc(c,x,y,grid[i],pending.contains(i) && delay%8<4) }
        }
        let guideX = 111+Double(cursor)*62
        if outcome == .playing && pending.isEmpty {
            if let row = landingRow, let first = next.first {
                let guideY = 99+Double(row)*62
                if row > 0 {
                    for k in 0..<row { c.circle(guideX,99+Double(k)*62,2,0xe2d3a7,0.48) }
                }
                c.circle(guideX,guideY,21,0xded4ab,0.25)
                c.circle(guideX,guideY,18,0x29373a)
                c.text(String(first),guideX-6,guideY-14,21,0xe6d6a8)
            } else {
                c.line(guideX-9,50,guideX+9,63,3,0xff8f78)
                c.line(guideX+9,50,guideX-9,63,3,0xff8f78)
            }
        }
        c.line(89+Double(cursor)*62,62,133+Double(cursor)*62,62,5,0xffcb7d)
        c.text("NUMBER PRESS",569,63,37,0xefdaaf)
        c.text("Series \(level)  /  feeder",573,121,16,0x9bb3af)
        for (k,n) in next.enumerated() { disc(c,605+Double(k)*62,186,n,false,k==0 ? 27 : 20) }
        c.text("DISCS RELEASED",571,244,15,0x9bb3af)
        c.text("\(harvest)  /  \(quota)",570,268,32,0xf4d897)
        c.text("Score   \(score)",573,326,23,0xecdec0)
        c.text("Next pressure row",573,384,16,0xacc0b7)
        for k in 0..<interval { c.rect(574+Double(k)*24,412,18,7,k<remaining ? 0xf2a259:0x48575a) }
        c.text(banner,573,449,18,0xeebf85)
        if outcome != .playing { c.rect(80,235,434,71,0x203338); c.text(outcome == .won ? "QUOTA REACHED" : "HOPPER FULL",127,249,31,0xf3cc89) }
    }
}
