import Foundation
import OldGamesArcadeCore

private struct InkPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    static func + (a: Self, b: Self) -> Self { Self(a.x + b.x, a.y + b.y) }
    static func - (a: Self, b: Self) -> Self { Self(a.x - b.x, a.y - b.y) }
    static func * (a: Self, b: Double) -> Self { Self(a.x * b, a.y * b) }
    var length: Double { hypot(x, y) }
    var unit: Self { self * (1 / max(0.001, length)) }
    static func heading(_ angle: Double) -> Self { Self(cos(angle), sin(angle)) }
}
private func pad(_ i: InputFrame, _ b: Button) -> Bool {
    i.held.contains(b) || i.pressed.contains(b)
}
private func challenge(_ n: Int) -> Int { min(3, max(1, n)) }
private func resultPanel(_ c: Canvas, _ o: Outcome, _ won: String, _ lost: String) {
    guard o != .playing else { return }
    c.rect(199, 354, 562, 106, 0x111724, 0.96)
    c.rect(199, 354, 7, 106, o == .won ? 0x80efaa : 0xf09781)
    c.text(o == .won ? won : lost, 235, 371, 27, 0xfff3d3)
    c.text(o == .won ? "回车继续  ·  R 重开本关" : "回车或 R 重新挑战", 237, 419, 15, 0xb5c5d2)
}
private struct Tile: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func moved(_ direction: Int) -> Tile {
        switch direction {
        case 0: return Tile(x, y - 1)
        case 1: return Tile(x + 1, y)
        case 2: return Tile(x, y + 1)
        default: return Tile(x - 1, y)
        }
    }
}
private func firstMove(from start: Tile, to goal: Tile, order: [Int], allowed: (Tile) -> Bool) -> Int? {
    var queue: [(Tile, Int)] = [(start, -1)]
    var visited: Set<Tile> = [start]
    var cursor = 0
    while cursor < queue.count {
        let (p, first) = queue[cursor]
        cursor += 1
        for d in order {
            let q = p.moved(d)
            guard !visited.contains(q), allowed(q) else { continue }
            let initial = first < 0 ? d : first
            if q == goal { return initial }
            visited.insert(q)
            queue.append((q, initial))
        }
    }
    return nil
}

private final class EagleCity: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Invader { var cell: Tile; var face: Int; var armor: Int; var serial: Int }
    struct Shot { var cell: Tile; var face: Int; var hostile: Bool }
    let level: Int
    let base = Tile(8, 12)
    var score = 0
    var outcome: Outcome = .playing
    var grid: [Int] = []
    var player = Tile(6, 11), facing = 0, hearts = 3, eagle = 2
    var foes: [Invader] = [], shots: [Shot] = []
    var tick = 0, reload = 0, strideDelay = 0, freeze = 0, shield = 0
    var spawned = 0, defeated = 0
    var star: Tile?
    var quota: Int { 4 + 2 * level }
    init(_ n: Int) { level = challenge(n); reset() }
    func reset() {
        score = 0; outcome = .playing; player = Tile(6, 11); facing = 0; hearts = 3; eagle = 2
        tick = 0; reload = 0; strideDelay = 0; freeze = 0; shield = 100
        spawned = 0; defeated = 0; foes = []; shots = []; star = nil
        grid = Array(repeating: 0, count: 17 * 13)
        for y in 1..<10 {
            for x in 1..<16 {
                let column = [2, 4, 8, 12, 14].contains(x)
                if column && (y + x + level) % 5 != 0 { grid[y * 17 + x] = 2 }
                if (y == 3 + level || y == 9 - level) && (x == 5 || x == 11) { grid[y * 17 + x] = 3 }
                if level >= 2 && (y == 5 || y == 6) && (x == 1 || x == 15) { grid[y * 17 + x] = 4 }
            }
        }
        for b in [Tile(7,11), Tile(8,11), Tile(9,11), Tile(7,12), Tile(9,12)] { grid[b.y * 17 + b.x] = 2 }
        spawn()
    }
    func inside(_ p: Tile) -> Bool { (0..<17).contains(p.x) && (0..<13).contains(p.y) }
    func terrain(_ p: Tile) -> Int { inside(p) ? grid[p.y * 17 + p.x] : 3 }
    func spawn() {
        guard spawned < quota else { return }
        let portals = [6, 10, 1, 15]
        for k in 0..<portals.count {
            let q = Tile(portals[(spawned + k) % portals.count], 0)
            if !foes.contains(where: { $0.cell == q }) && q != player {
                foes.append(Invader(cell: q, face: 2, armor: spawned % 4 == 3 ? 2 : 1, serial: spawned))
                spawned += 1
                return
            }
        }
    }
    func hurt() {
        guard shield == 0 else { return }
        hearts -= 1
        if hearts <= 0 { outcome = .lost; return }
        let home = [Tile(6,11), Tile(10,11), Tile(6,12), Tile(10,12)]
        player = home.first(where: { q in !foes.contains(where: { $0.cell == q }) }) ?? Tile(6,11)
        facing = 0; shield = 180
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; reload = max(0, reload - 1); strideDelay = max(0, strideDelay - 1)
        shield = max(0, shield - 1); freeze = max(0, freeze - 1)
        for (key, d) in [(Button.up,0), (.right,1), (.down,2), (.left,3)] where pad(i,key) {
            facing = d
            let q = player.moved(d)
            if strideDelay == 0 && terrain(q) == 0 && q != base && !foes.contains(where: { $0.cell == q }) {
                player = q; strideDelay = 13
            }
            break
        }
        if star == player { star = nil; freeze = 510; shield = max(180, shield); score += 90; chimes.play(.upgrade) }
        if (pad(i,.action) || pad(i,.click)) && reload == 0 {
            shots.append(Shot(cell:player, face:facing, hostile:false)); reload = 30; chimes.play(.launch)
        }
        if tick % 144 == 0 && foes.count < 3 + level / 2 { spawn() }
        if freeze == 0 {
            for k in foes.indices {
                let e = foes[k]
                guard (tick + e.serial * 15) % (38 - 3 * level) == 0 else { continue }
                let target = e.serial % 3 == 1 ? player : base
                let order = e.serial % 2 == 0 ? [2,3,1,0] : [2,1,3,0]
                let d = firstMove(from:e.cell,to:target,order:order) { q in
                    let t = self.terrain(q)
                    return self.inside(q) && t != 3 && t != 4
                } ?? e.face
                let q = e.cell.moved(d); foes[k].face = d
                let blocked = terrain(q) != 0 || q == target || q == player || q == base
                if blocked || (tick / 32 + e.serial) % 3 == 0 {
                    shots.append(Shot(cell:e.cell,face:d,hostile:true))
                }
                if !blocked && !foes.contains(where: { $0.cell == q }) { foes[k].cell = q }
            }
        }
        if tick % 5 == 0 {
            var next: [Shot] = []
            for var s in shots {
                s.cell = s.cell.moved(s.face)
                guard inside(s.cell) else { continue }
                let t = terrain(s.cell)
                if t == 1 || t == 2 { grid[s.cell.y * 17 + s.cell.x] -= 1; continue }
                if t == 3 { continue }
                if s.cell == base {
                    if s.hostile { eagle -= 1; if eagle <= 0 { outcome = .lost } }
                    continue
                }
                if s.hostile && s.cell == player { hurt(); continue }
                if !s.hostile, let idx = foes.firstIndex(where: { $0.cell == s.cell }) {
                    foes[idx].armor -= 1
                    if foes[idx].armor <= 0 {
                        defeated += 1; score += 100; chimes.play(.strike)
                        if defeated % 2 == 0 { star = s.cell }
                        foes.remove(at: idx)
                    }
                    continue
                }
                if let crossing = next.firstIndex(where: { $0.hostile != s.hostile && $0.cell == s.cell }) { next.remove(at: crossing) }
                else { next.append(s) }
            }
            shots = next
        }
        if outcome == .playing && defeated >= quota { outcome = .won; score += hearts * 100 + eagle * 75 }
    }
    var stateKey: String {
        let enemies = foes.map { "\($0.cell.x),\($0.cell.y),\($0.armor)" }.joined(separator:"/")
        let bolts = shots.map { "\($0.cell.x),\($0.cell.y),\($0.face),\($0.hostile)" }.joined(separator:"/")
        return "\(player)-\(facing)-\(hearts)-\(eagle)-\(defeated)-\(star as Any)-\(enemies)-\(bolts)-\(grid)-\(outcome.rawValue)"
    }
    func tank(_ c: Canvas, _ p: Tile, _ d: Int, _ color: UInt32, _ dark: UInt32) {
        let x = 43.0 + Double(p.x) * 35, y = 54.0 + Double(p.y) * 35
        let f = InkPoint.heading(Double(d) * .pi / 2 - .pi / 2)
        let side = InkPoint(-f.y, f.x)
        let mid = InkPoint(x + 17.5, y + 17.5)
        for sign in [-1.0,1.0] {
            let center = mid + side * (10 * sign)
            let a = center - f * 11, b = center + f * 11
            c.line(a.x,a.y,b.x,b.y,7,dark)
            for n in -2...2 {
                let b = center + f * Double(n * 4)
                c.line(b.x - side.x * 2,b.y - side.y * 2,b.x + side.x * 2,b.y + side.y * 2,2,color)
            }
        }
        c.circle(mid.x,mid.y,9,color); c.circle(mid.x - 1,mid.y - 1,5,dark)
        let end = mid + f * 16
        c.line(mid.x,mid.y,end.x,end.y,5,color)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x252729); c.rect(36,47,609,469,0x85897e)
        c.rect(43,54,595,455,0x151b1a)
        for y in 0..<13 {
            for x in 0..<17 {
                let p = Tile(x,y), a = 43.0 + Double(x)*35, b = 54.0 + Double(y)*35
                switch terrain(p) {
                case 1,2:
                    let damaged = terrain(p) == 1
                    for row in 0..<4 {
                        for col in 0..<3 where !damaged || (row + col) % 3 != 1 {
                            let offset = row % 2 == 0 ? 0.0 : -5.0
                            let left = max(0, Double(col)*16 + offset)
                            let right = min(34, Double(col)*16 + offset + 15)
                            if right > left { c.rect(a+left,b+Double(row*8),right-left,7,0xb56446); c.rect(a+left,b+Double(row*8),right-left,2,0xdf9564) }
                        }
                    }
                case 3:
                    c.rect(a,b,34,34,0x89908d); c.rect(a+4,b+4,25,25,0x535e60)
                    c.line(a+4,b+4,a+29,b+4,2,0xc9d1c8)
                case 4:
                    c.rect(a,b,35,35,0x28556d)
                    for h in [8.0,20.0] { c.line(a+2,b+h,a+13,b+h+1,2,0x65bac9); c.line(a+19,b+h+2,a+31,b+h,2,0x5596af) }
                default: c.rect(a+4,b+4,2,2,0x343834)
                }
            }
        }
        let bx = 43.0 + Double(base.x)*35 + 17, by = 54.0 + Double(base.y)*35 + 18
        for s in [-1.0,1.0] {
            for n in 0..<3 { c.line(bx,by+3,bx+s*(14-Double(n)*3),by-10+Double(n)*5,3,0xffcc67) }
        }
        c.circle(bx,by,5,0xf8e2aa); c.circle(bx+2,by-4,3,0xefeedd)
        if let p = star {
            let x = 60.5 + Double(p.x)*35, y = 71.5 + Double(p.y)*35
            c.circle(x,y,11,0x2c8989); c.text("✦",x-8,y-11,17,0xffea89)
        }
        for e in foes { tank(c,e.cell,e.face,e.armor > 1 ? 0xe5c8e7 : 0xe58b74,0x5e4a48) }
        tank(c,player,facing,0xffdb72,0x786a40)
        if shield > 0 { let x = 60.5 + Double(player.x)*35, y = 71.5 + Double(player.y)*35; c.circle(x,y,17,0x94ece1,0.24) }
        for s in shots { c.circle(60.5+Double(s.cell.x)*35,71.5+Double(s.cell.y)*35,4,s.hostile ? 0xff9380 : 0xffead0) }
        c.text("BATTLE CITY   /   坦克大战",42,13,23,0xffe1a4)
        c.rect(670,54,245,455,0x313733)
        c.text("EAGLE  GUARD",692,80,23,0xf2cf83)
        c.text("守卫鹰徽  •  区域 \(level)",692,117,17,0xd5dfcc)
        for (n,s) in ["鹰徽耐久   \(max(0,eagle)) / 2","备用战车   \(max(0,hearts))","击退增援   \(defeated) / \(quota)","得分   \(score)"].enumerated() { c.text(s,692,171+Double(n)*43,19,0xebeee0) }
        c.text("箭头移动 · 主键射击",692,394,16,0xdcce9b)
        c.text("拾取星徽冻结敌群",692,427,16,0x99dfd3)
        if freeze > 0 { c.text("冻结生效",692,465,17,0x9ef1ef) }
        resultPanel(c,outcome,"鹰徽守住了  /  SECTOR CLEAR","鹰徽防线失守  /  GAME OVER")
    }
}

private struct InkWall {
    let x, y, w, h: Double
    func touches(_ p: InkPoint, _ radius: Double) -> Bool {
        let a = min(x + w, max(x, p.x)), b = min(y + h, max(y, p.y))
        return hypot(a - p.x, b - p.y) <= radius
    }
}
private final class MirrorMaze: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Rig { var pos: InkPoint; var yaw: Double; var cool = 0 }
    struct Marble { var pos: InkPoint; var vel: InkPoint; var age: Int; var side: Int; var banks: Int }
    let level: Int
    let pitch = 83.0, origin = InkPoint(146,74)
    var score = 0
    var outcome: Outcome = .playing
    var blue = Rig(pos:InkPoint(0,0),yaw:0), pink = Rig(pos:InkPoint(0,0),yaw:0)
    var walls: [InkWall] = [], passages: Set<Int> = [], marbles: [Marble] = []
    var blueWins = 0, pinkWins = 0, ticks = 0, pause = 0, two = false
    var waypoint: InkPoint?
    var impact: InkPoint?, flare = 0
    init(_ n: Int) { level = challenge(n); reset() }
    func legal(_ q: Tile) -> Bool { (0..<8).contains(q.x) && (0..<5).contains(q.y) }
    func edge(_ a: Tile, _ b: Tile) -> Int {
        let j = a.y * 8 + a.x, k = b.y * 8 + b.x
        return min(j,k)*40 + max(j,k)
    }
    func center(_ q: Tile) -> InkPoint {
        origin + InkPoint((Double(q.x)+0.5)*pitch,(Double(q.y)+0.5)*pitch)
    }
    func cell(_ p: InkPoint) -> Tile {
        Tile(min(7,max(0,Int((p.x-origin.x)/pitch))), min(4,max(0,Int((p.y-origin.y)/pitch))))
    }
    func layout() {
        passages = []; walls = []
        var stack = [Tile(0,0)], visited: Set<Tile> = [Tile(0,0)]
        var seed = level * 373 + (blueWins + pinkWins) * 23
        while let p = stack.last {
            let nbr = (0..<4).map { p.moved($0) }.filter { legal($0) && !visited.contains($0) }
            guard !nbr.isEmpty else { stack.removeLast(); continue }
            seed = (seed * 125 + 37) % 65521
            let q = nbr[seed % nbr.count]
            visited.insert(q); passages.insert(edge(p,q)); stack.append(q)
        }
        for y in 0..<5 {
            for x in 0..<8 {
                let p = Tile(x,y)
                for d in [1,2] {
                    let q = p.moved(d)
                    if legal(q) && (x*5+y*7+d*2+level) % (4+level) == 0 { passages.insert(edge(p,q)) }
                }
            }
        }
        for y in 0..<5 {
            for x in 0..<8 {
                let p = Tile(x,y), l = origin.x + Double(x)*pitch, t = origin.y + Double(y)*pitch
                if x == 0 { walls.append(InkWall(x:l-3,y:t-3,w:6,h:pitch+6)) }
                if y == 0 { walls.append(InkWall(x:l-3,y:t-3,w:pitch+6,h:6)) }
                if x == 7 || !passages.contains(edge(p,p.moved(1))) { walls.append(InkWall(x:l+pitch-3,y:t-3,w:6,h:pitch+6)) }
                if y == 4 || !passages.contains(edge(p,p.moved(2))) { walls.append(InkWall(x:l-3,y:t+pitch-3,w:pitch+6,h:6)) }
            }
        }
    }
    func reset() {
        score=0; outcome = .playing; blueWins=0; pinkWins=0; ticks=0; two=false
        impact=nil; flare=0; pause=0; newRound()
    }
    func newRound() {
        layout(); marbles=[]; waypoint=nil
        let a = Tile(0,(blueWins+pinkWins)%2 == 0 ? 0 : 4)
        let b = Tile(7,4-a.y)
        let first = (0..<4).first(where: { let q = a.moved($0); return legal(q) && passages.contains(edge(a,q)) }) ?? 1
        blue = Rig(pos:center(a),yaw:Double(first)*(.pi/2) - .pi/2)
        pink = Rig(pos:center(b),yaw:.pi)
    }
    func blocked(_ p: InkPoint, _ r: Double) -> Bool { walls.contains { $0.touches(p,r) } }
    func drive(_ rig: Rig, _ turn: Double, _ throttle: Double, _ other: InkPoint) -> Rig {
        var next = rig; next.yaw += turn
        let shift = InkPoint.heading(next.yaw) * throttle
        let a = InkPoint(next.pos.x+shift.x,next.pos.y)
        if !blocked(a,13) && (a-other).length > 25 { next.pos = a }
        let b = InkPoint(next.pos.x,next.pos.y+shift.y)
        if !blocked(b,13) && (b-other).length > 25 { next.pos = b }
        return next
    }
    func aim(_ from: Double, _ vector: InkPoint) -> Double {
        let d = atan2(vector.y,vector.x) - from
        return atan2(sin(d),cos(d))
    }
    func visible(_ a: InkPoint, _ b: InkPoint) -> Bool {
        let v = b-a, steps = max(1,Int(v.length/6))
        return !(1...steps).contains { blocked(a + v * (Double($0)/Double(steps)),3) }
    }
    func fire(_ rig: Rig, side: Int) -> Int {
        guard rig.cool <= 0, marbles.filter({ $0.side == side }).count < 4 else { return rig.cool }
        let f = InkPoint.heading(rig.yaw), muzzle = rig.pos + f*18
        let launch = blocked(muzzle,3) ? rig.pos : muzzle
        marbles.append(Marble(pos:launch,vel:f*3.1,age:0,side:side,banks:0))
        chimes.play(.launch)
        return 57
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        if [Button.p2Left,.p2Right,.p2Up,.p2Down,.p2Action].contains(where: { pad(i,$0) }) { two = true }
        ticks += 1; flare = max(0,flare - 1)
        if pause > 0 { pause -= 1; if pause == 0 { newRound() }; return }
        blue.cool=max(0,blue.cool-1); pink.cool=max(0,pink.cool-1)
        let turn = (pad(i,.right) ? 0.037 : 0) - (pad(i,.left) ? 0.037 : 0)
        let speed = (pad(i,.up) ? 1.47 : 0) - (pad(i,.down) ? 1.05 : 0)
        blue = drive(blue,turn,speed,pink.pos)
        if pad(i,.action) || pad(i,.click) { blue.cool = fire(blue,side:0) }
        if two {
            let angle = (pad(i,.p2Right) ? 0.037 : 0) - (pad(i,.p2Left) ? 0.037 : 0)
            let travel = (pad(i,.p2Up) ? 1.47 : 0) - (pad(i,.p2Down) ? 1.05 : 0)
            pink = drive(pink,angle,travel,blue.pos)
            if pad(i,.p2Action) { pink.cool = fire(pink,side:1) }
        } else {
            let sight = (pink.pos-blue.pos).length < 245 && visible(pink.pos,blue.pos)
            if !sight && (waypoint == nil || (pink.pos - (waypoint ?? pink.pos)).length < 4) {
                let start = cell(pink.pos), target = cell(blue.pos)
                var queue: [(Tile,Tile)] = [(start,start)], seen: Set<Tile> = [start], cursor = 0
                waypoint = center(start)
                while cursor < queue.count {
                    let (p,first) = queue[cursor]; cursor += 1
                    if p == target { waypoint = center(first); break }
                    for d in 0..<4 {
                        let q = p.moved(d)
                        if legal(q) && passages.contains(edge(p,q)) && !seen.contains(q) {
                            seen.insert(q); queue.append((q,p == start ? q : first))
                        }
                    }
                }
            }
            if sight { waypoint = nil }
            let goal = sight ? blue.pos : waypoint ?? blue.pos
            let diff = aim(pink.yaw,goal-pink.pos), speed = sight ? 0.0 : (abs(diff) < 0.4 ? 0.89+Double(level)*0.12 : 0)
            pink = drive(pink,min(0.033,max(-0.033,diff)),speed,blue.pos)
            if sight && abs(diff) < 0.12 && ticks % (12-level*2) == 0 { pink.cool = fire(pink,side:1) }
        }
        var kept: [Marble] = []
        for var b in marbles {
            b.age += 1
            let vx = InkPoint(b.pos.x+b.vel.x,b.pos.y), vy = InkPoint(b.pos.x,b.pos.y+b.vel.y)
            let hitX = blocked(vx,3), hitY = blocked(vy,3)
            if hitX { b.vel.x *= -1 }
            if hitY { b.vel.y *= -1 }
            if hitX || hitY { b.banks += 1; chimes.play(.pulse) }
            let q = b.pos + b.vel
            if !blocked(q,3) { b.pos = q }
            else if !hitX && !hitY { b.vel = b.vel * -1; b.banks += 1 }
            let hitBlue = (b.pos-blue.pos).length < 14 && (b.side != 0 || b.banks > 0 || b.age > 14)
            let hitPink = (b.pos-pink.pos).length < 14 && (b.side != 1 || b.banks > 0 || b.age > 14)
            if hitBlue || hitPink {
                if hitBlue { pinkWins += 1 } else { blueWins += 1; score += 200 + min(b.banks,6)*20 }
                chimes.play(hitBlue ? .loss : .claim)
                impact = hitBlue ? blue.pos : pink.pos; flare = 75; pause = 80; marbles=[]
                if blueWins >= 3 { outcome = .won }
                if pinkWins >= 3 { outcome = .lost }
                return
            }
            if b.age < 620 && b.banks < 11 { kept.append(b) }
        }
        marbles = kept
    }
    func drawRig(_ c: Canvas, _ rig: Rig, _ color: UInt32) {
        let v = InkPoint.heading(rig.yaw), side = InkPoint(-v.y,v.x)
        for n in [-1.0,1.0] {
            let m = rig.pos + side*(10*n), a=m-v*10, b=m+v*10
            c.line(a.x,a.y,b.x,b.y,7,0x071922)
            c.line(a.x,a.y,b.x,b.y,2,color)
        }
        c.circle(rig.pos.x,rig.pos.y,11,color)
        let e = rig.pos + v*18
        c.line(rig.pos.x,rig.pos.y,e.x,e.y,6,0x142d37); c.circle(rig.pos.x,rig.pos.y,4,0xfff1d1)
    }
    var stateKey: String {
        let v = marbles.map { "\(Int($0.pos.x)),\(Int($0.pos.y)),\($0.banks)" }.joined(separator:"/")
        return "\(Int(blue.pos.x)),\(Int(blue.pos.y)),\(Int(blue.yaw*100))|\(Int(pink.pos.x)),\(Int(pink.pos.y))|\(blueWins):\(pinkWins)|\(two)|\(v)|\(outcome.rawValue)"
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x10212c); c.rect(135,63,686,437,0x244752); c.rect(146,74,664,415,0x182f3a)
        for j in 0..<5 { for k in 0..<8 { let m=center(Tile(k,j)); c.circle(m.x,m.y,2,0x38606a); c.circle(m.x-19,m.y-19,1,0x36525b) } }
        for w in walls { c.rect(w.x+1,w.y+3,w.w,w.h,0x0b1d26); c.rect(w.x,w.y,w.w,w.h,0x6ea5a6); c.rect(w.x,w.y,w.w,min(2,w.h),0xb4c8b8) }
        for b in marbles {
            let tail = b.pos - b.vel*2.5, col: UInt32 = b.side == 0 ? 0x70f2e0 : 0xff997f
            c.line(tail.x,tail.y,b.pos.x,b.pos.y,3,col,0.5); c.circle(b.pos.x,b.pos.y,3.7,0xfff9de)
        }
        drawRig(c,blue,0x53e3d5); drawRig(c,pink,0xff917e)
        if let p=impact, flare > 0 {
            for j in 0..<12 { let f=InkPoint.heading(Double(j) * Double.pi / 6), a=p+f*(12+Double(75-flare)*0.24), b=a+f*6; c.line(a.x,a.y,b.x,b.y,2,0xffe0a4,Double(flare)/75) }
        }
        c.text("TANK TROUBLE",34,15,27,0xafefde); c.text("坦克动荡  /  镜墙 \(level)",282,22,18,0xdbe4ce)
        c.text("先得三分   FIRST TO THREE",684,22,16,0xabc9c5)
        c.text("P1",38,154,30,0x64eee1); c.text("\(blueWins)",44,207,43,0xb6f4ed)
        c.text(two ? "P2" : "CPU",843,154,27,0xff9e8c); c.text("\(pinkWins)",852,207,43,0xffcab8)
        c.text("左右转向  ·  上下行驶  ·  主键发射  ·  留意反弹弹珠",146,507,16,0xc4d8cb)
        c.text(two ? "双人对局" : "二号键入场",713,507,16,0xffb8a0)
        resultPanel(c,outcome,"青队夺得本场  /  CYAN WINS","珊瑚队夺得本场  /  CORAL WINS")
    }
}

private final class CircuitRanger: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Drone { var p: InkPoint; let serial: Int; var hp: Int }
    struct Pulse { var p: InkPoint; let v: InkPoint; let enemy: Bool; var life: Int }
    let level: Int
    var score = 0, hull = 6
    var outcome: Outcome = .playing
    var body = InkPoint(108,372), chassis = 0.0, turret = 0.0
    var drones: [Drone] = [], pulses: [Pulse] = []
    var blocks: [InkWall] = [], stations: [InkPoint] = [], hp: [Int] = []
    var clickedAim=false, carrying=false, delivered=0, ticks=0, serial=0, reload=0, evade=0, charge=160
    var rover=InkPoint(112,374), waypoint=0, barrier=0
    let exit = InkPoint(827,399)
    let trail = [InkPoint(197,374),InkPoint(274,424),InkPoint(455,424),InkPoint(455,294),InkPoint(605,294),InkPoint(640,387),InkPoint(827,399)]
    init(_ n: Int) { level = challenge(n); reset() }
    func reset() {
        score=0; hull=6; outcome = .playing; body=InkPoint(108,372); chassis=0; turret=0
        drones=[]; pulses=[]; clickedAim=false; carrying=false; delivered=0; ticks=0; serial=0; reload=0; evade=0; charge=160; barrier=0
        rover=InkPoint(112,374); waypoint=0
        blocks=[InkWall(x:191,y:141,w:92,h:44),InkWall(x:313,y:257,w:90,h:85),InkWall(x:504,y:128,w:113,h:56),InkWall(x:665,y:307,w:89,h:41)]
        if level == 2 { blocks.append(InkWall(x:536,y:377,w:54,h:46)) }
        stations = level == 1 ? [InkPoint(218,373),InkPoint(420,177),InkPoint(735,215)] : [InkPoint(297,194),InkPoint(523,309),InkPoint(801,174)]
        hp=Array(repeating:level == 2 ? 4 : 1,count:stations.count)
        drone(); drone()
    }
    func drone() {
        let entry=[InkPoint(788,115),InkPoint(867,297),InkPoint(534,101),InkPoint(799,453)]
        drones.append(Drone(p:entry[serial % entry.count],serial:serial,hp:2)); serial += 1
    }
    func bounds(_ p: InkPoint, _ r: Double) -> Bool {
        p.x >= 40+r && p.x <= 918-r && p.y >= 78+r && p.y <= 469-r
    }
    func free(_ p: InkPoint, _ r: Double) -> Bool { bounds(p,r) && !blocks.contains(where: { $0.touches(p,r) }) }
    func hurt(_ hit: Int) {
        if barrier > 0 || evade > 0 { return }
        hull -= hit; evade = 85; if hull <= 0 { outcome = .lost }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; reload=max(0,reload-1); evade=max(0,evade-1); barrier=max(0,barrier-1)
        charge=min(180,charge+1)
        if i.pressed.contains(.alt) && charge >= 115 { charge -= 115; barrier=75; chimes.play(.upgrade) }
        var v=InkPoint((pad(i,.right) ? 1 : 0)-(pad(i,.left) ? 1 : 0),(pad(i,.down) ? 1 : 0)-(pad(i,.up) ? 1 : 0))
        if v.length > 0 {
            chassis = atan2(v.y,v.x); v = v.unit * (barrier>0 ? 2.75 : 1.72)
            let a = InkPoint(body.x+v.x,body.y)
            if free(a,14) { body=a }
            let b = InkPoint(body.x,body.y+v.y)
            if free(b,14) { body=b }
        }
        if pad(i,.click) || (i.x != 480 || i.y != 270) { clickedAim = true }
        if clickedAim && i.x.isFinite && i.y.isFinite {
            let d=InkPoint(i.x,i.y)-body
            if d.length > 2 { turret=atan2(d.y,d.x) }
        } else {
            var candidates = drones.map { $0.p }
            if level == 2 { candidates += stations.indices.filter { hp[$0]>0 }.map { stations[$0] } }
            if let nearest=candidates.min(by: { ($0-body).length < ($1-body).length }), (nearest-body).length < 310 {
                let d=nearest-body; turret=atan2(d.y,d.x)
            } else { turret=chassis }
        }
        if (pad(i,.action) || pad(i,.click)) && reload == 0 {
            let f=InkPoint.heading(turret)
            pulses.append(Pulse(p:body+f*16,v:f*5.8,enemy:false,life:115)); reload=17; chimes.play(.pulse)
        }
        for k in drones.indices {
            var e=drones[k]
            let ang=Double(ticks)*0.005+Double(e.serial)*2.1, radius=128+Double((e.serial*29)%63)
            let target=body+InkPoint.heading(ang)*radius
            e.p=e.p+(target-e.p).unit*(0.61+Double(level)*0.1)
            e.p.x=min(896,max(62,e.p.x)); e.p.y=min(447,max(99,e.p.y))
            if (ticks+e.serial*53) % (230-level*21) == 0 {
                let f=(body-e.p).unit
                pulses.append(Pulse(p:e.p+f*9,v:f*(1.75+Double(level)*0.11),enemy:true,life:250))
            }
            drones[k]=e
        }
        var live: [Pulse] = []
        for var shot in pulses {
            shot.life -= 1; shot.p=shot.p+shot.v
            guard shot.life > 0 && free(shot.p,2) else { continue }
            if shot.enemy {
                if (shot.p-body).length < 15 { hurt(1); continue }
            } else {
                if let k=drones.firstIndex(where: { ($0.p-shot.p).length < 14 }) {
                    drones[k].hp -= 1
                    if drones[k].hp <= 0 { drones.remove(at:k); score += 55; charge=min(180,charge+35) }
                    continue
                }
                if level == 2, let k=stations.indices.first(where: { hp[$0] > 0 && (stations[$0]-shot.p).length < 18 }) {
                    hp[k] -= 1
                    if hp[k] == 0 { delivered += 1; score += 120 }
                    continue
                }
            }
            live.append(shot)
        }
        pulses=live
        if ticks % (550-level*55) == 0 && drones.count < 3 { drone() }
        if level == 1 {
            if !carrying, let k=stations.indices.first(where: { hp[$0]>0 && (stations[$0]-body).length < 24 }) { hp[k]=0; carrying=true; score += 25 }
            if carrying && (body-exit).length < 33 { carrying=false; delivered += 1; score += 115; hull=min(6,hull+1) }
        }
        if level == 3 && waypoint < trail.count && (body-rover).length < 97 {
            let q=trail[waypoint], d=q-rover
            if d.length < 1.1 { rover=q; waypoint += 1; score += 35 }
            else { rover=rover+d.unit*0.82 }
        }
        if outcome == .playing && ((level != 3 && delivered == 3) || (level == 3 && waypoint == trail.count)) {
            outcome = .won; score += hull*50; chimes.play(.win)
        }
    }
    var stateKey: String {
        let e=drones.map { "\(Int($0.p.x)),\(Int($0.p.y)),\($0.hp)" }.joined(separator:"/")
        let bullets=pulses.map { "\(Int($0.p.x)),\(Int($0.p.y))" }.joined(separator:"/")
        return "\(Int(body.x)),\(Int(body.y)),\(Int(turret*100)),\(hull)|\(hp),\(delivered),\(carrying)|\(Int(rover.x)),\(Int(rover.y)),\(waypoint)|\(barrier>0)|\(e)|\(bullets)|\(outcome.rawValue)"
    }
    func draw(_ c: Canvas) {
        let sand: UInt32 = level == 1 ? 0xcab783 : level == 2 ? 0x989c9a : 0xa6b198
        c.rect(0,0,960,540,0x1c2a2e); c.rect(36,74,886,399,0x667875); c.rect(40,78,878,391,sand)
        for j in 0..<96 {
            let x=43+Double((j*203+level*7)%870), y=84+Double((j*61)%373)
            c.line(x,y,x+Double(j%5)+2,y+1,1,0x635e46,0.36)
        }
        var last=InkPoint(100,374)
        for p in trail { c.line(last.x,last.y,p.x,p.y,18,0x8b8265,0.44); c.line(last.x,last.y,p.x,p.y,2,0xcfc4a2); last=p }
        for w in blocks {
            c.rect(w.x+5,w.y+7,w.w,w.h,0x514e40,0.48); c.rect(w.x,w.y,w.w,w.h,0x606c66)
            c.rect(w.x+2,w.y+2,w.w-4,w.h-10,0x90998c)
            for n in 1..<4 { let x=w.x+w.w*Double(n)/4; c.line(x,w.y+5,x,w.y+w.h-12,2,0x737c72) }
            c.rect(w.x+3,w.y+w.h-7,w.w-6,3,0xb0a982)
        }
        if level != 2 {
            c.circle(exit.x,exit.y,26,0x325d57); c.circle(exit.x,exit.y,21,0x639486)
            c.line(exit.x-10,exit.y,exit.x,exit.y+9,3,0xefebbc); c.line(exit.x,exit.y+9,exit.x+12,exit.y-9,3,0xefebbc)
        }
        if level <= 2 {
            for k in stations.indices where hp[k]>0 {
                let p=stations[k]
                if level==1 {
                    c.rect(p.x-10,p.y-11,20,22,0x394f4c); c.rect(p.x-7,p.y-8,14,15,0xf4c85a)
                    c.rect(p.x-3,p.y-14,6,4,0x3c554a); c.line(p.x-4,p.y,p.x+4,p.y,3,0x625338)
                } else {
                    c.circle(p.x,p.y,19,0x665c5b); c.circle(p.x,p.y,14,0x984b5c); c.circle(p.x,p.y,5,0xffe49d)
                    for j in 0..<3 { let f=InkPoint.heading(Double(j)*2.094+Double(ticks)*0.012), b=p+f*17; c.line(p.x,p.y,b.x,b.y,3,0xf2a398) }
                    c.rect(p.x-15,p.y+23,30,3,0x544d4b); c.rect(p.x-15,p.y+23,Double(hp[k])*7.5,3,0xf27982)
                }
            }
        } else {
            c.circle(rover.x,rover.y,35,0x62bda5,0.22); c.rect(rover.x-12,rover.y-8,24,16,0x426567)
            c.rect(rover.x-8,rover.y-11,14,13,0xece5b5); c.circle(rover.x-8,rover.y+9,5,0x354344); c.circle(rover.x+8,rover.y+9,5,0x354344)
        }
        for e in drones {
            let p=e.p; c.circle(p.x+3,p.y+6,12,0x4c4f4a,0.28)
            for s in [-1.0,1.0] { c.line(p.x,p.y,p.x+s*12,p.y-4,4,0x543b41); c.line(p.x+s*8,p.y-6,p.x+s*17,p.y-6,3,0xad5d69) }
            c.circle(p.x,p.y,8,0x824453); c.circle(p.x,p.y-1,3,0xffc7a0)
        }
        for b in pulses { let a=b.p-b.v*1.2; c.line(a.x,a.y,b.p.x,b.p.y,3,b.enemy ? 0xb93653 : 0xe6fdc6) }
        let f=InkPoint.heading(chassis), side=InkPoint(-f.y,f.x)
        for n in [-1.0,1.0] { let m=body+side*(9*n), a=m-f*12, b=m+f*12; c.line(a.x,a.y,b.x,b.y,8,0x394a47) }
        c.circle(body.x,body.y,12,0x447769); c.circle(body.x,body.y,8,0x87b297)
        let end=body+InkPoint.heading(turret)*21
        c.line(body.x,body.y,end.x,end.y,5,0x354e4c)
        if carrying { c.circle(body.x,body.y,4,0xffcd56) }
        if evade>0 || barrier>0 { c.circle(body.x,body.y,21,0xc2f5d9,0.37) }
        c.text("TANK 2010",35,15,28,0xffdfa3)
        let label = level == 1 ? "01  运送三枚电芯到绿环" : level == 2 ? "02  击破三座干扰塔" : "03  伴随维修车到绿环"
        c.text(label,235,23,20,0xe0e5cb); c.text("积分 \(score)",773,23,19,0xc8d4bc)
        c.text("装甲 \(max(0,hull))/6",41,490,17,0xe7dfad); c.text("护盾 \(charge*100/180)%",163,490,17,0xb3dfc8)
        c.text(level==3 ? "护送 \(waypoint)/7" : "目标 \(delivered)/3",315,490,17,0xffc784)
        c.text("方向键驾驶  ·  点击瞄准射击  ·  副键护盾",502,490,16,0xc7d1bf)
        resultPanel(c,outcome,"任务完成  /  FIELD SECURED","装甲耗尽  /  MISSION ENDED")
    }
}

private final class PocketWorms: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Grub { let team: Int; var p: InkPoint; var vy: Double; var hp: Int; var face: Double }
    struct Seed { var p: InkPoint; var v: InkPoint; var age: Int; var bouncy: Bool; var bounced = false }
    let level: Int
    let sea = 466.0, cellWidth = 4.0
    var ground: [Double] = [], grubs: [Grub] = []
    var score=0, outcome: Outcome = .playing
    var active=0, side=0, turns=0, timer=0, walk=0, wait=0, charge=0
    var angle=0.76, wind=0.0, rolling=false, charging=false, two=false
    var lastIndex=[-1,-1], seed: Seed?, pop: InkPoint?, sparkle=0
    init(_ n: Int) { level=challenge(n); reset() }
    func floorAt(_ x: Double) -> Double {
        guard x.isFinite, x >= 0, x < 960, !ground.isEmpty else { return sea+100 }
        return ground[min(ground.count-1,Int(x/cellWidth))]
    }
    func reset() {
        ground=(0..<240).map { j in
            let x=Double(j)*cellWidth
            if x < 38 || x > 920 { return sea+65 }
            let base=345+36*sin(x/89+Double(level))+22*sin(x/39)
            if level==2 && x > 434 && x < 520 { return sea+65 }
            if level==3 && ((x > 365 && x < 409) || (x > 556 && x < 593)) { return sea+65 }
            return base - (level==3 ? 38*cos(x/49) : 0)
        }
        let positions=level == 3 ? [201.0,129.0,288.0,671.0,802.0,738.0] : [228.0,126.0,635.0,791.0]
        let count=positions.count/2
        grubs=positions.enumerated().map { j,x in Grub(team:j<count ? 0 : 1,p:InkPoint(x,floorAt(x)-8),vy:0,hp:75,face:j<count ? 1 : -1) }
        score=0; outcome = .playing; active=0; turns=0; side=0; seed=nil; sparkle=0; pop=nil; two=false; wait=0; lastIndex=[-1,-1]
        begin(0)
    }
    func begin(_ team: Int) {
        let living=grubs.indices.filter { grubs[$0].team==team && grubs[$0].hp>0 }
        guard let first=living.first else { return }
        active=living.first(where: { $0>lastIndex[team] }) ?? first
        lastIndex[team]=active; side=team; turns += 1; timer=0; walk=118; charge=0; charging=false; rolling=false; angle=0.76
        let speeds=[0.0,-0.009,0.013,-0.02,0.017,-0.004,0.007]
        wind=speeds[(turns+level-2)%speeds.count]*Double(level+2)/3
    }
    func living(_ team: Int) -> [Int] { grubs.indices.filter { grubs[$0].team==team && grubs[$0].hp>0 } }
    func verifyTeams() {
        if living(0).isEmpty { outcome = .lost }
        else if living(1).isEmpty { if outcome == .playing { score += 200 }; outcome = .won }
    }
    func move(_ dx: Double) {
        guard walk>0, grubs.indices.contains(active) else { return }
        let old=grubs[active], nx=min(947,max(13,old.p.x+dx))
        if floorAt(nx) < old.p.y-4 { return }
        grubs[active].p.x=nx; grubs[active].face=dx>=0 ? 1 : -1; walk -= 1
    }
    func launch() {
        guard seed == nil, grubs.indices.contains(active) else { return }
        let g=grubs[active], vel=2.5+Double(charge)*0.065, f=InkPoint(g.face*cos(angle),-sin(angle))
        seed=Seed(p:g.p+f*16,v:f*vel,age:0,bouncy:rolling)
        chimes.play(.launch)
        charging=false; charge=0
    }
    func burst(_ p: InkPoint, _ bounced: Bool) {
        let r=bounced ? 72.0 : 61.0
        pop=p; sparkle=78; chimes.play(.strike)
        for j in ground.indices {
            let dx=abs(Double(j)*cellWidth-p.x)
            if dx<r {
                let depth=sqrt(max(0,r*r-dx*dx))
                if ground[j] >= p.y-depth-8 { ground[j]=min(sea+80,max(ground[j],p.y+depth)) }
            }
        }
        for k in grubs.indices where grubs[k].hp>0 {
            let d=grubs[k].p-p, distance=d.length
            if distance<r+16 {
                let damage=max(6,Int((1-distance/(r+16))*89))
                let old=grubs[k].hp; grubs[k].hp=max(0,old-damage)
                if side==0 && grubs[k].team==1 { score += min(old,damage) }
                grubs[k].vy = -1.7*(1-distance/(r+16))
                grubs[k].p.x=min(959,max(0,grubs[k].p.x+(d.x >= 0 ? 1 : -1)*Double(damage)*0.20))
            }
        }
        seed=nil; wait=110
    }
    func nextSeed() {
        guard var shot=seed else { return }
        shot.age += 1; shot.v.x += wind; shot.v.y += 0.083; shot.p=shot.p+shot.v
        if shot.p.x < 0 || shot.p.x >= 960 || shot.p.y > sea+5 || shot.age > 540 {
            seed=nil; wait=70; return
        }
        if grubs.indices.contains(where: { k in grubs[k].hp>0 && (k != active || shot.age>14) && (grubs[k].p-shot.p).length<11 }) {
            burst(shot.p,shot.bouncy); return
        }
        if shot.p.y >= floorAt(shot.p.x)-2 {
            if shot.bouncy && !shot.bounced && shot.v.y>1 {
                shot.p.y=floorAt(shot.p.x)-5; shot.v.y *= -0.55; shot.v.x *= 0.72; shot.bounced=true
            } else { burst(shot.p,shot.bouncy); return }
        }
        seed=shot
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        if [Button.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt].contains(where: { pad(i,$0) }) { two=true }
        sparkle=max(0,sparkle-1)
        for k in grubs.indices where grubs[k].hp>0 {
            var g=grubs[k]
            g.vy=min(4.2,g.vy+0.077); g.p.y += g.vy
            let floor=floorAt(g.p.x)-8
            if g.p.y>=floor && g.vy>=0 { g.p.y=floor; g.vy=0 }
            if g.p.y>=sea-1 { g.hp=0 }
            grubs[k]=g
        }
        verifyTeams(); guard outcome == .playing else { return }
        if seed != nil { nextSeed(); verifyTeams(); return }
        if wait>0 { wait -= 1; if wait==0 { begin(1-side) }; return }
        if grubs[active].hp<=0 { begin(1-side); return }
        timer += 1
        if side == 0 || two {
            let left: Button=side==0 ? .left : .p2Left, right: Button=side==0 ? .right : .p2Right
            let up: Button=side==0 ? .up : .p2Up, down: Button=side==0 ? .down : .p2Down
            let act: Button=side==0 ? .action : .p2Action, alt: Button=side==0 ? .alt : .p2Alt
            if !charging {
                if pad(i,left) { move(-0.90) } else if pad(i,right) { move(0.90) }
                if pad(i,up) { angle=min(1.43,angle+0.014) }
                if pad(i,down) { angle=max(0.11,angle-0.014) }
                if i.pressed.contains(alt) { rolling.toggle(); chimes.play(.upgrade) }
            }
            if pad(i,act) || (side==0 && pad(i,.click)) {
                charging=true; charge=min(100,charge+1)
                if charge>=100 { launch() }
            } else if charging { launch() }
            if timer>=2200 && seed==nil { begin(1-side) }
        } else if let target=living(0).min(by: { (grubs[$0].p-grubs[active].p).length < (grubs[$1].p-grubs[active].p).length }) {
            let g=grubs[active], d=grubs[target].p-g.p, sign=d.x>=0 ? 1.0 : -1.0
            if timer<30 && abs(d.x)>180 && floorAt(g.p.x+sign*7)<sea { move(sign*0.66) }
            if timer>=35 {
                grubs[active].face=sign
                angle=min(1.12,max(0.58,0.78 - d.y/680 + Double((turns*5)%3)*0.032))
                charging=true
                let wanted=min(99,max(28,Int((abs(d.x)-100)/7)+19+(turns%3)*3))
                charge=min(wanted,charge+1)
                if charge>=wanted { launch() }
            }
        }
    }
    var stateKey: String {
        let worms=grubs.map { "\(Int($0.p.x)),\(Int($0.p.y)),\($0.hp)" }.joined(separator:"/")
        let surface=ground.enumerated().filter { $0.offset%4==0 }.map { String(Int($0.element)) }.joined(separator:",")
        let projectile=seed.map { "\(Int($0.p.x)),\(Int($0.p.y)),\($0.bounced)" } ?? "-"
        return "\(side),\(active),\(turns),\(Int(angle*100)),\(charge),\(rolling)|\(worms)|\(projectile)|\(surface)|\(outcome.rawValue)"
    }
    func draw(_ c: Canvas) {
        let sky: UInt32=level==1 ? 0x91ced6 : level==2 ? 0xdaadc0 : 0xa8a6cf
        c.rect(0,0,960,540,sky); c.circle(783,126,43,0xffedbb,0.9)
        for j in 0..<9 {
            let x=Double((j*137+41)%960), y=95+Double((j*47)%98)
            c.circle(x,y,13,0xffe7d5,0.65); c.circle(x+15,y-6,18,0xffe7d5,0.65); c.circle(x+33,y,12,0xffe7d5,0.65)
        }
        for j in 0..<19 {
            let x=Double(j*56), y=348+sin(Double(j)+Double(level))*32
            c.circle(x,y,80,0x778f9b,0.53)
        }
        let turf: UInt32=level==2 ? 0xbcd180 : 0x88c878
        for j in ground.indices where ground[j]<sea+2 {
            let x=Double(j)*cellWidth, y=ground[j]
            c.rect(x,y,cellWidth+0.5,sea+6-y,0x88574e); c.rect(x,y,cellWidth+0.5,8,0x5c854f)
            c.rect(x,y,cellWidth+0.5,4,turf)
            let h=8+Double((j*11)%22)
            if y+h<sea-4 { c.rect(x,y+h,cellWidth+0.4,3,0xad7461) }
            if j%7==0 { c.line(x,y+2,x+2,y-3,1,0x6fa268) }
        }
        c.rect(0,sea,960,25,0x538aaf)
        for j in 0..<26 { let x=Double(j)*39; c.line(x,sea+2,x+17,sea,3,0xa4dfdb) }
        for k in grubs.indices where grubs[k].hp>0 {
            let g=grubs[k], col: UInt32=g.team==0 ? 0x468f9a : 0xad507d
            for j in 0..<3 { c.circle(g.p.x-g.face*Double(j*5),g.p.y+Double(j)*1.2,Double(7-j),0x88545b) }
            for j in 0..<3 { c.circle(g.p.x-g.face*Double(j*5),g.p.y+Double(j),Double(6-j),0xf3b4a0) }
            c.circle(g.p.x,g.p.y-3,8,0xffc9ac); c.rect(g.p.x-9,g.p.y-9,17,4,col); c.circle(g.p.x+g.face*3,g.p.y-4,2,0x342f3c)
            c.rect(g.p.x-14,g.p.y-23,28,4,0x645564); c.rect(g.p.x-14,g.p.y-23,28*Double(g.hp)/75,4,col)
            if k==active && outcome == .playing {
                c.text("▼",g.p.x-6,g.p.y-45,12,col)
                if seed==nil && wait==0 {
                    let f=InkPoint(g.face*cos(angle),-sin(angle)), end=g.p+f*18
                    c.line(g.p.x,g.p.y,end.x,end.y,5,rolling ? 0x76518b : 0x5f7566)
                    for n in 1...4 { let p=g.p+f*Double(17+n*8); c.circle(p.x,p.y,1.7,0xfffbcb) }
                }
            }
        }
        if let b=seed { let p=b.p, a=p-b.v*1.6; c.line(a.x,a.y,p.x,p.y,4,0xffecc2,0.7); c.circle(p.x,p.y,b.bouncy ? 6 : 5,b.bouncy ? 0xa54e91 : 0x527d5c); c.circle(p.x-1,p.y-2,1.5,0xffe8bc) }
        if let p=pop, sparkle>0 {
            for n in 0..<16 { let f=InkPoint.heading(Double(n)*Double.pi/8), a=p+f*(14+Double(78-sparkle)*0.7), b=a+f*8; c.line(a.x,a.y,b.x,b.y,3,n%2==0 ? 0xffdc87 : 0xffece2,Double(sparkle)/78) }
        }
        c.rect(0,0,960,62,0x344351); c.text("WORMS",24,12,28,0xffdabe)
        c.text("百战天虫  •  群岛 \(level)",152,19,19,0xf1e4dc)
        c.text(side==0 ? "青队行动" : (two ? "莓队行动" : "莓队电脑"),400,19,19,side==0 ? 0xa9e2dc : 0xffbdd6)
        c.text("风 \(wind<0 ? "◀" : "▶") \(Int(abs(wind)*700))",556,19,17,0xf2ddac)
        c.text("队员  \(living(0).count) : \(living(1).count)",739,18,19,0xf2e5da)
        c.rect(0,488,960,52,0x374656); c.text(rolling ? "弹跳豆" : "爆裂豆",24,503,16,0xffcdb5)
        c.rect(94,510,104,8,0x586271); c.rect(94,510,1.04*Double(charge),8,0xffc777)
        c.text("步数 \(walk)",216,503,16,0xdae1cf); c.text("左右走 · 上下调角 · 长按主键后松开发射 · 副键换豆",350,502,16,0xf1e9da)
        resultPanel(c,outcome,"青队夺得群岛  /  ROUND WON","莓队夺得群岛  /  ROUND LOST")
    }
}

enum ArmoredCards {
    static let all: [Cartridge] = [
        Cartridge("pack07-02","坦克大战1990","Battle City 1990","战场策略","方向键移动并朝该方向瞄准，主键射击。守住鹰徽并清除增援，砖墙可击碎，拾星冻结敌群。",
                  make: { EagleCity($0) }, demo: { t in
            var keys: Set<Button>=[.action]
            if t<82 { keys.insert(.up) } else if t<108 { keys.insert(.right) }
            return InputFrame(held:keys,pressed:t==0 ? [.up,.action] : [])
        }),
        Cartridge("pack07-03","坦克动荡","Tank Trouble","战场策略","左右转向，上下前后行驶，主键发射能反弹并误伤自己的弹珠。二号玩家按方向或主键接管对手，先得三分获胜。",
                  make: { MirrorMaze($0) }, demo: { t in
            var keys: Set<Button>=[]
            if t<36 || (t>=59 && t<90) { keys.insert(.up) }
            if t>=37 && t<57 { keys.insert(.right) }
            if t==65 || t==108 { keys.insert(.action) }
            return InputFrame(held:keys,pressed:keys.contains(.action) ? [.action] : [])
        }),
        Cartridge("pack07-04","坦克大战2010","Tank 2010","战场策略","方向键驾驶，鼠标指向并点击开火。仅键盘时主键射击近处目标，副键启动护盾。三张地图分别要求运输电芯、清除干扰、护送维修车。",
                  make: { CircuitRanger($0) }, demo: { t in
            var keys: Set<Button>=[.click]
            if t<76 { keys.insert(.right) } else { keys.insert(.up) }
            return InputFrame(held:keys,pressed:t==1 ? [.click] : [],x:775,y:150)
        }),
        Cartridge("pack07-07","百战天虫","Worms","战场策略","左右移动并转身，上下调节角度，长按主键蓄力并松开发射。副键切换弹跳豆。风会吹偏弹道，地面可炸出坑，第二位玩家可以接管莓队。",
                  make: { PocketWorms($0) }, demo: { t in
            if t<19 { return InputFrame(held:[.right]) }
            if t<27 { return InputFrame(held:[.up]) }
            if t<89 { return InputFrame(held:[.action],pressed:t==27 ? [.action] : []) }
            return InputFrame()
        })
    ]
}
