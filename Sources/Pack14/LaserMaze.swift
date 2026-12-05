import Foundation
import OldGamesArcadeCore

private struct OpticCell: Hashable {
    let x: Int
    let y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    var cx: Double { 85 + 53 * Double(x) }
    var cy: Double { 126 + 53 * Double(y) }
    func hit(_ input: InputFrame) -> Bool { abs(input.x-cx) < 25 && abs(input.y-cy) < 25 }
}

final class LaserMaze: ArcadeGame, ArcadeAudioSource {
    private var sound = TabletopSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private let stage: Int
    private let emitter = OpticCell(0,1)
    private let receiver: OpticCell
    private let mirrors: [OpticCell]
    private let walls: Set<OpticCell>
    private let sensors: Set<OpticCell>
    private var slash: [Bool]
    private var selected = 0
    private var turns = 0
    private var pulse = 0
    private var beam: [OpticCell] = []
    private var lit = Set<OpticCell>()
    private var delivered = false
    private(set) var outcome: Outcome = .playing
    var score: Int { 50 * lit.count + (outcome == .won ? 1000 - turns * 8 : 0) }
    var stateKey: String { "\(slash)|\(lit.count)|\(delivered)|\(turns)|\(outcome.rawValue)" }

    init(_ level: Int) {
        let tier = min(3,max(1,level))
        stage = tier
        let route: [OpticCell]
        switch tier {
        case 1:
            route = [.init(3,1),.init(3,4),.init(6,4),.init(6,2)]
            receiver = .init(8,2)
            sensors = [.init(3,3),.init(5,4)]
            walls = [.init(1,4),.init(5,2),.init(7,4),.init(3,6)]
        case 2:
            route = [.init(2,1),.init(2,5),.init(6,5),.init(6,2),.init(4,2),.init(4,0)]
            receiver = .init(8,0)
            sensors = [.init(2,3),.init(4,5),.init(5,2)]
            walls = [.init(0,4),.init(3,3),.init(5,4),.init(7,2),.init(7,5)]
        default:
            route = [.init(7,1),.init(7,5),.init(1,5),.init(1,3),.init(5,3),.init(5,0)]
            receiver = .init(8,0)
            sensors = [.init(4,1),.init(7,4),.init(3,5),.init(2,3),.init(6,0)]
            walls = [.init(2,0),.init(6,2),.init(4,4),.init(0,3),.init(8,5)]
        }
        mirrors = route
        let fullRoute = [OpticCell(0,1)] + route + [receiver]
        slash = route.indices.map { i in
            let a = fullRoute[i], b = fullRoute[i+1], c = fullRoute[i+2]
            let incoming = (b.x-a.x).signum() + (b.y-a.y).signum()
            let outgoing = (c.x-b.x).signum() + (c.y-b.y).signum()
            let solvedSlash = incoming != outgoing
            return i.isMultiple(of: 2) || (tier == 3 && i == 3) ? !solvedSlash : solvedSlash
        }
        trace()
    }

    private func trace() {
        beam = [emitter]
        lit.removeAll(keepingCapacity: true)
        delivered = false
        var p = emitter, dx = 1, dy = 0
        var visits = Set<Int>()
        while true {
            let q = OpticCell(p.x+dx,p.y+dy)
            guard (0..<9).contains(q.x), (0..<7).contains(q.y) else { break }
            let key = (q.y*9+q.x)*4 + (dx == 1 ? 0 : dx == -1 ? 1 : dy == 1 ? 2 : 3)
            guard visits.insert(key).inserted else { break }
            beam.append(q)
            if walls.contains(q) || q == emitter { break }
            if sensors.contains(q) { lit.insert(q) }
            if q == receiver { delivered = true; break }
            if let i = mirrors.firstIndex(of: q) {
                (dx,dy) = slash[i] ? (-dy,-dx) : (dy,dx)
            }
            p = q
        }
    }

    func step(_ input: InputFrame) {
        pulse = (pulse+1) % 240
        guard outcome == .playing else { return }
        let keys = input.pressed
        if keys.contains(.left) || keys.contains(.up) { selected = (selected+mirrors.count-1) % mirrors.count }
        if keys.contains(.right) || keys.contains(.down) { selected = (selected+1) % mirrors.count }
        var rotate = keys.contains(.action)
        if keys.contains(.click), let i = mirrors.firstIndex(where: { $0.hit(input) }) {
            selected = i
            rotate = true
        }
        if rotate {
            slash[selected].toggle()
            turns += 1
            trace()
            sound.strike(295 + Double(lit.count)*105, 0.065, 0.15, 1)
            if delivered && lit == sensors { outcome = .won; sound.strike(880, 0.19, 0.14, 0) }
            else if turns >= mirrors.count*3 { outcome = .lost }
        }
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101b2b)
        c.rect(28,23,904,491,0x192b3c)
        c.text("光学实验台",54,39,27,0xf6f8eb)
        c.text("OPTICS   /   0\(stage)",590,51,16,0x81b8b0)
        c.rect(51,92,494,388,0x061c27)
        for y in 0..<7 {
            for x in 0..<9 {
                let p = OpticCell(x,y)
                c.rect(p.cx-25,p.cy-25,50,50,0x153744)
                c.circle(p.cx-20,p.cy-20,1,0x558080)
            }
        }
        for w in walls {
            c.rect(w.cx-19,w.cy-19,38,38,0x475665)
            for j in 0..<3 { c.line(w.cx-14,w.cy-10+Double(j)*9,w.cx+12,w.cy-10+Double(j)*9,2,0x263846) }
        }
        for (p,q) in zip(beam,beam.dropFirst()) {
            c.line(p.cx,p.cy,q.cx,q.cy,10,0x1effb5,0.15+0.05*sin(Double(pulse)*Double.pi/120))
            c.line(p.cx,p.cy,q.cx,q.cy,3,0x6effd0)
        }
        for p in sensors {
            let on = lit.contains(p)
            c.circle(p.cx,p.cy,11,on ? 0x238472 : 0x8c5960)
            c.circle(p.cx,p.cy,5,on ? 0xbcffbb : 0xe8a47c)
        }
        for (i,p) in mirrors.enumerated() {
            c.circle(p.cx,p.cy,19,selected == i ? 0xf4c869 : 0x365665)
            c.circle(p.cx,p.cy,16,0x112938)
            let v: Double = slash[i] ? -13 : 13
            c.line(p.cx-13,p.cy-v,p.cx+13,p.cy+v,5,0xeef7ed)
        }
        c.rect(emitter.cx-19,emitter.cy-12,30,24,0xdf8a56)
        c.rect(emitter.cx+7,emitter.cy-6,11,12,0xc4ffe6)
        c.circle(receiver.cx,receiver.cy,17,0xc6b18b)
        c.circle(receiver.cx,receiver.cy,11,delivered ? 0x83ffe1 : 0x172b36)
        c.text("镜片校准",590,117,26,0xe1f6e9)
        c.text("让光束通过每颗感应珠",590,166,17,0xc1d7cc)
        c.text("并抵达金色接收环。",590,192,17,0xc1d7cc)
        c.text("已点亮    \(lit.count) / \(sensors.count)",590,255,21,0x91f7cc)
        c.text("剩余调节    \(mirrors.count*3-turns)",590,293,19,0xf0c684)
        c.line(590,352,883,352,1,0x436476)
        c.text("方向键选镜   ·   动作键旋转",590,379,16,0xa1bcc4)
        c.text("也可直接点击镜面",590,405,16,0xa1bcc4)
        if outcome != .playing { c.text(outcome == .won ? "光路闭合" : "调节次数耗尽",590,449,23,0xffdb91) }
    }
}
