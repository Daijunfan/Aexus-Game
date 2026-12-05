import Foundation
import OldGamesArcadeCore

let p10g06 = Cartridge("pack10-06", "青蛙过河", "Frogger", "经典反应街机",
    "方向键逐格跳跃，避车、乘木筏、穿过龟背，把五只青蛙送入不同的池塘。", make: { Crossing($0) },
    demo: { t in InputFrame(pressed: (t == 10 || t == 28) ? [.left] : (t == 65 ? [.up] : [])) })

private final class Crossing: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.16, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    struct RaftOrCar { var left, width: Double }
    let level: Int
    let homes = [160.0, 320, 480, 640, 800]
    var occupied = Set<Int>()
    var x = 480.0, row = 10, frame = 0, wait = 0, lives = 4, remaining = 0, furthest = 10
    var previousX = 480.0, previousY = 475.0, jump = 0, safe = 0
    var score = 0, outcome: Outcome = .playing
    var stateKey: String { "\(Int(x)),\(row),\(lives),\(score),\(occupied.sorted()),\(outcome.rawValue)" }
    init(_ n: Int) { level = min(3, max(1, n)); spawn() }
    func cy(_ r: Int) -> Double { 78 + Double(r) * 39 }
    func spawn() {
        x = 480; row = 10; furthest = 10; remaining = 120 * (62 - level * 7)
        wait = 12; jump = 0; safe = 22
    }
    func miss() {
        tone(110, 0.18, 2); lives -= 1
        if lives <= 0 { outcome = .lost } else { spawn() }
    }
    func speed(_ r: Int) -> Double {
        let magnitude = 0.46 + Double((r * 13) % 5) * 0.15 + Double(level - 1) * 0.18
        return r % 2 == 0 ? -magnitude : magnitude
    }
    func traffic(_ r: Int) -> [RaftOrCar] {
        let water = r <= 4
        let width = water ? Double(140 + (r * 19) % 77 - 10 * (level - 1)) : Double(51 + (r * 23) % 90)
        let spacing = width + (water ? Double(64 + r * 10) : Double(164 - level * 14 + r * 4))
        var phase = (Double(frame) * speed(r) + Double(r * 153 + level * 29)).truncatingRemainder(dividingBy: spacing)
        if phase < 0 { phase += spacing }
        let count = Int(ceil(960 / spacing)) + 2
        return (-1..<count).map { RaftOrCar(left: Double($0) * spacing + phase, width: width) }
    }
    var turtlesDiving: Bool { level >= 2 && (frame + 120) % 900 > (level == 2 ? 834 : 780) }
    func step(_ input: InputFrame) {
        guard outcome == .playing else {
            if input.pressed.contains(.action) { occupied.removeAll(); lives = 4; frame = 0; score = 0; outcome = .playing; spawn() }
            return
        }
        frame += 1; wait = max(0, wait - 1); safe = max(0, safe - 1); jump = max(0, jump - 1)
        remaining -= 1
        if remaining <= 0 { miss(); return }
        let keys = input.pressed.union(input.held)
        var dx = 0, dy = 0
        if wait == 0 {
            if keys.contains(.up) { dy = -1 } else if keys.contains(.down) { dy = 1 }
            else if keys.contains(.left) { dx = -1 } else if keys.contains(.right) { dx = 1 }
        }
        let next = max(0, min(10, row + dy))
        if dx != 0 || next != row {
            tone(245 + Double(10 - next) * 12, 0.065, 1)
            previousX = x; previousY = cy(row); jump = 9; wait = 16
            x = max(25, min(935, x + Double(dx) * 40)); row = next
            if row < furthest { score += 10; furthest = row }
        }
        if row == 0 {
            if let h = homes.indices.first(where: { abs(homes[$0] - x) <= 33 && !occupied.contains($0) }) {
                tone(698, 0.22, 0); occupied.insert(h); score += 200 + remaining / 120
                if occupied.count == homes.count { outcome = .won } else { spawn() }
            } else { miss() }
            return
        }
        if row == 10 || row == 5 || safe > 0 { return }
        let objects = traffic(row)
        if row >= 6 {
            if objects.contains(where: { x + 11 > $0.left && x - 11 < $0.left + $0.width }) { miss() }
        } else {
            if (row == 3 && turtlesDiving) || !objects.contains(where: { x >= $0.left - 2 && x <= $0.left + $0.width + 2 }) { miss(); return }
            x += speed(row)
            if x < 12 || x > 948 { miss() }
        }
    }
    func frog(_ c: Canvas, _ x: Double, _ y: Double, _ stretch: Double) {
        for side in [-1.0, 1.0] {
            c.line(x + side * 7, y - 1, x + side * 15, y + stretch, 5, 0x80CB40)
            c.line(x + side * 6, y + 4, x + side * 12, y + 12 + stretch, 6, 0x57AB38)
        }
        c.circle(x, y, 10, 0x8EDA4C)
        for side in [-1.0, 1.0] {
            c.circle(x + side * 6, y - 7, 5, 0xBAEF70); c.circle(x + side * 6, y - 9, 2.4, 0x182A26)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0x182231); c.rect(0, 56, 960, 43, 0x255546)
        for (i, h) in homes.enumerated() {
            c.circle(h, cy(0), 19, 0x143E50); c.circle(h, cy(0), 14, 0x398D81)
            if occupied.contains(i) { frog(c, h, cy(0), 0) }
        }
        for r in 1...10 {
            let y = cy(r), water = r < 5, lawn = r == 5 || r == 10
            c.rect(0, y - 19, 960, 39, lawn ? 0x539755 : (water ? (r % 2 == 0 ? 0x205D76 : 0x276D85) : 0x323746))
            if lawn {
                for k in 0..<64 { let x = Double((k * 47) % 960); c.line(x, y + 12, x + 4, y + 6, 2, 0x85BA61) }
                continue
            }
            if water {
                for k in 0..<18 {
                    let bx = Double((k * 61 + frame / 6 + r * 37) % 970)
                    c.line(bx, y - 12, bx + 13, y - 12, 1.5, 0x81C6CB, 0.46)
                }
            } else {
                for k in 0..<16 { c.rect(Double(k) * 62, y + 18, 25, 2, 0xD0B780, 0.60) }
            }
            for thing in traffic(r) {
                let a = thing.left, w = thing.width
                if water && r == 3 {
                    let turtles = max(1, Int(w / 29))
                    for k in 0..<turtles {
                        let px = a + (Double(k) + 0.5) * w / Double(turtles)
                        c.circle(px, y, turtlesDiving ? 5 : 14, turtlesDiving ? 0x387E8B : 0x519279)
                        if !turtlesDiving { c.circle(px, y - 1, 8, 0x8FA36B); c.circle(px + 12, y, 4, 0xAFB77A) }
                    }
                } else if water {
                    c.line(a + 10, y, a + w - 10, y, 26, 0x704737)
                    c.circle(a + 12, y, 10, 0xCB935C); c.circle(a + 12, y, 6, 0x966C4C)
                    c.line(a + 28, y - 4, a + w - 16, y - 4, 2.4, 0xB88862)
                } else {
                    let palette: [UInt32] = [0xE8B657, 0xC86159, 0x68ACC6, 0xA988C2]
                    c.rect(a + 5, y - 14, w - 10, 29, 0x18202A); c.rect(a, y - 11, w, 23, palette[r - 6])
                    let cab = speed(r) > 0 ? a + w * 0.58 : a + 8
                    c.rect(cab, y - 9, w * 0.27, 18, 0x345263)
                    c.rect(speed(r) > 0 ? a + w - 3 : a, y - 9, 3, 5, 0xFFF0A5)
                }
            }
        }
        let t = Double(jump) / 9
        frog(c, x * (1 - t) + previousX * t, cy(row) * (1 - t) + previousY * t - sin(t * .pi) * 8, 5 * sin(t * .pi))
        c.rect(0, 0, 960, 55, 0x142B32)
        c.text("FROGGER", 22, 9, 27, 0xC7EE75); c.text("池塘 \(occupied.count) / 5", 234, 16, 18, 0xD8EDBF)
        c.text("青蛙 ×\(lives)", 450, 16, 18, 0xD8EDBF); c.text("河段 \(level)", 642, 16, 18, 0xD8EDBF)
        c.text("\(score) pt", 813, 16, 18, 0xFFE59A)
        c.text("潮汐", 26, 500, 17, 0x9BCEBD)
        c.rect(87, 508, 246, 9, 0x344647); c.rect(87, 508, 246 * Double(max(remaining, 0)) / Double(120 * (62 - level * 7)), 9, 0xE6D871)
        c.text("五个巢穴各送一只青蛙", 620, 500, 17, 0xD4DEC4)
        if outcome != .playing {
            c.rect(292, 205, 376, 102, 0x142B32, 0.96)
            c.text(outcome == .won ? "五蛙归巢" : "河道封闭", 399, 216, 29, 0xD5F292)
            c.text("点按重新开始", 412, 264, 18, 0xF6EDD3)
        }
    }
}
