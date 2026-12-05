import Foundation
import OldGamesArcadeCore

enum PulseCourse {
    static let cart = Cartridge("pack17-14", "几何冲刺", "Geometry Dash", "竞速与跑酷",
        "跟随地板拍点按住空格、↑或鼠标连续跳跃。穿过青紫色环会翻转重力。到达金色终点环过关，R 重试。",
        make: { PulseCube($0) }, demo: { t in
            InputFrame(held: (70..<114).contains(t) ? [.action] : [], pressed: t == 70 ? [.action] : [])
        })
}

private struct PulseSpike {
    let x: Double
    let ceiling: Bool
}

private final class PulseCube: P17Sound, ArcadeGame {
    let level: Int, beatTicks: Int
    let speed, beatWidth, finish: Double
    let gates: [Double], spikes: [PulseSpike]
    let floorY = 422.0, ceilingY = 126.0, radius = 12.0
    var x = 0.0, y = 410.0, vy = 0.0, spin = 0.0
    var gate = 0, tick = 0, jumps = 0
    var grounded = true
    var outcome: Outcome = .playing
    var sign: Double { gate % 2 == 0 ? 1 : -1 }
    var score: Int { Int(min(100,100*x/finish)) }
    var stateKey: String { "\(Int(x))|\(Int(y))|\(Int(vy*10))|\(gate)|\(jumps)|\(outcome.rawValue)" }

    init(_ requested: Int) {
        let l = min(3,max(1,requested)), pace = 2.3 + Double(l-1)*0.23
        let ticks = 48 - 2*(l-1)
        level = l; speed = pace; beatTicks = ticks
        let b = Double(ticks)*pace
        beatWidth = b
        let portals: [Int] = l == 1 ? [11,22] : (l == 2 ? [10,19,28] : [9,18,27,37])
        gates = portals.map { Double($0)*b }
        let end = (portals.last ?? 22)+8
        finish = Double(end)*b
        let beats: [Int]
        switch l {
        case 1: beats = [2,5,8,14,17,20,25,28]
        case 2: beats = [2,4,7,13,15,17,22,24,26,31,34]
        default: beats = [2,4,6,12,14,16,21,23,25,30,33,35,40,43]
        }
        var traps: [PulseSpike] = []
        for (i,beat) in beats.enumerated() {
            let inverted = portals.filter { $0 < beat }.count % 2 == 1
            traps.append(PulseSpike(x:Double(beat)*b,ceiling:inverted))
            if l > 1 && i % 3 == 1 {
                traps.append(PulseSpike(x:Double(beat)*b+26,ceiling:inverted))
            }
        }
        spikes = traps
    }

    func step(_ input: InputFrame) {
        if input.pressed.contains(.alt) {
            x = 0; y = floorY-radius; vy = 0; spin = 0; gate = 0; tick = 0; jumps = 0
            grounded = true; outcome = .playing; return
        }
        guard outcome == .playing else { return }
        tick += 1
        x += speed
        if tick % beatTicks == 0 { tone(tick / beatTicks % 4 == 0 ? 130.8 : 196, 0.055, 0.08, 1) }
        if gate < gates.count && x >= gates[gate] {
            tone(gate % 2 == 0 ? 880 : 659, 0.16, 0.14, 2)
            gate += 1; grounded = false; vy = sign*2.4
        }
        let jump: Set<Button> = [.action,.up,.click]
        if grounded && (!input.held.isDisjoint(with:jump) || !input.pressed.isDisjoint(with:jump)) {
            tone(sign > 0 ? 523.25 : 783.99, 0.055, 0.12, 0)
            grounded = false; vy = -sign*5.7; jumps += 1
        }
        if !grounded {
            vy += sign*0.17; y += vy; spin += sign*0.071
            if (sign > 0 && y >= floorY-radius) || (sign < 0 && y <= ceilingY+radius) {
                grounded = true; y = sign > 0 ? floorY-radius : ceilingY+radius
                vy = 0; spin = (spin/(.pi/2)).rounded() * (.pi/2)
            }
        }
        for s in spikes where abs(s.x-x)<23 {
            let h = 29*(1-max(0,abs(s.x-x)-9)/14)
            if h>0 && (s.ceiling ? y-radius+2 <= ceilingY+h : y+radius-2 >= floorY-h) {
                outcome = .lost
            }
        }
        if x >= finish { outcome = .won }
    }

    func draw(_ c: Canvas) {
        let cam = x-182, flip = sign < 0
        let lum: UInt32 = flip ? 0xfb69c9 : 0x49f2e0
        c.rect(0,0,960,540,flip ? 0x211638 : 0x0c253f)
        let b = beatWidth
        let first = Int(floor(cam/b))
        for n in (first-1)...(first+12) {
            let sx = Double(n)*b-cam
            c.line(sx,ceilingY,sx,floorY,1,lum,0.14)
            c.rect(sx+2,floorY+6,b-4,24,n%2 == 0 ? 0x243d63 : 0x2d4a69)
            c.rect(sx+2,ceilingY-26,b-4,18,n%2 == 0 ? 0x344368 : 0x243152)
            let ty = 218.0 + Double(abs(n*19)%78), sz = Double(12+abs(n)%15)
            c.line(sx-2,ty,sx+sz,ty-sz,2,lum,0.28); c.line(sx+sz,ty-sz,sx+sz*2+2,ty,2,lum,0.28)
            c.line(sx+sz*2+2,ty,sx+sz,ty+sz,2,lum,0.28); c.line(sx+sz,ty+sz,sx-2,ty,2,lum,0.28)
        }
        for j in 1...5 { let k = ceilingY+Double(j)*(floorY-ceilingY)/6; c.line(0,k,960,k,1,lum,0.09) }
        c.line(0,floorY,960,floorY,4,lum); c.line(0,ceilingY,960,ceilingY,4,lum)
        func arch(_ gx: Double, _ ink: UInt32) {
            let sx = gx-cam
            guard sx > -24 && sx < 984 else { return }
            for k in 0..<28 {
                let a = Double(k)*2 * .pi/28, next = Double(k+1)*2 * .pi/28
                c.line(sx+cos(a)*15,274+sin(a)*145,sx+cos(next)*15,274+sin(next)*145,
                       k%4 == 0 ? 6 : 3,ink,0.85)
            }
        }
        for (i,gx) in gates.enumerated() { arch(gx,i%2==0 ? 0xfe82d9 : 0x56ffdc) }
        arch(finish,0xffd767)
        for s in spikes {
            let sx = s.x-cam
            guard sx > -16 && sx < 976 else { continue }
            let base = s.ceiling ? ceilingY : floorY, tip = base+(s.ceiling ? 29 : -29)
            c.context.beginPath(); c.context.move(to: CGPoint(x:sx-14,y:base))
            c.context.addLine(to: CGPoint(x:sx,y:tip)); c.context.addLine(to: CGPoint(x:sx+14,y:base))
            c.context.closePath(); c.context.setFillColor(c.color(0xf84d77)); c.context.fillPath()
            c.line(sx-14,base,sx,tip,2,0xffede3); c.line(sx,tip,sx+14,base,2,0xffede3)
        }
        for i in 1...5 { c.rect(176-Double(i)*9,y-5,8,10,lum,0.4/Double(i)) }
        c.context.saveGState(); c.context.translateBy(x:182,y:y); c.context.rotate(by:spin)
        c.rect(-12,-12,24,24,0xffdd53); c.rect(-8,-8,16,16,0x243348)
        c.rect(-6,-5,4,6,0xffe77a); c.rect(2,-5,4,6,0xffe77a); c.rect(-4,4,8,2,0xffe77a)
        c.context.restoreGState()
        c.text("GEOMETRY DASH    /    MIX 0\(level)",30,23,18,0xf7f9ff)
        c.rect(335,32,289,6,0x45516a); c.rect(335,32,289*Double(score)/100,6,lum)
        c.text("\(score)%",637,22,16,0xffffff)
        for j in 0..<8 { c.circle(790+Double(j)*17,36,j==tick/beatTicks%8 ? 5 : 3,lum) }
        if outcome != .playing {
            c.rect(307,221,350,90,0x10142b,0.95)
            c.text(outcome == .won ? "TRACK COMPLETE" : "BEAT MISSED",332,232,26,0xffffff)
            c.text("选择「重新开始」重试",333,276,15,lum)
        }
    }
}
