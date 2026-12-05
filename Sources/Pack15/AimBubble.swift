import Foundation
import CoreGraphics
import OldGamesArcadeCore

final class AimBubble: ArcadeGame {
    struct Dart { var x,y,vx,vy: Double; let hue: Int }
    struct Drop { var x,y,vy: Double; let hue: Int; var life: Int }
    let stage: Int
    let left=288.0, right=672.0, tubeY=477.0
    var board=[Int](repeating:-1,count:12*14)
    var pointerX=480.0, pointerY=270.0
    var top=87.0, angle=0.0, misses=0, score=0
    var current=0, next=1
    var loose: [Drop]=[]
    var dart: Dart?
    var outcome=Outcome.playing
    var rng=AimRandom(seed:1)
    init(_ level: Int) { stage=min(3,max(1,level)); reset() }
    private func reset() {
        rng=AimRandom(seed:UInt64(stage*127+202)); top=87; angle=0; misses=0
        board=Array(repeating:-1,count:168); score=0; loose=[]; dart=nil; outcome = .playing
        for row in 0..<(3+stage) { for col in 0..<(12-row%2) {
            if stage>1 && row>=3 && (col+stage)%6==0 { continue }
            board[row*12+col]=(col/2 + row/2 + stage)%min(5,stage+2)
        }}
        current=board[(stage+2)*12+2]; if current<0 {current=0}; next=ammo()
    }
    private func ammo() -> Int {
        let values=board.filter{$0>=0}
        return values.isEmpty ? 0 : values[rng.pick(values.count)]
    }
    private func valid(_ r:Int,_ c:Int)->Bool { r>=0 && r<14 && c>=0 && c<12-r%2 }
    private func point(_ id:Int)->CGPoint {
        let r=id/12
        return CGPoint(x:left+16+Double(id%12)*32+Double(r%2)*16,y:top+Double(r)*27.7)
    }
    private func neighbors(_ id:Int)->[Int] {
        let r=id/12,c=id%12, shift=(r%2)-1
        let offsets=[(r,c-1),(r,c+1),(r-1,c+shift),(r-1,c+shift+1),(r+1,c+shift),(r+1,c+shift+1)]
        return offsets.compactMap { valid($0.0,$0.1) ? $0.0*12+$0.1 : nil }
    }
    private func flood(_ seeds:[Int], _ hue:Int?)->Set<Int> {
        var seen=Set(seeds), queue=seeds, n=0
        while n<queue.count {
            let id=queue[n]; n+=1
            for k in neighbors(id) where !seen.contains(k) && board[k]>=0 && (hue==nil || hue==board[k]) {
                seen.insert(k);queue.append(k)
            }
        }
        return seen
    }
    private func debris(_ i:Int,_ life:Int) {
        let p=point(i)
        loose.append(Drop(x:p.x,y:p.y,vy:life>20 ? -1.1 : -0.4,hue:board[i],life:life))
        board[i] = -1
    }
    private func settle(_ d:Dart,_ hits:[Int]) {
        var candidates=Set<Int>()
        for k in hits { for nb in neighbors(k) where board[nb]<0 { candidates.insert(nb) } }
        if d.y<=top+1 { for k in 0..<12 where board[k]<0 { candidates.insert(k) } }
        let target=candidates.sorted().min { a,b in
            let p=point(a),q=point(b)
            return hypot(p.x-d.x,p.y-d.y)<hypot(q.x-d.x,q.y-d.y)
        }
        dart=nil
        guard let target else { outcome = .lost; return }
        board[target]=d.hue
        let cluster=flood([target],d.hue)
        if cluster.count>=3 {
            for k in cluster.sorted() { debris(k,16) }
            let roof=flood((0..<12).filter { board[$0]>=0 },nil)
            var falls=0
            for k in board.indices where board[k]>=0 && !roof.contains(k) { debris(k,55); falls+=1 }
            score+=cluster.count*10 + 35*falls
        } else {
            misses+=1
            if misses>=7-stage { top+=27.7;misses=0 }
        }
        if !board.contains(where:{$0>=0}) { outcome = .won }
        else if board.indices.contains(where:{ board[$0]>=0 && point($0).y+15>=432 }) { outcome = .lost }
        if !board.contains(current) { current=ammo() }
        if !board.contains(next) { next=ammo() }
    }
    var stateKey:String {
        let p=dart.map{"\(Int($0.x)),\(Int($0.y))"} ?? "-"
        return "\(board)|\(top)|\(current),\(next)|\(p)|\(score)|\(misses)|\(Int(angle*100))"
    }
    func step(_ input:InputFrame) {
        let b=input.pressed
        if outcome != .playing {
            if b.contains(.click) || b.contains(.action) { reset() };return
        }
        if input.held.contains(.left) { angle=max(-1.22,angle-0.018) }
        if input.held.contains(.right) { angle=min(1.22,angle+0.018) }
        if input.x.isFinite, input.y.isFinite,
           b.contains(.click) || input.x != pointerX || input.y != pointerY {
            angle=max(-1.22,min(1.22,atan2(input.x-480,max(1,tubeY-input.y))))
            pointerX=input.x; pointerY=input.y
        }
        if (b.contains(.click) || b.contains(.action)) && dart==nil {
            dart=Dart(x:480,y:tubeY-17,vx:sin(angle)*7.5,vy:-cos(angle)*7.5,hue:current)
            current=next;next=ammo()
        }
        if var d=dart {
            d.x+=d.vx;d.y+=d.vy
            if d.x<left+16 { d.x=2*(left+16)-d.x;d.vx=abs(d.vx) }
            if d.x>right-16 { d.x=2*(right-16)-d.x;d.vx = -abs(d.vx) }
            dart=d
            let hits=board.indices.filter { i in
                guard board[i]>=0 else { return false }
                let p=point(i); return hypot(p.x-d.x,p.y-d.y)<30.8
            }
            if !hits.isEmpty || d.y<=top { settle(d,hits) }
        }
        for i in loose.indices { loose[i].y += loose[i].vy; loose[i].vy+=0.16;loose[i].life-=1 }
        loose.removeAll{$0.life<=0}
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x173751)
        for n in 0..<25 {
            let x=Double((n*193)%960), y=Double((n*79)%540), r=Double(4+n%12)
            c.circle(x,y,r,0x77c9dd,0.20);c.circle(x,y,r-2,0x173751)
        }
        c.text("泡泡龙",36,52,32,0xb5f9e2);c.text("BUBBLE  /  CAVERN",36,99,16,0x84bdcf)
        c.text("气室 0\(stage)",36,174,18,0xf6d590);c.text("积分  \(score)",36,212,17,0xe3f7ed)
        c.text("下压倒计",713,113,17,0xc4e6e1)
        for i in 0..<(7-stage) { c.rect(714+Double(i*23),147,16,7,i<7-stage-misses ? 0xffce68 : 0x345367) }
        c.text("下一泡",716,278,17,0xc4e6e1);AimArt.ball(c,744,341,19,next)
        c.rect(left-9,54,right-left+18,449,0x527a86);c.rect(left,61,right-left,438,0x102c40)
        c.rect(left,61,right-left,max(3,top-76+9),0x819e9b)
        for i in 0..<12 { c.rect(left+Double(i*32)+3,top-21,22,5,0xdeb86a) }
        for i in board.indices where board[i]>=0 { let p=point(i);AimArt.ball(c,p.x,p.y,15,board[i]) }
        for f in loose { AimArt.ball(c,f.x,f.y,min(14,Double(f.life)),f.hue) }
        for i in 0..<17 { c.rect(left+Double(i)*23,431,12,1,0xf68872,0.7) }
        for k in 1...6 {
            let dist=Double(k)*16+20;c.circle(480+sin(angle)*dist,tubeY-cos(angle)*dist,2,0xbeefbb,0.55)
        }
        c.circle(480,tubeY+7,24,0x62b274);c.line(480,tubeY,480+sin(angle)*29,tubeY-cos(angle)*29,14,0x9dd594)
        AimArt.ball(c,480,tubeY,14,current)
        if let d=dart { AimArt.ball(c,d.x,d.y,15,d.hue) }
        AimArt.endPanel(c,outcome)
    }
}