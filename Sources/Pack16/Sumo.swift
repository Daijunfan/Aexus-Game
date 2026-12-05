import Foundation
import OldGamesArcadeCore

let p16game15 = Cartridge("pack16-15", "相扑", "Sumo", "体育竞技",
    "方向键走位，主键突推。贴身趁对手失衡用副键抛投，拉开时按副键加方向侧闪。将对手推出土俵，先得两本取胜。第二玩家按 WASD 或 F/G 加入。", make: { Dohyo(level: $0) }, demo: { t in
        if t < 42 { return InputFrame(held:[.right],pressed:t == 33 ? [.action] : []) }
        if t < 76 { return InputFrame(held:[.up,.right],pressed:t == 44 ? [.alt] : []) }
        return InputFrame(held:[.right],pressed:t == 90 ? [.action] : [])
    })

private final class Dohyo: SportsAudioBank, ArcadeGame {
    struct Rikishi {
        var x, y: Double
        var vx = 0.0, vy = 0.0, facing = 0.0, stamina = 1.0
        var cooldown = 0, burst = 0, stagger = 0, dodge = 0
    }
    var red = Rikishi(x:-53,y:0)
    var navy = Rikishi(x:53,y:0,facing:.pi)
    let level: Int
    var redWins = 0, blueWins = 0, touches = 0, rest = 0, aiBeat = 0
    var duo = false
    var notice = "はっけよい   •   开始", intent = "观察", impact = 0
    var dustX = 0.0, dustY = 0.0
    var outcome = Outcome.playing
    var score: Int { redWins*100 + touches*4 }
    var stateKey: String {
        "\(redWins):\(blueWins):\(touches),\(Int(red.x)),\(Int(red.y)),\(Int(navy.x)),\(Int(navy.y)),\(Int(red.stamina*100)),\(red.burst),\(navy.stagger)"
    }
    init(level: Int) { self.level = min(3,max(1,level)) }
    func shove(_ f: inout Rikishi) {
        guard f.cooldown == 0 && f.stamina >= 0.24 && f.stagger == 0 else { return }
        f.stamina -= 0.23; f.cooldown=48; f.burst=15
        f.vx += cos(f.facing)*3.6; f.vy += sin(f.facing)*3.6
    }
    func throwOrSlip(_ f: inout Rikishi,_ g: inout Rikishi,_ dx: Double,_ dy: Double) -> Bool {
        guard f.cooldown == 0 && f.stamina >= 0.30 && f.stagger == 0 else { return false }
        f.cooldown=58; f.stamina -= 0.28
        let dist=hypot(f.x-g.x,f.y-g.y), a=atan2(g.y-f.y,g.x-f.x)
        if dist < 56 {
            let flank=cos(a - g.facing)
            if g.stagger > 0 || g.burst > 0 || g.stamina < 0.44 || flank > -0.25 {
                let side=dx*sin(a)-dy*cos(a) >= 0 ? -1.0 : 1.0
                let cast = a + side*2.2
                g.vx=cos(cast)*11.5; g.vy=sin(cast)*11.5; g.stagger=40; g.burst=0
                f.vx=cos(a)*1.6; f.vy=sin(a)*1.6
                return true
            }
            f.stagger=21
        } else {
            let len=hypot(dx,dy)
            let a = len > 0.01 ? atan2(dy,dx) : f.facing + .pi/2
            f.vx=cos(a)*5.5; f.vy=sin(a)*5.5; f.dodge=13
        }
        return false
    }
    func move(_ f: inout Rikishi,_ dx: Double,_ dy: Double) {
        let friction = f.stagger > 0 ? 0.944 : 0.87
        f.vx *= friction; f.vy *= friction
        let n=hypot(dx,dy)
        if f.stagger == 0 && n > 0.01 {
            let pace = (f.burst > 0 ? 0.19 : 0.14) * min(1.0, n)
            f.vx += pace*dx/n; f.vy += pace*dy/n
        }
        f.x += f.vx; f.y += f.vy
        f.stamina = min(1,f.stamina+(n < 0.1 ? 0.0036 : 0.0020))
        f.burst=max(0,f.burst-1); f.cooldown=max(0,f.cooldown-1)
        f.dodge=max(0,f.dodge-1); f.stagger=max(0,f.stagger-1)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if rest > 0 {
            rest -= 1
            if rest == 0 {
                red=Rikishi(x:-53,y:0); navy=Rikishi(x:53,y:0,facing:.pi)
                aiBeat=0; intent="观察"; notice="再开一番"
            }
            return
        }
        let guest: Set<Button> = [.p2Left, .p2Right, .p2Up, .p2Down, .p2Action, .p2Alt]
        if !input.held.isDisjoint(with: guest) || !input.pressed.isDisjoint(with: guest) { duo = true }
        let dx = (input.held.contains(.right) ? 1.0 : 0) - (input.held.contains(.left) ? 1.0 : 0)
        let dy = (input.held.contains(.down) ? 1.0 : 0) - (input.held.contains(.up) ? 1.0 : 0)
        var p=red, q=navy
        let a=atan2(q.y-p.y,q.x-p.x), d=hypot(q.x-p.x,q.y-p.y)
        if p.burst == 0 { p.facing=a }; if q.burst == 0 { q.facing=a + .pi }
        if input.pressed.contains(.alt) {
            if throwOrSlip(&p,&q,dx,dy) { touches += 1; notice="上手投！"; impact=18; dustX=q.x; dustY=q.y }
        } else if input.pressed.contains(.action) { shove(&p) }
        aiBeat += 1
        let interval = 135-level*21
        let beat=aiBeat % interval
        let lean=sin(Double(aiBeat)/62.0) * (level == 1 ? 0.12 : 0.56)
        var ax = -cos(a)+lean*sin(a), ay = -sin(a)-lean*cos(a)
        if hypot(q.x,q.y) > 128 && level >= 2 { ax -= q.x/90; ay -= q.y/90 }
        if beat > interval-24 { intent="沉腰蓄势"; ax *= 0.15; ay *= 0.15 }
        else { intent = d > 64 ? "逼近" : "贴身" }
        if !duo && d < 75 && beat == 0 { shove(&q) }
        if !duo && level >= 2 && beat == interval/2 && d < 54 && (p.burst > 0 || p.stamina < 0.40) {
            if throwOrSlip(&q,&p,ax,ay) { notice="对手反投！"; impact=18; dustX=p.x; dustY=p.y }
        }
        if duo {
            ax = (input.held.contains(.p2Right) ? 1.0 : 0) - (input.held.contains(.p2Left) ? 1.0 : 0)
            ay = (input.held.contains(.p2Down) ? 1.0 : 0) - (input.held.contains(.p2Up) ? 1.0 : 0)
            intent = "二号选手"
            if input.pressed.contains(.p2Alt) {
                if throwOrSlip(&q,&p,ax,ay) { notice="靛方反投"; impact=18; dustX=p.x; dustY=p.y }
            } else if input.pressed.contains(.p2Action) { shove(&q) }
        }
        move(&p,dx,dy); move(&q,ax,ay)
        let gap=hypot(q.x-p.x,q.y-p.y)
        if gap < 44 {
            let nx = gap > 0.01 ? (q.x-p.x)/gap : 1, ny = gap > 0.01 ? (q.y-p.y)/gap : 0
            let overlap=(44-gap)*0.5
            p.x -= nx*overlap; p.y -= ny*overlap; q.x += nx*overlap; q.y += ny*overlap
            if p.burst > 0 && q.dodge == 0 {
                q.vx += nx*6.2; q.vy += ny*6.2; q.stagger=16; q.stamina=max(0,q.stamina-0.19)
                p.burst=0; touches += 1; impact=16; notice="突き押し   •   突推"
            }
            if q.burst > 0 && p.dodge == 0 {
                p.vx -= nx*(4.0+Double(level)*0.8); p.vy -= ny*(4.0+Double(level)*0.8)
                p.stagger=16; p.stamina=max(0,p.stamina-0.19); q.burst=0; impact=16; notice="对手突推"
            }
            dustX=(p.x+q.x)/2; dustY=(p.y+q.y)/2
        }
        if impact == 16 || impact == 18 { tone(112, 0.085, voice: 2) }
        red=p; navy=q
        impact=max(0,impact-1)
        let pr=hypot(p.x,p.y), qr=hypot(q.x,q.y)
        if max(pr,qr) >= 158 {
            tone(249, 0.18, voice: 1)
            if qr > pr { redWins += 1; notice = "红方一本" } else { blueWins += 1; notice = "靛方一本" }
            if redWins == 2 || blueWins == 2 { outcome = redWins == 2 ? .won : .lost }
            else { rest=110 }
        }
    }
    func fighter(_ c: Canvas,_ f: Rikishi,_ belt: UInt32) {
        let x=448+f.x*1.47,y=280+f.y*0.99
        let fx=cos(f.facing),fy=sin(f.facing),sx = -fy,sy=fx
        c.circle(x+3,y+9,26,0x7D573D,0.32)
        for side in [-1.0,1.0] {
            c.circle(x+side*sx*15-fx*10,y+side*sy*12-fy*6+7,7,0x97694E)
        }
        c.circle(x,y,26,0xAD7355); c.circle(x-2,y-2,24,0xE0A77C)
        c.line(x+sx*22,y+sy*18,x-sx*22,y-sy*18,8,belt)
        c.line(x-fx*7,y-fy*7,x-fx*21,y-fy*18,7,belt)
        for side in [-1.0,1.0] {
            let reach = f.burst > 0 ? 30.0 : 16.0
            c.line(x+side*sx*18,y+side*sy*13,x+fx*reach+side*sx*19,y+fy*reach+side*sy*16,9,0xCE926D)
            c.circle(x+fx*reach+side*sx*19,y+fy*reach+side*sy*16,5.6,0xEDB68C)
        }
        c.circle(x+fx*6,y+fy*6-5,13.5,0x46382F)
        c.circle(x+fx*11,y+fy*10-4,9.5,0xCB926E)
        c.circle(x+fx*3,y+fy*3-7,10,0x332E29); c.circle(x-fx*6,y-fy*7-6,4.8,0x332E29)
    }
    func draw(_ c: Canvas) {
        c.rect(0,48,960,492,0x313F40)
        for r in 0..<4 { for k in 0..<35 {
            let x=Double(k*29+r*4),y=Double(65+r*12)
            c.circle(x,y,4,0x958474); c.rect(x-6,y+3,12,5,k.isMultiple(of:3) ? 0x74665F : 0x4B5A5C)
        } }
        c.rect(62,119,778,333,0x987451); c.rect(70,124,760,316,0xC69B6F)
        for i in 0..<84 {
            let a=Double(i)*2*Double.pi/84
            let x=448+cos(a)*233,y=280+sin(a)*159
            c.line(x,y,x-sin(a)*11,y+cos(a)*7,7,0x77583F)
            c.line(x,y-2,x-sin(a)*11,y+cos(a)*7-2,5,0xE6C99A)
        }
        for k in 0..<105 {
            let x=82+Double((k*131)%731),y=132+Double((k*71)%301)
            c.line(x,y,x+3,y,1,0xB28C65)
        }
        c.line(403,261,403,299,4,0xFAE6BE); c.line(493,261,493,299,4,0xFAE6BE)
        if red.y < navy.y { fighter(c,red,0xAA423D); fighter(c,navy,0x334D70) }
        else { fighter(c,navy,0x334D70); fighter(c,red,0xAA423D) }
        if impact > 0 {
            for k in 0..<7 {
                let a=Double(k)*0.91, r=Double(17-impact)*2.1
                c.circle(448+dustX*1.47+cos(a)*r,280+dustY*0.99+sin(a)*r,2,0xFAE6C4,Double(impact)/18)
            }
        }
        c.text("红",91,148,19,0x802E2A); c.text("靛",772,148,19,0x2F4967)
        c.rect(76,454,760,62,0x223234)
        c.text("红方体力",92,465,14,0xEDCDC1); c.rect(92,494,150,6,0x625E55); c.rect(92,494,red.stamina*150,6,0xEE9072)
        c.text(notice,286,468,19,0xF4E6BB)
        c.text("对手  ·  \(intent)",621,465,14,0xCFDBDE); c.rect(621,494,170,6,0x51616B); c.rect(621,494,navy.stamina*170,6,0x86AAC4)
        p16HUD(c,"相扑",level,score,"三番胜负     红 \(redWins)    —    \(blueWins) 靛",0xC59566)
        p16Result(c,outcome)
    }
}
