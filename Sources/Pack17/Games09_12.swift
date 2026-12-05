import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum P17C {
    static let games: [Cartridge] = [
        Cartridge("pack17-09", "摩托暴力", "Road Rash", "竞速与跑酷", "↑油门 ↓刹车 ←→压车。并排时主键挥拳，副键格挡；抢先过线。", make: { Rash($0) }, demo: { t in
            InputFrame(held: t < 45 ? [.up, .right] : [.up], pressed: t % 34 == 5 ? [.action] : [])
        }),
        Cartridge("pack17-10", "疯狂出租车", "Crazy Taxi", "竞速与跑酷", "方向键沿街行驶，主键冲刺，副键刹车。停在绿灯下接客，再送至黄框。", make: { Cab($0) }, demo: { t in
            InputFrame(held: t < 90 ? [.right] : (t < 98 ? [.alt] : [.down]), pressed: t == 101 ? [.action] : [])
        }),
        Cartridge("pack17-11", "消除战车", "Wipeout", "竞速与跑酷", "↑加速，←→侧移。按住副键并转向可用气刹；蓝垫加速，金垫装备，主键发射。", make: { Hover($0) }, demo: { t in
            InputFrame(held: t < 50 ? [.up, .left, .alt] : [.up, .right], pressed: t == 89 ? [.action] : [])
        }),
        Cartridge("pack17-12", "超级冲刺", "Super Sprint", "竞速与跑酷", "↑油门 ↓刹车 ←→转向。沿箭头过检查点，拿扳手提升引擎，避开油渍并赢得比赛。", make: { Sprint($0) }, demo: { t in
            InputFrame(held: t % 24 < 4 ? [.up, .right] : [.up])
        })
    ]
}

private struct V17 {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ p: Self) -> Double { hypot(x - p.x, y - p.y) }
    func offset(_ dx: Double, _ dy: Double) -> Self { .init(x + dx, y + dy) }
}

private func pin(_ x: Double, _ a: Double, _ b: Double) -> Double { max(a, min(x, b)) }
private func side(_ input: InputFrame) -> Double {
    (input.held.contains(.right) ? 1.0 : 0.0) - (input.held.contains(.left) ? 1.0 : 0.0)
}
private func polygon(_ c: Canvas, _ points: [V17], _ color: UInt32) {
    guard let head = points.first else { return }
    let g = c.context
    g.beginPath()
    g.move(to: .init(x: head.x, y: head.y))
    for p in points.dropFirst() { g.addLine(to: .init(x: p.x, y: p.y)) }
    g.closePath()
    g.setFillColor(c.color(color))
    g.fillPath()
}
private func top(_ c: Canvas, _ name: String, _ metric: String, _ color: UInt32) {
    c.rect(0, 0, 960, 44, 0x101622)
    c.rect(0, 0, 10, 44, color)
    c.text(name, 24, 9, 21, color)
    c.text(metric, 404, 12, 16, 0xecf3f5)
}
private func finish(_ c: Canvas, _ state: Outcome) {
    guard state != .playing else { return }
    c.rect(294, 208, 372, 112, 0x0b101c, 0.96)
    c.text(state == .won ? "挑战完成" : "挑战结束", 392, 225, 33, 0xffd971)
    c.text("选择「重新开始」再次挑战", 350, 280, 18, 0xe8eff7)
}
private let riderColors: [UInt32] = [0x38d2b6, 0xf4b93f, 0xd97ca8, 0x839cfa]

private final class Rash: P17Sound, ArcadeGame {
    struct Rival {
        var distance: Double
        var lane: Double
        var stun = 0
        var swing = 0
    }
    var difficulty: Int
    var score = 0
    var outcome: Outcome = .playing
    var distance = 0.0, x = 0.0, speed = 0.0, balance = 100.0, lean = 0.0
    var ticks = 0, strike = 0, hits = 0, guardUp = false
    var rivals: [Rival] = []
    init(_ level: Int) { difficulty = max(1,min(3, level)); super.init(); reset() }
    var length: Double { 3700 + Double(difficulty) * 700 }
    var stateKey: String { "\(Int(distance)),\(Int(x)),\(Int(speed * 16)),\(Int(balance)),\(hits),\(rivals.map { Int($0.distance) })" }
    func reset() {
        distance = 0; x = 0; speed = 0; balance = 100; ticks = 0; strike = 0; hits = 0; lean = 0; score = 0; outcome = .playing; guardUp = false
        rivals = (0..<4).map { Rival(distance: 20 + Double($0 * 47), lane: Double($0 * 63 - 74)) }
    }
    func bend(_ d: Double) -> Double { sin(d / 520 + Double(difficulty)) * (22 + Double(difficulty * 8)) }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1
        guardUp = input.held.contains(.alt)
        let gas = input.held.contains(.up), brake = input.held.contains(.down)
        speed = pin(speed + (gas ? 0.012 : -0.004) - (brake ? 0.038 : 0), 0, guardUp ? 2.95 : 3.9)
        lean += (side(input) * (0.82 + speed * 0.38) - lean) * 0.11
        x = pin(x + lean, -183, 183)
        if abs(x) > 155 { balance -= 0.17 + speed * 0.12; speed *= 0.988 }
        else { balance = min(100, balance + 0.035) }
        distance += speed
        strike = max(0, strike - 1)
        let attack = input.pressed.contains(.action) && strike == 0 && !guardUp
        if attack { strike = 38; tone(163, 0.07, 0.14, 3) }
        for i in rivals.indices {
            var r = rivals[i]
            r.swing = max(0, r.swing - 1)
            let gap = r.distance - distance
            let near = abs(gap) < 32 && abs(r.lane - x) < 64
            if r.stun > 0 {
                r.stun -= 1; r.distance += 0.62
            } else {
                let cruising = 2.19 + Double(difficulty) * 0.17 + Double(i) * 0.09
                r.distance += cruising * min(1, Double(ticks) / 162)
                let wanted = abs(gap) < 54 ? x + (i.isMultiple(of: 2) ? -38 : 38) : sin(r.distance / 260 + Double(i) * 2) * 123
                r.lane += pin(wanted - r.lane, -0.68, 0.68)
                if near && attack { tone(91, 0.14, 0.18, 3); r.stun = 90; hits += 1; balance = min(100, balance + 6) }
                else if near && (ticks + i * 33) % (125 - difficulty * 10) == 0 {
                    r.swing = 19
                    if !guardUp { balance -= 20; speed *= 0.84; x = pin(x + (x < r.lane ? -15 : 15), -183, 183) }
                }
            }
            rivals[i] = r
        }
        score = Int(distance / 5) + hits * 90
        if balance <= 0 || rivals.contains(where: { $0.distance >= length && $0.distance > distance }) { outcome = .lost }
        else if distance >= length { outcome = .won }
    }
    func bike(_ c: Canvas, _ px: Double, _ py: Double, _ paint: UInt32, _ arm: Double, _ stagger: Bool) {
        let x = px + (stagger ? 5 : 0)
        c.circle(x + 3, py + 6, 16, 0x191922, 0.45)
        c.rect(x - 5, py - 26, 10, 14, 0x201d21); c.rect(x - 6, py + 10, 12, 16, 0x201d21)
        c.line(x-11, py-10, x+11, py-10, 3, 0xdaddd7)
        c.line(x, py-15, x, py+15, 13, paint)
        c.line(x-5, py-3, x-10, py+9, 5, 0x302c3d); c.line(x+5, py-3, x+10, py+9, 5, 0x302c3d)
        c.circle(x,py-1,9,paint); c.line(x+4,py-2,x+arm,py-9,5,0xffc19b)
        c.circle(x,py-9,7,0xf1eee7); c.rect(x-5,py-13,10,3,0x343d53)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xc2754d)
        for i in 0..<24 {
            let y = (Double(i * 67) + distance * 0.7).truncatingRemainder(dividingBy: 530) + 32
            let x = Double((i * 79) % 224) + (i.isMultiple(of: 2) ? 0 : 703)
            c.circle(x+5,y+6,9,0xa75c44); c.line(x,y,x,y-18,5,0x687952)
            c.line(x-7,y-9,x+6,y-14,3,0x687952)
        }
        for i in 0..<34 {
            let y = Double(i * 16 + 35), mid = 480 + bend(distance + 426 - y)
            c.rect(mid-192,y,384,17,0xebc384); c.rect(mid-179,y,358,17,0x4c5156)
            let marker = Int((distance + 426 - y) / 39)
            if marker.isMultiple(of: 2) {
                c.rect(mid-2,y,4,17,0xfbdc86)
                c.rect(mid-181,y,4,17,0xe7e2cb); c.rect(mid+177,y,4,17,0xe7e2cb)
            }
        }
        for (i,r) in rivals.enumerated() {
            let y = 421 - (r.distance - distance)
            if y > 40 && y < 573 { bike(c,480 + bend(r.distance)+r.lane,y,riderColors[i],r.swing > 0 ? -26 : 9,r.stun > 0) }
        }
        bike(c,480+bend(distance)+x,421,0xf14646,strike > 18 ? 30 : 11,false)
        if guardUp { c.circle(480+bend(distance)+x-12,419,5,0x90f8eb) }
        top(c,"ROAD RASH  /  \(difficulty)", "排名  \(rivals.filter { $0.distance > distance }.count + 1)/5     速度  \(Int(speed*58))     距终点  \(max(0,Int(length-distance)))",0xffbf62)
        c.rect(24,460,200,60,0x3e3334); c.text("平衡    \(Int(max(0,balance)))%",35,467,16,0xffddb8)
        c.rect(35,499,172,7,0x68474a); c.rect(35,499,1.72*max(0,balance),7,0xeaa154)
        finish(c,outcome)
    }
}

private final class Cab: P17Sound, ArcadeGame {
    let xs = [115.0, 295, 475, 655, 835], ys = [100.0, 220, 340, 460]
    let stops = [(1,0),(3,2),(0,1),(4,3),(2,1),(0,3),(4,0),(1,2),(3,0),(2,3),(4,2),(0,0)]
    var difficulty: Int, score = 0
    var outcome: Outcome = .playing
    var p = V17(115,100), direction = V17(1,0)
    var velocity = 0.0, seconds = 0.0, carrying = false
    var rides = 0, fare = 0, tips = 0, ticks = 0, flash = 0, dash = 0
    var incident = [Int: Int]()
    init(_ level: Int) { difficulty = min(3,max(1,level)); super.init(); reset() }
    var stateKey: String { "\(Int(p.x)),\(Int(p.y)),\(direction.x),\(direction.y),\(carrying),\(rides),\(tips),\(score)" }
    var goal: V17 {
        let index = (rides * 2 + (carrying ? 1 : 0) + (difficulty-1)*2) % stops.count
        let (a,b) = stops[index]
        return V17(xs[a],ys[b])
    }
    var quota: Int { difficulty+1 }
    func reset() {
        p = V17(xs[0],ys[0]); direction = V17(1,0); velocity = 0; seconds = Double(58-difficulty*4)
        carrying = false; rides = 0; ticks = 0; tips = 0; flash = 0; fare = 0; score = 0; dash = 0; incident = [:]; outcome = .playing
    }
    func traffic(_ i: Int) -> (V17,Double) {
        let horizontal = i.isMultiple(of: 2)
        let v = Double(ticks) * (0.55 + Double(i%3)*0.13) + Double(i*123+56)
        if horizontal {
            let xx = 75 + v.truncatingRemainder(dividingBy: 805)
            return (V17(i%4==0 ? xx : 950-xx,ys[(i/2)%ys.count]+11), i%4 == 0 ? 0 : .pi)
        }
        let yy = 63 + v.truncatingRemainder(dividingBy: 433)
        return (V17(xs[(i/2+2)%xs.count]-10,i%4==1 ? yy : 550-yy), i%4 == 1 ? .pi/2 : -.pi/2)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; seconds -= 1.0/120; flash = max(0,flash-1); dash = max(0,dash-1)
        let nx = xs.min { abs($0-p.x) < abs($1-p.x) } ?? xs[0]
        let ny = ys.min { abs($0-p.y) < abs($1-p.y) } ?? ys[0]
        let sx = side(input)
        let sy: Double = (input.held.contains(.down) ? 1.0 : 0.0) - (input.held.contains(.up) ? 1.0 : 0.0)
        if sx != 0 && abs(p.y-ny)<16 { direction = V17(sx,0); p.y = ny }
        else if sy != 0 && abs(p.x-nx)<16 { direction = V17(0,sy); p.x = nx }
        if input.pressed.contains(.action) && dash==0 { dash = 190; tone(392, 0.12, 0.13, 1) }
        let brake = input.held.contains(.alt)
        let driving = !brake && (sx != 0 || sy != 0)
        let maxSpeed = dash > 142 ? 4.45 : 2.55
        velocity = pin(velocity + (driving ? 0.055 : (brake ? -0.46 : -0.15)),0,maxSpeed)
        p.x = pin(p.x + velocity * direction.x, xs[0], xs[4])
        p.y = pin(p.y + velocity * direction.y, ys[0], ys[3])
        for i in 0..<(4+difficulty) {
            let (other,_) = traffic(i)
            let d = p.distance(other)
            guard ticks >= (incident[i] ?? 0) else { continue }
            if d < 9 && velocity > 0.3 {
                tone(113, 0.08, 0.12, 3); seconds -= 1.8; velocity = 0; tips = max(0,tips-8); flash = 40; incident[i] = ticks + 120
            } else if d >= 10 && d < 23 && carrying && velocity > 2.4 {
                tips += 7; incident[i] = ticks + 95
            }
        }
        if p.distance(goal) < 26 && velocity < 0.65 {
            if carrying { tone(880, 0.17, 0.13, 0); rides += 1; score += fare + tips; tips = 0; seconds += 4; carrying = false }
            else { tone(587, 0.13, 0.13, 0); let start = goal; carrying = true; fare = 25+Int((abs(goal.x-start.x)+abs(goal.y-start.y))/7); tips = 0 }
        }
        if rides == quota { outcome = .won }
        else if seconds <= 0 { outcome = .lost }
    }
    func auto(_ c: Canvas, _ at: V17, _ heading: Double, _ color: UInt32, _ isCab: Bool) {
        let g = c.context
        g.saveGState(); g.translateBy(x: at.x,y: at.y); g.rotate(by: heading)
        c.rect(-13,-7,28,16,0x22242e); c.rect(-15,-7,30,14,color)
        c.rect(-6,-6,13,12,0x4b6471); c.rect(-3,-6,6,12,color)
        c.rect(12,-5,3,3,0xfff7b7); c.rect(12,2,3,3,0xfff7b7)
        if isCab { c.rect(-4,-3,8,6,0xfff1b4); c.rect(-4,-2,3,2,0x323545) }
        g.restoreGState()
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xaac6b3)
        for x in xs { c.rect(x-25,42,50,466,0xe7ddc5); c.rect(x-20,42,40,466,0x4c5760) }
        for y in ys {
            c.rect(62,y-23,832,46,0xe7ddc5); c.rect(62,y-18,832,36,0x4c5760)
            for k in 0..<39 { c.rect(70+Double(k*21),y,10,2,0xc7b78e) }
        }
        let palette: [UInt32] = [0xc97367,0xf0bd79,0x79ada9,0x909bb4]
        for i in 0..<4 { for j in 0..<3 {
            let x = xs[i]+32, y = ys[j]+28
            if (i+j)%4==0 {
                c.rect(x,y,116,64,0x88af7c)
                for k in 0..<5 { c.circle(x+12+Double(k*22),y+Double((k*17)%38)+13,10,0x4b886c) }
            } else {
                let col = palette[(i+j)%4]
                c.rect(x+3,y+6,112,61,0x647572); c.rect(x,y,109,58,col); c.rect(x+5,y+5,99,47,0xe5d7ba)
                c.rect(x+12,y+12,40,25,col); c.rect(x+75,y+9,13,13,0x8c8f89)
            }
        } }
        let dest = goal, color: UInt32 = carrying ? 0xffc539 : 0x48edaa
        c.circle(dest.x,dest.y,25,color,0.45); c.circle(dest.x,dest.y,16,color,0.65)
        if carrying {
            c.rect(dest.x-10,dest.y-10,20,20,0xf7eaaf); c.rect(dest.x-6,dest.y-6,12,12,0xcb9040)
        } else {
            c.circle(dest.x,dest.y-10,5,0xffddb6); c.line(dest.x,dest.y-4,dest.x,dest.y+6,7,0x17644e)
            c.line(dest.x,dest.y-2,dest.x+8,dest.y-8,3,0xffddb6)
        }
        for i in 0..<(4+difficulty) { let (at,h) = traffic(i); auto(c,at,h,riderColors[i%4],false) }
        auto(c,p,atan2(direction.y,direction.x),0xffbe24,true)
        if flash > 0 { c.text("擦碰！",p.x-20,p.y-32,15,0xff604b) }
        let a = atan2(dest.y-p.y,dest.x-p.x), forward = V17(cos(a),sin(a))
        let arrow = p.offset(forward.x*33,forward.y*33)
        polygon(c,[arrow.offset(forward.x*8,forward.y*8),arrow.offset(-forward.y*6,forward.x*6),arrow.offset(forward.y*6,-forward.x*6)],color)
        top(c,"CRAZY TAXI  /  \(difficulty)","\(carrying ? "送客" : "接客")     \(rides)/\(quota) 单      $\(score)  +\(tips)      \(Int(max(0,seconds))) 秒",0xffcf4b)
        c.rect(0,506,960,34,0x22323a); c.text("CITY DISPATCH    /    \(carrying ? "停在黄色目的地结算车资" : "绿圈内松开方向或按住副键停车接客")",24,514,15,0xf1d388)
        finish(c,outcome)
    }
}

private final class Hover: P17Sound, ArcadeGame {
    struct Ship { var d: Double; var lane: Double; var slow = 0 }
    enum Item: Int { case missile, shield, charge }
    var difficulty: Int, score = 0, outcome: Outcome = .playing
    var d = 0.0, u = 0.0, lateral = 0.0, speed = 0.0, energy = 100.0
    var tick = 0, turbo = 0, shield = 0, hits = 0, lastPad = -1
    var weapon: Item?, bolt: Double?, boltU = 0.0
    var others: [Ship] = []
    init(_ level: Int) { difficulty = min(3,max(1,level)); super.init(); reset() }
    var length: Double { Double(3800 + difficulty * 700) }
    var stateKey: String { "\(Int(d)),\(Int(u*100)),\(Int(speed*100)),\(Int(energy)),\(weapon?.rawValue ?? -1),\(others.map { Int($0.d) }),\(hits)" }
    func reset() {
        outcome = .playing; score = 0; d = 0; u = 0; lateral = 0; speed = 0; energy = 100; tick = 0
        turbo = 0; shield = 0; hits = 0; lastPad = -1; bolt = nil; weapon = nil
        others = [Ship(d:35,lane:0.55),Ship(d:65,lane:-0.42),Ship(d:108,lane:0.22)]
    }
    func curve(_ z: Double) -> Double {
        sin(z/(265-Double(difficulty*19))) * (0.56+Double(difficulty)*0.1) + sin(z/108)*0.15
    }
    func padLane(_ n: Int) -> Double { Double(((n*2+difficulty)%3)-1)*0.53 }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; shield = max(0,shield-1); turbo = max(0,turbo-1)
        let air = input.held.contains(.alt), turn = side(input)
        let gas = input.held.contains(.up)
        if gas && !input.held.contains(.down) && speed == 0 { tone(226, 0.14, 0.12, 2) }
        let acceleration = gas ? (air ? 0.003 : 0.013) : -0.004
        speed = pin(speed + acceleration - (input.held.contains(.down) ? 0.04 : 0),0,turbo > 0 ? 5.6 : (air ? 2.75 : 3.85))
        let target = turn * (air ? 0.014 : 0.010) - curve(d)*speed*speed*0.00056
        lateral += (target-lateral)*(air ? 0.16 : 0.065); u += lateral
        if abs(u)>0.96 {
            u = pin(u,-0.96,0.96)
            if speed > 0.05 { energy -= shield > 0 ? 0 : 0.17; speed *= 0.993 }
        }
        let before = d
        d += speed
        let pad = Int(d/165)
        if pad > 0 && pad != lastPad && d - Double(pad*165) < 25 && abs(u-padLane(pad)) < 0.26 {
            lastPad = pad
            tone(pad.isMultiple(of: 2) ? 747 : 929, 0.12, 0.12, 1)
            if pad.isMultiple(of: 2) { turbo = 90; speed = 5.5 }
            else { weapon = Item(rawValue:(pad/2)%3); energy = min(100,energy+7) }
        }
        if input.pressed.contains(.action), let w = weapon {
            weapon = nil
            switch w {
            case .missile: tone(224, 0.15, 0.15, 2); bolt = d+7; boltU = u
            case .shield: shield = 330; energy = min(100,energy+20)
            case .charge: turbo = 115; speed = 5.5
            }
        }
        for i in others.indices {
            var r = others[i]
            r.lane = 0.66*sin(r.d/215+Double(i)*2.3)
            r.slow = max(0,r.slow-1)
            r.d += (r.slow > 0 ? 0.75 : 2.02+Double(i)*0.14+Double(difficulty)*0.14) * min(1,Double(tick)/166)
            if let missile = bolt, r.d >= missile-11 && r.d <= missile+11 && abs(r.lane-boltU)<0.5 {
                r.slow = 165; bolt = nil; hits += 1
            }
            if before < r.d && d >= r.d && abs(u-r.lane)<0.2 && shield==0 { energy -= 9; speed *= 0.82 }
            others[i] = r
        }
        if let projectile = bolt { bolt = projectile-d > 550 ? nil : projectile+6.2 }
        score = Int(d/4) + hits * 200
        if energy<=0 || others.contains(where: { $0.d >= length && $0.d>d }) { outcome = .lost }
        else if d >= length { outcome = .won }
    }
    func project(_ ahead: Double, _ lane: Double) -> V17 {
        let k = 1/(1+max(-20,ahead)/143)
        let cx = 480 + curve(d + ahead*0.55)*220*(1-k) - u*104*k
        return V17(cx + lane*364*k,120+356*k)
    }
    func craft(_ c: Canvas, _ p: V17, _ s: Double, _ color: UInt32, _ plume: Bool) {
        func point(_ x: Double, _ y: Double) -> V17 { p.offset(x*s,y*s) }
        if plume { polygon(c,[point(-11,11),point(0,39),point(11,11)],0x7ef8fc) }
        polygon(c,[point(0,-34),point(29,19),point(8,10),point(0,16),point(-8,10),point(-29,19)],color)
        polygon(c,[point(0,-23),point(7,2),point(0,9),point(-7,2)],0x192d48)
        c.line(p.x-24*s,p.y+15*s,p.x-9*s,p.y-11*s,2*s,0xebf7ff)
        c.line(p.x+24*s,p.y+15*s,p.x+9*s,p.y-11*s,2*s,0xebf7ff)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x202744); c.circle(760,95,48,0xe789bb)
        for i in 0..<41 {
            let x = Double(i)*24, h = Double((i*17)%68)
            c.rect(x,175-h,20,h+220,0x354360); c.rect(x+5,181-h,2,10,0xa1b1d4)
        }
        c.rect(0,183,960,357,0x151c35)
        for band in (0..<80).reversed() {
            let near = Double(band)*17 - d.truncatingRemainder(dividingBy:17)
            let far = near+17
            let l = project(near,-1), r = project(near,1), l2 = project(far,-1), r2 = project(far,1)
            polygon(c,[l,r,r2,l2],(band + Int(d/17))%4==0 ? 0x334761 : 0x2b3c56)
            let w = 1.5+3/(1+Double(band)*0.16)
            c.line(l.x,l.y,l2.x,l2.y,w,0x49e4ec); c.line(r.x,r.y,r2.x,r2.y,w,0xec85ca)
        }
        let first = max(1,Int(d/165))
        for pad in (first...(first+7)).reversed() {
            let a = Double(pad*165)-d
            guard a > -18, pad != lastPad else { continue }
            let k = padLane(pad), color: UInt32 = pad.isMultiple(of:2) ? 0x29dce9 : 0xffca44
            polygon(c,[project(a,k-0.19),project(a,k+0.19),project(a+25,k+0.19),project(a+25,k-0.19)],color)
            let p = project(a+10,k); c.circle(p.x,p.y,max(1,3/(1+a/143)),0xffffff)
        }
        for (i,r) in others.enumerated().sorted(by: { $0.element.d > $1.element.d }) where r.d-d > -16 && r.d-d < 1500 {
            let a = r.d-d; craft(c,project(a,r.lane),1/(1+a/143),riderColors[i],r.slow==0)
        }
        if let b = bolt { let p = project(b-d,boltU); c.line(p.x,p.y,p.x,p.y+10,4,0xffad4c) }
        let p = project(0,u)
        if shield>0 { c.circle(p.x,p.y,37,0x75efe1,0.4) }
        craft(c,p,1.06,0xeff1dd,speed>0.5)
        let gear: String
        switch weapon { case .missile: gear="飞弹"; case .shield: gear="护盾"; case .charge: gear="加速"; case nil: gear="空" }
        top(c,"WIPEOUT  //  C\(difficulty)","排名 \(1+others.filter { $0.d>d }.count)/4     装备 \(gear)     能量 \(Int(max(0,energy)))%",0x5ce4e4)
        c.rect(30,494,145,23,0x223449); c.text("\(Int(speed*127)) KM/H",42,496,16,0x9df7f6)
        finish(c,outcome)
    }
}

private final class Sprint: P17Sound, ArcadeGame {
    var difficulty: Int, score = 0, outcome: Outcome = .playing
    var points: [V17] = [], p = V17(0,0), heading = 0.0, drift = 0.0, speed = 0.0
    var ticks = 0, lap = 0, gate = 1, parts = 0, slip = 0, oilCooldown = 0
    var picked: Set<Int> = [], ai = [0.0, 0.0]
    init(_ level: Int) { difficulty = max(1,min(3,level)); super.init(); reset() }
    var stateKey: String { "\(Int(p.x)),\(Int(p.y)),\(Int(heading*40)),\(Int(speed*100)),\(lap),\(gate),\(parts),\(slip)" }
    var courseWidth: Double { Double(53-difficulty*4) }
    var lapsRequired: Int { difficulty == 3 ? 3 : 2 }
    func reset() {
        points = (0..<160).map { index in
            let a = Double(index)*2*Double.pi/160
            let xr: Double, yr: Double
            switch difficulty {
            case 1: xr = 348; yr = 156-16*cos(2*a)
            case 2: xr = 330+30*sin(3*a); yr = 137+30*cos(3*a)
            default: xr = 313+44*sin(2*a); yr = 135+32*sin(3*a+0.7)
            }
            return V17(480+xr*cos(a),287+yr*sin(a))
        }
        p = points[0].offset(8,0); heading = atan2(points[1].y-points[0].y,points[1].x-points[0].x)
        drift = heading; speed = 0; ticks = 0; lap = 0; gate = 1; parts = 0; slip = 0; oilCooldown = 0
        picked.removeAll(); ai = [0.7,2.2]; outcome = .playing; score = 0
    }
    func sample(_ index: Double, lane: Double) -> (V17,Double) {
        let raw = Int(index), i = raw%160, j = (i+1)%160, t = index-Double(raw)
        let a = points[i], b = points[j], angle = atan2(b.y-a.y,b.x-a.x)
        return (V17(a.x+(b.x-a.x)*t-cos(angle + .pi/2)*lane,a.y+(b.y-a.y)*t-sin(angle + .pi/2)*lane),angle)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; slip = max(0,slip-1); oilCooldown = max(0,oilCooldown-1)
        let turning = side(input), gas = input.held.contains(.up), brake = input.held.contains(.down)
        let idx = points.indices.min { points[$0].distance(p)<points[$1].distance(p) } ?? 0
        if gas && speed == 0 && !brake { tone(131, 0.14, 0.13, 2) }
        let off = points[idx].distance(p)>courseWidth*0.87
        let cap = off ? 0.85 : 2.37 + Double(parts)*0.18
        speed = pin(speed+(gas ? 0.019 : -0.009)-(brake ? 0.05 : 0),0,cap)
        heading += turning*min(speed,1.0)*(slip>0 ? 0.032 : 0.041) + (slip>0 ? 0.016 : 0)
        let angleDiff = atan2(sin(heading-drift),cos(heading-drift))
        drift += angleDiff*(slip>0 ? 0.026 : 0.21)
        p = V17(pin(p.x+cos(drift)*speed,12,948),pin(p.y+sin(drift)*speed,56,526))
        let gateID = (gate%4)*40
        if abs(idx-gateID)<3 || (gateID==0 && idx>=158) {
            if points[gateID].distance(p)<courseWidth+12 {
                if gate==4 { lap += 1; gate = 1; picked.removeAll() }
                else { gate += 1 }
            }
        }
        for i in [21,66,113] where !picked.contains(i) {
            if p.distance(sample(Double(i),lane:i==66 ? -12 : 12).0)<22 {
                tone(782, 0.11, 0.12, 0); parts = min(5,parts+1); picked.insert(i)
            }
        }
        for i in [36,91,136].prefix(difficulty) {
            if speed > 0.65 && oilCooldown==0 && p.distance(sample(Double(i),lane:4).0)<21 { tone(186, 0.12, 0.13, 3); slip=49; oilCooldown=110 }
        }
        for i in ai.indices {
            let v = ai[i], j = Int(v)%160
            let seg = max(1,points[j].distance(points[(j+1)%160]))
            ai[i] += (1.18+Double(difficulty)*0.13+Double(i)*0.14)*min(1,Double(ticks)/95)/seg
        }
        score = lap*500 + (gate-1)*100 + parts*60
        if lap>=lapsRequired { outcome = .won }
        else if ai.contains(where: { $0 >= Double(lapsRequired*160) }) { outcome = .lost }
    }
    func car(_ c: Canvas, _ p: V17, _ angle: Double, _ color: UInt32) {
        let g = c.context
        g.saveGState(); g.translateBy(x:p.x,y:p.y); g.rotate(by:angle)
        c.rect(-10,-10,8,5,0x191c23); c.rect(-10,5,8,5,0x191c23)
        c.rect(5,-8,6,4,0x191c23); c.rect(5,4,6,4,0x191c23)
        polygon(c,[V17(14,0),V17(7,-4),V17(-10,-6),V17(-12,6),V17(7,4)],color)
        c.rect(-13,-9,3,18,color); c.circle(-1,0,4,0xe2e6dd); c.rect(0,-3,2,6,0x353f51)
        g.restoreGState()
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x457e5c)
        for i in 0..<75 { let x = Double((i*137)%960), y = Double((i*177)%500)+42; c.rect(x,y,3,2,0x80a66d) }
        for layer in 0..<3 {
            for i in points.indices {
                let a = points[i], b = points[(i+1)%160]
                let width = courseWidth*2 + Double(2-layer)*5
                let col: UInt32 = layer==0 ? 0xdbd2a3 : (layer==1 ? ((i/3).isMultiple(of:2) ? 0xeb7056 : 0xffe9ce) : 0x515668)
                c.line(a.x,a.y,b.x,b.y,width,col)
            }
        }
        let (start,tan) = sample(0,lane:0), g = c.context
        g.saveGState(); g.translateBy(x:start.x,y:start.y); g.rotate(by:tan)
        for col in 0..<2 { for row in 0..<10 {
            c.rect(Double(col*6-5),Double(row)*courseWidth/5-courseWidth,6,courseWidth/5,
                   (col+row).isMultiple(of:2) ? 0xf4eee1 : 0x292d38)
        } }
        g.restoreGState()
        for i in [18,60,101,141] {
            let (at,a) = sample(Double(i),lane:-courseWidth+10)
            g.saveGState(); g.translateBy(x:at.x,y:at.y); g.rotate(by:a)
            c.line(-5,-4,2,0,3,0xe7dca3); c.line(2,0,-5,4,3,0xe7dca3); g.restoreGState()
        }
        for i in [36,91,136].prefix(difficulty) {
            let (at,_) = sample(Double(i),lane:4)
            c.circle(at.x,at.y,12,0x24262e); c.circle(at.x+9,at.y-3,8,0x272936)
            c.line(at.x-5,at.y-4,at.x+4,at.y-6,2,0x6f6781)
        }
        for i in [21,66,113] where !picked.contains(i) {
            let (at,_) = sample(Double(i),lane:i==66 ? -12 : 12)
            c.circle(at.x,at.y,12,0xffda5b); c.line(at.x-4,at.y+6,at.x+5,at.y-5,4,0x3c4851)
            c.line(at.x+4,at.y-4,at.x+2,at.y-8,3,0x3c4851)
        }
        for (i,a) in ai.enumerated() {
            let (at,h) = sample(a,lane:i==0 ? -13 : 15)
            car(c,at,h,i==0 ? 0x81ede2 : 0xf5ba43)
        }
        car(c,p,heading,0xfc5f57)
        c.rect(407,260,145,48,0x285141); c.text("SPRINT  /  GP",424,271,18,0xe5dba0)
        top(c,"SUPER SPRINT  /  GP \(difficulty)","圈数 \(min(lap+1,lapsRequired))/\(lapsRequired)    检查点 \(gate)/4    扳手 ×\(parts)    \(Int(speed*58)) KM/H",0xffdd7c)
        finish(c,outcome)
    }
}
