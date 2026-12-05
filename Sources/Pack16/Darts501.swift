import Foundation
import CoreGraphics
import OldGamesArcadeCore

let p16game10 = Cartridge("pack16-10","飞镖501","Darts 501","体育竞技",
    "方向键瞄准，空格投镖，或点击靶面。每轮三镖，外环双倍、中环三倍。恰好归零的最后一镖必须双倍，爆镖撤销本轮得分。",
    make: { PubDarts($0) }, demo: { tick in
        tick == 11 ? InputFrame(pressed:[.click],x:358,y:164) : InputFrame()
    })

private final class PubDarts: SportsAudioBank, ArcadeGame {
    let ringNumbers = [20,1,18,4,13,6,10,15,2,17,3,19,7,16,8,11,14,9,12,5]
    let cx = 358.0, cy = 288.0, radius = 173.0
    let level: Int
    var remaining = [501,501], start = 501, turn = 0, darts = 0
    var marks: [(Double,Double)] = []
    var history = ["开局掷镖"]
    var aimX = 358.0, aimY = 184.0
    var tick = 0, visits = 0, pause = 0
    var swap = false
    var outcome = Outcome.playing
    var score: Int { 501-remaining[0] }
    var stateKey: String {
        "\(remaining)|\(turn)|\(darts)|\(start)|\(Int(aimX))|\(Int(aimY))|\(marks.map { "\(Int($0.0)),\(Int($0.1))" })"
    }
    init(_ n: Int) { level = min(3,max(1,n)) }
    func sectorAngle(_ index: Int) -> Double { Double(index)*Double.pi/10 - Double.pi/2 }
    func count(_ x: Double, _ y: Double) -> (Int,Bool,String) {
        let dx = x-cx, dy = y-cy, r = hypot(dx,dy)/radius
        if r > 1 { return (0,false,"脱靶") }
        if r < 0.038 { return (50,true,"双牛眼 50") }
        if r < 0.094 { return (25,false,"牛眼 25") }
        let a = atan2(dy,dx)+Double.pi/2+Double.pi/20+2*Double.pi
        let s = ringNumbers[Int(floor(a/(Double.pi/10)))%20]
        if r >= 0.946 { return (2*s,true,"D\(s)") }
        if r >= 0.582 && r <= 0.635 { return (3*s,false,"T\(s)") }
        return (s,false,"S\(s)")
    }
    func hit(_ x: Double, _ y: Double) {
        let (value,double,label) = count(x,y)
        let next = remaining[turn]-value
        let bust = next < 0 || next == 1 || (next == 0 && !double)
        marks.append((x,y))
        darts += 1
        tone(bust ? 98 : (next == 0 ? 880 : (double ? 659.25 : 340)), bust ? 0.20 : 0.074, voice: 1)
        let name = turn == 0 ? "你" : "对手"
        history.append(bust ? "\(name) · \(label)   爆镖" : "\(name) · \(label)   −\(value)")
        if history.count > 6 { history.removeFirst() }
        if bust { remaining[turn] = start }
        else {
            remaining[turn] = next
            if next == 0 { outcome = turn == 0 ? .won : .lost; return }
        }
        if bust || darts == 3 { swap = true }
        pause = swap ? 48 : (turn == 0 ? 9 : 40)
    }
    func aimForAI() -> (Double,Double) {
        let rest = remaining[1]
        var value = 20
        var dist = 0.606
        if rest == 50 { dist = 0 }
        else if rest <= 40 && rest%2 == 0 { value = rest/2; dist = 0.975 }
        else if rest <= 60 {
            value = rest <= 40 ? 1 : min(20,rest-40)
            dist = 0.76
        } else if rest >= 61 && rest <= 80 {
            value = min(20,max(1,(rest-32)/3))
        }
        let a = sectorAngle(ringNumbers.firstIndex(of:value) ?? 0)
        let i = Double(visits*3+darts+1)
        let noise = [0.142,0.078,0.037][level-1]
        return (cx+radius*(cos(a)*dist+noise*sin(i*13.18)),cy+radius*(sin(a)*dist+noise*cos(i*19.91)))
    }
    func wobble() -> (Double,Double) {
        let t = Double(tick)/120
        let amp = Double(level+1)*1.2
        return (aimX+sin(t*4.5)*amp, aimY+cos(t*5.4)*amp)
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        tick = (tick+1)%1000000
        if turn == 0 {
            if i.held.contains(.left) { aimX = max(cx-radius-6,aimX-1.7) }
            if i.held.contains(.right) { aimX = min(cx+radius+6,aimX+1.7) }
            if i.held.contains(.up) { aimY = max(cy-radius-6,aimY-1.7) }
            if i.held.contains(.down) { aimY = min(cy+radius+6,aimY+1.7) }
        }
        if pause > 0 { pause -= 1; return }
        if swap {
            swap = false
            turn = 1-turn
            darts = 0
            start = remaining[turn]
            visits += 1
            marks = []
            pause = turn == 1 ? 45 : 0
            return
        }
        if turn == 1 {
            let a = aimForAI()
            hit(a.0,a.1)
        } else if i.pressed.contains(.click) || i.pressed.contains(.action) {
            if i.pressed.contains(.click) {
                guard i.x.isFinite, i.y.isFinite, hypot(i.x-cx,i.y-cy) < radius+24 else { return }
                aimX = i.x
                aimY = i.y
            }
            let a = wobble()
            hit(a.0,a.1)
        }
    }
    func wedge(_ c: Canvas, _ i: Int, _ inner: Double, _ outer: Double, _ color: UInt32) {
        let a = sectorAngle(i)-Double.pi/20, b = a+Double.pi/10
        let g = c.context
        g.beginPath()
        g.move(to:CGPoint(x:cx+cos(a)*outer,y:cy+sin(a)*outer))
        g.addArc(center:CGPoint(x:cx,y:cy),radius:outer,startAngle:a,endAngle:b,clockwise:false)
        g.addArc(center:CGPoint(x:cx,y:cy),radius:inner,startAngle:b,endAngle:a,clockwise:true)
        g.closePath()
        g.setFillColor(c.color(color))
        g.fillPath()
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x392a25)
        for j in 0..<18 {
            let x = Double(j)*58
            c.rect(x,49,55,491,j%2 == 0 ? 0x604236 : 0x51382f)
            c.line(x+8,68,x+12,524,1,0xa67653,0.3)
        }
        c.circle(cx,cy+4,210,0x30241f)
        c.circle(cx,cy,206,0x222629)
        c.circle(cx,cy,202,0x15191b)
        for j in 0..<20 {
            let face: UInt32 = j%2 == 0 ? 0x282c30 : 0xead7b3
            let ring: UInt32 = j%2 == 0 ? 0xb64341 : 0x317b62
            wedge(c,j,15,radius,face)
            wedge(c,j,radius*0.582,radius*0.635,ring)
            wedge(c,j,radius*0.946,radius,ring)
            let a = sectorAngle(j), edge = a-Double.pi/20
            c.line(cx+cos(edge)*16,cy+sin(edge)*16,cx+cos(edge)*radius,cy+sin(edge)*radius,0.7,0xb5b3a6)
            c.text("\(ringNumbers[j])",cx+cos(a)*187-8,cy+sin(a)*187-9,16,0xf3e7ca)
        }
        c.circle(cx,cy,radius*0.094,0x3e8766)
        c.circle(cx,cy,radius*0.038,0xba4d48)
        for (x,y) in marks {
            c.circle(x,y,2,0xd8d8c6)
            c.line(x,y,x+15,y-18,3,0xc4cdd0)
            c.line(x+15,y-18,x+21,y-29,5,turn == 0 ? 0xffbe59 : 0x78bde4)
            c.line(x+15,y-18,x+27,y-25,4,turn == 0 ? 0xd28336 : 0x5992b1)
        }
        if turn == 0 && !swap {
            let (x,y) = wobble()
            c.line(x-8,y,x-3,y,1.5,0xffffff)
            c.line(x+3,y,x+8,y,1.5,0xffffff)
            c.line(x,y-8,x,y-3,1.5,0xffffff)
            c.line(x,y+3,x,y+8,1.5,0xffffff)
        }
        c.rect(602,85,302,403,0xb08c5d)
        c.rect(609,92,288,389,0x20352f)
        c.text("501     /     DOUBLE OUT",628,108,18,0xf3e6c9)
        c.line(629,148,877,148,1,0x9ca99a)
        for p in 0..<2 {
            let x = 632+Double(p)*125
            c.text(p == 0 ? "玩家" : "对手",x,168,18,turn == p ? 0xffcc6e : 0xa4b8ae)
            c.text("\(remaining[p])",x,193,38,0xf5eeda)
        }
        c.text("本轮第 \(min(darts+1,3)) 镖",633,252,16,0xeabf76)
        for (j,msg) in history.enumerated() { c.text(msg,633,296+Double(j)*25,15,0xdbdfcb) }
        p16HUD(c,"飞镖501",level,score,turn == 0 ? "玩家投掷  ·  双倍收尾" : "对手投掷",0xdeb873)
        p16Result(c,outcome)
    }
}
