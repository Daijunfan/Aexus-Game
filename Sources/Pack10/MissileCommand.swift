import Foundation
import OldGamesArcadeCore

let p10g07 = Cartridge("pack10-07", "导弹指挥官", "Missile Command", "经典反应街机",
    "点击来袭光线前方发射拦截星；方向键移动准星、动作键发射。三轮过后至少保住一城。", make: { StarWatch($0) },
    demo: { n in InputFrame(held: [], pressed: [8, 53, 95].contains(n) ? [.click] : [], x: 210 + Double(n), y: 123) })

private final class StarWatch: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.16, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    struct Streak {
        var sx, sy, x, y, tx, ty: Double
        var city: Int
    }
    struct Bloom { var x, y: Double; var age: Int; var chain: Bool }
    let level: Int
    let towns = [104.0, 223, 345, 613, 740, 858]
    let silos = [48.0, 480, 913]
    var cities = Array(repeating: true, count: 6)
    var rounds = Array(repeating: 8, count: 3)
    var inbound: [Streak] = [], stars: [Streak] = [], blooms: [Bloom] = []
    var wave = 1, spawned = 0, ticker = 0, reload = 0, cleared = 0, downtime = 0
    var aimX = 480.0, aimY = 220.0
    var score = 0, outcome: Outcome = .playing
    var stateKey: String { "\(rounds),\(cities),\(cleared),\(wave),\(score),\(Int(aimX)),\(Int(aimY)),\(stars.count),\(outcome.rawValue)" }
    init(_ n: Int) { level = min(3, max(1, n)) }
    var quota: Int { 7 + wave * 2 + level }
    func reset() {
        cities = Array(repeating: true, count: 6); rounds = Array(repeating: 8, count: 3)
        inbound.removeAll(); stars.removeAll(); blooms.removeAll(); wave = 1; spawned = 0; ticker = 0
        reload = 0; cleared = 0; downtime = 0; aimX = 480; aimY = 220; score = 0; outcome = .playing
    }
    func radius(_ b: Bloom) -> Double {
        let peak = b.chain ? 42.0 : 56.0
        return peak * max(0, min(1, min(Double(b.age + 2) / 35, Double(123 - b.age) / 37)))
    }
    func travel(_ s: inout Streak, _ speed: Double) -> Bool {
        let dx = s.tx - s.x, dy = s.ty - s.y, gap = hypot(dx, dy)
        if gap <= speed { s.x = s.tx; s.y = s.ty; return true }
        s.x += speed * dx / gap; s.y += speed * dy / gap
        return false
    }
    func emit() {
        let living = towns.indices.filter { cities[$0] }
        guard !living.isEmpty else { return }
        let target = living[(spawned * 5 + wave * 2 + level) % living.count]
        let start = Double(60 + ((spawned * 263 + level * 82 + wave * 55) % 840))
        inbound.append(Streak(sx: start, sy: 54, x: start, y: 54, tx: towns[target], ty: 445, city: target))
        spawned += 1
    }
    func shoot() {
        let available = rounds.indices.filter { rounds[$0] > 0 }
        guard reload == 0, let silo = available.min(by: { abs(silos[$0] - aimX) < abs(silos[$1] - aimX) }) else { return }
        stars.append(Streak(sx: silos[silo], sy: 454, x: silos[silo], y: 454, tx: aimX, ty: aimY, city: -1))
        tone(660, 0.08, 1); rounds[silo] -= 1; reload = 9
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        ticker += 1; reload = max(0, reload - 1)
        let key = input.held.union(input.pressed)
        if key.contains(.left) { aimX -= 4.0 }; if key.contains(.right) { aimX += 4.0 }
        if key.contains(.up) { aimY -= 4.0 }; if key.contains(.down) { aimY += 4.0 }
        if key.contains(.click), input.x.isFinite, input.y.isFinite { aimX = input.x; aimY = input.y }
        aimX = max(10, min(950, aimX)); aimY = max(63, min(435, aimY))
        if input.pressed.contains(.click) || key.contains(.action) { shoot() }
        if spawned < quota && (ticker - 1) % (117 - level * 9 - wave * 7) == 0 { emit() }
        for i in stars.indices.reversed() {
            var s = stars[i]
            if travel(&s, 5.9) { blooms.append(Bloom(x: s.tx, y: s.ty, age: 0, chain: false)); stars.remove(at: i) }
            else { stars[i] = s }
        }
        for i in blooms.indices { blooms[i].age += 1 }
        blooms.removeAll { $0.age >= 124 }
        for i in inbound.indices.reversed() {
            var s = inbound[i]
            let landed = travel(&s, 0.54 + Double(level) * 0.09 + Double(wave) * 0.10)
            if blooms.contains(where: { hypot($0.x - s.x, $0.y - s.y) <= radius($0) }) {
                tone(160 + Double(wave) * 30, 0.18, 3); cleared += 1; score += 50 * wave; blooms.append(Bloom(x: s.x, y: s.y, age: 0, chain: true))
                inbound.remove(at: i)
            } else if landed {
                tone(70, 0.30, 2); cities[s.city] = false; inbound.remove(at: i)
            } else { inbound[i] = s }
        }
        if !cities.contains(true) { outcome = .lost; return }
        if spawned == quota && inbound.isEmpty {
            downtime += 1
            if downtime >= 100 {
                score += cities.filter { $0 }.count * 100 + rounds.reduce(0, +) * 5
                if wave >= 3 { outcome = .won }
                else { wave += 1; downtime = 0; ticker = 0; spawned = 0; rounds = Array(repeating: 8, count: 3) }
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0x10172D)
        for i in 0..<87 {
            c.circle(Double((i * 271 + 17) % 960), Double(60 + (i * 127) % 357), i % 6 == 0 ? 1.8 : 0.9, 0xD8DEEB, 0.7)
        }
        for i in 0..<40 {
            let x = Double(i) * 25, h = Double((i * 43) % 70)
            c.rect(x, 447 - h, 26, h + 24, 0x1C2940)
        }
        c.rect(0, 452, 960, 32, 0xB98257); c.rect(0, 475, 960, 12, 0x895F51)
        for (i, town) in towns.enumerated() {
            if cities[i] {
                for j in 0..<6 {
                    let h = Double(10 + (j * 7 + i * 11) % 26), x = town - 25 + Double(j) * 9
                    c.rect(x, 454 - h, 8, h, 0x77BCC0)
                    for k in 0..<Int(h / 8) { c.rect(x + 2, 448 - Double(k) * 7, 3, 3, 0xFCDF8D) }
                }
            } else {
                c.line(town - 22, 451, town + 20, 449, 6, 0x594C4F)
                c.line(town - 11, 448, town - 7, 439, 3, 0x6A6671)
            }
        }
        for (i, bx) in silos.enumerated() {
            c.circle(bx, 458, 16, 0x475365); c.rect(bx - 5, 438, 10, 17, 0x9CDBE7)
            for j in 0..<rounds[i] { c.rect(bx - 14 + Double(j % 4) * 8, 466 + Double(j / 4) * 5, 4, 3, 0xFFF3A3) }
        }
        for s in inbound {
            c.line(s.sx, s.sy, s.x, s.y, 1.8, 0xC95A6C); c.circle(s.x, s.y, 3.8, 0xFFB38D)
        }
        for s in stars {
            c.line(s.sx, s.sy, s.x, s.y, 1.2, 0x7EDCD8)
            c.line(s.tx - 3, s.ty - 3, s.tx + 3, s.ty + 3, 1, 0xCDE7D3)
            c.line(s.tx + 3, s.ty - 3, s.tx - 3, s.ty + 3, 1, 0xCDE7D3); c.circle(s.x, s.y, 3, 0xD1FFF3)
        }
        for b in blooms {
            let r = radius(b); c.circle(b.x, b.y, r, b.chain ? 0xFCAD75 : 0x57CACA, 0.63)
            c.circle(b.x, b.y, r * 0.72, 0xE3FFE1, 0.53); c.circle(b.x, b.y, r * 0.37, 0xFFF3B4, 0.82)
        }
        c.line(aimX - 11, aimY, aimX - 3, aimY, 2, 0xFFDC70)
        c.line(aimX + 3, aimY, aimX + 11, aimY, 2, 0xFFDC70)
        c.line(aimX, aimY - 10, aimX, aimY - 3, 2, 0xFFDC70)
        c.line(aimX, aimY + 3, aimX, aimY + 10, 2, 0xFFDC70)
        c.rect(0, 0, 960, 53, 0x111625); c.text("MISSILE COMMAND", 21, 10, 24, 0xA6F0E4)
        c.text("警戒 \(level)", 310, 15, 18, 0xD4DBEF); c.text("波次 \(wave) / 3", 466, 15, 18, 0xD4DBEF)
        c.text("存活 \(cities.filter { $0 }.count) 城", 664, 15, 18, 0xD4DBEF); c.text("\(score)", 857, 12, 22, 0xFFE381)
        c.text("●  地平线防卫网", 25, 501, 16, 0x77CCBD)
        c.text("瞄准前方 · 爆圈连锁拦截", 357, 501, 16, 0xD0D4E5)
        c.text("余弹  \(rounds.reduce(0, +))", 790, 501, 16, 0xF6DFA4)
        if outcome != .playing {
            c.rect(280, 198, 400, 113, 0x12192E, 0.96)
            c.text(outcome == .won ? "地平线重归宁静" : "防卫网离线", 367, 215, 28, 0xFFDC86)
            c.text("点按重新开始", 414, 267, 17, 0xC7E7DE)
        }
    }
}
