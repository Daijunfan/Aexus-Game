import Foundation
import OldGamesArcadeCore

private struct BCell: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func plus(_ v: BCell, _ n: Int = 1) -> BCell { BCell(x + n * v.x, y + n * v.y) }
    func distance(_ v: BCell) -> Int { abs(x - v.x) + abs(y - v.y) }
}
private let bDirs = [BCell(0,-1), BCell(1,0), BCell(0,1), BCell(-1,0)]
private func bHeading(_ f: InputFrame) -> Int? {
    let keys: [Button] = [.up, .right, .down, .left]
    return keys.firstIndex { f.pressed.contains($0) } ?? keys.firstIndex { f.held.contains($0) }
}
private struct BTones {
    private var pending: [ArcadeTone] = []
    mutating func sound(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        guard pending.count < 12 else { return }
        pending.append(ArcadeTone(frequency, duration, volume, voice))
    }
    mutating func drain() -> [ArcadeTone] {
        defer { pending.removeAll(keepingCapacity: true) }
        return pending
    }
}
private struct BRandom {
    var seed: UInt32
    mutating func roll(_ n: Int) -> Int {
        seed = seed &* 1664525 &+ 1013904223
        return Int(seed >> 8) % max(1,n)
    }
}
private func bLabel(_ c: Canvas, _ text: String, _ x: Double, _ y: Double, _ size: Double = 15, _ color: UInt32 = 0xe8e5ce) {
    c.text(text,x,y,size,color)
}
private func bBackdrop(_ c: Canvas, _ title: String, _ sub: String, _ tint: UInt32) {
    c.rect(0,0,960,540,0x0c101a)
    c.rect(0,0,960,53,0x171c28)
    c.rect(18,12,4,29,tint)
    bLabel(c,title,32,12,23)
    bLabel(c,sub,335,18,15,tint)
}
private func bEnd(_ c: Canvas, _ result: Outcome, _ message: String) {
    guard result != .playing else { return }
    c.rect(228,202,505,108,0x111421,0.96)
    bLabel(c,result == .won ? "挑战完成" : "探险结束",254,218,24,result == .won ? 0x92e5b0 : 0xf18e84)
    bLabel(c,message,255,265,16)
    bLabel(c,"R 重开",631,268,13,0xdcbf85)
}

enum P18B {
    static let games: [Cartridge] = [
        Cartridge("pack18-05","地下城之谜","Dungeon Master","地牢与角色扮演","左右转向，上前进、下后退。空格攻击或启动面前的祭坛。X 或点击符文编织法术，点头像换前锋。激活祭坛后到达楼梯。",make:{ BMaster($0) },demo:{ t in
            if t == 20 || t == 42 { return InputFrame(pressed:[.alt]) }
            return InputFrame(held:t < 85 ? [.up,.action] : [.right])
        }),
        Cartridge("pack18-06","暗黑破坏神","Diablo","地牢与角色扮演","方向键移动，空格挥刃。点击目标施放火弹，X 开启回城门整备。击倒祭司和地穴领主，拾取战利品。",make:{ BDiablo($0) },demo:{ t in
            InputFrame(held:t < 74 ? [.right,.action] : [.down,.action],pressed:t == 36 ? [.click] : [],x:490,y:220)
        }),
        Cartridge("pack18-07","吃豆地牢","Desktop Dungeons","地牢与角色扮演","方向键或点相邻格移动，撞击敌人发动回合战。探索黑格恢复双方体力。空格火球攻击锁定目标，X 饮药，击败皇冠首领。",make:{ BDesktop($0) },demo:{ t in
            InputFrame(held:t < 52 ? [.right] : [.down],pressed:t == 71 ? [.action] : [])
        }),
        Cartridge("pack18-08","地下城节奏","Crypt of the NecroDancer","地牢与角色扮演","在脉冲环合拢时按方向键步进或撞击，空格向面前突刺，X 延时震退。观察怪物预告，在拍点上击败鼓王。",make:{ BCrypt($0) },demo:{ t in
            let near = t == 1 || t == 61 || t == 119
            return InputFrame(pressed:near ? [t == 61 ? .down : .right] : [])
        })
    ]
}

private final class BMaster: ArcadeGame, ArcadeAudioSource {
    private var tones = BTones()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private let plan: [[Character]]
    private var pos = BCell(1,1), face = 1, mode = 1
    private var hp = [34,30,25,23], front = 0, mana = 12
    private var foes: [(BCell,Int)] = []
    private var runes: [Int] = [], nextRune = 0
    private var moveWait = 0, swingWait = 0, ticks = 0, flash = 0
    private var sigils: Set<BCell> = []
    private let altarCount: Int
    private var tip = "寻找金色祭坛，打开石门"
    private(set) var outcome = Outcome.playing
    private(set) var score = 0
    init(_ level: Int) {
        mode = min(3,max(1,level))
        let plans = [
            ["###########","#S..A..#..#","#.###..#.E#","#..m...D..#","#.####.#..#","#...m.....#","###########"],
            ["###########","#S...#..AE#","#.##m#.#D##","#A.#...#..#","#..###m#..#","#......m..#","###########"],
            ["###########","#S..#A...E#","#.#m#.##D##","#.#...#...#","#A###m#.#.#","#....m...A#","###########"]
        ]
        let layout = plans[mode - 1].map { Array($0) }
        plan = layout
        altarCount = layout.reduce(0) { sum,row in sum + row.filter { $0 == "A" }.count }
        for (y,row) in layout.enumerated() {
            for (x,tile) in row.enumerated() where tile == "m" { foes.append((BCell(x,y),11 + mode * 2)) }
        }
    }
    private func tile(_ p: BCell) -> Character {
        guard plan.indices.contains(p.y),plan[p.y].indices.contains(p.x) else { return "#" }
        return plan[p.y][p.x]
    }
    private func solid(_ p: BCell) -> Bool { tile(p) == "#" || (tile(p) == "D" && sigils.count < altarCount) }
    var stateKey: String { "\(pos.x),\(pos.y),\(face)|\(hp)|\(mana)|\(foes.map{$0.1})|\(sigils.count)|\(runes)|\(score)" }
    private func rune(_ n: Int) {
        runes.append(n); tones.sound([330,440,554][n],0.07,0.15,2)
        if runes.count < 2 { tip = "已刻下第一枚符文，再选一枚"; return }
        defer { runes.removeAll() }
        guard mana >= 3 else { tip = "魔力不足"; return }
        mana -= 3
        if runes.contains(2) {
            for i in hp.indices where hp[i] > 0 { hp[i] = min([34,30,25,23][i],hp[i] + 7) }
            tones.sound(740,0.18,0.22,2); tip = "灵息 · 队伍恢复"
        } else {
            for n in 1...4 {
                let cell = pos.plus(bDirs[face],n)
                if solid(cell) { break }
                if let i = foes.firstIndex(where: { $0.0 == cell && $0.1 > 0 }) {
                    foes[i].1 -= runes[0] == runes[1] ? 14 : 19
                    if foes[i].1 <= 0 { score += 75 }
                    break
                }
            }
            tones.sound(180,0.16,0.17,3); flash = 18; tip = "焰矢 · 直线穿过走廊"
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; moveWait = max(0,moveWait - 1); swingWait = max(0,swingWait - 1); flash = max(0,flash - 1)
        if ticks % 180 == 0 { mana = min(15,mana + 1) }
        if f.pressed.contains(.click) {
            if f.y >= 340 && f.y < 396 && f.x >= 688 && f.x < 916 { rune(min(2,Int((f.x - 688)/76))) }
            if f.y >= 424 && f.y < 492 && f.x >= 50 && f.x < 650 {
                let idx = Int((f.x - 50)/150)
                if hp[idx] > 0 { front = idx }
            }
        }
        if f.pressed.contains(.alt) { rune(nextRune); nextRune = (nextRune + 1) % 3 }
        if moveWait == 0, let h = bHeading(f) {
            moveWait = 17
            if h == 1 || h == 3 { face = (face + (h == 1 ? 1 : 3)) % 4 }
            else {
                let dest = pos.plus(bDirs[face],h == 0 ? 1 : -1)
                if !solid(dest) && !foes.contains(where: { $0.0 == dest && $0.1 > 0 }) { pos = dest }
            }
        }
        let ahead = pos.plus(bDirs[face])
        if (f.held.contains(.action) || f.pressed.contains(.action)) && swingWait == 0 {
            swingWait = 29; flash = 8
            if let i = foes.firstIndex(where: { $0.0 == ahead && $0.1 > 0 }) {
                tones.sound(125,0.06,0.16,3); foes[i].1 -= [7,6,4,5][front]; tip = "命中守卫"
                if foes[i].1 <= 0 { score += 75 }
            }
            if tile(ahead) == "A" || tile(pos) == "A" {
                let a = tile(pos) == "A" ? pos : ahead
                if sigils.insert(a).inserted { tones.sound(660,0.25,0.16,2); score += 100; tip = "祭坛共鸣 \(sigils.count)/\(altarCount)" }
            }
        }
        if ticks % (100 - 10 * mode) == 0 {
            for i in foes.indices where foes[i].1 > 0 {
                let here = foes[i].0
                if here.distance(pos) == 1 {
                    hp[front] = max(0,hp[front] - 3 - mode)
                    if hp[front] == 0 {
                        guard let live = hp.firstIndex(where: { $0 > 0 }) else { outcome = .lost; return }
                        front = live
                    }
                } else if here.distance(pos) <= 5 {
                    let choices = bDirs.map { here.plus($0) }.filter { p in !solid(p) && !foes.contains(where: { $0.1 > 0 && $0.0 == p }) && p.distance(pos) < here.distance(pos) }
                    if let to = choices.first { foes[i].0 = to }
                }
            }
        }
        if tile(pos) == "E" && sigils.count == altarCount { score += hp.reduce(0,+); outcome = .won }
    }
    func draw(_ c: Canvas) {
        bBackdrop(c,"地下城之谜","石厅 \(mode)    •    祭坛 \(sigils.count) / \(altarCount)",0xe7b76a)
        c.rect(28,65,624,342,0x241d22)
        let depths = [0.0,0.19,0.30,0.375,0.423,0.454]
        for n in stride(from:4,through:0,by:-1) {
            let p = pos.plus(bDirs[face],n), far = p.plus(bDirs[face])
            let t = depths[n], u = depths[n+1]
            let x = 28+624*t, y = 65+342*t, w = 624*(1-2*t), h = 342*(1-2*t)
            let nx = 28+624*u, ny = 65+342*u, nw = 624*(1-2*u), nh = 342*(1-2*u)
            if solid(far) {
                c.rect(nx,ny,nw,nh, tile(far) == "D" ? 0x64442b : 0x57505b)
                for k in 1...3 { c.line(nx,ny+nh*Double(k)/4,nx+nw,ny+nh*Double(k)/4,1,0x272331) }
            }
            for side in [-1,1] {
                let sx = side < 0 ? x : x+w, ex = side < 0 ? nx : nx+nw
                let wall = solid(p.plus(bDirs[(face + (side < 0 ? 3 : 1)) % 4]))
                if wall {
                    for k in 0...10 {
                        let q = Double(k)/10
                        let xx = sx+(ex-sx)*q, yy = y+(ny-y)*q
                        c.line(xx,yy,xx, y+h+(ny+nh-y-h)*q,max(2,abs(ex-sx)/10+1),n.isMultiple(of:2) ? 0x49434d : 0x3e3943)
                    }
                    for k in 0...3 { let q = Double(k)/3; c.line(sx,y+h*q,ex,ny+nh*q,1.4,0x201e28) }
                } else { c.line(ex,ny,ex,ny+nh,3,0x786775) }
            }
            if n > 0 && !solid(p) {
                let mid = x+w/2
                if tile(p) == "A" || tile(p) == "E" {
                    c.rect(mid-w*0.16,y+h*0.65,w*0.32,h*0.18, tile(p) == "E" ? 0x74c6ae : 0xc89752)
                    c.circle(mid,y+h*0.56,w*0.043,sigils.contains(p) ? 0x87edc2 : 0xffd778)
                }
                if foes.contains(where: { $0.0 == p && $0.1 > 0 }) {
                    c.rect(mid-w*0.08,y+h*0.48,w*0.16,h*0.31,0x835e76)
                    c.circle(mid,y+h*0.42,h*0.10,0xc4af96)
                    for sign in [-1.0,1.0] { c.circle(mid+sign*w*0.022,y+h*0.40,2,0xf7654e) }
                }
            }
        }
        if flash > 0 { c.line(454,395,354,248,5,0xffe7b7,0.82) }
        bLabel(c,"测绘石板",686,75,18)
        for (y,row) in plan.enumerated() { for (x,_) in row.enumerated() {
            let p = BCell(x,y)
            let color: UInt32 = solid(p) ? 0x333540 : tile(p) == "A" ? 0xdaa555 : tile(p) == "E" ? 0x65b9a8 : 0x595464
            c.rect(688+Double(x)*19,112+Double(y)*19,18,18,color)
        }}
        let px = 697+Double(pos.x)*19, py = 121+Double(pos.y)*19
        c.circle(px,py,6,0xffeeae); c.line(px,py,px+Double(bDirs[face].x)*9,py+Double(bDirs[face].y)*9,3,0xffffff)
        bLabel(c,"石门 \(sigils.count == altarCount ? "已开启" : "封印中")",688,270)
        bLabel(c,"符文 \(runes.count)/2   魔力 \(mana)",688,310,16)
        for (i,s) in ["焰","锋","灵"].enumerated() {
            let x = 688+Double(i)*76
            c.rect(x,349,63,43,[0x854539,0x445b7a,0x416453][i]); bLabel(c,s,x+19,356,21)
        }
        for (i,s) in ["剑卫","斥候","星术师","祭司"].enumerated() {
            let x = 50+Double(i)*150
            c.rect(x,424,137,61,i == front ? 0x534438 : 0x252937)
            bLabel(c,s,x+9,429,17); bLabel(c,"\(hp[i]) HP",x+9,454,14)
            c.rect(x+65,463,Double(hp[i])*1.8,5,0x91be91)
        }
        bLabel(c,tip,42,507,14,0xe6c78e); bEnd(c,outcome,outcome == .won ? "四人小队抵达楼梯" : "最后一名冒险者倒下")
    }
}


private final class BDiablo: ArcadeGame, ArcadeAudioSource {
    private var tones = BTones()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Fiend {
        var x,y: Double
        var hp, maxHP, kind: Int
        var cool = 0
    }
    private struct Drop {
        var x,y: Double
        var grade, roll: Int
    }
    private struct Bolt { var x,y,dx,dy: Double; var life: Int }
    private var x = 174.0, y = 285.0
    private var health = 74, mana = 23, portals = 2, power = 6
    private var foes: [Fiend] = [], drops: [Drop] = [], bolts: [Bolt] = []
    private var phase = 1, level: Int, clock = 0, cd = 0, fireCD = 0, slash = 0, grace = 0, kills = 0
    private var town = false, fireX = 1.0, fireY = 0.0
    private var rng: BRandom
    private var relic = "守夜人的短剑", msg = "红门敞开，清理第一圈石柱"
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ n: Int) {
        level = min(3,max(1,n)); rng = BRandom(seed:UInt32(713*level))
        spawn()
    }
    var stateKey: String { "\(Int(x)),\(Int(y))|\(health)|\(mana)|\(phase)|\(town)|\(power)|\(portals)|\(kills)|\(foes.map{$0.hp})" }
    private var pillars: [(Double,Double)] {
        switch level {
        case 1: return [(320,195),(479,354)]
        case 2: return [(310,178),(335,344),(535,259)]
        default: return [(286,178),(286,371),(492,180),(492,369)]
        }
    }
    private func free(_ px: Double,_ py: Double) -> Bool {
        px >= 58 && px <= 689 && py >= 102 && py <= 467 && !pillars.contains { hypot(px-$0.0,py-$0.1)<31 }
    }
    private func spawn() {
        for i in 0..<(2+phase+level) {
            let kind = i == 0 && phase == 3 ? 2 : (i+phase) % 2
            let life = kind == 2 ? 47+level*8 : (kind == 1 ? 10 : 15) + phase*2
            let fx = Double(555+rng.roll(124)), fy = Double(108+rng.roll(347))
            foes.append(Fiend(x:fx,y:fy,hp:life,maxHP:life,kind:kind))
        }
    }
    private func finishHits() {
        for e in foes where e.hp <= 0 {
            kills += 1; score += e.kind == 2 ? 155 : 20
            drops.append(Drop(x:e.x,y:e.y,grade:rng.roll(4),roll:2+rng.roll(6)+phase*2))
        }
        foes.removeAll { $0.hp <= 0 }
        if foes.isEmpty {
            if phase == 3 { tones.sound(523,0.28,0.16,2); outcome = .won; score += health*2 }
            else { phase += 1; spawn(); msg = phase == 3 ? "深红祭司召出了地穴领主" : "石门松脱，第二波正在逼近" }
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1; cd = max(0,cd-1); fireCD = max(0,fireCD-1); slash = max(0,slash-1); grace = max(0,grace-1)
        if f.pressed.contains(.alt) {
            if town { tones.sound(415,0.19,0.16,2); town = false; grace = 120; msg = "踏出蓝门，重返石厅" }
            else if portals > 0 { tones.sound(207,0.25,0.16,2); town = true; portals -= 1; health = 74; mana = 26; msg = "铁匠与修女完成整备，X 返回" }
        }
        if town { return }
        let keys = f.held.union(f.pressed)
        let dx = (keys.contains(.right) ? 1.0 : 0) - (keys.contains(.left) ? 1.0 : 0)
        let dy = (keys.contains(.down) ? 1.0 : 0) - (keys.contains(.up) ? 1.0 : 0)
        let mag = max(1,hypot(dx,dy))
        if free(x+dx*1.65/mag,y) { x += dx*1.65/mag }
        if free(x,y+dy*1.65/mag) { y += dy*1.65/mag }
        if dx != 0 || dy != 0 { fireX = dx/mag; fireY = dy/mag }
        if keys.contains(.action) && cd == 0 {
            cd = 30; slash = 13
            if let i = foes.indices.min(by: { hypot(x-foes[$0].x,y-foes[$0].y) < hypot(x-foes[$1].x,y-foes[$1].y) }) {
                let ex = foes[i].x-x, ey = foes[i].y-y, dist = hypot(ex,ey)
                if dist < 64 {
                    fireX = ex/max(1,dist); fireY = ey/max(1,dist)
                    tones.sound(92,0.07,0.21,3); foes[i].hp -= power; foes[i].cool = max(foes[i].cool,17)
                }
            }
        }
        if keys.contains(.click) && mana >= 4 && fireCD == 0 && f.x.isFinite && f.y.isFinite {
            let vx = f.x-x, vy = f.y-y, d = max(1,hypot(vx,vy))
            bolts.append(Bolt(x:x,y:y,dx:4.3*vx/d,dy:4.3*vy/d,life:165))
            tones.sound(196,0.14,0.17,1); mana -= 4; fireCD = 30
        }
        for i in bolts.indices {
            bolts[i].x += bolts[i].dx; bolts[i].y += bolts[i].dy; bolts[i].life -= 1
            let b = bolts[i]
            if !free(b.x,b.y) { bolts[i].life = 0; continue }
            if let j = foes.firstIndex(where:{ $0.hp > 0 && hypot($0.x-b.x,$0.y-b.y)<18 }) {
                foes[j].hp -= 13+power/2; bolts[i].life = 0
            }
        }
        bolts.removeAll { $0.life <= 0 }
        for i in foes.indices where foes[i].hp > 0 {
            foes[i].cool = max(0,foes[i].cool-1)
            let e = foes[i], ex = x-e.x, ey = y-e.y, dist = max(1,hypot(ex,ey))
            if dist > 20 {
                let speed = e.kind == 1 ? 0.69 : (e.kind == 2 ? 0.48 : 0.52)
                let sx = ex/dist*speed, sy = ey/dist*speed
                if free(e.x+sx,e.y) { foes[i].x += sx }
                else if free(e.x,e.y + (ey >= 0 ? speed : -speed)) { foes[i].y += ey >= 0 ? speed : -speed }
                if free(foes[i].x,e.y+sy) { foes[i].y += sy }
                else if free(e.x + (ex >= 0 ? speed : -speed),e.y) { foes[i].x += ex >= 0 ? speed : -speed }
            }
            if dist < 31 && foes[i].cool == 0 && grace == 0 {
                health = max(0,health-(e.kind == 2 ? 10 : 4)); foes[i].cool = 104; grace = 28
            }
        }
        for d in drops where hypot(x-d.x,y-d.y)<27 {
            tones.sound(440 + Double(d.grade)*110,0.09,0.12,2)
            if d.grade == 0 { health = min(74,health+9); msg = "血瓶 · 恢复生命" }
            else if d.grade == 1 { mana = min(28,mana+7); msg = "蓝瓶 · 恢复法力" }
            else if d.roll >= power {
                power = d.roll; relic = d.grade == 3 ? "镀金的余烬长刃" : "幽蓝符纹之剑"; msg = "装备更新，攻击 \(power)"
            } else { score += 8; msg = "回收旧装备 +8" }
        }
        drops.removeAll { hypot(x-$0.x,y-$0.y)<27 }
        if health == 0 { outcome = .lost; return }
        if clock % 120 == 0 { mana = min(28,mana+1) }
        finishHits()
    }
    func draw(_ c: Canvas) {
        bBackdrop(c,"暗黑破坏神","灰烬大教堂   /   地狱 \(level)   /   仪式 \(phase) · 3",0xf29365)
        c.rect(31,72,686,415,town ? 0x263f43 : 0x241e26)
        for row in 0..<9 { for col in 0..<10 {
            let xx = 40.0+Double(col)*65+Double(row%2)*17, yy = 79.0+Double(row)*47
            c.line(xx,yy,xx+41,yy+17,1,0x807073,0.38)
            c.line(xx+41,yy+17,xx+62,yy+8,1,0x807073,0.38)
        }}
        if town {
            for (i,s) in ["铁匠","修女","传送门"].enumerated() {
                let xx = 152.0+Double(i)*208
                c.rect(xx-36,213,72,61,0x685345)
                c.line(xx-42,214,xx,178,11,0x879ca1); c.line(xx,178,xx+42,214,11,0x879ca1)
                bLabel(c,s,xx-27,291,16)
            }
        } else {
            for (px,py) in pillars {
                c.rect(px-21,py-43,42,64,0x393642); c.rect(px-25,py-48,50,9,0x72636d)
                c.line(px-14,py-39,px-14,py+15,3,0x524b59)
                c.circle(px,py-55,8,0xe2683d); c.circle(px,py-58,4,0xffcf77)
            }
            for d in drops {
                let color: UInt32 = [0xee6c71,0x60c3f3,0x8bd4dc,0xffc667][d.grade]
                c.circle(d.x,d.y,11,color,0.22); c.line(d.x-4,d.y+4,d.x+4,d.y-4,4,color)
            }
            for e in foes {
                let s = e.kind == 2 ? 1.6 : 1.0
                let color: UInt32 = [0x99666e,0x706c9c,0xcd523c][e.kind]
                c.circle(e.x,e.y+6,12*s,0x151320); c.circle(e.x,e.y-5,11*s,color)
                for sign in [-1.0,1.0] {
                    c.line(e.x+6*s*sign,e.y-11*s,e.x+12*s*sign,e.y-20*s,3*s,0xdec394)
                    c.circle(e.x+sign*4*s,e.y-6*s,2*s,0xffe195)
                }
                c.rect(e.x-12*s,e.y+17*s,24*s,2,0x39232b); c.rect(e.x-12*s,e.y+17*s,24*s*Double(max(0,e.hp))/Double(e.maxHP),2,0xea7868)
            }
            for b in bolts { c.circle(b.x,b.y,8,0xe55435,0.6); c.circle(b.x,b.y,3.4,0xffdc8c) }
            c.circle(x,y+6,13,0x171322); c.rect(x-8,y-9,16,22,0x759192)
            c.circle(x,y-14,7,0xdcb898); c.line(x+7,y,x+fireX*20,y+fireY*20,3,0xd7d3b1)
            if slash > 0 { c.line(x+fireX*12-fireY*16,y+fireY*12+fireX*16,x+fireX*49,y+fireY*49,4,0xffd29c) }
        }
        bLabel(c,"冒险者",741,85,21); bLabel(c,"生命 \(health) / 74",744,135)
        c.rect(744,165,176,9,0x362531); c.rect(744,165,176*Double(health)/74,9,0xc95456)
        bLabel(c,"法力 \(mana)",744,196); c.rect(744,224,176*Double(mana)/28,7,0x5e98d1)
        bLabel(c,"\(relic)",744,262); bLabel(c,"刃伤 \(power)   •   击倒 \(kills)",744,303)
        bLabel(c,"回城卷轴 × \(portals)",744,370,17,0x84d9dc)
        bLabel(c,msg,43,501,15,0xefc191); bEnd(c,outcome,outcome == .won ? "地穴领主的仪式已被打断" : "英雄倒在教堂的废墟中")
    }
}


private final class BDesktop: ArcadeGame, ArcadeAudioSource {
    private var tones = BTones()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Monster {
        var cell: BCell, tier: Int, life: Int, cap: Int
        var king: Bool
        var damage: Int { king ? tier*2+1 : tier+2 }
    }
    private let w = 10, h = 8, level: Int
    private var p = BCell(0,0), seen: Set<BCell> = [], walls: Set<BCell> = []
    private var mobs: [Monster] = [], loot: [BCell:Int] = [:]
    private var hp = 17, mp = 6, xp = 0, rank = 1, bottles = 1, blade = 0
    private var wait = 0, selected: BCell?, message = "每片黑雾都只恢复一次，保留退路"
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    private var hpCap: Int { 12+rank*5 }
    private var atk: Int { 4+rank*2+blade }
    init(_ n: Int) {
        level = min(3,max(1,n))
        let charts = [
            ["S...#....K","..1.#3....","..#..#..4.","1..P..2...","..#...#...","..2.#..B3.",".....1#...","..B...P..."],
            ["S...2.#..K","..1.#...4.","...###.3..",".P...#....","1..2...B..","#.#.##....","..B.1..3..","...P......"],
            ["S...#.P..K",".1....#..5","...#3...4.","2..#.##...","....B.3...","..1#..#.P.",".#...2..B.","1....#...."]
        ]
        for (y,line) in charts[level-1].enumerated() {
            for (x,t) in line.enumerated() {
                let cell = BCell(x,y)
                if t == "#" { walls.insert(cell) }
                if t == "P" || t == "B" { loot[cell] = t == "P" ? 1 : 2 }
                if let tier = t.wholeNumberValue {
                    let cap = 5+tier*5
                    mobs.append(Monster(cell:cell,tier:tier,life:cap,cap:cap,king:false))
                } else if t == "K" {
                    let tier = level+4, cap = 19+tier*5
                    mobs.append(Monster(cell:cell,tier:tier,life:cap,cap:cap,king:true))
                }
            }
        }
        _ = reveal()
    }
    private func reveal() -> Int {
        var count = 0
        for q in [p] + bDirs.map({ p.plus($0) }) where valid(q) {
            if seen.insert(q).inserted && !walls.contains(q) { count += 1 }
        }
        return count
    }
    private func valid(_ q: BCell) -> Bool { q.x >= 0 && q.y >= 0 && q.x < w && q.y < h }
    var stateKey: String { "\(p.x),\(p.y)|\(seen.count)|\(hp)|\(mp)|\(xp)|\(rank)|\(mobs.map{$0.life})|\(bottles)|\(blade)" }
    private func claim(_ index: Int, advance: Bool = true) {
        let foe = mobs.remove(at:index)
        score += foe.tier*20; selected = nil
        if foe.king { tones.sound(784,0.24,0.17,2); score += (w*h-seen.count)*5; outcome = .won; return }
        xp += foe.tier+max(0,foe.tier-rank)*2
        message = "击倒 \(foe.tier) 级敌人"
        if xp >= 2+rank {
            tones.sound(659,0.13,0.17,2); xp -= 2+rank; rank += 1; hp = hpCap; mp = 9
            message = "升级！生命与法力恢复"
        }
        if advance { p = foe.cell; explore() }
    }
    private func explore() {
        let gain = reveal()
        hp = min(hpCap,hp+rank*gain); mp = min(9,mp+gain)
        for i in mobs.indices { mobs[i].life = min(mobs[i].cap,mobs[i].life+gain*mobs[i].tier) }
        if let val = loot.removeValue(forKey:p) {
            tones.sound(val == 1 ? 440 : 560,0.095,0.15,2)
            if val == 1 { bottles += 1; message = "发现红药，可按 X 饮用" }
            else { blade += 2; message = "磨刀石 · 永久攻击 +2" }
        }
    }
    private func travel(_ q: BCell) {
        guard valid(q),!walls.contains(q),p.distance(q) == 1 else { return }
        if let i = mobs.firstIndex(where:{ $0.cell == q }) {
            selected = q; tones.sound(147,0.045,0.14,0)
            mobs[i].life -= atk
            if mobs[i].life <= 0 { claim(i) }
            else { hp = max(0,hp-mobs[i].damage); message = "近战 \(atk) 点；受到 \(mobs[i].damage) 点反击"; if hp == 0 { outcome = .lost } }
        } else { p = q; explore() }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        wait = max(0,wait-1)
        if f.pressed.contains(.alt),bottles > 0,hp < hpCap {
            bottles -= 1; hp = min(hpCap,hp+hpCap*2/3); message = "饮用红药"
        }
        if f.pressed.contains(.action),mp >= 3 {
            let i = mobs.firstIndex { $0.cell == selected && seen.contains($0.cell) && $0.cell.distance(p) <= 3 }
                ?? mobs.firstIndex { seen.contains($0.cell) && $0.cell.distance(p) <= 2 }
            if let i { tones.sound(392,0.12,0.15,1); selected = mobs[i].cell; mp -= 3; mobs[i].life -= 3*rank+3; message = "燃尽符文 · 无反击"
                if mobs[i].life <= 0 {
                    claim(i,advance:false)
                }
            }
            return
        }
        if f.pressed.contains(.click),f.x >= 47,f.x < 627,f.y >= 75,f.y < 491 {
            let q = BCell(Int((f.x-47)/58),Int((f.y-75)/52))
            if p.distance(q) == 1 { travel(q) }
            else if seen.contains(q) { selected = q }
            wait = 18; return
        }
        if wait == 0,let dir = bHeading(f) { travel(p.plus(bDirs[dir])); wait = 17 }
    }
    func draw(_ c: Canvas) {
        bBackdrop(c,"吃豆地牢","勘探日志   /   区域 \(level)   /   有限资源",0x9bcd8f)
        for y in 0..<h { for x in 0..<w {
            let cell = BCell(x,y), xx = 47+Double(x)*58, yy = 75+Double(y)*52
            if !seen.contains(cell) {
                c.rect(xx,yy,55,49,0x222b32); c.line(xx+11,yy+34,xx+31,yy+15,1.2,0x333e45)
            } else if walls.contains(cell) {
                c.rect(xx,yy,55,49,0x52595a); c.line(xx,yy+23,xx+55,yy+23,3,0x353d3f)
            } else {
                c.rect(xx,yy,55,49,(x+y).isMultiple(of:2) ? 0x677563 : 0x61715e)
                c.rect(xx+8,yy+37,6,2,0x53624f)
                if let v = loot[cell] {
                    if v == 1 { c.circle(xx+28,yy+27,9,0xcc5d5b); c.rect(xx+23,yy+12,10,9,0xf6bea0) }
                    else { c.line(xx+17,yy+33,xx+37,yy+13,7,0xa4d7d1) }
                }
                if let m = mobs.first(where:{ $0.cell == cell }) {
                    c.circle(xx+27,yy+25,15,m.king ? 0x712d49 : 0x733e3b)
                    if m.king { for j in 0..<3 { c.rect(xx+14+Double(j)*9,yy+6,5,8,0xffcf62) } }
                    bLabel(c,"\(m.tier)",xx+22,yy+13,17)
                    c.rect(xx+6,yy+43,43*Double(m.life)/Double(m.cap),3,0xff9b77)
                }
                if p == cell {
                    c.circle(xx+28,yy+25,16,0x334c56); c.circle(xx+28,yy+19,7,0xf8d7ab)
                    c.rect(xx+19,yy+25,17,13,0x75b5c7); c.line(xx+39,yy+31,xx+46,yy+13,3,0xf4dfae)
                }
                if cell == selected { c.line(xx+4,yy+4,xx+51,yy+4,3,0xf3d06f) }
            }
        }}
        bLabel(c,"勘探者 LV.\(rank)",662,88,25,0xc9e4ac)
        bLabel(c,"经验 \(xp) / \(rank+2)    攻击 \(atk)",663,142)
        bLabel(c,"生命 \(hp) / \(hpCap)",663,193); c.rect(663,223,220*Double(hp)/Double(hpCap),8,0xdc8d74)
        bLabel(c,"法力 \(mp) / 9",663,251); c.rect(663,280,220*Double(mp)/9,8,0x73b2ba)
        bLabel(c,"未探索 \(w*h-seen.count) 格",663,317); bLabel(c,"红药 \(bottles) 瓶",663,349)
        if let m = mobs.first(where:{ $0.cell == selected }) {
            bLabel(c,"目标 \(m.tier) 级   生命 \(m.life)",663,400,17,0xffcba5)
            bLabel(c,"反击伤害 \(m.damage)",663,433,15)
        }
        bLabel(c,message,47,510,14,0xbad2ba); bEnd(c,outcome,outcome == .won ? "皇冠落地，冒险者凯旋" : "未探索的黑格也是补给")
    }
}


private final class BCrypt: ArcadeGame, ArcadeAudioSource {
    private var tones = BTones()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Dancer {
        var p:BCell, aim:BCell, life:Int, kind:Int, phase:Int
    }
    private var pos = BCell(1,3), facing = 1, hearts = 7, combo = 0, coins = 0, quake = 2
    private var enemies:[Dancer] = [], walls:Set<BCell> = [], drops:Set<BCell> = []
    private var clock = 0, acted = -1, stagger = false, pulse = 0, flash = 0, hurtUntil = -2
    private var result = "踩在白色拍点上", bpm: Int, period: Int, level:Int
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ n:Int) {
        level = min(3,max(1,n)); period = [60,54,48][level-1]; bpm = 7200/period
        let maps = [
            ["#########","#...#..k#","#.s...b.#","#.......#","#...#...#","#.g.....#","#########"],
            ["#########","#..s...k#","#.#.#...#","#.....b.#","#.g.#.#.#","#..b....#","#########"],
            ["#########","#.b..#.k#","#..#....#","#...s.b.#","#.##.#..#","#..g..s.#","#########"]
        ]
        for (y,row) in maps[level-1].enumerated() { for (x,t) in row.enumerated() {
            let p = BCell(x,y)
            if t == "#" { walls.insert(p) }
            if let kind = ["g","s","b","k"].firstIndex(of:String(t)) {
                enemies.append(Dancer(p:p,aim:p,life:kind == 3 ? 4+level : (kind == 0 ? 1 : 2),kind:kind,phase:x+y))
            }
        }}
        plan(0)
    }
    var stateKey:String { "\(pos.x),\(pos.y),\(facing)|\(hearts)|\(combo)|\(coins)|\(quake)|\(enemies.map{"\($0.p.x),\($0.p.y),\($0.life)"})" }
    private func blocked(_ p:BCell) -> Bool { p.x < 1 || p.x > 7 || p.y < 1 || p.y > 5 || walls.contains(p) }
    private func plan(_ beat:Int) {
        for i in enemies.indices {
            let e = enemies[i], k = beat+e.phase
            var aim = e.p
            switch e.kind {
            case 0:
                let d = k % 4 < 2 ? 1 : 3
                aim = e.p.plus(bDirs[d])
            case 1:
                if k.isMultiple(of:2) { aim = chase(e.p,horizontal:k.isMultiple(of:4)) }
            case 2:
                let dir = (k + level) % 4
                aim = e.p.plus(bDirs[dir])
                if blocked(aim) { aim = chase(e.p,horizontal:true) }
            default:
                if k % 3 != 0 { aim = chase(e.p,horizontal:k.isMultiple(of:2)) }
            }
            enemies[i].aim = blocked(aim) ? e.p : aim
        }
    }
    private func chase(_ from:BCell,horizontal:Bool) -> BCell {
        let order = horizontal ? [1,3,0,2] : [0,2,1,3]
        let choices = order.map { from.plus(bDirs[$0]) }.filter { !blocked($0) && $0.distance(pos)<from.distance(pos) }
        return choices.first ?? from
    }
    private func hit(_ i:Int, _ damage:Int) {
        enemies[i].life -= damage
        if enemies[i].life <= 0 {
            let e = enemies.remove(at:i)
            drops.insert(e.p); score += 40 + combo*3
            if e.kind == 3 { outcome = .won; score += hearts*30 }
        }
    }
    private func enemyBeat(_ beat:Int) {
        defer { plan(beat+1); stagger = false }
        if stagger { return }
        var struck = false
        for i in enemies.indices {
            let e = enemies[i]
            if e.aim == pos {
                if !struck && beat-hurtUntil >= 2 {
                    tones.sound(110,0.11,0.16,1); hearts = max(0,hearts-1); combo = 0; hurtUntil = beat; struck = true; flash = 17; result = "受击，留意地砖上的箭头"
                }
            } else if !enemies.contains(where: { $0.p == e.aim }) { enemies[i].p = e.aim }
        }
        if hearts == 0 { outcome = .lost }
    }
    func step(_ f:InputFrame) {
        guard outcome == .playing else { return }
        let beat = (clock+period/2)/period, offset = abs(clock-beat*period)
        if clock.isMultiple(of:period) { tones.sound(beat.isMultiple(of:4) ? 98 : 147,0.07,0.16,0) }
        let keys = f.pressed.union(f.held)
        if flash > 0 { flash -= 1 }; if pulse > 0 { pulse -= 1 }
        let move = bHeading(f), stab = keys.contains(.action), blast = f.pressed.contains(.alt)
        if move != nil || stab || blast {
            if offset <= 11 && acted != beat {
                acted = beat; combo += 1; pulse = 13
                tones.sound(offset < 5 ? 494 : 370,0.05,0.11,2)
                if blast && quake > 0 {
                    quake -= 1; tones.sound(73,0.18,0.18,3); stagger = true
                    for i in enemies.indices.reversed() where enemies[i].p.distance(pos) <= 2 { hit(i,2) }
                    result = "震拍 · 敌人停顿一拍"
                } else {
                    if let move { facing = move }
                    let next = pos.plus(bDirs[facing])
                    if let i = enemies.firstIndex(where:{ $0.p == next }) {
                        hit(i,combo >= 5 ? 2 : 1); result = "合拍打击"
                    } else if stab {
                        let far = next.plus(bDirs[facing])
                        if !blocked(next),let i = enemies.firstIndex(where:{ $0.p == far }) { hit(i,2); result = "长矛突刺" }
                    } else if !blocked(next) {
                        pos = next; result = offset < 5 ? "精准" : "合拍"
                        if drops.remove(pos) != nil { coins += 1; score += 20; if coins.isMultiple(of:2) { hearts = min(7,hearts+1); quake += 1 } }
                    }
                }
            } else if !f.pressed.isEmpty && offset > 11 { combo = 0; result = "偏拍 · 等脉冲靠近中心" }
        }
        if clock % period == 14 && outcome == .playing {
            if acted != beat { combo = 0 }
            enemyBeat(beat)
        }
        clock += 1
    }
    func draw(_ c:Canvas) {
        bBackdrop(c,"地下城节奏","霓虹墓穴 \(level)    •    \(bpm) BPM",0xea83ac)
        let cell = 55.0, ox = 66.0, oy = 77.0
        let beat = clock/period, phase = Double(clock%period)/Double(period)
        for row in 0..<7 { for col in 0..<9 {
            let p = BCell(col,row), x = ox+Double(col)*cell, y = oy+Double(row)*cell
            let dark = (row+col+beat).isMultiple(of:2)
            if walls.contains(p) {
                c.rect(x,y,53,53,0x35304b); c.rect(x+3,y+4,47,8,0x49425f)
                c.line(x+1,y+29,x+50,y+29,2,0x252338)
            } else {
                c.rect(x,y,53,53,dark ? 0x4a355b : 0x33445a)
                if phase < 0.18 { c.rect(x,y+48,51,3,0xb57aac,0.7) }
            }
            if drops.contains(p) { c.circle(x+27,y+27,6,0xffce68) }
        }}
        for e in enemies {
            let x = ox+cell*(Double(e.p.x)+0.48), y = oy+cell*(Double(e.p.y)+0.50)
            let tx = Double(e.aim.x-e.p.x), ty = Double(e.aim.y-e.p.y)
            let tint: UInt32 = [0x7ccb87,0xd6c9b4,0xa785dd,0xe87084][e.kind]
            if tx != 0 || ty != 0 {
                let endX = x+tx*39, endY = y+ty*39
                c.line(x,y,endX,endY,3,tint,0.75)
                for s in [-1.0,1.0] { c.line(endX,endY,endX-tx*6+ty*s*5,endY-ty*6+tx*s*5,2,tint) }
            }
            let lift = sin(phase*Double.pi*2)*2
            c.circle(x,y+lift,e.kind == 3 ? 18 : 13,tint)
            if e.kind == 2 {
                for sign in [-1.0,1.0] { c.line(x+sign*5,y+lift,x+sign*21,y-8+lift,6,tint) }
            }
            if e.kind == 3 { for j in 0..<3 { c.rect(x-13+Double(j)*10,y-23,6,10,0xffcf76) } }
            for s in [-1.0,1.0] { c.circle(x+s*5,y-3+lift,2,0x282333) }
            c.rect(x-13,y+19,Double(max(0,e.life))*3,2,tint)
        }
        let px = ox+cell*(Double(pos.x)+0.48), py = oy+cell*(Double(pos.y)+0.50)
        c.circle(px,py+4,15,flash>0 ? 0xff8681 : 0x53b8c1); c.circle(px,py-5,8,0xffd4ad)
        let v = bDirs[facing]; c.line(px,py+8,px+Double(v.x)*23,py+Double(v.y)*23,3,0xe3e3cb)
        bLabel(c,"鼓点 \(beat+1)",611,91,24); bLabel(c,"连击 × \(combo)",611,143,21,0xe995c1)
        bLabel(c,"生命 \(hearts) / 7     金币 \(coins)",611,195)
        bLabel(c,"震拍 \(quake) 次",611,234)
        bLabel(c,"箭头标记敌人的下一步",611,301,16,0xb9bccf)
        bLabel(c,"青泥左右跳，骨兵隔拍追",611,331,14,0xa3a5bd)
        bLabel(c,"蝠翼绕圈，鼓王两进一停",611,357,14,0xa3a5bd)
        bLabel(c,result,611,408,15,0xffc1cb)
        let gap = min(phase,1-phase)*430
        c.line(75,492,890,492,2,0x53475e)
        for s in [-1.0,1.0] { c.circle(480+s*gap,492,7,0xe991b6) }
        c.circle(480,492,pulse>0 ? 10 : 5,0xffe5bd)
        bEnd(c,outcome,outcome == .won ? "鼓王倒下，舞池恢复宁静" : "节拍仍在地下回响")
    }
}
