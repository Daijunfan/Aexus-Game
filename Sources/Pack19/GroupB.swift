import Foundation
import OldGamesArcadeCore

enum P19B {
    static let games: [Cartridge] = [
        Cartridge("pack19-05", "游戏发展国", "Game Dev Story", "经营模拟",
                  "点卡片搭配题材与类型，再为策划、美术、调试各选一位主创。追踪市场风向，用四款作品累积粉丝。", make: { Studio19($0) }, demo: { t in
            click19(t, [(6, 815, 192), (24, 790, 430), (37, 814, 192), (48, 790, 430), (68, 490, 190), (88, 780, 431), (111, 815, 190)])
        }),
        Cartridge("pack19-06", "模拟城市", "SimCity", "经营模拟",
                  "选用地后点地图施工。电力沿道路输送，临路且通电的住宅依赖工商岗位成长。点预算按钮结算季度。", make: { City19($0) }, demo: { t in
            click19(t, [(4, 821, 144), (18, 262, 191), (32, 821, 185), (49, 329, 191), (66, 820, 227), (84, 395, 191), (100, 832, 433)])
        }),
        Cartridge("pack19-07", "主题医院", "Theme Hospital", "经营模拟",
                  "点空房后在右侧选专科并装修。选中诊室后用调入、调回按钮安排医生。选中候诊病人后点对应科室安排诊疗，避免过度候诊。", make: { Ward19($0) }, demo: { t in
            click19(t, [(5, 135, 416), (17, 147, 240), (37, 520, 210), (55, 818, 203), (75, 334, 425), (92, 513, 216)])
        }),
        Cartridge("pack19-08", "过山车大亨", "RollerCoaster Tycoon", "经营模拟",
                  "点击节点上方或下方铺设轨道。用试车检查坡顶与弯道，验收后设定票价开园，达成营收目标。", make: { Park19($0) }, demo: { t in
            click19(t, [(6, 272, 334), (24, 488, 239), (48, 599, 347), (75, 108, 437), (95, 724, 438)])
        })
    ]
}

private func click19(_ tick: Int, _ events: [(Int, Double, Double)]) -> InputFrame {
    guard let e = events.first(where: { $0.0 == tick }) else { return InputFrame() }
    return InputFrame(held: [.click], pressed: [.click], x: e.1, y: e.2)
}
private func lvl19(_ n: Int) -> Int { min(3, max(1, n)) }
private func picked19(_ i: InputFrame, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Bool {
    i.pressed.contains(.click) && i.x >= x && i.x < x + w && i.y >= y && i.y < y + h
}
private func label19(_ c: Canvas, _ s: String, _ x: Double, _ y: Double, _ size: Double = 16, _ color: UInt32 = 0xfaf3e3) {
    c.text(s, x, y, size, color)
}
private func box19(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: UInt32, _ stroke: UInt32) {
    c.rect(x, y, w, h, stroke)
    c.rect(x + 2, y + 2, w - 4, h - 4, fill)
}
private func result19(_ c: Canvas, _ o: Outcome) {
    guard o != .playing else { return }
    c.rect(0, 0, 960, 540, 0x101926, 0.78)
    box19(c, 286, 195, 388, 114, 0x243444, o == .won ? 0x9de4bd : 0xee927c)
    label19(c, o == .won ? "目标达成" : "本次挑战结束", 330, 212, 28)
    label19(c, "使用游戏窗口的重开按钮再挑战", 330, 263, 16)
}
private func restarting19(_ input: InputFrame) -> Bool {
    input.pressed.contains(.action) || picked19(input, 286, 195, 388, 114)
}

private class DeskSound19: ArcadeAudioSource {
    private var tones: [ArcadeTone] = []
    func ping(_ pitch: Double, _ duration: Double, _ voice: Int = 0) {
        if tones.count < 8 { tones.append(ArcadeTone(pitch, duration, 0.14, voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let pending = tones
        tones.removeAll(keepingCapacity: true)
        return pending
    }
}

private final class Studio19: DeskSound19, ArcadeGame {
    let level: Int
    private let topics = ["太空", "侦探", "料理"]
    private let genres = ["动作", "冒险", "经营"]
    private let staff = ["策划师 林", "像素师 夏", "工程师 邱"]
    private let phases = ["选择题材", "选择类型", "分配策划主创", "分配美术主创", "分配调试主创", "上市评审"]
    private let attributes = [[9, 4, 5], [5, 10, 3], [4, 5, 10]]
    private let fits = [[3, 2, 1], [1, 3, 2], [2, 1, 3]]
    var outcome = Outcome.playing
    var score = 0
    var funding = 36, episode = 1, phase = 0, focus = 0, topic = 0, genre = 0
    var craft = [0, 0, 0], bookings = [0, 0, 0]
    var review = "等待首款作品", lastStars = 0
    init(_ n: Int) { level = lvl19(n) }
    var goal: Int { 110 + level * 18 }
    var trend: Int { (episode + level + 1) % 3 }
    var stateKey: String { "\(funding)/\(episode)/\(phase)/\(focus)/\(topic)/\(genre)/\(craft)/\(score)/\(bookings)" }
    func reset() {
        outcome = .playing; score = 0; funding = 36; episode = 1; phase = 0; focus = 0
        topic = 0; genre = 0; craft = [0,0,0]; bookings = [0,0,0]; review = "等待首款作品"; lastStars = 0
    }
    func confirm() {
        switch phase {
        case 0: topic = focus
        case 1: genre = focus
        case 2...4:
            let task = phase - 2
            let cost = 3 + bookings[focus] * 2
            let remainingPayroll = 3 * (4 - phase)
            guard funding >= cost + remainingPayroll else {
                review = "该主创需 ¥\(cost)，还需为后续工位预留 ¥\(remainingPayroll)。可改派未参与的同事。"
                return
            }
            craft[task] = max(1, attributes[focus][task] - bookings[focus] * 2)
            bookings[focus] += 1; funding -= cost
        default:
            let fit = fits[topic][genre]
            let quality = craft.reduce(0, +) + 3 * fit + (topic == trend ? 6 : 0)
            lastStars = min(5, max(1, quality / 8)); ping(392 + Double(lastStars)*55, 0.18, 1)
            let sales = quality + (craft[2] >= 7 ? 6 : -4)
            score += sales; funding += sales / 3
            review = "\(topics[topic])\(genres[genre])  ★\(lastStars)  新粉丝 +\(sales)"
            if score >= goal { outcome = .won; return }
            if episode >= 4 || funding < 9 { outcome = .lost; return }
            episode += 1; phase = 0; focus = 0; craft = [0,0,0]; bookings = [0,0,0]; return
        }
        ping(260 + Double(phase)*48, 0.09, 0); phase += 1; focus = 0
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if restarting19(input) { reset() }; return }
        if input.pressed.contains(.left) { focus = (focus + 2) % 3 }
        if input.pressed.contains(.right) { focus = (focus + 1) % 3 }
        for j in 0..<3 where phase < 5 && picked19(input, 46 + Double(j)*294, 126, 277, 221) { focus = j }
        if input.pressed.contains(.action) || picked19(input, 683, 405, 228, 52) { confirm() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x201e34)
        for i in 0..<18 { c.line(0,Double(i)*32,960,Double(i)*32,1,0x3c3553) }
        c.rect(0,0,960,67,0x352c4b); label19(c, "PIXEL BUREAU   /   游戏发展国", 32, 16, 25)
        label19(c, "资金 ¥\(funding)      粉丝 \(score)/\(goal)", 626, 23, 18, 0xffdc9b)
        label19(c, "第 \(episode) 部  ·  \(phases[phase])", 47, 80, 21)
        label19(c, "本季热门题材  \(topics[trend])", 661, 83, 17, 0xffb09b)
        let tones: [UInt32] = [0x90d5ed,0xedabbd,0xffcb79]
        for j in 0..<3 {
            let x = 46 + Double(j)*294, a = tones[j]
            box19(c,x,126,277,221,0x302d44,j == focus && phase < 5 ? 0xffe1a0 : 0x514960)
            c.rect(x+23,148,230,104,0x182333)
            if phase < 2 {
                for k in 0..<12 { c.rect(x+31+Double((k*47)%208),156+Double((k*13)%77),2,2,0x9eb5cf) }
                if j == 0 { c.circle(x+141,200,27,a); c.line(x+100,220,x+182,181,5,0xebf2ff) }
                if j == 1 { c.circle(x+130,192,26,a); c.circle(x+130,192,18,0x182333); c.line(x+147,211,x+169,231,8,a) }
                if j == 2 { c.rect(x+93,193,86,32,a); c.rect(x+87,188,98,6,0xf4f0df); for k in 0..<3 { c.line(x+114+Double(k)*19,181,x+117+Double(k)*19,165,3,0xd7ecdf) } }
            } else {
                c.rect(x+97,207,82,37,a); c.rect(x+119,169,39,42,0xf3cea8); c.rect(x+117,166,44,12,a)
                c.rect(x+124,188,4,5,0x352c4b); c.rect(x+145,188,4,5,0x352c4b)
                for k in 0..<3 { c.rect(x+33,166+Double(k)*19,Double(attributes[j][k])*5,7,tones[k]) }
            }
            let title = phase == 0 ? topics[j] : (phase == 1 ? genres[j] : staff[j])
            label19(c,title,x+25,264,23,a)
            let tip = phase == 0 ? (j == trend ? "热度上升中" : "稳定受众") : phase == 1 ? "题材适配 " + String(repeating:"★",count:fits[topic][j]) : (phase < 5 ? "能力 \(attributes[j][phase-2])  ·  报价 ¥\(3 + bookings[j]*2)" : "贡献 \(craft[j])")
            label19(c,tip,x+25,307,16)
        }
        label19(c,review,47,378,19,0xb5e4ce)
        label19(c,"创意 \(craft[0])     美术 \(craft[1])     稳定 \(craft[2])",47,421,18)
        box19(c,683,405,228,52,0x69537f,0xd19db8)
        label19(c,phase == 5 ? "发行并查看评测" : "确认选择  Z",712,417,19)
        label19(c,"← → 选择    ·    主行动键确认    ·    同一人连续兼任会疲劳",47,494,16,0xbcadc8)
        result19(c,outcome)
    }
}

private final class City19: DeskSound19, ArcadeGame {
    let level: Int
    let labels = ["住宅", "商业", "工业", "道路", "电厂", "拆除"]
    let prices = [4, 6, 8, 2, 14, 1]
    let tones: [UInt32] = [0x86ad73,0xffc56d,0x80cce6,0xcc91c0,0x89939e,0xffdb67,0x4f90ac]
    var tile = Array(repeating:0,count:54), density = Array(repeating:0,count:54)
    var powered = Set<Int>()
    var tool = 0, money = 45, quarter = 0, score = 0
    var outcome = Outcome.playing, report = "沿中间道路规划第一片街区"
    init(_ n: Int) { level = lvl19(n); super.init(); reset() }
    var goal: Int { 10 + level * 4 }
    var stateKey: String { "\(tile)/\(density)/\(money)/\(quarter)/\(score)" }
    func reset() {
        tile = Array(repeating:0,count:54); density = tile
        if level >= 2 { for k in [5,6,15,34,44,53] { tile[k] = 6 } }
        if level >= 3 { for k in [7,16,25,33,42] { tile[k] = 6 } }
        tile[18] = 5
        for i in 19...24 { tile[i] = 4 }
        quarter = 0; tool = 0; score = 0; money = 50 - level * 2; outcome = .playing
        report = "沿中间道路规划第一片街区"; electrify()
    }
    func adjacent(_ k: Int) -> [Int] {
        var a = [Int]()
        if k%9 > 0 { a.append(k-1) }; if k%9 < 8 { a.append(k+1) }
        if k >= 9 { a.append(k-9) }; if k < 45 { a.append(k+9) }; return a
    }
    func electrify() {
        var frontier = tile.indices.filter { tile[$0] == 5 }
        powered = Set(frontier)
        var cursor = 0
        while cursor < frontier.count {
            let node = frontier[cursor]; cursor += 1
            for n in adjacent(node) where tile[n] == 4 && powered.insert(n).inserted { frontier.append(n) }
        }
    }
    func served(_ k: Int) -> Bool { adjacent(k).contains { powered.contains($0) && tile[$0] == 4 } }
    func build(_ k: Int) {
        guard tile.indices.contains(k), money >= prices[tool] else { report = "预算不足"; return }
        guard tile[k] != 6 else { report = "水域保留"; return }
        if tool == 5 {
            guard tile[k] != 0 else { return }
            tile[k] = 0; density[k] = 0
        } else {
            guard tile[k] == 0 else { report = "请先拆除原有设施"; return }
            tile[k] = tool + 1
        }
        ping(180 + 36*Double(tool), 0.08, 1); money -= prices[tool]; electrify(); report = "完成\(labels[tool])工程"
    }
    func closeQuarter() {
        quarter += 1
        let industry = tile.indices.filter { tile[$0] == 3 && served($0) }.count
        let shops = tile.indices.filter { tile[$0] == 2 && served($0) }.count
        let jobs = industry * 6 + shops * 3
        var remaining = jobs
        var homes = 0
        for i in tile.indices where tile[i] == 1 {
            if served(i), remaining > 0 {
                let pollution = adjacent(i).contains { tile[$0] == 3 }
                let capacity = pollution ? 2 : 5
                density[i] = min(capacity, min(remaining, density[i] + 1 + (shops > 0 ? 1 : 0)))
                remaining -= density[i]
            } else { density[i] = max(0,density[i]-1) }
            homes += density[i]
        }
        score = homes
        let income = homes + min(shops * 3, homes) + min(industry * 2, homes)
        let upkeep = 2*tile.filter { $0 == 5 }.count + tile.filter { $0 == 4 }.count/5
        money += income - upkeep; ping(income >= upkeep ? 494 : 147, 0.15, 1)
        report = "税收 +\(income)    运维 −\(upkeep)    已供岗位 \(jobs)"
        if score >= goal && money >= 8 { outcome = .won }
        else if quarter >= 14 || money < 0 { outcome = .lost }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if restarting19(i) { reset() }; return }
        if i.pressed.contains(.right) { tool = (tool + 1) % 6 }
        if i.pressed.contains(.left) { tool = (tool + 5) % 6 }
        for k in 0..<6 where picked19(i,715,124+Double(k)*41,202,37) { tool = k }
        if picked19(i,59,128,9*68,6*47) { build(Int((i.y-128)/47)*9 + Int((i.x-59)/68)) }
        if i.pressed.contains(.action) || picked19(i,715,401,202,61) { closeQuarter() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xe6e5d3); c.rect(0,0,960,74,0x214637)
        label19(c,"城市规划局",32,15,29)
        label19(c,"季度 \(quarter)/14     人口 \(score)/\(goal)     金库 ¥\(money)",521,23,19)
        label19(c,"城市用地图  /  \(["河谷新城","湖畔工业区","湿地社区"][level-1])",59,89,18,0x375c4c)
        for k in tile.indices {
            let t = tile[k], x = 59 + Double(k%9)*68, y = 128 + Double(k/9)*47
            c.rect(x,y,67,46,t == 6 ? tones[6] : (k%2 == 0 ? 0xb6c59b : 0xaabb91))
            switch t {
            case 1...3:
                let height = 13 + Double(t == 1 ? density[k]*3 : 12)
                c.rect(x+17,y+37-height,35,height,tones[t]); c.rect(x+14,y+33-height,41,6,0x405450)
                for m in 0..<3 { c.rect(x+20+Double(m)*10,y+43-height,5,5,0x405450) }
                if t == 3 { c.rect(x+41,y+6,6,17,0x5c6262) }
                if !served(k) { label19(c,"×",x+52,y+3,15,0x9f311d) }
            case 4:
                let centerX = x+34, centerY = y+23
                c.circle(centerX,centerY,8,0x53616a)
                for n in adjacent(k) where tile[n] == 4 || tile[n] == 5 {
                    let dx = Double(n%9-k%9)*34, dy = Double(n/9-k/9)*23.5
                    c.line(centerX,centerY,centerX+dx,centerY+dy,14,0x53616a)
                    c.line(centerX,centerY,centerX+dx,centerY+dy,1,powered.contains(k) ? 0xffdf92 : 0xb8babc)
                }
            case 5:
                c.rect(x+10,y+23,45,16,0x596a67); c.rect(x+17,y+6,8,23,0xf1cd73); c.rect(x+34,y+11,8,18,0xe7a45b)
            case 6:
                c.line(x+10,y+15,x+33,y+15,2,0x8ec9cb); c.line(x+37,y+29,x+50,y+29,2,0x8ec9cb)
            default:
                for m in 0..<2 { c.circle(x+12+Double((k*7+m*19)%40),y+11+Double((k*5+m*11)%22),3,0x8fa77c) }
            }
        }
        for k in 0..<6 {
            let y = 124+Double(k)*41
            box19(c,715,y,202,37,k == tool ? 0x366a57 : 0x566357,k == tool ? 0xd0a454 : 0x6e796a)
            label19(c,labels[k],733,y+6,16); label19(c,"¥\(prices[k])",862,y+6,16)
        }
        box19(c,715,401,202,61,0x274d42,0x809078); label19(c,"结算下一季度",742,417,19)
        label19(c,report,60,431,18,0x244439)
        label19(c,"金色道路有电  ·  工业增加岗位，相邻住宅受污染  ·  达标时至少保有 ¥8",59,497,16,0x56675b)
        result19(c,outcome)
    }
}

private final class Ward19: DeskSound19, ArcadeGame {
    struct Patient {
        var id: Int, disease: Int, patience: Int
        var diagnosed = false
    }
    struct Room {
        var kind: Int, doctors: Int, work = 0
        var patient: Patient?
    }
    let level: Int
    let names = ["全科诊断","药剂科","充气头科","骨科"]
    let diseases = ["斑点热","膨头症","弹簧骨"]
    let colors: [UInt32] = [0x80bfcd,0xa6d4a7,0xf6b276,0xc7abdb]
    var rooms: [Room] = [], waiting: [Patient] = []
    var clock = 0, serial = 0, selected = 0, roomFocus = -1, specialty = 2
    var money = 30, reserve = 1, cured = 0, missed = 0, score = 0
    var outcome = Outcome.playing, notice = "先安排全科诊断，再转入对应专科"
    init(_ n: Int) { level = lvl19(n); super.init(); reset() }
    var quota: Int { 4 + level * 2 }
    var stateKey: String {
        let roomKey = rooms.map { "\($0.kind):\($0.doctors):\($0.patient?.id ?? -1)" }
        let queue = waiting.map { "\($0.id):\($0.diagnosed)" }
        return "\(roomKey)/\(queue)/\(cured)/\(missed)/\(money)/\(selected)/\(roomFocus)"
    }
    func arrive() {
        guard serial < quota + 3 else { return }
        let illness = (serial + (level == 1 ? 0 : level-1)) % (level == 1 ? 2 : 3)
        waiting.append(Patient(id:serial,disease:illness,patience:2100-180*level))
        serial += 1
    }
    func reset() {
        rooms = [Room(kind:0,doctors:1),Room(kind:1,doctors:1),Room(kind:-1,doctors:0),Room(kind:-1,doctors:0)]
        waiting = []; serial = 0; score = 0; selected = 0; roomFocus = -1; specialty = 2
        money = 34; reserve = 2; cured = 0; missed = 0; clock = 0
        outcome = .playing; notice = "先安排全科诊断，再转入对应专科"; arrive(); arrive()
    }
    func assign(_ n: Int) {
        roomFocus = n
        if rooms[n].kind < 0 { notice = "空房：在右侧选择专科后装修"; return }
        if rooms[n].doctors == 0 { notice = "请先调入医生"; return }
        guard rooms[n].patient == nil else { notice = "诊室正在治疗"; return }
        guard waiting.indices.contains(selected) else { notice = "暂无候诊病人"; return }
        let p = waiting[selected]
        guard rooms[n].kind == (p.diagnosed ? p.disease+1 : 0) else {
            notice = p.diagnosed ? "病历建议转入\(names[p.disease+1])" : "请先看全科"; return
        }
        ping(p.diagnosed ? 523 : 392, 0.08); rooms[n].patient = p; rooms[n].work = (p.diagnosed ? 250 : 120) + level*15
        waiting.remove(at:selected); selected = min(selected,max(0,waiting.count-1)); notice = "病人 #\(p.id+1) 已入室"
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if restarting19(i) { reset() }; return }
        clock += 1
        for j in 0..<min(8,waiting.count) where picked19(i,42+Double(j)*93,377,86,100) { selected = j }
        if !waiting.isEmpty && i.pressed.contains(.right) { selected = (selected+1)%waiting.count }
        if !waiting.isEmpty && i.pressed.contains(.left) { selected = (selected+waiting.count-1)%waiting.count }
        for j in rooms.indices where picked19(i,40+Double(j)*181,133,169,156) { assign(j) }
        if i.pressed.contains(.action), waiting.indices.contains(selected) {
            let p = waiting[selected], wanted = p.diagnosed ? p.disease+1 : 0
            if let j = rooms.firstIndex(where:{ $0.kind == wanted && $0.doctors > 0 && $0.patient == nil }) { assign(j) }
        }
        if rooms.indices.contains(roomFocus) {
            if picked19(i,755,137,175,39) { specialty = specialty%3 + 1 }
            if picked19(i,755,184,175,42), rooms[roomFocus].kind == -1, money >= 12 {
                ping(262,0.12,1); rooms[roomFocus].kind = specialty; money -= 12
                if reserve > 0 { rooms[roomFocus].doctors = 1; reserve -= 1 }
                notice = "\(names[specialty]) 已启用"
            }
            if picked19(i,755,240,175,38), rooms[roomFocus].kind >= 0 {
                if reserve > 0 && rooms[roomFocus].doctors < 2 { rooms[roomFocus].doctors += 1; reserve -= 1 }
                else if money >= 9 && rooms[roomFocus].doctors < 2 { money -= 9; rooms[roomFocus].doctors += 1 }
            }
            if picked19(i,755,285,175,37), rooms[roomFocus].patient == nil, rooms[roomFocus].doctors > 0 {
                rooms[roomFocus].doctors -= 1; reserve += 1
            }
        }
        for j in rooms.indices {
            guard var p = rooms[j].patient else { continue }
            rooms[j].work -= rooms[j].doctors
            if rooms[j].work <= 0 {
                rooms[j].patient = nil
                if !p.diagnosed { p.diagnosed = true; p.patience = 1900; waiting.append(p); notice = "#\(p.id+1) 确诊\(diseases[p.disease])" }
                else { ping(698, 0.15); cured += 1; score += 100; money += 8; notice = "#\(p.id+1) 康复出院" }
            }
        }
        if clock % (470-level*50) == 0 { arrive() }
        for j in waiting.indices { waiting[j].patience -= 1 }
        missed += waiting.filter { $0.patience <= 0 }.count
        waiting.removeAll { $0.patience <= 0 }
        selected = min(selected,max(0,waiting.count-1))
        if cured >= quota { outcome = .won }
        else if missed >= 4 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xe4eae2); c.rect(0,0,960,74,0x2b6271)
        c.rect(33,20,37,36,0xf1f1df); c.rect(47,25,8,25,0xd96965); c.rect(38,34,25,8,0xd96965)
        label19(c,"主题医院  /  分诊台",89,18,25)
        label19(c,"治愈 \(cured)/\(quota)     离院 \(missed)/4     预算 ¥\(money)",535,25,18)
        label19(c,"\(notice)",42,89,18,0x345457)
        for j in rooms.indices {
            let r = rooms[j], x = 40+Double(j)*181
            box19(c,x,133,169,156,0xf5f2de,j == roomFocus ? 0xd1834d : 0x699399)
            let a: UInt32 = r.kind < 0 ? 0xb8c1bd : colors[r.kind]
            c.rect(x+2,135,165,34,a); label19(c,r.kind < 0 ? "待装修" : names[r.kind],x+12,140,19,0x27454d)
            c.rect(x+12,211,144,5,0xcbd5cc)
            if r.kind >= 0 {
                c.rect(x+66,188,66,11,a); c.rect(x+70,199,5,18,0x608287); c.rect(x+122,199,5,18,0x608287)
                if r.kind == 0 { c.rect(x+84,171,28,17,0x426775); c.rect(x+88,174,19,10,0x95d2bf) }
                if r.kind == 1 { for k in 0..<3 { c.rect(x+82+Double(k)*12,180,8,8,colors[k]) } }
                if r.kind == 2 { c.circle(x+102,183,13,0xd48f69); c.line(x+103,191,x+119,199,4,0x77978d) }
                if r.kind == 3 { c.line(x+83,181,x+118,181,5,0xb2a2c9); c.circle(x+84,181,5,0xb2a2c9) }
                for k in 0..<r.doctors { let px = x+24+Double(k)*20; c.rect(px-6,194,13,18,0xffffff); c.circle(px,186,7,0xdca382); c.rect(px-6,180,13,5,a) }
            }
            label19(c,r.patient.map { "在诊 #\($0.id+1)" } ?? (r.kind < 0 ? "点击配置科室" : "空闲 · 医生 \(r.doctors)"),x+13,226,16,0x3d5656)
            if r.patient != nil { c.rect(x+13,263,140,6,0xc7d2ce); c.rect(x+13,263,min(140,Double(max(0,r.work))*0.45),6,0x68a896) }
        }
        for (k,s) in ["类型 · "+names[specialty],"装修 ¥12","调入 / 雇佣 ¥9","调回医生"].enumerated() {
            let y = [137.0,184.0,240.0,285.0][k]
            box19(c,755,y,175,37,0x467c7d,0x92aaa2); label19(c,s,765,y+7,15)
        }
        label19(c,"候诊区   \(waiting.count) 人     ·     机动医生 \(reserve)",43,333,19,0x34616a)
        for j in 0..<min(waiting.count,8) {
            let p = waiting[j], x = 42 + Double(j)*93
            box19(c,x,377,86,100,0xf7f5e7,j == selected ? 0xec9d62 : 0xaabcb5)
            c.circle(x+20,401,9,0xe5b58f); c.rect(x+11,413,18,19,colors[p.disease+1])
            label19(c,"#\(p.id+1)",x+35,392,16,0x45656c)
            label19(c,p.diagnosed ? diseases[p.disease] : "待诊断",x+9,437,15,0x345558)
            c.rect(x+8,463,min(69,Double(p.patience)/26),5,p.patience < 500 ? 0xd86c64 : 0x79ac8f)
        }
        label19(c,"点病历再点诊室    ·    主行动键按病历转诊    ·    点击空房规划专科",42,502,15,0x4a6869)
        result19(c,outcome)
    }
}

private final class Park19: DeskSound19, ArcadeGame {
    let level: Int
    let x = [56.0,163,270,377,484,591,698,805,912]
    var y: [Double] = []
    var mode = 0, segment = 0, progress = 0.0, speed = 0.0, tilt = 0.0
    var thrill = 0, price = 6, revenue = 0, day = 0, selected = 2, guests = 0, score = 0
    var valid = false, income = 0, tickets = 0, clock = 0
    var outcome = Outcome.playing, message = "移动节点调整落差；先试车，再售票"
    init(_ n: Int) { level = lvl19(n); super.init(); reset() }
    var goal: Int { 105 + level * 30 }
    var stateKey: String { "\(y)/\(mode)/\(valid)/\(price)/\(revenue)/\(day)/\(segment)/\(Int(progress*100))/\(thrill)" }
    func reset() {
        y = [222,229,300,285,254,326,295,256,250]
        if level == 2 { y[4] = 156; y[6] = 258 }
        if level == 3 { y[2] = 360; y[3] = 158; y[5] = 342 }
        mode = 0; segment = 0; progress = 0; speed = 0; tilt = 0; income = 0; tickets = 0
        thrill = 0; price = 6; revenue = 0; day = 0; selected = 2; guests = 0; score = 0
        clock = 0; valid = false; outcome = .playing; message = "移动节点调整落差；先试车，再售票"
    }
    func reshape(_ index: Int, _ h: Double) {
        guard index > 0 && index < y.count-1 else { return }
        y[index] = min(355,max(138,(h/5).rounded()*5))
        ping(200 + (355-y[index]), 0.05, 1); selected = index; valid = false; mode = 0; segment = 0; progress = 0; speed = 0
        message = "设计已修改，需要重新试车"
    }
    func testRide(_ loaded: Bool) {
        ping(loaded ? 587 : 440, 0.16, 1); segment = 0; progress = 0; speed = 15; tilt = 0; mode = loaded ? 2 : 1
        if !loaded { valid = false; thrill = 0 }
        message = loaded ? "营业中  ·  本班 \(guests) 位游客" : "无人试车  ·  监测速度与过弯负荷"
    }
    func open() {
        guard valid else { message = "试车验收后才能售票"; return }
        let weather = [1,0,-2,2,1,-1][day%6]
        guests = max(0,9 + thrill/9 + weather - max(0,price-4)*2)
        income = guests * price - 7
        day += 1; testRide(true)
    }
    func simulate() {
        let dy = y[segment+1]-y[segment], slope = dy/107
        let height = y[segment] + dy * progress
        let energy = 225 + (height-y[0])*2.25 - (Double(segment)+progress)*10.5
        speed = sqrt(max(0,energy))
        guard energy > 30 else { mode = 0; valid = false; message = "坡顶失速！降低 \(segment+2) 号节点再试"; return }
        if segment > 0 && progress == 0 {
            let previous = (y[segment]-y[segment-1])/107
            let load = abs(atan(slope)-atan(previous)) * speed
            guard load <= (level == 3 ? 31 : 36) else {
                mode = 0; valid = false; message = "弯道负荷过大！平缓 \(segment+1) 号节点两侧坡度"; return
            }
        }
        tilt = slope
        progress += speed/(3100 * sqrt(1+slope*slope))
        guard progress >= 1 else { return }
        if segment < 7 {
            segment += 1; progress = 0; return
        }
        progress = 1
        if mode == 1 {
            valid = true
            let variation = zip(y.dropFirst(), y).reduce(0.0) { $0 + abs($1.0-$1.1) }
            thrill = min(99,Int(variation/5)); message = "验收通过！刺激度 \(thrill)，设价后开园"
        } else {
            ping(659, 0.12); revenue += income; tickets += guests; score = max(0,revenue)
            message = "本班 \(guests) 人，净收 ¥\(income)    累计客流 \(tickets)"
            if revenue >= goal { outcome = .won } else if day >= 6 { outcome = .lost }
        }
        mode = 0
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { if restarting19(i) { reset() }; return }
        clock = (clock+1)%7200
        if mode != 0 { simulate(); return }
        for j in 1..<8 where picked19(i,x[j]-47,117,94,246) { reshape(j,i.y) }
        if i.pressed.contains(.left) { selected = max(1,selected-1) }
        if i.pressed.contains(.right) { selected = min(7,selected+1) }
        if i.pressed.contains(.up) { reshape(selected,y[selected]-10) }
        if i.pressed.contains(.down) { reshape(selected,y[selected]+10) }
        if i.pressed.contains(.action) || picked19(i,40,410,162,55) { testRide(false) }
        else if picked19(i,463,410,53,55) { price = max(2,price-1) }
        else if picked19(i,570,410,53,55) { price = min(12,price+1) }
        else if i.pressed.contains(.alt) || picked19(i,675,410,241,55) { open() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xeadbbf); c.rect(0,0,960,76,0x383449)
        label19(c,"STARLIGHT  /  过山车大亨",30,18,26)
        label19(c,"营业日 \(day)/6     净收 ¥\(revenue)/\(goal)",585,23,18)
        c.rect(0,76,960,308,0xc8dfdf); c.circle(809,131,33,0xffe6bb)
        for i in 0..<23 {
            let x = Double(i)*45, h = Double((17+i*23)%50)
            c.rect(x,320-h,43,65+h,0x9eb8b7)
            for j in 0..<2 { c.rect(x+5+Double(j)*13,329-h,8,5,0xc9d5bd) }
        }
        for i in 0..<9 {
            c.line(x[i],y[i],x[i],376,5,0xa07769)
            if i > 0 {
                c.line(x[i-1],371,x[i],y[i]+9,2,0xb79b84)
                c.line(x[i-1],y[i-1]+9,x[i],371,2,0xb79b84)
                c.line(x[i-1],y[i-1]+7,x[i],y[i]+7,4,0x76545c)
                c.line(x[i-1],y[i-1],x[i],y[i],6,0xc45e58)
            }
            c.circle(x[i],y[i],i == selected ? 8 : 5,i == selected ? 0xffd465 : 0x364753)
            if i > 0 && i < 8 { label19(c,"\(i+1)",x[i]-5,y[i]+15,13,0x493d47) }
        }
        let cx = x[segment] + 107*progress, cy = y[segment] + (y[segment+1]-y[segment])*progress
        c.line(cx-10,cy-9-tilt*8,cx+10,cy-9+tilt*8,12,0x3e7c8c)
        c.circle(cx-7,cy-3-tilt*6,3,0x393446); c.circle(cx+7,cy-3+tilt*6,3,0x393446)
        if mode == 2 { c.circle(cx,cy-17,5,0xffd298) }
        label19(c,message,42,85,17,0x35525a)
        c.rect(0,380,960,6,0x637f71)
        box19(c,40,410,162,55,0x4e6371,0x97a39a); label19(c,mode == 1 ? "试车中…" : "无人试车",67,426,18)
        label19(c,"车速 \(Int(speed))     票价",247,427,17,0x574c4c)
        for (j,s) in ["−","+"].enumerated() {
            let px = [463.0,570.0][j]; box19(c,px,410,53,55,0x726571,0x988993); label19(c,s,px+17,423,22)
        }
        label19(c,"¥\(price)",527,428,18,0x574c4c)
        box19(c,675,410,241,55,valid ? 0x4e7f6c : 0x797b79,0x8c9689); label19(c,"开园售票  ·  发车",703,427,19)
        label19(c,"左右选节点，上下改高度   ·   连续急弯会超载，高坡可能失速   ·   客流随刺激度与票价变化",41,497,15,0x5d5759)
        result19(c,outcome)
    }
}
