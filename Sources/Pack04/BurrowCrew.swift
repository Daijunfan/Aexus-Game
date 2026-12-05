import Foundation
import OldGamesArcadeCore

let burrowCrewCart = Cartridge("pack04-14","百战小旅鼠","Lemmings","益智平台",
    "左/右或副键切换搭桥、挖掘、阻挡，点击小旅鼠分配。键盘↑↓换人、主键分配。桥跨红峡，在对岸掘开泥层落向出口；对阻挡者再次分配可释放。",
    make: { BurrowCrew($0) }, demo: { t in
        InputFrame(held: [],pressed: t == 95 ? [.action] : (t == 75 ? [.down] : []))
    })

private final class BurrowCrew: ArcadeGame, ArcadeAudioSource {
    private let chips = PlatformChips()
    func drainAudioEvents() -> [ArcadeTone] { chips.drain() }

    enum Job: String { case walk, build, dig, block }
    struct Walker {
        var x: Int, y: Int
        var dir = 1, fall = 0, bricks = 0, cooldown = 0
        var job = Job.walk
        var active = true
    }
    enum Tile { case air, mud, stone, plank }
    let stage: Int, population: Int, target: Int, lip: Int
    let cols = 46, rows = 20
    let left = 20.0, top = 69.0, cell = 20.0
    var tiles = Array(repeating: Tile.air,count:46*20)
    var walkers: [Walker] = []
    var stock: [Int], skill = 0, selected = 0
    var saved = 0, dead = 0, ticks = 0, feedback = "", messageTime = 0
    var score: Int { saved*180 + tiles.filter { $0 == .plank }.count*12 }
    var outcome = Outcome.playing
    var stateKey: String { "\(skill),\(stock),\(saved),\(dead),\(selected),\(walkers.filter(\.active).map { "\($0.x)/\($0.y)/\($0.job.rawValue)" }),\(tiles.filter { $0 == .mud }.count)" }
    init(_ level: Int) {
        stage = min(3,max(1,level))
        population = 6+stage*2; target = population-2
        lip = 12+stage
        stock = [5-stage,4,3]
        for y in 10..<20 { for x in 0..<lip { tiles[y*46+x] = .stone } }
        for x in (lip+3+stage)..<46 {
            tiles[8*46+x] = .mud
            if stage==3 && x%7<=2 { tiles[9*46+x] = .mud }
            for y in 15..<20 { tiles[y*46+x] = .stone }
        }
        walkers = [Walker(x:4,y:9)]
    }
    func tile(_ x: Int,_ y: Int) -> Tile {
        guard x>=0,x<cols,y>=0,y<rows else { return .air }
        return tiles[y*cols+x]
    }
    func assign(_ i: Int) {
        guard walkers.indices.contains(i), walkers[i].active else { return }
        var w = walkers[i]
        if w.job == .block {
            w.job = .walk; walkers[i] = w; message("已解除阻挡"); return
        }
        guard stock.indices.contains(skill),stock[skill]>0,w.job == .walk,w.fall == 0,tile(w.x,w.y+1) != .air else {
            message("需要地面上的行走者与剩余工具"); return
        }
        switch skill {
        case 0: w.job = .build; w.bricks = 0
        case 1:
            guard tile(w.x,w.y+1) == .mud || tile(w.x,w.y+1) == .plank else { message("硬岩不能挖，寻找棕色土层"); return }
            w.job = .dig
        default: w.job = .block
        }
        chips.note([370.0,247.0,185.0][skill],0.09,1)
        stock[skill] -= 1; w.cooldown = 3; walkers[i] = w
        message(["开始搭桥","开始向下挖","开始阻挡"][skill])
    }
    func message(_ value: String) { feedback = value; messageTime = 170 }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1; messageTime = max(0,messageTime-1)
        if ticks%142==0 && walkers.count<population { walkers.append(Walker(x:4,y:9)) }
        if f.pressed.contains(.right) || f.pressed.contains(.alt) { skill = (skill+1)%3 }
        if f.pressed.contains(.left) { skill = (skill+2)%3 }
        let ids = walkers.indices.filter { walkers[$0].active }
        if !ids.contains(selected),let next = ids.first { selected = next }
        if (f.pressed.contains(.up) || f.pressed.contains(.down)),let index = ids.firstIndex(of:selected) {
            selected = ids[(index+(f.pressed.contains(.up) ? ids.count-1 : 1))%ids.count]
        }
        if f.pressed.contains(.click) {
            if f.y>=477 && f.y<=527 {
                for s in 0..<3 where f.x>=24+Double(s*154) && f.x<169+Double(s*154) { skill = s }
            } else {
                func distance(_ i: Int) -> Double {
                    hypot(left+(Double(walkers[i].x)+0.5)*cell-f.x,top+(Double(walkers[i].y)+0.5)*cell-f.y)
                }
                if let i = ids.min(by:{distance($0)<distance($1)}),distance(i)<32 { selected = i; assign(i) }
            }
        } else if f.pressed.contains(.action) { assign(selected) }
        for i in walkers.indices where walkers[i].active {
            var w = walkers[i]
            if w.cooldown>0 { walkers[i].cooldown -= 1; continue }
            w.cooldown = w.job == .build ? 17 : 13
            if w.job == .dig {
                let under = tile(w.x,w.y+1)
                if under == .mud || under == .plank {
                    chips.note(130,0.05,3); tiles[(w.y+1)*cols+w.x] = .air; w.y += 1
                } else { w.job = .walk }
            } else if tile(w.x,w.y+1) == .air {
                w.y += 1; w.fall += 1; w.job = .walk; w.cooldown = 5
                if w.y>=rows { w.active = false; dead += 1 }
            } else if w.fall>8 {
                w.active = false; dead += 1
            } else {
                w.fall = 0
                let next = w.x+w.dir
                switch w.job {
                case .build:
                    let ny = w.y - (w.bricks%2==0 ? 1 : 0)
                    if next<0 || next>=cols || ny<0 || tile(next,ny) != .air {
                        w.job = .walk
                    } else {
                        if tile(next,ny+1) == .air { tiles[(ny+1)*cols+next] = .plank }
                        chips.note(260+Double(w.bricks)*25,0.04,2)
                        w.x = next; w.y = ny; w.bricks += 1
                        if w.bricks>=9 { w.job = .walk }
                    }
                case .walk:
                    let blocked = walkers.indices.contains { j in
                        j != i && walkers[j].active && walkers[j].job == .block && walkers[j].x == next && abs(walkers[j].y-w.y)<=1
                    }
                    if blocked || next<0 || next>=cols { w.dir *= -1 }
                    else if tile(next,w.y) == .air { w.x = next }
                    else if w.y>0 && tile(next,w.y-1) == .air { w.x = next; w.y -= 1 }
                    else { w.dir *= -1 }
                case .block,.dig: break
                }
            }
            if w.active && w.x==40 && w.y==14 { w.active = false; saved += 1; chips.note(655+Double(saved)*20,0.14,1) }
            walkers[i] = w
        }
        if saved>=target { outcome = .won }
        else if population-dead<target || ticks>=120*135 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x132632)
        for i in 0..<12 {
            let x = Double(i*91)
            c.line(x-37,443,x+26,146+Double((i*33)%147),16,0x213d49)
            c.line(x+20,442,x+52,238+Double((i*63)%60),5,0x254550)
        }
        for y in 0..<rows { for x in 0..<cols {
            let tile = self.tile(x,y)
            if tile == .air { continue }
            let px = left+Double(x)*cell, py = top+Double(y)*cell
            let shade: UInt32 = tile == .stone ? ((x+y)%3==0 ? 0x3f5a63 : 0x465f64) : (tile == .plank ? 0xf6cc72 : 0xa5724d)
            c.rect(px,py,cell,cell,shade)
            if self.tile(x,y-1) == .air { c.rect(px,py,cell,3,tile == .stone ? 0x90c9a0 : 0xf5cc87) }
            if (x+y)%3==0 { c.line(px+3,py+13,px+11,py+11,2,tile == .mud ? 0xcd9a65 : 0x69818a) }
        } }
        for j in 0..<(3+stage) {
            let px = left+(Double(lip+j)+0.5)*cell
            c.line(px-8,463,px,450+sin(Double(ticks)/12+Double(j))*3,4,0xfb774f)
        }
        let ex = left+40*cell
        c.rect(ex-8,top+14*cell-13,37,33,0x75bfac); c.rect(ex-2,top+14*cell-6,25,26,0x203b40)
        c.line(ex+1,top+14*cell+2,ex+17,top+14*cell+2,2,0xffe59a)
        c.line(ex+17,top+14*cell+2,ex+12,top+14*cell-3,2,0xffe59a)
        let hx = left+4.5*cell
        c.rect(hx-16,top+7.8*cell,32,10,0xcbb481); c.line(hx-12,top+7.8*cell,hx-12,top+8.8*cell,3,0xcbb481)
        for i in walkers.indices where walkers[i].active {
            let w = walkers[i], sx = left+(Double(w.x)+0.5)*cell, sy = top+(Double(w.y)+0.53)*cell
            let phase = Double((ticks/8+i)%2)*3
            c.line(sx-3,sy+4,sx-5-phase,sy+8,3,0xe9bd91); c.line(sx+2,sy+4,sx+3+phase,sy+8,3,0xe9bd91)
            c.rect(sx-4,sy-3,9,9,0x628fdf); c.circle(sx+Double(w.dir)*2,sy-6,5,0xf3c5a2)
            c.rect(sx-6,sy-12,11,5,0x90e75d)
            if w.job == .block { c.line(sx-10,sy,sx+10,sy,3,0xffae7e) }
            if w.job == .build || w.job == .dig { c.line(sx,sy,sx+Double(w.dir)*11,sy-5,3,0xf9c762) }
            if i==selected { c.line(sx-4,sy-21,sx,sy-17,2,0xffdf75); c.line(sx,sy-17,sx+4,sy-21,2,0xffdf75) }
        }
        c.rect(0,0,960,51,0x12212a); c.text("小旅鼠  /  矿洞 0\(stage)",22,11,21,0xf4e8c8)
        c.text("已救 \(saved) / \(target)",389,12,18,0xa5e0b0); c.text("出发 \(walkers.count) / \(population)",590,12,18,0xb5d8de)
        c.text("\(max(0,135-ticks/120)) s",857,12,18,0xf2c38d)
        c.rect(0,475,960,65,0x172631)
        for s in 0..<3 {
            let sx = 24+Double(s*154)
            c.rect(sx,483,141,40,s == skill ? 0x487f70 : 0x2b424a)
            c.text("\(["搭桥","挖掘","阻挡"][s])  × \(stock[s])",sx+13,491,17,0xffe9c1)
        }
        c.text(messageTime>0 ? feedback : "选中工具后点击旅鼠",502,492,16,0xc2d7ce)
    }
}
