import Foundation
import OldGamesArcadeCore

let dreamPuffCart = Cartridge("pack04-12", "星之卡比", "Kirby's Adventure", "平台冒险",
    "左右移动，↑跳跃或连续鼓气悬浮。按住主键吸入，松开后再按吐星；↓复制火焰或飞刃。收集三颗梦星，进入星门。", make: { DreamPuff($0) }, demo: { t in
        var held: Set<Button> = [.right]
        if t < 52 || t > 84 { held.insert(.action) }
        let jump = t == 59 || t == 86
        if jump { held.insert(.up) }
        return InputFrame(held: held, pressed: jump ? [.up] : (t == 85 ? [.action] : []))
    })

private final class DreamPuff: ArcadeGame, ArcadeAudioSource {
    private let chips = PlatformChips()
    func drainAudioEvents() -> [ArcadeTone] { chips.drain() }

    struct Shelf { var x, y, w: Double }
    struct Critter { var x, y, home: Double; var kind: Int; var live = true }
    struct Spark { var x, y, speed: Double; var ttl: Int; var kind: Int }
    let stage: Int
    let end: Double
    var shelves: [Shelf] = [], foes: [Critter] = [], shots: [Spark] = []
    var stars: [Shelf] = []
    var x = 78.0, y = 390.0, vy = 0.0, face = 1.0
    var ground = false, inhaling = false
    var breaths = 5, hearts = 4, mouth = 0, power = 0, immunity = 0, cooldown = 0, ticks = 0
    var score = 0, outcome = Outcome.playing
    var stateKey: String { "\(Int(x)),\(Int(y)),\(mouth),\(power),\(hearts),\(breaths),\(stars.count),\(foes.filter(\.live).count),\(score)" }
    init(_ level: Int) {
        stage = min(3, max(1, level))
        end = 1690 + 190 * Double(stage)
        let gap = 95 + Double(stage * 23)
        shelves = [Shelf(x: 0,y: 447,w: 455), Shelf(x: 455+gap,y: 439,w: 472),
                   Shelf(x: 1005+2*gap,y: 450,w: end+65-(1005+2*gap)),
                   Shelf(x: 275,y: 367,w: 128), Shelf(x: 715,y: 337-Double(stage*9),w: 154),
                   Shelf(x: 998+gap,y: 366,w: 120), Shelf(x: end-255,y: 338,w: 132)]
        stars = [Shelf(x: 335,y: 335,w: 0), Shelf(x: 803,y: shelves[4].y-37,w: 0), Shelf(x: end-195,y: 299,w: 0)]
        for (i,s) in shelves.prefix(3).enumerated() {
            for j in 0..<(stage == 3 ? 3 : 2) {
                let fx = s.x + 118 + Double(j)*123
                foes.append(Critter(x: fx,y: s.y-13,home: fx,kind: 1+(i+j)%3))
            }
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1
        immunity = max(0,immunity-1)
        cooldown = max(0,cooldown-1)
        let dx = (f.held.contains(.right) ? 1.0 : 0) - (f.held.contains(.left) ? 1.0 : 0)
        if dx != 0 { face = dx }
        let wasGround = ground
        if f.pressed.contains(.up) && (ground || breaths > 0) {
            if ground { vy = -5.9 } else { vy = -4.45; breaths -= 1 }
            chips.note(325+Double(breaths)*39,0.08,1)
        }
        let oldY = y
        x = min(end+18,max(16,x + dx * (mouth > 0 ? 1.42 : 2.02)))
        vy = min(7.2,vy+0.105)
        y += vy
        if y < 79 { y = 79; vy = max(0,vy) }
        ground = false
        if vy >= 0 {
            for s in shelves where x > s.x-6 && x < s.x+s.w+6 && oldY+15 <= s.y+0.1 && y+15 >= s.y {
                y = s.y-15; vy = 0; ground = true; breaths = 5; break
            }
        }
        if y > 550 { outcome = .lost; return }
        if mouth > 0 && (f.pressed.contains(.down) || f.pressed.contains(.alt)) {
            power = mouth == 3 ? 0 : mouth
            score += 40; mouth = 0; cooldown = 20; chips.note(831,0.17,2)
        }
        if f.pressed.contains(.alt) && mouth == 0 && !f.pressed.contains(.down) && cooldown == 0 { power = 0 }
        if f.pressed.contains(.action) && mouth > 0 && cooldown == 0 {
            shots.append(Spark(x:x+face*19,y:y,speed:face*4.8,ttl:130,kind:3))
            mouth = 0; cooldown = 24; chips.note(533,0.12,0)
        } else if power != 0 && f.held.contains(.action) && cooldown == 0 {
            shots.append(Spark(x:x+face*15,y:y,speed:face*(power == 1 ? 2.9 : 4.1),ttl:power == 1 ? 33 : 98,kind:power))
            cooldown = power == 1 ? 15 : 31
        }
        inhaling = mouth == 0 && power == 0 && cooldown == 0 && f.held.contains(.action)
        for i in foes.indices where foes[i].live {
            let distance = (foes[i].x-x)*face
            if inhaling && distance > -9 && distance < 134 && abs(foes[i].y-y) < 63 {
                foes[i].x += (x-foes[i].x)*0.045
                foes[i].y += (y-foes[i].y)*0.057
                if abs(x-foes[i].x)<18 {
                    chips.note(262,0.10,1); mouth = foes[i].kind; foes[i].live = false; inhaling = false; cooldown = 12; score += 75
                }
            } else {
                let target = foes[i].home+sin(Double(ticks)/86+Double(i))*35
                foes[i].x += min(0.8,max(-0.8,target-foes[i].x))
                if immunity == 0 && abs(foes[i].x-x)<24 && abs(foes[i].y-y)<23 {
                    hearts -= 1; immunity = 118; power = 0; mouth = 0; vy = -2.2
                    if hearts <= 0 { outcome = .lost; return }
                }
            }
        }
        for i in shots.indices {
            shots[i].x += shots[i].speed; shots[i].ttl -= 1
            for j in foes.indices where foes[j].live && abs(foes[j].x-shots[i].x)<24 && abs(foes[j].y-shots[i].y)<34 {
                foes[j].live = false; score += 125; shots[i].ttl = 0; break
            }
        }
        shots.removeAll { $0.ttl <= 0 }
        let before = stars.count
        stars.removeAll { abs($0.x-x)<25 && abs($0.y-y)<35 }
        score += 250*(before-stars.count)
        if before>stars.count { chips.note(987,0.16,2) }
        if stars.isEmpty && x > end-27 && ground { outcome = .won; score += 500+hearts*100 }
        if !wasGround && ground { cooldown = max(0,cooldown-2) }
    }
    func star(_ c: Canvas,_ sx: Double,_ sy: Double,_ size: Double,_ color: UInt32) {
        for i in 0..<5 {
            let a = Double(i)*2*Double.pi/5-Double.pi/2
            c.line(sx,sy,sx+cos(a)*size,sy+sin(a)*size,size*0.50,color)
        }
        c.circle(sx,sy,size*0.48,color)
    }
    func draw(_ c: Canvas) {
        let cam = min(end-844,max(0,x-313))
        let sky: UInt32 = stage == 1 ? 0x92e8f4 : (stage == 2 ? 0xf9c4cd : 0x9b9cde)
        c.rect(0,0,960,540,sky)
        for i in 0..<12 {
            let hx = Double(i)*155-cam*0.21
            c.circle(hx,450,126,i%2==0 ? 0xb8e5c4 : 0x90cfd1)
            c.circle(hx,158+Double(i%3)*26,30,0xfff9ee,0.80)
            c.circle(hx+31,168+Double(i%3)*26,23,0xfff9ee,0.80)
        }
        for s in shelves {
            let sx = s.x-cam
            c.rect(sx,s.y,s.w,23,0xac694d)
            if s.w>400 { c.rect(sx,s.y+22,s.w,100,0xc78664) }
            c.rect(sx,s.y,s.w,9,0x58a764)
            for i in 0..<Int(s.w/23) { c.circle(sx+13+Double(i*23),s.y+5,7,0x78ce72) }
        }
        c.rect(end-cam-23,381,46,69,0xb34789); c.circle(end-cam,382,23,0xffeac3)
        star(c,end-cam,382,13,stars.isEmpty ? 0xffb637 : 0xb6a4a9)
        for s in stars { star(c,s.x-cam,s.y+sin(Double(ticks)/21)*2,15,0xffffff); star(c,s.x-cam,s.y,11,0xffbf32) }
        for e in foes where e.live {
            let sx = e.x-cam
            c.circle(sx-9,e.y+10,6,0x784448); c.circle(sx+8,e.y+10,6,0x784448)
            c.circle(sx,e.y,14,e.kind == 1 ? 0xf09544 : (e.kind == 2 ? 0x609dc7 : 0xcc834c))
            c.circle(sx+2,e.y+2,9,0xffdeb1); c.rect(sx-3,e.y-2,3,6,0x42304b); c.rect(sx+5,e.y-2,3,6,0x42304b)
            if e.kind == 1 { star(c,sx,e.y-15,8,0xffd569) }
            if e.kind == 2 { c.line(sx-11,e.y-13,sx+12,e.y-18,5,0xe2eff8) }
        }
        for s in shots { star(c,s.x-cam,s.y,s.kind == 1 ? 8 : 12,s.kind == 1 ? 0xff8540 : 0xffeb76) }
        let sx = x-cam
        if inhaling {
            for i in 0..<5 {
                let d = Double((i*23+120-ticks%120)%120)
                c.line(sx+face*(24+d),y+sin(d/19)*d*0.21,sx+face*(31+d),y+sin(d/19)*d*0.21,2,0xffffef)
            }
        }
        if immunity%12 < 8 || immunity == 0 {
            let r = mouth>0 ? 22.0 : (ground ? 16.0 : 18.0)
            c.circle(sx-8,y+11,8,0xcd4776); c.circle(sx+9,y+11,8,0xe45586)
            c.circle(sx,y-1,r,0xf98eb8); c.circle(sx-face*13,y,7,0xffb4d2)
            c.rect(sx+face*4-2,y-9,3,8,0x32264b); c.rect(sx+face*11-2,y-9,3,8,0x32264b)
            c.circle(sx+face*11,y+3,inhaling ? 6 : 2,0x852e57)
            if power != 0 { star(c,sx,y-r,9,power == 1 ? 0xff973a : 0x74dad8) }
        }
        c.rect(0,0,960,49,0x423451)
        c.text("DREAM LAND   /   0\(stage)",22,11,20,0xffe6b1)
        c.text("梦星  \(3-stars.count)/3",330,13,17,0xffeb89)
        c.text("气息  \(breaths)/5",481,13,17,0xaff8df)
        let ability = mouth>0 ? "已吸入" : (power == 1 ? "火焰" : (power == 2 ? "飞刃" : "吸入"))
        c.text(ability,634,13,17,0xffc3dd)
        for i in 0..<hearts { c.circle(831+Double(i)*21,24,7,0xf88eb7) }
    }
}
