import Foundation
import OldGamesArcadeCore

enum AfterHours {
    static let games: [Cartridge] = [
        Cartridge("pack01-09", "荒野双枪", "Wild Guns", "横版射击", "左右侧移，鼠标瞄准或上下切换锁定，点击或行动键连射，副键向移动方向翻滚。打掉枪手，再击碎蒸汽装甲车。", make: { WestShowdown($0) }, demo: { t in
            InputFrame(held: t < 57 ? [.right, .action] : [.action], pressed: t == 65 ? [.alt] : [], x: 175, y: 184)
        }),
        Cartridge("pack01-10", "电梯大战", "Elevator Action", "横版射击", "左右移动，电梯中按住上或下换层。门前按副键拿档案并短暂藏身。行动键射击，到底层右侧乘车撤离。", make: { SpyLift($0) }, demo: { t in
            InputFrame(held: t < 77 ? [.right] : [.action], pressed: t == 75 ? [.alt] : [])
        }),
        Cartridge("pack01-11", "机械战警大战终结者", "RoboCop Versus The Terminator", "横版射击", "左右推进，上键跳过地火，行动键开火，副键切换连发手枪与离子炮。离子弹破盾，摧毁所有炮台后进入出口。", make: { ChromePatrol($0) }, demo: { t in
            InputFrame(held: [.right, .action], pressed: t == 18 ? [.alt] : (t == 78 ? [.up] : []))
        }),
        Cartridge("pack01-12", "机甲战士雷诺斯", "Target Earth", "横版射击", "整备时左右选主武器，行动键出击。方向键机动，鼠标瞄准，行动键或点击射击，副键张开护盾拦弹。护送运输船穿越封锁线。", make: { CarrierGuard($0) }, demo: { t in
            InputFrame(held: t > 3 ? [.right, .up, .action] : [], pressed: t == 1 ? [.right] : (t == 3 ? [.action] : []), x: 810, y: 220)
        })
    ]
}

private func edge(_ i: InputFrame, _ b: Button) -> Bool { i.pressed.contains(b) }
private func active(_ i: InputFrame, _ b: Button) -> Bool { i.held.contains(b) || edge(i,b) }
private func bound(_ x: Double, _ lo: Double, _ hi: Double) -> Double { min(hi, max(lo,x)) }
private func axis(_ i: InputFrame, _ a: Button, _ b: Button) -> Double {
    (active(i,b) ? 1.0 : 0.0) - (active(i,a) ? 1.0 : 0.0)
}
private func cross(_ c: Canvas, _ x: Double, _ y: Double, _ color: UInt32) {
    for s in [-1.0, 1.0] {
        c.line(x+5*s,y,x+14*s,y,2,color)
        c.line(x,y+5*s,x,y+14*s,2,color)
    }
    c.circle(x,y,2,color)
}
private func readout(_ c: Canvas, _ tag: String, _ detail: String, _ color: UInt32) {
    c.rect(0,0,960,43,0x101622)
    c.rect(0,41,960,2,color)
    c.text(tag,20,9,19,color)
    c.text(detail,355,11,16,0xeee9d9)
}
private func finishCard(_ c: Canvas, _ outcome: Outcome, _ won: String, _ lost: String) {
    guard outcome != .playing else { return }
    c.rect(228,205,504,96,0x0c111c,0.94)
    c.rect(228,205,504,3,outcome == .won ? 0x80efbb : 0xf27673)
    c.text(outcome == .won ? won : lost,255,232,28,0xffedb5)
}
private class AHToneQueue: ArcadeAudioSource {
    private var events: [ArcadeTone] = []
    func tone(_ frequency: Double, _ duration: Double, _ voice: Int = 0) {
        if events.count < 12 { events.append(ArcadeTone(frequency,duration,0.14,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let ready = events
        events.removeAll(keepingCapacity:true)
        return ready
    }
}
private struct RoundAH {
    var x: Double, y: Double, vx: Double, vy: Double
    var power: Int = 1
}
private final class WestShowdown: AHToneQueue, ArcadeGame {
    struct Bandit {
        var x: Double, y: Double, hp: Int, phase: Int
    }
    let level: Int
    let dusk: UInt32
    var score = 0, outcome = Outcome.playing
    var tick = 0, hp = 4, roll = -32, reload = 0, inv = 0, cylinder = 12
    var px = 390.0, aimX = 480.0, aimY = 240.0, drift = 1.0
    var raiders: [Bandit] = []
    var shots: [(Double,Int)] = []
    var boss = 0, bossStarted = false
    var aimLock = -1
    var lastMouseX = 480.0, lastMouseY = 270.0
    init(_ n: Int) {
        level = min(3,max(1,n))
        dusk = [UInt32(0xd99a69),0xbc7c71,0x647ba5][level-1]
        super.init()
        for j in 0..<(3+level) {
            raiders.append(Bandit(x: 175+Double(j%4)*191, y: j.isMultiple(of: 2) ? 184 : 278,
                                  hp: 3+level, phase: j*45))
        }
        if raiders.count > 4 { raiders[4].x = 272; raiders[4].y = 221 }
        if raiders.count > 5 { raiders[5].x = 575; raiders[5].y = 244 }
    }
    var bossX: Double { 480+sin(Double(tick)*0.009)*220 }
    var stateKey: String { "\(Int(px)):\(hp):\(cylinder):\(raiders.map(\.hp)):\(boss):\(score)" }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        let dir = axis(i,.left,.right)
        if dir != 0 { drift = dir }
        if roll <= -32 && (edge(i,.alt) || edge(i,.secondary)) { roll = 36 }
        roll = max(-32, roll-1); inv = max(0,inv-1)
        px = bound(px + (roll > 0 ? drift*4.6 : dir*2.3),44,916)
        if i.x != lastMouseX || i.y != lastMouseY || active(i,.click) { aimLock = -1 }
        lastMouseX = i.x; lastMouseY = i.y
        if edge(i,.up) || edge(i,.down) {
            let count = max(1,raiders.count)
            let delta = edge(i,.up) ? 1 : -1
            aimLock = aimLock < 0 ? 0 : (aimLock + delta + count) % count
        }
        if aimLock >= 0, !raiders.isEmpty {
            let target = raiders[min(aimLock,raiders.count-1)]
            aimX=target.x; aimY=target.y
        } else if aimLock >= 0 && bossStarted { aimX=bossX; aimY=238 }
        else { aimX = bound(i.x,10,950); aimY = bound(i.y,54,490) }
        reload = max(0,reload-1)
        if reload == 0 && (active(i,.action) || active(i,.click)) && roll <= 0 {
            tone(142,0.045,2); cylinder -= 1; reload = 9
            if let k = raiders.indices.first(where: { abs(aimX-raiders[$0].x)<28 && abs(aimY-raiders[$0].y)<31 }) {
                raiders[k].hp -= 1; score += 15
                if raiders[k].hp <= 0 { raiders.remove(at:k); score += 100; tone(458,0.09) }
            } else if bossStarted && abs(aimX-bossX)<57 && abs(aimY-238)<47 {
                boss -= 1; score += 22
                if boss <= 0 { outcome = .won; score += 600; return }
            }
            if cylinder == 0 { cylinder = 12; reload = 54 }
        }
        for b in raiders where (tick+b.phase) % (258-16*level) == 0 { shots.append((px,100-6*level)) }
        if raiders.isEmpty && !bossStarted { bossStarted = true; boss = 20+4*level; tone(71,0.32,2) }
        if level == 3 && bossStarted && tick.isMultiple(of:270) {
            for lane in 0..<7 where lane != (tick/270)%7 { shots.append((90+Double(lane)*128,124)) }
        }
        if bossStarted && tick % (144-14*level) == 0 {
            shots.append((px,94)); if level > 1 { shots.append((bound(px+100*drift,30,930),103)) }
        }
        for k in shots.indices {
            shots[k].1 -= 1
            if shots[k].1 == 0 && abs(shots[k].0-px)<45 && roll <= 0 && inv == 0 {
                hp -= 1; inv = 96
                if hp == 0 { outcome = .lost }
            }
        }
        shots.removeAll { $0.1 < -12 }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,dusk)
        c.circle(764,116,46,0xffdab1)
        for k in 0..<9 {
            let x = Double(k)*119
            c.line(x-60,230,x+60,106+Double(k%3)*15,54,0x885d64)
            c.line(x+60,116,x+119,222,52,0x99706c)
        }
        c.rect(0,305,960,235,0xbc895e)
        for k in 0..<4 {
            let x = 69+Double(k)*203, h = Double(k%2)*16
            c.rect(x,148+h,157,166-h,0x784f3e)
            for b in 0..<14 { c.rect(x+Double(b)*11,150+h,2,154-h,0xa2754c) }
            c.rect(x-8,137+h,173,12,0x573e3c)
            c.rect(x+20,161+h,117,28,0x473642)
            c.text(["SALOON","ASSAY","DEPOT","HOTEL"][k],x+35,164+h,14,0xffddb0)
            c.rect(x+22,210,40,68,0x382e36); c.rect(x+88,213,45,94,0x382e36)
            c.rect(x-10,273,175,10,0xce9b62)
        }
        for k in 0..<7 { let y=330+Double(k*k)*4; c.line(0,y,960,y,2,0xa57856) }
        for b in raiders {
            c.rect(b.x-14,b.y-8,28,34,0x593d54); c.circle(b.x,b.y-12,11,0xf7c091)
            c.rect(b.x-20,b.y-22,40,5,0x432d32); c.rect(b.x-10,b.y-31,20,11,0x5f4040)
            c.rect(b.x+4,b.y,18,5,0xced5ce); c.rect(b.x-12,b.y+25,Double(b.hp)*4,3,0xffcf68)
        }
        if bossStarted {
            let x=bossX
            for s in [-1.0,1.0] {
                for off in [0.0,26.0] { c.line(x+22*s,256,x+(56+off)*s,293,10,0x404955); c.circle(x+(56+off)*s,293,11,0x343342) }
            }
            c.rect(x-51,208,102,53,0x596775); c.rect(x-45,215,90,12,0x95a0a0)
            c.circle(x,242,18,0x412f37); c.circle(x,242,10,0xff9e51)
        }
        for (x,t) in shots {
            let radius=Double(max(5,t/3+7))
            c.circle(x,456,radius,t>0 ? 0xf25848 : 0xffd35a,0.6)
            cross(c,x,456,0xffe9aa)
        }
        let y = roll>0 ? 451.0 : 426.0
        c.circle(px+4,494,26,0x785544,0.5)
        if roll > 0 { c.circle(px,y+15,27,0x2e454b); c.line(px-19,y+18,px+27,y+6,8,0xf4b768) }
        else {
            c.line(px-9,y+21,px-18,y+60,12,0x393641); c.line(px+10,y+22,px+19,y+61,13,0x393641)
            c.rect(px-19,y-8,38,43,inv>0 ? 0xf1c371 : 0x32706b); c.rect(px-19,y+20,38,7,0x6f4132)
            c.circle(px,y-20,16,0xcb9664); c.rect(px-30,y-31,60,8,0x533942); c.rect(px-16,y-45,32,16,0x815444)
            c.line(px+8,y-2,px+27,y-19,9,0xc99464); c.rect(px+20,y-31,12,18,0x404950)
            if reload>5 && reload<10 { c.line(px+26,y-30,aimX,aimY,1,0xffe5a5,0.7) }
        }
        cross(c,aimX,aimY,0xffefab)
        readout(c,["CARSON CITY","SILVER GULCH","IRON DEPOT"][level-1],"生命 \(hp)     弹巢 \(cylinder)/12     赏金 \(score)",0xffcb78)
        finishCard(c,outcome,"赏金到账 · 街区肃清","决斗失利")
    }
}

private final class SpyLift: AHToneQueue, ArcadeGame {
    let level: Int
    let stops = [105.0,192.0,279.0,366.0,453.0]
    var files: [Int:Double] = [:]
    var floor = 0, car = 0.0, target = 0, riding = false
    var px = 92.0, face = 1.0
    var tick = 0, hidden = 0, cooldown = 0, hp = 3, blink = 0, score = 0
    var outcome = Outcome.playing
    var stunned = Array(repeating:0,count:5)
    var darts: [RoundAH] = []
    init(_ n: Int) {
        level = min(3,max(1,n))
        super.init()
        files = [0:232,2:level == 2 ? 794 : 206,3:level == 3 ? 188 : 765]
        if level >= 2 { files[1] = 760 }
        if level == 3 { files[4] = 257 }
    }
    func agent(_ f: Int) -> Double { 480+sin(Double(tick)*0.006 + Double(f)*1.61 + Double(level))*341 }
    var stateKey: String { "\(Int(px)):\(floor):\(target):\(files.keys.sorted()):\(hp):\(stunned.map{$0>0}):\(score)" }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; blink=max(0,blink-1); hidden=max(0,hidden-1); cooldown=max(0,cooldown-1)
        for f in stunned.indices { stunned[f] = max(0,stunned[f]-1) }
        if riding {
            let diff=Double(target)-car
            if abs(diff) < 0.013 { car=Double(target); floor=target; riding=false }
            else { car += diff.sign == .minus ? -0.012 : 0.012 }
        } else if hidden == 0 {
            let dir=axis(i,.left,.right)
            if dir != 0 { face=dir }
            px = bound(px+dir*1.87,40,915)
            if abs(px-480)<41 {
                let shift = Int(axis(i,.up,.down))
                if shift != 0 { target=min(4,max(0,floor+shift)); riding=target != floor; if riding { px=480; tone(294,0.1,1) } }
            }
            if edge(i,.alt) || edge(i,.secondary) {
                if let x=files[floor],abs(px-x)<42 {
                    files.removeValue(forKey:floor); score+=350; hidden=70; tone(784,0.12); tone(988,0.17,1)
                } else if [204.0,760.0].contains(where:{abs(px-$0)<46}) { hidden=110 }
            }
            if active(i,.action) && cooldown == 0 && abs(agent(floor)-px)<450 && (agent(floor)-px)*face >= 0 {
                if stunned[floor]==0 { score+=20 }
                stunned[floor]=240; cooldown=36; tone(166,0.04,2)
            }
            if floor==4 && px>855 && files.isEmpty { outcome = .won; score+=700; return }
        }
        for f in stops.indices where stunned[f] == 0 && !riding && f==floor && hidden==0 {
            if (tick+f*27) % (244-34*level) == 0 {
                let x=agent(f); darts.append(RoundAH(x:x,y:stops[f]-20,vx:x<px ? 2.3 : -2.3,vy:0))
            }
        }
        for k in darts.indices {
            darts[k].x += darts[k].vx
            if !riding && hidden==0 && blink==0 && abs(darts[k].x-px)<13 && abs(darts[k].y-(stops[floor]-20))<10 {
                hp-=1; blink=180; darts[k].x = -100
                if hp<=0 { outcome = .lost }
            }
        }
        darts.removeAll{$0.x < 0 || $0.x > 960}
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172c39)
        for f in stops.indices {
            let y=stops[f]
            c.rect(16,y-60,928,60,f.isMultiple(of:2) ? 0x354453 : 0x454653)
            c.rect(16,y,421,9,0x9b9e91); c.rect(523,y,421,9,0x9b9e91)
            for w in 0..<8 {
                let x=25.0+Double(w)*118
                c.rect(x,y-48,59,33,0x202d41); c.rect(x+3,y-45,53,27,0x688095)
                c.line(x+32,y-44,x+32,y-18,2,0x242e3e)
            }
            for x in [204.0,760.0] {
                c.rect(x-22,y-52,44,52,0x26343b); c.rect(x-18,y-49,36,49,0x577479); c.circle(x+11,y-21,2,0xf4cd84)
            }
            if let x=files[f] {
                c.rect(x-21,y-54,42,54,0x963c3d)
                c.rect(x-15,y-47,30,14,0x542b36); c.text("FILE",x-12,y-46,10,0xffdb91)
                c.rect(x+10,y-25,6,3,0xffdb91)
            }
            c.text("0\(5-f)",535,y-48,17,0xbfb99b)
            if stunned[f]==0 {
                let x=agent(f)
                c.rect(x-7,y-28,14,18,0x244151); c.circle(x,y-35,7,0xdeaa8a)
                c.rect(x-11,y-40,22,4,0x272e3b)
                c.line(x-4,y-11,x-8,y-1,4,0x252b36); c.line(x+3,y-11,x+7,y-1,4,0x252b36)
            }
        }
        c.rect(437,43,86,419,0x17252f)
        for rail in [450.0,510.0] { c.line(rail,43,rail,462,2,0x7d8490) }
        let cy=stops[0]+87*car
        c.rect(438,cy-61,84,7,0xd0ae6d); c.rect(438,cy-54,4,52,0x968866)
        c.rect(518,cy-54,4,52,0x968866); c.rect(438,cy-2,84,6,0xe5c481)
        let y = riding ? cy : stops[floor]
        if hidden==0 {
            c.rect(px-9,y-27,18,17,blink>0 ? 0xffe8a7 : 0xb94541); c.circle(px,y-35,8,0xf4c39a)
            c.rect(px-11,y-42,22,4,0xdb844f); c.rect(px-7,y-47,14,6,0xdb844f)
            c.line(px-4,y-11,px-7,y-2,5,0x252e3e); c.line(px+4,y-11,px+9,y-2,5,0x252e3e)
            c.line(px,y-24,px+17*face,y-23,4,0x202e35)
            if cooldown>28 { c.line(px+18*face,y-23,px+100*face,y-23,2,0xffd88b) }
        } else { c.text("HIDE",px-14,y-27,10,0xffebac) }
        for d in darts { c.line(d.x,d.y,d.x-7*d.vx,d.y,3,0xfdaf74) }
        c.rect(845,434,75,15,0xe38551); c.rect(863,423,35,12,0xf0b47a)
        c.circle(862,450,7,0x182a32); c.circle(905,450,7,0x182a32)
        c.text(files.isEmpty ? "GETAWAY  →" : "GARAGE",820,478,15,0xc0c9ac)
        readout(c,["NIGHT OFFICE","THE EMBASSY","DOUBLE AGENT"][level-1],"档案剩余 \(files.count)      生命 \(hp)      情报 \(score)",0xe0b970)
        finishCard(c,outcome,"撤离成功 · 档案到手","特工被捕")
    }
}

private final class ChromePatrol: AHToneQueue, ArcadeGame {
    struct Sentry { var x: Double, health: Int, shield: Int, high: Bool }
    let level: Int, length: Double
    var turrets: [Sentry] = []
    var vents: [Double] = []
    var bullets: [RoundAH] = [], plasma: [RoundAH] = []
    var x=92.0, elevation=0.0, vy=0.0, face=1.0
    var hp=7, score=0, tick=0, inv=0, cooldown=0, ion=100, gun=0
    var outcome=Outcome.playing
    init(_ n: Int) {
        level=min(3,max(1,n)); length=1460+Double(level)*260
        super.init()
        for k in 0..<(2+level) {
            turrets.append(Sentry(x:465+Double(k)*310,health:5+level,shield:k+1,high:k.isMultiple(of:2) && level>1))
        }
        vents = level == 1 ? [690,1290] : (level == 2 ? [580,1030,1510] : [360,710,1090,1460,1830])
    }
    var stateKey: String { "\(Int(x)):\(Int(elevation)):\(gun):\(ion):\(hp):\(turrets.map(\.health)):\(turrets.map(\.shield)):\(score)" }
    func hurt() {
        if inv==0 { hp-=1; inv=140; if hp<=0 {outcome = .lost} }
    }
    func height(_ t: Sentry) -> Double { t.high ? 348 : 393 }
    func step(_ i: InputFrame) {
        guard outcome == .playing else {return}
        tick+=1; cooldown=max(0,cooldown-1); inv=max(0,inv-1)
        if tick.isMultiple(of:3) { ion=min(100,ion+1) }
        let d=axis(i,.left,.right)
        if d != 0 {face=d}
        x=bound(x+d*2.05,30,length)
        if edge(i,.alt) || edge(i,.secondary) {gun=1-gun; tone(gun==1 ? 480 : 269,0.09)}
        if edge(i,.up) && elevation==0 {vy=5.8}
        elevation=max(0,elevation+vy); vy=elevation>0 ? vy-0.15 : 0
        if active(i,.action) || active(i,.click) {
            if cooldown==0 && (gun==0 || ion>=19) {
                tone(gun==1 ? 86 : 172,gun==1 ? 0.15 : 0.045,2); if gun==1 {ion-=19}; cooldown=gun==0 ? 10 : 29
                bullets.append(RoundAH(x:x+18*face,y:393-elevation,vx:(gun==0 ? 8.4 : 5.5)*face,vy:0,power:gun==0 ? 1 : 3))
            }
        }
        for j in bullets.indices {
            bullets[j].x+=bullets[j].vx
            if let k=turrets.indices.first(where:{abs(turrets[$0].x-bullets[j].x)<21 && abs(height(turrets[$0])-bullets[j].y)<27}) {
                if turrets[k].shield>0 {
                    if bullets[j].power>1 {turrets[k].shield=max(0,turrets[k].shield-3); score+=12}
                } else {turrets[k].health-=bullets[j].power; score+=9}
                bullets[j].x = -10000
            }
        }
        bullets.removeAll{$0.x < 0 || $0.x > length+100}
        let destroyed=turrets.filter{$0.health<=0}.count; if destroyed>0 { tone(64,0.21,2) }; score+=destroyed*160; turrets.removeAll{$0.health<=0}
        for (k,t) in turrets.enumerated() where abs(t.x-x)<660 {
            if (tick+k*49) % (233-22*level)==0 {
                let dx=x-t.x, dy=393-elevation-height(t), dist=max(1,hypot(dx,dy))
                plasma.append(RoundAH(x:t.x,y:height(t),vx:dx/dist*2.45,vy:dy/dist*2.45))
            }
        }
        for j in plasma.indices {
            plasma[j].x+=plasma[j].vx; plasma[j].y+=plasma[j].vy
            if abs(plasma[j].x-x)<16 && abs(plasma[j].y-(395-elevation))<30 {hurt(); plasma[j].x = -9999}
        }
        plasma.removeAll{$0.x < 0 || $0.x>length+80 || $0.y < 0 || $0.y>480}
        for (j,v) in vents.enumerated() where (tick+61*j)%210<134 && abs(x-v)<27 && elevation<34 {hurt()}
        if x>=length-30 && turrets.isEmpty && outcome == .playing {outcome = .won; score+=650}
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x251d32)
        let cam=bound(x-260,0,length-900)
        c.circle(750-cam*0.08,135,56,0xce735b)
        for k in 0..<16 {
            let bx=Double(k)*104-cam*0.33
            let h=Double((k*73)%157)
            c.rect(bx,160+h,89,260,0x3e364b); c.rect(bx+12,143+h,46,18,0x4a3d52)
            for row in 0..<3 {for col in 0..<3 {c.rect(bx+10+Double(col)*23,180+h+Double(row)*22,12,5,0x977264)}}
        }
        for k in 0..<12 {
            let bx=Double(k)*207-cam*0.65
            c.rect(bx,288,12,135,0x272c3b); c.line(bx,288,bx+207,350,7,0x353242)
            c.line(bx,350,bx+207,288,7,0x353242)
        }
        c.rect(0,425,960,115,0x31313c)
        for k in 0..<36 {let bx=Double(k)*82-cam; c.rect(bx,425,78,9,0x777481); c.circle(bx+10,447,3,0x686773)}
        for (j,v) in vents.enumerated() {
            let bx=v-cam; c.rect(bx-25,424,50,10,0x100f1b)
            let hot=(tick+j*61)%210 < 134
            for k in 0..<5 {
                let h=(hot ? 30.0 : 4.0)+Double((tick/3+7*k)%17)
                c.line(bx-18+Double(k)*9,423,bx-15+Double(k)*9,423-h,7,hot ? 0xff8b44 : 0x796767)
            }
        }
        let exit=length-cam
        c.rect(exit-58,319,67,104,0x202431); c.rect(exit-52,321,53,7,turrets.isEmpty ? 0x94f9ad : 0xf3765d)
        for t in turrets {
            let bx=t.x-cam, y=height(t)
            c.rect(bx-22,y+10,44,425-y-10,0x4e4a56)
            c.circle(bx,y,23,0x7d8190); c.circle(bx,y,14,0x292c38); c.circle(bx,y,7,0xff5454)
            c.line(bx,y+3,bx+(t.x>x ? -32.0 : 32.0),y+6,8,0xb4aab0)
            if t.shield>0 {c.circle(bx,y,28,0x70dcec,0.27); c.rect(bx-18,y-32,Double(t.shield)*6,3,0x74e1e9)}
        }
        for b in bullets {c.line(b.x-cam,b.y,b.x-cam-b.vx*1.6,b.y,b.power>1 ? 6 : 3,b.power>1 ? 0x73f3f2 : 0xffcd78)}
        for p in plasma {c.circle(p.x-cam,p.y,5,0xff6458)}
        let bx=x-cam, by=425-elevation
        c.line(bx-6,by-23,bx-12,by-2,10,0x9caabb); c.line(bx+6,by-23,bx+13,by-2,10,0x647389)
        c.rect(bx-13,by-49,26,31,inv>0 ? 0xf8d4af : 0x9fabbb); c.rect(bx-12,by-27,24,7,0x283140)
        c.circle(bx,by-57,12,0xb3bfca); c.rect(bx-11,by-61,22,5,0x1d2a39)
        c.line(bx+6*face,by-40,bx+24*face,by-34,8,0x7d8b9c); c.line(bx+21*face,by-35,bx+36*face,by-35,6,gun==1 ? 0x54dadc : 0x273445)
        readout(c,["STEEL DISTRICT","SKYNET FOUNDRY","ASH TERMINAL"][level-1],"装甲 \(hp)     \(gun==1 ? "离子炮" : "连发手枪")     离子 \(ion)%     炮台 \(turrets.count)",0x9ee0e3)
        finishCard(c,outcome,"巡逻完成 · 防线瓦解","装甲离线")
    }
}

private final class CarrierGuard: AHToneQueue, ArcadeGame {
    struct Raider {
        var x: Double, y: Double, hp: Int, phase: Int, heavy: Bool
    }
    let level: Int
    let names=["脉冲步枪","扇射机炮","重型光束"]
    var loadout=0, dock=true, tick=0, hull=12, armor=7, flux=100, guardTime=0, inv=0, cd=0
    var score=0, outcome=Outcome.playing
    var x=365.0,y=262.0, ax=820.0,ay=270.0
    var raiders:[Raider]=[], rounds:[RoundAH]=[], threat:[RoundAH]=[]
    init(_ n:Int){level=min(3,max(1,n)); super.init()}
    var duration:Int {2400+level*360}
    var shipY:Double {284+sin(Double(tick)*0.0024)*Double(21+level*12)}
    var shipX:Double {161+Double(tick)*0.025}
    var stateKey:String {"\(dock):\(loadout):\(Int(x)):\(Int(y)):\(hull):\(armor):\(flux):\(raiders.map(\.hp)):\(score)"}
    func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if dock {
            if edge(i,.left){loadout=(loadout+2)%3; tone(330+Double(loadout)*55,0.07)}
            if edge(i,.right){loadout=(loadout+1)%3; tone(330+Double(loadout)*55,0.07)}
            if edge(i,.action) || edge(i,.click){dock=false}
            return
        }
        tick+=1; cd=max(0,cd-1); inv=max(0,inv-1);guardTime=max(0,guardTime-1)
        if guardTime==0 && tick%4==0 {flux=min(100,flux+1)}
        if (edge(i,.alt) || edge(i,.secondary)) && flux>=30 {guardTime=90;flux-=30; tone(523,0.18,1)}
        x=bound(x+axis(i,.left,.right)*2.4,30,923); y=bound(y+axis(i,.up,.down)*2.4,75,481)
        ax=bound(i.x,0,960); ay=bound(i.y,47,500)
        if cd==0 && (active(i,.action) || active(i,.click)) {
            let a=atan2(ay-y,ax-x)
            let angles:[Double]=loadout==1 ? [a-0.15,a,a+0.15] : [a]
            for theta in angles {
                let speed=loadout==2 ? 10.5 : 6.4
                rounds.append(RoundAH(x:x,y:y,vx:cos(theta)*speed,vy:sin(theta)*speed,power:loadout==2 ? 5 : 1))
            }
            cd=[9,20,31][loadout]; tone([257,163,87][loadout],0.075,1)
        }
        let delay=335-level*40
        if tick==1 || tick%delay==1 {
            let seq=tick/delay, heavy=level>1 && seq%3==2
            raiders.append(Raider(x:942,y:Double(121+(seq*71+level*22)%305),hp:heavy ? 7 : 3,phase:seq*23,heavy:heavy))
        }
        for k in raiders.indices {
            let dx=shipX-raiders[k].x,dy=shipY-raiders[k].y,len=max(1,hypot(dx,dy))
            raiders[k].x+=dx/len*(raiders[k].heavy ? 0.56 : 0.89)
            raiders[k].y+=dy/len*0.86+sin(Double(tick+raiders[k].phase)*0.034)*0.38
            if raiders[k].x>shipX && (tick+raiders[k].phase)%260==0 {
                let targetShip=(tick/260+k)%3 != 0
                let tx=(targetShip ? shipX:x)-raiders[k].x, ty=(targetShip ? shipY:y)-raiders[k].y
                let mag=max(1,hypot(tx,ty))
                threat.append(RoundAH(x:raiders[k].x,y:raiders[k].y,vx:tx/mag*1.95,vy:ty/mag*1.95))
            }
            if abs(dx)<45 && abs(dy)<28 {hull-=2;raiders[k].hp=0}
        }
        for j in rounds.indices {
            rounds[j].x+=rounds[j].vx; rounds[j].y+=rounds[j].vy
            if let k=raiders.indices.first(where:{ raiders[$0].hp>0 && hypot(raiders[$0].x-rounds[j].x,raiders[$0].y-rounds[j].y)<24 }) {
                raiders[k].hp-=rounds[j].power;score+=10
                if raiders[k].hp<=0 {score+=95}
                rounds[j].x = -990
            }
        }
        for j in threat.indices {
            threat[j].x+=threat[j].vx;threat[j].y+=threat[j].vy
            if hypot(threat[j].x-x,threat[j].y-y)<(guardTime>0 ? 57:17) {
                if guardTime>0 {score+=7}
                else if inv==0 {armor-=1;inv=100}
                threat[j].x = -100
            } else if abs(threat[j].x-shipX)<49 && abs(threat[j].y-shipY)<19 {
                tone(110,0.18,2); hull-=1;threat[j].x = -100
            }
        }
        rounds.removeAll{$0.x < -20 || $0.x>980 || $0.y<30 || $0.y>555}
        threat.removeAll{$0.x < -20 || $0.x>980 || $0.y<30 || $0.y>555}
        raiders.removeAll{$0.hp<=0}
        if hull<=0 || armor<=0 {outcome = .lost}
        else if tick>=duration {outcome = .won;score+=hull*120}
    }
    func draw(_ c:Canvas){
        let accents:[UInt32]=[0x7ddcdb,0xd29dcf,0xf2bc7a]
        let color=accents[level-1]
        c.rect(0,0,960,540,0x131c32)
        c.circle(709,180,105,0x35425b);c.circle(730,158,92,0x46556d)
        c.line(578,225,851,135,7,0x7c8598,0.55)
        for k in 0..<110 {
            let sx=Double((k*1973-(tick/(3+k%6))%960+960)%960)
            c.circle(sx,Double(52+(k*101)%445),k%7==0 ? 1.9:0.95,0xc4cbe0)
        }
        if dock {
            c.rect(182,105,596,334,0x18283a,0.95);c.rect(182,105,596,4,color)
            c.text("ASSAULT SUIT  /  整备甲板",214,133,26,color)
            c.text("选定装配后按行动键出击",216,182,16,0xc5d0d9)
            for j in 0..<3 {
                let yy=235+Double(j)*52
                c.rect(214,yy,527,42,j==loadout ? 0x375466:0x253244)
                c.text("0\(j+1)     \(names[j])",235,yy+8,17,j==loadout ? 0xffde91:0xb6c6ce)
                c.text(["中距离 / 连续射击","近距 / 三路覆盖","远距 / 重装贯击"][j],490,yy+10,15,0xc5d0d9)
            }
        } else {
            let sx=shipX,sy=shipY
            c.line(sx-60,sy,sx-92,sy,9,0xffbd71);c.rect(sx-60,sy-14,102,28,0x899ca6)
            c.line(sx+36,sy-8,sx+61,sy+5,12,0xbac5c3);c.rect(sx-22,sy-29,43,17,0x718391)
            c.rect(sx-13,sy-25,24,6,color);c.rect(sx-48,sy+9,80,6,0x465367)
            c.rect(sx-47,sy+27,94,4,0x394252);c.rect(sx-47,sy+27,94*Double(max(0,hull))/12,4,color)
            for r in raiders {
                let rr=r.heavy ? 20.0:14.0
                c.line(r.x-rr,r.y+9,r.x+rr,r.y-10,9,0xb97f83);c.line(r.x-rr,r.y-8,r.x+rr,r.y+9,9,0x926579)
                c.circle(r.x,r.y,rr,0x605068);c.circle(r.x-4,r.y,6,0xff9b77)
            }
            for s in rounds {c.line(s.x,s.y,s.x-s.vx*2,s.y-s.vy*2,s.power>1 ? 6:3,0x96f8e9)}
            for s in threat {c.circle(s.x,s.y,4,0xff7664)}
            c.line(x-6,y+5,x-15,y+22,10,0x8a9da9);c.line(x+5,y+7,x+13,y+24,9,0xa0aeba)
            c.rect(x-15,y-12,29,26,inv>0 ? 0xe6b583:0x7d9eaa);c.rect(x-12,y-21,20,12,0xbbc6c7)
            c.rect(x-7,y-18,14,4,color);c.rect(x-22,y-9,10,22,0x536b81)
            let theta=atan2(ay-y,ax-x)
            c.line(x+2,y,x+cos(theta)*30,y+sin(theta)*30,7,0xb4c1c2)
            if guardTime>0 {c.circle(x,y,55,color,0.27)}
            cross(c,ax,ay,color)
            c.rect(32,501,896,6,0x323e51);c.rect(32,501,896*Double(tick)/Double(duration),6,color)
        }
        readout(c,["ORBITAL CONVOY","LUNAR BLOCKADE","FINAL TRANSFER"][level-1],"船体 \(max(0,hull))    装甲 \(max(0,armor))    护盾 \(flux)%    \(names[loadout])",color)
        finishCard(c,outcome,"跃迁完成 · 护送成功","护送作战失败")
    }
}
