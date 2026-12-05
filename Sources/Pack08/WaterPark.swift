import Foundation
import OldGamesArcadeCore

let cartridge03 = Cartridge("pack08-03","泡泡堂","Crazy Arcade","迷宫街机",
    "方向键移动，动作键放水泡。水柱把人困在泡中，碰队友解救、碰对手淘汰。第二位玩家可接管蓝队搭档。",
    make: { WaterPark($0) }, demo: { t in
        InputFrame(held:[t<50 ? .right : t<84 ? .left : .down], pressed:t == 36 ? [.action] : [])
    })

private final class WaterPark: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    typealias P = CabinetTile
    struct Kid {
        var mover: CabinetMover
        var team: Int
        var trapped = 0, shield = 0, power = 2, slots = 1
        var out = false
    }
    struct Bubble { let p: P; let owner: Int; let reach: Int; var time: Int }
    let level: Int
    var kids: [Kid] = [], walls = Set<P>(), boxes = Set<P>(), drops: [P:Int] = [:]
    var bubbles: [Bubble] = [], jets: [P:Int] = [:]
    var tick = 0, score = 0, assists = 0
    var manualPartner = false, outcome: Outcome = .playing
    init(_ stage: Int) { level = max(1,min(3,stage)); reset() }
    func reset() {
        notes.removeAll(); kids = [P(1,1),P(1,13),P(17,1),P(17,13)].enumerated().map {
            Kid(mover:CabinetMover($0.element),team:$0.offset/2)
        }
        walls = []; boxes = []; drops = [:]; bubbles = []; jets = [:]
        tick = 0; score = 0; assists = 0; manualPartner = false; outcome = .playing
        for y in 1...13 { for x in 1...17 {
            let p = P(x,y)
            if x%2 == 0 && y%2 == 0 && (level == 3 || (x+y+level)%6 != 0) { walls.insert(p); continue }
            if kids.contains(where: { $0.mover.tile.distance(p)<3 }) { continue }
            let n = (x*13+y*11+x*y+level*31)%17
            if n < 4+level && !(x == 9 || y == 7) {
                boxes.insert(p)
                if n == 1 || n == 3 { drops[p] = n == 1 ? 0 : 1 }
            }
        } }
    }
    func open(_ p: P) -> Bool {
        p.interior && !walls.contains(p) && !boxes.contains(p) && !bubbles.contains(where: { $0.p == p })
    }
    func neighbors(_ p: P) -> [P] { P.directions.map { p+$0 }.filter { open($0) } }
    func threatened() -> Set<P> {
        var danger = Set(jets.keys)
        for b in bubbles { danger.formUnion(cabinetCross(b.p,range:b.reach,walls:walls,crates:boxes)) }
        return danger
    }
    func plant(_ index: Int) {
        let kid = kids[index], p = kid.mover.tile
        if bubbles.filter({ $0.owner == index }).count < kid.slots && !bubbles.contains(where: { $0.p == p }) && jets[p] == nil {
            tone(410+Double(index)*40,0.052,1); bubbles.append(Bubble(p:p,owner:index,reach:kid.power,time:242))
        }
    }
    // Breadth-first search returns one legal step. Direction order rotates between rivals.
    func path(_ p: P, target: (P)->Bool, avoid: Set<P>, index: Int) -> P? {
        var queue = [p], cursor = 0, first: [P:P] = [p:p]
        while cursor < queue.count {
            let q = queue[cursor]; cursor += 1
            if q != p && target(q) { return first[q] }
            for j in 0..<4 {
                let next = q+P.directions[(j+index)%4]
                if first[next] == nil && open(next) && !avoid.contains(next) {
                    first[next] = q == p ? next : first[q]; queue.append(next)
                }
            }
        }
        return nil
    }
    func pilot(_ index: Int) -> P? {
        let k = kids[index], p = k.mover.tile, danger = threatened()
        if danger.contains(p) {
            return path(p,target:{ !danger.contains($0) },avoid:Set(jets.keys),index:index)
        }
        let captured = kids.indices.filter { !kids[$0].out && kids[$0].trapped > 0 }.sorted {
            let a = kids[$0], b = kids[$1]
            let aa = (a.team == k.team ? 0 : 1, p.distance(a.mover.tile))
            let bb = (b.team == k.team ? 0 : 1, p.distance(b.mover.tile))
            return aa < bb
        }
        for i in captured {
            if let next = path(p,target:{ $0 == self.kids[i].mover.tile },avoid:danger,index:index) { return next }
        }
        let enemies = kids.filter { !$0.out && $0.team != k.team && $0.trapped == 0 }
        let blast = cabinetCross(p,range:k.power,walls:walls,crates:boxes)
        if enemies.contains(where: { blast.contains($0.mover.tile) }) {
            let unsafe = blast.union(danger)
            if path(p,target:{ !unsafe.contains($0) },avoid:danger,index:index) != nil { plant(index); return nil }
        }
        if let q = path(p,target:{ self.drops[$0] != nil && !self.boxes.contains($0) },avoid:danger,index:index) { return q }
        if let q = path(p,target:{ pos in enemies.contains(where:{ $0.mover.tile == pos }) },avoid:danger,index:index) { return q }
        if !blast.isDisjoint(with:boxes) && path(p,target:{ !blast.contains($0) },avoid:danger,index:index) != nil { plant(index); return nil }
        if let q = path(p,target:{ pos in P.directions.contains(where:{ self.boxes.contains(pos+$0) }) },avoid:danger,index:index) { return q }
        return nil
    }
    func flood() {
        jets = jets.compactMapValues { $0>1 ? $0-1 : nil }
        for i in bubbles.indices { bubbles[i].time -= 1 }
        var burstBoxes = Set<P>()
        while let n = bubbles.firstIndex(where: { $0.time <= 0 || jets[$0.p] != nil }) {
            let b = bubbles.remove(at:n); tone(164,0.12,1)
            let spray = cabinetCross(b.p,range:b.reach,walls:walls,crates:boxes)
            for p in spray { jets[p] = 31 }
            let hit = spray.intersection(boxes)
            if b.owner < 2 { score += hit.subtracting(burstBoxes).count*2 }
            burstBoxes.formUnion(hit)
        }
        boxes.subtract(burstBoxes)
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { if f.pressed.contains(.action) { reset() }; return }
        tick += 1; flood()
        if P.input(f,second:true) != nil || f.pressed.contains(.p2Action) { manualPartner = true }
        for i in kids.indices where !kids[i].out {
            kids[i].mover.tick(); kids[i].shield = max(0,kids[i].shield-1)
            let p = kids[i].mover.tile
            if kids[i].trapped > 0 {
                kids[i].trapped -= 1
                if kids[i].trapped == 0 { kids[i].out = true }
                continue
            }
            if kids[i].mover.ready {
                if i == 0 || (i == 1 && manualPartner) {
                    if let d = P.input(f,second:i == 1), open(p+d) { kids[i].mover.move(p+d,direction:d,period:14) }
                } else if let q = pilot(i) { kids[i].mover.move(q,direction:q-p,period:i < 2 ? 18 : 21-level*2) }
            }
            if (i == 0 && f.pressed.contains(.action)) || (i == 1 && f.pressed.contains(.p2Action)) { plant(i) }
            let here = kids[i].mover.tile
            if jets[here] != nil && kids[i].shield == 0 { kids[i].trapped = 450; tone(310,0.15); continue }
            if !boxes.contains(here), let drop = drops.removeValue(forKey:here) {
                if drop == 0 { kids[i].power = min(6,kids[i].power+1) } else { kids[i].slots = min(4,kids[i].slots+1) }
                if i < 2 { score += 50 }
            }
        }
        for i in kids.indices where kids[i].trapped>0 && !kids[i].out {
            for j in kids.indices where i != j && !kids[j].out && kids[j].trapped == 0 {
                if hypot(kids[j].mover.x-kids[i].mover.x,kids[j].mover.y-kids[i].mover.y) > 20 { continue }
                if kids[i].team == kids[j].team {
                    kids[i].trapped = 0; kids[i].shield = 80
                    if i < 2 { assists += 1; score += 150; tone(740,0.16) }
                } else { kids[i].out = true; if j < 2 { score += 500 } }
                break
            }
        }
        if kids.prefix(2).allSatisfy({ $0.out }) { outcome = .lost; tone(146,0.24) }
        else if kids.suffix(2).allSatisfy({ $0.out }) { outcome = .won; score += 1000; tone(827,0.23,1) }
    }
    var stateKey: String {
        "\(kids.map { [$0.mover.tile.code,$0.trapped>0 ? 1:0,$0.out ? 1:0,$0.power,$0.slots] }):\(bubbles.map { $0.p.code }):\(boxes.map(\.code).sorted()):\(score):\(outcome)"
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x163549)
        for y in 0..<15 { for x in 0..<19 {
            let p = P(x,y), a = p.cx-16, b = p.cy-16
            c.rect(a,b,32,32,(x+y)%2 == 0 ? 0xc5e2c3 : 0xafdbb7)
            if !p.interior || walls.contains(p) {
                c.rect(a,b,32,32,0x477f8c); c.rect(a+1,b+1,30,26,0x87c9cf)
                c.rect(a+3,b+3,26,4,0xb6eaec); c.circle(a+9,b+14,2,0x66a7ae)
            } else if boxes.contains(p) {
                c.rect(a+1,b+2,30,29,0xb56d43); c.rect(a+3,b+2,26,24,0xf2b56a)
                c.line(a+6,b+22,a+25,b+5,4,0xd5894e); c.circle(a+6,b+6,1.5,0xffe1aa)
            } else if let drop = drops[p] {
                c.circle(p.cx,p.cy,10,drop == 0 ? 0x27c5db : 0xf7a84d); c.text(drop == 0 ? "↑" : "+",p.cx-5,p.cy-10,16,0xffffff)
            }
        } }
        for b in bubbles {
            let r = 11+sin(Double(b.time)*0.08)*2
            c.circle(b.p.cx,b.p.cy,r,0x2890ce); c.circle(b.p.cx,b.p.cy-1,r-2,0x56d5ed)
            c.circle(b.p.cx-4,b.p.cy-6,3,0xe8ffff)
        }
        for (p,life) in jets {
            c.rect(p.cx-15,p.cy-12,30,24,0x36c3ec,0.75)
            c.circle(p.cx+sin(Double(life)/6)*4,p.cy,9,0xccfaff,0.84)
        }
        let colors: [UInt32] = [0x257ccc,0x24afb6,0xe84e5c,0xfa984d]
        for (i,k) in kids.enumerated() where !k.out {
            let x = k.mover.x, y = k.mover.y
            if k.trapped > 0 || k.shield > 0 { c.circle(x,y,18,0x2eb9ee,0.70); c.circle(x,y-1,15,0xb7f2ff,0.83) }
            cabinetCharacter(c,x,y,colors[i],k.mover.heading,k.mover.ready ? 0 : tick,aquatic:true)
            if k.trapped > 0 {
                c.circle(x-9,y-10,3,0xffffff); c.rect(x-13,y+19,26,3,0x254f67)
                c.rect(x-13,y+19,26*Double(k.trapped)/450,3,0xffe19b)
            }
        }
        let blue = kids.prefix(2).filter { !$0.out }.count, red = kids.suffix(2).filter { !$0.out }.count
        cabinetPanel(c,"泡泡堂","AQUA PARK  /  TEAM TAG",0x51dbf0,level,score,[("BLUE  /  RED","\(blue)  :  \(red)"),("RESCUES","\(assists)"),("BLUE PARTNER",manualPartner ? "PLAYER 2" : "AUTO")],outcome)
    }
}
