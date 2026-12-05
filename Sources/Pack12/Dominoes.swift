import Foundation
import OldGamesArcadeCore

private struct Bone12 {
    let a: Int
    let b: Int
    var total: Int { a+b }
    var flip: Self { Self(a: b, b: a) }
    func fits(_ end: Int) -> Bool { a == end || b == end }
}

enum Domino12 {
    static let item = Cartridge("pack12-14","多米诺骨牌","Block Dominoes","纸牌桌游",
        "左右选骨牌，上下选链端，行动键落牌；也可点击手牌与链端。双方无牌可接时比较余点。", make: { DominoTable12($0) }, demo: { tick in
            [4, 45, 92].contains(tick) ? InputFrame(pressed: [.action]) : InputFrame()
        })
}

private final class DominoTable12: ArcadeGame {
    let tier: Int
    let goal: Int
    var rng: TableRNG12
    var hands = [[Bone12](),[Bone12]()]
    var chain = [Bone12]()
    var totals = [0,0]
    var turn = 0, selected = 0, side = 1, wait = 0, passes = 0, round = 0
    var roundDone = false
    var motion: (index: Int, x: Double, y: Double, ticks: Int)?
    var outcome = Outcome.playing
    var note = ""
    var score: Int { totals[0] }
    var stateKey: String {
        let layout = chain.map { String($0.a*7+$0.b) }
        return "\(layout)|\(hands.map { $0.map { $0.a*7+$0.b } })|\(totals)|\(turn)|\(passes)|\(round)"
    }

    init(_ level: Int) {
        tier = min(3,max(1,level))
        goal = [30,55,80][tier-1]
        rng = TableRNG12(seed: 894+tier*73)
        deal()
    }

    func deal() {
        var bones = [Bone12]()
        for a in 0...6 { for b in a...6 { bones.append(Bone12(a:a,b:b)) } }
        let pile = rng.shuffled(bones)
        hands = [Array(pile[0..<7]), Array(pile[7..<14])]
        chain.removeAll()
        motion=nil
        var leader = (seat:0, index:0, value:-1)
        for seat in hands.indices {
            for (i,tile) in hands[seat].enumerated() {
                let value = (tile.a == tile.b ? 20 : 0) + tile.total
                if value > leader.value { leader=(seat,i,value) }
            }
        }
        // Place the conventional highest double (or the heaviest opening tile).
        chain.append(hands[leader.seat].remove(at:leader.index))
        turn=1-leader.seat
        round+=1
        passes=0
        wait=0
        roundDone=false
        note="起手骨牌已亮出 · 接在相同点数的一端"
        suggest()
    }

    func legal(_ t: Bone12, _ edge: Int) -> Bool {
        guard let l=chain.first, let r=chain.last else { return false }
        return t.fits(edge == 0 ? l.a : r.b)
    }
    func moves(_ seat: Int) -> [(Int,Int)] {
        var choices=[(Int,Int)]()
        for (i,t) in hands[seat].enumerated() {
            for e in 0...1 where legal(t,e) { choices.append((i,e)) }
        }
        return choices
    }
    func suggest() {
        let move=moves(0).first
        selected=move?.0 ?? 0
        side=move?.1 ?? 1
    }
    func finish() {
        let pips=hands.map { $0.reduce(0) { $0+$1.total } }
        if pips[0] != pips[1] || hands.contains(where: { $0.isEmpty }) {
            let winner = hands[0].isEmpty ? 0 : (hands[1].isEmpty ? 1 : (pips[0] < pips[1] ? 0 : 1))
            // Block scoring awards the pip difference on a blocked board.
            let reward = abs(pips[1]-pips[0])
            totals[winner] += reward
            note = "\(winner == 0 ? "你" : "对手")赢得本局 +\(reward) · 双方余点 \(pips[0]) / \(pips[1])"
        } else { note="封局平手 · 双方余点均为 \(pips[0])" }
        roundDone=true
        if (totals.max() ?? 0) >= goal { outcome=totals[0] > totals[1] ? .won : .lost }
    }
    func play(_ index: Int, _ edge: Int) {
        guard hands[turn].indices.contains(index), let left=chain.first, let right=chain.last else { return }
        let tile=hands[turn][index]
        guard legal(tile,edge) else { note="这一端点数不合，可切换另一端"; return }
        let originX = turn==0 ? handX(index,hands[turn].count) : 133+Double(index)*28
        let originY = turn==0 ? 409.0 : 73.0
        hands[turn].remove(at:index)
        if edge == 0 { chain.insert(tile.b == left.a ? tile : tile.flip,at:0) }
        else { chain.append(tile.a == right.b ? tile : tile.flip) }
        note="\(turn == 0 ? "你" : "对手")在\(edge == 0 ? "左" : "右")端接上 \(tile.a) · \(tile.b)"
        motion=(edge==0 ? 0 : chain.count-1,originX,originY,16)
        passes=0
        if hands[turn].isEmpty { finish(); return }
        turn=1-turn
        wait=0
        suggest()
    }
    func pass() {
        note="\(turn == 0 ? "你" : "对手")无牌可接，跳过"
        passes+=1
        if passes>=2 { finish(); return }
        turn=1-turn
        wait=0
        suggest()
    }
    func computerValue(_ move: (Int,Int)) -> Int {
        let tile=hands[1][move.0]
        guard let left=chain.first, let right=chain.last else { return 0 }
        let end=move.1 == 0 ? left.a : right.b
        let free=tile.a == end ? tile.b : tile.a
        let support=hands[1].filter { $0.fits(free) }.count-1
        let exposed=chain.filter { $0.fits(free) }.count
        return tile.total + (tier>1 ? support*3 : 0) + (tier==3 ? exposed*2+(tile.a==tile.b ? 3 : 0) : 0)
    }
    func step(_ input: InputFrame) {
        if let m=motion { motion=m.ticks>1 ? (m.index,m.x,m.y,m.ticks-1) : nil }
        let keys=input.pressed
        if outcome != .playing { return }
        if roundDone {
            if keys.contains(.action) || keys.contains(.click) { deal() }
            return
        }
        if turn==1 {
            wait+=1
            guard wait>=24 else { return }
            let possible=moves(1)
            if let choice=possible.max(by:{ computerValue($0)<computerValue($1) }) { play(choice.0,choice.1) }
            else { pass() }
            return
        }
        let hand=hands[0]
        guard !hand.isEmpty else { return }
        if keys.contains(.left) { selected=(selected+hand.count-1)%hand.count }
        if keys.contains(.right) { selected=(selected+1)%hand.count }
        if keys.contains(.up) { side=0 }
        if keys.contains(.down) { side=1 }
        if keys.contains(.alt) { side=1-side }
        var confirm=keys.contains(.action)
        if keys.contains(.click) {
            if input.y>=407 && input.y<=492 {
                for i in hand.indices where abs(input.x-handX(i,hand.count)-46)<46 {
                    if i==selected { confirm=true } else { selected=i }
                    break
                }
            } else if (306...349).contains(input.y) {
                if (120...435).contains(input.x) { side=0; confirm=true }
                if (525...840).contains(input.x) { side=1; confirm=true }
            } else if input.y>=494 && moves(0).isEmpty { confirm=true }
        }
        if confirm { if moves(0).isEmpty { pass() } else { play(selected,side) } }
    }
    func handX(_ i: Int,_ n: Int) -> Double { 480-Double(n)*54+Double(i)*108+8 }
    func half(_ c: Canvas,_ value: Int,_ x: Double,_ y: Double,_ size: Double) {
        let pairs=[(-0.25,-0.25),(0.25,0.25),(-0.25,0.25),(0.25,-0.25),(-0.25,0.0),(0.25,0.0)]
        let count=value<4 ? (value>=2 ? 2 : 0) : (value==6 ? 6 : 4)
        for (dx,dy) in pairs.prefix(count) { c.circle(x+dx*size,y+dy*size,size*0.073,0x272d36) }
        if value%2==1 { c.circle(x,y,size*0.08,0x963e3a) }
    }
    func bone(_ c: Canvas,_ t: Bone12,_ x: Double,_ y: Double,_ w: Double,_ focus: Bool) {
        let h=w*0.5
        c.rect(x+2,y+3,w,h,0x102928)
        if focus { c.rect(x-3,y-3,w+6,h+6,0xe7b754) }
        c.rect(x,y,w,h,0xf2e7cd)
        c.line(x+w/2,y+3,x+w/2,y+h-3,1,0x867862)
        half(c,t.a,x+w*0.25,y+h/2,h)
        half(c,t.b,x+w*0.75,y+h/2,h)
    }
    func draw(_ c: Canvas) {
        Table12.felt(c,"多米诺骨牌","第 \(round) 局     你 \(totals[0])  /  对手 \(totals[1])     目标 \(goal) 分",0xd8ad67)
        c.text("对手的牌",34,70,16,Table12.cream)
        for i in hands[1].indices {
            c.rect(133+Double(i)*28,69,23,32,0xab8350)
            c.rect(136+Double(i)*28,72,17,26,0x353d44)
        }
        c.text("双六副牌 · 余下十四张封存",647,74,15,Table12.cream)
        c.rect(48,115,864,178,0x1e3739)
        for i in chain.indices {
            let row=i/7, col=row%2==0 ? i%7 : 6-i%7
            let x=95+Double(col)*110, y=132+Double(row)*82
            if i>0 && i%7 != 0 { c.line(x-22,y+24,x+105,y+24,3,0xbf9b68) }
        }
        if chain.count>7 { c.line(844,157,844,236,3,0xbf9b68) }
        for (i,tile) in chain.enumerated() {
            let row=i/7, col=row%2==0 ? i%7 : 6-i%7
            var x=95+Double(col)*110, y=132+Double(row)*82
            if let m=motion, m.index==i, outcome == .playing {
                let t=Double(m.ticks)/16
                x += (m.x-x)*t*t
                y += (m.y-y)*t*t-sin(t*Double.pi)*12
            }
            bone(c,row%2==0 ? tile : tile.flip,x,y,90,false)
        }
        for e in 0...1 {
            let x=e==0 ? 120.0 : 525.0
            let val=e==0 ? (chain.first?.a ?? 0) : (chain.last?.b ?? 0)
            c.rect(x,306,315,43,e==side ? 0xc9a868 : 0x456460)
            c.text("\(e==0 ? "左端" : "右端")   ·   \(val) 点",x+103,314,19,e==side ? Table12.ink : Table12.cream)
        }
        c.text(note,38,364,18,Table12.cream)
        for (i,tile) in hands[0].enumerated() {
            let x=handX(i,hands[0].count)
            bone(c,tile,x,i==selected ? 407 : 416,92,i==selected)
            if legal(tile,0) || legal(tile,1) { c.circle(x+46,477,3,0xe8c478) }
        }
        let help=roundDone ? (outcome == .playing ? "行动键或点击继续下一局" : (outcome == .won ? "对局获胜" : "对局结束")) : (turn==1 ? "对手正在选牌" : (moves(0).isEmpty ? "无牌可接 · 行动键跳过" : "左右选牌 · 上下选端 · 行动键落牌"))
        c.text(help,38,499,16,0xe5d8b8)
    }
}
