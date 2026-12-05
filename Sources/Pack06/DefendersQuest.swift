import Foundation
import OldGamesArcadeCore

final class QuestDefense: ArcadeGame, ArcadeAudioSource {
    let sound = CampaignSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    struct Foe {
        var travel = 0.0
        var life: Int
        let maximum: Int
        let kind: Int
        var chilled = 0
        var wound = 0
    }
    struct Hero {
        let role: Int
        var rank = 1
        var recovery = 0
        var flash = 0
        var aim = CampaignPoint(0, 0)
    }
    let paths: [[CampaignPoint]] = [
        [.init(0,169),.init(306,169),.init(448,318),.init(598,318),.init(728,204),.init(905,204)],
        [.init(0,320),.init(214,320),.init(358,149),.init(552,149),.init(687,329),.init(905,329)],
        [.init(0,199),.init(162,199),.init(305,326),.init(494,326),.init(620,151),.init(780,151),.init(905,260)]
    ]
    let camps: [[CampaignPoint]] = [
        [.init(141,219),.init(287,116),.init(375,249),.init(476,366),.init(570,263),.init(716,269),.init(817,153)],
        [.init(124,265),.init(238,360),.init(313,187),.init(456,204),.init(609,171),.init(633,315),.init(792,278)],
        [.init(114,146),.init(211,299),.init(341,273),.init(456,372),.init(540,208),.init(675,206),.init(826,250)]
    ]
    var level = 1, selected = 0, role = 0, essence = 105, seal = 6
    var wave = 1, remaining = 0, spawn = 170, serial = 0, kills = 0
    var prayer = 0, halo = 0
    var heroes: [Int: Hero] = [:]
    var foes: [Foe] = []
    var outcome = Outcome.playing
    var score: Int { kills * 100 + (outcome == .won ? seal * 200 : 0) }
    var route: [CampaignPoint] { paths[level - 1] }
    var pads: [CampaignPoint] { camps[level - 1] }
    var length: Double { zip(route, route.dropFirst()).reduce(0) { $0 + $1.0.distance($1.1) } }
    var stateKey: String {
        let roster = heroes.keys.sorted().compactMap { i in heroes[i].map { "\(i)/\($0.role)/\($0.rank)" } }
        return "\(wave),\(seal),\(essence),\(kills),\(roster),\(foes.map { Int($0.travel) })"
    }
    init(_ stage: Int) { reset(stage) }
    func reset(_ stage: Int) {
        level = max(1,min(3,stage)); selected=0; role=0; essence=105; seal=6
        wave=1; remaining=5+level; spawn=170; serial=0; kills=0; prayer=0; halo=0
        heroes.removeAll()
        foes = [Foe(travel:68,life:18,maximum:18,kind:0)]
        outcome = .playing
    }
    func at(_ distance: Double) -> CampaignPoint {
        var left = max(0, distance)
        for (a,b) in zip(route, route.dropFirst()) {
            let width = a.distance(b)
            if left <= width {
                let u = left / max(1,width)
                return .init(a.x + (b.x-a.x)*u, a.y + (b.y-a.y)*u)
            }
            left -= width
        }
        return route.last ?? .init(905,204)
    }
    func recruit() {
        if var hero = heroes[selected] {
            let cost = hero.rank * 18
            guard hero.rank < 3, essence >= cost else { return }
            essence -= cost; hero.rank += 1; heroes[selected] = hero; sound.cue(640,0.10,0.18,1)
        } else if essence >= 30 {
            heroes[selected] = Hero(role:role); essence -= 30; sound.cue([330,440,550][role],0.09,0.16,1)
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else {
            if input.pressed.contains(.action) { reset(outcome == .won ? level % 3 + 1 : level) }
            return
        }
        let keys = input.pressed
        if keys.contains(.left) { selected = (selected + pads.count - 1) % pads.count }
        if keys.contains(.right) { selected = (selected + 1) % pads.count }
        if keys.contains(.alt) { role = (role + 1) % 3 }
        if keys.contains(.click) {
            if input.y >= 444 && input.y < 497 && input.x >= 24 && input.x < 414 {
                role = Int((input.x-24)/130)
            } else if let slot = pads.firstIndex(where: { $0.distance(.init(input.x,input.y)) < 39 }) {
                selected = slot; recruit()
            }
        }
        if keys.contains(.action) { recruit() }
        prayer = max(0,prayer-1); halo=max(0,halo-1)
        if (keys.contains(.up) || keys.contains(.secondary)) && prayer == 0 && !foes.isEmpty {
            for i in foes.indices { foes[i].life -= 10; foes[i].chilled = 210 }
            prayer=900; halo=40; sound.cue(210,0.23,0.20,2)
        }
        spawn -= 1
        if remaining > 0 && spawn <= 0 {
            let kind = (serial + wave + level) % 4
            let life = 13 + wave * 4 + level * 2 + (kind == 3 ? 18 : 0)
            foes.append(.init(life:life,maximum:life,kind:kind))
            serial += 1; remaining -= 1; spawn = max(70,155 - level * 9 - wave * 5)
        }
        for slot in pads.indices {
            guard var hero = heroes[slot] else { continue }
            hero.recovery -= 1; hero.flash = max(0,hero.flash-1)
            let range = [115.0,218,161][hero.role] + Double(hero.rank * 7)
            if hero.recovery <= 0, let enemy = foes.indices.filter({
                foes[$0].life > 0 && pads[slot].distance(at(foes[$0].travel)) <= range
            }).max(by:{ foes[$0].travel < foes[$1].travel }) {
                hero.aim = at(foes[enemy].travel); hero.flash=18
                sound.cue([164.0,460,718][hero.role],0.05,0.075,hero.role)
                switch hero.role {
                case 0:
                    for j in foes.indices where abs(foes[j].travel-foes[enemy].travel)<48 { foes[j].life -= 4+hero.rank*3 }
                    hero.recovery=66
                case 1:
                    foes[enemy].life -= 3+hero.rank*2; foes[enemy].wound=96; hero.recovery=67
                default:
                    foes[enemy].life -= 4+hero.rank*2; foes[enemy].chilled=160; hero.recovery=85
                }
            }
            heroes[slot]=hero
        }
        let end = length
        for i in foes.indices.reversed() {
            if foes[i].wound > 0 {
                if foes[i].wound % 32 == 0 { foes[i].life -= 1 }
                foes[i].wound -= 1
            }
            if foes[i].life <= 0 { foes.remove(at:i); kills += 1; essence += 8; continue }
            let pace = [0.65,0.83,1.06,0.54][foes[i].kind]
            foes[i].travel += pace * (foes[i].chilled > 0 ? 0.5 : 1)
            foes[i].chilled = max(0,foes[i].chilled-1)
            if foes[i].travel >= end { foes.remove(at:i); seal-=1 }
        }
        if seal <= 0 { outcome = .lost }
        else if remaining == 0 && foes.isEmpty {
            if wave == 3 { outcome = .won }
            else { wave += 1; remaining = 4 + wave + level; spawn=280; essence += 23 }
        }
    }
    func draw(_ c: Canvas) {
        let colors: [UInt32] = [0xfca26b,0xb5dd8a,0x8be8fa]
        c.rect(0,0,960,540,0x182139)
        for i in 0..<18 {
            let x = Double(i*59); let y = Double(76+(i*71)%286)
            CampaignArt.polygon(c,[.init(x-31,y+35),.init(x-7,y-25),.init(x+13,y-43),.init(x+29,y+35)],0x28304b)
            c.line(x-7,y-25,x-4,y+22,2,0x414461)
        }
        for (a,b) in zip(route,route.dropFirst()) { c.line(a.x,a.y,b.x,b.y,44,0x42405c); c.line(a.x,a.y,b.x,b.y,31,0x675875) }
        if let end = route.last {
            CampaignArt.polygon(c,[.init(end.x,end.y-47),.init(end.x+16,end.y-14),.init(end.x,end.y+8),.init(end.x-16,end.y-14)],0xe9c1f4)
        }
        for (i,p) in pads.enumerated() {
            c.circle(p.x,p.y,26,i == selected ? 0xeabb7b : 0x625c77)
            c.circle(p.x,p.y,22,0x30384a)
            guard let h = heroes[i] else { c.line(p.x-6,p.y,p.x+6,p.y,2,0xaca2b0); c.line(p.x,p.y-6,p.x,p.y+6,2,0xaca2b0); continue }
            let tint=colors[h.role]
            CampaignArt.polygon(c,[.init(p.x-14,p.y+12),.init(p.x-7,p.y-12),.init(p.x+6,p.y-14),.init(p.x+16,p.y+12)],tint)
            c.circle(p.x,p.y-15,7,0xffdeb5)
            if h.role == 0 { c.line(p.x+8,p.y+1,p.x+19,p.y-22,4,0xeae9e7) }
            if h.role == 1 { c.line(p.x+9,p.y-16,p.x+18,p.y-4,2,tint); c.line(p.x+18,p.y-4,p.x+9,p.y+10,2,tint) }
            if h.role == 2 { c.line(p.x+12,p.y+10,p.x+16,p.y-22,3,0xe9cdab); c.circle(p.x+16,p.y-24,5,tint) }
            for n in 0..<h.rank { c.circle(p.x-6+Double(n*6),p.y+18,2,tint) }
            if h.flash>0 { c.line(p.x,p.y-9,h.aim.x,h.aim.y,3,tint,Double(h.flash)/18) }
        }
        for f in foes {
            let p=at(f.travel), radius=f.kind == 3 ? 15.0 : 10.0
            c.circle(p.x,p.y,radius,f.chilled>0 ? 0x659dc0 : 0x69375b)
            c.line(p.x-radius,p.y-10,p.x-4,p.y-3,4,0xe2adbd)
            c.line(p.x+radius,p.y-10,p.x+4,p.y-3,4,0xe2adbd)
            c.rect(p.x-5,p.y,3,3,0xffeab7); c.rect(p.x+2,p.y,3,3,0xffeab7)
            CampaignArt.meter(c,x:p.x-12,y:p.y-21,width:24,value:Double(f.life)/Double(f.maximum),color:0xe8a687)
        }
        if halo>0 { c.rect(0,60,960,350,0x87deff,Double(halo)/300) }
        c.rect(0,0,960,62,0x151b2c); c.text("防御之旅",24,12,25,0xffedc1)
        c.text(["裂谷营地","白石回廊","余烬之阶"][level-1],175,19,15,0xc1bfd0)
        c.text("波次  \(wave)/3       灵力  \(essence)       封印  \(max(0,seal))",521,18,17,0xf5dbc1)
        c.rect(0,423,960,117,0x151b2c)
        for j in 0..<3 {
            let x=24+Double(j*130)
            c.rect(x,445,121,43,j == role ? 0x4e4957 : 0x293145)
            c.rect(x,445,4,43,colors[j]); c.text(["剑士 · 顺劈","游侠 · 流血","冰法 · 迟缓"][j],x+10,457,15,colors[j])
        }
        c.text("雇佣 30   强化 18 / 36",439,445,16,0xffe1b3)
        c.text(prayer==0 ? "↑  冰封祷言已就绪" : "祷言恢复中  \(1+prayer/120)s",700,445,16,0x9bd4ea)
        c.text("点击职业与符阵部署，再点强化   ·   ← → 选阵   行动键部署   副键换职业",25,502,15,0xbbbfcd)
        CampaignArt.screen(c,outcome,"封印守住了","封印破碎")
    }
}
