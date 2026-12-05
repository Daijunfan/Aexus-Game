import Foundation
import OldGamesArcadeCore

private struct YenDrop {
    let x,y:Double
    let value:Int
}

// The district exit and storefront share the same street as combat.
private final class RiverDistrict: Brawler {
    private var coins:[YenDrop] = []
    private var wallet = 2
    private var technique = 0
    private var meals = 0
    private var rep = 0
    private var gate = false
    private var moveNumber = 0
    private var tip = ""
    private var tipTime = 0
    private let shopX = 172.0
    init(_ level:Int) { super.init(level,style:13) }
    override var detail:String {
        if tipTime>0 { return tip }
        return "钱包 ¥\(wallet)    拳谱 \(technique)/3    声望 \(rep)    \(enemies.isEmpty ? "前往右侧校门，按副键通行" : "下路进餐 / 上路道馆学招")"
    }
    override var ruleKey:String { "\(wallet),\(rep),\(technique),\(meals),\(coins.count),\(gate),\(moveNumber)" }
    override var routeOpen:Bool { gate }
    override func onDefeat(_ foe:StreetFoe) {
        rep += 1
        coins.append(YenDrop(x:foe.x,y:foe.y,value:foe.boss ? 8 : 3))
    }
    override func passive(_ i:InputFrame) {
        tipTime = max(0,tipTime-1)
        let picked = coins.filter { abs($0.x-x)<35 && abs($0.y-y)<30 }
        for drop in picked { wallet += drop.value }
        coins.removeAll { abs($0.x-x)<35 && abs($0.y-y)<30 }
        if !enemies.isEmpty { gate = false }
        if enemies.isEmpty && wave == 3 { gate = true }
    }
    override func special(_ i:InputFrame) {
        if enemies.isEmpty && x>780 {
            gate = true; coins = []; x = 144
            return
        }
        if abs(x-shopX)<80 {
            if y>365 {
                if wallet>=2 && hp<maxHP {
                    wallet -= 2; meals += 1; hp = min(maxHP,hp+36); tip = "拉面补给    体力 +36"
                } else { tip = "拉面 ¥2    满体力时无需补给" }
            } else if wallet>=4 && technique<3 {
                wallet -= 4; technique += 1; tip = "习得拳谱    连拳段数与追击距离提升"
            } else { tip = technique>=3 ? "拳谱修满" : "道馆拳谱 ¥4    击破对手后走近硬币" }
            tone(405+Double(technique*80),0.095,0.18,2)
            tipTime = 95
        } else {
            x += facing*20
            cooldown = 39
            melee(8+technique*3,reach:84,width:24,push:21)
        }
    }
    override func strike(_ i:InputFrame) {
        moveNumber = (moveNumber+1) % (2+technique)
        let finisher = moveNumber == 0
        cooldown = finisher ? 31 : max(11,22-technique*3)
        melee(finisher ? 13+technique*4 : 7+technique*2,reach:finisher ? 77 : 58,width:30,push:finisher ? 22 : 3)
    }
    override func extraDraw(_ c:Canvas) {
        c.rect(85,211,165,40,0x713e45); c.text("拳谱  ¥4   /   拉面  ¥2",95,222,14,0xffe5a2)
        c.line(146,299,196,299,3,0xffd37c); c.line(146,407,196,407,3,0xffd37c)
        if enemies.isEmpty {
            c.rect(802,275,101,31,0x433e47); c.text("校 门   →",816,280,16,0xffdc86)
        }
        for coin in coins {
            c.circle(coin.x,coin.y-5,9,0x7d593c); c.circle(coin.x,coin.y-7,8,0xffdc70)
            c.rect(coin.x-2,coin.y-9,4,4,0xb17b43)
        }
    }
}

private struct Plasma {
    var x,y:Double
    let side:Double
    var ttl:Int
}

private final class ColonyEscape: Brawler {
    private var heat = 0
    private var locked = false
    private var boost = 0
    private var airChain = 0
    override var heroLift:Double { boost>0 ? sin(min(1,Double(boost)/50)*Double.pi)*49+9 : 0 }
    private var perches = 0
    private var bolts:[Plasma] = []
    private var vent = 0
    init(_ level:Int) { super.init(level,style:14) }
    override var detail:String {
        "肩炮热量 \(heat)/100    \(locked ? "散热中" : "肩炮就绪")    空连 \(airChain)    按副键跃起，再按主键斩落"
    }
    override var ruleKey:String {
        "\(heat),\(locked),\(boost),\(perches),\(airChain)|"+bolts.map{"\(Int($0.x)),\(Int($0.y))"}.joined(separator:"/")
    }
    override func special(_ i:InputFrame) {
        guard boost==0 && vent==0 else { return }
        boost = 50; airChain = 0; perches += 1; invuln = max(invuln,45); cooldown = 0
    }
    override func strike(_ i:InputFrame) {
        if boost > 0 {
            cooldown = 12
            let landed = melee(12 + min(3,airChain)*3,reach:94,width:43,push:4)
            airChain += landed
            if landed>0 { boost = min(53,boost+11); score += landed*8 }
            return
        }
        if locked || i.held.contains(.down) {
            cooldown = 22; melee(10,reach:63,width:27,push:10)
            return
        }
        heat = min(100,heat+26)
        if heat==100 { locked = true }
        cooldown = 15
        tone(635,0.075,0.16,1)
        bolts.append(Plasma(x:x+facing*20,y:y,side:facing,ttl:78))
    }
    override func passive(_ i:InputFrame) {
        if boost>0 {
            boost -= 1
            if boost==0 { vent = 28; melee(9,reach:77,width:55,push:21) }
        } else { vent = max(0,vent-1) }
        if tick%3==0 { heat = max(0,heat-(boost>0 ? 3 : 1)) }
        if heat<=12 { locked = false }
        for n in bolts.indices {
            bolts[n].ttl -= 1; bolts[n].x += bolts[n].side*8.7
            let bolt=bolts[n]
            if let foe=enemies.first(where:{$0.hp>0 && abs($0.x-bolt.x)<18 && abs($0.y-bolt.y)<23}) {
                foe.hp -= 13; foe.stun = max(foe.stun,9); bolts[n].ttl = 0
                flashes.append(StreetFlash(x:foe.x,y:foe.y-42,life:12,side:bolt.side))
            }
        }
        bolts.removeAll { $0.ttl<=0 || $0.x<5 || $0.x>955 }
    }
    override func extraDraw(_ c:Canvas) {
        for bolt in bolts {
            c.line(bolt.x-17*bolt.side,bolt.y-51,bolt.x,bolt.y-51,6,0x7feac8)
            c.circle(bolt.x,bolt.y-51,3,0xe8ffae)
        }

        c.rect(694,92,109,8,0x1c3038); c.rect(696,94,Double(heat),4,locked ? 0xff734f : 0x9df282)
    }
}

private final class CastleRaid: Brawler {
    private var xp=0, rank=1, mana=50, juggle=0, flight=0, spell=0, landing=0
    override var heroLift:Double { flight>0 ? sin(min(1,Double(flight)/47)*Double.pi)*42+6 : 0 }
    private var sparks:[StreetFlash] = []
    init(_ level:Int) { super.init(level,style:15) }
    override var detail:String {
        "魔骑士 \(rank)级    经验 \(xp)/\(rank*18)    法力 \(mana)/60    空连 \(juggle)    上＋主键挑空"
    }
    override var ruleKey:String { "\(xp),\(rank),\(mana),\(juggle),\(flight),\(spell),\(landing)" }
    private func earn(_ value:Int) {
        xp += value
        if xp>=rank*18 && rank<6 { xp -= rank*18; rank += 1; mana = 60; hp = min(maxHP,hp+8) }
    }
    override func onDefeat(_ foe:StreetFoe) { earn(foe.boss ? 15 : 6) }
    override func special(_ i:InputFrame) {
        guard mana>=18 && spell==0 else { return }
        tone(164+Double(rank*47),0.16,0.21,2)
        mana -= 18; spell = 27; invuln = max(invuln,13)
        let reach = 105+Double(rank*23)
        for foe in enemies where foe.hp>0 {
            let dx=(foe.x-x)*facing
            if dx >= -18 && dx<=reach && abs(foe.y-y)<32+Double(rank*6) {
                foe.hp -= 9+rank*4; foe.stun = max(foe.stun,23); earn(2)
                sparks.append(StreetFlash(x:foe.x,y:foe.y-51,life:25,side:facing))
            }
        }
    }
    override func strike(_ i:InputFrame) {
        let launching = i.held.contains(.up) && flight==0 && landing==0
        if launching {
            flight=43; invuln=max(27,invuln); juggle=0
        }
        if flight==0 {
            cooldown=22
            let hits=melee(7+rank,reach:63,width:30,push:7)
            earn(hits*2); mana=min(60,mana+hits*2)
            return
        }
        cooldown=12
        for foe in enemies where foe.hp>0 {
            let dx=(foe.x-x)*facing
            guard dx >= -15 && dx<83 && abs(foe.y-y)<42 else { continue }
            if !launching && (foe.altitude<3 || abs(foe.altitude-heroLift)>42) { continue }
            foe.hp -= launching ? 4+rank : 6+rank
            foe.windup=0
            foe.x=min(918,max(42,foe.x+2*facing))
            foe.altitude=max(2,foe.altitude)
            foe.verticalSpeed=launching ? 4.1 : min(2.6,max(1.1,(59-foe.altitude)*0.09))
            juggle+=1; invuln=max(invuln,11)
            if !launching { flight=min(42,flight+5) }
            mana=min(60,mana+2); earn(launching ? 2 : 4)
            sparks.append(StreetFlash(x:foe.x,y:foe.y-foe.altitude-47,life:18,side:facing))
            tone(240+Double(min(juggle,9)*33),0.055,0.15,2)
        }
    }
    override func passive(_ i:InputFrame) {
        if flight>0 { flight-=1; if flight==0 { landing=30; juggle=0 } }
        else { landing=max(0,landing-1) }
        spell=max(0,spell-1)
        if tick%22==0 { mana=min(60,mana+1) }
        for k in sparks.indices { sparks[k].life-=1 }
        sparks.removeAll { $0.life<=0 }
    }
    override func extraDraw(_ c:Canvas) {
        if flight>0 { c.line(x+27*facing,y-heroLift-49,x+50*facing,y-heroLift-69,4,0xffebb8) }
        if spell>0 {
            let count=3+rank
            for k in 0..<count {
                let t=Double(k)/Double(count)
                let px=x+facing*(30+t*Double(80+rank*22)), py=y-6
                let h=sin(Double(spell)/27*Double.pi)*(30+26*t)
                c.line(px,py,px+facing*9,py-h,12,0xdd623b)
                c.line(px,py,px+facing*6,py-h*0.72,6,0xffd264)
            }
        }
        for f in sparks {
            let lift=Double(26-f.life)
            c.circle(f.x+sin(lift*0.3)*9,f.y-lift,3,0xffcb74)
        }
    }
}

let closingGames:[Cartridge] = [
    Cartridge("pack03-13","热血物语","River City Ransom","清版动作","方向键移动，主键连续出拳。敌人掉钱，走近拾取。左侧上路按副键学拳，左侧下路买拉面。清街后走到右边按副键进下一街区。",make:{RiverDistrict($0)},demo:{ t in
        InputFrame(held:t<57 ? [.right,.action] : [.action],pressed:t==79 ? [.alt] : [])
    }),
    Cartridge("pack03-14","异形对铁血战士","Alien vs. Predator","清版动作","主键发射肩炮，过热须冷却，下＋主键可使腕刃。副键跃起，连续主键空斩并为肩炮散热。",make:{ColonyEscape($0)},demo:{ t in
        InputFrame(held:t<40 ? [.right,.action] : [.action],pressed:t==73 ? [.alt] : [])
    }),
    Cartridge("pack03-15","城堡破坏者","Castle Crashers","清版动作","主键剑斩，上＋主键跃击后连打可滞空。命中积攒经验与法力，副键施放随等级扩展的火柱。",make:{CastleRaid($0)},demo:{ t in
        let held:Set<Button> = t<32 ? [.right] : (t<36 ? [.up,.action] : [.action])
        return InputFrame(held:held,pressed:t==84 ? [.alt] : [])
    })
]
