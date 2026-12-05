import Foundation
import OldGamesArcadeCore

let p10g08 = Cartridge("pack10-08", "天蚕变", "Qix", "经典反应街机",
    "方向键沿边行走；按住动作键伸出丝线，再与安全区相接以圈地。避开游丝与巡边火花。", make: { SilkField($0) },
    demo: { t in
        if t < 50 { return InputFrame(held: [.action, .up]) }
        if t < 86 { return InputFrame(held: [.action, .right]) }
        return InputFrame(held: [.action, .down])
    })

private final class SilkField: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.16, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    struct Mote { var x, y, vx, vy: Double }
    let w = 54, h = 32, scale = 13.0
    let level: Int
    var claimed: [Bool] = [], position = 0, anchor = 0, trail: [Int] = [], lineCells: Set<Int> = []
    var sparks: [Int] = [], motes: [Mote] = []
    var previous: [Mote] = []
    var lives = 3, frame = 0, grace = 0, gate = 0, captured = 0
    var score = 0, outcome: Outcome = .playing
    var target: Int { 58 + 6 * level }
    var percent: Int { 100 * captured / ((w - 2) * (h - 2)) }
    var stateKey: String { "\(position),\(trail.count),\(captured),\(lives),\(score),\(outcome.rawValue)" }
    init(_ n: Int) { level = min(3, max(1, n)); reset() }
    func reset() {
        claimed = (0..<(w * h)).map { i in i < w || i >= w * (h - 1) || i % w == 0 || i % w == w - 1 }
        position = (h - 1) * w + w / 2; anchor = position
        lives = 3; captured = 0; frame = 0; gate = 0; grace = 45; score = 0; outcome = .playing
        trail.removeAll(); lineCells.removeAll(); sparks = level == 1 ? [8] : [8, w + h / 2]
        motes = [Mote(x: 15.5, y: 11.5, vx: 0.061, vy: 0.047)]
        if level >= 2 { motes.append(Mote(x: 38.5, y: 18.5, vx: -0.055, vy: 0.049)) }
        previous = motes
    }
    func perimeter(_ t: Int) -> Int {
        let a = w - 1, b = h - 1, k = t % (2 * a + 2 * b)
        if k < a { return k }
        if k < a + b { return (k - a) * w + a }
        if k < 2 * a + b { return b * w + (2 * a + b - k) }
        return (2 * a + 2 * b - k) * w
    }
    func index(_ x: Double, _ y: Double) -> Int {
        let col = min(w - 1, max(0, Int(x))), row = min(h - 1, max(0, Int(y)))
        return row * w + col
    }
    func mistake() {
        tone(95, 0.25, 3); lives -= 1; trail.removeAll(); lineCells.removeAll(); position = anchor; grace = 126
        if lives == 0 { outcome = .lost }
    }
    func seal() {
        for cell in trail { claimed[cell] = true }
        var reached = Array(repeating: false, count: w * h), queue: [Int] = []
        for m in motes {
            let cell = index(m.x, m.y)
            if !claimed[cell] && !reached[cell] { reached[cell] = true; queue.append(cell) }
        }
        var front = 0
        while front < queue.count {
            let p = queue[front]; front += 1
            for next in [p - w, p + 1, p + w, p - 1] where next >= 0 && next < claimed.count {
                if !claimed[next] && !reached[next] { reached[next] = true; queue.append(next) }
            }
        }
        let old = captured
        captured = 0
        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let k = y * w + x
                if !reached[k] { claimed[k] = true }
                if claimed[k] { captured += 1 }
            }
        }
        tone(330 + Double(min(400, captured - old)), 0.19, 1)
        score += (captured - old) * 10 + trail.count * 3
        trail.removeAll(); lineCells.removeAll(); anchor = position
        if percent >= target { outcome = .won }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        frame += 1; gate = max(0, gate - 1); grace = max(0, grace - 1)
        let keys = input.held.union(input.pressed)
        if gate == 0 {
            let x = position % w, y = position / w
            var next = position
            if keys.contains(.up), y > 0 { next -= w }
            else if keys.contains(.down), y < h - 1 { next += w }
            else if keys.contains(.left), x > 0 { next -= 1 }
            else if keys.contains(.right), x < w - 1 { next += 1 }
            if next != position {
                if claimed[next] {
                    // Reversing directly along the first stitch would merely erase it.
                    if trail.isEmpty || next != anchor || trail.count > 1 {
                        position = next; gate = 5
                        if !trail.isEmpty { seal() } else { anchor = position }
                    }
                } else if !trail.isEmpty || keys.contains(.action) {
                    if lineCells.contains(next) { mistake(); return }
                    if trail.isEmpty { tone(370, 0.07, 0) }
                    position = next; trail.append(next); lineCells.insert(next); gate = 5
                }
            }
        }
        guard outcome == .playing else { return }
        if frame % (13 - level * 2) == 0 {
            for i in sparks.indices { sparks[i] = (sparks[i] + (i == 0 ? 1 : 2 * (w + h - 2) - 1)) % (2 * (w + h - 2)) }
        }
        if grace == 0 && sparks.contains(where: { perimeter($0) == position || (!trail.isEmpty && perimeter($0) == anchor) }) { mistake(); return }
        if frame % 15 == 0 { previous = motes }
        for i in motes.indices {
            var m = motes[i]
            if (frame + i * 109) % 195 == 0 { let a = abs(m.vx); m.vx = (m.vx > 0 ? 1 : -1) * abs(m.vy); m.vy = (m.vy > 0 ? 1 : -1) * a }
            let dx = m.vx * Double(8 + level) / 8, dy = m.vy * Double(8 + level) / 8
            if claimed[index(m.x + dx, m.y)] { m.vx = -m.vx } else { m.x += dx }
            if claimed[index(m.x, m.y + dy)] { m.vy = -m.vy } else { m.y += dy }
            motes[i] = m
            if !trail.isEmpty, grace == 0, trail.contains(where: {
                hypot(Double($0 % w) + 0.5 - m.x, Double($0 / w) + 0.5 - m.y) < 1.35
            }) { mistake(); return }
        }
    }
    func draw(_ c: Canvas) {
        let ox = 30.0, oy = 70.0, fieldWidth = Double(w) * scale, fieldHeight = Double(h) * scale
        c.rect(0, 0, 960, 540, 0x101627); c.rect(ox - 4, oy - 4, fieldWidth + 8, fieldHeight + 8, 0x42627D)
        c.rect(ox, oy, fieldWidth, fieldHeight, 0x111C38)
        for row in 0..<h {
            for col in 0..<w {
                let n = row * w + col, px = ox + Double(col) * scale, py = oy + Double(row) * scale
                if claimed[n] {
                    c.rect(px, py, scale, scale, (col + row) % 2 == 0 ? 0x286F85 : 0x266A80)
                    c.rect(px + 2, py + 2, 2, 2, 0x49A0A4, 0.6)
                } else if col % 3 == 0 && row % 3 == 0 { c.rect(px + 6, py + 6, 1.5, 1.5, 0x6A688A) }
            }
        }
        for (i, t) in trail.enumerated() {
            let x = ox + Double(t % w) * scale, y = oy + Double(t / w) * scale
            c.rect(x + 1, y + 1, scale - 2, scale - 2, i % 2 == 0 ? 0xF1B665 : 0xFFDCA0)
        }
        for (i, m) in motes.enumerated() {
            let p = previous[i], cx = ox + m.x * scale, cy = oy + m.y * scale
            for k in 0..<6 {
                let a = Double(frame) * 0.037 + Double(k) * 0.39, radius = Double(k + 1) * 2.3
                let color: UInt32 = k < 3 ? 0xFE578B : 0xB977FA
                c.line(ox + p.x * scale + cos(a) * radius, oy + p.y * scale + sin(a) * radius,
                       cx - sin(a * 1.3) * radius, cy + cos(a) * radius, 2.2, color)
            }
        }
        for s in sparks {
            let k = perimeter(s), x = ox + (Double(k % w) + 0.5) * scale, y = oy + (Double(k / w) + 0.5) * scale
            c.circle(x, y, 8, 0xFF9454); c.line(x - 9, y, x + 9, y, 2, 0xFFE7A3)
            c.line(x, y - 9, x, y + 9, 2, 0xFFE7A3)
        }
        let px = ox + (Double(position % w) + 0.5) * scale, py = oy + (Double(position / w) + 0.5) * scale
        c.circle(px, py, 7, grace % 12 > 6 ? 0xCBEAFF : 0xFFF3A4); c.circle(px, py, 3, 0x173755)
        c.text("QIX   /   天蚕变", 30, 12, 27, 0xAEDCD7); c.text("SECTOR  0\(level)", 553, 26, 15, 0x9CBCDF)
        c.rect(754, 66, 184, 424, 0x1B273E)
        c.text("已封闭", 772, 91, 17, 0xA8BBD4); c.text("\(percent)%", 770, 119, 37, 0x87E3D3)
        c.rect(775, 179, 142, 8, 0x344761); c.rect(775, 179, 142 * Double(percent) / 100, 8, 0x75D6BF)
        c.text("目标  \(target)%", 773, 200, 18, 0xF6E9BD)
        c.text("余命  \(lives)", 773, 275, 20, 0xFFC783); c.text("得分", 773, 354, 16, 0xA8BBD4)
        c.text("\(score)", 772, 382, 25, 0xF1ECCC)
        c.text("方向键移动   ·   动作键出线", 31, 506, 16, 0xB8D5DB)
        c.text("回到蓝区闭合", 604, 506, 16, 0xD4BF90)
        if outcome != .playing {
            c.rect(182, 212, 378, 100, 0x151D33, 0.96)
            c.text(outcome == .won ? "领域已封闭" : "丝线已断", 284, 223, 30, 0xFFDA8A)
            c.text("点按重新开始", 300, 269, 17, 0xD4E9DF)
        }
    }
}
