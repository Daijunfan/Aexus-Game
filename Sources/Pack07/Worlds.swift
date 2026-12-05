import Foundation
import OldGamesArcadeCore

enum WorldCards {
    static let all: [Cartridge] = [
        Cartridge("pack07-08", "焦土", "Scorched Earth", "战场策略",
                  "↑↓调仰角，←→调能量，空格发射。观察上次落点与风向，抢先击破对岸坦克。",
                  make: { RidgeDuel($0) }, demo: { t in
                      if t < 28 { return InputFrame(held: [.right]) }
                      return InputFrame(pressed: t == 32 ? [.action] : [])
                  }),
        Cartridge("pack07-13", "城堡保卫战", "Rampart", "战场策略",
                  "方向键或鼠标选格，副键旋转，空格或点击放墙。封闭城堡后在圈内架炮，点击敌舰。击退三轮。",
                  make: { IslandKeep($0) }, demo: { t in
                      InputFrame(pressed: t == 10 || t == 50 ? [.click] : [], x: t < 30 ? 16 + 7 * 44 + 22 : 16 + 5 * 44 + 22, y: t < 30 ? 82 + 3 * 44 + 22 : 82 + 5 * 44 + 22)
                  }),
        Cartridge("pack07-14", "蠕动世界", "Creeper World", "战场策略",
                  "点击邻近格延伸电网。副键切换中继、脉冲塔和封印器。将有电的封印器接至每个紫色泉口旁。",
                  make: { IndigoFlood($0) }, demo: { t in
                      InputFrame(pressed: [12,48,85].contains(t) ? [.click] : [],
                                 x: Double(t < 30 ? 3 : t < 70 ? 5 : 7) * 52 + 49, y: 86 + 5 * 40 + 20)
                  }),
        Cartridge("pack07-15", "炮灰", "Cannon Fodder", "战场策略",
                  "点击下达集结令，方向键微调；按住空格或右键朝指针发射彩弹，副键投掷爆破球。摧毁补给棚并抵达东岸旗点。",
                  make: { DeltaPatrol($0) }, demo: { t in
                      InputFrame(held: t > 60 ? [.action] : [], pressed: t == 7 ? [.click] : [], x: t < 40 ? 330 : 380, y: t < 40 ? 300 : 245)
                  })
    ]
}

private struct WorldPoint {
    var x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ other: Self) -> Double { hypot(x-other.x, y-other.y) }
    func toward(_ other: Self, _ speed: Double) -> Self {
        let d = distance(other)
        guard d > speed, d > 0 else { return other }
        return Self(x+(other.x-x)*speed/d, y+(other.y-y)*speed/d)
    }
}

private func worldFooter(_ c: Canvas, _ a: String, _ b: String) {
    c.rect(0, 500, 960, 40, 0x102232)
    c.text(a, 23, 510, 15, 0xffffff)
    c.text(b, 515, 511, 14, 0xb4dbdc)
}

private func worldFinish(_ c: Canvas, _ result: Outcome) {
    guard result != .playing else { return }
    c.rect(312, 207, 336, 100, 0x101e2d, 0.95)
    c.rect(312, 207, 336, 4, result == .won ? 0x7de7ab : 0xed866d)
    c.text(result == .won ? "挑战达成" : "行动结束", 409, 222, 32, 0xffffff)
    c.text("重新开始可再次挑战", 406, 270, 16, 0xb9d9da)
}

private final class RidgeDuel: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Shot { var p: WorldPoint; var vx, vy: Double }
    var score = 0
    var outcome: Outcome = .playing
    let level: Int
    var heights: [Double]
    var health = [100, 100]
    var angle = 48.0, power = 7.5
    var turn = 0, round = 0, pause = 0
    var shot: Shot?
    var trail: [WorldPoint] = []
    var mark: WorldPoint?
    var clock = 0
    var wind: Double { Double((round + level * 3) % 7 - 3) * 0.0017 }
    var stateKey: String {
        "\(turn)/\(health)/\(Int(angle*10))/\(Int(power*100))/\(Int(shot?.p.x ?? -1))/\(Int(mark?.x ?? -1))/\(round)"
    }
    init(_ stage: Int) {
        level = max(1,min(3,stage))
        let l = Double(level)
        heights = (0..<241).map { i in
            let x = Double(i)*4
            let folds = 25*sin(x/85 + l) + 16*sin(x/47 - l)
            let ridge = exp(-pow((x-(420+35*l))/(85+8*l),2))
            return 366 + folds - (62+22*l)*ridge
        }
    }
    func floorY(_ x: Double) -> Double {
        let q = min(239.99,max(0,x/4)), i = Int(q)
        return heights[i] + (heights[i+1]-heights[i])*(q-Double(i))
    }
    func tank(_ side: Int) -> WorldPoint {
        let x = side == 0 ? 98.0 : Double(860-level*14)
        return WorldPoint(x,floorY(x)-9)
    }
    func launch(_ a: Double, _ strength: Double) -> Shot {
        let d = turn == 0 ? 1.0 : -1.0
        let rad = a * .pi/180
        let t = tank(turn)
        return Shot(p: WorldPoint(t.x+d*20*cos(rad),t.y-8-20*sin(rad)),vx:d*strength*cos(rad),vy:-strength*sin(rad))
    }
    func advance(_ s: inout Shot) {
        s.p.x += s.vx; s.p.y += s.vy
        s.vx += wind; s.vy += 0.100
    }
    func computerShot() -> Shot {
        let target = tank(0)
        var best = launch(44,8), bestError = Double.infinity
        for a in stride(from: 34, through: 74, by: 8) {
            for p in stride(from: 6.4, through: 12.1, by: 0.45) {
                var s = launch(Double(a),p)
                for _ in 0..<280 {
                    advance(&s)
                    if s.p.x < 2 || s.p.x > 958 || s.p.y >= floorY(s.p.x) { break }
                }
                let error = abs(s.p.x-target.x-Double((round*23)%77-38)/Double(level))
                if error < bestError { bestError = error; best = launch(Double(a),p) }
            }
        }
        return best
    }
    func impact(_ p: WorldPoint) {
        chimes.play(.strike)
        for side in 0..<2 {
            let damage = max(0, Int(63 - p.distance(tank(side))*0.90))
            health[side] = max(0,health[side]-damage)
            if side == 1 { score += damage*10 }
        }
        for i in heights.indices {
            let dx = Double(i)*4-p.x
            guard abs(dx)<32 else { continue }
            heights[i] = min(483,max(heights[i],p.y+sqrt(max(0,1024-dx*dx))))
        }
        mark = p
        if health[1] == 0 { outcome = .won }
        else if health[0] == 0 { outcome = .lost }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1
        if var s = shot {
            advance(&s)
            if clock % 3 == 0 {
                trail.append(s.p)
                if trail.count > 50 { trail.removeFirst() }
            }
            let hit = s.p.y >= floorY(s.p.x) || s.p.distance(tank(1-turn)) < 14
            if hit || s.p.x < 0 || s.p.x > 960 {
                if hit { impact(s.p) }
                turn = 1-turn; round += 1; pause = 60; shot = nil
            } else { shot = s }
            return
        }
        if pause > 0 { pause -= 1; return }
        if turn == 1 { trail.removeAll(); shot = computerShot(); return }
        let keys = f.held.union(f.pressed)
        angle = min(82,max(12,angle+(keys.contains(.up) ? 0.32 : 0)-(keys.contains(.down) ? 0.32 : 0)))
        power = min(12.1,max(3,power+(keys.contains(.right) ? 0.045 : 0)-(keys.contains(.left) ? 0.045 : 0)))
        if f.pressed.contains(.action) || f.pressed.contains(.click) {
            trail.removeAll(); shot = launch(angle,power); chimes.play(.launch)
        }
    }
    func draw(_ c: Canvas) {
        let sky: [UInt32] = [0x483561,0x314968,0x583a50]
        c.rect(0,0,960,540,sky[level-1])
        for k in 0..<9 { c.rect(0,150+Double(k)*26,960,27,0xffa87b,Double(k+1)*0.043) }
        c.circle(720,153,48,0xffba87); c.circle(720,153,59,0xffba87,0.12)
        for i in 0..<120 {
            let x = Double(i)*8
            let y = 280+25*sin(x/91)+27*cos(x/154)
            c.rect(x,y,9,500-y,0x634a68)
        }
        for i in 0..<240 {
            let x = Double(i)*4, y = heights[i]
            c.rect(x,y,4.1,500-y,0x8a524a)
            c.rect(x,y,4.1,5,0xf4bd76)
            c.rect(x,y+15+3*sin(x/52),4.1,4,0xaa6e53)
        }
        for i in 0..<2 {
            let t = tank(i), col: UInt32 = i == 0 ? 0x72debf : 0xff876a
            let a = (i == 0 ? angle : 48.0) * .pi/180
            c.line(t.x,t.y-7,t.x+(i==0 ? 1.0 : -1.0)*25*cos(a),t.y-7-25*sin(a),5,col)
            c.rect(t.x-16,t.y-3,32,10,0x212636)
            c.circle(t.x,t.y-5,9,col)
            for j in 0..<3 { c.circle(t.x-10+Double(j)*10,t.y+2,3,0xdfbd8c) }
            c.rect(t.x-22,t.y-30,44,4,0x332d3f); c.rect(t.x-22,t.y-30,Double(health[i])*0.44,4,col)
        }
        for q in trail { c.circle(q.x,q.y,2,0xffe8c0,0.62) }
        if let s = shot { c.circle(s.p.x,s.p.y,5,0xffffff) }
        if let q = mark { c.line(q.x-6,q.y-4,q.x+6,q.y+4,2,0xffc599); c.line(q.x-6,q.y+4,q.x+6,q.y-4,2,0xffc599) }
        c.text("焦土   /   RIDGELINE",22,17,23,0xffedd1)
        c.text("阵地 \(level)    风 \(Int(wind*10000))    \(turn == 0 ? "你的回合" : "对手回合")",654,22,17,0xffe6cc)
        worldFooter(c,"仰角  \(Int(angle))°     蓄能  \(Int(power*10))     战果  \(score)","↑↓ 调角     ←→ 调能     空格 发射")
        worldFinish(c,outcome)
    }
}

private final class IslandKeep: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Boat { var p: WorldPoint; var hp: Int; let lane: Int }
    struct Shell { var p, target: WorldPoint }
    let level: Int
    let cols = 15, rows = 9
    var walls = Set<Int>(), court = Set<Int>(), guns = Set<Int>()
    var boats: [Boat] = [], shells: [Shell] = []
    var phase = 0, wave = 1, clock = 0, phaseTime = 0, reload = 0, rotation = 0, piece = 0
    var cx = 7, cy = 3
    var reticle = WorldPoint(794,264)
    var score = 0
    var outcome: Outcome = .playing
    var stateKey: String { "\(phase)/\(wave)/\(walls.sorted())/\(guns.sorted())/\(boats.map(\.hp))/\(score)/\(rotation)/\(cx),\(cy)" }
    init(_ stage: Int) {
        level = min(3,max(1,stage))
        for x in 3...7 { walls.insert(2*cols+x); walls.insert(7*cols+x) }
        for y in 2...7 { walls.insert(y*cols+3); walls.insert(y*cols+7) }
        walls.remove(3*cols+7); walls.remove(4*cols+7)
        if level >= 2 { walls.remove(7*cols+4) }
        if level == 3 { walls.remove(5*cols+3); walls.remove(6*cols+3) }
        phaseTime = 2800 - 140*level
    }
    func point(_ x: Int, _ y: Int) -> WorldPoint { WorldPoint(38+44*Double(x),104+44*Double(y)) }
    func offsets() -> [(Int,Int)] {
        let base: [(Int,Int)]
        switch piece % 4 {
        case 0: base = [(0,0),(0,1)]
        case 2: base = [(0,0),(1,0),(0,1)]
        default: base = [(0,0)]
        }
        return base.map { t in
            switch rotation {
            case 1: return (-t.1,t.0)
            case 2: return (-t.0,-t.1)
            case 3: return (t.1,-t.0)
            default: return t
            }
        }
    }
    func inside(_ x: Int, _ y: Int) -> Bool { x>=0 && y>=0 && x<cols && y<rows }
    func measureCourt() -> Set<Int> {
        let keep = 4*cols+5
        var seen: Set<Int> = [keep], queue = [keep], i = 0
        while i < queue.count {
            let id = queue[i]; i += 1
            let x = id%cols, y = id/cols
            if x == 0 || y == 0 || x == cols-1 || y == rows-1 { return [] }
            for n in [id-1,id+1,id-cols,id+cols] where !walls.contains(n) && seen.insert(n).inserted { queue.append(n) }
        }
        return seen
    }
    func build() {
        let cells = offsets().map { (cx+$0.0,cy+$0.1) }
        guard cells.allSatisfy({ t in
            let k = t.1*cols+t.0
            return inside(t.0,t.1) && !walls.contains(k) && !guns.contains(k) && k != 4*cols+5
        }) else { return }
        for (x,y) in cells { walls.insert(y*cols+x) }
        piece += 1
        chimes.play(.claim)
        court = measureCourt()
        if !court.isEmpty { phase = 1; phaseTime = 1100; score += 120 }
    }
    func startBattle() {
        guard !guns.isEmpty else { outcome = .lost; return }
        phase = 2; phaseTime = 1800; shells.removeAll()
        boats = (0..<(1+level+wave)).map { j in
            Boat(p: WorldPoint(770+Double((j*47)%122),100+Double(j)*51),hp: wave == 3 ? 2 : 1,lane:j)
        }
    }
    func finishWave() {
        if wave == 3 { outcome = .won; return }
        wave += 1; phase = 0; phaseTime = 2800-140*level
        for y in 3...4 { walls.remove(y*cols+7) }
        walls.remove((wave == 2 ? 2 : 7)*cols+5)
        court.removeAll(); piece = 0; rotation = 0; shells.removeAll()
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1; phaseTime -= 1; reload = max(0,reload-1)
        if phase == 2 {
            if f.pressed.contains(.click) || f.held.contains(.click) { reticle = WorldPoint(f.x,f.y) }
            else {
                let keys = f.held.union(f.pressed)
                reticle.x = max(690,min(946,reticle.x+(keys.contains(.right) ? 3 : 0)-(keys.contains(.left) ? 3 : 0)))
                reticle.y = max(80,min(474,reticle.y+(keys.contains(.down) ? 3 : 0)-(keys.contains(.up) ? 3 : 0)))
            }
            if !guns.isEmpty && reload == 0 && (!f.held.isDisjoint(with: [.click,.action]) || !f.pressed.isDisjoint(with: [.click,.action])) {
                let ids = guns.sorted()
                let k = ids[(clock/9)%ids.count]
                shells.append(Shell(p:point(k%cols,k/cols),target:reticle)); reload = max(10,42-8*guns.count)
            }
            for j in boats.indices {
                let lane = boats[j].lane
                boats[j].p.x = 815 + 69*cos(Double(clock)/Double(99+lane*8)+Double(lane))
                boats[j].p.y = 120 + Double(lane)*49 + 21*sin(Double(clock)/80+Double(lane))
            }
            for j in shells.indices.reversed() {
                shells[j].p = shells[j].p.toward(shells[j].target,8)
                let q = shells[j].p
                guard q.distance(shells[j].target)<1 else { continue }
                for n in boats.indices.reversed() where boats[n].p.distance(q)<45 {
                    boats[n].hp -= 1
                    if boats[n].hp == 0 { boats.remove(at:n); score += 55; chimes.play(.strike) }
                }
                shells.remove(at:j)
            }
            if boats.isEmpty { finishWave() } else if phaseTime <= 0 { outcome = .lost }
            return
        }
        if f.pressed.contains(.left) { cx = max(0,cx-1) }
        if f.pressed.contains(.right) { cx = min(cols-1,cx+1) }
        if f.pressed.contains(.up) { cy = max(0,cy-1) }
        if f.pressed.contains(.down) { cy = min(rows-1,cy+1) }
        if f.pressed.contains(.alt) || f.pressed.contains(.secondary) { rotation = (rotation+1)%4 }
        let click = f.pressed.contains(.click)
        if click {
            guard f.x >= 16, f.x < 16+Double(cols)*44, f.y >= 82, f.y < 82+Double(rows)*44 else { return }
            cx = Int((f.x-16)/44); cy = Int((f.y-82)/44)
        }
        if click || f.pressed.contains(.action) {
            if phase == 0 { build() }
            else {
                let id = cy*cols+cx
                if court.contains(id) && id != 4*cols+5 {
                    guns.insert(id); chimes.play(.upgrade); startBattle()
                }
            }
        }
        if phaseTime <= 0 {
            if phase == 0 { outcome = .lost } else { startBattle() }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x23566a)
        for r in 0..<22 { for s in 0..<7 {
            let x = 680 + Double((r*31+s*47)%275), y = 66 + Double(r)*20
            c.line(x,y,x+12,y,1,0x85c4ce,0.45)
        } }
        c.rect(6,73,681,411,0xcbb77b)
        for y in 0..<rows { for x in 0..<cols {
            let id = y*cols+x, p = point(x,y)
            c.rect(p.x-21,p.y-21,42,42,court.contains(id) ? 0xa7b880 : (x+y)%2 == 0 ? 0x899c71 : 0x92a375)
            if walls.contains(id) {
                c.rect(p.x-20,p.y-13,40,31,0x4b5962); c.rect(p.x-20,p.y-16,40,22,0xbcc5b7)
                for s in 0..<3 { c.rect(p.x-20+Double(s)*15,p.y-21,9,7,0xdce0c3) }
                c.line(p.x-18,p.y-4,p.x+18,p.y-4,1,0x85978e)
            }
            if guns.contains(id) { c.circle(p.x,p.y+2,11,0x354352); c.line(p.x,p.y,p.x+15,p.y-5,7,0x655944) }
        } }
        let keep = point(5,4)
        c.rect(keep.x-13,keep.y-12,26,29,0xe7d6b2); c.rect(keep.x-4,keep.y+4,8,13,0x685449)
        c.line(keep.x-5,keep.y-11,keep.x-5,keep.y-34,2,0x343a43); c.rect(keep.x-4,keep.y-34,12,7,0xe57657)
        if phase != 2 {
            let cells = phase == 0 ? offsets() : [(0,0)]
            for (dx,dy) in cells where inside(cx+dx,cy+dy) {
                let p = point(cx+dx,cy+dy)
                c.rect(p.x-20,p.y-20,40,40,0xfff09d,0.48)
                c.line(p.x-19,p.y-19,p.x+19,p.y-19,3,0xffed99)
            }
        }
        for boat in boats {
            let p = boat.p
            c.circle(p.x,p.y+6,16,0xc7ece6,0.25); c.rect(p.x-14,p.y-4,28,11,0x553f40)
            c.line(p.x,p.y+1,p.x,p.y-20,2,0x493f3c)
            c.rect(p.x+1,p.y-19,10,13,boat.hp == 2 ? 0xea937d : 0xf0dabd)
        }
        for s in shells { c.circle(s.p.x,s.p.y,4,0xffe89c) }
        if phase == 2 {
            c.line(reticle.x-9,reticle.y,reticle.x+9,reticle.y,2,0xffe5ae)
            c.line(reticle.x,reticle.y-9,reticle.x,reticle.y+9,2,0xffe5ae)
        }
        c.rect(0,0,960,61,0x173648)
        c.text("城堡保卫战   /   RAMPART",21,16,22,0xf3e6c5)
        c.text("岛屿 \(level)    舰队 \(wave)/3    倒计时 \(max(0,phaseTime)/120)s",615,20,17,0xcbdfd6)
        let aims = ["拼合砖墙，把旗堡围在墙内","点击围墙内部空地架炮","瞄准移动船帆，留出弹丸飞行时间"]
        worldFooter(c,aims[phase],"副键 旋转   ·   点击 / 空格 确认")
        worldFinish(c,outcome)
    }
}

private final class IndigoFlood: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Node { let cell, type: Int; var online = true }
    let width = 17, height = 10, level: Int
    var ground = [Double](), water = Array(repeating: 0.0,count:170)
    var nodes: [Node] = []
    var springs = [Int](), sealed = Set<Int>(), beams: [(Int,Int)] = []
    var bank = 26, tool = 1, cx = 3, cy = 5, tick = 0, hp = 100, score = 0
    var outcome: Outcome = .playing
    var stateKey: String { "\(nodes.map(\.cell))/\(sealed.sorted())/\(bank)/\(hp)/\(tool)/\(score)" }
    init(_ stage: Int) {
        level = min(3,max(1,stage))
        for y in 0..<height { for x in 0..<width {
            let ridge = Double((x*3+y*5)%7)*0.08
            ground.append(max(0,0.8+0.72*sin(Double(x)/2.2)+0.60*cos(Double(y+level)/1.8)+ridge))
        } }
        nodes = [Node(cell:5*width+1,type:0)]
        springs = [5*width+15]
        if level >= 2 { springs.append(width+13) }
        if level == 3 { springs.append(8*width+12) }
        for s in springs { water[s] = 2.4 }
    }
    func point(_ id: Int) -> WorldPoint { WorldPoint(49+52*Double(id%width),106+40*Double(id/width)) }
    func dist(_ a: Int, _ b: Int) -> Double { hypot(Double(a%width-b%width),Double(a/width-b/width)) }
    func place() {
        let id = cy*width+cx, costs = [0,4,7,9]
        guard bank >= costs[tool], water[id]<2.4, !springs.contains(id),
              !nodes.contains(where:{ $0.cell == id }),
              nodes.contains(where:{ $0.online && $0.type<=1 && dist($0.cell,id)<=3.2 }) else { return }
        chimes.play(tool == 1 ? .claim : .upgrade)
        bank -= costs[tool]; nodes.append(Node(cell:id,type:tool)); score += 8
    }
    func flow() {
        for src in springs where !sealed.contains(src) { water[src] = min(16,water[src]+0.23+Double(level)*0.045) }
        var changes = Array(repeating:0.0,count:water.count)
        for a in water.indices where water[a]>0.001 {
            let x = a%width, y = a/width
            var near: [Int] = []
            if x>0 { near.append(a-1) }; if x+1<width { near.append(a+1) }
            if y>0 { near.append(a-width) }; if y+1<height { near.append(a+width) }
            for b in near {
                let diff = (water[a]+ground[a])-(water[b]+ground[b])
                let give = min(water[a]*0.24,max(0,diff*0.17))
                changes[a] -= give; changes[b] += give
            }
        }
        for i in water.indices { water[i] = max(0,water[i]+changes[i]) }
    }
    func runNetwork() {
        beams.removeAll(keepingCapacity:true)
        for i in nodes.indices { nodes[i].online = i == 0 }
        var queue = [0], cursor = 0
        while cursor < queue.count {
            let parent = nodes[queue[cursor]]; cursor += 1
            for i in nodes.indices where !nodes[i].online && water[nodes[i].cell]<3.0 {
                if dist(parent.cell,nodes[i].cell) <= 3.2 {
                    nodes[i].online = true
                    if nodes[i].type == 1 { queue.append(i) }
                }
            }
        }
        if tick%96 == 0 { bank = min(99,bank+1+nodes.filter{ $0.online && $0.type == 1 }.count/2) }
        for n in nodes where n.online {
            if n.type == 2 && tick%24 == 0 && bank>0 {
                var best = -1, depth = 0.15
                for i in water.indices where dist(i,n.cell)<3.6 && water[i]>depth { best=i; depth=water[i] }
                if best >= 0 { water[best] = max(0,water[best]-1.55); bank -= 1; beams.append((n.cell,best)) }
            }
            if n.type == 3 && bank >= 2 {
                for s in springs where !sealed.contains(s) && dist(n.cell,s)<=1.5 {
                    sealed.insert(s); bank -= 2; score += 200; chimes.play(.pulse)
                    for i in water.indices where dist(i,s)<2.3 { water[i] *= 0.35 }
                }
            }
        }
        if water[nodes[0].cell] > 0.72 && tick%24 == 0 { hp -= 2 }
        if sealed.count == springs.count { outcome = .won }
        else if hp <= 0 { outcome = .lost }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if !f.pressed.isDisjoint(with:[.alt,.secondary]) { tool = tool%3+1 }
        if f.pressed.contains(.left) { cx = max(0,cx-1) }
        if f.pressed.contains(.right) { cx = min(width-1,cx+1) }
        if f.pressed.contains(.up) { cy = max(0,cy-1) }
        if f.pressed.contains(.down) { cy = min(height-1,cy+1) }
        if f.pressed.contains(.click), f.x >= 23, f.x < 907, f.y >= 86, f.y < 486 {
            cx = Int((f.x-23)/52); cy = Int((f.y-86)/40); place()
        } else if f.pressed.contains(.action) { place() }
        if tick%6 == 0 { flow(); runNetwork() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172e38)
        c.text("蠕动世界   /   BASIN \(level)",22,18,24,0xe3f1e9)
        c.text("能量 \(bank)     核心 \(max(0,hp))%     泉口 \(sealed.count)/\(springs.count)",625,22,17,0xa8e6c8)
        let palette: [UInt32] = [0x314f53,0x3d615e,0x507568,0x668374,0x8c9a7e,0xa9ad8a]
        for i in water.indices {
            let p = point(i), shade = min(5,Int(ground[i]*2))
            c.rect(p.x-25,p.y-19,50,38,palette[shade])
            c.line(p.x-24,p.y-18,p.x+24,p.y-18,1,0xc9d6a7,0.40)
            if water[i] > 0.06 {
                c.rect(p.x-25,p.y-19,50,38,0x4944ab,min(0.9,0.20+water[i]*0.32))
                c.line(p.x-18,p.y+3,p.x-2,p.y+3,2,0xaba7ed,min(0.7,water[i]))
            }
        }
        for j in nodes.indices where j>0 {
            let node = nodes[j]
            let candidates = nodes[..<j].filter{ $0.online && $0.type<=1 && dist($0.cell,node.cell)<=3.2 }
            if let n = candidates.min(by:{dist($0.cell,node.cell)<dist($1.cell,node.cell)}) {
                let a=point(n.cell), b=point(node.cell)
                c.line(a.x,a.y,b.x,b.y,2,node.online ? 0xa7ffcf : 0x6c7070)
                let t = Double(tick%120)/120
                c.circle(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,3,0xe4ffee)
            }
        }
        for s in springs {
            let p = point(s), done = sealed.contains(s)
            c.circle(p.x,p.y,15,done ? 0x6fab89 : 0xd982ec)
            c.circle(p.x,p.y,10,0x433574)
            c.circle(p.x,p.y,4,done ? 0x89f1a9 : 0xf3d1ff)
        }
        for n in nodes {
            let p = point(n.cell), col: UInt32 = n.online ? 0x95f3c0 : 0x687f7b
            switch n.type {
            case 0: c.rect(p.x-13,p.y-11,26,22,0x203d45); c.rect(p.x-7,p.y-15,14,24,col)
            case 1: c.circle(p.x,p.y,9,0x23484c); c.circle(p.x,p.y-2,5,col)
            case 2: c.circle(p.x,p.y,11,0x9d815f); c.line(p.x,p.y,p.x+12,p.y-9,5,0xffdc88)
            default: c.circle(p.x,p.y,12,0x233d50); c.circle(p.x,p.y,8,col); c.circle(p.x,p.y,5,0x37517a)
            }
        }
        for (u,v) in beams { let a=point(u),b=point(v); c.line(a.x,a.y,b.x,b.y,3,0xffe989) }
        let p = point(cy*width+cx)
        c.line(p.x-23,p.y+16,p.x+23,p.y+16,3,0xf5d783)
        let names = ["核心","中继 · 4","脉冲塔 · 7","封印器 · 9"]
        worldFooter(c,"建造 \(names[tool])    副键切换    点击放置","浅色连线传能   ·   封印器紧邻泉口生效")
        worldFinish(c,outcome)
    }
}

private final class DeltaPatrol: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    struct Trooper { var p: WorldPoint; var hp: Int }
    struct Hut { let p: WorldPoint; var hp: Int }
    struct Guard { var p: WorldPoint; let camp: Int; var hp: Int; var cooldown: Int }
    struct Dot { var p: WorldPoint; let vx, vy: Double; var life: Int; let hostile: Bool }
    struct Lob { var p: WorldPoint; let goal: WorldPoint; var age = 0 }
    let level: Int
    var squad: [Trooper] = [], guards: [Guard] = [], huts: [Hut] = []
    var dots: [Dot] = [], lobs: [Lob] = []
    var goal = WorldPoint(112,320), aim = WorldPoint(386,224)
    let flag = WorldPoint(865,148)
    var ammo = 4, tick = 0, cooldown = 0, score = 0
    var splash = WorldPoint(0,0), flash = 0, salvo = 0
    var outcome: Outcome = .playing
    var stateKey: String {
        let team = squad.map { "\(Int($0.p.x)),\(Int($0.p.y)),\($0.hp)" }.joined(separator:"|")
        return "\(team)/\(Int(goal.x)),\(Int(goal.y))/\(huts.map(\.hp))/\(guards.count)/\(ammo)/\(salvo)/\(score)"
    }
    init(_ stage: Int) {
        level = max(1,min(3,stage))
        squad = [Trooper(p:WorldPoint(112,320),hp:6),Trooper(p:WorldPoint(86,344),hp:6),Trooper(p:WorldPoint(86,300),hp:6)]
        huts = [Hut(p:WorldPoint(354,173),hp:10),Hut(p:WorldPoint(670,341),hp:11)]
        if level >= 2 { huts.append(Hut(p:WorldPoint(726,156),hp:13)) }
        if level == 3 { huts.append(Hut(p:WorldPoint(441,418),hp:14)) }
        for i in huts.indices { guards.append(Guard(p:WorldPoint(huts[i].p.x-34,huts[i].p.y+20),camp:i,hp:3,cooldown:140+i*31)) }
    }
    func bound(_ p: WorldPoint) -> WorldPoint {
        WorldPoint(min(930,max(30,p.x)),min(470,max(89,p.y)))
    }
    func dart(_ from: WorldPoint, _ to: WorldPoint, _ enemy: Bool) {
        let dx = to.x-from.x, dy = to.y-from.y, d = max(1,hypot(dx,dy))
        let speed = enemy ? 2.1 : 5.0
        dots.append(Dot(p:from,vx:speed*dx/d,vy:speed*dy/d,life:enemy ? 155 : 158,hostile:enemy))
    }
    func burst(_ p: WorldPoint) {
        for i in guards.indices where guards[i].p.distance(p)<72 { guards[i].hp = 0 }
        for i in huts.indices where huts[i].hp>0 && huts[i].p.distance(p)<75 { huts[i].hp = max(0,huts[i].hp-9) }
        flash = 37; splash = p; chimes.play(.strike)
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing, let lead = squad.first else { return }
        tick += 1; cooldown = max(0,cooldown-1); flash = max(0,flash-1)
        let keys = f.held.union(f.pressed)
        if f.x.isFinite && f.y.isFinite { aim = bound(WorldPoint(f.x,f.y)) }
        if f.pressed.contains(.click) { goal = aim; chimes.play(.recruit) }
        let dx = (keys.contains(.right) ? 1.0 : 0.0)-(keys.contains(.left) ? 1.0 : 0.0)
        let dy = (keys.contains(.down) ? 1.0 : 0.0)-(keys.contains(.up) ? 1.0 : 0.0)
        if dx != 0 || dy != 0 { goal = bound(WorldPoint(lead.p.x+dx*28,lead.p.y+dy*28)) }
        for i in squad.indices {
            let target = i == 0 ? goal : bound(WorldPoint(squad[0].p.x-23,squad[0].p.y+(i == 1 ? 21 : -20)))
            squad[i].p = squad[i].p.toward(target, i == 0 ? 1.18 : 1.32)
        }
        if cooldown == 0 && !keys.isDisjoint(with:[.action,.secondary]) {
            chimes.play(.launch)
            salvo += 1
            for t in squad { dart(t.p,aim,false) }
            cooldown = 30
        }
        if f.pressed.contains(.alt) && ammo > 0 {
            lobs.append(Lob(p:squad[0].p,goal:squad[0].p.toward(aim,250))); ammo -= 1
        }
        for i in lobs.indices.reversed() {
            lobs[i].age += 1
            lobs[i].p = lobs[i].p.toward(lobs[i].goal,3)
            if lobs[i].p.distance(lobs[i].goal)<1 { burst(lobs[i].goal); lobs.remove(at:i) }
        }
        for i in guards.indices {
            let g = guards[i], home = huts[g.camp].p
            guard let nearest = squad.min(by:{ g.p.distance($0.p)<g.p.distance($1.p) }) else { break }
            let d = g.p.distance(nearest.p)
            if d < 230 && d>120 {
                guards[i].p = g.p.toward(nearest.p,0.45+Double(level)*0.05)
            } else if d>=230 {
                let a = Double(tick+i*120)/125.0
                guards[i].p = g.p.toward(WorldPoint(home.x+61*cos(a),home.y+41*sin(a)),0.48)
            }
            guards[i].cooldown -= 1
            if d<235 && guards[i].cooldown<=0 {
                dart(g.p,nearest.p,true); guards[i].cooldown = 150-level*16+i%21
            }
        }
        for i in dots.indices.reversed() {
            dots[i].p.x += dots[i].vx; dots[i].p.y += dots[i].vy; dots[i].life -= 1
            let p = dots[i].p
            var hit = false
            if dots[i].hostile {
                if let n = squad.firstIndex(where:{ $0.hp>0 && $0.p.distance(p)<10 }) {
                    squad[n].hp -= 1; hit = true
                }
            } else if let n = guards.firstIndex(where:{ $0.hp>0 && $0.p.distance(p)<11 }) {
                guards[n].hp -= 1; score += 2; hit = true
            } else if let n = huts.firstIndex(where:{ $0.hp>0 && $0.p.distance(p)<23 }) {
                huts[n].hp -= 1; score += 4; hit = true
            }
            if hit || dots[i].life<=0 || p.x<0 || p.x>960 || p.y<50 || p.y>500 { dots.remove(at:i) }
        }
        guards.removeAll{ $0.hp<=0 }; squad.removeAll{ $0.hp<=0 }
        if tick % (650-level*70) == 0 {
            for i in huts.indices where huts[i].hp>0 && !guards.contains(where:{ $0.camp == i }) {
                guards.append(Guard(p:WorldPoint(huts[i].p.x-16,huts[i].p.y+19),camp:i,hp:3,cooldown:105))
            }
        }
        if squad.isEmpty { outcome = .lost }
        else if huts.allSatisfy({$0.hp <= 0}), squad.contains(where:{$0.p.distance(flag)<30}) {
            score += squad.count*100; outcome = .won
        }
    }
    func soldier(_ c: Canvas, _ p: WorldPoint, _ color: UInt32, _ friendly: Bool) {
        c.circle(p.x+2,p.y+5,9,0x283c39,0.5)
        c.line(p.x-3,p.y+2,p.x-4,p.y+8,3,0x243f41); c.line(p.x+2,p.y+2,p.x+4,p.y+8,3,0x243f41)
        c.rect(p.x-5,p.y-6,10,11,color); c.circle(p.x,p.y-9,5,0xd7b083)
        c.rect(p.x-6,p.y-14,12,5,color)
        c.line(p.x+1,p.y-1,p.x+(friendly ? 10 : -10),p.y-3,3,0x374446)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x839665)
        for i in 0..<116 {
            let x = Double((i*197+level*61)%960), y = Double(65+((i*71)%429))
            c.line(x,y,x+2,y-4,1,0xbdd18c); c.line(x+2,y,x+5,y-3,1,0x5e805b)
        }
        for i in 0..<96 {
            let x = Double(i)*10, y = 294+42*sin(x/135)
            c.rect(x,y,10,34,0xb5aa78); c.rect(x,y+17,10,3,0xc4bb86,0.6)
        }
        for i in 0..<18 {
            let x = Double(16+(i*139)%935), y = Double(i%2 == 0 ? 71+(i*11)%29 : 462+(i*3)%26)
            c.circle(x+5,y+6,15,0x577454); c.circle(x,y,17,0x416957); c.circle(x-5,y-5,10,0x73916b)
        }
        let clear = huts.allSatisfy{$0.hp<=0}
        c.circle(flag.x,flag.y,28,clear ? 0xffe79b : 0xa5bea1,0.4)
        c.line(flag.x,flag.y+9,flag.x,flag.y-33,3,0x38483e); c.rect(flag.x+1,flag.y-31,18,10,clear ? 0xffe28b : 0xd1dbc3)
        for h in huts {
            let p=h.p
            if h.hp>0 {
                c.rect(p.x-21,p.y-12,42,32,0x756457)
                c.rect(p.x-25,p.y-18,50,16,0xb36f56); c.rect(p.x-5,p.y,10,20,0x443e3a)
                for k in 0..<6 { c.line(p.x-21+Double(k*8),p.y-17,p.x-21+Double(k*8),p.y-4,2,0xd39568) }
                c.rect(p.x-22,p.y-29,44,3,0x50483e); c.rect(p.x-22,p.y-29,Double(h.hp)*3,3,0xf0bf81)
            } else {
                c.circle(p.x,p.y+6,17,0x726953); c.line(p.x-15,p.y+7,p.x+13,p.y-7,4,0x554e43)
            }
        }
        for g in guards { soldier(c,g.p,0xb74e4b,false) }
        for t in squad {
            soldier(c,t.p,0x174f5a,true)
            c.rect(t.p.x-7,t.p.y-20,Double(max(0,t.hp))*2.4,2,0xc2f399)
        }
        for d in dots { c.circle(d.p.x,d.p.y,3,d.hostile ? 0xff8e75 : 0xffed9d) }
        for b in lobs { c.circle(b.p.x,b.p.y-12*abs(sin(Double(b.age)/16)),6,0xf3d571) }
        if flash>0 { c.circle(splash.x,splash.y,Double(38-flash)*1.6,0xffdb89,Double(flash)/50) }
        c.line(goal.x-6,goal.y,goal.x+6,goal.y,2,0xe8f6bb); c.line(goal.x,goal.y-6,goal.x,goal.y+6,2,0xe8f6bb)
        c.rect(0,0,960,59,0x233e3a)
        c.text("炮灰   /   DELTA PATROL",24,16,23,0xe1edc8)
        c.text("区域 \(level)    队员 \(squad.count)    爆破球 \(ammo)    目标 \(huts.filter{$0.hp>0}.count)",574,21,17,0xe8deac)
        worldFooter(c, clear ? "目标已清除 · 全队前往东岸旗点" : "摧毁红顶补给棚，再前往东岸旗点","点击 集结    空格 发射    副键 投掷")
        worldFinish(c,outcome)
    }
}
