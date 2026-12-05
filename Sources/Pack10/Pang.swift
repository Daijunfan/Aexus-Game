import Foundation
import OldGamesArcadeCore

let p10g13 = Cartridge("pack10-13", "魔法气泡枪", "Pang", "经典反应街机",
    "左右闪避，按住动作键发射钩索。大球裂成两颗，清空庭院过关；金色徽章可让钩索停驻屋顶。结算后按 R 重开。",
    make: { PangArena($0) }, demo: { t in
        InputFrame(held: t < 76 ? [.left, .action] : [.right, .action],
                   pressed: t == 0 ? [.action] : [])
    })

private final class PangArena: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.14, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    private struct Orb {
        var x, y, vx, vy: Double
        var tier: Int
        var radius: Double { [10.0, 18.0, 30.0][tier] }
    }
    private struct Harpoon { var x: Double; var tip = 449.0; var stuck = 0 }
    private struct Spark { var x, y, vx, vy: Double; var life: Int }
    private let starting: Int
    private var stage: Int
    private var x = 480.0, facing = 1.0
    private var orbs: [Orb] = [], specks: [Spark] = []
    private var rope: Harpoon?
    private var badge: Double?
    private var charged = 0, shield = 150, health = 3, cooldown = 0, frame = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    var stateKey: String {
        let balls = orbs.map { "\(Int($0.x)),\(Int($0.y)),\($0.tier)" }.joined(separator: "|")
        return "\(stage)/\(score)/\(health)/\(Int(x))/\(Int(rope?.tip ?? 0))/\(charged)/\(balls)"
    }
    init(_ level: Int) {
        starting = min(3,max(1,level)); stage = starting
        seedRoom()
    }
    private func seedRoom() {
        orbs = [Orb(x: 240, y: 196, vx: 1.15, vy: -0.6, tier: 2)]
        if stage >= 2 { orbs.append(Orb(x: 739, y: 151, vx: -1.15, vy: 0, tier: 2)) }
        if stage == 3 { orbs.append(Orb(x: 527, y: 281, vx: 1.6, vy: -2, tier: 1)) }
        x = 480; shield = 150; rope = nil; badge = nil; charged = 0; cooldown = 0
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { stage = starting; score = 0; health = 3; outcome = .playing; seedRoom() }
            return
        }
        frame = (frame + 1) % 24000
        let dir = (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
        x = max(39,min(921,x+2.45*dir))
        if dir != 0 { facing = dir }
        cooldown = max(0,cooldown-1); shield = max(0,shield-1); charged = max(0,charged-1)
        if rope == nil && cooldown == 0 && (i.held.contains(.action) || i.pressed.contains(.action) || i.held.contains(.click)) {
            rope = Harpoon(x: x); tone(340,0.048,1)
        }
        if var shot = rope {
            shot.tip = max(72,shot.tip-6.2)
            if shot.tip <= 72 { shot.stuck += 1 }
            rope = shot.stuck > (charged > 0 ? 105 : 2) ? nil : shot
        }
        for j in orbs.indices {
            var b = orbs[j]; let r = b.radius
            b.vy += 0.052; b.x += b.vx; b.y += b.vy
            if b.x <= 21+r || b.x >= 939-r { b.vx = -b.vx; b.x = min(939-r,max(21+r,b.x)) }
            if b.y >= 473-r { b.y = 473-r; b.vy = -[3.55,4.65,5.85][b.tier] }
            if b.y < 70+r { b.y = 70+r; b.vy = abs(b.vy) }
            orbs[j] = b
        }
        if let shot = rope, let j = orbs.firstIndex(where: { abs($0.x-shot.x) < $0.radius+3 && $0.y+$0.radius >= shot.tip && $0.y-$0.radius <= 458 }) {
            let b = orbs.remove(at: j); tone(640-Double(b.tier)*145,0.095,2)
            score += (3-b.tier)*100; rope = nil; cooldown = 11
            for k in 0..<12 {
                let a = Double(k)*Double.pi/6
                specks.append(Spark(x: b.x,y: b.y,vx: cos(a)*1.9,vy: sin(a)*1.9,life: 32))
            }
            if b.tier > 0 {
                for sign in [-1.0,1.0] {
                    orbs.append(Orb(x: b.x+sign*5,y: b.y,vx: sign*(1.5+0.25*Double(2-b.tier)),vy: -2.6,tier: b.tier-1))
                }
            }
            if b.tier == 2 { badge = b.x }
        }
        if let bx = badge, abs(bx-x)<22 { charged = 850; badge = nil; tone(965,0.13,0) }
        if shield == 0 && orbs.contains(where: { b in
            let dx = max(0,abs(b.x-x)-10), dy = max(0,abs(b.y-452)-17)
            return dx*dx+dy*dy < b.radius*b.radius
        }) {
            health -= 1; shield = 180; tone(113,0.17,2)
            if health <= 0 { outcome = .lost }
        }
        for j in specks.indices {
            specks[j].x += specks[j].vx; specks[j].y += specks[j].vy; specks[j].vy += 0.04; specks[j].life -= 1
        }
        specks.removeAll { $0.life <= 0 }
        if orbs.isEmpty && outcome == .playing {
            if stage == 3 { outcome = .won } else { stage += 1; seedRoom() }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x16293e)
        for n in 0..<10 {
            c.rect(20,68+Double(n)*40,920,40,0xc88978,Double(n+1)/19)
        }
        c.circle(752,173,59,0xf7d7ab)
        for k in 0..<11 {
            let px = Double(k*98)-18, roof = 336.0 + cos(Double(k)*2.3)*27
            c.rect(px+10,roof,76,473-roof,0x41425c); c.rect(px,roof-7,96,8,0x41425c)
            c.line(px+4,roof-8,px+48,roof-36,8,0x41425c); c.line(px+48,roof-36,px+92,roof-8,8,0x41425c)
            c.rect(px+31,roof+20,7,16,0xd3a579); c.rect(px+51,roof+20,7,16,0xd3a579)
        }
        c.rect(0,472,960,68,0x25394a)
        for k in 0..<20 { c.rect(Double(k*48),474,46,10,0xb19180) }
        c.rect(14,63,7,410,0xe1b785); c.rect(939,63,7,410,0xe1b785)
        if let shot = rope {
            c.line(shot.x,shot.tip,shot.x,458,3,0xffd78f)
            c.line(shot.x-6,shot.tip+9,shot.x,shot.tip,3,0xfcf5d5)
            c.line(shot.x+6,shot.tip+9,shot.x,shot.tip,3,0xfcf5d5)
        }
        for b in orbs {
            let r = b.radius, tint: UInt32 = [0x67c8b0,0xf79f4d,0xe35e77][b.tier]
            c.circle(b.x,b.y,r+2,0x312e47); c.circle(b.x,b.y,r,tint)
            c.circle(b.x-r*0.28,b.y-r*0.36,r*0.28,0xffffff,0.76)
            c.circle(b.x+r*0.25,b.y+r*0.46,r*0.14,0xffffff,0.35)
        }
        for s in specks { c.circle(s.x,s.y,2.3,0xffdfa1,Double(s.life)/32) }
        if let bx = badge { c.circle(bx,457,10,0xf6bd5e); c.text("★",bx-6,450,12,0x523d40) }
        if shield > 0 { c.circle(x,451,23,0x83e1d0,0.18) }
        c.rect(x-10,446,20,17,0x33adab); c.circle(x,438,8,0xecc6a0); c.rect(x-10,430,20,5,0xdd5e52)
        c.rect(x+facing*9-4,432,10,3,0xdd5e52); c.rect(x-9,462,6,10,0x242e40); c.rect(x+3,462,6,10,0x242e40)
        c.rect(x+facing*9-3,441,6,13,0xefba6b)
        c.text("魔法气泡枪",23,13,24,0xffe7c6); c.text("庭院  \(stage) / 3",320,18,17,0xffe7c6)
        c.text("体力  \(health)",555,18,17,0x9ce2d4); c.text("积分  \(score)",770,18,17,0xffdc95)
        let hint = outcome == .won ? "三个庭院已清空   •   按 R 重开" : outcome == .lost ? "受到撞击   •   按 R 再试" : charged > 0 ? "金钩生效   •   利用驻留的钩索截击" : "← → 移动     动作键 发射钩索"
        c.text(hint,28,499,17,0xf4dfc7)
    }
}
