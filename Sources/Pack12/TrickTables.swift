import Foundation
import OldGamesArcadeCore

private let suits12 = ["♣", "♦", "♥", "♠"]
private let ranks12 = ["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
private func face12(_ c: Int) -> String {
    if c >= 52 { return c == 52 ? "★" : "✦" }
    return ranks12[c % 13] + suits12[c / 13]
}
private func pip12(_ c: Int) -> UInt32 {
    (c < 52 && [1, 2].contains(c / 13)) || c == 53 ? 0xb3393b : 0x233547
}
private func id12(_ card: Int) -> Int {
    card >= 52 ? card - 39 : (card % 13 + 11) % 13
}

private struct Shuffle12 {
    var seed: UInt64
    mutating func deal(_ n: Int) -> [Int] {
        var cards = Array(0..<n)
        for i in (1..<n).reversed() {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            cards.swapAt(i, Int((seed >> 32) % UInt64(i + 1)))
        }
        return cards
    }
}

private class Felt12: ArcadeGame {
    var score = 0
    var outcome = Outcome.playing
    var hands: [[Int]]
    var selected = Set<Int>()
    var cursor = 0
    var round = 1
    let level: Int
    var rng: Shuffle12
    let title: String
    let ink: UInt32
    let felt: UInt32
    var message = ""
    var dealMotion = 0
    var spread = [Int]()
    var labels = [String]()
    var badge = ""
    var commands: [String] { ["出牌", "跳过"] }
    var details: String { "" }
    var stateKey: String { "\(round)|\(hands)|\(score)|\(spread)|\(selected.sorted())|\(details)|\(outcome.rawValue)" }
    init(_ l: Int, _ seats: Int, _ title: String, _ ink: UInt32, _ felt: UInt32, _ salt: Int) {
        let difficulty = min(3,max(1,l))
        level = difficulty
        hands = Array(repeating: [], count: seats)
        self.title = title
        self.ink = ink
        self.felt = felt
        rng = Shuffle12(seed: UInt64(difficulty * 7919 + salt))
    }
    func clampCursor() { cursor = min(max(0,cursor),max(0,hands[0].count-1)) }
    func selectCard(_ i: Int) { cursor = i }
    func command(_ i: Int) {}
    func resetDeal() {}
    func finish(_ won: Bool) { outcome = won ? .won : .lost }
    func step(_ input: InputFrame) {
        dealMotion = max(0, dealMotion - 1)
        let oldSpread = spread
        let oldCount = hands[0].count
        defer { if spread != oldSpread || hands[0].count != oldCount { dealMotion = 12 } }
        if outcome != .playing {
            if input.pressed.contains(.action) || input.pressed.contains(.click) {
                score = 0; round = 1; outcome = .playing; resetDeal()
            }
            return
        }
        clampCursor()
        if input.pressed.contains(.left) { cursor = max(0,cursor-1) }
        if input.pressed.contains(.right) { cursor = min(max(0,hands[0].count-1),cursor+1) }
        if input.pressed.contains(.up), hands[0].indices.contains(cursor) { selectCard(cursor) }
        if input.pressed.contains(.action) { command(0) }
        else if input.pressed.contains(.alt) || input.pressed.contains(.secondary) { command(1) }
        else if input.pressed.contains(.down) { command(2) }
        else if input.pressed.contains(.click) {
            if input.y >= 377 && input.y < 459 && input.x.isFinite && input.x >= 44 && input.x <= 914 {
                let spacing = handGap()
                let i = min(hands[0].count-1,Int((input.x-44)/spacing))
                if hands[0].indices.contains(i), input.x < 44+Double(i)*spacing+57 { selectCard(i) }
            } else if input.y >= 477 && input.y <= 516 && input.x >= 44 && input.x < 650 {
                let i = Int((input.x-44)/150)
                if commands.indices.contains(i) { command(i) }
            }
        }
    }
    func handGap() -> Double { min(69,805 / Double(max(1,hands[0].count-1))) }
    func paintCard(_ c: Canvas,_ card: Int,_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ active: Bool = false) {
        c.rect(x+3,y+4,w,h,0x0b1622,0.4)
        c.rect(x,y,w,h,active ? ink : 0xbab8aa)
        c.rect(x+2,y+2,w-4,h-4,0xfff7df)
        c.text(face12(card),x+5,y+4,16,pip12(card))
        if h >= 58 { c.text(card < 52 ? suits12[card/13] : "★",x+w*0.43,y+h*0.42,h*0.36,pip12(card)) }
    }
    func tableau(_ c: Canvas) {
        let gap = min(61.0,660.0 / Double(max(1,spread.count-1)))
        let left = (960-Double(max(0,spread.count-1))*gap-54)*0.5
        for (i,card) in spread.enumerated() {
            let ease = i == spread.count-1 ? Double(dealMotion*dealMotion)/6 : 0
            paintCard(c,card,left+Double(i)*gap+ease,203-ease/2,54,72)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x17252c)
        c.rect(11,65,938,399,0x69482f); c.rect(15,69,930,391,ink,0.65)
        c.rect(18,72,924,385,felt)
        for i in 0..<37 {
            let x = Double(22+i*25)
            c.line(x,75,min(x+138,938),208,1,ink,0.05)
        }
        c.text(title,34,17,27,0xffefd0)
        c.text("第 \(round) 局   ·   级别 \(level)",395,24,15,ink)
        c.text(badge,675,24,15,0xffefd0)
        let slots = max(1,hands.count-1)
        for i in 1..<hands.count {
            let x = 63+Double(i-1)*850/Double(slots)
            for j in 0..<min(6,hands[i].count) {
                let dx = x+Double(j*7)
                c.rect(dx,94,31,43,0xd8bf97); c.rect(dx+2,96,27,39,ink)
                c.line(dx+4,100,dx+25,130,1,felt)
                c.line(dx+25,100,dx+4,130,1,felt)
            }
            let name = labels.indices.contains(i) ? labels[i] : "牌手 \(i)"
            c.text("\(name)   \(hands[i].count) 张",x,143,15,0xf9efd6)
        }
        tableau(c)
        c.text(message,45,313,17,0xffe9b5)
        c.text(labels.first ?? "我的手牌",45,345,14,ink)
        let spacing = handGap()
        for (i,card) in hands[0].enumerated() {
            let picked = selected.contains(card)
            let x = 44+Double(i)*spacing
            let y = picked ? 370.0 : 378.0
            paintCard(c,card,x,y,57,74,i == cursor || picked)
            if i == cursor { c.rect(x,y+74,min(spacing,57),3,ink) }
        }
        for (i,str) in commands.enumerated() {
            let x = 44+Double(i*150)
            c.rect(x,478,140,35,i == 0 ? ink : 0x354952)
            c.text(str,x+8,486,14,i == 0 ? 0x17252c : 0xffefd0)
        }
        if outcome != .playing {
            c.rect(175,178,610,115,0x16252d,0.97)
            c.rect(175,178,610,4,ink)
            c.text(outcome == .won ? "牌局胜利" : "牌局结束",205,194,26,ink)
            c.text("得分 \(score)    ·    按主键重开",206,241,17,0xffedc8)
        }
    }
}

private final class Hearts12: Felt12 {
    var totals = [0,0,0,0]
    var taken = [0,0,0,0]
    var trick = [(seat:Int,card:Int)]()
    var leader = 0
    var played = 0
    var broken = false
    var passing = false
    var next = 0
    var previous = ""
    var target: Int { [26,50,75][level-1] }
    var direction: Int { [1,3,2,0][(round+level-2)%4] }
    override var details: String { "\(totals)|\(taken)|\(leader)|\(passing)|\(next)|\(broken)|\(trick.map { $0.card })" }
    override var commands: [String] { passing ? ["传出三张 · 主键"] : ["打出手牌 · 主键"] }
    init(_ l: Int) {
        super.init(l,4,"红心大战  /  Hearts",0xf3aca8,0x512d42,207)
        resetDeal()
    }
    override func resetDeal() {
        if round == 1 { totals = [0,0,0,0] }
        let deck = rng.deal(52)
        hands = (0..<4).map { Array(deck[($0*13)..<($0*13+13)]).sorted() }
        taken = [0,0,0,0]; selected = []; trick = []; spread = []
        played = 0; broken = false; previous = ""; cursor = 0
        passing = direction != 0
        if passing {
            let dir = direction == 1 ? "左" : (direction == 3 ? "右" : "对")
            message = "选三张牌传给\(dir)家，点击牌或按 ↑ 切换。"
        } else { startPlay() }
        refresh()
    }
    func refresh() {
        labels = (0..<4).map { "\(["我","西家","北家","东家"][$0])   罚分 \(totals[$0]+taken[$0])" }
        badge = "封盘 \(target) 分   ·   红心\(broken ? "已破" : "未破")"
    }
    override func tableau(_ c: Canvas) {
        super.tableau(c)
        // A score peg travels down each player's thirteen-notch track.
        for i in 0..<4 {
            let x = 63+Double(i)*28
            c.line(x,206,x,270,2,ink,0.45)
            for j in 0..<7 { c.line(x-3,206+Double(j)*10,x+3,206+Double(j)*10,1,ink,0.55) }
            c.circle(x,206+Double(taken[i])*2.45,5,i==0 ? 0xffda8c : ink)
        }
        if passing {
            c.text("♥",436,196,48,ink)
            c.text("传牌  \(selected.count) / 3",482,221,18,0xffd2cc)
        }
    }
    func priority(_ card: Int) -> Int {
        if card == 50 { return 100 }
        return (card%13+12)%13 + (card/13 == 3 && (card%13==0 || card%13==12) ? 38 : 0)
    }
    override func selectCard(_ i: Int) {
        cursor = i
        let card = hands[0][i]
        if passing {
            if selected.contains(card) { selected.remove(card) }
            else if selected.count < 3 { selected.insert(card) }
        }
    }
    func startPlay() {
        passing = false; leader = hands.firstIndex { $0.contains(1) } ?? 0; next = leader
        advance()
    }
    func legal(_ p: Int) -> [Int] {
        let hand = hands[p]
        if played == 0 && hand.contains(1) { return [1] }
        if let first = trick.first {
            let follow = hand.filter { $0/13 == first.card/13 }
            if !follow.isEmpty { return follow }
            if played < 4 {
                let safe = hand.filter { $0/13 != 2 && $0 != 50 }
                if !safe.isEmpty { return safe }
            }
        } else if !broken {
            let safe = hand.filter { $0/13 != 2 }
            if !safe.isEmpty { return safe }
        }
        return hand
    }
    func high(_ card: Int) -> Int { (card%13+12)%13 }
    func bot(_ p: Int) -> Int? {
        let options = legal(p)
        guard let first = trick.first else { return options.min { high($0) < high($1) } }
        let top = trick.filter { $0.card/13 == first.card/13 }.map { high($0.card) }.max() ?? 0
        if options.first.map({ $0/13 != first.card/13 }) == true {
            return options.max { a,b in
                let va = (a==50 ? 200 : a/13==2 ? 100 : 0)+high(a)
                let vb = (b==50 ? 200 : b/13==2 ? 100 : 0)+high(b)
                return va < vb
            }
        }
        if let under = options.filter({ high($0) < top }).max(by: { high($0) < high($1) }) { return under }
        if level > 1 && trick.count==3 && trick.allSatisfy({ $0.card/13 != 2 && $0.card != 50 }) {
            return options.filter { $0 != 50 }.max { high($0) < high($1) } ?? options.first
        }
        return options.min { high($0) < high($1) }
    }
    func play(_ card: Int,_ p: Int) {
        hands[p].removeAll { $0 == card }; trick.append((p,card)); played += 1
        if card/13 == 2 { broken = true }
        spread = trick.map { $0.card }
        next = (p+1)%4
        if trick.count == 4, let first = trick.first,
           let win = trick.filter({ $0.card/13 == first.card/13 }).max(by:{ high($0.card) < high($1.card) }) {
            let points = trick.reduce(0) { $0+($1.card==50 ? 13 : $1.card/13==2 ? 1 : 0) }
            taken[win.seat] += points; leader = win.seat; next = leader
            previous = "上墩 \(["我","西","北","东"][win.seat])收 \(points) 分"
            trick = []
        }
    }
    func advance() {
        while played < 52 && next != 0 {
            guard let card = bot(next) else { break }
            play(card,next)
        }
        if played == 52 {
            if let moon = taken.firstIndex(of:26) {
                for i in 0..<4 where i != moon { totals[i] += 26 }
            } else {
                for i in 0..<4 { totals[i] += taken[i] }
            }
            score += max(0,26-taken[0])
            if (totals.max() ?? 0) >= target {
                taken = [0,0,0,0]; finish(totals[0] == totals.min())
            } else { round += 1; resetDeal(); return }
        } else {
            spread = trick.map { $0.card }
            let prefix = previous.isEmpty ? "" : previous+"   ·   "
            message = prefix+(trick.isEmpty ? "你领出本墩的第一张牌。" : "请跟首张花色；断门时可以垫牌。")
        }
        refresh()
    }
    override func command(_ i: Int) {
        guard i == 0 else { return }
        if passing {
            guard selected.count == 3 else { message = "请先选满三张。"; return }
            var passes = [Array(selected)]
            for p in 1..<4 { passes.append(Array(hands[p].sorted { priority($0) > priority($1) }.prefix(3))) }
            for p in 0..<4 { hands[p].removeAll { passes[p].contains($0) } }
            for p in 0..<4 { hands[(p+direction)%4] += passes[p] }
            for p in 0..<4 { hands[p].sort() }
            selected = []; startPlay(); return
        }
        guard hands[0].indices.contains(cursor) else { return }
        let card = hands[0][cursor]
        guard legal(0).contains(card) else { message = "此牌不合规：请跟花、首墩出梅花二，红心破门后才可领出。"; return }
        play(card,0); advance(); clampCursor()
    }
}

private final class Eights12: Felt12 {
    var stock = [Int]()
    var pile = [Int]()
    var activeSuit = 0
    var choosing = false
    var passCount = 0
    var bank = [0,0,0]
    var suitChoice = 0
    var target: Int { level*25 }
    override var commands: [String] { choosing ? ["梅花 ♣","方块 ♦","红心 ♥","黑桃 ♠"] : ["出牌 · 主键","摸牌 · 副键"] }
    override var details: String { "\(activeSuit)|\(choosing)|\(stock)|\(pile)|\(bank)" }
    init(_ l: Int) {
        super.init(l,3,"疯狂八点  /  Crazy Eights",0xffce6f,0x184855,808)
        resetDeal()
    }
    override func resetDeal() {
        if round == 1 { bank = [0,0,0] }
        let deck = rng.deal(52)
        let count = 4+level
        hands = (0..<3).map { Array(deck[($0*count)..<($0*count+count)]).sorted() }
        stock = Array(deck.dropFirst(3*count))
        if let i = stock.firstIndex(where: { $0%13 != 7 }) {
            pile = [stock.remove(at:i)]
        }
        activeSuit = (pile.last ?? 0)/13; choosing = false; passCount = 0; cursor = 0
        message = "跟花或跟点；打出 8 可自由宣布下一门花色。"
        refresh()
    }
    func refresh() {
        labels = ["我","露娜","奥托"].enumerated().map { "\($0.element)   \((bank[$0.offset])) 分" }
        score = bank[0]; badge = "首达 \(target) 分   ·   余牌 \(stock.count)"
        spread = Array(pile.suffix(3))
    }
    override func tableau(_ c: Canvas) {
        super.tableau(c)
        c.rect(700,200,108,63,0x143943)
        c.text("当前花色",714,204,13,ink)
        c.text(suits12[activeSuit],735,222,28,0xfff0cc)
    }
    func legal(_ card: Int) -> Bool { card%13 == 7 || card/13 == activeSuit || card%13 == (pile.last ?? 0)%13 }
    func weight(_ card: Int) -> Int { card%13==7 ? 50 : min(10,card%13+1) }
    func drawOne(_ p: Int) -> Int? {
        if stock.isEmpty, pile.count > 1, let top = pile.popLast() {
            let old = pile
            stock = rng.deal(old.count).map { old[$0] }
            pile = [top]
        }
        guard let card = stock.popLast() else { return nil }
        hands[p].append(card); hands[p].sort(); return card
    }
    func put(_ card: Int,_ p: Int) {
        hands[p].removeAll { $0==card }; pile.append(card); activeSuit = card/13; passCount = 0
    }
    func settlement(_ winner: Int) {
        let balances = hands.map { $0.reduce(0) { $0+weight($1) } }
        bank[winner] += max(1,balances.reduce(0,+) - 3*balances[winner])
        refresh()
        if bank[winner] >= target { finish(winner==0) }
        else { round += 1; resetDeal() }
    }
    func bots() {
        for p in 1...2 {
            var possible = hands[p].filter(legal)
            if possible.isEmpty, let drawn = drawOne(p), legal(drawn) { possible = [drawn] }
            if let card = possible.max(by:{ a,b in
                func value(_ k:Int)->Int {
                    if level > 1 && k%13==7 && hands[p].count > 2 { return -20 }
                    return weight(k)+hands[p].filter { $0/13==k/13 }.count
                }
                return value(a)<value(b)
            }) {
                put(card,p)
                if hands[p].isEmpty { settlement(p); return }
                if card%13==7 {
                    activeSuit = (0..<4).max { a,b in hands[p].filter { $0/13==a }.count < hands[p].filter { $0/13==b }.count } ?? 0
                }
            } else { passCount += 1 }
        }
        if passCount >= 3 && stock.isEmpty && pile.count <= 1 {
            let winner = hands.indices.min { a,b in hands[a].reduce(0){$0+weight($1)} < hands[b].reduce(0){$0+weight($1)} } ?? 0
            settlement(winner); return
        }
        message = "轮到你：跟 \(suits12[activeSuit]) 或跟 \(ranks12[(pile.last ?? 0)%13])。"; refresh()
    }
    override func command(_ i: Int) {
        if choosing {
            guard (0..<4).contains(i) else { return }
            activeSuit = i; choosing = false; bots(); return
        }
        if i == 1 {
            let drawn = drawOne(0)
            if let card = drawn {
                if legal(card) { put(card,0); if card%13==7 { choosing=true; message="点击花色按钮选择下一门。"; refresh(); return } }
                else { passCount += 1 }
            } else { passCount += 1 }
            bots(); return
        }
        guard i == 0, hands[0].indices.contains(cursor) else { return }
        let card = hands[0][cursor]
        guard legal(card) else { message = "请选择同花、同点或 8，或摸一张牌。"; return }
        put(card,0)
        if hands[0].isEmpty { settlement(0); return }
        if card%13==7 { choosing = true; message = "点选花色；键盘 ← → 选择后按主键。"; suitChoice=0; refresh() }
        else { bots() }
    }
    override func step(_ input: InputFrame) {
        if choosing && !input.pressed.contains(.click) {
            if input.pressed.contains(.left) { suitChoice = (suitChoice+3)%4 }
            if input.pressed.contains(.right) { suitChoice = (suitChoice+1)%4 }
            if input.pressed.contains(.action) { command(suitChoice) }
            else if choosing { message = "宣布花色 \(suits12[suitChoice])  ·  ← → 切换，主键确认" }
        } else { super.step(input) }
    }
}

private struct GinLayout12 {
    var groups: [[Int]]
    var rest: [Int]
    var cost: Int { rest.reduce(0) { $0+min(10,$1%13+1) } }
    static func solve(_ cards:[Int], against:[[Int]] = []) -> GinLayout12 {
        let n = cards.count
        guard n > 0, n <= 11 else { return GinLayout12(groups:[],rest:cards) }
        var candidates = [(mask: Int, value: Int, group: [Int])]()
        func add(_ ids:[Int]) {
            let mask = ids.reduce(0) { $0 | (1 << $1) }
            let group = ids.map { cards[$0] }
            candidates.append((mask,group.reduce(0){$0+min(10,$1%13+1)},group))
        }
        for r in 0..<13 {
            let ids = cards.indices.filter { cards[$0]%13==r }
            if ids.count>=3 {
                add(ids)
                if ids.count==4 { for skip in ids { add(ids.filter { $0 != skip }) } }
            }
        }
        for s in 0..<4 {
            let ids = cards.indices.filter { cards[$0]/13==s }.sorted { cards[$0]<cards[$1] }
            for a in ids.indices {
                var b = a+1
                while b<ids.count && cards[ids[b]]==cards[ids[b-1]]+1 {
                    if b-a>=2 { add(Array(ids[a...b])) }
                    b += 1
                }
            }
        }
        // Enumerate disjoint melds. Ten cards keep the search small.
        var best = GinLayout12(groups:[],rest:cards)
        func lay(_ available:[Int],_ targets:[[Int]]) -> [Int] {
            var result = available
            for (j,group) in targets.enumerated() {
                guard let first=group.first, let low=group.min(), let high=group.max() else { continue }
                let same = group.allSatisfy { $0%13 == first%13 }
                for card in available where same ? card%13==first%13 : (card/13==first/13 && (card==low-1 || card==high+1)) {
                    var ext = targets; ext[j].append(card)
                    let tail = lay(available.filter { $0 != card },ext)
                    if tail.reduce(0,{$0+min(10,$1%13+1)}) < result.reduce(0,{$0+min(10,$1%13+1)}) { result=tail }
                }
            }
            return result
        }
        func visit(_ start:Int,_ used:Int,_ groups:[[Int]]) {
            var rest = cards.indices.filter { used & (1 << $0) == 0 }.map { cards[$0] }
            if !against.isEmpty { rest=lay(rest,against) }
            let v = GinLayout12(groups:groups,rest:rest)
            if v.cost < best.cost { best=v }
            guard start<candidates.count else { return }
            for i in start..<candidates.count where used & candidates[i].mask == 0 {
                visit(i+1,used|candidates[i].mask,groups+[candidates[i].group])
            }
        }
        visit(0,0,[])
        return best
    }
}

private final class Gin12: Felt12 {
    var stock=[Int](), waste=[Int]()
    var drawing=true
    var locked:Int?
    var points=[0,0]
    var layout=GinLayout12(groups:[],rest:[])
    var lastRound=""
    var target:Int { [25,50,100][level-1] }
    override var details:String { "\(stock)|\(waste)|\(drawing)|\(points)|\(locked ?? -1)" }
    override var commands:[String] { drawing ? ["摸暗牌 · 主键","取弃牌 · 副键"] : ["弃牌 · 主键","弃牌并敲牌 · 副键"] }
    init(_ l:Int) {
        super.init(l,2,"拉米牌  /  Gin Rummy",0xe8c67d,0x234333,509)
        resetDeal()
    }
    override func resetDeal() {
        if round==1 { points=[0,0]; lastRound="" }
        let deck=rng.deal(52)
        hands=[Array(deck[0..<10]).sorted(),Array(deck[10..<20]).sorted()]
        stock=Array(deck.dropFirst(21)); waste=[deck[20]]
        drawing=true; locked=nil; cursor=0
        message = (lastRound.isEmpty ? "" : lastRound+"  ·  ")+"取一张暗牌或明牌。"
        refresh()
    }
    func refresh() {
        layout=GinLayout12.solve(hands[0]); spread=Array(waste.suffix(1)); score=points[0]
        labels=["我   \(points[0]) 分   ·   散牌 \(layout.cost) 点","庄家   \(points[1]) 分"]
        badge="目标 \(target) 分   ·   暗牌 \(stock.count)"
    }
    override func tableau(_ c:Canvas) {
        c.rect(360,190,58,80,ink); c.rect(363,193,52,74,0x456d58)
        for i in 0..<5 { c.line(369,204+Double(i)*9,406,225+Double(i)*9,1,ink) }
        c.text("暗牌",369,273,14,ink)
        if let card=waste.last { paintCard(c,card,457+Double(dealMotion),190,58,80) }
        c.text("弃牌",463,273,14,ink)
        let combos=layout.groups.map { $0.map(face12).joined(separator:" ") }
        for (i,s) in combos.prefix(3).enumerated() { c.text(s,590,192+Double(i*25),15,0xffecd7) }
    }
    func settle(_ who:Int) {
        let mine=GinLayout12.solve(hands[who])
        let other=GinLayout12.solve(hands[1-who],against:mine.cost==0 ? [] : mine.groups)
        let winner:Int, earned:Int
        if mine.cost==0 { winner=who; earned=25+other.cost }
        else if mine.cost<other.cost { winner=who; earned=other.cost-mine.cost }
        else { winner=1-who; earned=25+mine.cost-other.cost }
        points[winner]+=earned
        lastRound=(winner==0 ? "你" : "庄家")+"上局 +\(earned)"
        refresh()
        if points[winner]>=target { finish(winner==0) }
        else { round+=1; resetDeal() }
    }
    func discardPlan(_ hand:[Int],_ block:Int?) -> (Int,Int)? {
        var best:(Int,Int)?
        for card in hand where card != block {
            let value=GinLayout12.solve(hand.filter { $0 != card }).cost
            if let (old,oldCost)=best {
                if value<oldCost || (value==oldCost && min(10,card%13+1)>min(10,old%13+1)) { best=(card,value) }
            } else { best=(card,value) }
        }
        return best
    }
    func opponent() {
        if stock.count<=2 { lastRound="牌堆仅余两张，本局和牌"; round+=1; resetDeal(); return }
        let old=GinLayout12.solve(hands[1]).cost
        var blocked:Int?
        if let top=waste.last, let plan=discardPlan(hands[1]+[top],top), plan.1<old {
            blocked=waste.popLast(); hands[1].append(top)
        } else if let card=stock.popLast() { hands[1].append(card) }
        guard let (card,cost)=discardPlan(hands[1],blocked) else { return }
        hands[1].removeAll{$0==card}; waste.append(card)
        if cost <= [3,7,10][level-1] { settle(1); return }
        if stock.count<=2 { lastRound="牌堆仅余两张，本局和牌"; round+=1; resetDeal(); return }
        drawing=true; locked=nil; message="庄家弃 \(face12(card))；从暗牌或弃牌堆取一张。"; refresh()
    }
    override func command(_ i:Int) {
        guard (0...1).contains(i) else {return}
        if drawing {
            let card:Int?
            if i==0 { card=stock.popLast(); locked=nil }
            else { card=waste.popLast(); locked=card }
            guard let card else {return}
            hands[0].append(card); hands[0].sort(); cursor=hands[0].firstIndex(of:card) ?? 0
            drawing=false; message="选一张弃牌；剩余散牌 ≤10 点可敲牌，0 点为金牌。"; refresh()
        } else {
            guard hands[0].indices.contains(cursor) else {return}
            let card=hands[0][cursor]
            guard card != locked else {message="刚取的明牌不可原样弃回。";return}
            let rest=hands[0].filter{$0 != card}
            let cost=GinLayout12.solve(rest).cost
            guard i==0 || cost<=10 else {message="弃后散牌 \(cost) 点，超过敲牌上限 10。";return}
            hands[0]=rest; waste.append(card); locked=nil
            if i==1 || cost==0 {settle(0)} else {opponent()}
            clampCursor()
        }
    }
}

private struct Climb12 {
    let kind:Int, high:Int, count:Int
    func beats(_ old: Climb12?) -> Bool {
        guard let old else {return true}
        if kind==14 {return old.kind != 14}
        if kind==13 && old.kind<13 {return true}
        return kind==old.kind && count==old.count && high>old.high
    }
    var name:String {
        ["","单张","对子","三张","三带一","三带二","顺子","连对","飞机","飞机带单","飞机带对","四带二","四带两对","炸弹","王炸"][kind]
    }
    static func read(_ cards:[Int], over previous:Climb12?) -> Climb12? {
        guard !cards.isEmpty else {return nil}
        let groups=Dictionary(grouping:cards,by:id12)
        let keys=groups.keys.sorted(), n=cards.count
        guard let high=keys.last else {return nil}
        func result(_ kind:Int,_ rank:Int) -> Climb12? {
            let play=Climb12(kind:kind,high:rank,count:n)
            return play.beats(previous) ? play : nil
        }
        if keys == [13,14] {return result(14,14)}
        if keys.count==1 {
            if n==4 {return result(13,high)}
            if n<=3 {return result(n,high)}
        }
        let g4=keys.first {groups[$0]?.count==4}
        if let g4 {
            if n==6 {return result(11,g4)}
            if n==8 && keys.count==3 && keys.filter({$0 != g4}).allSatisfy({groups[$0]?.count==2}) {return result(12,g4)}
        }
        let tris=keys.filter{groups[$0]?.count==3}
        if let t=tris.first, tris.count==1 {
            if n==4 {return result(4,t)}
            if n==5 && keys.count==2 {return result(5,t)}
        }
        if high<=11 && high-(keys.first ?? high)+1==keys.count {
            if n>=5 && n==keys.count {return result(6,high)}
            if keys.count>=3 && keys.allSatisfy({groups[$0]?.count==2}) {return result(7,high)}
        }
        // Prefer an unwinged plane on lead. On a response, use the lowest
        // legal core that beats the declared shape of the previous play.
        for kind in 8...10 {
            let perRank = kind - 5
            guard n % perRank == 0 else {continue}
            let width = n / perRank
            guard (2...6).contains(width) else {continue}
            for low in 0...(12-width) {
                let core = low..<(low+width)
                guard core.allSatisfy({groups[$0]?.count == 3}) else {continue}
                let wings = keys.filter { !core.contains($0) }
                if kind == 8 && !wings.isEmpty {continue}
                if kind == 10 && (wings.count != width || !wings.allSatisfy({groups[$0]?.count == 2})) {continue}
                if let play = result(kind,low+width-1) {return play}
            }
        }
        return nil
    }
    static func options(_ hand:[Int], over old:Climb12?) -> [[Int]] {
        let groups=Dictionary(grouping:hand,by:id12), keys=groups.keys.sorted()
        var list=[[Int]]()
        func add(_ cards:[Int]) {
            if read(cards,over:old) != nil {list.append(cards)}
        }
        func kick(_ base:[Int],_ excludes:Set<Int>,_ width:Int,_ pairs:Bool) {
            let rest=keys.filter { !excludes.contains($0) }
            if pairs {
                let use=rest.filter{(groups[$0]?.count ?? 0)>=2}.prefix(width)
                if use.count==width {add(base+use.flatMap{Array((groups[$0] ?? []).prefix(2))})}
            } else {
                let singles=rest.sorted { a,b in
                    let lhs=groups[a]?.count ?? 0, rhs=groups[b]?.count ?? 0
                    return lhs==rhs ? a<b : lhs<rhs
                }.flatMap{groups[$0] ?? []}
                if singles.count>=width {add(base+Array(singles.prefix(width)))}
            }
        }
        for k in keys {
            let g=groups[k] ?? []
            for n in 1...g.count {add(Array(g.prefix(n)))}
            if g.count>=3 {
                kick(Array(g.prefix(3)),[k],1,false)
                kick(Array(g.prefix(3)),[k],1,true)
            }
            if g.count==4 {kick(g,[k],2,false);kick(g,[k],2,true)}
        }
        if hand.contains(52) && hand.contains(53) {add([52,53])}
        for mult in 1...3 {
            let minWidth=[5,3,2][mult-1]
            for low in 0...(12-minWidth) {
                var base=[Int]()
                for hi in low..<12 {
                    guard let g=groups[hi],g.count>=mult else {break}
                    base += g.prefix(mult)
                    let width=hi-low+1
                    if width>=minWidth {
                        add(base)
                        if mult==3 {
                            kick(base,Set(low...hi),width,false)
                            kick(base,Set(low...hi),width,true)
                        }
                    }
                }
            }
        }
        return list
    }
}

private final class Landlord12: Felt12 {
    var reserve=[Int]()
    var landlord=0, bid=0, turn=0, lastSeat=0, passes=0, bombs=0
    var leading:Climb12?
    var auction=true, medals=0
    var calls=[Int]()
    var actions=[0,0,0]
    var previous=""
    override var commands:[String] {auction ? ["叫三分 · 主键","不叫 · 副键","叫一分 · ↓","叫二分"] : ["出牌 · 主键","不出 · 副键","提示选牌 · ↓"]}
    override var details:String {"\(reserve)|\(landlord)|\(bid)|\(turn)|\(passes)|\(lastSeat)|\(bombs)|\(auction)|\(medals)"}
    init(_ l:Int) {
        super.init(l,3,"斗地主  /  Dou Dizhu",0xf8c572,0x744432,301)
        resetDeal()
    }
    override func resetDeal() {
        if round==1 {medals=0;previous=""}
        let deck=rng.deal(54)
        hands=(0..<3).map {i in Array(deck[(i*17)..<(i*17+17)]).sorted { id12($0)<id12($1) }}
        reserve=Array(deck.suffix(3)); auction=true; bid=0; lastSeat=0; passes=0; turn=0; leading=nil
        cursor=0; spread=[]; selected=[]; bombs=0; actions=[0,0,0]; calls=[0,0,0]
        message=previous+"  请选择叫分或不叫；最高叫分者收三张底牌。"; refresh()
    }
    func refresh() {
        labels=(0..<3).map { "\(["你","阿福","金嫂"][$0])   "+(auction ? "竞叫中" : ($0==landlord ? "◆ 地主" : "农民")) }
        badge=auction ? "三人竞地主   ·   底牌 3" : "底分 \(bid)    炸弹 ×\(1 << min(6,bombs))"
    }
    override func tableau(_ c:Canvas) {
        if auction {
            for i in 0..<3 {
                let x=382+Double(i*64)
                c.rect(x,194,54,76,0xffdf9f); c.rect(x+3,197,48,70,0x9e3330)
                c.text("◆",x+13,214,25,ink)
            }
        } else {
            super.tableau(c)
            c.text("底  "+reserve.map(face12).joined(separator:" "),57,172,15,0xffdd9c)
        }
    }
    override func selectCard(_ i:Int) {
        cursor=i; let card=hands[0][i]
        if selected.contains(card) {selected.remove(card)} else {selected.insert(card)}
    }
    func start(_ mine:Int) {
        calls[0]=mine; bid=mine; landlord=0
        for p in 1...2 where bid<3 {
            let h=hands[p]
            let strength=h.reduce(0){$0+(id12($1)>=13 ? 3 : id12($1)>=11 ? 1 : 0)}
            let value=strength>=11 ? 3 : strength>=7 ? 2 : strength>=4 ? 1 : 0
            if value>bid {calls[p]=value; bid=value;landlord=p}
        }
        if bid==0 {resetDeal();message="三家都未叫分，重新发牌。";return}
        hands[landlord]+=reserve
        hands[landlord].sort { a,b in id12(a)==id12(b) ? a<b : id12(a)<id12(b) }
        auction=false; turn=landlord; lastSeat=landlord; refresh(); advance()
    }
    func choose(_ p:Int) -> [Int]? {
        let options=Climb12.options(hands[p],over:leading)
        let groups=Dictionary(grouping:hands[p],by:id12)
        let partner = leading != nil && p != landlord && lastSeat != landlord
        if partner && hands[lastSeat].count<=3 && !options.contains(where:{$0.count==hands[p].count}) {return nil}
        func cost(_ cards:[Int]) -> Int {
            guard let key=Climb12.read(cards,over:leading) else {return Int.max}
            if cards.count==hands[p].count {return -10000}
            var value=key.high*(leading==nil ? 2 : 7)-cards.count*(leading==nil ? 15 : 1)
            if key.kind>=13 {value+=hands[(p+1)%3].count<=2 ? 35 : 240}
            if level>=2 {
                let used=Dictionary(grouping:cards,by:id12)
                for (k,group) in used {
                    if (groups[k]?.count ?? 0)>group.count {value += (groups[k]?.count==4 ? 120 : 14)}
                }
            }
            return value
        }
        let best=options.min { cost($0)<cost($1) }
        if partner,let best, best.count != hands[p].count, let key=Climb12.read(best,over:leading),key.high>=11 {return nil}
        return best
    }
    func apply(_ cards:[Int],_ p:Int) {
        if cards.isEmpty {
            passes+=1
            turn=(p+1)%3
            if passes==2 {leading=nil;spread=[];turn=lastSeat;passes=0}
            return
        }
        guard let move=Climb12.read(cards,over:leading) else {return}
        let used=Set(cards)
        hands[p].removeAll {used.contains($0)}; spread=cards.sorted{ id12($0)<id12($1) }
        actions[p]+=1; leading=move;lastSeat=p;passes=0;turn=(p+1)%3
        if move.kind>=13 {bombs+=1}
        if hands[p].isEmpty {
            let playerWon=(p==landlord)==(landlord==0)
            let spring=p==landlord ? (0..<3).filter{$0 != landlord}.allSatisfy{actions[$0]==0} : actions[landlord]==1
            let reward=bid*(1 << min(8,bombs+(spring ? 1 : 0)))*(landlord==0 ? 2 : 1)
            if playerWon {medals+=1;score+=reward}
            previous=(playerWon ? "上局胜 +" : "上局负 −")+String(reward)+(spring ? " 春天" : "")
            if round==level*2-1 {finish(medals>round/2)}
            else {round+=1;resetDeal()}
        }
    }
    func advance() {
        while outcome == .playing && !auction && turn != 0 {
            let seat=turn
            apply(choose(seat) ?? [],seat)
        }
        guard !auction && outcome == .playing else {return}
        if let leading {
            message="上手 \(["你","阿福","金嫂"][lastSeat]) 的\(leading.name)；选同型更大牌，或用炸弹。"
        } else {message="你领牌；点击或 ↑ 选牌，主键出牌，↓ 可提示。"}
    }
    override func command(_ i:Int) {
        if auction {if [3,0,1,2].indices.contains(i) {start([3,0,1,2][i])};return}
        if i==2 {
            selected=Set(choose(0) ?? []);message=selected.isEmpty ? "无合适牌型，可不出。" : "已选建议牌，按主键确认。";return
        }
        if i==1 {
            guard leading != nil else {message="你是领牌方，必须先出牌。";return}
            selected=[];apply([],0);advance();return
        }
        guard i==0 else {return}
        var cards=Array(selected)
        if cards.isEmpty, hands[0].indices.contains(cursor) {cards=[hands[0][cursor]]}
        guard Climb12.read(cards,over:leading) != nil else {message="牌型或大小不符；↓ 选择可出的组合。";return}
        selected=[];apply(cards,0);clampCursor();advance()
    }
}

enum TrickTables12 {
    static let all: [Cartridge] = [
        Cartridge("pack12-01","斗地主","Dou Dizhu","纸牌桌游","竞叫地主。← → 移动，↑ 或点击选牌，主键出牌、副键不出，↓ 提示。三个级别采用一局、三局和五局制。",make:{Landlord12($0)},demo:{ t in
            if t==2 || t==24 || t==54 || t==84 || t==108 {return InputFrame(pressed:[.action])}
            if t==21 || t==51 || t==81 || t==105 {return InputFrame(pressed:[.down])}
            return InputFrame()
        }),
        Cartridge("pack12-07","红心大战","Hearts","纸牌桌游","点击或 ↑ 选三张传牌；← → 选牌，主键出牌。跟花、避开红心与黑桃 Q，全收让对手各罚 26 分。",make:{Hearts12($0)},demo:{ t in
            if [2,8,14].contains(t) {return InputFrame(pressed:[.up])}
            if [5,11].contains(t) || (t>22 && t%6==0) {return InputFrame(pressed:[.right])}
            if t==19 || (t>22 && t%6==2) {return InputFrame(pressed:[.action])}
            return InputFrame()
        }),
        Cartridge("pack12-08","疯狂八点","Crazy Eights","纸牌桌游","同花或同点出牌，八点可改花色；主键出牌，副键摸牌。先清空手牌收取对手牌点。",make:{Eights12($0)},demo:{ t in
            if t==2 || t%19==7 {return InputFrame(pressed:[.alt])}
            if t%7==4 {return InputFrame(pressed:[.right])}
            if t%7==6 {return InputFrame(pressed:[.action])}
            return InputFrame()
        }),
        Cartridge("pack12-09","拉米牌","Gin Rummy","纸牌桌游","主键摸暗牌或弃牌，副键取明牌或弃后敲牌。三同点或同花顺组成组合，散牌至多 10 点可敲牌。",make:{Gin12($0)},demo:{ t in
            if t%16==2 || t%16==9 {return InputFrame(pressed:[.action])}
            if t%16==6 {return InputFrame(pressed:[.left])}
            return InputFrame()
        })
    ]
}
