import Foundation
import OldGamesArcadeCore

private struct CPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

private func clickC(_ f: InputFrame, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Bool {
    f.pressed.contains(.click) && f.x >= x && f.x < x + w && f.y >= y && f.y < y + h
}

private func cDemo(_ tick: Int, _ events: [(Int, Double, Double)]) -> InputFrame {
    guard let e = events.first(where: { $0.0 == tick }) else { return InputFrame() }
    return InputFrame(held: [.click], pressed: [.click], x: e.1, y: e.2)
}

private func cBox(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                  _ name: String, _ fill: UInt32, _ ink: UInt32 = 0xfff5dc) {
    c.rect(x, y + 3, w, h, 0x17272a, 0.55)
    c.rect(x, y, w, h, fill)
    c.rect(x, y, w, 2, 0xffffff, 0.32)
    c.text(name, x + 8, y + (h - 16) / 2 - 2, 16, ink)
}

private func cEnd(_ c: Canvas, _ outcome: Outcome, _ detail: String) {
    guard outcome != .playing else { return }
    c.rect(200, 188, 560, 145, 0x14292e, 0.96)
    c.rect(200, 188, 560, 4, outcome == .won ? 0xe9ba63 : 0xd47b62)
    c.text(outcome == .won ? "目标达成" : "本次营业结束", 230, 209, 30, 0xffdf92)
    c.text(detail, 230, 260, 18, 0xfff2d9)
    c.text("可在游戏窗口中选择重新开始", 230, 297, 15, 0xb8d2ca)
}

private class DeskAudio: ArcadeAudioSource {
    private var events: [ArcadeTone] = []

    func cue(_ frequency: Double, _ duration: Double, _ voice: Int) {
        if events.count < 16 { events.append(ArcadeTone(frequency, duration, 0.15, voice)) }
    }

    func drainAudioEvents() -> [ArcadeTone] {
        let pending = events
        events.removeAll(keepingCapacity: true)
        return pending
    }
}

enum P19C {
    static let games: [Cartridge] = [
        Cartridge("pack19-09", "铁路大亨", "Railroad Tycoon", "经营模拟", "点路线中点铺轨；点运单发车，沿连通路网送货。周末付息，清债并达成交运目标。", make: { RailDesk($0) }, demo: {
            cDemo($0, [(5, 169, 203), (15, 359, 181), (32, 770, 180)])
        }),
        Cartridge("pack19-10", "运输大亨", "Transport Tycoon", "经营模拟", "先购驳船接通运河，再调整三线车队及班次；点推进经营一班，在限期内把订单运交终点。", make: { FreightDesk($0) }, demo: {
            cDemo($0, [(5, 367, 385), (18, 807, 474), (40, 807, 474), (60, 366, 426)])
        }),
        Cartridge("pack19-11", "柠檬水小摊", "Lemonade Stand", "经营模拟", "先看天气，再调杯数、甜度与售价。备料后开摊；进货当天付款，未卖完的果汁会变质。", make: { LemonDesk($0) }, demo: {
            cDemo($0, [(5, 862, 174), (14, 862, 222), (24, 807, 382)])
        }),
        Cartridge("pack19-12", "蛋糕工坊", "Cake Mania", "经营模拟", "选择模具，点空烤箱烘焙。金色灯亮后取出，点对应糖霜，再点顾客交付。副键丢弃手中蛋糕。", make: { CakeDesk($0) }, demo: {
            cDemo($0, [(3, 212, 307), (9, 152, 398), (99, 152, 398), (107, 478, 389), (117, 134, 155)])
        })
    ]
}

private final class RailDesk: DeskAudio, ArcadeGame {
    let level: Int
    let towns = [CPoint(83, 234), CPoint(255, 172), CPoint(463, 190), CPoint(262, 344), CPoint(547, 335), CPoint(144, 425)]
    let labels = ["松岭矿", "东岔", "海港", "木材厂", "铸造城", "河湾"]
    let links = [(0, 1, 15), (1, 2, 21), (1, 3, 18), (2, 4, 25), (3, 4, 27), (3, 5, 13), (0, 5, 26)]
    let orders = [(0, 2, "煤炭", 39), (3, 4, "木材", 34), (5, 2, "粮食", 52)]
    var built = Set<Int>()
    var route = [Int]()
    var currentOrder = 0
    var progress = 0
    var tick = 0
    var cash = 0
    var debt = 0
    var served: Set<Int> = []
    var delivered = 0
    var notice = "点虚线上的票签购买路段"
    var outcome = Outcome.playing
    var score: Int { delivered * 100 + cash - debt }
    var stateKey: String { "\(built.sorted())|\(route)|\(progress)|\(cash):\(debt):\(delivered):\(currentOrder):\(served.sorted())" }
    var target: Int { 3 + level }
    var deadline: Int { (19 - level * 2) * 480 }

    init(_ l: Int) { level = max(1, min(3, l)); super.init(); reset() }
    func reset() {
        built = []; route = []; progress = 0; tick = 0; currentOrder = 0
        served = []; delivered = 0; cash = 71 - 6 * level; debt = (level - 1) * 15
        outcome = .playing; notice = "点线路票签铺轨，再点右侧运单发车"
    }
    func path(_ a: Int, _ b: Int) -> [Int] {
        var queue = [[a]], seen: Set<Int> = [a], head = 0
        while head < queue.count {
            let partial = queue[head]
            head += 1
            guard let tail = partial.last else { continue }
            if tail == b { return partial }
            for i in built.sorted() {
                let (u, v, _) = links[i]
                guard u == tail || v == tail else { continue }
                let next = u == tail ? v : u
                if seen.insert(next).inserted { queue.append(partial + [next]) }
            }
        }
        return []
    }
    func midpoint(_ i: Int) -> CPoint {
        let edge = links[i], a = towns[edge.0], b = towns[edge.1]
        return CPoint((a.x + b.x) / 2, (a.y + b.y) / 2)
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        for i in links.indices {
            let p = midpoint(i), price = links[i].2
            if clickC(f, p.x - 22, p.y - 14, 44, 28) && !built.contains(i) {
                if cash >= price { cash -= price; built.insert(i); cue(180,0.065,2); notice = "已铺设轨道，可用于所有连通的运单" }
                else { notice = "资金不足；可向银行借款" }
            }
        }
        for i in orders.indices where clickC(f, 675, 158 + Double(i) * 56, 244, 48) {
            guard route.isEmpty else { notice = "机车正在途中"; break }
            let o = orders[i], p = path(o.0, o.1)
            if p.count >= 2 && cash >= 3 {
                route = p; progress = 0; currentOrder = i; cash -= 3; cue(640,0.15,1)
                notice = "\(o.2)专列已发车"
            } else { notice = "需要贯通两端站点并留有 3 元燃料费" }
        }
        if clickC(f, 675, 362, 112, 38) && debt < 100 { cash += 30; debt += 30; notice = "收到银行贷款 30" }
        if clickC(f, 800, 362, 118, 38) { let paid = min(30, min(debt, max(0, cash))); debt -= paid; cash -= paid }
        tick += 1
        if !route.isEmpty {
            progress += 1
            if progress >= (route.count - 1) * (105 + level * 15) {
                cash += orders[currentOrder].3; delivered += 1; served.insert(currentOrder); cue(860,0.12,1); route = []; progress = 0
                notice = "货运交割，运费已入账"
            }
        }
        if tick % 480 == 0 { cash -= 1 + debt / 10 }
        if delivered >= target && served.count >= level && debt == 0 { outcome = .won }
        else if tick >= deadline || cash < -20 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0x1f373d)
        c.rect(15, 67, 625, 415, 0xdecfa1)
        for i in 0..<28 {
            let x = 22 + Double((i * 79) % 600), y = 85 + Double((i * 61) % 367)
            for r in 0..<3 { c.circle(x + Double(7*r), y + Double(r % 2)*3, 5, 0x76906b, 0.68) }
        }
        for (a,b) in [(CPoint(30,110),CPoint(168,147)),(CPoint(168,147),CPoint(350,309)),(CPoint(350,309),CPoint(414,455)),(CPoint(414,455),CPoint(630,465))] {
            c.line(a.x,a.y,b.x,b.y,13,0x85aeb1)
        }
        c.text("铁路大亨   /   货运专线", 21, 15, 27, 0xffdc95)
        c.text("第 \(tick / 480 + 1) 周   ·   余 \((deadline - tick + 479) / 480) 周", 675, 25, 17, 0xd2dfc7)
        for i in links.indices {
            let e = links[i], a = towns[e.0], b = towns[e.1], active = built.contains(i)
            let dx = b.x-a.x, dy = b.y-a.y, len = hypot(dx,dy)
            if active { c.line(a.x,a.y,b.x,b.y,7,0x473b2d) }
            for t in 1..<18 {
                let k = Double(t)/18, x = a.x + dx*k, y = a.y + dy*k
                if active { c.line(x-dy/len*5,y+dx/len*5,x+dy/len*5,y-dx/len*5,2,0x73563b) }
                else { c.circle(x,y,2,0x9a8261) }
            }
            if !active {
                let m = midpoint(i); c.rect(m.x-18,m.y-11,36,22,0xffeac1); c.text("$\(e.2)",m.x-15,m.y-9,13,0x68392c)
            }
        }
        for i in towns.indices {
            let p = towns[i]; c.circle(p.x,p.y,11,0x8f4a36); c.circle(p.x,p.y,6,0xf8dc8f)
            c.text(labels[i],p.x-18,p.y+12,14,0x382a25)
        }
        if route.count >= 2 {
            let span = 105 + level*15, n = min(route.count-2,progress/span)
            let a = towns[route[n]], b = towns[route[n+1]], k = Double(progress % span)/Double(span)
            let x = a.x+(b.x-a.x)*k, y = a.y+(b.y-a.y)*k
            c.rect(x-12,y-8,23,12,0x1d3334); c.rect(x+2,y-13,7,6,0xa33b28)
            c.circle(x-6,y+4,4,0xffd27e); c.circle(x+6,y+4,4,0xffd27e)
        }
        c.text("站务处", 675, 80, 23, 0xe2c490)
        c.text("资本 $\(cash)   借款 $\(debt)", 675, 120, 18, 0xffffff)
        for i in orders.indices {
            let o = orders[i]
            cBox(c,675,158+Double(i)*56,244,48,"\(o.2)  \(labels[o.0]) → \(labels[o.1])  $\(o.3)",0x45645d)
        }
        cBox(c,675,362,112,38,"借入 30",0x946248); cBox(c,800,362,118,38,"还款 30",0x607b68)
        c.text("品类 \(served.count)/\(level) · 清债 · 交付 \(delivered)/\(target)",675,427,16,0xf2d69c)
        c.text(notice,24,496,18,0xf7ecd1)
        cEnd(c,outcome,"交付 \(delivered) 单  /  净资产 $\(cash-debt)")
    }
}

private final class FreightDesk: DeskAudio, ArcadeGame {
    struct Shipment {
        var line: Int
        var due: Int
        var load: Int
    }
    let level: Int
    let names = ["山谷公路", "运河驳船", "海岸铁路"]
    let terminals = ["谷仓", "河埠", "联运站", "城市粮库"]
    let caps = [3, 6, 9]
    let hues: [UInt32] = [0xe8a25e, 0x67becc, 0xd96e69]
    var fleet = [1,0,1], cadence = [1,2,3], pile = [9,0,0]
    var sailing = [Shipment]()
    var shift = 0, subtick = 0, cash = 0, done = 0
    var deliveredLast = 0
    var outcome = Outcome.playing
    var score: Int { done * 12 + cash }
    var stateKey: String {
        let transit = sailing.map { "\($0.line)/\($0.due)/\($0.load)" }.joined(separator:",")
        return "\(fleet)|\(cadence)|\(pile)|\(transit)|\(cash)|\(done)"
    }
    var target: Int { 17 + level * 7 }
    var limit: Int { 32 + 2 * level }
    init(_ l: Int) { level = max(1,min(3,l)); super.init(); reset() }
    func reset() {
        fleet = [1,0,1]; cadence = [1,2,3]; pile = [9,0,0]; sailing = []
        shift = 0; subtick = 0; cash = 78 - level * 6; done = 0; deliveredLast = 0; outcome = .playing
    }
    func duration(_ line: Int) -> Int { [1,level == 2 ? 4 : 2,level == 3 ? 3 : 2][line] }
    func next() {
        shift += 1; subtick = 0; deliveredLast = 0
        for s in sailing where s.due <= shift {
            if s.line == 2 { cue(720,0.09,2); done += s.load; deliveredLast += s.load; cash += s.load * 5 }
            else { pile[s.line + 1] = min(18, pile[s.line + 1] + s.load) }
        }
        sailing.removeAll { $0.due <= shift }
        if shift % 3 == 1 { pile[0] = min(24, pile[0] + 6 + level) }
        for i in (0..<3).reversed() where shift % cadence[i] == 0 {
            let active = sailing.filter { $0.line == i }.count
            let free = max(0, fleet[i] - active)
            for _ in 0..<free {
                let n = min(pile[i], caps[i])
                if n > 0 {
                    pile[i] -= n; cash -= i + 1
                    sailing.append(Shipment(line:i,due:shift + duration(i),load:n))
                }
            }
        }
        if shift % 4 == 0 { cash -= fleet.reduce(0,+) }
        if done >= target { outcome = .won }
        else if shift >= limit || cash < -12 { outcome = .lost }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        for i in 0..<3 {
            let x = 30 + Double(i)*310
            if clickC(f,x,365,245,38), fleet[i] < 3, cash >= 14 + 4*i {
                cash -= 14 + 4*i; fleet[i] += 1; cue(240,0.08,2)
            }
            if clickC(f,x,414,245,36) { cadence[i] = cadence[i] % 4 + 1; cue(370,0.06,1) }
        }
        if clickC(f,713,465,210,43) || f.pressed.contains(.action) { next() }
        else { subtick += 1; if subtick >= 480 { next() } }
    }
    func vehicle(_ c: Canvas, _ i: Int, _ x: Double, _ y: Double) {
        switch i {
        case 0:
            c.rect(x-14,y-10,20,11,0xc48242); c.rect(x+6,y-7,10,9,0xefb76d)
            c.rect(x+8,y-6,5,4,0xbbdfe2); c.circle(x-8,y+3,4,0x263c46); c.circle(x+11,y+3,4,0x263c46)
        case 1:
            c.line(x-22,y,x+19,y,7,0xf4e5ba); c.rect(x-17,y-8,22,6,0xc0814b)
            c.rect(x+8,y-13,9,11,0xe7eee4); c.line(x-26,y+7,x+18,y+7,2,0xd5f1e6)
        default:
            c.rect(x-17,y-11,26,13,0xad4e40); c.rect(x+9,y-6,10,8,0xe2985c)
            for j in 0..<3 { c.circle(x-12+Double(j)*12,y+3,4,0x243642) }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x183044); c.text("运输大亨   /   河谷联运局",23,14,27,0xf2dbab)
        c.text("班次 \(shift)/\(limit)    资金 $\(cash)    已运抵 \(done)/\(target)",485,24,18,0xdce6db)
        c.rect(15,70,930,191,0x9cbd9e)
        for i in 0..<22 {
            let x = 23 + Double(i)*43, y = 92 + Double((i*31)%108)
            c.circle(x,y,7,0x648660); c.circle(x+6,y+4,6,0x719767)
        }
        let xs: [Double] = [57,324,604,895]
        for i in 0..<3 {
            let x = xs[i], end = xs[i+1], y = 175.0
            c.line(x,y,end,y,i == 1 ? 37 : 13,i == 1 ? 0x5598a8 : 0x657270)
            for j in 1..<18 {
                let xx = x+(end-x)*Double(j)/18
                if i == 2 { c.line(xx,y-9,xx,y+9,2,0x394e53) }
                else { c.line(xx,y,xx+5,y,2,i == 0 ? 0xedcf93 : 0x85c3c4) }
            }
            let vehicles = sailing.filter { $0.line == i }
            if vehicles.isEmpty { vehicle(c,i,x+28,y-2) }
            for (j,s) in vehicles.enumerated() {
                let t = min(1,max(0,1-(Double(s.due-shift)-Double(subtick)/480)/Double(duration(i))))
                vehicle(c,i,x+20+(end-x-40)*t,y-Double(j)*12)
            }
        }
        for i in xs.indices {
            let x = xs[i]; c.rect(x-14,132,29,23,0xbc7956); c.line(x-17,132,x,120,4,0x704d44); c.line(x,120,x+17,132,4,0x704d44)
            c.text(terminals[i],x-22,85,15,0x193637)
            c.text(i < 3 ? "存 \(pile[i])" : "收 \(done)",x-20,214,15,0x193637)
        }
        for i in 0..<3 {
            let x = 30+Double(i)*310
            c.rect(x-9,277,290,178,0x264456); c.rect(x-9,277,290,4,hues[i])
            c.text(names[i],x,287,22,hues[i]); c.text("每车 \(caps[i]) 箱 · 单程 \(duration(i)) 班",x,327,16,0xd6e2df)
            cBox(c,x,365,245,38,"增购车船 $\(14+4*i)    现有 \(fleet[i])/3",0x365d68)
            cBox(c,x,414,245,36,"改发车间隔    每 \(cadence[i]) 班",0x395263)
        }
        c.text("当班交货 \(deliveredLast) 箱   ·   途中车辆 \(sailing.count)   ·   每四班结算养护费",24,480,15,0xd4ddcd)
        cBox(c,713,465,210,43,"推进行车时刻表  ▶",0x956549)
        cEnd(c,outcome,"共交付 \(done) 箱粮食  /  账户余额 $\(cash)")
    }
}

private final class LemonDesk: DeskAudio, ArcadeGame {
    let level: Int
    let skies = ["阵雨","微风","晴朗","酷暑"]
    let colors: [UInt32] = [0x829da9,0xa7c6c7,0xaed7d3,0xf1ca8f]
    let weatherRuns = [[2,1,3,0,2,3],[0,2,1,3,0,2],[3,0,0,3,1,2]]
    var day = 0, stock = 12, sugar = 2, price = 4, cash = 31
    var reputation = 2, visitors = 0, queue = 0, sold = 0, shelf = 0
    var frame = 0, rising = false
    var note = ""
    var outcome = Outcome.playing
    var score: Int { cash + reputation * 2 }
    var stateKey: String { "\(day)|\(stock):\(sugar):\(price)|\(cash):\(shelf):\(sold):\(queue):\(reputation)" }
    var weather: Int { weatherRuns[level-1][min(day,5)] }
    var target: Int { 95 + level * 17 }
    let minimumStock = 3
    let minimumSugar = 1
    func purchaseCost(cups: Int, sweetness: Int) -> Int {
        cups + (cups * sweetness + 4) / 5 + level - 1
    }
    var bill: Int { purchaseCost(cups: stock, sweetness: sugar) }
    var minimumBill: Int { purchaseCost(cups: minimumStock, sweetness: minimumSugar) }
    init(_ l: Int) { level = max(1,min(3,l)); super.init(); reset() }
    func reset() {
        day = 0; stock = 12; sugar = 2; price = 4; cash = 33 - level * 2
        reputation = 2; visitors = 0; queue = 0; sold = 0; shelf = 0
        frame = 0; rising = false; outcome = .playing; note = "准备开摊：调整今天的备货和菜单"
    }
    func start() {
        guard cash >= bill else { note = "采购金不足，试试少备几杯或少加糖"; return }
        let footfall = 8 + weather * 5 + reputation
        visitors = max(3, footfall); queue = visitors; sold = 0; shelf = stock; cue(560,0.08,0)
        cash -= bill; frame = 0; rising = true; note = "营业中，路人会比较配方和售价"
    }
    func serve() {
        guard queue > 0 else { return }
        let customer = visitors - queue
        let budget = 2 + weather + (customer * 7 + day * 3) % 5 + reputation / 4
        let palate = min(4,max(1,1 + (3-weather)/2 + customer % 3 - 1))
        let acceptable = abs(sugar - palate) <= (customer % 4 == 1 ? 2 : 1)
        if shelf > 0 && budget >= price && acceptable {
            sold += 1; shelf -= 1; cash += price; cue(830,0.06,1)
        }
        queue -= 1
        if queue == 0 || shelf == 0 {
            rising = false
            if sold * 3 >= visitors * 2 { reputation = min(9, reputation+2) }
            else if sold * 4 < visitors { reputation = max(0,reputation-1) }
            note = "昨日售出 \(sold) 杯，报废 \(shelf) 杯。今日请按新天气调价"
            day += 1
            if day >= 6 { outcome = cash >= target ? .won : .lost }
            else if cash < minimumBill {
                note = "现金不足以支付最低进货额 $\(minimumBill)"
                outcome = .lost
            }
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        if rising {
            frame += 1
            if frame % 13 == 0 || f.pressed.contains(.action) || clickC(f,647,359,261,46) { serve() }
            return
        }
        for i in 0..<3 {
            let y = 155 + Double(i)*49
            let delta = clickC(f,653,y,49,38) ? -1 : (clickC(f,837,y,49,38) ? 1 : 0)
            if i == 0 { stock = max(minimumStock,min(36,stock + delta * 3)) }
            if i == 1 { sugar = max(minimumSugar,min(4,sugar + delta)) }
            if i == 2 { price = max(1,min(10,price + delta)) }
        }
        if clickC(f,647,359,261,46) || f.pressed.contains(.action) { start() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xf8edcb)
        c.rect(0,0,960,58,0x244d47); c.text("柠檬水小摊",22,12,28,0xffdf69)
        c.text("街区口碑 \(reputation)   ·   第 \(min(6,day+1)) / 6 天   ·   现金 $\(cash)",488,20,19,0xfff2c7)
        c.rect(18,76,574,361,colors[weather])
        c.circle(500,124,29,0xffdc78)
        if weather <= 1 {
            for i in 0..<7 { c.circle(49+Double(i)*69,106+Double(i%2)*7,24,0xeaf0e4) }
            if weather == 0 {
                for i in 0..<34 {
                    let x = 28+Double(i*83%555), y = 145+Double((i*31+frame)%176)
                    c.line(x,y,x-4,y+8,1,0x738f9e)
                }
            }
        }
        for i in 0..<9 {
            let x = 19 + Double(i)*63, h = Double(30+i*37%72)
            c.rect(x,307-h,62,h,0x86a99c)
        }
        c.rect(18,309,574,128,0xc5ba94)
        c.rect(48,260,261,127,0xc99860); c.rect(58,276,241,93,0xf5d385)
        c.rect(45,250,268,12,0xaf7147)
        for x in [58.0,292.0] { c.rect(x,170,7,85,0x815740) }
        for i in 0..<10 {
            let x = 36 + Double(i)*28
            let col: UInt32 = i % 2 == 0 ? 0xf5c850 : 0xfff0bb
            c.rect(x,150,28,37,col); c.circle(x+14,186,14,col)
        }
        c.text("鲜 榨 柠 檬",78,292,29,0x456b48)
        for i in 0..<4 { c.circle(78+Double(i)*16,244-Double(i%2)*5,9,0xf2ce48) }
        c.rect(216,218,38,32,0xe0f3d7); c.rect(218,224,34,24,0xf7d665)
        for i in 0..<(rising ? min(4,queue) : 1) {
            let x = 342 + Double(i)*56 + (rising ? Double(frame%13)-6 : 0)
            c.circle(x,253,11,0xce9270); c.circle(x,247,8,0x735947)
            c.rect(x-10,265,20,36,i%2 == 0 ? 0x598b8c : 0xc78365)
            c.line(x-5,301,x-7,323,4,0x4d5d62); c.line(x+5,301,x+7,323,4,0x4d5d62)
        }
        c.text("天气预报  \(skies[weather])",34,85,19,0x27484e)
        c.text(rising ? "余 \(shelf) 杯   已售 \(sold)   排队 \(queue)" : "日配鲜果   ·   售完收摊",40,402,17,0x463e2f)
        c.rect(610,76,330,361,0xfff7df); c.text("今日配方单",647,99,25,0x405b47)
        let amounts = ["备 \(stock) 杯","糖 \(sugar) 勺","每杯 $\(price)"]
        for i in 0..<3 {
            let y = 155 + Double(i)*49
            cBox(c,653,y,49,38,"  −",0x678a66); cBox(c,837,y,49,38,"  +",0x678a66)
            c.text(amounts[i],721,y+6,18,0x3d5c47)
        }
        c.text("当日进货 $\(bill)  ·  六天资金目标 $\(target)",643,316,16,0x655642)
        cBox(c,647,359,261,46,rising ? "招呼下一位顾客" : "进货，开摊营业",0xab6345)
        c.text(note,24,471,18,0x455c4b)
        cEnd(c,outcome,"收摊现金 $\(cash)  /  目标 $\(target)  /  街区口碑 \(reputation)")
    }
}

private final class CakeDesk: DeskAudio, ArcadeGame {
    struct Guest {
        var shape: Int
        var glaze: Int
        var age: Int
        var patience: Int
        var hat: Int
    }
    struct Batch {
        var shape: Int
        var heat: Int
    }
    let level: Int
    let names = ["圆形","方形","双心"]
    let flavors = ["草莓","薄荷","可可"]
    let icing: [UInt32] = [0xf18a9b,0x80cbb1,0x9a705b]
    var guests = [Guest?](repeating:nil,count:3)
    var ovens = [Batch?](repeating:nil,count:2)
    var serial = 0, selected = 1, carried: Int?, glaze: Int?
    var completed = 0, missed = 0, tips = 0, clock = 0
    var notice = ""
    var outcome = Outcome.playing
    var score: Int { completed * 40 + tips }
    var target: Int { 3 + 2 * level }
    var bake: Int { 68 + 8 * level }
    var window: Int { 250 - level * 45 }
    var stateKey: String {
        let orders = guests.map { g in g.map { "\($0.shape):\($0.glaze):\($0.hat)" } ?? "-" }.joined(separator:",")
        let racks = ovens.map { b in b.map { "\($0.shape):\(category($0.heat))" } ?? "-" }.joined(separator:",")
        return "\(orders)|\(racks)|\(selected)|\(carried ?? -1)|\(glaze ?? -1)|\(completed)/\(missed)/\(tips)"
    }
    init(_ l: Int) { level = max(1,min(3,l)); super.init(); reset() }
    func newGuest() -> Guest {
        let id = serial; serial += 1
        let shape = (1 + id + id/3) % 3
        let flavor = (id * 2 + id/2) % (level == 1 ? 2 : 3)
        return Guest(shape:shape,glaze:flavor,age:0,patience:1700-level*240+(id%3)*90,hat:id%4)
    }
    func reset() {
        guests = [nil,nil,nil]; ovens = [nil,nil]; serial = 0; selected = 0
        carried = nil; glaze = nil; completed = 0; missed = 0; tips = 0; clock = 0
        outcome = .playing; notice = "按订单选模，点一台空烤箱送入面糊"
        let first = newGuest(); guests[0] = first
        if level >= 2 { let second = newGuest(); guests[1] = second }
    }
    func category(_ n: Int) -> Int { n < bake ? 0 : (n < bake + window ? 1 : 2) }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1
        if clock % (345-level*54) == 0, let slot = guests.firstIndex(where: { $0 == nil }) {
            let g = newGuest(); guests[slot] = g
        }
        for i in guests.indices {
            if var g = guests[i] {
                g.age += 1
                if g.age >= g.patience { guests[i] = nil; missed += 1; notice = "有顾客等得太久离开了" }
                else { guests[i] = g }
            }
        }
        for i in ovens.indices {
            if var b = ovens[i] { b.heat = min(bake+window,b.heat+1); ovens[i] = b }
        }
        if f.pressed.contains(.alt) || clickC(f,741,405,159,39) { carried = nil; glaze = nil; notice = "托盘已清空" }
        for i in 0..<3 where clickC(f,43+Double(i)*119,277,108,59) { selected = i }
        for i in ovens.indices where clickC(f,49+Double(i)*176,362,151,92) {
            if let b = ovens[i] {
                switch category(b.heat) {
                case 0: notice = "仍在烤制，等金灯亮起"
                case 1:
                    if carried == nil { carried = b.shape; glaze = nil; ovens[i] = nil; cue(880,0.09,1); notice = "新鲜出炉，请选择糖霜" }
                    else { notice = "先交付或丢弃托盘里的蛋糕" }
                default: ovens[i] = nil; notice = "烧焦的蛋糕已清理，可以重烤"
                }
            } else {
                ovens[i] = Batch(shape:selected,heat:0); cue(240,0.06,2); notice = "\(names[selected])面糊入炉"
            }
        }
        for i in 0..<3 where clickC(f,441+Double(i)*82,351,70,99) {
            if carried != nil { glaze = i; cue(400+Double(i)*85,0.06,0); notice = "已裱上\(flavors[i])糖霜，点对应顾客交付" }
        }
        for i in guests.indices where clickC(f,35+Double(i)*301,76,278,155) {
            guard let g = guests[i], let shape = carried, let flavor = glaze else { continue }
            if shape == g.shape && flavor == g.glaze {
                completed += 1; cue(950,0.10,1); tips += 1 + 9*(g.patience-g.age)/g.patience
                guests[i] = nil; carried = nil; glaze = nil; notice = "订单正确，小费已入账"
                if !guests.contains(where:{ $0 != nil }) { let next = newGuest(); guests[i] = next }
            } else { notice = "这位客人要\(names[g.shape])蛋糕、\(flavors[g.glaze])糖霜" }
        }
        if missed >= 3 { outcome = .lost }
        else if completed >= target { outcome = .won }
    }
    func pastry(_ c: Canvas, _ x: Double, _ y: Double, _ s: Double, _ shape: Int, _ color: UInt32) {
        let bread: UInt32 = 0xce8c5d
        if shape == 0 {
            c.circle(x,y+4,s,bread); c.circle(x,y,s,color)
        } else if shape == 1 {
            c.rect(x-s,y-s+4,2*s,2*s,bread); c.rect(x-s,y-s,2*s,2*s,color)
        } else {
            for h in [-1.0,1.0] { c.circle(x+h*s*0.47,y-s*0.18,s*0.64,color) }
            c.line(x-s*0.65,y,x,y+s*0.76,s*0.66,color); c.line(x+s*0.65,y,x,y+s*0.76,s*0.66,color)
        }
        c.circle(x-s*0.3,y-s*0.32,s*0.16,0xffeecb)
        c.circle(x+s*0.35,y+s*0.21,s*0.11,0xffeecb)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xf2ddca)
        for i in 0..<24 where i%2 == 0 { c.rect(Double(i)*40,58,40,174,0xe8b9ac,0.48) }
        c.rect(0,0,960,58,0x553b47); c.text("蛋糕工坊   /   午后订单",21,12,26,0xffdbbd)
        c.text("交付 \(completed)/\(target)    流失 \(missed)/3    小费 $\(tips)",525,20,18,0xffe9ca)
        let hatColors: [UInt32] = [0x668194,0xa15b69,0x96885b,0x6f9278]
        for i in guests.indices {
            let x = 35+Double(i)*301
            c.rect(x,78,278,150,0xffefd6)
            guard let g = guests[i] else {
                c.text("等候席",x+106,135,17,0xa49180); continue
            }
            c.circle(x+47,146,21,0xdca27e); c.rect(x+23,169,48,33,hatColors[g.hat])
            c.circle(x+45,130,20,hatColors[g.hat]); c.rect(x+21,128,52,8,hatColors[g.hat])
            c.circle(x+40,148,2,0x523a3d); c.circle(x+54,148,2,0x523a3d)
            pastry(c,x+127,145,22,g.shape,icing[g.glaze])
            c.text(names[g.shape],x+176,116,17,0x543c42)
            c.text(flavors[g.glaze],x+176,147,17,0x543c42)
            c.rect(x+12,209,254,6,0xdcc6b0)
            c.rect(x+12,209,254*(1-Double(g.age)/Double(g.patience)),6,0xa56c6f)
        }
        c.rect(0,234,960,238,0xb88b77); c.rect(0,235,960,5,0xf8cfab)
        c.text("① 选模   /   点烤箱烘烤或取出",40,245,17,0x492f36)
        for i in 0..<3 {
            let x = 43+Double(i)*119
            c.rect(x,277,108,59,selected == i ? 0xffdda1 : 0xecc2a4)
            pastry(c,x+24,304,13,i,0xc09379); c.text(names[i],x+47,295,16,0x653f43)
        }
        for i in ovens.indices {
            let x = 49+Double(i)*176
            c.rect(x,362,151,92,0x5a565c); c.rect(x+7,370,137,64,0x352f37)
            if let b = ovens[i] {
                let phase = category(b.heat)
                c.rect(x+12,375,127,52,phase == 1 ? 0xa65c38 : 0x6d4d49)
                pastry(c,x+74,399,16,b.shape,phase == 2 ? 0x47332c : 0xe1a06a)
                c.circle(x+134,442,4,phase == 1 ? 0xffcd51 : 0xd57d72)
                c.text(["烘烤","可取出","需清理"][phase],x+16,433,13,0xffddb8)
            } else { c.text("空烤箱 \(i+1)",x+33,391,18,0xddc3b4) }
        }
        c.text("② 选糖霜",441,310,18,0x4f3339)
        for i in 0..<3 {
            let x = 441+Double(i)*82
            c.rect(x,351,70,99,0xf3d7be); c.rect(x+13,380,44,34,icing[i]); c.rect(x+11,373,48,8,0x745659)
            c.text(flavors[i],x+15,421,15,0x563941)
        }
        c.text("③ 托盘 · 点顾客交付",731,290,16,0x553a40)
        c.line(741,387,899,387,7,0xeadcc3)
        if let n = carried { pastry(c,820,361,24,n,glaze.map { icing[$0] } ?? 0xdca06d) }
        cBox(c,741,405,159,39,"清空托盘",0x88686a)
        c.text(notice,28,486,18,0x533b40)
        cEnd(c,outcome,"正确交付 \(completed) 份  /  小费 $\(tips)")
    }
}
