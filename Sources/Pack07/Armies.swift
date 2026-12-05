import Foundation
import OldGamesArcadeCore

enum ArmyCards {
    static let all: [Cartridge] = [
        Cartridge("pack07-01", "火柴人战争", "Stick War", "战场策略", "↑↓选择矿工、剑士或弓手；行动训练。副键接管或放手，←→移动，按住行动攻击。", make: { StickKingdom($0) }, demo: { tick in
            if tick == 4 { return InputFrame(pressed: [.action]) }
            if tick == 17 { return InputFrame(pressed: [.alt]) }
            return tick > 18 ? InputFrame(held: [.right, .action]) : InputFrame()
        }),
        Cartridge("pack07-05", "战争时代", "Age of War", "战场策略", "←招募先锋，→招募远程。行动用经验进化时代，副键发动时代奇观。", make: { EpochField($0) }, demo: { tick in
            if tick == 3 { return InputFrame(pressed: [.left]) }
            if tick == 49 { return InputFrame(pressed: [.right]) }
            return InputFrame()
        }),
        Cartridge("pack07-06", "战壕1917", "Warfare 1917", "战场策略", "←→选择己方战壕，行动征召新排，↑命令选中战壕的一排前进，副键原地整队恢复士气。", make: { TrenchDispatch($0) }, demo: { tick in
            if tick == 2 { return InputFrame(pressed: [.action]) }
            if tick == 18 { return InputFrame(pressed: [.up]) }
            return InputFrame()
        }),
        Cartridge("pack07-11", "殖民地", "Colony", "战场策略", "←→选择地块，↑↓选择设施，行动建设或生产，副键切换陆空火力集结。点击地块也能选中。", make: { OrbitalColony($0) }, demo: { tick in
            if tick == 4 { return InputFrame(pressed: [.right]) }
            if tick == 8 { return InputFrame(pressed: [.down]) }
            if tick == 12 || tick == 44 { return InputFrame(pressed: [.action]) }
            return InputFrame()
        })
    ]
}

private func boundedStage(_ level: Int) -> Int { min(3, max(1, level)) }

private func banner(_ c: Canvas, _ title: String, _ detail: String, _ level: Int, _ ink: UInt32, _ accent: UInt32) {
    c.rect(0, 0, 960, 72, ink)
    c.rect(22, 20, 5, 32, accent)
    c.text(title, 39, 17, 25, 0xFAF1D6)
    c.text(detail, 305, 29, 14, 0xE5E0C9)
    c.text("ACT 0\(level)", 847, 26, 17, accent)
}

private func gauge(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ fraction: Double, _ color: UInt32) {
    c.rect(x, y, w, 6, 0x252931)
    c.rect(x, y, w * max(0, min(1, fraction)), 6, color)
}

private func closeScreen(_ c: Canvas, _ phase: Outcome, _ level: Int, _ win: String, _ loss: String) {
    guard phase != .playing else { return }
    c.rect(245, 198, 470, 110, 0x101925, 0.94)
    c.line(249, 202, 711, 202, 3, phase == .won ? 0xEED772 : 0xEF8F75)
    c.text(phase == .won ? win : loss, 275, 220, 28, 0xFFEDC4)
    let prompt = phase == .won && level < 3 ? "确认进入下一关    ·    R 重开本关" : "确认或 R 重开本关"
    c.text(prompt, 278, 268, 15, 0xCEE4E1)
}

private func stick(_ c: Canvas, _ x: Double, _ ground: Double, _ face: Double, _ role: Int, _ shade: UInt32, _ stride: Double, _ strike: Bool) {
    let top = ground - 31, swing = sin(stride) * 4
    c.circle(x, top - 5, 5.5, shade)
    c.line(x, top + 1, x - face, ground - 13, 4, shade)
    c.line(x - face, ground - 13, x - 6 - swing, ground, 3, shade)
    c.line(x - face, ground - 13, x + 6 + swing, ground, 3, shade)
    let hand = x + (strike ? 14 : 8) * face
    c.line(x, top + 5, hand, top + 10, 3, shade)
    switch role {
    case 0:
        c.line(hand - 4 * face, top + 16, hand + 4 * face, top - 8, 2.5, 0x8B6541)
        c.line(hand - 2 * face, top - 10, hand + 12 * face, top - 5, 3, 0xE6BE78)
    case 2:
        c.line(hand, top - 3, hand + 5 * face, top + 10, 2.3, 0xD4A068)
        c.line(hand + 5 * face, top + 10, hand, top + 22, 2.3, 0xD4A068)
        c.line(hand, top - 3, hand, top + 22, 1, 0xEFDDAC)
    default:
        c.line(hand, top + 10, hand + (strike ? 19 : 9) * face, top + (strike ? 8 : -6), 3, 0xE8ECE4)
    }
}

private struct StickActor {
    let id: Int
    let side: Int
    let job: Int
    var x: Double
    var hp: Int
    var cool = 0
    var ore = 0
}

private final class StickKingdom: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    var score = 0
    var outcome: Outcome = .playing
    var gold = 75, selection = 1, mineX = 0.0, control: Int?
    var home = 130, rival = 100, nextID = 0, tick = 0
    var actors: [StickActor] = []
    let costs = [22, 32, 46]
    init(_ stage: Int) {
        level = boundedStage(stage)
        reset()
    }
    func reset() {
        gold = 75; selection = 1; control = nil; home = 130; rival = 80 + 20 * level
        nextID = 0; tick = 0; score = 0; outcome = .playing; actors = []
        mineX = [185.0, 272.0, 343.0][level - 1]
        recruit(0, 1); recruit(1, 1); recruit(level == 3 ? 2 : 1, -1)
    }
    func recruit(_ role: Int, _ side: Int) {
        nextID += 1
        actors.append(StickActor(id: nextID, side: side, job: role, x: side == 1 ? 102 : 866, hp: role == 1 ? 36 : 24))
    }
    var stateKey: String {
        "\(gold)/\(home)/\(rival)/\(control ?? -1)/" + actors.map { "\($0.id):\(Int($0.x)):\($0.hp):\($0.ore)" }.joined(separator: ",")
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if input.pressed.contains(.up) { selection = (selection + 2) % 3 }
        if input.pressed.contains(.down) { selection = (selection + 1) % 3 }
        if input.pressed.contains(.alt) {
            control = control == nil ? actors.last(where: { $0.side == 1 && $0.job != 0 })?.id : nil
        }
        if control == nil && input.pressed.contains(.action) && gold >= costs[selection] && actors.count < 64 {
            gold -= costs[selection]; recruit(selection, 1); chimes.play(.recruit)
        }
        if tick % (640 - 80 * level) == 0 && actors.count < 64 { recruit((tick / (640 - 80 * level)) % 3 == 0 ? 2 : 1, -1) }
        for i in actors.indices {
            var a = actors[i]
            guard a.hp > 0 else { continue }
            if a.cool > 0 { a.cool -= 1 }
            if a.job == 0 {
                let target = a.ore >= 14 ? 103.0 : mineX
                if abs(a.x - target) > 1.3 { a.x += a.x < target ? 1.15 : -1.15 }
                else if target == 103 { gold += a.ore; a.ore = 0; chimes.play(.claim) }
                else if tick % 9 == 0 { a.ore += 1 }
            } else {
                let manual = a.id == control
                let direction = Double(a.side)
                let reach = a.job == 2 ? 122.0 : 22.0
                let enemy = actors.indices.filter { actors[$0].side != a.side && actors[$0].hp > 0 && abs(actors[$0].x - a.x) <= reach }.min { abs(actors[$0].x - a.x) < abs(actors[$1].x - a.x) }
                let base = a.side == 1 ? 868.0 : 94.0
                if manual {
                    let dx = (input.held.contains(.right) ? 1.0 : 0.0) - (input.held.contains(.left) ? 1.0 : 0.0)
                    a.x = max(82, min(883, a.x + dx * 2.0))
                } else if enemy == nil && abs(base - a.x) > reach {
                    a.x += (a.job == 2 ? 0.77 : 0.92) * direction
                }
                if a.cool == 0 && (!manual || input.held.contains(.action) || input.pressed.contains(.action)) {
                    let damage = manual ? 12 : (a.job == 2 ? 6 : 8)
                    if let j = enemy {
                        actors[j].hp -= damage; a.cool = manual ? 23 : 48
                        if manual { chimes.play(.strike) }
                        if actors[j].hp <= 0 && a.side == 1 { score += 18; gold += 7 }
                    } else if abs(base - a.x) <= reach {
                        if a.side == 1 { rival -= damage; score += damage } else { home -= damage }
                        a.cool = 43
                    }
                }
            }
            actors[i] = a
        }
        actors.removeAll { $0.hp <= 0 }
        if let id = control, !actors.contains(where: { $0.id == id }) { control = nil }
        if rival <= 0 { outcome = .won } else if home <= 0 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0, 0, 960, 540, 0xEABF87)
        c.circle(681, 155, 57, 0xFBE0A0)
        for i in 0..<15 {
            let x = Double(i)*79, y = 270.0 + sin(Double(i) * 2) * 34
            c.line(x - 85, 365, x, y, 64, 0xBE987C); c.line(x, y, x + 104, 369, 64, 0xBE987C)
        }
        c.rect(0, 366, 960, 174, 0xB69565)
        c.rect(0, 395, 960, 9, 0x6E684B)
        for loc in [83.0, 878.0] {
            let color: UInt32 = loc < 100 ? 0x5A655E : 0x6F4F50
            c.rect(loc - 28, 364, 56, 28, color)
            c.line(loc, 302, loc, 361, 13, color); c.circle(loc, 287, 13, color)
            c.line(loc, 313, loc + 21, 286, 7, color); c.line(loc + 20, 287, loc + 19, 256, 4, color)
            c.line(loc, 342, loc - 12, 364, 8, color); c.line(loc, 342, loc + 14, 364, 8, color)
        }
        for i in 0..<6 { c.circle(mineX - 13 + Double(i % 3) * 12, 385 - Double(i / 3)*10, 8, i % 2 == 0 ? 0xF6C84F : 0xB98629) }
        for a in actors {
            let y = 390.0 - Double(a.id % 3)*3
            stick(c, a.x, y, Double(a.side), a.job, a.side == 1 ? 0x253539 : 0x803D3C, Double(tick)/10 + Double(a.id), a.cool > 33)
            if a.id == control { c.circle(a.x, y - 54, 4, 0x1C8691) }
        }
        gauge(c, 46, 238, 70, Double(home)/130, 0x418C8A)
        gauge(c, 842, 238, 70, Double(rival)/Double(80 + 20 * level), 0xB44F49)
        banner(c, "STICK WAR", "采集金矿  /  训练军团  /  推倒雕像", level, 0x2D3433, 0xEDBB70)
        c.rect(0, 431, 960, 109, 0x303A34)
        c.text("金矿  \(gold)", 37, 451, 23, 0xF8D372)
        for i in 0..<3 {
            let x = 200.0 + Double(i)*148
            c.rect(x, 450, 135, 50, i == selection ? 0x596B59 : 0x414A42)
            c.text(["矿工","剑士","弓手"][i] + "  \(costs[i])", x + 12, 463, 18, 0xF1EBD0)
        }
        c.text(control == nil ? "编队模式" : "亲自指挥", 700, 460, 20, 0xBBDCC2)
        closeScreen(c, outcome, level, "敌方雕像已倒下", "守护雕像失守")
    }
}

private struct EpochWalker {
    let side: Int, age: Int
    let ranged: Bool
    var x: Double, health: Int, recovery = 0
}

private final class EpochField: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    let names = ["石器", "城邦", "工业", "星际"]
    let tints: [UInt32] = [0xCB925A, 0xB68A9A, 0x80A8AD, 0x7DBABD]
    var score = 0, outcome: Outcome = .playing
    var coins = 0, insight = 0, era = 0, enemyEra = 0, tick = 0, wonder = 0
    var gate = 160, foeGate = 170, work = 0
    var queue: [Bool] = [], army: [EpochWalker] = []
    init(_ stage: Int) { level = boundedStage(stage); reset() }
    func reset() {
        coins = 85; insight = 0; era = 0; enemyEra = level == 3 ? 1 : 0
        tick = 0; gate = 160; foeGate = 135 + 25 * level
        work = 0; wonder = 0; score = 0; outcome = .playing; queue = []; army = []
        enlist(false, side: -1)
    }
    func enlist(_ ranged: Bool, side: Int) {
        let age = side == 1 ? era : enemyEra
        army.append(EpochWalker(side: side, age: age, ranged: ranged, x: side == 1 ? 133 : 824, health: (ranged ? 20 : 40) + age * 12))
    }
    var stateKey: String {
        "\(coins)/\(insight)/\(era)/\(enemyEra)/\(gate)/\(foeGate)/\(queue)/" +
        army.map { "\($0.side):\(Int($0.x)):\($0.health):\($0.age)" }.joined(separator: ",")
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if tick % 16 == 0 { coins += 1 }
        if tick % 90 == 0 { insight += 1 }
        if input.pressed.contains(.left) || input.pressed.contains(.right) {
            let ranged = input.pressed.contains(.right)
            let cost = ranged ? 28 : 18
            if coins >= cost && queue.count < 5 { coins -= cost; queue.append(ranged) }
        }
        if !queue.isEmpty {
            work += 1
            if work >= 65 && army.count < 75 { let type = queue.removeFirst(); enlist(type, side: 1); work = 0; chimes.play(.recruit) }
        }
        if input.pressed.contains(.action) && era < 3 && insight >= (era + 1)*10 {
            insight -= (era + 1)*10; era += 1; gate = min(160, gate + 36); score += 40; chimes.play(.upgrade)
        }
        enemyEra = min(3, (level == 3 ? 1 : 0) + tick / (4900 - 500 * level))
        let spawn = 370 - level * 33
        if tick % spawn == 0 && army.count < 75 { enlist((tick / spawn) % 3 == 2, side: -1) }
        if wonder > 0 { wonder -= 1 }
        if input.pressed.contains(.alt) && wonder == 0 {
            for j in army.indices where army[j].side == -1 { army[j].health -= 26 + 12 * era }
            wonder = 1600; chimes.play(.pulse)
        }
        for i in army.indices {
            var a = army[i]
            guard a.health > 0 else { continue }
            if a.recovery > 0 { a.recovery -= 1 }
            let range = a.ranged ? 116.0 : 25.0
            let goal = a.side == 1 ? 832.0 : 124.0
            let target = army.indices.filter { army[$0].side != a.side && army[$0].health > 0 && abs(army[$0].x - a.x) <= range }.min { abs(army[$0].x - a.x) < abs(army[$1].x - a.x) }
            if let j = target {
                if a.recovery == 0 { army[j].health -= (a.ranged ? 7 : 9) + a.age*4; a.recovery = a.ranged ? 44 : 36 }
            } else if abs(goal - a.x) <= range {
                if a.recovery == 0 {
                    let damage = 5 + a.age * 4
                    if a.side == 1 { foeGate -= damage; score += damage } else { gate -= damage }
                    a.recovery = 38
                }
            } else { a.x += Double(a.side) * (a.ranged ? 0.79 : 0.95) }
            army[i] = a
        }
        for dead in army where dead.health <= 0 && dead.side == -1 { coins += 12; insight += 7; score += 15 }
        army.removeAll { $0.health <= 0 }
        if gate <= 0 { outcome = .lost } else if foeGate <= 0 { outcome = .won }
    }
    func fort(_ c: Canvas, x: Double, age: Int, right: Bool) {
        let tint = tints[age], face = right ? -1.0 : 1.0
        switch age {
        case 0:
            c.circle(x, 358, 59, tint); c.circle(x + face*21, 372, 28, 0x493E42)
            for i in 0..<4 { c.line(x-47+Double(i)*14,331, x-33+Double(i)*14,313,2,0xDFC198) }
        case 1:
            c.rect(x-48,285,96,108,tint)
            for j in 0..<4 { c.rect(x-48+Double(j)*25,269,13,24,tint) }
            c.rect(x-12,351,24,42,0x493E42)
        case 2:
            c.rect(x-54,315,108,78,tint); c.rect(x-37,248,18,70,tint); c.rect(x-10,277,17,40,tint)
            for i in 0..<4 { c.rect(x-40+Double(i)*21,334,13,19,0xF9CB79) }
        default:
            c.circle(x,352,51,tint); c.circle(x,341,33,0x4F768C); c.line(x-60,370,x+60,370,11,0xCBEAD3)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x686484)
        for i in 0..<3 { c.rect(0,154+Double(i)*56,960,58,tints[era],Double(i+1)*0.16) }
        c.circle(491,179,46,0xF9CF85)
        for i in 0..<17 {
            let x = Double(i)*64, h = 20.0 + 49.0*abs(sin(Double(i)*4.2))
            c.rect(x,340-h,48,h,0x726576)
        }
        c.rect(0,386,960,88,0x766452); c.rect(0,388,960,8,0xC6A777)
        fort(c,x:82,age:era,right:false); fort(c,x:876,age:enemyEra,right:true)
        for (i,a) in army.enumerated() {
            let x = a.x, y = 389.0 - Double(i % 3)*4, f = Double(a.side)
            let color: UInt32 = a.side == 1 ? 0xAEE0CE : 0xEB967A
            let stride = a.recovery == 0 ? sin(Double(tick)/10 + Double(i))*4 : 0
            c.line(x-5,y-13,x-9-stride,y,4,0x38394A); c.line(x+3,y-13,x+7+stride,y,4,0x38394A)
            c.rect(x-8,y-29,16,18,color); c.circle(x,y-35,7,0xE8BD98)
            switch a.age {
            case 0: c.line(x-5*f,y-39,x-10*f,y-43,4,color)
            case 1: c.rect(x-8,y-42,16,7,0xCAC3B9); c.circle(x-5*f,y-23,6,0x8C7360)
            case 2: c.rect(x-8,y-43,16,8,0x434753)
            default: c.circle(x,y-36,9,0x9FD5E0); c.rect(x-5,y-38,11,4,0x334664)
            }
            c.line(x+4*f,y-22,x+f*(a.ranged ? 21 : 15),y-(a.ranged ? 22 : 34),3,color)
            if a.ranged && a.recovery > 30 { c.line(x+21*f,y-22,x+42*f,y-22,2,0xF5DE81) }
        }
        if wonder > 1550 {
            for i in 0..<7 { let x = Double(i)*132 + 50; c.line(x-38,109,x+16,344,3,0xF8CE81,0.7) }
        }
        gauge(c,34,215,98,Double(gate)/160,0x84D3BE)
        gauge(c,829,215,98,Double(foeGate)/Double(135+25*level),0xDF8B7A)
        banner(c,"AGE OF WAR","纪元演进   ◇   \(names[era]) 对 \(names[enemyEra])",level,0x333149,0xF5C987)
        c.rect(0,439,960,101,0x343246)
        c.text("金币 \(coins)    经验 \(insight)",28,456,20,0xF9D58A)
        c.text("← 先锋 18     → 远程 28",285,458,17,0xE3D7BC)
        c.text(era < 3 ? "进化  \((era+1)*10) XP" : "星际时代",560,458,17,0xB1DCCD)
        c.text(wonder == 0 ? "奇观就绪" : "奇观充能",783,458,17,0xDECADA)
        c.text("训练队列 \(queue.count) / 5",30,501,13,0xCFC5BF)
        for (i, ranged) in queue.enumerated() { c.circle(175+Double(i)*19,510,6,ranged ? 0xEAB976 : 0x82C7AC) }
        closeScreen(c,outcome,level,"敌方要塞已被攻克","文明要塞已失守")
    }
}

private struct MarchingPlatoon {
    let side: Int, from: Int, to: Int
    var men: Int, progress: Double
}

private final class TrenchDispatch: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    let posts: [Double] = [92, 279, 486, 683, 861]
    var stock: [Int] = [], works: [Int] = []
    var columns: [MarchingPlatoon] = []
    var selected = 0, reserve = 3, morale = 90, tick = 0, regroup = 0, callup = 0, losses = 0
    var score = 0, outcome: Outcome = .playing
    init(_ stage: Int) { level = boundedStage(stage); reset() }
    func reset() {
        stock = [13,0,0,level == 3 ? -3 : 0,-10]
        works = [2,level == 1 ? 3 : 1,level == 2 ? 4 : 2,3,2]
        columns = []; selected = 0; reserve = 3; morale = 90; tick = 0; regroup = 0; callup = 0; losses = 0; score = 0; outcome = .playing
    }
    var stateKey: String { "\(stock)/\(reserve)/\(morale)/\(selected)/\(losses)/" + columns.map { "\($0.from)>\($0.to):\($0.men):\(Int($0.progress*100))" }.joined(separator:",") }
    func send(_ from: Int, _ side: Int) {
        let to = from + side
        guard stock.indices.contains(to), stock[from]*side > 0 else { return }
        let count = min(8,stock[from]*side)
        stock[from] -= side*count
        if side == 1 { chimes.play(.launch) }
        columns.append(MarchingPlatoon(side:side,from:from,to:to,men:count,progress:0))
    }
    func casualties(_ side: Int, _ count: Int) {
        if side == 1 { losses += count; morale = max(0,morale-count*2) } else { score += count*9 }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        regroup = max(0,regroup-1); callup = max(0,callup-1)
        if input.pressed.contains(.left) { selected = max(0,selected-1) }
        if input.pressed.contains(.right) { selected = min(3,selected+1) }
        if input.pressed.contains(.click), let near = posts.indices.min(by: { abs(posts[$0]-input.x) < abs(posts[$1]-input.x) }) { selected = min(3,near) }
        if input.pressed.contains(.action) && reserve > 0 && callup == 0 {
            stock[0] += 7; reserve -= 1; callup = 70; chimes.play(.recruit)
        }
        if input.pressed.contains(.alt) && stock[selected] > 0 && regroup == 0 {
            morale = min(100,morale+12); works[selected] = min(5,works[selected]+1); regroup = 560
        }
        if input.pressed.contains(.up) { send(selected,1) }
        if tick % 450 == 0 { reserve = min(5,reserve+1) }
        if tick % (590-level*56) == 0 { stock[4] -= 5+level }
        if tick % (295-level*21) == 0, let i = (1..<5).first(where: { stock[$0] < -2 }) { send(i,-1) }
        for i in columns.indices {
            guard columns[i].men > 0 else { continue }
            let v = columns[i].side == 1 ? (morale >= 45 ? 1.4 : 1.05) : 1.17
            let distance = abs(posts[columns[i].to]-posts[columns[i].from])
            columns[i].progress += v/distance
        }
        for i in columns.indices where columns[i].men > 0 {
            for j in columns.indices where j > i && columns[j].men > 0 {
                if columns[i].from == columns[j].to && columns[i].to == columns[j].from && columns[i].progress + columns[j].progress >= 1 && columns[i].men > 0 {
                    let lost = min(columns[i].men,columns[j].men)
                    columns[i].men -= lost; columns[j].men -= lost; casualties(1,lost); casualties(-1,lost)
                }
            }
        }
        for i in columns.indices where columns[i].men > 0 && columns[i].progress >= 1 {
            let group = columns[i], place = group.to
            let defending = max(0,-stock[place]*group.side)
            let attrition = defending == 0 ? 0 : min(group.men - 1,works[place]/2)
            casualties(group.side, attrition)
            let ready = group.men - attrition, fight = min(defending,ready)
            casualties(group.side,fight); casualties(-group.side,fight)
            stock[place] += group.side*ready
            if group.side == 1 && defending > 0 && stock[place] > 0 { morale = min(100,morale+12); score += 32; chimes.play(.claim) }
            if group.side == 1 && place == 4 && stock[place] > 0 { outcome = .won }
            if group.side == -1 && place == 0 && stock[place] < 0 { outcome = .lost }
            columns[i].men = 0
        }
        columns.removeAll { $0.men <= 0 }
        if morale <= 0 && outcome == .playing { outcome = .lost }
    }
    func mini(_ c: Canvas, _ x: Double, _ y: Double, _ side: Int) {
        let color: UInt32 = side == 1 ? 0x48665D : 0x6C5A55
        c.line(x-2,y-9,x-4,y,3,color); c.line(x+2,y-9,x+5,y,3,color)
        c.rect(x-4,y-19,8,12,color); c.circle(x,y-22,4,0xC5AC8D)
        c.line(x-5,y-25,x+5,y-25,3,color)
        c.line(x,y-13,x+Double(side)*9,y-15,2.5,color)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xA8BAB3)
        for i in 0..<6 { c.circle(Double(i)*199+38,200+Double(i%3)*14,64,0xBCCEBD) }
        c.rect(0,267,960,155,0x9B9B78)
        for i in 0..<34 {
            let x = Double(i)*31, y = 264.0 + Double(i%4)*5
            c.line(x,y,x+4,y-22-Double(i%7)*6,3,0x737D70); c.line(x+2,y-13,x-6,y-24,2,0x737D70)
        }
        c.rect(0,344,960,91,0x8E8061)
        for i in posts.indices {
            let x = posts[i], selectedPost = i == selected
            c.rect(x-46,334,92,27,0x514C43)
            for j in 0..<8 { c.rect(x-46+Double(j)*12,329,11,7,0xAB9473) }
            c.rect(x-40,355,80,5,0xC7AE81)
            let owner = stock[i] >= 0 ? 1 : -1
            for j in 0..<min(7,abs(stock[i])) { mini(c,x-28+Double(j)*9,344,owner) }
            c.line(x+36,335,x+36,293,2.5,0x4C554D)
            c.rect(x+36,294,19,11,stock[i] == 0 ? 0xC6BBA1 : (owner == 1 ? 0x538D81 : 0x9A655E))
            c.text("\(abs(stock[i]))",x-12,368,18,selectedPost ? 0xFFF1AD : 0xF0DEBB)
            if selectedPost { c.line(x-35,393,x+35,393,3,0xFFDA72) }
        }
        for group in columns {
            let x = posts[group.from]+(posts[group.to]-posts[group.from])*group.progress
            for j in 0..<min(6,group.men) { mini(c,x-Double(j)*5*Double(group.side),325+Double(j%2)*7,group.side) }
        }
        banner(c,"WARFARE 1917","战地电报   /   逐段争夺五道阵地",level,0x34433C,0xD7CC99)
        c.text(["晨雾河谷","泥泞高地","前沿突出部"][level-1],43,108,24,0x374A43)
        c.rect(0,422,960,118,0x354039)
        c.text("士气 \(morale)",31,440,20,0xE7DCBA); gauge(c,31,475,134,Double(morale)/100,0xB3C88B)
        c.text("后备 \(reserve) 排",215,442,19,0xDBDBC1)
        c.text("选定第 \(selected+1) 阵地",408,442,19,0xEAD699)
        c.text("阵地掩护 \(works[selected])",668,442,18,0xD3C8B0)
        c.text("行动 征召     ↑ 前进     副键 整队",215,487,15,0xB6C9B7)
        closeScreen(c,outcome,level,"对岸阵地升起军旗","部队撤出战线")
    }
}

private struct ColonyBot {
    let side: Int, flying: Bool
    var x: Double, hp: Int, cd = 0
}

private final class OrbitalColony: ArcadeGame, Pack07SoundGame {
    let chimes = Pack07Chimes()
    let level: Int
    let labels = ["采晶井","机甲厂","航空港","反应堆"]
    let expense = [21,32,39,25]
    var plots: [Int] = [], assembly: [Int] = []
    var selected = 0, blueprint = 0, mineral = 64, charge = 20, hull = 100, enemy = 100
    var ordered = false, tick = 0, score = 0, outcome: Outcome = .playing
    var bots: [ColonyBot] = []
    init(_ stage: Int) { level = boundedStage(stage); reset() }
    func reset() {
        plots = [0,-1,-1,-1]; assembly = [0,0,0,0]
        selected = 0; blueprint = 0; mineral = 68; charge = 20
        hull = 100; enemy = 80+level*20; ordered = false; tick = 0; score = 0
        outcome = .playing; bots = []
    }
    var stateKey: String {
        "\(plots)/\(assembly)/\(mineral)/\(charge)/\(hull)/\(enemy)/\(ordered)/" +
        bots.map { "\($0.side):\($0.flying):\(Int($0.x)):\($0.hp)" }.joined(separator:",")
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if input.pressed.contains(.left) { selected = (selected+3)%4 }
        if input.pressed.contains(.right) { selected = (selected+1)%4 }
        if input.pressed.contains(.click), input.x >= 37, input.x < 469, input.y >= 389, input.y < 491 {
            selected = min(3,Int((input.x-37)/108))
        }
        if input.pressed.contains(.up) { blueprint = (blueprint+3)%4 }
        if input.pressed.contains(.down) { blueprint = (blueprint+1)%4 }
        if input.pressed.contains(.alt) { ordered.toggle() }
        if input.pressed.contains(.action) {
            let built = plots[selected]
            if built == -1 && mineral >= expense[blueprint] {
                mineral -= expense[blueprint]; plots[selected] = blueprint; score += 5; chimes.play(.upgrade)
            } else if (built == 1 || built == 2) && assembly[selected] == 0 && mineral >= 9 && charge >= (built == 1 ? 3 : 5) {
                mineral -= 9; charge -= built == 1 ? 3 : 5; assembly[selected] = built == 1 ? 92 : 116
            }
        }
        if tick%26 == 0 { mineral = min(999,mineral+plots.filter { $0 == 0 }.count) }
        if tick%44 == 0 { charge = min(80,charge+1+2*plots.filter { $0 == 3 }.count) }
        for i in assembly.indices where assembly[i] > 0 {
            // Keep the completed order in this slot until a unit can enter the field.
            if assembly[i] == 1 && bots.count >= 72 { continue }
            assembly[i] -= 1
            if assembly[i] == 0 {
                let fly = plots[i] == 2
                bots.append(ColonyBot(side:1,flying:fly,x:110,hp:fly ? 24 : 43))
                chimes.play(fly ? .launch : .recruit)
            }
        }
        let interval = 465-level*57
        if tick%interval == 0 && bots.count < 72 {
            let wave = tick/interval, fly = level == 2 ? wave%3 != 0 : (wave+level)%3 == 0
            bots.append(ColonyBot(side:-1,flying:fly,x:857,hp:fly ? 20 : 34))
        }
        for i in bots.indices {
            var bot = bots[i]
            guard bot.hp > 0 else { continue }
            bot.cd = max(0,bot.cd-1)
            let range = bot.flying ? 108.0 : 69.0
            let nearby = bots.indices.filter { bots[$0].side != bot.side && bots[$0].hp > 0 && abs(bots[$0].x-bot.x) <= range }
            // Anti-air targeting or ground push can be switched without interrupting production.
            let preferred = bot.side == 1 ? ordered : !bot.flying
            let target = nearby.first(where: { bots[$0].flying == preferred }) ?? nearby.first
            let aim = bot.side == 1 ? 848.0 : 115.0
            if let j = target {
                if bot.cd == 0 {
                    let advantage = bot.flying != bots[j].flying
                    let squad = bots.contains { $0.side == bot.side && $0.flying != bot.flying && $0.hp > 0 && abs($0.x-bot.x)<115 }
                    bots[j].hp -= (advantage ? 7 : 4) + (squad ? 4 : 0); bot.cd = bot.flying ? 37 : 31
                }
            } else if abs(aim-bot.x) < range {
                if bot.cd == 0 {
                    let damage = bot.flying ? 3 : 6
                    if bot.side == 1 { enemy -= damage; score += damage; chimes.play(.strike) } else { hull -= damage }
                    bot.cd = 41
                }
            } else { bot.x += Double(bot.side)*(bot.flying ? 1.65 : 1.02) }
            bots[i] = bot
        }
        for b in bots where b.hp <= 0 && b.side == -1 { mineral = min(999,mineral+5); score += 15 }
        bots.removeAll { $0.hp <= 0 }
        if hull <= 0 { outcome = .lost } else if enemy <= 0 { outcome = .won }
    }
    func structure(_ c: Canvas, _ kind: Int, _ x: Double, _ y: Double) {
        switch kind {
        case 0:
            c.line(x-18,y,x,y-22,7,0x65B7AB); c.line(x,y-22,x+17,y,7,0x65B7AB); c.line(x,y-18,x,y+1,3,0xB7F0CC)
        case 1:
            c.rect(x-21,y-15,42,16,0x91A7AE); c.rect(x-15,y-24,12,12,0xB3C9BD); c.line(x+5,y-14,x+16,y-26,4,0xF4C784)
        case 2:
            c.line(x-21,y-2,x+19,y-2,5,0xAD94C8); c.line(x-11,y-6,x+11,y-20,4,0xCBADD6); c.line(x+3,y-20,x+12,y-20,4,0xD5E3E2)
        case 3:
            c.circle(x,y-12,12,0x618C9B); c.circle(x,y-12,7,0xA9F0D1); c.line(x-17,y+2,x+17,y+2,3,0x688B95)
        default: c.line(x-16,y-7,x+16,y-7,2,0x536670); c.line(x,y-20,x,y+3,2,0x536670)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172636)
        for i in 0..<48 { c.circle(Double((i*313)%957),87+Double((i*53)%169),i%6 == 0 ? 1.8 : 0.8,0xAFCDCC) }
        c.circle(671,163,58,0x566378); c.line(584,186,746,140,6,0x938994,0.7)
        c.rect(0,320,960,50,0x374752)
        for i in 0..<31 { let x = Double(i)*33; c.line(x,329,x+12,322,2,0x648183) }
        for x in [65.0,892.0] {
            let shade: UInt32 = x < 100 ? 0x5EB8B0 : 0xD68B80
            c.circle(x,305,35,shade); c.rect(x-41,306,82,16,0x596F76)
            c.rect(x-9,276,18,37,0x2C434E); c.circle(x+4,267,6,shade)
        }
        for (i,b) in bots.enumerated() {
            let x = b.x, f = Double(b.side)
            let shade: UInt32 = b.side == 1 ? 0x8BDED0 : 0xE9998D
            let y = (b.flying ? 240.0 : 307.0)+Double(i%3)*4
            if b.flying {
                c.line(x-16*f,y+2,x+13*f,y-3,5,shade); c.line(x-9*f,y-10,x+2*f,y,4,shade)
                c.circle(x-19*f,y+3,3,0xF7CC90)
            } else {
                c.rect(x-11,y-8,23,13,shade); c.line(x-6,y+3,x-11,y+12,3,0xB7C6C4); c.line(x+6,y+3,x+11,y+12,3,0xB7C6C4)
                c.line(x+3*f,y-6,x+19*f,y-9,3,shade)
            }
            if b.cd > 27 { c.line(x+15*f,y-8,x+31*f,y-9,2,0xF9D58A) }
        }
        gauge(c,24,220,83,Double(hull)/100,0x71CCB6)
        gauge(c,851,220,83,Double(enemy)/Double(80+level*20),0xE79A87)
        banner(c,"COLONY","轨道殖民站    /    陆空联合作战",level,0x213442,0x9DDFCC)
        c.rect(0,370,960,170,0x253847)
        for i in plots.indices {
            let x = 36.0+Double(i)*108
            c.rect(x,393,98,85,i == selected ? 0x476060 : 0x314650)
            structure(c,plots[i],x+48,432)
            c.text(plots[i] < 0 ? "空地" : labels[plots[i]],x+16,447,15,0xD1E3D7)
            if assembly[i] > 0 { gauge(c,x+5,471,86,1-Double(assembly[i])/(plots[i] == 1 ? 92.0 : 116.0),0xF7CF91) }
        }
        c.text("晶矿 \(mineral)    电能 \(charge)",505,390,21,0xE2DBAA)
        c.text("蓝图  \(labels[blueprint])  ·  \(expense[blueprint]) 晶矿",505,432,17,0xC4DFD5)
        c.text("目标优先级  \(ordered ? "飞行器" : "地面机甲")",505,467,16,0xB9CDDB)
        c.text("行动 建造 / 生产    ·    ↑↓ 蓝图    ·    ←→ 设施",37,501,14,0xABBFBB)
        closeScreen(c,outcome,level,"轨道通信站已夺取","殖民指挥站离线")
    }
}
