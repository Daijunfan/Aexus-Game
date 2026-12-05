import Foundation
import OldGamesArcadeCore

let p10g02 = Cartridge("pack10-02", "打砖块", "Breakout", "经典反应街机",
    "左右键移动挡板，空格发球。用挡板两端打出斜球，接住蓝胶囊可延长挡板，R 重开。") { NeonBreakout($0) } demo: { tick in
    let move: Button = tick < 55 ? .right : .left
    return InputFrame(held:[move], pressed:tick == 4 ? [.action] : [])
}

private final class NeonBreakout: ArcadeGame, ArcadeAudioSource {
    private var audio = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }

    struct Brick { let x,y: Double; let row: Int; var hp: Int; let cache: Bool }
    let level: Int
    let colors: [UInt32] = [0xfb6885,0xfe9052,0xfbc552,0x88db9f,0x52becf,0x8294f5]
    var bricks: [Brick] = []
    var drops: [(x: Double,y: Double)] = []
    var paddle = 480.0, ballX = 480.0, ballY = 452.0, vx = 0.0, vy = 0.0
    var lives = 3, score = 0, volley = 0, wideTicks = 0
    var served = false
    var outcome: Outcome = .playing
    var half: Double { wideTicks > 0 ? 76 : 50 }
    var stateKey: String {
        "\(Int(paddle)),\(Int(ballX)),\(Int(ballY)),\(lives),\(score),\(bricks.map(\.hp)),\(wideTicks > 0)"
    }
    init(_ requested: Int) {
        level = min(3,max(1,requested))
        for row in 0..<(3+level) {
            for col in 0..<11 {
                if level == 2 && (row+col) % 4 == 1 { continue }
                if level == 3 && abs(col-5) == row { continue }
                bricks.append(Brick(x:95+Double(col*71),y:99+Double(row*25),row:row,
                                    hp:level > 1 && row == 0 ? 2 : 1,cache:(col+row*2)%9 == 4))
            }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if wideTicks > 0 { wideTicks -= 1 }
        if input.held.contains(.left) { paddle -= 4.9 }
        if input.held.contains(.right) { paddle += 4.9 }
        if input.held.contains(.click), input.x.isFinite { paddle = input.x }
        paddle = max(80+half,min(880-half,paddle))
        for i in drops.indices.reversed() {
            drops[i].y += 1.6
            if abs(drops[i].x-paddle) < half+10 && abs(drops[i].y-475) < 10 {
                audio.send(ArcadeTone(880, 0.14, 0.16, 2))
                wideTicks = 960; score += 50; drops.remove(at:i)
            } else if drops[i].y > 510 { drops.remove(at:i) }
        }
        if !served {
            ballX = paddle; ballY = 457
            if input.pressed.contains(.action) || input.pressed.contains(.click) {
                audio.send(ArcadeTone(247, 0.06, 0.12, 1))
                vx = 1.8; vy = -3.4 - 0.30*Double(level); served = true
            }
            return
        }
        let oldX = ballX, oldY = ballY
        ballX += vx; ballY += vy
        if ballX < 86 { ballX = 86; vx = abs(vx) }
        if ballX > 874 { ballX = 874; vx = -abs(vx) }
        if ballY < 79 { ballY = 79; vy = abs(vy) }
        if vy > 0 && oldY+6 <= 470 && ballY+6 >= 470 && abs(ballX-paddle) <= half+6 {
            let edge = min(1,max(-1,(ballX-paddle)/half))
            let speed = min(5.9,hypot(vx,vy)+0.04)
            vx = speed * sin(edge*1.15)
            if abs(vx) < 0.30 { vx = edge < 0 ? -0.30 : 0.30 }
            vy = -sqrt(max(1,speed*speed-vx*vx))
            audio.send(ArcadeTone(216 + abs(edge)*90, 0.065, 0.15, 0))
            ballY = 463; volley = 0
        }
        if let i = bricks.firstIndex(where: { brick in
            let nx = max(brick.x,min(ballX,brick.x+66))
            let ny = max(brick.y,min(ballY,brick.y+19))
            return hypot(ballX-nx,ballY-ny) <= 6
        }) {
            let hit = bricks[i]
            if oldY <= hit.y || oldY >= hit.y+19 {
                vy = -vy; ballY = oldY
            } else { vx = -vx; ballX = oldX }
            audio.send(ArcadeTone(370+Double(hit.row)*75+Double(volley)*25, 0.08, 0.16, 1))
            bricks[i].hp -= 1
            if bricks[i].hp <= 0 {
                volley += 1; score += 25*(level+volley)
                if hit.cache { drops.append((hit.x+33,hit.y+11)) }
                bricks.remove(at:i)
                if bricks.isEmpty { outcome = .won }
            }
        }
        if ballY > 514 {
            audio.send(ArcadeTone(98, 0.18, 0.18, 2))
            lives -= 1; served = false; volley = 0; drops.removeAll(); wideTicks = 0
            if lives <= 0 { outcome = .lost }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x111326)
        c.rect(72,65,816,450,0x35364b); c.rect(80,73,800,432,0x17182e)
        for x in stride(from:80,through:880,by:40) { c.line(Double(x),74,Double(x),503,1,0x292940) }
        for y in stride(from:74,through:504,by:40) { c.line(80,Double(y),880,Double(y),1,0x292940) }
        c.text("B R E A K O U T",78,19,23,0xfed768)
        c.text("区段 0\(level)",340,22,18,0xb9bedc)
        c.text("积分  \(score)",510,22,18,0xcad5ed)
        for i in 0..<max(0,lives) { c.rect(795+Double(i*23),34,16,6,0x8ce9ed) }
        for b in bricks {
            let color = colors[b.row % colors.count]
            c.rect(b.x,b.y+2,66,19,0x090e1c); c.rect(b.x,b.y,66,18,color)
            c.rect(b.x+2,b.y+2,62,2,0xffffff,0.40); c.rect(b.x+3,b.y+14,61,3,0x141624,0.25)
            if b.hp > 1 { c.rect(b.x+5,b.y+7,55,3,0x3f3753,0.7) }
            if b.cache { c.circle(b.x+33,b.y+9,3,0xffffff) }
        }
        for d in drops {
            c.rect(d.x-10,d.y-5,20,10,0x79f8fd); c.line(d.x-5,d.y,d.x+5,d.y,2,0x146181)
        }
        c.rect(paddle-half,470,2*half,11,0x5195b5)
        c.rect(paddle-half,470,2*half,4,0xb3f7f3)
        c.rect(paddle-half,470,9,11,0xfca16f); c.rect(paddle+half-9,470,9,11,0xfca16f)
        c.circle(ballX,ballY,10,0x8deafc,0.20); c.circle(ballX,ballY,6,0xfcf1e4)
        if outcome != .playing || !served {
            let message = outcome == .won ? "全砖清空" : (outcome == .lost ? "球已用尽" : "空格发球")
            c.rect(395,327,170,48,0x24273d); c.text(message,435,337,20,0xffe39d)
        }
    }
}
