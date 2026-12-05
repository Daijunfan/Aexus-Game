import Foundation
import OldGamesArcadeCore

let shadowRoofCart = Cartridge("pack04-13","忍者龙剑传","Ninja Gaiden","平台冒险",
    "←→移动，↑起跳。顶住壁面可抓墙，再按↑蹬壁；主键挥刀，副键耗术力投风魔镖。收集灯笼，斩破尽头的封印。",
    make: { ShadowRoof($0) }, demo: { t in
        var held: Set<Button> = [.right]
        var pressed: Set<Button> = []
        if t == 31 || t == 100 { pressed.insert(.up) }
        if t == 15 || t == 68 { pressed.insert(.alt) }
        if t%32 < 14 { held.insert(.action) }
        return InputFrame(held: held,pressed: pressed)
    })

private final class ShadowRoof: ArcadeGame, ArcadeAudioSource {
    private let chips = PlatformChips()
    func drainAudioEvents() -> [ArcadeTone] { chips.drain() }

    struct Roof { var x,y,w: Double }
    struct Guard { var x,y,home: Double; var hp,stun: Int }
    struct Dart { var x,y,vx,vy: Double; var life: Int; var friendly: Bool }
    let stage: Int
    var roofs: [Roof] = [], guards: [Guard] = [], darts: [Dart] = [], lamps: [Roof] = []
    var x = 75.0, y = 399.0, vx = 0.0, vy = 0.0, facing = 1.0, wall = 0.0
    var grounded = false
    var health = 5, ki = 6, seal = 4, swing = 0, immune = 0, kick = 0, clock = 0
    var score = 0, outcome = Outcome.playing
    var stateKey: String { "\(Int(x)),\(Int(y)),\(health),\(ki),\(seal),\(guards.map(\.hp)),\(darts.count),\(score)" }
    init(_ level: Int) {
        stage = min(3,max(1,level))
        let rise = Double(stage-1)*15
        roofs = [Roof(x:0,y:420,w:360), Roof(x:408,y:350-rise,w:175), Roof(x:653,y:299-rise,w:173),
                 Roof(x:897,y:389,w:222), Roof(x:1176,y:312-rise,w:145), Roof(x:1392,y:264-rise,w:180),
                 Roof(x:1634,y:333,w:380)]
        seal = 3+stage
        for (i,b) in roofs.enumerated() {
            if i != 4 { guards.append(Guard(x:b.x+b.w*0.68,y:b.y-18,home:b.x+b.w*0.68,hp:i==6 ? 4 : 2,stun:0)) }
            if i%2==0 { lamps.append(Roof(x:b.x+b.w*0.44,y:b.y-54,w:0)) }
        }
    }
    func wound() {
        guard immune == 0 else { return }
        health -= 1; immune = 98
        if health <= 0 { outcome = .lost }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1; immune = max(0,immune-1); kick = max(0,kick-1); swing = max(0,swing-1)
        let dx = (f.held.contains(.right) ? 1.0 : 0)-(f.held.contains(.left) ? 1.0 : 0)
        if kick == 0 {
            vx = dx*2.65
            if dx != 0 { facing = dx }
        }
        if f.pressed.contains(.up) {
            if wall != 0 { vx = -wall*3.55; facing = -wall; vy = -6.4; kick = 12; chips.note(386,0.07,1) }
            else if grounded { vy = -6.6 }
        }
        if f.pressed.contains(.alt) && ki >= 2 {
            chips.note(978,0.12,2); ki -= 2; darts.append(Dart(x:x+facing*18,y:y-4,vx:facing*4.7,vy:0,life:106,friendly:true))
        }
        if swing == 0 && (f.held.contains(.action) || f.pressed.contains(.action)) { swing = 32; chips.note(148,0.05,3) }
        let oldX = x, oldY = y
        x = min(1995,max(10,x+vx)); y += vy; vy = min(7.4,vy+0.13)
        grounded = false; wall = 0
        for b in roofs {
            if x+9 <= b.x || x-9 >= b.x+b.w { continue }
            if oldY+17 <= b.y+0.2 && y+17 >= b.y && vy >= 0 {
                grounded = true; y = b.y-17; vy = 0
            } else if y+16 > b.y && oldX+9 <= b.x+0.1 {
                x = b.x-9; if dx>0 { wall = 1 }
            } else if y+16 > b.y && oldX-9 >= b.x+b.w-0.1 {
                x = b.x+b.w+9; if dx<0 { wall = -1 }
            }
        }
        if wall != 0 { vy = min(vy,0.35) }
        if y>555 { outcome = .lost; return }
        if swing >= 21 {
            let count = lamps.count
            lamps.removeAll { abs($0.x-(x+facing*20))<45 && abs($0.y-y)<52 }
            ki = min(16,ki+(count-lamps.count)*4); score += (count-lamps.count)*60
            if swing == 26 && abs(x+facing*29-1945)<44 && abs(y-299)<43 { seal -= 1; score += 100; chips.note(220,0.2,0) }
        }
        for i in guards.indices where guards[i].hp>0 {
            guards[i].stun = max(0,guards[i].stun-1)
            guards[i].x = guards[i].home+sin(Double(clock)/75+Double(i))*30
            let gx = guards[i].x, gy = guards[i].y
            if swing>=21 && abs(x+facing*26-gx)<37 && abs(y-gy)<37 && guards[i].stun == 0 {
                guards[i].hp -= 1; guards[i].stun = 33; score += 70
            } else if abs(gx-x)<17 && abs(gy-y)<28 && guards[i].stun==0 { wound() }
            if guards[i].hp>0 && abs(x-gx)<445 && (clock+i*42)%(246-stage*26)==0 {
                let len = max(1,hypot(x-gx,y-gy))
                darts.append(Dart(x:gx,y:gy,vx:(x-gx)*1.65/len,vy:(y-gy)*1.65/len,life:225,friendly:false))
            }
        }
        for i in darts.indices {
            darts[i].x += darts[i].vx; darts[i].y += darts[i].vy; darts[i].life -= 1
            let d = darts[i]
            if d.friendly {
                for g in guards.indices where guards[g].hp>0 && abs(d.x-guards[g].x)<20 && abs(d.y-guards[g].y)<23 {
                    guards[g].hp -= 2; score += 90; darts[i].life = 0; break
                }
                if abs(d.x-1945)<22 && abs(d.y-300)<31 { seal -= 1; score += 80; darts[i].life = 0 }
            } else if abs(d.x-x)<15 && abs(d.y-y)<21 {
                if swing<21 { wound() } else { score += 30 }
                darts[i].life = 0
            }
        }
        darts.removeAll { $0.life <= 0 }
        if seal<=0 && outcome == .playing { outcome = .won; score += health*125 }
    }
    func draw(_ c: Canvas) {
        let cam = min(1100,max(0,x-295))
        let sky: UInt32 = stage == 1 ? 0x22233f : (stage == 2 ? 0x41304c : 0x193445)
        c.rect(0,0,960,540,sky); c.circle(762-cam*0.065,127,47,0xffd9a9)
        for i in 0..<16 {
            let bx = Double(i*92)-cam*0.28
            let by = 269+Double((i*31)%93)
            c.rect(bx-29,by,58,540-by,0x35374e)
            for t in 0..<3 {
                let ty = by-Double(t*15)
                c.line(bx-42+Double(t*6),ty+8,bx,ty-5,5,0x35374e)
                c.line(bx,ty-5,bx+42-Double(t*6),ty+8,5,0x35374e)
            }
        }
        for b in roofs {
            let bx = b.x-cam
            c.rect(bx,b.y,b.w,545-b.y,0x322e40); c.rect(bx,b.y+12,b.w,7,0x925457)
            c.rect(bx,b.y,b.w,6,0xabb0b9)
            for j in 0..<Int(b.w/24) { c.line(bx+Double(j*24),b.y+5,bx+Double(j*24)+7,b.y+12,3,0x686277) }
            for j in 0..<Int(b.w/60) {
                let wx = bx+Double(j*60)+24
                c.rect(wx,b.y+48,17,29,0x92625e); c.rect(wx+7,b.y+48,3,29,0x423646)
            }
        }
        for l in lamps {
            let lx = l.x-cam
            c.line(lx,l.y-15,lx,l.y-5,2,0xffd5a2); c.circle(lx,l.y,10,0xef786a); c.rect(lx-6,l.y-10,12,3,0xffc188)
        }
        for g in guards where g.hp>0 {
            let sx = g.x-cam
            c.line(sx-5,g.y+7,sx-11,g.y+18,5,0x242434); c.line(sx+3,g.y+7,sx+9,g.y+18,5,0x242434)
            c.rect(sx-10,g.y-7,20,19,g.stun>0 ? 0xf9bd99 : 0xae4953); c.circle(sx,g.y-12,8,0x534052)
            c.line(sx-12,g.y-12,sx+13,g.y-12,4,0xb1a3ad)
        }
        let sx = x-cam
        if immune == 0 || immune%12<8 {
            c.line(sx-facing*4,y+6,sx-facing*12,y+16,6,0x141e31)
            c.line(sx+facing*3,y+5,sx+facing*9,y+(wall == 0 ? 17 : 3),6,0x17334c)
            c.rect(sx-8,y-9,16,21,0x376789); c.circle(sx+facing*2,y-14,8,0x23374f)
            c.rect(sx-4,y-16,11,3,0xffdcab)
            c.line(sx-facing*4,y-16,sx-facing*24,y-12+sin(Double(clock)/8)*4,3,0xe76157)
            if swing>=21 {
                let a = Double(swing-21)/11*2.7-1.35
                c.line(sx+facing*5,y-2,sx+facing*(17+cos(a)*35),y+sin(a)*34,4,0xf5eeda)
            }
        }
        for d in darts {
            let s = d.x-cam, a = Double(clock)/5
            for j in 0..<4 {
                let angle = a+Double(j)*Double.pi/2
                c.line(s,d.y,s+cos(angle)*9,d.y+sin(angle)*9,3,d.friendly ? 0xa9eff3 : 0xffad6a)
            }
        }
        c.rect(1921-cam,274,48,59,0x6d4658); c.circle(1945-cam,293,19,0xd07065)
        c.text("封",1935-cam,280,20,0xffe5bc)
        c.rect(0,0,960,50,0x171c2c); c.text("龍剣伝  /  城楼 \(stage)",22,10,22,0xffd5a2)
        c.text("体力   \(health)",354,14,17,0xe6a9aa); c.text("忍术   \(ki)",525,14,17,0x9bdada)
        c.text("封印   \(max(0,seal))",696,14,17,0xf6c68b)
    }
}
