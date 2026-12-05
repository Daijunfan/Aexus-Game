import Foundation
import CoreGraphics
import OldGamesArcadeCore

// All positions are in the shared 960 by 540 playfield.
private func silhouette(_ c: Canvas, _ ox: Double, _ oy: Double, _ scale: Double, _ facing: Double,
                        _ vertices: [(Double, Double)], _ ink: UInt32) {
    guard let start = vertices.first else { return }
    let g = c.context
    g.beginPath()
    g.move(to: CGPoint(x: ox + start.0 * scale * facing, y: oy + start.1 * scale))
    for p in vertices.dropFirst() {
        g.addLine(to: CGPoint(x: ox + p.0 * scale * facing, y: oy + p.1 * scale))
    }
    g.closePath()
    g.setFillColor(c.color(ink))
    g.fillPath()
}

private func beast(_ c: Canvas, _ x: Double, _ y: Double, _ size: Double, _ dir: Double,
                   _ stride: Double, _ reptile: Bool) {
    let hide: UInt32 = reptile ? 0x699554 : 0xaa633e
    let light: UInt32 = reptile ? 0xcde99d : 0xf2b755
    c.line(x - size * 24, y + 2, x + size * 22, y + 2, 9 * size, 0x111d23, 0.4)
    for k in [0, 1] {
        let u = x + (k == 0 ? -17.0 : 14.0) * size * dir
        let v = u + stride * (k == 0 ? -1.0 : 1.0) * size
        c.line(u, y - 18 * size, v, y - 2 * size, 8 * size, hide)
        c.line(v, y - 2 * size, v + 9 * dir * size, y - 2 * size, 4 * size, light)
    }
    silhouette(c,x,y,size,dir,[(-82,-45),(-50,-34),(-26,-39),(-15,-47),(3,-42),(17,-35),(27,-56),(52,-59),(66,-47),(59,-41),(38,-40),(28,-23),(12,-15),(-24,-17),(-40,-26)],hide)
    silhouette(c,x,y,size,dir,[(17,-32),(37,-44),(58,-44),(50,-39),(37,-38),(27,-22),(6,-17),(-15,-18)],light)
    for k in 0..<6 {
        let u = Double(k) * 9 - 42
        silhouette(c,x,y,size,dir,[(u,-34),(u+4,-47-Double(k%3)*3),(u+9,-37)],reptile ? 0xd68e42 : 0x753b44)
    }
    c.circle(x + 47 * size * dir, y - 52 * size, size * 2.2, 0x17292a)
    if !reptile {
        silhouette(c,x,y,size,dir,[(43,-56),(35,-70),(49,-57)],0xf6d8a6)
        c.line(x-13*dir*size,y-38*size,x+8*dir*size,y-34*size,7*size,0x623647)
    }
}

// Local coordinates keep the weapon, hands and clothing aligned as the hero turns.
private struct FighterInk {
    let c: Canvas
    let x, y, dir: Double
    init(_ c: Canvas, _ x: Double, _ y: Double, _ dir: Double) {
        self.c = c; self.x = x; self.y = y; self.dir = dir
    }
    func offset(_ dx: Double, _ dy: Double) -> FighterInk { FighterInk(c,x+dir*dx,y+dy,dir) }
    func poly(_ p: [(Double,Double)], _ color: UInt32) { silhouette(c,x,y,1,dir,p,color) }
    func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ w: Double, _ ink: UInt32) {
        c.line(x+x1*dir,y+y1,x+x2*dir,y+y2,w,ink)
    }
    func disc(_ u: Double,_ v: Double,_ r: Double,_ ink: UInt32) { c.circle(x+u*dir,y+v,r,ink) }
    func limb(_ a: (Double,Double), _ b: (Double,Double), _ d: (Double,Double),
              _ weight: Double, _ color: UInt32, _ shade: UInt32) {
        line(a.0,a.1,b.0,b.1,weight+3,0x232833)
        line(b.0,b.1,d.0,d.1,weight+2,0x232833)
        line(a.0,a.1,b.0,b.1,weight,color)
        line(b.0,b.1,d.0,d.1,max(3,weight-1),shade)
    }
}

private struct FieldMark {
    var x: Double
    var y: Double
}

// Poachers draw the attention of an animal crossing the lane. A well-timed
// hit starts a stampede that can trample either side.
private final class DinoStreet: Brawler {
    private var rounds = 0
    private var clip = FieldMark(x: 313, y: 365)
    private var crateFull = true
    private var dx = 505.0, dy = 360.0, heading = -1.0
    private var rage = 0, kick = 0, flash = 0
    private var clipped: Set<ObjectIdentifier> = []
    private var heroClipped = false, district = 0
    init(_ level: Int) { super.init(level, style: 9) }

    override var detail: String {
        "猎场  ·  子弹 \(rounds)  ·  " + (rage > 0 ? "暴走！离开冲锋线" : "击打恐龙引发暴走")
    }
    override var ruleKey: String { "\(rounds)/\(crateFull)/\(Int(dx))/\(rage)/\(kick)" }

    override func passive(_ i: InputFrame) {
        if district != wave {
            district = wave
            crateFull = true
            clip = FieldMark(x: wave == 1 ? 313 : 420 + Double(wave % 3) * 82, y: min(433, max(298, y)))
            dx = wave % 2 == 0 ? 180 : 740
            dy = min(425,max(290, y + Double(level % 3 - 1) * 31))
            heading = dx > x ? -1 : 1
            rage = 0
        }
        if crateFull && abs(x-clip.x) < 40 && abs(y-clip.y) < 30 {
            tone(690,0.07,0.12,2)
            rounds += 6
            crateFull = false
        }
        flash = max(0,flash-1)
        dx += heading * (rage > 0 ? 4.9 : 0.45)
        if dx < 65 || dx > 902 {
            heading = dx < 65 ? 1 : -1
            dx = min(902,max(65,dx))
        }
        if rage > 0 {
            rage -= 1
            for foe in enemies where foe.hp > 0 && abs(foe.x-dx)<49 && abs(foe.y-dy)<30 {
                if clipped.insert(ObjectIdentifier(foe)).inserted {
                    foe.hp -= 29
                    foe.stun = max(foe.stun,55)
                }
            }
            if !heroClipped && invuln == 0 && abs(x-dx)<39 && abs(y-dy)<26 {
                hp = max(0,hp-12)
                invuln = 55
                heroClipped = true
            }
        }
        if kick > 0 {
            kick -= 1
            x = min(914,max(43,x+3.6*facing))
            if kick % 8 == 0 {
                melee(9,reach:84,width:34,push:17)
                if (dx-x)*facing > -20 && (dx-x)*facing < 115 && abs(y-dy)<44 { stampede() }
            }
        }
    }
    private func stampede() {
        guard rage == 0 else { return }
        tone(71,0.23,0.20,1)
        rage = 108
        heading = facing
        clipped.removeAll()
        heroClipped = false
    }
    override func special(_ i: InputFrame) {
        guard kick == 0 && cooldown <= 3 else { return }
        kick = 26
        cooldown = 40
        invuln = max(invuln,27)
    }
    override func strike(_ i: InputFrame) {
        guard rounds > 0 else {
            super.strike(i)
            if abs(dx-x)<80 && abs(dy-y)<30 { stampede() }
            return
        }
        cooldown = 22
        tone(132,0.052,0.15,3)
        rounds -= 1
        flash = 7
        melee(17,reach:640,width:26,push:11)
        if (dx-x)*facing > 0 && abs(dx-x)<640 && abs(dy-y)<30 { stampede() }
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let flying = kick > 0
        let armed = rounds > 0 || flash > 0
        let rocked = hurt && !flying
        let sway = sin(Double(gait)*Double.pi/48)*6
        let g = FighterInk(c,x,feet,facing)
        c.line(x-18,y+2,x+19,y+2,8,0x182a27,0.54)
        let lift: Double = flying ? 17 + 13*sin(Double(kick)*Double.pi/26) : 0
        let a = g.offset(rocked ? -8 : 0,-lift)
        let skin: UInt32 = rocked ? 0xf7d6b4 : 0xd49a64
        let pants: UInt32 = 0x477860
        if flying {
            a.limb((-6,-36),(-24,-28),(-33,-43),12,0x31584c,0x365745)
            a.limb((5,-37),(25,-42),(49,-46),14,pants,0x61916d)
            a.poly([(44,-53),(58,-52),(59,-40),(47,-39)],0x43372c)
            a.line(48,-41,58,-43,3,0xf0bc78)
        } else {
            a.limb((-7,-36),(-13-sway,-20),(-17-sway,-6),12,0x365a4c,0x405e45)
            a.limb((7,-36),(13+sway,-21),(13+sway,-6),14,0x6b926a,pants)
            a.line(-20-sway,-5,-12-sway,-5,8,0x513c32)
            a.line(10+sway,-4,24+sway,-4,8,0x513c32)
        }
        let b = a.offset(flying ? -8 : (hitting && !armed ? 4 : 0),0)
        b.poly([(-12,-61),(-3,-68),(10,-66),(16,-59),(10,-40),(13,-34),(-12,-33),(-15,-47)],0x293d3d)
        b.poly([(-10,-60),(-3,-65),(10,-63),(13,-57),(7,-41),(-9,-38)],0xe6ca64)
        b.line(-10,-40,9,-39,5,0x3d4737)
        b.poly([(-6,-64),(-10,-76),(-6,-82),(6,-82),(10,-75),(14,-72),(10,-69),(6,-63)],skin)
        b.poly([(-12,-74),(-12,-81),(-3,-87),(6,-86),(11,-79),(19,-78),(18,-75),(6,-76)],0xf5d34e)
        b.line(-11,-78,7,-80,3,0x638057)
        b.line(5,-74,9,-74,2,0x372f2a)
        if armed && !flying {
            b.limb((-10,-58),(3,-47),(25,-51),9,skin,0xb98255)
            b.limb((9,-58),(18,-50),(33,-53),10,skin,0xf1bd81)
            b.poly([(20,-57),(42,-58),(46,-61),(55,-61),(55,-55),(42,-54),(34,-51),(33,-44),(26,-44),(27,-52),(20,-51)],0x32423e)
            b.line(25,-57,52,-59,2,0xabb394)
            if flash > 0 {
                b.poly([(55,-61),(63,-65),(59,-60),(74,-59),(59,-55),(63,-51),(55,-55)],0xffdc78)
                b.line(76,-59,219,-61,2,0xfdd998)
            }
        } else {
            b.limb((-9,-58),(-21,-49),(-14,-56),9,0xaf784f,skin)
            if hitting && !flying && !rocked {
                b.limb((9,-59),(26,-54),(47,-57),12,skin,0xf0b580)
                b.line(42,-58,48,-59,7,0x623f31)
            } else {
                b.limb((9,-58),(rocked ? -3 : 16,-47),(rocked ? -16 : 21,-59),10,skin,0xe6b585)
            }
        }
    }
    override func extraScene(_ c: Canvas) {
        // The tail fins and chrome wheels of the abandoned car mark the hunting ground.
        silhouette(c,110,263,1,1,[(-92,-40),(-35,-30),(-15,-56),(47,-56),(75,-31),(130,-27),(144,-12),(141,0),(-87,0)],0x396c6d)
        silhouette(c,110,263,1,1,[(-25,-32),(-10,-51),(39,-51),(61,-32)],0xaac9ab)
        c.line(26,252,246,245,4,0xe7c291)
        for ax in [64.0,210.0] { c.circle(ax,262,14,0x203134); c.circle(ax,262,6,0xd1bfa1) }
    }
    override func extraDraw(_ c: Canvas) {
        if crateFull {
            c.rect(clip.x-18,clip.y-13,36,15,0x67462d)
            c.rect(clip.x-20,clip.y-16,40,5,0xd2a456)
            c.line(clip.x-11,clip.y-15,clip.x+13,clip.y-15,4,0x343f3d)
        }
        if rage > 0 { c.line(dx,dy+1,dx+heading*118,dy+1,5,0xffad55,0.52) }
        beast(c,dx,dy,0.84,heading,sin(Double(tick)*0.11)*5,true)

    }
}

private final class DockVigilante: Brawler {
    private var magazines = 9, reloadTicks = 0, bombs = 3
    private var pin = 0, burst = 0, recoil = 0, warning = 0
    private var aimY = 0.0, shooterX = 0.0
    private var charge = FieldMark(x: 0, y: 0)
    private var thrown = 0.0, origin = 0.0
    private weak var gunner: StreetFoe?
    private var markedDistrict = -1
    init(_ level: Int) { super.init(level, style: 10) }
    override var detail: String {
        let sidearm = gunner == nil ? "徒手近战" : (reloadTicks > 0 ? "换弹中" : "自动拔枪  \(magazines)/9")
        return "码头清剿  ·  \(sidearm)  ·  手雷 \(bombs)"
    }
    override var ruleKey: String { "\(magazines)/\(bombs)/\(pin)/\(gunner?.hp ?? 0)/\(Int(aimY))" }

    override func passive(_ i: InputFrame) {
        if markedDistrict != wave, let chosen = enemies.last(where: { $0.hp > 0 }) {
            markedDistrict = wave
            gunner = chosen
            warning = 94
            if wave > 1 { bombs = min(4,bombs+1) }
        }
        if let rival = gunner, rival.hp > 0 {
            warning -= 1
            if warning >= 24 { aimY = y; shooterX = rival.x }
            if warning <= 0 {
                if rival.stun <= 0 && abs(y-aimY)<18 && invuln <= 0 {
                    hp = max(0,hp-7)
                    invuln = 48
                }
                warning = max(76,146-12*min(4,level))
            }
        } else { gunner = nil }
        if reloadTicks > 0 { reloadTicks -= 1; if reloadTicks == 0 { magazines = 9 } }
        recoil = max(0,recoil-1)
        burst = max(0,burst-1)
        if pin > 0 {
            pin -= 1
            charge.x = origin + (1 - Double(pin)/45.0) * thrown
            if pin == 0 {
                tone(52,0.22,0.21,3)
                burst = 22
                for foe in enemies where foe.hp > 0 && hypot(foe.x-charge.x,(foe.y-charge.y)*1.8)<149 {
                    foe.hp -= 47
                    foe.stun = max(foe.stun,64)
                }
            }
        }
    }
    override func strike(_ i: InputFrame) {
        guard gunner != nil && magazines > 0 && reloadTicks == 0 else { super.strike(i); return }
        tone(176,0.045,0.13,3)
        magazines -= 1
        recoil = 6
        cooldown = 15
        melee(13,reach:670,width:27,push:4)
        if magazines == 0 { reloadTicks = 79 }
    }
    override func special(_ i: InputFrame) {
        guard bombs > 0 && pin == 0 else { return }
        bombs -= 1
        origin = x
        let range = i.held.contains(.down) ? 40.0 : 143.0
        thrown = min(920,max(40,origin + facing*range))-origin
        charge = FieldMark(x: x,y: y)
        pin = 45
        invuln = max(invuln,27)
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let armed = gunner != nil
        let winding = pin > 29
        let rocked = hurt && !winding
        let walk = sin(Double(gait)*Double.pi/48)*5
        let g = FighterInk(c,x,feet,facing)
        c.line(x-21,y+2,x+20,y+2,9,0x152027,0.51)
        g.limb((-6,-36),(-17-walk,-21),(-21-walk,-6),14,0x343d4c,0xb8bcb5)
        g.limb((7,-37),(18+walk,-22),(17+walk,-6),15,0x4b5561,0xdfdfcf)
        g.line(-25-walk,-4,-13-walk,-4,8,0x83918f)
        g.line(13+walk,-4,29+walk,-4,9,0xd7dad0)
        let a = g.offset(rocked ? -9 : (recoil > 0 ? -4 : 0),armed ? 2 : 0)
        a.poly([(-21,-62),(-16,-70),(-6,-73),(11,-72),(21,-65),(13,-48),(12,-34),(-13,-34),(-13,-48)],0x18212d)
        a.poly([(-15,-64),(-9,-68),(9,-68),(15,-62),(11,-56),(-10,-52)],0x333e4c)
        a.line(-12,-35,12,-35,6,0x7c7365)
        for j in 0..<4 { a.line(Double(j*7-12),-36,Double(j*7-12),-32,4,0xb9ae90) }
        let emblem = a.offset(1,-57)
        emblem.poly([(-9,-5),(-6,-9),(4,-10),(10,-6),(10,0),(6,4),(5,10),(2,10),(2,5),(-1,6),(-1,11),(-4,10),(-5,4),(-8,2)],0xf3efdb)
        emblem.line(-6,-3,-2,-1,3,0x25303c)
        emblem.line(3,-1,7,-4,3,0x25303c)
        emblem.disc(1,2,1.5,0x25303c)
        let h = a.offset(rocked ? -5 : 0,rocked ? -1 : 0)
        h.poly([(-8,-72),(-11,-83),(-8,-90),(5,-90),(10,-86),(10,-81),(15,-78),(10,-77),(8,-70),(1,-68)],0xc99777)
        h.poly([(-11,-78),(-13,-86),(-9,-93),(-1,-91),(3,-95),(10,-90),(10,-86),(1,-85),(-5,-81),(-7,-76)],0x202935)
        h.line(3,-82,9,-83,2,0x382e30)
        if winding {
            a.limb((10,-64),(20,-74),(13,-91),12,0x68717a,0xe5e0c9)
            a.disc(11,-92,5,0x748457)
            a.limb((-13,-63),(-9,-49),(8,-53),11,0x2d3644,0xc4c9bd)
        } else if armed && reloadTicks == 0 {
            a.limb((-13,-64),(-1,-51),(29,-60),12,0x485360,0xb8bfb5)
            let hand = recoil > 0 ? 29.0 : 35.0
            a.limb((12,-64),(22,-58),(hand,-63),11,0x606976,0xe5dfcc)
            let w = a.offset(hand,-64)
            w.poly([(-4,-5),(20,-5),(23,-2),(23,1),(8,1),(5,10),(-1,9),(0,1),(-4,1)],0x1b2528)
            w.line(-2,-4,20,-4,3,0xb1bbb3)
            if recoil > 0 {
                w.poly([(22,-4),(33,-10),(30,-5),(45,-3),(31,0),(34,5),(22,0)],0xffdb6e)
                w.line(47,-3,218,-4,2,0xf5d982)
            }
        } else if hitting && !rocked {
            a.limb((-14,-63),(-18,-50),(-9,-55),12,0x364452,0xe6dfcd)
            a.limb((12,-63),(32,-61),(49,-56),12,0x68717a,0xeee8d4)
            a.disc(50,-56,6,0xe1ded1)
        } else {
            a.limb((-13,-63),(-20,-51),(-12,-45),11,0x48505e,0xbdc6b8)
            a.limb((13,-62),(rocked ? 0 : 20,-52),(rocked ? -11 : 9,-61),12,0x606874,0xe7e4ce)
        }
    }
    override func extraScene(_ c: Canvas) {
        for k in 0..<3 {
            let bx = 545.0+Double(k)*113
            c.rect(bx,203,109,56,k%2==0 ? 0x555746 : 0x755146)
            for rib in 1..<9 { c.rect(bx+Double(rib)*12,208,3,47,0x282e32,0.7) }
            c.rect(bx,256,110,4,0xa28f69)
        }
        c.line(125,115,126,214,3,0x363a3e)
        c.line(126,214,134,223,6,0x777663)
    }
    override func extraDraw(_ c: Canvas) {
        if let foe = gunner {
            let dir = x < foe.x ? -1.0 : 1.0
            c.line(foe.x,foe.y-27,foe.x+dir*29,foe.y-27,5,0xc0c4b9)
            if warning < 26 { c.line(shooterX,aimY-25,x,aimY-25,2,0xe85350,0.79) }
        }
        if pin > 0 {
            let arc = sin(Double(45-pin)*Double.pi/45)*52
            c.circle(charge.x,charge.y-12-arc,7,0x788955)
            c.rect(charge.x-2,charge.y-22-arc,5,5,0xe4c892)
        }
        if burst > 0 {
            let r = Double(23-burst)*6
            for k in 0..<12 {
                let a = Double(k)*Double.pi/6
                c.line(charge.x+cos(a)*r*0.56,charge.y-15+sin(a)*r*0.32,
                       charge.x+cos(a)*r,charge.y-15+sin(a)*r*0.55,4,0xffaf61,Double(burst)/22)
            }
        }
    }
}

private final class DiamondNinja: Brawler {
    private var combo = 0, link = 0, slide = 0, backswing = 0
    private var earned = 0, sackDistrict = -1
    private weak var thief: StreetFoe?
    private var loot: FieldMark?
    private var ball: FieldMark?
    private var ballSpeed = 0.0, ballAge = 0
    private var tagged: Set<ObjectIdentifier> = []
    init(_ level: Int) { super.init(level, style: 11) }
    override var detail: String { "球场追缉  ·  已追回 \(earned) 件球具  ·  棒击 \(combo)/3  ·  滑垒截包" }
    override var ruleKey: String { "\(earned)/\(combo)/\(slide)/\(loot != nil)/\(Int(ball?.x ?? -1))" }
    override var routeOpen: Bool { earned >= wave }
    override func onDefeat(_ foe: StreetFoe) {
        if let carrier = thief, carrier === foe { dropBag(foe) }
    }
    private func dropBag(_ e: StreetFoe) {
        loot = FieldMark(x: min(903,max(58,e.x)),y: e.y)
        thief = nil
    }
    override func passive(_ i: InputFrame) {
        if wave != sackDistrict, let pick = enemies.first(where: { $0.hp>0 }) {
            sackDistrict = wave
            thief = pick
        }
        if let e = thief, e.hp <= 0 { dropBag(e) }
        if let bag = loot, abs(x-bag.x)<40 && abs(y-bag.y)<30 {
            tone(825,0.14,0.13,2)
            earned += 1
            hp = min(maxHP,hp+9)
            loot = nil
        }
        if link > 0 { link -= 1 } else { combo = 0 }
        backswing = max(0,backswing-1)
        if slide > 0 {
            slide -= 1
            x = max(42,min(915,x+3.9*facing))
            if let e = thief, abs(e.x-x)<64 && abs(e.y-y)<34 { dropBag(e); e.stun = max(e.stun,51) }
            if slide % 9 == 0 { melee(4,reach:59,width:37,push:4) }
        }
        if var b = ball {
            ballAge += 1
            b.x += ballSpeed
            if ballAge == 42 || b.x < 40 || b.x > 920 {
                ballSpeed = b.x > x ? -6.8 : 6.8
                b.x = min(919,max(41,b.x))
            }
            if ballAge >= 42 { b.y += min(2,max(-2,y-b.y)) }
            for e in enemies where e.hp > 0 && abs(e.x-b.x)<32 && abs(e.y-b.y)<25 {
                if tagged.insert(ObjectIdentifier(e)).inserted {
                    e.hp -= 14+min(8,earned*2)
                    e.stun = max(e.stun,32)
                }
            }
            if ballAge > 45 && abs(b.x-x)<24 && abs(b.y-y)<28 {
                link = 78
                combo = 1
                ball = nil
            } else { ball = ballAge > 140 ? nil : b }
        }
    }
    override func strike(_ i: InputFrame) {
        guard slide == 0 else { return }
        tone(235+Double(combo)*104,0.065,0.13,1)
        combo = combo%3+1
        link = 59
        backswing = 15
        cooldown = combo == 3 ? 34 : 18
        melee(6+combo*2+min(earned,3),reach:82,width:31,push:combo == 3 ? 21 : 3)
        if combo == 3 {
            ball = FieldMark(x:x+facing*25,y:y)
            ballSpeed = 6.6*facing
            ballAge = 0
            tagged.removeAll()
        }
    }
    override func special(_ i: InputFrame) {
        guard slide == 0, cooldown < 12 else { return }
        tone(114,0.10,0.11,3)
        slide = 28
        invuln = max(invuln,24)
        cooldown = 48
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let sliding = slide > 0
        let rocked = hurt && !sliding
        let walk = sin(Double(gait)*Double.pi/48)*6
        let g = FighterInk(c,x,feet,facing)
        c.line(x-22,y+2,x+21,y+2,8,0x202735,0.53)
        if sliding {
            g.limb((-7,-17),(-23,-8),(-12,-4),12,0xb84d3d,0xd0d1c6)
            g.limb((5,-19),(28,-9),(51,-6),14,0xcc4d3e,0xe6d6b7)
            g.poly([(44,-13),(56,-13),(63,-8),(62,-3),(49,-2)],0xb83231)
        } else {
            g.limb((-7,-34),(-16-walk,-20),(-17-walk,-6),13,0xa73b3b,0xb9c3b7)
            g.limb((7,-34),(14+walk,-20),(15+walk,-5),14,0xd14c3f,0xe3d9c3)
            g.line(-21-walk,-4,-10-walk,-4,8,0x9b3639)
            g.line(12+walk,-4,26+walk,-4,9,0xd94d41)
        }
        let a = g.offset(sliding ? -17 : (rocked ? -10 : 0),sliding ? 18 : 0)
        a.poly([(-16,-61),(-4,-66),(9,-64),(18,-58),(13,-46),(9,-34),(-10,-32),(-17,-46)],0x5c3038)
        a.poly([(-12,-58),(-5,-63),(12,-61),(14,-52),(8,-45),(-7,-47)],0xe45442)
        a.poly([(-8,-49),(11,-47),(12,-37),(-7,-35)],0xb9c3ac)
        a.line(-9,-34,10,-36,4,0xf4b849)
        a.line(-2,-56,7,-54,2,0xffd775)
        let h = a.offset(rocked ? -5 : 0,1)
        h.poly([(-25,-68),(-14,-69),(-11,-80),(-6,-85),(4,-86),(12,-82),(14,-74),(24,-70),(23,-67),(13,-67),(10,-60),(-2,-57),(-11,-62),(-15,-65)],0x4a3239)
        h.poly([(-13,-72),(-10,-80),(-3,-85),(7,-83),(11,-78),(12,-72),(23,-70),(22,-68),(-13,-68)],0xe7533e)
        h.line(-4,-81,5,-81,3,0xffbd65)
        h.poly([(-3,-68),(13,-70),(11,-63),(2,-62),(-6,-65)],0x233638)
        h.line(3,-66,10,-67,2,0xffe895)
        h.disc(-9,-68,4,0xc7ccbd)
        h.line(-13,-66,-29,-61,4,0xe3bd6a)
        h.line(-14,-64,-24,-56,3,0xc5944b)
        let swing = backswing>0 && !sliding && !rocked
        let t = swing ? Double(15-backswing)/14 : 0
        let handX: Double = sliding ? 1 : (swing ? 3+22*sin(t*Double.pi) : 9)
        let handY: Double = sliding ? -48 : (swing ? -58+8*t : -50)
        let ang = sliding ? -2.7 : (swing ? -2.38+2.87*t : -2.05)
        a.limb((-13,-56),(-20,-48),(handX-3,handY+4),10,0xab403a,0xc9d2be)
        a.limb((12,-56),(19,-46),(handX,handY),11,0xe86045,0xebdfbd)
        let bat = a.offset(handX,handY)
        let vx = cos(ang), vy = sin(ang)
        bat.line(-5*vx,-5*vy,48*vx,48*vy,5,0x8b643f)
        bat.line(11*vx,11*vy,48*vx,48*vy,9,0xe5b16d)
        bat.line(23*vx-vy,23*vy+vx,47*vx-vy,47*vy+vx,3,0xffe09b)
        if swing && t>0.42 && t<0.85 {
            bat.line(36*cos(ang-0.43),36*sin(ang-0.43),43*vx,43*vy,2,0xffd786)
        }
    }
    override func extraScene(_ c: Canvas) {
        c.rect(55,146,167,65,0x254d4c)
        c.rect(60,151,157,55,0x213b3a)
        c.text("VISITOR",68,156,12,0xf1dfb5)
        c.text("HOME",149,156,12,0xf1dfb5)
        c.text("0\(wave)",81,173,20,0xffcb62)
        c.text("0\(earned)",157,173,20,0xffcb62)
        c.line(41,445,190,410,2,0xefe2ae,0.4)
        c.line(190,410,411,448,2,0xefe2ae,0.4)
        silhouette(c,190,410,1,1,[(-11,0),(0,-5),(11,0),(3,7),(-4,7)],0xf6dfbb)
    }
    override func extraDraw(_ c: Canvas) {
        if let e = thief { c.rect(e.x-16,e.y-42,12,18,0xf0ae49); c.line(e.x-16,e.y-40,e.x-5,e.y-29,2,0xab452a) }
        if let p = loot {
            c.circle(p.x,p.y-9,10,0xf1bd5c)
            c.line(p.x-8,p.y-12,p.x+5,p.y-5,3,0x983b30)
            c.line(p.x-5,p.y-16,p.x+7,p.y-8,2,0x983b30)
        }
        if let b = ball { c.circle(b.x,b.y-31,7,0xffedcc); c.line(b.x-3,b.y-35,b.x+2,b.y-28,2,0xc95544) }
        if slide > 0 { c.line(x-facing*42,y-2,x-facing*14,y-2,5,0xe6c290,0.7) }
    }
}

private final class RuneRider: Brawler {
    private var flasks = 1, spell = 0, power = 0
    private var mounted = false, saddle = 0, recoil = 0
    private var beastX = 450.0, beastY = 360.0, direction = -1.0
    private var goblinX = 470.0, goblinY = 340.0, goblinDirection = -1.0
    private var pouch = 3, startled = 0, district = -1
    private var drops: [FieldMark] = []
    private var oldHealth = 0
    init(_ level: Int) { super.init(level,style:12) }
    override var detail: String {
        "魔瓶 \(flasks)/6  ·  法术阶位 \(tier)  ·  " + (mounted ? "骑兽吐焰" : "打落骑手，靠近上鞍")
    }
    override var ruleKey: String { "\(mounted)/\(saddle)/\(flasks)/\(pouch)/\(drops.count)/\(power)" }
    private var tier: Int { flasks == 0 ? 0 : (flasks <= 2 ? 1 : (flasks <= 4 ? 2 : 3)) }

    override func passive(_ i: InputFrame) {
        if district != wave {
            district = wave
            goblinX = min(824,max(125,x+145*facing))
            goblinY = min(432,max(294,y+12))
            pouch = 3
            if !mounted {
                beastX = min(845,max(114,x+225*facing))
                beastY = y
                saddle = 0
            }
        }
        if mounted && oldHealth > hp {
            mounted = false
            saddle = 65
            beastX = min(891,max(64,x-facing*75))
            beastY = y
        }
        oldHealth = hp
        recoil = max(0,recoil-1)
        spell = max(0,spell-1)
        startled = max(0,startled-1)
        if pouch > 0 {
            goblinX += goblinDirection*(startled > 0 ? 2.4 : 0.67)
            if goblinX < 74 || goblinX > 878 { goblinDirection = goblinX < 74 ? 1 : -1 }
            goblinX = min(880,max(72,goblinX))
        }
        for index in drops.indices.reversed() where flasks < 6 {
            let p = drops[index]
            if abs(p.x-x)<38 && abs(p.y-y)<28 { drops.remove(at:index); flasks += 1 }
        }
        if mounted {
            beastX = x; beastY = y
            if i.held.contains(.left) || i.held.contains(.right) {
                x = min(915,max(42,x+0.55*facing))
            }
        } else if saddle > 0 {
            saddle -= 1
            if abs(beastX-x)<42 && abs(beastY-y)<32 && invuln < 10 {
                tone(316,0.16,0.13,1)
                mounted = true
                invuln = max(invuln,24)
            }
        } else {
            beastX += 1.05*direction
            if beastX < 72 || beastX > 888 { direction = beastX < 72 ? 1 : -1 }
            if abs(beastX-x)<32 && abs(beastY-y)<25 && invuln <= 0 {
                hp = max(0,hp-5)
                invuln = 50
                direction = x < beastX ? 1 : -1
            }
        }
    }
    override func strike(_ i: InputFrame) {
        cooldown = mounted ? 34 : 27
        recoil = 13
        let reach = mounted ? 154.0 : 79.0
        melee(mounted ? 20 : 13,reach:reach,width:mounted ? 43 : 32,push:mounted ? 19 : 9)
        if !mounted && (beastX-x)*facing >= -19 && (beastX-x)*facing < reach+20 && abs(beastY-y)<38 {
            saddle = 180
        }
        if pouch > 0 && startled <= 0 && (goblinX-x)*facing >= -18 && (goblinX-x)*facing < reach && abs(goblinY-y)<47 {
            drops.append(FieldMark(x:min(902,max(55,goblinX-facing*18)),y:goblinY))
            tone(952,0.09,0.12,2)
            pouch -= 1
            startled = 32
            goblinDirection = facing
        }
    }
    override func special(_ i: InputFrame) {
        guard flasks > 0 && spell == 0 else { return }
        power = tier
        tone(Double(120+105*power),0.27,0.18,2)
        flasks = 0
        spell = 43
        invuln = max(invuln,39)
        let radius = [0,154,332,1070][min(3,max(0,power))]
        for foe in enemies where foe.hp > 0 && hypot(foe.x-x,(foe.y-y)*1.4)<Double(radius) {
            foe.hp -= 14*power+5
            foe.stun = max(foe.stun,35+power*9)
        }
    }
    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let walk = sin(Double(gait)*Double.pi/48)*4
        let g = FighterInk(c,x,feet-(mounted ? 23 : 0),facing)
        if mounted {
            beast(c,x,feet+3,0.77,facing,sin(Double(tick)*0.1)*5,false)
        } else { c.line(x-22,y+1,x+23,y+1,9,0x26252b,0.55) }
        let rocked = hurt && spell == 0 && !mounted
        g.limb((-9,-28),(-17-walk,-15),(-17-walk,-6),14,0x766450,0x675141)
        g.limb((8,-28),(17+walk,-16),(17+walk,-6),15,0xaf8a62,0x816046)
        g.line(-23-walk,-5,-10-walk,-5,8,0x533c32)
        g.line(12+walk,-4,27+walk,-4,9,0x664739)
        let a = g.offset(rocked ? -8 : 0,0)
        a.poly([(-19,-53),(-10,-61),(9,-61),(19,-52),(14,-40),(19,-27),(9,-26),(2,-29),(-8,-25),(-19,-29),(-14,-38)],0x334c36)
        a.poly([(-15,-51),(-8,-58),(11,-55),(15,-50),(8,-38),(-12,-39)],0x68925c)
        a.line(-14,-37,13,-36,6,0x634a37)
        a.line(0,-36,5,-36,5,0xdbb46a)
        let face = a.offset(rocked ? -4 : 0,0)
        face.poly([(-15,-63),(-14,-73),(0,-79),(12,-73),(15,-66),(21,-63),(18,-59),(10,-58),(-2,-51),(-12,-57)],0xd7ab7b)
        face.poly([(-17,-67),(-17,-76),(-10,-82),(3,-84),(13,-78),(16,-70),(19,-69),(17,-66),(1,-68),(-11,-61)],0x446c58)
        face.line(-13,-71,15,-70,4,0xb0a983)
        face.poly([(-12,-77),(-24,-82),(-28,-91),(-29,-79),(-22,-72),(-13,-71)],0xe0ce9d)
        face.poly([(7,-78),(15,-85),(16,-91),(20,-84),(18,-77),(12,-72)],0xe4d4a5)
        face.poly([(-14,-64),(-6,-60),(0,-63),(5,-60),(12,-62),(13,-55),(9,-49),(10,-44),(5,-47),(0,-40),(-5,-45),(-9,-43),(-13,-54),(-17,-56)],0xe7d5b0)
        face.line(-10,-58,-6,-49,2,0xbcab87)
        face.line(-2,-57,1,-49,2,0xffeacf)
        face.line(6,-67,12,-68,2,0x332e2b)
        let casting = spell > 20
        let swing = recoil>0 && !mounted && !casting
        let phase = swing ? Double(13-recoil)/12 : 0
        let angle = casting ? -1.77 : (swing ? -2.38 + phase*3.05 : -1.28)
        let hx = casting ? -4.0 : (swing ? 12+14*sin(phase*Double.pi) : 16)
        let hy = casting ? -83.0 : (swing ? -63+phase*19 : -41)
        a.limb((-15,-51),(-20,-39),(hx-5,hy+7),12,0xaf8056,0xc79b69)
        a.limb((13,-53),(23,-45),(hx,hy),14,0xd1a375,0xe1bc87)
        let w = a.offset(hx,hy)
        let vx = cos(angle), vy = sin(angle)
        w.line(-9*vx,-9*vy,43*vx,43*vy,5,0x6c4d36)
        w.line(10*vx,10*vy,41*vx,41*vy,2,0xc5975d)
        let head = w.offset(39*vx,39*vy)
        // Both cutting edges curve away from the socket; the bevel catches light on the swing.
        for blade in [-1.0,1.0] {
            let edge: [(Double,Double)] = [(-3,1),(3,12),(8,18),(2,21),(-7,19),(-13,11),(-8,9),(-6,1)]
            let outline: [(Double,Double)] = edge.map { p in
                let tangent = p.1*blade
                return (vx*p.0-vy*tangent, vy*p.0+vx*tangent)
            }
            head.poly(outline,blade>0 ? 0xd0cdc0 : 0xa1a8a3)
            head.line(vx*8-vy*18*blade,vy*8+vx*18*blade,vx*2-vy*21*blade,vy*2+vx*21*blade,3,0xffe9b8)
        }
        head.disc(0,0,4,0xba8f4e)
    }
    override func extraScene(_ c: Canvas) {
        for k in 0..<3 {
            let u = 582.0+Double(k)*110
            silhouette(c,u,260,1,1,[(-25,0),(-17,-52),(-8,-81),(0,-61),(10,-70),(20,-37),(26,0)],0x665647)
            c.line(u-8,197,u+6,215,3,0xcea868,0.75)
            c.line(u+6,215,u-6,227,3,0xcea868,0.75)
        }
    }
    override func extraDraw(_ c: Canvas) {
        if pouch > 0 {
            c.circle(goblinX,goblinY-25,10,0xb49c69)
            silhouette(c,goblinX,goblinY,1,goblinDirection,[(-14,-29),(2,-48),(9,-29),(5,-23),(-3,-26),(-13,-22)],0x479eab)
            silhouette(c,goblinX,goblinY,1,goblinDirection,[(-8,-19),(8,-19),(13,-3),(-13,-3)],0x317f91)
            c.circle(goblinX-goblinDirection*12,goblinY-12,8,0xbc853d)
        }
        for p in drops {
            c.circle(p.x,p.y-8,7,0x5abce1)
            c.rect(p.x-3,p.y-20,6,8,0xaccfbd)
        }
        if !mounted { beast(c,beastX,beastY+3,0.7,direction,sin(Double(tick)*0.1)*5,false) }
        if !mounted && saddle == 0 {
            c.circle(beastX-4,beastY-43,8,0xa29b7e)
            c.line(beastX-5,beastY-34,beastX+5,beastY-23,8,0x643740)
        }
        if mounted && recoil>0 {
            silhouette(c,x+facing*33,y-29,1,facing,[(0,0),(47,-9),(39,-4),(106,-12),(84,-2),(119,0),(56,8),(68,12),(16,8)],0xf39548)
        }
        if spell > 0 {
            let count = 4+power*3, radius = Double(power*58)+Double(43-spell)
            for j in 0..<count {
                let a = Double(j)*2*Double.pi/Double(count)+Double(43-spell)*0.018
                let u=x+cos(a)*radius,v=y+sin(a)*radius*0.35
                silhouette(c,u,v,1,1,[(-7,0),(-11,-22),(-3,-15),(2,-42),(5,-23),(11,-26),(7,-2)],power>1 ? 0xee9e4d : 0x8bc8ca)
            }
        }
    }
}

private func streetDemo(_ frame: Int, _ route: Int) -> InputFrame {
    var held: Set<Button> = []
    var pressed: Set<Button> = []
    if frame < (route == 12 ? 94 : 87) { held.insert(.right) }
    if frame >= (route == 10 ? 27 : 18) { held.insert(.action) }
    let trigger: Int
    switch route {
    case 9: trigger = 13
    case 10: trigger = 47
    case 11: trigger = 9
    default: trigger = 100
    }
    if frame == trigger { pressed.insert(.alt); held.insert(.alt) }
    return InputFrame(held:held,pressed:pressed)
}

let lateGames: [Cartridge] = [
    Cartridge("pack03-09","恐龙快打","Cadillacs and Dinosaurs","清版动作",
              "方向移动，攻击挥拳，拾起木箱里的弹药后改用枪击。副键冲刺飞踢。沿同一线击中恐龙会激怒它，及时变换纵向位置让恐龙冲过猎人。",
              make:{ DinoStreet($0) },demo:{ streetDemo($0,9) }),
    Cartridge("pack03-10","惩罚者","The Punisher","清版动作",
              "朝敌人攻击。持枪敌人在场时自动拔枪，注意红色瞄准线并上下闪避。副键投手雷，按住下可缩短投距。每进入新区补充一枚。",
              make:{ DockVigilante($0) },demo:{ streetDemo($0,10) }),
    Cartridge("pack03-11","忍者棒球","Ninja Baseball Bat Man","清版动作",
              "攻击连挥三棒，第三棒打出回旋球。接住回球接续连段。副键滑垒撞落窃贼的球具，拾回球具可以回血并永久提高打击力。",
              make:{ DiamondNinja($0) },demo:{ streetDemo($0,11) }),
    Cartridge("pack03-12","战斧","Golden Axe","清版动作",
              "攻击挥斧。打落骑手后靠近空鞍骑乘，喷火压阵。击打蓝衣盗贼令其掉落魔瓶，副键耗尽储量施法，三瓶与五瓶提升法术阶位。",
              make:{ RuneRider($0) },demo:{ streetDemo($0,12) })
]
