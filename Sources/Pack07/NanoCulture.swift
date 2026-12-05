import Foundation
import OldGamesArcadeCore

private struct ColonyCell {
    let x: Double
    let y: Double
    let mass: Int
    var side: Int
    var nuclei: Int
    var routes: [Int] = []
    var phase = 0

    var radius: Double { 18 + Double(mass) * 3.2 }
    var capacity: Int { 25 + 14 * mass }
}

private struct CellBud {
    let side: Int
    let to: Int
    var x: Double
    var y: Double
    var load: Int
}

private final class NanoCulture: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    var score = 0
    var outcome = Outcome.playing
    private var cells: [ColonyCell]
    private var buds: [CellBud] = []
    private var tick = 0
    private var focus = 0
    private var selected: Int? = 0
    private var dragSource: Int?
    private var pointerX = 0.0
    private var pointerY = 0.0
    private var message = "选择目标细胞建立输送线"
    private var pulse = 0

    init(_ difficulty: Int) {
        level = max(1,min(3,difficulty))
        let layout: [(Double, Double, Int, Int, Int)]
        switch level {
        case 1:
            layout = [(164,270,5,1,51),(330,174,3,0,6),(335,368,4,0,11),(508,275,2,0,5),(656,163,4,0,12),(657,365,3,0,8),(810,264,4,2,28)]
        case 2:
            layout = [(129,308,5,1,52),(265,165,3,0,6),(274,391,3,1,7),(453,234,5,0,19),(508,391,3,0,10),(687,148,3,2,8),(695,326,2,0,5),(837,280,4,2,25)]
        default:
            layout = [(119,273,5,1,62),(275,154,3,0,10),(262,384,4,0,11),(388,267,2,1,8),(490,161,4,0,8),(534,366,5,0,23),(657,268,3,2,9),(811,154,4,2,14),(832,377,4,2,23)]
        }
        cells = layout.map { ColonyCell(x:$0.0, y:$0.1, mass:$0.2, side:$0.3, nuclei:$0.4) }
    }

    var stateKey: String {
        let pool = cells.map { "\($0.side):\($0.nuclei):\($0.routes)" }.joined(separator:"|")
        let traffic = buds.map { "\($0.side).\($0.to).\($0.load)@\(Int($0.x)),\(Int($0.y))" }.joined(separator:"|")
        return pool + "/" + traffic
    }

    private func nearest(_ x: Double, _ y: Double) -> Int? {
        cells.indices.first { hypot(cells[$0].x-x,cells[$0].y-y) < cells[$0].radius + 13 }
    }

    private func connect(_ a: Int, _ b: Int) {
        guard cells[a].side == 1 else { return }
        if a == b { selected = a; message = "母细胞已选定"; return }
        var next = cells[a].routes
        if let i = next.firstIndex(of:b) {
            next.remove(at:i); message = "输送线已关闭"
        } else {
            if next.count == 2 { next.removeFirst() }
            next.append(b); chimes.play(.pulse); message = next.count == 2 ? "双线分流 · 养分将均分" : "已建立输送线"
        }
        cells[a].routes = next
        selected = nil
    }

    private func choose(_ i: Int) {
        focus = i
        if let a = selected { connect(a,i) }
        else if cells[i].side == 1 { selected = i; message = "选择接收养分的细胞" }
        else { message = "先从青色细胞起始" }
    }

    private func immune(_ i: Int) -> (Double,Double) {
        let time = Double(tick) * 0.0034 + Double(i)*2.6
        return (468 + 126*cos(time + Double(i)), 279 + 90*sin(1.48*time))
    }

    private func rival() {
        for i in cells.indices where cells[i].side == 2 && cells[i].nuclei >= 5 {
            let a = cells[i]
            var best: Int?
            var cost = Double.infinity
            for j in cells.indices where cells[j].side != 2 {
                let b = cells[j]
                let distance = hypot(a.x-b.x,a.y-b.y)
                let resistance = max(0,b.nuclei - (a.nuclei/4))
                let inbound = buds.filter { $0.side == 2 && $0.to == j }.reduce(0) { $0 + $1.load }
                let v = distance/18 + Double(resistance * 2 + inbound - b.mass*2)
                if v < cost { best = j; cost = v }
            }
            if let best { cells[i].routes = [best] }
        }
    }

    private func absorb(_ b: CellBud) {
        let i = b.to
        if cells[i].side == b.side {
            cells[i].nuclei = min(cells[i].capacity,cells[i].nuclei+b.load)
        } else if b.load > cells[i].nuclei {
            let surviving = b.load - cells[i].nuclei
            cells[i].nuclei = surviving; cells[i].side = b.side
            cells[i].routes.removeAll()
            if b.side == 1 { score += 70 + cells[i].mass*10; pulse = 36; chimes.play(.claim) }
            if selected == i && b.side != 1 { selected = nil }
        } else { cells[i].nuclei -= b.load }
    }

    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; pulse = max(0,pulse-1)
        if input.pressed.contains(.right) || input.pressed.contains(.down) { focus = (focus+1)%cells.count }
        if input.pressed.contains(.left) || input.pressed.contains(.up) { focus = (focus+cells.count-1)%cells.count }
        if input.pressed.contains(.action) { choose(focus) }
        if input.pressed.contains(.secondary) || input.pressed.contains(.alt) {
            let i = selected ?? focus
            if cells[i].side == 1 { cells[i].routes.removeAll(); selected = i; message = "母细胞休养 · 线路已清空" }
        }
        if input.pressed.contains(.click), let i = nearest(input.x,input.y) {
            if input.held.contains(.click) {
                dragSource = i; focus = i
                pointerX = input.x; pointerY = input.y
            } else { dragSource = nil; choose(i) }
        }
        if input.held.contains(.click) {
            pointerX = input.x; pointerY = input.y
        } else if let source = dragSource {
            if let target = nearest(input.x,input.y), source != target, cells[source].side == 1 {
                connect(source,target)
            } else if nearest(input.x,input.y) == source { choose(source) }
            dragSource = nil
        }
        if tick % (283-level*34) == 0 { rival() }

        for i in cells.indices where cells[i].side != 0 {
            let a = cells[i]
            let interval = 72 - a.mass * 7
            if (tick+i*5) % interval == 0, a.nuclei < a.capacity {
                cells[i].nuclei += 1
            }
            guard (tick+i*3)%36 == 0, !a.routes.isEmpty, cells[i].nuclei >= 4 else { continue }
            let n = a.routes.count
            let budget = min(8,max(n,cells[i].nuclei/5))
            let sent = min(cells[i].nuclei-1,budget)
            cells[i].nuclei -= sent
            for (k,j) in a.routes.enumerated() {
                let amount = sent/n + (k == a.phase%n ? sent%n : 0)
                if amount > 0 { buds.append(CellBud(side:a.side,to:j,x:a.x,y:a.y,load:amount)) }
            }
            cells[i].phase = (a.phase+1)%n
        }
        var incoming: [CellBud] = []
        for i in buds.indices {
            let b = buds[i], d = cells[b.to], dx = d.x-b.x, dy = d.y-b.y
            let distance = hypot(dx,dy), speed = 2.18 + Double(6-min(6,b.load))*0.045
            if distance <= d.radius*0.75 { incoming.append(b); buds[i].load = 0; continue }
            buds[i].x += speed*dx/distance; buds[i].y += speed*dy/distance
        }
        if buds.count > 1 {
            for i in buds.indices where buds[i].load > 0 {
                for j in (i+1)..<buds.count where buds[j].load > 0 && buds[i].side != buds[j].side {
                    if hypot(buds[i].x-buds[j].x,buds[i].y-buds[j].y) <= 10 {
                        let exchange = min(buds[i].load,buds[j].load)
                        buds[i].load -= exchange; buds[j].load -= exchange
                        if buds[i].load == 0 { break }
                    }
                }
            }
        }
        if level > 1 && tick%12 == 0 {
            for k in 0..<(level-1) {
                let d = immune(k)
                for i in buds.indices where buds[i].load > 0 && hypot(buds[i].x-d.0,buds[i].y-d.1) < 20 { buds[i].load -= 1 }
            }
        }
        buds.removeAll { $0.load <= 0 }; for b in incoming { absorb(b) }
        let mine = cells.contains { $0.side == 1 } || buds.contains { $0.side == 1 }
        let theirs = cells.contains { $0.side == 2 } || buds.contains { $0.side == 2 }
        if !theirs { outcome = .won; score += 500; chimes.play(.win) }
        else if !mine { outcome = .lost; chimes.play(.loss) }
    }

    private func ink(_ side: Int) -> UInt32 {
        side == 1 ? 0x72edce : side == 2 ? 0xff758e : 0xb1a1d0
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x10182b)
        for n in 0..<82 {
            let x = Double((n*139+64)%968), y = 88+Double((n*83)%353)
            c.circle(x,y,Double(n%5)+1,0x43517b,0.34)
        }
        for (i,a) in cells.enumerated() {
            for j in a.routes {
                let b = cells[j], rgb = ink(a.side)
                c.line(a.x,a.y,b.x,b.y,6,rgb,0.11); c.line(a.x,a.y,b.x,b.y,1.2,rgb,0.48)
                let x = a.x+(b.x-a.x)*0.58, y = a.y+(b.y-a.y)*0.58
                let angle = atan2(b.y-a.y,b.x-a.x)
                for sign in [-1.0,1.0] { c.line(x,y,x-9*cos(angle+sign*0.48),y-9*sin(angle+sign*0.48),1.5,rgb) }
            }
            if dragSource == i && pointerY > 87 { c.line(a.x,a.y,pointerX,pointerY,1.4,0xffffff,0.5) }
        }
        for k in 0..<max(0,level-1) {
            let d = immune(k)
            for i in 0..<8 {
                let a = Double(i)*Double.pi/4 + Double(tick)*0.008
                c.line(d.0+cos(a)*11,d.1+sin(a)*11,d.0+cos(a)*19,d.1+sin(a)*19,3,0xf3d370)
            }
            c.circle(d.0,d.1,13,0xe6cc72); c.circle(d.0-3,d.1-2,6,0x746241)
        }
        for (i,a) in cells.enumerated() {
            let rgb = ink(a.side), phase = Double(tick)*0.017+Double(i)*1.7
            let r = a.radius + sin(phase)*1.25
            if selected == i { c.circle(a.x,a.y,r+9,rgb,0.14) }
            if focus == i {
                for n in 0..<4 {
                    let p = Double(n)*Double.pi/2
                    c.circle(a.x+(r+6)*cos(p),a.y+(r+6)*sin(p),2.4,0xffeab7)
                }
            }
            c.circle(a.x,a.y,r,rgb,0.85); c.circle(a.x,a.y,r-2,0x243449)
            c.circle(a.x-2,a.y+1,r-6,rgb,0.18)
            for n in 0..<(a.mass+2) {
                let p = Double(n)*2.399+phase*0.16
                c.circle(a.x+cos(p)*(r-8),a.y+sin(p)*(r-8),2+Double(n%3),rgb,0.6)
            }
            c.circle(a.x,a.y,13,0x162234)
            c.text("\(a.nuclei)",a.x-(a.nuclei<10 ? 4 : 9),a.y-9,15,0xe8fff5)
        }
        for b in buds {
            c.circle(b.x,b.y,4+sqrt(Double(b.load)),ink(b.side),0.38)
            c.circle(b.x,b.y,2.2+sqrt(Double(b.load))*0.48,ink(b.side))
        }
        let levels = ["薄片 A    静水培养","薄片 B    吞噬细胞","薄片 C    双重免疫区"]
        c.rect(0,0,960,78,0x121a30)
        c.text("纳米战争",28,8,28,0xdbfff2); c.text(levels[level-1],29,46,15,0x93c6c1)
        c.text("培养室   /   \(cells.filter { $0.side == 1 }.count) 青   ·   \(cells.filter { $0.side == 2 }.count) 红",655,26,17,0xb7d4e5)
        c.rect(0,455,960,85,0x141e33)
        c.text(message,27,467,18,pulse>0 ? 0xffdf9b : 0x9af9db)
        c.text("点选或拖曳以连线 · 同线再连即关闭 · 副键休养",27,500,14,0xb4c4dc)
        c.text("每个细胞最多维持两条线路",704,500,14,0x9daac6)
        if outcome != .playing {
            c.rect(305,219,350,88,0x192439); c.text(outcome == .won ? "培养皿已统一" : "菌落已被吞没",362,242,26,0xa6ffe3)
        }
    }
}

enum NanoCard {
    static let card = Cartridge("pack07-10","纳米战争","Nano War","战场策略","由青色细胞向目的地连线，持续出芽。每个细胞可分流两路。再次连同一对可断线，副键清除母细胞线路。方向键选细胞，主键确认。",make:{ NanoCulture($0) },demo:{ frame in
        if frame == 4 { return InputFrame(pressed:[.click],x:330,y:174) }
        if frame == 67 { return InputFrame(pressed:[.click],x:164,y:270) }
        if frame == 76 { return InputFrame(pressed:[.click],x:335,y:368) }
        return InputFrame()
    })
}
