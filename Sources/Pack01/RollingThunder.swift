import Foundation
import OldGamesArcadeCore

enum P01ThunderCard {
    static let card = Cartridge("pack01-14","滚雷行动","Rolling Thunder","横版射击",
        "左右潜行，按上跃至二楼，按副键跳回底层。门前按住下键隐蔽，从蓝门补弹并在黄门取卷宗；行动键射击，集齐三份卷宗抵达底层出口。",make:{ ThunderHall($0) },demo:{ t in
            var held: Set<Button> = [.right]
            var pressed: Set<Button> = []
            if t%27 < 6 { held.insert(.action) }
            if t == 82 { pressed.insert(.up) }
            return InputFrame(held:held,pressed:pressed)
        })
}

private struct HallDoor {
    let x: Double
    let deck: Int
    let file: Bool
    var taken = false
}
private struct HallGuard {
    var x: Double, origin: Double
    let deck: Int
    var facing: Int, timer: Int, hp: Int
}

private final class ThunderHall: ArcadeGame, ArcadeAudioSource {
    private var audio = P01Notes()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }
    let level: Int
    var score = 0, outcome = Outcome.playing
    var x = 62.0, deck = 0, from = 0, leap = 0, face = 1
    var hp = 4, ammo = 14, files = 0, inv = 0, cool = 0, clock = 0, hideTicks = 0
    var hiding = false
    var doors: [HallDoor] = [], guards: [HallGuard] = []
    var bullets: [P01Bolt] = [], darts: [P01Bolt] = []
    var limit: Double { Double(1960 + 230*level) }
    func floorY(_ n: Int) -> Double { n == 0 ? 445 : 292 }
    var y: Double {
        guard leap > 0 else { return floorY(deck) }
        let f = 1 - Double(leap)/55
        return floorY(from) + (floorY(deck)-floorY(from))*f - 54*sin(Double.pi*f)
    }
    var stateKey: String { "\(Int(x)),\(deck),\(leap),\(hiding),\(ammo),\(files),\(hp),\(guards.map(\.hp)),\(score)" }
    init(_ n: Int) { level = min(3,max(n,1)); setup() }
    func setup() {
        score = 0; outcome = .playing; x = 62; deck = 0; from = 0; leap = 0; face = 1
        audio = P01Notes(); hp = 4; ammo = 14; files = 0; inv = 0; cool = 0; clock = 0; hideTicks = 0; hiding = false
        doors = (0..<10).map { j in
            let isFile = j == 2 || j == 5 || j == 8
            return HallDoor(x:146 + Double(j)*(limit-340)/9,deck:(j+level)%2,file:isFile)
        }
        guards = (0..<(7+level*2)).map { j in
            let pos = 343 + Double(j)*(limit-470)/Double(6+level*2)
            return HallGuard(x:pos,origin:pos,deck:(j/2+level-1)%2,facing:-1,timer:75+(j*37)%92,hp:j%4 == 3 ? 2 : 1)
        }
        bullets.removeAll(); darts.removeAll()
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if i.pressed.contains(.action) { setup() }; return }
        clock += 1; inv = max(0, inv-1); cool = max(0,cool-1)
        let doorIndex = doors.firstIndex { $0.deck == deck && abs($0.x-x) < 27 }
        hiding = i.held.contains(.down) && leap == 0 && doorIndex != nil
        if hiding, let d = doorIndex {
            hideTicks += 1
            if hideTicks >= 20, !doors[d].taken {
                if doors[d].file { files += 1; score += 375 } else { ammo = min(35,ammo+11); score += 40 }
                audio.note(doors[d].file ? 698 : 554,0.13,0.13,2)
                doors[d].taken = true
            }
        } else {
            hideTicks = 0
            let dx = (i.held.contains(.right) ? 1 : 0) - (i.held.contains(.left) ? 1 : 0)
            if dx != 0 { face = dx; x = p01Clamp(x + Double(dx)*(leap == 0 ? 2.15 : 1.7),24,limit) }
            if leap == 0, (deck == 0 && i.pressed.contains(.up)) || (deck == 1 && i.pressed.contains(.alt)) {
                from = deck; deck = 1-deck; leap = 55
            }
            if cool == 0, ammo > 0, i.held.contains(.action) || i.pressed.contains(.action) || i.held.contains(.click) {
                bullets.append(.init(x:x + 18*Double(face),y:y-33,dx:9*Double(face),dy:0)); ammo -= 1; cool = 19; audio.note(164,0.056,0.10,3)
            }
        }
        leap = max(0,leap-1)
        for j in guards.indices where guards[j].hp > 0 {
            var g = guards[j]
            let alert = g.deck == deck && abs(g.x-x)<425 && !hiding
            if alert {
                g.facing = g.x < x ? 1 : -1
                if abs(g.x-x)>210 { g.x += Double(g.facing)*0.51 }
                g.timer -= 1
                if g.timer <= 0 {
                    darts.append(.init(x:g.x+15*Double(g.facing),y:floorY(g.deck)-33,dx:Double(g.facing)*2.7,dy:0))
                    g.timer = 158-13*level
                }
            } else {
                if g.x >= g.origin+54 { g.facing = -1 }
                if g.x <= g.origin-54 { g.facing = 1 }
                g.x += 0.38*Double(g.facing)
            }
            guards[j] = g
            if !hiding, inv == 0, abs(g.x-x)<17, abs(floorY(g.deck)-y)<37 { hp -= 1; inv = 106 }
        }
        var flying: [P01Bolt] = []
        for var b in bullets {
            b.x += b.dx
            if let j = guards.firstIndex(where:{ $0.hp>0 && abs($0.x-b.x)<17 && abs(floorY($0.deck)-30-b.y)<27 }) {
                audio.note(102,0.066,0.13,1); guards[j].hp -= 1; score += guards[j].hp == 0 ? 120 : 25
            } else if b.x>0, b.x<limit+20, abs(b.x-x)<970 { flying.append(b) }
        }
        bullets = flying; flying.removeAll(keepingCapacity:true)
        for var b in darts {
            b.x += b.dx
            if !hiding, abs(b.x-x)<11, abs(y-30-b.y)<24 {
                if inv == 0 { hp -= 1; inv = 106 }
            } else if abs(b.x-x)<680, b.x>0, b.x<limit { flying.append(b) }
        }
        darts = flying
        if hp <= 0 { outcome = .lost }
        if hp>0, files == 3, deck == 0, x>limit-38 { outcome = .won; score += 700 + 40*hp }
    }

    func draw(_ c: Canvas) {
        let camera=p01Clamp(x-287,0,limit-910)
        let teal: UInt32 = [0x70DFCC,0x90B9E9,0xF1B688][level-1]
        c.rect(0,0,960,540,0x111F30)
        // The lit tower and the oblique apartment roofs are skyline landmarks.
        for j in 0..<22 {
            let bx=Double(j)*69 - camera*0.19
            let h=Double((j*79)%119)
            c.rect(bx,185-h,60,105+h,0x263D50)
            for r in 0..<4 { c.rect(bx+7,196-h+Double(r)*22,39,3,0x647981) }
        }
        let bases: [UInt32] = [0x543942,0x364859,0x61483E]
        for d in 0...1 {
            let base=floorY(d)
            c.rect(0,base-121,960,121,bases[level-1]); c.rect(0,base-119,960,4,teal,0.49)
            for j in 0..<28 {
                let bx=Double(j)*122-camera
                if bx < -123 || bx>960 { continue }
                c.rect(bx,base-104,114,89,0x273648)
                c.rect(bx+7,base-98,99,5,0x7D7272)
                c.rect(bx+7,base-79,99,24,0x354656)
                c.line(bx+8,base-56,bx+46,base-79,2,0x667482)
                if j%3 == 0 { c.circle(bx+71,base-16,5,0xF4CA80) }
            }
            c.rect(0,base,960,13,0xA6A79C); c.rect(0,base+5,960,7,0x3C434A)
        }
        for door in doors {
            let u=door.x-camera, v=floorY(door.deck)
            if u < -50 || u > 1000 { continue }
            let ink: UInt32 = door.file ? 0xF7C46F : 0x81CED5
            c.rect(u-29,v-94,58,94,0x121926); c.rect(u-25,v-89,50,89,door.taken ? 0x334350 : 0x576978)
            c.rect(u-19,v-84,38,5,ink); c.rect(u-12,v-68,24,20,0x142737)
            c.text(door.taken ? "✓" : door.file ? "F" : "+",u-6,v-69,17,ink)
            c.rect(u+12,v-37,5,3,0xEED9A2)
            if hiding && abs(x-door.x)<27 && door.deck == deck { c.rect(u-22,v-77,36,77,0x101D27) }
        }
        let exitX=limit-camera-34
        c.rect(exitX-20,367,59,78,0x13212B); c.text("EXIT",exitX-15,371,14,files == 3 ? teal : 0xCC9E83)
        for g in guards where g.hp>0 {
            let u=g.x-camera
            if u < -32 || u>990 { continue }
            let coat: UInt32 = g.hp>1 ? 0xA4608A : 0xAA764D
            p01Sprite(c,["...hh...","..hhi...","..hss...","...h....","..hhh...","..hhiikk","..hhh...","..nnn...","..n.n...",".nn.nn.."],x:u,y:floorY(g.deck),size:4,facing:g.facing,
                      colors:["h":coat,"i":0xF7D47F,"s":0x262736,"k":0xC8CDCE,"n":0x292D3B])
            if g.timer < 25 { c.circle(u+19*Double(g.facing),floorY(g.deck)-30,3,0xFFC55A) }
        }
        if !hiding, inv%12 < 8 {
            p01Sprite(c,["..nnn....","..nss....","...ss....","..rrr....",".rrrwssss","..rrr..kk","..ggg....","..ggg....","..g.g....","..g.gg...",".nn.nnn.."],x:x-camera,y:y,size:4.6,facing:face,
                      colors:["n":0x2D242C,"s":0xEEBF8F,"r":0xCD3D43,"w":0xF3DFBD,"g":0x466750,"k":0xCFD6CE])
        }
        for b in bullets { c.line(b.x-camera-b.dx,b.y,b.x-camera,b.y,3,0xFFE9A8) }
        for b in darts { c.line(b.x-camera-3*b.dx,b.y,b.x-camera,b.y,3,0xF47F56) }
        c.rect(0,466,960,74,0x151E2A)
        c.text(hiding ? "掩护中" : deck == 0 ? "底层走廊" : "二楼回廊",23,476,18,teal)
        let bx=206.0, wide=722.0
        for d in 0...1 { c.rect(bx,Double(506-d*15),wide,2,0x566775) }
        for door in doors where !door.taken {
            c.rect(bx+door.x/limit*wide-2,Double(501-door.deck*15),5,8,door.file ? 0xF6BF69 : 0x83B6D0)
        }
        c.circle(bx+x/limit*wide,Double(503-deck*15),5,0xF46967)
        p01Panel(c,"滚雷行动  /  ROLLING THUNDER","卷宗  \(files)/3       弹药  \(ammo)       体力  \(hp)       任务  \(level)",teal)
        p01Outcome(c,outcome,"卷宗已送达接应点","特工失去联络",teal)
    }
}
