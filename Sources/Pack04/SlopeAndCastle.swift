import Foundation
import OldGamesArcadeCore

enum SlopeAndCastle {
    static let games: [Cartridge] = [
        Cartridge("pack04-04","刺猬索尼克","Sonic the Hedgehog","平台冒险","左右加速，向下翻滚，动作或上跳。积攒速度冲过回环，拾环抵伤，跑到终点路牌。",make:{ LoopCoast($0) },demo:{ t in
            InputFrame(held: t < 60 ? [.right] : [.right,.down], pressed: t == 34 ? [.action] : [])
        }),
        Cartridge("pack04-05","波斯王子","Prince of Persia","平台冒险","左右助跑，动作起跳。落差边缘会自动挂住，按上攀起，按下松手；踩黄铜踏板限时过闸。",make:{ PalaceEscape($0) },demo:{ t in
            InputFrame(held:[.right],pressed:t == 46 ? [.action] : [])
        }),
        Cartridge("pack04-06","魔界村","Ghosts 'n Goblins","平台冒险","左右行走，上跳起后方向锁定，动作投枪，下蹲低射。盔甲挡一次伤害；进入紫色界线内破开封印。",make:{ MoonCrypt($0) },demo:{ t in
            InputFrame(held:[.right,.action],pressed:t == 55 ? [.up] : [])
        }),
        Cartridge("pack04-07","彩虹岛","Rainbow Islands","平台冒险","左右移动，上跳，动作搭彩虹。走上弧顶再搭下一道；跳撞彩虹能击落敌虫。抢在潮水前到达星门。",make:{ RainbowAscent($0) },demo:{ t in
            InputFrame(held:t < 73 ? [.right] : [.left], pressed:t == 9 || t == 80 ? [.action] : (t == 53 ? [.up] : []))
        })
    ]
}

private func scLevel(_ level: Int) -> Int { max(1,min(3,level)) }
private func scLimit(_ number: Double, _ lower: Double, _ upper: Double) -> Double { max(lower,min(upper,number)) }
private func scDir(_ input: InputFrame) -> Double {
    (input.held.contains(.right) ? 1.0 : 0.0) - (input.held.contains(.left) ? 1.0 : 0.0)
}
private func scHud(_ c: Canvas, _ title: String, _ stats: String, _ color: UInt32, _ outcome: Outcome) {
    c.rect(0,0,960,48,0x101625,0.95)
    c.rect(0,45,960,3,color)
    c.text(title,20,9,21,0xffffff)
    c.text(stats,390,10,19,color)
    if outcome != .playing {
        c.rect(272,207,416,98,0x101625,0.94)
        c.rect(272,207,416,4,color)
        c.text(outcome == .won ? "挑战完成   CLEAR" : "挑战结束   GAME OVER",332,232,28,color)
    }
}

private protocol CoastAudio: ArcadeAudioSource {
    var pendingAudio: [ArcadeTone] { get set }
}

extension CoastAudio {
    func cue(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        guard pendingAudio.count < 12 else { return }
        pendingAudio.append(ArcadeTone(frequency, duration, volume, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let events = pendingAudio
        pendingAudio.removeAll(keepingCapacity: true)
        return events
    }
}

private final class LoopCoast: ArcadeGame, CoastAudio {
    var pendingAudio: [ArcadeTone] = []
    let level: Int
    let goal: Double
    let loopX: Double
    let radius: Double
    var x = 55.0, y = 0.0, speed = 0.0, rise = 0.0
    var grounded = true, rolling = false, loopDone = false
    var angle: Double? = nil
    var ringCount = 0, guardTicks = 0, tick = 0
    var score = 0, outcome: Outcome = .playing
    var jewels: [(x:Double,y:Double)] = []
    var robots: [Double] = []
    var sparks: [(x:Double,y:Double,vx:Double,vy:Double,age:Int)] = []
    init(_ raw: Int) {
        level = scLevel(raw)
        goal = 1950 + Double(level)*360
        loopX = 790 + Double(level)*110
        radius = 58 + Double(level)*7
        y = ground(x)
        for i in 0..<(17 + level*4) {
            let rx = 103 + Double(i)*91
            jewels.append((rx,ground(rx) - (i % 6 == 3 ? 52 : 24)))
        }
        robots = [527,loopX+257,goal-216]
        if level > 1 { robots.append(goal-520) }
    }
    func ground(_ u: Double) -> Double {
        if abs(u-loopX) < 88 { return 389 }
        let blend = min(1,max(0,(abs(u-loopX)-88)/100))
        return 389 + blend*(24*sin(u/99)+Double(level)*7*sin(u/53))
    }
    var stateKey: String { "\(Int(x))|\(Int(y))|\(Int(speed*10))|\(ringCount)|\(loopDone)|\(robots.count)|\(outcome.rawValue)" }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        guardTicks = max(0,guardTicks-1)
        for i in sparks.indices {
            sparks[i].x += sparks[i].vx
            sparks[i].y += sparks[i].vy
            sparks[i].vy += 0.095
            sparks[i].age += 1
        }
        sparks.removeAll { $0.age > 80 }
        if let a = angle {
            let next = a + max(3.6,abs(speed))/radius
            x = loopX + radius*sin(next)
            y = 389 - radius*(1-cos(next))
            angle = next
            if next >= 2*Double.pi {
                angle = nil
                loopDone = true
                grounded = true
                x = loopX+4
                y = ground(x)
                score += 250
                cue(988,0.14,0.15,1)
            }
        } else {
            let dir = scDir(input)
            rolling = input.held.contains(.down) && abs(speed) > 1.2
            speed += dir*(rolling ? 0.052 : 0.087)
            if grounded { speed += (ground(x+2)-ground(x-2))*0.054*(rolling ? 1.9 : 1.0) }
            speed *= dir == 0 && !rolling ? 0.97 : 0.996
            speed = scLimit(speed,-7.4,7.4)
            let oldX = x
            x = scLimit(x+speed,20,goal+40)
            if grounded && (input.pressed.contains(.up) || input.pressed.contains(.action)) { grounded = false; rise = -5.8 }
            if !grounded {
                rise += 0.14
                y += rise
                if y >= ground(x) { grounded = true; rise = 0; y = ground(x) }
            } else { y = ground(x) }
            if !loopDone && oldX < loopX && x >= loopX && grounded {
                if speed >= 3.6 { angle = 0; rolling = true }
                else { x = loopX-2; speed = -3.2 }
            }
            if !loopDone && x > loopX && angle == nil {
                x = loopX-2; speed = -2.6
            }
        }
        let collected = jewels.count
        jewels.removeAll { hypot($0.x-x,$0.y-(y-14)) < 27 }
        if collected > jewels.count { cue(ringCount.isMultiple(of: 2) ? 1320 : 1661,0.09,0.14,1) }
        ringCount += collected-jewels.count
        score += (collected-jewels.count)*10
        if let hit = robots.firstIndex(where:{ abs($0-x)<22 && abs(ground($0)-y)<33 }) {
            if rolling || !grounded { robots.remove(at:hit); score += 90; if !grounded { rise = -3.8 } }
            else if guardTicks == 0 {
                if ringCount == 0 { outcome = .lost }
                else {
                    for i in 0..<min(10,ringCount) {
                        let a = Double(i)*2.4
                        sparks.append((x,y-10,cos(a)*2.7,-2.5-abs(sin(a))*2,0))
                    }
                    cue(196,0.18,0.16,2)
                    ringCount = 0; guardTicks = 140; speed *= -0.6
                }
            }
        }
        if x >= goal && loopDone { outcome = .won }
    }
    func draw(_ c: Canvas) {
        let cam = scLimit(x-295,0,goal-700)
        let sky: UInt32 = level == 1 ? 0x64cef2 : (level == 2 ? 0xdb9fc6 : 0x7276bb)
        c.rect(0,0,960,540,sky)
        c.circle(765,112,41,0xffed9d)
        for i in 0..<10 {
            let bx = Double(i)*156-cam*0.21
            c.circle(bx,361,86,0x4cacad); c.circle(bx+55,373,65,0x328e9d)
        }
        for i in Int(cam/180)...Int((cam+960)/180)+1 {
            let bx = Double(i)*180-cam
            c.line(bx,ground(bx+cam),bx+8,ground(bx+cam)-81,9,0x936738)
            for k in -2...2 { c.line(bx+8,ground(bx+cam)-79,bx+Double(k)*19,ground(bx+cam)-88+Double(abs(k))*6,8,0x237768) }
        }
        for i in Int(cam/16)...Int((cam+960)/16)+1 {
            let wx = Double(i)*16, gy = ground(wx+8)
            c.rect(wx-cam,gy,17,540-gy,0xbc7542); c.rect(wx-cam,gy,17,9,0x69cc4e)
            for j in 0..<5 where (i+j)%2 == 0 { c.rect(wx-cam,gy+11+Double(j)*20,16,20,0x945734) }
        }
        let lx = loopX-cam
        c.circle(lx,389-radius,radius+9,0x975b31); c.circle(lx,389-radius,radius+3,0x56c247)
        c.circle(lx,389-radius,radius-3,sky)
        for j in jewels where j.x >= cam-20 && j.x < cam+980 {
            c.circle(j.x-cam,j.y,8,0xffcb16); c.circle(j.x-cam,j.y,4,sky); c.circle(j.x-cam-3,j.y-4,2,0xfff8bc)
        }
        for s in sparks { c.circle(s.x-cam,s.y,4,0xffda42) }
        for rx in robots {
            let bx = rx-cam, gy = ground(rx)
            c.circle(bx-7,gy-5,5,0x242338); c.circle(bx+7,gy-5,5,0x242338)
            c.circle(bx,gy-13,12,0xe05b48); c.rect(bx-10,gy-17,19,4,0xffe2a0)
        }
        let sx = x-cam, sy = y-14
        if guardTicks%12 < 7 {
            if rolling || !grounded {
                c.circle(sx,sy,15,0x1550a8); c.circle(sx,sy,10,0x2584ed)
                let v = Double(tick)*0.22
                c.line(sx+cos(v)*9,sy+sin(v)*9,sx,sy,4,0xffe7b6)
            } else {
                let d = speed < 0 ? -1.0 : 1.0
                for i in 0..<3 { c.line(sx-d*3,sy-9+Double(i)*5,sx-d*(20-Double(i)*3),sy-6+Double(i)*6,6,0x205bbb) }
                c.circle(sx,sy-6,12,0x2469de); c.circle(sx+d*8,sy-4,6,0xffcf99)
                c.circle(sx+d*5,sy-10,3,0xffffff); c.circle(sx+d*6,sy-10,1.4,0x172f49)
                let stride = speed == 0 ? 3 : sin(Double(tick)*0.23)*6
                c.line(sx-6-stride,sy+12,sx-1-stride,sy+12,6,0xe94a44)
                c.line(sx+3+stride,sy+12,sx+10+stride,sy+12,6,0xe94a44)
            }
        }
        let end = goal-cam
        c.rect(end,ground(goal)-55,5,55,0xf6e1bb); c.rect(end-11,ground(goal)-63,29,21,0xe88b28)
        scHud(c,"回环海岸   \(level)/3","金环  \(ringCount)       速度  \(Int(abs(speed)*18))       分数  \(score)",0xffd851,outcome)
    }
}

private struct PalaceLedge {
    var start: Double
    var end: Double
    var top: Double
}

private final class PalaceEscape: ArcadeGame, CoastAudio {
    var pendingAudio: [ArcadeTone] = []
    let level: Int
    var ledges: [PalaceLedge] = []
    var x = 52.0, feet = 383.0, vx = 0.0, vy = 0.0, facing = 1.0
    var groundIndex: Int? = 0
    var hanging: Int?
    var gate = 0.0, plate = 0.0, door = 0.0
    var gateTime = 0, ticks = 0, score = 0
    var outcome: Outcome = .playing
    init(_ raw: Int) {
        level = scLevel(raw)
        var start = 0.0
        let heights: [Double] = level == 1 ? [383,368,394,360,368] : (level == 2 ? [383,352,379,343,371,350] : [383,354,327,356,326,347,320])
        for (i,h) in heights.enumerated() {
            let width = i == 0 ? 255 : 179 + Double((i*3+level)%4)*16
            ledges.append(PalaceLedge(start:start,end:start+width,top:h))
            start += width + 44 + Double((i+level)%3)*12 + Double(level)*4
        }
        if let last = ledges.last { gate = last.start+83; door = last.end-28 }
        if let before = ledges.dropLast().last { plate = before.end-47 }
    }
    var stateKey: String { "\(Int(x))|\(Int(feet))|\(hanging ?? -1)|\(groundIndex ?? -1)|\(gateTime > 0)|\(score)|\(outcome.rawValue)" }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; gateTime = max(0,gateTime-1)
        if let h = hanging, ledges.indices.contains(h) {
            let ledge = ledges[h]
            if input.pressed.contains(.up) || input.pressed.contains(.action) {
                x = facing > 0 ? ledge.start+9 : ledge.end-9; feet = ledge.top
                hanging = nil; groundIndex = h; vx = 0; vy = 0
            } else if input.pressed.contains(.down) { hanging = nil; x -= facing*8; vy = 1 }
            return
        }
        let dir = scDir(input), grounded = groundIndex != nil
        if dir != 0 { facing = dir }
        if grounded {
            vx = scLimit(vx + dir*0.085,-3.6,3.6)
            if dir == 0 { vx *= 0.76 }
            if input.pressed.contains(.up) || input.pressed.contains(.action) {
                vy = -4.45 - min(1.2,abs(vx)*0.30)
                if abs(vx) < 1 { vx = facing*1.15 }
                groundIndex = nil
            }
        } else { vx = scLimit(vx+dir*0.018,-3.7,3.7) }
        let oldX = x, oldFeet = feet
        x = scLimit(x+vx,8,door+30)
        if gateTime == 0 && oldX < gate && x >= gate-8 && feet > (ledges.last?.top ?? 0)-110 { x = gate-9; vx = 0 }
        if let i = groundIndex, ledges.indices.contains(i) {
            if x < ledges[i].start || x > ledges[i].end { groundIndex = nil; vy = 0.35 }
        }
        if groundIndex == nil {
            vy = min(8,vy+0.135); feet += vy
            if vy >= 0 {
                for (i,l) in ledges.enumerated() {
                    if x >= l.start && x <= l.end && oldFeet <= l.top+1 && feet >= l.top {
                        feet = l.top; groundIndex = i; vy = 0; break
                    }
                    let toward = vx > 0 && oldX <= l.start+1 && x >= l.start-6
                    let backward = vx < 0 && oldX >= l.end-1 && x <= l.end+6
                    if (toward || backward) && feet > l.top+1 && feet < l.top+36 {
                        facing = toward ? 1 : -1
                        cue(330,0.04,0.09,2)
                        hanging = i; x = toward ? l.start-6 : l.end+6
                        feet = l.top+32; vx = 0; vy = 0; break
                    }
                }
            }
        }
        if groundIndex != nil && abs(x-plate)<24 {
            if gateTime == 0 { cue(247,0.16,0.13,2) }
            gateTime = 255-level*20
        }
        score = max(score,Int(x/5))
        if feet > 530 || ticks > 120*(115-level*10) { outcome = .lost }
        if x >= door && groundIndex != nil && outcome == .playing { outcome = .won; cue(659,0.25,0.15,1) }
    }
    func draw(_ c: Canvas) {
        let cam = scLimit(x-270,0,max(0,door-740))
        let brick: UInt32 = level == 1 ? 0x9f795d : (level == 2 ? 0x89716d : 0x82757e)
        c.rect(0,0,960,540,0x202438)
        for i in Int(cam*0.38/125)...Int((cam*0.38+960)/125)+1 {
            let px = Double(i)*125-cam*0.38
            c.rect(px,88,108,329,0x40384b); c.circle(px+54,156,39,0x172538)
            c.rect(px+15,155,78,168,0x172538); c.circle(px+55,143,16,0xffe6ac)
            c.rect(px+13,155,82,5,0x70616b); c.rect(px+50,113,6,209,0x70616b)
            c.rect(px+3,96,7,214,0x574957)
        }
        c.rect(0,473,960,67,0x141d2c)
        for l in ledges where l.end >= cam && l.start <= cam+960 {
            let px = l.start-cam, w = l.end-l.start
            c.rect(px,l.top,w,540-l.top,brick); c.rect(px,l.top,w,5,0xefc490)
            for j in 0..<6 {
                let py = l.top+Double(j)*22+6
                c.rect(px,py,w,2,0x65505a)
                var col = j%2 == 0 ? 18.0 : 46.0
                while col < w-2 { c.rect(px+col,py,2,22,0x65505a); col += 58 }
            }
        }
        for (i,l) in ledges.dropLast().enumerated() {
            guard ledges.indices.contains(i+1) else { continue }
            let other = ledges[i+1]
            var spike = l.end+4
            while spike < other.start {
                c.line(spike-cam,527,spike+2-cam,504,3,0xb0a99f); spike += 9
            }
        }
        if let before = ledges.dropLast().last {
            c.rect(plate-cam-17,before.top-4,34,4,gateTime > 0 ? 0xffe994 : 0xbd8d43)
        }
        if let last = ledges.last {
            let gx = gate-cam
            c.rect(gx-9,last.top-105,23,10,0xcdb292)
            for j in 0..<4 {
                let h = gateTime > 0 ? 13.0 : 98.0
                c.rect(gx-8+Double(j)*6,last.top-98,3,h,0x9ca1a7)
            }
            let dx = door-cam
            c.circle(dx,last.top-48,24,0xf4d294); c.rect(dx-24,last.top-48,48,48,0xf4d294)
            c.circle(dx,last.top-48,17,0x584760); c.rect(dx-17,last.top-48,34,48,0x584760)
        }
        let sx = x-cam, lean = hanging != nil ? facing*3 : vx*0.8, sy = feet
        let stride = groundIndex != nil ? sin(Double(ticks)*0.14)*min(6,abs(vx)*2) : -3
        c.line(sx,sy-14,sx-5-stride,sy-2,6,0xe9dcca); c.line(sx+1,sy-14,sx+5+stride,sy-2,6,0xe9dcca)
        c.line(sx,sy-16,sx+lean,sy-29,10,0xf0e2cc); c.rect(sx-5,sy-19,11,4,0xd34444)
        c.circle(sx+lean,sy-36,6,0xd6a079); c.rect(sx+lean-6,sy-42,11,4,0x422f31)
        let hy = hanging != nil ? sy-33 : sy-23
        c.line(sx+lean,sy-27,sx+facing*10,hy,4,0xd6a079)
        scHud(c,"月宫逃生   \(level)/3","沙漏  \(max(0,115-level*10-ticks/120))       闸门  \(gateTime > 0 ? "开启" : "关闭")       \(score) 分",0xf2c47d,outcome)
    }
}

private struct CryptFoe {
    let origin: Double
    let kind: Int
    var x: Double
    var hp: Int
}
private struct CryptShot {
    var x: Double, y: Double, dx: Double, dy: Double
    var hostile: Bool
}

private final class MoonCrypt: ArcadeGame, CoastAudio {
    var pendingAudio: [ArcadeTone] = []
    let level: Int
    let seal: Double
    let floor = 401.0
    var x = 48.0, feet = 401.0, dx = 0.0, dy = 0.0, facing = 1.0
    var landed = true, crouch = false
    var armor = 2, ward = 0, throwWait = 0, sealHP: Int
    var tick = 0, score = 0
    var pits: [ClosedRange<Double>] = []
    var foes: [CryptFoe] = []
    var spears: [CryptShot] = []
    var outcome: Outcome = .playing
    init(_ raw: Int) {
        level = scLevel(raw)
        seal = 1470+Double(level)*255
        sealHP = 3+level*2
        pits = [465...(500+Double(level)*4), 1040...(1079+Double(level)*4)]
        if level == 3 { pits.append(1700...1748) }
        for n in 0..<(4+level*2) {
            var pos = 218+Double(n)*198
            if pits.contains(where:{ $0.contains(pos) }) { pos += 71 }
            foes.append(CryptFoe(origin:pos,kind:n%3,x:pos,hp:n%3 == 2 ? 2 : 1))
        }
    }
    var stateKey: String { "\(Int(x))|\(Int(feet))|\(armor)|\(sealHP)|\(foes.count)|\(crouch)|\(spears.count)|\(score)" }
    func foeHeight(_ f: CryptFoe) -> Double {
        switch f.kind {
        case 1: return floor-35-23*sin(Double(tick)/46+f.origin/49)
        case 2: return floor-18
        default: return floor-14
        }
    }
    func hurt() {
        guard ward == 0 else { return }
        armor -= 1; ward = 145
        cue(armor == 1 ? 147 : 82,0.16,0.15,2)
        if armor <= 0 { outcome = .lost }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; ward = max(0,ward-1); throwWait = max(0,throwWait-1)
        let dir = scDir(input)
        if landed {
            crouch = input.held.contains(.down); dx = crouch ? 0 : dir*1.85
            if dir != 0 { facing = dir }
            if input.pressed.contains(.up) || input.pressed.contains(.alt) { dy = -5.25; landed = false; crouch = false }
        }
        x = scLimit(x+dx,14,seal+50)
        let overPit = pits.contains { $0.contains(x) }
        if landed && overPit { landed = false; dy = 0 }
        if !landed {
            let before = feet
            dy += 0.15; feet += dy
            if before <= floor && feet >= floor && !overPit { feet = floor; dy = 0; landed = true }
        }
        if feet > 545 { outcome = .lost; return }
        if (input.held.contains(.action) || input.pressed.contains(.action)) && throwWait == 0 {
            spears.append(CryptShot(x:x+facing*12,y:feet-(crouch ? 9 : 20),dx:facing*6.4,dy:0,hostile:false))
            throwWait = 31
            cue(493,0.035,0.08,0)
        }
        for i in foes.indices {
            let f = foes[i]
            if f.kind == 1 { foes[i].x = f.origin + 37*sin(Double(tick)/64 + f.origin) }
            else if f.kind == 0 { foes[i].x = scLimit(f.x + (x > f.x ? 0.42 : -0.42),f.origin-65,f.origin+65) }
            if f.kind == 2 && abs(f.x-x) < 360 && (tick+Int(f.origin)) % (235-level*18) == 0 {
                spears.append(CryptShot(x:f.x,y:floor-21,dx:x >= f.x ? 2.3 : -2.3,dy:0,hostile:true))
            }
            if abs(foes[i].x-x)<19 && abs(foeHeight(f)-(feet-(crouch ? 8 : 17)))<21 { hurt() }
        }
        if abs(x-seal)<360 && tick % (180-level*15) == 0 && sealHP > 0 {
            let targetY = feet-(crouch ? 8 : 21), startY = floor-49
            let d = max(1,hypot(x-seal,targetY-startY))
            spears.append(CryptShot(x:seal,y:startY,dx:(x-seal)/d*2.1,dy:(targetY-startY)/d*2.1,hostile:true))
        }
        var surviving: [CryptShot] = []
        for var s in spears {
            s.x += s.dx; s.y += s.dy
            if abs(s.x-x)>570 || s.y > 535 || s.y < 50 { continue }
            if s.hostile {
                if abs(s.x-x)<12 && s.y<feet && s.y>feet-(crouch ? 15 : 34) { hurt(); continue }
            } else {
                if let i = foes.firstIndex(where:{ abs($0.x-s.x)<18 && abs(foeHeight($0)-s.y)<18 }) {
                    foes[i].hp -= 1
                    if foes[i].hp <= 0 { foes.remove(at:i); score += 90 }
                    continue
                }
                if abs(s.x-seal)<18 && s.y >= floor-80 && s.y <= floor {
                    guard abs(x-seal) <= 290 else { continue }
                    sealHP -= 1; score += 40
                    cue(sealHP <= 0 ? 392 : 175,0.14,0.16,2)
                    if sealHP <= 0 && outcome == .playing { outcome = .won }
                    continue
                }
            }
            surviving.append(s)
        }
        spears = surviving
    }
    func draw(_ c: Canvas) {
        let cam = scLimit(x-245,0,seal-720)
        c.rect(0,0,960,540,level == 3 ? 0x34213c : 0x202e4a); c.circle(736,121,42,0xf3ddb2)
        for n in 0..<17 {
            let tx = Double(n)*94-cam*0.33
            c.rect(tx,240-Double(n%3)*20,13,200,0x1a202d)
            c.line(tx+5,288,tx-27,230,7,0x1a202d); c.line(tx+6,268,tx+29,216,5,0x1a202d)
        }
        c.rect(0,floor,960,139,0x4c4152); c.rect(0,floor,960,9,0x9c8381)
        for n in Int(cam/68)...Int((cam+960)/68)+1 {
            let sx = Double(n)*68-cam
            c.rect(sx,427,46,5,0x5e4c5a); c.rect(sx+23,457,33,4,0x675361)
            if n%3 == 1 {
                c.rect(sx+9,floor-35,8,35,0x776f79); c.rect(sx,floor-27,26,6,0x776f79)
            }
        }
        for pit in pits {
            let lo = pit.lowerBound-cam, width = pit.upperBound-pit.lowerBound
            c.rect(lo,floor,width,139,0x181c2b)
            for i in 0..<(Int(width)/9) { let z = lo+Double(i)*9; c.line(z,532,z+3,494,4,0xb1394d) }
        }
        for f in foes where abs(f.x-cam-480)<510 {
            let sx = f.x-cam, sy = foeHeight(f)
            if f.kind == 1 {
                c.circle(sx,sy,8,0xa4619a)
                let offset = sin(Double(tick)/9)*7
                c.line(sx,sy,sx-17,sy-9+offset,6,0x875381); c.line(sx,sy,sx+17,sy-9+offset,6,0x875381)
            } else {
                let col: UInt32 = f.kind == 0 ? 0x93a18d : 0xab7567
                c.circle(sx,sy-11,8,col); c.rect(sx-8,sy-5,16,18,col)
                c.line(sx-6,sy,sx-15,sy-4,4,col); c.line(sx+5,sy+2,sx+14,sy-1,4,col)
                c.rect(sx-4,sy-13,3,3,0xfbd56f); c.rect(sx+2,sy-13,3,3,0xfbd56f)
            }
        }
        let end = seal-cam
        c.rect(end-290,floor-2,290,3,0xcb87cd)
        c.rect(end-293,floor-12,5,12,0xe6a4e4)
        c.rect(end-22,floor-68,44,68,0x705562); c.circle(end,floor-68,22,0x705562)
        c.circle(end,floor-46,15,0xe28767); c.circle(end,floor-46,8,0x6b3353)
        if ward%14 < 9 {
            let sx = x-cam, sy = feet, h = crouch ? 17.0 : 30
            let shell: UInt32 = armor == 2 ? 0xc2d1d3 : 0xeec4ae
            c.line(sx-4,sy-10,sx-7,sy-1,6,0x98786d); c.line(sx+3,sy-10,sx+7,sy-1,6,0x98786d)
            c.rect(sx-7,sy-h+6,14,h-13,shell); c.circle(sx,sy-h,8,shell)
            c.rect(sx-5,sy-h-2,12,3,0x43434b); c.circle(sx+facing*4,sy-h-1,1.2,0xffeab7)
            if armor == 2 { c.line(sx,sy-h-6,sx-8,sy-h-12,4,0xbd5368) }
        }
        for s in spears {
            if s.hostile { c.circle(s.x-cam,s.y,6,0xef804a); c.circle(s.x-cam,s.y,3,0xffcf81) }
            else { c.line(s.x-cam,s.y,s.x-cam-s.dx*3,s.y,2.5,0xe5d1a8); c.circle(s.x-cam,s.y,3,0xcdd7da) }
        }
        scHud(c,"月下墓园   \(level)/3","\(armor == 2 ? "白银铠甲" : "铠甲破损")       封印  \(max(0,sealHP))       分数  \(score)",0xffb38c,outcome)
    }
}

private struct CloudBow {
    var start: Double, base: Double, direction: Double
    var life: Int
    func height(at x: Double) -> Double? {
        let u = (x-start)*direction/132
        guard u >= 0 && u <= 1 else { return nil }
        return base-49*4*u*(1-u)
    }
}
private struct PetalIsle {
    let x: Double, y: Double, width: Double
}

private final class RainbowAscent: ArcadeGame, CoastAudio {
    var pendingAudio: [ArcadeTone] = []
    let level: Int
    var islands: [PetalIsle] = []
    var bows: [CloudBow] = []
    var insects: [Int] = []
    var jewels: Set<Int> = []
    var x = 160.0, y = 444.0, dy = 0.0, facing = 1.0
    var water = 548.0, best = 444.0, ward = 0, castWait = 0, hearts = 3
    var grounded = true, tick = 0, score = 0
    var outcome: Outcome = .playing
    init(_ raw: Int) {
        level = scLevel(raw)
        islands = [PetalIsle(x:68,y:444,width:294)]
        var pos = 270.0
        for n in 1...(5+level) {
            pos = scLimit(pos + (n%4 < 2 ? 122 : -93) + Double(level)*6,107,660)
            let top = 444 - Double(n)*(72+Double(level)*4)
            islands.append(PetalIsle(x:pos,y:top,width:140-Double(level)*8))
            jewels.insert(n)
            if n % 2 == 0 || level == 3 { insects.append(n) }
        }
    }
    let stripes: [UInt32] = [0xeb6382,0xffb752,0xfbdf6b,0x74d4a2,0x65bcde,0xaf9cdd]
    var stateKey: String { "\(Int(x))|\(Int(y))|\(bows.count)|\(jewels.count)|\(hearts)|\(insects.count)|\(score)|\(outcome.rawValue)" }
    func bugX(_ i: Int) -> Double {
        let land = islands[i]
        return land.x+land.width/2+sin(Double(tick)/68+Double(i))*land.width*0.54
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; ward = max(0,ward-1); castWait = max(0,castWait-1)
        for i in bows.indices { bows[i].life -= 1 }
        bows.removeAll { $0.life <= 0 }
        let dir = scDir(input)
        if dir != 0 { facing = dir }
        if (input.pressed.contains(.action) || input.held.contains(.action)) && castWait == 0 {
            if bows.count >= 4 { bows.removeFirst() }
            bows.append(CloudBow(start:x,base:y,direction:facing,life:580-level*38))
            cue(523 + Double(bows.count)*57,0.10,0.13,1)
            castWait = 34
        }
        if grounded && (input.pressed.contains(.up) || input.pressed.contains(.alt)) { dy = -4.6; grounded = false }
        let oldX = x, oldY = y
        x = scLimit(x+dir*1.92,18,942)
        dy = min(8,dy+0.16); y += dy
        var landing: Double? = nil
        for land in islands where x >= land.x-2 && x <= land.x+land.width+2 {
            if dy >= 0 && oldY <= land.y+0.5 && y >= land.y { landing = min(landing ?? land.y,land.y) }
        }
        var broken: Int? = nil
        for (i,bow) in bows.enumerated() {
            guard let h = bow.height(at:x) else { continue }
            let priorHeight = bow.height(at:oldX) ?? h
            let walkingAlong = grounded && abs(oldY-priorHeight) <= 0.75
            if dy >= 0 && (walkingAlong || (oldY <= priorHeight+1 && y >= h)) {
                landing = min(landing ?? h,h)
            } else if dy < 0 && oldY-22 >= h+5 && y-22 < h+5 { broken = i }
        }
        if let idx = broken, bows.indices.contains(idx) {
            let bow = bows.remove(at:idx)
            cue(233,0.11,0.14,2)
            let struck = insects.filter { i in
                abs(bugX(i)-(bow.start+bow.direction*66)) < 96 && abs(islands[i].y-bow.base)<120
            }
            insects.removeAll { struck.contains($0) }; score += struck.count*150
        }
        grounded = landing != nil
        if let top = landing { y = top; dy = 0 }
        for i in Array(jewels) {
            let land = islands[i]
            if abs(x-(land.x+land.width/2))<23 && abs((y-12)-(land.y-24))<27 { jewels.remove(i); score += 80 }
        }
        if ward == 0 && insects.contains(where:{ abs(bugX($0)-x)<19 && abs((islands[$0].y-16)-(y-13))<18 }) {
            hearts -= 1; ward = 150
            if hearts == 0 { outcome = .lost }
        }
        best = min(best,y)
        water = min(water-(0.045+Double(level)*0.011),best+275)
        if y >= water+10 { outcome = .lost }
        if outcome == .playing, let last = islands.last, abs(x-(last.x+last.width/2))<28 && abs(y-last.y)<12 && grounded {
            outcome = .won; score += 300; cue(1047,0.22,0.15,1)
        }
    }
    func draw(_ c: Canvas) {
        let cam = min(0,y-287)
        c.rect(0,0,960,540,0x94dbed); c.circle(790,112,47,0xffe9a2)
        for n in -4...7 {
            let cy = Double(n)*115+113-cam*0.34
            let cx = Double(abs(n*171+44)%830)+30
            c.circle(cx,cy,27,0xdbf4ee); c.circle(cx+28,cy-11,35,0xdbf4ee); c.circle(cx+66,cy,23,0xdbf4ee)
            c.rect(cx-16,cy,96,15,0xdbf4ee)
        }
        for (i,land) in islands.enumerated() {
            let ly = land.y-cam
            if ly < 30 || ly>550 { continue }
            c.rect(land.x+8,ly+8,land.width-16,19,0xac8873); c.rect(land.x+22,ly+21,land.width-47,12,0xbf9a80)
            c.rect(land.x,ly,land.width,9,0x57b18a)
            var sprig = land.x+11
            while sprig < land.x+land.width {
                c.line(sprig,ly,sprig+3,ly-6,2,0x469f76); c.circle(sprig+3,ly-7,2,0xffdc92); sprig += 23
            }
            if jewels.contains(i) {
                let jx = land.x+land.width/2
                c.line(jx-4,ly-23,jx,ly-30,5,0xe8609c); c.line(jx,ly-30,jx+4,ly-23,5,0xffc2dc)
                c.line(jx-4,ly-23,jx,ly-16,5,0xe8609c); c.line(jx+4,ly-23,jx,ly-16,4,0xf090c0)
            }
        }
        for b in bows {
            let alpha = b.life < 70 && (b.life/8)%2 == 0 ? 0.45 : 1.0
            for (j,col) in stripes.enumerated() {
                for k in 0..<20 {
                    let u = Double(k)/20, v = Double(k+1)/20
                    let yy = b.base-cam+Double(j)*2.5
                    c.line(b.start+b.direction*132*u,yy-196*u*(1-u),b.start+b.direction*132*v,yy-196*v*(1-v),3.3,col,alpha)
                }
            }
        }
        for i in insects {
            let bx = bugX(i), by = islands[i].y-cam-16, flip = sin(Double(tick)/7)*3
            c.circle(bx-6,by-5+flip,6,0xf8f2cc); c.circle(bx+5,by-5-flip,6,0xf8f2cc)
            c.circle(bx,by,7,0x674957); c.rect(bx-3,by-5,4,10,0xefbd69)
        }
        if let last = islands.last {
            let ex = last.x+last.width/2, ey = last.y-cam
            c.line(ex-16,ey,ex-16,ey-47,5,0x9b77a2); c.line(ex+16,ey,ex+16,ey-47,5,0x9b77a2)
            c.circle(ex,ey-46,19,0xffdd71); c.circle(ex,ey-46,11,0xffecac)
        }
        let sy = y-cam
        if ward%14 < 9 {
            c.circle(x,sy-21,9,0xffc499); c.rect(x-8,sy-29,16,5,0x803d52)
            c.circle(x+facing*4,sy-22,1.7,0x32304d); c.rect(x-7,sy-13,14,11,0x4b85bf)
            c.rect(x-9,sy-2,7,3,0xb4584a); c.rect(x+2,sy-2,7,3,0xb4584a)
            c.line(x+3*facing,sy-13,x+12*facing,sy-(castWait>17 ? 21 : 10),4,0xffc499)
        }
        let surf = water-cam
        if surf < 540 {
            c.rect(0,surf,960,540-surf,0x348ebe,0.9)
            for col in 0..<32 {
                let wx = Double(col)*31, t = Double(tick)/28+Double(col)
                c.line(wx,surf+sin(t)*2,wx+31,surf+sin(t+1)*2,4,0xc1f3ee)
            }
        }
        scHud(c,"虹桥群岛   \(level)/3","爱心  \(hearts)       高度  \(Int((444-best)/7)) m       分数  \(score)",0xffcbbe,outcome)
    }
}
