import Foundation
import CoreGraphics
import OldGamesArcadeCore

let p10g12 = Cartridge("pack10-12", "自由滑雪", "SkiFree", "经典反应街机",
    "左右刻滑，上键减速，下键收身加速。走橙网缺口、穿旗门赚分，踩蓝色跳台腾空越障。避开树石，别让雪怪追上。", make: { FreeSkiGame($0) }, demo: { t in
        InputFrame(held: t < 53 ? [.left, .down] : (t < 88 ? [.right] : [.down]))
    })

private final class FreeSkiGame: ArcadeGame, ArcadeAudioSource {
    private var sound = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private enum Kind { case fir, rock, ramp, gate, safetyNet }
    private struct Feature { let x, world: Double; let kind: Kind; var done = false }
    private let start: Int
    private var stage: Int
    private var features = [Feature]()
    private var x = 480.0, distance = 0.0, bearing = 0.0, speed = 1.8
    private var air = 0, grace = 0, stamina = 3, gates = 0
    private var beast = -420.0
    private var tracks: [(x: Double, world: Double)] = []
    private let skierY = 236.0
    private var finish: Double { Double(3400+stage*750) }
    var score = 0
    var outcome = Outcome.playing
    init(_ level: Int) {
        start = max(1, min(3, level)); stage = start
        makeCourse()
    }
    private var netOpening: Double { Double(143 - 13*stage) }
    private func makeCourse() {
        features.removeAll(); tracks.removeAll()
        for row in 0..<28 {
            let w = Double(197+row*200)
            if w >= finish-140 { break }
            // Leave an unobstructed approach to each marked crossing.
            if row % 4 == 1 {
                let gapCenter = (row / 4 + stage) % 2 == 0 ? 317.0 : 643.0
                features.append(Feature(x: gapCenter, world: w+75, kind: .safetyNet))
                continue
            }
            let lane = Double(166 + ((row*197+stage*87)%626))
            switch row % 6 {
            case 0, 4:
                features.append(Feature(x: lane, world: w, kind: .gate))
            case 1:
                features.append(Feature(x: lane, world: w, kind: .ramp))
                features.append(Feature(x: lane, world: w+79, kind: .rock))
            default:
                features.append(Feature(x: lane, world: w, kind: .fir))
            }
            let offset = lane < 480 ? 150.0 : -150.0
            features.append(Feature(x: lane+offset, world: w+21, kind: row%3 == 0 ? .rock : .fir))
            if stage > 1 {
                features.append(Feature(x: 133 + Double((row*303+50)%696), world: w+116, kind: .fir))
            }
            if stage == 3 && row % 3 == 0 {
                features.append(Feature(x: lane-offset/2, world: w+147, kind: .rock))
            }
        }
    }
    var stateKey: String { "\(stage):\(Int(x)):\(Int(distance)):\(air):\(stamina):\(gates):\(score):\(outcome.rawValue)" }
    private func resetSlope() {
        x = 480; distance = 0; bearing = 0; speed = 1.8; air = 0; grace = 0; beast = -420
        makeCourse()
    }
    func step(_ input: InputFrame) {
        if outcome != .playing {
            if input.pressed.contains(.action) {
                stage = start; stamina = 3; score = 0; gates = 0; resetSlope(); outcome = .playing
            }
            return
        }
        var turn = 0.0
        if input.held.contains(.left) { turn -= 1 }
        if input.held.contains(.right) { turn += 1 }
        bearing += (turn - bearing) * (air == 0 ? 0.067 : 0.019)
        let cruise = 2.24 + Double(stage)*0.1
        let target = input.held.contains(.up) ? 1.0 : (input.held.contains(.down) ? cruise+1.20 : cruise)
        speed += (target-speed)*0.035
        let old = distance
        x = min(913, max(47, x+bearing*(speed+1.5)))
        distance += speed*(1.0-0.24*abs(bearing))
        air = max(0,air-1); grace = max(0,grace-1)
        if air == 0 && (tracks.last.map { distance-$0.world >= 8 } ?? true) {
            tracks.append((x,distance))
            if tracks.count > 38 { tracks.removeFirst() }
        }
        for i in features.indices where !features[i].done && features[i].world <= distance && features[i].world > old {
            features[i].done = true
            let dx = abs(features[i].x-x)
            switch features[i].kind {
            case .gate:
                if dx < 54 { sound.cue(790, 0.09, 0); score += 100; gates += 1 }
            case .ramp:
                if dx < 29 && air == 0 { sound.cue(523, 0.12, 1); air = 84; score += 45 }
            case .safetyNet:
                if dx > netOpening-8 && grace == 0 { crash() }
            case .fir, .rock:
                if dx < 18 && air < 8 && grace == 0 {
                    crash()
                } else if dx < 25 && air >= 8 { score += 65 }
            }
        }
        if stage == 3 {
            beast += 1.80
            if beast >= distance-13 { outcome = .lost }
        }
        if distance >= finish && outcome == .playing {
            score += 350 + 50*stamina
            if stage == 3 { outcome = .won }
            else { stage += 1; stamina = min(3,stamina+1); resetSlope() }
        }
    }
    private func crash() {
        sound.cue(98, 0.15, 3)
        stamina -= 1; grace = 95; speed = 0.7
        if stamina <= 0 { outcome = .lost }
    }
    private func fence(_ c: Canvas, _ left: Double, _ right: Double, _ y: Double) {
        c.rect(left,y-13,right-left,12,0xe6804e,0.78)
        c.line(left,y-14,right,y-14,2,0xbd5636)
        for pos in stride(from:left, to:right-9, by:19) {
            c.line(pos,y-2,pos+8,y-12,1.5,0xffdd9a)
        }
        c.line(left,y-18,left,y,3,0x764b3c)
        c.line(right,y-18,right,y,3,0x764b3c)
    }
    private func triangle(_ c: Canvas, _ x: Double, _ y: Double, _ half: Double, _ h: Double, _ ink: UInt32) {
        c.context.setFillColor(c.color(ink)); c.context.beginPath()
        c.context.move(to: CGPoint(x:x,y:y-h)); c.context.addLine(to: CGPoint(x:x+half,y:y))
        c.context.addLine(to: CGPoint(x:x-half,y:y)); c.context.closePath(); c.context.fillPath()
    }
    private func fir(_ c: Canvas, _ x: Double, _ y: Double) {
        c.line(x, y+2, x+23, y-4, 7, 0xc4d6e1); c.rect(x-3, y-15, 6, 17, 0x775447)
        triangle(c,x,y-8,18,30,0x347064); triangle(c,x,y-20,15,32,0x489282)
        triangle(c,x-1,y-31,9,21,0xecf5f4)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xedf5f6)
        for k in 0..<54 {
            let sx = Double((k*179)%933)
            let sy = Double(k*107) - distance
            let rem = sy.truncatingRemainder(dividingBy: 490)
            let py = 50 + (rem < 0 ? rem+490 : rem)
            c.line(sx,py,sx+9,py-2,1.5,0xc8dce4)
        }
        for side in [12.0,946.0] {
            for j in 0..<6 {
                let sy = 32 + Double(j)*112 - distance.truncatingRemainder(dividingBy:112)
                fir(c, side, sy)
            }
        }
        for t in tracks { let sy = skierY+t.world-distance
            c.line(t.x-6,sy,t.x-6,sy+5,2,0xd2e1eb); c.line(t.x+6,sy,t.x+6,sy+5,2,0xd2e1eb)
        }
        for f in features {
            let sy = skierY+f.world-distance
            if sy < 43 || sy > 599 { continue }
            let fx = f.x
            switch f.kind {
            case .safetyNet:
                fence(c,0,fx-netOpening,sy); fence(c,fx+netOpening,960,sy)
            case .fir: fir(c,fx,sy)
            case .rock:
                c.line(fx-11,sy,fx+14,sy,6,0xbcd1d9); c.circle(fx,sy-5,10,0x738392); c.circle(fx-3,sy-10,6,0xcbd9dd)
            case .ramp:
                c.rect(fx-29,sy-16,58,23,0x78c7da)
                for j in 0..<3 { c.line(fx-25,sy-11+Double(j)*6,fx+25,sy-11+Double(j)*6,2,0xd9faff) }
                c.rect(fx-29,sy+6,58,5,0x537e9a)
            case .gate:
                for off in [-56.0,56.0] { let px = fx+off
                    c.line(px,sy,px,sy-32,2,0x455d75)
                    c.rect(px,sy-31,14,9,f.done ? 0x8dabb6 : 0xe45157)
                }
            }
        }
        let height = air == 0 ? 0.0 : sin(Double(84-air)/84*Double.pi)*56
        let sy = skierY-height
        c.line(x-8,skierY+1,x+11,skierY+1,7,0xb2cbd5)
        for side in [-7.0,7.0] {
            c.line(x+side-bearing*9,sy-8,x+side+bearing*9,sy+14,3,0x254e65)
            c.line(x+side,sy-12,x+side*2-bearing*6,sy+8,1.5,0x708698)
        }
        if grace%12 < 8 {
            c.rect(x-8,sy-18,16,16,0xe36334); c.rect(x-6,sy-4,12,6,0x283e51)
            c.circle(x,sy-21,7,0x273f56); c.rect(x-6,sy-22,12,3,0xffc65a)
            c.line(x-6,sy-14,x-14,sy-9,4,0xea7642); c.line(x+6,sy-14,x+14,sy-9,4,0xea7642)
        }
        if stage == 3 && distance-beast < 200 {
            let by = skierY+beast-distance
            c.circle(x,by,15,0xcddeea); c.circle(x,by-14,10,0xcddeea); c.rect(x-6,by-16,12,4,0x375371)
            c.line(x-8,by-4,x-20,by+6,5,0xa9c4d7); c.line(x+8,by-4,x+20,by+6,5,0xa9c4d7)
        }
        c.rect(0,0,960,49,0x244251)
        c.text("ALPINE FREE", 20, 10, 20, 0xffcd7e); c.text("雪道  \(stage)/3", 231, 13, 16, 0xf1f7ef)
        c.text("体力  \(stamina)   旗门  \(gates)", 417, 13, 16, 0xf1f7ef)
        c.text("余程  \(Int(max(0,finish-distance)/10)) m", 675, 13, 16, 0xffe4b1)
        if outcome != .playing {
            c.rect(320,327,320,78,0x244251); c.text(outcome == .won ? "抵达山谷终点" : "滑行结束",345,337,23,0xffcd7e)
            c.text("得分 \(score)  ·  按 R 重来",345,371,15,0xebf5f4)
        }
    }
}
