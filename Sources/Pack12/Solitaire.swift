import Foundation
import OldGamesArcadeCore

// Each game supplies its own move generator. The same legal moves drive hit testing,
// keyboard hints, dead-end detection and rule updates.
private enum SolKind: Int, CaseIterable, Sendable {
    case klondike = 2, spider, freecell, pyramid, golf
    var title: String {
        switch self {
        case .klondike: return "纸牌接龙"
        case .spider: return "蜘蛛纸牌"
        case .freecell: return "空当接龙"
        case .pyramid: return "金字塔纸牌"
        case .golf: return "高尔夫纸牌"
        }
    }
    var english: String {
        switch self {
        case .klondike: return "Klondike"
        case .spider: return "Spider Solitaire"
        case .freecell: return "FreeCell"
        case .pyramid: return "Pyramid Solitaire"
        case .golf: return "Golf Solitaire"
        }
    }
    var aim: String {
        switch self {
        case .klondike: return "红黑交替降序叠放；A 到 K 同花归位，空列只收 K。"
        case .spider: return "降序搭桥，同花连续段可整体搬移；集齐同花 K 至 A，收走八组。"
        case .freecell: return "借四个空当搬运红黑降序段，把四门花色从 A 归到 K。"
        case .pyramid: return "挑选两张未被压住的牌凑 13，K 可单收。可与废牌顶配对。"
        case .golf: return "点击露出的列尾牌，与弃牌顶连续即可接龙。穷途时翻底牌。"
        }
    }
    var accent: UInt32 {
        switch self {
        case .klondike: return 0xE4BC6A
        case .spider: return 0xB9A0E4
        case .freecell: return 0x86CBE0
        case .pyramid: return 0xFFC678
        case .golf: return 0xA9D78D
        }
    }
}

private enum SolSpot: Equatable {
    case pile(Int, Int), cell(Int), home(Int), stone(Int)
    case stock, waste, hint, undo, concede
}
private struct SolMove: Equatable {
    let from: SolSpot
    let to: SolSpot?
    init(_ from: SolSpot, _ to: SolSpot? = nil) { self.from = from; self.to = to }
}
private struct SolPlace {
    let spot: SolSpot
    let x: Double, y: Double, w: Double, h: Double
    init(_ spot: SolSpot, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        self.spot = spot; self.x = x; self.y = y; self.w = w; self.h = h
    }
    func contains(_ px: Double, _ py: Double) -> Bool {
        px >= x && px < x+w && py >= y && py < y+h
    }
}
private struct SolFlight {
    let card: Int
    let start, end: SolPlace
    let back: Bool
    var age = 0
}
private struct SolDeal {
    var piles: [[Int]] = []
    var hidden: [Int] = []
    var cells = Array(repeating: -1, count: 4)
    var homes = Array(repeating: 0, count: 4)
    var stock: [Int] = [], waste: [Int] = [], stones: [Int] = []
    var runs = 0, passes = 0, moves = 0, cleared = 0
}
private func solRank(_ card: Int) -> Int { card % 13 + 1 }
private func solRed(_ card: Int) -> Bool { card / 13 == 1 || card / 13 == 2 }
private func solAlternates(_ a: Int, _ b: Int) -> Bool { solRed(a) != solRed(b) }
private func solIndex(_ row: Int, _ col: Int) -> Int { row * (row + 1) / 2 + col }

private final class SolGame: ArcadeGame {
    let kind: SolKind
    let level: Int
    var deal = SolDeal()
    var score: Int {
        switch kind {
        case .spider: return deal.runs * 130 + (44 - deal.hidden.reduce(0,+)) * 3
        case .klondike: return deal.homes.reduce(0,+) * 10 + (21 - deal.hidden.reduce(0,+)) * 3
        case .freecell: return 10 * deal.homes.reduce(0,+)
        case .pyramid, .golf: return 10 * deal.cleared
        }
    }
    var outcome: Outcome = .playing
    var stuck = false
    var stateKey: String {
        "\(deal.piles)|\(deal.hidden)|\(deal.cells)|\(deal.homes)|\(deal.stock)|\(deal.waste)|\(deal.stones)|\(deal.runs)|\(deal.passes)|\(outcome.rawValue)"
    }
    var selected: SolSpot?, focus: SolSpot?, suggestion: SolMove?
    var previous: [SolDeal] = []
    var flights: [SolFlight] = []
    var message = ""
    var stockTurn: Int { kind == .klondike && level >= 2 ? 3 : 1 }
    var passLimit: Int { kind == .pyramid ? 3-level : (level == 3 ? 1 : 3) }

    init(_ kind: SolKind, _ requested: Int) {
        self.kind = kind; level = min(3,max(1,requested))
        start()
    }
    func start() {
        deal = SolDeal(); previous = []; selected = nil; focus = nil; suggestion = nil
        outcome = .playing; message = ""; flights = []
        var rng = TableRNG12(seed: 1973 + 807 * kind.rawValue + level * 2711)
        let deck = rng.shuffled(Array(0..<52))
        switch kind {
        case .freecell:
            // Removing these kings to the four cells exposes the ordinary
            // suit-by-suit foundation path. Each subsequent route entry was
            // inserted below all earlier entries in its column.
            let blockers = Array([12,38,25,51].prefix(level+1))
            var ranks = Array(repeating:0,count:4)
            let capacities = (0..<8).map { col in
                (col < 4 ? 7 : 6) - (col < blockers.count ? 1 : 0)
            }
            deal.piles = Array(repeating:[],count:8)
            for _ in 0..<(52-blockers.count) {
                let suits = (0..<4).filter { ranks[$0] < 13 && !blockers.contains($0*13+ranks[$0]) }
                let cols = (0..<8).filter { deal.piles[$0].count < capacities[$0] }
                guard let suit = rng.shuffled(suits).first, let col = rng.shuffled(cols).first else { break }
                deal.piles[col].insert(suit*13+ranks[suit],at:0)
                ranks[suit] += 1
            }
            for (i,card) in blockers.enumerated() {
                let depth = level == 3 ? i : 0
                let insertion = max(0,deal.piles[i].count-depth)
                deal.piles[i].insert(card,at:insertion)
            }
        case .klondike:
            // Start A♣ to foundation, Q♥ onto K♠, then 2♣ to foundation.
            // The remaining 46 cards follow ascending ranks. Column entries
            // are stored in reverse exposure order. Stock packets reverse the
            // desired waste order, so even draw-three needs no redeal.
            // At the final heart king, release Q♥ and then K♠ and its two kings.
            let anchors: Set<Int> = [0,1,37,51,12,25]
            var order = [Int]()
            for rank in 0..<13 {
                let group = (0..<4).map { $0*13+rank }.filter { !anchors.contains($0) }
                order.append(contentsOf:rng.shuffled(group))
            }
            deal.piles = [[0],[1,37],[12,25,51],[],[],[],[]]
            var jobs = Array(repeating:-1,count:24/stockTurn)
            for col in 3..<7 { jobs += Array(repeating:col,count:col+1) }
            var consumed = 0, stockOrder = [Int]()
            for col in rng.shuffled(jobs) {
                if col < 0 {
                    let packet = order[consumed..<(consumed+stockTurn)]
                    stockOrder.append(contentsOf:packet.reversed())
                    consumed += stockTurn
                } else {
                    deal.piles[col].insert(order[consumed],at:0)
                    consumed += 1
                }
            }
            deal.stock = Array(stockOrder.reversed())
            deal.hidden = Array(0..<7)
        case .spider:
            // A solution starts by dealing five complete rows. Then assemble
            // eight same-suit K..A runs in order, one exposed card at a time.
            // Assign 104 sources cyclically: columns 0..3 get 11, others 10.
            // Within each 13-card run, exchanging source offsets 0 and 5
            // gives the king a column never needed again during that run.
            let suits = [1,2,4][level-1]
            let runSuits = rng.shuffled((0..<8).map { $0 % suits })
            var columns = Array(0..<10)
            if level > 1 { columns = rng.shuffled(Array(0..<4)) + rng.shuffled(Array(4..<10)) }
            var exposedOrder = Array(repeating:[Int](),count:10)
            for (run,suit) in runSuits.enumerated() {
                for offset in 0..<13 {
                    let slot = offset == 0 ? 5 : (offset == 5 ? 0 : offset)
                    let col = columns[(13*run+slot)%10]
                    exposedOrder[col].append(13*suit+12-offset)
                }
            }
            var rows = Array(repeating:[Int](),count:5)
            for col in 0..<10 {
                let full = Array(exposedOrder[col].reversed())
                let initial = full.count-5
                deal.piles.append(Array(full.prefix(initial)))
                deal.hidden.append(initial-1)
                for row in 0..<5 { rows[row].append(full[initial+row]) }
            }
            deal.stock = Array(rows.flatMap { $0 }.reversed())
        case .pyramid:
            // Fill the pyramid in the order its stones will be removed.
            // A position is eligible only after both covering stones have
            // been assigned. Each placement consumes a king, a pair on the
            // board, or a board card plus a matching stock card. Required
            // stock cards retain their order even after fillers are inserted.
            var pairs = [(Int,Int)]()
            for rank in 1...6 {
                let low = rng.shuffled((0..<4).map { $0*13+rank-1 })
                let high = rng.shuffled((0..<4).map { $0*13+12-rank })
                pairs.append(contentsOf:zip(low,high))
            }
            pairs = rng.shuffled(pairs)
            var kings = rng.shuffled([12,25,38,51])
            var stones = Array(repeating:-1,count:28), stockKeys = [Int]()
            let stockGates = [0,4,10][level-1]
            for turn in 0..<28 {
                var open = [Int]()
                for row in 0..<7 {
                    for col in 0...row {
                        let i = solIndex(row,col)
                        if stones[i] < 0 && (row == 6 || (stones[solIndex(row+1,col)] >= 0 && stones[solIndex(row+1,col+1)] >= 0)) {
                            open.append(i)
                        }
                    }
                }
                open = turn == 0 ? [21,27] : rng.shuffled(open)
                guard let first = open.first else { break }
                if turn != 0 && (pairs.isEmpty || (open.count == 1 && stockKeys.count >= stockGates)), let king = kings.popLast() {
                    stones[first] = king
                } else if let pair = pairs.popLast() {
                    stones[first] = pair.0
                    let requireStock = turn != 0 && stockKeys.count < stockGates && (level == 3 || turn.isMultiple(of:2))
                    if open.count >= 2 && !requireStock { stones[open[1]] = pair.1 }
                    else { stockKeys.append(pair.1) }
                } else if let king = kings.popLast() { stones[first] = king }
            }
            deal.stones = stones
            let used = Set(stones+stockKeys)
            var fillers = deck.filter { !used.contains($0) }
            var drawOrder = [Int]()
            for key in stockKeys {
                let skip = min(fillers.count,rng.next(level+1))
                drawOrder.append(contentsOf:fillers.suffix(skip))
                fillers.removeLast(skip)
                drawOrder.append(key)
            }
            drawOrder.append(contentsOf:fillers)
            deal.stock = Array(drawOrder.reversed())
        case .golf:
            // Seven five-card fairways are interleaved across seven columns. Each
            // fairway has a matching tee in the stock. Following the designed
            // order is one solution; cross-fairway shortcuts save strokes.
            var byRank = (0..<13).map { rank in rng.shuffled((0..<4).map { suit in suit*13 + rank }) }
            let starts = rng.shuffled([1,8,2,7,1,8,4])
            var tees = [Int](), route = [Int]()
            for (hole,low) in starts.enumerated() {
                var ranks = Array(low..<(low+6))
                if (level + hole).isMultiple(of:2) && !(level == 3 && low == 8) { ranks.reverse() }
                for (offset,r) in ranks.enumerated() {
                    if let card = byRank[r-1].popLast() {
                        if offset == 0 { tees.append(card) } else { route.append(card) }
                    }
                }
            }
            deal.piles = Array(repeating: [],count:7)
            for (index,card) in route.enumerated() {
                let choices = rng.shuffled(deal.piles.indices.filter { deal.piles[$0].count < 5 })
                if let col = index == 0 ? 0 : choices.first { deal.piles[col].insert(card,at:0) }
            }
            deal.stock = rng.shuffled(byRank.flatMap { $0 }) + Array(tees.reversed())
            if let card = deal.stock.popLast() { deal.waste.append(card) }
        }
        if deal.hidden.isEmpty { deal.hidden = deal.piles.map { _ in 0 } }
        updateResult()
    }

    func exposedStone(_ i: Int) -> Bool {
        guard deal.stones.indices.contains(i), deal.stones[i] >= 0 else { return false }
        if i >= 21 { return true }
        var row = 0
        while solIndex(row+1,0) <= i { row += 1 }
        return deal.stones[i+row+1] < 0 && deal.stones[i+row+2] < 0
    }
    func value(_ spot: SolSpot) -> Int? {
        switch spot {
        case let .pile(col,row):
            guard deal.piles.indices.contains(col), deal.piles[col].indices.contains(row), row >= deal.hidden[col] else { return nil }
            return deal.piles[col][row]
        case let .stone(i):
            return exposedStone(i) ? deal.stones[i] : nil
        case let .cell(i):
            return deal.cells.indices.contains(i) && deal.cells[i] >= 0 ? deal.cells[i] : nil
        case .waste: return deal.waste.last
        default: return nil
        }
    }
    func legal() -> [SolMove] {
        var moves = [SolMove]()
        if !deal.stock.isEmpty && (kind != .spider || !deal.piles.contains(where: { $0.isEmpty })) {
            moves.append(SolMove(.stock))
        } else if (kind == .klondike || kind == .pyramid) && deal.stock.isEmpty && !deal.waste.isEmpty && deal.passes < passLimit {
            moves.append(SolMove(.stock))
        }
        switch kind {
        case .pyramid:
            var exposed = deal.stones.indices.filter(exposedStone).map { SolSpot.stone($0) }
            if !deal.waste.isEmpty { exposed.append(.waste) }
            for (i,spot) in exposed.enumerated() {
                guard let c = value(spot) else { continue }
                if solRank(c) == 13 { moves.append(SolMove(spot)); continue }
                for b in exposed.dropFirst(i+1) {
                    if let other = value(b), solRank(c) + solRank(other) == 13 {
                        moves += [SolMove(spot,b), SolMove(b,spot)]
                    }
                }
            }
        case .golf:
            guard let top = deal.waste.last else { return moves }
            for (col,pile) in deal.piles.enumerated() {
                guard let card = pile.last else { continue }
                let diff = abs(solRank(top)-solRank(card))
                let mayPlay = diff == 1 && (level < 3 || solRank(top) != 13)
                if mayPlay || (level == 1 && diff == 12) { moves.append(SolMove(.pile(col,pile.count-1))) }
            }
        default:
            var sources = [SolSpot]()
            for (col,pile) in deal.piles.enumerated() where !pile.isEmpty {
                var row = pile.count - 1
                sources.append(.pile(col,row))
                while row > deal.hidden[col] {
                    let upper = pile[row-1], lower = pile[row]
                    let compatible = kind == .spider ? upper/13 == lower/13 : solAlternates(upper,lower)
                    guard solRank(upper) == solRank(lower)+1 && compatible else { break }
                    row -= 1; sources.append(.pile(col,row))
                }
            }
            if kind == .klondike && !deal.waste.isEmpty { sources.append(.waste) }
            if kind == .freecell {
                for i in deal.cells.indices where deal.cells[i] >= 0 { sources.append(.cell(i)) }
            }
            let empties = deal.piles.filter { $0.isEmpty }.count
            let free = deal.cells.filter { $0 < 0 }.count
            for src in sources {
                guard let card = value(src) else { continue }
                var count = 1, sourceColumn = -1
                if case let .pile(i,j) = src { sourceColumn = i; count = deal.piles[i].count-j }
                if kind != .spider && count == 1 && deal.homes[card/13]+1 == solRank(card) {
                    moves.append(SolMove(src,.home(card/13)))
                }
                if kind == .freecell && count == 1 && sourceColumn >= 0 {
                    for i in deal.cells.indices where deal.cells[i] < 0 { moves.append(SolMove(src,.cell(i))) }
                }
                for (i,pile) in deal.piles.enumerated() where i != sourceColumn {
                    if let top = pile.last {
                        guard solRank(top) == solRank(card)+1 && (kind == .spider || solAlternates(top,card)) else { continue }
                    } else if kind == .klondike && solRank(card) != 13 { continue }
                    if kind == .freecell {
                        let auxiliaries = max(0,empties-(pile.isEmpty ? 1 : 0))
                        if count > (free+1) * (1 << auxiliaries) { continue }
                    }
                    moves.append(SolMove(src,.pile(i,pile.count-1)))
                }
            }
        }
        return moves
    }
    func updateResult() {
        let won: Bool
        switch kind {
        case .pyramid: won = deal.stones.allSatisfy { $0 < 0 }
        case .spider: won = deal.runs == 8
        case .golf: won = deal.piles.allSatisfy { $0.isEmpty }
        default: won = deal.homes.reduce(0,+) == 52
        }
        outcome = won ? .won : .playing
        stuck = !won && legal().isEmpty
    }
    func perform(_ move: SolMove) {
        let before = layout()
        let from = before.first { $0.spot == move.from }
        let original = value(move.from)
        if previous.count == 100 { previous.removeFirst() }
        previous.append(deal); deal.moves += 1
        selected = nil; suggestion = nil; message = ""
        if move.from == .stock {
            if kind == .spider {
                for i in deal.piles.indices {
                    if let c = deal.stock.popLast() { deal.piles[i].append(c) }
                }
            } else if deal.stock.isEmpty {
                deal.stock = Array(deal.waste.reversed()); deal.waste = []; deal.passes += 1
            } else {
                for _ in 0..<min(stockTurn,deal.stock.count) {
                    if let c = deal.stock.popLast() { deal.waste.append(c) }
                }
            }
        } else if kind == .pyramid {
            for spot in [Optional(move.from), move.to].compactMap({ $0 }) {
                switch spot {
                case let .stone(i): deal.stones[i] = -1; deal.cleared += 1
                case .waste: _ = deal.waste.popLast()
                default: break
                }
            }
        } else if kind == .golf {
            if case let .pile(i,_) = move.from, let c = deal.piles[i].popLast() {
                deal.waste.append(c); deal.cleared += 1
            }
        } else if let to = move.to {
            var cards = [Int]()
            switch move.from {
            case let .pile(i,j):
                cards = Array(deal.piles[i].suffix(from:j)); deal.piles[i].removeLast(cards.count)
                deal.hidden[i] = min(deal.hidden[i], max(0,deal.piles[i].count-1))
            case let .cell(i): cards = [deal.cells[i]]; deal.cells[i] = -1
            case .waste: if let c = deal.waste.popLast() { cards = [c] }
            default: break
            }
            switch to {
            case let .pile(i,_): deal.piles[i].append(contentsOf: cards)
            case let .home(i): deal.homes[i] += 1
            case let .cell(i): deal.cells[i] = cards.first ?? -1
            default: break
            }
        }
        if kind == .spider {
            for i in deal.piles.indices {
                while deal.piles[i].count-deal.hidden[i] >= 13 {
                    let run = deal.piles[i].suffix(13)
                    guard let base = run.first, run.enumerated().allSatisfy({ offset,card in card/13 == base/13 && solRank(card) == 13-offset }) else { break }
                    deal.piles[i].removeLast(13); deal.runs += 1
                    deal.hidden[i] = min(deal.hidden[i],max(0,deal.piles[i].count-1))
                }
            }
        }
        let after = layout()
        flights.removeAll(keepingCapacity:true)
        if let from {
            if kind == .spider && move.from == .stock {
                for (i,pile) in deal.piles.enumerated() {
                    if let card = pile.last, let end = after.last(where: { $0.spot == .pile(i,pile.count-1) }) {
                        flights.append(SolFlight(card:card,start:from,end:end,back:false))
                    }
                }
            } else if kind == .pyramid && move.from != .stock {
                let sink = SolPlace(.hint,817,143,32,40)
                if let card = original { flights.append(SolFlight(card:card,start:from,end:sink,back:false)) }
                if let to = move.to, let other = before.first(where: { $0.spot == to }), let saved = previous.last {
                    let card: Int?
                    switch to {
                    case let .stone(idx): card = saved.stones[idx]
                    case .waste: card = saved.waste.last
                    default: card = nil
                    }
                    if let card { flights.append(SolFlight(card:card,start:other,end:sink,back:false)) }
                }
            } else {
                let dest = move.to ?? .waste
                if let end = after.last(where: { sameTarget($0.spot,dest) }), let card = original ?? deal.waste.last {
                    flights.append(SolFlight(card:card,start:from,end:end,back:false))
                }
            }
        }
        updateResult()
    }

    func layout() -> [SolPlace] {
        var places = [SolPlace]()
        switch kind {
        case .spider:
            places.append(SolPlace(.stock,42,73,65,83))
        case .klondike:
            places.append(SolPlace(.stock,44,72,70,90))
            places.append(SolPlace(.waste,142,72,70,90))
            for i in 0..<4 { places.append(SolPlace(.home(i),440+98*Double(i),72,70,90)) }
        case .freecell:
            for i in 0..<4 {
                places.append(SolPlace(.cell(i),39+95*Double(i),72,70,90))
                places.append(SolPlace(.home(i),455+95*Double(i),72,70,90))
            }
        case .pyramid:
            places.append(SolPlace(.stock,60,276,70,89))
            places.append(SolPlace(.waste,60,386,70,89))
            for row in 0..<7 {
                for col in 0...row {
                    let i = solIndex(row,col)
                    if deal.stones[i] >= 0 {
                        places.append(SolPlace(.stone(i),454 + Double(2*col-row)*42,73+Double(row)*52,73,91))
                    }
                }
            }
        case .golf:
            places.append(SolPlace(.stock,283,84,72,90))
            places.append(SolPlace(.waste,377,84,72,90))
        }
        if kind != .pyramid {
            let count = deal.piles.count
            let width: Double = kind == .spider ? 68 : 74
            let height: Double = kind == .spider ? 86 : 94
            let gap = 868 / Double(max(1,count-1))
            for (i,pile) in deal.piles.enumerated() {
                let x = 15 + gap * Double(i)
                let y: Double = 188
                if pile.isEmpty {
                    places.append(SolPlace(.pile(i,-1),x,y,width,height))
                } else {
                    let spread = min(kind == .golf ? 40.0 : 27.0, (482-y-height)/Double(max(1,pile.count-1)))
                    for j in pile.indices {
                        places.append(SolPlace(.pile(i,j),x,y+Double(j)*spread,width,height))
                    }
                }
            }
        }
        if outcome == .playing {
            places.append(SolPlace(stuck ? .concede : .hint,763,497,83,31))
            if !previous.isEmpty { places.append(SolPlace(.undo,854,497,85,31)) }
        }
        return places
    }
    func sameTarget(_ a: SolSpot?, _ b: SolSpot?) -> Bool {
        if case let .pile(i,_)? = a, case let .pile(j,_)? = b { return i == j }
        return a == b
    }
    func hint() {
        let moves = legal()
        if let home = moves.first(where: { if case .home? = $0.to { return true }; return false }) {
            suggestion = home
        } else {
            let n = moves.filter { $0.from != .stock }
            if let current = suggestion, let i = n.firstIndex(of: current), !n.isEmpty {
                suggestion = n[(i+1) % n.count]
            } else { suggestion = n.first ?? moves.first }
        }
        selected = nil
        message = suggestion == nil ? "无可行走法" : "金框标出可行动作"
    }
    func activate(_ spot: SolSpot) {
        guard outcome == .playing else { return }
        if spot == .undo {
            if let last = previous.popLast() { deal = last; updateResult() }
            selected = nil; suggestion = nil; flights = []; message = ""; return
        }
        if stuck {
            if spot == .concede {
                stuck = false
                outcome = .lost
            }
            return
        }
        if spot == .hint { hint(); return }
        let moves = legal()
        if let src = selected, let m = moves.first(where: { $0.from == src && $0.to != nil && sameTarget($0.to,spot) }) {
            perform(m); return
        }
        if let one = moves.first(where: { $0.from == spot && $0.to == nil }) { perform(one); return }
        suggestion = nil
        if selected == spot { selected = nil; message = ""; return }
        if moves.contains(where: { $0.from == spot }) {
            selected = spot; message = kind == .pyramid ? "选择另一张，点数相加十三" : "选择目的地"
        } else {
            selected = nil; message = "此处当前没有合法走法"
        }
    }
    func step(_ input: InputFrame) {
        for i in flights.indices { flights[i].age += 1 }
        flights.removeAll { $0.age >= 18 }
        let pressed = input.pressed
        guard !pressed.isEmpty, outcome == .playing else { return }
        let places = layout()
        if pressed.contains(.click), let hit = places.last(where: { $0.contains(input.x,input.y) }) {
            focus = nil; activate(hit.spot); return
        }
        if pressed.contains(.secondary) { activate(.undo); return }
        if stuck {
            if pressed.contains(.alt) { activate(.undo) }
            else if pressed.contains(.action) { activate(.concede) }
            return
        }
        if pressed.contains(.alt) { hint(); return }
        if pressed.contains(.action) {
            if let spot = focus { activate(spot) }
            else if let recommended = suggestion { perform(recommended) }
            else { hint() }
            return
        }
        let dx = pressed.contains(.left) ? -1.0 : (pressed.contains(.right) ? 1.0 : 0)
        let dy = pressed.contains(.up) ? -1.0 : (pressed.contains(.down) ? 1.0 : 0)
        guard dx != 0 || dy != 0 else { return }
        let targets = places.filter { place in
            if case let .pile(i,j) = place.spot { return j < 0 || j >= deal.hidden[i] }
            if case let .stone(i) = place.spot { return exposedStone(i) }
            return true
        }
        guard let origin = targets.first(where: { $0.spot == focus }) else {
            focus = targets.first?.spot; return
        }
        var best: SolPlace?, cost = Double.infinity
        for place in targets {
            let vx = place.x-origin.x, vy = place.y-origin.y
            guard dx*vx+dy*vy > 0.5 else { continue }
            let priority = hypot(vx,vy) + abs(dy*vx-dx*vy)*5
            if priority < cost { best = place; cost = priority }
        }
        if let best { focus = best.spot }
    }

    func draw(_ c: Canvas) {
        Table12.felt(c,kind.title,kind.english,kind.accent)
        switch kind {
        case .spider:
            for i in 0..<8 {
                let x = 215.0 + Double(i)*69
                c.circle(x,119,21,0x182238)
                for a in 0..<8 {
                    let angle = Double(a)*Double.pi/4
                    c.line(x,119,x+cos(angle)*19,119+sin(angle)*19,1,kind.accent,0.4)
                    c.line(x+cos(angle)*12,119+sin(angle)*12,x+cos(angle+Double.pi/4)*12,119+sin(angle+Double.pi/4)*12,1,kind.accent,0.55)
                }
                if i < deal.runs { c.circle(x,119,11,kind.accent); c.text("K",x-5,109,15,0x211E35) }
            }
            c.text("蛛网收藏   \(deal.runs) / 8",215,151,12,0xCFD4DD)
        case .pyramid:
            for i in 0..<5 {
                let x = 757.0+Double(i)*27
                let y = 226.0+Double(i%3)*34
                c.line(x-66,y+67,x,y,2,kind.accent,0.15)
                c.line(x,y,x+66,y+67,2,kind.accent,0.15)
            }
            c.text("十三之门",51,110,23,kind.accent)
            c.text("A=1   J=11",52,151,14,0xE8D4A7)
            c.text("Q=12   K=13",52,177,14,0xE8D4A7)
        case .golf:
            c.circle(113,129,40,0x547953)
            c.circle(113,129,34,0x436846)
            c.line(111,150,111,102,3,0xEAE8CC)
            c.line(113,105,128,111,6,kind.accent)
            c.text("球道   \(level)",510,96,22,kind.accent)
            c.text(level == 1 ? "A / K 可首尾衔接" : (level == 2 ? "A / K 不相连" : "K 封顶，须另开一杆"),510,128,16,0xE0EDD6)
        case .klondike:
            c.text(stockTurn == 1 ? "翻一张" : "翻三张",233,91,18,kind.accent)
            c.text("余 \(max(0,passLimit-deal.passes)) 次回收",233,122,14,0xD8DAC3)
        case .freecell:
            c.line(421,83,421,155,2,kind.accent,0.45)
        }
        for place in layout() {
            let p = place.spot
            let x=place.x,y=place.y,w=place.w,h=place.h
            let source = selected == p || suggestion?.from == p
            let destination = suggestion?.to == p
            switch p {
            case .hint, .undo, .concede:
                let label = p == .hint ? "提示" : (p == .undo ? "撤销" : "认负")
                c.rect(x,y,w,h,p == .concede ? 0x673E40 : 0x203740)
                c.text(label,x+23,y+5,16,kind.accent)
            case .stock:
                if deal.stock.isEmpty { Table12.slot(c,x,y,w,h,deal.passes < passLimit && (kind == .pyramid || kind == .klondike) ? "回收" : "空") }
                else {
                    Table12.card(c,0,x,y,w,h,back:true)
                    c.rect(x+3,y+h-24,w-6,20,0x172D36)
                    c.text("× \(deal.stock.count)",x+10,y+h-23,14,0xE2DAB9)
                }
            case .waste:
                if let card = deal.waste.last { Table12.card(c,card,x,y,w,h,selected:source) }
                else { Table12.slot(c,x,y,w,h,"废牌") }
            case let .stone(i):
                Table12.card(c,deal.stones[i],x,y,w,h,selected:source)
                if !exposedStone(i) { c.rect(x+2,y+2,w-4,h-4,0x2B221F,0.31) }
            case let .home(i):
                if deal.homes[i] > 0 { Table12.card(c,i*13+deal.homes[i]-1,x,y,w,h) }
                else { Table12.slot(c,x,y,w,h,["♣ A","♦ A","♥ A","♠ A"][i]) }
            case let .cell(i):
                if deal.cells[i] >= 0 { Table12.card(c,deal.cells[i],x,y,w,h,selected:source) }
                else { Table12.slot(c,x,y,w,h,"\(i+1)") }
            case let .pile(i,j):
                if j < 0 { Table12.slot(c,x,y,w,h,kind == .klondike ? "K" : "◇") }
                else { Table12.card(c,deal.piles[i][j],x,y,w,h,selected:source,back:j < deal.hidden[i]) }
            }
            if source || destination || focus == p {
                let color: UInt32 = focus == p && !source && !destination ? 0x93D5DA : 0xFFCF54
                c.line(x,y,x+w,y,3,color)
                c.line(x,y,x,y+h,3,color)
                c.line(x+w,y,x+w,y+h,3,color)
                c.line(x,y+h,x+w,y+h,3,color)
            }
        }
        for flight in flights {
            let a = Double(flight.age) / 18
            let t = a*(2-a), bend = 45*a*(1-a)
            let s = flight.start, e = flight.end
            Table12.card(c,flight.card,s.x+(e.x-s.x)*t,s.y+(e.y-s.y)*t-bend,
                         s.w+(e.w-s.w)*t,s.h+(e.h-s.h)*t,back:flight.back)
        }
        c.text("第 \(level) 局   ·   \(deal.moves) 手   ·   \(score) 分",20,502,16,0xEBEAD4)
        let footer: String
        if outcome == .won { footer = "通关！" }
        else if outcome == .lost { footer = "本局已结束" }
        else if stuck {
            footer = previous.isEmpty ? "无路可走 · 确认键认负" : "无路可走 · 副键或右键撤销 · 确认键认负"
        } else { footer = message }
        c.text(footer,337,503,15,kind.accent)
    }
}

enum Solitaire12 {
    static let all: [Cartridge] = SolKind.allCases.map { kind in
        Cartridge("pack12-0\(kind.rawValue)",kind.title,kind.english,"纸牌桌游",
                  kind.aim + " 点击选牌及落点，右键撤销；方向键选位，确认键操作，副键提示。", make: { level in
            SolGame(kind,level)
        }, demo: { frame in
            let click: (Double,Double) -> InputFrame = { x,y in InputFrame(pressed:[.click],x:x,y:y) }
            switch kind {
            case .klondike:
                if frame == 6 { return click(48,235) }
                if frame == 26 { return click(468,109) }
                if frame == 40 { return click(190,249) }
                if frame == 54 { return click(335,281) }
                if frame == 68 { return click(190,223) }
                if frame == 82 { return click(468,109) }
                if frame == 100 { return click(73,106) }
            case .spider:
                if [4,12,20,28,36].contains(frame) { return click(69,109) }
                if frame == 48 { return click(139,439) }
                if frame == 65 { return click(520,439) }
                if frame == 78 { return click(232,439) }
                if frame == 96 { return click(520,439) }
            case .freecell:
                if frame == 6 { return click(43,386) }
                if frame == 30 { return click(67,110) }
                if frame == 50 { return click(172,386) }
                if frame == 78 { return click(165,110) }
            case .pyramid:
                if frame == 6 { return click(233,421) }
                if frame == 30 { return click(738,421) }
                if frame == 65 { return click(88,314) }
            case .golf:
                if frame == 6 { return click(45,391) }
                if frame == 30 || frame == 80 { return InputFrame(pressed:[.alt]) }
                if frame == 50 || frame == 100 { return InputFrame(pressed:[.action]) }
            }
            return InputFrame()
        })
    }
}
