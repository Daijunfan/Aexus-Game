import Foundation
import OldGamesArcadeCore

enum GardenCartridges {
    static let all: [Cartridge] = [
        Cartridge("pack06-01", "植物大战僵尸", "Plants vs. Zombies", "塔防",
                  "点种子袋再点草地种植，点太阳补给。方向键选格，副动作换种，主动作收太阳或种植。保护五条草坪。", make: { LawnSiege($0) }, demo: { t in
            switch t {
            case 1: return InputFrame(pressed: [.click], x: 355, y: 87)
            case 9: return InputFrame(pressed: [.click], x: 185, y: 312)
            case 21: return InputFrame(pressed: [.click], x: 907, y: 84)
            default: return InputFrame()
            }
        }),
        Cartridge("pack06-02", "保卫萝卜", "Carrot Fantasy", "塔防",
                  "点空置花垫造塔，点塔升级，点障碍或怪物集火。方向键选花垫，主动作建设，副动作循环标记障碍。", make: { CarrotGarden($0) }, demo: { t in
            switch t {
            case 2: return InputFrame(pressed: [.click], x: 215, y: 195)
            case 13: return InputFrame(pressed: [.click], x: 292, y: 211)
            default: return InputFrame()
            }
        }),
        Cartridge("pack06-03", "皇家守卫军", "Kingdom Rush", "塔防",
                  "点塔位建造或强化，副动作或底部按钮切换弓塔、法塔、兵营。次键点道路派援军。方向选位，主动作建设。", make: { RoyalMarch($0) }, demo: { t in
            switch t {
            case 1, 5: return InputFrame(pressed: [.alt])
            case 12: return InputFrame(pressed: [.action])
            case 38: return InputFrame(pressed: [.secondary], x: 184, y: 219)
            default: return InputFrame()
            }
        }),
        Cartridge("pack06-04", "气球塔防", "Bloons Tower Defense", "塔防",
                  "点路旁草地部署当前猴塔，点已有塔升级。副动作切换飞镖、炸弹、冰冻，方向移动，主动作部署。", make: { BalloonMeadow($0) }, demo: { t in
            switch t {
            case 1: return InputFrame(pressed: [.click], x: 210, y: 239)
            case 14: return InputFrame(pressed: [.alt])
            case 34: return InputFrame(pressed: [.click], x: 482, y: 225)
            default: return InputFrame()
            }
        })
    ]
}

struct GardenPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ p: Self) -> Double { hypot(x - p.x, y - p.y) }
}

struct GardenTrail {
    let nodes: [GardenPoint]
    let length: Double
    init(_ nodes: [GardenPoint]) {
        self.nodes = nodes
        self.length = zip(nodes, nodes.dropFirst()).reduce(0.0) { $0 + $1.0.distance($1.1) }
    }
    func point(_ position: Double) -> GardenPoint {
        var remaining = max(0, position)
        for (a, b) in zip(nodes, nodes.dropFirst()) {
            let d = a.distance(b)
            if remaining <= d && d > 0 {
                return GardenPoint(a.x + (b.x - a.x) * remaining / d, a.y + (b.y - a.y) * remaining / d)
            }
            remaining -= d
        }
        return nodes.last ?? GardenPoint(0, 0)
    }
    func closestProgress(_ p: GardenPoint) -> Double {
        var best = Double.infinity
        var result = 0.0
        var offset = 0.0
        for (a, b) in zip(nodes, nodes.dropFirst()) {
            let dx = b.x - a.x, dy = b.y - a.y
            let sq = max(0.001, dx * dx + dy * dy)
            let t = min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / sq))
            let distance = GardenPoint(a.x + t * dx, a.y + t * dy).distance(p)
            if distance < best { best = distance; result = offset + sqrt(sq) * t }
            offset += sqrt(sq)
        }
        return result
    }
    func paint(_ c: Canvas, _ width: Double, _ edge: UInt32, _ center: UInt32) {
        for (a,b) in zip(nodes,nodes.dropFirst()) { c.line(a.x,a.y,b.x,b.y,width+8,edge) }
        for (a,b) in zip(nodes,nodes.dropFirst()) { c.line(a.x,a.y,b.x,b.y,width,center) }
    }
}

func gardenHUD(_ c: Canvas, _ title: String, _ status: String, _ accent: UInt32) {
    c.rect(0, 0, 960, 57, 0x19252c)
    c.rect(0, 54, 960, 3, accent)
    c.text(title, 25, 10, 25, 0xffefd0)
    c.text(status, 408, 17, 17, 0xffe7ae)
}

func gardenBanner(_ c: Canvas, _ outcome: Outcome, _ victory: String, _ defeat: String) {
    guard outcome != .playing else { return }
    c.rect(280, 204, 400, 112, 0x122128, 0.94)
    c.rect(280, 204, 400, 5, outcome == .won ? 0xa9e77c : 0xed8764)
    c.text(outcome == .won ? victory : defeat, 315, 226, 28, 0xfff2ce)
    c.text("从游戏菜单重新挑战", 315, 274, 16, 0xc7d3c4)
}

struct GardenNotes {
    private var events: [ArcadeTone] = []
    mutating func add(_ frequency: Double, _ duration: Double, _ voice: Int) {
        if events.count < 12 { events.append(ArcadeTone(frequency,duration,0.15,voice)) }
    }
    mutating func drain() -> [ArcadeTone] {
        let result = events
        events.removeAll(keepingCapacity:true)
        return result
    }
}
