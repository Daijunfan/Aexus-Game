import Foundation
import CoreGraphics
import OldGamesArcadeCore

let p16game02 = Cartridge("pack16-02", "八球台球", "Eight-ball Pool", "体育竞技",
    "左右微调杆向，上下调力度，主键击球。鼠标按下瞄准、松开击球。先清自己的球，再击黑八入指定袋；副键轮换指定袋。犯规后可点击摆母球。", make: { Billiards($0) }, demo: { t in
        InputFrame(held: t < 8 ? [.up] : [], pressed: t == 9 ? [.action] : [])
    })

private final class Billiards: SportsAudioBank, ArcadeGame {
    struct Orb {
        var id: Int, x: Double, y: Double
        var vx = 0.0, vy = 0.0
        var down = false
    }
    let level: Int
    let pockets: [(Double,Double)] = [(88,116),(480,110),(872,116),(872,423),(480,429),(88,423)]
    let inks: [UInt32] = [0xEFE7CE,0xEFB230,0x3563B2,0xCD4840,0x8256A9,0xE28A43,0x458C68,0x9F5148,0x292A32]
    var balls: [Orb] = []
    var human = true, moving = false, hand = false, clicking = false, grouped: Bool?
    var angle = 0.0, power = 0.78
    var placedWithMouse = false
    var first = -1, called = 2, blackPocket = -1, turns = 0, aiDelay = 0
    var pots: [Int] = [], railAfter = false, blackLegalAtStart = false
    var note = "开球  /  开放球台", outcome = Outcome.playing
    var score: Int {
        guard let solids = grouped else { return 0 }
        return balls.filter { $0.down && belongs($0.id,solids) }.count * 100 + (outcome == .won ? 800 : 0)
    }
    var stateKey: String {
        balls.map { "\($0.id),\($0.down ? -1 : Int($0.x)),\(Int($0.y))" }.joined(separator:"/") + "|\(human)|\(turns)|\(Int(angle*1000))|\(Int(power*100))|\(called)"
    }
    init(_ n: Int) {
        level = min(3,max(1,n))
        super.init()
        balls.append(Orb(id:0,x:235,y:270))
        let numbers = [1,10,3,6,8,12,13,4,9,7,2,15,5,14,11]
        var index = 0
        for row in 0..<5 {
            for col in 0...row {
                balls.append(Orb(id:numbers[index],x:625 + Double(row)*17.8,y:270 + Double(col*2-row)*10.25))
                index += 1
            }
        }
        if level > 1 { balls[0].y = level == 2 ? 224 : 325; angle = atan2(270-balls[0].y,390) }
    }
    func belongs(_ id: Int, _ solids: Bool) -> Bool { solids ? (1...7).contains(id) : (9...15).contains(id) }
    func legal(_ id: Int) -> Bool {
        guard id > 0 else { return false }
        guard let group = grouped else { return id != 8 }
        let solids = human ? group : !group
        return balls.contains { !$0.down && belongs($0.id,solids) } ? belongs(id,solids) : id == 8
    }
    func validSpot(_ x: Double,_ y: Double) -> Bool {
        (101...859).contains(x) && (130...410).contains(y) && !balls.contains { $0.id != 0 && !$0.down && hypot($0.x-x,$0.y-y) < 21 }
    }
    func returnCue() {
        for yy in [270,220,320,170,365,140,400] { for xx in stride(from:160,through:835,by:23) {
            if validSpot(Double(xx),Double(yy)) { balls[0] = Orb(id:0,x:Double(xx),y:Double(yy)); return }
        }}
    }
    func shoot() {
        tone(220 + power*160, 0.035, voice: 2)
        moving = true; first = -1; railAfter = false; pots = []; blackPocket = -1
        blackLegalAtStart = legal(8); hand = false; turns += 1
        let speed = 3.5 + 11.8*power
        balls[0].vx = cos(angle)*speed; balls[0].vy = sin(angle)*speed
        note = human ? "击球中" : "对手击球"
    }
    func chooseCPU() {
        let cue = balls[0]
        var best = Double.greatestFiniteMagnitude, choice = angle, dest = 0, force = 0.8
        for b in balls where !b.down && legal(b.id) {
            for (k,p) in pockets.enumerated() {
                let dx = p.0-b.x, dy = p.1-b.y, dist = max(1,hypot(dx,dy))
                let gx = b.x - dx/dist*20, gy = b.y - dy/dist*20
                let cx = gx-cue.x, cy = gy-cue.y, leg = max(1,hypot(cx,cy))
                let align = (cx*dx+cy*dy)/(leg*dist)
                let blockers = balls.filter { o in
                    guard !o.down && o.id != 0 && o.id != b.id else { return false }
                    func crosses(_ x: Double,_ y: Double,_ ex: Double,_ ey: Double) -> Bool {
                        let ux = ex-x, uy = ey-y
                        let t = ((o.x-x)*ux+(o.y-y)*uy)/max(1,ux*ux+uy*uy)
                        return t > 0 && t < 1 && hypot(x+t*ux-o.x,y+t*uy-o.y)<20
                    }
                    return crosses(cue.x,cue.y,gx,gy) || crosses(b.x,b.y,p.0,p.1)
                }.count
                let cost = leg*0.4 + dist + (1-align)*520 + Double(blockers)*950
                if cost < best {
                    best = cost; choice = atan2(cy,cx); dest = k
                    force = min(1,max(0.36,(leg+dist)/(max(0.28,align)*1150)))
                }
            }
        }
        angle = choice + sin(Double(turns*11+level))*Double(4-level)*0.012; power = force; called = dest; shoot()
    }
    func finalize() {
        moving = false
        let own = grouped.map { human ? $0 : !$0 }
        let correctFirst = first == 8 ? blackLegalAtStart : (own.map { belongs(first,$0) } ?? (first > 0 && first != 8))
        let foul = pots.contains(0) || !correctFirst || (!railAfter && pots.isEmpty)
        if pots.contains(8) {
            let success = !foul && blackLegalAtStart && blackPocket == called
            outcome = human == success ? .won : .lost
            note = success ? "黑八入指定袋" : "黑八失误"; return
        }
        if grouped == nil, !foul, let made = pots.first(where:{ $0 != 0 }) { grouped = human == (made < 8) }
        let keeps = grouped.map { group in pots.contains { belongs($0,human ? group : !group) } } ?? false
        if foul || !keeps { human.toggle() }
        if balls[0].down { returnCue() }
        hand = foul; aiDelay = 65
        note = foul ? "犯规 · 自由球" : (keeps ? "进球 · 连杆" : "换手")
    }
    func simulate() {
        for _ in 0..<2 {
            for a in balls.indices where !balls[a].down {
                var b = balls[a]; b.x += b.vx*0.5; b.y += b.vy*0.5
                if let pocket = pockets.firstIndex(where:{ hypot($0.0-b.x,$0.1-b.y)<18.4 }) {
                    tone(b.id == 0 ? 95 : 145, 0.07, voice: 2)
                    b.down = true; b.vx = 0; b.vy = 0; pots.append(b.id)
                    if b.id == 8 { blackPocket = pocket }
                } else {
                    if b.x < 98 || b.x > 862 { b.x = min(862,max(98,b.x)); b.vx *= -0.90; if first >= 0 { railAfter = true } }
                    if b.y < 126 || b.y > 413 { b.y = min(413,max(126,b.y)); b.vy *= -0.90; if first >= 0 { railAfter = true } }
                }
                balls[a] = b
            }
            for a in balls.indices where !balls[a].down {
                for j in (a+1)..<balls.count where !balls[j].down {
                    var b = balls[a], d = balls[j]
                    let dx = d.x-b.x, dy = d.y-b.y, dist = max(0.001,hypot(dx,dy))
                    guard dist < 20 else { continue }
                    let nx = dx/dist, ny = dy/dist, overlap = (20-dist)*0.5
                    b.x -= nx*overlap; b.y -= ny*overlap; d.x += nx*overlap; d.y += ny*overlap
                    let impulse = ((b.vx-d.vx)*nx + (b.vy-d.vy)*ny)*0.975
                    if impulse > 0 {
                        b.vx -= nx*impulse; b.vy -= ny*impulse; d.vx += nx*impulse; d.vy += ny*impulse
                        if b.id == 0 && first < 0 { first = d.id; tone(650,0.028,voice: 1) }
                    }
                    balls[a] = b; balls[j] = d
                }
            }
        }
        var rolling = false
        for a in balls.indices where !balls[a].down {
            balls[a].vx *= 0.991; balls[a].vy *= 0.991
            if hypot(balls[a].vx,balls[a].vy) < 0.06 { balls[a].vx = 0; balls[a].vy = 0 } else { rolling = true }
        }
        if !rolling { finalize() }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        if moving { simulate(); return }
        if !human { aiDelay -= 1; if aiDelay <= 0 { chooseCPU() }; return }
        if i.held.contains(.left) { angle -= 0.009 }
        if i.held.contains(.right) { angle += 0.009 }
        if i.held.contains(.up) { power = min(1,power+0.008) }
        if i.held.contains(.down) { power = max(0.03,power-0.008) }
        if i.pressed.contains(.alt) { called = (called+1)%6 }
        if placedWithMouse {
            if !i.held.contains(.click) && !i.pressed.contains(.click) { placedWithMouse = false }
            return
        }
        if hand && i.pressed.contains(.click) {
            placedWithMouse = true; clicking = false
            if validSpot(i.x,i.y) { balls[0] = Orb(id:0,x:i.x,y:i.y); hand = false }
            return
        }
        if i.held.contains(.click) || i.pressed.contains(.click) {
            if i.x.isFinite && i.y.isFinite { angle = atan2(i.y-balls[0].y,i.x-balls[0].x) }
            clicking = true
        } else if clicking { clicking = false; shoot(); return }
        if i.pressed.contains(.action) { clicking = false; shoot() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x142420); c.rect(48,84,864,372,0x2E221E); c.rect(54,89,852,362,0x97694B)
        c.rect(67,99,826,340,0x315D49); c.rect(86,114,788,311,0x23725A)
        for row in 0..<15 { c.line(90,120+Double(row)*21,870,120+Double(row)*21,1,0xC7DBC1,0.06) }
        for n in 1...7 { let x = 85.0+Double(n)*99; c.circle(x,94,2.5,0xDFD1A0); c.circle(x,444,2.5,0xDFD1A0) }
        for (k,p) in pockets.enumerated() { c.circle(p.0,p.1,21,0xB89A69); c.circle(p.0,p.1,17,0x19221F)
            if k == called { c.circle(p.0,p.1,5,0xE4AE56) }
        }
        let cue = balls[0], dx = cos(angle), dy = sin(angle)
        if !moving && human {
            c.context.saveGState(); c.context.clip(to:CGRect(x:83,y:112,width:794,height:316))
            for n in 1...18 { let l = Double(n)*12; c.circle(cue.x+dx*l,cue.y+dy*l,1.5,0xDCE8C0,0.68) }
            c.line(cue.x-dx*15,cue.y-dy*15,cue.x-dx*130,cue.y-dy*130,5,0xB99569)
            c.line(cue.x-dx*14,cue.y-dy*14,cue.x-dx*21,cue.y-dy*21,4,0xE9DDC4)
            c.context.restoreGState()
        }
        for b in balls where !b.down {
            let ink = inks[b.id <= 8 ? b.id : b.id-8]
            c.circle(b.x+2,b.y+3,10.5,0x163A31,0.7); c.circle(b.x,b.y,10,b.id > 8 ? 0xF0E5C9 : ink)
            if b.id > 8 { c.context.saveGState(); c.context.addEllipse(in:CGRect(x:b.x-10,y:b.y-10,width:20,height:20)); c.context.clip()
                c.rect(b.x-10,b.y-5,20,10,ink); c.context.restoreGState() }
            if b.id > 0 { c.circle(b.x,b.y,5.4,0xFBF0D7); c.text("\(b.id)",b.x-(b.id > 9 ? 4.8 : 2.3),b.y-5.1,8,0x24242B) }
            c.circle(b.x-4,b.y-5,2.1,0xFFFFFF,0.72)
        }
        c.text(note,65,467,17,0xE6D8B6); c.text(human ? "你的球权" : "对手球权",345,468,16,0xB5D5B7)
        c.text("力度",650,469,14,0xD9C7A4); c.rect(700,475,175,6,0x49574B); c.rect(700,475,175*power,6,0xE3B766)
        p16HUD(c,"八球台球",level,score,grouped.map { $0 ? "实色球" : "花色球" } ?? "开放球台",0xEBBA72); p16Result(c,outcome)
    }
}
