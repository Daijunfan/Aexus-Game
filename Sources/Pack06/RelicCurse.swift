import Foundation
import OldGamesArcadeCore

final class RelicCurseGame: RelicSounds, ArcadeGame {
    private enum Ground: Int { case wood, snow, cliff }
    private struct Plot { let p:RPoint; let ground:Ground }
    private struct Keep { var rank = 1; var cooldown = 0; var focus = 0; var previous = -1 }
    private struct Thief {
        let id: Int
        var travel = 0.0
        var hp: Int
        let maxHP: Int
        let ninja, knight: Bool
        var carrying = false
        var outbound = false
        var frightened = 0
        var cloak = 0
        var revealed = false
    }
    private struct Strike { let a,b:RPoint; let kind:Ground; var life = 13 }
    let level: Int
    private let path: RRoute
    private let plots: [Plot]
    private var towers: [Int:Keep] = [:]
    private var thieves: [Thief] = []
    private var dropped: [Double] = []
    private var strikes: [Strike] = []
    private var gems = 5
    private var escaped = 0
    private var gold = 85
    private var magic = 60
    private var tick = 0
    private var sent = 0
    private var hit = RPoint(0,0)
    private var afterglow = 0
    var outcome: Outcome = .playing
    var score = 0
    var stateKey: String {
        let ranks = towers.keys.sorted().map { "\($0):\(towers[$0]?.rank ?? 0)" }
        return "\(gold)/\(magic)/\(ranks)/\(gems)/\(escaped)/\(dropped.count)/\(thieves.map { $0.hp })"
    }
    init(_ level: Int) {
        self.level = level
        let upper = level==3 ? 125.0 : 162.0
        let lower = level==2 ? 400.0 : 361.0
        path = RRoute([RPoint(30,288),RPoint(225,288),RPoint(304,lower),RPoint(455,lower),
                       RPoint(550,upper),RPoint(678,upper),RPoint(769,276),RPoint(901,276)])
        plots = [Plot(p:RPoint(190,219),ground:.wood),Plot(p:RPoint(374,311),ground:.snow),
                 Plot(p:RPoint(280,lower+59),ground:.cliff),Plot(p:RPoint(464,237),ground:.cliff),
                 Plot(p:RPoint(600,upper+71),ground:.wood),Plot(p:RPoint(718,158),ground:.snow),
                 Plot(p:RPoint(824,333),ground:level==2 ? .wood : .cliff)]
    }
    private var quota: Int { 17+level*3 }
    private func touch(_ input: InputFrame) {
        let p = RPoint(input.x,input.y)
        if input.pressed.contains(.click), let idx = plots.indices.first(where:{plots[$0].p.distance(p)<39}) {
            if var keep = towers[idx] {
                let price = 13+keep.rank*9
                if keep.rank<4 && gold>=price { gold -= price; keep.rank += 1; towers[idx] = keep }
            } else if gold>=25 { sound(260+Double(plots[idx].ground.rawValue)*94,0.10,0.14,1); gold -= 25; towers[idx] = Keep() }
        }
        if input.pressed.contains(.action), magic>=35 {
            sound(81,0.22,0.18,2); magic -= 35; hit = p; afterglow = 52
            for i in thieves.indices where path.at(thieves[i].travel).distance(p)<79 { thieves[i].hp -= 24 }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        touch(input); tick += 1
        if tick%70 == 0 { magic = min(100,magic+1) }
        afterglow = max(0,afterglow-1)
        if sent<quota && tick >= 1+sent*(127-level*6)+(sent/6)*250 {
            let ninja = sent%6==4, knight = sent%6==5
            let hp = (knight ? 26 : 14)+level*2+sent/6*3
            thieves.append(Thief(id:sent,hp:hp,maxHP:hp,ninja:ninja,knight:knight)); sent += 1
        }
        for i in thieves.indices where thieves[i].hp>0 {
            var e = thieves[i]
            e.cloak = max(0,e.cloak-1)
            let speed = e.ninja ? 1.55 : (e.knight ? 0.86 : 1.15)
            if e.frightened>0 {
                e.travel = min(path.length,max(0,e.travel+(e.outbound ? 1 : -1)*speed))
                e.frightened -= 1
            } else if e.outbound { e.travel -= speed*(e.carrying ? 0.85 : 1.25) }
            else {
                e.travel += speed
                if let gem = dropped.firstIndex(where:{abs($0-e.travel)<10}) {
                    dropped.remove(at:gem); e.carrying = true; e.outbound = true
                } else if e.travel>=path.length {
                    e.travel = path.length; e.outbound = true
                    if gems>0 { gems -= 1; e.carrying = true }
                }
            }
            thieves[i] = e
        }
        for idx in towers.keys.sorted() {
            guard var tower = towers[idx] else { continue }
            let plot = plots[idx]
            tower.cooldown = max(0,tower.cooldown-1)
            let range = plot.ground == .cliff ? 112.0 : 141.0
            let candidates = thieves.indices.filter { thieves[$0].hp>0 && thieves[$0].cloak==0 && plot.p.distance(path.at(thieves[$0].travel))<range }
            if tower.cooldown==0, let i = candidates.first(where:{thieves[$0].carrying}) ?? candidates.first {
                let destination = path.at(thieves[i].travel)
                switch plot.ground {
                case .wood:
                    thieves[i].hp -= max(1,3+tower.rank-(thieves[i].knight ? 2 : 0))
                    tower.cooldown = 48
                case .snow:
                    thieves[i].hp -= 5+tower.rank*2
                    thieves[i].frightened = 32+tower.rank*7
                    tower.cooldown = 152
                case .cliff:
                    tower.focus = thieves[i].id == tower.previous ? min(5,tower.focus+1) : 1
                    tower.previous = thieves[i].id; thieves[i].hp -= tower.rank+tower.focus; tower.cooldown = 44
                }
                if thieves[i].ninja && !thieves[i].revealed { thieves[i].revealed = true; thieves[i].cloak = 310 }
                sound([310.0,520.0,136.0][plot.ground.rawValue],0.06,0.08,1)
                strikes.append(Strike(a:plot.p,b:destination,kind:plot.ground))
            }
            towers[idx] = tower
        }
        for i in thieves.indices.reversed() {
            let e = thieves[i]
            if e.hp<=0 {
                if e.carrying { dropped.append(max(0,e.travel)) }
                gold += e.knight ? 12 : 6; score += e.knight ? 160 : 90; thieves.remove(at:i)
            } else if e.outbound && e.travel<=0 {
                if e.carrying { escaped += 1 }; thieves.remove(at:i)
            }
        }
        for i in strikes.indices { strikes[i].life -= 1 }; strikes.removeAll{$0.life<=0}
        if escaped>=5 { outcome = .lost } else if sent==quota && thieves.isEmpty { outcome = .won }
    }
    private func pine(_ c:Canvas,_ x:Double,_ y:Double,_ size:Double) {
        c.rect(x-size*0.1,y-size*0.55,size*0.2,size*0.65,0x463c35)
        c.relicPolygon([RPoint(x-size*0.45,y-size*0.2),RPoint(x,y-size*1.25),RPoint(x+size*0.48,y-size*0.2)],0x315b51)
        c.relicPolygon([RPoint(x-size*0.35,y-size*0.55),RPoint(x,y-size*1.36),RPoint(x+size*0.31,y-size*0.55)],0x51836c)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x384d46)
        for i in 0..<90 {
            let x = Double((i*149)%960), y = 82+Double((i*i*31)%388)
            c.circle(x,y,Double(5+i%6),i%2==0 ? 0x58705b : 0x577969,0.44)
        }
        for i in 0..<20 {
            pine(c,Double(i*53),116+Double(i%3)*9,Double(20+i%4*4))
            pine(c,Double(i*51)+8,462-Double(i%4)*5,Double(17+i%3*4))
        }
        path.stroke(c,42,0x293b37); path.stroke(c,35,0x99866b); path.stroke(c,28,0xb49c77)
        for d in stride(from:0.0,to:path.length,by:19) {
            let p = path.at(d); c.circle(p.x+sin(d)*8,p.y+cos(d)*7,2.5,0x796952,0.6)
        }
        let cave = path.at(path.length)
        c.relicPolygon([RPoint(cave.x-34,cave.y+13),RPoint(cave.x-28,cave.y-21),RPoint(cave.x+5,cave.y-55),RPoint(cave.x+34,cave.y-23),RPoint(cave.x+40,cave.y+13)],0x78807e)
        c.circle(cave.x+4,cave.y-4,23,0x292b36)
        for i in 0..<gems { c.relicGem(cave.x-13+Double(i%3)*13,cave.y-3+Double(i/3)*12,8,0xae8ff4) }
        for p in dropped { let pt = path.at(p); c.relicGem(pt.x,pt.y,9,0xc996ff) }
        for i in plots.indices {
            let plot = plots[i], p = plot.p
            let color: UInt32 = plot.ground == .wood ? 0x718f5e : (plot.ground == .snow ? 0xa0c2c1 : 0xb48a64)
            c.relicPolygon([RPoint(p.x-35,p.y+5),RPoint(p.x-23,p.y-17),RPoint(p.x+1,p.y-27),RPoint(p.x+29,p.y-13),RPoint(p.x+37,p.y+8),RPoint(p.x,p.y+23)],color)
            if let tower = towers[i] {
                switch plot.ground {
                case .wood:
                    c.rect(p.x-13,p.y-20,26,30,0x594835)
                    c.relicPolygon([RPoint(p.x-21,p.y-17),RPoint(p.x-9,p.y-38),RPoint(p.x+11,p.y-35),RPoint(p.x+21,p.y-14)],0x3b6249)
                    c.circle(p.x,p.y-2,6,0x2f322c); c.circle(p.x-2,p.y-3,1.5,0xf1d88d)
                case .snow:
                    c.rect(p.x-16,p.y-18,32,27,0x638a92); c.rect(p.x-11,p.y-28,22,16,0x7ba4ab)
                    c.relicGem(p.x,p.y-32,11,0xb1f3ff); c.rect(p.x-5,p.y-6,10,15,0x354f5e)
                case .cliff:
                    for n in 0..<3 { c.rect(p.x-18+Double(4*n),p.y-Double(n*9),Double(36-8*n),10,0x81594c) }
                    c.relicPolygon([RPoint(p.x-10,p.y-20),RPoint(p.x+1,p.y-44),RPoint(p.x+9,p.y-22)],0xffaf66)
                }
                for k in 0..<tower.rank { c.circle(p.x-Double(tower.rank-1)*3+Double(k)*6,p.y+15,2.2,0xfce8b7) }
            } else {
                if plot.ground == .wood { pine(c,p.x-18,p.y+4,17) }
                c.line(p.x-5,p.y,p.x+5,p.y,2,0x455347); c.line(p.x,p.y-5,p.x,p.y+5,2,0x455347)
            }
        }
        for e in thieves {
            let p = path.at(e.travel), alpha = e.cloak>0 ? 0.35 : 1.0
            let cloth: UInt32 = e.knight ? 0xa6a8b4 : (e.ninja ? 0x39334c : 0x8d593e)
            let swing = sin(e.travel/7)*2
            c.line(p.x-3,p.y+2,p.x-4,p.y+10+swing,3,0x3d3538,alpha); c.line(p.x+4,p.y+2,p.x+5,p.y+10-swing,3,0x3d3538,alpha)
            c.relicPolygon([RPoint(p.x-8,p.y+4),RPoint(p.x-6,p.y-8),RPoint(p.x+5,p.y-9),RPoint(p.x+9,p.y+4)],cloth,alpha)
            c.circle(p.x,p.y-12,6,cloth,alpha); c.rect(p.x-3,p.y-13,7,2,0xffdc9e,alpha)
            if e.frightened>0 { c.text("!",p.x+7,p.y-30,14,0xa3eaf6) }
            if e.carrying { c.relicGem(p.x-10,p.y-5,8,0xe1acff) }
        }
        for s in strikes {
            let col: UInt32 = s.kind == .wood ? 0xf0d59a : (s.kind == .snow ? 0xa2f0ff : 0xff8f5b)
            c.line(s.a.x,s.a.y-18,s.b.x,s.b.y, s.kind == .wood ? 1.5 : 4,col,Double(s.life)/13)
        }
        if afterglow>0 {
            let f = Double(afterglow)/52
            c.line(hit.x+38*f,hit.y-95*f,hit.x,hit.y,7,0xffa85c,f)
            c.circle(hit.x,hit.y,79*(1-f),0xffb563,f*0.48)
        }
        c.rect(0,0,960,69,0x242d2c); c.rect(0,66,960,3,0xb19c75)
        c.text("CURSED TREASURE",24,10,24,0xf1ddb8); c.text("诅咒的宝藏   /   山谷 \(level)",25,42,14,0xb6c9b6)
        c.text("宝石 \(5-escaped)/5     金币 \(gold)     法力 \(magic)     袭击 \(sent)/\(quota)",445,25,17,0xeddfc5)
        c.rect(0,478,960,62,0x252e2c)
        c.text("林地 · 连射",23,498,17,0xb7cf96); c.text("冻土 · 恐惧",159,498,17,0xb0e1e8)
        c.text("高地 · 灼烧",297,498,17,0xf2b489); c.text("塔位 25 金   /   主键向指针落陨石 35 法力",527,498,16,0xe4dac5)
    }
}
