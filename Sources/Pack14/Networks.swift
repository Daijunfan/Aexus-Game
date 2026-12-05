import Foundation
import CoreGraphics
import OldGamesArcadeCore

private func nwClick(_ x: Double, _ y: Double) -> InputFrame {
    InputFrame(pressed: [.click], x: x, y: y)
}

enum NetworkGames {
    static let all: [Cartridge] = [
        Cartridge("pack14-05", "停车场", "Rush Hour", "方块拼图", "点选车辆，用方向键沿车轴移动；也可点同一直线上的空格。带白条的红车从右侧驶出。", make: { ParkingLot($0) }, demo: { frame in
            switch frame {
            case 3: return nwClick(365, 205)
            case 25: return InputFrame(pressed: [.up])
            case 51: return nwClick(238, 270)
            case 65, 87: return InputFrame(pressed: [.right])
            default: return InputFrame()
            }
        }),
        Cartridge("pack14-06", "七巧板", "Tangram", "方块拼图", "点右侧选板，以白点为锚在格点上拼合剪影。主键旋转45°，副键翻面。点击已放板块可以取回。", make: { Silhouette($0) }, demo: { frame in
            if frame == 5 { return nwClick(686, 155) }
            if frame == 24 { return nwClick(143, 124) }
            return InputFrame()
        }),
        Cartridge("pack14-07", "管道工", "Pipe Mania", "方块拼图", "取施工队列头部的管件，主键旋转，点空地铺设。让入口的水不断流至出口；副键提前开阀。", make: { Waterworks($0) }, demo: { frame in
            if frame == 4 { return nwClick(189, 258) }
            if [12,18,24].contains(frame) { return InputFrame(pressed: [.action]) }
            if frame == 28 { return nwClick(259, 258) }
            if frame == 36 { return InputFrame(pressed: [.action]) }
            if frame == 47 { return nwClick(259, 199) }
            return InputFrame()
        }),
        Cartridge("pack14-08", "转接网络", "NetWalk", "方块拼图", "左键顺时针转接，右键逆时针。让发光电路从主机延伸到全部节点，并接好每个断口。", make: { Switchboard($0) }, demo: { frame in
            if frame == 3 { return nwClick(179, 159) }
            return InputFrame()
        })
    ]
}

private func nwTitle(_ c: Canvas, _ title: String, _ sub: String, _ color: UInt32, _ level: Int) {
    c.text(title, 53, 22, 30, color)
    c.text(sub, 55, 61, 14, color)
    c.text("挑战 0\(level)", 812, 32, 18, color)
}

private struct PuzzleConcession {
    private var confirming = false

    mutating func handle(_ input: InputFrame, outcome: inout Outcome) -> Bool {
        guard outcome == .playing else { return false }
        let clicked = input.pressed.contains(.click)
        if confirming {
            let row = (282..<330).contains(input.y)
            if input.pressed.contains(.action) || (clicked && row && (484..<662).contains(input.x)) {
                confirming = false
                outcome = .lost
            } else if input.pressed.contains(.alt) || (clicked && row && (298..<476).contains(input.x)) {
                confirming = false
            }
            return true
        }
        if clicked && (638..<900).contains(input.x) && (483..<522).contains(input.y) {
            confirming = true
            return true
        }
        return false
    }

    func draw(_ c: Canvas) {
        c.rect(638,483,262,39,0x344555)
        c.text("结束挑战并认负…",655,491,16,0xf7e4c3)
        guard confirming else { return }
        c.rect(0,0,960,540,0x12191e,0.72)
        c.rect(270,183,420,171,0x253641)
        c.text("确认认负？",304,204,26,0xffdfab)
        c.text("认负将结束本局并记为失败。",304,246,17,0xf3e9d6)
        c.rect(298,282,178,48,0x3d655c)
        c.rect(484,282,178,48,0x80463b)
        c.text("继续解谜（副键）",306,295,17,0xf7f3df)
        c.text("确认认负（主键）",492,295,17,0xf7f3df)
    }
}

private func nwEnd(_ c: Canvas, _ result: Outcome, lostTitle: String = "本局已认负") {
    guard result != .playing else { return }
    c.rect(242, 208, 476, 109, 0x101b24, 0.97)
    c.text(result == .won ? "完成挑战" : lostTitle, 410, 223, 28, 0xf7ecba)
    c.text("可重新开始或切换挑战", 378, 270, 18, 0xe8f2f4)
}

private protocol NetworkChimes: ArcadeAudioSource {
    var pendingTones: [ArcadeTone] { get set }
}
private extension NetworkChimes {
    func chime(_ frequency: Double, _ duration: Double, _ voice: Int) {
        if pendingTones.count < 8 { pendingTones.append(ArcadeTone(frequency, duration, 0.12, voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let batch = pendingTones
        pendingTones.removeAll(keepingCapacity: true)
        return batch
    }
}

private struct ParkCar {
    var x, y: Int
    let length: Int
    let vertical: Bool
    init(_ x: Int, _ y: Int, _ length: Int, _ vertical: Bool = false) {
        self.x = x; self.y = y; self.length = length; self.vertical = vertical
    }
    func occupies(_ col: Int, _ row: Int) -> Bool {
        vertical ? (col == x && row >= y && row < y + length) : (row == y && col >= x && col < x + length)
    }
}

private final class ParkingLot: ArcadeGame, NetworkChimes {
    var concession = PuzzleConcession()
    var pendingTones: [ArcadeTone] = []
    let level: Int
    var cars: [ParkCar] = []
    var selected = 0
    var moves = 0
    var outcome: Outcome = .playing
    let paint: [UInt32] = [0xf34d43,0xf1b750,0x53bb9b,0x7c91d0,0xd389a7,0x95b57f,0x65b6d1,0xc09270]
    init(_ n: Int) { level = min(3, max(1, n)); reset() }
    func reset() {
        selected = 0; moves = 0; outcome = .playing
        switch level {
        case 1: cars = [ParkCar(1,2,2),ParkCar(3,1,2,true),ParkCar(5,2,2,true),ParkCar(0,4,3),ParkCar(0,0,2)]
        case 2: cars = [ParkCar(0,2,2),ParkCar(3,1,3,true),ParkCar(2,4,2),ParkCar(5,1,2,true),ParkCar(0,0,3),ParkCar(0,5,2)]
        default: cars = [ParkCar(1,2,2),ParkCar(3,1,3,true),ParkCar(2,4,2),ParkCar(0,3,2,true),ParkCar(5,1,3,true),ParkCar(4,5,2),ParkCar(0,0,3)]
        }
    }
    var score: Int { outcome == .won ? max(20, 500 - moves * 5) : moves }
    var stateKey: String { cars.map { "\($0.x),\($0.y)" }.joined(separator: "|") + "/\(outcome.rawValue)" }
    func move(_ sign: Int) -> Bool {
        guard cars.indices.contains(selected) else { return false }
        let v = cars[selected]
        let x = v.x + (v.vertical ? 0 : sign)
        let y = v.y + (v.vertical ? sign : 0)
        let toeX = x + (v.vertical || sign < 0 ? 0 : v.length - 1)
        let toeY = y + (!v.vertical || sign < 0 ? 0 : v.length - 1)
        guard (0..<6).contains(toeX), (0..<6).contains(toeY),
              !cars.indices.contains(where: { $0 != selected && cars[$0].occupies(toeX, toeY) }) else { return false }
        cars[selected].x = x; cars[selected].y = y; moves += 1
        if selected == 0 && x == 4 { outcome = .won; chime(660, 0.14, 1) }
        else { chime(v.vertical ? 148 : 185, 0.04, 2) }
        return true
    }
    func step(_ input: InputFrame) {
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if concession.handle(input, outcome: &outcome) {
            if outcome == .lost { chime(128, 0.16, 1) }
            return
        }
        if input.pressed.contains(.click), input.x >= 143, input.x < 527, input.y >= 110, input.y < 494 {
            let x = Int((input.x-143)/64), y = Int((input.y-110)/64)
            if let i = cars.firstIndex(where: { $0.occupies(x,y) }) { selected = i }
            else {
                let v = cars[selected]
                if (v.vertical && v.x == x) || (!v.vertical && v.y == y) {
                    let gap = v.vertical ? y - v.y : x - v.x
                    let steps = gap > 0 ? gap - v.length + 1 : -gap
                    for _ in 0..<max(0, steps) { if !move(gap > 0 ? 1 : -1) || outcome != .playing { break } }
                }
            }
        }
        if input.pressed.contains(.action) { selected = (selected + 1) % cars.count }
        let v = cars[selected].vertical
        if input.pressed.contains(v ? .up : .left) { _ = move(-1) }
        else if input.pressed.contains(v ? .down : .right) { _ = move(1) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x243544)
        nwTitle(c, "停车场", "RUSH HOUR   /   都市停车调度", 0xf9ddb1, level)
        c.rect(135,102,400,400,0xc2c3b0)
        c.rect(143,110,384,384,0x394a52)
        for i in 1..<6 {
            let p = Double(i)*64
            c.line(143+p,110,143+p,494,1,0x687981); c.line(143,110+p,527,110+p,1,0x687981)
        }
        c.rect(527,238,42,64,0x394a52)
        c.text("›",537,234,43,0xffdb7e)
        for (i,v) in cars.enumerated() {
            let x = 147 + Double(v.x)*64, y = 114 + Double(v.y)*64
            let w = v.vertical ? 56.0 : Double(v.length * 64 - 8)
            let h = v.vertical ? Double(v.length * 64 - 8) : 56.0
            if i == selected { c.rect(x-3,y-3,w+6,h+6,0xffe89b) }
            c.rect(x,y,w,h,0x18252e); c.rect(x+2,y+2,w-4,h-6,paint[i % paint.count])
            if v.vertical {
                c.rect(x+7,y+11,w-14,17,0x263d4a); c.rect(x+7,y+h-26,w-14,11,0x304653)
                c.rect(x+4,y+4,10,4,0xfde9ad); c.rect(x+w-14,y+4,10,4,0xfde9ad)
            } else {
                c.rect(x+w-28,y+6,15,h-12,0x263d4a); c.rect(x+9,y+6,11,h-12,0x304653)
                c.rect(x+w-5,y+4,3,9,0xfde9ad); c.rect(x+w-5,y+h-13,3,9,0xfde9ad)
                if i == 0 { c.rect(x+28,y+24,w-61,6,0xffedca) }
            }
        }
        c.text("出口  →",631,172,30,0xffcf75); c.text("请让红色轿车驶出。",631,223,20,0xf2efe3)
        c.text("挪车步数   \(moves)",631,284,19,0xaac6d1)
        c.text("点击选车 · 方向键挪车",631,409,16,0xcbd8de)
        c.text("主键循环选择车辆",631,440,16,0xcbd8de)
        if outcome == .playing { concession.draw(c) }
        nwEnd(c,outcome)
    }
}

private struct TP {
    var x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}
private func tsigned(_ p: [TP]) -> Double {
    guard let last = p.last else { return 0 }
    var prev = last, sum = 0.0
    for q in p { sum += prev.x*q.y - prev.y*q.x; prev = q }
    return sum / 2
}
// Clip the moving convex polygon against a convex tile of the silhouette.
private func tIntersection(_ polygon: [TP], _ clip: [TP]) -> Double {
    var output = polygon
    let winding = tsigned(clip) > 0 ? 1.0 : -1.0
    for i in clip.indices {
        guard var p = output.last else { return 0 }
        let a = clip[i], b = clip[(i+1) % clip.count]
        func side(_ v: TP) -> Double { winding*((b.x-a.x)*(v.y-a.y) - (b.y-a.y)*(v.x-a.x)) }
        var intersections: [TP] = []
        for q in output {
            let sp = side(p), sq = side(q)
            if (sp >= 0) != (sq >= 0) {
                let f = sp / (sp - sq)
                intersections.append(TP(p.x + (q.x-p.x)*f, p.y + (q.y-p.y)*f))
            }
            if sq >= 0 { intersections.append(q) }
            p = q
        }
        output = intersections
    }
    return abs(tsigned(output))
}
private func tDraw(_ c: Canvas, _ p: [TP], _ x: Double, _ y: Double, _ scale: Double, _ ink: UInt32, _ alpha: Double = 1) {
    guard let start = p.first else { return }
    let g = c.context
    g.beginPath(); g.move(to: CGPoint(x:x+start.x*scale,y:y+start.y*scale))
    for pt in p.dropFirst() { g.addLine(to: CGPoint(x:x+pt.x*scale,y:y+pt.y*scale)) }
    g.closePath(); g.setFillColor(c.color(ink,alpha)); g.fillPath()
}
private struct TPose {
    var turn = 0
    var mirror = false
    var anchor: TP?
}
private final class Silhouette: ArcadeGame, NetworkChimes {
    var concession = PuzzleConcession()
    var pendingTones: [ArcadeTone] = []
    let level: Int
    let original = [
        [TP(0,0),TP(4,0),TP(2,2)], [TP(0,0),TP(2,2),TP(0,4)],
        [TP(4,2),TP(4,4),TP(2,4)], [TP(3,1),TP(4,0),TP(4,2)],
        [TP(2,2),TP(3,1),TP(4,2),TP(3,3)], [TP(2,2),TP(3,3),TP(1,3)],
        [TP(1,3),TP(3,3),TP(2,4),TP(0,4)]
    ]
    let colors: [UInt32] = [0xd3614f,0xca994f,0x528c8c,0x6878a5,0x82a46a,0xb37489,0x9381ad]
    var target: [[TP]] = []
    var pose = Array(repeating: TPose(), count: 7)
    var chosen: Int?
    var cursor = TP(0,0)
    var warning = false
    var outcome: Outcome = .playing
    let bx = 143.0, by = 124.0, grid = 56.0
    init(_ n: Int) {
        level = min(3,max(1,n)); target = original
        if level >= 2 { target[0] = [TP(0,4),TP(4,4),TP(2,6)] }
        if level == 3 { target[1] = [TP(4,0),TP(6,2),TP(4,4)] }
        reset()
    }
    func reset() {
        pose = Array(repeating: TPose(), count: 7)
        for i in pose.indices { pose[i].turn = (i*3) % 8; pose[i].mirror = i == 6 }
        chosen = nil; warning = false; outcome = .playing
    }
    var score: Int { pose.filter { $0.anchor != nil }.count * 100 }
    var stateKey: String {
        pose.map { p in
            let s = p.anchor.map { "\(Int($0.x)),\(Int($0.y))" } ?? "-"
            return "\(s)/\(p.turn)/\(p.mirror)"
        }.joined(separator: "|")
    }
    func polygon(_ i: Int, _ point: TP) -> [TP] {
        guard let anchor = original[i].first else { return [] }
        let angle = Double(pose[i].turn) * Double.pi / 4
        return original[i].map {
            let x = ($0.x-anchor.x) * (pose[i].mirror ? -1 : 1), y = $0.y-anchor.y
            return TP(point.x+x*cos(angle)-y*sin(angle),point.y+x*sin(angle)+y*cos(angle))
        }
    }
    func fits(_ i: Int, _ poly: [TP]) -> Bool {
        let covered = target.reduce(0.0) { $0 + tIntersection(poly,$1) }
        guard abs(covered - abs(tsigned(poly))) < 0.00001 else { return false }
        for j in pose.indices where j != i {
            if let a = pose[j].anchor, tIntersection(poly,polygon(j,a)) > 0.00001 { return false }
        }
        return true
    }
    func step(_ input: InputFrame) {
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if concession.handle(input, outcome: &outcome) {
            if outcome == .lost { chime(128, 0.16, 1) }
            return
        }
        if input.x.isFinite && input.y.isFinite {
            cursor = TP(min(8,max(-1,((input.x-bx)/grid).rounded())),min(7,max(-1,((input.y-by)/grid).rounded())))
        }
        if let i = chosen {
            if input.pressed.contains(.action) { pose[i].turn = (pose[i].turn+1) % 8; warning = false }
            if input.pressed.contains(.alt) || input.pressed.contains(.secondary) { pose[i].mirror.toggle(); warning = false }
        }
        guard input.pressed.contains(.click) else { return }
        if (624..<888).contains(input.x), (117..<385).contains(input.y) {
            let col = Int((input.x-624)/68), row = Int((input.y-117)/119)
            let i = row * 4 + col
            if pose.indices.contains(i) { chosen = i; pose[i].anchor = nil; warning = false }
            return
        }
        guard input.x < 595, input.y > 90, input.y < 495 else { return }
        if let i = chosen {
            let p = polygon(i,cursor)
            if fits(i,p) {
                pose[i].anchor = cursor; chosen = nil; warning = false
                chime(260 + Double(score/100)*36, 0.085, 1)
                if pose.allSatisfy({ $0.anchor != nil }) { outcome = .won; chime(810, 0.18, 1) }
            } else { warning = true }
        } else {
            let t = TP((input.x-bx)/grid,(input.y-by)/grid)
            let probe = [TP(t.x-0.021,t.y-0.02),TP(t.x+0.02,t.y-0.02),TP(t.x,t.y+0.024)]
            for i in pose.indices {
                if let a = pose[i].anchor, tIntersection(probe,polygon(i,a)) > 0.00005 { pose[i].anchor = nil; chosen = i; break }
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xf2e8d3)
        nwTitle(c,"七巧板","TANGRAM   /   木作拼形",0x393d39,level)
        c.rect(70,98,506,390,0xbaaa89); c.rect(74,102,498,382,0xdfcfac)
        for r in 0..<13 {
            let y = 107.0 + Double(r)*30
            c.line(77,y,569,y+6,1,0xc0ac88,0.4)
        }
        for p in target { tDraw(c,p,bx,by,grid,0x4d514b) }
        for r in 0...6 { for col in -1...7 {
            c.circle(bx+Double(col)*grid,by+Double(r)*grid,2,0xf3e8ce,0.65)
        }}
        for i in pose.indices {
            if let anchor = pose[i].anchor { tDraw(c,polygon(i,anchor),bx,by,grid,colors[i]) }
        }
        if let i = chosen {
            tDraw(c,polygon(i,cursor),bx,by,grid,warning ? 0xee523a : colors[i],0.49)
            c.circle(bx+cursor.x*grid,by+cursor.y*grid,4,0xffffff)
        }
        c.text("形板盒",625,82,19,0x50463b)
        for i in pose.indices {
            let x = 624.0 + Double(i % 4)*68, y = 117.0 + Double(i/4)*119
            c.rect(x,y,62,98,chosen == i ? 0x916647 : 0xcab997)
            c.rect(x+2,y+2,58,94,0xe8dcc1)
            let p = polygon(i,TP(0,0))
            let xs = p.map(\.x), ys = p.map(\.y)
            let loX = xs.min() ?? 0, hiX = xs.max() ?? 0
            let loY = ys.min() ?? 0, hiY = ys.max() ?? 0
            let s = min(44/max(1,hiX-loX),47/max(1,hiY-loY))
            let px = x+31-(hiX+loX)*s/2, py = y+40-(hiY+loY)*s/2
            tDraw(c,p,px,py,s,colors[i],pose[i].anchor == nil ? 1 : 0.32)
            c.circle(px,py,2.6,0xffffff); c.text("\(i+1)",x+25,y+68,15,0x5a5448)
        }
        c.text(warning ? "此处越界或有重叠" : "已嵌好  \(score/100) / 7",625,365,18,0x714d3b)
        c.text("主键旋转 · 副键翻面",625,408,15,0x514f46)
        c.text("白点对准格点，点击落板",625,437,15,0x514f46)
        if outcome == .playing { concession.draw(c) }
        nwEnd(c,outcome)
    }
}

private let netDX = [0,1,0,-1]
private let netDY = [-1,0,1,0]
private func quarter(_ mask: Int) -> Int { ((mask << 1) & 15) | ((mask >> 3) & 1) }
private func pipes(_ c: Canvas, _ x: Double, _ y: Double, _ size: Double, _ mask: Int, _ wet: Bool) {
    for d in 0..<4 where (mask & (1 << d)) != 0 {
        let ex = x + Double(netDX[d])*size*0.50, ey = y + Double(netDY[d])*size*0.50
        c.line(x,y,ex,ey,size*0.31,0x374143)
        c.line(x,y,ex,ey,size*0.23,0xa7aaa2)
        c.line(x,y,ex,ey,size*0.12,wet ? 0x3bd9e8 : 0x6c7977)
        let rx = x+(ex-x)*0.71, ry = y+(ey-y)*0.71
        c.line(rx-Double(netDY[d])*size*0.13,ry-Double(netDX[d])*size*0.13,
               rx+Double(netDY[d])*size*0.13,ry+Double(netDX[d])*size*0.13,3,0xe0c99b)
    }
    c.circle(x,y,size*0.105,wet ? 0x3bd9e8 : 0x6c7977)
}
private final class Waterworks: ArcadeGame, NetworkChimes {
    var pendingTones: [ArcadeTone] = []
    let level: Int
    let cols = 7, rows = 5
    var route: [Int] = []
    var tiles = Array(repeating: 0, count: 35)
    var rock: Set<Int> = []
    var supply: [Int] = []
    var wet: Set<Int> = []
    var turns = 0, head = 14, direction = 1, ticks = 0, countdown = 0, spill = -1
    var outcome: Outcome = .playing
    let bx = 84.0, by = 95.0, size = 70.0
    init(_ n: Int) { level = min(3,max(1,n)); reset() }
    func directionOf(_ a: Int,_ b: Int) -> Int {
        if b == a-cols { return 0 }; if b == a+1 { return 1 }; if b == a+cols { return 2 }; return 3
    }
    func reset() {
        switch level {
        case 1: route = [14,15,16,9,10,11,18,19,20]; rock = [2,13,17,24,29]
        case 2: route = [14,15,22,29,30,31,24,17,10,11,12,19,20]; rock = [8,16,23,25,26]
        default: route = [14,15,8,1,2,3,10,17,24,31,32,33,26,19,20]; rock = [4,9,11,16,18,23,25,30]
        }
        supply = []
        for i in 1..<(route.count-1) {
            let a = directionOf(route[i],route[i-1]), b = directionOf(route[i],route[i+1])
            supply.append((a+2)%4 == b ? 10 : 3)
        }
        tiles = Array(repeating:0,count:35); tiles[14] = 10; tiles[20] = 10
        wet = [14]; turns = 0; head = 14; direction = 1; ticks = 0; countdown = 120*(38-level*4)
        outcome = .playing; spill = -1
    }
    var score: Int { (wet.count-1)*75 + (outcome == .won ? 400 : 0) }
    var stateKey: String { "\(tiles)|\(supply)|\(wet.sorted())|\(turns)|\(outcome.rawValue)" }
    func advance() {
        let x = head%cols+netDX[direction], y = head/cols+netDY[direction]
        guard (0..<cols).contains(x), (0..<rows).contains(y) else { spill = head; outcome = .lost; chime(78, 0.18, 2); return }
        let next = y*cols+x, inlet = (direction+2)%4, mask = tiles[next]
        guard !wet.contains(next), mask & (1 << inlet) != 0 else { spill = next; outcome = .lost; chime(78, 0.18, 2); return }
        wet.insert(next); head = next; chime(185 + Double(wet.count)*9, 0.06, 0)
        if next == 20 { outcome = .won; return }
        guard let d = (0..<4).first(where: { $0 != inlet && mask & (1 << $0) != 0 }) else { spill = next; outcome = .lost; chime(78, 0.18, 2); return }
        direction = d
    }
    func nextPiece() -> Int {
        guard var mask = supply.first else { return 0 }
        for _ in 0..<turns { mask = quarter(mask) }; return mask
    }
    func step(_ input: InputFrame) {
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if input.pressed.contains(.action) { turns = (turns+1)%4 }
        if input.pressed.contains(.alt) { countdown = 0 }
        if input.x >= bx && input.x < bx+size*7 && input.y >= by && input.y < by+size*5 {
            let cell = Int((input.y-by)/size)*7 + Int((input.x-bx)/size)
            if !rock.contains(cell), !wet.contains(cell), cell != 20 {
                if input.pressed.contains(.secondary), tiles[cell] != 0 {
                    let mask = tiles[cell]
                    supply.insert(mask == 5 || mask == 10 ? 10 : 3,at:0); tiles[cell] = 0; turns = 0
                } else if input.pressed.contains(.click), tiles[cell] == 0, !supply.isEmpty {
                    tiles[cell] = nextPiece(); supply.removeFirst(); turns = 0; chime(305, 0.035, 2)
                }
            }
        }
        if countdown > 0 { countdown -= 1 }
        else { ticks += 1; if ticks >= 160-level*16 { ticks = 0; advance() } }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x2b392e)
        nwTitle(c,"管道工","PIPE MANIA   /   地下供水站",0xe3d29b,level)
        c.rect(bx-7,by-7,size*7+14,size*5+14,0x958570)
        for i in tiles.indices {
            let x = bx+Double(i%7)*size, y = by+Double(i/7)*size
            c.rect(x+1,y+1,size-2,size-2,(i+i/7)%3 == 0 ? 0x68583f : 0x60543e)
            for j in 0..<4 {
                let px = x+Double((i*13+j*9)%60)+4, py = y+Double((i*7+j*17)%60)+4
                c.circle(px,py,1.7,0x9c8a65)
            }
            if rock.contains(i) {
                c.rect(x+7,y+9,53,49,0x454647); c.rect(x+10,y+9,47,4,0x8d8b7d)
                c.line(x+16,y+42,x+42,y+22,3,0x696961)
            }
            if i == 14 || i == 20 { c.circle(x+35,y+35,25,i == 14 ? 0x967540 : 0xba8950) }
            if tiles[i] != 0 { pipes(c,x+35,y+35,size,tiles[i],wet.contains(i)) }
            if i == head && countdown == 0 && outcome == .playing {
                let p = Double(ticks)/Double(160-level*16)
                c.circle(x+35+Double(netDX[direction])*p*31,y+35+Double(netDY[direction])*p*31,4,0xeefffd)
            }
            if i == spill { c.circle(x+35,y+35,21,0x59d8dc,0.75) }
        }
        c.text("进",49,250,21,0x80ece9); c.text("出",581,250,21,0xefc478)
        c.text("施工队列",640,106,22,0xe3d29b)
        for (i,mask) in supply.prefix(3).enumerated() {
            let x = 644.0 + Double(i)*79
            c.rect(x,149,65,65,i == 0 ? 0xc2b48f : 0x7c806d)
            pipes(c,x+32,181,45,i == 0 ? nextPiece() : mask,false)
        }
        c.text(countdown > 0 ? "开阀倒计时   \((countdown+119)/120) 秒" : "供水中",640,252,20,0x85e7da)
        c.text("通水管段   \(wet.count-1)",640,300,18,0xd3d3b9)
        c.text("主键旋转 · 右键拆除",640,394,16,0xd3d3b9)
        c.text("副键立即供水",640,423,16,0xd3d3b9)
        nwEnd(c,outcome,lostTitle: "管线失压")
    }
}

private final class Switchboard: ArcadeGame, NetworkChimes {
    var concession = PuzzleConcession()
    var pendingTones: [ArcadeTone] = []
    let level: Int, count: Int
    var ports: [Int] = []
    var powered: Set<Int> = []
    var moves = 0, leaks = 0, selected = 0, phase = 0
    var seed: UInt32 = 1
    var outcome: Outcome = .playing
    let bx = 138.0, by = 118.0
    var cell: Double { 360.0/Double(count) }
    var server: Int { (count/2)*count + count/2 }
    init(_ n: Int) {
        level = min(3,max(1,n)); count = min(3,max(1,n))+3; reset()
    }
    func pick(_ bound: Int) -> Int {
        seed = seed &* 1664525 &+ 1013904223
        return Int(seed >> 8) % max(1,bound)
    }
    func neighbor(_ i: Int, _ d: Int) -> Int? {
        let x = i%count + netDX[d], y = i/count + netDY[d]
        guard (0..<count).contains(x) && (0..<count).contains(y) else { return nil }
        return y*count+x
    }
    func reset() {
        ports = Array(repeating:0,count:count*count)
        seed = UInt32(level)*317+17
        var tree = Set([server]), frontier: [(Int,Int)] = []
        func addEdges(_ i: Int) {
            for d in 0..<4 { if let n = neighbor(i,d), !tree.contains(n) { frontier.append((i,d)) } }
        }
        addEdges(server)
        while !frontier.isEmpty {
            let k = pick(frontier.count), edge = frontier.remove(at:k)
            guard let n = neighbor(edge.0,edge.1), !tree.contains(n) else { continue }
            ports[edge.0] |= 1 << edge.1
            ports[n] |= 1 << ((edge.1+2)%4)
            tree.insert(n); addEdges(n)
        }
        for i in ports.indices {
            let steps = i == 0 ? 1 : pick(4)
            for _ in 0..<steps { ports[i] = quarter(ports[i]) }
        }
        moves = 0; phase = 0; selected = server; outcome = .playing; survey()
    }
    func survey() {
        var live = Set([server]), todo = [server]
        leaks = 0
        for i in ports.indices {
            for d in 0..<4 where ports[i] & (1 << d) != 0 {
                if let n = neighbor(i,d), ports[n] & (1 << ((d+2)%4)) != 0 { continue }
                leaks += 1
            }
        }
        while let i = todo.popLast() {
            for d in 0..<4 where ports[i] & (1 << d) != 0 {
                guard let n = neighbor(i,d), !live.contains(n), ports[n] & (1 << ((d+2)%4)) != 0 else { continue }
                live.insert(n); todo.append(n)
            }
        }
        powered = live
        if leaks == 0 && live.count == ports.count { outcome = .won }
    }
    var score: Int { powered.count*25 + (outcome == .won ? max(50,500-moves) : 0) }
    var stateKey: String { "\(ports)/\(powered.sorted())/\(outcome.rawValue)" }
    func step(_ input: InputFrame) {
        if outcome != .playing { if input.pressed.contains(.action) { reset() }; return }
        if concession.handle(input, outcome: &outcome) {
            if outcome == .lost { chime(128, 0.16, 1) }
            return
        }
        phase = (phase+1)%120
        if (input.pressed.contains(.click) || input.pressed.contains(.secondary)),
           input.x >= bx, input.y >= by, input.x < bx+360, input.y < by+360 {
            let row = min(count-1,Int((input.y-by)/cell)), col = min(count-1,Int((input.x-bx)/cell))
            selected = row*count+col
            let steps = input.pressed.contains(.secondary) ? 3 : 1
            for _ in 0..<steps { ports[selected] = quarter(ports[selected]) }
            moves += 1; survey(); chime(360 + Double(powered.count)*12, 0.065, 0)
        } else if input.pressed.contains(.action) {
            ports[selected] = quarter(ports[selected]); moves += 1; survey(); chime(360 + Double(powered.count)*12, 0.065, 0)
        } else {
            for (d,key) in [Button.up,.right,.down,.left].enumerated() where input.pressed.contains(key) {
                if let n = neighbor(selected,d) { selected = n }; break
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x122332)
        nwTitle(c,"转接网络","NETWALK   /   配线实验室",0xb9e9d7,level)
        c.rect(bx-8,by-8,376,376,0x6a9495)
        for i in ports.indices {
            let x = bx+Double(i%count)*cell, y = by+Double(i/count)*cell
            let mx = x+cell/2, my = y+cell/2, on = powered.contains(i)
            let wire: UInt32 = on ? 0x74f5be : 0x70919d
            c.rect(x,y,cell,cell,i == selected ? 0xedbd72 : 0x263e4e)
            c.rect(x+2,y+2,cell-4,cell-4,(i+i/count)%2 == 0 ? 0x1c3743 : 0x213d47)
            c.circle(x+7,y+7,2,0x657f83); c.circle(x+cell-7,y+cell-7,2,0x657f83)
            for d in 0..<4 where ports[i] & (1 << d) != 0 {
                let ex = mx+Double(netDX[d])*cell/2, ey = my+Double(netDY[d])*cell/2
                c.line(mx,my,ex,ey,10,0x102b32); c.line(mx,my,ex,ey,4,wire)
                if on {
                    let f = Double((phase+i*11)%120)/120
                    c.circle(mx+(ex-mx)*f,my+(ey-my)*f,2.2,0xeefff2)
                }
            }
            if i == server {
                c.rect(mx-15,my-14,30,28,0xced5a4)
                for j in 0..<3 {
                    c.rect(mx-12,my-10+Double(j)*7,24,5,0x285257)
                    c.circle(mx+8,my-8+Double(j)*7,1.6,0xbffc98)
                }
            } else if ports[i].nonzeroBitCount == 1 {
                c.rect(mx-12,my-10,24,18,0xb2bdaf); c.rect(mx-9,my-7,18,11,on ? 0x41d897 : 0x354e59)
                c.rect(mx-6,my+9,12,3,0xaebbb2)
            } else {
                c.circle(mx,my,7,wire); c.circle(mx,my,3.5,0x214044)
            }
        }
        c.text("主机监视器",610,143,25,0xb9e9d7)
        c.text("节点在线    \(powered.count) / \(ports.count)",610,206,20,0x7ef0b8)
        c.text("断开接口    \(leaks)",610,250,20,0xe6b171)
        c.text("转接次数    \(moves)",610,294,18,0xb6cdd0)
        c.text("左键顺转 · 右键逆转",610,403,16,0xb6cdd0)
        c.text("方向键选择 · 主键顺转",610,434,16,0xb6cdd0)
        if outcome == .playing { concession.draw(c) }
        nwEnd(c,outcome)
    }
}
