import Foundation
import OldGamesArcadeCore

final class PuyoWell: ArcadeGame {
    private let stage: Int
    private var board = Array(repeating:0,count:72)
    private var dice: TilesDice
    private var pair = [1,2], nextPair = [3,2]
    private var x = 2, y = 1, turn = 0, tick = 0, repeatMove = 0
    private var chain = 0, best = 0, pause = 0, falling = true
    private var burst: [(Int,Int)] = []
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    init(_ level: Int) {
        let s = min(3,max(1,level)); stage = s; dice = TilesDice(620+s)
        for col in 0..<6 { board[66+col] = [1,1,1,8,2,8][col] }
        if s >= 2 { board[60] = 3; board[63] = 2; board[64] = 8; board[65] = 3 }
        if s == 3 { board[54] = 8; board[58] = 2; board[59] = 8; board[57] = 3 }
    }
    private func companion(_ cx: Int, _ cy: Int, _ rot: Int) -> (Int, Int) {
        switch rot {
        case 0: return (cx,cy-1)
        case 1: return (cx+1,cy)
        case 2: return (cx,cy+1)
        default: return (cx-1,cy)
        }
    }
    private func empty(_ a: Int, _ b: Int) -> Bool {
        guard (0..<6).contains(a), (0..<12).contains(b) else { return false }
        return board[b*6+a] == 0
    }
    private func available(_ cx: Int, _ cy: Int, _ rot: Int) -> Bool {
        let (u,v) = companion(cx,cy,rot)
        return empty(cx,cy) && empty(u,v)
    }
    private func settle() {
        for col in 0..<6 {
            let vals = (0..<12).map { board[$0*6+col] }.filter { $0 > 0 }
            for row in 0..<12 {
                let index = row-(12-vals.count)
                board[row*6+col] = index >= 0 ? vals[index] : 0
            }
        }
    }
    private func scan() {
        var seen = Set<Int>(), cleared = Set<Int>(), colors = Set<Int>()
        for i in board.indices where board[i] > 0 && board[i] != 8 && !seen.contains(i) {
            let group = tileFlood(i,board,6,12)
            seen.formUnion(group)
            if group.count >= 4 { cleared.formUnion(group); colors.insert(board[i]) }
        }
        if cleared.isEmpty {
            if !board.contains(8) { outcome = .won; return }
            pair = nextPair
            nextPair = [1+dice.next(stage == 3 ? 5 : 4),1+dice.next(stage == 3 ? 5 : 4)]
            x = 2; y = 1; turn = 0; tick = 0; falling = true
            if !available(x,y,turn) { outcome = .lost }
            return
        }
        chain += 1; best = max(best,chain)
        score += cleared.count * 10 * (1 + 4*(chain-1) + 2*(colors.count-1))
        var removed = cleared
        for i in cleared {
            for j in tileNeighbors(i,6,12) where board[j] == 8 { removed.insert(j) }
        }
        burst = removed.sorted().map { ($0,board[$0]) }
        for i in removed { board[i] = 0 }
        pause = 28; falling = false
    }
    private func lockPair() {
        guard available(x,y,turn) else { outcome = .lost; return }
        let (u,v) = companion(x,y,turn)
        board[y*6+x] = pair[0]; board[v*6+u] = pair[1]
        chain = 0; falling = false; settle(); scan()
    }
    var stateKey: String {
        board.map { String($0) }.joined() + "/\(x),\(y),\(turn)/\(pair)/\(nextPair)/\(chain)/\(score)"
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if !falling {
            pause -= 1
            if pause <= 0 { burst.removeAll(); settle(); scan() }
            return
        }
        repeatMove = max(0,repeatMove-1)
        let left = input.pressed.contains(.left) || (input.held.contains(.left) && repeatMove == 0)
        let right = input.pressed.contains(.right) || (input.held.contains(.right) && repeatMove == 0)
        let dx = (right ? 1 : 0) - (left ? 1 : 0)
        if dx != 0 {
            if available(x+dx,y,turn) { x += dx }
            repeatMove = 13
        }
        if !input.pressed.isDisjoint(with:[.up,.action,.click,.secondary]) {
            let rot = (turn+(input.pressed.contains(.secondary) ? 3 : 1))%4
            for (kx,ky) in [(0,0),(-1,0),(1,0),(0,-1)] where available(x+kx,y+ky,rot) {
                x += kx; y += ky; turn = rot; break
            }
        }
        if input.pressed.contains(.alt) {
            while available(x,y+1,turn) { y += 1 }
            lockPair(); return
        }
        tick += 1
        let gravity = input.held.contains(.down) || input.pressed.contains(.down) ? 4 : [98,77,56][stage-1]
        if tick >= gravity {
            tick = 0
            if available(x,y+1,turn) { y += 1 } else { lockPair() }
        }
    }
    private func jelly(_ c: Canvas, _ col: Int, _ xx: Double, _ yy: Double, _ r: Double) {
        if col == 8 {
            c.rect(xx-r+2,yy-r+3,2*r-4,2*r-4,0x9b9ba7)
            c.line(xx-r+3,yy-r+4,xx+r-4,yy-r+4,2,0xd7d4ce)
            c.line(xx-7,yy-3,xx-2,yy,2,0x51485b); c.line(xx+2,yy,xx+7,yy-3,2,0x51485b)
            return
        }
        c.circle(xx,yy+2,r+1,0x352d50); c.circle(xx,yy,r,tileInk(col))
        c.circle(xx-5,yy-7,3,0xfffcf1,0.65)
        let eyeY = yy+Double(col%2)*2
        c.circle(xx-4,eyeY,3.5,0xffffff); c.circle(xx+4,eyeY,3.5,0xffffff)
        c.circle(xx-3,eyeY+0.3,1.7,0x252541); c.circle(xx+5,eyeY+0.3,1.7,0x252541)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x38305a)
        for k in 0..<24 {
            let a = Double((k*107)%960), b = Double((k*89)%540)
            c.circle(a,b,Double(17+(k%5)*6),0x8872b0,0.13)
        }
        c.text("ぷよ ぷよ",48,65,36,0xffd3a7)
        c.text("PUYO PUYO",49,119,21,0xbdddec)
        c.text("噗哟噗哟",51,170,25,0xfff3e2)
        c.text("清掉全部灰石",50,264,18,0xffe5b4)
        c.text("相连四珠即可消除",50,304,16,0xcfc4e2)
        let ox = 321.0, oy = 49.0, side = 37.0
        c.rect(ox-7,oy-7,236,458,0x9584af)
        for i in board.indices {
            let a = ox+Double(i%6)*side, b = oy+Double(i/6)*side
            c.rect(a,b,side,side,(i/6)%2 == 0 ? 0x24263f : 0x282940)
            if board[i] != 0 { jelly(c,board[i],a+side/2,b+side/2,15) }
        }
        if falling && outcome == .playing {
            var shadowY = y
            while available(x,shadowY+1,turn) { shadowY += 1 }
            let (sx,sy) = companion(x,shadowY,turn)
            for (u,v) in [(x,shadowY),(sx,sy)] {
                c.circle(ox+(Double(u)+0.5)*side,oy+(Double(v)+0.5)*side,10,0xf3d7ff,0.26)
            }
            let (u,v) = companion(x,y,turn)
            jelly(c,pair[0],ox+(Double(x)+0.5)*side,oy+(Double(y)+0.5)*side,16)
            jelly(c,pair[1],ox+(Double(u)+0.5)*side,oy+(Double(v)+0.5)*side,16)
        }
        if pause > 0 {
            let p = Double(28-pause)/28
            for (i,col) in burst {
                let a = ox+(Double(i%6)+0.5)*side, b = oy+(Double(i/6)+0.5)*side
                for k in 0..<5 {
                    let angle = Double(k)*1.257
                    c.circle(a+cos(angle)*p*22,b+sin(angle)*p*22,3.5,tileInk(col),1-p)
                }
            }
        }
        c.text("NEXT",615,62,16,0xb5dba7)
        c.rect(615,97,140,66,0x28283f); jelly(c,nextPair[0],654,130,16); jelly(c,nextPair[1],709,130,16)
        c.text("第 \(stage) 池  /  灰石 \(board.filter { $0 == 8 }.count)",615,203,22,0xffeac8)
        c.text("得分   \(score)",615,260,21,0xe9d5ee)
        c.text("最高连锁   ×\(best)",615,305,19,0xe9d5ee)
        if pause > 0 { c.text("\(chain) 连锁！",615,373,34,0xffbf79) }
        tilesResult(c,outcome)
    }
}
