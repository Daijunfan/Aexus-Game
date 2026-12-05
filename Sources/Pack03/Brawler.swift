import Foundation
import OldGamesArcadeCore

final class StreetFoe {
    let number: Int
    let boss: Bool
    let role: Int
    let maxHP: Int
    var hp: Int
    var stun = 0
    var recovery: Int
    var windup = 0
    var altitude = 0.0
    var verticalSpeed = 0.0
    var lungeFacing = 1.0
    var x: Double
    var y: Double
    init(_ n: Int, _ strength: Int, _ x: Double, _ y: Double, boss: Bool) {
        number = n
        self.boss = boss
        role = n % 3
        hp = strength
        maxHP = strength
        self.x = x
        self.y = y
        recovery = 24 + n % 5 * 9
    }
}

struct StreetFlash {
    var x, y: Double
    var life: Int
    var side: Double
}

class Brawler: ArcadeGame, ArcadeAudioSource {
    private var notes:[ArcadeTone] = []
    func tone(_ hz:Double,_ seconds:Double,_ volume:Double = 0.18,_ voice:Int = 0) {
        if notes.count >= 24 { notes.removeFirst() }
        notes.append(ArcadeTone(hz,seconds,volume,voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let result = notes
        notes.removeAll(keepingCapacity:true)
        return result
    }
    var heroLift:Double { 0 }
    func drawHero(_ c:Canvas,_ feet:Double,_ hitting:Bool,_ hurt:Bool) {
        if style>=13 {
            streetLead(c,style,x,y,facing,feet,gait,hitting,hurt)
            return
        }
        let look=streetLook(style)
        streetActor(c,x,feet,facing,style,hurt ? 0xffd8bb : look.ink,gait,hitting,false,false,shadow:heroLift==0)
    }
    func extraScene(_ c:Canvas) {}
    let level: Int
    let style: Int
    let maxHP = 120
    var hp = 120
    var score = 0
    var wave = 1
    var tick = 0
    var cooldown = 0
    var invuln = 0
    var x = 245.0
    var y = 370.0
    var facing = 1.0
    var enemies: [StreetFoe] = []
    var outcome: Outcome = .playing
    var flashes: [StreetFlash] = []
    var gait = 0
    private var punch = 0
    private var arrival = 0
    private var defeated = 0
    private var serial = 0
    init(_ level: Int, style: Int) {
        self.level = min(3,max(1,level))
        self.style = style
        deploy()
    }
    var nearest: StreetFoe? {
        enemies.lazy.filter { $0.hp > 0 }.min {
            abs($0.x-x) + abs($0.y-y)*1.7 < abs($1.x-x) + abs($1.y-y)*1.7
        }
    }
    var detail: String { "" }
    var ruleKey: String { "" }
    var routeOpen: Bool { true }
    func special(_ i: InputFrame) {}
    func strike(_ i: InputFrame) { cooldown = 25; melee(9) }
    func passive(_ i: InputFrame) {}
    func extraDraw(_ c: Canvas) {}
    func onDefeat(_ foe: StreetFoe) {}
    var stateKey: String {
        let roster = enemies.map { "\(Int($0.x)),\(Int($0.y)),\($0.hp),\($0.stun),\($0.windup),\(Int($0.altitude)),\(Int($0.verticalSpeed*10))" }.joined(separator:"/")
        return "\(level)|\(wave)|\(Int(x)),\(Int(y)),\(facing)|\(hp)|\(score)|\(defeated)|\(roster)|\(detail)|\(ruleKey)|\(outcome.rawValue)"
    }
    private func deploy() {
        let count = 2 + (level == 3 ? 1 : 0) + (wave > 1 ? 1 : 0)
        for n in 0..<count {
            let boss = wave == 3 && n == count-1
            let spawnX: Double
            if wave == 1 && n == 0 { spawnX = 344 }
            else if wave > 1 && (n + level) % 3 == 0 { spawnX = 65 + Double(n)*11 }
            else { spawnX = 565 + Double(n)*88 }
            let spawnY = n == 0 ? y : 307 + Double((n*47+wave*19+level*17)%123)
            let strength = boss ? 65 + level*12 : 16 + level*3 + wave*2 + n*2
            let foe = StreetFoe(serial,strength,spawnX,spawnY,boss:boss)
            enemies.append(foe)
            serial += 1
        }
        arrival = 65
    }
    @discardableResult
    func melee(_ damage: Int, reach: Double = 70, width: Double = 34, push: Double = 10) -> Int {
        var hits = 0
        for foe in enemies where foe.hp > 0 {
            let dx = (foe.x-x)*facing
            guard dx >= -16 && dx <= reach && abs(foe.y-y) <= width else { continue }
            foe.hp -= max(0,damage)
            foe.stun = max(foe.stun,foe.boss ? 8 : 15)
            foe.windup = 0
            foe.x = min(918,max(42,foe.x + facing*push))
            flashes.append(StreetFlash(x:foe.x,y:foe.y-51,life:13,side:facing))
            hits += 1
        }
        if hits>0 { tone(84+Double(style*6),0.055,0.14,style%4) }
        punch = 13
        return hits
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        cooldown = max(0,cooldown-1)
        invuln = max(0,invuln-1)
        punch = max(0,punch-1)
        arrival = max(0,arrival-1)
        for index in flashes.indices { flashes[index].life -= 1 }
        flashes.removeAll { $0.life <= 0 }
        var dx = (input.held.contains(.right) ? 1.0 : 0.0) - (input.held.contains(.left) ? 1.0 : 0.0)
        var dy = (input.held.contains(.down) ? 1.0 : 0.0) - (input.held.contains(.up) ? 1.0 : 0.0)
        if input.held.contains(.click) && input.x.isFinite && input.y.isFinite {
            let tx = min(916,max(44,input.x))
            let ty = min(450,max(280,input.y))
            if abs(tx-x)>38 { dx = tx>x ? 1 : -1 }
            if abs(ty-y)>9 { dy = ty>y ? 1 : -1 }
        }
        if dx != 0 { facing = dx }
        let speed = dx != 0 && dy != 0 ? 1.35 : 1.74
        x += dx*speed
        y += dy*speed*0.76
        if dx != 0 || dy != 0 { gait = (gait+1)%96 }
        passive(input)
        if input.pressed.contains(.alt) || input.pressed.contains(.secondary) { special(input) }
        if cooldown <= 0 && (!input.held.isDisjoint(with:[.action,.click]) || input.pressed.contains(.action)) {
            strike(input)
            punch = 13
        }
        x = min(916,max(44,x))
        y = min(450,max(280,y))
        for foe in enemies where foe.hp > 0 { enemyTurn(foe) }
        let dead = enemies.filter { $0.hp <= 0 }
        for foe in dead {
            score += foe.boss ? 450 : 95
            defeated += 1
            tone(230+Double(style*11),foe.boss ? 0.23 : 0.09,0.13,2)
            onDefeat(foe)
        }
        enemies.removeAll { $0.hp <= 0 }
        if hp <= 0 { hp = 0; outcome = .lost }
        else if enemies.isEmpty && routeOpen {
            if wave == 3 { outcome = .won; score += hp*5 }
            else { wave += 1; hp = min(maxHP,hp+9); deploy() }
        }
    }
    private func enemyTurn(_ foe: StreetFoe) {
        foe.x = min(918,max(42,foe.x))
        foe.y = min(450,max(280,foe.y))
        if foe.altitude > 0 || foe.verticalSpeed > 0 {
            foe.altitude = max(0,foe.altitude+foe.verticalSpeed)
            foe.verticalSpeed -= 0.21
            foe.windup = 0
            if foe.altitude == 0 {
                foe.verticalSpeed = 0
                foe.stun = 8
            }
            return
        }
        if foe.stun > 0 { foe.stun -= 1; foe.windup = 0; return }
        foe.recovery = max(0,foe.recovery-1)
        let dx = x-foe.x, dy = y-foe.y
        let range = foe.boss ? 71.0 : (foe.role == 2 ? 64.0 : 43.0)
        if foe.windup > 0 {
            foe.windup -= 1
            if foe.windup == 3 && foe.role == 2 { foe.x += foe.lungeFacing*16 }
            if foe.windup == 1 && invuln == 0 && abs(dx) < range+10 && dx*foe.lungeFacing >= -12 && abs(dy) < 26 {
                hp -= foe.boss ? 14 : 5+level
                invuln = 34
                tone(66+Double(style*2),0.11,0.12,3)
                flashes.append(StreetFlash(x:x,y:y-38,life:13,side:-foe.lungeFacing))
            }
            if foe.windup == 0 { foe.recovery = 55 + foe.role*12 }
            return
        }
        if abs(dx)<range && abs(dy)<23 && foe.recovery == 0 {
            foe.windup = foe.boss ? 33 : 23 + foe.role*4
            foe.lungeFacing = dx >= 0 ? 1 : -1
            return
        }
        // Veteran flankers cross to the far side, creating a pincer instead of a single queue.
        if level >= 2 && foe.role == 1 && abs(dx)<112 && abs(dy)>30 && foe.recovery>0 {
            let flankX = x + (foe.number%2 == 0 ? 78.0 : -78.0)
            foe.x += flankX>foe.x ? 1.1 : -1.1
        }
        let side:Double = dx >= 0 ? 1 : -1
        let pace = 0.49 + Double(foe.role)*0.15 + Double(level)*0.055
        if abs(dx)>range-7 { foe.x += side*pace }
        let flank = abs(dx)>124 ? Double(foe.number%3-1)*29 : 0
        let targetY = y+flank
        if abs(targetY-foe.y)>4 { foe.y += targetY>foe.y ? pace*0.74 : -pace*0.74 }
    }
    func draw(_ c: Canvas) {
        let look = streetLook(style)
        streetScene(c,style,wave,level,look)
        extraScene(c)
        let actors = enemies.sorted { $0.y < $1.y }
        func player() {
            let flash = invuln>0 && (invuln/5)%2 == 1
            if heroLift>0 { c.line(x-15,y+1,x+15,y+1,6,0x242934,0.33) }
            drawHero(c,y-heroLift,punch>0,flash)
        }
        var shown = false
        for foe in actors {
            if !shown && y<foe.y { player(); shown = true }
            let direction = foe.windup>0 ? foe.lungeFacing : (x>=foe.x ? 1.0 : -1.0)
            let feet = foe.y-foe.altitude
            streetOpponent(c,foe,style,direction,tick)
            if foe.windup>0 {
                let p = 1.0-min(1,Double(foe.windup)/33)
                c.line(foe.x,foe.y+3,foe.x+direction*54,foe.y+3,3,0xff774c,0.4+p*0.6)
                c.circle(foe.x,foe.y-85,4+p*3,0xffae50)
            }
            if foe.hp < foe.maxHP || foe.boss {
                let barY=feet-(foe.boss ? 111 : 98)
                c.rect(foe.x-18,barY,36,3,0x212333)
                c.rect(foe.x-18,barY,36*Double(max(0,foe.hp))/Double(foe.maxHP),3,0xff8a6e)
            }
        }
        if !shown { player() }
        extraDraw(c)
        for f in flashes {
            let u = Double(14-f.life)
            if f.life>=8 {
                let span=Double(f.life)
                c.line(f.x-span,f.y+span*0.6,f.x+span,f.y-span*0.6,6,0xcd5944)
                c.line(f.x-span*0.6,f.y-span,f.x+span*0.6,f.y+span,5,0xffd16c)
                c.circle(f.x,f.y,4,0xffffca)
            }
            for k in -2...2 {
                let angle = Double(k)*0.48
                c.line(f.x+f.side*cos(angle)*u,f.y+sin(angle)*u,f.x+f.side*cos(angle)*(u+11),f.y+sin(angle)*(u+11),3,0xffe99a)
            }
        }
        c.rect(0,0,960,64,0x121922)
        c.rect(0,62,960,2,look.light)
        c.text(look.name,22,12,25,0xfff4d9)
        c.text("路线 \(level)    区域 \(wave)/3",341,18,18,0xd6ded9)
        c.text("HP",570,20,16,0xfff4d9)
        c.rect(604,25,133,10,0x434652)
        c.rect(604,25,133*Double(max(0,hp))/Double(maxHP),10,look.light)
        c.text(String(format:"%06d",score),818,14,24,0xffffda)
        c.rect(0,478,960,62,0x121922)
        c.rect(20,493,3,26,look.light)
        c.text(detail,33,492,18,0xece6d4)
        if arrival > 0 { c.text(look.district(wave),28,77,18,0xfff1cb) }
        if outcome != .playing {
            c.rect(280,185,400,125,0x101824,0.94)
            c.rect(280,185,400,4,look.light)
            c.text(outcome == .won ? "区域肃清" : "行动结束",400,205,34,0xfff0cf)
            c.text("得分 \(score)     ·     击破 \(defeated)",395,262,19,look.light)
        }
    }
}
