import Foundation
import OldGamesArcadeCore

let cartridge05 = Cartridge("pack08-05", "打空气", "Dig Dug", "迷宫街机",
    "方向键挖土。朝隧道里的怪物按住主键泵气，胀满击破；挖开岩石下方后迅速让开。",
    make: { AirQuarry($0) }, demo: { frame in
        InputFrame(held: frame < 33 ? [.right] : [.action])
    })

private final class AirQuarry: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    private struct Critter {
        var p: Int
        let dragon: Bool
        var pressure = 0
        var direction = -1
    }
    private struct Boulder {
        var p: Int
        var shaking = 0, distance = 0
    }
    private let w = 27, h = 14, level: Int
    private var tunnels = Set<Int>(), monsters: [Critter] = [], rocks: [Boulder] = []
    private var hero = 0, aim = 1, tick = 0, walk = 0, spray = 0, hoseEnd: Int?
    private var fire: [Int] = [], flash = 0, shields = 3, grace = 100, pops = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    var stateKey: String { "\(hero):\(aim):\(tunnels.sorted()):\(monsters.map { [$0.p,$0.pressure] }):\(rocks.map(\.p)):\(shields):\(score)" }
    init(_ n: Int) { level = max(1,min(3,n)); reset() }

    private func reset() {
        notes.removeAll(keepingCapacity: true)
        tunnels = []; monsters = []; rocks = []; fire = []; hoseEnd = nil
        tick = 0; walk = 0; spray = 0; flash = 0; shields = 3; grace = 140; pops = 0
        score = 0; outcome = .playing; hero = 2*w + 3; aim = 1
        for x in 0..<w { tunnels.insert(x) }
        for y in 0...2 { tunnels.insert(y*w+3) }
        for i in 0..<(level+3) {
            let y = [2,5,9,12,7,11][i]
            let left = [4,16,3,17,8,10][i]
            for x in left...left+6 { tunnels.insert(y*w+x) }
            monsters.append(Critter(p:y*w+left+5,dragon:i%3==1))
        }
        for (x,y) in [(6,4),(13,2),(21,6),(10,8),(5,10),(18,10)] {
            rocks.append(Boulder(p:y*w+x))
            tunnels.insert(y*w+x)
        }
        tunnels.insert(hero)
    }
    private func adjacent(_ p: Int, _ d: Int) -> Int? {
        let x = p%w, q = p+d
        if q < 0 || q >= w*h || (d == 1 && x == w-1) || (d == -1 && x == 0) { return nil }
        return q
    }
    private func rockAt(_ p: Int) -> Bool { rocks.contains { $0.p == p } }
    private func nextStep(_ p: Int, phase: Bool) -> Int {
        var queue: [(Int,Int)] = [], seen = Set([p]), idx = 0
        for d in [-1,1,-w,w] {
            if let q = adjacent(p,d), (phase || tunnels.contains(q)) && !rockAt(q) {
                queue.append((q,q)); seen.insert(q)
            }
        }
        while idx < queue.count {
            let (v,first) = queue[idx]; idx += 1
            if v == hero { return first }
            for d in [-1,1,-w,w] {
                if let q = adjacent(v,d), (phase || tunnels.contains(q)) && !rockAt(q) && seen.insert(q).inserted { queue.append((q,first)) }
            }
        }
        return p
    }
    private func hurt() {
        if grace > 0 { return }
        shields -= 1; tone(shields == 0 ? 72 : 146,0.22,2)
        if shields == 0 { outcome = .lost; return }
        hero = 3; aim = w; grace = 245; hoseEnd = nil
    }
    private func pump() {
        var q = hero
        for _ in 0..<5 {
            guard let n = adjacent(q,aim), tunnels.contains(n), !rockAt(n) else { break }
            q = n
            if let i = monsters.firstIndex(where: { $0.p == q }) {
                if spray == 0 {
                    monsters[i].pressure += 1; spray = 17; tone(195+Double(monsters[i].pressure)*56,0.065,1)
                    if monsters[i].pressure >= 5 {
                        monsters.remove(at:i); tone(98,0.14,2); pops += 1; score += (q/w+2)*20
                    }
                }
                break
            }
        }
        hoseEnd = q
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick += 1; grace = max(0,grace-1); walk = max(0,walk-1); spray = max(0,spray-1)
        flash = max(0,flash-1); hoseEnd = nil
        let keys = input.held.union(input.pressed)
        if keys.contains(.action) { pump() }
        else if walk == 0 {
            let d = keys.contains(.left) ? -1 : keys.contains(.right) ? 1 : keys.contains(.up) ? -w : keys.contains(.down) ? w : 0
            if d != 0 {
                aim = d
                if let q = adjacent(hero,d), !rockAt(q) {
                    hero = q; walk = tunnels.insert(q).inserted ? 16 : 12
                }
            }
        }
        if !keys.contains(.action) && tick%60 == 0 {
            for i in monsters.indices { monsters[i].pressure = max(0,monsters[i].pressure-1) }
        }
        if tick%(39-level*4) == 0 {
            for i in monsters.indices where monsters[i].pressure == 0 {
                let p = monsters[i].p
                let phasing = (tick/140 + i)%5 == 0 || !tunnels.contains(p)
                let q = nextStep(p,phase:phasing)
                if !monsters.indices.contains(where: { $0 != i && monsters[$0].p == q }) {
                    if q != p { monsters[i].direction = q-p }
                    monsters[i].p = q
                }
            }
        }
        if tick%170 == 0 {
            fire = []
            for m in monsters where m.dragon && m.pressure == 0 {
                var p = m.p
                let d = m.p/w == hero/w ? (hero%w < m.p%w ? -1 : 1) : m.direction
                if abs(d) == 1 {
                    for _ in 0..<3 {
                        guard let q = adjacent(p,d), tunnels.contains(q), !rockAt(q) else { break }
                        fire.append(q); p = q
                    }
                }
            }
            flash = 35
        }
        for i in rocks.indices.reversed() {
            let pos = rocks[i].p
            if let q = adjacent(pos,w), tunnels.contains(q), !rockAt(q) {
                rocks[i].shaking += 1
                if rocks[i].shaking > 52 && tick%8 == 0 {
                    rocks[i].p = q; rocks[i].distance += 1
                    let count = monsters.count
                    monsters.removeAll { $0.p == q }
                    let killed = count - monsters.count
                    if killed > 0 { tone(68,0.21,2); score += 400*killed*killed }
                    if hero == q { hurt() }
                }
            } else if rocks[i].distance > 0 { rocks.remove(at:i) }
            else { rocks[i].shaking = 0 }
        }
        if monsters.contains(where: { $0.p == hero && $0.pressure == 0 }) || (flash > 0 && fire.contains(hero)) { hurt() }
        if monsters.isEmpty && outcome == .playing { outcome = .won; tone(792,0.32); score += 300*shields }
    }

    func draw(_ c: Canvas) {
        let origin = 102.0, top = 67.0, unit = 28.0
        func xy(_ p: Int) -> (Double,Double) { (origin + Double(p%w)*unit + 14, top + Double(p/w)*unit + 14) }
        c.rect(0,0,960,540,0x171e2e); c.rect(90,56,780,415,0x423b48)
        let earth: [UInt32] = [0xdeac5d,0xcb7c49,0xab5440,0x803b40]
        for y in 0..<h { for x in 0..<w {
            let p = y*w+x, (cx,cy) = xy(p)
            let shade = earth[min(3,y/4)]
            c.rect(cx-14,cy-14,28,28,shade)
            if tunnels.contains(p) {
                c.circle(cx,cy,14,0x22222e)
                for d in [1,w] {
                    if let q = adjacent(p,d), tunnels.contains(q) {
                        if d == 1 { c.rect(cx,cy-13,15,26,0x22222e) }
                        else { c.rect(cx-13,cy,26,15,0x22222e) }
                    }
                }
                for d in [-1,-w] {
                    if let q = adjacent(p,d), tunnels.contains(q) {
                        if d == -1 { c.rect(cx-14,cy-13,14,26,0x22222e) }
                        else { c.rect(cx-13,cy-14,26,14,0x22222e) }
                    }
                }
            } else {
                let v = Double((13*x+7*y)%17)
                c.rect(cx-11+v,cy-6,3,2,0x6d3737,0.6); c.rect(cx-v/2,cy+8,5,2,0xffde9f,0.75)
            }
        }}
        for rock in rocks {
            let (x,y) = xy(rock.p), jitter = rock.shaking > 0 ? Double(tick/4%3-1) : 0
            c.circle(x+jitter,y,13,0x6a6477); c.circle(x-3+jitter,y-3,9,0xa69aa0)
            c.line(x-5,y-5,x+1,y-7,2,0xdac0a8)
        }
        for m in monsters {
            let (x,y) = xy(m.p), r = 9.0+Double(m.pressure)*2.5
            let ghost = !tunnels.contains(m.p)
            let col: UInt32 = ghost ? 0xb9b6d6 : m.dragon ? 0x98d453 : 0xf45b53
            c.circle(x,y,r,col,ghost ? 0.65 : 1); c.circle(x-3,y-2,r*0.53,0xffdda0)
            c.circle(x-4,y-4,2.2,0x282637); c.circle(x+3,y-4,2.2,0x282637)
            c.line(x-6,y+r-2,x-10,y+r+2,3,col); c.line(x+5,y+r-2,x+9,y+r+2,3,col)
            if m.dragon { c.line(x+6,y-6,x+10,y-13,3,0xe9eb78) }
        }
        if flash > 0 { for p in fire { let (x,y) = xy(p); c.circle(x,y,10,0xfc7733); c.circle(x,y,5,0xffdc71) } }
        let (x,y) = xy(hero)
        if let end = hoseEnd { let (ex,ey) = xy(end); c.line(x,y,ex,ey,3,0xf7d37c); c.circle(ex,ey,4,0xf19d4d) }
        if grace == 0 || tick/8%2 == 0 {
            c.circle(x,y-5,9,0xf0e6cf); c.rect(x-8,y-7,16,6,0x467cbe)
            c.rect(x-6,y+2,13,8,0x5ea5db); c.circle(x-4,y+10,4,0xf25c4c); c.circle(x+5,y+10,4,0xf25c4c)
        }
        c.text("打空气  /  DIG DUG",99,16,24,0xffdd89)
        c.text("DEPTH  0\(level)     FOES  \(monsters.count)     LIFE  \(shields)     \(score)",490,23,16,0xd6e4e8)
        c.text(outcome == .playing ? "长按主键朝面对方向泵气  ·  引敌至悬岩下，挖开支撑" : (outcome == .won ? "矿井已清空  ·  R 再玩" : "矿井失守  ·  R 再玩"),102,489,17,0xe8dbbf)
    }
}
