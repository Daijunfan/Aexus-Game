import Foundation
import CoreGraphics
import OldGamesArcadeCore

private protocol PuzzleSounds: ArcadeAudioSource {
    var tones: [ArcadeTone] { get set }
}
private extension PuzzleSounds {
    func sound(_ frequency: Double, _ duration: Double, _ voice: Int) {
        if tones.count < 12 { tones.append(ArcadeTone(frequency,duration,0.15,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let events = tones; tones.removeAll(keepingCapacity: true); return events
    }
}

private struct Tile: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    func shifted(_ dx: Int, _ dy: Int) -> Tile { Tile(x + dx, y + dy) }
}

private func chapter(_ level: Int) -> Int { min(3, max(1, level)) }
private func pulse(_ tick: Int, _ events: [(Int, Button)]) -> InputFrame {
    if let button = events.first(where: { $0.0 == tick })?.1 {
        return InputFrame(held: [button], pressed: [button])
    }
    return InputFrame()
}

private func polygon(_ c: Canvas, _ points: [CGPoint], _ color: UInt32) {
    guard let first = points.first else { return }
    let ctx = c.context
    ctx.beginPath(); ctx.move(to: first)
    for point in points.dropFirst() { ctx.addLine(to: point) }
    ctx.closePath(); ctx.setFillColor(c.color(color)); ctx.fillPath()
}

private func entry(_ input: InputFrame, x: Double, y: Double, pitch: Double, cols: Int, rows: Int) -> Tile? {
    let px = (input.x - x) / pitch, py = (input.y - y) / pitch
    guard px >= 0, py >= 0, px < Double(cols), py < Double(rows) else { return nil }
    return Tile(Int(px), Int(py))
}

enum PhysicalGames {
    static let all: [Cartridge] = [
        Cartridge("pack14-09", "翻灯", "Lights Out", "方块拼图", "点击灯泡，或用方向键选中再按主键。每次翻转十字五盏灯，在电量耗尽前全部熄灭。",
                  make: { RelayLights($0) }, demo: { pulse($0, [(2,.action),(24,.right),(38,.action),(65,.down),(82,.action)]) }),
        Cartridge("pack14-10", "滚木块", "Bloxorz", "方块拼图", "方向键翻滚石柱，竖立落入方孔。金色机关需直立压下，薄砖只能横卧经过。",
                  make: { BasaltRoll($0) }, demo: { pulse($0, [(4,.right),(30,.right),(60,.down),(90,.down)]) }),
        Cartridge("pack14-11", "五连方拼板", "Pentominoes", "方块拼图", "点右侧拼块，点击棋盘放下；再点已放的活动拼块收回。主键旋转，副键翻面。在工序上限内铺满所有格。",
                  make: { CabinetPuzzle($0) }, demo: { tick in
                      tick == 6 ? InputFrame(pressed: [.click], x: 30 + 3 * 46 + 14, y: 125 + 14) : InputFrame()
                  }),
        Cartridge("pack14-12", "木板渡河", "Plank Puzzle", "方块拼图", "点相连的树桩走过木板。点脚边木板中部拾取，再点等距树桩架桥。只能携带一块，在步数用尽前抵达灯塔。",
                  make: { ReedCrossing($0) }, demo: { tick in
                      switch tick {
                      case 2: return InputFrame(pressed: [.click], x: 263, y: 190)
                      case 28: return InputFrame(pressed: [.click], x: 228, y: 190)
                      case 58: return InputFrame(pressed: [.click], x: 263, y: 400)
                      case 85: return InputFrame(pressed: [.click], x: 403, y: 400)
                      default: return InputFrame()
                      }
                  })
    ]
}

private final class RelayLights: ArcadeGame, PuzzleSounds {
    var tones: [ArcadeTone] = []
    let level: Int, side: Int, budget: Int
    var lamps: [Bool]
    var cursor = Tile(0, 0), last = Tile(-3, -3)
    var moves = 0, glow = 0
    var outcome = Outcome.playing
    let cross = [Tile(0,0),Tile(-1,0),Tile(1,0),Tile(0,-1),Tile(0,1)]
    var score: Int { (lamps.count - lamps.filter { $0 }.count) * 10 + (outcome == .won ? (budget - moves + 1) * 25 : 0) }
    var stateKey: String { lamps.map { $0 ? "1" : "0" }.joined() + "/\(moves)/\(outcome.rawValue)" }
    var pitch: Double { 355 / Double(side) }
    init(_ n: Int) {
        let l = chapter(n)
        level = l; side = 3 + l; budget = [11,18,27][l-1]
        lamps = Array(repeating: false, count: (3+l)*(3+l))
        let codes = [[0,2,5,11],[0,3,6,11,17,21,24],[1,5,8,12,17,20,22,25,31,35]]
        for cell in codes[l-1] { toggle(Tile(cell % side,cell / side)) }
    }
    private func toggle(_ p: Tile) {
        for d in cross {
            let q = p.shifted(d.x,d.y)
            if (0..<side).contains(q.x) && (0..<side).contains(q.y) { lamps[q.y * side + q.x].toggle() }
        }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        glow = max(0,glow-1)
        let b = input.pressed
        if b.contains(.up) { cursor.y = max(0,cursor.y-1) }
        if b.contains(.down) { cursor.y = min(side-1,cursor.y+1) }
        if b.contains(.left) { cursor.x = max(0,cursor.x-1) }
        if b.contains(.right) { cursor.x = min(side-1,cursor.x+1) }
        if b.contains(.click) {
            guard let q = entry(input,x:108,y:106,pitch:pitch,cols:side,rows:side) else { return }
            cursor = q
        } else if !b.contains(.action) { return }
        sound(280+Double(cursor.x+cursor.y)*53,0.072,0); last = cursor; toggle(cursor); glow = 22; moves += 1
        if !lamps.contains(true) { outcome = .won }
        else if moves >= budget { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101923)
        for i in 0..<16 { c.line(0,Double(i*42),960,Double(i*42-210),1,0x23323c) }
        c.rect(82,79,408,408,0x253a47); c.rect(90,87,392,392,0x111f2b)
        for x in [96.0,476.0] { for y in [93.0,472.0] { c.circle(x,y,3,0xa6b9b4) } }
        for row in 0..<side { for col in 0..<side {
            let p = Tile(col,row), px = 108+(Double(col)+0.5)*pitch, py = 106+(Double(row)+0.5)*pitch
            let on = lamps[row*side+col], r = pitch*0.35
            c.line(px,py,px+pitch*0.5,py,2,0x40505b); c.line(px,py,px,py+pitch*0.5,2,0x40505b)
            if on { c.circle(px,py,r+5,0xfad855,0.13) }
            c.circle(px,py,r+2,p == cursor ? 0xadeadd : 0x596976)
            c.circle(px,py,r,on ? 0xf3b93c : 0x243443)
            c.circle(px-r*0.13,py-r*0.18,r*0.69,on ? 0xffe388 : 0x31414c)
            if glow > 0 && abs(p.x-last.x)+abs(p.y-last.y) <= 1 { c.circle(px,py,r+3,0xfefad1,Double(glow)/75) }
        } }
        c.text("RELAY WORKS",548,87,16,0x88bdad); c.text("熄灯实验台",545,117,39,0xffe6a0)
        c.text("回路 0\(level)    ·    \(side) × \(side)",548,187,21,0xd4dfdb)
        c.text("通电灯数",548,253,15,0x91a5ab)
        c.text("\(lamps.filter { $0 }.count)",548,272,37,0xffcb59)
        c.text("剩余脉冲  \(budget-moves)",548,353,19,0xbbd8ca)
        c.rect(548,393,260,6,0x36474f)
        c.rect(548,393,260*Double(budget-moves)/Double(budget),6,0xffc752)
        c.text(outcome == .won ? "回路已静默" : outcome == .lost ? "电容已耗尽" : "每次脉冲翻转十字相邻五灯",548,435,17,0xb5c6c4)
    }
}

private final class BasaltRoll: ArcadeGame, PuzzleSounds {
    var tones: [ArcadeTone] = []
    let level: Int
    let grid: [[Character]]
    var cell = Tile(1,1), orientation = 0, latch = false, moves = 0
    var outcome = Outcome.playing
    var previous = Tile(1,1), previousOrientation = 0, blend = 0
    var score: Int { outcome == .won ? max(300,1800 - moves*9) : moves }
    var stateKey: String { "\(cell.x),\(cell.y),\(orientation),\(latch),\(outcome.rawValue)" }
    init(_ n: Int) {
        level = chapter(n)
        let plans = [
            ["..........",".####.....",".###t.....","...##.##..","...##ttG..","...###...."],
            [".........",".##.#ttG.",".t..=....",".t..=##..",".###S##..","..###...."],
            ["............",".####..####.",".#.tt..t..t.","...#t..t..t.","...#S==#..G.","...##..##..."]
        ]
        grid = plans[chapter(n)-1].map { Array($0) }
    }
    private func terrain(_ p: Tile) -> Character {
        guard grid.indices.contains(p.y), grid[p.y].indices.contains(p.x) else { return "." }
        return grid[p.y][p.x]
    }
    private func roll(_ dx: Int, _ dy: Int) {
        previous = cell; previousOrientation = orientation
        if orientation == 0 {
            if dx != 0 { cell.x += dx > 0 ? 1 : -2; orientation = 1 }
            else { cell.y += dy > 0 ? 1 : -2; orientation = 2 }
        } else if orientation == 1 && dx != 0 {
            cell.x += dx > 0 ? 2 : -1; orientation = 0
        } else if orientation == 2 && dy != 0 {
            cell.y += dy > 0 ? 2 : -1; orientation = 0
        } else { cell = cell.shifted(dx,dy) }
        moves += 1; blend = 12; sound(85+Double(orientation)*17,0.11,2)
        let end = cell.shifted(orientation == 1 ? 1 : 0,orientation == 2 ? 1 : 0)
        for p in [cell,end] {
            let ch = terrain(p)
            if ch == "." || (ch == "=" && !latch) || (ch == "t" && orientation == 0) {
                outcome = .lost; blend = 0; sound(54,0.22,2); return
            }
        }
        if orientation == 0 {
            if terrain(cell) == "G" { outcome = .won; blend = 0; sound(574,0.17,1) }
            if terrain(cell) == "S" { latch.toggle() }
        }
    }
    func step(_ input: InputFrame) {
        blend = max(0,blend-1)
        guard outcome == .playing else { return }
        let b = input.pressed
        if b.contains(.left) { roll(-1,0) } else if b.contains(.right) { roll(1,0) }
        else if b.contains(.up) { roll(0,-1) } else if b.contains(.down) { roll(0,1) }
    }
    private func iso(_ x: Double, _ y: Double, _ z: Double = 0) -> CGPoint {
        CGPoint(x: 301+(x-y)*37, y: 121+(x+y)*18-z)
    }
    private func slab(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ d: Double,
                      _ base: Double, _ h: Double, _ top: UInt32, _ left: UInt32, _ right: UInt32) {
        let a = iso(x,y,h), b = iso(x+w,y,h), e = iso(x+w,y+d,h), f = iso(x,y+d,h)
        polygon(c,[b,iso(x+w,y,base),iso(x+w,y+d,base),e],right)
        polygon(c,[f,e,iso(x+w,y+d,base),iso(x,y+d,base)],left)
        polygon(c,[a,b,e,f],top)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x192638)
        for i in 0..<9 { c.rect(0,180+Double(i)*43,960,43,0x506379,Double(i+1)*0.027) }
        for i in 0..<36 { c.circle(Double((i*139)%940),Double(65+(i*81)%400),Double(i%3+1),0x91a7b2,0.4) }
        for (y,row) in grid.enumerated() { for (x,ch) in row.enumerated() where ch != "." {
            let px = Double(x), py = Double(y), center = iso(px+0.5,py+0.5)
            if ch == "=" && !latch {
                c.circle(center.x,center.y,3,0xedc765); continue
            }
            let tint: UInt32 = ch == "t" ? 0xc9996e : ch == "=" ? 0xb9aa68 : (x+y)%2 == 0 ? 0x94adb0 : 0x819c9f
            slab(c,px,py,0.96,0.96,-14,0,tint,0x466471,0x344f62)
            if ch == "G" { slab(c,px+0.05,py+0.05,0.86,0.86,0,0,0x111923,0x111923,0x111923) }
            if ch == "S" {
                c.circle(center.x,center.y,9,0x574529); c.circle(center.x,center.y,6,latch ? 0x85daad : 0xffce6b)
            }
            if ch == "t" { c.line(center.x-12,center.y-2,center.x,center.y+3,2,0x855e50); c.line(center.x,center.y+3,center.x+7,center.y-2,2,0x855e50) }
        } }
        let t = Double(blend)/12
        func mix(_ a: Double, _ b: Double) -> Double { a*t+b*(1-t) }
        let px = mix(Double(previous.x),Double(cell.x)), py = mix(Double(previous.y),Double(cell.y))
        let w = mix(previousOrientation == 1 ? 2 : 1,orientation == 1 ? 2 : 1)-0.10
        let d = mix(previousOrientation == 2 ? 2 : 1,orientation == 2 ? 2 : 1)-0.10
        let h = mix(previousOrientation == 0 ? 85 : 42,orientation == 0 ? 85 : 42)
        let sink: Double = outcome == .playing ? 0 : -33*(1-t)
        slab(c,px+0.05,py+0.05,w,d,sink,h+sink,0xf2c489,0xad613f,0x814733)
        let crest = iso(px+w/2+0.05,py+d/2+0.05,h+sink)
        c.circle(crest.x,crest.y,4,0x88513a)
        c.text("玄武岩栈道",41,28,33,0xffdcad); c.text("B A S A L T   /   \(level)",43,73,14,0xacc6ce)
        c.rect(737,118,198,270,0x233549); c.text("柱体姿态",755,140,16,0xa3bfca)
        c.text(orientation == 0 ? "直立" : "横卧",754,169,31,0xffd19a)
        c.text("翻滚  \(moves)",755,241,19,0xc3d6da)
        c.text(level > 1 ? (latch ? "机关桥已展开" : "金钮打开机关桥") : "薄砖只承托横卧",755,292,16,0xe5be89)
        c.text(outcome == .won ? "已进入孔洞" : outcome == .lost ? "石柱坠落" : "直立进入黑色方孔",755,338,16,0xc1d0d4)
    }
}

private final class CabinetPuzzle: ArcadeGame, PuzzleSounds {
    var tones: [ArcadeTone] = []
    static let alphabet = Array("FILNPTUVWXYZ")
    let pigments: [UInt32] = [0xf57157,0x48aea7,0xe5ae4e,0x879dc2,0xb48bc3,0xa3b869,0xdb8091,0x83c6b3,0xd99b6a,0x76a1cc,0xd1be83,0x9b90cd]
    let level: Int
    let layout: [[Character]]
    let locked: Set<Int>
    var pieces: [[Tile]]
    var placements: [Int:Tile]
    var selected = 0, moves = 0, errorFlash = 0
    var hover: Tile?
    var outcome = Outcome.playing
    var score: Int { 50 * (placements.count - locked.count) + (outcome == .won ? max(100,500-moves) : 0) }
    var stateKey: String {
        (0..<pieces.count).map { i in
            guard let p = placements[i] else { return "-" }
            return "\(i):" + pieces[i].map { "\($0.x+p.x),\($0.y+p.y)" }.joined(separator:";")
        }.joined(separator:"|")
    }
    var width: Int { layout.first?.count ?? 0 }
    var budget: Int { [28,39,50][level-1] }
    init(_ n: Int) {
        let lv = chapter(n); level = lv
        let solutions = [
            ["LLXFFTTTWW","LXXXFFTWWN","LUXUFZTWNN","LUUUYZZZNV","PPPYYYYZNV","PPIIIIIVVV"],
            ["LLXUUTTTPPPY","LXXXUVTWPPYY","LFXUUVTWWZZY","LFFVVVNNWWZY","FFIIIIINNNZZ"],
            ["LLXUUVVV","LXXXUVZZ","LFXUUVZN","LFF..ZZN","FFY..WNN","YYYYWWNT","PPPWWTTT","PPIIIIIT"]
        ]
        let board = solutions[lv-1].map { Array($0) }
        layout = board
        var forms = [[Tile]](), origins = [Tile]()
        for id in Self.alphabet {
            var cells = [Tile]()
            for (y,line) in board.enumerated() { for (x,ch) in line.enumerated() where ch == id { cells.append(Tile(x,y)) } }
            let ox = cells.map(\.x).min() ?? 0, oy = cells.map(\.y).min() ?? 0
            origins.append(Tile(ox,oy))
            forms.append(cells.map { $0.shifted(-ox,-oy) })
        }
        let presets: [Set<Int>] = [[2,5,6,7,9],[1,4,8],[9]]
        let fixed = presets[lv-1]
        locked = fixed; pieces = forms
        placements = Dictionary(uniqueKeysWithValues: fixed.map { ($0,origins[$0]) })
        for i in forms.indices where !fixed.contains(i) && i != 0 {
            // Display loose pieces in workshop orientations.
            pieces[i] = Self.normalized(forms[i].map { Tile(-$0.y,$0.x) })
        }
    }
    static func normalized(_ shape: [Tile]) -> [Tile] {
        let x = shape.map(\.x).min() ?? 0, y = shape.map(\.y).min() ?? 0
        return shape.map { $0.shifted(-x,-y) }
    }
    private func owner(_ tile: Tile) -> Int? {
        placements.first(where: { id,p in pieces[id].contains(tile.shifted(-p.x,-p.y)) })?.key
    }
    private func valid(_ p: Tile) -> Bool {
        guard placements[selected] == nil else { return false }
        return pieces[selected].allSatisfy { offset in
            let q = p.shifted(offset.x,offset.y)
            return layout.indices.contains(q.y) && layout[q.y].indices.contains(q.x) && layout[q.y][q.x] != "." && owner(q) == nil
        }
    }
    private func turn(_ flip: Bool) {
        guard placements[selected] == nil else { return }
        pieces[selected] = Self.normalized(pieces[selected].map { flip ? Tile(-$0.x,$0.y) : Tile(-$0.y,$0.x) })
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        errorFlash = max(0,errorFlash-1)
        hover = entry(input,x:30,y:125,pitch:46,cols:width,rows:layout.count)
        let b = input.pressed
        if b.contains(.action) { turn(false) }; if b.contains(.alt) || b.contains(.secondary) { turn(true) }
        guard b.contains(.click) else { return }
        if input.x >= 617 && input.x < 932 && input.y >= 101 && input.y < 405 {
            let id = Int((input.y-101)/76)*3 + Int((input.x-617)/105)
            if pieces.indices.contains(id) && placements[id] == nil { selected = id }
        } else if input.y >= 430 && input.y < 478 && input.x >= 617 && input.x < 932 {
            turn(input.x > 771)
        } else if let p = hover {
            if valid(p) {
                sound(360+Double(selected)*26,0.07,1); placements[selected] = p; moves += 1
                if let next = pieces.indices.first(where: { placements[$0] == nil }) { selected = next }
                else { outcome = .won }
            } else if let id = owner(p), !locked.contains(id) {
                placements.removeValue(forKey:id); selected = id; moves += 1
            } else { errorFlash = 22 }
            if moves >= budget && outcome == .playing { outcome = .lost }
        }
    }
    private func tile(_ c: Canvas, _ x: Double, _ y: Double, _ size: Double, _ id: Int, _ faded: Bool = false) {
        let a = faded ? 0.28 : 1.0
        c.rect(x+1,y+1,size-2,size-2,pigments[id],a)
        c.rect(x+2,y+2,size-4,2,0xffffff,a*0.35)
        c.rect(x+size-3,y+4,2,size-6,0x412c30,a*0.35)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x253238)
        for i in 0..<31 { c.line(0,Double(i*21),960,Double(i*21+13),1,0x344043) }
        c.text("五连方木作坊",30,22,32,0xf3dbc1)
        c.text("CABINET  0\(level)     /     \(placements.count) OF 12      ·      工序 \(moves)/\(budget)",32,72,16,0xaec3bc)
        c.rect(23,118,Double(width)*46+14,Double(layout.count)*46+14,0x8a7159)
        for (y,line) in layout.enumerated() { for (x,ch) in line.enumerated() {
            let px = Double(x)*46+30, py = Double(y)*46+125
            c.rect(px,py,46,46,0x243038)
            if ch != "." {
                c.rect(px+1,py+1,44,44,0x455354); c.circle(px+23,py+23,2,0x62716a)
                if let id = owner(Tile(x,y)) {
                    tile(c,px,py,46,id)
                    if locked.contains(id) { c.circle(px+23,py+23,2,0x514b48) }
                }
            }
        } }
        if let p = hover, valid(p) { for o in pieces[selected] {
            tile(c,30+Double(p.x+o.x)*46,125+Double(p.y+o.y)*46,46,selected,true)
        } }
        for i in pieces.indices {
            let x = 617+Double(i%3)*105, y = 101+Double(i/3)*76
            c.rect(x,y,100,71,i == selected ? 0xc6b08b : 0x766d63); c.rect(x+2,y+2,96,67,0x36454a)
            c.text(String(Self.alphabet[i]),x+6,y+5,13,0xd7d5c7)
            let form = pieces[i], mx = form.map(\.x).max() ?? 0, my = form.map(\.y).max() ?? 0
            for p in form { tile(c,x+48+Double(p.x)*10-Double(mx)*5,y+34+Double(p.y)*10-Double(my)*5,10,i,placements[i] != nil) }
        }
        c.rect(617,430,147,45,0x4b605e); c.rect(773,430,149,45,0x4b605e)
        c.text("↻  旋转",641,439,21,0xe4e0d0); c.text("↔  翻面",798,439,21,0xe4e0d0)
        c.text(outcome == .won ? "严丝合缝，整板完成" : outcome == .lost ? "工序用尽，重新开工" : errorFlash > 0 ? "此处无法放置或移动" : "带铆钉的木片固定在底板上",617,490,16,0xddc7a7)
    }
}

private struct Boardwalk: Hashable {
    let a: Int, b: Int
    init(_ u: Int, _ v: Int) { a = min(u,v); b = max(u,v) }
    func touches(_ u: Int) -> Bool { a == u || b == u }
}

private final class ReedCrossing: ArcadeGame, PuzzleSounds {
    var tones: [ArcadeTone] = []
    let level: Int
    let posts: [Tile]
    var boards: Set<Boardwalk>
    var here = 0, carry = 0, moves = 0, ripple = 0
    var prev = 0, travel = 0, msg = "点相邻木桩跨桥"
    var budget: Int { [18,29,48][level-1] }
    var undoStack: [(Int,Int,Set<Boardwalk>)] = []
    var outcome = Outcome.playing
    var score: Int { (outcome == .won ? 1000 : 40 * max(0,posts[here].x)) + max(0,100-moves) }
    var stateKey: String { "\(here)/\(carry)/" + boards.map { "\($0.a)-\($0.b)" }.sorted().joined(separator:",") }
    init(_ n: Int) {
        let lv = chapter(n); level = lv
        let maps = [
            [Tile(0,1),Tile(2,1),Tile(2,4),Tile(4,4),Tile(4,1),Tile(7,1)],
            [Tile(0,3),Tile(2,3),Tile(5,3),Tile(1,1),Tile(4,0),Tile(3,1),Tile(6,0),Tile(2,0),Tile(8,0)],
            [Tile(0,2),Tile(1,2),Tile(1,4),Tile(4,2),Tile(6,2),Tile(7,4),Tile(2,0),Tile(7,1),Tile(4,1),Tile(7,3),Tile(8,4)]
        ]
        posts = maps[lv-1]
        boards = lv == 3 ? [Boardwalk(0,1),Boardwalk(1,2),Boardwalk(1,3)] : [Boardwalk(0,1),Boardwalk(1,2)]
    }
    private func screen(_ id: Int) -> CGPoint {
        let p = posts[id]; return CGPoint(x:123+Double(p.x)*70,y:120+Double(p.y)*70)
    }
    private func span(_ a: Tile, _ b: Tile) -> Int { abs(a.x-b.x)+abs(a.y-b.y) }
    private func remember() {
        if undoStack.count >= 300 { undoStack.removeFirst() }
        undoStack.append((here,carry,boards)); moves += 1
    }
    private func canLay(_ id: Int) -> Bool {
        let a = posts[here], b = posts[id]
        guard id != here, (a.x == b.x || a.y == b.y), span(a,b) == carry else { return false }
        // A plank may share an endpoint, but may neither pass a stump nor cross another span.
        for (i,p) in posts.enumerated() where i != here && i != id {
            if span(a,p)+span(p,b) == carry { return false }
        }
        for e in boards {
            if e.touches(here) || e.touches(id) { continue }
            let u = posts[e.a], v = posts[e.b]
            if max(min(a.x,b.x),min(u.x,v.x)) <= min(max(a.x,b.x),max(u.x,v.x)) &&
               max(min(a.y,b.y),min(u.y,v.y)) <= min(max(a.y,b.y),max(u.y,v.y)) { return false }
        }
        return true
    }
    private func approach(_ id: Int) {
        guard id != here else { return }
        let edge = Boardwalk(here,id)
        if boards.contains(edge) {
            sound(178,0.045,1); remember(); prev = here; here = id; travel = 17
            msg = carry == 0 ? "轻装到岸" : "搬运木板中"
            if here == posts.count-1 { travel = 0; outcome = .won; msg = "抵达渡口灯塔" }
        } else if canLay(id) {
            sound(125,0.13,2); remember(); boards.insert(edge); carry = 0; msg = "新桥已架好"
        } else { msg = carry > 0 ? "需直线等距且途中无阻" : "先取一块等长木板" }
    }
    func step(_ input: InputFrame) {
        ripple = (ripple+1)%720
        travel = max(0,travel-1)
        if input.pressed.contains(.alt) {
            if let rec = undoStack.popLast() {
                here = rec.0; carry = rec.1; boards = rec.2; travel = 0; moves = max(0,moves-1); outcome = .playing; msg = "已撤回一步"
            }
            return
        }
        guard outcome == .playing, input.pressed.contains(.click) else { return }
        defer {
            if moves >= budget && outcome == .playing { outcome = .lost; travel = 0; msg = "潮水封岸，行程结束" }
        }
        for id in posts.indices {
            let p = screen(id)
            if hypot(input.x-p.x,input.y-p.y) <= 23 { approach(id); return }
        }
        guard carry == 0 else { msg = "双手只能搬一块木板"; return }
        for edge in boards where edge.touches(here) {
            let a = screen(edge.a), b = screen(edge.b)
            let dx = b.x-a.x, dy = b.y-a.y
            let t = ((input.x-a.x)*dx+(input.y-a.y)*dy)/max(1,dx*dx+dy*dy)
            if t > 0 && t < 1 && hypot(input.x-(a.x+t*dx),input.y-(a.y+t*dy)) < 14 {
                sound(216,0.08,2); remember(); boards.remove(edge); carry = span(posts[edge.a],posts[edge.b]); msg = "已拾起 \(carry) 节长板"; return
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x356766)
        for i in 0..<84 {
            let x = Double((i*173)%960), y = Double(91+(i*71)%415)
            let shift = sin(Double(ripple)*0.0087+Double(i))*4
            c.line(x+shift,y,x+shift+Double(9+i%21),y,2,0x8fb9a1,0.38)
        }
        for i in 0..<18 {
            let x = Double((i*73)%956), y = Double(493+(i*31)%43)
            c.line(x,y+6,x-7,y-18,3,0x779967); c.line(x,y+4,x+4,y-26,3,0x9eac70)
        }
        c.rect(0,0,960,78,0x273e3a)
        c.text("苇岸渡口",31,14,32,0xfae2ae)
        c.text("REED CROSSING   /   0\(level)",226,28,15,0xb6c9ad)
        c.text(carry == 0 ? "双手空闲" : "持板  \(carry) 节",637,24,20,0xf6cc84)
        c.text("\(moves)/\(budget) 步",821,24,20,0xd1dcbb)
        for edge in boards {
            let a = screen(edge.a), b = screen(edge.b)
            c.line(a.x,a.y+8,b.x,b.y+8,18,0x294e4a)
            c.line(a.x,a.y,b.x,b.y,16,0x986747); c.line(a.x,a.y-3,b.x,b.y-3,4,0xe3b77a)
            let count = span(posts[edge.a],posts[edge.b])
            for j in 1..<max(1,count*3) {
                let f = Double(j)/Double(count*3), x = a.x+(b.x-a.x)*f, y = a.y+(b.y-a.y)*f
                c.line(x-(a.x == b.x ? 6 : 0),y-(a.y == b.y ? 6 : 0),x+(a.x == b.x ? 6 : 0),y+(a.y == b.y ? 6 : 0),1,0x8b633e)
            }
        }
        for id in posts.indices {
            let p = screen(id)
            c.circle(p.x,p.y+7,18,0x624a3b); c.circle(p.x,p.y,18,0xd1a578)
            c.circle(p.x,p.y,13,0xac815f); c.circle(p.x,p.y,10,0xdfbc8e)
            if carry > 0 && canLay(id) { c.circle(p.x,p.y,5,0xfbdb77) }
            if id == posts.count-1 {
                c.line(p.x,p.y-10,p.x,p.y-48,4,0x493d34)
                polygon(c,[CGPoint(x:p.x,y:p.y-48),CGPoint(x:p.x+23,y:p.y-40),CGPoint(x:p.x,y:p.y-32)],0xffb960)
            }
        }
        let cur = screen(here), old = screen(prev), t = Double(travel)/17
        let x = cur.x*(1-t)+old.x*t, y = cur.y*(1-t)+old.y*t-3*sin(t*Double.pi)
        c.circle(x,y-5,8,0x3b4742); c.circle(x,y-14,9,0xd17656); c.circle(x,y-23,6,0xffdb9f)
        c.line(x-8,y-26,x+8,y-26,4,0xf6c97f)
        if carry > 0 { c.line(x-13,y-4,x+12,y-23,5,0xe4b989) }
        c.rect(25,455,558,40,0x294843)
        c.text(msg,39,463,18,0xe3e9c7)
        c.text("木板中段拾取   ·   副键撤步",620,464,16,0xe4e3bf)
    }
}
