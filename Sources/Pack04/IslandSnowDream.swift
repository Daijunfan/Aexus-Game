import Foundation
import OldGamesArcadeCore

private struct MechanismSounds {
    private var events: [ArcadeTone] = []

    mutating func play(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        if events.count == 12 { events.removeFirst() }
        events.append(ArcadeTone(frequency, duration, volume, voice))
    }

    mutating func drain() -> [ArcadeTone] {
        let pending = events
        events.removeAll(keepingCapacity: true)
        return pending
    }
}

internal enum IslandSnowDream {
    static let games: [Cartridge] = [
        Cartridge("pack04-01", "冒险岛", "Adventure Island", "平台冒险", "左右奔跑，上跳，动作键投石斧。水果补充体力，金蛋藏有滑板，越过沟壑抵达木牌。", make: { IslandRun($0) }, demo: { t in
            var held: Set<Button> = [.right, .action]
            if (57...86).contains(t) { held.insert(.up) }
            return InputFrame(held: held, pressed: t == 57 ? [.up] : [])
        }),
        Cartridge("pack04-02", "雪人兄弟", "Snow Bros.", "平台冒险", "左右移动，上跳，动作键喷雪。连续喷中三次裹成雪球，靠近按副键推滚，引发连锁。", make: { SnowCellar($0) }, demo: { t in
            var held: Set<Button> = [.action]
            if t < 90 { held.insert(.right) }
            return InputFrame(held: held, pressed: t == 76 || t == 89 ? [.alt] : [])
        }),
        Cartridge("pack04-03", "造梦西游", "Dream Journey to the West", "平台冒险", "左右移动，上键二段跳，动作键挥棒连击，副键耗蓝施烈焰旋风。击破守将，拾取装备。", make: { DreamTemple($0) }, demo: { t in
            var held: Set<Button> = [.action]
            if t < 112 { held.insert(.right) }
            return InputFrame(held: held, pressed: t == 85 ? [.alt] : [])
        })
    ]
}

private struct Ridge {
    let lo, hi, y: Double
    init(_ lo: Double, _ hi: Double, _ y: Double) { self.lo = lo; self.hi = hi; self.y = y }
}

private func restOn(_ x: Double, _ old: Double, _ new: Double, _ ridges: [Ridge]) -> Double? {
    guard new >= old else { return nil }
    return ridges.filter { x >= $0.lo && x <= $0.hi && $0.y >= old && $0.y <= new }.map(\.y).min()
}

private func badge(_ c: Canvas, title: String, info: String, ink: UInt32) {
    c.rect(0,0,960,47,0x101925,0.94)
    c.rect(0,45,960,2,ink)
    c.text(title,22,8,21,0xfff2cd)
    c.text(info,310,11,17,0xe1ebdf)
}

private func finishCard(_ c: Canvas, _ outcome: Outcome, _ victory: String, _ failure: String) {
    guard outcome != .playing else { return }
    c.rect(240,173,480,122,0x142337,0.94)
    c.rect(240,173,480,4,0xe8bd71)
    c.text(outcome == .won ? victory : failure,272,190,29,0xffde91)
    c.text("动作键重试本关",274,247,18,0xe7edf3)
}

private struct IslandItem {
    var x, y: Double
    var egg: Bool
}
private struct IslandBeast {
    var home, x, y: Double
    var flying: Bool
}
private struct StoneAxe {
    var x, y, vx, vy: Double
}

private final class IslandRun: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }

    let level: Int
    var score = 0
    var outcome = Outcome.playing
    var ticks = 0, cooldown = 0, protection = 0, fruits = 0
    var x = 82.0, y = 420.0, dx = 0.0, dy = 0.0, facing = 1.0, stamina = 96.0
    var onGround = true, skateboard = false
    var ground: [Ridge] = [], items: [IslandItem] = [], beasts: [IslandBeast] = [], axes: [StoneAxe] = []
    var finish = 0.0
    init(_ choice: Int) { level = min(3,max(1,choice)); reset() }
    func reset() {
        sounds = MechanismSounds()
        score = 0; outcome = .playing; ticks = 0; cooldown = 0; protection = 0; fruits = 0
        x = 82; y = 420; dx = 0; dy = 0; facing = 1; stamina = 96; onGround = true; skateboard = false
        axes.removeAll(); beasts.removeAll(); items.removeAll(); ground.removeAll()
        let widths = level == 1 ? [690,460,490,380] : level == 2 ? [510,375,460,325,360] : [455,330,365,275,350,305]
        var left = -150.0
        for (i,width) in widths.enumerated() {
            let floor = 420.0 - Double((i + (level > 1 ? level : 0)) % 3) * 14
            ground.append(Ridge(left,left+Double(width),floor))
            let start = max(155,left + 53)
            var fx = start
            var n = 0
            while fx < left+Double(width)-20 {
                let egg = i == 1 && n == 1
                items.append(IslandItem(x:fx,y:floor - (egg ? 16 : 40 + Double(n % 3) * 13),egg:egg))
                fx += 86; n += 1
            }
            let bx = i == 0 ? 370.0 : left + Double(width) * 0.58
            let flying = (i+level)%3 == 0
            beasts.append(IslandBeast(home:bx,x:bx,y:floor-(flying ? 82 : 13),flying:flying))
            left += Double(width) + Double(51 + level * 9 + (i % 2) * 9)
        }
        finish = (ground.last?.hi ?? 1950) - 42
        y = ground.first?.y ?? 420
    }
    var stateKey: String { "\(level)|\(Int(x))|\(Int(y))|\(Int(stamina))|\(fruits)|\(skateboard)|\(beasts.count)|\(axes.count)|\(outcome.rawValue)" }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        ticks += 1; protection = max(0,protection-1); cooldown = max(0,cooldown-1)
        let move = (input.held.contains(.right) ? 1.0 : 0) - (input.held.contains(.left) ? 1.0 : 0)
        if move != 0 { facing = move }
        let target = move * (skateboard ? 4.25 : 3.15)
        dx += max(-0.27,min(0.27,target-dx))
        if onGround && (input.pressed.contains(.up) || input.pressed.contains(.alt)) { dy = -7.9; onGround = false }
        if input.held.contains(.action) || input.pressed.contains(.action) || input.pressed.contains(.click) {
            if cooldown == 0 {
                axes.append(StoneAxe(x:x+facing*15,y:y-26,vx:facing*5.4+dx*0.32,vy:-2.45))
                cooldown = skateboard ? 19 : 26
                sounds.play(236,0.047,0.08,1)
            }
        }
        let old = y
        x = max(8,min(finish+18,x+dx)); dy += 0.245; y += dy
        onGround = false
        if let floor = restOn(x,old,y,ground) { y = floor; dy = 0; onGround = true }
        stamina -= 0.052 + Double(level)*0.007
        for i in items.indices.reversed() where abs(items[i].x-x)<23 && abs(items[i].y-(y-25))<35 {
            let item = items.remove(at:i)
            if item.egg { skateboard = true; score += 250; sounds.play(988,0.16,0.16,1) }
            else { stamina = min(100,stamina+11); fruits += 1; score += 60; sounds.play([523.0,659.0,784.0][fruits % 3],0.09,0.14,0) }
        }
        for i in axes.indices.reversed() {
            axes[i].x += axes[i].vx; axes[i].y += axes[i].vy; axes[i].vy += 0.103
            let a = axes[i]
            if let b = beasts.firstIndex(where:{ abs($0.x-a.x)<23 && abs($0.y-a.y)<21 }) {
                beasts.remove(at:b); axes.remove(at:i); score += 150; sounds.play(147,0.08,0.12,2)
            } else if a.y > 520 || abs(a.x-x)>700 { axes.remove(at:i) }
        }
        for i in beasts.indices {
            let t = Double(ticks)*0.018 + beasts[i].home*0.012
            let home = beasts[i].home
            beasts[i].x = home + sin(t)*(beasts[i].flying ? 55 : 34)
            if beasts[i].flying, let floor = ground.first(where:{ home >= $0.lo && home <= $0.hi }) {
                beasts[i].y = floor.y - 80 + sin(t*1.7)*22
            }
            if protection == 0 && abs(beasts[i].x-x)<22 && abs(beasts[i].y-y+20)<25 {
                sounds.play(98,0.12,0.14,2)
                if skateboard { skateboard = false; protection = 100; dy = -4.7 }
                else { stamina -= 37; protection = 115; dy = -4.3; dx = -facing*2.9 }
            }
        }
        if y > 550 || stamina <= 0 { outcome = .lost }
        else if x >= finish { score += Int(stamina)*5; outcome = .won; sounds.play(1047,0.24,0.17,0) }
    }
    func draw(_ c: Canvas) {
        let camera = max(0,min(finish-800,x-275))
        let sky: UInt32 = level == 3 ? 0xffbb87 : (level == 2 ? 0x9bced4 : 0x95e1da)
        c.rect(0,0,960,540,sky); c.circle(762,128,48,0xffe2a1)
        for i in 0..<9 {
            let sx = Double(i)*158 - camera*0.11 - 50
            c.circle(sx,342,104+Double(i%2)*25,0x73b8a3)
            c.circle(sx+55,370,88,0x479e88)
        }
        c.rect(0,365,960,175,0x378fa1)
        for i in 0..<26 { let px = Double(i)*43-(camera*0.3).truncatingRemainder(dividingBy:43); c.rect(px,455+Double(i%4)*16,26,3,0x7edcce) }
        for i in 0..<11 {
            let px = Double(i)*185-camera*0.45-15
            let py = 293.0 + Double(i%3)*18
            c.line(px+9,409,px,py,10,0x846246)
            for j in -2...2 {
                c.line(px,py,px+Double(j)*17,py-22+Double(abs(j))*8,9,0x247a63)
                c.line(px+Double(j)*17,py-22+Double(abs(j))*8,px+Double(j)*24,py+Double(abs(j))*5,6,0x317f58)
            }
        }
        for g in ground {
            let sx = g.lo-camera, w = g.hi-g.lo
            c.rect(sx,g.y,w,550-g.y,0x995b3d); c.rect(sx,g.y+12,w,13,0xe6ab57)
            c.rect(sx,g.y,w,12,0x68ac42); c.rect(sx,g.y,w,4,0xbde676)
            for n in 0..<Int(w/33) { c.rect(sx+Double(n)*33+5,g.y+34+Double(n%3)*8,10,5,0xc27c4d) }
        }
        for item in items {
            let px = item.x-camera
            if item.egg {
                c.circle(px,item.y,14,0xffe8a2); c.circle(px-4,item.y-4,4,0xd88343); c.circle(px+6,item.y+5,3,0xd88343)
            } else {
                c.circle(px,item.y,9,0xff6844); c.circle(px-3,item.y-3,3,0xffb97b)
                c.line(px,item.y-8,px+5,item.y-13,4,0x40773d)
            }
        }
        for b in beasts {
            let px = b.x-camera
            c.circle(px,b.y,b.flying ? 12 : 14,b.flying ? 0x805190 : 0xad5e36)
            if b.flying {
                let wing = sin(Double(ticks)*0.14)*10
                c.line(px-3,b.y-2,px-21,b.y-11+wing,7,0x663e79)
                c.rect(px+8,b.y,12,5,0xf9bf5b)
            } else {
                c.circle(px-3,b.y-5,8,0xe99845); c.circle(px-4,b.y-5,4,0x975339)
                c.line(px+7,b.y+8,px+15,b.y+2,6,0xffbf61)
            }
            c.circle(px+8,b.y-4,2,0x253140)
        }
        for a in axes {
            let px = a.x-camera, angle = Double(ticks)*0.2
            c.line(px-7*cos(angle),a.y-7*sin(angle),px+7*cos(angle),a.y+7*sin(angle),4,0x724630)
            c.circle(px+6*cos(angle),a.y+6*sin(angle),6,0xc4d9ce)
        }
        let px = x-camera, stride = sin(Double(ticks)*0.16)*min(5,abs(dx)*1.5)
        if protection%12 < 8 {
            c.line(px-4,y-13,px-5+stride,y-2,6,0xffc18e); c.line(px+4,y-13,px+5-stride,y-2,6,0xffc18e)
            c.circle(px,y-24,11,0xe8a475); c.rect(px-9,y-18,18,8,0x3b9862)
            c.circle(px+facing*2,y-37,11,0xffc595); c.rect(px-12,y-47,23,7,0xf6e2a5)
            c.rect(px-8,y-52,14,6,0xf6e2a5); c.rect(px-10,y-44,21,3,0xbc5343)
            c.circle(px+facing*7,y-38,2,0x342930)
        }
        if skateboard { c.rect(px-18,y-1,36,5,0xd78a31); c.circle(px-11,y+6,4,0x373a48); c.circle(px+10,y+6,4,0x373a48) }
        let flag = finish-camera
        c.rect(flag,342,5,74,0x704f33); c.rect(flag+4,342,37,23,0xfad069); c.text("G",flag+13,342,17,0x73522d)
        badge(c,title:"冒险岛  /  \(level)",info:"水果 \(fruits)      分数 \(score)      \(skateboard ? "滑板" : "石斧")",ink:0xffbf61)
        c.rect(706,18,205,11,0x493c33); c.rect(706,18,2.05*max(0,stamina),11,0xffbc50)
        finishCard(c,outcome,"抵达秘境木牌","岛屿冒险结束")
    }
}


private struct SnowGoblin {
    var x, y, home, direction: Double
    var layers = 0, thaw = 0
}
private struct SnowRunner {
    var x: Double, y = 475.0, vy = 0.0, face = 1.0
    var grounded = true, reload = 0, guardTicks = 0
}
private struct SnowShot { var x, y, dx: Double; var life: Int }
private struct Avalanche { var x, y, dx, dy: Double; var life, chain: Int }

private final class SnowCellar: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }

    let level: Int
    var score = 0, lives = 3, tick = 0, bestChain = 0
    var outcome = Outcome.playing
    var floors: [Ridge] = [], enemies: [SnowGoblin] = [], people: [SnowRunner] = []
    var shots: [SnowShot] = [], balls: [Avalanche] = []
    init(_ chosen: Int) { level = max(1,min(3,chosen)); reset() }
    func reset() {
        sounds = MechanismSounds()
        score = 0; lives = 3; tick = 0; bestChain = 0; outcome = .playing
        people = [SnowRunner(x:122)]; shots = []; balls = []; enemies = []
        floors = [Ridge(26,934,475)]
        let offsets = [0,59,-36]
        let offset = Double(offsets[level-1])
        floors += [Ridge(25,415+offset,390),Ridge(514+offset,934,390),
                   Ridge(161+offset,814+offset,303),Ridge(27,391+offset,216),Ridge(535+offset,934,216)]
        if level == 3 { floors.append(Ridge(310,673,131)) }
        for (i,p) in floors.enumerated() {
            let sx = i == 0 ? 278 : (p.lo+p.hi)*0.5
            enemies.append(SnowGoblin(x:sx,y:p.y,home:sx,direction:i%2 == 0 ? -1 : 1))
            if i == 0 || (level > 1 && i == 3) {
                let extra = min(p.hi-25,sx+151)
                enemies.append(SnowGoblin(x:extra,y:p.y,home:extra,direction:-1))
            }
        }
    }
    var stateKey: String {
        let actors = people.map { "\(Int($0.x)),\(Int($0.y))" }.joined(separator:"/")
        let goats = enemies.map { "\(Int($0.x)),\($0.layers)" }.joined(separator:";")
        return "\(level)|\(lives)|\(actors)|\(goats)|\(balls.count)|\(score)|\(outcome.rawValue)"
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick += 1
        let p2: Set<Button> = [.p2Right,.p2Left,.p2Up,.p2Action,.p2Alt]
        if people.count == 1 && !p2.isDisjoint(with:input.held.union(input.pressed)) { people.append(SnowRunner(x:77)) }
        for k in people.indices {
            var p = people[k]
            let second = k == 1
            let left: Button = second ? .p2Left : .left, right: Button = second ? .p2Right : .right
            let jump: Button = second ? .p2Up : .up, fire: Button = second ? .p2Action : .action
            let shove: Button = second ? .p2Alt : .alt
            let v = (input.held.contains(right) ? 1.0 : 0) - (input.held.contains(left) ? 1.0 : 0)
            if v != 0 { p.face = v }; p.x = max(34,min(926,p.x+2.5*v))
            if p.grounded && input.pressed.contains(jump) { p.vy = -8.5 }
            let old = p.y; p.vy += 0.31; p.y += p.vy; p.grounded = false
            if let floor = restOn(p.x,old,p.y,floors) { p.y = floor; p.vy = 0; p.grounded = true }
            p.reload = max(0,p.reload-1); p.guardTicks = max(0,p.guardTicks-1)
            if input.held.contains(fire) || input.pressed.contains(fire) {
                if p.reload == 0 { shots.append(SnowShot(x:p.x+14*p.face,y:p.y-19,dx:5.5*p.face,life:38)); p.reload = 13 }
            }
            if input.pressed.contains(shove) || (input.held.contains(fire) && v != 0) {
                if let i = enemies.firstIndex(where:{ $0.layers >= 3 && abs($0.x-p.x)<45 && abs($0.y-p.y)<27 }) {
                    let e = enemies.remove(at:i)
                    balls.append(Avalanche(x:e.x,y:e.y,dx:p.face*5.6,dy:0,life:340,chain:1)); score += 120; sounds.play(146.8,0.10,0.13,1)
                }
            }
            people[k] = p
        }
        for i in shots.indices.reversed() {
            shots[i].x += shots[i].dx; shots[i].life -= 1
            let shot = shots[i]
            if let j = enemies.firstIndex(where:{ abs($0.x-shot.x)<19 && abs($0.y-17-shot.y)<20 && $0.layers<3 }) {
                enemies[j].layers += 1; enemies[j].thaw = enemies[j].layers == 3 ? 780 : 310; shots.remove(at:i); score += 10
                sounds.play(392 * pow(1.26,Double(enemies[j].layers)),enemies[j].layers == 3 ? 0.16 : 0.07,0.12,0)
            } else if shot.life <= 0 { shots.remove(at:i) }
        }
        for i in balls.indices.reversed() {
            var b = balls[i]; b.x += b.dx; b.life -= 1
            if b.x < 37 || b.x > 923 { b.dx = -b.dx; b.x = max(37,min(923,b.x)) }
            let old = b.y; b.dy += 0.28; b.y += b.dy
            if let floor = restOn(b.x,old,b.y,floors) { b.y = floor; b.dy = 0 }
            for j in enemies.indices.reversed() where abs(enemies[j].x-b.x)<30 && abs(enemies[j].y-b.y)<29 {
                enemies.remove(at:j); b.chain += 1; score += 100*b.chain
                sounds.play(440*pow(1.189,Double(min(7,b.chain))),0.12,0.16,0)
            }
            bestChain = max(bestChain,b.chain)
            if b.life <= 0 || b.y>540 { balls.remove(at:i) } else { balls[i] = b }
        }
        for i in enemies.indices {
            var e = enemies[i]; e.thaw = max(0,e.thaw-1)
            if e.thaw == 0 && e.layers>0 { e.layers -= 1; e.thaw = 190 }
            if e.layers < 3, let platform = floors.first(where:{ $0.y == e.y && e.home >= $0.lo && e.home <= $0.hi }) {
                let speed = (0.6+Double(level)*0.12)/(1+Double(e.layers)*0.7)
                e.x += e.direction*speed
                if e.x < platform.lo+18 || e.x>platform.hi-18 { e.direction = -e.direction; e.x = min(platform.hi-18,max(platform.lo+18,e.x)) }
                if e.layers == 0 {
                    for j in people.indices where abs(people[j].x-e.x)<21 && abs(people[j].y-e.y)<29 && people[j].guardTicks == 0 {
                        lives -= 1; people[j] = SnowRunner(x:j == 0 ? 122 : 77,guardTicks:175)
                    }
                }
            }
            enemies[i] = e
        }
        if lives <= 0 { outcome = .lost } else if enemies.isEmpty { outcome = .won; score += lives*300 }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,level == 2 ? 0x384666 : 0x213956)
        for row in 0..<7 {
            for col in 0..<12 {
                let x = Double(col)*91 - Double(row%2)*45, y = Double(row)*73
                c.rect(x+1,y+2,87,68,((col+row)%4 == 0) ? 0x394f72 : 0x304867)
                c.line(x+5,y+6,x+77,y+6,2,0x476083)
            }
        }
        for i in 0..<17 {
            let x = Double(i)*59+16, length = Double(18+(i*13)%48)
            c.line(x,48,x-4,48+length,6,0x94ccdc); c.line(x-1,49,x-3,42+length,2,0xe8fcff)
        }
        for p in floors {
            let w = p.hi-p.lo
            c.rect(p.lo,p.y,w,19,0x427d9d); c.rect(p.lo,p.y+5,w,5,0x7acada)
            c.rect(p.lo,p.y-3,w,8,0xe6fbf4)
            for k in 0..<Int(w/55) { c.circle(p.lo+15+Double(k)*55,p.y+4,5,0xdff8f8) }
        }
        for e in enemies {
            if e.layers >= 3 { snowball(c,e.x,e.y-18,19); continue }
            let body: UInt32 = level == 2 ? 0xb77ec2 : 0xe58e64
            c.circle(e.x,e.y-15,14,body); c.circle(e.x-9,e.y-28,5,0xf6d497); c.circle(e.x+8,e.y-28,5,0xf6d497)
            c.rect(e.x-13,e.y-4,9,4,0x503e56); c.rect(e.x+4,e.y-4,9,4,0x503e56)
            c.circle(e.x+e.direction*5,e.y-18,3,0xfff1be); c.circle(e.x+e.direction*6,e.y-18,1.5,0x251d3d)
            if e.layers>0 { c.circle(e.x-5,e.y-6,8,0xccedf6); c.circle(e.x+4,e.y-7,7,0xe7faf3) }
            if e.layers>1 { c.circle(e.x-6,e.y-18,9,0xe7faf3); c.circle(e.x+6,e.y-20,7,0xf3fff9) }
        }
        for (i,p) in people.enumerated() where p.guardTicks%12<9 {
            let color: UInt32 = i == 0 ? 0x3897ca : 0xde687e
            c.circle(p.x,p.y-13,13,0xe8f7ed); c.circle(p.x,p.y-30,11,0xf4fff0)
            c.rect(p.x-12,p.y-41,23,6,color); c.rect(p.x-6,p.y-48,13,9,color); c.circle(p.x-6,p.y-48,4,0xffd382)
            c.rect(p.x-10,p.y-24,20,4,color); c.circle(p.x+5*p.face,p.y-32,2,0x254356)
            c.line(p.x+8*p.face,p.y-29,p.x+14*p.face,p.y-28,3,0xffae4e)
            c.circle(p.x+10*p.face,p.y-14,4,color); c.rect(p.x-12,p.y-3,9,4,color); c.rect(p.x+4,p.y-3,9,4,color)
        }
        for b in balls { snowball(c,b.x,b.y-17,19); c.line(b.x-b.dx*4,b.y-15,b.x-b.dx*7,b.y-15,3,0xa6dae5) }
        for s in shots { c.circle(s.x,s.y,5,0xf5fff0); c.circle(s.x-s.dx,s.y+2,3,0x99dbea) }
        badge(c,title:"雪人兄弟  /  \(level)",info:"生命 \(max(0,lives))     未清除 \(enemies.count)     连锁 ×\(bestChain)     \(score) 分",ink:0x8ee2ed)
        finishCard(c,outcome,"雪塔已清空","雪人冻住了")
    }
    func snowball(_ c: Canvas,_ x: Double,_ y: Double,_ r: Double) {
        c.circle(x,y,r,0x90c6dc); c.circle(x-2,y-2,r-2,0xe8faf4)
        c.circle(x-7,y-8,4,0xffffff); c.circle(x+5,y+7,3,0xafdfeb); c.circle(x+8,y-1,2,0xafdfeb)
    }
}


private struct CourtFoe {
    var x, y, vy, health: Double
    let boss: Bool, caster: Bool
    var face = -1.0, think = 46, windup = 0, stun = 0
}
private struct IncenseBolt { var x, y, dx, dy: Double; var life = 170 }

private final class DreamTemple: ArcadeGame, ArcadeAudioSource {
    private var sounds = MechanismSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }

    let level: Int
    var score = 0, wave = 1, combo = 0, chainTime = 0, swing = 0, spin = 0, guardTime = 0, jumps = 2, tick = 0, falls = 0
    var outcome = Outcome.playing
    var x = 116.0, y = 457.0, vy = 0.0, face = 1.0, hp = 100.0, mana = 55.0, relicX: Double?
    var foes: [CourtFoe] = [], bolts: [IncenseBolt] = [], floors: [Ridge] = []
    let region: String
    init(_ chosen: Int) {
        level = min(3,max(1,chosen))
        region = ["南天门","流沙河","凌霄殿"][level-1]; reset()
    }
    func reset() {
        sounds = MechanismSounds()
        score = 0; wave = 1; combo = 0; chainTime = 0; swing = 0; spin = 0; guardTime = 0; jumps = 2; tick = 0; falls = 0
        outcome = .playing; x = 116; y = 457; vy = 0; face = 1; hp = 100; mana = 55; relicX = nil; bolts = []
        let shift = Double(level-1)*31
        floors = [Ridge(25,935,457),Ridge(179+shift,369+shift,365),Ridge(560-shift,773-shift,356),Ridge(401,562,266)]
        foes = []; summon()
    }
    func summon() {
        let count = wave == 3 ? level : wave + level
        for i in 0..<count {
            let boss = wave == 3 && i == 0
            let caster = (i+wave)%3 == 0 && !boss
            let px = i == 0 && wave == 1 ? 372.0 : 435 + Double(i*109 % 460)
            foes.append(CourtFoe(x:px,y:457,vy:0,health:boss ? 100+Double(level)*23 : 23+Double(level*6+wave*2),boss:boss,caster:caster,think:58+i*19))
        }
    }
    var stateKey: String {
        let targets = foes.map { "\(Int($0.x)),\(Int($0.y)),\(Int($0.health))" }.joined(separator:"/")
        return "\(level)|\(wave)|\(Int(x)),\(Int(y))|\(Int(hp)),\(Int(mana))|\(combo)|\(targets)|\(relicX != nil)|\(score)|\(outcome.rawValue)"
    }
    func hurt(_ amount: Double, _ from: Double) {
        guard guardTime == 0 && spin == 0 else { return }
        hp = max(0,hp-amount); guardTime = 65
        x = max(32,min(928,x+(x>=from ? 18 : -18)))
        vy = -2.7; chainTime = 0
    }
    func applyHit(_ index: Int, damage: Double, launch: Bool) {
        foes[index].health -= damage
        foes[index].stun = launch ? 30 : 16
        foes[index].windup = 0
        if launch { foes[index].vy = -5.6 }
        let push = (foes[index].x >= x ? 1.0 : -1.0)*(launch ? 12 : 4)
        foes[index].x = min(928,max(32,foes[index].x+push)); score += 15
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick += 1; chainTime = max(0,chainTime-1); guardTime = max(0,guardTime-1); swing = max(0,swing-1); spin = max(0,spin-1)
        mana = min(100,mana+0.055)
        if chainTime == 0 { combo = 0 }
        let dir = (input.held.contains(.right) ? 1.0 : 0)-(input.held.contains(.left) ? 1.0 : 0)
        if dir != 0 { face = dir }
        x = max(32,min(928,x+dir*(spin>0 ? 3.55 : 2.85)))
        if input.pressed.contains(.up) && jumps>0 { jumps -= 1; vy = jumps == 1 ? -8.1 : -6.8 }
        let old = y; vy += 0.27; y += vy
        if let floor = restOn(x,old,y,floors) { y = floor; vy = 0; jumps = 2 }
        if input.pressed.contains(.alt) && mana >= 27 && spin == 0 { mana -= 27; spin = 42; sounds.play(146.83,0.19,0.14,2) }
        if spin>0 && spin%8 == 0 {
            for i in foes.indices where abs(foes[i].x-x)<97 && abs(foes[i].y-y)<76 { applyHit(i,damage:7.5,launch:false) }
            bolts.removeAll { abs($0.x-x)<110 && abs($0.y-y+25)<68 }
        }
        if swing == 0 && spin == 0 && (input.held.contains(.action) || input.pressed.contains(.action) || input.pressed.contains(.click)) {
            combo = combo%3+1; chainTime = 62; swing = combo == 3 ? 26 : 17
            sounds.play(combo == 3 ? 329.63 : 185.0+Double(combo)*21,0.045,0.07,1)
            for i in foes.indices {
                let side = (foes[i].x-x)*face
                if side > -17 && side < (combo == 3 ? 96 : 77) && abs(foes[i].y-y)<68 {
                    applyHit(i,damage:Double(8+combo*3),launch:combo == 3)
                    mana = min(100,mana+3.2)
                    sounds.play(combo == 3 ? 392 : 247,0.085,0.12,2)
                }
            }
        }
        for i in foes.indices.reversed() {
            if foes[i].health<=0 {
                let removed = foes.remove(at:i); falls += 1; score += removed.boss ? 550 : 90; mana = min(100,mana+5)
                if removed.boss { relicX = removed.x; sounds.play(659.25,0.23,0.17,0) }
                continue
            }
            var foe = foes[i]; let distance = abs(foe.x-x)
            foe.think = max(0,foe.think-1); foe.stun = max(0,foe.stun-1)
            if foe.stun == 0 {
                if foe.windup > 0 {
                    foe.windup -= 1
                    if foe.windup == 0 {
                        if foe.caster {
                            let vx = x-foe.x, dy = y-foe.y
                            let len = max(1,hypot(vx,dy))
                            bolts.append(IncenseBolt(x:foe.x,y:foe.y-24,dx:vx/len*3.1,dy:dy/len*3.1))
                        } else {
                            foe.x = min(928,max(32,foe.x+foe.face*(foe.boss ? 38 : 15)))
                            if abs(foe.x-x)<(foe.boss ? 82 : 48) && abs(foe.y-y)<57 { hurt(foe.boss ? 18 : 9,foe.x) }
                            if foe.boss {
                                for d in [-1.0,1.0] { bolts.append(IncenseBolt(x:foe.x,y:foe.y-12,dx:d*3.5,dy:0)) }
                            }
                        }
                        foe.think = foe.boss ? 77 : 92
                    }
                } else {
                    foe.face = x>foe.x ? 1 : -1
                    let reach = foe.caster ? 251.0 : (foe.boss ? 105.0 : 47.0)
                    if distance>reach { foe.x += foe.face*(foe.boss ? 1.2 : 0.71+Double(level)*0.12) }
                    else if foe.caster && distance<110 { foe.x -= foe.face*0.78 }
                    foe.x = min(928,max(32,foe.x))
                    if foe.think == 0 && distance<reach+10 && (foe.caster || abs(foe.y-y)<53) { foe.windup = foe.boss ? 37 : 26 }
                    if y<foe.y-55 && distance<168 && abs(foe.vy)<0.01 && tick%73 == (i*9)%73 { foe.vy = -8 }
                }
            }
            let oldY = foe.y; foe.vy += 0.27; foe.y += foe.vy
            if let floor = restOn(foe.x,oldY,foe.y,floors) { foe.y = floor; foe.vy = 0 }
            foes[i] = foe
        }
        for i in bolts.indices.reversed() {
            bolts[i].x += bolts[i].dx; bolts[i].y += bolts[i].dy; bolts[i].life -= 1
            let b = bolts[i]
            if abs(b.x-x)<15 && abs(b.y-y+22)<21 { hurt(9,b.x); bolts.remove(at:i) }
            else if b.life<=0 || b.x<0 || b.x>960 { bolts.remove(at:i) }
        }
        if hp<=0 { outcome = .lost; return }
        if foes.isEmpty {
            if wave<3 { wave += 1; hp = min(100,hp+12); summon() }
            else if let drop = relicX, abs(drop-x)<30 && y>414 { score += 800+Int(hp); outcome = .won; sounds.play(987.77,0.24,0.14,0) }
        }
    }
    func draw(_ c: Canvas) {
        let sky: UInt32 = level == 2 ? 0x827a91 : level == 3 ? 0x354765 : 0xd7a580
        c.rect(0,0,960,540,sky); c.circle(747,125,43,0xf5d59c)
        for i in 0..<12 {
            let mx = Double(i)*100-45
            c.circle(mx,372,80+Double((i*37)%76),0x928387)
            c.circle(mx+33,390,65+Double((i*59)%67),0x6d737b)
        }
        for i in 0..<3 {
            let px = Double(i)*292+134, py = 125.0+Double(i%2)*27
            c.rect(px-11,py+46,22,158,0x705a62); c.rect(px-41,py+49,82,8,0x5d525e)
            c.line(px-55,py+45,px,py+18,8,0x61525e); c.line(px,py+18,px+55,py+45,8,0x61525e)
            c.line(px-34,py+21,px,py,6,0x61525e); c.line(px,py,px+34,py+21,6,0x61525e)
            c.line(px,py-12,px,py,3,0xe4bc88)
        }
        for px in [56.0,902.0] {
            c.rect(px,75,15,379,0x8d4942); c.rect(px+3,75,4,379,0xb76b52)
            c.line(px-32,92,px+37,92,7,0x785046)
            c.line(px+27,94,px+27,111,2,0xa47b53); c.circle(px+27,126,15,0xd66543)
            c.rect(px+17,110,20,4,0xf1c576); c.rect(px+21,141,12,5,0xdfae6a)
        }
        for p in floors {
            let w = p.hi-p.lo
            c.rect(p.lo,p.y,w,15,0x594f58); c.rect(p.lo,p.y-3,w,6,0xd3b385)
            if p.y>400 {
                c.rect(0,p.y+15,960,80,0x805e54)
                for k in 0..<15 { c.line(Double(k)*69,p.y+18,Double(k)*69-28,535,2,0xa77e63) }
            } else {
                c.line(p.lo+12,p.y+16,p.lo+33,p.y+31,4,0x957760); c.line(p.hi-12,p.y+16,p.hi-33,p.y+31,4,0x957760)
            }
        }
        if let drop = relicX {
            let yy = 420+sin(Double(tick)*0.055)*5
            c.circle(drop,yy,20,0xffdf84,0.35); c.line(drop-9,yy+11,drop+8,yy-11,6,0xffd16c)
            c.text("宝物",drop-17,yy-40,15,0xffe09d)
        }
        for e in foes {
            let size = e.boss ? 22.0 : 14.0
            let ink: UInt32 = e.boss ? 0x554378 : e.caster ? 0x426c75 : 0x7a5148
            let py = e.y-size*1.45
            c.circle(e.x,py,size,ink); c.rect(e.x-size*0.79,py-1,size*1.58,size,ink)
            c.circle(e.x,py-size,size*0.76,e.boss ? 0x92709a : 0xaa8d6e)
            for side in [-1.0,1.0] {
                c.line(e.x+side*size*0.45,py-size*1.4,e.x+side*size*0.78,py-size*1.83,4,0xf3c877)
                c.rect(e.x+side*size*0.55-3,e.y-6,8,6,0x382f40)
            }
            c.circle(e.x+e.face*size*0.36,py-size,2.4,0xffdf82)
            c.line(e.x+e.face*size,py+5,e.x+e.face*(size+14),py-size*1.2,e.caster ? 3 : 6,e.caster ? 0xe8be67 : 0xc3cacc)
            if e.windup>0 { c.circle(e.x,py-size*2.3,5,0xffb04f); c.rect(e.x-16,e.y+3,32,3,0xf1ab55) }
            if e.boss { c.rect(e.x-25,py-size*2-8,50,4,0x54404a); c.rect(e.x-25,py-size*2-8,min(50,e.health*50/(100+Double(level)*23)),4,0xf39360) }
        }
        for b in bolts { c.circle(b.x,b.y,9,0xffc364,0.5); c.circle(b.x,b.y,5,0xffea96) }
        if guardTime%14<10 {
            let px = x, py = y
            c.line(px-5,py-19,px-8,py-3,7,0x543946); c.line(px+4,py-18,px+8,py-3,7,0x543946)
            c.circle(px,py-25,11,0xb94f39); c.rect(px-9,py-20,18,5,0xe6b650)
            c.circle(px,py-39,11,0xb78147); c.circle(px+face*3,py-37,8,0xf1bf80)
            c.rect(px-11,py-45,22,4,0xf7cb57); c.circle(px+face*6,py-39,1.8,0x453039)
            c.line(px-face*8,py-26,px-face*22,py-14+sin(Double(tick)*0.1)*3,5,0xeaa047)
            let reach = swing>6 ? Double(combo)*9+31 : 17
            let tipX = px+face*reach, tipY = swing>6 ? py-24-Double(combo)*4 : py-58
            c.line(px-face*8,py-11,tipX,tipY,4,0x903f36); c.circle(tipX,tipY,3.5,0xffcc59)
        }
        if spin>0 {
            for k in 0..<10 {
                let a = Double(k)*0.628+Double(tick)*0.2
                c.line(x+cos(a)*52,y-22+sin(a)*27,x+cos(a+0.35)*67,y-22+sin(a+0.35)*32,4,k%2 == 0 ? 0xffbb55 : 0xf78b49)
            }
        }
        badge(c,title:"造梦西游  /  \(region)",info:"第 \(wave) 阵     生命 \(Int(hp))     法力 \(Int(mana))     \(combo) 段     \(score) 分",ink:0xe6ae67)
        finishCard(c,outcome,"获得「\(region)灵宝」","筋斗云已散")
    }
}
