import Foundation
import OldGamesArcadeCore

let cartridge10 = Cartridge("pack08-10","泡泡城","Bubble Bobble","迷宫街机",
    "左右移动，上或副键跳跃，主键吹泡。吐泡困住巡逻怪，触碰困敌泡收水果。跳上空泡可再弹跳；二号方向、跳与主键可随时加入。",
    make: { CandyCavern($0) }, demo: { t in
        InputFrame(held: [.right], pressed: (t == 5 || t == 50) ? [.action] : (t == 80 ? [.up] : []))
    })

private final class CandyCavern: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    struct Ledge { let x: Double; let y: Double; let width: Double }
    struct Imp { var x: Double; var y: Double; var direction: Double; var shelf: Int; var anger = 0 }
    struct Orb { var x: Double; var y: Double; var speed: Double; var age: Int; var captive: Bool }
    struct Candy { var x: Double; var y: Double; var vy = 0.0 }
    struct Partner {
        var x = 190.0, y = 468.0, vy = 0.0, face = 1.0, oldY = 468.0
        var grounded = true, reload = 0, grace = 120
    }
    var partner: Partner?
    let level: Int
    var score = 0, outcome = Outcome.playing, tick = 0, lives = 3, grace = 0, reload = 0, chain = 0, comboAge = 0
    var x = 152.0, y = 468.0, vy = 0.0, face = 1.0, grounded = true
    var shelves = [Ledge](), imps = [Imp](), orbs = [Orb](), sweets = [Candy]()
    var stateKey: String { "\(Int(x)),\(Int(y))|\(imps.count)|\(orbs.map { Int($0.x) })|\(orbs.filter { $0.captive }.count)|\(lives)|\(score)|\(Int(partner?.x ?? -1)),\(Int(partner?.y ?? -1))" }
    init(_ l: Int) {
        level = min(3,max(1,l))
        shelves = [Ledge(x:84,y:482,width:792)]
        for row in 0..<4 {
            let offset = Double((row+level)%3)*28
            let yy = 406.0-Double(row)*74
            shelves.append(Ledge(x:84+offset,y:yy,width:298))
            shelves.append(Ledge(x:490-offset,y:yy,width:360))
        }
        imps.append(Imp(x:295,y:469,direction:-1,shelf:0))
        for k in 1...(level+2) {
            let shelf = min(shelves.count-1, k + (level == 3 ? 2 : 0)), p = shelves[shelf]
            imps.append(Imp(x:p.x+95,y:p.y-13,direction:k%2 == 0 ? -1 : 1,shelf:shelf))
        }
    }
    func shelfHit(_ xx: Double,_ old: Double,_ new: Double) -> Double? {
        shelves.filter { xx >= $0.x-7 && xx <= $0.x+$0.width+7 && old <= $0.y+0.2 && new >= $0.y }.map(\.y).min()
    }
    func movePartner(_ i: InputFrame) {
        let keys: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Action,.p2Alt]
        if partner == nil && !keys.isDisjoint(with:i.held.union(i.pressed)) { partner = Partner() }
        guard var p = partner else { return }
        let d = (i.held.contains(.p2Right) ? 1.0 : 0)-(i.held.contains(.p2Left) ? 1.0 : 0)
        if d != 0 { p.face = d }
        p.grace = max(0,p.grace-1); p.reload = max(0,p.reload-1)
        p.x = min(865,max(95,p.x+2.1*d)); p.oldY = p.y
        if (i.pressed.contains(.p2Up) || i.pressed.contains(.p2Alt)) && p.grounded {
            p.vy = -5.45; tone(511,0.08)
        }
        p.vy = min(5,p.vy+0.13); p.y += p.vy; p.grounded = false
        if p.vy >= 0, let floor = shelfHit(p.x,p.oldY+14,p.y+14) {
            p.y = floor-14; p.grounded = true; p.vy = 0
        }
        if p.reload == 0 && (i.held.contains(.p2Action) || i.pressed.contains(.p2Action)) {
            orbs.append(Orb(x:p.x+p.face*18,y:p.y-3,speed:p.face*3.7,age:0,captive:false))
            p.reload = 34; tone(663,0.065,1)
        }
        partner = p
    }
    func partnerNear(_ xx: Double,_ yy: Double,_ w: Double,_ h: Double) -> Bool {
        guard let p = partner else { return false }
        return abs(p.x-xx)<w && abs(p.y-yy)<h
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; reload = max(0,reload-1); grace = max(0,grace-1); comboAge = max(0,comboAge-1)
        if comboAge == 0 { chain = 0 }
        let dir = (i.held.contains(.right) ? 1.0 : 0)-(i.held.contains(.left) ? 1.0 : 0)
        if dir != 0 { face = dir }
        x = min(865,max(95,x+dir*2.1))
        if (i.pressed.contains(.up) || i.pressed.contains(.alt)) && grounded { vy = -5.45; grounded = false; tone(427,0.08) }
        let oldY = y; vy = min(5,vy+0.13); y += vy; grounded = false
        if vy >= 0, let floor = shelfHit(x,oldY+14,y+14) { y = floor-14; grounded = true; vy = 0 }
        if reload == 0 && (i.held.contains(.action) || i.pressed.contains(.action)) {
            tone(589,0.065,1); orbs.append(Orb(x:x+face*18,y:y-3,speed:face*3.7,age:0,captive:false)); reload = 34
        }
        movePartner(i)
        for n in imps.indices {
            var e = imps[n]
            let p = shelves[e.shelf]
            e.x += e.direction*(0.39+Double(level)*0.065+(e.anger > 0 ? 0.46 : 0))
            if e.x < p.x+14 || e.x > p.x+p.width-14 {
                e.x = min(p.x+p.width-14,max(p.x+14,e.x)); e.direction *= -1
            }
            e.anger = max(0,e.anger-1); imps[n] = e
        }
        for n in orbs.indices.reversed() {
            var b = orbs[n]; b.age += 1
            if b.age < 60 && !b.captive { b.x += b.speed; b.speed *= 0.984 }
            else {
                b.y = max(82,b.y-(b.captive ? 0.37 : 0.56))
                b.x += sin(Double(b.age)*0.045)*0.48
            }
            if b.x < 94 || b.x > 866 { b.x = min(866,max(94,b.x)); b.speed = 0 }
            if !b.captive, let k = imps.firstIndex(where: { abs($0.x-b.x)<21 && abs($0.y-b.y)<23 }) {
                imps.remove(at:k); b.captive = true; b.age = 0; score += 20
            }
            if b.captive && b.age > 8 && ((abs(x-b.x)<27 && abs(y-b.y)<28) || partnerNear(b.x,b.y,27,28)) {
                chain = min(8,chain+1); comboAge = 170; tone(640+Double(chain)*70,0.14); score += 150*chain
                sweets.append(Candy(x:b.x,y:b.y)); orbs.remove(at:n); continue
            }
            if !b.captive && vy >= 0 && abs(x-b.x)<20 && oldY+14 <= b.y-10 && y+14 >= b.y-12 {
                y = b.y-27; vy = -5.9; orbs.remove(at:n); continue
            }
            if !b.captive, var p = partner, p.vy >= 0, abs(p.x-b.x)<20,
               p.oldY+14 <= b.y-10, p.y+14 >= b.y-12 {
                p.y = b.y-27; p.vy = -5.9; partner = p; orbs.remove(at:n); continue
            }
            if b.age > (b.captive ? 560-level*55 : 470) {
                if b.captive {
                    let k = shelves.indices.filter {
                        let p = shelves[$0]; return b.x >= p.x && b.x <= p.x+p.width && p.y >= b.y
                    }.min { shelves[$0].y < shelves[$1].y } ?? 0
                    imps.append(Imp(x:b.x,y:shelves[k].y-13,direction:b.x<x ? 1 : -1,shelf:k,anger:480))
                }
                orbs.remove(at:n); continue
            }
            orbs[n] = b
        }
        for n in sweets.indices.reversed() {
            let old = sweets[n].y; sweets[n].vy = min(3,sweets[n].vy+0.07)
            let next = old+sweets[n].vy
            sweets[n].y = shelfHit(sweets[n].x,old+5,next+5).map { $0-5 } ?? next
            if (abs(x-sweets[n].x)<23 && abs(y-sweets[n].y)<26) || partnerNear(sweets[n].x,sweets[n].y,23,26) { sweets.remove(at:n); score += 100 }
        }
        if grace == 0 && imps.contains(where: { abs($0.x-x)<19 && abs($0.y-y)<22 }) {
            tone(156,0.19,2); lives -= 1; grace = 200; x = 152; y = 468; vy = 0
            if lives == 0 { outcome = .lost }
        }
        if var p = partner, outcome == .playing, p.grace == 0, imps.contains(where: { partnerNear($0.x,$0.y,19,22) }) {
            lives -= 1; tone(132,0.19,2); p = Partner(); p.grace = 200; partner = p
            if lives == 0 { outcome = .lost }
        }
        if imps.isEmpty && !orbs.contains(where: { $0.captive }) { outcome = .won; tone(904,0.2) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x161224)
        c.text("BUBBLE CAVERN",85,14,25,0xb2f5ab)
        let trapped = orbs.filter { $0.captive }.count
        c.text("ROOM \(level)    ♥ \(lives)    BUBBLED \(trapped)    \(score)",455,21,17,0xf8db9b)
        c.rect(76,52,808,450,0x71498a); c.rect(84,60,792,434,0x211c3a)
        for k in 0..<65 {
            let px = Double(91+(k*101)%776), py = Double(70+(k*57)%402)
            c.circle(px,py,Double(1+k%3),0x5b568d,0.62)
        }
        let cols: [UInt32] = [0x33859b,0xac526d,0x676ba7]
        let tile = cols[level-1]
        for p in shelves {
            c.rect(p.x,p.y,p.width,12,tile)
            c.line(p.x+1,p.y+1,p.x+p.width-1,p.y+1,3,0xbce7be)
            var xx = p.x+18
            while xx < p.x+p.width { c.line(xx,p.y+3,xx-3,p.y+11,2,0x293453); xx += 20 }
        }
        for e in imps {
            let color: UInt32 = e.anger > 0 ? 0xea4b56 : 0xffbb53
            c.circle(e.x,e.y,12,color); c.rect(e.x-12,e.y+2,24,8,color)
            c.line(e.x-10,e.y-6,e.x-14,e.y-14,4,color); c.line(e.x+10,e.y-6,e.x+14,e.y-14,4,color)
            c.rect(e.x-7,e.y-4,5,4,0x312a45); c.rect(e.x+3,e.y-4,5,4,0x312a45)
        }
        for b in orbs {
            c.circle(b.x,b.y,15,0x86f9ee,0.84); c.circle(b.x,b.y,13,0x5a80c3,0.9)
            if b.captive { c.circle(b.x,b.y,9,0xffbd52); c.circle(b.x+4,b.y-1,2,0x51304c) }
            c.circle(b.x-6,b.y-7,3.5,0xe6fff3); c.circle(b.x+8,b.y+7,2,0xfaabf0)
        }
        for s in sweets { c.circle(s.x,s.y,6,0xf06890); c.line(s.x,s.y-6,s.x+4,s.y-9,3,0xace768) }
        if grace == 0 || tick%12 < 8 {
            c.line(x-face*4,y+7,x-face*19,y+9,7,0x69bd62)
            c.circle(x,y+2,12,0x6dce73); c.circle(x+face*5,y-6,10,0x70db79)
            c.circle(x+face*11,y-4,7,0xadea90); c.circle(x+face*5,y-11,4,0xf9faf3)
            c.circle(x+face*6,y-11,2,0x273440); c.circle(x,y+6,7,0xffedaf)
            c.rect(x-10,y+11,9,4,0xf6d57b); c.rect(x+3,y+11,9,4,0xf6d57b)
        }
        if let p = partner, p.grace == 0 || tick%12 < 8 {
            c.line(p.x-p.face*4,p.y+7,p.x-p.face*19,p.y+9,7,0x477bcc)
            c.circle(p.x,p.y+2,12,0x508be4); c.circle(p.x+p.face*5,p.y-6,10,0x739eff)
            c.circle(p.x+p.face*11,p.y-4,7,0x9ed6fb); c.circle(p.x+p.face*5,p.y-11,4,0xf9faf3)
            c.circle(p.x+p.face*6,p.y-11,2,0x273440); c.circle(p.x,p.y+6,7,0xffedaf)
            c.rect(p.x-10,p.y+11,9,4,0xf6d57b); c.rect(p.x+3,p.y+11,9,4,0xf6d57b)
        }
        c.text("BLOW  •  TRAP  •  POP",85,511,15,0xa5edb7)
        if chain > 1 { c.text("CHAIN ×\(chain)",710,510,16,0xffde83) }
    }
}
