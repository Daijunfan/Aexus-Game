import Foundation
import OldGamesArcadeCore

final class StarStocks: ArcadeGame, ArcadeAudioSource {
    private let sounds = ArenaSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.take() }
    struct Ledge {
        let x, width, top: Double
    }
    final class Pilot {
        var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0
        var percent = 0, stocks = 3, jumps = 1, hurt = 0, shield = 100.0
        var recovery = true, guardOn = false, facing = 1.0, safe = 0
        var action = 0, age = 0, struck = false, grounded = false
        var outsideArena: Bool {
            let outsideX = x < -65.0 || x > 1025.0
            let outsideY = y < -100.0 || y > 567.0
            return outsideX || outsideY
        }
        func spawn(_ at: Double) {
            x = at; y = 239; vx = 0; vy = 0; percent = 0; jumps = 1
            recovery = true; hurt = 0; guardOn = false; safe = 70; shield = 100
            action = 0; age = 0; struck = false; grounded = false
        }
    }
    let p = Pilot(), q = Pilot()
    let level: Int
    var score = 0, outcome = Outcome.playing, human = false
    var tick = 0, flash = 0, sparkX = 0.0, sparkY = 0.0
    init(_ value: Int) {
        level = min(3,max(1,value))
        p.spawn(407); q.spawn(553); p.safe = 0; q.safe = 0; q.facing = -1
    }
    var stateKey: String {
        [p,q].map { "\(arenaNumber($0.x)),\(arenaNumber($0.y)),\($0.percent),\($0.stocks),\($0.jumps),\($0.recovery),\($0.action),\(Int($0.shield))" }.joined(separator:"/")
    }
    var platforms: [Ledge] {
        let width = [610.0,530,455][level-1], glide = level >= 2 ? sin(Double(tick)/120)*72 : 0
        return [Ledge(x:480-width/2,width:width,top:375),
                Ledge(x:306+glide,width:115,top:275),Ledge(x:539-glide,width:115,top:275),
                Ledge(x:427,width:106,top:195-(level == 3 ? 34*sin(Double(tick)/105) : 0))]
    }
    func ai() -> ArenaPad {
        let d = p.x-q.x, face = d >= 0 ? 1.0 : -1.0
        let main = platforms[0], off = q.x < main.x || q.x > main.x+main.width
        if off && q.y > 312 {
            let rise = q.vy > 0 && q.y > 354
            return ArenaPad(dx:q.x < 480 ? 1 : -1, up:rise, alt:rise && q.jumps == 0)
        }
        let close = abs(d) < 87 && abs(p.y-q.y) < 64
        let timing = tick % (27-5*level) == 0
        return ArenaPad(dx:abs(d)>46 ? face : 0,up:q.grounded && p.y<q.y-49 && tick%20==0,
                        attack:close && timing,guarding:close && level >= 2 && p.action != 0 && tick%90<25)
    }
    func move(_ a: Pilot,_ pad: ArenaPad, _ deck: [Ledge]) {
        a.safe = max(0,a.safe-1); a.hurt = max(0,a.hurt-1)
        if a.action != 0 {
            a.age += 1
            if a.age > (a.action == 2 ? 37 : 23) { a.action = 0; a.age = 0 }
        }
        a.guardOn = a.hurt == 0 && a.grounded && pad.altHeld && !pad.up && a.action == 0 && a.shield > 2
        if a.hurt == 0 {
            if abs(pad.dx) > 0.1 { a.facing = pad.dx }
            if a.guardOn { a.shield = max(0,a.shield-0.37) }
            else {
                a.shield = min(100,a.shield+0.11)
                a.vx += pad.dx * (a.grounded ? 0.64 : 0.24)
                if pad.up && pad.altHeld && a.recovery {
                    sounds.cue(720,0.09,2); a.recovery = false; a.vy = -8.7; a.vx = pad.dx*3
                    a.action = 3; a.age = 0; a.struck = false
                } else if pad.up && (a.grounded || a.jumps > 0) {
                    if !a.grounded { a.jumps -= 1 }
                    a.vy = a.grounded ? -7.8 : -7.1
                }
                if pad.attack && a.action == 0 {
                    a.action = abs(pad.dx)>0.5 || pad.down ? 2 : 1; a.age = 0; a.struck = false
                }
            }
            a.vx *= a.grounded ? 0.85 : 0.94
            a.vx = min(5,max(-5,a.vx))
        } else { a.vx *= 0.993 }
        let old = a.y
        a.vy = min(12,a.vy+0.205)
        a.x += a.vx; a.y += a.vy; a.grounded = false
        if a.vy >= 0 {
            var highest = Double.infinity
            for (index,s) in deck.enumerated() where a.x >= s.x-5 && a.x <= s.x+s.width+5 && old <= s.top+0.3 && a.y >= s.top {
                if index == 0 || !pad.down { highest = min(highest,s.top) }
            }
            if highest.isFinite { a.y = highest; a.vy = 0; a.grounded = true; a.jumps = 1; a.recovery = true }
        }
    }
    func hit(_ a: Pilot,_ b: Pilot) {
        guard a.action != 0 && !a.struck && b.safe == 0 && a.hurt == 0 else { return }
        let strong = a.action == 2, vertical = a.action == 3
        let start = strong ? 13 : 4
        guard a.age >= start && a.age < start+9 else { return }
        let dx = (b.x-a.x)*a.facing
        guard (vertical ? abs(dx)<54 : (dx > -18 && dx < (strong ? 92 : 69))) && abs(a.y-b.y)<67 else { return }
        sounds.cue(b.guardOn ? 840 : (strong ? 146 : 288),0.08,1)
        a.struck = true; sparkX = b.x; sparkY = b.y-40; flash = 14
        if b.guardOn {
            b.shield = max(0,b.shield-(strong ? 32 : 14)); b.vx += a.facing*2
            if b.shield < 3 { b.hurt = 65; b.guardOn = false }
            return
        }
        b.percent += strong ? 18 : (vertical ? 12 : 8)
        let power = Double(b.percent)/19 + (strong ? 3.6 : 1.5)
        b.vx = a.facing*min(19,power); b.vy = -min(11,2+power*(vertical ? 1.25 : 0.53))
        b.hurt = min(72,14+b.percent/4); b.action = 0; b.grounded = false
        if a === p { score += strong ? 180 : 80 }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        human = human || ArenaPad.partnerJoined(i)
        tick += 1; flash = max(0,flash-1)
        let deck = platforms, rival = human ? ArenaPad(i,second:true) : ai()
        move(p,ArenaPad(i,second:false),deck); move(q,rival,deck)
        if tick%2 == 0 { hit(p,q); hit(q,p) } else { hit(q,p); hit(p,q) }
        let falls: [Pilot] = [p, q].filter(\.outsideArena)
        for a in falls {
            sounds.cue(107,0.19,2)
            a.stocks -= 1
            if a === q { score += 500 }
        }
        if p.stocks == 0 && q.stocks == 0 {
            for a in [p,q] {
                a.stocks = 1; a.spawn(a === p ? 414 : 546); a.percent = 200
            }
        } else if p.stocks == 0 { outcome = .lost }
        else if q.stocks == 0 { outcome = .won }
        else { for a in falls { a.spawn(a === p ? 414 : 546) } }
    }
    func drawPilot(_ c: Canvas,_ a: Pilot) {
        let g = c.context, first = a === p
        let body: UInt32 = first ? 0xe87348 : 0x6daf9e, trim: UInt32 = first ? 0xffdc92 : 0xb8f7d8
        if a.safe > 0 && (a.safe/7)%2 == 0 { c.circle(a.x,a.y-31,39,trim,0.24) }
        g.saveGState(); g.translateBy(x:a.x,y:a.y); g.scaleBy(x:a.facing,y:1)
        c.line(-16,-6,-25,-4,10,0x29334c); c.line(5,-7,17,-3,10,0x29334c)
        if first {
            PackFighterArt.polygon(c,[(-23,-21),(-48,-45),(-41,-16),(-29,-11)],0xf7b875)
            c.circle(-3,-29,22,body); c.circle(5,-53,20,body)
            PackFighterArt.polygon(c,[(-14,-61),(-17,-86),(-1,-68),(9,-70),(24,-83),(22,-57)],body)
            c.rect(4,-56,18,10,0x32354c); c.rect(8,-54,11,3,0xa6efff)
            c.line(-16,-40,7,-38,7,trim)
        } else {
            PackFighterArt.polygon(c,[(-20,-18),(-26,-48),(-10,-69),(12,-68),(25,-52),(20,-22),(4,-12)],body)
            c.rect(-2,-51,23,11,0x263749); c.circle(13,-45,3,0xffe4a5)
            c.line(-14,-61,-20,-77,4,trim); c.circle(-20,-78,4,0xffedae)
            c.rect(-19,-33,9,14,trim)
        }
        let stretch = a.action == 0 ? 0.0 : max(0,1-abs(Double(a.age-(a.action == 2 ? 14 : 5)))/9)
        c.line(6,-30,22+stretch*45,-29-stretch*6,10,trim)
        if a.action == 3 { c.line(-6,-4,-18,16,9,0xf9b948); c.circle(-14,16,6,0xffdf8b) }
        g.restoreGState()
        if a.guardOn { c.circle(a.x,a.y-37,33+a.shield*0.13,trim,0.47) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x364376)
        c.circle(792,135,67,0xdeaea8); c.line(695,150,887,124,7,0xffdeb5,0.8)
        for n in 0..<54 {
            let x = Double((n*137+31)%958), y = Double((n*79+21)%380)
            c.circle(x,y,n%6==0 ? 2 : 1,0xffe9ba)
        }
        for n in 0..<6 {
            let x = Double(180*n)
            PackFighterArt.polygon(c,[(x-90,472),(x+40,340+Double(n%3)*21),(x+180,475)],0x565680)
        }
        for (j,s) in platforms.enumerated() {
            let d = j == 0 ? 62.0 : 20.0
            PackFighterArt.polygon(c,[(s.x,s.top),(s.x+s.width,s.top),(s.x+s.width-20,s.top+d*0.6),(s.x+s.width*0.52,s.top+d),(s.x+23,s.top+d*0.5)],0x704e75)
            c.rect(s.x,s.top-3,s.width,7,0xffc789); c.rect(s.x+8,s.top+4,s.width-16,5,0xd58477)
        }
        drawPilot(c,p); drawPilot(c,q)
        if flash > 0 { for j in 0..<8 { let a = Double(j)*Double.pi/4; c.line(sparkX+cos(a)*9,sparkY+sin(a)*9,sparkX+cos(a)*29,sparkY+sin(a)*29,3,0xffe6a2) } }
        arenaBanner(c,name:"明星大乱斗  /  STAR STOCKS",score:"浮岛 \(level)      \(human ? "P1 × P2" : "P1 × CPU")",hint:"方向移动 · 上跳／再跳 · 攻击／方向＋攻击重击 · 副键盾 · 上＋副键回场")
        c.text("FOX   \(p.percent)%   ×\(p.stocks)",47,449,27,0xffda9d)
        c.text("BOT   \(q.percent)%   ×\(q.stocks)",665,449,27,0xb9f8dc)
    }
}
