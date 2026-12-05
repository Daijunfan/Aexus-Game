import Foundation
import OldGamesArcadeCore

enum Gammon12 {
    static let item = Cartridge("pack12-15","双陆棋","Backgammon","纸牌桌游",
        "行动键掷骰和走子；左右选起点，上下换目的地。也可点击棋子再点高亮尖格。先解救栏中棋子，全部回家后收子。",make:{ GammonTable12($0) },demo:{ t in
            [3,12,23,37,50,80,101,115].contains(t) ? InputFrame(pressed:[.action]) : InputFrame()
        })
}

private struct GammonMove12: Equatable {
    let from: Int  // 24 represents the bar.
    let to: Int    // 25 represents the bear-off tray.
    let die: Int
}

private struct GammonPosition12 {
    var pts=Array(repeating:0,count:24)
    var bar=[0,0]
    var off=[0,0]

    func possibilities(_ side: Int, _ die: Int) -> [GammonMove12] {
        let seat=side==1 ? 0 : 1
        if bar[seat]>0 {
            let target=side==1 ? 24-die : die-1
            return pts[target]*side >= -1 ? [GammonMove12(from:24,to:target,die:die)] : []
        }
        let occupied=pts.indices.filter { pts[$0]*side>0 }
        let inHome=occupied.allSatisfy { side==1 ? $0<6 : $0>=18 }
        let last=side==1 ? occupied.max() : occupied.min()
        return occupied.compactMap { i in
            let target=i-side*die
            if pts.indices.contains(target) {
                return pts[target]*side >= -1 ? GammonMove12(from:i,to:target,die:die) : nil
            }
            let exact=side==1 ? target == -1 : target==24
            return inHome && (exact || i==last) ? GammonMove12(from:i,to:25,die:die) : nil
        }
    }
    func moved(_ move: GammonMove12,_ side: Int) -> Self {
        let seat=side==1 ? 0 : 1
        var copy=self
        if move.from==24 { copy.bar[seat]-=1 } else { copy.pts[move.from]-=side }
        if move.to==25 { copy.off[seat]+=1 }
        else {
            if copy.pts[move.to] == -side { copy.pts[move.to]=0; copy.bar[1-seat]+=1 }
            copy.pts[move.to]+=side
        }
        return copy
    }
    func travel(_ seat: Int) -> Int {
        var distance=bar[seat]*25
        for (i,v) in pts.enumerated() where (seat==0 ? v>0 : v<0) {
            distance += abs(v)*(seat==0 ? i+1 : 24-i)
        }
        return distance
    }
}

private final class GammonTable12: ArcadeGame {
    let tier: Int
    let number: Int
    let name: String
    var rng: TableRNG12
    var position=GammonPosition12()
    var side=1, delay=0
    var dice=[Int](), rolled=[Int](), legal=[GammonMove12]()
    var cursor=0, opening=true
    var slide: (from: CGPoint, to: CGPoint, white: Bool, frames: Int)?
    var outcome=Outcome.playing
    var note="行动键或点击骰盅开局，两枚开局骰比大小"
    var score: Int { position.off[0]*20+position.bar[1]*5 }
    var stateKey: String { "\(position.pts)|\(position.bar)|\(position.off)|\(side)|\(dice)|\(opening)" }

    init(_ level: Int) {
        tier=min(3,max(1,level))
        number=tier==2 ? 3 : 15
        name=["经典十五子","闪电三子","深阵双陆"][tier-1]
        rng=TableRNG12(seed:5741+tier)
        let setup:[(Int,Int)]
        switch tier {
        case 2: setup=[(23,1),(22,1),(21,1)]
        case 3: setup=[(23,2),(22,2),(12,4),(7,3),(5,4)]
        default: setup=[(23,2),(12,5),(7,3),(5,5)]
        }
        for (i,count) in setup { position.pts[i]=count; position.pts[23-i] = -count }
    }

    func remaining(_ list:[Int],_ die:Int) -> [Int] {
        var rest=list
        if let i=rest.firstIndex(of:die) { rest.remove(at:i) }
        return rest
    }
    func depth(_ p: GammonPosition12,_ values:[Int]) -> Int {
        guard !values.isEmpty else { return 0 }
        var best=0
        for die in Set(values).sorted() {
            let rest=remaining(values,die)
            for move in p.possibilities(side,die) {
                best=max(best,1+depth(p.moved(move,side),rest))
                if best==values.count { return best }
            }
        }
        return best
    }
    func findMoves() {
        var result=[GammonMove12](), best=0
        for die in Set(dice).sorted() {
            let rest=remaining(dice,die)
            for move in position.possibilities(side,die) {
                let n=1+depth(position.moved(move,side),rest)
                if n>best { best=n; result.removeAll() }
                if n==best { result.append(move) }
            }
        }
        if best==1, let high=result.map(\.die).max() { result.removeAll { $0.die != high } }
        legal=result.sorted { ($0.from,$0.die)<($1.from,$1.die) }
        cursor=0
    }
    func endTurn(_ blocked:Bool) {
        if blocked { note="余骰无合法落点，交换回合" }
        side = -side
        dice.removeAll()
        legal.removeAll()
        cursor=0
        delay=0
    }
    func roll() {
        if opening {
            let human=rng.next(6)+1
            // Uniformly sample a different opening die (equivalent to rerolling ties).
            let pick=rng.next(5)+1
            let cpu=pick>=human ? pick+1 : pick
            side=human>cpu ? 1 : -1
            rolled=[human,cpu]
            opening=false
        } else { rolled=[rng.next(6)+1,rng.next(6)+1] }
        dice=rolled[0]==rolled[1] ? Array(repeating:rolled[0],count:4) : rolled
        note="\(side==1 ? "白方" : "黑方")掷出 \(rolled[0])、\(rolled[1])"
        findMoves()
        delay=0
        if legal.isEmpty { endTurn(true) }
    }
    func move(_ action:GammonMove12) {
        let seat=side==1 ? 0 : 1
        let hit=action.to<24 && position.pts[action.to] == -side
        let start=checkerPoint(action.from,face:side,count:action.from<24 ? abs(position.pts[action.from]) : 1)
        position=position.moved(action,side)
        let end=checkerPoint(action.to,face:side,count:action.to<24 ? abs(position.pts[action.to]) : 1)
        slide=(start,end,side==1,18)
        dice=remaining(dice,action.die)
        note="\(side==1 ? "白方" : "黑方")\(pointLabel(action.from)) → \(pointLabel(action.to))\(hit ? "  · 击中单子" : "")"
        if position.off[seat]==number {
            let shut = position.off[1-seat]==0
            let inWinnerHome = position.pts.indices.contains { i in
                (side==1 ? i<6 : i>=18) && position.pts[i]*side<0
            }
            let triple = shut && (position.bar[1-seat]>0 || inWinnerHome)
            note += triple ? "  · 大胜三倍" : (shut ? "  · 全胜双倍" : "  · 收子完毕")
            outcome=seat==0 ? .won : .lost
            legal.removeAll()
            return
        }
        if dice.isEmpty { endTurn(false); return }
        findMoves()
        if legal.isEmpty { endTurn(true) }
        delay=0
    }
    func value(_ action:GammonMove12) -> Int {
        let p=position.moved(action,-1)
        var v=p.bar[0]*26+p.off[1]*24-p.travel(1)
        for i in p.pts.indices {
            if p.pts[i] <= -2 { v+=3+(i>=18 ? 6 : 0) }
            if p.pts[i] == -1 {
                let exposed = p.bar[0]>0 ? i>=18 : ((i+1)..<min(24,i+7)).contains { p.pts[$0]>0 }
                if exposed { v -= tier==1 ? 3 : 9 }
            }
        }
        return v
    }
    func pointLabel(_ p:Int) -> String { p==24 ? "中栏" : (p==25 ? "收子" : "\(p+1)点") }
    func shiftSource(_ direction:Int) {
        guard legal.indices.contains(cursor) else { return }
        let sources=Array(Set(legal.map(\.from))).sorted()
        guard let i=sources.firstIndex(of:legal[cursor].from), !sources.isEmpty else { return }
        let next=sources[(i+direction+sources.count)%sources.count]
        cursor=legal.firstIndex(where:{$0.from==next}) ?? 0
    }
    func shiftDie(_ direction:Int) {
        guard legal.indices.contains(cursor) else { return }
        let options=legal.indices.filter { legal[$0].from==legal[cursor].from }
        if let i=options.firstIndex(of:cursor) { cursor=options[(i+direction+options.count)%options.count] }
    }
    func xCenter(_ p:Int) -> Double {
        let col=p<12 ? 11-p : p-12
        return 71+Double(col)*63+(col>=6 ? 40 : 0)
    }
    func hitPoint(_ x:Double,_ y:Double) -> Int? {
        guard y>=104,y<=462 else { return nil }
        if x>867 && x<940 { return 25 }
        if x>=423 && x<=456 { return 24 }
        return position.pts.indices.first { ($0<12) == (y>282) && abs(x-xCenter($0))<=30 }
    }
    func step(_ input:InputFrame) {
        guard outcome == .playing else { return }
        if let current=slide {
            slide=current.frames<=1 ? nil : (current.from,current.to,current.white,current.frames-1)
        }
        let k=input.pressed
        if side == -1 {
            delay+=1
            guard delay>=26 else { return }
            delay=0
            if dice.isEmpty { roll() }
            else if let best=legal.max(by:{ value($0)<value($1) }) { move(best) }
            return
        }
        if dice.isEmpty {
            if k.contains(.action) || k.contains(.click) { roll() }
            return
        }
        if k.contains(.left) { shiftSource(-1) }
        if k.contains(.right) { shiftSource(1) }
        if k.contains(.up) || k.contains(.alt) { shiftDie(1) }
        if k.contains(.down) { shiftDie(-1) }
        if k.contains(.action), legal.indices.contains(cursor) { move(legal[cursor]); return }
        if k.contains(.click), let target=hitPoint(input.x,input.y), legal.indices.contains(cursor) {
            let from=legal[cursor].from
            if let chosen=legal.first(where:{$0.from==from && $0.to==target}) { move(chosen) }
            else if let index=legal.firstIndex(where:{$0.from==target}) { cursor=index }
        }
    }
    func checkerPoint(_ point:Int, face:Int, count:Int) -> CGPoint {
        if point==24 { return CGPoint(x:439,y:face==1 ? 330 : 182) }
        if point==25 { return CGPoint(x:905,y:face==1 ? 385 : 176) }
        let depth = Double(min(4,max(0,count-1)))*22+15
        return CGPoint(x:xCenter(point),y:point<12 ? 457-depth : 96+depth)
    }
    func checker(_ c:Canvas,_ x:Double,_ y:Double,_ white:Bool) {
        c.circle(x+1.5,y+2,13,0x452e2b)
        c.circle(x,y,13,white ? 0xf6dfae : 0x20282d)
        c.circle(x,y,9.3,white ? 0xcdb383 : 0x51616b)
        c.circle(x,y,7.4,white ? 0xecdaa9 : 0x33414a)
    }
    func draw(_ c:Canvas) {
        Table12.felt(c,"双陆棋","\(name)     你执白 · 行至 1 点后收子",0xd7a262)
        c.rect(25,76,837,405,0x734b37)
        c.rect(37,91,813,371,0xc79b68)
        c.rect(423,91,33,371,0x82573f)
        let active = side==1 && legal.indices.contains(cursor) ? legal[cursor] : nil
        for p in position.pts.indices {
            let x=xCenter(p), bottom=p<12
            let y=bottom ? 457.0 : 96.0
            let dir=bottom ? -1.0 : 1.0
            let fill:UInt32 = p%2==0 ? 0x8f4538 : 0xf0d1a0
            let g=c.context
            g.beginPath(); g.move(to:CGPoint(x:x-28,y:y)); g.addLine(to:CGPoint(x:x+28,y:y))
            g.addLine(to:CGPoint(x:x,y:y+dir*147)); g.closePath()
            g.setFillColor(c.color(fill)); g.fillPath()
            let labelY=bottom ? 462.0 : 76.0
            c.text("\(p+1)",x-8,labelY,12,Table12.cream)
            let n=position.pts[p]
            for j in 0..<min(abs(n),5) { checker(c,x,y+dir*(15+Double(j)*22),n>0) }
            if abs(n)>5 { c.text("×\(abs(n))",x+8,y+dir*115,13,Table12.ink) }
            if let current=active {
                if p==current.from { c.circle(x,y+dir*151,6,0x276777) }
                if legal.contains(where:{$0.from==current.from && $0.to==p}) {
                    c.circle(x,y+dir*133,p==current.to ? 8 : 5,0x266b62)
                }
            }
        }
        for s in 0...1 where position.bar[s]>0 {
            let y=s==0 ? 330.0 : 182.0
            checker(c,439,y,s==0)
            c.text("×\(position.bar[s])",428,y+17,14,Table12.cream)
        }
        c.rect(870,90,69,372,0x604536)
        c.text("收子",883,102,17,Table12.cream)
        for s in 0...1 {
            let y=s==0 ? 385.0 : 176.0
            checker(c,905,y,s==0)
            c.text("\(position.off[s])/\(number)",882,y+21,16,Table12.cream)
        }
        if active?.to==25 { c.circle(907,357,6,0x6de0a5) }
        if let motion=slide {
            let f=Double(motion.frames)/18
            let x=motion.to.x+(motion.from.x-motion.to.x)*f
            let y=motion.to.y+(motion.from.y-motion.to.y)*f-sin(f*Double.pi)*14
            checker(c,x,y,motion.white)
        }
        let values=dice.isEmpty ? rolled : dice
        let show=values.isEmpty ? [0,0] : values
        for (i,d) in show.enumerated() {
            let x=502+Double(i)*34
            c.rect(x,262,29,29,0x423b36); c.rect(x,260,28,28,0xf8eccc)
            if d>0 { drawDie(c,d,x+14,274) } else { c.circle(x+14,274,2,0xac8f66) }
        }
        let prompt:String
        if outcome != .playing { prompt=outcome == .won ? "白方胜" : "黑方胜" }
        else if side == -1 { prompt="黑方行棋" }
        else if dice.isEmpty { prompt="掷骰" }
        else if let a=active { prompt="\(pointLabel(a.from)) → \(pointLabel(a.to))  [\(a.die)]" }
        else { prompt="交换回合" }
        c.text(prompt,82,263,19,Table12.ink)
        c.text(note,34,494,17,Table12.cream)
        c.text("左右选子   上下选骰   行动键确认",632,497,15,0xe0d7b8)
    }
    func drawDie(_ c:Canvas,_ d:Int,_ x:Double,_ y:Double) {
        let p:[(Double,Double)]=[(-7,-7),(7,7),(-7,7),(7,-7),(-7,0),(7,0)]
        for a in p.prefix(d>=6 ? 6 : (d>=4 ? 4 : (d>=2 ? 2 : 0))) { c.circle(x+a.0,y+a.1,2,Table12.ink) }
        if d%2==1 { c.circle(x,y,2.5,0xa73d36) }
    }
}
