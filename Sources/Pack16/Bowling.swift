import Foundation
import OldGamesArcadeCore

let p16game09 = Cartridge("pack16-09", "保龄球", "Bowling", "体育竞技",
    "左右移步，上下调入袋角，副键切换旋向，空格或点击投球。十局总分挑战；第十局全中或补中加投。",
    make: { BowlingLane($0) }, demo: { tick in
        InputFrame(held: tick < 14 ? [.right] : [], pressed: tick == 18 ? [.action] : [])
    })

private final class BowlingLane: SportsAudioBank, ArcadeGame {
    struct Pin {
        let homeX, homeZ: Double
        var x, z: Double
        var vx = 0.0, vz = 0.0
        var hit = false
    }
    let level: Int
    var pins: [Pin] = []
    var frames = [[Int]]()
    var frame = [Int]()
    var approach = -0.22, angle = 0.005, spin = 1.0
    var ballX = 0.0, ballZ = 0.0, vx = 0.0
    var rolling = false, gutter = false, settle = 0, startCount = 10
    var report = "瞄准第一瓶旁的入袋点"
    var outcome = Outcome.playing
    var target: Int { [65, 95, 135][level-1] }
    init(_ n: Int) {
        level = max(1, min(3,n))
        super.init()
        rack()
    }
    func rack() {
        pins.removeAll()
        for row in 0..<4 {
            for col in 0...row {
                let x = (Double(col) - Double(row)*0.5)*0.29
                let z = 0.87 + Double(row)*0.045
                pins.append(Pin(homeX: x,homeZ: z,x: x,z: z))
            }
        }
    }
    var score: Int {
        let groups = frame.isEmpty ? frames : frames + [frame]
        let rolls = groups.flatMap { $0 }
        var offset = 0, total = 0
        for (index,group) in groups.enumerated() {
            let base = group.reduce(0,+)
            total += base
            if index < 9 && base == 10 {
                let bonus = group.count == 1 ? 2 : 1
                total += rolls.dropFirst(offset+group.count).prefix(bonus).reduce(0,+)
            }
            offset += group.count
        }
        return total
    }
    var stateKey: String {
        "\(frames)|\(frame)|\(Int(approach*1000))|\(Int(angle*10000))|\(spin)|\(rolling)|\(Int(ballX*100))|\(Int(ballZ*100))|\(pins.filter { !$0.hit }.count)"
    }
    func finishRoll() {
        rolling = false
        let remaining = pins.filter { !$0.hit }
        let taken = startCount - remaining.count
        if remaining.isEmpty { tone(taken == 10 ? 783.99 : 587.33, 0.19) }
        frame.append(taken)
        report = taken == 10 ? "全中 STRIKE" : (remaining.isEmpty ? "补中 SPARE" : "本投击倒 \(taken) 瓶")
        let tenth = frames.count == 9
        let close: Bool
        if tenth {
            close = frame.count >= 3 || (frame.count == 2 && (frame.first ?? 0) != 10 && frame.reduce(0,+) < 10)
        } else {
            close = remaining.isEmpty || frame.count == 2
        }
        if close {
            frames.append(frame)
            frame = []
            rack()
            if frames.count == 10 { outcome = score >= target ? .won : .lost }
        } else if remaining.isEmpty {
            rack()
        } else {
            pins = remaining
        }
        ballZ = 0
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        if !rolling {
            if i.held.contains(.left) { approach = max(-0.89, approach-0.013) }
            if i.held.contains(.right) { approach = min(0.89, approach+0.013) }
            if i.held.contains(.up) { angle = min(0.025, angle+0.00028) }
            if i.held.contains(.down) { angle = max(-0.025, angle-0.00028) }
            if i.pressed.contains(.alt) { spin = spin > 0 ? -1 : 1 }
            if i.pressed.contains(.click) && i.x.isFinite {
                approach = min(0.89,max(-0.89,(i.x-480)/210))
            }
            if i.pressed.contains(.action) || i.pressed.contains(.click) {
                rolling = true
                tone(92.5, 0.15)
                startCount = pins.count
                ballX = approach
                ballZ = 0
                vx = angle
                settle = 0
                gutter = false
            }
            return
        }
        if ballZ < 1.12 {
            if !gutter {
                if ballZ > 0.42 { vx += spin * [0.00006,0.00011,0.00018][level-1] }
                ballX += vx
                if abs(ballX)>0.98 {
                    gutter = true
                    ballX = ballX < 0 ? -1.07 : 1.07
                }
            }
            ballZ += 0.012
        } else { settle += 1 }
        for k in pins.indices where !pins[k].hit && !gutter {
            if abs(ballX-pins[k].x)<0.215 && abs(ballZ-pins[k].z)<0.035 {
                tone(280 + Double(k)*31, 0.048, voice: 2)
                pins[k].hit = true
                pins[k].vx = (pins[k].x-ballX)*0.19 + vx*0.6
                pins[k].vz = 0.013
                vx += (ballX-pins[k].x)*0.02
            }
        }
        for k in pins.indices where pins[k].hit {
            pins[k].x += pins[k].vx
            pins[k].z += pins[k].vz
            let source = pins[k]
            for j in pins.indices where !pins[j].hit {
                let dx = pins[j].x-source.x
                let dz = pins[j].z-source.z
                if abs(dx)<0.175 && abs(dz)<0.028 {
                    pins[j].hit = true
                    pins[j].vx = source.vx*0.5 + dx*0.17
                    pins[j].vz = 0.011
                }
            }
        }
        if settle >= 24 { finishRoll() }
    }
    func point(_ x: Double, _ z: Double) -> (Double,Double) {
        let depth = min(1.2, max(-0.1,z))
        let width = 236-141*depth
        return (455+x*width,497-306*depth)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x122130)
        c.rect(0,79,960,92,0x213446)
        for j in 0..<13 {
            let x = Double(j)*85-24
            c.line(x,91,x+46,123,4,0xf5b84c,0.6)
            c.line(x+46,123,x+90,91,4,0xf5b84c,0.6)
        }
        c.text("TEN PIN   /   LANES",31,54,13,0xf5b84c)
        for row in 0..<175 {
            let z = Double(row)/159
            let (x,y) = point(-1,z)
            let (r,_) = point(1,z)
            c.rect(x-15,y,r-x+30,3,0x34495b)
            c.rect(x,y,r-x,3,row%18 == 0 ? 0xc48951 : 0xe7b771)
        }
        for j in -6...6 {
            let x = Double(j)/7
            let a = point(x,0), b = point(x,1.08)
            c.line(a.0,a.1,b.0,b.1,1,0xbb814b)
            if j%2 == 0 {
                let t = point(x,0.28+0.014*Double(abs(j)))
                c.line(t.0-3,t.1+3,t.0,t.1-2,2,0x734c36)
                c.line(t.0,t.1-2,t.0+3,t.1+3,2,0x734c36)
            }
        }
        for pin in pins.reversed() where pin.z < 1.09 {
            let (x,y) = point(pin.x,pin.z)
            c.circle(x+2,y,6,0x795735)
            let dx = pin.hit ? pin.vx*310 : 0
            c.line(x,y-4,x+dx,y-23,6,0xfff6de)
            c.circle(x,y-5,6,0xfff6de)
            c.circle(x+dx,y-23,4,0xfff6de)
            c.line(x+dx*0.62-1.7,y-16,x+dx*0.62+2,y-16,3,0xde3a4e)
        }
        let (bx,by) = point(rolling ? ballX : approach,rolling ? ballZ : 0)
        if !rolling {
            let a = point(approach+angle*15,0.18)
            c.line(bx,by-8,a.0,a.1,2,0xffedaa)
        }
        let radius = rolling ? max(5,20-ballZ*14) : 20
        c.circle(bx,by-radius*0.5,radius,0x55438a)
        c.circle(bx-radius*0.3,by-radius*0.8,radius*0.3,0xa087dc)
        for d in 0..<3 {
            let a = Double(d)*2.1+ballZ*10
            c.circle(bx+cos(a)*radius*0.35,by-radius*0.45+sin(a)*radius*0.24,radius*0.12,0x26243d)
        }
        c.rect(743,181,195,272,0x1a303f)
        c.text("记分牌",757,194,19,0xffdf9d)
        for row in 0..<10 {
            let rolls = row < frames.count ? frames[row] : (row == frames.count ? frame : [])
            let y = 227+Double(row)*21
            c.text(String(format:"%02d",row+1),759,y,13,row == frames.count ? 0xffce65 : 0x93a8b3)
            c.text(rolls.map { $0 == 10 ? "X" : String($0) }.joined(separator:"    "),809,y,14,0xffffff)
        }
        c.text(report,28,507,16,0xffdb99)
        c.text(spin > 0 ? "右曲  ↗" : "左曲  ↖",744,476,17,0xecc491)
        p16HUD(c,"保龄球",level,score,"第 \(min(frames.count+1,10)) 局  ·  目标 \(target)",0xf3b75a)
        p16Result(c,outcome)
    }
}
