import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum First {
    static let games: [Cartridge] = FSchool.allCases.map { school in
        Cartridge(school.id, school.title, school.english, "对战格斗", school.help,
                  make: { FirstDuel(school, $0) }, demo: { school.demo($0) })
    }
}

private enum FSchool: Int, CaseIterable, Sendable {
    case spirit, wing, street, katana
    var id: String { "pack02-0\(rawValue + 1)" }
    var title: String {
        switch self { case .spirit: return "死神VS火影"; case .wing: return "拳皇Wing"; case .street: return "街头霸王II"; case .katana: return "侍魂" }
    }
    var english: String {
        switch self { case .spirit: return "Bleach vs Naruto"; case .wing: return "The King of Fighters Wing"; case .street: return "Street Fighter II"; case .katana: return "Samurai Shodown" }
    }
    var tip: String {
        switch self {
        case .spirit: return "下＋轻击挑空　重技瞬步追身　下＋重技召唤援护"
        case .wing: return "轻点上小跳　下＋轻击扫腿　轻击命中后按重技超取消"
        case .street: return "下→前＋轻击波动拳　蓄后→前＋重技冲锋　下＋重技升龙"
        case .katana: return "轻击试探　重技拔刀　下＋重技弹刀　靠近落刀按下拾取"
        }
    }
    var help: String { "左右移动，向后防守，上跳，下蹲。\(tip)。任意二号手柄键加入双打，三局两胜。" }
    func demo(_ t: Int) -> InputFrame {
        var h: Set<Button> = [], p: Set<Button> = []
        switch self {
        case .spirit:
            if t < 69 { h.insert(.right) }
            if t == 22 { p.insert(.alt) }
            if t == 42 || t == 78 { h.insert(.down); p.insert(.action) }
            if t == 108 { h.insert(.down); p.insert(.alt) }
        case .wing:
            if t < 78 { h.insert(.right) }
            if t == 21 { p.insert(.up); h.insert(.up) }
            if t == 46 || t == 75 || t == 105 { p.insert(.action) }
            if t == 55 || t == 83 { p.insert(.alt) }
        case .street:
            if t < 12 || (t > 48 && t < 95) { h.insert(.right) }
            if (12..<22).contains(t) { h.insert(.down) }
            if t == 22 || t == 83 { h.insert(.right); p.insert(.action) }
            if t == 106 { h.insert(.down); p.insert(.alt) }
        case .katana:
            if t < 56 { h.insert(.right) }
            if t == 38 || t == 98 { p.insert(.alt) }
            if t == 79 { p.insert(.action) }
        }
        return InputFrame(held: h, pressed: p)
    }
}

private enum FMove: String {
    case jab, sweep, kick, launcher, flash, assist, superRush, bolt, rising, charge, slash, parry, fist
}
private struct FStrike {
    let move: FMove
    let startup, active, recovery: Int
    let reach: Double
    let damage: Int
    init(_ move: FMove, _ startup: Int, _ active: Int, _ recovery: Int, _ reach: Double, _ damage: Int) {
        self.move = move; self.startup = startup; self.active = active; self.recovery = recovery
        self.reach = reach; self.damage = damage
    }
}
private final class FDuelist {
    var x: Double, height = 0.0, vy = 0.0, push = 0.0, facing = 1.0
    var hp = 100, meter = 50, wins = 0, stun = 0, grace = 0, chain = 0
    var confirm = 0, wind = 0, back = 0, storedBack = 0, storedDown = 0, blockAge = 0
    var swing: FStrike?, armed = true, swordX = 0.0, touched = false
    var crouch = false, guarding = false, walking = false, shortHop = false
    init(_ x: Double) { self.x = x }
    func position(_ start: Double, _ side: Double) {
        x = start; facing = side; height = 0; vy = 0; push = 0
        hp = 100; meter = 50; stun = 0; grace = 0; chain = 0; confirm = 0; wind = 0
        back = 0; storedBack = 0; storedDown = 0; blockAge = 0
        armed = true; swing = nil; touched = false; crouch = false; guarding = false; walking = false
        shortHop = false
    }
    var key: String { "\(Int(x)),\(Int(height)),\(hp),\(meter),\(wins),\(armed),\(swing?.move.rawValue ?? "-"),\(chain)" }
}
private struct FOrb {
    var x, height, speed: Double
    let owner: Int, damage: Int, spirit: Bool
}
private struct FPad {
    var dir = 0, up = false, down = false, jump = false, jab = false, heavy = false
    init() {}
    init(_ input: InputFrame, second: Bool) {
        let keys = input.held.union(input.pressed)
        let left: Button = second ? .p2Left : .left, right: Button = second ? .p2Right : .right
        let lift: Button = second ? .p2Up : .up, duck: Button = second ? .p2Down : .down
        dir = (keys.contains(right) ? 1 : 0) - (keys.contains(left) ? 1 : 0)
        up = keys.contains(lift); down = keys.contains(duck); jump = input.pressed.contains(lift)
        jab = input.pressed.contains(second ? .p2Action : .action)
        heavy = input.pressed.contains(second ? .p2Alt : .alt)
        if !second { jab = jab || input.pressed.contains(.click); heavy = heavy || input.pressed.contains(.secondary) }
    }
}

private final class FirstDuel: ArcadeGame, ArcadeAudioSource {
    private var tones: [ArcadeTone] = []
    func drainAudioEvents() -> [ArcadeTone] {
        let pending = tones
        tones.removeAll(keepingCapacity: true)
        return pending
    }
    private func chime(_ hz: Double, _ duration: Double, _ gain: Double, _ voice: Int) {
        if tones.count >= 12 { tones.removeFirst() }
        tones.append(ArcadeTone(hz,duration,gain,voice))
    }
    let school: FSchool, tier: Int
    let a = FDuelist(334), b = FDuelist(626)
    var orbs: [FOrb] = []
    var outcome = Outcome.playing, score = 0, ticks = 0, roundTick = 0
    var pause = 0, freeze = 0, two = false, flash = 0
    var hitX = 0.0, hitY = 0.0, label = "", labelLife = 0
    init(_ school: FSchool, _ level: Int) { self.school = school; tier = min(3, max(level, 1)); b.facing = -1 }
    var stateKey: String { "\(school.rawValue)|\(tier)|\(a.key)|\(b.key)|\(orbs.map {Int($0.x)})|\(two)|\(outcome.rawValue)" }
    func say(_ text: String) { label = text; labelLife = 74 }
    func cpu() -> FPad {
        var p = FPad()
        let forward = b.x > a.x ? -1 : 1, distance = abs(b.x - a.x)
        let pace = 49 - tier * 7, beat = roundTick / pace
        let react = roundTick % pace == 4 || roundTick % pace == 8 + (3 - tier) * 2
        let target = (school == .katana ? 117.0 : (school == .street && beat % 5 == 3 ? 185.0 : 65.0))
        let alert = a.swing != nil && distance < 142 && (beat + tier) % 4 != 0
        p.dir = alert ? -forward : (distance > target ? forward : 0)
        if tier > 1, let orb = orbs.first(where: { $0.owner == 0 && abs($0.x - b.x) < 120 }) {
            p.jump = orb.speed * (b.x - orb.x) > 0; p.up = p.jump
        }
        switch school {
        case .spirit:
            p.heavy = react && (distance > 130 || beat % 4 == 2)
            p.down = beat % 4 == 2 || (distance < 82 && beat % 3 == 0)
            p.jab = react && !p.heavy && distance < 116
        case .wing:
            p.jump = p.jump || (distance > 95 && distance < 200 && beat % 4 == 1 && react)
            p.up = p.jump; p.jab = react && distance < 122
            p.heavy = b.confirm > 0 || (react && !p.jab && distance < 134)
            p.down = beat % 4 == 0
        case .street:
            if distance > 115 && beat % 4 == 0 { p.down = true }
            if b.storedDown > 0 && !p.down && distance > 110 { p.dir = forward; p.jab = true }
            p.jab = p.jab || (react && distance < 92)
            p.heavy = react && distance < 132 && beat % 3 == 2
            p.down = p.down || (a.height > 15 && distance < 130)
        case .katana:
            p.down = !b.armed || alert
            p.heavy = (react && distance < 150 && beat % 3 != 1) || (alert && tier == 3 && react)
            p.jab = react && !p.heavy && distance < 111
            if !b.armed && abs(b.swordX - b.x) > 24 { p.dir = b.swordX > b.x ? 1 : -1; p.down = false }
        }
        return p
    }
    func step(_ input: InputFrame) {
        let p2: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        if !input.held.union(input.pressed).isDisjoint(with: p2) { two = true }
        guard outcome == .playing else {
            if input.pressed.contains(.action) || input.pressed.contains(.click) {
                a.wins = 0; b.wins = 0; score = 0; outcome = .playing; resetRound()
            }
            return
        }
        ticks += 1; labelLife = max(0,labelLife-1); flash = max(0,flash-1)
        if pause > 0 { pause -= 1; if pause == 0 { resetRound() }; return }
        if freeze > 0 { freeze -= 1; return }
        roundTick += 1
        a.facing = b.x >= a.x ? 1 : -1; b.facing = -a.facing
        let one = FPad(input,second:false), other = two ? FPad(input,second:true) : cpu()
        advance(a, b, one, 0); advance(b, a, other, 1)
        separate()
        let firstHit = contact(a,b), secondHit = contact(b,a)
        if let firstHit { impact(a,b,0,firstHit) }
        if let secondHit { impact(b,a,1,secondHit) }
        var kept: [FOrb] = []
        for var orb in orbs {
            orb.x += orb.speed
            let target = orb.owner == 0 ? b : a, source = orb.owner == 0 ? a : b
            if abs(orb.x - target.x) < 28 && abs(orb.height - (target.height + (target.crouch ? 32 : 53))) < 38 {
                impact(source,target,orb.owner,FStrike(orb.spirit ? .assist : .bolt,0,1,0,0,orb.damage))
            } else if orb.x > 12 && orb.x < 948 { kept.append(orb) }
        }
        orbs = kept
        if a.hp <= 0 || b.hp <= 0 || roundTick >= 99 * 120 {
            if a.hp == b.hp {
                pause = 105
                say(a.hp == 0 ? "双方倒地 · 本局重赛" : "同血平局 · 本局重赛")
                return
            }
            let winner = a.hp > b.hp ? a : b
            winner.wins += 1
            if winner === a { score += 700 + a.hp * 3 }
            if winner.wins == 2 { outcome = winner === a ? .won : .lost }
            else { pause = 105 }
            say(winner === a ? "一方取胜" : "二方取胜")
        }
    }
    func resetRound() {
        a.position(334,1); b.position(626,-1); orbs = []; roundTick = 0; pause = 0; freeze = 0; flash = 0
        say("第 \(a.wins + b.wins + 1) 局")
    }
    func separate() {
        let gap = abs(a.x-b.x)
        if abs(a.height-b.height) < 70 && gap < 41 {
            let n = (41-gap)*0.5
            a.x -= a.facing*n; b.x -= b.facing*n
        }
        a.x = min(913,max(47,a.x)); b.x = min(913,max(47,b.x))
    }

    func advance(_ f: FDuelist, _ rival: FDuelist, _ p: FPad, _ owner: Int) {
        f.confirm = max(0,f.confirm-1); f.grace = max(0,f.grace-1)
        f.storedDown = max(0,f.storedDown-1); f.storedBack = max(0,f.storedBack-1)
        let forward = Double(p.dir)*f.facing > 0, retreat = Double(p.dir)*f.facing < 0
        if p.down { f.storedDown = 21 }
        f.back = retreat ? min(80,f.back+1) : 0
        if f.back >= 28 { f.storedBack = 15 }
        f.x += f.push; f.push *= 0.83
        if f.height > 0 || f.vy > 0 {
            if f.shortHop && !p.up && f.vy > 3.2 { f.vy = 3.2; f.shortHop = false }
            f.height = max(0,f.height + f.vy); f.vy -= 0.27
            if f.height == 0 { f.vy = 0; f.shortHop = false; f.chain = 0 }
        }
        f.walking = false; f.guarding = false; f.crouch = false
        if f.stun > 0 { f.stun -= 1; f.blockAge = 0; return }
        if let current = f.swing {
            f.wind += 1
            if current.move == .superRush && f.wind < current.startup + current.active { f.x += 3.8 * f.facing }
            if current.move == .charge && f.wind < current.startup + current.active { f.x += 4.9 * f.facing }
            if current.move == .flash && f.wind < 11 { f.x += f.facing * 12.0 }
            if f.wind >= current.startup + current.active + current.recovery { f.swing = nil }
        }
        let cancel = f.confirm > 0 && f.swing != nil
        if school == .wing && cancel && p.heavy && f.meter >= 40 {
            f.meter -= 40; begin(f,FStrike(.superRush,2,19,29,113,27)); say("超必杀 · 翔焰"); return
        }
        if school == .spirit && cancel && p.heavy && !p.down && f.meter >= 18 {
            f.height = rival.height; f.vy = max(0,rival.vy); f.meter -= 18
            begin(f,FStrike(.flash,6,11,14,98,13)); f.grace = 10; say("瞬步追击"); return
        }
        guard f.swing == nil else { f.blockAge = 0; return }
        f.guarding = retreat && f.height == 0
        f.blockAge = f.guarding ? min(100,f.blockAge+1) : 0
        f.crouch = p.down && f.height == 0
        if school == .katana && !f.armed && f.crouch && abs(f.swordX-f.x) < 40 {
            f.armed = true; say("收刀归手")
        }
        if p.jump && f.height == 0 {
            f.vy = school == .spirit ? 9.1 : 8.0; f.height = 1; f.shortHop = school == .wing
            f.crouch = false; f.guarding = false
        }
        let speed = school == .katana ? 1.7 : (school == .spirit ? 3.05 : 2.5)
        f.walking = p.dir != 0 && !f.crouch
        if f.walking { f.x += Double(p.dir) * speed * (retreat ? 0.78 : 1) }
        guard p.jab || p.heavy else {
            if school == .spirit && ticks % 14 == 0 { f.meter = min(100,f.meter+1) }
            return
        }
        let strike: FStrike
        switch school {
        case .spirit:
            if p.heavy && p.down && f.meter >= 32 {
                f.meter -= 32
                orbs.append(FOrb(x:f.x-70*f.facing,height:63,speed:f.facing*4.5,owner:owner,damage:15,spirit:true))
                say("影分身援护"); strike = FStrike(.assist,12,1,13,0,0)
            } else if p.heavy && f.meter >= 18 {
                f.meter -= 18; f.grace = 10; strike = FStrike(.flash,7,10,18,86,13)
            } else if p.down { strike = FStrike(.launcher,7,7,19,97,12) }
            else { strike = FStrike(.jab,4,8,12,94,8) }
        case .wing:
            if p.heavy { strike = FStrike(.kick,10,7,17,126,13) }
            else if p.down { strike = FStrike(.sweep,5,7,17,102,9) }
            else { strike = FStrike(.jab,f.height > 0 ? 2 : 4,9,12,86,8) }
        case .street:
            if p.heavy && f.storedBack > 0 && forward {
                f.storedBack = 0; strike = FStrike(.charge,3,19,23,101,21); say("蓄力冲锋")
            } else if p.jab && f.storedDown > 0 && !p.down && forward {
                f.storedDown = 0; strike = FStrike(.bolt,5,1,29,0,0)
                orbs.append(FOrb(x:f.x+49*f.facing,height:f.height+48,speed:f.facing*4.2,owner:owner,damage:13,spirit:false))
                say("波动拳")
            } else if p.down && p.heavy {
                f.height += 1; f.vy = 6.8; f.grace = 9
                strike = FStrike(.rising,2,16,26,91,19); say("升龙拳")
            } else if p.heavy { strike = FStrike(.kick,9,9,18,127,15) }
            else { strike = FStrike(p.down ? .sweep : .jab,4,8,13,p.down ? 99 : 83,9) }
        case .katana:
            if p.down && p.heavy { strike = FStrike(.parry,1,15,31,0,0) }
            else if !f.armed { strike = FStrike(.fist,3,4,13,58,5) }
            else if p.heavy {
                let enraged = f.meter >= 85
                if enraged { f.meter = 0; say("怒 · 一闪") }
                strike = FStrike(.slash,19,6,39,160,enraged ? 46 : 30)
            } else { strike = FStrike(.jab,6,6,21,118,12) }
        }
        begin(f,strike)
    }
    func begin(_ f: FDuelist, _ strike: FStrike) {
        switch strike.move {
        case .flash, .assist, .launcher: chime(748,0.085,0.15,2)
        case .superRush: chime(494,0.14,0.18,1)
        case .bolt, .rising, .charge: chime(311,0.105,0.16,1)
        case .slash: chime(231,0.075,0.19,3)
        case .parry: chime(912,0.055,0.12,2)
        default: break
        }
        f.swing = strike; f.wind = 0; f.touched = false; f.confirm = 0; f.guarding = false
    }
    func contact(_ src: FDuelist, _ dst: FDuelist) -> FStrike? {
        guard let s = src.swing, s.damage > 0, !src.touched, src.wind >= s.startup,
              src.wind < s.startup + s.active, abs(src.x-dst.x) <= s.reach,
              abs(src.height-dst.height) <= (s.move == .rising || s.move == .launcher ? 108 : 68)
        else { return nil }
        if s.move == .sweep && dst.height > 18 { return nil }
        src.touched = true
        return s
    }
    func impact(_ src: FDuelist, _ dst: FDuelist, _ owner: Int, _ s: FStrike) {
        guard dst.grace == 0 else { return }
        hitX = dst.x-src.facing*12; hitY = 394-dst.height; flash = 17
        if school == .katana, dst.swing?.move == .parry, (1...15).contains(dst.wind) {
            if src.armed { src.swordX = min(888,max(72,src.x-src.facing*100)); src.armed = false }
            src.stun = 32; src.swing = nil; dst.meter = min(100,dst.meter+14); freeze = 8
            chime(1175,0.145,0.20,2); say("白刃取 · 缴械"); return
        }
        let low = s.move == .sweep, aerial = src.height > 24
        let blocked = dst.guarding && (!low || dst.crouch) && (!aerial || !dst.crouch)
        if blocked {
            dst.hp = max(1,dst.hp - (s.move == .bolt || s.move == .superRush ? 2 : 0))
            dst.push = src.facing * 1.5
            if dst.blockAge < 9 { dst.meter = min(100,dst.meter+6) }
            chime(380 + Double(school.rawValue)*60,0.048,0.13,2); freeze = max(freeze,2); return
        }
        var damage = s.damage
        if dst.height > 0 { damage = max(3, damage - dst.chain*2); dst.chain += 1 }
        chime(96 + Double(school.rawValue)*18 + Double(damage),s.damage > 18 ? 0.115 : 0.062,0.19,3)
        dst.hp = max(0,dst.hp-damage); src.confirm = 19
        dst.meter = min(100,dst.meter + (school == .katana ? damage : 5))
        src.meter = min(100,src.meter + (school == .wing ? 14 : 7))
        dst.stun = s.move == .superRush ? 30 : 13; dst.push = src.facing * (s.damage > 18 ? 4.2 : 2.2)
        if s.move == .launcher || s.move == .rising || s.move == .superRush {
            dst.vy = 6.7; dst.height += 1
        } else if dst.height > 0 && school == .spirit { dst.vy = max(dst.vy,2.6) }
        dst.swing = nil
        if owner == 0 { score += damage * 10 + dst.chain * 20 }
        freeze = max(freeze, s.damage > 18 ? 8 : 4)
    }

    func poly(_ c: Canvas, _ pts: [(Double,Double)], _ color: UInt32) {
        guard let first = pts.first else { return }
        let g = c.context
        g.beginPath(); g.move(to: CGPoint(x:first.0,y:first.1))
        for pt in pts.dropFirst() { g.addLine(to: CGPoint(x:pt.0,y:pt.1)) }
        g.closePath(); g.setFillColor(c.color(color)); g.fillPath()
    }
    func stage(_ c: Canvas) {
        let t = Double(ticks)
        switch school {
        case .spirit:
            c.rect(0,0,960,540,0x293550); c.circle(738,155,58,0xffe6b8)
            c.circle(724,145,12,0xebcea5); c.circle(756,169,8,0xebcea5)
            for i in 0..<3 {
                let y = 244 + Double(i)*45
                poly(c,[(0,y+36),(86,y+10),(185,y+32),(299,y-38),(470,y+24),(602,y-12),(785,y+13),(960,y-50),(960,449),(0,449)],i == 0 ? 0x4c5971 : (i == 1 ? 0x364355 : 0x233244))
            }
            for i in 0..<8 {
                let x = Double(i)*144-38, y = Double((i*47)%77)+302
                c.rect(x,y,110,446-y,0x614b4b)
                for j in 0..<4 { c.rect(x+10+Double(j)*24,y+12,9,23,0xffc68c) }
                poly(c,[(x-14,y+2),(x+16,y-29),(x+83,y-29),(x+122,y+2)],0x202b39)
                c.line(x-14,y+3,x+122,y+3,4,0x788698)
            }
            c.rect(0,447,960,93,0x243043)
            for i in 0..<18 { c.line(Double(i)*61-40,448,Double(i)*62,539,3,0x455567) }
            for i in 0..<3 { c.line(0,455+Double(i)*17,960,455+Double(i)*17,2,0x657482) }
        case .wing:
            c.rect(0,0,960,540,0x29233c)
            for i in 0..<20 {
                let x = Double(i)*53-16, y = 180+Double((i*43)%111)
                c.rect(x,y,47,450-y,i%2 == 0 ? 0x40374d : 0x554058)
                for j in 0..<5 { c.rect(x+9,y+12+Double(j)*17,25,4,0xe8a486,0.65) }
            }
            for x in [69.0,888.0] {
                c.rect(x,104,12,343,0x161a2a)
                for j in 0..<5 { c.line(x,135+Double(j)*58,x+31,164+Double(j)*58,3,0x9a7a80) }
                c.line(x-40,124,x+40,124,6,0xb3a4af)
                for k in 0..<4 { c.circle(x-28+Double(k)*18,127,6,0xfada9d) }
            }
            c.rect(0,381,960,64,0x202234); c.rect(0,377,960,4,0xd57966)
            for i in 0..<34 {
                let x = Double(i)*30, y = 365+sin(t/23+Double(i)*4)*3
                c.circle(x,y,6,0x292037); c.rect(x-8,y+5,16,15,0x292037)
            }
            c.rect(0,446,960,94,0x454159)
            for i in 0..<12 { c.line(480+(Double(i)-5.5)*55,446,480+(Double(i)-5.5)*138,540,2,0x7b6e86) }
            c.rect(0,461,960,3,0x938899)
            c.text("W I N G",400,300,34,0xffc6a9)
        case .street:
            c.rect(0,0,960,540,0xb7d9d9); c.circle(808,162,57,0xffe5ac)
            for i in 0..<9 {
                let x = Double(i)*125-22, y = 201+Double((i*31)%74)
                c.rect(x,y,110,446-y,i%2 == 0 ? 0xabb99d : 0xc0aa89)
                for j in 0..<3 {
                    c.rect(x+13+Double(j)*30,y+15,16,30,0x626f6f); c.rect(x+14+Double(j)*30,y+17,5,26,0x9bb6b0)
                }
            }
            c.rect(0,350,960,97,0x516e6c)
            for i in 0..<3 {
                let x = 40+Double(i)*341
                c.rect(x,313,182,134,0x967c63); c.rect(x+11,354,151,85,0x384d52)
                for j in 0..<8 { c.rect(x-6+Double(j)*25,306,25,31,j%2 == 0 ? 0xc66452 : 0xffd9a1) }
                for j in 0..<6 { c.circle(x+20+Double(j)*22,407,9,j%2 == 0 ? 0xe99b48 : 0x9eb87d) }
                c.rect(x+2,417,174,19,0x705a45)
            }
            c.rect(0,446,960,94,0xc9b393)
            for i in 0..<13 { c.line(Double(i)*90-24,447,Double(i)*90-40,536,1,0xa78b73) }
            c.line(0,470,960,470,2,0xb89b7e)
        case .katana:
            c.rect(0,0,960,540,0xe7dec7); c.circle(715,173,45,0xc15345)
            for i in 0..<2 {
                let y = 240+Double(i)*43
                poly(c,[(0,y+24),(102,y-42),(178,y+3),(231,y-18),(362,y+33),(472,y-16),(563,y+9),(688,y-43),(817,y+16),(960,y-8),(960,445),(0,445)],i == 0 ? 0xafa99a : 0x8f9586)
            }
            for i in 0..<22 {
                let x = Double(i*59%997)-17, lean = Double((i*17)%29)-14, top = Double(97+(i*47)%160)
                c.line(x,447,x+lean,top,Double(3+(i%5)),i%3 == 0 ? 0x505f52 : 0x74806c)
                for k in 1..<5 {
                    let y = top+Double(k)*35, bx = x+lean*(447-y)/(447-top)
                    c.line(bx-3,y,bx+3,y-1,2,0xc6c8ac)
                    let side = k%2 == 0 ? 1.0 : -1.0
                    poly(c,[(bx,y),(bx+side*23,y-17),(bx+side*35,y-21),(bx+side*19,y-7)],0x475947)
                }
            }
            c.rect(0,446,960,94,0x887d69)
            for i in 0..<27 {
                let x = Double((i*137)%958), y = Double(451+(i*17)%37)
                c.line(x,y,x+13,y-2,1.4,0xcac4aa)
            }
        }
    }

    func fighter(_ c: Canvas, _ f: FDuelist, _ right: Bool) {
        let foot = 447.0-f.height, dir = f.facing, x = f.x
        let gait = f.walking ? sin(Double(ticks)*0.17) : 0
        let dip = f.crouch ? 28.0 : (f.stun > 0 ? 6.0 : abs(gait)*2)
        let hip = foot-43+dip*0.6, shoulder = foot-91+dip
        let attacking = f.swing != nil
        let reaching = (f.swing.map { f.wind >= $0.startup && f.wind < $0.startup+$0.active+4 }) ?? false
        let back = x-dir*(13+gait*9), front = x+dir*(16+gait*10)
        let skin: UInt32 = right ? 0xc78965 : 0xf0bb91
        let coat: UInt32, trim: UInt32, legs: UInt32
        switch school {
        case .spirit: coat = right ? 0xf18432 : 0x232838; trim = right ? 0x343e57 : 0xe3d9c6; legs = coat
        case .wing: coat = right ? 0xa83c4b : 0x333b4f; trim = right ? 0xf2d6b8 : 0xf0e7d8; legs = right ? 0x384568 : 0xddd6c3
        case .street: coat = right ? 0xb44443 : 0xf2e9cd; trim = 0x322d40; legs = coat
        case .katana: coat = right ? 0x475b78 : 0xf0e5ce; trim = right ? 0xc9a56b : 0x763d46; legs = right ? 0x2f3a50 : 0x433c4a
        }
        c.line(x-24,448,x+24,448,8,0x1c2230,0.24)
        if f.grace > 0 && school == .spirit {
            for j in 1...3 { c.line(x-dir*Double(j)*20,shoulder+4,x-dir*Double(j)*23,hip,17,0x88e2e9,0.33/Double(j)) }
        }
        let kick = reaching && (f.swing?.move == .kick || f.swing?.move == .sweep)
        c.line(x,hip,back,foot-4,16,legs); c.line(back-dir*7,foot-3,back+dir*7,foot-3,7,0x333041)
        let kneeX = front+dir*(kick ? 20 : 0), kneeY = kick ? hip-12 : foot-24
        let toeX = kick ? x+dir*91 : front, toeY = kick ? (f.swing?.move == .sweep ? foot-12 : shoulder+6) : foot-4
        c.line(x+3*dir,hip,kneeX,kneeY,17,legs); c.line(kneeX,kneeY,toeX,toeY,13,legs)
        c.line(toeX-dir*3,toeY,toeX+dir*11,toeY,7,0x383344)
        poly(c,[(x-16,shoulder+3),(x+12,shoulder),(x+17,hip+2),(x-17,hip+2)],coat)
        c.line(x-13*dir,shoulder+4,x+5*dir,hip-4,4,trim); c.line(x-15,hip-2,x+15,hip-2,6,trim)
        let headX = x+(f.stun > 0 ? -7 : 3)*dir, headY = shoulder-13
        c.circle(headX,headY,13.5,skin); c.circle(headX+dir*11,headY+1,4,skin)
        let hair: UInt32 = school == .spirit ? (right ? 0xffcb49 : 0xeb782e) : (school == .wing && right ? 0xa13443 : 0x312f36)
        poly(c,[(headX-15,headY+2),(headX-18,headY-14),(headX-11,headY-12),(headX-10,headY-22),(headX-4,headY-16),(headX+4,headY-23),(headX+8,headY-16),(headX+17,headY-17),(headX+13,headY-5),(headX-4,headY-8)],hair)
        if school == .katana { c.circle(headX-dir*10,headY-19,8,hair) }
        if school == .street || (school == .spirit && right) {
            let band: UInt32 = school == .street ? 0xbe433e : 0x667488
            c.line(headX-13,headY-5,headX+12,headY-6,4,band)
            c.line(headX-dir*12,headY-5,headX-dir*30,headY+2+gait*4,3,band)
        }
        c.line(headX+dir*6,headY-1,headX+dir*10,headY-2,2,0x36323a)
        let elbowX = x+dir*(reaching ? 35 : 14)
        let handX = x+dir*(f.guarding ? 16 : (reaching ? 60 : 24))
        let handY = shoulder+(f.guarding ? -9 : (attacking ? (reaching ? 2 : 11) : 7))
        c.line(x-dir*9,shoulder+4,x-dir*16,shoulder+22,11,coat)
        c.line(x-dir*16,shoulder+22,x-dir*2,shoulder+18,8,skin)
        c.line(x+dir*6,shoulder+4,elbowX,shoulder+15,13,coat)
        c.line(elbowX,shoulder+15,handX,handY,9,skin)
        c.circle(handX,handY,school == .street ? 7 : 5,school == .street ? 0x9e413c : skin)
        if (school == .katana && f.armed) || (school == .spirit && !right) {
            let dx = reaching ? 83.0 : (attacking ? -32 : 31)
            let dy = reaching ? -9.0 : -68.0
            let tip = handX+dir*dx
            c.line(handX-dir*8,handY+8,handX+dir*4,handY-4,5,0x47363b)
            c.line(handX-dir*4,handY-5,handX+dir*8,handY+2,4,0xb19b64)
            let width = school == .spirit ? 8.0 : 3.5
            c.line(handX+dir*4,handY-4,tip,handY+dy,width,0xe6ebdb)
            c.line(handX+dir*4,handY-3,tip,handY+dy+2,1.2,0x626c71)
        }
        if school == .katana && !f.armed {
            c.line(f.swordX-26,443,f.swordX+20,436,3,0xe3e9d9); c.line(f.swordX+20,436,f.swordX+29,435,4,0x60434a)
        }
        if f.swing?.move == .superRush || f.swing?.move == .rising {
            for j in 0..<3 {
                let n = Double(j)
                poly(c,[(handX-dir*9,handY+6),(handX+dir*(14+n*5),handY-n*8),(handX+dir*(10+n*3),handY+11),(handX-dir*(14+n*4),handY+18)],j%2 == 0 ? 0xed853e : 0xffcc78)
            }
        }
        if f.swing?.move == .parry { c.line(x+dir*29,shoulder-16,x+dir*32,hip,4,0xffe3a1,0.86) }
    }

    func draw(_ c: Canvas) {
        stage(c); fighter(c,a,false); fighter(c,b,true)
        for orb in orbs {
            if orb.spirit {
                let d = orb.speed > 0 ? 1.0 : -1.0, y = 446-orb.height
                c.line(orb.x-d*10,y+5,orb.x-d*34,y+26,9,0xc3eeef,0.65)
                c.line(orb.x-d*10,y+5,orb.x-d*29,y+3,8,0xc3eeef,0.7)
                c.line(orb.x-d*9,y+5,orb.x+d*3,y-14,16,0xf3a065,0.8)
                c.circle(orb.x+d*5,y-24,9,0xfce4a2,0.9)
                c.line(orb.x,y-11,orb.x+d*23,y-14,6,0xdefaee)
            } else {
                let y = 446-orb.height
                c.line(orb.x-orb.speed*8,y+2,orb.x,y,14,0x4569ba,0.7)
                c.circle(orb.x,y,15,0x51bee5); c.circle(orb.x+orb.speed,y-2,9,0xe1ffea)
            }
        }
        if flash > 0 {
            let size = Double(18-flash)*1.8
            for j in 0..<7 {
                let z = Double(j)*0.898
                c.line(hitX+cos(z)*7,hitY+sin(z)*7,hitX+cos(z)*(13+size),hitY+sin(z)*(13+size),3,0xffdd8d,Double(flash)/17)
            }
        }
        c.rect(0,0,960,86,0x17212e,0.95)
        c.text(school.title,25,9,19,0xf5eddb)
        c.text("第 \(a.wins+b.wins+1) 局  ·  挑战 \(tier)",392,11,16,0xf4d7a4)
        c.text(two ? "双人对决" : "街机挑战",838,13,15,0xf0d6ab)
        for side in 0..<2 {
            let f = side == 0 ? a : b, x = side == 0 ? 25.0 : 549.0
            c.rect(x,42,386,18,0x5e4b51)
            let w = 380*Double(f.hp)/100.0, offset = side == 0 ? 0.0 : 380-w
            c.rect(x+3+offset,45,w,12,side == 0 ? 0x6acbc4 : 0xf0a36d)
            c.rect(x+3+offset,45,w,3,0xffefc5,0.68)
            for n in 0..<2 { c.circle(x+7+Double(n)*15,72,4.2,n < f.wins ? 0xffc978 : 0x5a5961) }
            let meter = 135*Double(f.meter)/100
            c.rect(x+252,68,134,6,0x495260); c.rect(x+252,68,min(134,meter),6,school == .katana ? 0xde665b : 0x89b6e7)
        }
        let time = max(0,99-roundTick/120)
        c.text(String(format:"%02d",time),455,36,29,0xffebba)
        if labelLife > 0 && outcome == .playing {
            c.rect(366,103,228,32,0x17212e,0.89); c.text(label,383,109,16,0xffdda0)
        }
        c.rect(0,500,960,40,0x19232e,0.96)
        c.text(school.tip,24,510,15,0xe6dfcc)
        c.text("得分  \(score)",804,510,15,0xf5cc92)
        if outcome != .playing || pause > 0 {
            c.rect(302,191,356,120,0x18202d,0.95)
            let title = outcome == .won ? "一方赢得对决" : (outcome == .lost ? "二方赢得对决" : label)
            c.text(title,379,211,27,0xffdaa1)
            c.text(outcome == .playing ? "准备下一局" : "选择重开再战",411,265,17,0xd9e3df)
        }
    }
}
