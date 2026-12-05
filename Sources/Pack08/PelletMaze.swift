import Foundation
import OldGamesArcadeCore

let cartridge01 = Cartridge("pack08-01", "吃豆人", "Pac-Man", "迷宫街机",
    "方向键预输入转弯。清空豆点，能量豆让四只幽灵暂时可食。两侧隧道相通。", make: { PelletMaze($0) },
    demo: { t in InputFrame(held: [t < 47 ? .right : t < 94 ? .up : .left]) })

private final class PelletMaze: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    typealias P = CabinetTile
    struct Ghost { var mover: CabinetMover; var pen: Int }
    let level: Int
    var floor = Set<P>(), pellets = Set<P>(), pills = Set<P>()
    var hero = CabinetMover(P(9,11)), ghosts: [Ghost] = []
    var wanted: P?, lives = 3, fright = 0, chain = 0, tick = 0, grace = 0, score = 0
    var outcome: Outcome = .playing
    init(_ stage: Int) {
        level = min(3,max(1,stage))
        for y in 1...13 {
            for x in 1...17 {
                let rail = [1,5,9,13,17].contains(x) || (y == 2 || y == 12 ? x == (level == 1 ? 3 : 7) || x == (level == 1 ? 15 : 11) : false)
                let breaks = (y == 3 || y == 9) && (x == 4+level*2 || x == 14-level*2)
                if (y % 2 == 1 && !breaks) || rail { floor.insert(P(x,y)) }
            }
        }
        floor.insert(P(0,7)); floor.insert(P(18,7))
        resetBoard()
    }
    func resetBoard() {
        notes.removeAll(); tick = 0; lives = 3; score = 0; outcome = .playing
        pills = [P(1,1),P(17,1),P(1,13),P(17,13)]
        pellets = Set(floor.filter { $0.interior }).subtracting(pills)
        pellets.remove(P(9,11)); for x in 7...11 { pellets.remove(P(x,7)) }
        spawn()
    }
    func spawn() {
        hero = CabinetMover(P(9,11)); wanted = nil; grace = 110; fright = 0; chain = 0
        ghosts = [9,8,10,11].enumerated().map { Ghost(mover:CabinetMover(P($0.element,7)),pen:$0.offset*66+36) }
    }
    func next(_ p: P, _ d: P) -> P? {
        let a = p+d
        if a == P(-1,7) { return P(18,7) }
        if a == P(19,7) { return P(0,7) }
        return floor.contains(a) ? a : nil
    }
    func nearest(_ p: P) -> P {
        floor.min { a,b in (a.distance(p),a.code) < (b.distance(p),b.code) } ?? p
    }
    func chase(_ index: Int, _ from: P) -> P {
        let corners = [P(17,1),P(1,1),P(17,13),P(1,13)]
        if tick % 1900 < 330 { return corners[index] }
        let h = hero.tile, d = hero.heading
        switch index {
        case 1: return nearest(P(h.x+d.x*4,h.y+d.y*4))
        case 2:
            let red = ghosts[0].mover.tile
            return nearest(P((h.x+2*d.x)*2-red.x,(h.y+2*d.y)*2-red.y))
        case 3 where from.distance(h)<7: return corners[3]
        default: return h
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { if f.pressed.contains(.action) { resetBoard() }; return }
        tick += 1; grace = max(0,grace-1); fright = max(0,fright-1)
        hero.tick()
        if let d = P.input(f) { wanted = d }
        if hero.ready, let target = wanted {
            let d = next(hero.tile,target) != nil ? target : hero.heading
            if let q = next(hero.tile,d) {
                hero.move(q,direction:d,period:13)
                if pellets.remove(q) != nil { score += 10; tone(score/10%2 == 0 ? 210 : 290,0.037,1) }
                if pills.remove(q) != nil { tone(660,0.15,1); score += 50; fright = 810-level*90; chain = 0 }
            }
        }
        if pellets.isEmpty && pills.isEmpty { outcome = .won; tone(990,0.29); return }
        for i in ghosts.indices {
            var g = ghosts[i]
            if g.pen > 0 { g.pen -= 1; ghosts[i] = g; continue }
            g.mover.tick()
            if g.mover.ready {
                var options = P.directions.compactMap { d in next(g.mover.tile,d).map { (d,$0) } }
                if options.count > 1 { options.removeAll { $0.0 == P(-g.mover.heading.x,-g.mover.heading.y) } }
                let target = fright > 0 ? hero.tile : chase(i,g.mover.tile)
                let paths = cabinetDistances(target) { p in P.directions.compactMap { self.next(p,$0) } }
                if let pick = options.min(by: { a,b in
                    let ad = paths[a.1] ?? 1000, bd = paths[b.1] ?? 1000
                    return fright > 0 ? ad > bd : ad < bd
                }) {
                    g.mover.move(pick.1,direction:pick.0,period:fright > 0 ? 27 : 21-level*2+i%2)
                }
            }
            ghosts[i] = g
            if hypot(g.mover.x-hero.x,g.mover.y-hero.y)<21 {
                if fright > 0 {
                    chain += 1; tone(400+Double(chain)*104,0.12); score += 200 << min(3,chain-1)
                    ghosts[i] = Ghost(mover:CabinetMover(P(9,7)),pen:180)
                } else if grace == 0 {
                    tone(108,0.22,2); lives -= 1
                    if lives == 0 { outcome = .lost } else { spawn() }
                    return
                }
            }
        }
    }
    var stateKey: String {
        "\(hero.tile.code)|\(lives)|\(score)|\(pellets.map(\.code).sorted())|\(pills.map(\.code).sorted())|\(ghosts.map { $0.mover.tile.code })|\(outcome)"
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x060816)
        for y in 0..<15 { for x in 0..<19 {
            let p = P(x,y); guard !floor.contains(p) else { continue }
            c.rect(p.cx-16,p.cy-16,32,32,0x101939)
            for d in P.directions where floor.contains(p+d) {
                let a = p.cx+15*Double(d.x), b = p.cy+15*Double(d.y)
                let dx = Double(d.y)*15, dy = Double(d.x)*15
                c.line(a-dx,b-dy,a+dx,b+dy,3,0x447afa)
            }
        } }
        for p in pellets { c.circle(p.cx,p.cy,2.8,0xffce99) }
        for p in pills { c.circle(p.cx,p.cy,6+sin(Double(tick)*0.08),0xffe6a5) }
        let a = atan2(Double(hero.heading.y),Double(hero.heading.x))
        let gape = 0.15+0.52*abs(sin(Double(tick)*0.16))
        c.context.beginPath(); c.context.move(to: CGPoint(x:hero.x,y:hero.y))
        c.context.addArc(center:CGPoint(x:hero.x,y:hero.y),radius:13,startAngle:a+gape,endAngle:a+2*Double.pi-gape,clockwise:false)
        c.context.closePath(); c.context.setFillColor(c.color(0xffdc38)); c.context.fillPath()
        let colors: [UInt32] = [0xfc505c,0xff9ac0,0x68e1ea,0xffa852]
        for (i,g) in ghosts.enumerated() {
            let x = g.mover.x, y = g.mover.y, d = g.mover.heading
            let color = fright > 0 && g.pen == 0 ? (fright < 180 && tick/18%2 == 0 ? 0xe8e2e2 : 0x3b53d9) : colors[i]
            c.circle(x,y-2,11,color); c.rect(x-11,y-2,22,11,color)
            for j in [-7.0,0.0,7.0] { c.circle(x+j,y+8+Double((tick/9+i)%2),4,color) }
            for j in [-4.5,4.5] { c.circle(x+j,y-3,4,0xffffff); c.circle(x+j+Double(d.x)*1.6,y-3+Double(d.y)*1.6,2,0x243966) }
        }
        cabinetPanel(c,"吃豆人","NEON  /  MAZE CHASE",0xffd743,level,score,[("DOTS",String(pellets.count+pills.count)),("LIVES",String(repeating:"● ",count:lives)),("POWER",fright > 0 ? "\(1+fright/120)s" : "○")],outcome)
    }
}
