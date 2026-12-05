import Foundation
import OldGamesArcadeCore

final class ShanghaiTable: ArcadeGame {
    private struct Stone {
        var x, y, layer: Int
        var face = 0, gone = false
    }
    private let stage: Int
    private var stones: [Stone] = []
    private var focus = 0, hints = 3, selected: Int?
    private var hint: Set<Int> = []
    private var lastPair: [Int] = [], fade = 0
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    init(_ level: Int) {
        stage = min(3,max(1,level))
        let w = stage == 1 ? 8 : 10, h = 3 + stage
        for z in 0...min(3,stage+1) {
            let insetY = (z+1)/2, insetX = z
            guard w-2*insetX >= 2, h-2*insetY >= 1 else { continue }
            for y in insetY..<(h-insetY) {
                for x in insetX..<(w-insetX) {
                    if stage == 2 && z == 0 && (x == 0 || x == w-1) && y == h-1 { continue }
                    if stage == 3 && z > 0 && y == h/2 && (x == insetX || x == w-insetX-1) { continue }
                    stones.append(Stone(x:x,y:y,layer:z))
                }
            }
        }
        // Peel mirrored pairs from the exposed sides. Replaying these removals solves the deal.
        var dice = TilesDice(101 + stage)
        var pairs = 0
        while true {
            let pairsLeft = stones.indices.filter { stones[$0].x < w/2 && free($0) }
            guard !pairsLeft.isEmpty else { break }
            let i = pairs == 0 ? (pairsLeft.first ?? 0) : pairsLeft[dice.next(pairsLeft.count)]
            let a = stones[i]
            guard let j = stones.indices.first(where: { stones[$0].x == w-1-a.x && stones[$0].y == a.y && stones[$0].layer == a.layer && free($0) }) else { break }
            let face = (pairs * 7 + 2) % (stage == 1 ? 13 : 25)
            stones[i].face = face; stones[j].face = face
            stones[i].gone = true; stones[j].gone = true
            pairs += 1
        }
        for i in stones.indices { stones[i].gone = false }
    }
    private func free(_ i: Int) -> Bool {
        guard stones.indices.contains(i), !stones[i].gone else { return false }
        let s = stones[i]
        var left = false, right = false
        for other in stones where !other.gone && other.y == s.y {
            if s.x == other.x && other.layer > s.layer { return false }
            if s.layer == other.layer {
                if other.x == s.x-1 { left = true }
                if other.x == s.x+1 { right = true }
            }
        }
        return !(left && right)
    }
    private func move() -> [Int] {
        var first: [Int:Int] = [:]
        for i in stones.indices where free(i) {
            if let j = first[stones[i].face] { return [j,i] }
            first[stones[i].face] = i
        }
        return []
    }
    private var pitch: Double { stage == 1 ? 67 : 57 }
    private var row: Double { stage == 1 ? 73 : 62 }
    private func xy(_ i: Int) -> (Double, Double) {
        let a = stones[i]
        return (70+Double(a.x)*pitch-Double(a.layer)*4, (stage == 1 ? 136.0 : 102.0)+Double(a.y)*row-Double(a.layer)*6)
    }
    private func pick(_ i: Int) {
        guard free(i) else { return }
        hint = []
        if let j = selected, j != i, stones[j].face == stones[i].face, free(j) {
            stones[i].gone = true; stones[j].gone = true; selected = nil
            lastPair = [i,j]; fade = 36; score += 100 + 20 * max(stones[i].layer,stones[j].layer)
            if stones.allSatisfy({$0.gone}) { outcome = .won }
            else if move().isEmpty { outcome = .lost }
            focus = stones.indices.first(where: { free($0) }) ?? 0
        } else { selected = selected == i ? nil : i; focus = i }
    }
    var stateKey: String { "\(stones.map { $0.gone ? "0" : String($0.face+1) }.joined(separator: ","))|\(selected ?? -1)|\(hints)" }
    func step(_ input: InputFrame) {
        if fade > 0 { fade -= 1 }
        guard outcome == .playing else { return }
        if input.pressed.contains(.alt), hints > 0 { hints -= 1; hint = Set(move()) }
        if input.pressed.contains(.click) {
            for i in stones.indices.reversed() where !stones[i].gone {
                let (x,y) = xy(i)
                if input.x >= x && input.x < x+pitch-2 && input.y >= y && input.y < y+row-2 { pick(i); return }
            }
        }
        let freeList = stones.indices.filter { free($0) }
        if let k = freeList.firstIndex(of: focus), !freeList.isEmpty {
            if !input.pressed.isDisjoint(with:[.left,.up]) { focus = freeList[(k+freeList.count-1)%freeList.count] }
            if !input.pressed.isDisjoint(with:[.right,.down]) { focus = freeList[(k+1)%freeList.count] }
        } else if let first = freeList.first { focus = first }
        if input.pressed.contains(.action) { pick(focus) }
    }
    private func paintFace(_ c: Canvas, _ f: Int, _ x: Double, _ y: Double) {
        let suit = f/9, n = f%9+1, ink: UInt32 = suit == 1 ? 0x326453 : 0xad4033
        if suit == 2 {
            c.text(["一","二","三","四","五","六","七","八","九"][n-1], x-10,y-22,21,0x222f30)
            c.text("萬",x-10,y-1,21,ink)
        } else if n == 1 && suit == 0 {
            c.circle(x,y,14,0x214f5c); c.circle(x,y,10,0xe3a04d); c.circle(x,y,6,ink); c.circle(x,y,2,0xffefc5)
        } else {
            let offsets: [[(Int,Int)]] = [
                [(0,0)], [(-6,-9),(6,9)], [(-9,-11),(0,0),(9,11)], [(-7,-9),(7,-9),(-7,9),(7,9)],
                [(-9,-12),(9,-12),(0,0),(-9,12),(9,12)],
                [(-7,-13),(7,-13),(-7,0),(7,0),(-7,13),(7,13)],
                [(-8,-15),(0,-10),(8,-5),(-8,3),(8,3),(-8,14),(8,14)],
                [(-7,-16),(7,-16),(-7,-6),(7,-6),(-7,5),(7,5),(-7,16),(7,16)],
                [(-11,-12),(0,-12),(11,-12),(-11,0),(0,0),(11,0),(-11,12),(0,12),(11,12)]]
            for (dx,dy) in offsets[n-1] {
                let a = x+Double(dx), b = y+Double(dy)
                if suit == 1 {
                    c.line(a-1,b-3,a+1,b+3,4,ink); c.line(a-3,b,a+2,b,1,0x9caa56)
                } else { c.circle(a,b,4.3,ink); c.circle(a,b,1.8,0xffefd1) }
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x163b37)
        for i in 0..<24 { let x = Double(i)*42; c.line(x,0,x-180,540,1,0x528172,0.19) }
        c.rect(43,65,641,433,0x123530); tilesFrame(c,43,65,641,433,0xaa9663)
        c.text("上海  /  SHANGHAI", 42,18,25,0xf2dfb0)
        for i in stones.indices where !stones[i].gone {
            let (x,y) = xy(i)
            c.rect(x+3,y+6,pitch-2,row-3,0x0b2725); c.rect(x,y+4,pitch-2,row-6,0x869675)
            c.rect(x,y,pitch-2,row-8,free(i) ? 0xffedc8 : 0xd9ccad)
            paintFace(c,stones[i].face,x+pitch/2-1,y+row/2-4)
            if selected == i || hint.contains(i) || focus == i { tilesFrame(c,x+2,y+2,pitch-7,row-13,selected == i ? 0xd66539 : (hint.contains(i) ? 0x0b9d8d : 0x927b59)) }
        }
        if fade > 0 {
            for i in lastPair { let (x,y) = xy(i); c.circle(x+pitch/2,y+row/2,Double(36-fade)/2,0xffffce,Double(fade)/80) }
        }
        c.text(["庭院","水榭","宝塔"][stage-1],720,87,33,0xf2dfb0)
        c.text("牌阵   0\(stage)",720,138,18,0xa5ceb9)
        c.line(720,181,909,181,1,0xa28c5b)
        c.text("余牌",720,205,18,0xc3c7a6)
        c.text("\(stones.filter { !$0.gone }.count)",720,233,42,0xffedc8)
        c.text("得分   \(score)",720,318,20,0xffedc8)
        c.text("提示   \(hints)",720,356,20,0xffedc8)
        c.text("选两张相同的自由牌",720,431,16,0xa5ceb9)
        tilesResult(c,outcome)
    }
}
