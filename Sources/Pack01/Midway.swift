import Foundation
import OldGamesArcadeCore

enum Midway {
    static let games: [Cartridge] = [
        Cartridge("pack01-05", "绿色兵团", "Rush'n Attack", "横版射击",
                  "左右移动，上跳，下蹲。主键刺刀突进，副键发射缴获的火箭。突破哨线，摧毁三座关卡大门。",
                  make: { BorderRaid($0) }, demo: { tick in
                      InputFrame(held: [.right, .action], pressed: tick == 64 ? [.up] : [])
                  }),
        Cartridge("pack01-06", "午夜抵抗", "Midnight Resistance", "横版射击",
                  "左右移动，下键匍匐。主键开火，副键每按一次顺时针转动枪口；鼠标点射可直接瞄准。收集红钥匙，在补给箱旁按上兑换穿甲弹，攻破装甲门。",
                  make: { MidnightRun($0) }, demo: { tick in
                      InputFrame(held: tick > 80 ? [.right, .action, .down] : [.right, .action],
                                 pressed: tick == 78 ? [.alt] : [])
                  }),
        Cartridge("pack01-07", "无敌战将", "Turrican", "横版射击",
                  "左右移动，上跳。副键切换动力轮，穿过矮洞。按住主键后用上下旋转光束，收齐三枚晶体再击破反应堆。",
                  make: { CrystalWorld($0) }, demo: { tick in
                      InputFrame(held: [.right], pressed: tick == 42 ? [.alt] : [])
                  }),
        Cartridge("pack01-08", "日落骑士", "Sunset Riders", "横版射击",
                  "左右疾走，主键连射，上键跃上屋廊，下键落街。副键滑铲闪弹，击倒枪手和悬赏头目，前往下一个小镇。",
                  make: { BountyTrail($0) }, demo: { tick in
                      InputFrame(held: [.right, .action], pressed: tick == 30 ? [.alt] : (tick == 80 ? [.up] : []))
                  })
    ]
}

private func bounded(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(high, max(low, value))
}
private func axis(_ i: InputFrame) -> Double {
    (i.held.contains(.right) ? 1.0 : 0.0) - (i.held.contains(.left) ? 1.0 : 0.0)
}
private struct Tracer {
    var x, y, vx, vy: Double
    var power: Int = 1
    mutating func fly() { x += vx; y += vy }
    var gone: Bool { x < -25 || x > 3000 || y < 52 || y > 510 }
}
private struct Footman {
    var x, y, home: Double
    var hp: Int
    let role: Int
    init(_ x: Double, _ y: Double, _ hp: Int, _ role: Int) {
        self.x = x
        self.y = y
        self.home = x
        self.hp = hp
        self.role = role
    }
}
private protocol MidwayAudio: ArcadeAudioSource {
    var tones: [ArcadeTone] { get set }
}
extension MidwayAudio {
    func cue(_ pitch: Double, _ duration: Double, _ gain: Double, _ voice: Int) {
        if tones.count < 8 { tones.append(ArcadeTone(pitch, duration, gain, voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let pending = tones
        tones.removeAll(keepingCapacity: true)
        return pending
    }
}
private struct Suit {
    var hp = 5
    var flash = 0
    mutating func hit() -> Bool {
        guard flash == 0 else { return false }
        hp -= 1
        flash = 105
        return true
    }
}
private func hud(_ c: Canvas, _ accent: UInt32, _ title: String, _ sub: String,
                 _ detail: String, _ health: Int, _ score: Int) {
    c.rect(0, 0, 960, 59, 0x121820)
    c.rect(0, 57, 960, 2, accent)
    c.rect(18, 12, 4, 32, accent)
    c.text(title, 34, 11, 23, 0xFFF7DC)
    c.text(sub, 193, 20, 14, accent)
    c.text(detail, 442, 18, 16, 0xDFEAEC)
    for n in 0..<5 {
        c.rect(751 + Double(n)*13, 23, 9, 14, n < health ? accent : 0x37424A)
    }
    c.text(String(format: "%06d", score), 858, 16, 20, 0xFFFFFF)
}
private func verdict(_ c: Canvas, _ state: Outcome, _ accent: UInt32) {
    guard state != .playing else { return }
    c.rect(288, 198, 384, 94, 0x101723, 0.94)
    c.rect(288, 198, 384, 4, accent)
    c.text(state == .won ? "任务完成" : "作战结束", 410, 209, 32, 0xFFEDBF)
    c.text("R  重新挑战", 432, 257, 16, accent)
}
private func stake(_ c: Canvas, _ x: Double, _ y: Double, _ facing: Double,
                   _ coat: UInt32, _ cap: UInt32, _ pose: Double, crouch: Bool = false) {
    let shoulder = y - (crouch ? 17 : 32)
    c.line(x-2, y-12, x-5-pose, y-2, 5, 0x111922)
    c.line(x+2, y-12, x+6+pose, y-2, 5, coat)
    c.rect(x-8, shoulder, 15, y-shoulder-10, coat)
    c.rect(x-8, shoulder+7, 15, 4, 0x32333B)
    c.rect(x-5, shoulder-11, 11, 11, 0xE5AB7E)
    c.rect(x-7, shoulder-14, 15, 5, cap)
    c.line(x, shoulder+3, x+facing*12, shoulder+9, 4, 0xDEAE88)
}
private func bolts(_ c: Canvas, _ shots: [Tracer], _ camera: Double, _ col: UInt32) {
    for s in shots {
        c.line(s.x-camera-s.vx*1.5, s.y-s.vy*1.5, s.x-camera, s.y, s.power > 1 ? 5 : 3, col)
    }
}

private final class BorderRaid: ArcadeGame, MidwayAudio {
    var tones: [ArcadeTone] = []
    private(set) var outcome: Outcome = .playing
    private(set) var score = 0
    private let initial: Int
    private var stage = 1, tick = 0, ammo = 0, cut = 0, reload = 0, gate = 6
    private var x = 70.0, y = 426.0, vy = 0.0, facing = 1.0
    private var length = 0.0
    private var squatting = false
    private var men: [Footman] = [], caches: [Double] = []
    private var rockets: [Tracer] = [], rounds: [Tracer] = []
    private var suit = Suit()
    init(_ level: Int) {
        initial = min(3, max(1, level))
        arrange(initial)
    }
    private func arrange(_ n: Int) {
        stage = n; x = 70; y = 426; vy = 0; facing = 1; cut = 0; reload = 0
        length = 1220 + Double(n)*210; gate = 3+n; ammo = 0
        men = (0..<(5+n)).map { j in Footman(225+Double(j)*171, 426, j%3 == 2 ? 2 : 1, (j+n)%3) }
        caches = [360, length-215]
        rockets = []; rounds = []
    }
    var stateKey: String {
        "\(stage)/\(Int(x))/\(Int(y))/\(ammo)/\(gate)/\(suit.hp)/\(cut)/\(men.map(\.hp))/\(score)"
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { score = 0; tick = 0; suit = Suit(); arrange(initial); outcome = .playing }
            return
        }
        tick += 1; cut = max(0, cut-1); reload = max(0, reload-1); suit.flash = max(0, suit.flash-1)
        let dx = axis(i)
        if dx != 0 { facing = dx }
        squatting = i.held.contains(.down) && y >= 425
        if i.pressed.contains(.up) && y >= 425 { vy = -6.2 }
        vy += 0.19; y += vy
        if y >= 426 { y = 426; vy = 0 }
        if (i.held.contains(.action) || i.pressed.contains(.action)) && cut == 0 { cut = 31; cue(480,0.045,0.12,3) }
        let lunge = cut >= 23 && !squatting ? facing*1.65 : 0
        x = bounded(x + dx*(squatting ? 0.55 : 1.9) + lunge, 24, length)
        let bladeY = y - (squatting ? 15.0 : 28.0)
        if i.held.contains(.alt) || i.pressed.contains(.alt) {
            if reload == 0 && ammo > 0 {
                rockets.append(Tracer(x:x+facing*17, y:bladeY, vx:facing*6.2, vy:0, power:4))
                ammo -= 1; reload = 45; cue(75,0.16,0.18,2)
            }
        }
        if let n = caches.firstIndex(where: { abs($0-x)<22 && y>396 }) {
            cue(660,0.08,0.15,1); ammo += 2; score += 50; caches.remove(at:n)
        }
        for j in men.indices where men[j].hp > 0 {
            let gap = x-men[j].x
            let side = gap >= 0 ? 1.0 : -1.0
            if abs(gap)<300 && abs(gap)>26 {
                men[j].x += side * (men[j].role == 1 ? 1.05 : 0.55)
            }
            if men[j].role == 2 && (tick+j*23)%(200-stage*19)==0 && abs(gap)<650 {
                rounds.append(Tracer(x:men[j].x, y:397, vx:side*3, vy:0))
            }
            let reach = (men[j].x-x)*facing
            if cut == 28 && reach >= -8 && reach < 65 && abs(y-men[j].y)<42 {
                men[j].hp -= 1; men[j].x += facing*15
                if men[j].hp <= 0 { score += 150; if men[j].role == 2 { caches.append(men[j].x) } }
            }
            if men[j].hp>0 && abs(gap)<18 && y>390 { _ = suit.hit() }
        }
        if cut == 28 && x>length-58 && facing>0 { gate -= 1 }
        for j in rockets.indices {
            rockets[j].fly()
            let r = rockets[j]
            if r.x > length-12 { gate -= 3; rockets[j].x = -100; continue }
            if let hit = men.firstIndex(where: { $0.hp>0 && abs($0.x-r.x)<16 && abs($0.y-22-r.y)<30 }) {
                men[hit].hp = 0; score += 175; rockets[j].x = -100
            }
        }
        rockets.removeAll { $0.gone }
        for j in rounds.indices {
            rounds[j].fly()
            if abs(rounds[j].x-x)<11 && rounds[j].y>y-(squatting ? 23:44) && rounds[j].y<y {
                _ = suit.hit(); rounds[j].x = -100
            }
        }
        rounds.removeAll { $0.gone }
        if suit.hp<=0 { outcome = .lost }
        else if gate<=0 { score += 700; if stage==3 { outcome = .won } else { arrange(stage+1); suit.hp = min(5,suit.hp+1) } }
    }
    func draw(_ c: Canvas) {
        let cam = bounded(x-260,0,length-865)
        let skies: [UInt32] = [0x68848D,0x71677D,0x2E4254]
        c.rect(0,0,960,540,skies[stage-1])
        c.circle(756,137,42,0xF3CF9B)
        for j in 0..<18 {
            let bx = Double(j)*93 - cam*0.25
            let top = 178+Double((j*31)%60)
            c.rect(bx,top,90,300,0x435763)
            for k in 0..<3 { c.rect(bx+Double(k)*24+8,top+15,12,5,0x8B9B91) }
            if j%3==0 { c.rect(bx+42,top-64,6,64,0x344A50); c.line(bx+44,top-65,bx+68,top-45,2,0x344A50) }
        }
        for j in 0..<37 {
            let p = Double(j)*60-cam*0.8
            c.rect(p,312,6,115,0x2B4247)
            c.line(p,317,p+60,349,2,0xCBD0B1); c.line(p,350,p+60,317,2,0xCBD0B1)
        }
        c.rect(0,427,960,113,0x393E3D); c.rect(0,427,960,8,0xB0A77E)
        for j in 0..<32 {
            let xx = Double(j)*77-cam
            c.line(xx,461,xx+31,461,3,0x626557)
        }
        let wall = length-cam
        c.rect(wall-8,293,85,134,0x38463D)
        for j in 0..<5 { c.rect(wall-7,305+Double(j)*23,84,6,0x7C8167) }
        c.text("0\(stage)",wall+11,331,26,0xD5C9A1)
        for k in caches {
            let bx = k-cam; c.rect(bx-11,408,22,18,0xC39249); c.line(bx-7,421,bx+7,413,3,0x2A433C)
        }
        for e in men where e.hp>0 {
            let d = e.x>x ? -1.0 : 1.0
            stake(c,e.x-cam,e.y,d,e.role==2 ? 0xA18A65:0x61734C,0x373B33,sin(Double(tick)*0.1)*2)
            c.line(e.x-cam,e.y-24,e.x-cam+d*22,e.y-24,4,0x2A3538)
        }
        if suit.flash%12<8 {
            stake(c,x-cam,y,facing,0x4D8AA1,0xD4DAA0,sin(x*0.16)*3,crouch:squatting)
            let by = y-(squatting ? 13.0:24.0)
            c.line(x-cam+facing*8,by,x-cam+facing*(cut>20 ? 49:23),by-1,4,0xECEDD5)
        }
        bolts(c,rounds,cam,0xF6B555); bolts(c,rockets,cam,0xF8EFAB)
        hud(c,0xA8D58B,"绿色兵团",["I   边境仓库","II   雷达哨线","III   军械库"][stage-1],
            "火箭 \(ammo)     铁门 \(max(0,gate))",suit.hp,score)
        verdict(c,outcome,0xA8D58B)
    }
}

private final class MidnightRun: ArcadeGame, MidwayAudio {
    var tones: [ArcadeTone] = []
    private(set) var outcome: Outcome = .playing
    private(set) var score = 0
    private let initial: Int
    private var phase = 1, ticks = 0, aim = 0, keys = 0, pierce = 0, reload = 0, barrier = 8
    private var x = 68.0, width = 0.0
    private var prone = false
    private var suit = Suit()
    private var guns: [Footman] = [], fallen: [Double] = []
    private var fire: [Tracer] = [], returnFire: [Tracer] = []
    init(_ n: Int) { initial = min(3,max(1,n)); load(initial) }
    private func load(_ n: Int) {
        phase = n; width = 1380+Double(n)*155; x = 68; aim = 0; keys = 0
        pierce = 0; reload = 0; barrier = 5+n*2; prone = false
        fallen = []; fire = []; returnFire = []
        guns = (0..<(5+n)).map { j in
            Footman(278+Double(j)*168, j%3==1 ? 320:418, 2+(j%3==1 ? 1 : 0), (n+j)%3)
        }
    }
    private var bazaar: Double { width*0.64 }
    var stateKey: String {
        "\(phase)/\(Int(x))/\(aim)/\(prone)/\(keys)/\(pierce)/\(barrier)/\(guns.map(\.hp))/\(suit.hp)/\(score)"
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { suit = Suit(); ticks = 0; score = 0; load(initial); outcome = .playing }
            return
        }
        ticks += 1; reload = max(0,reload-1); suit.flash = max(0,suit.flash-1)
        prone = i.held.contains(.down)
        x = bounded(x+axis(i)*(prone ? 0.95:2.25),24,width-20)
        let muzzle = prone ? 426.0 : 404.0
        if i.pressed.contains(.alt) { aim = (aim+1)%8; cue(325,0.035,0.09,1) }
        if i.held.contains(.click) || i.pressed.contains(.click) {
            let angle = atan2(i.y-muzzle,i.x+bounded(x-230,0,width-888)-x)
            if angle.isFinite { aim = (Int((angle/(Double.pi/4)).rounded())+8)%8 }
        }
        let a = Double(aim)*Double.pi/4
        if reload==0 && (i.held.contains(.action) || i.pressed.contains(.action) || i.held.contains(.click) || i.pressed.contains(.click)) {
            let power = pierce>0 ? 3:1
            cue(power == 3 ? 184 : 125,0.045,0.12,2)
            fire.append(Tracer(x:x+cos(a)*17, y:muzzle+sin(a)*17, vx:cos(a)*7.2,vy:sin(a)*7.2,power:power))
            pierce = max(0,pierce-1); reload = power==3 ? 8:13
        }
        for j in guns.indices where guns[j].hp>0 {
            let range = abs(guns[j].x-x)
            if range<700 && (ticks+j*37)%(200-phase*18)==0 {
                let dir = x>guns[j].x ? 1.0 : -1.0
                let cy = guns[j].y-15
                let v = guns[j].y<400 ? (403-cy)/max(35,range)*2.6 : 0
                returnFire.append(Tracer(x:guns[j].x,y:cy,vx:dir*2.6,vy:v))
            }
        }
        for j in fire.indices {
            fire[j].fly()
            let s = fire[j]
            if s.x>width-30 && s.y>350 && s.y<448 { barrier -= s.power; fire[j].x = -100; continue }
            if let k = guns.firstIndex(where: { $0.hp>0 && abs(s.x-$0.x)<19 && abs(s.y-($0.y-14))<26 }) {
                guns[k].hp -= s.power; fire[j].x = -100
                if guns[k].hp<=0 { fallen.append(guns[k].x); score += 200 }
            }
        }
        fire.removeAll { $0.gone || $0.y>440 }
        for j in returnFire.indices {
            returnFire[j].fly()
            if abs(x-returnFire[j].x)<(prone ? 16:10) && returnFire[j].y>=(prone ? 419:394) && returnFire[j].y<443 {
                if suit.hit(), keys>0 { keys -= 1; fallen.append(bounded(x-62,20,width-25)) }
                returnFire[j].x = -100
            }
        }
        returnFire.removeAll { $0.gone || $0.y>445 }
        let found = fallen.filter { abs($0-x)<23 }.count
        fallen.removeAll { abs($0-x)<23 }; keys += found; score += found*40
        if found > 0 { cue(784,0.11,0.13,0) }
        if abs(x-bazaar)<57 && i.pressed.contains(.up) && keys>=2 {
            cue(523,0.15,0.16,1); keys -= 2; pierce += 30; suit.hp = min(5,suit.hp+1); score += 100
        }
        if suit.hp<=0 { outcome = .lost }
        else if barrier<=0 && x>width-90 {
            score += 600
            if phase==3 { outcome = .won } else { load(phase+1) }
        }
    }
    func draw(_ c: Canvas) {
        let cam = bounded(x-230,0,width-888)
        c.rect(0,0,960,540,0x191F3A)
        c.circle(700,145,39,0xD8D8BE); c.circle(715,136,37,0x191F3A)
        for j in 0..<19 {
            let bx = Double(j)*75-cam*0.28
            let roof = 174+Double((j*37)%111)
            c.rect(bx,roof,68,450-roof,0x303651)
            for k in 0..<4 { c.rect(bx+10,roof+Double(k)*25+9,11,4,k%2==0 ? 0xAD775A:0x5F7883) }
        }
        c.rect(0,440,960,100,0x263244)
        for j in 0..<48 {
            let p = Double(j)*47-cam
            c.rect(p,441,44,6,0x7A8594); c.line(p,462,p+44,462,2,0x465567)
        }
        let booth = bazaar-cam
        c.rect(booth-48,348,96,92,0x374C52); c.rect(booth-43,354,86,25,0x142C39)
        c.text("2 KEYS",booth-34,356,17,0xFFD187)
        c.rect(booth-18,393,36,28,0xB8854D); c.rect(booth-10,402,20,5,0xEAD798)
        let gateX = width-cam
        c.rect(gateX-28,322,74,118,0x554456)
        for j in 0..<6 { c.rect(gateX-27,330+17*Double(j),72,5,barrier>0 ? 0xA67D76:0x3E4557) }
        for e in guns {
            let gx = e.x-cam
            if e.y<400 { c.rect(gx-38,e.y+2,76,10,0x607D80); c.rect(gx-3,e.y+12,6,112,0x435665) }
            if e.hp>0 {
                c.rect(gx-14,e.y-19,28,21,0x5B687B); c.circle(gx,e.y-16,12,0x898D9C)
                c.circle(gx,e.y-15,5,0xF86566); c.line(gx,e.y-15,gx+(x>e.x ? 19:-19),e.y-15,5,0xCCD1C6)
            }
        }
        for k in fallen {
            let bx=k-cam
            c.circle(bx-4,427,6,0xFF8A76); c.circle(bx-4,427,2,0x20283A)
            c.line(bx,427,bx+11,427,3,0xFF8A76); c.rect(bx+7,428,3,4,0xFF8A76)
        }
        if suit.flash%12<8 {
            let px=x-cam, by=prone ? 426.0:404.0, a=Double(aim)*Double.pi/4
            if prone {
                c.rect(px-18,428,32,8,0x326E93); c.rect(px+4,418,12,10,0xD5A17B); c.rect(px+3,417,13,4,0xD24548)
            } else { stake(c,px,440,cos(a)>=0 ? 1:-1,0x3784AC,0xCD5456,sin(x*0.1)*3) }
            c.line(px,by,px+cos(a)*26,by+sin(a)*26,5,0xDBDFD7)
            c.circle(px+cos(a)*38,by+sin(a)*38,2,0xE66664)
        }
        bolts(c,fire,cam,0x90F0ED); bolts(c,returnFire,cam,0xF69B6D)
        hud(c,0xEFA594,"午夜抵抗",["I   码头","II   精炼厂","III   装甲基地"][phase-1],
            "红钥 \(keys)   穿甲 \(pierce)   门 \(max(0,barrier))",suit.hp,score)
        verdict(c,outcome,0xEFA594)
    }
}

private final class CrystalWorld: ArcadeGame, MidwayAudio {
    var tones: [ArcadeTone] = []
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    private let initial: Int
    private var zone = 1, tick = 0, core = 15, pulse = 0
    private var x=68.0, y=422.0, vy=0.0, facing=1.0, angle=0.0
    private var roll=false, beam=false
    private var suit = Suit()
    private var tunnels: [(Double,Double)] = []
    private var shards: [(Double,Double)] = []
    private var bugs: [Footman] = [], acid: [Tracer] = []
    private var reactor = 0.0
    init(_ n: Int) { initial=min(3,max(1,n)); carve(initial) }
    private func carve(_ n: Int) {
        zone=n; x=68; y=422; vy=0; roll=false; beam=false; angle=0
        core=12+n*3; reactor=1250+Double(n)*130; acid=[]
        tunnels=[(305+Double(n)*14,474+Double(n)*18),(835+Double(n)*19,1015+Double(n)*21)]
        shards=[(tunnels[0].0+70,410),(630+Double(n)*18,339),(tunnels[1].0+75,410)]
        bugs=(0..<(4+n)).map { j in
            Footman(210+Double(j)*175,j%2==0 ? 338:415,2+n,j%2)
        }
    }
    var stateKey: String {
        "\(zone)/\(Int(x))/\(Int(y))/\(Int(angle*100))/\(roll)/\(shards.count)/\(core)/\(bugs.map(\.hp))/\(suit.hp)"
    }
    private func tunnel(_ at: Double) -> Bool {
        tunnels.contains { at > $0.0-10 && at < $0.1+10 }
    }
    private func inBeam(_ tx: Double, _ ty: Double) -> Bool {
        let ox=tx-x, oy=ty-(y-26), dx=cos(angle)*facing, dy=sin(angle)
        let projection=ox*dx+oy*dy
        return projection>=0 && projection<=282 && abs(ox*dy-oy*dx)<19
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { score=0; tick=0; suit=Suit(); carve(initial); outcome = .playing }
            return
        }
        tick += 1; pulse=max(0,pulse-1); suit.flash=max(0,suit.flash-1)
        if i.pressed.contains(.alt) && (!roll || !tunnel(x)) { roll.toggle(); cue(roll ? 174 : 349,0.10,0.13,1) }
        beam = !roll && (i.held.contains(.action) || i.pressed.contains(.action))
        let dx=axis(i)
        if dx != 0 { facing=dx }
        if beam {
            let up=i.held.contains(.up) ? -1.0:0.0
            angle=bounded(angle+(up+(i.held.contains(.down) ? 1.0:0.0))*0.027,-Double.pi/2,Double.pi/2)
        } else if i.pressed.contains(.up) && y>=421 && !tunnel(x) { vy=roll ? -5.1:-6.6 }
        vy += 0.2; y += vy
        if y>=422 { y=422; vy=0 }
        if tunnel(x) && roll && y<420 { y=422; vy=0 }
        let dest=bounded(x+dx*(roll ? 3.15:(beam ? 0.86:2.05)),20,reactor-40)
        if !tunnel(dest) || (roll && y>=420) { x=dest }
        let count=shards.count
        shards.removeAll { abs($0.0-x)<20 && abs($0.1-(y-(roll ? 10:25)))<24 }
        score += (count-shards.count)*210
        if count != shards.count { cue(990,0.13,0.13,0) }
        let strikes=beam && pulse==0
        if strikes { pulse=8; if tick%3==0 { cue(248+angle*44,0.075,0.10,1) } }
        for j in bugs.indices where bugs[j].hp>0 {
            let beat=Double(tick)*0.026+Double(j)
            bugs[j].x=bugs[j].home+sin(beat)*45
            let fly=bugs[j].role==0
            bugs[j].y=fly ? 341+sin(beat*0.7)*21:415
            if strikes && inBeam(bugs[j].x,bugs[j].y) {
                bugs[j].hp -= 1
                if bugs[j].hp<=0 { score += 150; continue }
            }
            if abs(bugs[j].x-x)<21 && abs(bugs[j].y-(y-(roll ? 10:25)))<24 {
                if roll && !fly { bugs[j].hp=0; score += 140 } else { _=suit.hit() }
            }
            if fly && abs(bugs[j].x-x)<300 && (tick+j*19)%(180-zone*14)==0 {
                acid.append(Tracer(x:bugs[j].x,y:bugs[j].y,vx:0,vy:1.9))
            }
        }
        if abs(reactor-x)<370 && tick%(165-zone*15)==0 {
            acid.append(Tracer(x:reactor-18,y:391,vx:-2.5,vy:0))
            if zone>1 { acid.append(Tracer(x:reactor-18,y:381,vx:-2.2,vy:-0.45)) }
        }
        for j in acid.indices {
            acid[j].fly()
            if abs(acid[j].x-x)<12 && abs(acid[j].y-(y-(roll ? 10:25)))<(roll ? 10:21) {
                _=suit.hit(); acid[j].x = -100
            }
        }
        acid.removeAll { $0.gone || $0.y>424 }
        if strikes && shards.isEmpty && inBeam(reactor,391) { core -= 1 }
        if suit.hp<=0 { outcome = .lost }
        else if core<=0 {
            score += 800
            if zone==3 { outcome = .won } else { carve(zone+1); suit.hp=min(5,suit.hp+1) }
        }
    }
    func draw(_ c: Canvas) {
        let cam=bounded(x-250,0,reactor-849)
        c.rect(0,0,960,540,0x151A39)
        let mineral: [UInt32]=[0x58879B,0x8986B4,0x5F9B83]
        for j in 0..<21 {
            let bx=Double(j)*78-cam*0.33, peak=140+Double((j*37)%135)
            c.line(bx,422,bx+37,peak,25,0x2A3959)
            c.line(bx+29,peak+20,bx+38,peak,5,mineral[zone-1])
            c.circle(bx+16,130+Double((j*79)%150),1.6,0xBECBEA)
        }
        c.rect(0,423,960,117,0x333D52)
        for j in 0..<69 {
            let bx=Double(j)*26-cam
            c.line(bx,424,bx+15,427,4,mineral[zone-1])
        }
        for t in tunnels {
            let left=t.0-cam, w=t.1-t.0
            c.rect(left,330,w,67,0x40536C); c.rect(left,385,w,11,0x6B8693)
            for k in 0..<5 {
                let px=left+Double(k)*32+6
                c.line(px,329,px+9,307-Double(k%2)*12,8,mineral[zone-1])
            }
        }
        for gem in shards {
            let bx=gem.0-cam, by=gem.1
            c.circle(bx,by,15,0x4BBCA7,0.25)
            c.line(bx-5,by,bx,by-8,4,0x9DEEDD); c.line(bx,by-8,bx+5,by,4,0xC5FFE8)
            c.line(bx+5,by,bx,by+7,4,0x76B9DB); c.line(bx,by+7,bx-5,by,4,0x74CFCA)
        }
        for e in bugs where e.hp>0 {
            let bx=e.x-cam
            if e.role==0 {
                c.line(bx,e.y,bx-17,e.y-9,5,0x91C0AE); c.line(bx,e.y,bx+17,e.y-9,5,0x91C0AE)
            } else { c.line(bx-16,e.y+7,bx+16,e.y+7,5,0x7D6C84) }
            c.circle(bx,e.y,10,0x946179); c.circle(bx-3,e.y-2,4,0xFDDB8B)
        }
        let r=reactor-cam
        c.rect(r-16,339,38,84,0x536A7C)
        c.circle(r,390,24,shards.isEmpty ? 0xC46D91:0x687389); c.circle(r,390,12,0xF7CCAB)
        if suit.flash%12<8 {
            let px=x-cam
            if roll {
                c.circle(px,y-10,12,0xD1DCDA); c.circle(px,y-10,8,0x496788)
                c.line(px,y-10,px+cos(x/10)*8,y-10+sin(x/10)*8,3,0xF3DC80)
            } else {
                stake(c,px,y,facing,0x8498AF,0xDACB8F,sin(x*0.1)*3)
                c.rect(px-7,y-43,14,5,0x53BDC7); c.circle(px-facing*7,y-29,7,0xADBBC9)
            }
        }
        if beam {
            let sx=x-cam, sy=y-26, ex=sx+facing*cos(angle)*282, ey=sy+sin(angle)*282
            c.line(sx,sy,ex,ey,9,0x7BD7EF,0.46); c.line(sx,sy,ex,ey,3,0xE8FDFE)
        }
        for b in acid { c.circle(b.x-cam,b.y,5,0xDBBB65); c.circle(b.x-cam-1,b.y-1,2,0xF5EEA0) }
        hud(c,0x89DDD1,"无敌战将",["I   水晶洞","II   回声隧道","III   能量井"][zone-1],
            "晶体 \(3-shards.count)/3    核心 \(max(0,core))",suit.hp,score)
        verdict(c,outcome,0x89DDD1)
    }
}

private final class BountyTrail: ArcadeGame, MidwayAudio {
    var tones: [ArcadeTone] = []
    private(set) var score=0
    private(set) var outcome: Outcome = .playing
    private let initial: Int
    private let badges=["COPPER JACK","RED ELLA","SILVER HAWK"]
    private var town=1, tick=0, slide=0, breath=0, reload=0, swap=0
    private var x=65.0, y=436.0, target=436.0, from=436.0, facing=1.0, extent=0.0
    private var suit=Suit()
    private var gang: [Footman]=[], bullets: [Tracer]=[], lead: [Tracer]=[]
    init(_ n: Int) { initial=min(3,max(1,n)); enter(initial) }
    private func enter(_ n: Int) {
        town=n; x=65; y=436; target=436; from=436; extent=1310+Double(n)*147
        slide=0; breath=0; swap=0; reload=0; facing=1; bullets=[]; lead=[]
        gang=(0..<(4+n)).map { j in
            Footman(300+Double(j)*175, (j+n)%2==0 ? 313:436, 2+j%2, j%2)
        }
        gang.append(Footman(extent-95,313,9+3*n,2))
    }
    var stateKey: String {
        "\(town)/\(Int(x))/\(Int(y))/\(Int(target))/\(slide)/\(gang.map(\.hp))/\(score)/\(suit.hp)"
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { suit=Suit(); score=0; tick=0; enter(initial); outcome = .playing }
            return
        }
        tick += 1; slide=max(0,slide-1); breath=max(0,breath-1); reload=max(0,reload-1)
        suit.flash=max(0,suit.flash-1)
        let dx=axis(i)
        if dx != 0 && slide==0 { facing=dx }
        if i.pressed.contains(.alt) && breath==0 && swap==0 { slide=34; breath=86; cue(168,0.08,0.09,3) }
        if swap==0 && slide==0 {
            let next: Double = i.pressed.contains(.up) ? 313:(i.pressed.contains(.down) ? 436:target)
            if target != next { from=y; target=next; swap=42 }
        }
        if swap>0 {
            swap -= 1
            let t=1-Double(swap)/42.0
            y=from+(target-from)*t-sin(t*Double.pi)*48
        }
        x=bounded(x+(slide>0 ? facing*3.7 : dx*2.12),22,extent-55)
        if (i.held.contains(.action) || i.pressed.contains(.action)) && reload==0 {
            bullets.append(Tracer(x:x+facing*17,y:y-(slide>0 ? 14:27),vx:facing*7.9,vy:0))
            reload=13; cue(150,0.052,0.14,3)
        }
        for j in gang.indices where gang[j].hp>0 {
            let chief=gang[j].role==2
            let rate=chief ? 140-town*17:233-town*19
            if chief {
                if abs(gang[j].x-x)<700 {
                    let floorChange=(tick/215)%2==0 ? 313.0:436.0
                    gang[j].y += bounded(floorChange-gang[j].y,-5,5)
                    gang[j].x=gang[j].home+sin(Double(tick)*0.026)*39
                }
            } else { gang[j].x=gang[j].home+sin(Double(tick+j*39)*0.019)*26 }
            let dir=x<gang[j].x ? -1.0:1.0
            if (tick+27*j)%rate==0 && abs(gang[j].x-x)<610 {
                let px=gang[j].x+dir*17, py=gang[j].y-27
                lead.append(Tracer(x:px,y:py,vx:dir*(chief ? 4.3:3.3),vy:0))
                if chief {
                    let gap=max(75,abs(gang[j].x-x))
                    let dy=bounded((y-29-py)/gap*3.3,-1.2,1.2)
                    lead.append(Tracer(x:px,y:py-6,vx:dir*3.3,vy:dy))
                }
            }
            if abs(gang[j].x-x)<19 && abs(gang[j].y-y)<26 {
                if slide>0 && !chief { gang[j].hp=0; score+=160 }
                else if slide==0 { _=suit.hit() }
            }
        }
        for j in bullets.indices {
            bullets[j].fly()
            let s=bullets[j]
            if let k=gang.firstIndex(where: { $0.hp>0 && abs($0.x-s.x)<15 && abs($0.y-22-s.y)<25 }) {
                gang[k].hp -= 1; bullets[j].x = -100
                if gang[k].hp==0 { cue(gang[k].role==2 ? 700 : 370,0.13,0.12,1); score += gang[k].role==2 ? 900:160 }
            }
        }
        bullets.removeAll { $0.gone }
        for j in lead.indices {
            lead[j].fly()
            if abs(x-lead[j].x)<13 && abs(y-23-lead[j].y)<24 && slide==0 {
                _=suit.hit(); lead[j].x = -100
            }
        }
        lead.removeAll { $0.gone }
        if suit.hp<=0 { outcome = .lost }
        else if let boss=gang.last, boss.hp<=0 && x>extent-160 {
            if town==3 { outcome = .won } else { enter(town+1); suit.hp=min(5,suit.hp+1) }
        }
    }
    private func cowboy(_ c: Canvas, _ px: Double, _ py: Double, _ dir: Double,
                        _ coat: UInt32, _ hat: UInt32, boss: Bool=false) {
        stake(c,px,py,dir,coat,hat,sin(px*0.09)*2)
        c.rect(px-13,py-43,26,3,hat); c.rect(px-6,py-50,13,9,hat)
        c.rect(px-4,py-32,8,5,0xE9A855)
        c.line(px+dir*10,py-24,px+dir*23,py-25,4,0xE1D9C3)
        if boss { c.circle(px-3,py-27,2,0xFFE7A3) }
    }
    func draw(_ c: Canvas) {
        let cam=bounded(x-240,0,extent-860)
        let sky: [UInt32]=[0xEBB58B,0xE0A08D,0xCB8A87]
        c.rect(0,0,960,540,sky[town-1]); c.circle(684,133,46,0xFFE3A0)
        for j in 0..<13 {
            let p=Double(j)*114-cam*0.21, h=155+Double((j*29)%70)
            c.rect(p,h,80,350-h,0xBB816F); c.rect(p-17,h+33,125,310-h,0xBB816F)
        }
        for j in 0..<17 {
            let bx=Double(j)*142-cam, roof=224+Double((j*13)%30)
            if bx < -180 || bx > 970 { continue }
            let plank: UInt32=j%2==0 ? 0xA9684F:0xAE8063
            c.rect(bx,roof,138,436-roof,plank); c.rect(bx-4,roof-6,145,10,0x704A41)
            for k in 0..<6 { c.line(bx+Double(k)*24,roof+8,bx+Double(k)*24,432,1,0x865E4F) }
            for k in 0..<2 {
                let wx=bx+23+Double(k)*69
                c.rect(wx,roof+12,29,37,0x473D43); c.rect(wx+13,roof+12,3,37,0xCD9A73)
            }
            c.rect(bx-2,309,143,8,0x52443E); c.rect(bx+9,317,6,119,0x795843)
            c.rect(bx+124,317,6,119,0x795843); c.rect(bx+52,370,34,66,0x654940)
            if j%3==1 {
                c.rect(bx+26,329,85,22,0xE3BC88)
                c.text(["SALOON","STABLE","SHERIFF"][(j/3)%3],bx+37,331,13,0x654940)
            }
        }
        c.rect(0,437,960,103,0xC59B72); c.rect(0,437,960,5,0xE5BE88)
        for j in 0..<40 {
            let bx=Double(j)*58-cam
            c.line(bx,470+Double(j%3)*8,bx+13,470+Double(j%3)*8,2,0xA87F5E)
        }
        for e in gang where e.hp>0 {
            cowboy(c,e.x-cam,e.y,x>e.x ? 1:-1,e.role==2 ? 0x633C59:0x7C584C,
                   e.role==2 ? 0x352E3E:0x694C35,boss:e.role==2)
            if e.role==2 {
                c.rect(e.x-cam-20,e.y-60,40,3,0x48343A)
                c.rect(e.x-cam-20,e.y-60,40*Double(e.hp)/Double(9+town*3),3,0xFFCF82)
            }
        }
        if suit.flash%12<8 {
            if slide>0 {
                c.line(x-cam-facing*14,y-2,x-cam+facing*9,y-3,6,0x315365)
                c.line(x-cam-facing*6,y-6,x-cam,y-17,8,0x4585A1)
                c.circle(x-cam,y-21,5,0xDAA47C); c.rect(x-cam-10,y-27,20,3,0xEEE0AF)
                c.line(x-cam+facing*4,y-14,x-cam+facing*24,y-14,3,0xE6DCCA)
            } else { cowboy(c,x-cam,y,facing,0x3C7897,0xE7CA91) }
        }
        bolts(c,bullets,cam,0xFFF3AA); bolts(c,lead,cam,0xFB714D)
        hud(c,0xE5B775,"日落骑士","WANTED   "+badges[town-1],
            "赏金 $\(town*500)   滑铲 "+(breath==0 ? "就绪":"恢复中"),suit.hp,score)
        verdict(c,outcome,0xE5B775)
    }
}
