import Foundation
import OldGamesArcadeCore

private enum RuneForm: Int, CaseIterable {
    case knight, sylph, bow, colossus, shade, drake
    var name: String { ["曙光骑士","风之女武神","银弓手","玄岩巨像","幽影猎手","暮色翼龙"][rawValue] }
    var steps: Int { [3,3,3,2,3,3][rawValue] }
    var maximum: Int { [44,32,30,52,35,36][rawValue] }
    var flying: Bool { self == .sylph || self == .drake }
    var melee: Bool { self == .knight || self == .colossus }
    var speed: Double { [2.32,2.52,2.15,1.56,2.27,2.25][rawValue] }
    var strength: Int { [10,5,7,12,5,6][rawValue] }
    var wait: Int { [32,38,49,54,32,42][rawValue] }
}

private struct RuneUnit {
    let side: Int
    let form: RuneForm
    var tile: Int
    var life: Int
    var alive: Bool { life > 0 }
}

private struct ArenaGlyph {
    var x: Double
    var y: Double
    let vx: Double
    let vy: Double
    let side: Int
    let power: Int
    var ttl: Int
}

private struct Duelist {
    var x: Double
    var y: Double
    var life: Int
    var reload = 0
    var burst = 0
    var flash = 0
}

private final class TwilightBoard: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    var outcome = Outcome.playing
    var score = 0
    private var units: [RuneUnit] = []
    private var points: [Int] = []
    private var cursor = 38
    private var chosen: Int? = 0
    private var ply = 0
    private var aiClock = 0
    private var note = "选中的骑士可以走向高亮格"
    private var attacking: Int?
    private var defending: Int?
    private var activeTile = 40
    private var arenaAge = 0
    private var bolts: [ArenaGlyph] = []
    private var sun = Duelist(x:246,y:270,life:1)
    private var dusk = Duelist(x:714,y:270,life:1)
    private var stones: [(Double,Double,Double)] = []
    private var clock = 0
    private let bx = 50.0, by = 76.0, tileSize = 46.0

    init(_ difficulty: Int) {
        level = max(1,min(3,difficulty))
        let formation: [(Int,RuneForm,Int)]
        switch level {
        case 1:
            formation = [(1,.knight,38),(1,.sylph,19),(1,.bow,55),(1,.knight,29),(1,.bow,65),(2,.drake,16),(2,.shade,40),(2,.colossus,43),(2,.drake,24),(2,.shade,60)]
            points = [13,36,40,44,67]
        case 2:
            formation = [(1,.knight,38),(1,.sylph,10),(1,.bow,58),(1,.bow,28),(1,.knight,65),(2,.shade,34),(2,.colossus,40),(2,.drake,15),(2,.shade,51),(2,.drake,70)]
            points = [12,30,40,50,68]
        default:
            formation = [(1,.knight,38),(1,.sylph,20),(1,.bow,56),(1,.sylph,3),(1,.knight,65),(2,.drake,40),(2,.shade,22),(2,.colossus,52),(2,.drake,77),(2,.shade,16)]
            points = [4,20,40,60,76]
        }
        units = formation.map { RuneUnit(side:$0.0,form:$0.1,tile:$0.2,life:$0.1.maximum) }
    }

    var stateKey: String {
        let board = units.map { "\($0.tile).\($0.life)" }.joined(separator:",")
        guard attacking != nil else { return "\(board)|\(ply)|\(outcome.rawValue)" }
        return "\(board)|\(activeTile)|\(Int(sun.x)),\(Int(sun.y)),\(sun.life)|\(Int(dusk.x)),\(Int(dusk.y)),\(dusk.life)|\(bolts.count)"
    }

    private func occupant(_ tile: Int) -> Int? {
        units.indices.first { units[$0].alive && units[$0].tile == tile }
    }
    private func tint(_ tile: Int) -> Int {
        if (tile/9+tile%9)%3 == 1 { return (ply/2)%6 < 3 ? 1 : 2 }
        return (tile/9+tile%9)%2 == 0 ? 1 : 2
    }
    private func range(_ id: Int) -> [Int] {
        let u = units[id]
        if u.form.flying {
            return (0..<81).filter { t in
                guard t != u.tile, max(abs(t/9-u.tile/9),abs(t%9-u.tile%9)) <= u.form.steps else { return false }
                if let j = occupant(t) { return units[j].side != u.side }
                return true
            }
        }
        var seen: Set<Int> = [u.tile], frontier = [u.tile], reachable: [Int] = []
        for _ in 0..<u.form.steps {
            var next: [Int] = []
            for at in frontier {
                let x = at%9, y = at/9
                for (dx,dy) in [(0,-1),(1,0),(0,1),(-1,0)] {
                    let nx = x+dx, ny = y+dy
                    guard nx >= 0, nx < 9, ny >= 0, ny < 9 else { continue }
                    let t = ny*9+nx
                    guard seen.insert(t).inserted else { continue }
                    if let j = occupant(t) {
                        if units[j].side != u.side { reachable.append(t) }
                    } else { next.append(t); reachable.append(t) }
                }
            }
            frontier = next
        }
        return reachable
    }

    private func advance() {
        ply += 1; chosen = nil; aiClock = 0
        for i in units.indices where units[i].alive && units[i].side == (ply%2 == 0 ? 1 : 2) {
            if points.contains(units[i].tile) { units[i].life = min(units[i].form.maximum,units[i].life+3) }
        }
        for side in [1,2] {
            let ownAll = points.allSatisfy { p in
                guard let i = occupant(p) else { return false }; return units[i].side == side
            }
            if ownAll || !units.contains(where:{ $0.alive && $0.side != side }) {
                outcome = side == 1 ? .won : .lost
                if side == 1 { score += 600; chimes.play(.win) } else { chimes.play(.loss) }; return
            }
        }
        note = ply%2 == 0 ? "光方行棋 · 选择棋子" : "暗方正在行棋"
    }

    private func move(_ i: Int, _ t: Int) {
        guard range(i).contains(t) else { return }
        if let j = occupant(t) {
            attacking = i; defending = j; activeTile = t; chosen = nil; arenaAge = 0; chimes.play(.claim)
            let light = units[i].side == 1 ? units[i] : units[j]
            let dark = units[i].side == 2 ? units[i] : units[j]
            let alignment = tint(t)
            sun = Duelist(x:233,y:264,life:light.life+(alignment == 1 ? 10 : 0))
            dusk = Duelist(x:727,y:264,life:dark.life+(alignment == 2 ? 10 : 0))
            bolts.removeAll()
            switch (t+level)%3 {
            case 0: stones = [(467,185,37),(482,369,42)]
            case 1: stones = [(364,188,31),(596,349,34)]
            default: stones = [(353,350,32),(605,177,32),(482,264,21)]
            }
        } else {
            units[i].tile = t; advance()
        }
    }

    private func enemyTurn() {
        var pick: (Int,Int,Int)?
        for i in units.indices where units[i].alive && units[i].side == 2 {
            let u = units[i]
            for t in range(i) {
                var v = tint(t) == 2 ? 4 : 0
                let destinations = points.filter { p in
                    guard let j = occupant(p) else { return true }; return units[j].side != 2
                }
                let column: Int = t % 9
                let row: Int = t / 9
                var distance: Int = 18
                for destination in destinations {
                    let targetColumn: Int = destination % 9
                    let targetRow: Int = destination / 9
                    let horizontal: Int = abs(column - targetColumn)
                    let vertical: Int = abs(row - targetRow)
                    distance = min(distance, horizontal + vertical)
                }
                if !destinations.isEmpty { v -= distance * 2 }
                if points.contains(t) { v += 22 }
                if points.contains(u.tile) { v -= 19 }
                if let j = occupant(t) { v += 25 + (u.life-units[j].life)/2 }
                v += (i*17+t*11+ply*5)%8
                if v > (pick?.2 ?? Int.min) { pick = (i,t,v) }
            }
        }
        if let pick { move(pick.0,pick.1) } else { outcome = .won; score += 500 }
    }

    private func choose() {
        if let i = occupant(cursor), units[i].side == 1 {
            chosen = i; note = units[i].form.name + " · 选择目的地"; return
        }
        if let i = chosen, range(i).contains(cursor) { move(i,cursor) }
        else { note = "目的地超出该棋子的移动范围" }
    }

    private func free(_ x: Double, _ y: Double, _ r: Double) -> Bool {
        stones.allSatisfy { hypot(x-$0.0,y-$0.1) >= $0.2+r }
    }

    private func walk(_ fighter: Duelist, _ dx: Double, _ dy: Double, _ speed: Double, _ flying: Bool) -> Duelist {
        var q = fighter
        let n = max(1,hypot(dx,dy))
        let x = min(896,max(64,q.x+speed*dx/n)), y = min(430,max(111,q.y+speed*dy/n))
        if flying || free(x,q.y,12) { q.x = x }
        if flying || free(q.x,y,12) { q.y = y }
        return q
    }

    private func cast(_ side: Int, _ kind: RuneForm, _ tx: Double, _ ty: Double) {
        let caster = side == 1 ? sun : dusk
        let opponent = side == 1 ? dusk : sun
        guard caster.reload == 0 else { return }
        if side == 1 { sun.reload = kind.wait; sun.flash = 13 }
        else { dusk.reload = kind.wait; dusk.flash = 13 }
        if kind.melee {
            if hypot(opponent.x-caster.x,opponent.y-caster.y) <= (kind == .knight ? 62 : 68) {
                if side == 1 { dusk.life -= kind.strength } else { sun.life -= kind.strength }
                chimes.play(.strike)
            }
            return
        }
        if side == 1 { chimes.play(.launch) }
        let angle = atan2(ty-caster.y,tx-caster.x)
        let spread = kind == .drake ? [-0.16,0.16] : [0.0]
        let speed = kind == .bow ? 5.2 : 4.15
        for offset in spread {
            let vx = cos(angle+offset), vy = sin(angle+offset)
            bolts.append(ArenaGlyph(x:caster.x+vx*17,y:caster.y+vy*17,vx:vx*speed,vy:vy*speed,side:side,power:kind.strength,ttl:155))
        }
    }

    private func resolve(_ attacker: Int, _ defender: Int, _ lightWins: Bool) {
        let victor = (units[attacker].side == 1) == lightWins ? attacker : defender
        let loser = victor == attacker ? defender : attacker
        let extra = tint(activeTile) == units[victor].side ? 10 : 0
        let hp = lightWins ? sun.life : dusk.life
        units[victor].life = max(1,min(units[victor].form.maximum,hp-extra))
        units[victor].tile = activeTile; units[loser].life = 0
        if lightWins { score += 125 }
        attacking = nil; defending = nil; bolts.removeAll(); advance()
    }

    private func duel(_ input: InputFrame, _ a: Int, _ b: Int) {
        arenaAge += 1
        let light = units[units[a].side == 1 ? a : b].form
        let dark = units[units[a].side == 2 ? a : b].form
        sun.reload = max(0,sun.reload-1); dusk.reload = max(0,dusk.reload-1)
        sun.flash = max(0,sun.flash-1); dusk.flash = max(0,dusk.flash-1)
        sun.burst = max(0,sun.burst-1)
        if input.pressed.contains(.alt), sun.burst == 0 { sun.burst = 120 }
        let dx = (input.held.contains(.right) ? 1.0 : 0) - (input.held.contains(.left) ? 1.0 : 0)
        let dy = (input.held.contains(.down) ? 1.0 : 0) - (input.held.contains(.up) ? 1.0 : 0)
        sun = walk(sun,dx,dy,light.speed*(sun.burst>106 ? 2.6 : 1),light.flying)
        let x = sun.x-dusk.x, y = sun.y-dusk.y, n = max(1,hypot(x,y))
        let preferred = dark.melee ? 45.0 : 176.0
        let chase = n > preferred+24 ? 1.0 : n < preferred-12 ? -0.64 : 0
        let sway = dark.melee ? 0.20 : 0.64
        let side = (arenaAge/140)%2 == 0 ? 1.0 : -1.0
        var next = walk(dusk,x/n*chase-y/n*sway*side,y/n*chase+x/n*sway*side,dark.speed*0.82,dark.flying)
        if hypot(next.x-dusk.x,next.y-dusk.y)<0.4 && chase != 0 {
            next = walk(dusk,-y/n*side,x/n*side,dark.speed,dark.flying)
        }
        dusk = next
        if input.held.contains(.action) || input.pressed.contains(.action) || input.held.contains(.click) || input.pressed.contains(.click) {
            let aim = input.held.contains(.click) || input.pressed.contains(.click)
            cast(1,light,aim ? input.x : dusk.x,aim ? input.y : dusk.y)
        }
        if (dark.melee ? n <= 64 : n < 510) { cast(2,dark,sun.x,sun.y) }
        for i in bolts.indices {
            bolts[i].x += bolts[i].vx; bolts[i].y += bolts[i].vy; bolts[i].ttl -= 1
            let p = bolts[i], target = p.side == 1 ? dusk : sun
            if !free(p.x,p.y,1) || p.x<45 || p.x>915 || p.y<95 || p.y>448 { bolts[i].ttl = 0 }
            else if hypot(p.x-target.x,p.y-target.y) <= 16 {
                if p.side == 1 { dusk.life -= p.power } else { sun.life -= p.power }
                bolts[i].ttl = 0
            }
        }
        bolts.removeAll { $0.ttl <= 0 }
        if sun.life <= 0 || dusk.life <= 0 || arenaAge >= 4800 {
            resolve(a,b,sun.life > dusk.life || (sun.life == dusk.life && units[b].side == 1))
        }
    }

    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        clock += 1
        if let a = attacking, let b = defending { duel(input,a,b); return }
        if ply%2 == 1 { aiClock += 1; if aiClock >= 52 { enemyTurn() }; return }
        var x = cursor%9, y = cursor/9
        if input.pressed.contains(.left) { x = max(0,x-1) }
        if input.pressed.contains(.right) { x = min(8,x+1) }
        if input.pressed.contains(.up) { y = max(0,y-1) }
        if input.pressed.contains(.down) { y = min(8,y+1) }
        cursor = 9*y+x
        if input.pressed.contains(.click), input.x >= bx, input.x < bx+9*tileSize, input.y >= by, input.y < by+9*tileSize {
            cursor = Int((input.y-by)/tileSize)*9 + Int((input.x-bx)/tileSize); choose()
        } else if input.pressed.contains(.action) { choose() }
        if input.pressed.contains(.alt) { chosen = nil }
    }

    private func glyph(_ c: Canvas,_ x: Double,_ y: Double,_ s: Double,_ type: RuneForm,_ side: Int) {
        let ink: UInt32 = side == 1 ? 0xffde88 : 0xd2a6ff
        let shade: UInt32 = side == 1 ? 0xac7443 : 0x604f8e
        c.circle(x,y+2*s,13*s,shade)
        switch type {
        case .knight:
            c.rect(x-8*s,y-10*s,16*s,16*s,ink); c.rect(x-3*s,y-6*s,11*s,3*s,shade)
            c.line(x+8*s,y+7*s,x+14*s,y-11*s,3*s,0xffefc1)
            c.rect(x-14*s,y-2*s,7*s,13*s,shade)
        case .sylph, .drake:
            for d in [-1.0,1.0] {
                c.line(x,y,x+d*14*s,y-11*s,5*s,ink); c.line(x+d*14*s,y-11*s,x+d*11*s,y+4*s,3*s,ink)
            }
            c.circle(x,y-6*s,5*s,ink); c.line(x,y,x+3*s,y+12*s,3*s,ink)
        case .bow:
            c.circle(x-4*s,y-6*s,6*s,ink)
            c.line(x+3*s,y-12*s,x+12*s,y,2*s,ink); c.line(x+12*s,y,x+3*s,y+12*s,2*s,ink)
            c.line(x+3*s,y-12*s,x+3*s,y+12*s,1*s,ink)
        case .colossus:
            c.rect(x-10*s,y-11*s,20*s,18*s,ink); c.rect(x-15*s,y-6*s,8*s,15*s,shade)
            c.rect(x+9*s,y-4*s,7*s,13*s,shade); c.rect(x-5*s,y-6*s,11*s,4*s,shade)
        case .shade:
            c.circle(x,y-4*s,8*s,ink); c.rect(x-7*s,y-5*s,14*s,5*s,shade)
            c.line(x-9*s,y+5*s,x-15*s,y-6*s,2*s,ink); c.line(x+9*s,y+5*s,x+15*s,y-6*s,2*s,ink)
        }
    }

    private func showArena(_ c: Canvas,_ a: Int,_ b: Int) {
        let sunForm = units[units[a].side == 1 ? a : b].form, darkForm = units[units[a].side == 2 ? a : b].form
        c.rect(32,90,896,364,tint(activeTile) == 1 ? 0x49423a : 0x2c2c45)
        for i in 0..<78 {
            let x = 49+Double(i*113%858), y = 102+Double(i*83%335)
            c.line(x,y,x+6,y-1,1,0xbfa79e,0.38)
        }
        for (x,y,r) in stones {
            c.circle(x+4,y+7,r,0x242535); c.circle(x,y,r,0x665f72); c.circle(x-r*0.22,y-r*0.28,r*0.6,0x80798a)
        }
        for (f,form,side) in [(sun,sunForm,1),(dusk,darkForm,2)] {
            if f.flash>0 && form.melee { c.circle(f.x,f.y,58,side==1 ? 0xffce76 : 0xc79aff,0.16) }
            glyph(c,f.x,f.y,1.55,form,side)
        }
        for p in bolts {
            let ink: UInt32 = p.side == 1 ? 0xffe4a2 : 0xd8b2ff
            c.line(p.x-p.vx*3,p.y-p.vy*3,p.x,p.y,3,ink); c.circle(p.x,p.y,4,ink)
        }
        c.text(sunForm.name+"   \(max(0,sun.life))",40,11,21,0xffdf95)
        c.text(darkForm.name+"   \(max(0,dusk.life))",687,11,21,0xd9b3ff)
        c.rect(40,50,268,9,0x4a4141); c.rect(40,50,268*Double(max(0,sun.life))/Double(sunForm.maximum+10),9,0xe8b966)
        c.rect(653,50,268,9,0x453b52); c.rect(653,50,268*Double(max(0,dusk.life))/Double(darkForm.maximum+10),9,0xb894e0)
        c.text("争夺格决斗",413,22,20,0xf0e6d1)
        c.text("方向键移动 · 主键攻击 · 副键冲刺",43,478,18,0xe3d3b0)
        c.text(sunForm.melee ? "接近对手后挥击" : "主键自动瞄准 · 鼠标指定方向",637,482,15,0xbeb0c7)
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x1b1a28)
        if let a = attacking, let b = defending { showArena(c,a,b); return }
        c.text("光明与黑暗",47,13,29,0xf7e8c1)
        c.text("ARCHON",299,28,15,0xb5a6b9)
        let options = chosen.map { range($0) } ?? []
        c.rect(bx-5,by-5,tileSize*9+10,tileSize*9+10,0x7f705f)
        for t in 0..<81 {
            let x = bx+Double(t%9)*tileSize, y = by+Double(t/9)*tileSize
            c.rect(x,y,tileSize-1,tileSize-1,tint(t)==1 ? 0xb9a887 : 0x4d4761)
            if points.contains(t) {
                let glow = 0.55+0.18*sin(Double(clock)*0.035)
                for (dx,dy) in [(1.0,1.0),(-1.0,1.0),(-1.0,-1.0),(1.0,-1.0)] {
                    c.line(x+23+17*dx,y+23,x+23,y+23+17*dy,2,0xf1d69c,glow)
                }
            }
            if options.contains(t) { c.circle(x+7,y+7,3.4,0xffe59e) }
            if cursor == t {
                c.rect(x,y,45,3,0xffe696); c.rect(x,y+42,45,3,0xffe696)
                c.rect(x,y,3,45,0xffe696); c.rect(x+42,y,3,45,0xffe696)
            }
            if let i = occupant(t) { glyph(c,x+23,y+22,1,units[i].form,units[i].side) }
        }
        let scenarios = ["晨星庭院","分裂祭坛","暮色王冠"]
        c.text(scenarios[level-1],520,90,28,0xf1dbaa)
        c.text("第 \(ply/2+1) 轮     /     "+(ply%2 == 0 ? "光方" : "暗方"),521,137,17,0xc9bac9)
        c.line(522,183,907,183,1,0x665872)
        c.text("占领全部五座符阵，或消灭暗方",520,203,18,0xe4d9cd)
        c.text("撞上敌棋即进入实时决斗。",521,240,16,0xbcb1c4)
        c.text("主场同色棋子在决斗中获得护盾。",521,269,16,0xbcb1c4)
        if let i = chosen {
            let u = units[i]; glyph(c,548,345,1.55,u.form,u.side)
            c.text(u.form.name,592,318,23,0xffdf9c)
            c.text("生命 \(u.life)    移动力 \(u.form.steps)    "+(u.form.flying ? "飞行" : "地面"),592,353,15,0xcbbfc8)
        }
        c.text(note,519,414,17,0xf5d38c)
        c.text("方向键选格 · 主键确认 · 副键取消 · 支持鼠标",49,504,15,0xc1b3c6)
        if outcome != .playing {
            c.rect(501,298,427,138,0x302c3e); c.text(outcome == .won ? "黎明降临" : "暮色笼罩棋盘",546,338,31,0xf7dfaa)
        }
    }
}

enum ArchonCard {
    static let card = Cartridge("pack07-12","光明与黑暗","Archon","战场策略","棋盘上点击己方棋子与目标格，或方向键选格、主键确认。接触敌人改为实时决斗，方向键移动，主键攻击，副键冲刺。争夺五座符阵。",make:{ TwilightBoard($0) },demo:{ frame in
        if frame == 4 { return InputFrame(pressed:[.click],x:257,y:283) }
        if frame > 9 { return InputFrame(held:[.right,.action],pressed:frame == 24 ? [.alt] : []) }
        return InputFrame()
    })
}
