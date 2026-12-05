import Foundation
import OldGamesArcadeCore

enum Frontline {
    static let games: [Cartridge] = [
        Cartridge("pack01-01", "合金弹头", "Metal Slug", "横版射击",
                  "左右行军，上跳，主键开火，副键掷雷。靠近战俘补充弹药，坦克旁按下登车。", make: { SlugMission($0) }, demo: { marchDemo($0, jump: 68) }),
        Cartridge("pack01-02", "魂斗罗", "Contra", "横版射击",
                  "左右移动，方向与主键组合八向射击，副键跳跃，下蹲避弹。打破胶囊取得散弹，摧毁基地核心。二号玩家可随时加入。", make: { ContraRaid($0) }, demo: { t in
                      var f = marchDemo(t, jump: -1)
                      if t == 47 { f.pressed.insert(.alt) }
                      if (71...96).contains(t) { f.held.insert(.up) }
                      return f
                  }),
        Cartridge("pack01-03", "洛克人", "Mega Man", "横版射击",
                  "左右移动，上跳，按住主键蓄力后松开射击，副键切换取得的武器。观察预警，逐个攻破三名机器头目。", make: { RobotCircuit($0) }, demo: { t in
                      var f = InputFrame()
                      if t < 74 { f.held.insert(.right) }
                      if (4...71).contains(t) { f.held.insert(.action) }
                      if t == 41 { f.pressed.insert(.up) }
                      return f
                  }),
        Cartridge("pack01-04", "火枪英雄", "Gunstar Heroes", "横版射击",
                  "左右移动，上跳，主键发射合成武器。近敌按副键抓住，再按一次投掷；下＋副键换芯片，上＋副键换主芯。", make: { GunstarFoundry($0) }, demo: { t in
                      var f = marchDemo(t, jump: -1)
                      if t == 30 || t == 56 { f.pressed.insert(.alt) }
                      if t == 89 { f.held.insert(.down); f.pressed.insert(.alt) }
                      return f
                  })
    ]
}

private func marchDemo(_ tick: Int, jump: Int) -> InputFrame {
    var frame = InputFrame(held: [.right, .action])
    if tick == jump { frame.pressed.insert(.up) }
    return frame
}
private extension InputFrame {
    func on(_ key: Button) -> Bool { held.contains(key) || pressed.contains(key) }
}
private struct Shelf {
    var x, y, width: Double
    init(_ x: Double, _ y: Double, _ width: Double) { self.x=x; self.y=y; self.width=width }
}
private struct Runner {
    var x = 70.0, y = 455.0, vy = 0.0, face = 1.0
    var grounded = true
    mutating func move(_ f: InputFrame, speed: Double, jump: Bool, width: Double, shelves: [Shelf]) {
        let dx = (f.on(.right) ? 1.0 : 0) - (f.on(.left) ? 1.0 : 0)
        if dx != 0 { face = dx }
        x = max(19, min(width-20, x+dx*speed))
        if jump && grounded { vy = -6.9; grounded = false }
        let old = y
        vy = min(vy+0.216, 9)
        y += vy
        grounded = false
        if vy >= 0 {
            let support = shelves.filter { x+8 >= $0.x && x-8 <= $0.x+$0.width && old <= $0.y+0.01 && y >= $0.y }.map(\.y).min()
            if let s = support { y=s; grounded=true; vy=0 }
        }
    }
}
private struct Round {
    var x, y, vx, vy: Double
    var power, age: Int
    var tint: UInt32
    var radius: Double
    init(_ x: Double,_ y: Double,_ vx: Double,_ vy: Double,_ power: Int,_ tint: UInt32,_ radius: Double = 4) {
        self.x=x; self.y=y; self.vx=vx; self.vy=vy; self.power=power; self.tint=tint; self.radius=radius; age=0
    }
    mutating func fly() { x += vx; y += vy; age += 1 }
    func hits(_ xx: Double,_ yy: Double,_ w: Double,_ h: Double) -> Bool { abs(x-xx)<w+radius && abs(y-yy)<h+radius }
}
private struct Trooper {
    var x, y, home: Double
    var hp, role: Int
    init(_ x: Double,_ y: Double,_ hp: Int = 3,_ role: Int = 0) { self.x=x; self.y=y; home=x; self.hp=hp; self.role=role }
}
private struct Burst {
    let x, y: Double
    let color: UInt32
    var age = 0
}
private class Arena: ArcadeGame, ArcadeAudioSource {
    private var sounds: [ArcadeTone]=[]
    func tone(_ hz: Double,_ seconds: Double,_ voice: Int,_ gain: Double = 0.12) {
        guard sounds.count<16 else { return }
        sounds.append(ArcadeTone(hz,seconds,gain,voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let drained=sounds; sounds.removeAll(keepingCapacity:true); return drained
    }
    var score = 0, frame = 0, hearts = 5, grace = 0, cooldown = 0
    var outcome: Outcome = .playing
    let stage: Int
    var player = Runner(), shots: [Round] = [], danger: [Round] = [], sparks: [Burst] = []
    var width = 2400.0
    var camera: Double { max(0,min(width-960,player.x-330)) }
    var shelves: [Shelf] = []
    init(_ level: Int) { stage=max(0,min(2,level > 0 ? min(level,3)-1 : 0)) }
    var details: String { "" }
    var stateKey: String {
        "\(Int(player.x)),\(Int(player.y)),\(hearts),\(score),\(outcome.rawValue),\(shots.count),\(details)"
    }
    func step(_ input: InputFrame) {}
    func draw(_ c: Canvas) {}
    func tick() {
        frame += 1; grace=max(0,grace-1); cooldown=max(0,cooldown-1)
        for i in sparks.indices { sparks[i].age += 1 }
        sparks.removeAll { $0.age > 24 }
    }
    func harm() {
        guard grace == 0 && outcome == .playing else { return }
        hearts -= 1; grace=115; tone(114,0.11,2); burst(player.x,player.y-20,0xff6759)
        if hearts <= 0 { outcome = .lost }
    }
    func burst(_ x: Double,_ y: Double,_ color: UInt32) { sparks.append(Burst(x:x,y:y,color:color)) }
    func advanceShots(height: Double = 23) {
        for i in shots.indices { shots[i].fly() }
        for i in danger.indices {
            danger[i].fly()
            if danger[i].hits(player.x,player.y-height,12,height) {
                danger[i].age=900; if grace == 0 { harm() }
            }
        }
        shots.removeAll { $0.age>230 || $0.x < camera-180 || $0.x > camera+1190 || $0.y < -80 || $0.y > 555 }
        danger.removeAll { $0.age>450 || $0.x < camera-300 || $0.x > camera+1240 || $0.y > 560 || $0.y < -80 }
    }
    func attack(_ x: Double,_ y: Double, speed: Double, color: UInt32, offset: Double = 0) {
        let dx=player.x-x, dy=player.y-22-y
        let angle=atan2(dy,dx)+offset
        danger.append(Round(x,y,cos(angle)*speed,sin(angle)*speed,1,color,5))
    }
    func applyShots(_ enemies: inout [Trooper], w: Double = 15, h: Double = 21) -> Int {
        var kills=0
        for j in enemies.indices where enemies[j].hp>0 {
            for i in shots.indices where shots[i].age<800 && enemies[j].hp>0 {
                if shots[i].hits(enemies[j].x,enemies[j].y-h,w,h) {
                    enemies[j].hp -= shots[i].power; shots[i].age=900
                    burst(enemies[j].x,enemies[j].y-h,0xffcb64)
                    if enemies[j].hp<=0 { kills += 1; score += 100 }
                }
            }
        }
        shots.removeAll { $0.age>=800 }
        return kills
    }
    func effects(_ c: Canvas) {
        for b in shots+danger {
            c.line(b.x-b.vx*2-camera,b.y-b.vy*2,b.x-camera,b.y,b.radius*1.4,b.tint,0.64)
            c.circle(b.x-camera,b.y,b.radius,b.tint)
            c.circle(b.x-camera-1,b.y-1,b.radius*0.42,0xfffce1)
        }
        for b in sparks {
            let p=Double(b.age)/24
            for i in 0..<8 {
                let angle=Double(i)*0.7854+p
                c.circle(b.x-camera+cos(angle)*(6+p*21),b.y+sin(angle)*(6+p*21),3*(1-p)+1,b.color,1-p)
            }
        }
    }
    func hud(_ c: Canvas,_ title: String,_ status: String,_ color: UInt32) {
        c.rect(0,0,960,50,0x101524,0.96); c.rect(0,49,960,2,color)
        c.text(title,18,10,22,color); c.text(status,232,15,15,0xf0f3f7)
        c.text("SCORE \(score)",752,14,15,0xffedac)
        for i in 0..<max(0,hearts) { c.rect(865+Double(i)*12,16,8,18,color) }
        if outcome != .playing {
            c.rect(257,188,446,130,0x0a1424,0.94); c.rect(257,188,446,5,color)
            c.text(outcome == .won ? "MISSION COMPLETE" : "MISSION FAILED",301,214,31,color)
            c.text("最终得分  \(score)",390,269,18,0xffffff)
        }
    }
    func soldier(_ c: Canvas,_ x: Double,_ y: Double,_ facing: Double,_ cloth: UInt32,_ band: UInt32,_ pose: Double = 1) {
        let stride=sin(Double(frame)*0.11+x*0.012)*3
        c.rect(x-12,y-5,25,5,0x141d23,0.45)
        c.rect(x-9+stride,y-18*pose,8,16*pose,0x343c47); c.rect(x+3-stride,y-17*pose,8,16*pose,0x475053)
        c.rect(x-11+stride,y-4,11,4,0x1c2427); c.rect(x+2-stride,y-4,12,4,0x1c2427)
        c.rect(x-10,y-35*pose,21,19*pose,cloth); c.rect(x-8,y-48*pose,16,14*pose,0xeeb989)
        c.rect(x-9,y-49*pose,18,5*pose,band); c.rect(x-facing*12-3,y-45*pose,7,4,band)
        c.line(x-3*facing,y-29*pose,x+15*facing,y-26*pose,7,0xe8aa7a)
        c.line(x+8*facing,y-27*pose,x+28*facing,y-27*pose,5,0x313e47)
        c.rect(x-10,y-20*pose,21,4,0x493c32)
    }
}

private final class SlugMission: Arena {
    var rebels: [Trooper] = [], captives: [Double] = []
    var gun=0, grenades=5, hull=0, rescue=0, fortress=0
    var tank=0.0
    var bombs: [Round]=[], mortarMarks: [Double]=[]
    override init(_ level: Int) {
        super.init(level)
        width = [2180.0,2600,2950][stage]
        shelves=[Shelf(0,455,width),Shelf(320,394,170),Shelf(1020,383,180)]
        captives=[246,770,width-610]
        tank=950+Double(stage)*80; fortress=26+6*stage
        for i in 0..<(8+2*stage) { rebels.append(Trooper(408+Double(i)*165,455,3,i%3)) }
    }
    override var details: String { "\(rescue)/\(hull)/\(gun)/\(grenades)/\(fortress)/\(rebels.filter{$0.hp>0}.count)" }
    override func harm() {
        if hull>0 && grace==0 {
            hull-=1; grace=75; burst(player.x,player.y-24,0xf49e49)
            if hull==0 { tank = -999; grace=120 }
        } else { super.harm() }
    }
    override func step(_ f: InputFrame) {
        guard outcome == .playing else { return }; tick()
        player.move(f,speed:hull>0 ? 1.85 : 2.05,jump:f.pressed.contains(.up),width:width,shelves:shelves)
        if hull==0 && abs(player.x-tank)<55 && f.on(.down) { hull=4; score+=250; tone(110,0.22,1) }
        if let j=captives.firstIndex(where:{abs($0-player.x)<35 && player.y>386}) {
            burst(captives[j],405,0xffda66); captives.remove(at:j); rescue+=1; gun+=65; grenades+=2; score+=300; tone(780,0.12,0)
        }
        if f.on(.action) && cooldown==0 {
            let cannon=hull>0; tone(cannon ? 83:255,cannon ? 0.1:0.035,2)
            cooldown=cannon ? 22 : (gun>0 ? 7 : 16)
            shots.append(Round(player.x+player.face*22,player.y-27,player.face*(cannon ? 8.0 : 7.4),0,cannon ? 5 : (gun>0 ? 2:1),cannon ? 0xff914c:0xffe87a,cannon ? 8:3))
            if gun>0 && hull==0 { gun-=1 }
        }
        if f.pressed.contains(.alt) && grenades>0 {
            grenades-=1; bombs.append(Round(player.x,player.y-31,player.face*3.9,-5.6,8,0x92a34a,6))
        }
        for i in bombs.indices {
            bombs[i].vy+=0.145; bombs[i].fly()
            if bombs[i].y>=445 || bombs[i].age>=110 {
                let x=bombs[i].x
                for j in rebels.indices where rebels[j].hp>0 && abs(rebels[j].x-x)<106 {
                    rebels[j].hp=0; score+=110
                }
                if abs(x-(width-69))<128 { fortress -= 8 }
                tone(67,0.16,2); burst(x,430,0xff7b35); bombs[i].age=999
            }
        }
        bombs.removeAll{$0.age>=999}
        for j in rebels.indices where rebels[j].hp>0 {
            let home=rebels[j].home
            rebels[j].x=home+sin(Double(frame)*0.014+Double(j))*31
            let e=rebels[j]
            if abs(e.x-player.x)<615 && (frame+j*31)%(198-stage*20)==0 {
                attack(e.x,e.y-26,speed:1.85+Double(stage)*0.16,color:0xfd6842)
            }
            if abs(e.x-player.x)<18 && abs(player.y-e.y)<30 { harm() }
        }
        if stage>0 && frame%348==150 && player.x>500 {
            // Shells are announced at a fixed ground mark before falling vertically.
            mortarMarks=[player.x + 38*player.face]
            if stage==2 { mortarMarks.append(player.x-50*player.face) }
        }
        if stage>0 && frame%348==240 {
            for x in mortarMarks { danger.append(Round(x,95,0,4.4,1,0xef783f,9)) }
            mortarMarks=[]
        }
        if width-70-player.x<750 && frame%(132-stage*14)==0 {
            attack(width-102,388,speed:2.2,color:0xff7b4b)
            if stage>0 { attack(width-102,388,speed:2.1,color:0xffa650,offset:-0.16) }
        }
        advanceShots(); _ = applyShots(&rebels)
        for i in shots.indices where shots[i].hits(width-65,401,48,56) {
            fortress-=shots[i].power; shots[i].age=999; burst(shots[i].x,shots[i].y,0xff914a)
        }
        shots.removeAll{$0.age>=999}
        if fortress<=0 && outcome == .playing { outcome = .won; score+=1000+rescue*200 }
    }
    private func fieldMarine(_ c: Canvas, _ x: Double, _ y: Double, _ face: Double) {
        c.context.saveGState()
        c.context.translateBy(x:x,y:y); c.context.scaleBy(x:face,y:1)
        let outline: UInt32=0x29342b, khaki: UInt32=0xd2b46d
        let stride=player.grounded ? sin(player.x*0.125)*3:3
        c.rect(-20,-5,39,5,0x423d2e,0.60)
        c.rect(-14+stride,-21,13,19,outline); c.rect(3-stride,-20,13,18,outline)
        c.rect(-12+stride,-19,8,12,0xaba16b); c.rect(5-stride,-17,8,11,0x92865e)
        c.rect(-15+stride,-7,15,7,0x413c30); c.rect(2-stride,-6,17,6,0x413c30)
        // The folded bedroll and broad steel helmet give the expedition uniform its silhouette.
        c.rect(-20,-40,16,24,outline); c.rect(-19,-37,11,18,0x707451)
        c.rect(-20,-42,14,6,0xa5a06c); c.rect(-16,-42,3,24,0x463e2e)
        c.rect(-11,-40,26,22,outline); c.rect(-8,-38,20,17,khaki)
        c.rect(-8,-26,21,6,0x6b5140); c.rect(4,-26,5,6,0xdcbf69)
        c.rect(-8,-43,18,7,0xb64838); c.rect(-14,-40,8,11,0x923e34)
        c.rect(-9,-54,23,13,outline); c.rect(-6,-53,17,11,0xedb77d)
        c.rect(8,-52,3,3,outline); c.rect(9,-47,6,3,0xe5a36e)
        c.rect(-12,-64,19,3,outline); c.rect(-16,-61,29,11,outline)
        c.rect(-12,-61,22,7,0x86965a); c.rect(-12,-61,13,3,0xb4be7d)
        c.rect(-18,-54,36,5,outline); c.rect(-17,-54,33,2,0x98a568)
        c.line(-1,-34,12,-26,10,0x9a7a50); c.line(1,-34,11,-29,7,0xf0bc80)
        c.rect(7,-35,31,8,outline); c.rect(14,-34,23,3,0x959886)
        c.rect(30,-34,12,4,0x3f4843); c.rect(18,-28,7,7,0x61503a)
        c.rect(9,-31,7,4,0xf5c28b)
        if cooldown>=14 && gun==0 { c.circle(45,-32,5,0xffdf88) }
        c.context.restoreGState()
    }
    private func harborGear(_ c: Canvas) {
        // Suspended cargo, chain blocks and a partly dismantled tread frame the landing zone.
        for worldX in [510.0,1350.0,2120.0] {
            let x=worldX-camera*0.68
            c.rect(x,182,22,270,0x525c52); c.rect(x-6,174,34,9,0x848675)
            c.line(x+10,188,x-116,268,13,0x505a51); c.line(x+8,206,x-97,267,5,0xa19b77)
            c.line(x-110,266,x-110,306,3,0x363f39); c.line(x-110,306,x-134,325,3,0x39433d)
            c.line(x-110,306,x-87,325,3,0x39433d); c.rect(x-145,325,67,42,0x765a43)
            c.rect(x-141,329,59,34,0xa08259); c.line(x-139,332,x-86,360,5,0x6e5740)
        }
        let x=95-camera
        c.rect(x,486,115,28,0x363a31)
        for i in 0..<5 {
            let xx=x+13+Double(i)*22
            c.circle(xx,500,10,0x858265); c.circle(xx,500,5,0x4d5548)
        }
        for i in 0..<10 { c.rect(x+3+Double(i)*11,486,7,3,0xb4a181) }
        c.rect(x+23,478,56,8,0x6d6b4c); c.rect(x+41,474,25,4,0xa09268)
    }
    private func drawTank(_ c: Canvas,_ x: Double,_ y: Double,_ face: Double) {
        c.rect(x-36,y-19,74,17,0x273832)
        for i in 0..<5 { c.circle(x-28+Double(i)*14,y-11,7,0x818364); c.circle(x-28+Double(i)*14,y-11,3,0x3b4940) }
        c.rect(x-31,y-34,63,15,0x80864b); c.rect(x-16,y-44,37,15,0x92965b)
        c.line(x+9*face,y-35,x+48*face,y-38,7,0x738058); c.rect(x-7,y-48,19,5,0x4e6347)
        for i in 0..<10 {
            let xx=x-34+Double(i)*7
            c.rect(xx,y-19,4,3,0xb4a77b); c.rect(xx,y-4,4,2,0x858574)
        }
        c.rect(x-23,y-30,14,3,0xb6bb80); c.line(x-12*face,y-46,x-17*face,y-66,2,0x414b43)
        c.text("01",x-6,y-34,10,0xf0dfad)
    }
    override func draw(_ c: Canvas) {
        let sky: [UInt32]=[0xc9c8a9,0xd88769,0x596f79]
        c.rect(0,0,960,540,sky[stage]); c.circle(805,131,54,0xf7db9b,0.85)
        for i in 0..<12 {
            let x=Double(i)*118-camera*0.19
            let h=Double((i*63+56)%104)
            c.rect(x,260-h,111,212+h,0x6e7863); c.rect(x+8,251-h,79,16,0x848c6b)
            for j in 0..<3 { c.rect(x+14+Double(j)*27,283-h,10,25,0x4c5e53) }
        }
        c.rect(0,455,960,85,0x74614a); c.rect(0,455,960,8,0xaca071)
        for i in 0..<31 { let x=Double(i)*93-camera; c.line(x,480,x+35,475,3,0x938064); c.line(x+25,508,x+53,512,4,0x5c5345) }
        for s in shelves.dropFirst() { c.rect(s.x-camera,s.y,s.width,11,0x73583c); c.line(s.x+15-camera,s.y+12,s.x+15-camera,455,8,0x66503c) }
        harborGear(c)
        for xx in captives {
            let x=xx-camera
            c.rect(x-23,401,4,54,0x63553e); c.rect(x+18,401,4,54,0x63553e)
            c.rect(x-25,400,50,5,0x5c503c); c.rect(x-22,400,44,2,0xceaf72)
            c.rect(x-9,410,20,20,0x715236); c.rect(x-5,411,13,9,0xf1c98d)
            c.rect(x-8,419,18,10,0xe5d4a8); c.rect(x-6,426,11,6,0xf4deb0)
            c.rect(x-11,430,23,16,0xc99c59); c.rect(x-10,445,7,10,0x775a37)
            c.rect(x+5,445,7,10,0x775a37); c.line(x-12,432,x+12,437,4,0x513e2a)
            c.line(x-12,440,x+11,433,3,0xffd789)
            c.rect(x-22,375,44,22,0x473c32); c.text("POW",x-17,377,14,0xffde8e)
        }
        for e in rebels where e.hp>0 { soldier(c,e.x-camera,e.y,e.x>player.x ? -1 : 1,0x778259,0x435645) }
        if hull==0 && tank>0 { drawTank(c,tank-camera,455,1); c.text("↓",tank-5-camera,371,19,0x403e32) }
        let bx=width-122-camera
        c.rect(bx,357,110,98,0x555f50); c.rect(bx+12,347,100,14,0x7e8865); c.rect(bx+17,377,48,17,0x202e2a)
        c.line(bx+45,383,bx-15,392,11,0x4c5548); c.rect(bx+22,418,69,8,0x262d29); c.rect(bx+22,418,69*Double(max(0,fortress))/Double(26+6*stage),8,0xf49c55)
        if grace%16<10 {
            if hull>0 { drawTank(c,player.x-camera,player.y,player.face) }
            else { fieldMarine(c,player.x-camera,player.y,player.face) }
        }
        for x in mortarMarks {
            c.rect(x-19-camera,450,38,4,0xf88846); c.text("!",x-3-camera,411,21,0xd65334)
        }
        for b in bombs { c.circle(b.x-camera,b.y,6,0x526945); c.rect(b.x-camera-2,b.y-8,4,4,0x342e2c) }
        effects(c); hud(c,"METAL SLUG","\( ["港口登陆","沙丘日落","钢铁前线"][stage])    POW \(rescue)/3    HMG \(gun)    雷 \(grenades)    装甲 \(hull)",0xf5bd64)
    }
}

private final class ContraRaid: Arena {
    var guards: [Trooper]=[]
    var partner=Runner(), joined=false, partnerCooldown=0, partnerLow=false
    var core=0, spread=false, capsule=true, pickup: Double?
    var capsuleX: Double { 435+sin(Double(frame)*0.015)*96 }
    var capsuleY: Double { 348+sin(Double(frame)*0.027)*28 }
    var coreY: Double { [368.0,277,395][stage] }
    override init(_ level: Int) {
        super.init(level)
        width=[2030,2290,2570][stage]; core=22+stage*5
        shelves=[Shelf(0,455,width)]
        for n in 0..<(4+stage) {
            let x=Double(n)*344+150
            shelves += [Shelf(x,390,153),Shelf(x+120,324,120)]
            guards.append(Trooper(x+225,455,2,0))
            if n%2==stage%2 { guards.append(Trooper(x+175,324,3,1)) }
        }
        shelves += [Shelf(width-415,391,154),Shelf(width-275,323,112),Shelf(width-171,260,112)]
    }
    override var details: String { "\(joined ? Int(partner.x) : -1),\(core),\(spread),\(capsule),\(guards.filter{$0.hp>0}.count)" }
    override func step(_ f: InputFrame) {
        guard outcome == .playing else { return }; tick()
        let prone=f.on(.down) && player.grounded
        isProne=prone
        playerAim=f.on(.up) ? (f.on(.left) || f.on(.right) ? 0.79:1.57) : (f.on(.down) && !player.grounded ? -0.79:0)
        player.move(f,speed:prone ? 0.72 : 2.25,jump:f.pressed.contains(.alt),width:width,shelves:shelves)
        if f.on(.action) && cooldown==0 {
            var dx=player.face,dy=0.0
            if f.on(.up) || (f.on(.down) && !player.grounded) {
                dy=f.on(.up) ? -1:1
                if !f.on(.left) && !f.on(.right) { dx=0 }
            }
            let a=atan2(dy,dx), offsets:[Double]=spread ? [-0.21,-0.10,0,0.10,0.21] : [0]
            for d in offsets {
                shots.append(Round(player.x+dx*14,player.y-(prone ? 15:27),cos(a+d)*6.8,sin(a+d)*6.8,1,spread ? 0xff9d55:0xffe49a))
            }
            cooldown=spread ? 15:12; tone(spread ? 370:511,0.035,1)
        }
        let keys: [(Button,Button)] = [(.p2Left,.left),(.p2Right,.right),(.p2Up,.up),(.p2Down,.down),(.p2Action,.action),(.p2Alt,.alt)]
        if !joined && keys.contains(where:{f.on($0.0)}) {
            joined=true; partner=player; partner.x=max(20,player.x-30)
        }
        if joined {
            var second=InputFrame()
            for (key,local) in keys {
                if f.on(key) { second.held.insert(local) }
                if f.pressed.contains(key) { second.pressed.insert(local) }
            }
            partnerLow=partner.grounded && second.on(.down)
            partnerAim=second.on(.up) ? (second.on(.left) || second.on(.right) ? 0.79:1.57) : (second.on(.down) && !partner.grounded ? -0.79:0)
            partner.move(second,speed:partnerLow ? 0.72:2.25,jump:second.pressed.contains(.alt),width:width,shelves:shelves)
            partner.x=max(camera+19,min(camera+941,partner.x))
            partnerCooldown=max(0,partnerCooldown-1)
            if second.on(.action) && partnerCooldown==0 {
                let v=second.on(.up) ? -1.0 : (second.on(.down) && !partner.grounded ? 1.0:0)
                let h=v != 0 && !second.on(.left) && !second.on(.right) ? 0:partner.face
                let a=atan2(v,h), offsets:[Double]=spread ? [-0.13,0,0.13]:[0]
                for d in offsets { shots.append(Round(partner.x+h*15,partner.y-(partnerLow ? 14:27),6.8*cos(a+d),6.8*sin(a+d),1,0x9ef2ff)) }
                partnerCooldown=14
            }
            for i in danger.indices where danger[i].hits(partner.x,partner.y-(partnerLow ? 9:20),12,partnerLow ? 9:20) {
                danger[i].age=900; harm()
            }
        }
        for j in guards.indices where guards[j].hp>0 {
            let role=guards[j].role
            if role==0 { guards[j].x=guards[j].home+sin(Double(frame)*0.017+Double(j))*46 }
            let e=guards[j]
            if abs(e.x-player.x)<600 && (frame+43*j)%(160-stage*8)==0 {
                if role==1 { attack(e.x,e.y-23,speed:2.2,color:0xff6970) }
                else { danger.append(Round(e.x,e.y-33,e.x>player.x ? -2.7:2.7,0,1,0xff7575)) }
            }
            if abs(e.x-player.x)<21 && abs(e.y-player.y)<27 { harm() }
        }
        if width-75-player.x<640 && frame%(136-stage*16)==0 {
            for a in [-0.19,0,0.19] { attack(width-116,coreY,speed:2.35,color:0xff4d63,offset:a) }
        }
        advanceShots(height:prone ? 9:20)
        _ = applyShots(&guards)
        for i in shots.indices {
            if capsule && shots[i].hits(capsuleX,capsuleY,24,11) {
                capsule=false; pickup=capsuleX; shots[i].age=900; score+=75
            } else if shots[i].hits(width-75,coreY,37,27) {
                core-=1; shots[i].age=900; burst(width-75,coreY,0xff573d)
            }
        }
        shots.removeAll{$0.age>=900}
        if let x=pickup, abs(player.x-x)<30 && player.y>408 { spread=true; pickup=nil; score+=250; tone(948,0.13,0) }
        if core<=0 && outcome == .playing { outcome = .won; score+=1200 }
    }
    override func draw(_ c: Canvas) {
        let backgrounds: [UInt32]=[0x2b6b70,0x1f4a78,0x262640]
        c.rect(0,0,960,540,backgrounds[stage])
        for i in 0..<18 {
            let x=Double(i)*84-camera*0.22
            if stage==2 {
                c.rect(x,80,7,367,0x343751); c.rect(x+8,144,76,5,0x43425c); c.circle(x+40,263,15,0x565978)
            } else {
                c.line(x+21,428,x-3,155+Double(i%4)*21,12,0x285051)
                for j in 0..<4 {
                    let s=Double(j-2)
                    c.line(x-3,160+Double(i%4)*21,x-3+s*32,147+abs(s)*14+Double(i%4)*21,12,0x327461)
                }
                if stage==1 && i%4==2 { for j in 0..<4 { c.rect(x+Double(j)*7,187,5,263,0x8bc6de,0.55) } }
            }
        }
        c.rect(0,455,960,85,0x253c3d)
        for s in shelves {
            let sx=s.x-camera
            c.rect(sx,s.y,s.width,11,stage==2 ? 0x627485:0x7e9468)
            c.rect(sx,s.y+11,s.width,8,0x3e5550)
            var x=max(sx+7,sx+floor((-sx)/31)*31+7)
            while x<min(962,sx+s.width) { c.rect(x,s.y+3,11,2,0xb4bea0); x+=31 }
        }
        // Rope rails show the upper jungle route; whitewater makes the near bank legible.
        for s in shelves.dropFirst() {
            let x=s.x-camera
            guard x < 960 && x+s.width>0 else { continue }
            if stage<2 {
                c.line(x+6,s.y-24,x+6,s.y+4,5,0x514b33); c.line(x+s.width-6,s.y-24,x+s.width-6,s.y+4,5,0x514b33)
                c.line(x+6,s.y-23,x+s.width*0.5,s.y-14,3,0xc4ad74)
                c.line(x+s.width*0.5,s.y-14,x+s.width-6,s.y-23,3,0xc4ad74)
            }
        }
        if stage<2 {
            c.rect(0,484,960,56,0x123e51)
            for i in 0..<23 {
                let x=Double(i)*52-(camera*0.34).truncatingRemainder(dividingBy:90)
                let y=496+Double((i*17)%30)
                c.line(x,y,x+19,y-2,4,0x528c8c); c.line(x+18,y-2,x+26,y,2,0xafc6a4)
            }
            for i in 0..<8 {
                let x=Double(i)*169-camera*0.15
                c.line(x,539,x-24,508,8,0x152e32); c.line(x,539,x+14,498,8,0x152e32)
                c.line(x,539,x+36,518,6,0x203e3c)
            }
        }
        let bx=width-149-camera, y=coreY
        c.rect(bx,y-72,149,455-y+72,0x4c4d5d)
        for i in 0..<3 { c.rect(bx+Double(i)*48,y-81,36,17,0x797985) }
        c.rect(bx+15,y-41,114,81,0x303342); c.circle(bx+74,y,32,0x8a4950); c.circle(bx+74,y,22,0xf24c4d); c.circle(bx+74,y,10,0xffcc90)
        if capsule {
            let x=capsuleX-camera
            c.line(x-24,capsuleY-6,x+24,capsuleY-6,6,0xdba67a); c.rect(x-15,capsuleY-10,30,20,0x843840); c.text("S",x-5,capsuleY-10,15,0xffe9b2)
        }
        if let x=pickup { c.circle(x-camera,433,12,0xd54c48); c.text("S",x-camera-5,424,14,0xfff5b5) }
        for e in guards where e.hp>0 { soldier(c,e.x-camera,e.y,e.x>player.x ? -1:1,0xa25452,0x68635e) }
        if grace%16<10 { commando(c,player,isProne,false,playerAim) }
        if joined && grace%16<10 { commando(c,partner,partnerLow,true,partnerAim) }
        effects(c); hud(c,"CONTRA","\( ["丛林要塞","瀑布闸口","机械防线"][stage])    武器 \(spread ? "S · 散射" : "R · 步枪")    核心 \(max(0,core))",0xff8f75)
    }
    private func commando(_ c: Canvas,_ runner: Runner,_ low: Bool,_ second: Bool,_ aim: Double) {
        let cloth: UInt32=second ? 0xbb434f:0x265fb3
        let bright: UInt32=second ? 0xf17164:0x589be8
        let band: UInt32=second ? 0x6ce4ed:0xff4648
        let ink: UInt32=0x192c3b, flesh: UInt32=0xf6b67a
        c.context.saveGState(); c.context.translateBy(x:runner.x-camera,y:runner.y)
        c.context.scaleBy(x:runner.face,y:1)
        let stride=sin(runner.x*0.13)*4
        if low {
            c.line(-29,-4,-5,-9,10,cloth); c.rect(-34,-7,11,6,ink)
            c.line(-7,-11,13,-14,13,ink); c.line(-5,-13,10,-14,8,flesh)
            c.rect(7,-26,15,13,ink); c.rect(12,-21,12,7,flesh)
            c.rect(7,-24,18,4,band); c.line(7,-22,-7,-26,4,band)
            c.rect(13,-17,37,6,ink); c.rect(25,-17,25,2,0x8dabb6)
            c.line(7,-14,23,-12,6,flesh)
        } else {
            // Wide-legged rifle stance, bare shoulders and flowing headband.
            c.line(-2,-21,-16-stride,-4,11,ink); c.line(-2,-22,-16-stride,-6,7,cloth)
            c.line(3,-20,13+stride,-5,12,ink); c.line(3,-19,13+stride,-7,8,bright)
            c.rect(-23-stride,-6,16,6,ink); c.rect(8+stride,-6,15,6,ink)
            c.line(-2,-23,2,-40,18,ink); c.line(-1,-23,1,-39,12,cloth)
            c.line(-7,-40,8,-24,5,bright); c.rect(-10,-24,21,5,0x342e34); c.rect(1,-24,6,4,0xe4b96c)
            c.circle(-5,-40,8,0xb27559); c.circle(-6,-41,6,flesh)
            c.rect(-4,-58,18,17,ink); c.rect(-1,-53,14,11,flesh); c.rect(11,-50,6,5,flesh)
            c.rect(-6,-55,23,5,band); c.line(-6,-52,-23,-59+sin(Double(frame)*0.12)*2,5,band)
            c.line(-6,-51,-20,-46,4,band)
            let angle=aim * -1.0
            let h=cos(angle),v=sin(angle)
            let sx=5.0,sy = -33.0
            c.line(sx-6*h,sy-6*v,sx+42*h,sy+42*v,8,ink)
            c.line(sx+16*h,sy+16*v-2,sx+42*h,sy+42*v-2,3,0xa0bac4)
            c.line(-5,-39,1,-29,9,flesh); c.line(1,-29,sx+14*h,sy+14*v,6,0xe69a6e)
            c.circle(sx+19*h,sy+19*v,4,flesh)
        }
        c.context.restoreGState()
    }
    private var playerAim=0.0, partnerAim=0.0
    private var isProne=false
}

private final class RobotCircuit: Arena {
    var wins=0, bossHP=0, bossX=710.0, bossY=455.0, phase=0
    var weapons=[0], active=0, charge=0, fightTick=0, switching=0
    var boss: Int { (stage+wins)%3 }
    let colors: [UInt32]=[0xff974c,0x78e9ef,0xf4d25c]
    let names=["熔芯人","冰晶人","伏特人"]
    let arms=["洛克炮","熔焰","冰轮","电弧"]
    var stripes: [Double]=[]
    override init(_ level: Int) { super.init(level); width=960; beginFight() }
    func beginFight() {
        fightTick=0; phase=0; bossHP=20+wins*4; bossX=754; bossY=455; danger=[]; shots=[]; stripes=[]
        let ledges=[[Shelf(218,382,114),Shelf(480,346,102)],
                    [Shelf(145,373,126),Shelf(412,321,113),Shelf(655,385,107)],
                    [Shelf(285,394,104),Shelf(525,362,113)]]
        shelves=[Shelf(0,455,960)]+ledges[boss]
    }
    override var details: String { "\(wins),\(bossHP),\(weapons),\(active),\(charge),\(Int(bossX)),\(Int(bossY))" }
    func shoot() {
        guard weapons.indices.contains(active) else { return }
        let kind=weapons[active], charged=charge>=54, force=charged ? 3:1
        let rad: Double=charged ? 9:4
        let color: UInt32=kind==0 ? (charged ? 0xf2fc9d:0xa7faff):colors[kind-1]
        if kind==3 {
            for v in [-0.9,0,0.9] { shots.append(Round(player.x+15*player.face,player.y-27,player.face*6.1,v,force,color,rad)) }
        } else {
            shots.append(Round(player.x+18*player.face,player.y-26,player.face*(kind==2 ? 4.8:7.4),kind==2 ? 1.4:0,force+(kind==0 ? 0:1),color,rad+(kind==1 ? 2:0)))
        }
        tone((charged ? 465:690)+Double(kind)*82,charged ? 0.12:0.055,0); cooldown=9; charge=0
    }
    override func step(_ f: InputFrame) {
        guard outcome == .playing else { return }; tick()
        player.move(f,speed:2.1,jump:f.pressed.contains(.up),width:width,shelves:shelves)
        if switching>0 { switching-=1; return }
        if f.pressed.contains(.alt) { active=(active+1)%weapons.count }
        if f.on(.action) { charge=min(100,charge+1) }
        else if charge>0 && cooldown==0 { shoot() }
        fightTick+=1; phase=fightTick%288
        switch boss {
        case 0:
            // Furnace hops have a pronounced landing pause and a pair of floor waves.
            let p=min(1,Double(phase)/170)
            let fromRight=(fightTick/288)%2==0
            bossX=fromRight ? 754-435*p : 319+435*p
            bossY=455-128*sin(p*Double.pi)
            if phase==172 {
                for s in [-1.0,1] { danger.append(Round(bossX,435,s*3.3,0,1,colors[0],9)) }
                burst(bossX,bossY,colors[0])
            }
            if phase==231 { attack(bossX,bossY-38,speed:2.65,color:colors[0]) }
        case 1:
            bossX=713+sin(Double(fightTick)*0.018)*115; bossY=375+sin(Double(fightTick)*0.026)*49
            if phase%70==17 {
                for a in [-0.19,0,0.19] { attack(bossX,bossY-22,speed:2.3,color:colors[1],offset:a) }
            }
            for i in danger.indices where danger[i].y>445 && danger[i].vy>0 { danger[i].vy = -abs(danger[i].vy) }
        default:
            let gates=[725.0,225,645,360]
            bossX=gates[(fightTick/144)%4]; bossY=phase%144<60 ? 374:455
            if phase%144==49 { stripes=[max(28,min(932,player.x)),max(28,min(932,player.x+100))] }
            if phase%144==100 {
                for x in stripes {
                    for y in stride(from:70.0,through:447.0,by:19.0) { danger.append(Round(x,y,0,0,1,colors[2],6)) }
                    burst(x,450,colors[2])
                }
                stripes=[]
            }
            danger.removeAll{$0.age>13 && $0.vx==0 && $0.vy==0}
            if phase%144==18 { attack(bossX,bossY-36,speed:2.7,color:colors[2]) }
        }
        if abs(player.x-bossX)<28 && abs(player.y-bossY)<44 { harm() }
        for i in shots.indices where shots[i].tint==colors[1] {
            if shots[i].y>=443 { shots[i].vy = -2.7 }; shots[i].vy+=0.032
        }
        advanceShots()
        // Defeating any master grants the weakness of the next one in this circuit.
        let weak=(boss+2)%3
        for i in shots.indices where shots[i].hits(bossX,bossY-31,22,32) {
            bossHP-=shots[i].power*(shots[i].tint==colors[weak] ? 3:1)
            shots[i].age=900; score+=15; burst(bossX,bossY-29,colors[boss])
        }
        shots.removeAll{$0.age>=900}
        if bossHP<=0 && outcome == .playing {
            let reward=boss+1; wins+=1; score+=700; tone(1060,0.17,0)
            if wins==3 { outcome = .won }
            else { weapons.append(reward); active=weapons.count-1; hearts=min(5,hearts+1); switching=95; beginFight() }
        }
    }
    func android(_ c: Canvas,_ x: Double,_ y: Double,_ kind: Int,_ face: Double) {
        let paint: UInt32=kind<0 ? 0x309bdd : colors[kind]
        let steel: UInt32=kind<0 ? 0x1846a0:0x47536c
        let w: Double=kind<0 ? 1:1.25
        c.rect(x-14*w,y-12*w,11*w,12*w,steel); c.rect(x+4*w,y-12*w,13*w,12*w,steel)
        c.rect(x-10*w,y-32*w,21*w,23*w,paint); c.circle(x,y-42*w,13*w,steel)
        c.rect(x-10*w,y-45*w,21*w,11*w,kind<0 ? 0xffce99:0x25364e)
        c.rect(x+3*face*w,y-44*w,4*w,5*w,kind<0 ? 0x1f4b83:0xffe07d)
        c.rect(x-6*w,y-55*w,10*w,9*w,paint)
        c.circle(x-10*face*w,y-29*w,6*w,steel); c.circle(x+13*face*w,y-28*w,8*w,steel)
        c.circle(x+18*face*w,y-27*w,5*w,paint)
        if kind==0 { c.line(x-11,y-64,x-15,y-77,4,paint); c.line(x+9,y-64,x+14,y-76,4,paint) }
        if kind==1 { c.line(x-18,y-35,x-30,y-45,6,paint); c.line(x+16,y-35,x+29,y-44,6,paint) }
        if kind==2 { c.rect(x-21,y-64,9,20,paint); c.rect(x+12,y-64,9,20,paint) }
    }
    override func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172746)
        let tint=colors[boss]
        for j in 0..<9 {
            let x=Double(j)*119
            c.rect(x,85,94,331,0x213758); c.rect(x+8,99,76,210,0x263e5e)
            for i in 0..<4 { c.rect(x+17,123+Double(i)*39,55,3,tint,0.23) }
            c.circle(x+45,348,24,0x334b65); c.circle(x+45,348,15,0x1e324a)
        }
        for s in shelves {
            c.rect(s.x,s.y,s.width,22,0x435e80); c.rect(s.x,s.y,s.width,4,tint)
            var x=s.x+8; while x<s.x+s.width-4 { c.rect(x,s.y+10,6,5,0x718aa4); x+=31 }
        }
        c.rect(0,477,960,63,0x1e3152)
        for x in stripes { c.rect(x-5,77,10,378,0xf7de62,0.12+Double(phase%12)/35); c.text("!",x-4,83,20,0xffdb61) }
        android(c,bossX,bossY,boss,bossX>player.x ? -1:1)
        c.rect(bossX-31,bossY-91,62,5,0x121b2b); c.rect(bossX-31,bossY-91,62*Double(max(0,bossHP))/Double(20+4*min(2,wins)),5,tint)
        if charge>=35 { c.circle(player.x,player.y-25,23+Double(frame%8),0x9ff8ff,0.25) }
        if grace%16<10 { android(c,player.x,player.y,-1,player.face) }
        if switching>0 { c.rect(263,157,434,64,0x10233d); c.text("获得武器 · \(arms[weapons[active]])",346,176,24,0xb7ffeb) }
        effects(c); hud(c,"MEGA MAN","\(names[boss])    武器 \(arms[weapons[active]])    蓄力 \(charge)%    胜 \(wins)/3",0x7ddfff)
    }
}

private final class GunstarFoundry: Arena {
    var red=0, blue=1, grabbed: Int?, airborne: [Round]=[]
    var troops: [Trooper]=[], gates: [Trooper]=[], bossHP=0, thrown=0
    let chip=["火焰","速射","追踪"]
    let chipColor: [UInt32]=[0xff7546,0x84d4ff,0x8bffb8]
    var bossX: Double { width-100 }
    var bossY: Double { 359+sin(Double(frame)*0.016)*49 }
    override init(_ level: Int) {
        super.init(level)
        width=[1640.0,2030,2380][stage]
        shelves=[Shelf(0,455,width),Shelf(348,385,170),Shelf(893,365,191)]
        bossHP=26+stage*7; blue=(1+stage)%3
        for i in 0..<(9+stage) {
            troops.append(Trooper(151+Double(i)*143,455,5,(i+stage)%3))
        }
        for i in 0...stage+1 { gates.append(Trooper(450+Double(i)*296,455,8,3)) }
    }
    override var details: String { "\(red),\(blue),\(grabbed ?? -1),\(thrown),\(bossHP),\(gates.filter{$0.hp>0}.count)" }
    func fire() {
        tone(275+Double(red*74+blue*58),0.045,(red+blue)%3); let pair=[red,blue].sorted()
        let a=pair[0], b=pair[1], x=player.x+16*player.face, y=player.y-27
        if a==0 && b==0 {
            cooldown=5; shots.append(Round(x,y,player.face*3.5,sin(Double(frame)*0.22)*0.38,4,0xff673d,9))
        } else if a==0 && b==1 {
            cooldown=13
            for v in [-0.72,0,0.72] { shots.append(Round(x,y,player.face*5.5,v,2,0xffab56,5)) }
        } else if a==0 && b==2 {
            cooldown=15; shots.append(Round(x,y,player.face*4,-0.4,4,0xff7f91,7))
        } else if a==1 && b==1 {
            cooldown=4; shots.append(Round(x,y,player.face*8,0,1,0x85dcff,3))
        } else if a==1 && b==2 {
            cooldown=8; shots.append(Round(x,y,player.face*6,0,2,0x8fe2cb,4))
        } else {
            cooldown=19
            for d in [-1.6,1.6] { shots.append(Round(x,y,player.face*3.8,d,2,0x98ff8a,5)) }
        }
    }
    override func step(_ f: InputFrame) {
        guard outcome == .playing else { return }; tick()
        let oldX=player.x
        if stage==1 && player.grounded && player.y>=455 && player.x>426 && player.x<900 {
            player.x=max(19,player.x-0.74)
        }
        if stage==2 && frame%274>184 && player.y>409 {
            for x in [565.0,940.0,1280.0] where abs(player.x-x)<21 { harm() }
        }
        let chipGesture=f.pressed.contains(.alt) && (f.on(.up) || f.on(.down))
        player.move(f,speed:2.3,jump:f.pressed.contains(.up) && !chipGesture,width:width,shelves:shelves)
        for g in gates where g.hp>0 && abs(g.x-player.x)<25 && player.y>409 {
            player.x=oldX<=g.x ? g.x-25:g.x+25
        }
        if f.pressed.contains(.alt) {
            if f.on(.down) { blue=(blue+1)%3 }
            else if f.on(.up) { red=(red+1)%3 }
            else if let i=grabbed, troops.indices.contains(i) {
                airborne.append(Round(player.x,player.y-36,player.face*6.2,-1.9,10,0xffbc6a,12))
                tone(170,0.12,1); grabbed=nil; troops[i].hp=0; thrown+=1; score+=85
            } else if let i=troops.indices.filter({troops[$0].hp>0 && abs(troops[$0].x-player.x)<43 && abs(troops[$0].y-player.y)<48})
                    .min(by:{ abs(troops[$0].x-player.x)<abs(troops[$1].x-player.x) }) {
                grabbed=i; tone(393,0.06,0)
            }
        }
        if f.on(.action) && cooldown==0 && grabbed==nil { fire() }
        for j in troops.indices where troops[j].hp>0 {
            if grabbed==j {
                troops[j].x=player.x; troops[j].y=player.y-48; continue
            }
            let dx=player.x-troops[j].x
            if abs(dx)<380 && abs(dx)>24 {
                let speed=troops[j].role==0 ? 0.92:0.48
                troops[j].x+=dx>0 ? speed : -speed
            }
            let e=troops[j]
            if e.role==2 { troops[j].y=455-abs(sin(Double(frame+j*40)*0.021))*46 }
            if e.role==1 && abs(dx)<490 && (frame+43*j)%194==0 { attack(e.x,e.y-26,speed:2.25,color:0xf586db) }
            if abs(dx)<22 && abs(e.y-player.y)<35 && frame%40==0 { harm() }
        }
        for i in airborne.indices {
            airborne[i].vy+=0.034; airborne[i].fly()
            let b=airborne[i]
            for j in troops.indices where troops[j].hp>0 && b.hits(troops[j].x,troops[j].y-25,15,24) {
                troops[j].hp=0; score+=180; burst(troops[j].x,troops[j].y-25,0xffad66)
            }
            for j in gates.indices where gates[j].hp>0 && b.hits(gates[j].x,427,23,31) {
                gates[j].hp=0; score+=250; burst(gates[j].x,427,0xffcb70)
            }
            if b.hits(bossX,bossY,34,32) { bossHP-=10; airborne[i].age=999; burst(bossX,bossY,0xffb66a) }
        }
        airborne.removeAll{$0.age>139 || $0.y>469}
        for i in shots.indices {
            let s=shots[i]
            if s.tint==0xff673d && s.age>41 { shots[i].age=900; continue }
            if [UInt32(0xff7f91),0x8fe2cb,0x98ff8a].contains(s.tint) {
                let enemies=troops.filter{$0.hp>0 && ($0.x-s.x)*s.vx>0 && abs($0.x-s.x)<400}
                let target=enemies.min{abs($0.x-s.x)<abs($1.x-s.x)}
                let ty=target.map{$0.y-25} ?? bossY
                shots[i].vy=max(-2.8,min(2.8,s.vy*0.88+(ty-s.y)*0.015))
            }
        }
        if bossX-player.x<550 && frame%(155-stage*16)==0 {
            for off in [-0.26,-0.13,0,0.13,0.26] { attack(bossX,bossY,speed:2.3,color:0xe988f7,offset:off) }
        }
        advanceShots(); _ = applyShots(&gates,w:19,h:24)
        if let i=grabbed, troops.indices.contains(i) {
            let hp=troops[i].hp; troops[i].hp=0; _ = applyShots(&troops); troops[i].hp=hp
        } else { _ = applyShots(&troops) }
        for i in shots.indices where shots[i].hits(bossX,bossY,32,34) {
            bossHP-=shots[i].power; shots[i].age=900; burst(bossX,bossY,0xf199f7)
        }
        shots.removeAll{$0.age>=900}
        if bossHP<=0 && outcome == .playing { score+=1200; outcome = .won }
    }
    override func draw(_ c: Canvas) {
        let tone:[UInt32]=[0x483451,0x284454,0x503b42]
        c.rect(0,0,960,540,tone[stage])
        for i in 0..<17 {
            let x=Double(i)*99-camera*0.28
            c.rect(x,104,15,351,0x252f43); c.line(x+5,132,x+103,244,7,0x494e62)
            c.rect(x-28,128,66,9,0x6c7180); c.line(x+7,137,x+7,197,3,0xb98b76)
            c.rect(x-15,197,46,28,0x685763); c.rect(x-11,204,39,4,0xd78e65)
            c.rect(x+9,335,65,80,0x3b4355); c.circle(x+42,366,18,0x252e40); c.circle(x+42,366,11,0x5b6c75)
        }
        for s in shelves {
            let x=s.x-camera
            c.rect(x,s.y,s.width,17,0x6b6470); c.rect(x,s.y+2,s.width,5,0xd8a766)
            var xx=max(x,x+floor(-x/38)*38); while xx<min(x+s.width-12,965) { c.line(xx,s.y+12,xx+11,s.y+6,4,0x262d3e); xx+=38 }
        }
        c.rect(0,472,960,68,0x283144)
        if stage==1 {
            for i in 0..<13 { c.text("‹",426+Double(i)*36-camera,465,20,0xd4aa68) }
        }
        if stage==2 {
            for x in [565.0,940.0,1280.0] {
                c.rect(x-22-camera,451,44,6,0xc4a28a)
                if frame%274>184 {
                    c.line(x-camera,448,x-camera+sin(Double(frame))*5,399,13,0xffa35b)
                    c.line(x-camera,445,x-camera,417,6,0xffdf80)
                } else if frame%274>110 {
                    c.circle(x-camera,445,5,0xff9456)
                }
            }
        }
        for g in gates where g.hp>0 {
            let x=g.x-camera; c.rect(x-20,404,40,50,0x98694d); c.rect(x-16,408,32,42,0x514c50)
            c.line(x-14,411,x+14,447,4,0xc09761); c.line(x+14,411,x-14,447,4,0xc09761)
        }
        for e in troops where e.hp>0 { soldier(c,e.x-camera,e.y,e.x>player.x ? -1:1,0x806db8,0x3c4569) }
        for b in airborne {
            let x=b.x-camera; c.circle(x,b.y,12,0x7964aa)
            let a=Double(b.age)*0.28
            c.line(x-cos(a)*16,b.y-sin(a)*16,x+cos(a)*16,b.y+sin(a)*16,7,0xf1aa75)
        }
        let bx=bossX-camera,by=bossY
        for j in 0..<4 {
            let a=Double(frame)*0.021+Double(j)*1.5708
            c.line(bx,by,bx+cos(a)*59,by+sin(a)*59,9,0x7c7193)
            c.circle(bx+cos(a)*59,by+sin(a)*59,10,0xbb84cd)
        }
        c.circle(bx,by,34,0x545477); c.circle(bx,by,21,0xe2a0ce); c.circle(bx-3,by-2,11,0xfbce81)
        if grace%16<10 {
            soldier(c,player.x-camera,player.y,player.face,0xb64346,0xe86a47)
            c.rect(player.x-camera-7,player.y-54,13,6,0xef8f42); c.rect(player.x-camera-14,player.y-49,10,4,0xf1a254)
        }
        effects(c); hud(c,"GUNSTAR HEROES","\(chip[red]) ＋ \(chip[blue])    投掷 \(thrown)    \(grabbed==nil ? "接近敌人可抓取":"再次按副键投掷")",0xffae75)
    }
}
