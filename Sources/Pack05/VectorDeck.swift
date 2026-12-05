import Foundation
import CoreGraphics
import OldGamesArcadeCore

// Local drawing vocabulary for the last three cabinets. All coordinates use the frozen canvas.
struct FlightVector {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ other: Self) -> Double { hypot(x - other.x, y - other.y) }
}

struct FlightShot {
    var p: FlightVector
    var vx, vy: Double
    var kind: Int
    var power: Int = 1
    mutating func advance() { p.x += vx; p.y += vy }
    var outside: Bool { p.x < -30 || p.x > 990 || p.y < -30 || p.y > 574 }
}

struct FlightSpark {
    var p: FlightVector
    var vx, vy: Double
    var life: Int
    let tint: UInt32
}

struct FlightFX {
    var sparks: [FlightSpark] = []
    mutating func burst(_ p: FlightVector, _ tint: UInt32, _ count: Int = 10) {
        for i in 0..<count {
            let a = Double(i) * 2.39996
            let v = 0.7 + Double((i * 7) % 6) * 0.35
            sparks.append(FlightSpark(p: p, vx: cos(a) * v, vy: sin(a) * v, life: 18 + i % 10, tint: tint))
        }
        if sparks.count > 250 { sparks.removeFirst(sparks.count - 250) }
    }
    mutating func tick() {
        for i in sparks.indices {
            sparks[i].p.x += sparks[i].vx; sparks[i].p.y += sparks[i].vy; sparks[i].life -= 1
        }
        sparks.removeAll { $0.life <= 0 }
    }
    func draw(_ c: Canvas) {
        for s in sparks {
            c.line(s.p.x, s.p.y, s.p.x - s.vx * 2.4, s.p.y - s.vy * 2.4, 1.7, s.tint, min(1, Double(s.life) / 12))
        }
    }
}

func flightFace(_ c: Canvas, _ points: [FlightVector], _ color: UInt32) {
    guard let first = points.first else { return }
    let ctx = c.context
    ctx.beginPath(); ctx.move(to: CGPoint(x: first.x, y: first.y))
    for p in points.dropFirst() { ctx.addLine(to: CGPoint(x: p.x, y: p.y)) }
    ctx.closePath(); ctx.setFillColor(c.color(color)); ctx.fillPath()
}

func flightSprite(_ c: Canvas, _ p: FlightVector, _ angle: Double, _ scale: Double,
                  _ shape: [(Double, Double)], _ tint: UInt32) {
    let cs = cos(angle) * scale, sn = sin(angle) * scale
    flightFace(c, shape.map { v in FlightVector(p.x + v.0 * cs - v.1 * sn, p.y + v.0 * sn + v.1 * cs) }, tint)
}

func flightMove(_ p: inout FlightVector, _ i: InputFrame, speed: Double,
                x: ClosedRange<Double>, y: ClosedRange<Double>) {
    let dx = (i.held.contains(.right) ? 1.0 : 0.0) - (i.held.contains(.left) ? 1.0 : 0.0)
    let dy = (i.held.contains(.down) ? 1.0 : 0.0) - (i.held.contains(.up) ? 1.0 : 0.0)
    let scale = speed / max(1, hypot(dx,dy))
    p.x = min(x.upperBound, max(x.lowerBound, p.x + dx * scale))
    p.y = min(y.upperBound, max(y.lowerBound, p.y + dy * scale))
}

func flightMeter(_ c: Canvas, _ x: Double, _ y: Double, _ width: Double, _ fraction: Double, _ tint: UInt32) {
    c.rect(x,y,width,6,0x29404c)
    c.rect(x,y,width * max(0, min(1, fraction)),6,tint)
}

// The UI drains these events once per fixed step. Preview and headless sessions only advance rules.
struct FlightSynth {
    private var tones: [ArcadeTone] = []
    mutating func note(_ frequency: Double, _ duration: Double, _ level: Double, _ waveform: Int) {
        if tones.count < 8 { tones.append(ArcadeTone(frequency,duration,level,waveform)) }
    }
    mutating func take() -> [ArcadeTone] {
        let pending = tones
        tones.removeAll(keepingCapacity:true)
        return pending
    }
}
