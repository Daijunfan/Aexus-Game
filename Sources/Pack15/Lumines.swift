import Foundation
import OldGamesArcadeCore

final class WaveSquares: ArcadeGame {
    private let cols = 16, rows = 10
    private let level: Int
    private var field = [Int](repeating:0,count:160)
    private var marked = Set<Int>()
    private var quad = [1,2,1,2], next = [1,1,2,2]
    private var px = 7, py = -2
    private var sweep = 0, beat = 0, gravity = 0
    private var rng: UInt32 = 1
    private var cleared = 0, combo = 0, pieces = 0
    private var lastMove = 0, repeatDelay = 0
    var score = 0
    var outcome = Outcome.playing
    private var goal: Int { [20,32,48][level-1] }
    private var period: Int { [22,16,11][level-1] }
    init(_ difficulty: Int) {
        level = max(1,min(3,difficulty))
        rng = UInt32(level*31337)
        for x in 0..<16 {
            let height = 1 + (x*3+level)%(level+1)
            for h in 0..<height { field[(9-h)*16+x] = 1 + ((x/2 + h+level)%2) }
        }
    }
    private func piece() -> [Int] {
        var result: [Int] = []
        for _ in 0..<4 { rng = rng &* 1664525 &+ 1013904223; result.append(1+Int((rng>>19)&1)) }
        return result
    }
    private func open(_ x:Int,_ y:Int) -> Bool {
        guard x >= 0, x+1 < cols, y+1 < rows else { return false }
        for k in 0..<4 where y+k/2 >= 0 {
            if field[(y+k/2)*cols+x+k%2] != 0 { return false }
        }
        return true
    }
    private func land() {
        guard py >= 0 else { outcome = .lost; return }
        for k in 0..<4 { field[(py+k/2)*cols+px+k%2] = quad[k] }
        // Each half of the quad can settle independently on an uneven skyline.
        for x in px...px+1 {
            for y in (0..<rows).reversed() where field[y*cols+x] != 0 {
                var dest = y
                while dest+1 < rows && field[(dest+1)*cols+x] == 0 { dest += 1 }
                if dest != y {
                    field[dest*cols+x] = field[y*cols+x]; field[y*cols+x] = 0
                    if marked.remove(y*cols+x) != nil { marked.insert(dest*cols+x) }
                }
            }
        }
        pieces += 1; px = 7; py = -2; quad = next; next = piece(); gravity = 0
    }
    private func scan() {
        if sweep < cols-1 {
            for y in 0..<rows-1 {
                let i = y*cols+sweep
                let a = field[i]
                if a != 0, a == field[i+1], a == field[i+cols], a == field[i+cols+1] {
                    marked.formUnion([i,i+1,i+cols,i+cols+1])
                }
            }
        }
        sweep += 1
        guard sweep == cols else { return }
        sweep = 0
        if marked.isEmpty { combo = 0; return }
        combo += 1
        let count = marked.count
        score += count*25*combo; cleared += count
        for i in marked { field[i] = 0 }; marked.removeAll()
        for x in 0..<cols {
            let kept = (0..<rows).map { field[$0*cols+x] }.filter { $0 != 0 }
            for y in 0..<rows { field[y*cols+x] = y < rows-kept.count ? 0 : kept[y-rows+kept.count] }
        }
        if cleared >= goal { outcome = .won }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        let pressed = input.pressed, held = input.held
        let dir = (pressed.contains(.right) || held.contains(.right) ? 1:0) - (pressed.contains(.left) || held.contains(.left) ? 1:0)
        if dir != 0 && (dir != lastMove || repeatDelay <= 0 || pressed.contains(.left) || pressed.contains(.right)) {
            if open(px+dir,py) { px += dir }
            repeatDelay = dir == lastMove ? 9 : 20
        } else { repeatDelay -= repeatDelay > 0 ? 1 : 0 }
        lastMove = dir
        if pressed.contains(.up) || pressed.contains(.action) { quad = [quad[2],quad[0],quad[3],quad[1]] }
        if pressed.contains(.secondary) { quad = [quad[1],quad[3],quad[0],quad[2]] }
        let boardClick = pressed.contains(.click) && input.x >= 54 && input.x < 726 && input.y >= 62 && input.y < 482
        if boardClick {
            let target = min(14,Int((input.x-54)/42))
            while target != px {
                let delta = target > px ? 1 : -1
                if !open(px+delta,py) { break }
                px += delta
            }
        }
        if pressed.contains(.alt) || boardClick {
            while open(px,py+1) { py += 1 }
            land()
        } else {
            gravity += held.contains(.down) || pressed.contains(.down) ? 12 : 1
            if gravity >= 64-level*10 {
                gravity = 0
                if open(px,py+1) { py += 1 } else { land() }
            }
        }
        guard outcome == .playing else { return }
        beat += 1; if beat >= period { beat = 0; scan() }
    }
    var stateKey: String { "\(field)/\(px),\(py)/\(quad)/\(next)/\(pieces)/\(marked.sorted())/\(cleared)" }
    private var inks: [UInt32] { [[0x29344f,0xf7a544,0xe7ebf5],[0x232d43,0xd76ba6,0x80e8c8],[0x1e2939,0xff774a,0x64d2ed]][level-1] }
    private func tile(_ c: Canvas,_ x: Double,_ y: Double,_ value:Int,_ size:Double,_ highlight:Bool=false) {
        let color = inks[value]
        c.rect(x+1,y+1,size-2,size-2,color)
        c.rect(x+4,y+4,size-8,2,0xffffff,0.45)
        if value == 1 { c.line(x+8,y+size-9,x+size-8,y+9,2,0x19243a,0.28) }
        else { c.rect(x+size/2-3,y+size/2-3,6,6,0x19243a,0.3) }
        if highlight { c.rect(x+3,y+3,size-6,size-6,0xffffff,0.38) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101728)
        for i in 0..<24 {
            let h = 14.0 + 12.0*sin(Double(i)*2+Double(sweep)/3)
            c.rect(Double(i*42),520-h,30,h,inks[1],0.31)
        }
        c.text("LUMINES",54,15,29,inks[2])
        c.text(["Amber circuit","Orchid tide","Ion pulse"][level-1].uppercased(),260,26,14,inks[1])
        c.rect(51,59,678,426,0x36435a)
        c.rect(54,62,672,420,0x121d31)
        for i in field.indices {
            let x = 54+Double(i%cols)*42, y = 62+Double(i/cols)*42
            c.rect(x+1,y+1,40,40,inks[0],0.50)
            if field[i] != 0 { tile(c,x,y,field[i],42,marked.contains(i)) }
        }
        if outcome == .playing {
            var ghost = py
            while open(px,ghost+1) { ghost += 1 }
            for k in 0..<4 {
                let x = 54+Double(px+k%2)*42
                if ghost+k/2 >= 0 { c.rect(x+4,62+Double(ghost+k/2)*42+34,34,4,inks[quad[k]],0.72) }
                if py+k/2 >= 0 { tile(c,x,62+Double(py+k/2)*42,quad[k],42) }
            }
        }
        let sx = 54+(Double(sweep)+Double(beat)/Double(period))*42
        c.rect(sx-9,62,11,420,0xffffff,0.13); c.line(sx,57,sx,487,3,0xffffff)
        c.text("NEXT",762,76,17,inks[1])
        for k in 0..<4 { tile(c,762+Double(k%2)*33,109+Double(k/2)*33,next[k],33) }
        c.text("CLEARED",762,211,15,0x9daabd); c.text("\(cleared) / \(goal)",760,233,24,inks[2])
        c.text("SCORE",762,289,15,0x9daabd); c.text("\(score)",760,310,27,inks[2])
        c.text("Sweep ×\(max(1,combo))",762,372,17,inks[1])
        if outcome != .playing {
            c.rect(162,220,454,69,0x142035); c.text(outcome == .won ? "MIX COMPLETE" : "STACK OVERFLOW",219,234,32,inks[2])
        }
    }
}
