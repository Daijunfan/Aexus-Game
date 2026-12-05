import Foundation
import OldGamesArcadeCore

let p10g14 = Cartridge("pack10-14", "气球大战", "Balloon Fight", "经典反应街机",
    "左右滑翔，连按动作键拍翼。用脚踩破敌人的气球，再碰落降落伞。留意水面及闪电；二号玩家按自己的动作键加入。结算后按 R 重开。",
    make: { BalloonMarsh($0) }, demo: { t in
        InputFrame(held: t < 92 ? [.right] : [.left], pressed: t % 12 == 0 ? [.action] : [])
    })

private final class BalloonMarsh: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.14, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    private struct Pilot {
        var x, y: Double
        var vx = 0.0, vy = 0.0, bags = 2, grace = 80, flap = 0
    }
    private struct Rival {
        var x, y, vx, vy: Double
        var mode = 0  // inflation, flying, parachuting
        var pump = 0
    }
    private let first: Int
    private var stage: Int
    private var crew = [Pilot(x: 158,y: 355)], enemies: [Rival] = []
    private var tick = 0, boltX = 0.0, boltY = -100.0, boltVX = 0.0
    private var boltActive = false, joined = false
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ l: Int) { first = min(3,max(l,1)); stage = first; populate() }
    private var ledges: [(Double,Double,Double)] {
        var shelves: [(Double, Double, Double)] = [(14.0,277.0,396.0),(665,946,386),(355,580,309)]
        if stage > 1 { shelves.append((170,320,222)) }
        if stage > 2 { shelves.append((664,802,195)) }
        return shelves
    }
    private func populate() {
        enemies = [Rival(x: 748,y: 370,vx: -0.7,vy: 0,pump: 80),
                   Rival(x: 482,y: 205,vx: 0.8,vy: -0.3,mode: 1)]
        if stage >= 2 { enemies.append(Rival(x: 262,y: 206,vx: 0.9,vy: 0,pump: 66)) }
        if stage == 3 { enemies.append(Rival(x: 839,y: 169,vx: -1.1,vy: 0.2,mode: 1)) }
        boltActive = false; tick = 0
    }
    private func wrap(_ x: Double) -> Double { x < -14 ? 972 : (x > 974 ? -12 : x) }
    private func landing(_ x: Double,_ old: Double,_ new: Double) -> Double? {
        ledges.first { x >= $0.0 && x <= $0.1 && old+16 <= $0.2+0.01 && new+16 >= $0.2 }?.2
    }
    var stateKey: String {
        let players = crew.map { "\(Int($0.x)),\(Int($0.y)),\($0.bags)" }
        let foes = enemies.map { "\(Int($0.x)),\(Int($0.y)),\($0.mode)" }
        return "\(score)/\(stage)/" + (players+foes).joined(separator: "|")
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) {
                stage = first; crew = [Pilot(x: 158,y: 355)]; joined = false
                score = 0; outcome = .playing; populate()
            }
            return
        }
        if !joined && i.pressed.contains(.p2Action) {
            crew.append(Pilot(x: 210,y: 341)); joined = true
        }
        tick = (tick+1)%24000
        for n in crew.indices where crew[n].bags > 0 {
            var p = crew[n]
            let left: Button = n == 0 ? .left : .p2Left, right: Button = n == 0 ? .right : .p2Right
            let flap: Button = n == 0 ? .action : .p2Action
            let dir = (i.held.contains(right) ? 1.0 : 0) - (i.held.contains(left) ? 1.0 : 0)
            p.vx = min(2.45,max(-2.45,p.vx*0.978 + dir*0.079))
            p.grace = max(0,p.grace-1); p.flap = max(0,p.flap-1)
            if i.pressed.contains(flap) || (i.held.contains(flap) && p.flap == 0) {
                p.vy = max(-2.65,p.vy-(p.bags > 1 ? 1.06 : 0.84)); p.flap = 15; tone(n == 0 ? 302 : 369,0.036,2)
            }
            p.vy = min(3.0,p.vy+0.039); p.x = wrap(p.x+p.vx)
            let next = p.y+p.vy
            if let floor = landing(p.x,p.y,next), p.vy >= 0 { p.y = floor-16; p.vy = 0 }
            else { p.y = max(105,next); if next < 105 { p.vy = 0.12 } }
            if p.y > 465 { p.bags = 0 }
            crew[n] = p
        }
        for j in enemies.indices {
            var e = enemies[j]
            if e.mode == 0 {
                e.pump += 1
                if e.pump >= 150 { e.mode = 1; e.vy = -1.6 }
            } else if e.mode == 1 {
                if let target = crew.filter({ $0.bags > 0 }).min(by: { abs($0.x-e.x) < abs($1.x-e.x) }) {
                    let dx = target.x-e.x
                    e.vx = min(1.33,max(-1.33,e.vx*0.997+min(1,max(-1,dx/90))*0.013))
                    e.vy = min(1.5,e.vy+0.023)
                    if e.y > max(118,target.y-28) || (tick+j*27)%79 == 0 { e.vy = max(-1.43,e.vy-0.91) }
                }
                e.x = wrap(e.x+e.vx); e.y = max(106,min(435,e.y+e.vy))
            } else {
                e.x = wrap(e.x+sin(Double(tick+j*43)/22)*0.6)
                let next = e.y+0.82
                if let floor = landing(e.x,e.y,next) { e.mode = 0; e.y = floor-16; e.pump = 0 }
                else { e.y = next }
            }
            enemies[j] = e
        }
        var removed: Set<Int> = []
        for n in crew.indices where crew[n].bags > 0 {
            var p = crew[n]
            for j in enemies.indices where !removed.contains(j) {
                let e = enemies[j]
                guard abs(p.x-e.x)<22, abs(p.y-e.y)<38 else { continue }
                if e.mode == 2 || e.mode == 0 {
                    removed.insert(j); tone(614,0.11,1); score += 150; p.vy = -1.1
                } else if p.y < e.y-13 {
                    tone(815,0.07,2); enemies[j].mode = 2; enemies[j].vy = 0; score += 80; p.vy = -1.8
                    enemies[j].y += 10
                } else if p.grace == 0 && e.y < p.y-9 {
                    tone(138,0.15,2); p.bags -= 1; p.grace = 140; p.vy = 1.3
                } else { p.vx = p.x < e.x ? -1.5 : 1.5 }
            }
            crew[n] = p
        }
        for j in enemies.indices where enemies[j].y > 472 { removed.insert(j); score += 50 }
        for j in removed.sorted(by: >) { enemies.remove(at: j) }
        if stage >= 2 && tick % 720 == 0, let p = crew.first(where: { $0.bags > 0 }) {
            boltX = 462; boltY = 113; boltVX = (p.x-462)/230; boltActive = true
        }
        if boltActive {
            boltY += 1.4; boltX += boltVX
            for n in crew.indices where crew[n].bags > 0 && crew[n].grace == 0 {
                if hypot(crew[n].x-boltX,crew[n].y-boltY)<19 {
                    crew[n].bags -= 1; crew[n].grace = 140; boltActive = false; break
                }
            }
            if boltY > 483 { boltActive = false }
        }
        if !crew.contains(where: { $0.bags > 0 }) { outcome = .lost }
        else if enemies.isEmpty {
            if stage == 3 { outcome = .won } else { stage += 1; populate() }
        }
    }
    private func pilot(_ c: Canvas,_ x: Double,_ y: Double,_ color: UInt32,_ bags: Int,_ wings: Double) {
        for k in 0..<bags {
            let dx = bags == 1 ? 0.0 : Double(2*k-1)*8
            c.line(x,y-4,x+dx,y-20,1.5,0xc0cedd); c.circle(x+dx,y-25,9,color)
            c.circle(x+dx-3,y-29,2.8,0xffeccf)
        }
        c.circle(x,y,8,0xf7cfaa); c.rect(x-8,y-7,16,4,color)
        c.rect(x-7,y+6,14,8,0xe8bc6c); c.rect(x-8,y+13,6,4,0x688ba7); c.rect(x+2,y+13,6,4,0x688ba7)
        c.line(x-6,y+5,x-14,y+wings,3,color); c.line(x+6,y+5,x+14,y+wings,3,color)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101d37)
        for n in 0..<72 {
            let x = Double((n*233+17)%959), y = Double(65+(n*83)%329)
            c.circle(x,y,n%5 == 0 ? 1.8 : 1,0xc1dcdf,0.75)
        }
        c.circle(802,137,34,0xf7e3b9); c.circle(815,130,30,0x101d37)
        for n in 0..<7 {
            let x = Double(n*164+24)
            c.circle(x,458,64,0x19374a); c.circle(x+46,459,42,0x19374a)
        }
        c.rect(0,464,960,33,0x225268)
        for n in 0..<42 {
            let x = Double((n*83+tick/4)%964), y = Double(467+n%5*5)
            c.line(x,y,x+9,y,1.6,0x6fadb0)
        }
        for shelf in ledges {
            c.rect(shelf.0,shelf.2,shelf.1-shelf.0,18,0x534458)
            c.rect(shelf.0-3,shelf.2,shelf.1-shelf.0+6,5,0xb5bb86)
            for n in 0..<Int((shelf.1-shelf.0)/29) {
                let x = shelf.0+Double(n*29+8)
                c.line(x,shelf.2+9,x+9,shelf.2+13,3,0x82636b)
            }
        }
        for e in enemies {
            pilot(c,e.x,e.y,0x97b4ff,e.mode == 1 ? 1 : 0,6)
            if e.mode == 2 {
                c.circle(e.x,e.y-25,15,0xf3c592); c.rect(e.x-16,e.y-25,33,16,0x101d37)
                c.line(e.x-14,e.y-25,e.x,e.y-4,1.5,0xdac4a1); c.line(e.x+14,e.y-25,e.x,e.y-4,1.5,0xdac4a1)
            } else if e.mode == 0 { c.circle(e.x+8,e.y-15,3+Double(e.pump)/20,0x97b4ff) }
        }
        for (k,p) in crew.enumerated() where p.bags > 0 {
            if p.grace > 0 { c.circle(p.x,p.y,18,0xd2e5cf,0.14) }
            pilot(c,p.x,p.y,k == 0 ? 0xf78475 : 0x82d3aa,p.bags,p.flap > 8 ? -4 : 9)
        }
        if boltActive {
            c.circle(boltX,boltY,11,0xfde7a5,0.25); c.line(boltX-4,boltY-9,boltX+2,boltY,3,0xffdd84)
            c.line(boltX+2,boltY,boltX-3,boltY+9,3,0xffdd84)
        }
        c.rect(0,0,960,54,0x182c43); c.text("气球大战",23,12,24,0xffdfb1)
        c.text("夜航  \(stage) / 3",340,17,17,0xbfdacd); c.text("对手  \(enemies.count)",576,17,17,0xc5d7f7); c.text("积分  \(score)",777,17,17,0xffdfb1)
        c.rect(0,497,960,43,0x17273b)
        c.text(outcome == .won ? "天空重归平静   •   按 R 重开" : outcome == .lost ? "落水了   •   按 R 重开" : "← → 调整惯性    动作键 拍翼    从上方接近敌人",22,508,16,0xf6d7b3)
    }
}
