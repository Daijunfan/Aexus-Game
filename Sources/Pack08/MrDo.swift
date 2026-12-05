import Foundation
import OldGamesArcadeCore

let cartridge08 = Cartridge("pack08-08", "小丑先生", "Mr. Do!", "迷宫街机",
    "方向键挖土收樱桃；从侧面推苹果，挖空下方可砸怪。主键投掷弹力球。收完樱桃或清除追兵。",
    make: { CarnivalDig($0) }, demo: { t in
        InputFrame(held: t < 64 ? [.right] : [.up], pressed: t == 48 ? [.action] : [])
    })

// Coordinates and shortest-path movement for the two tile-based cartridges.
struct IceOrchardCell: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func plus(_ d: Self) -> Self { Self(x + d.x, y + d.y) }
    var inside: Bool { (0..<19).contains(x) && (0..<11).contains(y) }
    var sx: Double { Double(x) * 40 + 120 }
    var sy: Double { Double(y) * 40 + 84 }
    static let moves = [Self(1,0), Self(0,-1), Self(-1,0), Self(0,1)]
    static func direction(_ i: InputFrame) -> Self? {
        let keys = i.held.union(i.pressed)
        if keys.contains(.up) { return Self(0,-1) }
        if keys.contains(.down) { return Self(0,1) }
        if keys.contains(.left) { return Self(-1,0) }
        if keys.contains(.right) { return Self(1,0) }
        return nil
    }
    func toward(_ goal: Self, allowed: (Self) -> Bool) -> Self {
        var seen: Set<Self> = [self]
        var queue = [(Self,Self)]()
        for d in Self.moves {
            let next = plus(d)
            if next.inside && allowed(next) {
                queue.append((next,next)); seen.insert(next)
            }
        }
        var i = 0
        while i < queue.count {
            let (p, first) = queue[i]; i += 1
            if p == goal { return first }
            for d in Self.moves {
                let next = p.plus(d)
                if next.inside && !seen.contains(next) && allowed(next) {
                    seen.insert(next); queue.append((next,first))
                }
            }
        }
        return self
    }
}

private final class CarnivalDig: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    typealias Cell = IceOrchardCell
    struct Apple { var p: Cell; var drop = 0; var wobble = 0 }
    struct Ball { var p: Cell; var d: Cell; var hops: Int }
    var score = 0
    var outcome = Outcome.playing
    var turn = 0, cooldown = 0, recharge = 0, lives = 3, shield = 0
    let stage: Int
    let spawn = Cell(2,8)
    var hero = Cell(2,8), facing = Cell(1,0)
    var dirt = Set<Cell>(), fruit = Set<Cell>()
    var apples = [Apple](), beasts = [Cell]()
    var ball: Ball?
    var stateKey: String { "\(hero.x),\(hero.y)|\(fruit.count)|\(dirt.count)|\(beasts)|\(apples.map { $0.p })|\(score)|\(lives)|\(ball?.p.x ?? -1)" }
    init(_ level: Int) {
        stage = min(3,max(1,level))
        for y in 0..<11 { for x in 0..<19 {
            let p = Cell(x,y)
            if y != 8 && x != 16 && y != stage { dirt.insert(p) }
            if (y == 3 || y == 6 || y == 8) && (3...15).contains(x) && (x + stage) % 5 != 0 { fruit.insert(p) }
        }}
        for p in [Cell(6,2),Cell(11,4),Cell(15,6),Cell(3,3)].prefix(stage + 1) {
            apples.append(Apple(p:p)); dirt.remove(p); fruit.remove(p)
        }
        for n in 0..<(stage+2) { beasts.append(Cell(16,2*n)) }
    }
    func canEnter(_ p: Cell) -> Bool { p.inside && !apples.contains { $0.p == p } }
    func hurt() {
        guard shield == 0 else { return }
        tone(128,0.16,1); lives -= 1
        if lives == 0 { outcome = .lost; return }
        hero = spawn; shield = 180
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        turn += 1; cooldown = max(0,cooldown-1); shield = max(0,shield-1); recharge = max(0,recharge-1)
        if let d = Cell.direction(i) {
            facing = d
            if cooldown == 0 {
                let n = hero.plus(d)
                if let a = apples.firstIndex(where: { $0.p == n }), d.y == 0 {
                    let dest = n.plus(d)
                    if canEnter(dest) && !dirt.contains(dest) { apples[a].p = dest }
                }
                if canEnter(n) {
                    hero = n; dirt.remove(n)
                    if fruit.remove(n) != nil { score += 50; tone(660,0.07) }
                }
                cooldown = 13
            }
        }
        if i.pressed.contains(.action) && ball == nil && recharge == 0 {
            tone(388,0.1,1); ball = Ball(p:hero,d:facing,hops:24)
        }
        if var b = ball, turn % 5 == 0 {
            let possible = [b.d,Cell(-b.d.y,b.d.x),Cell(b.d.y,-b.d.x),Cell(-b.d.x,-b.d.y)]
            if let d = possible.first(where: { let n = b.p.plus($0); return canEnter(n) && !dirt.contains(n) }) {
                b.d = d; b.p = b.p.plus(d)
            }
            b.hops -= 1
            if let k = beasts.firstIndex(of:b.p) { beasts.remove(at:k); score += 250; b.hops = 0 }
            if b.hops == 0 { ball = nil; recharge = 70 } else { ball = b }
        }
        if turn % 12 == 0 {
            for a in apples.indices.reversed() {
                let below = apples[a].p.plus(Cell(0,1))
                if canEnter(below) && !dirt.contains(below) {
                    apples[a].wobble += 1
                    if apples[a].wobble >= 5 {
                        apples[a].p = below; apples[a].drop += 1
                        let count = beasts.count
                        beasts.removeAll { $0 == below }
                        score += (count-beasts.count)*400
                        if hero == below { hurt() }
                    }
                } else if apples[a].drop > 1 {
                    apples.remove(at:a)
                } else { apples[a].drop = 0; apples[a].wobble = 0 }
            }
        }
        if turn % (44-stage*4) == 0 {
            for k in beasts.indices {
                let p = beasts[k]
                let n = p.toward(hero) { self.canEnter($0) && !self.dirt.contains($0) }
                beasts[k] = n
            }
        }
        if beasts.contains(hero) { hurt() }
        if outcome == .playing && (fruit.isEmpty || beasts.isEmpty) { outcome = .won; score += 500*lives; tone(891,0.24) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x231828)
        for x in 0..<24 { c.rect(Double(x)*40,0,40,16,x.isMultiple(of:2) ? 0xe44f46 : 0xffcf80) }
        c.text("CHERRY CIRCUS",100,23,22,0xffdc96)
        c.text("ACT \(stage)    ♥ \(lives)     CHERRIES \(fruit.count)     \(score)",410,25,17,0xffe6c7)
        c.rect(94,58,772,452,0x9a623c); c.rect(100,64,760,440,0x342539)
        for p in dirt {
            let x = p.sx, y = p.sy
            c.rect(x-20,y-20,40,40,(p.x+p.y)%2 == 0 ? 0xa85334 : 0xa14b35)
            c.line(x-16,y+9,x-6,y+7,2,0xc77c47); c.circle(x+8,y-10,2,0x773940)
        }
        for p in fruit {
            c.line(p.sx-5,p.sy+1,p.sx+3,p.sy-10,2,0xa1d661)
            c.line(p.sx+6,p.sy+1,p.sx+3,p.sy-10,2,0xa1d661)
            for dx in [-5.0,6.0] { c.circle(p.sx+dx,p.sy+4,5,0xed284f); c.circle(p.sx+dx-1,p.sy+2,1.6,0xffb49a) }
        }
        for a in apples {
            let x = a.p.sx + (a.wobble > 0 && turn%8 < 4 ? 2 : 0), y = a.p.sy
            c.circle(x-5,y+1,11,0xef333b); c.circle(x+5,y+1,11,0xec3e3d)
            c.line(x,y-8,x+3,y-15,3,0x774536); c.line(x+2,y-12,x+10,y-15,4,0x8ed24a)
        }
        for p in beasts {
            c.circle(p.sx,p.sy,13,0xdf6542)
            for dx in [-6.0,6.0] { c.circle(p.sx+dx,p.sy-3,4,0xffe3ae); c.circle(p.sx+dx,p.sy-3,2,0x311f31) }
            c.rect(p.sx-10,p.sy+9,6,6,0xffbf55); c.rect(p.sx+4,p.sy+9,6,6,0xffbf55)
        }
        let x = hero.sx, y = hero.sy
        if shield == 0 || turn%12 < 8 {
            c.circle(x,y+5,12,0x347ef0); c.circle(x,y-5,9,0xffeee1)
            c.line(x-10,y-12,x+8,y-12,3,0xfcce4b); c.rect(x-5,y-21,9,9,0xf35354)
            c.circle(x+4,y-4,3,0xe94d46); c.circle(x-2,y-7,1.7,0x352033)
            c.line(x-9,y+14,x-2,y+14,4,0xf8be44); c.line(x+4,y+14,x+11,y+14,4,0xf8be44)
        }
        if let b = ball { c.circle(b.p.sx,b.p.sy,7,0xfbe56c); c.circle(b.p.sx-2,b.p.sy-2,3,0xffffff) }
        c.text(recharge > 0 ? "BALL  •  RECHARGING" : "BALL  •  READY",100,513,14,0xffce7c)
    }
}
