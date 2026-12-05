import Foundation
import OldGamesArcadeCore

let p10g10 = Cartridge("pack10-10", "直升机", "Helicopter Game", "经典反应街机",
    "按住动作键、向上或鼠标拉升，松开下降。观察前方岩柱与上下气流，飞抵三段洞道的出口。", make: { TunnelRotorGame($0) }, demo: { t in
        // Eight lift ticks balance nine falling ticks. Coast first to follow the sloping passage.
        let phase = t % 17
        return InputFrame(held: (5..<13).contains(phase) ? [.action] : [])
    })

private final class TunnelRotorGame: ArcadeGame, ArcadeAudioSource {
    private var sound = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private var section: Int
    private let startingSection: Int
    private var distance = 0.0, y = 264.0, vy = 0.0
    private var trail = [Double]()
    private var lifting = false
    private let craftX = 186.0
    private var goal: Double { Double(2500 + section * 620) }
    var outcome = Outcome.playing
    var score = 0
    init(_ level: Int) {
        startingSection = max(1, min(level, 3)); section = startingSection
        y = center(craftX)
    }
    var stateKey: String { "\(section)/\(Int(distance))/\(Int(y))/\(Int(vy*10))/\(outcome.rawValue)" }
    private func center(_ world: Double) -> Double {
        283 + 68 * sin(world/320 + Double(section-1)) + Double(9*section) * cos(world/143)
    }
    private func ceiling(_ world: Double) -> Double {
        center(world) - (132 - Double(section*10)) + 7 * sin(world/81)
    }
    private func floorY(_ world: Double) -> Double {
        center(world) + (132 - Double(section*10)) + 9 * cos(world/97)
    }
    private func obstacle(_ n: Int) -> (x: Double, y: Double, h: Double) {
        let x = Double(930 + n * 535)
        let h = Double(43 + 9 * section + (n%3)*9)
        return (x, (n+section)%2 == 0 ? ceiling(x) - 8 : floorY(x) - h, h+8)
    }
    private func wind(_ world: Double) -> Double {
        guard section > 1 && world > 730 else { return 0 }
        let place = Int(world)/340
        if place % 4 == 1 { return -0.026 }
        if section == 3 && place % 4 == 3 { return 0.03 }
        return 0
    }
    func step(_ input: InputFrame) {
        if outcome != .playing {
            if input.pressed.contains(.action) {
                section = startingSection; distance = 0; vy = 0; y = center(craftX)
                score = 0; outcome = .playing; trail.removeAll()
            }
            return
        }
        let priorLift = lifting
        lifting = !input.held.isDisjoint(with: [.up, .action, .click]) || input.pressed.contains(.action)
        if lifting && !priorLift { sound.cue(123, 0.10, 2) }
        vy = min(3.7, max(-3.7, vy * 0.994 + (lifting ? -0.087 : 0.078) + wind(distance+craftX)))
        y += vy; distance += 1.80 + Double(section)*0.19
        trail.append(y+5)
        if trail.count > 26 { trail.removeFirst() }
        let world = craftX + distance
        if y - 11 < max(ceiling(world-15), ceiling(world+16)) || y + 10 > min(floorY(world-15), floorY(world+16)) {
            outcome = .lost
        }
        for n in 0..<9 {
            let rock = obstacle(n)
            if world+17 >= rock.x && world-20 <= rock.x+38 && y+9 >= rock.y && y-10 <= rock.y+rock.h {
                outcome = .lost
            }
        }
        if outcome == .lost { sound.cue(61, 0.24, 3) }
        score = (section-startingSection)*500 + Int(distance/10)
        if distance >= goal && outcome == .playing {
            sound.cue(740, 0.14, 1)
            if section == 3 { outcome = .won }
            else { section += 1; distance = 0; vy = 0; y = center(craftX); trail.removeAll() }
        }
    }
    func draw(_ c: Canvas) {
        let highlight: UInt32 = section == 1 ? 0x80f59a : (section == 2 ? 0x94ecda : 0xf3c07a)
        c.rect(0, 0, 960, 540, 0x10241e)
        for k in 0..<43 {
            let x = (Double(k * 97) - distance/3).truncatingRemainder(dividingBy: 987)
            let sx = x < 0 ? x+987 : x
            c.line(sx, Double(164+(k*71)%211), sx+12, Double(164+(k*71)%211), 1, 0x305549)
        }
        for k in 0..<81 {
            let sx = Double(k*12)
            let world = sx + distance
            let roof = ceiling(world), ground = floorY(world)
            c.rect(sx, 0, 12, roof, 0x284736); c.rect(sx, ground, 12, 540-ground, 0x284736)
            c.rect(sx, roof-12, 12, 10, 0x44684d); c.rect(sx, ground+2, 12, 10, 0x44684d)
            c.rect(sx, roof-3, 12, 3, highlight); c.rect(sx, ground, 12, 3, highlight)
            let flow = wind(world)
            if k % 5 == 0 && flow != 0 {
                let cy = center(world)
                let sign = flow < 0 ? -1.0 : 1.0
                c.line(sx, cy-11*sign, sx, cy+9*sign, 2, 0x477569)
                c.line(sx, cy+9*sign, sx-4, cy+4*sign, 2, 0x477569)
            }
        }
        for n in 0..<9 {
            let rock = obstacle(n), sx = rock.x-distance
            if sx < -40 || sx > 960 { continue }
            c.rect(sx, rock.y, 38, rock.h, 0x688566)
            c.rect(sx+4, rock.y+3, 7, rock.h-6, 0xa8ba80)
            for i in 0..<4 { c.rect(sx+16, rock.y+Double(i)*13+6, 14, 4, 0x3d5843) }
        }
        for (i, py) in trail.reversed().enumerated() where i % 3 == 0 {
            c.circle(craftX-24-Double(i)*2.8, py+Double(i)*0.23, 2+Double(i)*0.08, 0xbbe8c6, 0.7-Double(i)*0.019)
        }
        let x = craftX
        c.line(x-21, y-1, x-46, y-9, 5, highlight)
        c.line(x-44, y-15, x-47, y+1, 3, 0xd7eddc)
        c.circle(x, y, 13, highlight); c.rect(x-19, y-7, 22, 15, highlight)
        c.circle(x+6, y-2, 7, 0x174543)
        c.line(x-10, y+7, x-13, y+15, 2, 0xc1ddd0); c.line(x-21, y+15, x+14, y+15, 2, 0xc1ddd0)
        c.line(x-5, y-11, x-5, y-17, 3, 0xe3f1dd)
        let span = 12 + abs(sin(distance*0.22))*17
        c.line(x-5-span, y-17, x-5+span, y-17, 2, lifting ? 0xffffff : 0xb4d7bd)
        c.rect(0, 0, 960, 54, 0x10231f)
        c.text("CAVERN AIR", 24, 12, 21, highlight); c.text("洞段  \(section) / 3", 283, 17, 15, 0xd7e6cb)
        c.rect(464, 25, 211, 5, 0x3f5b4c); c.rect(464, 25, 211*min(1,distance/goal), 5, highlight)
        c.text("\(Int(max(0,goal-distance)/10)) m  TO EXIT", 731, 16, 16, 0xc9e6cd)
        if outcome != .playing {
            c.rect(336, 216, 328, 90, 0x11231f)
            c.text(outcome == .won ? "穿越全部洞道" : "机体触岩", 369, 230, 25, highlight)
            c.text("按 R 重新起飞", 369, 268, 16, 0xdbe9d8)
        }
    }
}
