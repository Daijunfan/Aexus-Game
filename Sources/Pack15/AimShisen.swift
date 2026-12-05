import Foundation
import CoreGraphics
import OldGamesArcadeCore

final class AimShisen: ArcadeGame {
    struct Cell: Equatable {let x,y:Int}
    let stage:Int, w:Int, h:Int
    let cell=56.0
    var x0:Double { w==10 ? 159 : 95 }
    var y0:Double { h==4 ? 124 : 105 }
    var board:[Int], rng:AimRandom
    var score=0, ticks=0, cursor=0, hints=0, flash=0, wrong=0
    var selection:Int?, hint:[Int]=[], trace:[Cell]=[]
    var outcome=Outcome.playing
    init(_ level:Int) {
        let s=min(3,max(1,level));stage=s; w=s==1 ? 10:12;h=s==1 ? 4:6
        board=Array(repeating:0,count:w*h);rng=AimRandom(seed:UInt64(91*s));reset()
    }
    private func clear(_ a:Cell,_ b:Cell,_ ends:(Int,Int))->Bool {
        guard a.x==b.x || a.y==b.y else {return false}
        let dx=(b.x-a.x).signum(), dy=(b.y-a.y).signum()
        let steps=max(abs(b.x-a.x),abs(b.y-a.y))
        for j in 0...steps {
            let x=a.x+j*dx,y=a.y+j*dy
            if x>=0 && y>=0 && x<w && y<h {
                let i=y*w+x
                if i != ends.0 && i != ends.1 && board[i]>=0 {return false}
            }
        }
        return true
    }
    private func path(_ i:Int,_ j:Int)->[Cell]? {
        guard i != j else {return nil}
        let a=Cell(x:i%w,y:i/w),b=Cell(x:j%w,y:j/w),ends=(i,j)
        func via(_ route:[Cell])->[Cell]? {
            var compact=[Cell]()
            for p in route where compact.last != p {compact.append(p)}
            for k in compact.indices.dropFirst() {
                if !clear(compact[k-1],compact[k],ends) {return nil}
            }
            return compact
        }
        if clear(a,b,ends) {return [a,b]}
        if let r=via([a,Cell(x:b.x,y:a.y),b]) {return r}
        if let r=via([a,Cell(x:a.x,y:b.y),b]) {return r}
        for x in -1...w where x != a.x && x != b.x {
            if let r=via([a,Cell(x:x,y:a.y),Cell(x:x,y:b.y),b]) {return r}
        }
        for y in -1...h where y != a.y && y != b.y {
            if let r=via([a,Cell(x:a.x,y:y),Cell(x:b.x,y:y),b]) {return r}
        }
        return nil
    }
    private func available()->[Int] {
        let filled=board.indices.filter{board[$0]>=0}
        for (j,a) in filled.enumerated() {
            for b in filled.dropFirst(j+1) where board[a]==board[b] {
                if path(a,b) != nil {return [a,b]}
            }
        }
        return []
    }
    private func reset() {
        rng=AimRandom(seed:UInt64(stage*971+11))
        board=Array(repeating:0,count:w*h)
        var result=board
        // Carve pairs from a full board; their carving order is a complete solution.
        var pair=0
        while true {
            let filled=board.indices.filter{board[$0]>=0}
            if filled.count<2 {break}
            var a=filled[0],b=filled[1]
            if pair>0 {
                var found=false
                for _ in 0..<80 {
                    a=filled[rng.pick(filled.count)];b=filled[rng.pick(filled.count)]
                    if path(a,b) != nil {found=true;break}
                }
                if !found {
                    outer: for (n,u) in filled.enumerated() {
                        for v in filled.dropFirst(n+1) where path(u,v) != nil {a=u;b=v;break outer}
                    }
                }
            }
            let hue=rng.pick(7+stage*2);result[a]=hue;result[b]=hue
            board[a] = -1;board[b] = -1;pair+=1
        }
        board=result;selection=nil;hint=[];trace=[];score=0;cursor=0;flash=0;wrong=0
        ticks=[200,240,170][stage-1]*120;hints=4-stage;outcome = .playing
    }
    private func select(_ i:Int) {
        guard board[i]>=0 else {return}
        guard let a=selection else {selection=i;return}
        if a==i {selection=nil;return}
        if board[a]==board[i], let route=path(a,i) {
            board[a] = -1;board[i] = -1;selection=nil;hint=[];trace=route;flash=45
            score+=100+max(0,route.count-2)*20
            if !board.contains(where:{$0>=0}) {outcome = .won}
            else if available().isEmpty {outcome = .lost}
        } else {selection=i;wrong=38}
    }
    var stateKey:String {"\(board)|\(selection ?? -1)|\(cursor)|\(hints)|\(hint)|\(score)|\(outcome.rawValue)"}
    func step(_ f:InputFrame) {
        let b=f.pressed
        if outcome != .playing {if b.contains(.action) || b.contains(.click) {reset()};return}
        ticks-=1;if ticks<=0 {outcome = .lost;return}
        if flash>0 {flash-=1};if wrong>0 {wrong-=1}
        if (b.contains(.alt) || b.contains(.secondary)) && hints>0 {hint=available();hints-=1}
        let (dx,dy)=AimArt.direction(f)
        cursor=max(0,min(w-1,cursor%w+dx))+w*max(0,min(h-1,cursor/w+dy))
        if b.contains(.click),f.x>=x0,f.y>=y0,f.x<x0+Double(w)*cell,f.y<y0+Double(h)*cell {
            cursor=Int((f.y-y0)/cell)*w+Int((f.x-x0)/cell);select(cursor)
        } else if b.contains(.action) {select(cursor)}
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x163f40)
        for i in 0..<27 {let x=Double(i*39);c.line(x,65,x-174,500,1,0x43685b,0.42)}
        c.rect(0,0,960,61,0x102d31);c.text("连连看  /  花牌庭",28,13,24,0xffe8b6)
        c.text("庭院 0\(stage)       积分 \(score)       剩余 \(max(0,ticks+119)/120) 秒",450,20,17,0xe3dfbc)
        let symbols=["梅","兰","竹","菊","春","夏","秋","冬","東","南","西","北","中"]
        for i in board.indices where board[i]>=0 {
            let k=board[i], x=x0+Double(i%w)*cell,y=y0+Double(i/w)*cell
            let focus=selection==i || hint.contains(i)
            c.rect(x+2,y+4,51,50,0x0d2e2d)
            c.rect(x+1,y+1,51,50,focus ? 0xffc767 : 0x83a997)
            c.rect(x+4,y+3,45,43,focus ? 0xffe2a4:0xf5edd4)
            let inks:[UInt32]=[0x9e423d,0x26594f,0x36566e]
            let ink=inks[k%3]
            c.text(symbols[k],x+13,y+6,25,ink)
            for j in 0..<(k%4+1) {c.circle(x+11+Double(j*8),y+39,1.6,ink)}
        }
        if flash>0 { for n in trace.indices.dropFirst() {
            let a=trace[n-1],b=trace[n]
            let ax=x0+Double(a.x)*cell+28,ay=y0+Double(a.y)*cell+28
            let bx=x0+Double(b.x)*cell+28,by=y0+Double(b.y)*cell+28
            c.line(ax,ay,bx,by,4,0xffcf73,Double(flash)/45);c.circle(ax,ay,4,0xffe5aa)
        }}
        // Keep the keyboard focus visible when crossing an empty path or after a match.
        let cx = x0 + Double(cursor%w)*cell, cy = y0 + Double(cursor/w)*cell
        for (ox,dx) in [(2.0,1.0),(50.0,-1.0)] {
            for (oy,dy) in [(2.0,1.0),(48.0,-1.0)] {
                c.line(cx+ox,cy+oy,cx+ox+9*dx,cy+oy,3,0xffc767)
                c.line(cx+ox,cy+oy,cx+ox,cy+oy+9*dy,3,0xffc767)
            }
        }
        c.text("余牌",800,153,16,0xafd1bf);c.text("\(board.filter{$0>=0}.count)",800,179,32,0xffdf9b)
        c.text("提示 ×\(hints)",800,275,17,0xe9dcb0)
        if wrong>0 {c.text("路线不通",798,334,17,0xffb18d)}
        AimArt.endPanel(c,outcome)
    }
}