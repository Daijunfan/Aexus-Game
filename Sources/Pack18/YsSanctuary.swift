import Foundation
import OldGamesArcadeCore

final class YsSanctuary: ArcadeGame, ArcadeAudioSource {
    private var chimes = CampaignChimes()
    func drainAudioEvents() -> [ArcadeTone] { chimes.take() }

    private struct Sentinel {
        var x, y, homeX, homeY: Double
        var hp, maxHP, stun: Int
        var boss: Bool
        var faceX = -1.0, faceY = 0.0
    }
    private struct Ruin {
        var x, y, w, h: Double
        func blocks(_ px: Double, _ py: Double) -> Bool {
            px > x - 7 && px < x + w + 7 && py > y - 5 && py < y + h + 5
        }
    }
    private let level: Int
    private var walls = [Ruin]()
    private var enemies = [Sentinel]()
    private var x = 89.0, y = 285.0, dx = 1.0, dy = 0.0
    private var potion = 1, hp = 30, maxHP = 30, xp = 0, rank = 1
    private var invulnerable = 0, tick = 0, flash = 0, rest = 0
    private var notice = "斜擦哨兵侧翼，避免正面相撞"
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    var stateKey: String {
        "\(Int(x)),\(Int(y))|\(hp):\(potion):\(rank):\(xp)|" + enemies.map { "\($0.hp)" }.joined(separator:",")
    }
    init(_ selected: Int) {
        level = min(3,max(1,selected))
        reset()
    }
    private func reset() {
        x = 89; y = 285; dx = 1; dy = 0; hp = 30; maxHP = 30; potion = 1
        chimes = CampaignChimes(); rank = 1; xp = 0; score = 0; tick = 0; flash = 0; invulnerable = 0; rest = 0
        notice = "斜擦哨兵侧翼，避免正面相撞"; outcome = .playing
        walls = [Ruin(x:268,y:96,w:35,h:level == 2 ? 110 : 88),
                 Ruin(x:352,y:level == 3 ? 314 : 352,w:48,h:92),
                 Ruin(x:512,y:230,w:65,h:42)]
        if level >= 2 { walls.append(Ruin(x:611,y:338,w:41,h:59)) }
        if level == 3 { walls.append(Ruin(x:404,y:116,w:41,h:60)) }
        enemies.removeAll()
        let lairs: [(Double,Double)] = [(211,282),(326,321),(446,205),(487,374),(591,172),(629,275)]
        for p in lairs.prefix(3 + level) {
            let health = 5 + level
            enemies.append(Sentinel(x:p.0,y:p.1,homeX:p.0,homeY:p.1,hp:health,maxHP:health,stun:0,boss:false))
        }
        enemies.append(Sentinel(x:683,y:240,homeX:683,homeY:240,hp:16 + level * 3,maxHP:16 + level * 3,stun:0,boss:true))
    }
    private var gateOpen: Bool { !enemies.contains(where:{ !$0.boss && $0.hp > 0 }) }
    private func fits(_ px: Double, _ py: Double, _ allowGate: Bool) -> Bool {
        px >= 42 && px <= 733 && py >= 105 && py <= 438 &&
        (allowGate || px < 655) && !walls.contains(where:{ $0.blocks(px,py) })
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else {
            if input.pressed.contains(.action) { reset() }; return
        }
        tick = (tick + 1) % 720_000
        flash = max(0, flash - 1); invulnerable = max(0, invulnerable - 1)
        let keys = input.held.union(input.pressed)
        var mx = Double((keys.contains(.right) ? 1 : 0) - (keys.contains(.left) ? 1 : 0))
        var my = Double((keys.contains(.down) ? 1 : 0) - (keys.contains(.up) ? 1 : 0))
        let length = hypot(mx,my), opened = gateOpen
        if length > 0 {
            mx /= length; my /= length; dx = mx; dy = my
            if fits(x + mx * 1.7,y,opened) { x += mx * 1.7 }
            if fits(x,y + my * 1.7,opened) { y += my * 1.7 }
            rest = 0
        } else if hypot(x-82,y-285) < 38 && hp < maxHP {
            rest += 1
            if rest >= 28 { hp += 1; rest = 0; notice = "泉水正在恢复体力" }
        }
        if input.pressed.contains(.alt) && potion > 0 && hp < maxHP {
            chimes.emit(659.25,0.14,1); hp = min(maxHP,hp + 16); potion -= 1; notice = "饮下红药，恢复体力"
        }
        for i in enemies.indices where enemies[i].hp > 0 {
            var foe = enemies[i]
            if foe.boss && !opened { continue }
            if foe.stun > 0 { foe.stun -= 1; enemies[i] = foe; continue }
            let vx = x - foe.x, vy = y - foe.y, distance = hypot(vx,vy)
            if distance <= (foe.boss ? 28 : 21) && invulnerable == 0 {
                let cross = abs(dx * vy - dy * vx)
                let approach = -(dx * vx + dy * vy)
                if length > 0 && approach > -3 && cross >= (foe.boss ? 5 : 4) {
                    chimes.emit(foe.boss ? 392 : 523.25,0.08,2)
                    let hit = 3 + rank * 2
                    foe.hp = max(0,foe.hp - hit); foe.stun = 36
                    if fits(foe.x + dx * 16,foe.y + dy * 16,true) { foe.x += dx * 16; foe.y += dy * 16 }
                    score += hit; flash = 20; invulnerable = 18; notice = "侧击命中！"
                    if foe.hp == 0 {
                        chimes.emit(783.99,0.16,1); xp += 1; score += 30
                        if xp % 2 == 0 { rank += 1; maxHP += 4; hp = min(maxHP,hp + 9); potion = min(3,potion+1); notice = "升级！攻击与体力提升" }
                        if foe.boss { outcome = .won; score += 300 }
                    }
                } else {
                    chimes.emit(98,0.14,3); hp = max(0,hp - (foe.boss ? 7 : 3 + level)); invulnerable = 57
                    let push = max(1,distance)
                    if fits(x + vx / push * 18,y + vy / push * 18,opened) { x += vx / push * 18; y += vy / push * 18 }
                    notice = "正面受创，拉开身位再斜切"
                    if hp == 0 { outcome = .lost }
                }
            } else if distance > 14 && distance < (foe.boss ? 136 : 101) {
                let speed = foe.boss ? (tick % 180 < 35 ? 1.45 : 0.36) : 0.35 + Double(level) * 0.05
                // Soldiers track in short advances, leaving openings for an off-centre charge.
                if foe.boss || tick % 88 < 54 {
                    foe.faceX = vx/distance; foe.faceY = vy/distance
                    let xx = foe.x + foe.faceX * speed, yy = foe.y + foe.faceY * speed
                    if fits(xx,foe.y,true) { foe.x = xx }
                    if fits(foe.x,yy,true) { foe.y = yy }
                }
            } else if distance >= 101 && !foe.boss {
                let targetY = foe.homeY + sin(Double(tick) * 0.012 + Double(i)) * 9
                if fits(foe.homeX,targetY,true) { foe.y += (targetY - foe.y) * 0.013; foe.x += (foe.homeX-foe.x)*0.013 }
            }
            enemies[i] = foe
            if outcome != .playing { break }
        }
    }
    func draw(_ c: Canvas) {
        let grass: UInt32 = level == 1 ? 0x315a42 : (level == 2 ? 0x365944 : 0x3d4b54)
        c.rect(0,0,960,540,0x142733)
        c.text("YS   /   伊苏",29,15,26,0xffe9a6)
        c.text(["草原神殿","翡翠回廊","黄昏圣域"][level-1],30,52,15,0x9fd4bd)
        c.rect(20,85,738,370,0xc9b578); c.rect(24,89,730,362,grass)
        for i in 0..<124 {
            let a = 30.0 + Double((i * 83) % 712), b = 93.0 + Double((i * 47) % 348)
            c.line(a,b,a+2,b-4,1,0x8ca166,0.6); c.line(a+3,b,a+6,b-3,1,0x758557)
        }
        c.line(50,287,360,288,49,0xa19b68,0.55); c.line(360,288,725,238,49,0xa19b68,0.55)
        for i in 0..<16 {
            CampaignArt.sprite(c,44+Double(i)*44,113,2,CampaignArt.pine,[0x203f38,0x477158,0x493627])
        }
        c.circle(82,285,31,0x778b7d); c.circle(82,285,25,0x326e80)
        c.line(67,282,85,282,2,0x9dd9cb); c.line(77,290,94,290,2,0xa8f0db)
        for w in walls {
            c.rect(w.x+5,w.y+5,w.w,w.h,0x1a3835); c.rect(w.x,w.y,w.w,w.h,0x6a8274)
            for row in 0..<Int(w.h/12) {
                let yy = w.y + Double(row)*12
                c.line(w.x,yy,w.x+w.w,yy,2,0x344d47)
                let xx = w.x + (row % 2 == 0 ? w.w/3 : w.w*0.7)
                c.line(xx,yy,xx,yy+10,2,0x486256)
            }
            c.rect(w.x,w.y,w.w,5,0xadc28a)
        }
        if !gateOpen {
            for i in 0..<15 { c.rect(655,94+Double(i)*24,4,16,0x88dcda,0.7) }
        }
        for e in enemies where e.hp > 0 {
            let s = e.boss ? 3.7 : 2.7
            let body = e.stun > 20 ? UInt32(0xf9e8be) : (e.boss ? 0x46305d : 0x834f49)
            c.circle(e.x,e.y+3,e.boss ? 15 : 10,0x22382c,0.65)
            CampaignArt.sprite(c,e.x,e.y+4,s,e.boss ? CampaignArt.lord : CampaignArt.beast,
                               [body,0xc48062,0xfdd776,0x232e35,0x49382f],flip:e.faceX>0)
            CampaignArt.meter(c,e.x-12,e.y+10,24,Double(e.hp)/Double(e.maxHP),0xeea261)
        }
        if invulnerable % 12 < 8 {
            CampaignArt.sprite(c,x,y+4,3,CampaignArt.sword,[0xb7332d,0xf4a45e,0xf0c9a1,0xd7f6e8,0x526fa4,0x3e3443],flip:dx<0)
        }
        if flash > 0 { c.line(x+dx*9-6,y+dy*9+4,x+dx*21+7,y+dy*21-14,3,0xffe899) }
        c.text("冒险手记",780,98,22,0xffde98)
        c.text("剑士   Lv. \(rank)",780,155,18,0xe4e8c8)
        c.text("体力   \(hp) / \(maxHP)",780,197,15,0xd2e9d5)
        CampaignArt.meter(c,780,226,148,Double(hp)/Double(maxHP),0x78ce96)
        c.text("红药   × \(potion)",780,260,17,0xfdb997)
        c.text("哨兵   \(enemies.filter{ !$0.boss && $0.hp > 0 }.count)",780,310,17,0xcecdb4)
        c.text(gateOpen ? "封印已解除" : "东侧结界",780,363,16,0x93dcd4)
        c.text(notice,30,478,20,0xe5d8aa)
        CampaignArt.ending(c,outcome,"圣域重见光明","剑士倒下了")
    }
}
