import Foundation
import OldGamesArcadeCore

final class RelicDeskGame: RelicSounds, ArcadeGame {
    private struct Pea {
        var cell, next: Int
        var progress: Double = 0
        var hp: Int
        let maxHP, goal: Int
        var frost = 0
        let speed: Double
    }
    private struct Tower { let ice: Bool; var heat = 0 }
    private struct Shot { let a,b: RPoint; let cold: Bool; var fade = 12 }
    private let cols = 17, rows = 10
    private let left = 220.0, top = 107.0, tile = 34.0
    let level: Int
    private var routes: [(start:Int,goal:Int)] { level == 1 ? [(68,84)] : [(68,84),(8,161)] }
    private var blockers: Set<Int> = []
    private var towers: [Int:Tower] = [:]
    private var fields: [Int:[Int]] = [:]
    private var peas: [Pea] = []
    private var shots: [Shot] = []
    private var ice = false
    private var money = 68
    private var hearts = 8
    private var sent = 0
    private var tick = 0
    private var notice = ""
    private var noticeTicks = 0
    var score = 0
    var outcome: Outcome = .playing
    var stateKey: String {
        let map = towers.keys.sorted().map { "\($0):\(towers[$0]?.ice == true ? 1 : 0)" }.joined(separator:",")
        return "\(map)/\(money)/\(hearts)/\(ice)/\(peas.map { $0.cell })"
    }
    init(_ level: Int) {
        self.level = level
        if level == 2 { blockers = [39,57,113,131] }
        if level == 3 { blockers = [22,39,56,109,126,143,79,96] }
        super.init()
        fields = makeFields(blockers)
    }
    private var budget: Int { 18 + 3*level }
    private func point(_ cell: Int) -> RPoint {
        RPoint(left+tile*(Double(cell%cols)+0.5),top+tile*(Double(cell/cols)+0.5))
    }
    private func position(_ pea: Pea) -> RPoint {
        let a = point(pea.cell), b = point(pea.next)
        return RPoint(a.x+(b.x-a.x)*pea.progress,a.y+(b.y-a.y)*pea.progress)
    }
    private func neighbours(_ v: Int) -> [Int] {
        var result: [Int] = []
        if v%cols+1<cols { result.append(v+1) }
        if v/cols+1<rows { result.append(v+cols) }
        if v%cols>0 { result.append(v-1) }
        if v/cols>0 { result.append(v-cols) }
        return result
    }
    private func makeFields(_ walls: Set<Int>) -> [Int:[Int]] {
        var result: [Int:[Int]] = [:]
        for route in routes {
            var cost = Array(repeating:999,count:cols*rows)
            var queue = [route.goal], head = 0
            cost[route.goal] = 0
            while head < queue.count {
                let v = queue[head]; head += 1
                for n in neighbours(v) where cost[n] == 999 && !walls.contains(n) {
                    cost[n] = cost[v]+1; queue.append(n)
                }
            }
            result[route.goal] = cost
        }
        return result
    }
    private func report(_ s: String) { notice = s; noticeTicks = 150 }
    private func edit(_ input: InputFrame) {
        let demolish = input.pressed.contains(.secondary) || (input.pressed.contains(.action) && input.held.union(input.pressed).contains(.alt))
        if input.pressed.contains(.alt) && !demolish { ice.toggle() }
        guard input.pressed.contains(.click) || demolish else { return }
        let x = (input.x-left)/tile, y = (input.y-top)/tile
        guard x >= 0, x < Double(cols), y >= 0, y < Double(rows) else { return }
        let cell = Int(y)*cols+Int(x)
        if demolish, let old = towers.removeValue(forKey:cell) {
            money += old.ice ? 10 : 7
            fields = makeFields(blockers.union(towers.keys)); return
        }
        guard input.pressed.contains(.click) else { return }
        let cost = ice ? 16 : 11
        guard money >= cost else { report("零钱不足"); return }
        guard !routes.contains(where: { $0.start == cell || $0.goal == cell }),
              !blockers.contains(cell), towers[cell] == nil,
              !peas.contains(where:{ $0.cell == cell || $0.next == cell }) else { report("此格已被占用"); return }
        let candidate = makeFields(blockers.union(towers.keys).union([cell]))
        guard routes.allSatisfy({ (candidate[$0.goal]?[$0.start] ?? 999)<999 }),
              peas.allSatisfy({ (candidate[$0.goal]?[$0.next] ?? 999)<999 }) else { report("需要保留出口"); return }
        towers[cell] = Tower(ice:ice); money -= cost; fields = candidate; sound(ice ? 578 : 342,0.07,0.12,0)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        edit(input); tick += 1; noticeTicks = max(0,noticeTicks-1)
        if sent<budget && tick >= 1+sent*(115-4*level)+(sent/7)*350 {
            let r = routes[sent%routes.count], hp = 8+level+3*(sent/7)
            peas.append(Pea(cell:r.start,next:r.start,hp:hp,maxHP:hp,goal:r.goal,speed:sent%5==4 ? 0.043 : 0.03))
            sent += 1
        }
        for i in peas.indices {
            var p = peas[i]
            if p.cell == p.next, let field = fields[p.goal] {
                p.next = neighbours(p.cell).first(where:{field[$0]<field[p.cell]}) ?? p.cell
            }
            p.progress += p.speed*(p.frost>0 ? 0.48 : 1)
            if p.progress>=1 { p.cell = p.next; p.progress = 0 }
            p.frost = max(0,p.frost-1); peas[i] = p
        }
        for cell in towers.keys.sorted() {
            guard var tower = towers[cell] else { continue }
            tower.heat = max(0,tower.heat-1)
            let base = point(cell)
            if tower.heat==0, let idx = peas.indices.first(where:{peas[$0].hp>0 && base.distance(position(peas[$0])) < (tower.ice ? 82 : 99)}) {
                peas[idx].hp -= tower.ice ? 2 : 3
                if tower.ice { peas[idx].frost = 170 }
                sound(tower.ice ? 654 : 178,0.045,0.07,2)
                shots.append(Shot(a:base,b:position(peas[idx]),cold:tower.ice))
                tower.heat = tower.ice ? 100 : 71
            }
            towers[cell] = tower
        }
        for i in peas.indices.reversed() {
            if peas[i].hp<=0 { peas.remove(at:i); money += 4; score += 80 }
            else if peas[i].cell==peas[i].goal { peas.remove(at:i); hearts -= 1 }
        }
        for i in shots.indices { shots[i].fade -= 1 }; shots.removeAll{$0.fade<=0}
        if hearts<=0 { outcome = .lost } else if sent==budget && peas.isEmpty { outcome = .won }
    }
    func draw(_ c: Canvas) {
        let ink: UInt32 = 0x343e53
        c.rect(0,0,960,540,0xc9a778)
        for i in 0..<15 { c.line(0,Double(i)*39,960,Double(i)*39-4,2,0x937749,0.38) }
        c.rect(18,15,925,515,0x896f4e); c.rect(14,10,925,515,0xf4efd9)
        for i in 0..<38 { let x = Double(i)*24+22; c.line(x,13,x,520,1,0x6598ae,0.25) }
        for i in 0..<21 { let y = Double(i)*24+22; c.line(16,y,937,y,1,0x6598ae,0.25) }
        c.line(178,12,178,520,2,0xec9995); c.line(184,12,184,520,1,0xec9995)
        c.text("DESKTOP",32,41,26,ink); c.text("TOWER",32,70,26,ink); c.text("DEFENSE",32,99,26,ink)
        c.text("零钱",34,173,15,ink); c.text("¢ \(money)",32,193,28,0x327062)
        c.text("剩余机会 \(hearts)",34,252,16,ink); c.text("入场 \(sent)/\(budget)",34,280,16,ink)
        c.rect(28,337,135,68,0xffe78a); c.text(ice ? "雪花炮  ¢16" : "连发炮  ¢11",38,347,17,ink)
        c.text("副键切换",39,375,14,ink)
        c.text("迷宫草图   No. \(level)",225,44,24,ink)
        c.text("出口须保持畅通",637,53,15,0x617578)
        for k in 0...cols { let x = left+Double(k)*tile; c.line(x,top,x,top+Double(rows)*tile,1,ink,0.47) }
        for k in 0...rows { let y = top+Double(k)*tile; c.line(left,y,left+Double(cols)*tile,y,1,ink,0.47) }
        for r in routes {
            if let f = fields[r.goal] {
                var cell = r.start
                for _ in 0..<(cols*rows) {
                    let p = point(cell); c.circle(p.x,p.y,2,0x62935c,0.67)
                    guard cell != r.goal, let next = neighbours(cell).first(where:{ f[$0]<f[cell] }) else { break }
                    cell = next
                }
            }
            let e = point(r.goal); c.circle(e.x,e.y,13,0x91ae7b,0.7)
        }
        for v in blockers {
            let p = point(v); c.rect(p.x-15,p.y-15,30,30,0x8c8e87)
            for j in 0..<3 { c.line(p.x-13,p.y+Double(j*8)-10,p.x+8,p.y+Double(j*8)-13,1,ink) }
        }
        for v in towers.keys.sorted() {
            guard let t = towers[v] else { continue }; let p = point(v)
            c.rect(p.x-14,p.y-13,28,27,ink); c.rect(p.x-11,p.y-10,22,21,t.ice ? 0xb4dbe1 : 0xe6b779)
            if t.ice {
                for a in 0..<3 { let theta = Double(a)*Double.pi/3
                    c.line(p.x-10*cos(theta),p.y-10*sin(theta),p.x+10*cos(theta),p.y+10*sin(theta),2,ink) }
            } else {
                c.circle(p.x,p.y,7,ink); c.line(p.x,p.y,p.x+11,p.y-9,5,ink)
            }
        }
        for (i,e) in peas.enumerated() {
            let p = position(e), col: UInt32 = e.frost>0 ? 0xa9d6df : 0xa7c957
            c.circle(p.x+1,p.y+2,11,ink); c.circle(p.x,p.y,10,col)
            c.circle(p.x-3,p.y-2,2,ink); c.circle(p.x+4,p.y-3,2,ink)
            let bounce = sin(Double(tick+i*26)*0.07)*2
            c.line(p.x-5,p.y+6,p.x-9,p.y+12+bounce,2,ink); c.line(p.x+4,p.y+6,p.x+8,p.y+12-bounce,2,ink)
        }
        for s in shots { c.line(s.a.x,s.a.y,s.b.x,s.b.y,2,s.cold ? 0x519fb6 : 0xc76e35,Double(s.fade)/12) }
        c.text(noticeTicks>0 ? notice : "点击方格建塔   /   右键拆除   /   绿色虚线是怪物的当前路线",221,476,17,ink)
    }
}
