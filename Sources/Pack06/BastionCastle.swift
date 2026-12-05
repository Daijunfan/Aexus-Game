import Foundation
import OldGamesArcadeCore

final class CastleToss: ArcadeGame, BastionSound {
    let chips = BastionChips()
    private struct Invader {
        let id: Int
        var p: BPoint
        var vx = 0.0, vy = 0.0
        let heavy: Bool
        var hp: Int
        var airborne = false
        var highest = 401.0
    }
    private let level: Int
    private var crowd: [Invader] = []
    private var tick = 0, spawned = 0, wall = 100, archers = 0
    private var hand = BPoint(134,395), last = BPoint(134,395)
    private var heldID: Int?, keyGrab = false
    private var dx = 0.0, dy = 0.0, arrow = BPoint(0,0), arrowTime = 0
    private var chapelWait = 0
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    private var quota: Int { 12 + level * 5 }
    init(_ level: Int) { self.level = max(1,min(3,level)); reset() }
    private func reset() {
        _ = chips.drain()
        crowd = []; tick = 0; spawned = 0; wall = 100; archers = 0; heldID = nil; keyGrab = false
        hand = BPoint(134,395); last = hand; dx = 0; dy = 0; score = 0; outcome = .playing
        chapelWait = 0; arrowTime = 0; spawn()
    }
    private func spawn() {
        let heavy = (level > 1 && spawned % (7-level) == 2)
        let entry = spawned == 0 ? 134.0 : 14.0
        crowd.append(Invader(id:spawned,p:BPoint(entry,401),heavy:heavy,hp:heavy ? 3 : 1))
        spawned += 1
    }
    var stateKey: String {
        "\(wall)/\(archers)/\(heldID ?? -1)/\(score)/" + crowd.map { "\($0.id):\(Int($0.p.x)):\(Int($0.p.y)):\($0.hp)" }.joined(separator:",")
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if !f.pressed.isDisjoint(with:[.click,.action]) { reset() }; return
        }
        tick += 1; arrowTime = max(0,arrowTime-1); chapelWait = max(0,chapelWait-1)
        if tick % (220-25*level) == 0 && spawned < quota { spawn() }
        last = hand
        if f.held.contains(.click) || f.pressed.contains(.click) || (heldID != nil && !keyGrab) {
            hand = bPointer(f)
        } else { hand.move(f.held,speed:4.7) }
        dx = max(-10,min(10,(hand.x-last.x)*0.82 + dx*0.28))
        dy = max(-14,min(12,(hand.y-last.y)*0.82 + dy*0.28))
        let wasHolding = heldID != nil
        if heldID == nil && !f.pressed.isDisjoint(with:[.click,.action]) {
            if let target = crowd.min(by:{ $0.p.distance(hand) < $1.p.distance(hand) }), target.p.distance(hand) < 39 {
                chips.cue(380,0.05,0.1,0); heldID = target.id; keyGrab = f.pressed.contains(.action) && !f.pressed.contains(.click)
            }
        }
        if let id=heldID, let i=crowd.firstIndex(where:{$0.id == id}) {
            if crowd[i].heavy {
                crowd[i].p.approach(hand,speed:4.5)
            } else { crowd[i].p = hand }
            crowd[i].highest = min(crowd[i].highest, crowd[i].p.y)
            let drop = keyGrab ? (wasHolding && f.pressed.contains(.action)) : !f.held.contains(.click) && !f.pressed.contains(.click)
            if drop {
                let p = crowd[i].p
                if p.x >= 836 && p.x <= 939 && p.y >= 236 && p.y <= 384 && chapelWait == 0 {
                    crowd.remove(at:i); archers += 1; chips.cue(698,0.17,0.15,1); score += 90; chapelWait = 380
                } else {
                    crowd[i].airborne = true
                    crowd[i].vx = dx; crowd[i].vy = dy
                }
                heldID = nil; keyGrab = false
            }
        }
        if archers > 0 && tick % max(40,185-archers*18) == 0,
           let j = crowd.indices.filter({crowd[$0].id != heldID}).max(by:{crowd[$0].p.x < crowd[$1].p.x}) {
            crowd[j].hp -= 1; arrow = crowd[j].p; arrowTime = 12
        }
        for i in crowd.indices.reversed() {
            if crowd[i].hp <= 0 { crowd.remove(at:i); score += 30; continue }
            if crowd[i].id == heldID { continue }
            if crowd[i].airborne {
                crowd[i].vy += crowd[i].heavy ? 0.30 : 0.23
                let vx=crowd[i].vx, vy=crowd[i].vy
                crowd[i].p.x = max(12,min(778,crowd[i].p.x+vx))
                crowd[i].p.y += vy; crowd[i].highest = min(crowd[i].highest,crowd[i].p.y)
                if crowd[i].p.y >= 401 {
                    let height = 401 - crowd[i].highest
                    let damage = height > 180 ? 3 : height > 70 ? 1 : 0
                    if damage > 0 { chips.cue(crowd[i].heavy ? 81 : 127,0.12,0.16,3) }
                    crowd[i].hp -= damage; crowd[i].p.y = 401; crowd[i].highest = 401; crowd[i].airborne = false
                }
            } else {
                let stride = crowd[i].heavy ? 0.46 : 0.60 + Double(level)*0.08
                crowd[i].p.x = min(762,crowd[i].p.x+stride)
                if crowd[i].p.x >= 761 && (tick+crowd[i].id*9)%82 == 0 { wall -= crowd[i].heavy ? 13 : 7 }
            }
        }
        if wall <= 0 { outcome = .lost }
        else if spawned == quota && crowd.isEmpty { outcome = .won; score += wall*3 }
    }
    private func fighter(_ c: Canvas, _ m: Invader) {
        let x=m.p.x,y=m.p.y
        let ink: UInt32 = 0x392d2a
        let stride = m.airborne || m.id == heldID ? 6 : sin(Double(tick)*0.11 + Double(m.id))*6
        let s = m.heavy ? 1.45 : 1.0
        c.circle(x,y-16*s,6*s,ink)
        c.line(x,y-8*s,x-1,y+4*s,3*s,ink)
        c.line(x,y+4*s,x-4*s-stride,y+14*s,3*s,ink)
        c.line(x,y+4*s,x+4*s+stride,y+14*s,3*s,ink)
        c.line(x,y-6*s,x+10*s,y-3*s-stride,3*s,ink)
        if m.heavy {
            c.circle(x-5,y-4,9,0x8d8073); c.rect(x-6,y-24,14,3,0xcc8654)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xe9d9b0)
        c.circle(218,158,51,0xe1a36f)
        for i in 0..<8 {
            let x=Double(i)*156-75
            bPoly(c,[BPoint(x,357),BPoint(x+108,188+Double(i%3)*24),BPoint(x+238,357)],i%2 == 0 ? 0xb5b399 : 0xc5bea2)
        }
        c.rect(0,356,960,121,0xa9ab7d); c.rect(0,406,960,72,0xc4b58a)
        for i in 0..<69 { let x=Double((i*139)%960),y=Double(414+(i*19)%53); c.line(x,y,x+7,y-2,1,0x9f8d6b) }
        c.rect(774,247,155,165,0x796c60)
        for row in 0..<9 {
            for col in 0..<5 {
                let x=776+Double(col*30 + (row%2)*7)
                if x < 923 { c.rect(x,251+Double(row*18),min(27,927-x),15,0xa1937f) }
            }
        }
        for i in 0..<7 { c.rect(770+Double(i*24),230,16,25,0x89796c) }
        c.line(803,232,803,151,3,0x594837)
        bPoly(c,[BPoint(805,153),BPoint(852,165),BPoint(805,178)],0xaf4c37)
        c.rect(849,301,75,100,0xe7d6a3)
        bPoly(c,[BPoint(835,304),BPoint(885,241),BPoint(938,304)],0x426578)
        c.rect(873,336,27,65,0x504944); c.circle(886,332,14,0x504944)
        c.rect(881,276,8,17,0xf7dfa0); c.rect(876,280,18,5,0xf7dfa0)
        c.text(chapelWait == 0 ? "放入招募" : "训练中",849,418,15,0x463a31)
        for i in 0..<min(7,archers) {
            let x=780+Double(i*20)
            c.circle(x,227,4,0x392d2a); c.rect(x-3,231,6,12,0x4b4235); c.line(x,223,x+6,235,2,0x544539)
        }
        for m in crowd { fighter(c,m) }
        if arrowTime > 0 { c.line(792,231,arrow.x,arrow.y-9,2,0x7e4f36) }
        let p=hand
        c.circle(p.x,p.y,9,0xfaf0d5,0.78)
        for i in 0..<4 { c.line(p.x-7+Double(i*5),p.y-4,p.x-8+Double(i*5),p.y-15+Double(i%2)*3,3,0x604f42) }
        bTop(c,"别碰我的城堡",["羊皮纸山丘","铁盔突袭","王旗下的围城"][level-1],"城墙 \(max(0,wall))    弓手 \(archers)    来袭 \(spawned)/\(quota)",0xe5b777)
        bFooter(c,"高空松手可摔倒攻城者  ·  右侧蓝顶教堂可将敌人训练为守军",0xe3b67a)
        bResult(c,outcome,score)
    }
}