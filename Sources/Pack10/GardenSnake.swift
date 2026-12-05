import Foundation
import OldGamesArcadeCore

let p10g01 = Cartridge("pack10-01", "贪吃蛇", "Snake", "经典反应街机",
    "方向键转弯，吃果实长大。避开围墙与蛇身。金果加分，R 重开。") { GardenSnake($0) } demo: { tick in
    let direction: Button = tick < 45 ? .right : (tick < 83 ? .up : .left)
    return InputFrame(held: [direction])
}

private struct SoilCell: Hashable {
    let x: Int
    let y: Int
    func offset(_ d: SoilCell) -> SoilCell { SoilCell(x: x + d.x, y: y + d.y) }
}

private final class GardenSnake: ArcadeGame, ArcadeAudioSource {
    private var audio = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }

    let level: Int
    let width = 26, height = 18
    var body: [SoilCell] = (0..<4).map { SoilCell(x: 6 - $0, y: 9) }
    var direction = SoilCell(x: 1, y: 0)
    var turns: [SoilCell] = []
    var fences = Set<SoilCell>()
    var fruit = SoilCell(x: 9, y: 9)
    var eaten = 0, score = 0, phase = 0
    var seed: UInt32 = 9301
    var outcome: Outcome = .playing
    var goal: Int { 6 + level * 2 }
    var stateKey: String { "\(body)-\(direction)-\(fruit)-\(eaten)-\(outcome.rawValue)" }

    init(_ requested: Int) {
        level = min(3, max(1, requested))
        if level >= 2 {
            for x in 10...16 {
                fences.insert(SoilCell(x: x, y: 5))
                fences.insert(SoilCell(x: x, y: 13))
            }
        }
        if level == 3 {
            for y in 7...11 {
                fences.insert(SoilCell(x: 18, y: y))
                if y != 9 { fences.insert(SoilCell(x: 3, y: y)) }
            }
        }
    }

    func step(_ input: InputFrame) {
        guard outcome == .playing, let head = body.first else { return }
        let choices: [(Button, SoilCell)] = [(.up, .init(x: 0,y: -1)), (.down,.init(x: 0,y: 1)),
                                              (.left,.init(x: -1,y: 0)), (.right,.init(x: 1,y: 0))]
        if let (_, want) = choices.first(where: { input.pressed.contains($0.0) }) ??
            choices.first(where: { input.held.contains($0.0) }) {
            let prior = turns.last ?? direction
            if turns.count < 2 && prior.x * want.x + prior.y * want.y == 0 { turns.append(want) }
        }
        phase += 1
        guard phase >= max(8, 16 - level - eaten / 3) else { return }
        phase = 0
        if turns.isEmpty == false { direction = turns.removeFirst() }
        let next = head.offset(direction)
        let growing = next == fruit
        let coil = growing ? body[...] : body.dropLast()
        if next.x < 0 || next.x >= width || next.y < 0 || next.y >= height ||
            fences.contains(next) || coil.contains(next) {
            audio.send(ArcadeTone(83, 0.20, 0.18, 2))
            outcome = .lost
            return
        }
        body.insert(next, at: 0)
        if growing {
            score += (eaten % 4 == 3 ? 250 : 100) * level
            audio.send(ArcadeTone(eaten % 4 == 3 ? 987.77 : 659.25, 0.09, 0.16, 1))
            eaten += 1
            guard eaten < goal else {
                audio.send(ArcadeTone(1318.5, 0.19, 0.14, 1)); outcome = .won; return
            }
            let vacant = (0..<(width * height)).map { SoilCell(x: $0 % width, y: $0 / width) }
                .filter { !fences.contains($0) && !body.contains($0) }
            guard !vacant.isEmpty else { outcome = .won; return }
            seed = seed &* 1664525 &+ 1013904223
            fruit = vacant[Int(seed) % vacant.count]
        } else { _ = body.popLast() }
    }

    func draw(_ c: Canvas) {
        let ink: UInt32 = 0x294132
        c.rect(0,0,960,540,0x263d38)
        c.rect(24,27,641,486,0x142d29)
        c.rect(31,34,627,472,0x968f68)
        c.rect(39,42,611,456,0xc5cf94)
        c.text("G A R D E N   •   L C D",52,46,16,ink)
        c.rect(48,74,576,400,ink)
        c.rect(50,76,572,396,0xadbf80)
        for i in 0...width { c.line(50+Double(i*22),76,50+Double(i*22),472,0.6,ink,0.14) }
        for i in 0...height { c.line(50,76+Double(i*22),622,76+Double(i*22),0.6,ink,0.14) }
        for p in fences {
            let x = 50 + Double(p.x * 22), y = 76 + Double(p.y * 22)
            c.rect(x+1,y+2,20,18,ink); c.line(x+2,y+10,x+19,y+10,1,0xabbf82)
            c.line(x+9,y+3,x+9,y+9,1,0xabbf82)
        }
        for (i,p) in body.enumerated().reversed() {
            let x = 51 + Double(p.x*22), y = 77 + Double(p.y*22)
            c.rect(x,y,20,20,i == 0 ? 0x233626 : 0x47643b)
            if i == 0 {
                let dx = Double(direction.x), dy = Double(direction.y)
                for side in [-1.0,1.0] {
                    c.rect(x+8+dx*5-dy*5*side,y+8+dy*5+dx*5*side,4,4,0xe0eab8)
                }
            } else { c.rect(x+4,y+4,12,12,0x64834d); c.rect(x+7,y+6,4,4,0x8ea463) }
        }
        let fx = 61 + Double(fruit.x*22), fy = 88 + Double(fruit.y*22)
        c.circle(fx,fy,8, eaten % 4 == 3 ? 0xba8528 : 0x9a4337)
        c.line(fx,fy-6,fx+4,fy-11,2,ink); c.circle(fx-3,fy-3,2,0xeaaf79)
        c.circle(706,75,5,0xe8a455); c.text("HANDHELD  /  01",724,60,17,0xc0d4ae)
        c.text("SNAKE",692,110,48,0xf3e9bf)
        c.text(["果园", "篱笆", "回廊"][level-1],696,183,24,0xa6ca92)
        c.text("采集  \(eaten) / \(goal)",696,260,24,0xf3e9bf)
        c.rect(697,307,193,7,0x425c4d); c.rect(697,307,193*Double(eaten)/Double(goal),7,0xbace78)
        c.text("积分  \(score)",696,345,20,0xe8dfb8)
        c.text(outcome == .lost ? "撞到了！" : (outcome == .won ? "果园丰收！" : "方向键 · 转弯"),696,435,20,0xefbd73)
    }
}
