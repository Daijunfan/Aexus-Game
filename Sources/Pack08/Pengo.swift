import Foundation
import OldGamesArcadeCore

let cartridge09 = Cartridge("pack08-09","企鹅推冰","Pengo","迷宫街机",
    "方向键移动和转身，主键推面前冰块；推边墙震晕贴墙的雪蜂。滑冰压蜂或将三颗钻石排成紧邻直线。",
    make: { GlacierRink($0) }, demo: { t in
        InputFrame(held: t < 52 ? [.right] : [.down], pressed: t == 1 || t == 53 ? [.action] : [])
    })

private final class GlacierRink: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    typealias Cell = IceOrchardCell
    struct Bee { var p: Cell; var stunned = 0 }
    struct Slider { var p: Cell; let d: Cell; let gem: Bool; var hits = 0 }
    let level: Int
    var hero = Cell(1,5), face = Cell(1,0), ice = Set<Cell>(), gems = Set<Cell>()
    var swarm = [Bee](), slide: Slider?
    var score = 0, outcome = Outcome.playing, lives = 3
    var clock = 0, movement = 0, grace = 0, shake = 0
    var stateKey: String { "\(hero)|\(face)|\(ice.count)|\(gems.sorted { $0.y*19+$0.x < $1.y*19+$1.x })|\(slide?.p.x ?? -1)|\(swarm.map { $0.p })|\(score)|\(lives)" }
    init(_ l: Int) {
        level = min(3,max(1,l))
        for y in 0..<11 { for x in 0..<19 where x % 2 == 0 && y % 2 == 0 {
            ice.insert(Cell(x,y))
            if x % 4 == 0 && y != 4 && (x+y+level)%3 != 0 { ice.insert(Cell(x,min(10,y+1))) }
        }}
        ice = ice.filter { $0.y != 5 }
        ice.insert(Cell(2,5))
        for p in [Cell(4,2),Cell(8,2),Cell(6,level+4)] { ice.remove(p); gems.insert(p) }
        for n in 0..<(level+2) {
            let p = n == 0 ? Cell(12,5) : Cell(17,(n*2+1)%11)
            swarm.append(Bee(p:p))
        }
    }
    func filled(_ p: Cell) -> Bool {
        ice.contains(p) || gems.contains(p) || slide?.p == p
    }
    func push() {
        guard slide == nil else { return }
        let target = hero.plus(face)
        if !target.inside {
            shake = 40; tone(105,0.12,2)
            for n in swarm.indices {
                let p = swarm[n].p
                if (face.x != 0 && p.x == hero.x) || (face.y != 0 && p.y == hero.y) { swarm[n].stunned = 300 }
            }
            return
        }
        guard ice.contains(target) || gems.contains(target) else { return }
        let ahead = target.plus(face), gem = gems.contains(target)
        if ahead.inside && !filled(ahead) {
            ice.remove(target); gems.remove(target); slide = Slider(p:target,d:face,gem:gem); tone(gem ? 740 : 330,0.08,1)
        } else if !gem { ice.remove(target); score += 10 }
    }
    func advanceIce() {
        guard var s = slide else { return }
        let p = s.p.plus(s.d)
        if !p.inside || filled(p) || p == hero {
            if s.gem { gems.insert(s.p) } else { ice.insert(s.p) }
            slide = nil
            if gems.contains(where: { p in
                (gems.contains(p.plus(Cell(1,0))) && gems.contains(p.plus(Cell(2,0)))) ||
                (gems.contains(p.plus(Cell(0,1))) && gems.contains(p.plus(Cell(0,2))))
            }) { score += 2400; outcome = .won }
        } else {
            s.p = p
            let count = swarm.count; swarm.removeAll { $0.p == p }
            if swarm.count < count { s.hits += count - swarm.count; score += 200*s.hits; tone(460+Double(s.hits)*100,0.12) }
            slide = s
        }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1; movement = max(0,movement-1); grace = max(0,grace-1); shake = max(0,shake-1)
        if let d = Cell.direction(i) { face = d }
        if i.pressed.contains(.action) { push() }
        if movement == 0, let d = Cell.direction(i) {
            let p = hero.plus(d)
            if p.inside && !filled(p) { hero = p }
            movement = 12
        }
        if clock%4 == 0 { advanceIce() }
        if outcome == .won { tone(988,0.24); return }
        for n in swarm.indices {
            if swarm[n].stunned > 0 { swarm[n].stunned -= 1; continue }
            guard (clock+n*5)%(42-level*5) == 0 else { continue }
            let p = swarm[n].p, next = p.toward(hero) { !self.filled($0) }
            if next != p { swarm[n].p = next }
            else if let block = Cell.moves.map({p.plus($0)}).first(where:ice.contains) { ice.remove(block) }
        }
        for n in swarm.indices.reversed() where swarm[n].p == hero {
            if swarm[n].stunned > 0 { swarm.remove(at:n); score += 150 }
            else if grace == 0 {
                tone(122,0.22,2); lives -= 1; grace = 180; hero = Cell(1,5)
                ice.remove(hero)
                if lives == 0 { outcome = .lost }
            }
        }
        if swarm.isEmpty && outcome == .playing { score += 500*lives; outcome = .won; tone(988,0.24) }
    }
    func drawBlock(_ c: Canvas, _ p: Cell, _ gem: Bool) {
        let x = p.sx, y = p.sy
        c.rect(x-18,y-18,36,36,gem ? 0x925abf : 0x4b8ab8)
        c.rect(x-17,y-17,32,31,gem ? 0xe6bbf6 : 0xb3e7ee)
        c.line(x-14,y-14,x+13,y-14,2,0xf6fbff)
        if gem {
            c.line(x-10,y,x,y-10,4,0x9255ac); c.line(x,y-10,x+10,y,4,0xca77cd)
            c.line(x+10,y,x,y+11,4,0x9255ac); c.line(x,y+11,x-10,y,4,0xca77cd)
        } else {
            c.line(x-11,y+8,x-3,y,2,0xdff8fc); c.line(x-6,y+9,x+4,y-1,2,0xe8ffff)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x102b48)
        c.text("POLAR ICE RINK",98,18,24,0xdeffff)
        c.text("FLOE \(level)    SNOW BEES \(swarm.count)     ♥ \(lives)    \(score)",460,24,16,0x9ee9f1)
        c.rect(92,56,776,456,shake > 0 ? 0xffc24b : 0x6bb8ca)
        c.rect(100,64,760,440,0x245577)
        for y in 0..<11 { for x in 0..<19 where (x+y)%2 == 0 {
            let p = Cell(x,y); c.rect(p.sx-20,p.sy-20,40,40,0x2a5c7e)
        }}
        for p in ice { drawBlock(c,p,false) }
        for p in gems { drawBlock(c,p,true) }
        if let s = slide {
            c.line(s.p.sx-Double(s.d.x)*30,s.p.sy-Double(s.d.y)*30,s.p.sx,s.p.sy,9,0xc7fdff,0.5)
            drawBlock(c,s.p,s.gem)
        }
        for b in swarm {
            let x = b.p.sx, y = b.p.sy
            let yellow: UInt32 = b.stunned > 0 ? 0x9dbbce : 0xffce55
            c.circle(x-6,y-9,6,0xbdebdc); c.circle(x+6,y-9,6,0xbdebdc)
            c.circle(x,y+2,13,yellow); c.rect(x-10,y+6,20,4,0xae673b)
            c.circle(x-5,y-1,2.5,0x263548); c.circle(x+5,y-1,2.5,0x263548)
            if b.stunned > 0 { c.text("✦",x+8,y-24,13,0xfdf19b) }
        }
        let x = hero.sx, y = hero.sy
        if grace == 0 || clock%12 < 8 {
            c.circle(x,y,14,0xca3845); c.circle(x,y+4,11,0xf6f2da)
            c.circle(x+Double(face.x)*4,y-7,10,0xde4559)
            c.circle(x-3+Double(face.x)*4,y-8,2,0x20354b)
            c.circle(x+4+Double(face.x)*4,y-8,2,0x20354b)
            c.line(x+Double(face.x)*5,y-3,x+Double(face.x)*12,y-3,4,0xffbd43)
            c.line(x-11,y+14,x-3,y+14,4,0xf4ab38); c.line(x+3,y+14,x+11,y+14,4,0xf4ab38)
        }
        c.text("◆  ◆  ◆     ALIGN THE DIAMONDS",100,515,13,0xdcbef8)
    }
}
