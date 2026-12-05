import Foundation
import CoreGraphics
import OldGamesArcadeCore

let p10g05 = Cartridge("pack10-05", "大鱼吃小鱼", "Feeding Frenzy", "经典反应街机",
    "方向键游动，按住鼠标追随指针，动作键冲刺。吃比自己小的鱼，两次蜕变后完成食物链。", make: { Reef($0) },
    demo: { tick in InputFrame(held: tick < 88 ? [.right] : [.down], pressed: tick == 16 ? [.action] : []) })

private final class Reef: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.16, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    struct Fish {
        var x, y, dx, baseY, radius: Double
        var kind: Int
    }
    let level: Int
    var school: [Fish] = []
    var x = 220.0, y = 270.0, vx = 0.0, vy = 0.0
    var facing = 1.0, frame = 0, serial = 0, eaten = 0, lives = 3, flash = 0, burst = 0, charge = 0
    var score = 0, outcome: Outcome = .playing
    var radius: Double { eaten >= 10 ? 31 : (eaten >= 4 ? 22 : 14) }
    var quota: Int { 15 + level * 2 }
    var stateKey: String { "\(Int(x)),\(Int(y)),\(eaten),\(lives),\(score),\(outcome.rawValue)" }
    init(_ level: Int) {
        self.level = min(3, max(1, level))
        reset()
    }
    func reset() {
        school.removeAll()
        x = 220; y = 270; vx = 0; vy = 0; facing = 1; frame = 0; serial = 0
        eaten = 0; lives = 3; flash = 0; burst = 0; charge = 0; score = 0; outcome = .playing
        for n in 0..<13 {
            addFish(at: Double(42 + n * 68))
        }
        school.append(Fish(x: 337, y: 270, dx: -0.36, baseY: 270, radius: 8, kind: 0))
    }
    func addFish(at initialX: Double? = nil) {
        let n = serial
        serial += 1
        let dir = n % 3 == 0 ? -1.0 : 1.0
        let cy = Double(91 + ((n * 73 + level * 53) % 352))
        let kind = (n % (8 - level) == 0) ? 3 : ((n * 7 + level) % 5 == 0 ? 2 : (n % 4 == 2 ? 1 : 0))
        let sizes: [Double] = [8, 17, 25, 42]
        let speed = (0.52 + Double(n % 5) * 0.13 + Double(level) * 0.09) * dir
        school.append(Fish(x: initialX ?? (dir > 0 ? -65 : 1025), y: cy, dx: speed, baseY: cy, radius: sizes[kind], kind: kind))
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else {
            if input.pressed.contains(.action) { reset() }
            return
        }
        frame += 1
        let keys = input.held.union(input.pressed)
        var ax = Double((keys.contains(.right) ? 1 : 0) - (keys.contains(.left) ? 1 : 0))
        var ay = Double((keys.contains(.down) ? 1 : 0) - (keys.contains(.up) ? 1 : 0))
        if keys.contains(.click), input.x.isFinite, input.y.isFinite {
            ax = max(-1, min(1, (input.x - x) / 30)); ay = max(-1, min(1, (input.y - y) / 30))
        }
        if charge > 0 { charge -= 1 }
        if input.pressed.contains(.action), charge == 0 { tone(156, 0.10, 2); burst = 24; charge = 155 }
        let magnitude = max(1, hypot(ax, ay))
        let speed = burst > 0 ? 6.5 : 2.6
        if burst > 0 { burst -= 1 }
        vx += (speed * ax / magnitude - vx) * 0.10; vy += (speed * ay / magnitude - vy) * 0.10
        x = max(radius + 5, min(955 - radius, x + vx))
        y = max(65 + radius, min(486 - radius, y + vy))
        if abs(vx) > 0.1 { facing = vx > 0 ? 1 : -1 }
        flash = max(0, flash - 1)
        for i in school.indices.reversed() {
            var f = school[i]
            let wave = sin(Double(frame) / 62 + Double(i) * 1.7)
            if f.kind == 3, abs(x - f.x) < 220, (x - f.x) * f.dx > 0 {
                f.baseY += max(-0.36, min(0.36, (y - f.baseY) * 0.01))
            }
            f.x += f.dx; f.y = f.baseY + 7 * wave
            school[i] = f
            if f.x < -82 || f.x > 1042 { school.remove(at: i); continue }
            if hypot(f.x - x, f.y - y) < (radius + f.radius) * 0.82 {
                if f.radius < radius {
                    tone(eaten == 3 || eaten == 9 ? 880 : 440 + 35 * Double(f.kind), 0.12, 0)
                    eaten += 1; score += (f.kind + 1) * 50; school.remove(at: i)
                    if eaten >= quota { outcome = .won; return }
                } else if flash == 0 {
                    tone(85, 0.24, 3); flash = 170; lives -= 1; vx = -f.dx * 4
                    if lives == 0 { outcome = .lost; return }
                }
            }
        }
        if frame % 40 == 0, school.count < 28 { addFish() }
    }
    func fish(_ c: Canvas, _ px: Double, _ py: Double, _ r: Double, _ d: Double, _ tint: UInt32) {
        let g = c.context
        g.saveGState(); g.translateBy(x: px, y: py); g.scaleBy(x: d, y: 1)
        let fin = sin(Double(frame) * 0.12 + px * 0.02) * 0.12
        g.setFillColor(c.color(tint)); g.beginPath(); g.move(to: CGPoint(x: -r * 0.64, y: 0))
        g.addLine(to: CGPoint(x: -r * 1.65, y: -r * (0.65 + fin)))
        g.addLine(to: CGPoint(x: -r * 1.65, y: r * (0.65 - fin))); g.closePath(); g.fillPath()
        g.fillEllipse(in: CGRect(x: -r, y: -r * 0.67, width: r * 2.1, height: r * 1.34))
        c.line(-r * 0.3, -r * 0.31, -r * 0.44, r * 0.32, max(2, r * 0.16), 0xFFFFFF, 0.58)
        c.circle(r * 0.55, -r * 0.19, r * 0.19, 0xFAF2CF); c.circle(r * 0.59, -r * 0.19, r * 0.09, 0x102C40)
        g.restoreGState()
    }
    func draw(_ c: Canvas) {
        let waters: [UInt32] = [0x126A79, 0x1C506E, 0x38466C]
        c.rect(0, 0, 960, 540, waters[level - 1])
        for strip in 0..<14 { c.rect(0, 66 + Double(strip) * 33, 960, 34, 0x021B3A, Double(strip) / 20) }
        for i in 0..<32 {
            let bx = Double((i * 211) % 960), by = Double(71 + (i * 53 + 3500 - (frame / 6) % 3500 + 3500) % 420)
            c.circle(bx, by, Double(2 + i % 4), 0xB4F8EF, 0.26)
        }
        for i in 0..<62 {
            let bx = Double((i * 139) % 970), h = Double(9 + i * 31 % 38)
            c.line(bx, 505, bx + sin(Double(frame) / 99 + Double(i)) * 7, 505 - h, 3 + h / 12, 0x328B7F)
        }
        let colors: [UInt32] = [0xF1C95D, 0x7ADCCD, 0xD481BF, 0x849EBA]
        for f in school { fish(c, f.x, f.y, f.radius, f.dx > 0 ? 1 : -1, colors[f.kind]) }
        if burst > 0 { c.line(x - facing * radius, y, x - facing * (radius + 27), y, 5, 0xB6FFFF, 0.66) }
        fish(c, x, y, radius, facing, flash % 20 > 10 ? 0xFFFFFF : 0xFF884B)
        c.rect(0, 0, 960, 60, 0x072F40); c.text("REEF  /  \(level)", 22, 13, 25, 0xB6F3DC)
        c.text("成长  \(eaten) / \(quota)", 224, 16, 19, 0xFFF3CC)
        c.rect(405, 23, 165, 9, 0x244957); c.rect(405, 23, 165 * Double(eaten) / Double(quota), 9, 0xFFC266)
        c.text("生命  \(lives)", 625, 16, 19, 0xF7DBB1); c.text("\(score) pt", 805, 16, 19, 0xFFFFFF)
        c.rect(0, 504, 960, 36, 0x082B36)
        c.text(charge == 0 ? "冲刺就绪" : "冲刺充能中", 24, 510, 16, 0x86E6D8)
        c.text("捕食较小的鱼 · 躲避鲨鱼", 345, 510, 16, 0xB5CDCC)
        if outcome != .playing {
            c.rect(282, 206, 396, 107, 0x082B36, 0.96)
            c.text(outcome == .won ? "食物链之王" : "鱼群散去", 350, 218, 32, 0xFFCD80)
            c.text("点按重新开始", 399, 268, 18, 0xE0FFFF)
        }
    }
}
