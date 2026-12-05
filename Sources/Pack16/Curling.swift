import Foundation
import OldGamesArcadeCore

let p16game13 = Cartridge("pack16-13", "冰壶", "Curling", "体育竞技",
    "左右瞄准，上下调初始力度，副键改变旋向。按住主键微调并松开发壶，滑行时按住主键擦冰。每局双方各投三壶，比对圆心距离。", make: { IceSheet(level: $0) }, demo: { t in
        if t < 9 { return InputFrame(held: [.right]) }
        if t < 28 { return InputFrame(held: [.action], pressed: t == 9 ? [.action] : []) }
        if t > 45 { return InputFrame(held: [.action]) }
        return InputFrame()
    })

private final class IceSheet: SportsAudioBank, ArcadeGame {
    struct Stone {
        var x, y, vx, vy, curl: Double
        let red: Bool
        var live = true
    }
    let level: Int
    var stones: [Stone] = []
    var aim = 0.0, power = 3.03, spin = 1.0
    var charging = false, sliding = false, sweeping = false, playerStarts = true
    var pause = 0, end = 1, turns = 0, reds = 0, golds = 0
    var message = "红方先手"
    var outcome = Outcome.playing
    var score: Int { reds * 100 + stones.filter { $0.live && $0.red && distance($0) < 84 }.count * 5 }
    var stateKey: String {
        let layout = stones.filter(\.live).map { "\(Int($0.x)),\(Int($0.y)),\($0.red)" }.joined(separator: "|")
        return "\(end)/\(reds)-\(golds):\(turns):\(Int(aim * 1000)):\(Int(power * 100)):\(Int(spin)):\(layout)"
    }
    init(level: Int) { self.level = min(3, max(1, level)) }
    var human: Bool { turns.isMultiple(of: 2) == playerStarts }
    func distance(_ s: Stone) -> Double { hypot(s.x - 746, s.y - 276) }
    func launch(_ v: Double, _ angle: Double, _ turn: Double) {
        stones.append(Stone(x: 105, y: 276, vx: v * cos(angle), vy: v * sin(angle), curl: turn, red: human))
        tone(232, 0.06, voice: 2)
        sliding = true
        charging = false
        turns += 1
    }
    func computer() {
        let rival = stones.filter { $0.live && $0.red }.min { distance($0) < distance($1) }
        let takeout = level >= 2 && (rival.map { distance($0) < 75 } ?? false)
        let error = sin(Double(turns * 11 + end * 7)) * Double(4 - level) * 13
        let tx = takeout ? (rival?.x ?? 746) : 746 + error
        let ty = (takeout ? (rival?.y ?? 276) : 276) + error
        let turn = error >= 0 ? 1.0 : -1.0
        let angle = atan2(ty - 276 - turn * 26, tx - 105)
        launch(sqrt(0.016 * hypot(tx - 105, ty - 276)) + (takeout ? 0.55 : 0), angle, turn)
    }
    func finishEnd() {
        let house = stones.filter { $0.live && distance($0) < 94 }.sorted { distance($0) < distance($1) }
        if let closest = house.first {
            let rival = house.first { $0.red != closest.red }
            let cutoff = rival.map(distance) ?? .infinity
            let points = house.filter { $0.red == closest.red && distance($0) < cutoff - 0.01 }.count
            if closest.red { reds += points } else { golds += points }
            if points > 0 { playerStarts = closest.red; tone(closest.red ? 698 : 349, 0.14) }
            message = points > 0 ? "\(closest.red ? "红" : "金")方得 \(points) 分" : "平局"
        } else { message = "空局" }
        if end >= level + 1 && reds != golds { outcome = reds > golds ? .won : .lost; return }
        end += 1
        turns = 0
        stones.removeAll()
        pause = 80
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if sliding {
            sweeping = (stones.last?.red == true) && input.held.contains(.action)
            advance()
            return
        }
        sweeping = false
        if pause > 0 { pause -= 1; return }
        if turns == 6 { finishEnd(); return }
        if !human { computer(); return }
        if input.held.contains(.left) { aim -= 0.0017 }
        if input.held.contains(.right) { aim += 0.0017 }
        aim = max(-0.24, min(0.24, aim))
        if input.held.contains(.up) { power += 0.01 }
        if input.held.contains(.down) { power -= 0.01 }
        if input.pressed.contains(.alt) { spin = -spin }
        if input.pressed.contains(.action) || input.held.contains(.action) {
            charging = true
            power += 0.002
        } else if charging { launch(power, aim, spin) }
        power = min(3.98, max(2.2, power))
    }
    func advance() {
        for i in stones.indices where stones[i].live {
            let v = hypot(stones[i].vx, stones[i].vy)
            guard v > 0 else { continue }
            let brushed = sweeping && i == stones.count - 1
            let next = max(0, v - (brushed ? 0.0066 : 0.008))
            let theta = stones[i].curl * (brushed ? 0.00009 : 0.00028) / max(0.55, v)
            let a = atan2(stones[i].vy, stones[i].vx) + theta
            stones[i].vx = cos(a) * next
            stones[i].vy = sin(a) * next
            stones[i].x += stones[i].vx
            stones[i].y += stones[i].vy
            if stones[i].x < 55 || stones[i].x > 902 || stones[i].y < 137 || stones[i].y > 417 { stones[i].live = false }
        }
        for i in stones.indices where stones[i].live {
            for j in (i+1)..<stones.count where stones[j].live {
                let dx = stones[j].x - stones[i].x, dy = stones[j].y - stones[i].y
                let d = hypot(dx, dy)
                guard d < 23 else { continue }
                let nx = d < 0.001 ? 1.0 : dx/d, ny = d < 0.001 ? 0.0 : dy/d
                let push = (23 - d) * 0.5
                stones[i].x -= nx * push; stones[j].x += nx * push
                stones[i].y -= ny * push; stones[j].y += ny * push
                let transfer = 0.96 * ((stones[i].vx - stones[j].vx)*nx + (stones[i].vy - stones[j].vy)*ny)
                if transfer > 0 {
                    if transfer > 0.30 { tone(410 + transfer*45, 0.035, voice: 2) }
                    stones[i].vx -= transfer * nx; stones[i].vy -= transfer * ny
                    stones[j].vx += transfer * nx; stones[j].vy += transfer * ny
                }
            }
        }
        if !stones.contains(where: { $0.live && hypot($0.vx,$0.vy) > 0.001 }) {
            if let i = stones.indices.last, stones[i].x < 340 { stones[i].live = false }
            sliding = false; pause = 55; power = 3.03
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,48,960,492,0x193F51)
        c.text("C U R L I N G    C L U B", 45, 72, 18, 0xA6CDD7)
        c.text("第 \(end) 局    红方 \(reds)  ·  \(golds) 金方", 603, 72, 21, 0xFEF2CA)
        c.rect(42,127,876,300,0x6195A2); c.rect(48,133,864,288,0xECF4ED)
        for k in 0..<28 {
            let x = 53 + Double(k)*30
            c.line(x,136,x+12,417,0.8,0xD8E9E7)
        }
        for (r,color) in [(82.0,UInt32(0x32669B)),(58,0xF7F5E8),(36,0xCA5349),(13,0xF6F3E2)] { c.circle(746,276,r,color) }
        c.line(51,276,909,276,1,0x799EAB); c.line(746,136,746,418,1,0x799EAB)
        c.rect(337,134,4,285,0xC35A56); c.rect(91,265,5,22,0x4D6269)
        if !sliding && human && turns < 6 {
            for k in 1...12 { let t = Double(k)*14; c.circle(105+cos(aim)*t,276+sin(aim)*t,1.8,0xAE6259) }
        }
        func rock(_ x: Double,_ y: Double,_ red: Bool) {
            c.circle(x+2,y+3,12,0x48616D,0.36); c.circle(x,y,11.5,0x556779)
            c.circle(x-1,y-1,8.3,0xB9BCC1); c.circle(x-1,y-1,6.8,red ? 0xD34B47 : 0xE4AE2A)
            c.line(x-5,y-3,x+3,y-3,2.5,red ? 0x722E2C : 0x835D12)
        }
        if !sliding && human && turns < 6 { rock(105,276,true) }
        for s in stones where s.live { rock(s.x,s.y,s.red) }
        if sweeping, let s = stones.last, s.live {
            let y = s.y + sin(s.x)*5
            c.line(s.x+26,y-22,s.x+12,y,3,0x476575); c.line(s.x+9,y-6,s.x+17,y+5,5,0xCF6C46)
        }
        c.text("投壶力度",48,457,16,0xE0E5D9); c.rect(134,466,153,7,0x52717A)
        c.rect(134,466,153 * (power-2.2)/1.78,7,0xEDBD55)
        c.text(spin > 0 ? "顺旋 ↻" : "逆旋 ↺",315,457,17,0xF4E1B0)
        c.text("左右瞄准  ·  主键投壶 / 擦冰  ·  副键旋向",48,500,15,0xB5D1D7)
        c.text(sliding ? (sweeping ? "正在擦冰" : "冰壶滑行中") : message, 670,457,20,0xFFF4DE)
        p16HUD(c,"冰壶",level,score,"每局六壶    •    已投 \(turns) / 6",0x8FC8D3)
        p16Result(c,outcome)
    }
}
