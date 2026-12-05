import Foundation
import OldGamesArcadeCore

private struct D13Fraction: Equatable {
    let n: Int
    let d: Int

    init(_ a: Int, _ b: Int = 1) {
        // Every call uses at most four small card ranks and a nonzero divisor.
        var x = abs(a), y = abs(b)
        while y != 0 { let remainder = x % y; x = y; y = remainder }
        let scale = max(1, x)
        n = (b < 0 ? -a : a) / scale; d = abs(b) / scale
    }

    var label: String { d == 1 ? String(n) : "\(n)/\(d)" }

    func applying(_ operation: Int, to r: Self) -> Self? {
        switch operation {
        case 0: return Self(n * r.d + r.n * d, d * r.d)
        case 1: return Self(n * r.d - r.n * d, d * r.d)
        case 2: return Self(n * r.n, d * r.d)
        default: return r.n == 0 ? nil : Self(n * r.d, d * r.n)
        }
    }
}

private struct D13Card {
    var value: D13Fraction
    var expression: String
    var count: Int
}

final class TwentyFour13: ArcadeGame {
    private var level: Int
    private var dealIndex = 0
    private var cards: [D13Card?] = []
    private var undoStack: [[D13Card?]] = []
    private var tape: [String] = []
    private var first: Int?
    private var cursor = 0
    private var op = 0
    private var message = ""
    private let signs = ["+", "−", "×", "÷"]
    private let accents: [UInt32] = [0xf18c80, 0xa5dbca, 0xeeb16d, 0x9ebee0]
    private(set) var outcome = Outcome.playing
    var score: Int { outcome == .won ? level * 120 : tape.count * 15 }
    var stateKey: String {
        let live = cards.map { $0?.expression ?? "·" }.joined(separator: ",")
        return "\(level)/\(dealIndex)/\(live)/\(first ?? -1)/\(outcome.rawValue)"
    }

    init(_ requested: Int) {
        level = D13UI.normalize(requested)
        deal()
    }

    private func deal() {
        let deck = [
            [[3, 3, 2, 6], [1, 2, 3, 4], [2, 3, 4, 5]],
            [[1, 5, 5, 5], [1, 3, 4, 6], [1, 4, 5, 6]],
            [[3, 3, 8, 8], [4, 4, 7, 7], [1, 6, 6, 8]]
        ]
        cards = deck[level - 1][dealIndex].map {
            D13Card(value: D13Fraction($0), expression: String($0), count: 1)
        }
        first = nil; cursor = 0; op = 0; tape = []; undoStack = []; outcome = .playing
        message = "先选一张牌，再选运算符和第二张牌。"
    }

    private func undo() {
        if first != nil { first = nil; message = "已取消取牌。"; return }
        guard let snapshot = undoStack.popLast() else { return }
        cards = snapshot; _ = tape.popLast(); outcome = .playing
        cursor = cards.firstIndex(where: { $0 != nil }) ?? 0
        message = "已撤回上一次运算。"
    }

    private func choose(_ slot: Int) {
        guard cards.indices.contains(slot), let right = cards[slot] else { return }
        cursor = slot
        guard let i = first, let left = cards[i] else {
            first = slot; message = "已取左操作数。选择运算，再取右操作数。"; return
        }
        if i == slot { first = nil; message = "已取消取牌。"; return }
        guard let result = left.value.applying(op, to: right.value) else {
            message = "除数为零，换个运算符或操作数。"; return
        }
        undoStack.append(cards)
        tape.append("\(left.value.label) \(signs[op]) \(right.value.label)  =  \(result.label)")
        let expression = "(\(left.expression)\(signs[op])\(right.expression))"
        cards[i] = D13Card(value: result, expression: expression, count: left.count + right.count)
        cards[slot] = nil; first = nil; cursor = i
        message = "中间结果保留为精确分数。"
        if left.count + right.count == 4 { outcome = result == D13Fraction(24) ? .won : .lost }
    }

    private func move(_ delta: Int) {
        for _ in 0..<4 {
            cursor = (cursor + delta + 4) % 4
            if cards[cursor] != nil { return }
        }
    }

    func step(_ input: InputFrame) {
        let p = input.pressed, click = input.pressed.contains(.click)
        if outcome != .playing {
            if p.contains(.alt) {
                if outcome == .lost { undo() }
                else { level = level % 3 + 1; dealIndex = 0; deal() }
            } else if p.contains(.action) || click { dealIndex = (dealIndex + 1) % 3; deal() }
            return
        }
        if p.contains(.p2Action) || (click && D13UI.contains(input, 828, 103, 83, 34)) {
            dealIndex = (dealIndex + 1) % 3; deal(); return
        }
        if p.contains(.alt) || (click && D13UI.contains(input, 726, 350, 150, 40)) { undo(); return }
        if p.contains(.left) { move(-1) }
        if p.contains(.right) { move(1) }
        if p.contains(.up) { op = (op + 1) % 4 }
        if p.contains(.down) { op = (op + 3) % 4 }
        if click {
            for i in 0..<4 {
                if D13UI.contains(input, 63 + Double(i) * 148, 158, 128, 144) { choose(i); return }
                if D13UI.contains(input, 68 + Double(i) * 106, 351, 84, 42) { op = i; return }
            }
        }
        if p.contains(.action) { choose(cursor) }
    }

    private func suit(_ c: Canvas, _ index: Int, _ x: Double, _ y: Double, _ ink: UInt32) {
        switch index {
        case 0:
            c.circle(x - 4, y - 2, 5, ink); c.circle(x + 4, y - 2, 5, ink)
            for i in 0..<7 { let w = Double(7 - i); c.rect(x - w, y + Double(i), 2 * w, 1.3, ink) }
        case 1:
            for i in -7...7 { let w = Double(8 - abs(i)); c.rect(x - w, y + Double(i), w * 2, 1.2, ink) }
        case 2:
            c.circle(x, y - 4, 4.8, ink); c.circle(x - 4, y + 1, 4.8, ink); c.circle(x + 4, y + 1, 4.8, ink)
            c.rect(x - 1.4, y + 3, 2.8, 7, ink)
        default:
            for i in 0..<8 { let w = Double(i + 1); c.rect(x - w, y - 8 + Double(i), w * 2, 1.2, ink) }
            c.circle(x - 3.5, y + 1, 4, ink); c.circle(x + 3.5, y + 1, 4, ink); c.rect(x - 1.4, y + 2, 2.8, 7, ink)
        }
    }

    func draw(_ c: Canvas) {
        P13Art.page(c, "二十四点", "TWENTY-FOUR  /  算术牌桌", 0xeeb16d, level)
        c.rect(32, 79, 896, 410, 0x263e45)
        for k in 0..<15 {
            c.line(37, 84 + Double(k) * 28, 923, 84 + Double(k) * 28, 1, 0x90baac, 0.08)
        }
        c.text("用尽四张牌，恰好得到 24", 63, 101, 25, 0xf8ebd0)
        for i in 0..<4 {
            let x = 63.0 + Double(i) * 148
            guard let card = cards[i] else {
                c.rect(x, 158, 128, 144, 0x162f35, 0.62)
                c.line(x + 41, 230, x + 87, 230, 2, 0x4e716d); continue
            }
            let ink = accents[i], selected = first == i
            c.rect(x + 4, 163, 128, 144, 0x101d21, 0.55)
            c.rect(x, 158, 128, 144, selected ? 0xffce73 : 0xe7e5cc)
            c.rect(x + 3, 161, 122, 138, selected ? 0xffe0a5 : 0xf5efd9)
            suit(c, i, x + 18, 178, 0x435458); c.rect(x + 36, 176, 72, 3, ink)
            let label = card.value.label
            let size = label.count < 4 ? 41.0 : (label.count < 6 ? 30.0 : 22.0)
            c.text(label, x + (128 - Double(label.count) * size * 0.58) / 2, 202, size, 0x263e45)
            c.text(card.count == 1 ? "原始牌" : "合成 · \(card.count) 张", x + 13, 270, 14, 0x48615e)
            if cursor == i { c.rect(x + 7, 295, 114, 3, 0xc57940) }
        }
        c.text("运算符", 67, 318, 15, 0xcee3d9)
        for i in 0..<4 {
            let x = 68.0 + Double(i) * 106
            c.rect(x, 351, 84, 42, op == i ? 0xeeb16d : 0x3a535a)
            c.text(signs[i], x + 31, 352, 29, op == i ? 0x213538 : 0xe6eee8)
        }
        c.line(658, 105, 658, 396, 1, 0x72938a)
        D13UI.chip(c, 828, 103, 83, "换牌 F", 0xeeb16d)
        c.text("运算记录", 684, 111, 20, 0xf5e5c6)
        for k in 0..<3 {
            let y = 181.0 + Double(k) * 49
            c.circle(693, y + 9, 3, 0xeeb16d)
            if tape.indices.contains(k) { c.text(tape[k], 710, y - 2, 17, 0xf0ecd9) }
            else { c.line(708, y + 9, 874, y + 9, 1, 0x597670) }
        }
        D13UI.chip(c, 726, 351, 150, "撤回  /  副键", 0xa5dbca)
        c.text(message, 65, 428, 17, 0xf3d396)
        c.text("左右移牌　上下换符号　主键取牌", 580, 446, 15, 0xc3d9d4)
        if outcome == .lost {
            P13Art.result(c, outcome, "四张已用尽，最后的结果未到 24。")
        } else { P13Art.result(c, outcome, "四张牌全部算入，结果恰为 24。") }
    }
}
