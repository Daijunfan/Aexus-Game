import Foundation
import OldGamesArcadeCore

final class DropPanels: ArcadeGame {
    let level: Int, target: Int
    private let w=6, h=12, scale=38.0, ox=360.0, oy=50.0
    var score=0, outcome: Outcome = .playing
    private var board=Array(repeating:0,count:72), waiting=[Int]()
    private var cx=2, cy=9, rise=0, chain=0, cleared=0, delay=0
    private var hits=Set<Int>(), controls=DropControls()
    private var rng:DropRandom

    init(_ challenge:Int) {
        level=min(3,max(1,challenge)); target=[18,36,54][level-1]
        rng=DropRandom(seed:UInt64(1024*level+11))
        let start=8-level
        for y in start..<12 {
            for x in 0..<6 { board[y*6+x]=1+(x*2+y*3+(x/2))%5 }
        }
        for (x,n) in [1,1,2,1,4,3].enumerated() { board[9*6+x]=n }
        waiting=makeRow()
    }
    var stateKey:String { "\(board)|\(waiting)|\(cx),\(cy)|\(score)|\(cleared)" }
    private var interval:Int { [760,550,375][level-1] }
    private var offset:Double { Double(rise)*scale/Double(interval) }
    private func makeRow()->[Int] {
        var row=[Int]()
        for x in 0..<w {
            var n=rng.color(level==3 ? 6 : 5)
            while (x >= 2 && row[x-1]==n && row[x-2]==n) || (board[66+x]==n && board[60+x]==n) {
                n=n%5+1
            }
            row.append(n)
        }
        return row
    }
    private func scan() {
        hits=dropMatches(board,w,h,3)
        if !hits.isEmpty { chain += 1; delay=29 }
    }
    private func lift() {
        if board.prefix(w).contains(where:{$0 != 0}) { outcome = .lost; return }
        board.removeFirst(w); board.append(contentsOf:waiting); waiting=makeRow()
        cy=max(0,cy-1); rise=0; chain=0; scan()
    }
    private func swap() {
        let p=cy*w+cx
        if board[p] == board[p+1] { return }
        board.swapAt(p,p+1)
        dropGravity(&board,w,h)
        chain=0; scan()
    }
    func step(_ input:InputFrame) {
        guard outcome == .playing else { return }
        controls.tick(input)
        if controls.tap(.left,input) { cx=max(0,cx-1) }
        if controls.tap(.right,input) { cx=min(w-2,cx+1) }
        if controls.tap(.up,input) { cy=max(0,cy-1) }
        if controls.tap(.down,input) { cy=min(h-1,cy+1) }
        if delay > 0 {
            delay -= 1
            if delay == 0 {
                score += hits.count * 25 * chain * chain
                cleared += hits.count
                for p in hits { board[p]=0 }
                dropGravity(&board,w,h); scan()
                if delay == 0,cleared >= target { outcome = .won }
            }
            return
        }
        if input.pressed.contains(.click),
           let x=dropCell(input.x,start:ox,size:scale,count:w),
           let y=dropCell(input.y,start:oy-offset,size:scale,count:h) {
            cx=min(w-2,x); cy=y; swap()
        } else if input.pressed.contains(.action) { swap() }
        if delay > 0 { return }
        rise += input.held.contains(.alt) ? 14 : 1
        if input.pressed.contains(.alt) || input.pressed.contains(.secondary) { rise=min(interval,rise+interval/3) }
        if rise >= interval { lift() }
    }
    private func tile(_ c:Canvas,_ x:Double,_ y:Double,_ n:Int) {
        c.rect(x+1,y+1,36,36,0x34394b)
        c.rect(x+2,y+2,33,32,DropArt.pigment(n))
        c.line(x+5,y+4,x+32,y+4,2.4,0xffffff,0.64)
        c.rect(x+4,y+30,29,4,0x452b53,0.3)
        let cx=x+18, cy=y+18
        let light:UInt32=0xfff5e1
        switch n {
        case 1:
            c.circle(cx-3,cy-2,4,light); c.circle(cx+3,cy-2,4,light)
            DropArt.polygon(c,[(cx-7,cy-1),(cx+7,cy-1),(cx,cy+7)],light)
        case 2: DropArt.polygon(c,[(cx,cy-7),(cx+7,cy),(cx,cy+7),(cx-7,cy)],light)
        case 3: c.circle(cx,cy,7,light); c.circle(cx,cy,3,DropArt.pigment(n))
        case 4: DropArt.polygon(c,[(cx,cy-7),(cx+7,cy+6),(cx-7,cy+6)],light)
        case 5: c.rect(cx-6,cy-6,12,12,light); c.rect(cx-3,cy-3,6,6,DropArt.pigment(n))
        default: c.line(cx-6,cy,cx+6,cy,4,light); c.line(cx,cy-6,cx,cy+6,4,light)
        }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x283d56)
        c.circle(154,95,61,0xe6bb90,0.65)
        for j in 0..<6 {
            let xx=Double(j)*189-33
            DropArt.polygon(c,[(xx-130,419),(xx+29,160+Double(j%2)*68),(xx+178,419)],0x466a79)
        }
        for i in 0..<17 {
            let xx=Double(i)*61-30
            c.circle(xx,509-Double(i%3)*12,65,0x274f51)
            for j in 0..<5 {
                let a=Double(j)*2*Double.pi/5
                c.circle(xx+cos(a)*9,488-Double(i%3)*12+sin(a)*9,6,0xdca2b9)
            }
            c.circle(xx,488-Double(i%3)*12,5,0xffdfa4)
        }
        c.rect(352,42,244,473,0xf5cc95); c.rect(356,46,236,465,0x644c67)
        c.rect(ox,oy,228,456,0x1a2b3d)
        c.context.saveGState(); c.context.clip(to:CGRect(x:ox,y:oy,width:228,height:456))
        for p in 0..<72 where board[p] > 0 {
            let xx=ox+Double(p%w)*scale, yy=oy+Double(p/w)*scale-offset
            tile(c,xx,yy,board[p])
            if hits.contains(p),delay%10 < 6 { c.rect(xx+1,yy+1,36,36,0xffffff,0.59) }
        }
        for (x,n) in waiting.enumerated() {
            let xx=ox+Double(x)*scale, yy=oy+456-offset
            tile(c,xx,yy,n); c.rect(xx,yy,38,38,0x161935,0.42)
        }
        let sx=ox+Double(cx)*scale, sy=oy+Double(cy)*scale-offset
        for color in [UInt32(0x222337),UInt32(0xffffff)] {
            let line=color==0xffffff ? 2.5 : 6
            c.line(sx+2,sy+2,sx+74,sy+2,line,color); c.line(sx+2,sy+35,sx+74,sy+35,line,color)
            c.line(sx+2,sy+2,sx+2,sy+35,line,color); c.line(sx+74,sy+2,sx+74,sy+35,line,color)
        }
        c.context.restoreGState()
        c.text("PANEL",68,182,40,0xfff1cf); c.text("de PON",98,222,34,0xffc6c6)
        c.text("花 园 交 换 所",69,292,19,0xe6f7d5)
        DropArt.value(c,"花园  0\(level)","\(cleared) / \(target)",651,121,0xf5d2ae)
        DropArt.value(c,"分数","\(score)",651,214,0xf5d2ae)
        c.text(chain>1 ? "连锁 ×\(chain)" : "上升进度",651,329,17,0xf9e4bf)
        c.rect(651,359,165,8,0x192c43); c.rect(651,359,165*Double(rise)/Double(interval),8,0xf3b1bc)
        DropArt.veil(c,outcome,"花园挑战完成","花圃已经满了")
    }
}
