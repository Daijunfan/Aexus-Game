import Foundation
import OldGamesArcadeCore

struct P01Point {
    var x: Double
    var y: Double
}

struct P01Bolt {
    var x: Double
    var y: Double
    var dx: Double
    var dy: Double
    var power: Int = 1
}

func p01Clamp(_ n: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, n)) }

func p01Vector(_ x: Double, _ y: Double) -> P01Point {
    let length = max(0.001, hypot(x, y))
    return P01Point(x: x / length, y: y / length)
}

func p01Polygon(_ c: Canvas, _ points: [P01Point], _ ink: UInt32) {
    guard let start = points.first else { return }
    c.context.beginPath()
    c.context.move(to: .init(x: start.x, y: start.y))
    for p in points.dropFirst() { c.context.addLine(to: .init(x: p.x, y: p.y)) }
    c.context.closePath()
    c.context.setFillColor(c.color(ink))
    c.context.fillPath()
}

// Sprites use their feet as the origin so poses also line up with platform collisions.
func p01Sprite(_ c: Canvas, _ rows: [String], x: Double, y: Double,
               size: Double, facing: Int, colors: [Character: UInt32]) {
    let w = Double(rows.first?.count ?? 0)
    for (r, row) in rows.enumerated() {
        for (i, ch) in row.enumerated() {
            guard let color = colors[ch] else { continue }
            let j = facing < 0 ? w - Double(i) - 1 : Double(i)
            c.rect(x + (j - w / 2) * size, y + Double(r - rows.count) * size, size + 0.15, size + 0.15, color)
        }
    }
}

func p01Panel(_ c: Canvas, _ title: String, _ info: String, _ accent: UInt32) {
    c.rect(0, 0, 960, 44, 0x101626)
    c.rect(18, 11, 4, 23, accent)
    c.text(title, 32, 8, 21, 0xF7ECCA)
    c.text(info, 408, 12, 16, accent)
    c.rect(0, 44, 960, 2, accent, 0.8)
}

func p01Outcome(_ c: Canvas, _ outcome: Outcome, _ victory: String, _ defeat: String, _ accent: UInt32) {
    guard outcome != .playing else { return }
    c.rect(268, 211, 424, 110, 0x0A101A, 0.95)
    c.rect(268, 211, 424, 4, accent)
    c.text(outcome == .won ? victory : defeat, 300, 230, 26, accent)
    c.text("可从游戏菜单重新开始任务", 300, 277, 16, 0xE4E3CD)
}
struct P01Notes {
    private var events: [ArcadeTone] = []
    mutating func note(_ hz: Double, _ seconds: Double, _ gain: Double, _ voice: Int) {
        if events.count < 16 { events.append(ArcadeTone(hz, seconds, gain, voice)) }
    }
    mutating func drain() -> [ArcadeTone] {
        let result = events
        events.removeAll(keepingCapacity: true)
        return result
    }
}

