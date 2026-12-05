import Foundation
import OldGamesArcadeCore

let p16game08 = Cartridge("pack16-08", "桌上冰球", "Air Hockey", "体育竞技",
    "按住鼠标拖动或方向键推槌。先得 5 分获胜，借边库反射攻门。二号方向键加入控制红槌。结算后按动作键再赛。",
    make: { HockeyTable($0) }, demo: { tick in
        InputFrame(held: [.click], x: 190 + Double(min(70, max(0, tick))) * 3.9, y: 291)
    })

private final class HockeyTable: SportsAudioBank, ArcadeGame {
    let level: Int
    var home = 0, away = 0
    var score: Int { home * 100 }
    var outcome: Outcome = .playing
    var x = 345.0, y = 291.0, vx = 0.0, vy = 0.0
    var hx = 190.0, hy = 291.0, ax = 770.0, ay = 291.0
    var oldX = 345.0, oldY = 291.0
    var twoPlayers = false
    var faceoff = 0, serve = 0
    let top = 93.0, bottom = 489.0, left = 66.0, right = 894.0
    var opening: Double { 84 - Double(level * 7) }
    var stateKey: String { "\(twoPlayers):\(home):\(away):\(Int(x)),\(Int(y)):\(Int(hx)),\(Int(hy)):\(Int(ax)),\(Int(ay)):\(Int(vx*10)),\(Int(vy*10))" }
    init(_ selected: Int) { level = min(3, max(1, selected)) }

    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { home = 0; away = 0; outcome = .playing; reset(homeServe: true) }
            return
        }
        let second: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        if !twoPlayers && (!second.isDisjoint(with: i.held) || !second.isDisjoint(with: i.pressed)) {
            twoPlayers = true
            tone(620,0.08)
        }
        let oldHX = hx, oldHY = hy, oldAX = ax, oldAY = ay
        let drag = (i.held.contains(.click) || i.pressed.contains(.click)) && i.x.isFinite && i.y.isFinite
        let dx = drag ? i.x - hx : 5.5 * Double((i.held.contains(.right) ? 1 : 0) - (i.held.contains(.left) ? 1 : 0))
        let dy = drag ? i.y - hy : 5.5 * Double((i.held.contains(.down) ? 1 : 0) - (i.held.contains(.up) ? 1 : 0))
        let f = min(1, 9 / max(0.01, hypot(dx,dy)))
        hx = max(left+27, min(453,hx+dx*f)); hy = max(top+27,min(bottom-27,hy+dy*f))
        if twoPlayers {
            let dx2 = Double((i.held.contains(.p2Right) ? 1 : 0) - (i.held.contains(.p2Left) ? 1 : 0))
            let dy2 = Double((i.held.contains(.p2Down) ? 1 : 0) - (i.held.contains(.p2Up) ? 1 : 0))
            let speed = 5.5 / max(1,hypot(dx2,dy2))
            ax = min(right-26,max(506,ax+dx2*speed))
            ay = min(bottom-26,max(top+26,ay+dy2*speed))
        } else {
            let chase = x > 485 && (x < ax - 4 || x > 818)
            let goalY = 291 + max(-58, min(58, (y-291)*0.55))
            let tx = chase ? x : (x > ax ? min(right-26, x+36) : 812)
            let ty = chase ? y : (x > ax ? y + (y > 291 ? -34 : 34) : goalY)
            let ai = min(1, (1.85 + Double(level)*0.68) / max(0.01,hypot(tx-ax,ty-ay)))
            ax = min(right-26,max(506,ax+(tx-ax)*ai)); ay = max(top+26,min(bottom-26,ay+(ty-ay)*ai))
        }
        if faceoff > 0 { faceoff -= 1; return }
        oldX = x; oldY = y
        for _ in 0..<2 {
            x += vx*0.5; y += vy*0.5
            hit(hx,hy,hx-oldHX,hy-oldHY,1)
            hit(ax,ay,ax-oldAX,ay-oldAY,-1)
            if y < top+11 { y = top+11; vy = abs(vy)*0.97 }
            if y > bottom-11 { y = bottom-11; vy = -abs(vy)*0.97 }
            if abs(y-291) > opening-11 {
                if x < left+11 { x = left+11; vx = abs(vx)*0.95 }
                if x > right-11 { x = right-11; vx = -abs(vx)*0.95 }
            }
            if x < left-10 || x > right+10 {
                let homeGoal = x > right
                tone(homeGoal ? 810 : 226,0.2)
                if homeGoal { home += 1 } else { away += 1 }
                if max(home,away) >= 5 { outcome = homeGoal ? .won : .lost }
                reset(homeServe: !homeGoal)
                return
            }
        }
        vx *= 0.9994; vy *= 0.9994
    }

    private func hit(_ px: Double, _ py: Double, _ dx: Double, _ dy: Double, _ fallback: Double) {
        let dist = hypot(x-px,y-py)
        guard dist < 37 else { return }
        let nx = dist > 0.01 ? (x-px)/dist : fallback
        let ny = dist > 0.01 ? (y-py)/dist : 0
        x = px+nx*37; y = py+ny*37
        let incoming = (vx-dx)*nx + (vy-dy)*ny
        if incoming < 0 {
            if incoming < -0.9 { tone(240 + min(14,-incoming)*30,0.045,voice: 1) }
            vx -= 1.9*incoming*nx; vy -= 1.9*incoming*ny
            let f = min(1, 13/max(0.01,hypot(vx,vy))); vx *= f; vy *= f
        }
    }

    private func reset(homeServe: Bool) {
        serve += 1; hx = 190; hy = 291; ax = 770; ay = 291
        x = homeServe ? 345 : 615; y = 291 + Double(serve%3-1)*25; vx = 0; vy = 0
        oldX = x; oldY = y; faceoff = 28
    }
    func draw(_ c: Canvas) {
        let ice: UInt32 = 0x123b51, cyan: UInt32 = 0x61f4ef, coral: UInt32 = 0xff806e
        c.rect(0,0,960,540,0x091527); c.rect(45,76,870,430,0x384b61)
        c.rect(left,top,right-left,bottom-top,ice)
        for row in 0..<16 { for col in 0..<36 {
            c.circle(77+Double(col)*23,104+Double(row)*24,1.1,0x88c7da,0.32)
        } }
        c.circle(480,291,74,0x447d96); c.circle(480,291,71,ice)
        c.line(480,top,480,bottom,3,0x447d96)
        for (gx, paint) in [(left,cyan),(right,coral)] {
            c.line(gx,top,gx,291-opening,8,paint); c.line(gx,291+opening,gx,bottom,8,paint)
            c.line(gx,291-opening,gx,291+opening,9,0x030e1c)
        }
        c.line(left,top,right,top,5,0x9dd0e0); c.line(left,bottom,right,bottom,5,0x9dd0e0)
        for (px,py,paint) in [(hx,hy,cyan),(ax,ay,coral)] {
            c.circle(px,py+4,28,0x081321); c.circle(px,py,26,paint)
            c.circle(px,py,19,0x162939); c.circle(px,py-3,14,paint); c.circle(px-4,py-6,4,0xffffff,0.7)
        }
        c.line(oldX,oldY,x,y,17,0xffde83,0.35)
        c.circle(x,y+2,12,0x091322); c.circle(x,y,11,0xffde83); c.circle(x,y,5,0xe08a34)
        p16HUD(c,"桌上冰球",level,score,"蓝方  \(home)   •   \(away)  \(twoPlayers ? "红方 2P" : "红方 CPU")",cyan)
        p16Result(c,outcome)
    }
}
