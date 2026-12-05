import Foundation
import OldGamesArcadeCore

final class DropColumns: ArcadeGame {
    let level: Int
    let goal: Int
    var score = 0
    var outcome: Outcome = .playing
    private var board = Array(repeating: 0,count: 78)
    private var x = 2, y = 0
    private var piece = [1,2,3], next = [4,1,2]
    private var matched = Set<Int>()
    private var flash = 0, fall = 0, cleared = 0, chain = 0
    private var rng: DropRandom
    private var controls = DropControls()

    init(_ challenge: Int) {
        level = min(max(1,challenge),3)
        goal = [15,27,42][level-1]
        rng = DropRandom(seed: UInt64(143+level))
        for col in 0..<6 {
            let height = (col * 3 + level) % (level+2)
            for k in 0..<height { board[(12-k)*6+col] = (col+2*k)%5+1 }
        }
        board[72] = 2; board[66] = 2
    }
    var stateKey: String { "\(board):\(x),\(y):\(piece):\(next):\(cleared):\(score)" }
    private func fits(_ col: Int,_ row: Int) -> Bool {
        guard (0..<6).contains(col), row >= 0, row+2 < 13 else { return false }
        return (0..<3).allSatisfy { board[(row+$0)*6+col] == 0 }
    }
    private func spawn() {
        if cleared >= goal { outcome = .won; return }
        x = 2; y = 0; piece = next
        next = (0..<3).map { _ in rng.color(level == 3 ? 6 : 5) }
        if !fits(x,y) { outcome = .lost }
    }
    private func scan() {
        matched = dropMatches(board,6,13,3,diagonals:true)
        if matched.isEmpty { spawn() }
        else { flash = 25; chain += 1 }
    }
    private func settle() {
        for k in 0..<3 { board[(y+k)*6+x] = piece[k] }
        chain = 0; fall = 0; scan()
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        controls.tick(input)
        if flash > 0 {
            flash -= 1
            if flash == 0 {
                score += matched.count * chain * 25; cleared += matched.count
                for i in matched { board[i] = 0 }
                dropGravity(&board,6,13); scan()
            }
            return
        }
        if controls.tap(.left,input), fits(x-1,y) { x -= 1 }
        if controls.tap(.right,input), fits(x+1,y) { x += 1 }
        if input.pressed.contains(.click), let col = dropCell(input.x,start:352,size:33,count:6) {
            while x != col {
                let dest = x+(x < col ? 1 : -1)
                if !fits(dest,y) { break }
                x = dest
            }
        }
        if !input.pressed.isDisjoint(with:[.action,.up,.click]) { piece = [piece[2],piece[0],piece[1]] }
        if input.pressed.contains(.alt) || input.pressed.contains(.secondary) {
            while fits(x,y+1) { y += 1; score += 1 }
            settle(); return
        }
        fall += 1
        if fall >= (input.held.contains(.down) ? 5 : 74-level*12) || input.pressed.contains(.down) {
            fall = 0
            if fits(x,y+1) { y += 1 } else { settle() }
        }
    }
    private func gem(_ c: Canvas, _ x: Double, _ y: Double, _ size: Double, _ n: Int) {
        let h=size*0.5, r=size*0.44, cx=x+h, cy=y+h
        let sides=[4,6,5,8,4,6][min(5,max(0,n-1))]
        let phase = n%2 == 0 ? 0.0 : -Double.pi/2
        var outer:[(Double,Double)] = [], inner:[(Double,Double)] = []
        for i in 0..<sides {
            let angle=phase+Double(i)*2*Double.pi/Double(sides)
            outer.append((cx+r*cos(angle),cy+r*sin(angle)))
            inner.append((cx+r*0.55*cos(angle)-1,cy+r*0.55*sin(angle)-2))
        }
        DropArt.polygon(c,outer,DropArt.pigment(n))
        for i in 0..<sides {
            let j=(i+1)%sides
            DropArt.polygon(c,[outer[i],outer[j],inner[j],inner[i]],i < sides/2 ? 0xffffff : 0x081322,i < sides/2 ? 0.27 : 0.4)
        }
        c.line(cx-r*0.4,cy-r*0.38,cx-r*0.05,cy-r*0.53,2,0xffffff,0.9)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x19192c)
        for i in 0..<44 {
            let xx=Double((i*71+32)%960), yy=Double((i*31)%260)
            c.circle(xx,yy,Double(i%2+1),0xf0d999,0.6)
        }
        for xx in [16.0,235,672,898] {
            c.rect(xx,88,47,397,0x373148)
            for k in 0..<5 { c.rect(xx+Double(k)*9,91,4,393,0x686075,0.5) }
            c.rect(xx-6,78,59,13,0x977b69); c.rect(xx-8,486,62,16,0x675261)
        }
        c.rect(343,48,216,449,0xb69461); c.rect(348,53,206,439,0x554852)
        c.rect(352,58,198,429,0x181828)
        for j in 0..<78 {
            let xx=352+33*Double(j%6), yy=58+33*Double(j/6)
            c.rect(xx,yy,32,32,(j/6+j%6)%2 == 0 ? 0x211e33 : 0x28253b)
            if board[j] > 0 {
                gem(c,xx,yy,33,board[j])
                if matched.contains(j), flash%12 < 7 { c.rect(xx+2,yy+2,29,29,0xffffff,0.48) }
            }
        }
        if flash == 0, outcome == .playing {
            var ghost=y
            while fits(x,ghost+1) { ghost += 1 }
            c.rect(354+33*Double(x),58+33*Double(ghost+3)-3,29,3,0xc3a879,0.75)
            for k in 0..<3 { gem(c,352+33*Double(x),58+33*Double(y+k),33,piece[k]) }
        }
        c.text("COLUMNS",66,140,34,0xf4deb3); c.text("宝 石 神 殿",78,193,20,0xb9a4bd)
        DropArt.value(c,"遗迹层级","0\(level)",78,267,0xdfc493)
        c.text("NEXT",601,89,16,0xdbc7a2)
        for k in 0..<3 { gem(c,606,120+31*Double(k),30,next[k]) }
        DropArt.value(c,"采集","\(cleared) / \(goal)",598,280,0xdfc493)
        DropArt.value(c,"得分","\(score)",598,366,0xdfc493)
        if chain > 1 { c.text("连锁 ×\(chain)",357,503,17,0xffde92) }
        DropArt.veil(c,outcome,"神殿的宝藏已解封","宝石堆到了拱顶")
    }
}
