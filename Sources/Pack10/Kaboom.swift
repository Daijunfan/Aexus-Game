import Foundation
import OldGamesArcadeCore

let p10g09 = Cartridge("pack10-09", "接炸弹", "Kaboom!", "经典反应街机",
    "左右移动水桶，或按住鼠标跟随。连续接弹加分，漏接会损失一只桶。挺过三轮轰炸。", make: { BombBucketGame($0) }, demo: { t in
        InputFrame(held: [.click], x: t < 84 ? 598 : 710, y: 436)
    })

private final class BombBucketGame: ArcadeGame, ArcadeAudioSource {
    private var sound = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private struct Bomb {
        var x: Double
        var y = 122.0
        var speed: Double
    }
    private var bombs = [Bomb]()
    private var bucket = 480.0
    private var thrower = 598.0
    private var buckets = 3
    private var round: Int
    private let startingRound: Int
    private var ticks = 0, due = 1, launched = 0, streak = 0, splash = 0, flash = 0
    private var splashX = 0.0, splashY = 0.0
    var score = 0
    var outcome = Outcome.playing
    init(_ level: Int) {
        startingRound = min(3, max(1, level))
        round = startingRound
    }
    var stateKey: String {
        "\(Int(bucket))|\(round)|\(buckets)|\(score)|" + bombs.map { "\(Int($0.x)),\(Int($0.y))" }.joined(separator: "/")
    }
    private var quota: Int { 9 + 4 * round }
    func step(_ input: InputFrame) {
        if outcome != .playing {
            if input.pressed.contains(.action) {
                buckets = 3; bucket = 480; round = startingRound; resetVolley()
                outcome = .playing; score = 0
            }
            return
        }
        ticks += 1
        let previousBucket = bucket
        let stride = 7.8
        if input.held.contains(.left) { bucket -= stride }
        if input.held.contains(.right) { bucket += stride }
        if input.held.contains(.click) && input.x.isFinite {
            bucket += min(13, max(-13, input.x - bucket))
        }
        bucket = max(39, min(921, bucket))
        splash = max(0, splash - 1); flash = max(0, flash - 1)
        due -= 1
        if launched < quota {
            let phase = Double(ticks - 1) * (0.012 + Double(round) * 0.0014)
            thrower = 480 + 315 * sin(phase + 0.38) + (round == 3 ? 64 * sin(2.5 * phase) : 0)
            if due <= 0 {
                bombs.append(Bomb(x: thrower, speed: 2.8 + Double(round) * 0.45))
                launched += 1; due = 56 - 7 * round
            }
        }
        for index in bombs.indices.reversed() {
            let old = bombs[index].y
            bombs[index].speed += 0.026
            bombs[index].y += bombs[index].speed
            let bomb = bombs[index]
            let caughtY = (0..<buckets).reversed().map { 464.0 - Double($0)*27 }.first { rim in
                guard old < rim && bomb.y >= rim else { return false }
                let fraction = (rim-old)/(bomb.y-old)
                let center = previousBucket + fraction*(bucket-previousBucket)
                return abs(bomb.x-center) < 40
            }
            if let caughtY {
                splashX = bomb.x; splashY = caughtY; splash = 20; streak += 1
                sound.cue(392 + Double(min(streak,12))*24, 0.075, 1)
                score += 10 * round + min(streak, 15)
                bombs.remove(at: index)
            } else if bombs[index].y > 506 {
                sound.cue(74, 0.22, 3)
                buckets -= 1; streak = 0; flash = 30; bombs.removeAll()
                due = 85
                if buckets == 0 { outcome = .lost }
                break
            }
        }
        if launched >= quota && bombs.isEmpty && outcome == .playing {
            if round == 3 { outcome = .won }
            else { round += 1; resetVolley() }
        }
    }
    private func resetVolley() {
        bombs.removeAll(); launched = 0; due = 55; ticks = 0; streak = 0
        flash = 0; splash = 0
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0x172438)
        c.rect(0, 56, 960, 447, 0x263c4e)
        for row in 0..<7 {
            for column in 0..<16 {
                let x = Double(column * 72 - (row % 2) * 36)
                c.rect(x, 62 + Double(row * 66), 69, 62, row % 2 == 0 ? 0x2b4453 : 0x29414e)
            }
        }
        c.rect(0, 117, 960, 11, 0x121c2a)
        for i in 0..<24 { c.rect(Double(i*42), 116, 23, 4, 0xa9bbc0) }
        let x = thrower
        c.rect(x-22, 89, 44, 27, 0xdbe2cb)
        for j in 0..<3 { c.rect(x-22, 91+Double(j*9), 44, 4, 0x303948) }
        c.circle(x, 81, 16, 0xf0b580); c.rect(x-18, 69, 36, 7, 0x161f2a)
        c.rect(x-13, 78, 26, 6, 0x293445); c.circle(x+6, 81, 2, 0xffffc7)
        c.line(x+20, 96, x+34, 104, 7, 0xe8a470)
        for b in bombs {
            c.circle(b.x+2, b.y+3, 11, 0x17232d); c.circle(b.x, b.y, 10, 0x101722)
            c.circle(b.x-3, b.y-3, 2.5, 0x97b7b5)
            c.line(b.x+3, b.y-8, b.x+8, b.y-15, 2, 0xc9a573)
            c.circle(b.x+8, b.y-15, ticks % 10 < 5 ? 4 : 2.5, 0xffd253)
        }
        for i in 0..<buckets {
            let y = 464 - Double(i * 27)
            c.rect(bucket-32, y, 64, 18, 0x528da1); c.rect(bucket-27, y+16, 54, 5, 0x30596c)
            c.rect(bucket-38, y-3, 76, 7, 0xc2e5e9); c.rect(bucket-32, y-2, 64, 3, 0x36d9e2)
            c.rect(bucket-20, y+6, 6, 9, 0x92c9d3)
        }
        if splash > 0 {
            let t = Double(20-splash)
            for i in -3...3 { c.circle(splashX + Double(i)*t*0.62, splashY-9-t*(1.9-abs(Double(i))*0.26), 3, 0x9ef8ff) }
        }
        if flash > 0 { c.rect(0, 490, 960, 13, 0xffa348, Double(flash)/30) }
        c.text("BOMB SQUAD", 22, 14, 21, 0xffd25c); c.text("WAVE  \(round)/3", 281, 16, 17, 0xe8e6d2)
        c.text("CHAIN  \(streak)", 500, 16, 17, 0xa3dce3); c.text("SCORE  \(score)", 730, 16, 17, 0xe8e6d2)
        c.text("投弹  \(launched) / \(quota)", 26, 509, 16, 0xaac7d0)
        if outcome != .playing {
            c.rect(283, 218, 394, 85, 0x142134)
            c.text(outcome == .won ? "三轮拆弹成功" : "水桶耗尽", 320, 229, 25, 0xffda67)
            c.text("按 R 再次出勤", 320, 268, 16, 0xdeeeee)
        }
    }
}
