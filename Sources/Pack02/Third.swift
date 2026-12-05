import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum Third {
    static let games: [Cartridge] = DuelStyle.allCases.map { style in
        Cartridge(style.id, style.title, style.english, "对战格斗", style.instructions,
                  make: { DuelCabinet(style, $0) }, demo: { style.tape($0) })
    }
}

private enum DuelStyle: Int, CaseIterable, Sendable {
    case blades = 9, pit, moon, gears

    var id: String { rawValue == 9 ? "pack02-09" : "pack02-\(rawValue)" }
    var title: String {
        switch self { case .blades: return "灵魂能力"; case .pit: return "真人快打"
        case .moon: return "恶魔战士"; case .gears: return "罪恶装备" }
    }
    var english: String {
        switch self { case .blades: return "Soulcalibur"; case .pit: return "Mortal Kombat"
        case .moon: return "Darkstalkers"; case .gears: return "Guilty Gear" }
    }
    var instructions: String {
        let commands: String
        switch self {
        case .blades: commands = "方向键在擂台上八向走位。主键横斩，按住前方＋主键纵斩。副键防御，迎击瞬间弹剑；双键推肩可破防、逼人出界。"
        case .pit: commands = "左右走，上跳，下蹲；主键出拳，下＋主键上勾拳。副键格挡，近身双键投摔。取胜两回合后按屏幕符号完成终结式。"
        case .moon: commands = "上跳，空中副键化蝠突进。主键轻爪、下＋主键中爪、副键重爪，在命中窗口按轻→中→重连锁。中爪挑空后跳起追击。"
        case .gears: commands = "上跳，空中再按上向前冲。主键快斩、副键大剑，按下＋副键挑空。前进与命中积累张力，双键耗50张力取消硬直，接续追打。"
        }
        return commands + " 2P方向或攻击加入对战。"
    }

    func tape(_ t: Int) -> InputFrame {
        var held: Set<Button> = t < 56 ? [.right] : []
        var edge: Set<Button> = []
        switch self {
        case .blades:
            if t < 18 { held.insert(.up) }
            if t == 38 || t == 67 || t == 94 { edge.insert(.action) }
            if (76...82).contains(t) { held.insert(.alt) }
        case .pit:
            if t == 33 || t == 60 { edge.insert(.action) }
            if t == 86 { held.insert(.down); edge.insert(.action) }
        case .moon:
            if t == 50 || t == 62 { edge.insert(.action) }
            if t == 62 { held.insert(.down) }
            if t == 74 { edge.insert(.up) }
            if t == 81 { edge.insert(.alt) }
        case .gears:
            if t == 53 { edge.insert(.action) }
            if t == 80 { edge.insert(.alt) }
            if t == 92 { edge.formUnion([.action, .alt]) }
            if t == 102 { edge.insert(.action) }
        }
        return InputFrame(held: held.union(edge), pressed: edge)
    }
}

private struct DuelKeys {
    var dx: Double = 0
    var dy: Double = 0
    var up = false, down = false, a = false, b = false
    var ah = false, bh = false
    var both: Bool { (a && bh) || (b && ah) || (a && b) }
    init() {}
    init(_ input: InputFrame, _ guest: Bool) {
        func held(_ k: Button) -> Bool { input.held.contains(k) || input.pressed.contains(k) }
        let left: Button = guest ? .p2Left : .left
        let right: Button = guest ? .p2Right : .right
        let high: Button = guest ? .p2Up : .up
        let low: Button = guest ? .p2Down : .down
        let main: Button = guest ? .p2Action : .action
        let alt: Button = guest ? .p2Alt : .alt
        dx = (held(right) ? 1 : 0) - (held(left) ? 1 : 0)
        dy = (held(low) ? 1 : 0) - (held(high) ? 1 : 0)
        up = input.pressed.contains(high); down = held(low)
        a = input.pressed.contains(main); b = input.pressed.contains(alt)
        ah = held(main); bh = held(alt)
    }
}

private enum DuelMove: Int {
    case none, crosscut, thrust, shoulder, jab, upper, throwFoe
    case lightClaw, midClaw, sickle, batDash, quick, iron, rising
    var wind: Int {
        switch self {
        case .none: return 0
        case .jab, .lightClaw, .quick, .throwFoe: return 4
        case .thrust, .sickle, .iron: return 13
        case .batDash: return 3
        default: return 8
        }
    }
    var recovery: Int {
        switch self {
        case .iron, .upper, .rising, .throwFoe, .sickle: return 28
        case .lightClaw, .quick, .jab: return 13
        default: return 21
        }
    }
    var reach: Double {
        switch self {
        case .crosscut: return 113
        case .thrust: return 151
        case .shoulder, .throwFoe: return 65
        case .jab, .lightClaw: return 68
        case .upper, .midClaw: return 83
        case .sickle, .rising: return 106
        case .batDash: return 99
        case .quick: return 92
        case .iron: return 142
        case .none: return 0
        }
    }
    var damage: Int {
        switch self {
        case .none: return 0
        case .jab, .lightClaw, .quick: return 7
        case .crosscut, .midClaw, .batDash: return 12
        case .shoulder: return 6
        case .thrust, .sickle, .rising: return 17
        case .upper, .throwFoe, .iron: return 20
        }
    }
    var launch: Double {
        switch self { case .midClaw: return 4.2; case .upper, .rising: return 6.2; default: return 0 }
    }
}

private final class Duelist {
    var x: Double, z: Double = 0, h: Double = 0, vy: Double = 0, vx: Double = 0, vz: Double = 0
    var facing: Double, hp = 100, meter = 0, stun = 0, parry = 0
    var guarding = false, crouch = false, airSpent = false
    var move = DuelMove.none, age = 0, struck = false, chain = 0
    var afterimage = 0, lastDX: Double = 0
    init(_ x: Double, _ facing: Double) { self.x = x; self.facing = facing }
    func begin(_ newMove: DuelMove) { move = newMove; age = 0; struck = false; guarding = false }
    var key: String {
        "\(Int(x)),\(Int(z)),\(Int(h)),\(Int(vx * 10)),\(Int(vy * 10)),\(hp),\(meter),\(move.rawValue),\(stun),\(guarding),\(chain),\(airSpent)"
    }
}

private final class DuelCabinet: ArcadeGame, ArcadeAudioSource {
    private var sounds: [ArcadeTone] = []
    func drainAudioEvents() -> [ArcadeTone] {
        let pending = sounds
        sounds.removeAll(keepingCapacity: true)
        return pending
    }
    func tone(_ pitch: Double, _ length: Double, _ voice: Int, _ gain: Double = 0.18) {
        if sounds.count < 12 { sounds.append(ArcadeTone(pitch,length,gain,voice)) }
    }
    func contactSound(_ move: DuelMove) {
        switch style {
        case .blades: tone(move == .shoulder ? 112 : 728,0.07,2); tone(372,0.09,1,0.11)
        case .pit: tone(move == .jab ? 159 : 88,0.085,3)
        case .moon: tone(move == .sickle ? 587 : 392,0.055,1); tone(196,0.09,2,0.12)
        case .gears: tone(move == .quick ? 259 : 138,0.10,2); tone(92,0.06,3,0.09)
        }
    }
    let style: DuelStyle, tier: Int
    var red = Duelist(342, 1), blue = Duelist(618, -1)
    var human = false, round = 1, leftWins = 0, rightWins = 0, delay = 0
    var ticks = 0, limit = 0, stop = 0, finishWindow = 0, sequence = 0
    var impact = 0, sparkX = 480.0, sparkY = 310.0
    var message = "", messageTime = 0, roundMessage = ""
    var score = 0, outcome = Outcome.playing
    init(_ style: DuelStyle, _ level: Int) {
        self.style = style; tier = min(3, max(1, level))
        setup()
    }
    var stateKey: String {
        "\(red.key)|\(blue.key)|\(round),\(leftWins),\(rightWins),\(sequence),\(human),\(outcome.rawValue),\(score)"
    }
    var ringX: Double { 349 - 31 * Double(tier - 1) }
    var ringZ: Double { 83 - 9 * Double(tier - 1) }
    func setup() {
        red = Duelist(342, 1); blue = Duelist(618, -1)
        if style == .gears { red.meter = 25; blue.meter = 25 }
        limit = (72 - tier * 7) * 120; ticks = 0; impact = 0; stop = 0
        messageTime = 0; message = ""; roundMessage = ""; delay = 0
    }
    func announce(_ word: String) { message = word; messageTime = 66 }
    func cpu() -> DuelKeys {
        let gap = abs(red.x - blue.x), f = red.x >= blue.x ? 1.0 : -1.0
        let period = 46 - 6 * tier, beat = ticks / period
        var k = DuelKeys()
        let sweet = style == .blades || style == .gears ? 82.0 : 46.0
        k.dx = gap > sweet ? f : 0
        let pulse = ticks % period == 3
        let wary = tier >= 2 && red.move != .none && red.age < red.move.wind && beat % (tier == 3 ? 4 : 3) != 1
        switch style {
        case .blades:
            k.dy = abs(blue.z - red.z) > 8 ? (red.z > blue.z ? 1 : -1) : 0
            if wary && red.move == .thrust { k.dy = blue.z > 0 ? -1 : 1 }
            if wary { k.bh = true; k.b = red.age == 2 }
            if pulse && gap < 146 {
                k.a = true
                if beat % 4 == 2 { k.dx = f }
                if gap < 63 && (red.guarding || beat % 5 == 3) { k.b = true; k.bh = true }
            }
        case .pit:
            k.bh = wary
            if pulse && gap < 90 {
                k.a = true; k.down = beat % 3 == 1
                if red.guarding && gap < 65 { k.b = true; k.bh = true }
            }
            if beat % 5 == 3 && pulse && gap > 80 { k.up = true }
        case .moon:
            let rhythm = ticks % (77 - tier * 5)
            k.a = gap < 78 && (rhythm == 2 || rhythm == 13)
            k.down = rhythm == 13; k.b = gap < 115 && rhythm == 27
            k.up = gap > 100 && pulse && beat % 3 != 0
            if blue.h > 26 && gap > 96 && gap < 176 && pulse { k.b = true }
        case .gears:
            k.up = pulse && gap > 127 && beat % 3 == 1
            if pulse && gap < 138 {
                k.a = beat % 3 == 0; k.b = !k.a; k.down = beat % 3 == 1
            }
            if blue.meter >= 50 && blue.move == .iron && blue.struck && blue.age == 17 {
                k.a = true; k.b = true
            }
            if wary && gap < 108 { k.dx = -f }
        }
        k.ah = k.a; k.bh = k.bh || k.b
        return k
    }
    func drive(_ p: Duelist, _ foe: Duelist, _ k: DuelKeys) {
        p.facing = foe.x >= p.x ? 1 : -1
        if p.stun > 0 { p.stun -= 1 }
        if p.parry > 0 { p.parry -= 1 }
        if p.afterimage > 0 { p.afterimage -= 1 }
        if p.move != .none {
            p.age += 1
            if p.age > p.move.wind + p.move.recovery { p.begin(.none); p.chain = 0 }
        }
        p.guarding = false; p.crouch = false
        if p.stun == 0 {
            let free = p.move == .none
            if style == .gears && !free && k.both && p.meter >= 50 {
                let connected = p.struck
                p.meter -= 50; p.begin(.none); p.afterimage = 28
                if connected || abs(p.x - foe.x) < 140 { foe.stun = max(foe.stun, 11) }
                tone(1046,0.18,1); tone(659,0.15,0,0.13); announce("ROMAN CANCEL")
            } else {
                switch style {
                case .blades:
                    if free && k.both { p.begin(.shoulder) }
                    else if free && k.bh { p.guarding = true; if k.b { p.parry = 8 } }
                    else if free && k.a { p.begin(k.dx == p.facing ? .thrust : .crosscut) }
                case .pit:
                    if free && k.both { p.begin(.throwFoe) }
                    else if free && k.bh && p.h == 0 { p.guarding = true }
                    else if free && k.a { p.begin(k.down ? .upper : .jab) }
                    p.crouch = k.down && p.h == 0
                case .moon:
                    let linking = p.struck && p.age >= p.move.wind && p.age < p.move.wind + 19
                    if k.b && p.h > 0 && !p.airSpent && free {
                        p.begin(.batDash); p.vx = p.facing * 9; p.vy = 1
                        p.airSpent = true; p.afterimage = 18; tone(784,0.09,1)
                    } else if k.b && (free || (linking && (p.move == .lightClaw || p.move == .midClaw))) {
                        p.chain = free ? 1 : p.chain + 1; p.begin(.sickle)
                    } else if k.a && k.down && (free || (linking && p.move == .lightClaw)) {
                        p.chain = free ? 1 : p.chain + 1; p.begin(.midClaw)
                    } else if k.a && free { p.chain = 1; p.begin(.lightClaw) }
                    p.guarding = free && k.dx == -p.facing && p.h == 0
                case .gears:
                    if free && k.b { p.begin(k.down ? .rising : .iron) }
                    else if free && k.a { p.begin(.quick) }
                    p.guarding = free && k.dx == -p.facing && p.h == 0
                }
                if k.up && style != .blades && !p.guarding {
                    let jumpCancel = style == .moon && p.move == .midClaw && p.struck
                    if p.h == 0 && (free || jumpCancel) {
                        if jumpCancel { p.begin(.none) }
                        p.vy = style == .moon ? 6.6 : 5.8
                    } else if style == .gears && p.h > 0 && free && !p.airSpent {
                        p.vx = (k.dx == 0 ? p.facing : k.dx) * 8.8; p.vy = 1
                        p.airSpent = true; p.afterimage = 16; tone(440,0.05,3)
                    }
                }
            }
            if p.move == .none && !p.crouch {
                var speed = style == .moon ? 2.55 : 2.05
                if p.guarding { speed = style == .gears || style == .moon ? 1.15 : 0.35 }
                if style == .blades && k.dy != 0 && k.dx != 0 { speed *= 0.72 }
                p.x += speed * k.dx
                if style == .blades { p.z += speed * k.dy * 0.54 }
                if style == .gears && k.dx == p.facing && ticks % 5 == 0 { p.meter = min(100, p.meter + 1) }
            }
        }
        p.lastDX = k.dx
        p.x += p.vx; p.z += p.vz; p.h = max(0, p.h + p.vy)
        p.vx *= 0.86; p.vz *= 0.87; p.vy -= 0.23
        if p.h == 0 { p.vy = 0; p.airSpent = false }
        if style != .blades { p.x = min(907, max(53, p.x)) }
    }
    func attackReady(_ p: Duelist, _ q: Duelist) -> Bool {
        guard p.move != .none, p.age >= p.move.wind, p.age <= p.move.wind + 3, !p.struck else { return false }
        let height = p.move.launch > 0 || p.move == .sickle ? 90.0 : 51.0
        if p.move == .throwFoe && (q.h > 0 || p.h > 0) { return false }
        if p.move == .jab && q.crouch { return false }
        let width: Double = p.move == .crosscut ? 56 : (p.move == .thrust ? 18 : 31)
        return abs(p.x - q.x) <= p.move.reach && abs(p.h - q.h) < height && abs(p.z - q.z) < width
    }
    func contact(_ p: Duelist, _ q: Duelist, _ move: DuelMove) {
        let isLeft = p === red
        p.struck = true
        let fx = q.x >= p.x ? 1.0 : -1.0
        sparkX = q.x - fx * 14; sparkY = feet(q) - 53
        impact = 15; stop = 4
        let breaks = move == .shoulder || move == .throwFoe
        if q.guarding && !breaks {
            tone(style == .blades ? 1175 : 255,0.065,2)
            if style == .blades && q.parry > 0 {
                p.stun = 30; p.begin(.none); q.parry = 0; announce("GUARD IMPACT")
                if q === red { score += 30 }
            } else {
                q.vx = fx * 2; announce("GUARD")
            }
            return
        }
        contactSound(move)
        q.hp = max(0, q.hp - move.damage)
        q.stun = move.launch > 0 ? 18 : (move == .iron ? 22 : 12)
        q.guarding = false; q.begin(.none); q.chain = 0
        var push = move == .shoulder ? 15.0 : (move == .iron || move == .throwFoe ? 8.0 : 3.0)
        if move == .thrust { push = 7.8 }
        q.vx = fx * push
        if style == .blades { q.vz = min(6, max(-6,(q.z - p.z) * 0.18)) }
        if move.launch > 0 { q.vy = move.launch }
        if move == .throwFoe { q.x = p.x - fx * 40; q.vx = -fx * 8; q.vy = 3 }
        if style == .gears { p.meter = min(100, p.meter + move.damage + 3) }
        if isLeft { score += move.damage * 10 + max(0,p.chain - 1) * 30 }
        if move == .throwFoe { announce("REVERSAL THROW") }
        if p.chain > 1 { announce("\(p.chain) HIT CHAIN") }
        if move == .batDash { announce("NIGHT FLIGHT") }
    }
    func outside(_ p: Duelist) -> Bool {
        let x = (p.x - 480) / ringX, z = p.z / ringZ
        return x * x + z * z > 1
    }
    func ended(_ win: Bool, _ reason: String) {
        if win { leftWins += 1; score += 125 } else { rightWins += 1 }
        roundMessage = reason + "  •  " + (win ? "1P" : (human ? "2P" : "CPU"))
        if leftWins == 2 || rightWins == 2 {
            if style == .pit && (win || human) {
                finishWindow = 300; sequence = 0
                announce("FINISH"); return
            }
            outcome = win ? .won : .lost
        } else { delay = 120 }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        let two: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        if !two.isDisjoint(with: input.held.union(input.pressed)) { human = true }
        let left = DuelKeys(input,false), right = human ? DuelKeys(input,true) : cpu()
        if finishWindow > 0 {
            let k = leftWins == 2 ? left : right
            finishWindow -= 1
            if sequence == 0 && k.down { sequence = 1 }
            else if sequence == 1 && k.up { sequence = 2 }
            else if sequence == 2 && k.a {
                sequence = 3; finishWindow = 0; tone(82,0.23,2); tone(164,0.16,3,0.13)
                if leftWins == 2 { score += 500 }
                roundMessage = "FINISHER  •  " + (leftWins == 2 ? "1P" : "2P")
            }
            if finishWindow == 0 { outcome = leftWins == 2 ? .won : .lost }
            return
        }
        if delay > 0 {
            delay -= 1; if delay == 0 { round += 1; setup() }
            return
        }
        if stop > 0 { stop -= 1; return }
        ticks += 1; limit -= 1
        if impact > 0 { impact -= 1 }
        if messageTime > 0 { messageTime -= 1 }
        drive(red,blue,left); drive(blue,red,right)
        let distance = blue.x - red.x
        if abs(red.z - blue.z) < 18 && abs(red.h - blue.h) < 42 && abs(distance) < 38 {
            let sign = distance >= 0 ? 1.0 : -1.0
            let adjust = (38 - abs(distance)) * 0.5 * sign
            red.x -= adjust; blue.x += adjust
        }
        let redHits = attackReady(red, blue), blueHits = attackReady(blue, red)
        let a = red.move, b = blue.move
        if redHits { contact(red,blue,a) }
        if blueHits { contact(blue,red,b) }
        let redOut = style == .blades && outside(red)
        let blueOut = style == .blades && outside(blue)
        let healthOrTime = red.hp == 0 || blue.hp == 0 || limit == 0
        if (redOut && blueOut) || (!redOut && !blueOut && healthOrTime && red.hp == blue.hp) {
            roundMessage = "DRAW"; delay = 100
        } else if redOut || blueOut {
            ended(blueOut, "RING OUT")
        } else if healthOrTime {
            ended(red.hp > blue.hp, limit == 0 ? "TIME UP" : "K.O.")
        }
    }
    func feet(_ p: Duelist) -> Double { (style == .blades ? 337 + p.z * 0.68 : 400) - p.h }
    func poly(_ c: Canvas, _ color: UInt32, _ vertices: [(Double,Double)], _ alpha: Double = 1) {
        guard let first = vertices.first else { return }
        let g = c.context
        g.beginPath(); g.move(to: CGPoint(x:first.0,y:first.1))
        for pt in vertices.dropFirst() { g.addLine(to: CGPoint(x:pt.0,y:pt.1)) }
        g.closePath(); g.setFillColor(c.color(color,alpha)); g.fillPath()
    }
    func ellipse(_ c: Canvas, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ ink: UInt32, _ opacity: Double = 1) {
        c.context.setFillColor(c.color(ink,opacity))
        c.context.fillEllipse(in: CGRect(x:x-rx,y:y-ry,width:rx*2,height:ry*2))
    }
    var accent: UInt32 {
        switch style { case .blades: return 0xf0cd85; case .pit: return 0xffb44f
        case .moon: return 0xe8a6ff; case .gears: return 0xffb879 }
    }
    func teeth(_ c: Canvas, _ x: Double, _ y: Double, _ r: Double, _ ink: UInt32) {
        let rot = Double(ticks % 1440) * .pi / 720
        for i in 0..<14 {
            let a = rot + Double(i) * .pi / 7
            c.line(x + cos(a)*r*0.82,y + sin(a)*r*0.82,x + cos(a)*r,y + sin(a)*r,r/7,ink)
        }
        c.circle(x,y,r*0.85,ink); c.circle(x,y,r*0.61,0x38282f)
        for i in 0..<5 {
            let a = rot + Double(i) * .pi * 0.4
            c.line(x,y,x + cos(a)*r*0.74,y + sin(a)*r*0.74,r/9,ink)
        }
        c.circle(x,y,r*0.17,0xd39760)
    }
    func stage(_ c: Canvas) {
        switch style {
        case .blades:
            c.rect(0,0,960,540,0x83afa9); c.rect(0,213,960,190,0x416c73)
            c.circle(724,141,40,0xffedbb)
            for i in 0..<10 {
                let x = Double(i)*114 - 50
                let y = 124 + Double((i*37)%75)
                poly(c,0x5b8384,[(x-85,233),(x+18,y),(x+116,233)])
                poly(c,0x9fb5a4,[(x+18,y),(x+116,233),(x+65,208)])
            }
            for i in 0..<6 {
                let x = Double(i < 3 ? i * 59 + 15 : (i-3)*60 + 812)
                c.rect(x,124,23,176,0xb29d77); c.rect(x+5,124,6,176,0xe5cda0)
                c.rect(x-6,116,35,11,0xf0dcb0); c.rect(x-8,292,39,12,0xc7ad83)
            }
            ellipse(c,480,352,ringX,ringZ*0.68,0x726553)
            ellipse(c,480,337,ringX,ringZ*0.68,0xf3cf8e)
            ellipse(c,480,337,ringX-9,ringZ*0.68-4,0xaaa894)
            ellipse(c,480,337,ringX*0.62,ringZ*0.42,0xc5bf9f)
            poly(c,0x86948c,[(480,310),(497,337),(480,364),(463,337)])
            c.rect(0,427,960,113,0x314e54)
        case .pit:
            c.rect(0,0,960,540,0x211e35); c.circle(683,143,53,0xd8c5a2)
            for i in 0..<10 {
                let x = Double(i)*112
                poly(c,0x323047,[(x-66,293),(x+21,157+Double(i%4)*21),(x+107,293)])
            }
            for i in 0..<8 {
                let x = Double(i)*139-30
                c.rect(x,198,14,158,0x171a27)
                poly(c,0x482f34,[(x-23,202),(x+7,170),(x+40,202)])
                c.line(x,274,x+141,274,5,0x553d42)
                c.rect(x+24,322,11,53,0x5d4144)
                let w = sin(Double(ticks)*0.13+Double(i))*3
                poly(c,0xff7845,[(x+17,321),(x+19+w,294),(x+26,303),(x+36+w,279),(x+39,321)])
            }
            c.rect(0,399,960,13,0xcb9666); c.rect(0,412,960,36,0x7a5452)
            for i in 0..<12 {
                let x = Double(i)*84
                c.line(x,414,x+10,445,2,0x3c3039)
                poly(c,0x413643,[(x,475),(x+15,451),(x+32,475)])
            }
        case .moon:
            c.rect(0,0,960,540,0x24213d)
            c.circle(298,156,61,0x735488); c.circle(298,156,50,0xf6da9f)
            c.circle(284,147,9,0xe2c68f); c.circle(319,172,6,0xe2c68f)
            for i in 0..<25 {
                let x = Double((i*97+67)%960), y = Double(91+(i*43)%147)
                c.circle(x,y,Double(i%2+1),0xffe2c1,0.65)
            }
            for i in 0..<7 {
                let x = Double(i)*164 - 33
                let y = Double(228 + (i*23)%50)
                c.rect(x,y,63,402-y,0x141b33)
                poly(c,0x16192e,[(x-10,y),(x+29,y-69),(x+73,y)])
                c.line(x+29,y-66,x+29,y-87,2,0x141b33)
                for col in 0..<3 {
                    let wx = x+9+Double(col)*17
                    c.rect(wx,y+17,5,23,0xb99774)
                }
            }
            c.rect(0,396,960,17,0x817294); c.rect(0,414,960,65,0x3d384e)
            for i in 0..<13 {
                let x = Double(i)*78
                c.line(x,418,x-25,466,2,0x595065); c.circle(x,399,3,0xffdcac)
            }
        case .gears:
            c.rect(0,0,960,540,0x38282f)
            for i in 0..<8 {
                let x = Double(i)*140 - 16, y = Double(170 + (i%3)*38)
                c.rect(x,y,91,180,0x553c3e); c.rect(x+14,y-55,15,65,0x553c3e)
                for j in 0..<4 { c.rect(x+8+Double(j)*21,y+19,9,31,0xc57c4b,0.6) }
            }
            teeth(c,157,272,78,0x875b49); teeth(c,258,220,42,0xaa7451)
            teeth(c,812,301,99,0x86604d)
            for i in 0..<7 {
                let x = Double(i)*156-20
                c.line(x,388,x+112,277,7,0x533e42)
                c.line(x,277,x+112,388,7,0x533e42)
            }
            c.rect(0,390,960,12,0xffc786); c.rect(0,403,960,49,0x674b47)
            for i in 0..<19 {
                let x = Double(i)*54
                c.circle(x,420,3,0xd49e78)
                poly(c,0x312b32,[(x,436),(x+13,424),(x+32,424),(x+19,436)])
            }
        }
    }
    func fighter(_ c: Canvas, _ p: Duelist, _ one: Bool) {
        let x = p.x, ground = feet(p) + p.h, f = p.facing
        let step = p.move == .none && p.stun == 0 ? sin(Double(ticks % 96)*0.13) * abs(p.lastDX) * 5.5 : 0
        let dip = p.crouch ? 16.0 : (p.stun > 0 ? 7.0 : 0)
        let y = feet(p), hip = y-34+dip*0.4, head = y-83+dip
        var cloth: UInt32 = 0xdf504d, trim: UInt32 = 0xffdc92
        switch style {
        case .blades: cloth = one ? 0x315f88 : 0x784257; trim = 0xe8c987
        case .pit: cloth = one ? 0xe6ad41 : 0x49a8cc; trim = 0x262834
        case .moon: cloth = one ? 0x9b68ba : 0x4b8787; trim = one ? 0x91d5bf : 0xf2d098
        case .gears: cloth = one ? 0xba453e : 0x55708f; trim = 0xf7d1a1
        }
        let outline: UInt32 = 0x22212b, skin: UInt32 = one ? 0xf4c7a0 : 0xc8977d
        ellipse(c,x,ground+1,26,5,0x101722,0.35)
        if p.afterimage > 0 {
            ellipse(c,x-f*16,y-53,21,38,trim,0.22); ellipse(c,x-f*35,y-48,17,31,trim,0.11)
        }
        let motion = p.move == .none ? 0.0 : sin(.pi * min(1,Double(p.age)/Double(p.move.wind+p.move.recovery)))
        let reach = p.guarding ? 15.0 : 21+motion*26
        let wrist = x+f*reach, wristY = p.guarding ? head+3 : head+28-motion*14
        func limb(_ ax: Double,_ ay: Double,_ bx: Double,_ by: Double,_ width: Double,_ ink: UInt32) {
            c.line(ax,ay,bx,by,width+3,outline); c.line(ax,ay,bx,by,width,ink)
        }
        if style == .moon {
            let spread = p.move == .batDash || p.h > 0 ? 68.0 : 40.0
            poly(c,outline,[(x,head+29),(x-f*27,head-17),(x-f*spread,head-22),(x-f*spread*0.68,head+10),(x-f*spread*0.85,head+18),(x-f*16,hip)])
            poly(c,cloth,[(x-f*8,head+24),(x-f*27,head-10),(x-f*(spread-8),head-17),(x-f*30,head+10)])
        }
        limb(x,hip,x-f*(18+step),y-5,12,cloth)
        limb(x,hip,x+f*(19+step),y-5,12,cloth)
        limb(x-f*(18+step),y-4,x-f*(13+step),y-3,8,outline)
        limb(x+f*(19+step),y-4,x+f*(28+step),y-4,8,outline)
        poly(c,outline,[(x-f*16,head+13),(x+f*15,head+14),(x+f*12,hip+5),(x-f*12,hip+7)])
        poly(c,cloth,[(x-f*13,head+15),(x+f*12,head+16),(x+f*8,hip),(x-f*10,hip+3)])
        c.line(x-f*9,hip,x+f*9,hip-1,5,trim)
        limb(x-f*10,head+20,x-f*20,head+39,7,cloth)
        limb(x-f*20,head+39,x-f*6,head+34,7,skin)
        limb(x+f*6,head+21,x+f*16,head+34,9,cloth)
        limb(x+f*16,head+34,wrist,wristY,8,skin)
        c.circle(x,head,13,outline); c.circle(x,head,10,skin)
        c.rect(x+(f > 0 ? 3 : -8),head-3,6,2,outline)
        switch style {
        case .blades:
            poly(c,cloth,[(x-f*12,head-11),(x+f*9,head-14),(x+f*15,head-6),(x-f*5,head-4),(x-f*14,head+5)])
            c.circle(x-f*10,head+18,10,trim)
            let sy = p.guarding ? -59.0 : -41+motion*44
            let sx = p.guarding ? 6.0 : 23+motion*(p.move == .thrust ? 64 : 37)
            poly(c,0xeaf1dd,[(wrist-f*3,wristY),(wrist+sx*f,wristY+sy),(wrist+f*6,wristY-3)])
            c.line(wrist-f*6,wristY-4,wrist+f*7,wristY+4,4,trim)
        case .pit:
            c.rect(x-9,head+1,19,7,cloth)
            c.line(x-f*8,head-8,x+f*7,head-9,5,cloth)
            poly(c,cloth,[(x-f*5,hip),(x+f*9,hip),(x+f*6,y-7),(x-f*3,y-16)])
            c.line(x-f*9,head+15,x+f*4,hip-1,5,trim); c.circle(wrist,wristY,5,trim)
        case .moon:
            poly(c,trim,[(x-f*12,head-6),(x-f*17,head-24),(x-f*6,head-14),(x+f*10,head-12),(x+f*14,head+1),(x+f*4,head-6),(x-f*9,head+8)])
            for i in 0..<3 {
                let d = Double(i)*4
                c.line(wrist,wristY+d,wrist+f*(10+motion*14),wristY+d-5,2,0xf7e2bc)
            }
        case .gears:
            poly(c,outline,[(x-f*12,head-6),(x-f*22,head-15),(x-f*7,head-15),(x-f*10,head-22),(x+f*10,head-15),(x+f*14,head-6)])
            c.line(x-10,head-5,x+9,head-5,4,cloth)
            let dx = f*(18+33*motion), dy = -50+46*motion
            poly(c,0x292835,[(wrist-6,wristY),(wrist+dx-11,wristY+dy),(wrist+dx+8,wristY+dy-7),(wrist+8,wristY)])
            c.line(wrist+6*f,wristY-4,wrist+dx+6*f,wristY+dy-5,4,0xdcc8b2)
        }
        if p.guarding {
            c.line(x+f*32,head-6,x+f*38,head+18,3,0xa8e5ff,0.9)
            c.line(x+f*38,head+18,x+f*31,head+34,3,0xa8e5ff,0.7)
        }
    }
    func draw(_ c: Canvas) {
        stage(c)
        if red.z > blue.z { fighter(c,blue,false); fighter(c,red,true) }
        else { fighter(c,red,true); fighter(c,blue,false) }
        if impact > 0 {
            for i in 0..<9 {
                let a = Double(i)*2 * .pi / 9
                let r = Double(16-impact)*1.6 + 9
                c.line(sparkX+cos(a)*r*0.4,sparkY+sin(a)*r*0.4,sparkX+cos(a)*r,sparkY+sin(a)*r,3,accent,Double(impact)/15)
            }
        }
        c.rect(0,0,960,74,0x161b26,0.94)
        c.text("1P",30,10,15,accent); c.text(style.english.uppercased(),76,8,19,0xffeed6)
        c.text("R\(round)   /   LV.\(tier)",655,12,15,0xffeed6)
        c.text(human ? "2P" : "CPU",875,10,16,accent)
        c.rect(30,41,374,15,0x4b4050); c.rect(556,41,374,15,0x4b4050)
        let rw = Double(red.hp)*3.74, bw = Double(blue.hp)*3.74
        c.rect(404-rw,41,rw,15,red.hp < 25 ? 0xfa704b : 0x83ccb3)
        c.rect(556,41,bw,15,blue.hp < 25 ? 0xfa704b : 0xd7a27d)
        c.text(String((max(0,limit)+119)/120),459,17,27,0xffe6ba)
        for i in 0..<2 {
            let x = Double(i)*12
            c.circle(396-x,65,3,i < leftWins ? accent : 0x585963)
            c.circle(564+x,65,3,i < rightWins ? accent : 0x585963)
        }
        if messageTime > 0 && finishWindow == 0 && delay == 0 && outcome == .playing {
            c.rect(373,91,214,34,0x1a1724,0.85); c.text(message,390,96,17,accent)
        }
        c.rect(0,475,960,65,0x161923,0.96)
        let hint: String
        switch style {
        case .blades: hint = "8-WAY RUN    /    主键 横斩    ·    前＋主键 纵斩    ·    副键 弹剑    ·    双键 推肩"
        case .pit: hint = "KOMBAT    /    主键 刺拳    ·    下＋主键 上勾拳    ·    副键 格挡    ·    双键 投摔"
        case .moon: hint = "NIGHT CHAIN    /    主键 → 下＋主键 → 副键    ·    上 跳起追击    ·    空中副键 蝠袭"
        case .gears: hint = "TENSION    /    主键 快斩    ·    副键 重斩    ·    双键 50% 取消"
        }
        c.text(hint,29,487,16,0xf4dec5)
        if style == .gears {
            c.rect(31,519,255,6,0x53484e); c.rect(31,519,Double(red.meter)*2.55,6,accent)
            c.rect(674,519,255,6,0x53484e); c.rect(929-Double(blue.meter)*2.55,519,Double(blue.meter)*2.55,6,accent)
            c.rect(158,517,2,10,0xf3e7d6); c.rect(800,517,2,10,0xf3e7d6)
        } else { c.text("BEST OF THREE",31,518,10,accent) }
        if finishWindow > 0 {
            c.rect(278,157,404,86,0x251b23,0.94)
            c.text("FINISH  •  ↓    ↑    主键",304,170,25,0xffc163)
            c.text("输入进度  \(sequence) / 3",305,211,15,0xffecd3)
        } else if delay > 0 || outcome != .playing {
            c.rect(314,173,332,73,0x171723,0.94)
            c.text(roundMessage,343,185,26,accent)
            c.text("\(leftWins)   ─   \(rightWins)",447,220,15,0xf5e7d2)
        }
    }
}
