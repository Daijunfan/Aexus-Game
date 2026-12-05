import Foundation
import OldGamesArcadeCore

final class MinuteQuest: ArcadeGame, ArcadeAudioSource {
    private var chimes = CampaignChimes()
    func drainAudioEvents() -> [ArcadeTone] { chimes.take() }

    private struct Place {
        var name: String, x: Double, y: Double, power: Int
        var town = false, boss = false
    }
    private let level: Int
    private var map = [Place]()
    private var roads = [(Int,Int)]()
    private var at = 0, to = 0, travel = 0, delay = 0
    private var remaining = 3600, rank = 1, experience = 0, gold = 4
    private var health = 16, weapon = 0, rewinds = 0, elapsed = 0
    private var enemy = 0, enemyMax = 0, blow = 0, hurt = 0, rush = 0, victories = 0
    private var note = "向东历练，三十秒内攻入魔王城"
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    var stateKey: String { "\(at)/\(to)/\(travel) \(rank) \(gold) \(health) \(enemy) \(rewinds) \(weapon)" }
    private var fullHealth: Int { 13 + rank * 3 }
    private var cost: Int { 4 + 3 * rewinds }
    init(_ selected: Int) { level = min(3,max(1,selected)); reset() }
    private func reset() {
        let north = level == 3 ? 167.0 : 189.0
        map = [Place(name:"晨风村",x:90,y:292,power:0,town:true),
               Place(name:"软泥丘",x:236,y:292,power:1), Place(name:"岔路口",x:378,y:292,power:0),
               Place(name:"狼牙林",x:378,y:north,power:2 + level),
               Place(name:"银钟村",x:524,y:292,power:0,town:true), Place(name:"古战场",x:524,y:398,power:3+level),
               Place(name:"黑石关",x:674,y:292,power:3+level), Place(name:"魔王城",x:674,y:160,power:6+level*2,boss:true)]
        roads = [(0,1),(1,2),(2,3),(2,4),(4,5),(4,6),(6,7)]
        if level == 1 { roads.append((3,7)) }
        if level == 2 { roads.append((5,6)) }
        if level == 3 { map[2].power = 2; map[6].y = 360; map[6].power = 7 }
        chimes = CampaignChimes(); at = 0; to = 0; travel = 0; delay = 0; remaining = 3600; rank = 1; experience = 0
        gold = 4; health = 16; weapon = 0; rewinds = 0; elapsed = 0; enemy = 0; enemyMax = 0
        blow = 0; hurt = 0; rush = 0; victories = 0; score = 0; outcome = .playing
        note = "向东历练，三十秒内攻入魔王城"
    }
    private var heroPoint: (Double, Double) {
        let blend = travel > 0 ? Double(42-travel)/42 : 0
        return (map[at].x + (map[to].x - map[at].x)*blend,map[at].y + (map[to].y - map[at].y)*blend)
    }
    private func arrive() {
        at = to; delay = 10
        let place = map[at]
        if place.power > 0 {
            enemyMax = place.boss ? 30 + level * 12 : 3 + place.power * 3
            chimes.emit(place.boss ? 110 : 196,0.13,2); enemy = enemyMax; blow = 10; hurt = place.boss ? 54 : 77
            note = place.boss ? "魔王现身！冲锋打断消耗生命" : "遭遇敌人！主键可用体力冲锋"
        } else {
            note = place.town ? "主键整备 · 副键向女神回溯时间" : "北行狩猎，东行可达银钟村"
        }
    }
    private func battleWon() {
        let value = map[at].power
        chimes.emit(880,0.12,0); victories += 1; experience += value + 1; gold += 2 + value; score += 10 * value
        note = "胜利！金币 +\(2+value)"
        while experience >= rank * 3 {
            experience -= rank * 3; rank += 1; health = fullHealth; note = "英雄升至 Lv.\(rank)，体力全满！"
        }
        if map[at].boss { score += 100 + remaining/12; outcome = .won }
        delay = 14
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else {
            if input.pressed.contains(.action) { reset() }; return
        }
        elapsed = (elapsed + 1) % 720_000
        remaining -= 1
        if remaining <= 600 && remaining % 120 == 0 { chimes.emit(739.99,0.065,0) }
        if remaining <= 0 { outcome = .lost; note = "毁灭咒文发动"; return }
        rush = max(0,rush-1)
        if travel > 0 {
            travel -= 1
            if travel == 0 { arrive() }
            return
        }
        if enemy > 0 {
            blow -= 1; hurt -= 1
            if input.pressed.contains(.action) && health > 3 && rush == 0 {
                chimes.emit(330,0.07,3); health -= 2; enemy = max(0,enemy - 3 - rank - weapon)
                rush = 44; hurt += 12
            }
            if blow <= 0 {
                blow = 34; enemy = max(0,enemy - 2 - rank - weapon * 2)
            }
            if enemy == 0 { battleWon(); return }
            if hurt <= 0 {
                health = max(0,health - max(1,map[at].power - rank/2)); hurt = 70
                if health == 0 { outcome = .lost; note = "英雄力竭" }
            }
            return
        }
        delay = max(0,delay-1)
        if map[at].town {
            if input.pressed.contains(.alt) {
                if gold >= cost {
                    chimes.emit(1046.5,0.24,1); gold -= cost; rewinds += 1; remaining = 3600; note = "时之女神让钟倒转了三十秒"
                } else { note = "回溯需要 \(cost) 金币" }
                return
            }
            if input.pressed.contains(.action) {
                if health < fullHealth && gold >= 2 { gold -= 2; health = fullHealth; note = "旅店休息，体力全满" }
                else if weapon < 3 && gold >= 6 + weapon*4 {
                    gold -= 6 + weapon*4; weapon += 1; note = "铁匠已强化武器"
                } else { note = weapon == 3 ? "武器已达最高级" : "买剑需要 \(6+weapon*4) 金币" }
                return
            }
        }
        guard delay == 0 else { return }
        let keys = input.pressed.union(input.held)
        let x = Double((keys.contains(.right) ? 1 : 0) - (keys.contains(.left) ? 1 : 0))
        let y = Double((keys.contains(.down) ? 1 : 0) - (keys.contains(.up) ? 1 : 0))
        var best = 0.52, target = at
        for edge in roads {
            let other = edge.0 == at ? edge.1 : (edge.1 == at ? edge.0 : at)
            guard other != at else { continue }
            let dx = map[other].x-map[at].x, dy = map[other].y-map[at].y
            let alignment = (dx*x + dy*y)/max(1,hypot(dx,dy))
            if alignment > best { best = alignment; target = other }
        }
        if target != at { to = target; travel = 42 }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x272036)
        c.text("小小英雄",26,15,27,0xffdc76)
        c.text("HALF-MINUTE HERO",27,53,13,0xddb8b9)
        let seconds = Double(max(0,remaining))/120
        c.text(String(format:"%05.2f",seconds),563,8,44,seconds > 8 ? 0xffdc76 : 0xff826e)
        c.text("毁灭倒计时",754,32,18,0xf7c8a9)
        CampaignArt.meter(c,27,81,904,Double(remaining)/3600,seconds > 8 ? 0xe2ae55 : 0xef6358)
        c.rect(25,108,712,336,0x55434b); c.rect(29,112,704,328,0xddd09a)
        for i in 0..<90 {
            let x = 33 + Double((i*89)%690), y = 116 + Double((i*61)%312)
            if i%6 == 0 { CampaignArt.sprite(c,x,y+8,1.3,CampaignArt.pine,[0x9a9e6c,0xb0b17d,0x928d69]) }
            else { c.line(x,y,x+5,y,1,0xbdb582) }
        }
        for edge in roads {
            let a = map[edge.0], b = map[edge.1]
            c.line(a.x,a.y,b.x,b.y,10,0xb59a72); c.line(a.x,a.y,b.x,b.y,4,0xf8df9b)
        }
        for (i,p) in map.enumerated() {
            c.circle(p.x,p.y,14,p.boss ? 0x783c51 : 0xb59260)
            if p.town {
                c.rect(p.x-11,p.y-12,22,17,0xeee1b5); c.rect(p.x-14,p.y-17,28,7,0xbc5f49)
                c.rect(p.x-3,p.y-4,6,9,0x754a43)
            } else if p.boss {
                c.rect(p.x-17,p.y-20,34,25,0x5b465e)
                for j in 0..<3 { c.rect(p.x-17+Double(j)*13,p.y-27,8,12,0x5b465e) }
                c.rect(p.x-4,p.y-5,8,10,0x352b44)
            } else { c.circle(p.x,p.y,7,i == 2 ? 0xeedcaa : 0xa26c54) }
            c.text(p.name,p.x-21,p.y+18,13,0x4c3f45)
        }
        let pos = heroPoint, bounce = travel > 0 ? Double((travel/5)%2)*2 : 0
        CampaignArt.sprite(c,pos.0,pos.1-6-bounce,2.5,CampaignArt.sword,[0xd68637,0xffdd75,0xf6b89d,0xffffff,0x326da4,0x4d3f52])
        c.text("第 \(level) 王国",766,115,22,0xf8d78b)
        c.text("英雄   Lv. \(rank)",766,166,18,0xede0ba)
        c.text("HP   \(health) / \(fullHealth)",766,202,16,0xe3bdad)
        CampaignArt.meter(c,766,226,154,Double(health)/Double(fullHealth),0xed9977)
        c.text("金币   \(gold)",766,258,19,0xffd870)
        c.text("剑阶   \(weapon)",766,294,16,0xd5cbd9)
        c.text("回溯祭金   \(cost)",766,333,16,0xadd7d0)
        c.text("击破   \(victories)",766,375,16,0xdac0ac)
        if enemy > 0 {
            c.rect(115,332,527,91,0x312b41); c.rect(119,336,519,83,0x584258)
            let reach = rush > 24 || blow > 24 ? 22.0 : 0.0
            CampaignArt.sprite(c,234+reach,406,4,CampaignArt.sword,[0xce8646,0xffde77,0xffcaac,0xf7fff0,0x548dc0,0x312d48])
            CampaignArt.sprite(c,491,407,4,map[at].boss ? CampaignArt.lord : CampaignArt.beast,[0x813c50,0xbb7796,0xf7db69,0x312e43,0x473046])
            CampaignArt.meter(c,453,346,75,Double(enemy)/Double(max(1,enemyMax)),0xf5a47a)
        }
        c.text(note,30,472,20,0xffe9c0)
        CampaignArt.ending(c,outcome,"三十秒拯救世界！",remaining == 0 ? "毁灭咒文发动" : "勇者力尽")
    }
}
