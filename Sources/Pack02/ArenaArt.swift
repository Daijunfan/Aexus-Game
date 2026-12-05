import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum PackFighterArt {
    static func polygon(_ c: Canvas, _ points: [(Double, Double)], _ rgb: UInt32, _ alpha: Double = 1) {
        guard let first = points.first else { return }
        let g = c.context
        g.beginPath()
        g.move(to: CGPoint(x: first.0, y: first.1))
        for p in points.dropFirst() { g.addLine(to: CGPoint(x: p.0, y: p.1)) }
        g.closePath()
        g.setFillColor(c.color(rgb, alpha))
        g.fillPath()
    }

    static func body(_ c: Canvas, x: Double, feet: Double, facing: Double, color: UInt32, pose: Double, crouch: Double) {
        let g = c.context
        g.saveGState()
        defer { g.restoreGState() }
        g.translateBy(x: x, y: feet)
        g.scaleBy(x: facing, y: 1)
        let h = min(33, max(0, crouch)), reach = min(1, max(0, pose))
        let hip = -49 + h, shoulder = -89 + h, skin: UInt32 = 0xdca77e
        polygon(c, [(-8,hip),(-17,-23),(-30,-5),(-18,-4),(0,-18),(8,hip)], 0x272c41)
        polygon(c, [(0,hip),(16,-38+h*0.5),(27,-7),(17,-4),(3,-27),( -12,hip)], color)
        c.line(-29,-4,-18,-4,8,0x181f32)
        c.line(17,-4,31,-4,8,0x181f32)
        polygon(c, [(-15,shoulder+4),(-4,shoulder-8),(13,shoulder),(15,hip+4),(-14,hip)], color)
        polygon(c, [(-6,shoulder-6),(3,shoulder-8),(9,shoulder+6),(-6,hip)], 0xfff1ce,0.68)
        c.line(-13,hip,13,hip+1,6,0x20263b)
        c.circle(3,shoulder-17,12,skin)
        polygon(c, [(-10,shoulder-15),(-11,shoulder-28),(-4,shoulder-32),(13,shoulder-28),(16,shoulder-22),(3,shoulder-24),(-4,shoulder-15)],0x212234)
        c.line(7,shoulder-17,12,shoulder-17,2,0x392c38)
        c.line(-10,shoulder+5,-17,shoulder+22,9,skin)
        c.line(-17,shoulder+22,0,shoulder+12,8,skin)
        c.line(8,shoulder+4,23+reach*13,shoulder+14-reach*9,10,color)
        c.line(23+reach*13,shoulder+14-reach*9,23+reach*41,shoulder-4+reach*6,8,skin)
        c.circle(23+reach*41,shoulder-4+reach*6,6,0xf7c398)
    }
}

struct ArenaPad {
    let dx: Double
    let up, down, attack, alt, attackHeld, altHeld: Bool
    init(_ i: InputFrame, second: Bool) {
        let l: Button = second ? .p2Left : .left, r: Button = second ? .p2Right : .right
        let u: Button = second ? .p2Up : .up, d: Button = second ? .p2Down : .down
        let a: Button = second ? .p2Action : .action, b: Button = second ? .p2Alt : .alt
        dx = (i.held.contains(r) ? 1.0 : 0) - (i.held.contains(l) ? 1.0 : 0)
        up = i.pressed.contains(u)
        down = i.held.contains(d) || i.pressed.contains(d)
        attack = i.pressed.contains(a)
        alt = i.pressed.contains(b)
        attackHeld = i.held.contains(a) || attack
        altHeld = i.held.contains(b) || alt
    }
    init(dx: Double = 0, up: Bool = false, down: Bool = false, attack: Bool = false, alt: Bool = false, guarding: Bool = false) {
        self.dx = dx
        self.up = up
        self.down = down
        self.attack = attack
        self.alt = alt
        self.attackHeld = attack
        self.altHeld = guarding || alt
    }
    static func partnerJoined(_ i: InputFrame) -> Bool {
        let keys: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        return !i.held.isDisjoint(with: keys) || !i.pressed.isDisjoint(with: keys)
    }
}

func arenaNumber(_ value: Double) -> String { String(Int(value.rounded())) }

func arenaBanner(_ c: Canvas, name: String, score: String, hint: String) {
    c.rect(0,0,960,58,0x101725,0.94)
    c.rect(20,15,4,28,0xf7b956)
    c.text(name,35,13,23,0xfff3d7)
    c.text(score,520,16,19,0xffdf94)
    c.rect(0,498,960,42,0x101725,0.95)
    c.text(hint,28,508,17,0xe6e8dc)
}

final class ArenaSounds {
    private var queued: [ArcadeTone] = []
    func cue(_ frequency: Double, _ duration: Double, _ voice: Int) {
        guard queued.count < 12 else { return }
        queued.append(ArcadeTone(frequency, duration, 0.17, voice))
    }
    func take() -> [ArcadeTone] {
        let result = queued
        queued.removeAll(keepingCapacity: true)
        return result
    }
}
