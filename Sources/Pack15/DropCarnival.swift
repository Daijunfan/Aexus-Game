import Foundation
import OldGamesArcadeCore

final class DropCarnival: ArcadeGame {
    let level:Int, goal:Int
    var score=0, outcome:Outcome = .playing
    private var columns=[[Int]](repeating:[],count:7)
    private var cx=3, hand=0, count=0, cleared=0, chain=0
    private var rise=0, flash=0, beam=0, beamColumn=0, beamDepth=0
    private var marks=Set<Int>(),controls=DropControls(),rng: DropRandom
    private let w=7, maxHeight=11, ox=320.0, oy=64.0, size=39.0
    init(_ challenge:Int) {
        level=min(3,max(1,challenge)); goal=[24,42,60][level-1]
        rng=DropRandom(seed:UInt64(623+level*70))
        for x in 0..<7 {
            for y in 0..<(level+2+(x%3)) { columns[x].append((x+y*3+x/2)%4+1) }
        }
        columns[2].append(1); columns[3].append(1); columns[3].append(1)
    }
    private var interval:Int { [1100,850,610][level-1] }
    var stateKey:String { "\(columns)|\(cx)|\(hand)x\(count)|\(score)|\(cleared)" }
    private func scan() {
        var seed=Set<Int>()
        for x in 0..<w {
            let col=columns[x]
            if col.count < 3 { continue }
            for y in 2..<col.count where col[y]==col[y-1] && col[y]==col[y-2] {
                seed.formUnion([y*w+x,(y-1)*w+x,(y-2)*w+x])
            }
        }
        var queue=Array(seed)
        while let p=queue.popLast() {
            let x=p%w,y=p/w,n=columns[x][y]
            for (dx,dy) in [(-1,0),(1,0),(0,-1),(0,1)] {
                let xx=x+dx,yy=y+dy
                guard (0..<w).contains(xx),columns[xx].indices.contains(yy),columns[xx][yy]==n else { continue }
                let q=yy*w+xx
                if seed.insert(q).inserted { queue.append(q) }
            }
        }
        marks=seed
        if !marks.isEmpty { chain += 1; flash=24 }
        else if cleared >= goal { outcome = .won }
        else if columns.contains(where:{$0.count >= maxHeight}) { outcome = .lost }
    }
    private func grab() {
        guard let n=columns[cx].last,count==0 || hand==n else { return }
        hand=n; beamColumn=cx; beamDepth=columns[cx].count; beam=13
        while columns[cx].last == n { columns[cx].removeLast(); count += 1 }
    }
    private func toss() {
        guard count > 0 else { return }
        columns[cx].append(contentsOf:Array(repeating:hand,count:count))
        hand=0; count=0; chain=0; beamColumn=cx; beamDepth=columns[cx].count; beam=13
        scan()
    }
    private func lift() {
        for x in 0..<w {
            var n=rng.color(level==3 ? 5 : 4)
            if columns[x].count>=2,columns[x][0]==n,columns[x][1]==n { n=n%4+1 }
            columns[x].insert(n,at:0)
        }
        rise=0; chain=0; scan()
    }
    func step(_ input:InputFrame) {
        guard outcome == .playing else { return }
        controls.tick(input)
        beam=max(0,beam-1)
        if controls.tap(.left,input) { cx=max(0,cx-1) }
        if controls.tap(.right,input) { cx=min(6,cx+1) }
        if flash > 0 {
            flash -= 1
            if flash == 0 {
                score += marks.count*chain*40; cleared += marks.count
                for x in 0..<w {
                    columns[x]=columns[x].enumerated().compactMap { marks.contains($0.offset*w+x) ? nil : $0.element }
                }
                scan()
            }
            return
        }
        if input.pressed.contains(.click),let x=dropCell(input.x,start:ox,size:size,count:w) {
            cx=x
            if count==0 { grab() } else { toss() }
        } else if !input.pressed.isDisjoint(with:[.action,.down]) { grab() }
        else if !input.pressed.isDisjoint(with:[.alt,.up,.secondary]) { toss() }
        if outcome != .playing || flash > 0 { return }
        rise += 1
        if rise >= interval { lift() }
    }
    private func orb(_ c:Canvas,_ x:Double,_ y:Double,_ r:Double,_ n:Int) {
        c.circle(x,y+1,r,0x2b2348); c.circle(x,y-1,r-1,DropArt.pigment(n))
        c.circle(x-r*0.30,y-r*0.40,r*0.20,0xffffff,0.58)
        let cream:UInt32=0xfff5d8
        switch n {
        case 1: DropArt.polygon(c,[(x,y-r*0.34),(x+r*0.32,y),(x,y+r*0.34),(x-r*0.32,y)],cream)
        case 2: c.circle(x,y,r*0.30,cream); c.circle(x,y,r*0.14,DropArt.pigment(n))
        case 3: DropArt.polygon(c,[(x,y-r*0.34),(x+r*0.36,y+r*0.26),(x-r*0.36,y+r*0.26)],cream)
        case 4: c.line(x-r*0.31,y,x+r*0.31,y,r*0.18,cream); c.line(x,y-r*0.31,x,y+r*0.31,r*0.18,cream)
        default: c.rect(x-r*0.22,y-r*0.22,r*0.44,r*0.44,cream)
        }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x342343)
        for i in 0..<20 {
            let x=Double(i)*52
            c.rect(x,0,26,540,0x4a2a4e,0.7)
            DropArt.polygon(c,[(x,0),(x+53,0),(x+24,64)],i%2==0 ? 0xda8c83 : 0xe9c891)
        }
        c.rect(305,49,303,450,0x86607e); c.rect(311,55,291,438,0xe6c58d)
        c.rect(ox,oy,273,423,0x1d2340)
        for i in 0..<w {
            let xx=ox+Double(i)*size
            if i==cx { c.rect(xx,oy,size,423,0x354267) }
            c.line(xx,oy,xx,487,1,0x56627d,0.4)
            for (y,n) in columns[i].enumerated() where y < maxHeight {
                let px=xx+size/2, py=oy+size*(Double(y)+0.5)
                orb(c,px,py,18,n)
                if marks.contains(y*w+i),flash%10<6 { c.circle(px,py,18,0xfff1c4,0.68) }
            }
        }
        let danger=oy+size*10
        for j in 0..<18 { let px=ox+Double(j)*15; c.line(px,danger,px+8,danger,2,0xfc9a89,0.83) }
        if beam > 0 {
            let bx=ox+(Double(beamColumn)+0.5)*size
            c.line(bx,min(458,oy+size*Double(beamDepth)),bx,475,3,0xffecb7,Double(beam)/13)
        }
        let px=ox+(Double(cx)+0.5)*size
        c.circle(px,494,17,0xf3d2af)
        DropArt.polygon(c,[(px-18,489),(px-27,470),(px-8,478),(px,463),(px+7,478),(px+25,468),(px+16,489)],0xde777d)
        c.circle(px-27,469,4,0xf9d37d); c.circle(px+25,467,4,0xf9d37d)
        c.circle(px-6,493,2,0x322440); c.circle(px+6,493,2,0x322440); c.circle(px,498,4,0xd25966)
        c.text("MAGICAL",49,169,36,0xffe5ae); c.text("DROP",96,209,40,0xf5afa8)
        c.text("巡 回 马 戏 团",59,277,19,0xf4d3cc)
        DropArt.value(c,"第 0\(level) 幕","\(cleared) / \(goal)",656,109,0xf4c994)
        DropArt.value(c,"团长记分","\(score)",656,207,0xf4c994)
        c.text("手中的球",656,314,16,0xf4c994)
        if count>0 { orb(c,675,370,18,hand); c.text("× \(count)",709,352,26,DropArt.paper) }
        else { c.text("空",656,346,25,DropArt.paper) }
        c.text(chain>1 ? "连环表演 ×\(chain)" : "下批彩球",656,425,16,0xf4c994)
        c.rect(656,454,164,7,0x241a38); c.rect(656,454,164*Double(rise)/Double(interval),7,0xf4c994)
        DropArt.veil(c,outcome,"彩球巡演大获成功","彩球越过了警戒线")
    }
}
