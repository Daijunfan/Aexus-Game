import Foundation
import OldGamesArcadeCore

let p16game07 = Cartridge("pack16-07", "点球大战", "Penalty Shootout", "体育竞技",
    "射门时用方向键瞄准，按动作键踢出，也可直接点击门内。守门时观察助跑方向，用同样操作扑救。五轮平分进入突然死亡。",
    make: { PenaltyDuel($0) }, demo: { t in
        t == 36 ? InputFrame(pressed: [.click], x: 235, y: 176) : InputFrame(held: t < 36 ? [.left,.up] : [])
    })

private final class PenaltyDuel: SportsAudioBank, ArcadeGame {
    let level: Int
    var home: [Bool] = [], visitors: [Bool] = []
    var attacking = true, flying = 0, pause = 0, preparation = 0
    var aimX = 480.0, aimY = 247.0, shotX = 480.0, shotY = 240.0
    var keeperX = 480.0, keeperY = 250.0, cueX = 480.0, cueY = 245.0
    var last = "", seed = 719
    var score: Int { home.filter { $0 }.count }
    var visitorScore: Int { visitors.filter { $0 }.count }
    var outcome: Outcome = .playing
    var stateKey: String { "\(home):\(visitors):\(attacking):\(Int(aimX)),\(Int(aimY)):\(Int(shotX)),\(Int(shotY)):\(Int(keeperX)),\(Int(keeperY)):\(flying > 0)" }
    init(_ selected: Int) { level = max(1,min(3,selected)); super.init(); seed += level*43; setup() }

    private func number(_ count: Int) -> Int {
        seed = (seed * 48271) % 2147483647
        return seed % count
    }

    private func setup() {
        aimX = 480; aimY = 245; preparation = 0; flying = 0; pause = 0
        cueX = 269 + Double(number(3))*210 + Double(number(51)-25)
        cueY = 169 + Double(number(2))*114
    }

    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { home.removeAll(); visitors.removeAll(); attacking = true; outcome = .playing; last = ""; setup() }
            return
        }
        if pause > 0 {
            pause -= 1
            if pause == 0 {
                if home.count == visitors.count && home.count >= 5 && score != visitorScore {
                    outcome = score > visitorScore ? .won : .lost
                } else if home.count <= 5 && visitors.count <= 5 && (score > visitorScore+5-visitors.count || visitorScore > score+5-home.count) {
                    outcome = score > visitorScore ? .won : .lost
                } else { attacking.toggle(); setup() }
            }
            return
        }
        if flying > 0 {
            flying -= 1
            if flying == 0 {
                let saved = hypot(shotX-keeperX,(shotY-keeperY)*1.4) < (attacking ? 66+Double(level)*6 : 94-Double(level)*5)
                let onTarget = shotX >= 214 && shotX <= 746 && shotY >= 143 && shotY <= 328
                let goal = onTarget && !saved
                tone(goal ? 865 : (saved ? 235 : 140),0.18,voice: goal ? 0 : 2)
                if attacking { home.append(goal) } else { visitors.append(goal) }
                last = !onTarget ? "偏出门框" : (goal ? "进球！" : "扑救成功")
                pause = 82
            }
            return
        }
        preparation = min(9000,preparation+1)
        aimX += Double((i.held.contains(.right) ? 1 : 0) - (i.held.contains(.left) ? 1 : 0))*4.4
        aimY += Double((i.held.contains(.down) ? 1 : 0) - (i.held.contains(.up) ? 1 : 0))*3
        let clicked = i.pressed.contains(.click) && i.x.isFinite && i.y.isFinite
        if clicked { aimX = i.x; aimY = i.y }
        aimX = min(764,max(196,aimX)); aimY = min(341,max(129,aimY))
        if clicked || i.pressed.contains(.action) || (!attacking && preparation >= 252-level*27) {
            let scatter = Double(3+level*2)
            if attacking {
                shotX = aimX+Double(number(5)-2)*scatter
                shotY = aimY+Double(number(5)-2)*scatter*0.45
                let anticipation = Double(level-1)*0.12
                keeperX = cueX*(1-anticipation) + aimX*anticipation
                keeperY = cueY
            } else {
                shotX = cueX + Double(number(75)-37)
                shotY = cueY + Double(number(31)-15)
                keeperX = aimX; keeperY = aimY
            }
            tone(attacking ? 188 : 215,0.06,voice: 1)
            flying = 47; last = ""
        }
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x15243d); c.rect(0,68,960,103,0x253a55)
        for row in 0..<4 { for col in 0..<53 {
            let ink: UInt32 = [UInt32(0x66818e),0xd9956d,0x83a3b4,0x384f68][(row*7+col*11)%4]
            c.rect(Double(col*19+row%2*7),75+Double(row)*18,10,5,ink)
        } }
        c.rect(0,164,960,376,0x1d735c)
        for k in 0..<6 { c.rect(0,170+Double(k*k)*11,960,8+Double(k)*3,0x368667) }
        let glow: UInt32 = 0xf3df99
        c.rect(207,135,546,202,0x123c3d,0.82)
        for k in 0...30 { let x = 208+Double(k)*18; c.line(x,137,x,335,1,0xabcbbf,0.5) }
        for k in 0...11 { let y = 136+Double(k)*18; c.line(207,y,753,y,1,0xabcbbf,0.5) }
        c.line(207,336,207,135,8,0xf1f0da); c.line(207,135,753,135,8,0xf1f0da); c.line(753,135,753,336,8,0xf1f0da)
        c.line(98,338,862,338,3,0xd3ead8); c.line(98,338,0,417,3,0xd3ead8); c.line(862,338,960,417,3,0xd3ead8)
        let progress = pause > 0 ? 1.0 : (flying > 0 ? 1-Double(flying)/47 : 0)
        let reach = sin(progress*Double.pi/2)
        let lean = (attacking ? (cueX-480)*0.14 : (aimX-480)*0.18)
        let gx = 480 + lean*(1-reach) + (keeperX-480)*reach
        let gy = 259 + (keeperY-259)*reach
        let sign = gx > 480 ? 1.0 : -1.0
        let jacket: UInt32 = attacking ? 0xf0a552 : 0x77d6f2
        c.line(gx-8,gy+17,gx-18-sign*reach*18,gy+44,9,0x182f43)
        c.line(gx+7,gy+17,gx+16-sign*reach*24,gy+42,9,0x182f43)
        c.line(gx,gy+14,gx+sign*reach*8,gy-11,19,jacket); c.circle(gx+sign*reach*9,gy-24,10,0xedc396)
        for side in [-1.0,1.0] {
            let handX = gx+side*28+sign*reach*18, handY = gy-10-reach*11
            c.line(gx,gy-9,handX,handY,8,jacket); c.circle(handX,handY,6,0xfcf0cd)
        }
        let kickerX = attacking ? 440.0 : 453+(cueX-480)*0.16
        let kickerY = 442.0 - 11*reach
        c.circle(kickerX,kickerY-30,11,0xb57c5c)
        c.line(kickerX,kickerY-16,kickerX+5,kickerY+5,20,attacking ? 0x70c8e2 : 0xe5995d)
        c.line(kickerX+4,kickerY+8,kickerX-6,kickerY+36,9,0x19364c)
        c.line(kickerX+5,kickerY+8,kickerX+19+reach*8,kickerY+33-reach*18,9,0x19364c)
        if !attacking && progress == 0 {
            c.line(kickerX+7,kickerY-11,kickerX+(cueX < 410 ? -23 : cueX > 550 ? 24 : 2),kickerY-(cueY < 220 ? 31 : 3),6,0xedc396)
        }
        let bx = 480+(shotX-480)*progress, by = 472+(shotY-472)*progress-50*sin(progress*Double.pi)
        let radius = 12-5*progress
        c.circle(bx,by,radius,0xf4ead5); c.circle(bx,by,radius*0.42,0x253245)
        if progress == 0 {
            c.line(aimX-13,aimY,aimX+13,aimY,2,glow); c.line(aimX,aimY-13,aimX,aimY+13,2,glow)
        }
        let round = min(home.count,visitors.count) + (pause > 0 && !attacking ? 0 : 1)
        let label = pause > 0 ? last : (attacking ? "瞄准射门" : "观察前锋手臂，选择扑救点")
        c.text(label,54,493,18,glow)
        for (j,goal) in home.suffix(5).enumerated() { c.circle(748+Double(j)*24,505,7,goal ? 0xb2ecd2 : 0xbc796c) }
        for (j,goal) in visitors.suffix(5).enumerated() { c.circle(748+Double(j)*24,526,7,goal ? 0xf5c46f : 0xbc796c) }
        p16HUD(c,"点球大战",level,score,"第 \(max(1,round)) 轮    \(score) : \(visitorScore)",glow)
        p16Result(c,outcome)
    }
}
