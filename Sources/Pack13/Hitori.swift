import Foundation
import OldGamesArcadeCore

enum D13UI {
    static func contains(_ input: InputFrame, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Bool {
        input.x >= x && input.x < x + w && input.y >= y && input.y < y + h
    }

    static func chip(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ label: String, _ tint: UInt32) {
        c.rect(x, y, w, 34, tint, 0.26)
        c.rect(x, y, 3, 34, tint)
        c.text(label, x + 12, y + 7, 15, 0xfff5dd)
    }

    static func normalize(_ requested: Int) -> Int { min(3, max(1, requested)) }
}

final class Hitori13: ArcadeGame {
    private var level: Int
    private var side = 5
    private var numbers: [Int] = []
    private var black: Set<Int> = []
    private var ring: Set<Int> = []
    private var cursor = 0
    private var seals = 3
    private var note = ""
    private var fault: Set<Int> = []
    private(set) var outcome = Outcome.playing
    private let mint: UInt32 = 0x8cdbbe
    private var pitch: Double { 386.0 / Double(side) }
    private let boardX = 109.0
    private let boardY = 96.0
    var score: Int { outcome == .won ? 100 * level + seals * 20 : 0 }
    var stateKey: String { "\(level):\(black.sorted()):\(ring.sorted()):\(seals):\(outcome.rawValue)" }

    init(_ requested: Int) {
        level = D13UI.normalize(requested)
        deal()
    }

    private func deal() {
        side = level + 4
        // Each sheet has one connected white region satisfying all Hitori constraints.
        let sheets = [
            [
                [3, 2, 2, 4, 3],
                [2, 3, 1, 2, 4],
                [1, 1, 4, 3, 3],
                [4, 1, 2, 5, 3],
                [2, 3, 3, 3, 5]
            ],
            [
                [4, 2, 4, 5, 1, 2],
                [2, 1, 4, 5, 5, 1],
                [5, 3, 1, 2, 4, 6],
                [6, 3, 2, 2, 3, 6],
                [1, 5, 4, 4, 6, 2],
                [5, 1, 5, 2, 2, 2]
            ],
            [
                [6, 6, 1, 4, 7, 5, 1],
                [5, 4, 5, 3, 6, 3, 1],
                [7, 6, 4, 7, 3, 7, 2],
                [2, 3, 6, 1, 5, 7, 7],
                [3, 7, 3, 6, 7, 1, 7],
                [7, 4, 3, 2, 1, 6, 4],
                [5, 1, 5, 7, 1, 3, 7]
            ]
        ]
        numbers = sheets[level - 1].flatMap { $0 }
        black = []; ring = []; fault = []; cursor = 0; seals = 3
        note = "点格涂墨，右键给确定的白格描圈。"
        outcome = .playing
    }

    private func adjacent(_ i: Int) -> [Int] {
        let r = i / side, col = i % side
        var a: [Int] = []
        if r > 0 { a.append(i - side) }
        if r + 1 < side { a.append(i + side) }
        if col > 0 { a.append(i - 1) }
        if col + 1 < side { a.append(i + 1) }
        return a
    }

    private func conflict() -> (String, Set<Int>)? {
        for i in black.sorted() {
            if let j = adjacent(i).first(where: { black.contains($0) }) {
                return ("两块墨格共边，须留出水道。", [i, j])
            }
        }
        for lane in 0..<side {
            for vertical in [false, true] {
                var seen: [Int: Int] = [:]
                for k in 0..<side {
                    let i = vertical ? k * side + lane : lane * side + k
                    guard !black.contains(i) else { continue }
                    if let first = seen[numbers[i]] {
                        return (vertical ? "这一列还有两个相同的明数。" : "这一行还有两个相同的明数。", [first, i])
                    }
                    seen[numbers[i]] = i
                }
            }
        }
        guard let seed = numbers.indices.first(where: { !black.contains($0) }) else { return ("白格至少留一格。", []) }
        var seen: Set<Int> = [seed], front = [seed]
        while let i = front.popLast() {
            for j in adjacent(i) where !black.contains(j) && seen.insert(j).inserted { front.append(j) }
        }
        if let stranded = numbers.indices.first(where: { !black.contains($0) && !seen.contains($0) }) {
            return ("水道中断，两片白格未相通。", [seed, stranded])
        }
        return nil
    }

    private func mark(_ i: Int, pencil: Bool) {
        fault = []
        if pencil {
            black.remove(i)
            if !ring.insert(i).inserted { ring.remove(i) }
        } else {
            ring.remove(i)
            if !black.insert(i).inserted { black.remove(i) }
        }
        note = "按检验提交棋面，可返修两次。"
        if conflict() == nil { outcome = .won }
    }

    private func submit() {
        if let problem = conflict() {
            seals -= 1; note = problem.0; fault = problem.1
            if seals == 0 { outcome = .lost }
        } else { outcome = .won }
    }

    func step(_ input: InputFrame) {
        let p = input.pressed
        let click = p.contains(.click)
        if outcome != .playing {
            if p.contains(.alt), outcome == .won { level = level % 3 + 1; deal() }
            else if p.contains(.action) || click { deal() }
            return
        }
        if p.contains(.left), cursor % side > 0 { cursor -= 1 }
        if p.contains(.right), cursor % side < side - 1 { cursor += 1 }
        if p.contains(.up), cursor >= side { cursor -= side }
        if p.contains(.down), cursor < side * (side - 1) { cursor += side }
        if (click || p.contains(.secondary)) && D13UI.contains(input, boardX, boardY, 386, 386) {
            let col = min(side - 1, Int((input.x - boardX) / pitch))
            let row = min(side - 1, Int((input.y - boardY) / pitch))
            cursor = row * side + col
            mark(cursor, pencil: p.contains(.secondary))
        } else if p.contains(.alt) || (click && D13UI.contains(input, 570, 421, 169, 34)) {
            submit()
        } else if p.contains(.action) { mark(cursor, pencil: false) }
    }

    func draw(_ c: Canvas) {
        P13Art.page(c, "水塘", "HITORI  /  墨池手稿", mint, level)
        c.rect(boardX - 9, boardY - 9, 404, 404, 0x3b5756)
        c.rect(boardX - 5, boardY - 5, 396, 396, 0xe6dfbc)
        for i in numbers.indices {
            let x = boardX + Double(i % side) * pitch, y = boardY + Double(i / side) * pitch
            let dark = black.contains(i)
            c.rect(x + 1, y + 1, pitch - 2, pitch - 2, dark ? 0x223d43 : 0xf5edce)
            if dark {
                for k in 1...3 {
                    let a = Double(k) * pitch / 6
                    c.line(x + a, y + pitch - 9, x + a + pitch / 3, y + 10, 1.6, 0x426362)
                }
            } else {
                c.text(String(numbers[i]), x + pitch * 0.36, y + pitch * 0.17, pitch * 0.46, 0x263e3f)
                if ring.contains(i) {
                    let ctx = c.context
                    ctx.setLineWidth(2); ctx.setStrokeColor(c.color(0x5a9584))
                    ctx.strokeEllipse(in: CGRect(x: x + 5, y: y + 5, width: pitch - 10, height: pitch - 10))
                }
            }
            if fault.contains(i) { c.rect(x + 3, y + pitch - 7, pitch - 6, 4, 0xf07053) }
            if cursor == i {
                c.line(x + 3, y + 3, x + pitch * 0.32, y + 3, 3, 0xf19f4f)
                c.line(x + 3, y + 3, x + 3, y + pitch * 0.32, 3, 0xf19f4f)
            }
        }
        c.text("墨池校勘", 570, 99, 27, 0xf5edce)
        c.text("\(side) × \(side)   /   已涂 \(black.count) 格", 570, 144, 17, mint)
        c.line(570, 185, 901, 185, 1, 0x496565)
        for (n, line) in ["每行每列中的明数须各不相同", "墨格的四边均不可相接", "沿四方行走能经过全部白格"].enumerated() {
            let y = 207.0 + Double(n) * 35
            c.circle(576, y + 11, 3, mint); c.text(line, 590, y, 17, 0xe1e9db)
        }
        c.text(note, 570, 333, 15, 0xf1c47d)
        c.text("方向键移格 · 主键涂墨 · 副键检验", 570, 371, 15, 0xb2c6ca)
        D13UI.chip(c, 570, 421, 169, "检验   × \(seals)", mint)
        P13Art.result(c, outcome, outcome == .won ? "所有白格已连成一片。" : "三枚校验印均已用完。")
    }
}
