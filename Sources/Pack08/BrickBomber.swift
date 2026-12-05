import Foundation
import OldGamesArcadeCore

let cartridge02 = Cartridge("pack08-02","炸弹人","Bomberman","迷宫街机",
    "方向键移动，动作键放弹。十字火焰可连锁引爆。炸开砖墙获得射程和弹仓，清敌后进入暗门。",
    make: { BrickBomber($0) }, demo: { t in
        InputFrame(held:[t<44 ? .right : t<75 ? .left : .down],pressed:t == 37 ? [.action] : [])
    })

private final class BrickBomber: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    typealias P = CabinetTile
    struct Fuse { let p: P; var ticks: Int; let reach: Int }
    struct Enemy { var mover: CabinetMover; let kind: Int }
    var walls = Set<P>(), bricks = Set<P>(), prizes: [P:Int] = [:], flames: [P:Int] = [:]
    var bombs: [Fuse] = [], enemies: [Enemy] = []
    var hero = CabinetMover(P(1,1))
    let level: Int
    var exit = P(17,13), reach = 2, stock = 1, speed = 16, score = 0, tick = 0
    var outcome: Outcome = .playing
    init(_ stage: Int) { level = max(1,min(3,stage)); setup() }
    func setup() {
        notes.removeAll(); walls = []; bricks = []; prizes = [:]; flames = [:]; bombs = []; enemies = []
        hero = CabinetMover(P(1,1)); score = 0; reach = 2; stock = 1; speed = 16; tick = 0; outcome = .playing
        exit = [P(17,13),P(1,13),P(17,1)][level-1]
        let spawns = [P(15,11),P(7,7),P(15,3),P(3,11),P(9,3)]
        for y in 1...13 { for x in 1...17 {
            let p = P(x,y)
            if x%2 == 0 && y%2 == 0 { walls.insert(p); continue }
            let n = (x*17+y*29+x*y*7+level*31)%19
            if p.distance(P(1,1))>2 && !spawns.prefix(level+2).contains(where: { $0.distance(p)<=1 }) && n < 5+level {
                bricks.insert(p)
            }
        } }
        bricks.formUnion([exit,P(4,1),P(1,4)]); bricks.remove(P(3,1))
        prizes[P(4,1)] = 0; prizes[P(1,4)] = 1
        for p in bricks.sorted(by: { $0.code<$1.code }) where p != exit && prizes[p] == nil {
            if (p.code*7+level)%10 == 1 { prizes[p] = p.code%3 }
        }
        enemies = spawns.prefix(level+2).enumerated().map { Enemy(mover:CabinetMover($0.element),kind:$0.offset%3) }
    }
    func open(_ p: P) -> Bool { p.interior && !walls.contains(p) && !bricks.contains(p) && !bombs.contains(where:{ $0.p == p }) }
    func detonate() {
        var broken = Set<P>()
        while let i = bombs.firstIndex(where:{ $0.ticks <= 0 || flames[$0.p] != nil }) {
            let b = bombs.remove(at:i); tone(80,0.19,2)
            let ray = cabinetCross(b.p,range:b.reach,walls:walls,crates:bricks)
            for p in ray { flames[p] = 37 }
            broken.formUnion(ray.intersection(bricks))
        }
        bricks.subtract(broken); score += broken.count*20
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { if f.pressed.contains(.action) { setup() }; return }
        tick += 1; hero.tick()
        flames = flames.compactMapValues { $0>1 ? $0-1 : nil }
        if hero.ready, let d = P.input(f), open(hero.tile+d) { hero.move(hero.tile+d,direction:d,period:speed) }
        if f.pressed.contains(.action) && bombs.count < stock && !bombs.contains(where: { $0.p == hero.tile }) {
            tone(360,0.045); bombs.append(Fuse(p:hero.tile,ticks:260,reach:reach))
        }
        for i in bombs.indices { bombs[i].ticks -= 1 }
        detonate()
        if !bricks.contains(hero.tile),let kind = prizes.removeValue(forKey:hero.tile) {
            if kind == 0 { reach = min(7,reach+1) }
            else if kind == 1 { stock = min(5,stock+1) }
            else { speed = max(10,speed-2) }
            score += 100; tone(730,0.11)
        }
        let before = enemies.count
        enemies.removeAll { flames[$0.mover.tile] != nil }
        for i in enemies.indices {
            var e = enemies[i]; e.mover.tick()
            if e.mover.ready {
                let p = e.mover.tile
                var dirs = P.directions.filter { open(p+$0) }
                if e.kind == 1 && p.distance(hero.tile)<9 {
                    let paths = cabinetDistances(hero.tile) { q in P.directions.map { q+$0 }.filter { self.open($0) } }
                    dirs.sort { (paths[p+$0] ?? 500) < (paths[p+$1] ?? 500) }
                } else {
                    if dirs.count > 1 { dirs.removeAll { $0 == P(-e.mover.heading.x,-e.mover.heading.y) } }
                    if e.kind == 0 && dirs.contains(e.mover.heading) { dirs = [e.mover.heading] }
                    else if !dirs.isEmpty { dirs = [dirs[(p.code+tick/17+i)%dirs.count]] }
                }
                if let dir = dirs.first { e.mover.move(p+dir,direction:dir,period:38-level*3-e.kind*2) }
            }
            enemies[i] = e
        }
        enemies.removeAll { flames[$0.mover.tile] != nil }
        score += (before-enemies.count)*250
        if flames[hero.tile] != nil || enemies.contains(where: { hypot($0.mover.x-hero.x,$0.mover.y-hero.y) < 20 }) { outcome = .lost; tone(117,0.25,1) }
        else if hero.tile == exit && !bricks.contains(exit) && enemies.isEmpty { score += 1000; tone(890,0.24); outcome = .won }
    }
    var stateKey: String {
        "\(hero.tile.code):\(bricks.map(\.code).sorted()):\(bombs.map { $0.p.code }):\(enemies.map { $0.mover.tile.code }):\(score):\(reach):\(stock):\(outcome)"
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x162e26)
        for y in 0..<15 { for x in 0..<19 {
            let p = P(x,y), a = p.cx-16, b = p.cy-16
            c.rect(a,b,32,32,(x+y)%2 == 0 ? 0x459a60 : 0x408d55)
            if walls.contains(p) || !p.interior {
                c.rect(a,b,32,32,0x2e4651); c.rect(a+1,b+1,29,26,0x99adae)
                c.rect(a+4,b+3,23,3,0xc4d1bc); c.rect(a+5,b+10,3,3,0x728889)
            } else if bricks.contains(p) {
                c.rect(a,b,32,32,0x633b38)
                for j in 0..<3 {
                    let seam = j%2 == 0 ? 11.0 : 22.0, yy = b+Double(j)*10
                    c.rect(a+1,yy+1,seam-2,8,0xc97d51); c.rect(a+seam,yy+1,31-seam,8,0xd68c58)
                    c.rect(a+2,yy+1,seam-4,2,0xeaa878)
                }
            } else if p == exit {
                c.rect(a+2,b+1,28,30,enemies.isEmpty ? 0xffd557 : 0x795f55); c.rect(a+6,b+5,20,26,0x2c3544)
                c.circle(a+22,b+20,2,0xffdb79)
            } else if let k = prizes[p] {
                c.circle(p.cx,p.cy,11,0x263d50); c.circle(p.cx,p.cy,8,[0xf37c42,0x58b8ee,0xefcd56][k])
                c.text(["F","B","S"][k],p.cx-4,p.cy-7,11,0xffffff)
            }
        } }
        for b in bombs {
            let x = b.p.cx, y = b.p.cy, r = 10+sin(Double(b.ticks)*0.12)*1.6
            c.circle(x,y+1,r,0x222335); c.circle(x-3,y-3,3,0x677586)
            c.line(x+2,y-7,x+6,y-14,2,0x956b56); c.circle(x+6,y-15,2.5,0xffcf5c)
        }
        for e in enemies {
            let x = e.mover.x, y = e.mover.y, colors: [UInt32] = [0xf69c47,0x916bca,0xec666d]
            c.circle(x,y,12,colors[e.kind]); c.circle(x-4,y-2,2,0x302f40); c.circle(x+4,y-2,2,0x302f40)
            if e.kind == 0 { c.line(x,y+9,x-3,y+16,2,0x593a35) }
            else { c.rect(x-10,y+8,6,5,0x47384c); c.rect(x+4,y+8,6,5,0x47384c) }
        }
        cabinetCharacter(c,hero.x,hero.y,0xf3f1e6,hero.heading,hero.ready ? 0 : tick,aquatic:false)
        for (p,time) in flames {
            let r = 8+Double(time)/5
            c.circle(p.cx,p.cy,r+2,0xff6a31); c.circle(p.cx,p.cy,r-2,0xffca45); c.circle(p.cx,p.cy,r*0.45,0xfff5ad)
        }
        cabinetPanel(c,"炸弹人","BRICKWORK  /  DEMOLITION",0xffad63,level,score,[("ENEMIES","\(enemies.count)"),("FUSE STOCK","\(stock-bombs.count) / \(stock)"),("BLAST RANGE","\(reach)")],outcome)
    }
}
