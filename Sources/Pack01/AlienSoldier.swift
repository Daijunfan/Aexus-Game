import Foundation
import OldGamesArcadeCore

enum P01AlienCard {
    static let card = Cartridge("pack01-13", "异形战将", "Alien Soldier", "横版射击",
        "左右移动，上键升空，下键急停悬浮或解除。行动键瞄准头目射击，副键切换脉冲、散射和穿甲枪。点击可定向射击。连续摧毁三个异形核心。", make: { AlienRush($0) }, demo: { t in
            var h: Set<Button> = [.action]
            var p: Set<Button> = []
            if t < 68 { h.insert(.right) }
            if t == 10 { p.insert(.up) }
            if t == 33 { p.insert(.down) }
            if t == 53 { p.insert(.alt) }
            return InputFrame(held: h, pressed: p)
        })
}

private final class AlienRush: ArcadeGame, ArcadeAudioSource {
    private var audio = P01Notes()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }
    let level: Int
    var x = 148.0, y = 443.0, vy = 0.0, aimX = 1.0, aimY = 0.0
    var hover = false
    var weapon = 0, boss = 0, clock = 0, hp = 8, inv = 0, cooldown = 0, flash = 0
    var core = 0, heat = 0, lock = 0
    var friendly: [P01Bolt] = [], hostile: [P01Bolt] = []
    var score = 0, outcome = Outcome.playing
    init(_ n: Int) { level = max(1, min(n, 3)); core = 24 + level * 7 }
    var stateKey: String { "\(boss),\(core),\(hp),\(Int(x)),\(Int(y)),\(hover),\(weapon),\(score),\(friendly.count),\(heat)" }
    var creature: Int { (boss + level - 1) % 3 }
    var center: P01Point {
        let t = Double(clock)
        switch creature {
        case 0: return .init(x: 762 + 43*cos(t/99), y: 270 + 91*sin(t/81))
        case 1: return .init(x: 688 + 100*cos(t/94), y: 351 - 45*abs(sin(t/64)))
        default: return .init(x: 739 + 60*sin(t/72), y: 213 + 75*cos(t/86))
        }
    }
    func reset() {
        x = 148; y = 443; vy = 0; hp = 8; inv = 0; weapon = 0; heat = 0; lock = 0; audio = P01Notes()
        boss = 0; core = 24 + level * 7; clock = 0; score = 0; outcome = .playing
        friendly.removeAll(); hostile.removeAll(); hover = false; cooldown = 0; flash = 0
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { reset() }; return }
        clock += 1; inv = max(0, inv-1); flash = max(0, flash-1)
        cooldown = max(0, cooldown-1); lock = max(0, lock-1)
        if clock % 4 == 0 { heat = max(0, heat-1) }
        if i.pressed.contains(.alt) { weapon = (weapon + 1) % 3; audio.note(413 + 106*Double(weapon),0.075,0.12,0) }
        if i.pressed.contains(.down), y < 442 { hover.toggle(); vy = 0 }
        if i.pressed.contains(.up), y >= 442 || hover { vy = -6.8; hover = false }
        if !hover {
            x = p01Clamp(x + (i.held.contains(.right) ? 2.7 : 0) - (i.held.contains(.left) ? 2.7 : 0), 38, 896)
            vy = min(8, vy + 0.119); y = p01Clamp(y + vy, 88, 443)
            if y >= 443 { vy = 0 }
        }
        let target = center
        let pointer = i.held.contains(.click) || i.pressed.contains(.click)
        let aim = p01Vector((pointer ? i.x : target.x) - x, (pointer ? i.y : target.y) - (y - 27))
        aimX = aim.x; aimY = aim.y
        if (pointer || i.held.contains(.action) || i.pressed.contains(.action)), cooldown == 0, lock == 0 {
            let spread = weapon == 1 ? [-0.13, 0, 0.13] : [0.0]
            for a in spread {
                friendly.append(.init(x: x + 13*aim.x, y: y - 27 + 13*aim.y,
                    dx: (aim.x*cos(a)-aim.y*sin(a))*8, dy: (aim.x*sin(a)+aim.y*cos(a))*8,
                    power: weapon == 2 ? 4 : 1))
            }
            audio.note([740, 273, 113][weapon],0.045,0.09,weapon)
            cooldown = [9, 23, 34][weapon]
            heat += [4, 7, 11][weapon]
            if heat >= 60 { lock = 100; heat = 55 }
        }
        var next: [P01Bolt] = []
        for var s in friendly {
            s.x += s.dx; s.y += s.dy
            if hypot(s.x-target.x, s.y-target.y) < 46 {
                core -= s.power; score += 8*s.power; flash = 6
            } else if (-16...976).contains(s.x), (48...520).contains(s.y) { next.append(s) }
        }
        friendly = next
        if core <= 0 {
            audio.note(87,0.27,0.19,3); boss += 1; score += 800; friendly.removeAll(); hostile.removeAll()
            if boss == 3 { outcome = .won; return }
            core = 24 + level*7 + boss*10; clock = 0; hp = min(8, hp+2); inv = 90; heat = 0
            return
        }
        let period = 96 - 7*level - 4*boss
        if clock % period == 0 {
            let angle = atan2(y-23-target.y, x-target.x)
            let angles: [Double] = creature == 0 ? [-0.21, 0, 0.21] : creature == 1 ? [0] : [-0.38, -0.12, 0.12, 0.38]
            for a in angles {
                let v = creature == 1 ? 3.2 : 2.25
                hostile.append(.init(x: target.x, y: target.y, dx: v*cos(angle+a), dy: v*sin(angle+a)))
            }
            if creature == 1 { hostile.append(.init(x: target.x, y: 429, dx: -3.6, dy: 0)) }
        }
        var threats: [P01Bolt] = []
        for var s in hostile {
            s.x += s.dx; s.y += s.dy
            if abs(s.x-x)<16, abs(s.y-(y-23))<22 {
                if inv == 0 { hp -= 1; inv = 65 }
            } else if (-12...972).contains(s.x), (48...495).contains(s.y) { threats.append(s) }
        }
        hostile = threats
        if hypot(x-target.x,y-24-target.y)<49, inv == 0 { hp -= 1; inv = 65 }
        if hp <= 0 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        let tint: UInt32 = [0xF7956B, 0xCAF79E, 0xC9ACFF][creature]
        c.rect(0,0,960,540,0x11152F)
        for j in 0..<52 {
            c.circle(Double((j*193+18)%956), Double((j*71)%338)+55, j%7 == 0 ? 2 : 1, 0xB7CCDB)
        }
        c.circle(266,158,68,0x383C63); c.circle(285,143,58,0x222745)
        for j in 0..<16 {
            let u = Double(j)*68 - 35
            let peak = Double((j*89)%120)
            p01Polygon(c,[.init(x:u-44,y:442),.init(x:u+10,y:282-peak),.init(x:u+65,y:442)],0x292B48)
            c.line(u,410,u+10,299-peak,3,0x49415E)
        }
        c.rect(0,444,960,50,0x32334C); c.rect(0,444,960,4,tint)
        for j in 0..<20 { let u=Double(j)*50; c.line(u,484,u+31,452,6,0x151B2F) }
        let b = center
        let shell: UInt32 = flash > 0 ? 0xFFF5CA : [0xA74C55,0x629069,0x816393][creature]
        for j in 0..<8 {
            let f = Double(j)/7
            switch creature {
            case 0:
                let ex=b.x + (f-0.5)*211, ey=b.y-99+22*cos(Double(clock)/22+f*4)
                p01Polygon(c,[.init(x:b.x,y:b.y+21),.init(x:ex,y:ey),.init(x:ex+11,y:ey+38)],shell)
            case 1:
                let sign = j%2 == 0 ? -1.0 : 1.0
                let knee=b.x+sign*(51+Double(j)*5)
                c.line(b.x,b.y,knee,b.y+15,11,shell); c.line(knee,b.y+15,knee+sign*20,441,8,0x96A77C)
            default:
                let a = Double(clock)/115 + f*5.6
                let ex=b.x+84*cos(a), ey=b.y+68*sin(a)
                c.line(b.x,b.y,ex,ey,5,shell); c.circle(ex,ey,13,0x4E3C6B); c.circle(ex,ey,5,tint)
            }
        }
        c.circle(b.x,b.y,50,0x111526); c.circle(b.x,b.y,44,shell)
        c.circle(b.x-7,b.y,29,0x3D293C); c.circle(b.x-12,b.y,17,tint); c.circle(b.x-18,b.y-4,6,0xFFFFE1)
        let shades: [Character:UInt32] = ["r":0xAF3947,"h":0xE36359,"g":0xD6B469,"s":0xFCE6AB,"b":0x527D9D,"n":0x27334E]
        if inv%12 < 8 {
            p01Sprite(c,["..rrr....","..rhggs..","..ggsss..","...gg....",".brrrbb..","brrhhsbb.","nnggggb..","..bbbb...","..gnnb...","..g..bb..",".nn..nnn."],x:x,y:y,size:4,facing:aimX >= 0 ? 1 : -1,colors:shades)
            c.line(x,y-25,x+aimX*29,y-25+aimY*29,8,0xAFC7CC)
        }
        if hover { c.circle(x-8,y+3,5,0x64E3E6); c.circle(x+9,y+3,5,0x64E3E6) }
        for s in friendly { c.line(s.x-s.dx,s.y-s.dy,s.x,s.y,4,0xB4FFEB) }
        for s in hostile { c.circle(s.x,s.y,7,0xC84A69); c.circle(s.x,s.y,3,0xFFE0AE) }
        c.rect(0,494,960,46,0x171829)
        let name = ["熔羽翼兽","装甲地蟹","轨道水母"][creature]
        c.text("\(name)  \(min(3,boss+1))/3",24,503,18,tint)
        c.rect(200,514,245,8,0x373044); c.rect(200,514,245*Double(max(0,core))/Double(24+level*7+boss*10),8,tint)
        c.text("热量",514,506,15,0xE3CAC3); c.rect(566,514,120,7,0x443748)
        c.rect(566,514,Double(heat)*2,7,lock > 0 ? 0xFE6666 : 0xFDB563)
        c.text("得分 \(score)",753,505,17,0xEEE4C9)
        let gun = ["脉冲","散射","穿甲"][weapon]
        p01Panel(c,"异形战将  /  ALIEN SOLDIER","装备  \(gun)       护甲  \(hp)       战区  0\(level)",tint)
        p01Outcome(c,outcome,"三枚异核已摧毁","装甲失去响应",tint)
    }
}
