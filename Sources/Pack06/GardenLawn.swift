import Foundation
import OldGamesArcadeCore

final class LawnSiege: ArcadeGame, ArcadeAudioSource {
    private var tones = GardenNotes()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Plant {
        var species: Int
        var hp: Int
        var clock: Int
    }
    private struct Walker {
        var x: Double
        var row: Int
        var hp: Int
        var armor: Int
        var bite: Int = 0
        var pace: Double
    }
    private struct Pea { var x: Double; var row: Int }
    private struct Sun { var x: Double; var y: Double; var stop: Double; var life: Int }
    private let level: Int
    private var plots = [Plant?](repeating: nil, count: 40)
    private var mowers = [Bool](repeating: true, count: 5)
    private var sweep = [Double](repeating: -100, count: 5)
    private var walkers: [Walker] = [], peas: [Pea] = []
    private var suns = [Sun(x: 907, y: 81, stop: 150, life: 1500)]
    private let costs = [50, 75, 50]
    private var credits = 200, seed = 1, row = 2, column = 0
    private var tick = 0, spawned = 0, next = 365
    private var target: Int { 10 + 4 * level }
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ level: Int) {
        self.level = min(3, max(1, level))
        plots[0] = Plant(species:0,hp:5,clock:640)
        plots[27] = Plant(species:2,hp:18,clock:0)
        walkers = [Walker(x:890,row:2,hp:4,armor:0,pace:0.21)]
        spawned = 1
    }
    var stateKey: String {
        let board = plots.map { p in p.map { "\($0.species).\($0.hp)" } ?? "-" }.joined(separator: ",")
        return "\(credits)|\(board)|\(mowers)|\(spawned)|\(walkers.map { "\($0.row)@\((Int($0.x)))/\($0.hp)" })|\(score)"
    }
    private func y(_ r: Int) -> Double { 158 + Double(r) * 74 }
    private func x(_ col: Int) -> Double { 164 + Double(col) * 94 }
    private func blocked(_ r: Int, _ col: Int) -> Bool {
        (level >= 2 && col == 4 && (r == 1 || r == 3)) || (level == 3 && col == 3 && r == 2)
    }
    private func plant() {
        let index = row * 8 + column
        guard !blocked(row,column), plots[index] == nil, credits >= costs[seed] else { return }
        credits -= costs[seed]; tones.add(295+Double(seed)*35,0.075,1)
        plots[index] = Plant(species: seed, hp: seed == 2 ? 18 : 5, clock: seed == 0 ? 490 : 0)
    }
    private func takeSun(_ i: Int) { suns.remove(at:i); credits += 25; score += 5; tones.add(912,0.11,0) }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if input.pressed.contains(.alt) { seed = (seed + 1) % 3 }
        if input.pressed.contains(.left) { column = max(0,column-1) }
        if input.pressed.contains(.right) { column = min(7,column+1) }
        if input.pressed.contains(.up) { row = max(0,row-1) }
        if input.pressed.contains(.down) { row = min(4,row+1) }
        if input.pressed.contains(.click), input.x.isFinite, input.y.isFinite {
            if let i = suns.firstIndex(where:{ hypot(input.x-$0.x,input.y-$0.y)<26 }) { takeSun(i) }
            else if input.y >= 60 && input.y < 112 && input.x >= 194 && input.x < 566 {
                seed = Int((input.x-194)/124)
            } else if input.x >= 117 && input.x < 869 && input.y >= 121 && input.y < 491 {
                row = Int((input.y-121)/74); column = Int((input.x-117)/94); plant()
            }
        }
        if input.pressed.contains(.action) {
            if suns.isEmpty { plant() } else { takeSun(0) }
        }
        if tick % (level == 3 ? 740 : 530) == 0 {
            suns.append(Sun(x: 180 + Double((tick/53*19)%650), y: 100, stop: 146 + Double(tick%250), life: 1560))
        }
        for i in suns.indices { suns[i].life -= 1; suns[i].y = min(suns[i].stop, suns[i].y+0.32) }
        suns.removeAll { $0.life <= 0 }
        if tick >= next && spawned < target {
            let armored = spawned >= 4 && spawned % (level == 3 ? 2 : 3) == 0
            let lane: Int
            if level == 1 { lane = (spawned * 3 + 2) % 5 }
            else if level == 2 { lane = (spawned / 2 * 2 + 1) % 5 }
            else { lane = (spawned + spawned / 3 + 2) % 5 }
            walkers.append(Walker(x: 938, row: lane, hp: armored ? 9 : 4, armor: armored ? 1 : 0,
                                  pace: 0.18 + Double(spawned%3)*0.022 + Double(level)*0.016))
            spawned += 1
            next += max(220, 545 - level*53 - spawned*8)
        }
        for i in plots.indices {
            guard var p = plots[i] else { continue }
            let r = i/8, col = i%8
            p.clock = max(0,p.clock-1)
            if p.species == 0 && p.clock == 0 {
                suns.append(Sun(x:x(col)+8,y:y(r)-20,stop:y(r)+14,life:1400)); p.clock = 1100
            } else if p.species == 1 && p.clock == 0 && walkers.contains(where:{ $0.row == r && $0.x >= x(col)-4 }) {
                peas.append(Pea(x:x(col)+21,row:r)); p.clock = 135; tones.add(175,0.045,2)
            }
            plots[i] = p
        }
        for i in peas.indices.reversed() {
            peas[i].x += 2.55
            if let h = walkers.indices.filter({ walkers[$0].row == peas[i].row && abs(walkers[$0].x-peas[i].x) < 15 }).min(by:{ walkers[$0].x < walkers[$1].x }) {
                walkers[h].hp -= 1; peas.remove(at:i)
            } else if peas[i].x > 966 { peas.remove(at:i) }
        }
        for i in walkers.indices.reversed() {
            var z = walkers[i]
            if z.hp <= 0 || (sweep[z.row] >= z.x-16 && sweep[z.row] < z.x+48) {
                walkers.remove(at:i); score += 80; continue
            }
            let blocker = (0..<8).reversed().first { col in
                let gap = z.x-x(col)
                return gap >= -7 && gap <= 31 && plots[z.row*8+col] != nil
            }
            if let col = blocker {
                z.bite += 1
                if z.bite >= 67 {
                    let idx = z.row*8+col
                    if var p = plots[idx] { p.hp -= 1; plots[idx] = p.hp <= 0 ? nil : p }
                    z.bite = 0
                }
            } else { z.x -= z.pace; z.bite = 0 }
            if z.x < 98 && mowers[z.row] { mowers[z.row] = false; sweep[z.row] = 95 }
            if z.x < 42 { outcome = .lost }
            walkers[i] = z
        }
        for i in sweep.indices where sweep[i] >= 0 { sweep[i] += 4.5 }
        if spawned == target && walkers.isEmpty && outcome == .playing { outcome = .won }
    }
    private func sprite(_ c: Canvas,_ kind: Int,_ x: Double,_ y: Double) {
        if kind == 2 {
            c.circle(x,y,21,0x6f482c); c.circle(x-1,y-2,19,0xc7934f)
            c.line(x-12,y-12,x-8,y-5,2,0x9a693d); c.line(x-8,y-5,x-12,y+2,2,0x9a693d)
            c.circle(x-3,y-4,3,0xfff0c9); c.circle(x+8,y-5,3,0xfff0c9)
            c.circle(x-2,y-4,1.7,0x322722); c.circle(x+9,y-5,1.7,0x322722)
            c.line(x-2,y+7,x+5,y+6,2,0x72492f); return
        }
        c.line(x,y+17,x,y-3,6,0x27623b)
        c.line(x,y+12,x-12,y+5,7,0x3d913d); c.line(x+1,y+14,x+10,y+6,6,0x549c44)
        if kind == 0 {
            for k in 0..<10 {
                let a = Double(k)*Double.pi/5
                c.circle(x+cos(a)*12,y-8+sin(a)*12,6.5,0xf8bd3f)
            }
            c.circle(x,y-8,11,0x975528); c.circle(x-3,y-11,1.7,0x382c22); c.circle(x+4,y-11,1.7,0x382c22)
            c.line(x-2,y-4,x+3,y-3,1.5,0xffc994)
        } else {
            c.circle(x-1,y-8,13,0x377d34); c.circle(x-2,y-10,11,0x82ca4e)
            c.line(x+3,y-9,x+15,y-9,10,0x7ac64d); c.circle(x+15,y-9,6,0x327b37)
            c.circle(x+16,y-9,3,0x1c4733); c.circle(x,y-14,2,0x192e24)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x3e5939)
        c.rect(0,115,960,380,0x79954e)
        for r in 0..<5 {
            c.rect(0,y(r)-36,100,70,0xb79068)
            c.line(56,y(r)-20,56,y(r)+20,18,0x7c5840)
            for col in 0..<8 {
                let xx = x(col), yy = y(r)
                c.rect(xx-46,yy-36,92,72,(r+col)%2 == 0 ? 0x85aa53 : 0x759d4a)
                for k in 0..<3 {
                    let a = xx-32+Double(k*29)
                    c.line(a,yy+25,a-3,yy+20,1.5,0x668c42)
                }
                if blocked(r,col) {
                    c.circle(xx,yy-4,17,0x88948b); c.rect(xx-17,yy-4,34,25,0x88948b)
                    c.line(xx-7,yy,xx+7,yy,2,0x52695e)
                }
                if let p = plots[r*8+col] { sprite(c,p.species,xx,yy) }
            }
            let mx = mowers[r] ? 83 : sweep[r]
            if mx >= 0 && mx <= 970 {
                c.line(mx-9,y(r)-9,mx-19,y(r)-21,3,0xe8dfc0)
                c.rect(mx-14,y(r)-4,29,12,0xb64937)
                c.circle(mx-8,y(r)+9,5,0x322f2b); c.circle(mx+10,y(r)+9,5,0x322f2b)
            }
        }
        let cx = x(column), cy = y(row)
        c.line(cx-41,cy-30,cx-27,cy-30,3,0xfff6a4); c.line(cx-41,cy-30,cx-41,cy-17,3,0xfff6a4)
        for z in walkers {
            let yy = y(z.row), xx = z.x, wobble = sin(Double(tick)/19+xx/55)*3
            c.line(xx-4,yy+8,xx-9+wobble,yy+23,6,0x3d4552)
            c.line(xx+4,yy+8,xx+8-wobble,yy+23,6,0x49545b)
            c.rect(xx-9,yy-11,20,24,0x785240); c.line(xx-6,yy-7,xx-21,yy-3+wobble,5,0x9ca889)
            c.circle(xx-4,yy-17,12,0x9ca88c); c.circle(xx-10,yy-20,4,0xf7eedb)
            c.circle(xx-12,yy-20,1.8,0x263329); c.rect(xx-16,yy-13,9,3,0x62524b)
            if z.armor == 1 && z.hp > 4 {
                c.line(xx-9,yy-29,xx+3,yy-44,7,0xe37d2f); c.rect(xx-17,yy-31,26,5,0xf49c43)
            }
        }
        for p in peas { c.circle(p.x,y(p.row)-9,5,0x376e31); c.circle(p.x-1,y(p.row)-10,3,0xb6ec64) }
        gardenHUD(c,"草坪保卫战 · 第 \(level) 庭院","阳光 \(credits)     入侵 \(spawned)/\(target)     得分 \(score)",0xeabf52)
        for s in 0..<3 {
            let xx = Double(194+124*s)
            c.rect(xx,62,118,48,s == seed ? 0xffdc83 : 0xd8bf8d)
            sprite(c,s,xx+23,88)
            c.text(["向日葵","豌豆射手","坚果墙"][s],xx+45,64,13,0x463e30)
            c.text("\(costs[s]) 阳光",xx+45,86,12,0x5f5036)
        }
        for sun in suns {
            for k in 0..<8 {
                let a = Double(k)*Double.pi/4
                c.line(sun.x+cos(a)*13,sun.y+sin(a)*13,sun.x+cos(a)*19,sun.y+sin(a)*19,3,0xffdd68)
            }
            c.circle(sun.x,sun.y,12,0xffc13a); c.circle(sun.x-3,sun.y-3,4,0xffea8d)
        }
        c.text("点太阳收集阳光  ·  选种子袋，再点草地  ·  每行只有一辆除草机", 26,504,15,0xf4ecca)
        gardenBanner(c,outcome,"庭院守住了！","僵尸闯进了房子")
    }
}
