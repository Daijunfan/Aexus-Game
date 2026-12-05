import Foundation
import OldGamesArcadeCore

enum Parlor12 {
    static let all: [Cartridge] = [
        Cartridge("pack12-10", "捞鱼", "Go Fish", "纸牌桌游", "左右选点数，上下换对手，空格索牌。集齐同点数四张得一册，册数最多获胜。", make: { FishParlor($0) }, demo: { t in
            InputFrame(pressed: t == 4 ? [.right] : (t % 23 == 8 ? [.action] : []))
        }),
        Cartridge("pack12-11", "小丑牌", "Old Maid", "纸牌桌游", "左右挑选下家的一张暗牌，空格抽取。同点成对弃掉，最后持有小丑的人输。", make: { MaidParlor($0) }, demo: { t in
            InputFrame(pressed: t == 5 ? [.right] : (t % 31 == 10 ? [.action] : []))
        }),
        Cartridge("pack12-12", "板球纸牌", "Cribbage", "纸牌桌游", "左右选牌，空格先选两张进庄家底牌，再依次出牌。十五、三十一、对子与顺子得分。", make: { CribParlor($0) }, demo: { t in
            InputFrame(pressed: [5, 18, 40, 68, 93, 112].contains(t) ? [.action] : (t == 10 ? [.right] : []))
        }),
        Cartridge("pack12-13", "快艇骰子", "Yahtzee", "纸牌桌游", "左右选骰，空格锁骰；副键重掷。上下选计分类别，计分区内空格入账。鼠标可直接点锁骰、重掷或记分。", make: { DiceParlor($0) }, demo: { t in
            InputFrame(pressed: t == 4 || t == 56 ? [.action] : (t == 12 || t == 28 ? [.alt] : (t == 43 ? [.down] : [])))
        })
    ]
}

private let parlorCream: UInt32 = 0xffebc2
private let parlorInk: UInt32 = 0x192330
private let parlorGold: UInt32 = 0xffc352
private let parlorRanks = ["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
private func parlorName(_ p: Int) -> String {
    ["你", "阿棠", "小岚", "老乔"][min(3, max(0,p))]
}
private func parlorStep(_ i: InputFrame) -> Int {
    (i.pressed.contains(.right) ? 1 : 0) - (i.pressed.contains(.left) ? 1 : 0)
}
private func parlorIndex(_ value: Int, _ count: Int) -> Int {
    guard count > 0 else { return 0 }
    return ((value % count) + count) % count
}
private func parlorSorted(_ hand: [Int]) -> [Int] {
    hand.sorted { ($0 % 13, $0 / 13) < ($1 % 13, $1 / 13) }
}
private func parlorWin(_ c: Canvas, _ outcome: Outcome, _ detail: String) {
    guard outcome != .playing else { return }
    c.rect(225, 185, 510, 115, 0x101b2b, 0.97)
    c.rect(225, 185, 510, 3, parlorGold)
    c.text(outcome == .won ? "本桌胜利" : "本桌惜败", 250, 200, 29, parlorCream)
    c.text(detail, 250, 251, 16, 0xb1ccdf)
}
private func parlorHand(_ c: Canvas, _ hand: [Int], _ cursor: Int?, _ y: Double, _ backs: Bool = false) {
    let stride = min(66.0, 820.0 / Double(max(1, hand.count - 1)))
    for (i, card) in hand.enumerated() {
        let chosen = cursor == i
        Table12.card(c, card, 45 + Double(i) * stride, y - (chosen ? 12 : 0), 60, 80, selected: chosen, back: backs)
    }
}
private func parlorHit(_ input: InputFrame, _ count: Int, _ y: Double) -> Int? {
    guard count > 0, input.pressed.contains(.click), input.y >= y-12, input.y <= y+80 else { return nil }
    let stride = min(66.0, 820.0 / Double(max(1, count-1)))
    return (0..<count).reversed().first { i in
        let left = 45 + Double(i) * stride
        return input.x >= left && input.x < left+60
    }
}
private final class FishParlor: ArcadeGame {
    private let level: Int
    private var rng: TableRNG12
    private var pond: [Int]
    private var hands: [[Int]]
    private var books: [[Int]]
    private var known: [Set<Int>]
    private var turn = 0, cursor = 0, rival = 1, delay = 0
    private var message = "挑一种你已有的点数，向对面索牌。"
    var outcome = Outcome.playing
    var score: Int { books[0].count * 100 }
    var stateKey: String { "\(hands)|\(pond)|\(books)|\(turn)" }

    init(_ setting: Int) {
        let level = min(3,max(1,setting))
        self.level = level
        var r = TableRNG12(seed: 251 + level * 83)
        pond = r.shuffled(Array(0..<52))
        rng = r
        hands = Array(repeating: [],count: level + 1)
        books = hands
        known = Array(repeating: [],count: level+1)
        for _ in 0..<(level == 1 ? 7 : 5) {
            for p in hands.indices {
                if let card = pond.popLast() { hands[p].append(card) }
            }
        }
        for p in hands.indices { collect(p) }
    }
    private func collect(_ p: Int) {
        var ranks = Array(repeating: 0,count: 13)
        for card in hands[p] { ranks[card % 13] += 1 }
        for rank in ranks.indices where ranks[rank] == 4 {
            hands[p].removeAll { $0 % 13 == rank }
            books[p].append(rank)
            known[p].remove(rank)
        }
        hands[p] = parlorSorted(hands[p])
    }
    private var choices: [Int] { Array(Set(hands[turn].map { $0 % 13 })).sorted() }
    private var opponents: [Int] { hands.indices.filter { $0 != turn && !hands[$0].isEmpty } }
    private func advance() { turn = (turn + 1) % hands.count; delay = 0 }
    private func ask(_ rank: Int, _ q: Int) {
        known[turn].insert(rank)
        let matches = hands[q].filter { $0 % 13 == rank }
        var replay = !matches.isEmpty
        if replay {
            hands[q].removeAll { $0 % 13 == rank }
            known[q].remove(rank)
            hands[turn].append(contentsOf: matches)
            message = "\(parlorName(turn)) 向 \(parlorName(q)) 要到 \(matches.count) 张 \(parlorRanks[rank])，可以再问。"
        } else {
            known[q].remove(rank)
            let caught = pond.popLast()
            if let caught { hands[turn].append(caught); replay = caught % 13 == rank }
            message = "\(parlorName(turn)) 向 \(parlorName(q)) 要 \(parlorRanks[rank]) 扑空。"
            if caught != nil { message += replay ? " 钓中同点，再来！" : " 从池中摸一张。" }
        }
        collect(turn)
        if !replay { advance() }
        delay = 0
        cursor = 0
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if books.reduce(0, { $0 + $1.count }) == 13 {
            outcome = books[0].count >= (books.map(\.count).max() ?? 0) ? .won : .lost
            return
        }
        if hands[turn].isEmpty {
            if let card = pond.popLast() { hands[turn].append(card) }
            else { advance(); return }
        }
        let targets = opponents
        guard let first = targets.first else {
            if let card = pond.popLast() { hands[turn].append(card); collect(turn) }
            return
        }
        let ranks = choices
        guard !ranks.isEmpty else { return }
        if turn == 0 {
            if !targets.contains(rival) { rival = first }
            let change = (input.pressed.contains(.down) ? 1 : 0) - (input.pressed.contains(.up) ? 1 : 0)
            rival = targets[parlorIndex((targets.firstIndex(of: rival) ?? 0) + change,targets.count)]
            cursor = parlorIndex(cursor + parlorStep(input),ranks.count)
            if let hit = parlorHit(input,ranks.count,374) { cursor = hit; ask(ranks[hit],rival) }
            else if input.pressed.contains(.action) { ask(ranks[cursor],rival) }
            else if input.pressed.contains(.click), input.y >= 72, input.y < 158,
                    let pick = targets.first(where: { input.x >= Double($0-1)*301+37 && input.x < Double($0-1)*301+312 }) { rival = pick }
        } else {
            delay += 1
            guard delay >= 48 else { return }
            let shuffled = rng.shuffled(ranks)
            let randomTargets = rng.shuffled(targets)
            for rank in shuffled where level >= 2 {
                if let p = targets.first(where: { known[$0].contains(rank) }) { ask(rank,p); return }
            }
            ask(shuffled.first ?? ranks[0],randomTargets.first ?? first)
        }
    }
    func draw(_ c: Canvas) {
        Table12.felt(c,"捞鱼   /   GO FISH","第 \(level) 桌  ·  \(hands.count) 人",0x1c987f)
        for p in 1..<hands.count {
            let x = 37.0 + Double(p-1)*301
            c.rect(x,72,275,79,turn == 0 && rival == p ? 0x287a69 : 0x194956)
            c.text("\(parlorName(p))    \(hands[p].count) 张", x+15,82,18,parlorCream)
            c.text("已成册   \(books[p].count)", x+15,111,15,0xaddbca)
        }
        for i in 0..<7 {
            let x = 74.0 + Double(i)*125
            c.line(x,260,x+42,252,2,0x67b5b7,0.45)
            c.line(x+42,252,x+77,258,2,0x67b5b7,0.45)
        }
        c.circle(459,211,25,0xe19845); c.circle(479,211,19,0xf4b960)
        c.line(432,211,417,193,7,0xd99548); c.line(432,211,417,226,7,0xd99548)
        c.circle(486,207,3,parlorInk)
        c.text("鱼池  \(pond.count)", 421,260,19,parlorCream)
        c.text(message,45,304,17,parlorCream)
        let ranks = Array(Set(hands[0].map { $0 % 13 })).sorted()
        let display = ranks.compactMap { rank in hands[0].first(where: { $0 % 13 == rank }) }
        parlorHand(c,display,turn == 0 ? cursor : nil,374)
        let stride = min(66.0,820.0/Double(max(1,display.count-1)))
        for (i,rank) in ranks.enumerated() {
            c.text("×\(hands[0].filter { $0 % 13 == rank }.count)",50+Double(i)*stride,461,15,parlorCream)
        }
        c.text("你的鱼册  \(books[0].map { parlorRanks[$0] }.joined(separator:"  "))",45,497,17,parlorCream)
        parlorWin(c,outcome,"你的鱼册共 \(books[0].count) 本")
    }
}

private final class MaidParlor: ArcadeGame {
    private let level: Int
    private var rng: TableRNG12
    private var hands: [[Int]]
    private var turn = 0, cursor = 0, delay = 0, pairs = 0
    private var lastDraw: Int?, lastPair: Int?
    private var message = "从下家的扇形暗牌中抽一张。"
    var outcome = Outcome.playing
    var score: Int { pairs*20 + (outcome == .won ? 100 : 0) }
    var stateKey: String { "\(hands)|\(turn)|\(pairs)" }
    init(_ setting: Int) {
        let l = min(3,max(1,setting))
        level = l
        var gen = TableRNG12(seed: 533 + 51*l)
        let deck = gen.shuffled(Array(0..<52) + [52])
        rng = gen
        hands = Array(repeating: [],count: l+1)
        for (i,v) in deck.enumerated() { hands[i % (l+1)].append(v) }
        for p in hands.indices {
            var singles = [Int]()
            for card in hands[p] {
                if card != 52, let i = singles.firstIndex(where: { $0 != 52 && $0 % 13 == card % 13 }) {
                    singles.remove(at:i); if p == 0 { pairs += 1 }
                } else { singles.append(card) }
            }
            hands[p] = rng.shuffled(singles)
        }
    }
    private var next: Int? {
        for d in 1..<hands.count {
            let p = (turn + d) % hands.count
            if !hands[p].isEmpty { return p }
        }
        return nil
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if hands[0].isEmpty { outcome = .won; return }
        guard let target = next else { outcome = turn == 0 ? .lost : .won; return }
        if hands[turn].isEmpty { turn = target; return }
        let count = hands[target].count
        var index: Int
        if turn == 0 {
            cursor = parlorIndex(cursor+parlorStep(input),count)
            if let hit = parlorHit(input,count,198) { cursor = hit }
            else if !input.pressed.contains(.action) { return }
            index = cursor
        } else {
            delay += 1
            guard delay >= 38 else { return }
            index = rng.shuffled(Array(0..<count)).first ?? 0
        }
        let card = hands[target].remove(at:index)
        lastDraw = turn == 0 || target == 0 ? card : nil
        lastPair = nil
        if card != 52, let m = hands[turn].firstIndex(where: { $0 != 52 && $0 % 13 == card % 13 }) {
            hands[turn].remove(at:m)
            lastPair = card
            if turn == 0 { pairs += 1 }
            message = "\(parlorName(turn)) 配成一对 \(parlorRanks[card % 13])，放入弃牌区。"
        } else {
            hands[turn].append(card)
            message = "\(parlorName(turn)) 留下一张牌。"
        }
        let reshuffled = rng.shuffled(hands[turn])
        hands[turn] = reshuffled
        turn = target
        delay = 0; cursor = 0
        if hands[0].isEmpty { outcome = .won }
        else if hands[0].count == 1 && hands.dropFirst().allSatisfy({ $0.isEmpty }) { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        Table12.felt(c,"小丑牌   /   OLD MAID","假面舞会  ·  \(hands.count) 人桌",0x95659b)
        for i in 0..<19 {
            let x = Double(i)*54
            c.line(x,61,x+26,77,2,0xca9d64,0.6)
            c.line(x+26,77,x+54,61,2,0xca9d64,0.6)
        }
        for p in hands.indices {
            c.text("\(parlorName(p))    \(hands[p].count) 张",45+Double(p)*222,94,18,turn == p ? parlorGold : parlorCream)
        }
        let victim = next ?? turn
        c.text("\(parlorName(turn)) 抽取 \(parlorName(victim)) 的暗牌",45,149,21,parlorCream)
        parlorHand(c,hands[victim],turn == 0 ? cursor : nil,198,true)
        c.rect(37,298,878,45,0x301e40)
        c.text(message,50,308,17,parlorCream)
        c.text("你的手牌",45,357,18,parlorGold)
        parlorHand(c,parlorSorted(hands[0].filter { $0 < 52 }) + hands[0].filter { $0 == 52 },nil,395)
        let reveal = lastDraw.map { $0 == 52 ? "小丑" : parlorRanks[$0 % 13] } ?? "暗牌"
        c.text("最近抽取   \(reveal)       配对   \(pairs)",45,498,17,parlorCream)
        parlorWin(c,outcome,outcome == .won ? "你已脱手，小丑没有留下。" : "最后的假面留在你手中。")
    }
}

private final class CribParlor: ArcadeGame {
    private let level: Int, target: Int
    private var rng: TableRNG12
    private var dealer = 1, turn = 0, cursor = 0, delay = 0, phase = 0, total = 0
    private var piles = [[Int](),[Int]()], kept = [[Int](),[Int]()]
    private var tally = [0,0], passed = [false,false], line = [Int](), crib = [Int]()
    private var deck = [Int](), cut = 0, lastPlayer: Int?
    private var note = "先挑两张弃给庄家的底牌。"
    var outcome = Outcome.playing
    var score: Int { tally[0] }
    var stateKey: String { "\(piles)|\(kept)|\(crib)|\(line)|\(tally)|\(turn)|\(phase)|\(total)" }
    init(_ setting: Int) {
        let l = min(3,max(1,setting))
        level = l; target = [31,61,121][l-1]
        rng = TableRNG12(seed: 3251 + l*71)
        deal()
    }
    private func deal() {
        deck = rng.shuffled(Array(0..<52))
        piles = [parlorSorted(Array(deck.prefix(6))),parlorSorted(Array(deck.dropFirst(6).prefix(6)))]
        deck = Array(deck.dropFirst(12))
        phase = 0; turn = 0; cursor = 0; delay = 0
        crib = []; kept = [[],[]]; resetCount()
        note = "各弃两张给庄家（\(parlorName(dealer))）的底牌。"
    }
    private func resetCount() { total = 0; line = []; passed = [false,false]; lastPlayer = nil }
    private func val(_ card: Int) -> Int { min(10,card%13+1) }
    private func combinations(_ cards: [Int]) -> Int {
        let ranks = cards.map { $0 % 13 }
        var tally = Array(repeating:0,count:13)
        var ways = Array(repeating:0,count:16)
        ways[0] = 1
        for (i,rank) in ranks.enumerated() {
            tally[rank] += 1
            let value = val(cards[i])
            for n in stride(from: 15,through:value,by:-1) { ways[n] += ways[n-value] }
        }
        var result = 2*ways[15] + tally.reduce(0) { $0 + $1*($1-1) }
        var run = 0, multiplicity = 1
        for count in tally + [0] {
            if count > 0 { run += 1; multiplicity *= count }
            else { if run >= 3 { result += run*multiplicity }; run = 0; multiplicity = 1 }
        }
        return result
    }
    private func handPoints(_ four: [Int], _ starter: Int, isCrib: Bool) -> Int {
        var points = combinations(four + [starter])
        if let first = four.first, four.count == 4, four.allSatisfy({ $0/13 == first/13 }) {
            if starter/13 == first/13 { points += 5 } else if !isCrib { points += 4 }
        }
        if four.contains(where:{ $0%13 == 10 && $0/13 == starter/13 }) { points += 1 }
        return points
    }
    private func award(_ p: Int, _ n: Int) {
        guard outcome == .playing else { return }
        tally[p] += n
        if tally[p] >= target { outcome = p == 0 ? .won : .lost }
    }
    private func startPlay() {
        let six = piles[1]
        guard six.count == 6, let starter = deck.first else { return }
        var best = Int.min, take = (0,1)
        for i in 0..<5 {
            for j in (i+1)..<6 {
                let four = six.indices.filter { $0 != i && $0 != j }.map { six[$0] }
                let extras = [six[i],six[j]]
                var value = 8*combinations(four)
                if level >= 2 {
                    value = 0
                    for rank in 0..<13 { value += combinations(four + [rank]) }
                    let chance = extras.reduce(0) { $0 + ($1 % 13 == 4 ? 4 : 0) } + combinations(extras)
                    value += (dealer == 1 ? 1 : -1)*chance*5
                }
                if value > best { best = value; take = (i,j) }
            }
        }
        crib.append(six[take.0]); crib.append(six[take.1])
        piles[1] = six.indices.filter { $0 != take.0 && $0 != take.1 }.map { six[$0] }
        kept = piles; cut = starter; turn = 1-dealer; phase = 1; cursor = 0
        note = "翻起始牌 \(parlorRanks[cut%13])。非庄家先出，累计不得超过 31。"
        if cut % 13 == 10 { award(dealer,2); note += " 起始 J，庄家进两格。" }
    }
    private func pegPoints(_ card: Int) -> Int {
        let sum = total + val(card)
        var points = (sum == 15 || sum == 31) ? 2 : 0
        let rank = card % 13
        var streak = 1
        for old in line.reversed() {
            if old%13 != rank { break }
            streak += 1
        }
        points += streak*(streak-1)
        let ranks = (line+[card]).map { $0%13 }
        if ranks.count >= 3 {
            for length in stride(from:ranks.count,through:3,by:-1) {
                let run = Set(ranks.suffix(length))
                if run.count == length, let low = run.min(), let high = run.max(), high-low+1 == length {
                    points += length; break
                }
            }
        }
        return points
    }
    private func scoreHands() {
        let non = 1-dealer
        let a = handPoints(kept[non],cut,isCrib:false)
        let b = handPoints(kept[dealer],cut,isCrib:false)
        let extra = handPoints(crib,cut,isCrib:true)
        award(non,a); award(dealer,b); award(dealer,extra)
        note = "\(parlorName(non)) 手牌 +\(a)    \(parlorName(dealer)) 手牌 +\(b)    底牌 +\(extra)"
        phase = 2; cursor = 0
    }
    private func settle(_ p: Int) {
        if piles.allSatisfy({ $0.isEmpty }) {
            if total != 31, let lastPlayer { award(lastPlayer,1) }
            if outcome == .playing { scoreHands() }
            return
        }
        if total == 31 || (passed[0] || piles[0].isEmpty) && (passed[1] || piles[1].isEmpty) {
            let leader = 1 - (lastPlayer ?? p)
            if total != 31, let lastPlayer { award(lastPlayer,1) }
            resetCount()
            turn = piles[leader].isEmpty ? 1-leader : leader
        } else {
            let next = 1-p
            turn = passed[next] || piles[next].isEmpty ? p : next
        }
        cursor = 0; delay = 0
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if phase == 2 {
            if input.pressed.contains(.action) || input.pressed.contains(.click) {
                dealer = 1-dealer; deal()
            }
            return
        }
        if phase == 0 {
            cursor = parlorIndex(cursor+parlorStep(input),piles[0].count)
            if let i = parlorHit(input,piles[0].count,391) { cursor = i }
            else if !input.pressed.contains(.action) { return }
            guard piles[0].indices.contains(cursor) else { return }
            crib.append(piles[0].remove(at:cursor)); cursor = 0
            if crib.count == 2 { startPlay() }
            return
        }
        let p = turn
        let legal = piles[p].indices.filter { total + val(piles[p][$0]) <= 31 }
        if p == 1 { delay += 1; if delay < 40 { return } }
        guard let first = legal.first else {
            passed[p] = true; note = "\(parlorName(p)) 过牌（Go）。"; settle(p); return
        }
        var index = first
        if p == 0 {
            cursor = parlorIndex(cursor+parlorStep(input),piles[0].count)
            if let i = parlorHit(input,piles[0].count,391) { cursor = i }
            else if !input.pressed.contains(.action) { return }
            guard legal.contains(cursor) else { note = "这张会超过 31，试另一张。"; return }
            index = cursor
        } else {
            func utility(_ i: Int) -> Int {
                let card = piles[1][i]
                let sum = total+val(card)
                let penalty = level > 1 && (sum == 5 || sum == 21) ? 9 : 0
                return pegPoints(card)*20 + val(card)-penalty
            }
            index = legal.max(by: { utility($0) < utility($1) }) ?? first
        }
        let card = piles[p].remove(at:index)
        let points = pegPoints(card)
        line.append(card); total += val(card); lastPlayer = p
        award(p,points)
        note = "\(parlorName(p)) 出 \(parlorRanks[card%13])，累计 \(total)" + (points > 0 ? "，进 \(points) 格。" : "。")
        if outcome == .playing { settle(p) }
    }
    func draw(_ c: Canvas) {
        Table12.felt(c,"板球纸牌   /   CRIBBAGE","终线 \(target)  ·  庄家 \(parlorName(dealer))",0x9f653e)
        c.rect(35,74,886,67,0x9e673f)
        for lane in 0..<2 {
            let y = 90.0 + Double(lane)*28
            for peg in 0...30 {
                c.circle(60+Double(peg)*24,y,2.5,0x462d2a)
            }
            let pos = min(1,Double(tally[lane])/Double(target))
            c.circle(60+pos*720,y,7,lane == 0 ? 0xffce65 : 0x92dbd1)
            c.text("\(parlorName(lane))  \(tally[lane])",800,y-9,15,parlorCream)
        }
        if phase > 0 {
            Table12.card(c,cut,42,174,70,99)
            c.text("起始牌",46,278,15,parlorCream)
        } else {
            Table12.slot(c,42,174,70,99,"切牌")
        }
        if phase == 2 {
            c.text("庄家底牌",160,155,16,parlorGold)
            for (i,id) in crib.enumerated() { Table12.card(c,id,160+Double(i)*65,186,57,78) }
            c.text("按空格进入下一手",45,365,18,parlorGold)
        } else if phase == 1 {
            c.text("桌面  \(total) / 31",160,155,17,parlorGold)
            for (i,id) in line.suffix(8).enumerated() { Table12.card(c,id,160+Double(i)*64,186,57,78) }
            c.text("轮到 \(parlorName(turn))",45,346,19,parlorGold)
        } else {
            c.text("底牌区   \(crib.count) / 2",160,155,18,parlorGold)
            for (i,id) in crib.enumerated() { Table12.card(c,id,160+Double(i)*65,186,57,78) }
            c.text("请选择弃入底牌的牌",45,346,19,parlorGold)
        }
        c.text(note,43,305,16,parlorCream)
        parlorHand(c,phase == 2 ? kept[0] : piles[0],phase == 0 || phase == 1 && turn == 0 ? cursor : nil,391)
        c.text("对手剩牌  \(piles[1].count)      你的分数  \(tally[0])",46,493,16,parlorCream)
        parlorWin(c,outcome,"最终钉位   \(tally[0])  ·  \(tally[1])")
    }
}

private final class DiceParlor: ArcadeGame {
    private static let categories = ["一点","二点","三点","四点","五点","六点","三条","四条","葫芦","小顺","大顺","快艇","机会"]
    private let level: Int
    private var rng: TableRNG12
    private var dice = [1,1,1,1,1], holds = Set<Int>()
    private var sheets = Array(repeating: Array<Int?>(repeating:nil,count:13),count:2)
    private var extra = [0,0], throwsLeft = 2, focus = 0, category = 0, face = 0
    private var note = "每回合掷骰至多三次，再选一格计分。"
    var outcome = Outcome.playing
    var score: Int { points(0) }
    var stateKey: String { "\(dice)|\(holds.sorted())|\(sheets)|\(extra)|\(throwsLeft)" }
    init(_ setting: Int) {
        let l = min(3,max(1,setting))
        level = l; rng = TableRNG12(seed: 901 + l * 141)
        for i in dice.indices { dice[i] = roll() }
    }
    private func roll() -> Int { rng.shuffled([1,2,3,4,5,6]).first ?? 1 }
    private func points(_ p: Int) -> Int {
        let upper = sheets[p].prefix(6).compactMap { $0 }.reduce(0,+)
        return sheets[p].compactMap { $0 }.reduce(0,+) + extra[p] + (upper >= 63 ? 35 : 0)
    }
    private func joker(_ values: [Int], _ p: Int) -> Bool {
        Set(values).count == 1 && sheets[p][11] == 50
    }
    private func allowed(_ values: [Int], _ p: Int) -> [Int] {
        let open = sheets[p].indices.filter { sheets[p][$0] == nil }
        guard joker(values,p), let same = values.first else { return open }
        if open.contains(same-1) { return [same-1] }
        let lower = open.filter { $0 >= 6 }
        return lower.isEmpty ? open : lower
    }
    private func value(_ cat: Int, _ values: [Int], _ p: Int) -> Int {
        if cat < 6 { return values.filter { $0 == cat+1 }.count*(cat+1) }
        let counts = (1...6).map { face in values.filter { $0 == face }.count }
        let size = counts.max() ?? 0, sum = values.reduce(0,+)
        var run = 0, longest = 0
        for n in counts { run = n > 0 ? run+1 : 0; longest = max(longest,run) }
        let wild = joker(values,p)
        switch cat {
        case 6: return size >= 3 ? sum : 0
        case 7: return size >= 4 ? sum : 0
        case 8: return (counts.contains(3) && counts.contains(2)) || wild ? 25 : 0
        case 9: return longest >= 4 || wild ? 30 : 0
        case 10: return longest >= 5 || wild ? 40 : 0
        case 11: return size == 5 ? 50 : 0
        default: return sum
        }
    }
    private func mark(_ cat: Int, _ values: [Int], _ p: Int) {
        let bonus = joker(values,p), award = value(cat,values,p)
        sheets[p][cat] = award
        if bonus { extra[p] += 100 }
    }
    private func cpu() {
        var hand = (0..<5).map { _ in roll() }
        for _ in 0..<(level == 1 ? 1 : 2) {
            let legal = allowed(hand,1)
            if legal.contains(where:{ $0 >= 8 && $0 <= 11 && value($0,hand,1) > 0 }) { break }
            let faces = Array(1...6)
            func desire(_ n: Int) -> Int {
                let count = hand.filter { $0 == n }.count
                return count*20 + (sheets[1][n-1] == nil ? n*2 : 0) + n
            }
            let keep = faces.max(by:{ desire($0) < desire($1) }) ?? 6
            var keptIndices = Set(hand.indices.filter { hand[$0] == keep })
            if level == 3 && keptIndices.count <= 2 && (sheets[1][9] == nil || sheets[1][10] == nil) {
                var longest = Set<Int>()
                for low in 1...3 {
                    var unique = Set<Int>(), indexes = Set<Int>()
                    for i in hand.indices where (low..<low+4).contains(hand[i]) {
                        if unique.insert(hand[i]).inserted { indexes.insert(i) }
                    }
                    if indexes.count > longest.count { longest = indexes }
                }
                if longest.count >= 3 { keptIndices = longest }
            }
            for i in hand.indices where !keptIndices.contains(i) { hand[i] = roll() }
        }
        func utility(_ i: Int) -> Int {
            let score = value(i,hand,1)
            if level == 1 { return score }
            if i < 6 { return score - (i+1)*2 + (score >= (i+1)*3 ? 5 : 0) }
            let cost = [11,8,10,12,9,4,17][i-6]
            return score-cost
        }
        if let cat = allowed(hand,1).max(by:{ utility($0) < utility($1) }) {
            let n = value(cat,hand,1)
            mark(cat,hand,1)
            note = "对手选了「\(Self.categories[cat])」得 \(n) 分。"
        }
    }
    private func commit() {
        guard allowed(dice,0).contains(category) else { note = "请选择空格。额外快艇须先填写相同点数。"; return }
        let amount = value(category,dice,0)
        mark(category,dice,0); cpu()
        note = "你记下 \(amount) 分；" + note
        if sheets[0].allSatisfy({ $0 != nil }) { outcome = points(0) >= points(1) ? .won : .lost; return }
        for i in dice.indices { dice[i] = roll() }
        holds.removeAll(); focus = 0; throwsLeft = 2
        category = allowed(dice,0).first ?? 0
    }
    private func reroll() {
        guard throwsLeft > 0, holds.count < 5 else { note = throwsLeft == 0 ? "本回合掷骰完毕，请选计分格。" : "五枚均已锁住。"; return }
        for i in dice.indices where !holds.contains(i) { dice[i] = roll() }
        throwsLeft -= 1
        note = throwsLeft > 0 ? "还可重掷一次，或直接入账。" : "最后一掷，请选计分格。"
    }
    private func toggle(_ i: Int) {
        if holds.contains(i) { holds.remove(i) } else { holds.insert(i) }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if input.pressed.contains(.click) {
            for i in dice.indices {
                let x = 67.0 + Double(i)*87
                if input.y >= 177 && input.y < 249 && input.x >= x && input.x < x+67 {
                    face = i; focus = 0; toggle(i); return
                }
            }
            if input.x >= 145 && input.x < 405 && input.y >= 289 && input.y < 342 { reroll(); return }
            for i in Self.categories.indices {
                let y = 99.0 + Double(i)*29
                if input.x >= 546 && input.x <= 921 && input.y >= y && input.y < y+28 {
                    category = i; focus = 1; commit(); return
                }
            }
        }
        let dx = parlorStep(input)
        if dx != 0 { focus = 0; face = parlorIndex(face+dx,5) }
        let dy = (input.pressed.contains(.down) ? 1 : 0) - (input.pressed.contains(.up) ? 1 : 0)
        if dy != 0 {
            let entries = allowed(dice,0)
            if !entries.isEmpty {
                let base = entries.firstIndex(of:category) ?? 0
                category = entries[parlorIndex(base+(focus == 0 ? 0 : dy),entries.count)]
            }
            focus = 1
        }
        if input.pressed.contains(.alt) { reroll() }
        if input.pressed.contains(.action) {
            if focus == 1 { commit() } else { toggle(face) }
        }
    }
    private func die(_ c: Canvas, _ i: Int) {
        let x = 67.0 + Double(i)*87, y = 177.0
        c.rect(x-3,y-3,73,73,focus == 0 && face == i ? parlorGold : 0x46788a)
        c.rect(x,y,67,67,holds.contains(i) ? 0xe5b66c : 0xf4eada)
        let n = dice[i]
        let positions: [(Int,Int)]
        switch n {
        case 1: positions = [(1,1)]
        case 2: positions = [(0,2),(2,0)]
        case 3: positions = [(0,2),(1,1),(2,0)]
        case 4: positions = [(0,0),(0,2),(2,0),(2,2)]
        case 5: positions = [(0,0),(0,2),(1,1),(2,0),(2,2)]
        default: positions = [(0,0),(0,1),(0,2),(2,0),(2,1),(2,2)]
        }
        for p in positions { c.circle(x+16+Double(p.0)*17,y+16+Double(p.1)*17,5.3,parlorInk) }
        if holds.contains(i) { c.text("锁定",x+14,y+76,15,parlorGold) }
    }
    func draw(_ c: Canvas) {
        Table12.felt(c,"快艇骰子   /   YAHTZEE","第 \(level) 桌  ·  13 轮",0x458296)
        c.rect(35,80,486,322,0x193a4b)
        c.rect(43,88,470,306,0x275e69)
        c.text("骰盘",65,106,23,parlorCream)
        c.text("第 \(min(13,sheets[0].compactMap { $0 }.count+1)) 轮",411,111,16,parlorCream)
        for i in dice.indices { die(c,i) }
        c.rect(145,289,260,53,throwsLeft > 0 ? 0x194455 : 0x45575b)
        c.text("重掷     余 \(throwsLeft) 次",202,303,19,parlorCream)
        c.text("左右选骰 · 空格锁定 · 副键重掷",69,362,15,0xc2d6d3)
        c.rect(546,70,375,420,0xf0e1bd)
        c.text("记分簿",556,73,18,parlorInk)
        c.text("你     对手    可得",727,75,15,parlorInk)
        let legal = allowed(dice,0)
        for i in Self.categories.indices {
            let y = 99.0+Double(i)*29
            if focus == 1 && category == i { c.rect(547,y,373,28,0xedbd68) }
            c.line(549,y+27,918,y+27,1,0xc4af87)
            c.text(Self.categories[i],558,y+3,16,parlorInk)
            c.text(sheets[0][i].map(String.init) ?? "·",731,y+3,15,parlorInk)
            c.text(sheets[1][i].map(String.init) ?? "·",784,y+3,15,parlorInk)
            c.text(legal.contains(i) ? "\(value(i,dice,0))" : "—",847,y+3,15,0x446d63)
        }
        c.text("总分     \(points(0))    /    \(points(1))",46,427,23,parlorGold)
        c.text("上栏满 63 再加 35，额外快艇奖 100。",47,466,16,parlorCream)
        c.text(note,47,504,15,parlorCream)
        parlorWin(c,outcome,"双方记分簿合计   \(points(0)) 比 \(points(1))")
    }
}
