import Foundation
import CoreGraphics
import OldGamesArcadeCore

final class AimGems: ArcadeGame {
    let stage: Int
    let x0=266.0, y0=84.0, size=48.0
    var board=Array(repeating:0,count:64), bombs=Set<Int>()
    var selection:Int?, cursor=1
    var marked=Set<Int>(), forged=Set<Int>(), waves=0, flash=0
    var score=0, turns=0, goal=0, warning=0
    var outcome=Outcome.playing
    var rng=AimRandom(seed:1)
    init(_ level:Int) {stage=min(3,max(1,level));reset()}
    private var kinds:Int {stage==1 ? 5 : 6}
    private func reset() {
        score=0;turns=16+2*stage;goal=[450,700,950][stage-1];selection=nil;cursor=1
        bombs=[];marked=[];forged=[];waves=0;flash=0;warning=0;outcome = .playing
        rng=AimRandom(seed:UInt64(stage*159+11))
        for r in 0..<8 { for col in 0..<8 {
            let i=r*8+col
            if r<=2 {board[i]=(col+2*r)%kinds;continue}
            let legal=(0..<kinds).filter { k in
                !(col>=2 && board[i-1]==k && board[i-2]==k) && !(r>=2 && board[i-8]==k && board[i-16]==k)
            }
            board[i]=legal[rng.pick(legal.count)]
        }}
        board[9]=2;board[17]=2
        // Avoid an accidental fourth stone already aligned before the first move.
        if board[25]==2 {board[25]=3}
        if !runs().isEmpty { // A safe opening with the same guided swap.
            for i in board.indices {board[i]=(i%8+2*(i/8))%kinds}
            board[9]=2;board[17]=2
        }
    }
    private func runs()->[[Int]] {
        var result=[[Int]]()
        for axis in 0...1 { for line in 0..<8 {
            let delta=axis==0 ? 1:8, start=axis==0 ? line*8:line
            var group=[Int]()
            for j in 0..<8 {
                let i=start+j*delta
                if let last=group.last,board[last] != board[i] {
                    if group.count>=3 {result.append(group)}
                    group=[]
                }
                group.append(i)
            }
            if group.count>=3 {result.append(group)}
        }}
        return result
    }
    private func canMove()->Bool {
        for i in board.indices {
            var options=[Int]()
            if i%8<7 {options.append(i+1)}
            if i/8<7 {options.append(i+8)}
            for j in options {
                board.swapAt(i,j);let found = !runs().isEmpty;board.swapAt(i,j)
                if found {return true}
            }
        }
        return false
    }
    private func arm(_ runs:[[Int]],_ preferred:Int?) {
        marked=Set(runs.flatMap{$0});forged=[]
        for run in runs where run.count>=4 {
            if let preferred,run.contains(preferred) {forged.insert(preferred)}
            else {forged.insert(run[run.count/2])}
        }
        var queue=Array(marked.intersection(bombs)), used=Set(queue)
        while let center=queue.popLast() {
            for y in max(0,center/8-1)...min(7,center/8+1) {
                for x in max(0,center%8-1)...min(7,center%8+1) {
                    let i=y*8+x;marked.insert(i)
                    if bombs.contains(i),used.insert(i).inserted {queue.append(i)}
                }
            }
        }
        forged.subtract(used);marked.subtract(forged);waves+=1;flash=19
    }
    private func tumble() {
        score+=marked.count*10*waves
        bombs.formUnion(forged);var settled=Set<Int>()
        for col in 0..<8 {
            var dest=56+col
            for r in stride(from:7,through:0,by:-1) {
                let i=r*8+col
                if !marked.contains(i) {
                    board[dest]=board[i];if bombs.contains(i) {settled.insert(dest)};dest-=8
                }
            }
            while dest>=0 {board[dest]=rng.pick(kinds);dest-=8}
        }
        bombs=settled;marked=[];forged=[]
        let again=runs()
        if !again.isEmpty {arm(again,nil)}
        else if score>=goal {outcome = .won}
        else if turns==0 || !canMove() {outcome = .lost}
    }
    private func choose(_ i:Int) {
        guard let a=selection else {selection=i;return}
        if a==i {selection=nil;return}
        guard abs(a%8-i%8)+abs(a/8-i/8)==1 else {selection=i;return}
        board.swapAt(a,i)
        let groups=runs()
        if groups.isEmpty {board.swapAt(a,i);warning=40;selection=i;return}
        let aBomb=bombs.contains(a), iBomb=bombs.contains(i)
        bombs.remove(a);bombs.remove(i);if aBomb {bombs.insert(i)};if iBomb {bombs.insert(a)}
        selection=nil;turns-=1;waves=0;arm(groups,i)
    }
    var stateKey:String {"\(board)|\(bombs.sorted())|\(score)|\(turns)|\(cursor)|\(selection ?? -1)|\(marked.sorted())"}
    func step(_ f:InputFrame) {
        if outcome != .playing {if f.pressed.contains(.action) || f.pressed.contains(.click) {reset()};return}
        if warning>0 {warning-=1}
        if flash>0 {flash-=1;if flash==0 {tumble()};return}
        let (dx,dy)=AimArt.direction(f)
        cursor=max(0,min(7,cursor%8+dx))+8*max(0,min(7,cursor/8+dy))
        if f.pressed.contains(.click), f.x>=x0,f.x<x0+8*size,f.y>=y0,f.y<y0+8*size {
            cursor=Int((f.y-y0)/size)*8+Int((f.x-x0)/size);choose(cursor)
        } else if f.pressed.contains(.action) {choose(cursor)}
    }
    private func gem(_ c:Canvas,_ x:Double,_ y:Double,_ k:Int,_ r:Double) {
        let count=[4,6,5,8,3,7][k], offset=Double.pi * (k==3 ? 0.125 : -0.5)
        let p=(0..<count).map{ j in
            let a=Double(j)*2*Double.pi/Double(count)+offset
            return CGPoint(x:x+cos(a)*r,y:y+sin(a)*r)
        }
        AimArt.polygon(c,p,AimArt.color(k))
        for j in 0..<count {
            AimArt.polygon(c,[p[j],p[(j+1)%count],CGPoint(x:x-r*0.17,y:y-r*0.24)],j%3==0 ? 0xffffff:0x1f1536,j%3==0 ? 0.48:Double(j%3)*0.14)
        }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x201d39)
        for n in 0..<53 {
            let x=Double((n*173+17)%960),y=Double((n*197+84)%540)
            c.circle(x,y,Double(n%3+1),0xc6a8d5,0.3)
        }
        c.text("宝石迷阵",38,75,30,0xffdbaf);c.text("JEWEL   ATELIER",39,120,14,0xbaafcb)
        c.text("第 \(stage) 间矿室",39,201,19,0xffdaaa)
        c.text("剩余交换",39,256,14,0xbdb2c9);c.text("\(turns)",40,279,34,0xf4d38c)
        c.rect(x0-7,y0-7,398,398,0x91817a)
        for i in board.indices {
            let x=x0+Double(i%8)*size,y=y0+Double(i/8)*size
            let focused=(i==cursor || i==selection)
            c.rect(x,y,48,48,focused ? (i==selection ? 0xffd479:0xa9c7bf) : 0x413652)
            c.rect(x+2,y+2,44,44,(i/8+i%8)%2==0 ? 0x28253c : 0x332e48)
            let r=marked.contains(i) && flash>0 ? 10+Double(flash)/2 : 18
            gem(c,x+24,y+24,board[i],r)
            if bombs.contains(i) {c.circle(x+33,y+13,4,0xfff5d4);c.line(x+32,y+7,x+35,y+17,2,0xfff5d4)}
        }
        c.text("采集进度",703,131,18,0xe0d4e4)
        c.text("\(score)  /  \(goal)",703,164,22,0xffdab3)
        c.rect(704,204,194,7,0x463a53);c.rect(704,204,194*min(1,Double(score)/Double(goal)),7,0x86dcc4)
        c.text("三枚同色横排或竖排",703,281,16,0xcbc2d3)
        c.text("四连产生爆石",703,314,16,0xcbc2d3)
        if flash>0 {c.text("连锁 ×\(waves)",704,377,21,0xf7d17d)}
        else if warning>0 {c.text("未连成三枚",704,377,18,0xf5a98d)}
        AimArt.endPanel(c,outcome)
    }
}