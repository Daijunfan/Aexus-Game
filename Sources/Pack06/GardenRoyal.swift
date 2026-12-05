import Foundation
import OldGamesArcadeCore

final class RoyalMarch: ArcadeGame, ArcadeAudioSource {
    private var tones = GardenNotes()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Fort {
        var p: GardenPoint
        var role = -1, rank = 0, branch = 0, reload = 0
        var soldierHP = 0, muster = 0
        var rally: Double
    }
    private struct Invader {
        let serial: Int, kind: Int
        var progress: Double, hp: Int, melee = 0, slowed = 0
    }
    private struct Bolt { var a: GardenPoint; var b: GardenPoint; var magic: Bool; var time = 18 }
    private let level: Int
    private let road: GardenTrail
    private var forts: [Fort]
    private var army: [Invader] = [], bolts: [Bolt] = []
    private var reserve: Double?, reserveHP = 0, reserveTime = 0, reserveCD = 0
    private var gold = 190, lives = 12, cursor = 0, choice = 0, tick = 0, sent = 0, next = 30
    private var quota: Int { level*8+20 }
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ level: Int) {
        let l = min(3,max(1,level))
        self.level = l
        let maps: [[(Double,Double)]] = [
            [(0,236),(167,214),(272,332),(463,332),(545,207),(712,190),(827,290),(960,290)],
            [(0,336),(150,336),(258,190),(445,190),(514,357),(751,357),(802,215),(960,202)],
            [(0,185),(132,185),(248,358),(385,358),(466,199),(635,199),(752,351),(867,351),(960,262)]
        ]
        let sites: [[(Double,Double)]] = [
            [(148,268),(247,222),(281,384),(390,268),(494,377),(565,273),(673,131),(747,271),(874,218)],
            [(147,274),(226,352),(302,248),(398,132),(464,294),(568,397),(657,291),(766,239),(873,266)],
            [(161,235),(208,310),(299,411),(343,297),(425,241),(525,261),(630,139),(719,263),(835,412)]
        ]
        let road = GardenTrail(maps[l-1].map { GardenPoint($0.0,$0.1) })
        self.road = road
        forts = sites[l-1].map { pair in
            let p = GardenPoint(pair.0,pair.1)
            return Fort(p:p,rally:road.closestProgress(p))
        }
        forts[3].role = 0; forts[3].rank = 1
        army = [Invader(serial:0,kind:1,progress:59,hp:10)]
        sent = 1
    }
    var stateKey: String {
        "\(gold)|\(lives)|\(forts.map { "\($0.role).\($0.rank).\($0.branch).\($0.soldierHP)" })|\(reserveHP)|\(reserve ?? -1)|\(army.map { "\($0.hp)@\((Int($0.progress)))" })"
    }
    private func construct() {
        let f = forts[cursor]
        if f.rank == 0 {
            let price = [55,70,65][choice]
            guard gold >= price else { return }
            gold -= price; tones.add(318,0.10,1); forts[cursor].role = choice; forts[cursor].rank = 1
            if choice == 2 { forts[cursor].soldierHP = 13 }
        } else if f.rank == 1 && gold >= 45 {
            gold -= 45; forts[cursor].rank = 2; forts[cursor].soldierHP += f.role == 2 ? 7 : 0
        } else if f.rank == 2 && gold >= 70 {
            gold -= 70; forts[cursor].rank = 3
            forts[cursor].branch = choice == 1 ? 2 : 1
            forts[cursor].soldierHP += f.role == 2 ? 11 : 0
        }
    }
    private func summon(_ progress: Double) {
        guard reserveCD == 0 else { return }
        reserve = progress; reserveHP = 13; tones.add(493,0.14,1); reserveTime = 850; reserveCD = 1420
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; reserveCD = max(0,reserveCD-1); reserveTime = max(0,reserveTime-1)
        if reserveTime == 0 || reserveHP<=0 { reserve = nil }
        if input.pressed.contains(.alt) { choice = (choice+1)%3 }
        if input.pressed.contains(.left) { cursor = (cursor+forts.count-1)%forts.count }
        if input.pressed.contains(.right) { cursor = (cursor+1)%forts.count }
        if input.pressed.contains(.up) { summon(forts[cursor].rally) }
        if input.pressed.contains(.action) { construct() }
        let at = GardenPoint(input.x,input.y)
        if input.pressed.contains(.secondary) && input.y<450 { summon(road.closestProgress(at)) }
        if input.pressed.contains(.click) {
            if input.y >= 464 && input.x >= 20 && input.x<449 { choice = Int((input.x-20)/143) }
            else if input.y>=464 && input.x>=458 && input.x<=623 { summon(forts[cursor].rally) }
            else if let i = forts.firstIndex(where:{ $0.p.distance(at)<30 }) { cursor = i; construct() }
            else if forts[cursor].role == 2 {
                let p = road.closestProgress(at), loc = road.point(p)
                if loc.distance(at)<29 && loc.distance(forts[cursor].p)<135 { forts[cursor].rally = p }
            }
        }
        if tick >= next && sent < quota {
            let kind = sent%9 == 8 ? 3 : (sent/4+sent+level-1)%3
            let hp = [6,11,7,22][kind] + sent/9 + level
            army.append(Invader(serial:sent,kind:kind,progress:0,hp:hp))
            sent += 1; next += (sent%7 == 0 ? 460 : max(66,177-level*19-sent))
        }
        for i in forts.indices {
            let f = forts[i]
            guard f.rank > 0 else { continue }
            if f.role == 2 {
                if f.soldierHP<=0 {
                    forts[i].muster += 1
                    if forts[i].muster >= 680-f.rank*42 {
                        forts[i].muster = 0; forts[i].soldierHP = 7+6*f.rank
                    }
                }
                continue
            }
            forts[i].reload = max(0,f.reload-1)
            let reach = Double((f.role == 0 ? 142 : 124) + 11*f.rank)
            guard forts[i].reload == 0, let j = army.indices.filter({ army[$0].hp>0 && road.point(army[$0].progress).distance(f.p)<reach }).max(by:{ army[$0].progress<army[$1].progress }) else { continue }
            let magic = f.role == 1, loc = road.point(army[j].progress)
            let dmg = f.rank + (magic ? 3 : 1) + (f.branch == 1 ? 2 : 0)
            army[j].hp -= magic ? dmg : max(1,dmg-(army[j].kind == 1 ? 2 : 0))
            forts[i].reload = magic ? 143 : 82
            if f.branch == 2 {
                if magic { army[j].slowed = 170 }
                else { forts[i].reload = 41 }
            }
            tones.add(magic ? 608 : 244,magic ? 0.09 : 0.035,magic ? 0 : 2)
            bolts.append(Bolt(a:GardenPoint(f.p.x,f.p.y-20),b:loc,magic:magic))
        }
        var engaged = Set<Int>()
        var reserveBusy = false
        for j in army.indices.reversed() {
            var v = army[j]
            if v.hp<=0 {
                gold += v.kind == 3 ? 23 : 11; score += 40 + 10*v.kind; army.remove(at:j); continue
            }
            v.slowed = max(0,v.slowed-1)
            let hold = forts.indices.first { i in
                forts[i].role == 2 && forts[i].soldierHP>0 && abs(v.progress-forts[i].rally)<=20 && !engaged.contains(i)
            }
            if let i = hold {
                engaged.insert(i); v.melee += 1
                if v.melee%54 == 0 { v.hp -= forts[i].rank + (forts[i].branch == 1 ? 2 : 0) }
                if v.melee%80 == 0 { forts[i].soldierHP -= forts[i].branch == 2 ? 1 : (v.kind == 3 ? 4 : 2) }
            } else if let r = reserve, abs(v.progress-r)<17, reserveHP>0, !reserveBusy {
                reserveBusy = true; v.melee += 1
                if v.melee%46 == 0 { v.hp -= 2 }
                if v.melee%75 == 0 { reserveHP -= 2 }
            } else {
                let speeds = [0.55,0.42,0.84,0.39]
                v.progress += speeds[v.kind]*(v.slowed>0 ? 0.48 : 1)
            }
            if v.progress>=road.length { lives -= v.kind == 3 ? 3 : 1; army.remove(at:j) }
            else { army[j] = v }
        }
        for i in bolts.indices { bolts[i].time -= 1 }
        bolts.removeAll { $0.time<=0 }
        if lives<=0 { outcome = .lost }
        else if sent == quota && army.isEmpty { outcome = .won }
    }
    private func guardArt(_ c: Canvas,_ p:GardenPoint,_ hue:UInt32) {
        c.circle(p.x+1,p.y+6,8,0x42523c); c.rect(p.x-4,p.y-4,9,13,hue)
        c.circle(p.x,p.y-7,6,0xe5b981); c.rect(p.x-7,p.y-12,14,5,0xadbab9)
        c.line(p.x+7,p.y+4,p.x+12,p.y-11,2,0xece6bf)
        c.rect(p.x-9,p.y,6,8,0x6f8ca1)
    }
    func draw(_ c: Canvas) {
        let grounds: [UInt32] = [0x83915a,0x958c70,0x6d8d72]
        c.rect(0,0,960,540,grounds[level-1])
        for i in 0..<55 {
            let p = GardenPoint(Double(i*139%960),71+Double((i*71)%363))
            if road.point(road.closestProgress(p)).distance(p) > 66 && forts.allSatisfy({ $0.p.distance(p)>40 }) {
                c.rect(p.x-2,p.y+1,4,9,0x77664d); c.circle(p.x,p.y-3,9,0x526e4e)
                c.circle(p.x-3,p.y-7,6,0x698157)
            }
        }
        road.paint(c,42,0xa69367,0xd6bb86)
        for a in stride(from:20.0,to:road.length,by:46) {
            let p = road.point(a); c.line(p.x-2,p.y-2,p.x+2,p.y-3,2,0xbea579)
        }
        for (i,f) in forts.enumerated() {
            let p = f.p
            c.circle(p.x,p.y+3,24,0x66704d); c.circle(p.x,p.y,22,0xb6a47d)
            if f.rank == 0 {
                c.rect(p.x-12,p.y-8,24,12,0x917652); c.line(p.x-5,p.y-2,p.x+5,p.y-2,2,0xf6d898)
                c.line(p.x,p.y-6,p.x,p.y+2,2,0xf6d898)
            } else {
                c.rect(p.x-13,p.y-18,26,31,f.role == 0 ? 0x86694a : 0x99a5a1)
                c.rect(p.x-16,p.y-19,32,6,0x646e6b); c.rect(p.x-5,p.y+2,10,11,0x4a514a)
                if f.role == 1 {
                    c.line(p.x,p.y-25,p.x,p.y-41,7,0x7c779c); c.circle(p.x,p.y-34,8,0xb4beee)
                    c.circle(p.x-1,p.y-36,3,0xece7f9)
                } else if f.role == 2 {
                    for j in 0..<3 { c.rect(p.x-14+Double(j*11),p.y-25,7,7,0xaeb7aa) }
                    c.line(p.x+9,p.y-23,p.x+9,p.y-42,2,0x514f41); c.rect(p.x+10,p.y-42,13,8,0xb14b46)
                    if f.soldierHP>0 { guardArt(c,road.point(f.rally),0x50689a) }
                } else {
                    c.line(p.x-17,p.y-19,p.x,p.y-34,5,0x8e4735); c.line(p.x,p.y-34,p.x+17,p.y-19,5,0xa45c41)
                    c.line(p.x-7,p.y-8,p.x+7,p.y-8,3,0x372e26)
                }
                for k in 0..<f.rank { c.circle(p.x-7+Double(k*7),p.y+18,2.5,f.branch == 2 ? 0xaedcf4 : 0xffdd86) }
            }
            if i == cursor { c.line(p.x-17,p.y+26,p.x+17,p.y+26,3,0xffde87) }
        }
        for v in army {
            let p = road.point(v.progress), big = v.kind == 3
            c.circle(p.x,p.y+7,big ? 12 : 8,0x676c4a)
            c.rect(p.x-5,p.y-5,big ? 15 : 11,big ? 18 : 14,[0x8b5942,0x696d73,0xa44b42,0x684534][v.kind])
            c.circle(p.x,p.y-7,big ? 10 : 7,v.kind==1 ? 0x8a98a1 : 0x90a654)
            c.line(p.x-7,p.y-6,p.x-11,p.y-10,2,0xc0c57a)
            c.line(p.x+4,p.y-7,p.x+7,p.y-7,2,0x352f25)
            if big { c.line(p.x+9,p.y+4,p.x+17,p.y-13,5,0x8c7856) }
            if v.slowed>0 { c.circle(p.x,p.y+10,3,0xbdc9ff) }
        }
        if let r = reserve { guardArt(c,road.point(r),0xb95e4b) }
        for b in bolts {
            let t = 1-Double(b.time)/18
            let xx = b.a.x+(b.b.x-b.a.x)*t, yy = b.a.y+(b.b.y-b.a.y)*t-15*sin(t*Double.pi)
            if b.magic { c.circle(xx,yy,6,0x9183d8); c.circle(xx,yy,2.5,0xf4dfff) }
            else { c.line(xx,yy,xx+(b.b.x-b.a.x)*0.07,yy+(b.b.y-b.a.y)*0.07,2,0x593e2a) }
        }
        gardenHUD(c,"皇家卫戍  /  \(["边陲","石桥","王城"][level-1])","军饷 \(gold)     城防 \(max(0,lives))     敌军 \(sent)/\(quota)",0xc8aa6a)
        c.rect(0,454,960,86,0x343d39)
        for i in 0..<3 {
            let x = Double(20+143*i)
            c.rect(x,467,134,32,i==choice ? 0xc9b482 : 0x797863)
            c.text(["弓塔 · 55","法塔 · 70","兵营 · 65"][i],x+12,473,15,0x272f2c)
        }
        c.rect(458,467,155,32,0x556d62)
        c.text(reserveCD == 0 ? "部署援军 ↑" : "援军 \(1+reserveCD/120) 秒",469,473,15,0xf2dbb1)
        c.text("精锐 45  /  专精 70",663,474,15,0xe7d5b4)
        c.text("三级专精：选法塔牌走策略分支，其余走强攻分支。选中兵营后可点道路调整集结点。",23,510,14,0xe4d9c1)
        gardenBanner(c,outcome,"旗帜仍在城墙上！","城防失守")
    }
}
