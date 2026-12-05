import Foundation
import OldGamesArcadeCore

final class Mastermind13: ArcadeGame {
    private struct Guess {
        let pegs: [Int]
        let exact: Int
        let shifted: Int
    }
    private let colors: [UInt32] = [0xe7626e, 0xe9a947, 0x57b9a7, 0x5d91db, 0xb783d6, 0xe2dec1]
    private let accent: UInt32 = 0xe9a947
    private var level: Int
    private var serial = 0
    private var secret: [Int] = []
    private var row: [Int] = []
    private var log: [Guess] = []
    private var cursor = 0
    private var note = ""
    private(set) var outcome = Outcome.playing
    private var pins: Int { level == 3 ? 5 : 4 }
    private var inks: Int { level == 1 ? 5 : 6 }
    private var limit: Int { level == 1 ? 9 : 8 }
    var score: Int { outcome == .won ? (limit - log.count + 1) * 70 + level * 60 : (log.map(\.exact).max() ?? 0) * 10 }
    var stateKey: String { "\(level)/\(serial)/\(row)/\(log.map(\.pegs))/\(outcome.rawValue)" }

    init(_ request: Int) {
        level = D13UI.normalize(request)
        reset()
    }

    private func reset() {
        let orders = [[3, 1, 4, 0], [1, 4, 1, 2], [4, 0, 5, 4, 1]]
        let base = orders[level - 1]
        secret = (0..<pins).map { (base[($0 + serial % pins) % pins] + serial % inks) % inks }
        log = []; row = Array(repeating: -1, count: pins); cursor = 0
        note = "点击右侧色钮依次装入插针。"; outcome = .playing
    }

    private func grade(_ pegs: [Int]) -> (Int, Int) {
        var exact = 0
        var supplied = Array(repeating: 0, count: inks), wanted = supplied
        for i in secret.indices {
            if pegs[i] == secret[i] { exact += 1 }
            else { supplied[pegs[i]] += 1; wanted[secret[i]] += 1 }
        }
        return (exact, (0..<inks).reduce(0) { $0 + min(supplied[$1], wanted[$1]) })
    }

    private func stamp() {
        guard row.allSatisfy({ $0 >= 0 && $0 < inks }) else {
            note = "还有空插槽。请先填满本行。"; return
        }
        let result = grade(row)
        log.append(Guess(pegs: row, exact: result.0, shifted: result.1))
        if result.0 == pins { outcome = .won; return }
        if log.count == limit { outcome = .lost; return }
        note = "上轮命中 \(result.0) 位，另有 \(result.1) 色错位。"
        row = Array(repeating: -1, count: pins); cursor = 0
    }

    private func add(_ ink: Int) {
        row[cursor] = ink; cursor = (cursor + 1) % pins
    }

    func step(_ input: InputFrame) {
        let p = input.pressed, click = input.pressed.contains(.click)
        if outcome != .playing {
            if p.contains(.alt) && outcome == .won { level = level % 3 + 1; serial = 0; reset() }
            else if p.contains(.action) || click { serial = (serial + 1) % 60; reset() }
            return
        }
        if p.contains(.p2Action) || (click && D13UI.contains(input, 820, 87, 90, 34)) {
            serial = (serial + 1) % 60; reset(); return
        }
        if p.contains(.left) { cursor = (cursor + pins - 1) % pins }
        if p.contains(.right) { cursor = (cursor + 1) % pins }
        if p.contains(.up) { row[cursor] = (row[cursor] + 1) % inks }
        if p.contains(.down) { row[cursor] = row[cursor] < 0 ? inks - 1 : (row[cursor] + inks - 1) % inks }
        if p.contains(.alt) { row[cursor] = -1 }
        if click {
            for ink in 0..<inks {
                let x = 645.0 + Double(ink % 3) * 87, y = 180.0 + Double(ink / 3) * 59
                if D13UI.contains(input, x - 31, y - 23, 62, 46) { add(ink); return }
            }
            for i in 0..<pins {
                let y = 124.0 + Double(log.count) * 42
                if D13UI.contains(input, 135 + Double(i) * 60, y - 17, 48, 34) { cursor = i; return }
            }
        }
        if p.contains(.action) || (click && D13UI.contains(input, 611, 431, 239, 34)) { stamp() }
    }

    private func peg(_ c: Canvas, at x: Double, _ y: Double, _ r: Double, _ ink: Int) {
        c.circle(x, y + 2, r + 2, 0x111c28)
        guard colors.indices.contains(ink) else {
            c.circle(x, y, r, 0x202a39); c.circle(x, y + 2, r - 4, 0x15212e); return
        }
        c.circle(x, y, r, colors[ink])
        c.circle(x - r * 0.41, y - r * 0.45, r * 0.20, 0xffffff, 0.58)
        c.text(String(ink + 1), x - r * 0.27, y - r * 0.47, r * 0.78, 0x172433)
    }

    func draw(_ c: Canvas) {
        P13Art.page(c, "猜色密码", "MASTERMIND  /  黄铜译码器", accent, level)
        c.rect(46, 78, 511, 425, 0x384554)
        c.rect(50, 82, 503, 417, 0x273543)
        for x in [60.0, 542.0] {
            for y in [92.0, 488.0] {
                c.circle(x, y, 4, 0x899197); c.line(x - 2, y, x + 2, y, 1, 0x344455)
            }
        }
        c.text("试码", 83, 84, 13, 0xc4c2ae)
        c.text("反馈", 458, 84, 13, 0xc4c2ae)
        for r in 0..<limit {
            let y = 124.0 + Double(r) * 42
            if r == log.count && outcome == .playing { c.rect(68, y - 18, 460, 37, 0x3b4b58) }
            c.text(String(format: "%02d", r + 1), 82, y - 8, 14, 0xbac6cb)
            for i in 0..<pins {
                let ink = r < log.count ? log[r].pegs[i] : (r == log.count ? row[i] : -1)
                let x = 158.0 + Double(i) * 60
                peg(c, at: x, y, 13, ink)
                if r == log.count && i == cursor && outcome == .playing {
                    c.line(x - 9, y + 16, x + 9, y + 16, 2, accent)
                }
            }
            for i in 0..<pins {
                let x = 462.0 + Double(i % 3) * 14, fy = y - 5 + Double(i / 3) * 13
                let stock = r < log.count ? log[r] : nil
                let exact = stock?.exact ?? 0, shifted = stock?.shifted ?? 0
                c.circle(x, fy, 4.6, i < exact ? 0xffb94b : (i < exact + shifted ? 0xe5ecee : 0x172534))
            }
        }
        D13UI.chip(c, 820, 87, 90, "换码 F", accent)
        c.text("调色插针", 610, 94, 26, 0xf4e8c9)
        c.text("\(pins) 位码  /  \(inks) 色  /  " + (level == 1 ? "色不重复" : "允许重复"), 611, 132, 15, 0xc9cecd)
        for i in 0..<inks {
            peg(c, at: 645 + Double(i % 3) * 87, 180 + Double(i / 3) * 59, 21, i)
        }
        c.circle(617, 291, 5, accent); c.text("颜色、位置都正确", 634, 278, 16, 0xedebe0)
        c.circle(617, 319, 5, 0xe5ecee); c.text("颜色正确，位置有误", 634, 306, 16, 0xedebe0)
        c.text(note, 611, 356, 15, 0xf3c17a)
        c.text("左右移位，上下换色，主键提交", 611, 394, 15, 0xb2c6ca)
        D13UI.chip(c, 611, 431, 239, "提交本行  /  剩余 \(max(0, limit - log.count)) 次", accent)
        if outcome == .lost {
            let key = secret.map { String($0 + 1) }.joined(separator: " ")
            P13Art.result(c, outcome, "封存密码为　\(key)")
        } else { P13Art.result(c, outcome, "用 \(log.count) 次试码还原了密码。") }
    }
}
