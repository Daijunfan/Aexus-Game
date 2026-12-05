import Foundation
import CoreGraphics
import OldGamesArcadeCore

let p10g11 = Cartridge("pack10-11", "超级六边形", "Super Hexagon", "经典反应街机",
    "左右绕核心旋转。穿过收缩六边形的缺口，每段六圈；留心变向与螺旋墙。", make: { PrismOrbitGame($0) }, demo: { t in
        InputFrame(held: t < 40 ? [.right] : [])
    })

private final class PrismOrbitGame: ArcadeGame, ArcadeAudioSource {
    private var sound = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private struct Wall {
        var radius: Double
        let gap: Int
        let style: Int
        let thickness: Double
        func sealed(_ sector: Int) -> Bool {
            let n = (sector - gap + 6) % 6
            switch style {
            case 0: return n != 0 && n != 1
            case 1: return n != 0 && n != 3
            default: return n != 0
            }
        }
    }
    private let unit = Double.pi / 3
    private let orbit = 75.0
    private let start: Int
    private var stage: Int
    private var angle = 0.0, rotation = 0.0
    private var wallCount = 1, crossed = 0, delay = 115
    private var walls = [Wall(radius: 325, gap: 0, style: 0, thickness: 22)]
    var score = 0
    var outcome = Outcome.playing
    init(_ level: Int) { start = max(1,min(level,3)); stage = start }
    var stateKey: String {
        "\(stage)/\(Int(angle*100))/\(crossed)/\(outcome.rawValue)/" + walls.map { "\(Int($0.radius)):\($0.gap)" }.joined(separator: ",")
    }
    private func normalize(_ a: Double) -> Double {
        let part = a.truncatingRemainder(dividingBy: 2 * Double.pi)
        return part < 0 ? part + 2 * Double.pi : part
    }
    private func resetWalls() {
        walls = [Wall(radius: 325, gap: 0, style: 0, thickness: 22)]
        wallCount = 1; crossed = 0; delay = 115
    }
    func step(_ input: InputFrame) {
        if outcome != .playing {
            if input.pressed.contains(.action) { stage = start; angle = 0; rotation = 0; resetWalls(); score = 0; outcome = .playing }
            return
        }
        if input.held.contains(.left) { angle -= 0.054 }
        if input.held.contains(.right) { angle += 0.054 }
        angle = normalize(angle)
        let dir = stage > 1 && (crossed / 2) % 2 == 1 ? -1.0 : 1.0
        rotation = normalize(rotation + dir * (0.0018 + Double(stage)*0.0018))
        delay -= 1
        if wallCount < 6 && delay <= 0 {
            let zigzag = (wallCount % 2 == 0 ? 1 : 4)
            let gap = stage == 3 ? (wallCount*5)%6 : (wallCount + zigzag)%6
            walls.append(Wall(radius: 380, gap: gap, style: (wallCount+stage)%3, thickness: Double(18 + 4*stage)))
            wallCount += 1; delay = 128 - 13*stage
        }
        let speed = 1.27 + 0.31*Double(stage)
        for j in walls.indices.reversed() {
            walls[j].radius -= speed
            let wall = walls[j]
            // Sample the two edges of the ship as well as its centre.
            for offset in [-0.046, 0.0, 0.046] {
                let local = normalize(angle+offset)
                let sector = min(5, Int(local/unit))
                let apothemScale = cos(unit/2) / cos(local - (Double(sector)+0.5)*unit)
                if wall.sealed(sector) && wall.radius*apothemScale < orbit+3 &&
                    (wall.radius+wall.thickness)*apothemScale > orbit-3 {
                    sound.cue(70, 0.23, 2); outcome = .lost; return
                }
            }
            if wall.radius + wall.thickness <= 46 {
                sound.cue(280 + Double(crossed)*55, 0.085, 1)
                walls.remove(at: j); crossed += 1; score += 100*stage
            }
        }
        if crossed >= 6 {
            if stage >= 3 { outcome = .won }
            else { stage += 1; resetWalls() }
        }
    }
    private func point(_ a: Double, _ r: Double) -> CGPoint {
        CGPoint(x: 480 + r*cos(a), y: 282 + r*sin(a))
    }
    private func fill(_ c: Canvas, _ points: [CGPoint], _ ink: UInt32) {
        guard let first = points.first else { return }
        c.context.setFillColor(c.color(ink)); c.context.beginPath(); c.context.move(to: first)
        for p in points.dropFirst() { c.context.addLine(to: p) }
        c.context.closePath(); c.context.fillPath()
    }
    func draw(_ c: Canvas) {
        let bright: UInt32 = stage == 1 ? 0xfbb75f : (stage == 2 ? 0x43ecd4 : 0xec88fd)
        let dark: UInt32 = stage == 1 ? 0x58303b : (stage == 2 ? 0x123b4e : 0x44224c)
        let mid: UInt32 = stage == 1 ? 0x743747 : (stage == 2 ? 0x18505d : 0x592c61)
        c.rect(0,0,960,540,dark)
        for k in 0..<6 {
            let a = Double(k)*unit+rotation
            fill(c, [point(a,0),point(a,830),point(a+unit,830)], k%2 == 0 ? dark : mid)
        }
        for wall in walls {
            for k in 0..<6 where wall.sealed(k) {
                let a = Double(k)*unit + rotation
                fill(c, [point(a,wall.radius),point(a+unit,wall.radius),point(a+unit,wall.radius+wall.thickness),point(a,wall.radius+wall.thickness)], bright)
            }
        }
        fill(c, (0..<6).map { point(Double($0)*unit+rotation,56) }, bright)
        fill(c, (0..<6).map { point(Double($0)*unit+rotation,50) }, 0x231c35)
        c.text("\(crossed)/6", 462, 269, 21, 0xffebcf)
        let a = angle+rotation
        fill(c, [point(a,orbit+8),point(a-0.09,orbit-5),point(a+0.09,orbit-5)], 0xffffff)
        c.rect(0,0,960,50,0x211b2a); c.text("HEXAGON", 22, 8, 24, bright)
        c.text("旋层  \(stage) / 3", 255, 13, 17, 0xeee9ef); c.text("穿越  \(crossed) / 6", 486, 13, 17, 0xeee9ef)
        c.text("SCORE  \(score)", 742, 13, 17, bright)
        if outcome != .playing {
            c.rect(289, 383, 382, 74, 0x211b2a)
            c.text(outcome == .won ? "全轨道突破" : "撞上收缩壁", 313, 392, 23, bright)
            c.text("按 R 重新进入", 313, 425, 15, 0xf1eef4)
        }
    }
}
