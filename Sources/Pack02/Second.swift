import Foundation
import OldGamesArcadeCore

enum Second {
    static let games: [Cartridge] = [
        Cartridge("pack02-05", "饿狼传说", "Fatal Fury", "对战格斗",
                  "左右移，背向格挡。上换线，下＋拳跨线袭击；拳键刺拳，副攻键突进重拳。二号键可随时参战。",
                  make: { DockDuel($0) }, demo: { t in
            var h: Set<Button> = t < 76 ? [.right] : []
            var p: Set<Button> = []
            if t == 18 { p.insert(.up) }
            if t == 66 { h.insert(.down); p.insert(.action) }
            if t == 95 { p.insert(.alt) }
            return InputFrame(held: h, pressed: p)
        }),
        Cartridge("pack02-06", "龙虎之拳", "Art of Fighting", "对战格斗",
                  "左右移，背向格挡。拳近击，脚发气弹。按住下调息，上挑衅削气。同时按拳脚释放霸王拳。",
                  make: { SpiritDuel($0) }, demo: { t in
            var h: Set<Button> = t < 44 ? [.right] : []
            var p: Set<Button> = []
            if t == 12 { p.insert(.up) }
            if t == 42 || t == 90 { p.insert(.alt) }
            if (66..<87).contains(t) { h.insert(.down) }
            return InputFrame(held: h, pressed: p)
        }),
        Cartridge("pack02-07", "月华剑士", "The Last Blade", "对战格斗",
                  "左右移，背向守。上切换力／技。拳轻斩，脚重斩；下点按弹刀，成功后立刻重斩。",
                  make: { MoonDuel($0) }, demo: { t in
            let h: Set<Button> = t < 79 ? [.right] : []
            let p: Set<Button>
            switch t { case 8: p = [.up]; case 64, 80: p = [.action]
            case 89: p = [.down]; case 104: p = [.alt]; default: p = [] }
            return InputFrame(held: h, pressed: p)
        }),
        Cartridge("pack02-08", "铁拳3", "Tekken 3", "对战格斗",
                  "拳／脚键出左拳／左脚；按住下组合出右拳／右脚。右拳挑空，追打浮空敌人。上侧移，背向守。",
                  make: { IronDuel($0) }, demo: { t in
            var h: Set<Button> = t < 76 ? [.right] : []
            var p: Set<Button> = []
            if t == 26 { p = [.up] }
            if t == 65 { p = [.action]; h.insert(.down) }
            if t == 89 { p = [.action] }
            if t == 107 { p = [.alt] }
            return InputFrame(held: h, pressed: p)
        })
    ]
}

private struct DuelInput {
    var axis = 0.0
    var down = false, upTap = false, downTap = false, punch = false, kick = false
    init() {}
    init(_ frame: InputFrame, second: Bool) {
        let left: Button = second ? .p2Left : .left
        let right: Button = second ? .p2Right : .right
        let up: Button = second ? .p2Up : .up
        let low: Button = second ? .p2Down : .down
        axis = (frame.held.contains(right) ? 1.0 : 0.0) - (frame.held.contains(left) ? 1.0 : 0.0)
        down = frame.held.contains(low) || frame.pressed.contains(low)
        upTap = frame.pressed.contains(up); downTap = frame.pressed.contains(low)
        punch = frame.pressed.contains(second ? .p2Action : .action)
        kick = frame.pressed.contains(second ? .p2Alt : .alt)
    }
}

private struct DuelMove {
    let title: String, reach: Double, damage: Int, windup: Int, recovery: Int
    var lift = 0.0, wide = false, armorBreak = false
    init(_ title: String, _ reach: Double, _ damage: Int, _ windup: Int, _ recovery: Int,
         lift: Double = 0, wide: Bool = false, armorBreak: Bool = false) {
        self.title = title; self.reach = reach; self.damage = damage; self.windup = windup
        self.recovery = recovery; self.lift = lift; self.wide = wide; self.armorBreak = armorBreak
    }
}
private final class DuelActor {
    var x: Double, z = 0.0, vz = 0.0, face: Double
    var hp = 100, meter = 62.0, wins = 0, stun = 0, flash = 0
    var action: DuelMove?, age = 0, cooldown = 0, landed = false, guardOn = false
    var lane = 0, transit = 0, sidestep = 0, parry = 0, riposte = 0
    var speedStyle = false, chain = 0, chainWindow = 0, taunt = 0, meditate = false
    var notice = "", noticeLife = 0
    init(_ x: Double, _ face: Double) { self.x = x; self.face = face }
    var ready: Bool { stun == 0 && cooldown == 0 && action == nil && z < 1 }
    func start(_ m: DuelMove) { action = m; age = 0; landed = false; announce(m.title) }
    func announce(_ s: String) { notice = s; noticeLife = 44 }
}

private class ArcadeDuel: ArcadeGame, ArcadeAudioSource {
    private var notes: [ArcadeTone] = []
    var hitPitch: Double { 132 }
    var voice: Int { 0 }
    func tone(_ pitch: Double, _ duration: Double = 0.065, _ gain: Double = 0.17) {
        if notes.count < 12 { notes.append(ArcadeTone(pitch,duration,gain,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let result = notes
        notes.removeAll(keepingCapacity:true)
        return result
    }
    let level: Int
    var a = DuelActor(360, 1), b = DuelActor(600, -1)
    var score = 0, outcome = Outcome.playing, two = false
    var clock = 0, round = 1, pause = 0, winner = 0, matchTime = 0, hitStop = 0
    var caption: String { "" }
    var accent: UInt32 { 0xffcc66 }
    var home: String { "PLAYER 1" }
    var rival: String { "RIVAL" }
    var meterName: String { "" }
    init(_ l: Int) { level = max(1, min(3,l)) }
    var stateKey: String {
        func part(_ f: DuelActor) -> String {
            "\(Int(f.x)),\(Int(f.z)),\(f.hp),\(Int(f.meter)),\(f.wins),\(f.lane),\(f.speedStyle),\(f.chain),\(f.action?.title ?? "-"),\(f.sidestep),\(f.riposte)"
        }
        return "\(round)|\(two)|\(part(a))|\(part(b))|\(outcome.rawValue)|\(extraKey)"
    }
    var extraKey: String { "" }
    func newRound() {}
    func cpu(_ f: DuelActor, _ o: DuelActor) -> DuelInput {
        var input = DuelInput()
        let dist = abs(f.x - o.x), d = f.face
        let beat = 67 - 8*level, cycle = clock % beat
        if dist > 74 { input.axis = d }
        else if cycle > beat/2 && cycle < beat-7 { input.axis = -d }
        if cycle == 4 { input.punch = true }
        if cycle == beat/2 { input.kick = true }
        return input
    }
    func commands(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {}
    func specialStep() {}
    func differentPlane(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) -> Bool { false }
    func landed(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) {}
    func step(_ input: InputFrame) {
        let seconds: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        if !input.held.isDisjoint(with: seconds) || !input.pressed.isDisjoint(with: seconds) { two = true }
        guard outcome == .playing else { return }
        if pause > 0 {
            pause -= 1
            if pause == 0 {
                let wa = a.wins, wb = b.wins
                round += 1; a = DuelActor(360,1); b = DuelActor(600,-1); a.wins = wa; b.wins = wb
                matchTime = 0; newRound()
            }
            return
        }
        if hitStop > 0 { hitStop -= 1; return }
        clock += 1; matchTime += 1
        a.face = a.x <= b.x ? 1 : -1; b.face = -a.face
        let left = DuelInput(input, second:false), right = two ? DuelInput(input, second:true) : cpu(b,a)
        control(a,b,left); control(b,a,right)
        // At contact, attacks are sampled from both poses before resolving either hit.
        let m1 = pending(a,b), m2 = pending(b,a)
        if let move = m1 { resolve(a,b,move) }
        if let move = m2 { resolve(b,a,move) }
        specialStep()
        if a.lane == b.lane && abs(a.x-b.x) < 38 && abs(a.z-b.z) < 45 {
            let shift = (38-abs(a.x-b.x))*0.5
            a.x -= a.face*shift; b.x -= b.face*shift
        }
        a.x = min(905,max(55,a.x)); b.x = min(905,max(55,b.x))
        if min(a.hp,b.hp) <= 0 || matchTime >= 120*75 {
            winner = a.hp == b.hp ? 0 : (a.hp > b.hp ? 1 : 2)
            tone(winner == 1 ? 523 : 147,0.23,0.22)
            if winner == 1 { a.wins += 1; score += 400 }
            if winner == 2 { b.wins += 1 }
            if a.wins >= 2 { outcome = .won }
            else if b.wins >= 2 { outcome = .lost }
            else { pause = 100 }
        }
    }
    func control(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {
        for key in [\DuelActor.stun, \DuelActor.flash, \DuelActor.cooldown, \DuelActor.parry, \DuelActor.riposte,
                    \DuelActor.sidestep, \DuelActor.transit, \DuelActor.chainWindow, \DuelActor.taunt, \DuelActor.noticeLife] {
            f[keyPath:key] = max(0, f[keyPath:key]-1)
        }
        if f.chainWindow == 0 { f.chain = 0 }
        if f.z > 0 || f.vz > 0 { f.z = max(0,f.z+f.vz); f.vz -= 0.38; if f.z <= 0 { f.vz = 0 } }
        if let m = f.action {
            f.age += 1
            if f.age > m.windup+5 { f.action = nil; f.cooldown = max(f.cooldown,m.recovery) }
        }
        f.guardOn = f.ready && f.transit == 0 && i.axis * f.face < -0.5
        f.meditate = false
        if f.ready && !i.down { f.x += i.axis * (i.axis*f.face < 0 ? 1.30 : 2.25) }
        commands(f,o,i)
    }
    func pending(_ f: DuelActor, _ o: DuelActor) -> DuelMove? {
        guard let m = f.action, !f.landed, f.age >= m.windup, abs(f.x-o.x) <= m.reach,
              abs(f.z-o.z) < (m.lift > 0 ? 130 : 96), !differentPlane(f,o,m) else { return nil }
        f.landed = true
        return m
    }
    func resolve(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) {
        if o.parry > 0 && !m.armorBreak {
            o.parry = 0; o.cooldown = 0; o.riposte = 40; f.stun = 31; f.action = nil
            o.announce("弾き"); tone(932,0.10); hitStop = 7; return
        }
        let blocked = o.guardOn && !m.armorBreak && o.z == 0
        let dmg = blocked ? 0 : m.damage
        o.hp = max(0,o.hp-dmg); o.flash = blocked ? 6 : 11
        o.stun = max(o.stun,blocked ? 5 : 10); o.x += f.face * (blocked ? 4 : 8)
        if !blocked {
            o.action = nil
            if m.lift > 0 { o.z = max(1,o.z); o.vz = m.lift }
            else if o.z > 8 { o.vz = max(2,o.vz) }
            if f === a { score += dmg * (o.z > 8 ? 4 : 2) }
            landed(f,o,m)
        } else { o.announce("GUARD") }
        tone(blocked ? hitPitch*1.8 : hitPitch*Double(40-m.damage)/28.0)
        hitStop = blocked ? 2 : 4
    }
    func backdrop(_ c: Canvas) {}
    func character(_ c: Canvas, _ f: DuelActor, _ player: Bool) {}
    func effects(_ c: Canvas) {}
    func feet(_ f: DuelActor) -> Double { 400-f.z }
    func draw(_ c: Canvas) {
        backdrop(c)
        let order = feet(a) < feet(b) ? [(a,true),(b,false)] : [(b,false),(a,true)]
        for (f, player) in order {
            let y = feet(f)
            c.rect(f.x-22,y+f.z+2,44,4,0x10121e,0.5)
            character(c,f,player)

        }
        effects(c)
        c.rect(0,0,960,82,0x111829,0.95)
        c.text(home,31,9,18,0xc5fff5); c.text(two ? "PLAYER 2 · "+rival : "CPU · "+rival,605,9,18,0xffd0c5)
        for (f,x,flip,col) in [(a,30.0,false,UInt32(0x5be1c2)),(b,566.0,true,UInt32(0xf79477))] {
            if f.noticeLife > 0 {
                let badgeX = flip ? 755.0 : 30.0
                c.rect(badgeX,82,175,28,0x182439,0.92)
                c.text(f.notice,badgeX+10,87,14,col)
            }
            let w = Double(f.hp)*3.64
            c.rect(x,38,364,13,0x483748); c.rect(flip ? x+364-w : x,38,w,13,col)
            for j in 0..<2 { c.circle(x+Double(j)*14+6,65,4,j < f.wins ? accent : 0x526172) }
            if !meterName.isEmpty {
                c.rect(x+40,61,155,6,0x34415b); c.rect(x+40,61,1.55*f.meter,6,accent)
                c.text(meterName,x+200,54,12,0xd1d9ed)
            }
        }
        c.text(String(max(0,75-matchTime/120)),458,9,32,0xffdb88)
        c.text("ROUND \(round)",449,52,12,0xd9dfeb)
        c.rect(0,494,960,46,0x101925)
        c.text(caption,25,505,18,accent)
        c.text("STAGE 0\(level)   ·   \(score) PTS",740,507,15,0xc6d3e3)
        if outcome != .playing || pause > 0 {
            c.rect(260,193,440,99,0x101625,0.96)
            let s = outcome == .won ? "PLAYER 1 WINS" : (outcome == .lost ? (two ? "PLAYER 2 WINS" : "RIVAL WINS") : (winner == 0 ? "DRAW" : "ROUND · "+(winner == 1 ? home : rival)))
            c.text(s,290,210,s.count > 22 ? 21 : 28,accent)
            c.text(outcome == .playing ? "下一回合" : "回车继续  ·  R 重开",398,255,16,0xffffff)
        }
    }
    func body(_ c: Canvas, _ f: DuelActor, _ player: Bool, _ color: UInt32) {
        let pose = f.action.map { min(1.0,Double(f.age+1)/Double(max(1,$0.windup))) } ?? 0
        PackFighterArt.body(c,x:f.x,feet:feet(f),facing:f.face,
                            color:f.flash > 5 ? 0xfff7d1 : color,pose:pose,crouch:f.meditate ? 15 : 0)
    }
}

private final class DockDuel: ArcadeDuel {
    override var accent: UInt32 { 0xffbb5f }
    override var home: String { "BOGARD  /  SOUTH TOWN" }
    override var rival: String { "HOWARD" }
    override var caption: String { ["PORT TOWN   ·   码头栈桥","NIGHT RAIL   ·   货运月台","HIGH TIDE   ·   海港决战"][level-1] }
    override func feet(_ f: DuelActor) -> Double {
        let p = Double(f.transit)/23, shift = f.lane == 0 ? -62*p : -62*(1-p)
        return 428+shift-sin(p*Double.pi)*25-f.z
    }
    override func differentPlane(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) -> Bool {
        if o.transit > 5 && !m.wide { return true }
        return f.lane != o.lane
    }
    override func commands(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {
        guard f.ready, f.transit == 0 else { return }
        if i.punch && i.down {
            f.lane = 1-f.lane; f.transit = 23
            f.x += f.face*30
            tone(262); f.start(DuelMove("CROSS DIVE",132,17,14,17,wide:true))
        } else if i.upTap {
            f.lane = 1-f.lane; f.transit = 23; f.announce("LINE SHIFT"); tone(350,0.05,0.12)
        } else if i.punch {
            f.start(DuelMove("JAB",85,8,4,6))
        } else if i.kick {
            f.start(DuelMove("BURN KNUCKLE",134,16,13,17))
            f.x += f.face*12
        }
    }
    override func cpu(_ f: DuelActor, _ o: DuelActor) -> DuelInput {
        var i = super.cpu(f,o)
        if f.lane != o.lane && clock % (50-9*level) == 1 {
            if abs(f.x-o.x) < 145 { i.down = true; i.punch = true } else { i.upTap = true }
        } else if clock % (229-43*level) == 0 && o.action != nil { i.upTap = true }
        return i
    }
    override func backdrop(_ c: Canvas) {
        let night = level == 2
        c.rect(0,0,960,540,night ? 0x28254e : 0x8a4c68)
        for j in 0..<7 { c.rect(0,90+Double(j)*22,960,22,night ? 0x796099 : 0xf6ba86,Double(j+1)*0.08) }
        c.circle(750,162,52,night ? 0xf6e8bc : 0xffca85)
        for j in 0..<18 {
            let x = Double(j)*58, h = Double((j*43)%88)
            c.rect(x,285-h,46,h+20,0x39324d)
            for n in 0..<3 { c.rect(x+6+Double(n)*12,293-h,4,8,0xfccb80) }
        }
        c.rect(0,294,960,85,0x405c75)
        for j in 0..<28 {
            let x = Double((j*113)%930), y = Double(301+(j*13)%42)
            c.rect(x,y,19+Double(j%6)*5,2,0x9fa8b5)
        }
        c.line(93,300,93,112,12,0x302d43); c.line(93,112,260,172,9,0x302d43)
        c.line(94,153,255,172,4,0x302d43); c.line(220,158,220,209,2,0x302d43)
        c.rect(194,209,52,25,0x9c705b)
        for lane in 0...1 {
            let y = 346+Double(lane)*65
            c.rect(0,y,960,39,0x674957)
            for j in 0..<21 { c.line(Double(j)*49,y+1,Double(j)*49-10,y+37,2,0x3f3443) }
            c.rect(0,y+30,960,6,0xd79f78)
        }
        c.rect(0,448,960,49,0x302938)
        for j in 0..<10 { c.line(Double(j)*108,492,Double(j)*108+60,447,6,0x9c705f) }
    }
    override func character(_ c: Canvas, _ f: DuelActor, _ player: Bool) {
        let x = f.x, y = feet(f), s = f.face
        body(c,f,player,player ? 0xcc473f : 0xddd0a3)
        if player {
            c.rect(x-12,y-119,26,9,0xc53938); c.rect(x-13+(s > 0 ? 8 : -12),y-112,30,4,0xfce5cc)
            c.line(x-4*s,y-65,x-8*s,y-45,5,0xf2eadb)
            c.line(x-8*s,y-107,x-18*s,y-89,6,0xf4c487)
        } else { c.line(x-11*s,y-73,x+7*s,y-48,6,0xc6493c); c.rect(x-13,y-49,26,5,0x603449) }
        if let m = f.action, f.age >= m.windup-4 {
            c.line(x+20*s,y-60,x+(m.reach-12)*s,y-63,6,0xf8d2a0,0.8)
            c.line(x+26*s,y-54,x+(m.reach-25)*s,y-56,2,0xffffff)
        }
    }
}

private struct KiBall {
    var x: Double, dx: Double, isA: Bool, large: Bool
}
private final class SpiritDuel: ArcadeDuel {
    override var hitPitch: Double { 151 }
    override var voice: Int { 1 }
    var balls: [KiBall] = []
    override var accent: UInt32 { 0xf2cf65 }
    override var home: String { "RYO  /  KYOKUGEN" }
    override var rival: String { "ROBERT" }
    override var meterName: String { "气力" }
    override var caption: String { ["TIGER GYM   ·   极限流道场","WATERFALL   ·   瀑下修行","GOLDEN GATE   ·   金狮门"][level-1] }
    override var extraKey: String { balls.map { "\(Int($0.x)):\($0.isA)" }.joined(separator:",") }
    override func newRound() { balls.removeAll(keepingCapacity:true) }
    override func commands(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {
        guard f.ready else { return }
        if i.punch && i.kick && f.meter >= 53 {
            tone(477,0.18); f.meter -= 53; f.cooldown = 46; f.announce("覇王翔吼拳")
            balls.append(KiBall(x:f.x+28*f.face,dx:5.7*f.face,isA:f === a,large:true))
        } else if i.kick && f.meter >= 21 {
            tone(349,0.12); f.meter -= 21; f.cooldown = 30; f.announce("虎煌拳")
            balls.append(KiBall(x:f.x+25*f.face,dx:4.6*f.face,isA:f === a,large:false))
        } else if i.upTap {
            o.meter = max(0,o.meter-(abs(f.x-o.x)<190 ? 17 : 10)); f.cooldown = 30
            tone(212,0.10); f.announce("挑発"); o.announce("気力 ↓")
        } else if i.punch { f.start(DuelMove("正拳突き",92,10,5,9)) }
        else if i.kick { f.start(DuelMove("前蹴り",116,11,10,13)) }
        else if i.down {
            f.meditate = true; f.guardOn = false; f.meter = min(100,f.meter+0.42)
        }
    }
    override func cpu(_ f: DuelActor, _ o: DuelActor) -> DuelInput {
        var i = super.cpu(f,o)
        if level > 1 && f.meter < 23 && abs(f.x-o.x)>110 { i.down = true }
        if clock % (209-25*level) == 4 { i.upTap = true; i.kick = false }
        if level == 3 && abs(f.x-o.x)>100 && f.meter > 65 && clock % 74 == 2 {
            i.punch = true; i.kick = true
        }
        return i
    }
    override func specialStep() {
        var kept: [KiBall] = []
        for var p in balls {
            p.x += p.dx
            if let n = kept.firstIndex(where: { $0.isA != p.isA && abs($0.x-p.x) < 25 }) {
                let other = kept.remove(at:n)
                if other.large != p.large { kept.append(other.large ? other : p) }
                continue
            }
            let target = p.isA ? b : a, source = p.isA ? a : b
            if abs(target.x-p.x) < (p.large ? 34.0 : 22.0) {
                let guardOn = target.guardOn
                resolve(source,target,DuelMove("気弾",100,p.large ? 28 : 14,1,1))
                if guardOn { target.hp = max(0,target.hp-(p.large ? 4 : 1)) }
            } else if (-40...1000).contains(p.x) { kept.append(p) }
        }
        balls = kept
    }
    override func backdrop(_ c: Canvas) {
        c.rect(0,0,960,540,0x372b32); c.rect(0,85,960,294,0xa9664d)
        for k in 0..<9 {
            let x = Double(k)*120
            c.rect(x+8,100,103,192,0xedd5a3); c.rect(x+55,101,5,191,0x9a6953)
            for j in 1...4 { c.rect(x+8,100+Double(j)*38,103,3,0xba8d68) }
            c.rect(x,82,8,311,0x663d37)
        }
        c.rect(383,109,194,134,0x6b4940); c.rect(391,117,178,116,0xdfce99)
        c.circle(482,172,46,0xc4744b); c.text(["虎","龍","心"][level-1],455,140,48,0x4f3836)
        c.rect(0,300,960,64,0x533a3a)
        for k in 0..<12 { c.rect(Double(k)*86,317,78,37,0x825449) }
        c.rect(0,364,960,133,0xb68859)
        for k in -4..<15 { c.line(480+Double(k)*70,365,480+Double(k)*139,498,2,0x845b42) }
        for yy in [381.0,409,450,483] { c.rect(0,yy,960,2,0x99714f) }
    }
    override func character(_ c: Canvas, _ f: DuelActor, _ player: Bool) {
        let x = f.x, y = feet(f)+(f.meditate ? 14 : 0), s = f.face
        body(c,f,player,player ? 0xe7913c : 0x4779a4)
        c.line(x-12*s,y-72,x+5*s,y-50,6,0xf7d491)
        c.rect(x-13,y-50,27,5,0x313447); c.line(x,y-47,x+12*s,y-31,4,0x383444)
        if f.meditate {
            for k in 0..<3 {
                let offset = Double((clock/3+k*17)%49)
                c.line(x+Double(k-1)*23,y-19-offset,x+Double(k-1)*23,y-26-offset,3,0xffdc65)
            }
        }
    }
    override func effects(_ c: Canvas) {
        for p in balls {
            let radius = p.large ? 24.0 : 13.0, s = p.dx > 0 ? 1.0 : -1.0
            let hue: UInt32 = p.isA ? 0xffc84b : 0x74cbea
            c.line(p.x-47*s,343,p.x,343,radius*1.3,hue,0.55)
            c.circle(p.x,342,radius+6,hue,0.3); c.circle(p.x,342,radius,hue)
            c.circle(p.x+3*s,341,radius*0.54,0xfff2d4)
        }
    }
}

private final class MoonDuel: ArcadeDuel {
    override var hitPitch: Double { 460 }
    override var voice: Int { 2 }
    override var accent: UInt32 { 0xe0c893 }
    override var home: String { "楓   /   KAEDE" }
    override var rival: String { "守矢   /   MORIYA" }
    override var caption: String { ["薄暮   /   The maple bridge","雪見   /   Lanterns in snow","満月   /   Duel below the moon"][level-1] }
    override func commands(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {
        if f.speedStyle && f.chainWindow > 0 && f.chain < 3 && f.stun == 0 && (i.punch || i.kick) {
            let next = f.chain+1
            f.chainWindow = 0; f.cooldown = 0
            f.x += 8*f.face
            f.start(DuelMove(i.kick ? "連 · 斬上" : "連 · 袈裟",128,next+5,4,next*4,lift:i.kick ? 3.7 : 0))
            return
        }
        guard f.ready else { return }
        if i.upTap { f.speedStyle.toggle(); tone(f.speedStyle ? 587 : 392,0.12); f.cooldown = 14; f.announce(f.speedStyle ? "剣質 · 技" : "剣質 · 力"); return }
        if i.downTap { f.parry = 10; f.cooldown = 32; f.announce("弾きの構え"); return }
        let counter = f.riposte > 0
        if i.kick {
            f.start(DuelMove(counter ? "一閃" : (f.speedStyle ? "流星" : "雷鳴"),150,counter ? 32 : (f.speedStyle ? 12 : 23),counter ? 3 : (f.speedStyle ? 11 : 17),counter ? 10 : 22,armorBreak:counter))
        } else if i.punch {
            f.start(DuelMove("居合",123,counter ? 19 : (f.speedStyle ? 7 : 12),f.speedStyle ? 4 : 8,9))
        }
    }
    override func landed(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) {
        if f.speedStyle { f.chain = min(3,f.chain+1); f.chainWindow = 25 }
        if f.riposte > 0 { f.riposte = 0 }
    }
    override func cpu(_ f: DuelActor, _ o: DuelActor) -> DuelInput {
        var i = super.cpu(f,o)
        if clock % (level == 2 ? 400 : 650) == 3 { i.upTap = true }
        if level >= 2, let m = o.action, m.windup-o.age < 7, m.windup-o.age > 1,
           (clock + round) % (level == 3 ? 3 : 6) == 1 { i.downTap = true }
        if f.chainWindow > 0 && clock % 9 == 1 { i.punch = true }
        if f.riposte > 0 { i.kick = true }
        return i
    }
    override func backdrop(_ c: Canvas) {
        c.rect(0,0,960,540,level == 2 ? 0x63738a : 0x253953)
        c.circle(707,155,54,0xf1e2bb)
        for j in 0..<27 {
            let x = Double(j)*43, y = Double(238+(j*29)%37)
            c.circle(x,y,37,0x42516a)
            c.rect(x-36,y,74,310-y,0x42516a)
        }
        for j in 0..<8 {
            let x = Double(j)*150-24
            c.line(x,352,x+19,117,8,0x263c4e); c.line(x+12,205,x+59,139,4,0x263c4e)
            for k in 0..<12 {
                let xx = x+Double((k*13)%85)-12, yy = 121+Double((k*19)%54)
                c.circle(xx,yy,Double(4+k%4),level == 2 ? 0xd4e4e3 : 0xb35a58,0.89)
            }
        }
        c.rect(0,319,960,18,0x76494a)
        for j in 0..<14 { c.rect(Double(j)*76,309,11,67,0x683d40); c.circle(Double(j)*76+5,308,7,0xb59c73) }
        c.rect(0,371,960,124,0x83665d)
        for j in 0..<30 {
            let x = Double(j)*43
            c.line(x,372,x-51,493,2,0x624a4b)
        }
        c.rect(0,459,960,7,0xac8d74)
        for j in 0..<11 {
            let x = Double((j*177+clock/(4+j%3))%970)
            let y = Double(95+(j*43+clock/(4+j%4))%310)
            c.line(x,y,x+5,y+2,2,level == 2 ? 0xffffff : 0xe98b74)
        }
    }
    override func character(_ c: Canvas, _ f: DuelActor, _ player: Bool) {
        let x = f.x, y = feet(f), s = f.face
        body(c,f,player,player ? 0x658da9 : 0xa75c70)
        c.line(x-12*s,y-71,x+9*s,y-48,5,0xd9dcce)
        c.rect(x-15,y-50,30,7,0x413b4f)
        c.line(x-4*s,y-47,x-21*s,y-16,10,player ? 0x364a68 : 0x49354e)
        c.line(x-8*s,y-49,x-37*s,y-17,4,0x49424d)
        let h = x+(23+41*min(1, Double(f.age+1)/Double(max(1,f.action?.windup ?? 99))))*s, v = y-89
        let m = f.action
        let swing = m.map { max(0,min(1, Double(f.age)/Double(max(1,$0.windup)))) } ?? 0
        let angle = f.parry > 0 ? -1.5 : -0.85+swing*1.13
        let len = swing > 0 ? 77.0 : 65.0
        c.line(h-9*s,v+5,h,v,5,0x925f4d)
        c.line(h,v,h+s*cos(angle)*len,v+sin(angle)*len,4,0xdbede8)
        c.line(h-3*s,v-6,h+3*s,v+5,4,0xceb779)
        if f.parry > 0 { c.line(h+13*s,v-77,h+20*s,v+3,3,0x7ee6da) }
        if f.riposte > 0 { c.circle(h,v,8,0xfdeaa7,0.8) }
        c.text(f.speedStyle ? "技" : "力",x-12,y+9,17,accent)
    }
}

private final class IronDuel: ArcadeDuel {
    override var hitPitch: Double { 165 }
    override var voice: Int { 3 }
    override var accent: UInt32 { 0x8cdeee }
    override var home: String { "JIN  /  IRON FIST" }
    override var rival: String { "HWOARANG" }
    override var caption: String { ["CITY ROOF   ·   钢城楼顶","NIGHT DOME   ·   夜间擂台","KING OF IRON FIST   ·   决战"][level-1] }
    override func feet(_ f: DuelActor) -> Double { 409-f.z-18*sin(Double.pi*Double(f.sidestep)/24) }
    override func differentPlane(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) -> Bool {
        o.sidestep > 4 && !m.wide
    }
    override func commands(_ f: DuelActor, _ o: DuelActor, _ i: DuelInput) {
        guard f.ready else { return }
        if i.upTap {
            tone(175,0.05,0.12); f.sidestep = 24; f.cooldown = 26; f.announce("SIDE STEP")
        } else if i.punch && i.down {
            f.start(DuelMove("RP · 风神拳",112,13,10,12,lift:7.9))
        } else if i.punch {
            f.start(DuelMove("LP · 刺拳",86,7,3,5))
        } else if i.kick && i.down {
            f.start(DuelMove("RK · 横扫",122,12,12,15,wide:true))
        } else if i.kick {
            f.start(DuelMove("LK · 旋踢",127,14,9,12))
        }
    }
    override func landed(_ f: DuelActor, _ o: DuelActor, _ m: DuelMove) {
        if o.z > 0 {
            // Decaying lift makes a juggle finite even with perfect jab timing.
            f.chain = min(6,f.chain+1); f.chainWindow = 64
            if f.chain > 1 {
                o.vz = max(-2,min(o.vz,4.7-Double(f.chain)*1.3))
                o.x += f.face*Double(f.chain)*4
            }
            tone(215+Double(f.chain)*52,0.08); f.announce("AIR · \(f.chain) HIT")
        }
    }
    override func cpu(_ f: DuelActor, _ o: DuelActor) -> DuelInput {
        var i = super.cpu(f,o)
        if i.punch && (clock/(67-level*8))%3 == 0 { i.down = true }
        if o.z > 2 && level > 1 { i.axis = f.face; i.punch = clock%12==0 }
        if i.kick && (o.sidestep > 4 || clock%3 == 1) { i.down = true }
        if level == 3 && o.action != nil && clock%13 == 4 { i.upTap = true }
        return i
    }
    override func backdrop(_ c: Canvas) {
        c.rect(0,0,960,540,level == 1 ? 0x41506a : 0x222a45)
        for j in 0..<20 {
            let h = Double(48+(j*37)%112), x = Double(j)*53
            c.rect(x,311-h,51,h,0x273747)
            for k in 0..<5 {
                c.rect(x+6+Double(k%3)*12,319-h+Double(k/3)*18,7,4,0xc5aa7b)
            }
        }
        c.rect(0,316,960,177,0x596474)
        for j in -12...12 {
            c.line(480+Double(j)*52,318,480+Double(j)*162,494,2,0x3d4c5e)
        }
        for y in [330.0,351,381,419,465] { c.line(0,y,960,y,2,0x3b485a) }
        c.rect(0,285,960,3,0x8499a6)
        for j in 0..<19 {
            let x = Double(j)*55
            c.line(x,232,x+52,315,1,0x8394a3); c.line(x,315,x+52,232,1,0x8394a3)
        }
        c.rect(0,230,960,5,0x637784)
        for j in 0..<6 { c.rect(Double(j)*190,221,6,98,0x607788) }
        c.rect(436,218,88,28,0x273c4b); c.text("IRON  03",448,221,15,0xafebe4)
        for j in 0..<15 {
            let x = Double(j)*72
            c.line(x,482,x+27,466,7,0xf3bd65)
        }
    }
    override func character(_ c: Canvas, _ f: DuelActor, _ player: Bool) {
        let x = f.x, y = feet(f), s = f.face
        body(c,f,player,player ? 0x44546f : 0x9b635c)
        c.line(x-12*s,y-46,x-20*s,y-17,7,player ? 0xac4947 : 0xc8c7b6)
        c.line(x-15*s,y-33,x-10*s,y-40,4,0xf4a35e)
        if player {
            for j in 0..<4 { c.line(x-7+Double(j)*4,y-115,x-14+Double(j)*4,y-123-Double(j%2)*3,4,0x222d3b) }
        } else { c.rect(x-11,y-117,21,6,0xa14d35); c.rect(x-10,y-112,20,3,0xe1cdb3) }
        guard let move = f.action else { return }
        let ext = min(1.0,Double(f.age+1)/Double(max(1,move.windup))), reach = (move.reach-27)*ext
        let kick = move.title.hasPrefix("LK") || move.title.hasPrefix("RK")
        let sy = y-(kick ? 37 : 63)
        let ey = y-(move.wide ? 19 : (move.lift > 0 ? 89 : 62))
        c.line(x+s*7,sy,x+s*(21+reach),ey,kick ? 10 : 7,player ? 0x45435c : 0xb69984)
        c.circle(x+s*(21+reach),ey,kick ? 6 : 8,player ? 0xc94c43 : 0x493438)
    }
}
