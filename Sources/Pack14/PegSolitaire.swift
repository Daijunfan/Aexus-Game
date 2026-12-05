import Foundation
import OldGamesArcadeCore

final class PegSolitaire: ArcadeGame, ArcadeAudioSource {
    private var sound = TabletopSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private let tier: Int
    private var pegs: Set<Int>
    private let startingCount: Int
    private var history: [Set<Int>] = []
    private var cursor: Int
    private var picked: Int?
    private var lastJump: (Int,Int)?
    private var shimmer = 0
    private(set) var outcome: Outcome = .playing
    var score: Int { (startingCount-pegs.count)*75 + (pegs.count == 1 ? 500 : 0) }
    var stateKey: String { "\(pegs.sorted())|\(outcome.rawValue)" }

    private static func onBoard(_ x: Int, _ y: Int) -> Bool {
        (0..<7).contains(x) && (0..<7).contains(y) && ((2...4).contains(x) || (2...4).contains(y))
    }
    private static func xy(_ p: Int) -> (Double,Double) { (152 + Double(p%7)*49,133 + Double(p/7)*49) }

    init(_ level: Int) {
        let t = max(1,min(3,level))
        tier = t
        var board: Set<Int> = [24]
        if t == 3 {
            board = Set((0..<49).filter { Self.onBoard($0%7,$0/7) && $0 != 24 })
        } else {
            // Work backwards from one central marble. Reversing these splits solves the board.
            let splits = [(24,22),(23,9),(22,24),(16,18),
                          (24,38),(9,11),(18,20),(31,29),(17,15),(20,34),(38,24)]
            for (end,start) in splits.prefix(t == 1 ? 4 : splits.count) {
                board.remove(end)
                board.insert((end+start)/2)
                board.insert(start)
            }
        }
        pegs = board
        startingCount = board.count
        cursor = t == 3 ? 10 : t == 1 ? 18 : 24
    }

    private func bridge(_ a: Int, _ b: Int) -> Int? {
        guard pegs.contains(a), !pegs.contains(b), Self.onBoard(b%7,b/7) else { return nil }
        let dx = abs(a%7-b%7), dy = abs(a/7-b/7)
        guard (dx == 2 && dy == 0) || (dy == 2 && dx == 0) else { return nil }
        let middle = (a+b)/2
        return pegs.contains(middle) ? middle : nil
    }

    private func destinations(_ p: Int) -> [Int] {
        [p-14,p+14,p-2,p+2].filter { (0..<49).contains($0) && bridge(p,$0) != nil }
    }

    private func play(_ cell: Int) {
        if let source = picked, let jumped = bridge(source,cell) {
            history.append(pegs)
            pegs.remove(source)
            pegs.remove(jumped)
            pegs.insert(cell)
            lastJump = (source,cell)
            shimmer = 60
            sound.strike(390 + Double(pegs.count % 5)*62, 0.08, 0.16, 2)
            picked = nil
            if pegs.count == 1 { outcome = .won; sound.strike(784,0.18,0.14,0) }
            else if pegs.allSatisfy({ destinations($0).isEmpty }) { outcome = .lost }
        } else if pegs.contains(cell) {
            picked = picked == cell ? nil : cell
        }
    }

    func step(_ input: InputFrame) {
        if shimmer > 0 { shimmer -= 1 }
        let k = input.pressed
        if (k.contains(.alt) || k.contains(.secondary)), let prior = history.popLast() {
            pegs = prior
            lastJump = nil
            picked = nil
            outcome = .playing
            return
        }
        guard outcome == .playing else { return }
        let dx = (k.contains(.right) ? 1 : 0) - (k.contains(.left) ? 1 : 0)
        let dy = (k.contains(.down) ? 1 : 0) - (k.contains(.up) ? 1 : 0)
        if Self.onBoard(cursor%7+dx,cursor/7+dy) { cursor += dx + dy*7 }
        if k.contains(.click) {
            for p in 0..<49 where Self.onBoard(p%7,p/7) {
                let (x,y) = Self.xy(p)
                if hypot(input.x-x,input.y-y) <= 22 { cursor = p; play(p); return }
            }
        } else if k.contains(.action) { play(cursor) }
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x182e2a)
        for j in 0..<12 { c.line(0,Double(j)*50,960,Double(j)*50-90,1,0x284039) }
        c.text("独立钻石棋",57,34,28,0xf0e7c6)
        c.text("SOLITAIRE    /    黄铜与孔雀石",58,74,14,0xa1bca4)
        c.circle(299,285,199,0x122520)
        c.circle(299,280,194,0xac8054)
        c.circle(299,280,189,0x624f41)
        c.circle(299,280,184,0x866949)
        let targets = picked.map { destinations($0) } ?? []
        for p in 0..<49 where Self.onBoard(p%7,p/7) {
            let (x,y) = Self.xy(p)
            if picked == p || cursor == p { c.circle(x,y,22,picked == p ? 0xfadd80 : 0xb5bf93) }
            c.circle(x,y+1,18,0xba9671)
            c.circle(x,y-1,17,0x3b3028)
            if pegs.contains(p) {
                c.circle(x,y,15,0x113c35)
                c.circle(x-1,y-2,13,0x338a71)
                c.circle(x-3,y-4,9,0x55ac89)
                c.circle(x-6,y-7,3,0xc2ecd0)
            } else if targets.contains(p) { c.circle(x,y,5,0xd6eba4) }
        }
        if shimmer > 0, let jump = lastJump {
            let (a,b) = Self.xy(jump.0), (x,y) = Self.xy(jump.1)
            c.line(a,b,x,y,3,0xf6d17c,Double(shimmer)/90)
        }
        c.rect(552,95,359,373,0x223b34)
        c.text(["习艺残局","工匠残局","英式十字盘"][tier-1],583,122,26,0xf9eac6)
        c.text("盘面棋子",584,194,17,0xb2cab4)
        c.text("\(pegs.count)",583,214,49,0xe6d7a9)
        c.text("跳过相邻一子，落入其后空穴。",584,306,17,0xd8e1c8)
        c.text("只能横跳或竖跳，留一子即胜。",584,337,17,0xd8e1c8)
        c.text("点击起点与落点    ·    副键悔棋",584,400,15,0xacbfaa)
        if outcome != .playing { c.text(outcome == .won ? "独玉归盘" : "无路可跳",59,479,23,0xf6d579) }
    }
}
