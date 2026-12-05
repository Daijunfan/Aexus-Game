import Foundation
import CoreGraphics
import OldGamesArcadeCore

private func earlyDemo(_ tick: Int, _ game: Int) -> InputFrame {
    var buttons: Set<Button> = []
    var edges: Set<Button> = []
    switch game {
    case 1:
        if tick < 27 { buttons.insert(.right) }
        if tick >= 33 && tick < 91 { buttons.insert(.action) }
        if tick == 28 || tick == 83 { edges.insert(.alt) }
    case 2:
        if tick < 17 || (tick >= 77 && tick < 116) { buttons.insert(.right) }
        if tick == 4 { edges.insert(.alt) }
        if [19, 52, 81, 114].contains(tick) { edges.insert(.action) }
    case 3:
        if tick < 18 || (tick >= 46 && tick < 82) { buttons.insert(.right) }
        if tick == 10 { edges.insert(.alt) }
        if tick >= 30 { buttons.insert(.action) }
        if tick < 69 { buttons.insert(.p2Right) }
        if tick < 12 { buttons.insert(.p2Up) }
        if tick >= 69 { buttons.insert(.p2Action) }
        if tick == 61 { edges.insert(.p2Alt) }
    default:
        if tick < 15 { buttons.insert(.right) }
        if tick == 11 || tick == 95 { edges.insert(.alt) }
        if tick >= 55 && tick < 78 { buttons.insert(.left) }
        if tick >= 27 { buttons.insert(.action) }
    }
    return InputFrame(held: buttons.union(edges), pressed: edges)
}

let earlyGames: [Cartridge] = [
    Cartridge("pack03-01", "狂扁小朋友", "Dad 'n Me", "清版动作",
              "方向键移动，Z 连击攒怒。X 抓人，Z 追打，再按 X 把人抛向同伴。满怒进入狂暴。",
              make: { PlaygroundBruiser($0) }, demo: { earlyDemo($0, 1) }),
    Cartridge("pack03-02", "闪客快打", "Crazy Flasher", "清版动作",
              "方向键走位，Z 挥拳或开火，X 切换枪械。在左侧军火箱按 X，用五元赏金买弹匣。",
              make: { StreetContract($0) }, demo: { earlyDemo($0, 2) }),
    Cartridge("pack03-03", "双截龙", "Double Dragon", "清版动作",
              "方向键移动，Z 出拳或膝击，X 抢棍、抓敌或摔投。P2 用 WASD 加入，F 出拳，G 飞踢或合力摔投。",
              make: { DragonBrothers($0) }, demo: { earlyDemo($0, 3) }),
    Cartridge("pack03-04", "吞食天地II", "Warriors of Fate", "清版动作",
              "方向键走位。Z 挥刀，X 冲锋，下＋X 下马。步战 X 擒摔，靠近战马按 X 上马。",
              make: { CavalryPass($0) }, demo: { earlyDemo($0, 4) })
]

private struct FighterInk {
    let c: Canvas
    let x, y, face: Double
    let outline: UInt32 = 0x252433

    init(_ c: Canvas, _ x: Double, _ y: Double, _ face: Double) {
        self.c = c; self.x = x; self.y = y; self.face = face
    }
    func shape(_ points: [(Double, Double)], _ fill: UInt32, _ border: Double = 2.6) {
        guard let first = points.first else { return }
        let g = c.context
        g.saveGState()
        g.beginPath()
        g.move(to: CGPoint(x: x + first.0 * face, y: y + first.1))
        for p in points.dropFirst() { g.addLine(to: CGPoint(x: x + p.0 * face, y: y + p.1)) }
        g.closePath()
        g.setFillColor(c.color(fill))
        g.setStrokeColor(c.color(outline))
        g.setLineJoin(.round)
        g.setLineWidth(border)
        if border > 0 { g.drawPath(using: .fillStroke) } else { g.fillPath() }
        g.restoreGState()
    }
    func line(_ a: Double, _ b: Double, _ e: Double, _ f: Double, _ width: Double, _ color: UInt32) {
        c.line(x+a*face, y+b, x+e*face, y+f, width, color)
    }
    func limb(_ a: Double, _ b: Double, _ e: Double, _ f: Double, _ width: Double, _ color: UInt32) {
        line(a,b,e,f,width+4,outline)
        line(a,b,e,f,width,color)
    }
    func disk(_ a: Double, _ b: Double, _ r: Double, _ color: UInt32) {
        c.circle(x+a*face, y+b, r, color)
    }
}

private func derbyBruiser(_ c: Canvas, _ x: Double, _ feet: Double, _ face: Double,
                           _ gait: Int, _ punching: Bool, _ hurt: Bool, _ grabbing: Bool, _ furious: Bool) {
    let s = FighterInk(c, x, feet, face)
    let skin: UInt32 = hurt ? 0xffdec3 : (furious ? 0xcf65b3 : 0x9855be)
    let rim: UInt32 = furious ? 0xfa8ad1 : 0xcb8be9
    let step = sin(Double(gait) * 0.11) * 6
    s.line(-26,2,25,2,9,0x4d4352)
    s.limb(-12,-24,-18-step,-8,14,0x594284)
    s.limb(12,-24,17+step,-7,14,skin)
    s.shape([(-25-step,-10),(-11-step,-10),(-7-step,-2),(-27-step,-2)],0x383343)
    s.shape([(11+step,-11),(23+step,-9),(29+step,-3),(10+step,-2)],0x423748)
    // The back arm swings behind a barrel chest. The front fist changes outline on contact.
    let reach = punching ? 48.0 : (grabbing ? 31.0 : 20.0)
    let fistHeight = punching ? -46.0 : (grabbing ? -42.0 : -34.0)
    s.limb(-12,-51,-25,-38,17,skin)
    s.limb(-25,-39,-21,-27,15,skin)
    s.shape([(-23,-64),(-8,-69),(12,-65),(23,-55),(15,-29),(5,-22),(-14,-25),(-24,-42)],skin)
    s.shape([(-17,-37),(-2,-32),(16,-35),(17,-23),(5,-18),(-16,-21)],0x313247)
    s.line(-8,-29,8,-28,4,0xc6a774)
    s.line(-18,-55,-6,-61,4,rim)
    s.limb(12,-55,25,-49,18,skin)
    s.limb(25,-49,reach,fistHeight,15,skin)
    s.disk(reach+2,fistHeight,10,s.outline)
    s.disk(reach+2,fistHeight,8,skin)
    s.line(reach-2,fistHeight-3,reach+4,fistHeight-4,3,rim)
    let shift = hurt ? -6.0 : (punching ? 3.0 : 0.0)
    let h = FighterInk(c, x+face*shift, feet + (hurt ? 3 : 0), face)
    h.shape([(-17,-82),(-11,-93),(4,-95),(17,-88),(21,-73),(16,-65),(8,-61),(-11,-65),(-19,-73)],0x754998,3.5)
    h.shape([(-11,-84),(0,-89),(11,-86),(17,-77),(13,-70),(8,-69),(6,-63),(-2,-64),(-9,-69),(-14,-76)],hurt ? 0xffe3bb : 0xf5e4bd,3)
    h.shape([(-11,-80),(-1,-77),(-5,-73),(-10,-74)],0x392941,0)
    h.shape([(3,-78),(14,-83),(13,-76),(6,-73)],0x392941,0)
    h.shape([(1,-75),(4,-70),(-2,-70)],0x49364f,0)
    h.line(-2,-66,-2,-69,2,0x61505a)
    h.line(4,-65,4,-68,2,0x61505a)
}

private func dragonFighter(_ c: Canvas, _ x: Double, _ feet: Double, _ face: Double, _ gait: Int,
                           _ hitting: Bool, _ hurt: Bool, _ jimmy: Bool, _ knee: Bool, _ rod: Bool) {
    let s = FighterInk(c,x,feet,face)
    let gi: UInt32 = hurt ? 0xffded1 : (jimmy ? 0xd64d41 : 0x387fbd)
    let fold: UInt32 = jimmy ? 0x92333d : 0x2a426d
    let trim: UInt32 = jimmy ? 0xff9f63 : 0x8cd6ed
    let skin: UInt32 = 0xefb58a
    let stride = sin(Double(gait) * 0.12) * 7
    let hip = hurt ? -6.0 : 0
    s.line(-23,2,21,2,7,0x484551)
    s.limb(-7,-32,-15-stride,-8,11,fold)
    s.shape([(-20-stride,-12),(-10-stride,-11),(-8-stride,-5),(-3-stride,-3),(-3-stride,-1),(-22-stride,-1)],0x303340)
    if knee {
        s.limb(5,-29,20,-40,12,gi)
        s.limb(20,-40,16,-21,9,fold)
        s.line(13,-20,20,-17,6,0x342f39)
    } else {
        s.limb(6,-31,15+stride,-10,12,gi)
        s.shape([(9+stride,-11),(19+stride,-12),(21+stride,-6),(28+stride,-3),(28+stride,-1),(8+stride,-1)],0x343343)
    }
    let body = FighterInk(c,x+face*hip,feet,face)
    body.limb(-6,-52,-19,-41,9,skin)
    body.limb(-19,-41,-5,-45,7,skin)
    body.shape([(-15,-56),(-6,-64),(3,-64),(14,-58),(10,-41),(14,-28),(-1,-25),(-13,-29)],gi)
    body.shape([(-5,-63),(0,-49),(8,-62),(4,-63),(0,-59)],skin,1.5)
    body.line(-9,-59,-2,-45,3,trim)
    body.line(-9,-34,10,-35,5,0x332f38)
    body.shape([(1,-36),(6,-35),(12,-23),(5,-24)],trim)
    body.shape([(-9,-74),(-3,-80),(9,-77),(11,-69),(7,-62),(-3,-63),(-9,-68)],skin)
    body.shape([(-11,-69),(-13,-79),(-6,-78),(-3,-85),(2,-81),(9,-82),(12,-76),(3,-72),(-5,-73)],jimmy ? 0x783d2f : 0xd6a34d)
    body.line(-10,-74,9,-75,3,jimmy ? 0xffc25f : 0xcd4c41)
    body.shape([(-10,-75),(-22,-77),(-16,-72),(-25,-68),(-10,-71)],jimmy ? 0xffbf70 : 0xc24a44,1.5)
    body.line(5,-70,9,-70,2.4,0x312b36)
    let end = hitting ? (jimmy ? 39.0 : 44.0) : (jimmy ? 12.0 : 20.0)
    let high = hitting ? (jimmy ? -61.0 : -51.0) : -52.0
    body.limb(9,-53,hitting ? 23 : 19,hitting ? -54 : -43,11,skin)
    body.limb(hitting ? 23 : 19,hitting ? -54 : -43,end,high,8,skin)
    body.line(end-3,high+1,end+2,high-2,9,trim)
    if rod {
        body.limb(end,high,end+(hitting ? 40 : 15),high-(hitting ? 8 : 34),5,0xb9d0d6)
        body.line(end-1,high+2,end+2,high-5,7,0x594e4d)
    }
}

private func streetAgent(_ c: Canvas, _ x: Double, _ feet: Double, _ face: Double,
                         _ gait: Int, _ hitting: Bool, _ hurt: Bool, _ pistol: Bool, _ flash: Int) {
    let s = FighterInk(c,x,feet,face)
    let coat: UInt32 = hurt ? 0xffdec2 : 0x344452
    let pace = sin(Double(gait)*0.11)*7
    s.line(-19,2,21,2,7,0x45434b)
    s.limb(-6,-29,-13-pace,-8,12,0x303444)
    s.limb(7,-28,13+pace,-8,12,0x495667)
    s.line(-16-pace,-5,-7-pace,-3,7,0x252735)
    s.line(11+pace,-4,21+pace,-3,7,0x292b35)
    let lean = hurt ? -6.0 : (hitting ? 4.0 : 0.0)
    let b = FighterInk(c,x+face*lean,feet,face)
    b.shape([(-13,-63),(-5,-69),(8,-64),(14,-56),(7,-44),(12,-23),(-4,-28),(-20,-20),(-14,-41)],coat,3)
    b.shape([(-10,-64),(-6,-56),(1,-49),(7,-61),(3,-64),(-1,-58)],0xe4bc79)
    b.line(-12,-39,6,-36,4,0xab724b)
    b.limb(-9,-53,-20,-39,9,coat)
    b.limb(-20,-39,-8,-45,7,0xd4a77e)
    b.shape([(-12,-77),(-5,-84),(9,-79),(13,-71),(8,-64),(-2,-65),(-10,-70)],0xe2ae86)
    b.shape([(-14,-68),(-16,-82),(-9,-80),(-12,-90),(-2,-84),(3,-89),(9,-84),(17,-82),(11,-77),(3,-77),(-6,-73),(-8,-67)],0x282431)
    b.line(-5,-74,11,-74,3,0xa84f47)
    b.line(7,-73,12,-74,2,0xffbc76)
    let hand = pistol ? (flash > 0 ? 29.0 : 36.0) : (hitting ? 41.0 : 17.0)
    let height = pistol ? (flash > 0 ? -58.0 : -55.0) : (hitting ? -50.0 : -46.0)
    b.limb(8,-55,pistol || hitting ? 24 : 16,pistol ? -52 : -45,10,coat)
    b.limb(pistol || hitting ? 24 : 16,pistol ? -52 : -45,hand,height,8,0xe2ae86)
    b.disk(hand,height,5,0x353244)
    if pistol {
        b.shape([(hand-3,height-8),(hand+18,height-8),(hand+19,height-3),(hand+6,height-2),
                 (hand+4,height+6),(hand-2,height+5),(hand,height-2),(hand-4,height-2)],0xaabec1,2)
        if flash > 0 {
            b.shape([(hand+19,height-5),(hand+29,height-12),(hand+26,height-6),(hand+37,height-4),
                     (hand+26,height-2),(hand+30,height+4)],0xffdb77,0)
        }
    }
}

private func passWarlord(_ c: Canvas, _ x: Double, _ feet: Double, _ face: Double, _ gait: Int,
                         _ striking: Bool, _ hurt: Bool, _ mounted: Bool) {
    let baseline = feet - (mounted ? 21.0 : 0.0)
    let s = FighterInk(c,x,baseline,face)
    let armor: UInt32 = hurt ? 0xffe5c1 : 0x397561
    let step = sin(Double(gait)*0.11)*5
    if !mounted { s.line(-23,2,23,2,7,0x65533f) }
    s.limb(-8,-27,mounted ? -19 : -13-step,mounted ? -13 : -7,11,0x33483f)
    s.limb(7,-27,mounted ? 17 : 12+step,mounted ? -9 : -7,11,0x4e5d52)
    if mounted { s.line(12,-8,22,-7,7,0x443b3a) }
    else { s.line(-16-step,-3,-8-step,-3,7,0x383a37); s.line(8+step,-3,19+step,-3,7,0x383a37) }
    s.shape([(-15,-58),(-7,-66),(5,-65),(14,-60),(17,-46),(10,-34),(18,-23),(5,-16),(-1,-26),(-14,-17),(-20,-25),(-13,-43)],armor,3)
    s.line(-11,-55,9,-32,5,0xd4aa61)
    s.line(-13,-34,12,-34,5,0x813f39)
    s.shape([(-17,-60),(-7,-62),(-3,-55),(-9,-49),(-20,-51)],0xaf965d)
    s.shape([(-10,-78),(-3,-84),(9,-80),(12,-71),(7,-62),(-3,-62),(-11,-68)],0xc68e62)
    s.shape([(-10,-68),(-4,-65),(2,-67),(9,-67),(7,-52),(3,-41),(0,-50),(-3,-45),(-8,-57)],0x283a35)
    s.shape([(-14,-79),(-11,-87),(1,-90),(10,-84),(13,-77),(3,-78),(-7,-76),(-15,-70)],0x34705e)
    s.line(-12,-79,10,-81,4,0xdba857)
    s.line(3,-74,9,-74,2.5,0x363033)
    s.limb(9,-54,19,-46,10,armor)
    s.limb(19,-46,27,-50,8,0xb68a64)
    if striking {
        s.limb(-13,-43,77,-57,4,0xa2774c)
        s.shape([(66,-56),(70,-63),(83,-63),(96,-70),(92,-60),(81,-52),(69,-50)],0xd9e5c6)
        s.shape([(63,-56),(68,-57),(62,-46),(56,-43)],0xc6453d)
    } else {
        s.limb(7,-17,39,-85,4,0xa2774c)
        s.shape([(34,-82),(37,-94),(48,-101),(52,-111),(54,-97),(49,-85),(40,-77)],0xd9e5c6)
        s.shape([(34,-82),(38,-82),(33,-68),(27,-61)],0xbc4740)
    }
}

private func earlyHorse(_ c: Canvas, _ x: Double, _ ground: Double, _ face: Double, _ pace: Double) {
    let y = ground - 24
    c.line(x - face * 17, y - 1, x + face * 18, y - 1, 24, 0x8f5038)
    c.line(x + face * 15, y - 4, x + face * 22, y - 24, 12, 0xab6441)
    c.line(x + face * 21, y - 24, x + face * 33, y - 20, 9, 0x9e5b3a)
    c.line(x + face * 19, y - 23, x + face * 20, y - 31, 4, 0x65362c)
    c.circle(x + face * 25, y - 25, 1.8, 0x211e23)
    c.line(x - face * 23, y - 4, x - face * 35, y + 5, 6, 0x332f31)
    for leg in 0..<4 {
        let anchor = x + Double([-16, -10, 10, 16][leg])
        let shift = (leg == 0 || leg == 3) ? pace : -pace
        c.line(anchor, y + 6, anchor + shift, ground - 1, 5, leg % 2 == 0 ? 0x603a33 : 0x8f5038)
        c.line(anchor + shift, ground, anchor + shift + face * 3, ground, 4, 0x33313a)
    }
    let s = FighterInk(c, x, ground, face)
    s.shape([(-27,-32),(-17,-38),(9,-38),(19,-52),(22,-60),(28,-60),(32,-51),(43,-46),
             (43,-40),(38,-37),(28,-40),(20,-24),(11,-17),(-9,-15),(-25,-21)],0xa76443,3)
    s.shape([(7,-39),(16,-56),(23,-60),(20,-48),(15,-44),(12,-36)],0x473c39)
    s.line(30,-46,40,-41,3,0xdab984)
    s.disk(29,-49,2,0x25212c)
    s.shape([(-16,-37),(7,-39),(14,-29),(6,-21),(-15,-24)],0x4e786c)
    s.line(-14,-26,5,-23,3,0xe3bd74)
}

private final class PlaygroundBruiser: Brawler {
    private var captive: StreetFoe?
    private var grip = 0
    private var rage = 0
    private var berserk = 0
    private var chain = 0
    private var chainWindow = 0
    private var arc = 0
    private var hurtAt = 0
    private var tossed: StreetFoe?
    private var tossDirection = 1.0
    private var struck: Set<ObjectIdentifier> = []

    init(_ level: Int) { super.init(level, style: 1); hurtAt = hp }
    override var detail: String {
        if captive != nil { return "擒拿中　攻击追打 · 特殊投掷" }
        return berserk > 0 ? "暴走 · \(berserk / 12)　连击 \(chain)" : "怒气 \(rage)/100　连击 \(chain)"
    }
    override var ruleKey: String { "\(grip)/\(rage)/\(berserk)/\(chain)/\(arc)" }

    private func addRage(_ amount: Int) {
        if berserk == 0 { rage = min(100, rage + amount) }
        if rage >= 100 { rage = 0; berserk = 410; tone(172, 0.21, 0.22, 1) }
    }
    override func special(_ i: InputFrame) {
        if let target = captive {
            target.hp -= 12 + chain
            target.stun = 55
            tone(98, 0.13, 0.21, 3)
            tossed = target
            tossDirection = facing
            arc = 27
            struck = [ObjectIdentifier(target)]
            captive = nil
            grip = 0
            addRage(11)
        } else if let target = nearest, abs(target.x - x) < 68, abs(target.y - y) < 38 {
            captive = target
            facing = target.x >= x ? 1 : -1
            grip = target.boss ? 52 : 148
            target.stun = grip
        } else {
            x = max(32, min(928, x + facing * 31))
            cooldown = max(cooldown, 10)
        }
    }
    override func strike(_ i: InputFrame) {
        cooldown = berserk > 0 ? 12 : 22
        var connected = false
        if let target = captive {
            target.hp -= 6
            grip -= 21
            connected = true
        } else {
            let heavy = chain % 4 == 3
            connected = melee(berserk > 0 ? 17 : (heavy ? 14 : 8), reach: heavy ? 84 : 62,
                              width: 33, push: heavy ? 33 : 3) > 0
        }
        if connected {
            chain += 1
            chainWindow = 84
            addRage(8 + min(chain, 10))
        }
    }
    override func passive(_ i: InputFrame) {
        berserk = max(0, berserk - 1)
        chainWindow = max(0, chainWindow - 1)
        if chainWindow == 0 { chain = 0 }
        if hp < hurtAt { addRage(13) }
        hurtAt = hp
        if let target = captive {
            grip -= 1
            if grip <= 0 || target.hp <= 0 { captive = nil }
            else { target.x = x + facing * 23; target.y = y; target.stun = 4 }
        }
        if arc > 0, let body = tossed {
            arc -= 1
            body.x = max(30, min(930, body.x + 9 * tossDirection))
            for other in enemies where other.hp > 0 && !struck.contains(ObjectIdentifier(other)) {
                if abs(other.x - body.x) < 34 && abs(other.y - body.y) < 36 {
                    tone(146, 0.09, 0.2, 2)
                    other.hp -= 17
                    other.stun = 35
                    struck.insert(ObjectIdentifier(other))
                    addRage(10)
                }
            }
            if arc == 0 { tossed = nil }
        }
    }
    override func extraScene(_ c: Canvas) {
        // Monkey bars and slide above the playable lane.
        c.line(635, 253, 659, 169, 7, 0x454366)
        c.line(659, 169, 799, 169, 7, 0xffc343)
        c.line(799, 169, 831, 254, 7, 0x454366)
        for n in 0..<6 {
            let post = 668 + Double(n) * 22
            c.line(post, 170, post - 9, 192, 3, 0x827a96)
            c.line(post - 9, 192, post - 1, 192, 4, 0xf4a649)
        }
        c.rect(102, 143, 159, 55, 0x5b3982)
        c.rect(106, 147, 151, 47, 0xffde6c)
        c.text(["AFTER SCHOOL", "SKATE PARK", "HOOP COURT"][max(0, min(2, wave - 1))], 115, 157, 19, 0x503569)
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        derbyBruiser(c, x, feet, facing, gait, hitting, hurt, captive != nil, berserk > 0)
    }
    override func extraDraw(_ c: Canvas) {
        if berserk > 0 {
            for n in 0..<5 {
                let angle = Double(n) * 1.25 + Double(tick % 90) * 0.07
                c.line(x + cos(angle) * 25, y - 28 + sin(angle) * 26,
                       x + cos(angle) * 32, y - 28 + sin(angle) * 33, 3, 0xffd250)
            }
        }
        if let body = tossed, arc > 0 {
            let lift = sin(Double(arc) / 27 * .pi) * 33
            c.line(body.x - tossDirection * 29, body.y - 25 - lift, body.x, body.y - 25 - lift, 8, 0x9a6cfa)
        }
    }
}

private final class StreetContract: Brawler {
    private var cash = 8
    private var bullets = 6
    private var drawn = false
    private var mark: StreetFoe?
    private var payouts = 0
    private var flash = 0
    private var traceX = 0.0
    private var traceY = 0.0
    private var clause = 0
    private var contractHits = 0
    private var lastShotHitMark = false
    private var markPaidWithGun = false
    private let terms = ["指定悬赏", "徒手结案", "单发命中"]

    init(_ level: Int) { super.init(level, style: 2) }
    override var detail: String { "\(terms[clause])　$\(cash)　\(drawn ? "手枪" : "拳套")　弹数 \(bullets)　结案 \(payouts)" }
    override var ruleKey: String { "\(cash)/\(bullets)/\(drawn)/\(payouts)/\(mark?.number ?? -1)/\(clause)/\(contractHits)/\(lastShotHitMark)/\(markPaidWithGun)" }
    override func special(_ i: InputFrame) {
        if x < 114 && abs(y - 369) <= 48 && bullets < 9 && cash >= 5 {
            bullets = min(12, bullets + 6)
            tone(790, 0.06, 0.12, 0)
            cash -= 5
            drawn = true
        } else { drawn.toggle() }
    }
    override func strike(_ i: InputFrame) {
        guard drawn, bullets > 0 else {
            if drawn { drawn = false }
            cooldown = 19
            _ = melee(10, reach: 62, width: 31, push: 6)
            return
        }
        tone(85, 0.09, 0.24, 3)
        bullets -= 1
        cooldown = 27
        flash = 9
        let ray = enemies.filter { $0.hp > 0 && ($0.x - x) * facing > -3 && abs($0.y - y) < 24 }
            .min { abs($0.x - x) < abs($1.x - x) }
        traceX = ray?.x ?? (facing > 0 ? 943 : 17)
        traceY = y - 46
        lastShotHitMark = ray != nil && ray === mark
        if lastShotHitMark { contractHits += 1 }
        if let target = ray {
            target.hp -= target === mark ? 25 : 16
            target.stun = 21
            if target === mark && target.hp <= 0 { markPaidWithGun = true }
        }
    }
    override func onDefeat(_ foe: StreetFoe) {
        guard foe === mark else { return }
        let bonus = clause == 0 || (clause == 1 && !markPaidWithGun) || (clause == 2 && contractHits == 1 && lastShotHitMark)
        cash += (foe.boss ? 16 : 6) + (bonus ? 3 : 0)
        tone(bonus ? 824 : 549, 0.14, 0.14, 0)
        payouts += 1
        mark = nil
    }
    override func passive(_ i: InputFrame) {
        flash = max(0, flash - 1)
        if mark == nil {
            mark = enemies.last(where: { $0.hp > 0 })
            clause = (payouts + level - 1) % terms.count
            contractHits = 0
            lastShotHitMark = false
            markPaidWithGun = false
        }
    }
    override func extraScene(_ c: Canvas) {
        c.rect(686, 130, 152, 94, 0x141924)
        c.rect(692, 136, 140, 82, 0x283338)
        c.text("通　缉", 729, 140, 19, 0xffb464)
        c.rect(713, 174, 98, 2, 0x9d8062)
        c.text("赏金  $\(mark?.boss == true ? 16 : 6)", 720, 182, 15, 0xf2deb3)
        c.rect(37, 343, 66, 37, 0x403b40)
        c.rect(32, 340, 74, 7, 0x738878)
        c.text("$5 弹匣", 41, 350, 13, 0xffe1a7)
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        streetAgent(c, x, feet, facing, gait, hitting, hurt, drawn, flash)
    }
    override func extraDraw(_ c: Canvas) {
        if let target = mark, target.hp > 0 {
            c.line(target.x - 6, target.y - 62, target.x, target.y - 56, 2, 0xffc86a)
            c.line(target.x, target.y - 56, target.x + 6, target.y - 62, 2, 0xffc86a)
        }
        if drawn && flash > 0 {
            c.line(x + facing * 66, y - 61, traceX, traceY, 2, 0xffd56b, Double(flash) / 14)
        }
    }
}

private final class DragonBrothers: Brawler {
    private var partner = false
    private var jimX = 142.0
    private var jimY = 390.0
    private var jimFace = 1.0
    private var jimHP = 76
    private var jimRecovery = 0
    private var jimInvuln = 0
    private var jimPunch = 0
    private var captive: StreetFoe?
    private var grip = 0
    private var knees = 0
    private var baton = 0
    private var rodX = 279.0
    private var rodY = 365.0
    private var rodOnFloor = true
    private var lastWave = 0

    init(_ level: Int) { super.init(level, style: 3) }
    override var detail: String {
        let brother = partner ? "吉米 \(max(0, jimHP))" : "P2 方向加入"
        return "\(brother)　钢管 \(baton)　\(captive == nil ? "贴身擒拿" : "膝击 ×\(knees)")"
    }
    override var ruleKey: String { "\(partner)/\(Int(jimX))/\(Int(jimY))/\(jimHP)/\(baton)/\(rodOnFloor)/\(grip)/\(knees)" }
    private func throwCaptive(_ foe: StreetFoe, pair: Bool) {
        tone(pair ? 202 : 131, 0.12, 0.19, 2)
        foe.hp -= pair ? 35 : 13
        foe.stun = 52
        foe.x = max(33, min(927, x + facing * (pair ? 113 : 76)))
        for enemy in enemies where enemy !== foe && enemy.hp > 0 {
            if abs(foe.x - enemy.x) < 49 && abs(foe.y - enemy.y) < 38 {
                enemy.hp -= pair ? 17 : 8
                enemy.stun = 27
            }
        }
        grip = 0
        captive = nil
    }
    override func special(_ i: InputFrame) {
        if let foe = captive { throwCaptive(foe, pair: partner && jimHP > 0 && abs(jimX - foe.x) < 63 && abs(jimY - foe.y) < 40); return }
        if rodOnFloor && abs(x - rodX) < 60 && abs(y - rodY) < 45 {
            tone(502, 0.09, 0.17, 1)
            baton = 9
            rodOnFloor = false
        } else if let foe = nearest, abs(x - foe.x) < 55 && abs(y - foe.y) < 34 {
            captive = foe
            grip = foe.boss ? 64 : 142
            knees = 0
            facing = foe.x >= x ? 1 : -1
        }
    }
    override func strike(_ i: InputFrame) {
        cooldown = 24
        if let foe = captive {
            foe.hp -= 9
            knees += 1
            if knees >= 3 { throwCaptive(foe, pair: false) }
        } else if baton > 0 {
            if melee(17, reach: 99, width: 31, push: 18) > 0 { baton -= 1 }
        } else {
            _ = melee(9, reach: 65, width: 31, push: 6)
        }
    }
    override func passive(_ i: InputFrame) {
        if lastWave != wave {
            lastWave = wave
            if baton == 0 { rodOnFloor = true; rodX = wave % 2 == 0 ? 646 : 279; rodY = wave % 2 == 0 ? 404 : 365 }
        }
        if let foe = captive {
            grip -= 1
            if grip <= 0 || foe.hp <= 0 { captive = nil }
            else { foe.x = x + facing * 24; foe.y = y; foe.stun = 5 }
        }
        let keys = i.held.union(i.pressed)
        if !keys.isDisjoint(with: [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]) { partner = true }
        guard partner else { return }
        if jimHP <= 0 {
            if abs(x - jimX) < 47 && abs(y - jimY) < 34 && keys.contains(.alt) && hp > 20 {
                hp -= 14
                jimHP = 36
                jimInvuln = 100
            }
            return
        }
        jimInvuln = max(0, jimInvuln - 1)
        jimPunch = max(0, jimPunch - 1)
        jimRecovery = max(0, jimRecovery - 1)
        let horizontal = (keys.contains(.p2Right) ? 1.0 : 0) - (keys.contains(.p2Left) ? 1.0 : 0)
        let vertical = (keys.contains(.p2Down) ? 1.0 : 0) - (keys.contains(.p2Up) ? 1.0 : 0)
        if horizontal != 0 { jimFace = horizontal }
        jimX = max(30, min(930, jimX + horizontal * 2.65))
        jimY = max(280, min(450, jimY + vertical * 1.95))
        if i.pressed.contains(.p2Alt), jimRecovery == 0 {
            jimRecovery = 45
            if let foe = captive, abs(jimX - foe.x) < 81 && abs(jimY - foe.y) < 41 {
                throwCaptive(foe, pair: true)
            } else {
                jimX = max(30, min(930, jimX + jimFace * 48))
                jimInvuln = 20
                jimPunch = 16
                for foe in enemies where foe.hp > 0 && abs(foe.x - jimX) < 47 && abs(foe.y - jimY) < 35 {
                    foe.hp -= 13
                    foe.stun = 24
                }
            }
        }
        if jimRecovery == 0 && keys.contains(.p2Action) {
            jimRecovery = 23
            jimPunch = 12
            for foe in enemies where foe.hp > 0 && abs(foe.y - jimY) < 33 {
                let distance = (foe.x - jimX) * jimFace
                if distance >= -8 && distance < 64 {
                    foe.hp -= foe === captive ? 15 : 8
                    foe.stun = 16
                }
            }
        }
        if jimInvuln == 0, enemies.contains(where: {
            $0.hp > 0 && $0.stun <= 0 && abs($0.x - jimX) < 32 && abs($0.y - jimY) < 26
        }) {
            jimHP -= 6
            jimInvuln = 83
        }
    }
    override func extraScene(_ c: Canvas) {
        c.rect(630, 143, 198, 95, 0x462c2f)
        for n in 0..<7 { c.line(636, 149 + Double(n) * 14, 821, 149 + Double(n) * 14, 2, 0x624247) }
        c.text("雙　截　龍", 656, 163, 27, 0xffc47b)
        if rodOnFloor {
            c.line(rodX - 20, rodY + 2, rodX + 20, rodY - 4, 6, 0x475763)
            c.line(rodX - 14, rodY, rodX + 18, rodY - 5, 2, 0xd4e7df)
        }
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        dragonFighter(c, x, feet, facing, gait, hitting, hurt, false, captive != nil && hitting, baton > 0)
    }
    override func extraDraw(_ c: Canvas) {
        guard partner else { return }
        if jimHP <= 0 {
            c.line(jimX - 16, jimY - 3, jimX + 10, jimY - 3, 10, 0xa64648)
            c.text("救援", jimX - 12, jimY - 28, 12, 0xffd898)
            return
        }
        if jimInvuln % 12 < 6 && jimInvuln > 0 { c.circle(jimX, jimY - 22, 24, 0xfff1c8, 0.19) }
        dragonFighter(c, jimX, jimY, jimFace, Int(jimX + jimY) % 96, jimPunch > 0, jimInvuln > 0 && jimInvuln % 12 < 6, true, jimPunch > 0 && jimRecovery > 26, false)
        c.text("2P", jimX - 9, jimY - 103, 12, 0xffcf84)
    }
}

private final class CavalryPass: Brawler {
    private var mounted = true
    private var horseX = 0.0
    private var horseY = 0.0
    private var stamina = 100
    private var charge = 0
    private var direction = 1.0
    private var cut = 0
    private var touched: Set<ObjectIdentifier> = []
    private var previousHP = 0

    init(_ level: Int) { super.init(level, style: 4); previousHP = hp }
    override var detail: String { mounted ? "骑战　马力 \(stamina)　特殊冲锋 · 下＋特殊下马" : "步战　特殊擒摔 · 靠近坐骑上马" }
    override var ruleKey: String { "\(mounted)/\(stamina)/\(charge)/\(Int(horseX))/\(Int(horseY))" }
    private func dismount() {
        horseX = max(43, min(915, x - facing * 43))
        horseY = y
        charge = 0
        mounted = false
    }
    override func special(_ i: InputFrame) {
        if mounted {
            if i.held.contains(.down) || i.pressed.contains(.down) { dismount() }
            else if stamina >= 37 && charge == 0 {
                tone(164, 0.19, 0.2, 1)
                charge = 37
                stamina -= 37
                direction = facing
                touched.removeAll()
                invuln = max(invuln, 31)
            }
        } else if abs(horseX - x) < 55 && abs(horseY - y) < 34 {
            mounted = true
            stamina = max(stamina, 45)
        } else if let foe = nearest, abs(foe.x - x) < 62 && abs(foe.y - y) < 36 {
            foe.hp -= foe.boss ? 12 : 21
            foe.x = max(34, min(926, x - facing * 69))
            foe.stun = 38
            invuln = max(invuln, 15)
            facing *= -1
        }
    }
    override func strike(_ i: InputFrame) {
        cooldown = mounted ? 30 : 20
        cut = 16
        _ = melee(mounted ? 15 : 8, reach: mounted ? 108 : 59, width: mounted ? 40 : 30, push: mounted ? 20 : 4)
    }
    override func passive(_ i: InputFrame) {
        cut = max(0, cut - 1)
        if mounted && hp < previousHP {
            stamina = max(0, stamina - 17)
            if stamina == 0 { dismount() }
        }
        previousHP = hp
        if charge > 0 {
            if charge % 9 == 0 { tone(67, 0.045, 0.12, 3) }
            charge -= 1
            facing = direction
            x = max(37, min(923, x + direction * 4.7))
            for foe in enemies where foe.hp > 0 && !touched.contains(ObjectIdentifier(foe)) {
                if abs(foe.x - x) < 53 && abs(foe.y - y) < 38 {
                    foe.hp -= foe.boss ? 19 : 27
                    foe.stun = 38
                    touched.insert(ObjectIdentifier(foe))
                }
            }
        } else if tick % (mounted ? 7 : 4) == 0 { stamina = min(100, stamina + 1) }
    }
    override func extraScene(_ c: Canvas) {
        for n in 0..<3 {
            let px = 710 + Double(n) * 68
            let base = 153.0 + Double(n % 2) * 12
            c.line(px, base - 16, px, 255, 4, 0x765a47)
            c.rect(px + 2, base, 36, 57, n == 1 ? 0xd1a254 : 0x406258)
            c.rect(px + 5, base + 3, 30, 2, 0xf3d98d)
            c.text(["蜀","義","漢"][n], px + 7, base + 14, 21, 0xf6ddaa)
        }
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        if mounted {
            let gallop = sin(Double(tick % 48) / 48 * .pi * 2) * (charge > 0 ? 11 : 3)
            earlyHorse(c, x, feet + 2, facing, gallop)
        }
        passWarlord(c, x, feet, facing, gait, hitting || charge > 0 || cut > 0, hurt, mounted)
    }
    override func extraDraw(_ c: Canvas) {
        if !mounted { earlyHorse(c, horseX, horseY, facing, 0) }
    }
}
