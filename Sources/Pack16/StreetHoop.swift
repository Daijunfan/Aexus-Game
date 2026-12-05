import Foundation
import OldGamesArcadeCore

let p16game05 = Cartridge("pack16-05","街头篮球","Street Hoop","体育竞技",
    "方向键运球，副键变向突破。按住动作键蓄力，在表针进入绿色窗口时放开投篮。跟进接住打铁后的篮板球，限时完成街场挑战。",
    make: { StreetCourt($0) }, demo: { t in
        if t < 48 { return InputFrame(held: [.up,.right], pressed: t == 19 ? [.alt] : []) }
        return InputFrame(held: t < 90 ? [.action] : [])
    })

private final class StreetCourt: SportsAudioBank, ArcadeGame {
    let level: Int, target: Int
    var remaining: Int
    var points = 0, attempt = 0, windup = 0, stepClock = 0, dash = 0, dashWait = 0, delay = 0
    var x = 340.0, y = 390.0, guardX = 470.0, guardY = 290.0, facing = 1.0
    var ballX = 340.0, ballY = 390.0, height = 0.0
    var startX = 0.0, startY = 0.0, landX = 0.0, landY = 0.0
    var flight = 0, loose = 0, shotValue = 2
    var good = false, last = ""
    var outcome: Outcome = .playing
    var score: Int { points }
    let rimX = 620.0, rimY = 188.0
    var sweet: Double { 30+min(38,hypot(x-rimX,y-rimY)*0.097) }
    var margin: Double { 11-Double(level) - (hypot(x-guardX,y-guardY) < 55 ? 4 : 0) }
    var power: Double { let t = windup % 160; return Double(t > 80 ? 160-t : t) }
    var stateKey: String { "\(points):\(attempt):\(Int(x)),\(Int(y)):\(Int(ballX)),\(Int(ballY)),\(Int(height)):\(good):\(loose>0):\(dash>0):\(windup)" }

    init(_ selected: Int) {
        let difficulty = max(1,min(3,selected))
        level = difficulty; target = 5+2*difficulty; remaining = (51-difficulty*4)*120
    }

    private func inbound() {
        x = attempt%2 == 0 ? 340 : 727; y = 400; guardX = 545; guardY = 285
        ballX = x; ballY = y; height = 0; windup = 0; flight = 0; loose = 0; dash = 0
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) {
                points = 0; attempt = 0; remaining = (51-level*4)*120; last = ""; delay = 0; dashWait = 0; outcome = .playing; inbound()
            }
            return
        }
        if delay > 0 { delay -= 1; if delay == 0 { inbound() }; return }
        remaining = max(0,remaining-1); stepClock = (stepClock+1)%480
        if remaining == 0 && flight == 0 { outcome = .lost; return }
        let dx = Double((i.held.contains(.right) ? 1 : 0) - (i.held.contains(.left) ? 1 : 0))
        let dy = Double((i.held.contains(.down) ? 1 : 0) - (i.held.contains(.up) ? 1 : 0))
        if dx != 0 { facing = dx }
        if dashWait > 0 { dashWait -= 1 }
        if i.pressed.contains(.alt) && dashWait == 0 && windup == 0 { dash = 14; dashWait = 84 }
        let speed = dash > 0 ? 4.9 : (windup > 0 ? 0.4 : 2.1)
        let runX = dash > 0 && dx == 0 && dy == 0 ? facing : dx
        let norm = max(1,hypot(runX,dy))
        x = min(874,max(86,x+speed*runX/norm)); y = min(471,max(177,y+speed*dy/norm))
        let defendingBall = loose > 0
        let tx = defendingBall ? ballX : 0.72*x+0.28*rimX
        let ty = defendingBall ? ballY : 0.72*y+0.28*rimY
        let chasing = (defendingBall ? 1.28 : 0.88) + Double(level)*0.19
        let f = min(1,chasing/max(0.1,hypot(tx-guardX,ty-guardY)))
        guardX += (tx-guardX)*f; guardY += (ty-guardY)*f
        if dash > 0 { dash -= 1 }
        if flight > 0 {
            flight -= 1
            let t = 1-Double(flight)/72
            ballX = startX+(rimX-startX)*t
            ballY = startY+(rimY-startY)*t
            height = 25 + 41*t + sin(Double.pi*t)*95
            if flight == 0 {
                if good {
                    tone(shotValue == 3 ? 840 : 680,0.16); points += shotValue; last = shotValue == 3 ? "弧顶三分" : "空心入网"
                    if points >= target { outcome = .won } else { delay = 66 }
                } else { tone(163,0.09,voice: 2); loose = 122; last = "打铁！争抢落点" }
            }
            return
        }
        if loose > 0 {
            loose -= 1
            let t = min(1,Double(122-loose)/44)
            ballX = rimX+(landX-rimX)*t; ballY = rimY+(landY-rimY)*t
            height = (1-t)*66 + sin(Double.pi*t)*25 + (t >= 1 ? abs(sin(Double(loose)*0.09))*Double(loose)*0.18 : 0)
            if height <= 28 && hypot(x-ballX,y-ballY) < 32 { tone(375,0.065); loose = 0; last = "进攻篮板" }
            else if loose == 0 || (height <= 24 && hypot(guardX-ballX,guardY-ballY) < 27) { last = "防守篮板"; delay = 52 }
            return
        }
        let separation = hypot(x-guardX,y-guardY)
        if separation < 19 && dash == 0 {
            if windup > 0 { last = "贴身干扰" }
            let nudge = separation > 0.01 ? (x-guardX)/separation : facing
            x = min(874,max(86,x+nudge*2))
        }
        ballX = x+facing*13; ballY = y
        height = 6+abs(sin(Double(stepClock)*0.11))*22
        if i.held.contains(.action) || i.pressed.contains(.action) {
            windup = (windup+1)%160
            if windup == 0 { windup = 1 }
        } else if windup > 0 {
            attempt += 1; shotValue = hypot(x-rimX,y-rimY) > 254 ? 3 : 2
            good = abs(power-sweet) <= margin
            tone(290+power*2,0.055); startX = ballX; startY = ballY; flight = 72
            let side = (attempt%2 == 0 ? 1.0 : -1.0)
            landX = rimX + side*(70+Double(attempt%3)*32); landY = rimY+82+Double(attempt%4)*16
            windup = 0; last = ""
        }
    }

    private func player(_ c: Canvas,_ px: Double,_ py: Double,_ jersey: UInt32,_ number: String,_ moving: Double) {
        c.line(px-13,py+2,px+14,py+2,7,0x42263b,0.6)
        c.line(px-5,py-16,px-7-moving,py,6,0xe3a06e)
        c.line(px+4,py-16,px+6+moving,py,6,0xe3a06e)
        c.line(px-9-moving,py,px-3-moving,py,4,0xf8e5b4); c.line(px+5+moving,py,px+12+moving,py,4,0xf8e5b4)
        c.rect(px-9,py-20,18,7,0x202c43); c.rect(px-9,py-37,18,19,jersey)
        c.line(px-9,py-33,px-14,py-21,5,0xe3a06e); c.line(px+9,py-33,px+16,py-26,5,0xe3a06e)
        c.text(number,px-4,py-36,10,0x142233); c.circle(px,py-44,7,0xe3a06e); c.rect(px-7,py-51,14,4,0x2b2233)
    }
    func draw(_ c: Canvas) {
        let orange: UInt32 = 0xffb667, chalk: UInt32 = 0xffdcac
        c.rect(0,0,960,540,0x27334a); c.rect(0,57,960,106,0xad6b59)
        for r in 0..<5 { for j in 0..<21 { c.rect(Double(j*51-(r%2)*24),61+Double(r)*19,48,16,0xa45c52) } }
        c.text("E A S T   B L O C K",82,76,25,0xffd6a3); c.text("H A L F   C O U R T",83,109,13,0xe4b190)
        c.rect(0,162,960,378,0x3c4155); c.rect(60,166,840,320,0x697479)
        c.rect(rimX-68,166,136,125,0xc37d5e)
        c.line(60,166,900,166,3,chalk); c.line(60,166,60,487,3,chalk); c.line(900,166,900,487,3,chalk)
        c.line(60,487,900,487,3,chalk); c.line(rimX-68,291,rimX+68,291,2,chalk)
        for k in 0..<44 {
            let a = Double(k)*Double.pi/44, b = Double(k+1)*Double.pi/44
            c.line(rimX+254*cos(a),rimY+254*sin(a),rimX+254*cos(b),rimY+254*sin(b),2,chalk)
        }
        c.rect(rimX-45,88,90,48,0xe6d9b9); c.rect(rimX-15,105,30,20,0x957664)
        for j in -2...2 { c.line(rimX+Double(j)*6,124,rimX+Double(j)*3,140,2,chalk) }
        c.line(rimX-16,123,rimX+16,123,5,0xff693f)
        let stride = windup > 0 ? 0 : sin(Double(stepClock)*0.10)*3
        if y < guardY { player(c,x,y,0xffc669,"7",stride); player(c,guardX,guardY,0x61c6c5,"4",-stride) }
        else { player(c,guardX,guardY,0x61c6c5,"4",-stride); player(c,x,y,0xffc669,"7",stride) }
        if loose > 0 { c.line(landX-7,landY,landX+7,landY,2,chalk); c.line(landX,landY-7,landX,landY+7,2,chalk) }
        c.circle(ballX,ballY+1,5,0x283645,0.5); c.circle(ballX,ballY-height,8,0xff944f); c.line(ballX-7,ballY-height,ballX+7,ballY-height,1.4,0x723d36)
        c.rect(53,502,222,15,0x293449); c.rect(55+(sweet-margin)*2.7,504,margin*5.4,11,0x6bd1a2)
        c.rect(55+power*2.7,500,4,19,0xffe09d); c.text(last,303,497,16,chalk)
        p16HUD(c,"街头篮球",level,points,"目标 \(target) 分    \(remaining/120) s",orange)
        p16Result(c,outcome)
    }
}
