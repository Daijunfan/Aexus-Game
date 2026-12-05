import Foundation
import OldGamesArcadeCore

enum P19D {
    static let games: [Cartridge] = [
        Cartridge("pack19-13", "披萨大亨", "Pizza Tycoon", "经营模拟",
                  "观察街区口味与报价，点击原料采购、改配方、调价，再开门营业。方向键选格，行动键确认。收市后可按 R 键重新开店。",
                  make: { PizzaShop($0) }, demo: { t in
            let keys: [Int: Button] = [2:.action, 10:.right, 14:.action, 24:.right, 28:.action,
                                         38:.down, 48:.action, 60:.down, 72:.action]
            return InputFrame(pressed: keys[t].map { [$0] } ?? [])
        }),
        Cartridge("pack19-14", "水族箱", "Insaniquarium", "经营模拟",
                  "点水面投食、点金币收钱、连续点外星怪驱逐。底栏购买鱼苗、强化饲料、剑鱼和蛋片。方向键移动光标，行动键点击，副键跳到商店。",
                  make: { CoinTank($0) }, demo: { t in
            InputFrame(pressed: [2,42,80].contains(t) ? [.click] : [],
                       x: t < 40 ? 270 : (t < 70 ? 360 : 106), y: t < 70 ? 205 : 481)
        }),
        Cartridge("pack19-15", "机场调度", "Flight Control", "经营模拟",
                  "按住飞机拖画航线到相同标记的进场圈，引导飞机依次着陆。也可点选后逐点追加。方向键移动准星，行动键点选或按住绘线，副键清线。相撞即停航。",
                  make: { TowerMap($0) }, demo: { t in
            if t == 2 { return InputFrame(held:[.click],pressed:[.click],x:102,y:155) }
            if (3...76).contains(t) {
                let f=Double(t-2)/74
                return InputFrame(held:[.click],x:102+f*235,y:155+f*15)
            }
            return InputFrame()
        })
    ]
}

private final class PizzaShop: ArcadeGame, ArcadeAudioSource {
    private var notes: [ArcadeTone] = []
    func drainAudioEvents() -> [ArcadeTone] {
        defer { notes.removeAll(keepingCapacity: true) }
        return notes
    }
    private func tone(_ hz: Double, _ voice: Int = 0) {
        if notes.count < 8 { notes.append(ArcadeTone(hz, 0.09, 0.16, voice)) }
    }

    let level: Int
    var outcome = Outcome.playing
    var score: Int { max(0, cash - 42) + served * 2 }
    var day = 0, cash = 42, served = 0, cell = 0, price = 9
    var stock = [4, 3, 3], recipe = [1, 1, 0]
    var log = "午市前备料。查看今日客人爱吃什么，再决定进货量。"
    let colors: [UInt32] = [0xe8b753, 0xa94739, 0x507e49]
    let names = ["奶酪", "香肠", "罗勒"]
    let markets = ["大学街", "老剧院", "港口夜市"]
    let profiles = [[1,2,0], [2,0,2], [1,1,1], [2,1,0], [1,0,2], [2,2,1]]
    let groups = ["校队散场","花园集市","家庭午餐","芝士节","露天音乐会","周末球赛"]
    init(_ l: Int) { level = min(3,max(1,l)) }
    var market: Int { (day + (level-1)*2) % profiles.count }
    var quote: [Int] { [3+(day+level)%2, 4+(day*2+level)%3, 2+(day/2+level)%3] }
    var goal: Int { 68+level*16 }
    var stateKey: String { "\(day):\(cash):\(stock):\(recipe):\(price):\(served):\(outcome.rawValue)" }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) || i.pressed.contains(.click) {
                day=0; cash=42; served=0; stock=[4,3,3]; recipe=[1,1,0]; price=9; cell=0
                outcome = .playing; log="新店开张，原料已上架。"
            }
            return
        }
        if i.pressed.contains(.left) { cell=(cell/3)*3+(cell+2)%3 }
        if i.pressed.contains(.right) { cell=(cell/3)*3+(cell+1)%3 }
        if i.pressed.contains(.up) { cell=(cell+6)%9 }
        if i.pressed.contains(.down) { cell=(cell+3)%9 }
        if i.pressed.contains(.click), i.x >= 445, i.x < 925, i.y >= 189, i.y < 405 {
            cell=Int((i.y-189)/72)*3+Int((i.x-445)/160)
            use()
        } else if i.pressed.contains(.action) { use() }
    }
    func use() {
        switch cell {
        case 0...2:
            let cost=quote[cell]
            guard cash>=cost else { log="现金不足，试试用现有库存营业。"; return }
            guard stock[cell]<60 else { log="货架已经满了。"; return }
            cash-=cost; stock[cell]+=3; tone(240+Double(cell)*62, 1)
            log="收到三份\(names[cell])，支出 $\(cost)。"
        case 3...5:
            let k=cell-3
            recipe[k]=(recipe[k]+1)%3; tone(390+Double(recipe[k])*75)
            log="每张饼的\(names[k])调整为 \(recipe[k]) 份。"
        case 6: price=max(4,price-1)
        case 7: price=min(18,price+1)
        default: service()
        }
    }
    func service() {
        let desired=profiles[market]
        let mismatch=(0..<3).reduce(0) { $0+abs(recipe[$1]-desired[$1]) }
        let willing=10+desired.reduce(0,+)+(market%2)
        let demand=max(0, 8 + (day%3) - mismatch*2 - max(0,price-willing)*2)
        var possible = recipe.reduce(0,+)>0 ? demand : 0
        for k in recipe.indices where recipe[k]>0 { possible=min(possible,stock[k]/recipe[k]) }
        for k in stock.indices { stock[k]-=possible*recipe[k] }
        let fee=4+level*2, net=possible*(price-2)-fee
        cash+=net; served+=possible; day+=1; tone(net>0 ? 740 : 174, 2)
        log="售出 \(possible) 张 / \(demand) 人想买 · 扣饼底与租金后 \(net >= 0 ? "+" : "")$\(net)"
        if cash<0 {outcome = .lost}
        else if day>=6 {outcome = cash>=goal ? .won : .lost}
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xf4e8cd)
        for n in 0..<24 {
            let x=Double(n)*40
            c.rect(x,0,40,39,n%2==0 ? 0xab4035 : 0xffe6b8)
            c.circle(x+20,38,20,n%2==0 ? 0xab4035 : 0xffe6b8)
        }
        c.text("FORNO   /   \(markets[level-1])",34,67,28,0x52362e)
        c.text("第 \(min(6,day+1))/6 天     现金 $\(cash)     目标 $\(goal)",448,69,22,0x52362e)
        c.rect(28,121,388,296,0xd7bb91)
        c.circle(225,270,135,0xf8ebcf); c.circle(225,270,119,0xb57541)
        c.circle(225,270,109,0xc45439); c.circle(225,270,101,recipe[0]>0 ? 0xeab44e : 0xc75e41)
        for k in 0..<3 {
            for j in 0..<(recipe[k]*6) {
                let a=Double(j)*2.399+Double(k)*0.88
                let r=24+Double((j*23+k*11)%68), x=225+cos(a)*r, y=270+sin(a)*r
                if k==0 {c.line(x-7,y+3,x+7,y-2,4,0xffdf90)}
                if k==1 {c.circle(x,y,10,0xa33e32); c.circle(x-3,y-2,2,0xe88b68)}
                if k==2 {c.line(x-5,y+4,x+5,y-4,7,0x438258)}
            }
        }
        c.text(groups[market],446,119,23,0x9e3c31)
        c.text("偏爱  "+(0..<3).map { "\(names[$0])×\(profiles[market][$0])" }.joined(separator:"   "),446,152,17,0x52362e)
        let labels = (0..<3).map{"进 \(names[$0]) +3"} +
            (0..<3).map{"配方 · \(names[$0])"} + ["降价 −1","涨价 +1","开门营业"]
        for k in labels.indices {
            let x=445+Double(k%3)*160, y=189+Double(k/3)*72
            c.rect(x,y,152,66,cell==k ? 0xaa4736 : 0xb9a587)
            c.rect(x+3,y+3,146,60,k==8 ? 0x376959 : 0xfff1d4)
            c.text(labels[k],x+10,y+8,18,k==8 ? 0xffffff : 0x51382c)
            let sub: String
            if k<3 {sub="$\(quote[k])  /  库存 \(stock[k])"}
            else if k<6 {sub="每张 \(recipe[k-3]) 份"}
            else {sub=k==8 ? "售卖 · 结账" : "标价 $\(price)"}
            c.text(sub,x+10,y+36,14,k==8 ? 0xd9f2d5 : 0x775948)
        }
        c.rect(0,437,960,103,0x343f36)
        c.text(log,32,454,20,0xffedcb)
        let line = outcome == .playing ? "每批进货三份。每张饼底成本 $2，每日租金 $\(4+level*2)。" :
            (outcome == .won ? "盈利达标！按 R 键重新开店。" : "小店结业。按 R 键再试一周。")
        c.text(line,32,493,18,0xe3bc82)
    }
}
