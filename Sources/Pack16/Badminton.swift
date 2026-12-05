import Foundation
import OldGamesArcadeCore

let p16game01 = Cartridge("pack16-01", "火柴人羽毛球", "Stick Figure Badminton", "体育竞技",
    "左右移步，上键跳起。主键发球或挑后场，副键放网，跳起按副键扣杀。先到 7 分，须领先 2 分，11 分封顶。第二位玩家用 A/D 移动、W 跳跃、F/G 击球或发球。", make: { Badminton($0) }, demo: { n in
        InputFrame(held: n < 55 ? [.right] : [.left], pressed: n == 12 ? [.action] : (n == 70 ? [.up] : []))
    })

private final class Badminton: SportsAudioBank, ArcadeGame {
    let level: Int
    var score = 0, rival = 0, rally = 0, rest = 0, swing = 0, reply = 0
    var outcome = Outcome.playing
    var px = 235.0, cx = 726.0, lift = 0.0, hop = 0.0, drift = 0.0
    var x = 254.0, y = 349.0, vx = 0.0, vy = 0.0
    var live = false, lastPlayer = true, servePlayer = true
    var guestJoined = false
    var guestLift = 0.0, guestHop = 0.0, guestDrift = 0.0
    var callout = "发球"
    var gravity: Double { 0.089 + 0.005 * Double(level) }
    init(_ stage: Int) { level = min(3, max(1, stage)); super.init() }
    var stateKey: String { "\(score):\(rival):\(rally):\(Int(px)):\(Int(lift)):\(Int(x)):\(Int(y)):\(live):\(lastPlayer):\(guestJoined):\(Int(cx)):\(Int(guestLift))" }
    func shot(_ player: Bool, _ aim: Double, _ ticks: Double, _ name: String) {
        vx = (aim - x) / ticks
        vy = (428 - y) / ticks - gravity * (ticks + 1) / 2
        tone(name == "扣杀" ? 680 : (player ? 470 : 385), 0.045, voice: 1)
        lastPlayer = player; rally += 1; live = true; callout = name
        if player { swing = 18 } else { reply = 18 }
    }
    func point(_ player: Bool) {
        tone(player ? 760 : 245, 0.12)
        if player { score += 1 } else { rival += 1 }
        servePlayer = player; live = false; rally = 0; rest = 80
        callout = player ? "落点得分" : "对方得分"
        if max(score, rival) >= 7 && (abs(score-rival) >= 2 || max(score,rival) >= 11) {
            outcome = score > rival ? .won : .lost
        }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        let d = (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
        drift = 0.76 * drift + 0.64 * d; px = max(55, min(449, px + drift))
        if i.pressed.contains(.up) && lift == 0 { hop = 4.35 }
        lift = max(0, lift + hop); hop = lift > 0 ? hop - 0.092 : 0
        let guestKeys: Set<Button> = [.p2Left, .p2Right, .p2Up, .p2Down, .p2Action, .p2Alt]
        if !guestJoined && !guestKeys.isDisjoint(with: i.held.union(i.pressed)) {
            guestJoined = true
            callout = "双人对战"
        }
        if guestJoined {
            let direction = (i.held.contains(.p2Right) ? 1.0 : 0) - (i.held.contains(.p2Left) ? 1.0 : 0)
            guestDrift = 0.76 * guestDrift + 0.64 * direction
            cx = max(511, min(905, cx + guestDrift))
            if i.pressed.contains(.p2Up) && guestLift == 0 { guestHop = 4.35 }
            guestLift = max(0, guestLift + guestHop)
            guestHop = guestLift > 0 ? guestHop - 0.092 : 0
        }
        swing = max(0,swing-1); reply = max(0,reply-1)
        let high = i.pressed.contains(.action) || i.pressed.contains(.click)
        let low = i.pressed.contains(.alt) || i.pressed.contains(.secondary)
        if !live {
            if rest > 0 { rest -= 1; return }
            x = servePlayer ? px + 20 : cx - 20; y = 342
            if servePlayer && (high || low) { shot(true, low ? 560 : 823, low ? 108 : 148, "发球") }
            if !servePlayer {
                if !guestJoined { shot(false, score.isMultiple(of: 2) ? 177 : 365, 143, "对方发球") }
                else if i.pressed.contains(.p2Action) { shot(false, 137, 148, "二号发球") }
                else if i.pressed.contains(.p2Alt) { shot(false, 400, 108, "二号发球") }
            }
            return
        }
        let lastX = x
        x += vx; vy += gravity; y += vy
        if (lastX - 480) * (x - 480) <= 0 && y >= 296 { point(!lastPlayer); return }
        if y >= 430 { point((x < 47 || x > 913) ? !lastPlayer : x > 480); return }
        if !lastPlayer && x < 485 && abs(x - (px + 14)) < 65 && abs(y - (347 - lift)) < 63 && (high || low) {
            let smash = low && lift > 40 && y < 298
            let target = smash ? (cx < 740 ? 865.0 : 602.0) : (low ? 551 : 852)
            let flight = smash ? max(50, abs(target-x)/6.3) : (low ? max(94, abs(target-x)/3.25) : 153)
            shot(true, target, flight, smash ? "扣杀" : (low ? "网前吊球" : "高远球"))
        }
        if guestJoined {
            let shortShot = i.pressed.contains(.p2Alt)
            if lastPlayer && x > 475 && abs(x - (cx - 14)) < 65 && abs(y - (347 - guestLift)) < 63
                && (shortShot || i.pressed.contains(.p2Action)) {
                let smash = shortShot && guestLift > 40 && y < 298
                let target = smash ? (px > 220 ? 95.0 : 358.0) : (shortShot ? 409 : 108)
                let flight = smash ? max(50, abs(target-x)/6.3) : (shortShot ? max(94, abs(target-x)/3.25) : 153)
                shot(false, target, flight, smash ? "扣杀" : (shortShot ? "网前吊球" : "高远球"))
            }
            return
        }
        let approach = lastPlayer ? min(902,max(514,x + vx * Double(16 + level * 5))) : 719.0
        let stride = 1.55 + 0.48 * Double(level)
        cx += max(-stride,min(stride,approach-cx))
        if lastPlayer && x > 504 && vy > 0 && y > 306 && y < 393 && abs(x-(cx-13)) < Double(42+6*level) {
            let deep = px > 239 || (level == 1 && rally.isMultiple(of: 2))
            shot(false, deep ? 96 : 415, deep ? 151 : max(104,abs(x-415)/3.35), deep ? "后场" : "吊网")
        }
    }
    func athlete(_ c: Canvas, _ ax: Double, _ foot: Double, _ face: Double, _ ink: UInt32, _ hit: Int) {
        let phase = hit > 0 ? Double(hit)/18 : 0
        c.circle(ax,431,19,0x18363A,0.34)
        c.line(ax,foot-45,ax-face*4,foot-22,7,ink)
        c.line(ax-face*4,foot-22,ax-face*16,foot,5,ink)
        c.line(ax-face*4,foot-22,ax+face*12,foot-3,5,ink)
        c.line(ax,foot-45,ax-face*15,foot-34,4,ink)
        let handX = ax + face*(17+16*phase), handY = foot-60-15*phase
        c.line(ax,foot-46,handX,handY,5,ink)
        let ex = handX+face*(13+10*phase), ey = handY-17+18*phase
        c.line(handX,handY,ex,ey,3,0xF2DD96); c.circle(ex+face*4,ey-7,10,0xEDF5F1)
        c.circle(ex+face*4,ey-7,7,0x46827A); c.line(ex-2,ey-9,ex+8,ey-9,1,0xB8D8BA)
        c.circle(ax+face*2,foot-59,10,ink); c.rect(ax-8,foot-64,20,3,0xF4CF71)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x183544)
        for k in 0..<12 { let a = Double(k)*83; c.line(a,56,a-140,240,15,0x254753); c.rect(a+12,74,50,3,0xACCABA) }
        for r in 0..<3 { for j in 0..<35 { let sx = Double(j*29 + (r%2)*8); let sy = Double(215+r*18)
            c.circle(sx,sy,6,r.isMultiple(of: 2) ? 0x526C70 : 0x627D79); c.rect(sx-7,sy+5,14,8,0x304954) } }
        c.rect(0,275,960,19,0x628B81); c.rect(26,294,908,160,0x3B896E)
        c.rect(26,419,908,28,0x4C9A7D); c.line(48,430,912,430,3,0xE4E8BC)
        for v in [48.0,302.0,480.0,658.0,912.0] { c.line(v,426,v,446,2,0xD4E6BE) }
        for k in 0..<8 { c.line(475,298+Double(k)*11,487,298+Double(k)*11,1,0xB8C6B3) }
        c.line(480,296,480,431,4,0xF5EFCA); c.circle(480,297,4,0xE29362)
        athlete(c,px,428-lift,1,0x142637,swing); athlete(c,cx,428-guestLift,-1,0x452C39,reply)
        let a = atan2(vy,vx), tailX = x - cos(a)*13, tailY = y - sin(a)*13
        for n in -1...1 { c.line(x,y,tailX-sin(a)*Double(n)*4,tailY+cos(a)*Double(n)*4,2,0xF9F8D6) }
        c.circle(x,y,3.4,0xE8AE62)
        c.rect(0,455,960,85,0x142D3A); c.text("COURT  01     /     SHUTTLE CLUB",45,473,15,0xB5D9BE)
        c.text(callout,422,471,19,0xFFE79A); c.text("回合  \(rally)",778,474,15,0xC7D3D6)
        p16HUD(c,"火柴人羽毛球",level,score,"\(guestJoined ? "二号" : "对手") \(rival)   ·   7 分制",0xACD888); p16Result(c,outcome)
    }
}
