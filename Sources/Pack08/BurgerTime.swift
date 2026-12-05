import Foundation
import OldGamesArcadeCore

let cartridge06 = Cartridge("pack08-06", "汉堡时间", "BurgerTime", "迷宫街机",
    "方向键跑动及爬梯。踩过食材的全部五段让它坠落；叠压下层、砸倒追兵。主键撒胡椒。",
    make: { GriddleTower($0) }, demo: { frame in
        InputFrame(held: frame < 108 ? [.right] : [], pressed: frame == 112 ? [.action] : [])
    })

private final class GriddleTower: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    private struct Layer {
        var left: Int, floor: Int, kind: Int
        var treads = 0, animation = 0
    }
    private struct Rival {
        var x: Int, floor: Int, type: Int
        var stun = 0
    }
    private let stage: Int
    private var layers: [Layer] = [], crew: [Rival] = [], shafts: [[Int]] = []
    private var x = 0, floor = 0, tick = 0, pace = 0, direction = 1
    private var pepper = 5, dust = 0, hp = 3, grace = 100, drops = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    var stateKey: String { "\(x):\(floor):\(layers.map { [$0.floor,$0.treads] }):\(crew.map { [$0.x,$0.floor,$0.stun > 0 ? 1 : 0] }):\(pepper):\(hp)" }
    init(_ n: Int) { stage = min(3,max(1,n)); reset() }
    private func reset() {
        notes.removeAll(keepingCapacity: true)
        floor = 0; x = 0; tick = 0; pace = 0; direction = 1; pepper = 5; dust = 0; hp = 3
        grace = 160; drops = 0; score = 0; outcome = .playing; layers = []
        let cols = stage == 1 ? [3,16] : [2,11,20]
        shafts = stage == 1 ? [[1,13,25],[5,15,24],[1,12,25]] :
            stage == 2 ? [[1,9,25],[1,15,23],[7,17,25]] : [[6,16,25],[1,10,20],[6,14,24]]
        for col in cols {
            for f in 0..<4 { layers.append(Layer(left:col,floor:f,kind:f)) }
        }
        crew = [Rival(x:25,floor:0,type:0),Rival(x:2,floor:3,type:1)]
        if stage >= 2 { crew.append(Rival(x:20,floor:2,type:2)) }
        if stage == 3 { crew.append(Rival(x:11,floor:1,type:0)) }
    }
    private func knock(_ i: Int) {
        crew[i].x = 25; crew[i].floor = 3; crew[i].stun = 210; score += 150
    }
    private func drop(_ i: Int) {
        guard layers.indices.contains(i), layers[i].floor < 4 else { return }
        let from = layers[i].floor, col = layers[i].left, dest = from+1
        if let j = layers.indices.first(where: { $0 != i && layers[$0].left == col && layers[$0].floor == dest && dest < 4 }) { drop(j) }
        for r in crew.indices where (crew[r].floor == from || crew[r].floor == dest) &&
            (col...col+4).contains(crew[r].x) && crew[r].stun < 180 { knock(r) }
        layers[i].floor = dest; layers[i].treads = 0; layers[i].animation = 22
        tone(330-Double(dest)*48,0.12,1); drops += 1; score += dest == 4 ? 120 : 30
        if drops%8 == 0 { pepper = min(8,pepper+1) }
    }
    private func chase(_ i: Int) {
        let r = crew[i]
        if r.floor == floor {
            if r.x != x { crew[i].x += r.x < x ? 1 : -1 }; return
        }
        let row = r.floor < floor ? r.floor : r.floor-1
        guard shafts.indices.contains(row) else { return }
        let target = x+(r.type == 2 ? direction*3 : 0)
        guard let shaft = shafts[row].min(by: { abs($0-r.x) + abs($0-target) < abs($1-r.x) + abs($1-target) }) else { return }
        if r.x == shaft { crew[i].floor += r.floor < floor ? 1 : -1 }
        else { crew[i].x += r.x < shaft ? 1 : -1 }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick += 1; grace = max(0,grace-1); pace = max(0,pace-1); dust = max(0,dust-1)
        for i in layers.indices { layers[i].animation = max(0,layers[i].animation-1) }
        for i in crew.indices { crew[i].stun = max(0,crew[i].stun-1) }
        let keys = input.held.union(input.pressed)
        if pace == 0 {
            if keys.contains(.up) && floor > 0 && shafts[floor-1].contains(x) { floor -= 1; pace = 29 }
            else if keys.contains(.down) && floor < 3 && shafts[floor].contains(x) { floor += 1; pace = 29 }
            else if keys.contains(.right) { direction = 1; x = min(26,x+1); pace = 11 }
            else if keys.contains(.left) { direction = -1; x = max(0,x-1); pace = 11 }
        }
        if input.pressed.contains(.action) && pepper > 0 && dust == 0 {
            pepper -= 1; dust = 37; tone(1170,0.09,2)
            for i in crew.indices where crew[i].floor == floor &&
                (-1...5).contains((crew[i].x-x)*direction) { crew[i].stun = 285 }
        }
        for i in layers.indices {
            let k = x-layers[i].left
            if layers[i].floor == floor && (0..<5).contains(k) {
                layers[i].treads |= 1 << k
                if layers[i].treads == 31 { drop(i) }
            }
        }
        if layers.allSatisfy({ $0.floor == 4 }) { outcome = .won; tone(878,0.32,1); score += hp*250; return }
        for i in crew.indices where crew[i].stun == 0 {
            if tick % (32-stage*3+crew[i].type*3) == 0 { chase(i) }
        }
        if grace == 0 && crew.contains(where: { $0.floor == floor && $0.x == x && $0.stun == 0 }) {
            hp -= 1; tone(hp == 0 ? 80 : 169,0.22,2)
            if hp == 0 { outcome = .lost }
            else { x = 0; floor = 0; grace = 200; pepper = max(pepper,2) }
        }
    }
    func draw(_ c: Canvas) {
        func px(_ col: Int) -> Double { 97+Double(col)*29 }
        func py(_ floor: Int) -> Double { 129+Double(floor)*82 }
        c.rect(0,0,960,540,0x18252b); c.rect(62,66,836,418,0x25363a)
        for n in 0...12 { c.rect(66+Double(n)*64,68,2,411,0x334346) }
        for n in 0...8 { c.rect(66,68+Double(n)*51,827,2,0x334346) }
        for f in 0..<4 {
            let y = py(f)
            c.rect(78,y+9,800,5,0x83a7a2); c.rect(78,y+14,800,3,0x12292e)
            for j in 0..<13 { c.circle(px(j*2),y+11,1.6,0xd2d9c7) }
            if f < 3 { for lx in shafts[f] {
                let xx = px(lx)
                c.rect(xx-8,y+10,3,81,0xd38254); c.rect(xx+5,y+10,3,81,0xd38254)
                for r in 0..<7 { c.rect(xx-7,y+15+Double(r*11),14,2,0xffb76e) }
            }}
        }
        let cols = Set(layers.map(\.left))
        for col in cols {
            c.rect(px(col)-14,py(4)+9,145,6,0xb9d5c8)
            c.rect(px(col)-5,py(4)+15,127,3,0x6d9e9c)
        }
        for a in layers.sorted(by: { $0.kind > $1.kind }) {
            let t = Double(a.animation)/22
            let yy = py(a.floor) - 82*t - (a.floor == 4 ? Double((3-a.kind)*8) : 0)
            let col: UInt32 = [0xe9a746,0x68b646,0x83483c,0xd38b44][a.kind]
            for part in 0..<5 {
                let xx = px(a.left+part)-14, dy = (a.treads & (1 << part)) == 0 ? 0.0 : 5.0
                let dome = a.kind == 0 ? Double(2-abs(2-part))*2 : 0
                c.rect(xx,yy+dy-5-dome,29,9+dome,col)
                c.rect(xx,yy+dy+4,29,3,a.kind == 1 ? 0x397943 : 0x75443a)
                if a.kind == 0 { c.line(xx+8,yy-3-dome+dy,xx+11,yy-5-dome+dy,2,0xffdead) }
                if a.kind == 1 { c.circle(xx+15,yy+3+dy,5,0x83c453) }
                if a.kind == 2 { c.rect(xx+10,yy-2+dy,10,2,0xba6d4c) }
            }
        }
        for r in crew {
            let xx = px(r.x), yy = py(r.floor)-12
            let color: UInt32 = r.type == 0 ? 0xcf6551 : r.type == 1 ? 0xf4e7bb : 0x6eae65
            c.circle(xx,yy-6,9,color); c.rect(xx-9,yy-6,18,16,color); c.circle(xx,yy+9,9,color)
            if r.type == 1 { c.circle(xx,yy+3,6,0xedb437) }
            c.circle(xx-4,yy-5,2,0x34353b); c.circle(xx+4,yy-5,2,0x34353b)
            if r.stun > 0 { c.text("✦",xx-7,yy-29,14,0xffcd6b) }
        }
        let xx = px(x), yy = py(floor)-12
        if grace == 0 || tick/10%2 == 0 {
            c.circle(xx,yy-2,8,0xf2be8a); c.rect(xx-8,yy+4,16,13,0xefeee2)
            c.rect(xx-8,yy+6,16,3,0xbd4037); c.rect(xx-9,yy-12,18,6,0xefeee2)
            for k in -1...1 { c.circle(xx+Double(k*6),yy-14,5,0xf9f7e5) }
        }
        if dust > 0 { for k in 0..<22 { c.circle(xx+Double(direction*(8+k*4)),yy+Double((k*11)%21-10),2,0xffd68a) } }
        c.text("汉堡时间  /  BURGERTIME",72,18,24,0xffc473)
        c.text("KITCHEN  \(stage)     PEPPER  \(pepper)     LIFE  \(hp)     \(score)",479,24,16,0xe3eadc)
        c.text(outcome == .playing ? "踩齐五段食材使其落下  ·  连锁掉落可压制追兵  ·  主键喷胡椒" : (outcome == .won ? "出餐完毕！  R 再开一班" : "打烊了  ·  R 重开"),78,500,16,0xe0e4cf)
    }
}
