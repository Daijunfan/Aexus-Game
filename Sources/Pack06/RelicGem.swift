import Foundation
import OldGamesArcadeCore

final class RelicGemGame: RelicSounds, ArcadeGame {
    private struct Crystal {
        var mask: Int
        var grade: Int
        var color: UInt32 {
            switch mask {
            case 1: return 0xff805f
            case 2: return 0x69dff3
            case 4: return 0xfbd45b
            case 3: return 0xcc9dfa
            case 5: return 0xffb373
            case 6: return 0x8bee9b
            default: return 0xffffff
            }
        }
    }
    private struct Wisp {
        var distance: Double
        var hp: Int
        let maxHP: Int
        let swift: Bool
        var chill = 0
        var ember = 0
    }
    private struct Flash { let a,b: RPoint; let color: UInt32; var ticks = 12 }
    let level: Int
    let path: RRoute
    let sockets: [RPoint]
    private var gems: [Crystal?]
    private var ready: [Int]
    private var creeps: [Wisp] = []
    private var beams: [Flash] = []
    private var hand: Crystal?
    private var mana = 110
    private var clock = 0
    private var sent = 0
    private var scars = 0
    var score = 0
    var outcome: Outcome = .playing
    var stateKey: String {
        let stones = gems.map { "\($0?.mask ?? 0):\($0?.grade ?? 0)" }.joined(separator:",")
        return "\(mana)/\(scars)/\(score)/\(hand?.mask ?? 0)/\(stones)/\(creeps.map { $0.hp })"
    }
    init(_ level: Int) {
        self.level = level
        let high = [172.0,146,196][level-1], low = [373.0,416,365][level-1]
        path = RRoute([RPoint(176,300),RPoint(304,300),RPoint(338,high),RPoint(510,high),
                       RPoint(563,low),RPoint(730,low),RPoint(779,245),RPoint(906,245)])
        sockets = [RPoint(268,247),RPoint(398,high+62),RPoint(489,high-53),RPoint(563,low-73),
                   RPoint(648,low+53),RPoint(738,283),RPoint(848,190)]
        gems = Array(repeating:nil,count:sockets.count)
        ready = Array(repeating:0,count:sockets.count)
    }
    private var budget: Int { 15 + level*3 }
    private func craft(_ input: InputFrame) {
        let pos = RPoint(input.x,input.y)
        guard input.pressed.contains(.click) else { return }
        if pos.x >= 32 && pos.x <= 145 {
            for n in 0..<3 where abs(pos.y-(164+Double(n)*67)) < 26 && hand == nil && mana >= 24 {
                hand = Crystal(mask:1 << n,grade:1); mana -= 24; sound(496+Double(n)*128,0.08,0.13,1)
            }
        } else if let idx = sockets.indices.first(where:{ sockets[$0].distance(pos)<35 }) {
            if let carried = hand, let seated = gems[idx], seated.grade == carried.grade, carried.grade < 6 {
                gems[idx] = Crystal(mask:carried.mask | seated.mask,grade:carried.grade+1)
                sound(780,0.16,0.16,1); hand = nil
            } else {
                let old = gems[idx]; gems[idx] = hand; hand = old
            }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        craft(input); clock += 1
        if clock%170 == 0 { mana = min(250,mana+2) }
        if sent < budget && clock >= 1+sent*(154-level*11)+(sent/6)*275 {
            let swift = sent%4 == 3
            let hp = 6+level*3+(sent/6)*4+(swift ? 0 : 2)
            creeps.append(Wisp(distance:0,hp:hp,maxHP:hp,swift:swift)); sent += 1
        }
        for idx in creeps.indices {
            let slow = creeps[idx].chill > 0
            if creeps[idx].ember > 0 && clock%43 == 0 { creeps[idx].hp -= 1 }
            creeps[idx].chill = max(0,creeps[idx].chill-1)
            creeps[idx].ember = max(0,creeps[idx].ember-1)
            creeps[idx].distance += (creeps[idx].swift ? 1.65 : 1.0)*(slow ? 0.53 : 1)
        }
        for t in sockets.indices {
            ready[t] = max(0,ready[t]-1)
            guard let g = gems[t], ready[t] == 0 else { continue }
            let candidates = creeps.indices.filter { creeps[$0].hp>0 && sockets[t].distance(path.at(creeps[$0].distance)) < 117+Double(g.grade)*14 }
            guard let hit = candidates.max(by:{ creeps[$0].distance < creeps[$1].distance }) else { continue }
            let target = path.at(creeps[hit].distance)
            ready[t] = max(32,95-g.grade*7); creeps[hit].hp -= g.grade*3
            if g.mask & 1 != 0 { creeps[hit].ember = 160 }
            if g.mask & 2 != 0 { creeps[hit].chill = 148 }
            sound(295+Double(g.mask)*31,0.055,0.075,1)
            beams.append(Flash(a:sockets[t],b:target,color:g.color))
            if g.mask & 4 != 0, let chain = creeps.indices.first(where:{ $0 != hit && creeps[$0].hp>0 && path.at(creeps[$0].distance).distance(target)<107 }) {
                creeps[chain].hp -= g.grade*2
                beams.append(Flash(a:target,b:path.at(creeps[chain].distance),color:g.color))
            }
        }
        for idx in creeps.indices.reversed() {
            if creeps[idx].hp <= 0 { mana = min(250,mana+9); score += 100; creeps.remove(at:idx) }
            else if creeps[idx].distance >= path.length {
                scars += 1; mana = max(0,mana-14); creeps.remove(at:idx)
            }
        }
        for i in beams.indices { beams[i].ticks -= 1 }; beams.removeAll { $0.ticks <= 0 }
        if scars >= 4 { outcome = .lost }
        else if sent == budget && creeps.isEmpty { outcome = .won }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x111122)
        for i in 0..<96 {
            let x = Double((i*107+19)%957), y = Double((i*i*7+37)%537)
            c.circle(x,y,Double(1+i%2),0xc1b2ed,0.36)
        }
        for j in 0..<6 {
            let y = 360+Double(j)*26
            for k in 0..<10 {
                let x = Double(k*105)-22
                c.relicPolygon([RPoint(x,y+50),RPoint(x+47,y-Double((k*13+j*9)%41)),RPoint(x+117,y+50)],j%2 == 0 ? 0x25223a : 0x1b1c32,0.92)
            }
        }
        path.stroke(c,37,0x302b44); path.stroke(c,24,0x48415b)
        for d in stride(from:0.0,to:path.length,by:23) {
            let p = path.at(d); c.circle(p.x,p.y,2,0xc2a887,0.75)
        }
        c.circle(904,245,32,0x443465); c.circle(904,245,25,0x8578c2)
        c.relicGem(904,238,28,0xc9acff)
        for i in sockets.indices {
            let p = sockets[i]
            c.relicPolygon([RPoint(p.x-25,p.y+7),RPoint(p.x,p.y-6),RPoint(p.x+25,p.y+7),RPoint(p.x,p.y+20)],0x303042)
            c.rect(p.x-18,p.y-8,36,17,0x605670)
            c.line(p.x-18,p.y-8,p.x+18,p.y-8,3,0xb6a5b2)
            if let g = gems[i] {
                c.circle(p.x,p.y-19,25,g.color,0.13)
                c.relicGem(p.x,p.y-19,Double(13+g.grade*2),g.color)
                for n in 0..<g.grade { c.circle(p.x-Double(g.grade-1)*3+Double(n)*6,p.y+4,2,g.color) }
            } else { c.circle(p.x,p.y-7,5,0x343044) }
        }
        for e in creeps {
            let p = path.at(e.distance), shift = sin(e.distance/9)*3
            let col: UInt32 = e.chill>0 ? 0x98e7ff : (e.swift ? 0xf099a9 : 0xbd7dee)
            c.relicPolygon([RPoint(p.x-17,p.y+4),RPoint(p.x-4,p.y-10+shift),RPoint(p.x+8,p.y-7),RPoint(p.x+14,p.y),RPoint(p.x+2,p.y+8)],col)
            c.circle(p.x+7,p.y-3,2,0x24142f)
            c.rect(p.x-12,p.y-15,24*Double(max(0,e.hp))/Double(e.maxHP),2,col)
        }
        for b in beams { c.line(b.a.x,b.a.y-9,b.b.x,b.b.y,3,b.color,Double(b.ticks)/12) }
        c.rect(0,0,960,70,0x191728)
        c.text("GEMCRAFT",25,12,27,0xf2daaf); c.text("宝石争霸   /   星门 \(level)",26,45,14,0xc3b3d0)
        c.text("魔力 \(mana)      入侵 \(sent)/\(budget)      裂痕 \(scars)/4",514,26,19,0xf2e5ff)
        c.rect(18,93,139,312,0x27233b); c.rect(20,95,135,3,0xc4ad79)
        c.text("炼金台",49,108,20,0xf5e6ca)
        let names = ["烬火","霜冻","电弧"]
        for i in 0..<3 {
            let y = 164+Double(i)*67, col = Crystal(mask:1 << i,grade:1).color
            c.rect(30,y-20,115,45,0x363044); c.relicGem(50,y,15,col)
            c.text(names[i],70,y-14,16,col); c.text("24 魔力",70,y+4,12,0xe3d5e9)
        }
        c.text("手中",34,359,14,0xb9adc7)
        if let g = hand { c.relicGem(100,370,18,g.color) } else { c.text("空",92,356,18,0xdfd2df) }
        c.rect(0,491,960,49,0x191728)
        c.text("选择晶石，再点石座部署   ·   同阶晶石叠放可融合属性",25,506,17,0xd0bfdc)
    }
}
