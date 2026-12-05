import Foundation
import OldGamesArcadeCore

enum P17A {
    static let games: [Cartridge] = [
        Cartridge("pack17-01", "神庙逃亡", "Temple Run", "竞速与跑酷", "左右换道，↑或动作键跳，↓或副键滑铲。路口按箭头转弯。", make: { TempleTrail($0) }, demo: { tick in
            var edge: Set<Button> = []
            if tick == 8 { edge.insert(.right) }
            if tick == 88 { edge.insert(.up) }
            return InputFrame(pressed: edge)
        }),
        Cartridge("pack17-02", "滑雪大冒险", "Ski Safari", "竞速与跑酷", "动作键起跳，空中长按翻转，松手对坡着陆。接近动物即可骑乘，翻转加速甩掉雪崩。", make: { SnowRider($0) }, demo: { tick in
            InputFrame(held: (12...75).contains(tick) ? [.action] : [], pressed: tick == 12 ? [.action] : [])
        }),
        Cartridge("pack17-03", "涂鸦跳跃", "Doodle Jump", "竞速与跑酷", "左右移动，穿过屏幕边缘可绕到另一边。借助弹簧，踩实平台，登上旗台。", make: { GraphJumper($0) }, demo: { tick in
            InputFrame(held: tick < 36 ? [.right] : (tick < 61 ? [.left] : []))
        }),
        Cartridge("pack17-04", "山脊赛车", "Ridge Racer", "竞速与跑酷", "↑或动作键加速，左右转向，弯前按住副键并转向甩尾，出弯松键回正。倒计时内冲线。", make: { RidgeCircuit($0) }, demo: { tick in
            var held: Set<Button> = [.action]
            if (40...72).contains(tick) { held.insert(.right) }
            return InputFrame(held: held)
        })
    ]
}

private func bounded(_ value: Double, _ low: Double, _ high: Double) -> Double {
    max(low, min(high, value))
}

private func banner(_ c: Canvas, _ outcome: Outcome, _ win: String, _ loss: String) {
    guard outcome != .playing else { return }
    c.rect(282, 192, 396, 125, 0x081520, 0.93)
    c.rect(292, 202, 376, 2, outcome == .won ? 0xa3f593 : 0xff9872)
    c.text(outcome == .won ? win : loss, 325, 221, 31, 0xffffff)
    c.text("按 R 重新挑战", 325, 275, 16, 0xc9dbdd)
}

private func retry(_ i: InputFrame) -> Bool {
    !i.pressed.isDisjoint(with: [.action, .click])
}

private enum RelicKind { case coin, arch, root, gap, turn }
private struct Relic {
    let depth: Double
    let lane: Int
    let kind: RelicKind
}

private final class TempleTrail: P17Sound, ArcadeGame {
    let level: Int
    var score = 0, outcome = Outcome.playing
    var lane = 0, jump = 0, slide = 0, coins = 0, guardHearts = 2, hitFlash = 0
    var laneArt = 0.0, distance = 0.0, course = [Relic]()
    var next = 0, turnChoice = 0
    var stateKey: String { "\(lane)/\(Int(distance))/\(jump)/\(slide)/\(coins)/\(next)/\(guardHearts)/\(turnChoice)" }

    init(_ level: Int) {
        self.level = min(3, max(level, 1))
        super.init()
        reset()
    }
    func reset() {
        score = 0; outcome = .playing; lane = 0; laneArt = 0; distance = 0
        jump = 0; slide = 0; coins = 0; guardHearts = 2; hitFlash = 0
        next = 0; turnChoice = 0; course.removeAll(keepingCapacity: true)
        for n in 0..<(18 + 4 * level) {
            let base = Double(n) * (96 - Double(level) * 4) + 55
            let preferred = (n * 5 + level + 1) % 3 - 1
            course.append(Relic(depth: base, lane: preferred, kind: .coin))
            if n % 5 == 4 {
                course.append(Relic(depth: base + 39, lane: (n / 5 + level) % 2 == 1 ? -1 : 1, kind: .turn))
            } else {
                let kind: RelicKind = n % 3 == 0 ? .root : (n % 3 == 1 ? .arch : .gap)
                course.append(Relic(depth: base + 39, lane: n % 4 == 3 ? 2 : preferred, kind: kind))
            }
        }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if retry(i) { reset() }; return }
        let dir = (i.pressed.contains(.right) ? 1 : 0) - (i.pressed.contains(.left) ? 1 : 0)
        if dir != 0 {
            let ahead = course.dropFirst(next).prefix(2)
            if ahead.contains(where: { $0.kind == .turn && $0.depth - distance < 28 }) { turnChoice = dir }
            else { lane = max(-1, min(1, lane + dir)) }
        }
        jump = max(0, jump - 1); slide = max(0, slide - 1); hitFlash = max(0, hitFlash - 1)
        if jump + slide == 0 {
            if !i.pressed.isDisjoint(with: [.up, .action, .click]) { jump = 68; tone(344,0.07,0.11,1) }
            else if !i.pressed.isDisjoint(with: [.down, .alt]) { slide = 70; tone(147,0.07,0.10,2) }
        }
        distance += 0.45 + Double(level) * 0.075 + min(0.16, distance / 10000)
        laneArt += (Double(lane) - laneArt) * 0.16
        while next < course.count, course[next].depth <= distance {
            let item = course[next]
            var failed = false
            switch item.kind {
            case .coin:
                if item.lane == lane { coins += 1; tone(846,0.08,0.15,1) }
            case .turn:
                failed = turnChoice != item.lane
                turnChoice = 0
            case .arch:
                failed = (item.lane == lane || item.lane == 2) && slide == 0
            case .root, .gap:
                failed = (item.lane == lane || item.lane == 2) && !(6...62).contains(jump)
            }
            next += 1
            if failed { guardHearts -= 1; hitFlash = 45; tone(92,0.18,0.16,2) }
            if guardHearts <= 0 { outcome = .lost; break }
        }
        score = Int(distance) + coins * 50
        if next >= course.count, outcome == .playing { outcome = .won }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x24483d)
        c.circle(490,88,43,0xffd480)
        for n in 0..<36 {
            let x = Double(n * 83 % 990)
            let y = Double(n * 37 % 90)
            c.rect(x, y, 14, 215, 0x23483d)
            c.circle(x,y,Double(30 + n % 16),0x315c46)
            c.circle(x + 32,y + 55,24,0x406b4a)
        }
        for row in 0..<60 {
            let t = Double(row) / 59
            let width = 24 + t * 340
            let y = 135 + 405 * t
            c.rect(480-width-10,y,2*width+20,8,0x76915f)
            c.rect(480-width,y,2*width,8,(Int(distance * 0.10 + 12 / (0.2+t)) % 2 == 0) ? 0xa88c59 : 0xb99a63)
        }
        for dir in [-1.0, 1.0] {
            c.line(480+dir*8,137,480+dir*120,540,2,0x785f43)
            for s in 0..<7 {
                let t = (Double(s) + (distance / 62).truncatingRemainder(dividingBy: 1)) / 7
                let y = 132 + 415*t*t
                let x = 480 + dir*(40+340*t*t)
                c.rect(x-8*t,y-64*t,16*t,64*t,0x496347)
                c.rect(x-14*t,y-69*t,28*t,9*t,0x91a36c)
            }
        }
        for item in course.dropFirst(next).prefix(12).reversed() {
            let d = item.depth - distance
            guard d < 420 else { continue }
            let p = 1 / (1 + d / 64)
            let y = 112 + 363*p
            let x = 480 + Double(item.lane == 2 || item.kind == .turn ? 0 : item.lane)*184*p
            let w = (item.lane == 2 ? 510.0 : 134.0)*p
            switch item.kind {
            case .coin:
                c.circle(x,y-34*p,15*p,0x8f5930); c.circle(x,y-36*p,13*p,0xffcf50); c.circle(x-2*p,y-39*p,6*p,0xffec98)
            case .root:
                c.line(x-w/2,y-7*p,x+w/2,y-11*p,20*p,0x754427)
                c.line(x-8*p,y-9*p,x+10*p,y-30*p,8*p,0x754427)
            case .gap:
                c.rect(x-w/2,y-7*p,w,19*p,0x282c28)
            case .arch:
                c.rect(x-w/2,y-55*p,9*p,55*p,0x485c4a); c.rect(x+w/2-9*p,y-55*p,9*p,55*p,0x485c4a)
                c.rect(x-w/2,y-63*p,w,23*p,0x68825c)
            case .turn:
                c.rect(x-66*p,y-71*p,132*p,52*p,0x364a3c)
                c.text(item.lane < 0 ? "◀" : "▶",x-21*p,y-71*p,44*p,0xffda66)
            }
        }
        let x = 480+laneArt*184, leap = sin(Double(jump) / 68 * .pi)*95
        let y = 470 - leap - (slide > 0 ? 15 : 46)
        c.rect(x-16,471,32,5,0x513e31,0.6)
        c.line(x-6,y+16,x-11,y+34,8,0x403c38); c.line(x+6,y+16,x+14,y+28,8,0x403c38)
        c.rect(x-13,y-4,26,25,0xbb6741); c.line(x-12,y+2,x-22,y+13,7,0xe4b17e)
        c.circle(x,y-13,11,0xffc797); c.rect(x-16,y-24,32,5,0x663e29)
        if hitFlash > 0 { c.rect(0,0,960,540,0xe66f4d,0.10) }
        c.rect(0,0,960,55,0x172c29,0.92)
        c.text("神 庙 逃 亡",28,13,23,0xffd58a)
        c.text("遗迹 \(level)   ◆ \(coins)   护符 \(guardHearts)   \(Int(distance)) m",469,16,18,0xf6e8bd)
        if let junction = course.dropFirst(next).prefix(2).first(where: { $0.kind == .turn && $0.depth-distance < 28 }) {
            c.text(junction.lane < 0 ? "◀ 左转" : "右转 ▶",430,72,24,0xffe684)
        }
        banner(c,outcome,"穿越遗迹","护符已耗尽")
    }
}

private final class SnowRider: P17Sound, ArcadeGame {
    let level: Int
    var outcome = Outcome.playing, score = 0
    var x = 0.0, y = 0.0, vy = 0.0, speed = 2.4, spin = 0.0, danger = 0.0
    var ground = true, mount = 0, flips = 0, gate = 0, invincible = 0, spinAge = 0
    var stateKey: String { "\(Int(x))/\(Int(y))/\(Int(spin * 10))/\(ground)/\(mount)/\(flips)/\(gate)/\(Int(danger))" }
    init(_ level: Int) { self.level = min(3,max(level,1)); super.init(); reset() }
    func slope(_ wx: Double) -> Double {
        let p = Double(level)
        return 355 + sin(wx / (157 - 13*p))*(34+6*p) + cos(wx / 76 + p)*16
    }
    func reset() {
        x = 0; y = slope(0); vy = 0; speed = 2.4; spin = 0; danger = 120
        mount = 0; flips = 0; gate = 0; invincible = 0; ground = true; spinAge = 0
        outcome = .playing; score = 0
    }
    func mark(_ n: Int) -> Double { Double(n)*330 + 230 + 48*sin(Double(n+level)*1.9) }
    func animal(_ n: Int) -> Bool { (n + level) % 3 == 1 }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if retry(i) { reset() }; return }
        let jump: Set<Button> = [.action,.up,.click]
        let tilt = slope(x+1) - slope(x)
        var goal = 2.42 + tilt*0.72 + Double(mount)*0.34
        if invincible > 0 { invincible -= 1 }
        if ground {
            vy = 0
            if !jump.isDisjoint(with:i.pressed) {
                ground = false; spinAge = 0; tone(588,0.06,0.1,1); vy = -6.4 + tilt*0.75 - Double(mount)*0.45
                spin = 0
            }
        } else {
            spinAge += 1
            if !jump.isDisjoint(with:i.held), spinAge > 4 { spin += 0.110 }
            if mount == 2 { goal += 0.32 }
            vy += mount == 2 ? 0.129 : 0.145
        }
        speed += (goal-speed)*0.009
        x += max(0.7,speed)
        if ground { y = slope(x) }
        else {
            y += vy
            if y >= slope(x), vy > 0 {
                y = slope(x); ground = true
                let angle = atan2(sin(spin),cos(spin))
                if abs(angle - atan(tilt)) > 0.94 { crash() }
                else {
                    let count = Int((spin + 0.92)/(Double.pi*2))
                    flips += count
                    if count > 0 { tone(784,0.12,0.13,1) }
                    speed += Double(count)*1.15
                    danger = min(200,danger+Double(count)*30)
                }
                spin = 0
            }
        }
        if mark(gate) <= x {
            if animal(gate) {
                if slope(x)-y < 77 { mount = 1 + (gate/3)%2; speed += 0.55; tone(494,0.11,0.12,0) }
            } else if slope(x)-y < 21, invincible == 0 { crash() }
            gate += 1
        }
        danger = min(200,danger + (speed - (2.35 + Double(level)*0.07))*0.32)
        score = Int(x/6) + 150*flips
        if danger <= 0 { outcome = .lost }
        else if x >= Double(3300 + 900*level) { outcome = .won }
    }
    func crash() {
        if invincible > 0 { return }
        if mount > 0 { mount = 0; danger -= 18 } else { danger -= 47 }
        speed = 0.95; invincible = 80; tone(126,0.12,0.13,2)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xa9dcee); c.circle(760,103,43,0xffe7ae)
        for n in -1..<10 {
            let px = Double(n)*136 - (x*0.12).truncatingRemainder(dividingBy:136)
            let peak = 120 + Double(abs((n+31)%3))*25
            for s in 0..<28 {
                let dy = Double(s)*7
                c.rect(px-dy*0.72,peak+dy,dy*1.45+2,8,s < 7 ? 0xf2f6e9 : 0x86b2c7)
            }
        }
        for n in 0..<18 {
            let wx = floor((x-300)/85)*85 + Double(n)*85
            let px = wx-x+270, py = slope(wx)-18
            c.rect(px-2,py-45,5,47,0x4f6872)
            for k in 0..<6 {
                c.rect(px-Double(k)*3,py-65+Double(k)*8,Double(k)*6+2,10,0x396e79)
            }
        }
        for col in stride(from:0,to:960,by:6) {
            let a = Double(col), h = slope(x+a-270)
            c.rect(a,h,6,540-h,0xd9edf1); c.rect(a,h,6,9,0xfffcf1)
            c.rect(a,h+15,6,2,0xb8d9e3)
        }
        for n in max(0,gate-1)..<(gate+4) {
            let wx = mark(n), px = wx-x+270, py = slope(wx)
            if n < gate, animal(n) { continue }
            if animal(n) {
                let penguin = (n/3)%2 == 0
                let coat: UInt32 = penguin ? 0x475869 : 0x897265
                c.circle(px,py-14,16,coat); c.circle(px+12,py-25,9,coat)
                if !penguin { c.line(px-7,py-16,px-27,py-29+4*sin(x/18),6,coat) }
                c.circle(px+2,py-14,9,0xf7eddb); c.line(px+19,py-25,px+24,py-24,4,0xe59f54)
            } else {
                c.circle(px,py-4,17,0x576775); c.circle(px-9,py-2,10,0x627383)
                c.rect(px-11,py-20,17,5,0xf7faf4)
            }
        }
        let cloud = 239 - danger
        for n in 0..<9 {
            let j = Double(n)
            c.circle(cloud-30+j*2,280+j*28,43+6*sin(j+x/33),0xc4d9e2)
            c.circle(cloud-55,267+j*29,39,0xf0f5f2)
        }
        let angle = ground ? atan(slope(x+1)-slope(x)) : spin
        func point(_ u: Double, _ v: Double) -> (Double,Double) {
            (270+u*cos(angle)-v*sin(angle),y-18+u*sin(angle)+v*cos(angle))
        }
        func stroke(_ a: Double,_ b: Double,_ d: Double,_ e: Double,_ w: Double,_ ink: UInt32) {
            let p = point(a,b), q = point(d,e); c.line(p.0,p.1,q.0,q.1,w,ink)
        }
        if mount > 0 {
            let p = point(0,9), q = point(16,1)
            c.circle(p.0,p.1,14,mount == 1 ? 0x36495a : 0x8d7465)
            c.circle(q.0,q.1,8,mount == 1 ? 0x36495a : 0x8d7465)
        }
        stroke(-19,17,19,17,4,0xbc5639); stroke(19,17,23,12,4,0xbc5639)
        stroke(-3,11,6,6,5,0x304455); stroke(6,6,-2,-5,7,0x3d5265)
        stroke(-2,-5,4,-16,10,0xea7049)
        let head = point(6,-22); c.circle(head.0,head.1,7,0xf4c399)
        stroke(1,-27,10,-27,5,0xd86e4b); stroke(1,-16,-15,-18,4,0xf1b347)
        c.rect(0,0,960,49,0x253f59,0.89)
        c.text("滑 雪 大 冒 险",22,9,22,0xfff1d7)
        c.text("山脉 \(level)    \(Int(x/6)) m    翻转 \(flips)    \(mount == 0 ? "双板" : mount == 1 ? "企鹅" : "雪鹰")",446,13,17,0xf1f7f7)
        c.text("雪崩距离",22,58,13,0x253d54); c.rect(23,79,105,5,0x658595); c.rect(23,79,max(0,danger)*0.525,5,0xc5744a)
        banner(c,outcome,"抵达山谷木屋","被雪崩追上")
    }
}

private final class GraphJumper: P17Sound, ArcadeGame {
    struct Ledge {
        var x, h, width: Double
        let motion, spring, fragile: Bool
        var broken = false
    }
    let level: Int
    let pageWidth = 580.0
    var score = 0, outcome = Outcome.playing
    var x = 290.0, h = 0.0, vx = 0.0, vy = 0.0, scroll = 0.0
    var tick = 0, bounced = 0, facing = 1, lastLedge = 0
    var platforms = [Ledge]()
    var stateKey: String { "\(Int(x))/\(Int(h))/\(Int(vx*10))/\(lastLedge)/\(bounced)/\(platforms.filter(\.broken).count)" }
    init(_ level: Int) { self.level = min(3,max(level,1)); super.init(); reset() }
    func reset() {
        x = 290; h = 0; vx = 0; vy = 6.2; scroll = 0; score = 0; tick = 0; bounced = 0; facing = 1; lastLedge = 0
        outcome = .playing
        platforms = [Ledge(x:290,h:0,width:100,motion:false,spring:false,fragile:false)]
        var sx = 290.0, sh = 0.0
        for n in 1...(21+4*level) {
            let dir = (n/3+level)%2 == 0 ? -1.0 : 1.0
            sx = wrapped(sx + dir*(58+Double((n*13+level*19)%49)))
            sh += 61+Double((n*11+level*7)%19)
            if n%4 == 0 {
                platforms.append(Ledge(x:wrapped(sx-dir*134),h:sh-28,width:69,motion:false,spring:false,fragile:true))
            }
            platforms.append(Ledge(x:sx,h:sh,width:Double(94-level*8),motion:(n+level)%4==0,spring:n%7==3,fragile:false))
        }
    }
    func wrapped(_ a: Double) -> Double {
        let v = a.truncatingRemainder(dividingBy:pageWidth)
        return v < 0 ? v+pageWidth : v
    }
    func position(_ platform: Ledge) -> Double {
        wrapped(platform.x + (platform.motion ? sin(Double(tick)*0.025+platform.h*0.07)*26 : 0))
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if retry(i) { reset() }; return }
        tick += 1
        var direction = (i.held.contains(.right) ? 1.0 : 0.0) - (i.held.contains(.left) ? 1.0 : 0.0)
        if i.held.contains(.click), i.x.isFinite { direction = bounded((i.x-(x+190))/60,-1,1) }
        if direction != 0 { facing = direction < 0 ? -1 : 1 }
        vx = bounded(vx*0.875+direction*0.58,-4.5,4.5)
        x = wrapped(x+vx)
        let prev = h
        h += vy; vy -= 0.155
        if vy < 0 {
            for k in platforms.indices.reversed() {
                let p = platforms[k]
                guard !p.broken, prev >= p.h, h <= p.h else { continue }
                let dx = abs(x-position(p))
                guard min(dx,pageWidth-dx) < p.width/2+10 else { continue }
                if p.fragile { platforms[k].broken = true; tone(106,0.08,0.13,2); continue }
                bounced += 1; lastLedge = k; h = p.h; vy = p.spring ? 8.05 : 6.35
                tone(p.spring ? 720 : 408,0.07,0.12,1)
                if k == platforms.count-1 { outcome = .won }
                break
            }
        }
        score = max(score,Int(h))
        scroll = max(scroll,h-225)
        if h < scroll-110 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x355168)
        c.rect(178,0,604,540,0x829491); c.rect(187,0,586,540,0xfff7d9)
        for n in 0..<30 {
            let a = 190+Double(20*n)
            c.line(a,0,a,540,0.7,0xc2d9cc)
            let b = Double(n*20)+(scroll.truncatingRemainder(dividingBy:20))
            c.line(187,b,773,b,0.7,0xbbd6cb)
        }
        c.line(208,0,208,540,2,0xe6b5a6)
        for (n,p) in platforms.enumerated() where !p.broken {
            let y = 455-p.h+scroll
            guard y >= -30, y < 560 else { continue }
            let px = position(p)
            for offset in [-pageWidth,0,pageWidth] {
                let l = max(190,190+px+offset-p.width/2), r = min(770,190+px+offset+p.width/2)
                guard r>l else { continue }
                c.rect(l,y,r-l,10,0x374d48)
                c.rect(l+2,y+1,max(0,r-l-4),5,p.fragile ? 0xc28859 : p.motion ? 0x5ea9c6 : 0x8fc151)
                if r-l > 18, p.fragile {
                    c.line(l+10,y,l+7,y+4,2,0x755b4d); c.line(l+7,y+4,l+12,y+9,2,0x755b4d)
                }
            }
            if p.spring {
                let bx = 190+px
                for k in 0..<3 { let a = y-Double(k)*4; c.line(bx-8,a,bx+8,a-3,2,0x5d6e69) }
            }
            if n == platforms.count-1 {
                c.line(px+190,y,px+190,y-38,3,0x3a594a); c.rect(px+190,y-38,22,12,0xd46d4e)
            }
        }
        let a = 190+x, b = 455-h+scroll, f = Double(facing)
        c.line(a-9,b-6,a-13,b-1,5,0x495337); c.line(a+7,b-6,a+12,b-1,5,0x495337)
        c.circle(a,b-20,18,0x465634); c.circle(a,b-21,15,0xb8d379)
        c.line(a+9*f,b-21,a+26*f,b-23,8,0x465634)
        c.line(a+9*f,b-21,a+24*f,b-23,4,0xd1db8b)
        c.circle(a+8*f,b-29,3.5,0x324338)
        c.rect(a-13,b-12,26,5,0x859f5a); c.line(a-11,b-8,a+10,b-8,2,0x6d8554)
        c.text("涂 鸦",30,89,28,0xffe8bc); c.text("跳 跃",30,124,28,0xffe8bc)
        c.text("笔记本 0\(level)",29,203,17,0xcee0d8); c.text("高度",29,274,15,0xa7cbbd)
        c.text("\(score)",27,299,30,0xf7edcc); c.text("目标旗台",803,104,17,0xe2ead7)
        c.text("\(Int(platforms.last?.h ?? 0))",803,134,24,0xf7edcc)
        c.text("蓝 · 移动",803,267,16,0x99cfeb); c.text("棕 · 易碎",803,300,16,0xe7bc97)
        banner(c,outcome,"登上旗台","跌出笔记本")
    }
}

private final class RidgeCircuit: P17Sound, ArcadeGame {
    let level: Int
    var score = 0, outcome = Outcome.playing
    var distance = 0.0, speed = 0.0, side = 0.0, steer = 0.0, yaw = 0.0
    var drift = false, chain = 0, bonus = 0, ticks = 0, limit = 0, checkpoint = 1
    var rivals = [Double](), struck = 0
    var stateKey: String { "\(Int(distance))/\(Int(side*100))/\(Int(speed*100))/\(drift)/\(chain)/\(bonus)/\(checkpoint)/\(struck)" }
    var finish: Double { Double(4200+900*level) }
    init(_ level: Int) { self.level = min(3,max(level,1)); super.init(); reset() }
    func reset() {
        distance=0; speed=0; side=0; steer=0; yaw=0; drift=false; chain=0
        bonus=0; ticks=0; checkpoint=1; score=0; struck=0; outcome = .playing
        limit = 120*(17-level)
        rivals = (0..<(4+level)).map { Double($0*330 + 200) }
    }
    func curve(_ s: Double) -> Double {
        let length = Double(430-30*level)
        let index = Int(s/length)
        let phase = (s/length).truncatingRemainder(dividingBy:1)
        let turns = [0.0,1.0,-0.76,0.40,-1.0,0.88,-0.38,0.0]
        let coefficient = turns[(index+level-1)%turns.count]
        return coefficient * sin(phase * .pi) * (0.8 + Double(level)*0.09)
    }
    func rivalSide(_ n: Int) -> Double {
        0.66*sin(Double(n)*2.35+Double(ticks)*0.002)
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if retry(i) { reset() }; return }
        ticks += 1
        let road = curve(distance)
        let input = (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
        let gas = !i.held.isDisjoint(with: [.up,.action,.click])
        let hand = i.held.contains(.alt) || i.held.contains(.secondary)
        let brake = i.held.contains(.down)
        steer += (input-steer)*0.078
        let aligned = steer*road > 0.12
        let nextDrift = hand && abs(steer) > 0.32 && speed > 1.25
        if !drift && nextDrift { tone(202,0.16,0.12,2) }
        if drift && !nextDrift {
            if chain >= 22 && abs(side)<0.90 {
                speed += min(0.5,Double(chain)*0.004); bonus += chain*2
            }
            chain = 0
        }
        drift = nextDrift
        if drift && aligned && abs(side)<0.92 { chain = min(160,chain+1) }
        yaw += ((drift ? steer*1.1 : steer*0.30)-yaw)*0.065
        let slide = road * speed * speed * (drift && aligned ? 0.00055 : 0.0016)
        side += steer*(0.003+0.0047*speed) - slide
        if abs(side)>1.23 { side = bounded(side,-1.23,1.23); speed *= 0.982; chain=0 }
        let rough = abs(side)>1
        let maxSpeed: Double = rough ? 1.35 : (drift ? 3.15 : 3.65)
        if brake { speed -= 0.029 }
        else if gas { speed += 0.016 * max(0,1-speed/4.0) }
        else { speed -= 0.006 }
        if rough || drift { speed -= speed>maxSpeed ? 0.022 : 0.002 }
        speed = bounded(speed,0,3.9)
        let old = distance
        distance += speed
        struck = max(0,struck-1)
        for n in rivals.indices {
            let p = rivals[n]
            rivals[n] += 1.09+0.12*Double(n%3)
            if old <= p && distance >= rivals[n] && abs(side-rivalSide(n))<0.24 && struck == 0 {
                speed *= 0.52; side = bounded(side+(side<rivalSide(n) ? -0.18 : 0.18),-1.23,1.23)
                chain=0; struck=80; tone(102,0.16,0.14,2)
            }
        }
        if checkpoint < 3, distance >= finish*Double(checkpoint)/3 {
            checkpoint += 1; limit += 120*(10-level); bonus += 200; tone(690,0.12,0.13,0)
        }
        score = Int(distance/3)+bonus
        if distance >= finish { outcome = .won }
        else if ticks >= limit { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        let sky: UInt32 = level==1 ? 0x7faab7 : level==2 ? 0xcf8c7e : 0x434d76
        c.rect(0,0,960,540,sky)
        c.circle(730,90,35,0xffdaad)
        for n in 0..<35 {
            let a = Double(n)*30
            let k = sin(Double(n)*0.34+distance*0.0003)
            c.rect(a,116+k*23,31,98,0x677c85)
            c.rect(a+4,139+k*12,28,68,0x475a67)
        }
        func roadX(_ p: Double) -> Double {
            let near = curve(distance+70), far = curve(distance+440)
            let bend = max(0, 1-p/0.76)
            return 480-side*(9+383*p) + (near*75+far*124)*bend*bend
        }
        for n in 0..<90 {
            let t = Double(n)/89, p = t*t
            let y = 169+371*p
            let w = 9+383*p, center = roadX(p)
            let pattern = Int(distance/26+13/(0.14+t))%2 == 0
            c.rect(0,y,960,11,pattern ? 0x587458 : 0x647f61)
            c.rect(center-w-7*p,y,w*2+14*p,11,pattern ? 0xe06554 : 0xffe1be)
            c.rect(center-w,y,w*2,11,pattern ? 0x4b4b51 : 0x505055)
            if pattern {
                c.rect(center-w*0.33,y,1+4*p,11,0xece2c7)
                c.rect(center+w*0.33,y,1+4*p,11,0xece2c7)
            }
        }
        for j in 0..<7 {
            let p = (Double(j)+(distance/73).truncatingRemainder(dividingBy:1))/7
            let t = p*p, x = roadX(t), y = 169+371*t
            for s in [-1.0,1.0] {
                let post = x+s*(14+t*414)
                c.rect(post-3*t,y-48*t,6*t+1,48*t,0xe6d8ba)
                c.rect(post-8*t,y-54*t,16*t+1,10*t,0xe99d54)
            }
        }
        for n in rivals.indices.reversed() {
            let ahead = rivals[n]-distance
            guard ahead >= 0, ahead < 640 else { continue }
            let t = 1/(1+ahead/79)
            let depth = 0.76*t
            let cx = roadX(depth)+rivalSide(n)*(9+383*depth)
            let py = 169+371*depth
            c.rect(cx-47*t,py-21*t,94*t,28*t,0x446789)
            c.rect(cx-30*t,py-35*t,60*t,19*t,0x9ac1ca)
            c.rect(cx-39*t,py-11*t,15*t,6*t,0xffb575)
            c.rect(cx+24*t,py-11*t,15*t,6*t,0xffb575)
        }
        let bx = 480.0, shift = yaw*27
        if drift {
            for k in 0..<8 {
                let z=Double(k)
                c.circle(bx-47-z*3,467+z*8,7+z*2,0xffebce,0.28)
                c.circle(bx+47+z*3,467+z*8,6+z*2,0xffebce,0.24)
            }
        }
        c.rect(bx-64,451,25,22,0x24262c); c.rect(bx+39,451,25,22,0x24262c)
        c.rect(bx-49+shift,395,98,34,0xb7493d); c.rect(bx-39+shift,399,78,20,0x384e60)
        c.rect(bx-69+shift*0.45,420,138,36,0xde6349); c.rect(bx-67,451,134,12,0x804039)
        c.rect(bx-49,433,98,8,0x6e403a); c.rect(bx-58,434,22,8,0xffbc80)
        c.rect(bx+36,434,22,8,0xffbc80); c.rect(bx-13,446,26,8,0xe8ddbd)
        c.rect(bx-57,416,114,5,0x392f35)
        if struck > 48 { c.rect(0,0,960,540,0xf68666,0.12) }
        c.rect(0,0,960,56,0x252b39,0.95)
        c.text("山 脊 赛 车",24,12,24,0xffd9a4)
        c.text("赛段 \(level)   CP \(checkpoint)/3   \(max(0,(limit-ticks)/120)) 秒",295,16,18,0xf9e8cf)
        c.text("\(Int(speed*68)) km/h",783,13,23,0xffd9a4)
        c.rect(24,65,240,5,0x47545f); c.rect(24,65,min(240,distance/finish*240),5,0xf1be7c)
        let nextTurn = curve(distance+160)
        if abs(nextTurn)>0.35 { c.text(nextTurn < 0 ? "◀ 弯道" : "弯道 ▶",432,84,21,0xffedc4) }
        if drift { c.text("DRIFT   \(chain)",50,474,23,0xffd089) }
        banner(c,outcome,"山脊冲线","赛段超时")
    }
}
