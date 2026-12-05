import Foundation
import OldGamesArcadeCore

private func withinLane(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double, _ reach: Double, _ width: Double) -> Bool {
    abs(ax - bx) <= reach && abs(ay - by) <= width
}

private func paintFighter(_ c: Canvas, _ x: Double, _ feet: Double, _ facing: Double,
                          _ body: () -> Void) {
    c.context.saveGState()
    c.context.translateBy(x: x, y: feet)
    c.context.scaleBy(x: facing, y: 1)
    body()
    c.context.restoreGState()
}

private func plate(_ c: Canvas, _ color: UInt32, _ vertices: [(Double, Double)]) {
    guard let first = vertices.first else { return }
    c.context.beginPath()
    c.context.move(to: CGPoint(x: first.0, y: first.1))
    for p in vertices.dropFirst() { c.context.addLine(to: CGPoint(x: p.0, y: p.1)) }
    c.context.closePath()
    c.context.setFillColor(c.color(color))
    c.context.fillPath()
}

private struct Drum {
    var x: Double
    var y: Double
    var shell: Int
    var pipe: Bool
    var taken = false
}

private final class MetroFight: Brawler {
    private var drums: [Drum] = []
    private var stagedWave = -1
    private var pipeSwings = 0
    private var spinTicks = 0
    private var landedJabs = 0
    private var lastJab = -200
    private var weaponArc = 0

    init(_ level: Int) {
        super.init(level, style: 5)
        stageDrums()
    }

    override var detail: String {
        "METRO CITY   /   钢管 \(pipeSwings)   ·   连拳 \(landedJabs)   ·   旋风消耗 7 体力"
    }
    override var ruleKey: String {
        "\(pipeSwings)|\(landedJabs)|" + drums.map { "\($0.shell):\($0.taken)" }.joined(separator: ",")
    }

    private func stageDrums() {
        stagedWave = wave
        let near = x < 640 ? x + 54 : x - 54
        let far = near < 480 ? 709.0 : 239.0
        let foodY = 318.0 + Double((wave % 3) * 43)
        switch level {
        case 2:
            drums = [Drum(x: near, y: y, shell: 1, pipe: false),
                     Drum(x: 472, y: 306, shell: 3, pipe: true),
                     Drum(x: far, y: 424, shell: 2, pipe: false)]
        case 3:
            drums = [Drum(x: near, y: max(286,y - 57), shell: 3, pipe: true),
                     Drum(x: 503, y: 427, shell: 3, pipe: true),
                     Drum(x: far, y: foodY, shell: 3, pipe: false)]
        default:
            drums = [Drum(x: near, y: y, shell: 2, pipe: true),
                     Drum(x: far, y: foodY, shell: 2, pipe: false)]
        }
    }

    override func passive(_ i: InputFrame) {
        if wave != stagedWave { stageDrums() }
        if tick - lastJab > 92 { landedJabs = 0 }
        spinTicks = max(0, spinTicks - 1)
        weaponArc = max(0, weaponArc - 1)
        for j in drums.indices where drums[j].shell == 0 && !drums[j].taken {
            if withinLane(x, y, drums[j].x, drums[j].y, 29, 23) {
                drums[j].taken = true
                if drums[j].pipe { pipeSwings = 8; tone(704, 0.08, 0.16, 1) }
                else { hp = min(maxHP, hp + 22); tone(526, 0.14, 0.13, 0) }
            }
        }
    }

    override func strike(_ i: InputFrame) {
        let armed = pipeSwings > 0
        let reach = armed ? 107.0 : 65.0
        var struckDrum = false
        for j in drums.indices where drums[j].shell > 0 {
            let ahead = (drums[j].x - x) * facing
            if ahead > -15 && ahead <= reach && abs(drums[j].y - y) < 35 {
                drums[j].shell = max(0, drums[j].shell - (armed ? 2 : 1))
                tone(drums[j].shell == 0 ? 67 : 123, 0.16, 0.20, 3)
                struckDrum = true
            }
        }
        let finisher = landedJabs >= 2
        let hits = melee(armed ? 22 : (finisher ? 17 : 8), reach: reach, width: armed ? 44 : 31, push: finisher || armed ? 36 : 3)
        if hits > 0 || struckDrum {
            if armed { pipeSwings = max(0, pipeSwings - 1) }
            landedJabs = finisher ? 0 : landedJabs + 1
            lastJab = tick
        }
        if armed { tone(371, 0.11, 0.16, 2) }
        weaponArc = armed ? 17 : 0
        cooldown = armed ? 40 : (finisher ? 31 : 19)
    }

    override func special(_ i: InputFrame) {
        guard spinTicks == 0 && hp > 7 else { return }
        spinTicks = 38
        cooldown = 39
        invuln = max(invuln, 35)
        var connected = false
        for foe in enemies where foe.hp > 0 && withinLane(x, y, foe.x, foe.y, 106, 52) {
            connected = true
            foe.hp -= 18
            foe.stun = max(foe.stun, 51)
            foe.x = min(920, max(40, foe.x + (foe.x >= x ? 68 : -68)))
        }
        if connected { hp -= 7; tone(105, 0.22, 0.20, 3) }
    }

    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        // The wrestler's wide upper body and diagonal singlet read without a weapon.
        let skin: UInt32 = hurt ? 0xFFF0C1 : 0xECA777
        let shadow: UInt32 = 0x9E5B4C
        let stride = sin(Double(gait) * 0.115) * 6
        let spinning = spinTicks > 0
        let dir = spinning && (spinTicks / 5) % 2 == 0 ? -facing : facing
        paintFighter(c, x, feet, dir) {
            c.line(-25,2,21,2,8,0x27212E,0.32)
            c.line(-12,-35,-20-stride,-8,16,0x204D41)
            c.line(9,-33,18+stride,-9,17,0x38775C)
            c.rect(-29-stride,-10,23,10,0x492F33)
            c.rect(11+stride,-10,25,10,0x543539)
            plate(c,shadow,[(-23,-64),(-11,-72),(14,-70),(25,-58),(16,-32),(-14,-32)])
            plate(c,skin,[(-21,-63),(-9,-70),(12,-67),(22,-59),(12,-40),(-9,-38)])
            c.line(-20,-61,12,-32,9,0x348865)
            c.rect(-14,-37,30,8,0x334438)
            c.rect(2,-37,10,7,0xEBA85C)
            c.circle(0,-80,14,shadow)
            c.rect(-10,-90,23,23,skin)
            c.rect(-11,-94,22,7,0x463237)
            c.rect(9,-82,7,4,skin)
            c.rect(1,-79,13,5,0x503435)
            c.rect(5,-86,8,3,0x493136)
            c.circle(-23,-61,12,skin)
            c.line(-24,-60,spinning ? -42 : -32,spinning ? -51 : -40,15,shadow)
            c.circle(spinning ? -47 : -24,spinning ? -49 : -35,9,skin)
            let thrust = hitting || spinning || weaponArc > 0
            c.circle(20,-59,13,skin)
            c.line(20,-57,thrust ? 44 : 33,thrust ? -50 : -41,18,skin)
            let handX = thrust ? 58.0 : 32.0
            let handY = thrust ? -50.0 : -45.0
            c.line(thrust ? 41 : 32,thrust ? -50 : -40,handX,handY,15,0xC7815D)
            c.circle(handX,handY,10,skin)
            if pipeSwings > 0 || weaponArc > 0 {
                let tipX = thrust ? handX+48 : handX+20, tipY = thrust ? handY-8 : handY-48
                c.line(handX-7,handY+3,tipX,tipY,9,0x364354)
                c.line(handX-6,handY+1,tipX,tipY-2,4,0xDEEAED)
            }
        }
    }

    override func extraScene(_ c: Canvas) {
        for drum in drums where !drum.taken {
            let a = drum.x, b = drum.y
            if drum.shell > 0 {
                c.rect(a - 18, b - 42, 36, 42, 0x542E31)
                c.rect(a - 15, b - 41, 27, 39, 0xBC6046)
                c.rect(a - 18, b - 34, 36, 5, 0xE78C60)
                c.rect(a - 18, b - 12, 36, 5, 0x562D32)
                c.rect(a - 10, b - 40, 5, 37, 0xF39461, 0.6)
                if drum.shell == 1 {
                    c.line(a + 10, b - 38, a - 2, b - 23, 3, 0x381F29)
                    c.line(a - 2, b - 23, a + 3, b - 16, 3, 0x381F29)
                }
            } else if drum.pipe {
                c.line(a - 20,b - 4,a + 20,b - 12,7,0x444E62)
                c.line(a - 20,b - 6,a + 20,b - 14,3,0xC9ECF3)
            } else {
                c.line(a,b - 7,a + 14,b - 14,5,0xFFE7BD)
                c.circle(a - 4,b - 6,8,0xDC7843)
            }
        }
    }

    override func extraDraw(_ c: Canvas) {
        if spinTicks > 0 {
            for k in 0..<18 {
                let phase = Double(spinTicks) * 0.20 + Double(k) * 0.35
                c.line(x+cos(phase)*73,y-28+sin(phase)*16,
                       x+cos(phase+0.19)*73,y-28+sin(phase+0.19)*16,4,0xFFCB72)
            }
        }
    }
}

private struct RageShell {
    var x: Double
    var y: Double
    var delay: Int
}

private final class NeonRage: Brawler {
    private var grip: StreetFoe?
    private var gripDir = 1.0
    private var gripTicks = 0
    private var chain = 0
    private var chainEnd = 0
    private var calls = 2
    private var shells: [RageShell] = []
    private var throwFlash = 0

    init(_ level: Int) {
        super.init(level, style: 6)
    }
    override var detail: String {
        "POLICE BAND   /   支援 \(calls)   ·   " + (grip == nil ? "三连击后反向背摔" : "已锁臂   按反方向背摔")
    }
    override var ruleKey: String { "\(calls)/\(chain)/\(grip != nil)/\(shells.count)" }

    override func strike(_ i: InputFrame) {
        if let held = grip, held.hp > 0 {
            held.hp -= 7
            held.stun = max(held.stun, 28)
            cooldown = 21
            return
        }
        let victim = enemies.filter {
            let d = ($0.x - x) * facing
            return $0.hp > 0 && d >= -8 && d < 78 && abs($0.y - y) < 35
        }.min { abs($0.x - x) < abs($1.x - x) }
        let contacted = melee(5, reach: 78, width: 35, push: 2)
        cooldown = 19
        guard contacted > 0 else { return }
        chain = tick <= chainEnd ? chain + 1 : 1
        chainEnd = tick + 75
        if chain >= 3, let victim, victim.hp > 0 {
            chain = 0
            grip = victim
            tone(267, 0.07, 0.14, 2)
            gripDir = facing
            gripTicks = 77
            victim.stun = max(victim.stun, gripTicks)
        }
    }
    override func passive(_ i: InputFrame) {
        if tick > chainEnd { chain = 0 }
        throwFlash = max(0, throwFlash - 1)
        if let held = grip {
            gripTicks -= 1
            if held.hp <= 0 || gripTicks <= 0 || !enemies.contains(where: { $0 === held }) {
                grip = nil
            } else {
                held.x = x + 24 * gripDir
                held.y = y + 2
                let reverse: Button = gripDir > 0 ? .left : .right
                if i.held.contains(reverse) || i.pressed.contains(reverse) {
                    let landing = min(912, max(48, x - gripDir * 123))
                    for foe in enemies where foe !== held && foe.hp > 0 && withinLane(landing, y, foe.x, foe.y, 66, 36) {
                        foe.hp -= 15
                        foe.stun = max(foe.stun, 39)
                    }
                    held.x = landing
                    held.hp -= 23
                    held.stun = max(held.stun, 57)
                    grip = nil
                    throwFlash = 25
                    tone(78, 0.18, 0.19, 3)
                    invuln = max(invuln, 26)
                }
            }
        }
        for j in shells.indices {
            shells[j].delay -= 1
            if shells[j].delay == 0 {
                tone(56 + Double(j) * 17, 0.25, 0.23, 3)
                for foe in enemies where foe.hp > 0 && withinLane(shells[j].x, shells[j].y, foe.x, foe.y, 122, 76) {
                    foe.hp -= 40
                    foe.stun = max(foe.stun, 66)
                }
            }
        }
        shells.removeAll { $0.delay < -31 }
    }

    override func special(_ i: InputFrame) {
        guard calls > 0 && shells.isEmpty else { return }
        guard let lead = nearest else { return }
        calls -= 1
        tone(863, 0.22, 0.13, 1)
        let dir = lead.x >= x ? 1.0 : -1.0
        let count = level == 2 ? 4 : 3
        let live = enemies.filter { $0.hp > 0 }.sorted { $0.number < $1.number }
        for j in 0..<count {
            var aim = lead.x + Double(j - 1) * 95 * dir
            var lane = lead.y
            if level == 2 {
                aim = lead.x + (j % 2 == 0 ? -65.0 : 65.0)
                lane = lead.y + (j < 2 ? -32.0 : 32.0)
            } else if level == 3, !live.isEmpty {
                let target = live[j % live.count]
                aim = target.x
                lane = target.y
            }
            shells.append(RageShell(x: min(918,max(42,aim)), y: min(450,max(280,lane)), delay: 28 + j * 15))
        }
    }

    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let step = sin(Double(gait) * 0.115) * 8
        let shirt: UInt32 = hurt ? 0xFFFFFF : 0xF5E9D4
        let glove: UInt32 = 0xC43839
        let throwPose = throwFlash > 0
        let grasp = grip != nil
        paintFighter(c, x, feet, facing) {
            c.line(-19,2,23,2,7,0x1A253B,0.34)
            c.line(-5,-34,-17-step,-7,11,0x23456E)
            c.line(4,-34,11+step,-8,13,0x4283AD)
            c.rect(-24-step,-10,16,9,0xAF3938)
            c.rect(6+step,-10,20,9,glove)
            c.rect(6+step,-4,21,4,0xF9D69F)
            plate(c,0xB9B8A6,[(-12,-64),(5,-68),(17,-58),(12,-32),(-6,-29),(-14,-46)])
            plate(c,shirt,[(-11,-61),(3,-67),(13,-59),(8,-34),(-6,-33)])
            c.line(-10,-58,-18,-45,10,0xC88D69)
            c.line(-18,-45,throwPose ? -28 : -6,throwPose ? -56 : -48,8,0xF0BC82)
            c.circle(throwPose ? -32 : -5,throwPose ? -59 : -49,7,glove)
            c.rect(-8,-35,19,5,0x35354A)
            c.circle(4,-76,10,0xEAB684)
            plate(c,0xEDB954,[(-8,-75),(-12,-86),(-4,-84),(-6,-91),(5,-87),(13,-89),(14,-81),(9,-77)])
            c.rect(-6,-81,21,5,0xD3443E)
            plate(c,glove,[(-6,-80),(-17,-87),(-26,-85),(-16,-78),(-30,-74),(-15,-73)])
            c.rect(10,-75,4,2,0x332B36)
            let extended = hitting || grasp
            let handX = throwPose ? 3.0 : extended ? 57.0 : 22.0
            let handY = throwPose ? -91.0 : extended ? -59.0 : -57.0
            c.line(11,-59,extended ? 32 : 19,extended ? -57 : -46,11,0xF5BF86)
            c.line(extended ? 32 : 19,extended ? -57 : -46,handX,handY,9,0xE6A772)
            c.circle(handX,handY,8,glove)
            c.rect(handX-4,handY-6,9,4,0xFF8265)
            if hitting && !grasp { c.line(27,-54,46,-54,3,0xFFF4AB) }
        }
    }

    override func extraScene(_ c: Canvas) {
        if !shells.isEmpty {
            c.rect(36, 242, 99, 20, 0xD9DEE6)
            c.rect(51, 230, 55, 16, 0x1B3249)
            c.rect(58, 233, 19, 9, 0x78BBC9)
            c.rect(81, 233, 17, 9, 0x6394BA)
            c.rect(69, 225, 10, 5, tick % 18 < 9 ? 0xFF544F : 0xEEE9EF)
            c.rect(79, 225, 10, 5, tick % 18 < 9 ? 0xECE4F6 : 0x6488FE)
            c.circle(55,261,7,0x14212E)
            c.circle(115,261,7,0x14212E)
        }
    }

    override func extraDraw(_ c: Canvas) {
        for shell in shells {
            if shell.delay > 0 {
                for k in 0..<4 {
                    let a = Double(k) * .pi * 0.5
                    c.line(shell.x+cos(a)*12,shell.y+sin(a)*9,shell.x+cos(a)*27,shell.y+sin(a)*16,2,0xFF756C)
                }
            } else {
                let life = Double(31 + shell.delay)/31
                c.circle(shell.x,shell.y-21,15+31*life,0xFF5420,life)
                c.circle(shell.x-6,shell.y-34,8+20*life,0xFFD569,life)
            }
        }
        if grip != nil { c.line(x-12,y-68,x+12,y-68,4,0xFFD991) }
        if throwFlash > 0 { c.line(x-32*gripDir,y-10,x-92*gripDir,y-24,4,0xFFDC95,Double(throwFlash)/25) }
    }
}

private final class RoundKnight: Brawler {
    private var experience = 0
    private var rank = 1
    private var parryAt = -500
    private var riposteEnd = -1
    private var slashTicks = 0
    private var challenge: StreetFoe?
    private var contactAt = 0
    private var nextChallenge = 0
    private var markX = 0.0
    private var markY = 0.0
    private var lastStage = -1

    init(_ level: Int) { super.init(level, style: 7) }

    override var detail: String {
        "ROUND TABLE   /   甲阶 \(rank)   ·   经验 \(experience)   ·   " +
            (tick < riposteEnd ? "破绽！挥剑反击" : "金色将尽时架刀")
    }
    override var ruleKey: String {
        "\(rank):\(experience):\(tick < riposteEnd):\(challenge != nil):\(tick - parryAt < 16)"
    }

    private func reward(_ amount: Int) {
        experience += amount
        let newRank = min(4, 1 + experience / 27)
        if newRank > rank {
            rank = newRank
            tone(784, 0.29, 0.20, 1)
            hp = min(maxHP, hp + 13)
            score += 80
        }
    }

    override func passive(_ i: InputFrame) {
        slashTicks = max(0, slashTicks - 1)
        if wave != lastStage {
            lastStage = wave
            challenge = nil
            nextChallenge = tick + 32
        }
        if let duelist = challenge {
            guard enemies.contains(where: { $0 === duelist }), duelist.hp > 0 else {
                challenge = nil
                return
            }
            if tick >= contactAt {
                if withinLane(x,y,markX,markY,65,32) {
                    if tick - parryAt <= 16 {
                        duelist.stun = max(duelist.stun, 81)
                        riposteEnd = tick + 76
                        tone(989, 0.19, 0.19, 3)
                        cooldown = 0
                        reward(9)
                    } else if invuln == 0 {
                        hp = max(0,hp - max(3,11 - rank * 2))
                        invuln = max(invuln, 41)
                    }
                }
                challenge = nil
            }
        } else if tick >= nextChallenge, let duelist = nearest,
                  duelist.hp > 0 && withinLane(x,y,duelist.x,duelist.y,100,41) {
            markX = x
            markY = y
            challenge = duelist
            let warning = max(30, 58 - min(6,level) * 4)
            contactAt = tick + warning
            duelist.stun = max(duelist.stun, warning + 6)
            nextChallenge = contactAt + 90
        }
    }

    override func special(_ i: InputFrame) {
        guard tick - parryAt >= 44 else { return }
        parryAt = tick
        tone(566, 0.08, 0.16, 2)
        invuln = max(invuln,16)
    }

    override func strike(_ i: InputFrame) {
        guard tick - parryAt >= 14 || tick < riposteEnd else { return }
        let opening = tick < riposteEnd
        let heavy = i.held.contains(.up)
        let hits = melee((opening ? 34 : heavy ? 16 : 9) + rank * 2,
                         reach: opening || heavy ? 105 : 82,
                         width: opening ? 49 : 35,
                         push: opening || heavy ? 29 : 7)
        if hits > 0 {
            reward(hits * (opening ? 10 : 3))
            tone(opening ? 221 : 147, 0.09, 0.16, 3)
        }
        riposteEnd = -1
        cooldown = opening ? 31 : heavy ? 48 : 28
        slashTicks = heavy || opening ? 24 : 16
    }

    override func extraScene(_ c: Canvas) {
        for banner in [125.0, 842.0] {
            c.line(banner-16,127,banner+16,127,4,0xDBBD77)
            c.rect(banner-11,128,22,38,0x832E43)
            c.rect(banner-4,138,8,19,0xDEC378)
            c.rect(banner-8,142,16,4,0xDEC378)
            c.line(banner-10,165,banner,176,3,0xA74D53)
            c.line(banner,176,banner+10,165,3,0xA74D53)
        }
    }

    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        let step = sin(Double(gait) * 0.115) * 5
        let steel: UInt32 = hurt ? 0xFFFFE2 : rank >= 3 ? 0xF6D280 : 0xBBDBE6
        let dark: UInt32 = 0x405571
        let guarding = tick - parryAt <= 16
        let swing = slashTicks > 0
        paintFighter(c, x, feet, facing) {
            c.line(-23,2,22,2,7,0x212E39,0.36)
            plate(c,0x6A324F,[(-7,-71),(-19,-67),(-24,-39),(-31-step*0.5,-16),(-8,-22),(5,-49)])
            plate(c,0xAA405A,[(-9,-68),(-15,-64),(-17,-37),(-26-step*0.5,-20),(-17,-22),(-5,-48)])
            c.line(-8,-39,-13-step,-8,12,dark)
            c.line(6,-39,10+step,-9,13,steel)
            c.rect(-20-step,-10,18,9,0x4B6278)
            c.rect(5+step,-9,21,8,0x849BAA)
            plate(c,dark,[(-17,-66),(-4,-73),(12,-70),(20,-62),(12,-32),(-14,-34)])
            plate(c,steel,[(-14,-65),(0,-70),(15,-65),(10,-45),(-9,-46)])
            c.line(-7,-63,8,-46,4,0xE8B86B)
            c.rect(-12,-43,27,7,0x8B674E)
            plate(c,steel,[(-13,-74),(-10,-87),(3,-91),(11,-86),(15,-78),(8,-69),(-3,-67)])
            c.line(-4,-81,12,-80,4,0x364759)
            c.line(2,-77,10,-76,2,0x7D98A9)
            plate(c,0xB9435A,[(-1,-89),(-4,-100),(-15,-104),(-25,-101),(-17,-98),(-32,-94),(-18,-92),(-7,-95)])
            let shieldX = guarding ? 16.0 : -15.0
            plate(c,0xE5B962,[(shieldX-10,-65),(shieldX+12,-65),(shieldX+14,-48),(shieldX+3,-33),(shieldX-9,-45)])
            plate(c,0x385A90,[(shieldX-7,-62),(shieldX+9,-62),(shieldX+10,-49),(shieldX+3,-39),(shieldX-6,-47)])
            c.rect(shieldX,-59,4,14,0xFFF0AD)
            c.rect(shieldX-4,-55,12,4,0xFFF0AD)
            let handX = guarding ? 23.0 : swing ? 36.0 : 18.0
            let handY = guarding ? -53.0 : swing ? -51.0 : -43.0
            c.line(11,-62,handX,handY,10,dark)
            c.circle(handX,handY,6,steel)
            let tipX = guarding ? 14.0 : swing ? 100.0 : 47.0
            let tipY = guarding ? -110.0 : swing ? -62.0 : -96.0
            plate(c,0x65849B,[(handX-2,handY-3),(tipX-4,tipY+5),(tipX,tipY),(tipX+1,tipY+9),(handX+5,handY)])
            c.line(handX+1,handY-4,tipX,tipY,3,0xFFF9D4)
            if swing {
                c.line(handX+1,handY-12,handX+4,handY+6,5,0xCE9B49)
                c.line(55,-72,84,-65,4,0xFAE1A1)
            } else {
                c.line(handX-8,handY-6,handX+7,handY+1,5,0xCE9B49)
            }
        }
    }

    override func extraDraw(_ c: Canvas) {
        if let duelist = challenge {
            let remain = max(0,contactAt-tick)
            let accent: UInt32 = remain <= 16 ? 0xFFF5B6 : 0xE69A5C
            c.rect(duelist.x-18,duelist.y-79,36,5,0x35252F)
            c.rect(duelist.x-18,duelist.y-79,min(36,Double(remain)*0.65),5,accent)
            c.line(duelist.x,duelist.y-31,markX,markY-22,2,accent,0.7)
        }
        if tick < riposteEnd { c.circle(x,y-78,6,0xFFDF69) }
    }
}

private final class CaptainWalker: Brawler {
    private var crew = 0
    private var mounted = false
    private var fuel = 0
    private var walkerX = 0.0
    private var walkerY = 0.0
    private var reserve = 0
    private var stagedWave = -1
    private var dashTicks = 0
    private var dashEnd = -1
    private var shotTicks = 0
    private var sweep = 0
    private var dashHits: Set<ObjectIdentifier> = []
    private let callsigns = ["CAPTAIN", "GINZU", "MACK", "BABY"]
    override var detail: String {
        let label = callsigns.indices.contains(crew) ? callsigns[crew] : "CAPTAIN"
        return "COMMANDO   /   \(label)   ·   " + (mounted ? "搭乘中   燃料 \(fuel)" : "下＋副键换人   ·   机体旁按副键")
    }
    override var ruleKey: String {
        "\(crew)|\(mounted)|\(fuel)|\(reserve)|\(Int(walkerX))|\(Int(walkerY))"
    }
    init(_ level: Int) {
        super.init(level, style: 8)
        stageWalker()
    }

    private func stageWalker() {
        stagedWave = wave
        if !mounted {
            walkerX = min(882,max(78,x + (x < 560 ? 70 : -70)))
            walkerY = y
            reserve = 4 + max(0, 3 - level)
        }
    }

    override func passive(_ i: InputFrame) {
        if wave != stagedWave { stageWalker() }
        if mounted {
            walkerX = x
            walkerY = y
        }
        shotTicks = max(0,shotTicks-1)
        sweep = max(0,sweep-1)
        guard dashTicks > 0 else { return }
        dashTicks -= 1
        let speed: Double = crew == 1 ? 5.8 : crew == 3 ? 2.8 : 4.0
        x = min(922,max(38,x + speed * facing))
        if crew == 1 || crew == 0 { invuln = max(invuln, 3) }
        let span = crew == 2 ? 69.0 : 39.0
        for foe in enemies where foe.hp > 0 && withinLane(x,y,foe.x,foe.y,crew == 3 ? 65 : 49,span) {
            if dashHits.insert(ObjectIdentifier(foe)).inserted {
                foe.hp -= crew == 3 ? 30 : crew == 0 ? 22 : 16
                foe.stun = max(foe.stun, crew == 2 ? 64 : 32)
                foe.x = min(918,max(42,foe.x + facing * (crew == 3 ? 67 : 19)))
            }
        }
    }

    override func special(_ i: InputFrame) {
        if mounted {
            mounted = false
            reserve = fuel
            x = min(922,max(38,walkerX - 44 * facing))
            invuln = max(invuln,23)
        } else if i.held.contains(.down) {
            crew = (crew + 1) % 4
            tone(Double(370 + crew * 88), 0.10, 0.14, 1)
            dashTicks = 0
        } else if reserve > 0 && withinLane(x,y,walkerX,walkerY,52,34) {
            fuel = reserve
            mounted = true
            tone(174, 0.22, 0.19, 2)
            x = walkerX
            y = walkerY
            invuln = max(invuln,31)
        } else if tick >= dashEnd {
            dashHits.removeAll(keepingCapacity:true)
            dashTicks = crew == 1 ? 28 : crew == 3 ? 17 : 23
            tone(Double(215 + crew * 66), 0.12, 0.16, crew)
            cooldown = max(cooldown,dashTicks)
            dashEnd = tick + (crew == 3 ? 80 : 61)
        }
    }

    override func strike(_ i: InputFrame) {
        if mounted && fuel > 0 {
            fuel -= 1
            if i.held.contains(.up) {
                for foe in enemies where foe.hp > 0 && withinLane(x,y,foe.x,foe.y,111,66) {
                    foe.hp -= 28
                    foe.stun = max(foe.stun,49)
                }
                sweep = 34
                tone(54, 0.29, 0.24, 3)
            } else {
                melee(34, reach: 237, width: 42, push: 55)
                shotTicks = 21
                tone(318, 0.17, 0.22, 2)
            }
            cooldown = 46
            if fuel <= 0 {
                mounted = false
                reserve = 0
                invuln = max(invuln,33)
            }
        } else if dashTicks == 0 {
            melee(crew == 3 ? 18 : 10, reach: crew == 1 ? 89 : 68, width: crew == 2 ? 44 : 32, push: 10)
            cooldown = crew == 3 ? 41 : crew == 1 ? 22 : 27
        }
    }

    override func drawHero(_ c: Canvas, _ feet: Double, _ hitting: Bool, _ hurt: Bool) {
        if mounted {
            drawWalker(c,x,feet,true)
            return
        }
        let step = sin(Double(gait) * 0.115) * 7
        let slash = hitting || dashTicks > 0
        paintFighter(c, x, feet, facing) {
            c.line(-20,2,20,2,8,0x172938,0.36)
            switch crew {
            case 1:
                let hood: UInt32 = hurt ? 0xF5FFEC : 0x778BBF
                c.line(-6,-34,-16-step,-5,9,0x3F506D)
                c.line(5,-34,14+step,-5,10,0x516689)
                plate(c,hood,[(-15,-57),(-1,-66),(14,-57),(8,-33),(-9,-30)])
                c.rect(-11,-37,23,6,0xCE554B)
                c.circle(0,-73,12,hood)
                c.rect(0,-76,13,4,0xE8C399)
                plate(c,0xDB6154,[(-6,-78),(-22,-84),(-32,-80),(-17,-76),(-29,-73),(-13,-72)])
                let handX = slash ? 34.0 : 16.0
                c.line(7,-55,handX,-45,9,hood)
                c.line(handX,-45,slash ? 91 : -7,slash ? -63 : -90,5,0xCFE8EA)
            case 2:
                let wrap: UInt32 = hurt ? 0xFAFFED : 0xD6CCAD
                c.line(-5,-39,-17-step,-7,10,0x708C83)
                c.line(7,-39,12+step,-8,10,wrap)
                plate(c,wrap,[(-14,-73),(2,-80),(13,-66),(9,-38),(-9,-38),(-18,-57)])
                c.circle(-1,-83,11,wrap)
                for j in 0..<3 {
                    c.line(-8,-86+Double(j*5),8,-88+Double(j*5),3,0x807C72)
                    c.line(-12,-68+Double(j*8),8,-72+Double(j*8),3,0x8F9C8D)
                }
                let claw = slash ? 52.0 : 22.0
                c.line(8,-69,claw,-53,8,wrap)
                c.line(claw,-54,claw+17,-68,4,0xFFEB9C)
                c.line(claw+2,-51,claw+20,-60,3,0xFFE680)
                plate(c,0x7FBCAB,[(-12,-60),(-28,-49),(-33,-36),(-23,-39),(-19,-49)])
            case 3:
                let shell: UInt32 = hurt ? 0xFFF9CB : 0xE6B459
                c.line(-12,-28,-20-step,-8,14,0x52667A)
                c.line(12,-28,21+step,-8,15,0x7792A4)
                c.rect(-27-step,-9,23,8,0x384C62)
                c.rect(12+step,-9,23,8,0x384C62)
                plate(c,shell,[(-24,-57),(-12,-67),(14,-65),(24,-48),(16,-26),(-15,-27),(-24,-38)])
                c.circle(0,-69,16,0x77CFD2)
                c.circle(2,-69,10,0xF5C89C)
                c.rect(-7,-72,19,4,0x6A504D)
                c.circle(-24,-48,11,shell)
                c.line(20,-49,slash ? 48 : 29,-38,16,0x4F6979)
                c.circle(slash ? 50 : 30,-38,11,shell)
                c.rect(-10,-44,20,6,0x485A6B)
            default:
                let suit: UInt32 = hurt ? 0xEAFAFF : 0x477EBF
                c.line(-8,-35,-16-step,-8,11,0x234571)
                c.line(7,-34,13+step,-8,13,suit)
                c.rect(-22-step,-13,20,12,0xDBD9BD)
                c.rect(8+step,-13,23,12,0xFFF4D6)
                plate(c,suit,[(-21,-65),(-6,-76),(11,-75),(22,-62),(11,-34),(-8,-34)])
                plate(c,0xFAE0A3,[(-13,-67),(-1,-72),(13,-67),(4,-61),(1,-52),(-2,-62)])
                c.rect(-10,-38,23,6,0xE3AA59)
                c.circle(2,-82,13,0xCCDADD)
                plate(c,0xFFCE58,[(-11,-83),(-15,-91),(-9,-90),(-10,-98),(-1,-93),(7,-99),(9,-91),(14,-91),(13,-85)])
                c.rect(-2,-86,19,5,0x357E9E)
                c.rect(4,-85,10,2,0xA2F2ED)
                c.circle(-19,-64,10,0xCCDADD)
                c.line(-19,-59,-23,-42,11,suit)
                let fist = slash ? 52.0 : 28.0
                c.line(13,-65,slash ? 31 : 21,slash ? -58 : -45,13,suit)
                c.line(slash ? 31 : 21,slash ? -58 : -45,fist,slash ? -60 : -49,13,0xC6D6DA)
                c.circle(fist,slash ? -60 : -49,8,0xFFF2D2)
                if slash {
                    plate(c,0x5CE7ED,[(fist+4,-68),(fist+27,-73),(fist+17,-62),(fist+31,-57),(fist+4,-54)])
                }
            }
        }
    }

    private func drawWalker(_ c: Canvas, _ a: Double, _ b: Double, _ occupied: Bool) {
        let shell: UInt32 = reserve > 0 ? 0x77AEA1 : 0x6A696D
        let stride = mounted ? sin(Double(gait) * 0.065) * 5 : 0
        c.rect(a-31-stride,b-50,14,42,0x253C50)
        c.rect(a+17+stride,b-50,14,42,0x253C50)
        c.rect(a-38-stride,b-11,26,12,shell)
        c.rect(a+12+stride,b-11,26,12,shell)
        c.rect(a-29,b-70,58,38,0x314B59,mounted ? 0.77 : 1)
        c.rect(a-25,b-64,50,20,shell)
        c.rect(a-15,b-66,30,11,0x1D344A)
        c.rect(a-11,b-64,20,3,0x9DE2E4)
        for side in [-1.0,1.0] {
            c.circle(a+side*30,b-61,10,shell)
            c.rect(a+side*33-5,b-61,10,28,0x577784)
            c.circle(a+side*33,b-33,7,shell)
        }
        if !mounted && reserve > 0 {
            c.line(a-6,b-87,a,b-80,3,0xFFB96B)
            c.line(a,b-80,a+6,b-87,3,0xFFB96B)
        }
        if occupied {
            c.circle(a,b-72,13,0x2B4860)
            c.circle(a,b-73,10,0xDCC39F)
            c.rect(a-10,b-79,21,6,0x6CE3F1)
            c.rect(a-13,b-68,27,6,0x354E61)
            c.line(a + 26*facing,b-57,a + 57*facing,b-53,13,0x485D6F)
            c.line(a + 35*facing,b-59,a + 59*facing,b-56,4,0xC7E5D3)
        }
    }

    override func extraScene(_ c: Canvas) {
        if !mounted { drawWalker(c,walkerX,walkerY,false) }
    }

    override func extraDraw(_ c: Canvas) {
        if shotTicks > 0 {
            c.line(x+facing*23,y-40,x+facing*220,y-40,7,0xFF9653,Double(shotTicks)/21)
            c.line(x+facing*25,y-40,x+facing*218,y-40,2,0xFFE7A9)
        }
        if sweep > 0 {
            let radius = Double(36-sweep)*3
            c.line(x-radius,y-3,x-radius*0.5,y-8,4,0xFFD8A3)
            c.line(x+radius*0.5,y-8,x+radius,y-3,4,0xFFD8A3)
        }
        let visor: UInt32 = crew == 0 ? 0x4FD2F0 : crew == 1 ? 0xBEE27D : crew == 2 ? 0xE5CFAB : 0xF8AA69
        if dashTicks > 0 {
            for j in 0..<3 {
                let off = Double(j*10)
                c.line(x-facing*(28+off),y-34+off,x-facing*67,y-34+off,3,visor)
            }
        }
    }
}

private func route(_ tick: Int, travel: Int, strikes: [Int], skill: Int?, reverse: Range<Int>? = nil) -> InputFrame {
    var held: Set<Button> = []
    var pressed: Set<Button> = []
    if tick < travel { held.insert(.right) }
    if let reverse, reverse.contains(tick) { held.insert(.left) }
    if strikes.contains(tick) { held.insert(.action); pressed.insert(.action) }
    if let skill, tick == skill { held.insert(.alt); pressed.insert(.alt) }
    return InputFrame(held: held, pressed: pressed)
}

internal let middleGames: [Cartridge] = [
    Cartridge("pack03-05","快打旋风","Final Fight","清版动作",
              "方向移动，攻击破桶，走近拾取钢管或食物。连续拳击以重击收尾。副键释放旋风，命中消耗体力。",
              make: { MetroFight($0) }, demo: { t in
        var i = route(t, travel: 54, strikes: [3,25,53,95], skill: 112)
        if t >= 25 && t < 40 { i.held.remove(.right) }
        return i
    }),
    Cartridge("pack03-06","怒之铁拳","Streets of Rage","清版动作",
              "攻击三连击锁住对手，反向移动背摔，可撞倒身后敌人。副键呼叫全场两次的警车火力。",
              make: { NeonRage($0) }, demo: { route($0, travel: 39, strikes: [21,43,66], skill: 85, reverse: 69..<79) }),
    Cartridge("pack03-07","圆桌骑士","Knights of the Round","清版动作",
              "攻击挥剑，上＋攻击重劈。敌方剑标缩尽前按副键架刀，再攻击发动反击。经验升级盔甲并恢复体力。",
              make: { RoundKnight($0) }, demo: { route($0, travel: 36, strikes: [95], skill: 79) }),
    Cartridge("pack03-08","名将","Captain Commando","清版动作",
              "机体旁按副键登乘，再按跳出。攻击发射机炮，上＋攻击震地。徒步副键发动角色冲刺，下＋副键轮换四名队员。",
              make: { CaptainWalker($0) }, demo: { route($0, travel: 64, strikes: [47,94], skill: 37) })
]
