import Foundation
import OldGamesArcadeCore

enum P19A {
    static let games: [Cartridge] = [
        Cartridge("pack19-01", "美女餐厅", "Diner Dash", "经营模拟", "点空桌安排队首客人，再点餐桌记单。去出餐口取盘，送回对应桌，最后收账。连续做同类工作和匹配座位颜色可赚小费。方向键切换，空格服务。", make: { n in ASession(n, ADiner.init) }, demo: { t in
            switch t {
            case 2, 17: return AArt.click(200, 203)
            case 66: return AArt.click(820, 198)
            case 82, 102: return AArt.click(200, 203)
            default: return InputFrame()
            }
        }),
        Cartridge("pack19-02", "老爹汉堡店", "Papa's Burgeria", "经营模拟", "接单后将肉饼煎至绿区翻面，再在绿区出锅。照小票从下到上堆料，最后盖顶出餐。鼠标点工位和配料，方向键选择、空格确认。", make: { n in ASession(n, ABurger.init) }, demo: { t in
            switch t {
            case 2: return AArt.click(650, 448)
            case 62: return AArt.click(650, 448)
            case 119: return AArt.click(650, 448)
            default: return InputFrame()
            }
        }),
        Cartridge("pack19-03", "牧场物语", "Harvest Moon", "经营模拟", "选种后点空田播种，点幼苗浇水，成熟点击出货。每日可喂牛挤奶。上床恢复体力，天气与季节影响作物。方向键选地、空格耕作，副键结束一天。", make: { n in ASession(n, AHarvest.init) }, demo: { t in
            switch t {
            case 2, 12: return AArt.click(141, 253)
            case 25, 37: return AArt.click(273, 253)
            case 54: return AArt.click(743, 347)
            case 83: return AArt.click(774, 450)
            default: return InputFrame()
            }
        }),
        Cartridge("pack19-04", "疯狂农场", "Farm Frenzy", "经营模拟", "点草地浇灌，点地上的蛋入库。烘干机把蛋磨粉，烤炉把蛋粉做成饼，卡车出发时装走库存。熊出现时连点围笼。按订单交付，留意容量与时间。", make: { n in ASession(n, AFrenzy.init) }, demo: { t in
            switch t {
            case 3: return AArt.click(190, 300)
            case 42, 84: return AArt.click(224, 307)
            case 88: return AArt.click(591, 215)
            default: return InputFrame()
            }
        })
    ]
}

private final class AChime {
    private var tones: [ArcadeTone] = []
    func ring(_ hz: Double, _ voice: Int = 0, _ duration: Double = 0.075) {
        if tones.count < 12 { tones.append(ArcadeTone(hz, duration, 0.16, voice)) }
    }
    func take() -> [ArcadeTone] {
        let result = tones
        tones.removeAll(keepingCapacity: true)
        return result
    }
}
private protocol AShop: ArcadeGame { var chime: AChime { get } }
private final class ASession: ArcadeGame, ArcadeAudioSource {
    let game: any AShop
    init(_ n: Int, _ factory: (Int) -> any AShop) {
        game = factory(min(3, max(1, n)))
    }
    func drainAudioEvents() -> [ArcadeTone] { game.chime.take() }
    var outcome: Outcome { game.outcome }
    var score: Int { game.score }
    var stateKey: String { game.stateKey }
    func step(_ input: InputFrame) {
        if outcome == .playing { game.step(input) }
    }
    func draw(_ c: Canvas) {
        game.draw(c)
        if outcome != .playing {
            c.rect(0, 0, 960, 540, 0x121924, 0.72)
            c.rect(280, 188, 400, 144, 0xffeed2)
            c.text(outcome == .won ? "目标达成" : "本次营业结束", 315, 205, 32, 0x303a40)
            c.text("得分 \(score)     ·     选择「重新开始」再玩一次", 315, 271, 19, 0x303a40)
        }
    }
}

private enum AArt {
    static let cream: UInt32 = 0xfff4d9
    static let ink: UInt32 = 0x26353d
    static let red: UInt32 = 0xd86048
    static let blue: UInt32 = 0x418ea2
    static let gold: UInt32 = 0xf0b04d
    static func click(_ x: Double, _ y: Double) -> InputFrame { InputFrame(held: [.click], pressed: [.click], x: x, y: y) }
    static func button(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ label: String, _ selected: Bool, _ color: UInt32) {
        c.rect(x, y + 4, w, 38, ink, 0.6)
        c.rect(x, y, w, 38, selected ? cream : color)
        c.text(label, x + 10, y + 9, 16, selected ? ink : cream)
    }
    static func bar(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ f: Double, _ col: UInt32) {
        c.rect(x, y, w, 7, ink, 0.55)
        c.rect(x, y, w * min(1, max(0, f)), 7, col)
    }
    static func strip(_ c: Canvas, _ title: String, _ detail: String, _ note: String, _ col: UInt32) {
        c.rect(0, 0, 960, 67, col)
        c.text(title, 26, 13, 29, cream)
        c.text(detail, 300, 23, 17, cream)
        c.rect(0, 496, 960, 44, ink)
        c.text(note, 24, 506, 16, cream)
    }
    static func face(_ c: Canvas, _ x: Double, _ y: Double, _ jacket: UInt32, _ variant: Int) {
        c.rect(x - 16, y + 8, 32, 19, jacket)
        c.circle(x, y, 12, variant % 2 == 0 ? 0xe4ae78 : 0xb67a54)
        c.circle(x - 3, y - 7, 8, variant % 3 == 0 ? 0x775746 : 0x493737)
        c.circle(x + 5, y, 1.6, ink)
    }
    static func moved(_ selection: Int, _ input: InputFrame, _ count: Int) -> Int {
        let prev = input.pressed.contains(.left) || input.pressed.contains(.up)
        let next = input.pressed.contains(.right) || input.pressed.contains(.down)
        return (selection + (prev ? count - 1 : (next ? 1 : 0))) % count
    }
}

private final class ADiner: AShop {
    let chime = AChime()
    struct Party {
        let id: Int
        let color: Int
        var patience: Int
        var stage = 1 // seated, cooking, pass, eating, bill
        var timer = 0
    }
    let level: Int
    let target: Int
    let patienceLimit: Int
    var queue: [Party] = []
    var tables: [Party?] = [nil, nil, nil, nil]
    let dyes: [UInt32] = [0xe26856, 0x459aa1, 0xebae3c, 0x459aa1]
    var sequence = 0, ticks = 0, selection = 0, carried = -1, served = 0, misses = 0
    var last = -1, chain = 0, score = 0
    var outcome: Outcome = .playing
    var message = "请把门边排队的客人带到空桌"
    var walker = (x: 725.0, y: 306.0)
    var destination = (x: 725.0, y: 306.0)
    init(_ n: Int) {
        level = n; target = 3 + n; patienceLimit = 1600 - n * 150
        for _ in 0..<min(n + 1, 3) { arrive() }
    }
    func arrive() {
        queue.append(Party(id: sequence, color: (sequence * 2 + level - 1) % 3, patience: patienceLimit))
        sequence += 1
    }
    var stateKey: String {
        let desks = tables.map { p in p.map { "\($0.id)/\($0.stage)" } ?? "-" }.joined(separator: ",")
        return "\(desks)|\(queue.map(\.id))|\(carried)|\(served)|\(misses)|\(score)"
    }
    func bonus(_ kind: Int, _ value: Int) {
        chain = last == kind ? min(4, chain + 1) : 1
        last = kind; score += value * chain
        chime.ring([330.0, 392, 494, 587, 740][kind] + Double(chain - 1) * 36, 0)
    }
    func serve(_ index: Int) {
        if index == 4 {
            guard carried < 0, let i = tables.firstIndex(where: { $0?.stage == 3 }) else { message = "出餐口暂无可取餐盘"; return }
            carried = i; bonus(2, 4); message = "取餐完毕，送到 \(i + 1) 号桌"; return
        }
        guard var p = tables[index] else {
            guard !queue.isEmpty else { message = "门口暂无客人"; return }
            var guest = queue.removeFirst()
            let match = guest.color == [0, 1, 2, 1][index]
            guest.patience = patienceLimit + (match ? 320 : 0)
            tables[index] = guest; bonus(0, match ? 15 : 5)
            message = match ? "同色桌位！再点桌子记单" : "客人已就座，点桌记单"; return
        }
        switch p.stage {
        case 1: p.stage = 2; p.timer = 44 + 8 * (level - 1); bonus(1, 6); message = "小票进厨房，留意出餐口"
        case 3 where carried == index: carried = -1; p.stage = 4; p.timer = 17 + level * 2; bonus(3, 14); message = "餐点送到，片刻后收账"
        case 5:
            tables[index] = nil; served += 1; bonus(4, 18 + p.patience / 70); message = "已收账，桌子重新开放"
            if served >= target { outcome = .won }; return
        default: message = p.stage == 3 ? "先取出餐口的对应餐盘" : "这桌正在等候"
        }
        tables[index] = p
    }
    func step(_ input: InputFrame) {
        ticks += 1
        if ticks % (500 - level * 65) == 0 && queue.count < 5 { arrive() }
        for i in queue.indices { queue[i].patience -= 1 }
        misses += queue.filter { $0.patience <= 0 }.count
        queue.removeAll { $0.patience <= 0 }
        for i in tables.indices {
            guard var p = tables[i] else { continue }
            if p.stage == 2 || p.stage == 4 {
                p.timer -= 1
                if p.timer <= 0 { p.stage += 1 }
            }
            if p.stage != 4 && p.stage != 5 { p.patience -= 1 }
            if p.patience <= 0 { tables[i] = nil; if carried == i { carried = -1 }; misses += 1 }
            else { tables[i] = p }
        }
        selection = AArt.moved(selection, input, 5)
        var use = input.pressed.contains(.action)
        if input.pressed.contains(.click) {
            if input.x >= 735 && input.y >= 95 && input.y <= 265 { selection = 4; use = true }
            else {
                for i in 0..<4 {
                    let (x, y) = center(i)
                    if abs(input.x - x) <= 114 && abs(input.y - y) <= 64 { selection = i; use = true }
                }
            }
        }
        if use { let (x,y) = center(selection); destination = (x + (selection == 4 ? -87 : 86), y + 24); serve(selection) }
        walker.x += (destination.x - walker.x) * 0.095; walker.y += (destination.y - walker.y) * 0.095
        if misses >= 3 || ticks > 14000 { if outcome == .playing { outcome = .lost } }
    }
    func center(_ i: Int) -> (Double, Double) { i == 4 ? (821, 179) : (200 + 315 * Double(i % 2), 203 + 174 * Double(i / 2)) }
    func draw(_ c: Canvas) {
        let cream = AArt.cream
        c.rect(0, 0, 960, 540, 0xe1d6be)
        for row in 0..<9 { for col in 0..<18 where (row + col) % 2 == 0 { c.rect(Double(col * 56), 67 + Double(row * 56), 56, 56, 0xc9bcaa) } }
        c.rect(0, 69, 960, 48, 0x487e7b); c.rect(0, 109, 960, 9, 0xecad78)
        for i in 0..<4 {
            let (x, y) = center(i); let color = dyes[i]
            c.rect(x - 103, y - 55, 206, 41, color); c.rect(x - 103, y + 35, 206, 24, color)
            for j in 0..<8 { c.rect(x - 94 + Double(j * 24), y - 51, 2, 32, cream, 0.22) }
            if let g = tables[i] { AArt.face(c, x - 45, y - 35, dyes[g.color], g.id); AArt.face(c, x + 40, y - 36, dyes[g.color], g.id + 1) }
            c.rect(x - 110, y - 4, 220, 42, i == selection ? 0xf8b95c : 0x926d56)
            c.rect(x - 105, y - 2, 210, 33, cream)
            let state = tables[i]?.stage ?? 0
            let labels = ["空桌", "记单", "烹调中", "待上菜", "用餐中", "收账"]
            c.text("\(i + 1)  \(labels[state])", x - 77, y + 3, 18, AArt.ink)
            if let p = tables[i] { AArt.bar(c, x - 86, y + 42, 172, Double(p.patience) / Double(patienceLimit), 0x94eed0) }
        }
        c.rect(738, 111, 195, 132, 0x35505b); c.rect(746, 119, 179, 81, 0x27353b)
        c.text("出餐口", 759, 131, 23, cream)
        let ready = tables.indices.filter { tables[$0]?.stage == 3 && $0 != carried }
        c.text(ready.isEmpty ? "等待厨房" : "餐盘  " + ready.map { String($0 + 1) }.joined(separator: " · "), 758, 170, 17, 0xffc96a)
        c.rect(728, 214, 215, selection == 4 ? 12 : 7, 0xeaa455)
        c.rect(738, 287, 196, 178, 0x624d49); c.text("等 位 区", 759, 301, 18, cream)
        for (i,p) in queue.prefix(5).enumerated() { AArt.face(c, 768 + Double(i % 3) * 58, 357 + Double(i / 3) * 58, dyes[p.color], p.id) }
        AArt.face(c, walker.x, walker.y, 0x3d7488, 0)
        if carried >= 0 { c.circle(walker.x + 14, walker.y + 11, 9, cream); c.circle(walker.x + 14, walker.y + 10, 6, 0xc7743d) }
        AArt.strip(c, "美女餐厅", "班次 \(level)     收账 \(served)/\(target)     连单 ×\(chain)     流失 \(misses)/3     小费 \(score)", message, 0x305657)
    }
}

private final class ABurger: AShop {
    let chime = AChime()
    static let names = ["芝士", "番茄", "生菜", "洋葱", "酸瓜"]
    static let pigments: [UInt32] = [0xffc543, 0xdd5840, 0x80be5c, 0xc898c5, 0x719641]
    let level: Int, quota: Int
    var stage = 0, sideA = 0, sideB = 0, order = 0, happy = 0, strikes = 0
    var elapsed = 0, heat = 0, selection = 0, score = 0, rating = 0
    var stack: [Int] = []
    var outcome: Outcome = .playing
    var note = "顾客到了，点接单按钮查看小票"
    init(_ n: Int) { level = n; quota = n + 2 }
    var recipe: [Int] {
        let pool = [[0, 2], [1, 4], [2, 1, 0], [4, 0, 3], [3, 1, 2, 4], [0, 1, 0, 3]]
        return pool[(order + (level - 1) * 2) % pool.count]
    }
    var ideal: Int { 96 + ((level + order) % 3) * 18 }
    var grace: Int { 4600 - level * 450 }
    var stateKey: String { "\(stage)|\(sideA),\(sideB)|\(stack)|\(happy)|\(strikes)|\(score)" }
    func grade() {
        let cook = max(0, 40 - (abs(sideA - ideal) + abs(sideB - ideal)) / 7)
        let correct = zip(recipe, stack).filter { $0.0 == $0.1 }.count
        let stacking = max(0, 50 * correct / recipe.count - abs(stack.count - recipe.count) * 8)
        let speed = max(0, 10 - elapsed * 10 / grace)
        rating = cook + stacking + speed
        if rating >= 65 { happy += 1; score += rating }
        else { strikes += 1; score += rating / 4 }
        stage = 4; note = "烤制 \(cook)/40    配料 \(stacking)/50    速度 \(speed)/10"
        if happy >= quota { outcome = .won }
        if strikes >= 3 { outcome = .lost }
    }
    func primary() {
        chime.ring([460.0, 190, 270, 680, 520][stage], stage == 1 || stage == 2 ? 2 : 0)
        switch stage {
        case 0: stage = 1; heat = 0; elapsed = 0; note = "第一面正在煎烤，指针接近绿区时翻面"
        case 1: sideA = heat; heat = 0; stage = 2; note = "第二面加热中，在绿区时把肉饼移到面包上"
        case 2: sideB = heat; stage = 3; selection = 0; note = "按小票从下往上点配料，完成后盖顶出餐"
        case 3: grade()
        default: order += 1; stage = 0; stack = []; sideA = 0; sideB = 0; elapsed = 0; note = "下一位客人已到店"
        }
    }
    func add(_ i: Int) { if stack.count < 7 { stack.append(i); chime.ring(300 + Double(i * 59), 1) } }
    func step(_ input: InputFrame) {
        if (1...3).contains(stage) {
            elapsed += 1
            if elapsed >= grace {
                strikes += 1; stage = 4; rating = 0; note = "顾客等候过久离店，点下一单继续"
                if strikes >= 3 { outcome = .lost }
                return
            }
        }
        if stage == 1 || stage == 2 { heat = min(400, heat + 1) }
        selection = AArt.moved(selection, input, stage == 3 ? 7 : 1)
        if input.pressed.contains(.alt) && stage == 3 { _ = stack.popLast() }
        if input.pressed.contains(.action) {
            if stage == 3 && selection < 5 { add(selection) }
            else if stage == 3 && selection == 5 { _ = stack.popLast() }
            else { primary() }
            return
        }
        guard input.pressed.contains(.click) else { return }
        if input.y >= 427 && input.y <= 477 {
            if input.x >= 551 && input.x <= 857 { primary() }
            else if stage == 3 && input.x >= 363 && input.x <= 526 { _ = stack.popLast() }
        }
        else if stage == 3 && input.y >= 342 && input.y <= 415 {
            for i in 0..<5 {
                let x = 276.0 + Double(i) * 126
                if input.x >= x && input.x < x + 117 { add(i); selection = i; break }
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0x9aafa8)
        for i in 0..<15 { for j in 0..<6 {
            c.rect(Double(i) * 70 + (j % 2 == 0 ? -35 : 0), 72 + Double(j) * 43, 67, 40, 0xd6dbbc)
        }}
        c.rect(0, 294, 960, 202, 0x886449)
        for i in 0..<9 { c.rect(0, 300 + Double(i * 25), 960, 2, 0x674a3c) }
        // Pegged paper ticket on the wall.
        c.rect(34, 97, 205, 325, 0x395150, 0.36); c.rect(28, 91, 205, 325, 0xfff0ce)
        c.rect(103, 80, 56, 18, 0x57736d)
        c.text("ORDER  #\(100 + order)", 47, 110, 22, 0x854731)
        c.line(45, 150, 213, 150, 2, 0xca9f79)
        c.text("从下往上", 47, 161, 17, AArt.ink)
        for (i,g) in recipe.enumerated() {
            let y = 201.0 + Double(i * 36)
            c.circle(57, y + 10, 8, Self.pigments[g]); c.text("\(i + 1)   \(Self.names[g])", 77, y, 18, AArt.ink)
        }
        c.text("耐心", 47, 358, 15, AArt.ink)
        AArt.bar(c, 48, 393, 155, 1 - Double(elapsed) / Double(grace), 0xbf7445)
        if stage == 0 || stage == 4 {
            c.rect(333, 121, 491, 169, 0x58847c)
            for i in 0..<6 { c.rect(348 + Double(i * 81), 121, 24, 169, 0x69968a) }
            AArt.face(c, 484, 211, order % 2 == 0 ? 0xc85d40 : 0x485982, order)
            c.rect(525, 156, 253, 83, 0xfff2cd)
            c.text(stage == 4 ? "\(rating) 分" : "来一个招牌汉堡！", 546, 177, 24, AArt.ink)
        } else if stage == 1 || stage == 2 {
            c.rect(282, 116, 584, 190, 0x586665); c.rect(293, 129, 564, 163, 0x394348)
            for i in 0..<17 { c.line(310 + Double(i * 32), 139, 310 + Double(i * 32), 285, 4, 0x202a30) }
            let meat: UInt32 = heat < ideal / 2 ? 0xce8069 : heat < ideal + 70 ? 0x935939 : 0x523f35
            c.circle(576, 212, 66, 0x653f32); c.circle(572, 206, 61, meat)
            for i in 0..<4 { c.line(539 + Double(i * 18), 179, 550 + Double(i * 18), 234, 4, 0x714330) }
            c.text("第 \(stage) 面", 303, 138, 18, AArt.cream)
            let barX = 323.0, scale = 1.78
            c.rect(barX, 355, 475, 18, 0x443e33)
            c.rect(barX + Double(ideal - 21) * scale, 355, 42 * scale, 18, 0x86c77a)
            let marker = barX + min(474, Double(heat) * scale)
            c.line(marker, 348, marker, 380, 5, 0xffe9ad)
            c.text("生", barX, 384, 15, AArt.cream); c.text("焦", 780, 384, 15, AArt.cream)
        } else {
            c.rect(312, 297, 510, 13, 0xd5d8be)
            c.rect(476, 268, 185, 22, 0xd9954d); c.rect(472, 248, 193, 21, 0x784a32)
            for (i,g) in stack.enumerated() {
                c.rect(471 + Double(i % 2) * 6, 238 - Double(i * 13), 194, 13, Self.pigments[g])
            }
            for i in 0..<5 {
                let x = 276.0 + Double(i * 126)
                c.rect(x, 342, 117, 71, selection == i ? AArt.cream : 0x44595a)
                c.rect(x + 8, 349, 101, 23, Self.pigments[i])
                c.text(Self.names[i], x + 30, 379, 17, selection == i ? AArt.ink : AArt.cream)
            }
            AArt.button(c, 363, 429, 161, "撤回一层", selection == 5, 0x57605c)
        }
        let verbs = ["接单 · 肉饼下锅", "翻面", "出锅 · 开始组装", "盖顶出餐", "下一单"]
        AArt.button(c, 551, 429, 286, verbs[stage], stage != 3 || selection == 6, 0x813c30)
        AArt.strip(c, "老爹汉堡店", "门店 \(level)      满意 \(happy)/\(quota)      差评 \(strikes)/3      小费 \(score)", note, 0x713c36)
    }
}

private final class AHarvest: AShop {
    let chime = AChime()
    struct Plot {
        var seed = -1
        var growth = 0
        var wet = false
    }
    static let crops = ["芜菁", "玉米", "南瓜"]
    static let cost = [2, 4, 6], price = [9, 15, 23], maturity = [2, 3, 4]
    static let colors: [UInt32] = [0xe9d8b9, 0xe3b64c, 0xea873e]
    let level: Int, deadline: Int, goal: Int
    var field = Array(repeating: Plot(), count: 6)
    var day = 1, stamina = 10, funds = 28, chosen = 0, selected = 0, score = 0
    var affinity = 0, milk = 0, harvests = [0,0,0]
    var fed = false, milked = false
    var outcome: Outcome = .playing
    var note = "先选种再种田，浇过水的作物会在夜里生长"
    init(_ n: Int) {
        level = n; deadline = 11 + n; goal = [36, 62, 86][n - 1]
        funds = [24, 20, 18][n - 1]
    }
    var season: Int { ((day - 1) / 4 + level - 1) % 3 }
    var rain: Bool { (day + level * 2) % 5 == 0 }
    var milkGoal: Int { level - 1 }
    var stateKey: String { "\(day)|\(stamina)|\(funds)|\(fed)|\(milk)|\(chosen)|\(field.map { "\($0.seed),\($0.growth),\($0.wet)" })|\(harvests)" }
    func tend(_ i: Int) {
        var p = field[i]
        if p.seed >= 0 && p.growth >= Self.maturity[p.seed] {
            let cash = Self.price[p.seed]
            chime.ring(746, 1); funds += cash; score += cash; harvests[p.seed] += 1; field[i] = Plot()
            note = "\(Self.crops[p.seed])已装箱，出货收入 +\(cash)"; return
        }
        guard stamina > 0 else { note = "体力耗尽，去小屋睡觉恢复"; return }
        if p.seed < 0 {
            guard funds >= Self.cost[chosen] else { note = "金币不足，可先挤奶或收获"; return }
            chime.ring(240, 2); p.seed = chosen; p.wet = rain; funds -= Self.cost[chosen]; stamina -= 1
            note = "播下\(Self.crops[chosen])，成熟需 \(Self.maturity[chosen]) 点生长"
        } else if !p.wet {
            chime.ring(560, 1); p.wet = true; stamina -= 1; note = "浇水完成，当季作物夜间多长一点"
        } else { note = "土壤湿润，明天再来照看" }
        field[i] = p
    }
    func barn() {
        guard stamina > 0 else { note = "先休息恢复体力"; return }
        if !fed {
            chime.ring(189, 1, 0.13); fed = true; stamina -= 1; affinity = min(5, affinity + 1)
            note = affinity >= 2 ? "奶牛吃饱了，再点一次挤奶出货" : "奶牛好感上升，明天再喂一次"
        } else if affinity >= 2 && !milked {
            chime.ring(640, 1); milked = true; milk += 1; stamina -= 1; score += 6; funds += 6; note = "鲜奶出货，金币 +6"
        } else { note = "今天的畜棚工作已完成" }
    }
    func sleepNight() {
        for i in field.indices where field[i].seed >= 0 {
            if field[i].wet { field[i].growth = min(Self.maturity[field[i].seed], field[i].growth + (field[i].seed == season ? 2 : 1)) }
        }
        if !fed { affinity = max(0, affinity - 1) }
        chime.ring(494, 1, 0.16); day += 1; stamina = 10; fed = false; milked = false
        for i in field.indices { field[i].wet = rain && field[i].seed >= 0 }
        note = rain ? "清晨下雨，田地已经浇过水" : "天亮了，收成与浇水都等着你"
        if day > deadline { outcome = .lost }
    }
    func act(_ spot: Int) {
        if spot < 6 { tend(spot) }
        else if spot < 9 { chosen = spot - 6; note = "已选\(Self.crops[chosen])，每袋种子 \(Self.cost[chosen]) 金币" }
        else if spot == 9 { barn() } else { sleepNight() }
    }
    func step(_ input: InputFrame) {
        selected = AArt.moved(selected, input, 11)
        if input.pressed.contains(.alt) { sleepNight() }
        else if input.pressed.contains(.action) { act(selected) }
        else if input.pressed.contains(.click) {
            var hit: Int?
            for i in 0..<6 {
                let (x,y) = center(i)
                if abs(x - input.x) <= 60 && abs(y - input.y) <= 46 { hit = i }
            }
            if input.y >= 119 && input.y <= 168 {
                for i in 0..<3 where abs(input.x - (141.0 + Double(i * 132))) < 62 { hit = 6 + i }
            }
            if input.x >= 610 && input.x <= 903 && input.y >= 202 && input.y <= 389 { hit = 9 }
            if input.x >= 650 && input.x <= 900 && input.y >= 422 && input.y <= 477 { hit = 10 }
            if let hit { selected = hit; act(hit) }
        }
        if score >= goal && milk >= milkGoal && harvests.contains(where: { $0 > 0 }) { outcome = .won }
    }
    func center(_ i: Int) -> (Double, Double) { (141 + Double(i % 3 * 132), 253 + Double(i / 3 * 107)) }
    func draw(_ c: Canvas) {
        let sky: UInt32 = rain ? 0x93b6be : 0xa9d8dc
        let shrubs: [UInt32] = [0x649c68, 0x628e52, 0x9a9159]
        c.rect(0, 0, 960, 540, sky); c.circle(825, 102, 26, rain ? 0xc1d0c7 : 0xffe3a2)
        for i in 0..<11 {
            c.circle(Double(i * 100), 214, 61 + Double((i * 13) % 21), shrubs[season])
        }
        c.rect(0, 199, 960, 297, 0x98ad6d)
        for i in 0..<18 {
            let x = Double(i * 58)
            c.rect(x, 180, 7, 31, 0xf0dfaf)
        }
        c.rect(0, 188, 960, 5, 0xe5d0a1)
        for i in 0..<3 {
            let x = 80.0 + Double(i * 132)
            AArt.button(c, x, 121, 122, "\(Self.crops[i])  $\(Self.cost[i])", chosen == i, 0x536754)
        }
        for i in 0..<6 {
            let (x,y) = center(i), p = field[i]
            c.rect(x - 60, y - 43, 120, 87, selected == i ? 0xffdc80 : 0x888952)
            c.rect(x - 57, y - 40, 114, 81, p.wet ? 0x694d36 : 0x916143)
            for j in 0..<5 { c.line(x - 48, y - 30 + Double(j * 15), x + 47, y - 30 + Double(j * 15), 3, 0x533a31, 0.35) }
            if p.seed >= 0 {
                for j in 0..<3 {
                    let px = x - 33 + Double(j * 33), py = y + Double(j % 2 * 7)
                    let h = Double(7 + p.growth * 5)
                    c.line(px, py + 7, px, py - h, 4, 0x4c793e)
                    c.line(px, py - h / 2, px - 8, py - h, 5, 0x83ab5e)
                    if p.growth >= Self.maturity[p.seed] { c.circle(px, py + (p.seed == 1 ? -11 : 4), p.seed == 1 ? 7 : 11, Self.colors[p.seed]) }
                    else { c.circle(px + 4, py - h, 4, 0xa0c974) }
                }
                AArt.bar(c, x - 43, y + 28, 86, Double(p.growth) / Double(Self.maturity[p.seed]), 0xded989)
            }
        }
        // Timber barn with a gambrel roof, open stall and spotted dairy cow.
        c.rect(623, 221, 263, 148, 0xae6649)
        for j in 0..<13 { c.rect(630 + Double(j * 20), 224, 3, 142, 0x954f3d) }
        c.line(602, 227, 644, 164, 16, 0x504d48); c.line(644, 164, 746, 138, 16, 0x504d48)
        c.line(746, 138, 851, 164, 16, 0x504d48); c.line(851, 164, 899, 227, 16, 0x504d48)
        c.rect(677, 240, 143, 124, 0x634c40)
        c.rect(701, 286, 89, 46, 0xeee5c8); c.circle(716, 303, 13, AArt.ink); c.circle(760, 315, 11, AArt.ink)
        for k in [710, 724, 771, 783] { c.rect(Double(k), 326, 6, 18, 0xdfd6ba) }
        c.circle(789, 286, 20, 0xf4e8ce); c.circle(802, 297, 10, 0xd79b89); c.circle(796, 284, 2.8, AArt.ink)
        c.text(fed ? (milked ? "已挤奶" : "已喂草") : "喂草 / 挤奶", 697, 369, 18, AArt.ink)
        AArt.button(c, 652, 428, 238, "小屋  ·  睡到明天", selected == 10, 0x54674e)
        let seasons = ["春", "夏", "秋"]
        c.text("当季 \(Self.crops[season])    体力 \(stamina)/10    金币 \(funds)", 81, 439, 18, 0x263d32)
        AArt.strip(c, "牧场物语", "\(seasons[season]) · 第 \(min(day,deadline))/\(deadline) 天      出货 \(score)/\(goal)      牛奶 \(milk)/\(milkGoal)", note, 0x405c4d)
    }
}

private final class AFrenzy: AShop {
    let chime = AChime()
    struct Hen { var patch: Int; var wait: Int }
    let level: Int
    let target: [Int]
    let limit: Int
    let capacity = 8
    var birds = [Hen(patch: 0, wait: 28)]
    var grass = [0, 1, 0], eggs = [0, 0, 0]
    var stock = [0,0,0], shipment = [0,0,0], delivered = [0,0,0]
    var water = 4, cash = 12, drum = 0, oven = 0, trip = 0, ticks = 0
    var bear = -1, cage = 0, raids = 0, focus = 0
    var score = 0, outcome: Outcome = .playing
    var note = "点秃地浇水，鸡吃一份牧草下一颗蛋。点击鸡蛋入库"
    init(_ n: Int) {
        level = n; target = [[2,1,0], [1,2,1], [2,2,2]][n - 1]; limit = 120 * (92 + 14 * n)
        if n > 1 { birds.append(Hen(patch: 1, wait: 172)) }
    }
    var stateKey: String { "\(grass)|\(eggs)|\(stock)|\(shipment)|\(delivered)|\(birds.map(\.patch))|\(cash)|\(water)|\(drum > 0)|\(oven > 0)|\(trip > 0)|\(cage)|\(raids)" }
    func operate(_ i: Int) {
        switch i {
        case 0..<3:
            if bear >= 0 && bear == i {
                chime.ring(155 + Double(cage * 30), 2); cage += 1
                if cage >= 3 { bear = -1; cash += 4; note = "熊已入笼，保护奖金 +4" }
                else { note = "正在围笼，再点 \(3 - cage) 次" }
            } else if eggs[i] > 0 {
                guard stock.reduce(0,+) < capacity else { note = "仓库已满，派车送货"; return }
                chime.ring(760, 1); eggs[i] -= 1; stock[0] += 1; note = "鲜蛋已入库，可直接运输，也可先加工"
            } else if water > 0 && grass[i] < 4 {
                chime.ring(410, 1); grass[i] = min(4, grass[i] + 3); water -= 1; note = "牧草长起来了"
            } else { note = water == 0 ? "水桶空了，点水井补水" : "这块草地已足够茂盛" }
        case 3:
            if drum == 0 && stock[0] > 0 { chime.ring(180, 2); stock[0] -= 1; drum = 230; note = "烘干机开始制作蛋粉" }
            else { note = drum > 0 ? "蛋粉加工中" : "先收一颗蛋入库" }
        case 4:
            if oven == 0 && stock[1] > 0 { chime.ring(330, 2); stock[1] -= 1; oven = 355; note = "烤炉点火，一袋蛋粉烘成一只蛋饼" }
            else { note = oven > 0 ? "蛋饼烘焙中" : "先准备一袋蛋粉" }
        case 5:
            if trip == 0 && stock.reduce(0,+) > 0 { chime.ring(220, 1, 0.18); shipment = stock; stock = [0,0,0]; trip = 380; note = "卡车已装货驶向市场" }
            else { note = trip > 0 ? "运输卡车还未返回" : "没有可交付的库存" }
        case 6:
            if cash >= 2 && water < 5 { cash -= 2; water = 5; note = "打了一桶井水" }
            else { note = water == 5 ? "水桶是满的" : "资金不足；售货或围熊可得金币" }
        default:
            if cash >= 8 && birds.count < 5 {
                cash -= 8; birds.append(Hen(patch: birds.count % 3, wait: 150))
                note = "新母鸡加入，留意牧草消耗"
            } else { note = "母鸡 8 金币，牧场最多容纳 5 只" }
        }
    }
    func step(_ input: InputFrame) {
        ticks += 1
        for i in birds.indices {
            birds[i].wait -= 1
            if birds[i].wait <= 0 {
                let home = birds[i].patch
                if grass[home] > 0 {
                    grass[home] -= 1; eggs[home] = min(5, eggs[home] + 1); birds[i].wait = 390 - level * 15
                } else {
                    if let good = (1...3).map({ (home + $0) % 3 }).first(where: { grass[$0] > 0 }) { birds[i].patch = good }
                    birds[i].wait = 85
                }
            }
        }
        if drum > 0 {
            if drum == 1 && stock.reduce(0,+) < capacity { stock[1] += 1; drum = 0 }
            else if drum > 1 { drum -= 1 }
        }
        if oven > 0 {
            if oven == 1 && stock.reduce(0,+) < capacity { stock[2] += 1; oven = 0 }
            else if oven > 1 { oven -= 1 }
        }
        if trip > 0 {
            trip -= 1
            if trip == 0 {
                for i in delivered.indices { delivered[i] += shipment[i] }
                let earned = shipment[0] * 3 + shipment[1] * 6 + shipment[2] * 11
                chime.ring(660, 0); cash += earned; score += earned; shipment = [0,0,0]; note = "市场交货完毕，收入 \(earned) 金币"
            }
        }
        let cycle = 2450 - level * 280
        if ticks % cycle == 0 { bear = (ticks / cycle + level) % 3; cage = 0; note = "熊闯进牧场，点三次把它关起来！" }
        if ticks % cycle == 620 && bear >= 0 {
            let hit = bear; eggs[hit] = 0; grass[hit] = 0
            if let i = birds.firstIndex(where: { $0.patch == hit }), birds.count > 1 { birds.remove(at: i) }
            bear = -1; raids += 1; note = "熊翻坏了牧草，落下的鸡蛋丢了"
        }
        focus = AArt.moved(focus, input, 8)
        var hit: Int? = input.pressed.contains(.action) ? focus : nil
        if input.pressed.contains(.click) {
            if input.x >= 47 && input.x < 505 && input.y >= 199 && input.y <= 366 {
                if input.x < 284 { hit = 0 } else if input.x < 399 { hit = 1 } else { hit = 2 }
            } else if input.x >= 522 && input.x <= 731 && input.y >= 138 && input.y <= 291 { hit = 3 }
            else if input.x >= 746 && input.x <= 935 && input.y >= 138 && input.y <= 291 { hit = 4 }
            else if input.x >= 610 && input.x <= 921 && input.y >= 344 && input.y <= 475 { hit = 5 }
            else if input.y >= 407 && input.y <= 466 {
                if input.x >= 46 && input.x <= 234 { hit = 6 }
                else if input.x >= 253 && input.x <= 470 { hit = 7 }
            }
        }
        if let hit { focus = hit; operate(hit) }
        if zip(delivered,target).allSatisfy({ $0.0 >= $0.1 }) { outcome = .won }
        else if ticks >= limit || raids >= 4 { outcome = .lost }
    }
    let xs = [205.0, 343, 450]
    func chicken(_ c: Canvas, _ x: Double, _ y: Double) {
        c.circle(x,y,16,0xf7e7ba); c.circle(x + 12,y - 12,10,0xffefd1)
        c.circle(x + 12,y - 21,4,0xd25742); c.line(x + 19,y - 10,x + 24,y - 9,3,0xd28a3b)
        c.circle(x + 15,y - 14,1.6,AArt.ink); c.line(x - 6,y + 13,x - 7,y + 20,3,0xa3763b)
        c.line(x + 6,y + 13,x + 5,y + 20,3,0xa3763b)
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0xa6d2d2)
        for i in 0..<10 { c.circle(Double(i * 117), 200, 50 + Double(i % 3 * 15), 0x86aa80) }
        c.rect(0, 198, 960, 298, 0xb1bc7b)
        for i in 0..<17 { c.rect(Double(i * 60),175,7,39,0xe8d69c) }
        c.rect(0,184,960,5,0xead69c)
        c.text("牧场草地", 38, 113, 23, 0x345544)
        for i in 0..<3 {
            let x = xs[i]
            c.circle(x, 293, i == 0 ? 73 : 49, UInt32(0xa7aa68))
            for j in 0..<(grass[i] * 4) {
                let xx = x - 39 + Double((j * 19) % 77), yy = 271 + Double((j * 17) % 55)
                c.line(xx,yy,xx - 3,yy - 9,3,0x5c8c50); c.line(xx,yy,xx + 5,yy - 8,3,0x78a454)
            }
            for j in 0..<eggs[i] { c.circle(x + Double(j * 12) - 12, 322 + Double(j % 2 * 8), 7, 0xffebbe) }
            if focus == i { c.line(x - 26,358,x + 26,358,4,0xf6dd81) }
        }
        for (i,h) in birds.enumerated() {
            let wobble = sin(Double(ticks % 240) * .pi / 120 + Double(i))
            chicken(c, xs[h.patch] - 20 + Double(i % 3) * 18 + wobble * 9, 276 + Double(i % 2) * 14)
        }
        if bear >= 0 {
            let x = xs[bear]
            c.circle(x - 18,240,10,0x76533c); c.circle(x + 18,240,10,0x76533c); c.circle(x,261,28,0x77563f)
            c.circle(x + 3,272,13,0xae8860); c.circle(x + 2,267,5,AArt.ink)
            for j in 0..<cage * 2 { c.rect(x - 34 + Double(j * 14),227,5,72,0x51453f) }
        }
        for i in 0..<2 {
            let x = 532.0 + Double(i * 211), work = i == 0 ? drum : oven
            c.rect(x,166,182,114, i == 0 ? 0x8f7257 : 0xac7751)
            c.line(x - 4,164,x + 90,126,12,0x654e40); c.line(x + 90,126,x + 185,164,12,0x654e40)
            c.circle(x + 45,217,25,0x454a47); c.circle(x + 45,217,15, i == 0 ? 0xcabd8f : 0xed9d55)
            c.text(i == 0 ? "烘干机" : "蛋饼炉", x + 81, 187, 18,AArt.cream)
            c.text(work == 0 ? "点此投料" : (work == 1 ? "等待入库" : "加工中"), x + 77,224,15,AArt.cream)
            AArt.bar(c,x + 11,265,161,work > 0 ? 1 - Double(work) / (i == 0 ? 230 : 355) : 0,0xffca74)
        }
        c.text("仓库 \(stock.reduce(0,+))/\(capacity)    蛋 \(stock[0])    粉 \(stock[1])    饼 \(stock[2])", 536,297,18,0x384939)
        let truckX = trip == 0 ? 666.0 : 680 + 85 * sin(Double(trip) / 380 * .pi)
        c.rect(568,408,368,9,0x89836d); c.rect(truckX,353,113,45,0xb85f44); c.rect(truckX + 116,367,40,31,0x577979)
        c.rect(truckX + 124,371,23,10,0xc4e3df)
        for dx in [20,130] { c.circle(truckX + Double(dx),399,10,0x35413c) }
        c.text(trip == 0 ? "点击卡车运走库存" : "送货途中…", 663,425,17,0x384939)
        AArt.button(c,48,413,183,"井水 \(water)/5  ·  $2",focus == 6,0x516e67)
        AArt.button(c,255,413,212,"买母鸡  ·  $8",focus == 7,0x85674b)
        AArt.strip(c, "疯狂农场", "订单  蛋 \(delivered[0])/\(target[0])   粉 \(delivered[1])/\(target[1])   饼 \(delivered[2])/\(target[2])      金币 \(cash)     剩余 \((limit - ticks + 119) / 120)s", note, 0x4a614c)
    }
}
