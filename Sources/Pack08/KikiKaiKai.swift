import Foundation
import OldGamesArcadeCore

let cartridge11 = Cartridge("pack08-11","奇奇怪界","KiKi KaiKai","迷宫街机",
    "方向键八向移动；主键连发御札，副键挥拂尘反射妖火。走两侧石桥收集灵符，击退鸟居前的守将。",
    make: { ShrinePilgrim($0) }, demo: { t in
        InputFrame(held: t < 94 ? [.up,.action] : [.left,.action], pressed: t == 80 ? [.alt] : [])
    })

private final class ShrinePilgrim: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    struct Yokai {
        var x: Double; var z: Double; var hp: Int; let kind: Int
        let nest: Double; let seed: Int
    }
    struct Shot { var x: Double; var z: Double; var dx: Double; var dz: Double; var life: Int; var enemy: Bool }
    struct Seal { let x: Double; let z: Double }
    let stage: Int
    var x = 480.0, z = 48.0, fx = 0.0, fz = 1.0
    var score = 0, outcome = Outcome.playing, hearts = 5, clock = 0, shield = 0, reload = 0, sweep = 0, wind = 0
    var spirits = [Yokai](), shots = [Shot](), talismans = [Seal]()
    let summit = 1310.0
    var rivers: [Double] { [290,615,955] }
    var stateKey: String { "\(Int(x)),\(Int(z))|\(talismans.count)|\(spirits.map { $0.hp })|\(hearts)|\(score)|\(shots.count)" }
    init(_ l: Int) {
        stage = min(3,max(1,l))
        talismans = [Seal(x:284,z:355),Seal(x:680,z:694)]
        if stage > 1 { talismans.append(Seal(x:stage == 2 ? 290 : 670,z:1025)) }
        for n in 0..<(5+stage*2) {
            let xx = Double(250+(n*107+stage*31)%452), zz = Double(205+n*85)
            spirits.append(Yokai(x:xx,z:zz,hp:1+n%2,kind:n%2,nest:xx,seed:n+1))
        }
        spirits.append(Yokai(x:480,z:summit-65,hp:10+stage*3,kind:2,nest:480,seed:39))
    }
    func bridge(_ i: Int) -> (Double,Double) {
        (Double(260+(i*39+stage*13)%80),Double(629+(i*19+stage*11)%69))
    }
    func path(_ xx: Double,_ zz: Double) -> Bool {
        if xx < 168 || xx > 792 || zz < 28 || zz > summit { return false }
        for (i,r) in rivers.enumerated() where abs(zz-r)<36 {
            let (a,b) = bridge(i)
            if abs(xx-a)>43 && abs(xx-b)>43 { return false }
        }
        return true
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1; reload = max(0,reload-1); shield = max(0,shield-1)
        sweep = max(0,sweep-1); wind = max(0,wind-1)
        let dx = (i.held.contains(.right) ? 1.0 : 0)-(i.held.contains(.left) ? 1.0 : 0)
        let dz = (i.held.contains(.up) ? 1.0 : 0)-(i.held.contains(.down) ? 1.0 : 0)
        let norm = hypot(dx,dz)
        if norm > 0 {
            fx = dx/norm; fz = dz/norm
            if path(x+fx*1.72,z) { x += fx*1.72 }
            if path(x,z+fz*1.72) { z += fz*1.72 }
        }
        if reload == 0 && (i.held.contains(.action) || i.pressed.contains(.action)) {
            tone(470,0.035,1); shots.append(Shot(x:x+fx*12,z:z+fz*12,dx:fx*5,dz:fz*5,life:98,enemy:false)); reload = 14
        }
        if i.pressed.contains(.alt) && wind == 0 { sweep = 27; wind = 80; tone(238,0.11,2) }
        let previous = talismans.count
        talismans.removeAll { hypot($0.x-x,$0.z-z)<27 }
        if previous != talismans.count { hearts = min(5,hearts+1); score += 300; tone(786,0.17) }
        for j in spirits.indices {
            var e = spirits[j]
            guard abs(e.z-z)<383 else { continue }
            if e.kind == 0 {
                let d = max(1,hypot(x-e.x,z-e.z))
                let nx = e.x+(x-e.x)/d*0.57, nz = e.z+(z-e.z)/d*0.57
                if path(nx,e.z) { e.x = nx }; if path(e.x,nz) { e.z = nz }
            } else { e.x = e.nest + sin(Double(clock+e.seed*29)/86)*(e.kind == 2 ? 145 : 57) }
            let interval = (e.kind == 2 ? 102 : 242)-stage*10
            if (clock+e.seed*17)%interval == 0 {
                let theta = atan2(z-e.z,x-e.x)
                let spokes: [Double] = e.kind == 2 ? [-0.36,-0.18,0,0.18,0.36] : [0]
                for offset in spokes {
                    let speed = 1.28+Double(stage)*0.12
                    shots.append(Shot(x:e.x,z:e.z,dx:cos(theta+offset)*speed,dz:sin(theta+offset)*speed,life:245,enemy:true))
                }
            }
            if hypot(e.x-x,e.z-z)<20 && sweep == 0 { injure() }
            spirits[j] = e
        }
        for n in shots.indices.reversed() {
            var s = shots[n]
            s.x += s.dx; s.z += s.dz; s.life -= 1
            let dist = hypot(s.x-x,s.z-z)
            if s.enemy {
                if sweep > 0 && dist < 52 {
                    s.enemy = false; s.dx *= -2.7; s.dz *= -2.7; s.life = 135; score += 8
                } else if dist < 13 { injure(); s.life = 0 }
            } else if let j = spirits.firstIndex(where: { hypot(s.x-$0.x,s.z-$0.z)<($0.kind == 2 ? 27 : 18) }) {
                if spirits[j].kind != 2 || talismans.isEmpty {
                    spirits[j].hp -= 1
                    if spirits[j].hp == 0 {
                        let boss = spirits[j].kind == 2
                        spirits.remove(at:j); score += boss ? 1200 : 100
                        if boss && outcome == .playing { outcome = .won; tone(932,0.28) }
                    }
                }
                s.life = 0
            }
            if s.life <= 0 || s.x < 120 || s.x > 840 { shots.remove(at:n) } else { shots[n] = s }
        }
    }
    func injure() {
        guard shield == 0 else { return }
        tone(160,0.18,2); hearts -= 1; shield = 145
        if hearts == 0 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        let camera = max(0,min(summit-420,z-138))
        func sy(_ zz: Double) -> Double { 499-(zz-camera) }
        c.rect(0,0,960,540,0x172e34)
        c.rect(144,54,672,448,0x94a472)
        c.rect(164,54,632,448,0xc8bc90)
        let start = Int(camera/42)
        for k in start..<(start+12) {
            let yy = sy(Double(k)*42)
            if yy < 50 || yy > 500 { continue }
            for j in 0..<4 {
                let xx = Double(185+(k*89+j*151)%590)
                c.line(xx,yy,xx+8,yy-1,2,0xab9e78)
            }
            for xx in [124.0,837.0] {
                c.rect(xx-4,yy,8,16,0x745b42); c.circle(xx,yy-3,21,0x325b4c)
                c.circle(xx-5,yy-9,14,0x508269)
            }
        }
        for (j,river) in rivers.enumerated() {
            let yy = sy(river)
            guard yy > 18 && yy < 540 else { continue }
            c.rect(144,yy-35,672,70,0x508f9b)
            for n in 0..<18 {
                let wx = Double(150+(n*59+clock/5)%640)
                c.line(wx,yy-25+Double(n%5)*10,wx+15,yy-25+Double(n%5)*10,2,0x89bcc0)
            }
            let (a,b) = bridge(j)
            for xx in [a,b] {
                c.rect(xx-45,yy-42,90,84,0x846443)
                for k in 0..<8 { c.rect(xx-43,yy-40+Double(k)*10,86,8,0xba865a) }
                c.rect(xx-46,yy-43,5,86,0x784740); c.rect(xx+41,yy-43,5,86,0x784740)
            }
        }
        for zz in [105.0,summit] {
            let yy = sy(zz)
            if yy > 64 && yy < 500 {
                for xx in [400.0,560.0] { c.rect(xx,yy-48,12,56,0xb74837); c.rect(xx,yy+5,12,8,0x414145) }
                c.rect(375,yy-50,220,11,0xbe503a); c.rect(369,yy-55,232,6,0x3e4242)
                c.rect(387,yy-32,197,6,0xb44734)
            }
        }
        for t in talismans {
            let yy = sy(t.z)
            if yy > 60 && yy < 495 {
                c.circle(t.x,yy,18,0xf2d475,0.64); c.rect(t.x-6,yy-11,12,22,0xffffc4)
                c.line(t.x,yy-7,t.x,yy+6,2,0xb65647)
            }
        }
        for e in spirits {
            let yy = sy(e.z)
            if yy < 55 || yy > 504 { continue }
            if e.kind == 2 {
                c.circle(e.x,yy,26,0x8d454e); c.circle(e.x,yy-3,19,0xeacda0)
                c.line(e.x-15,yy-17,e.x-20,yy-32,7,0xf4de83); c.line(e.x+15,yy-17,e.x+20,yy-32,7,0xf4de83)
                c.rect(e.x-13,yy-7,10,4,0x403140); c.rect(e.x+3,yy-7,10,4,0x403140)
                c.rect(e.x-25,yy+29,50,3,0x533e45); c.rect(e.x-25,yy+29,50*Double(e.hp)/Double(10+stage*3),3,0xffb566)
            } else if e.kind == 1 {
                c.circle(e.x,yy,14,0xf1a45e); c.rect(e.x-10,yy-14,20,4,0x494647)
                c.rect(e.x-10,yy+11,20,4,0x494647); c.rect(e.x-3,yy-6,6,13,0x804948)
            } else {
                c.circle(e.x,yy,13,0x648b78); c.circle(e.x,yy-5,11,0x99b28b)
                c.rect(e.x-6,yy-6,12,3,0x34454a); c.rect(e.x-5,yy,10,4,0xe2b85f)
            }
        }
        let yy = sy(z)
        if shield == 0 || clock%12 < 8 {
            c.rect(x-9,yy,18,14,0xbe3945); c.rect(x-12,yy-4,24,8,0xf8efdc)
            c.circle(x,yy-8,10,0x43383e); c.circle(x,yy-8,7,0xf3c2a1); c.rect(x-8,yy-14,16,4,0x45353c)
            c.circle(x-9,yy-13,4,0xde5150); c.circle(x+9,yy-13,4,0xde5150)
            c.line(x+9,yy+2,x+17,yy-9,3,0x866142)
        }
        if sweep > 0 {
            for q in 0..<9 {
                let angle = Double(q)*0.698+Double(sweep)*0.26
                c.line(x+cos(angle)*29,yy+sin(angle)*29,x+cos(angle+0.24)*43,yy+sin(angle+0.24)*43,4,0xf7eed5,0.8)
            }
        }
        for s in shots {
            let py = sy(s.z); guard py > 53 && py < 504 else { continue }
            if s.enemy { c.circle(s.x,py,7,0xe68459); c.circle(s.x,py-1,3,0xffec9f) }
            else { c.line(s.x-s.dx,py+s.dz,s.x+s.dx,py-s.dz,5,0xfff3ce); c.circle(s.x,py,1.6,0xbc4851) }
        }
        c.rect(0,0,960,53,0x182f35); c.rect(0,504,960,36,0x182f35)
        c.text("百鬼参道",146,10,25,0xffecc0)
        c.text("SHRINE \(stage)    ♥ \(hearts)     SEALS LEFT \(talismans.count)     \(score)",431,17,16,0xeacda1)
        c.text("御札  •  拂尘",146,510,15,0xf2d9b8)
        c.rect(604,519,208,4,0x51635d); c.rect(604,519,208*z/summit,4,0xecbd71)
    }
}
