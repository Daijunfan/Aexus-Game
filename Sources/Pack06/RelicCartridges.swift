import Foundation
import CoreGraphics
import OldGamesArcadeCore

struct RPoint {
    let x: Double
    let y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ p: RPoint) -> Double { hypot(p.x-x, p.y-y) }
}

struct RRoute {
    let nodes: [RPoint]
    let length: Double
    init(_ nodes: [RPoint]) {
        self.nodes = nodes
        length = zip(nodes, nodes.dropFirst()).reduce(0.0) { $0 + $1.0.distance($1.1) }
    }
    func at(_ distance: Double) -> RPoint {
        var remaining = max(0, distance)
        for (a,b) in zip(nodes,nodes.dropFirst()) {
            let length = a.distance(b)
            if remaining <= length && length > 0 {
                return RPoint(a.x+(b.x-a.x)*remaining/length, a.y+(b.y-a.y)*remaining/length)
            }
            remaining -= length
        }
        return nodes.last ?? RPoint(0,0)
    }
    func stroke(_ c: Canvas, _ width: Double, _ color: UInt32) {
        for (a,b) in zip(nodes,nodes.dropFirst()) { c.line(a.x,a.y,b.x,b.y,width,color) }
    }
}

extension Canvas {
    func relicPolygon(_ p: [RPoint], _ rgb: UInt32, _ alpha: Double = 1) {
        guard let first = p.first else { return }
        context.setFillColor(color(rgb,alpha))
        context.beginPath()
        context.move(to: CGPoint(x:first.x,y:first.y))
        for v in p.dropFirst() { context.addLine(to: CGPoint(x:v.x,y:v.y)) }
        context.closePath(); context.fillPath()
    }
    func relicGem(_ x: Double, _ y: Double, _ size: Double, _ rgb: UInt32) {
        let top = RPoint(x,y-size), bottom = RPoint(x,y+size)
        let left = RPoint(x-size*0.72,y-size*0.23), right = RPoint(x+size*0.72,y-size*0.23)
        let mid = RPoint(x-size*0.13,y-size*0.21)
        relicPolygon([left,top,right,bottom],rgb)
        relicPolygon([left,top,mid],0xffffff,0.65)
        relicPolygon([mid,right,bottom],0x08182f,0.36)
        line(left.x,left.y,mid.x,mid.y,1,0xffffff,0.64)
    }
}

class RelicSounds: ArcadeAudioSource {
    private var pending: [ArcadeTone] = []
    func sound(_ hz: Double, _ seconds: Double, _ volume: Double, _ voice: Int) {
        if pending.count < 12 { pending.append(ArcadeTone(hz,seconds,volume,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let result = pending
        pending.removeAll(keepingCapacity:true)
        return result
    }
}

private final class RelicSession: ArcadeGame, ArcadeAudioSource {
    let factory: (Int) -> any ArcadeGame
    var level: Int
    var scene: any ArcadeGame
    private var cursor = RPoint(480,270)
    private var keyboardCursor = false
    init(_ level: Int, _ factory: @escaping (Int) -> any ArcadeGame) {
        self.level = min(3,max(1,level))
        self.factory = factory
        scene = factory(self.level)
    }
    func drainAudioEvents() -> [ArcadeTone] { (scene as? any ArcadeAudioSource)?.drainAudioEvents() ?? [] }
    var score: Int { scene.score }
    var outcome: Outcome { scene.outcome }
    var stateKey: String { "\(level)/\(scene.stateKey)" }
    func step(_ input: InputFrame) {
        if outcome == .playing {
            var frame = input
            let keys = input.held.union(input.pressed)
            let dx = (keys.contains(.right) ? 1.0 : 0.0) - (keys.contains(.left) ? 1.0 : 0.0)
            let dy = (keys.contains(.down) ? 1.0 : 0.0) - (keys.contains(.up) ? 1.0 : 0.0)
            if dx != 0 || dy != 0 {
                keyboardCursor = true
                let speed = (dx != 0 && dy != 0) ? 2.0 : 2.8
                cursor = RPoint(min(951,max(9,cursor.x+dx*speed)),min(530,max(9,cursor.y+dy*speed)))
            }
            if keys.contains(.click) || keys.contains(.secondary) { keyboardCursor = false }
            if keyboardCursor {
                frame.x = cursor.x; frame.y = cursor.y
                if input.pressed.contains(.action) && !keys.contains(.alt) {
                    frame.pressed.remove(.action)
                    frame.pressed.insert(.click)
                }
            }
            scene.step(frame)
            return
        }
        if input.pressed.contains(.action) || input.pressed.contains(.click) {
            if outcome == .won { level = level % 3 + 1 }
            scene = factory(level)
        }
    }
    func draw(_ c: Canvas) {
        scene.draw(c)
        if keyboardCursor && outcome == .playing {
            let help: String
            switch scene {
            case is RelicDeskGame:
                help = "方向键移指针   主键建塔   副键换型   按住副键再按主键拆塔"
            case is RelicCoreGame:
                help = "方向键移指针   主键建造或升级   副键换型   副键＋主键轨道炮"
            case is RelicCurseGame:
                help = "方向键移指针   主键建造或升级   按住副键再按主键降陨石"
            default:
                help = "方向键移指针   主键制晶、嵌入或取回   两颗同阶晶石可融合"
            }
            c.rect(209,75,585,27,0x16222d,0.92)
            c.text(help,220,79,14,0xf3ebd5)
            let x = cursor.x, y = cursor.y
            c.relicPolygon([RPoint(x,y),RPoint(x+3,y+17),RPoint(x+7,y+11),RPoint(x+14,y+10)],0x111622)
            c.relicPolygon([RPoint(x+2,y+3),RPoint(x+4,y+13),RPoint(x+7,y+9),RPoint(x+11,y+9)],0xfff5bf)
        }
        if outcome != .playing {
            c.rect(277,212,406,112,0x091425,0.96)
            c.text(outcome == .won ? "防守成功" : "防线失守",406,227,32,0xffffff)
            c.text(outcome == .won ? "可选择下一关继续守卫" : "重新开始即可再次布防",381,278,18,0xd6deea)
        }
    }
}

enum RelicCartridges {
    static let all: [Cartridge] = [
        Cartridge("pack06-05","宝石争霸","GemCraft","塔防","点左侧符文台制造宝石，再点石座嵌入。点已有宝石取出；同阶合成，异阶互换。三种晶石带燃烧、减速或连锁。方向键移指针，主键点选。",
                  make: { RelicSession($0,RelicGemGame.init) },
                  demo: { t in
                      switch t {
                      case 3: return InputFrame(pressed:[.click],x:85,y:164)
                      case 19: return InputFrame(pressed:[.click],x:268,y:247)
                      case 42: return InputFrame(pressed:[.click],x:85,y:231)
                      case 65: return InputFrame(pressed:[.click],x:268,y:247)
                      default: return InputFrame()
                      }
                  }),
        Cartridge("pack06-06","桌面塔防","Desktop Tower Defense","塔防","点击方格绘制炮塔迷宫；副键切换机枪或冰塔，右键拆塔。留出通路；每波调整折返路线。方向键移指针，主键建造，副键加主键拆塔。",
                  make: { RelicSession($0,RelicDeskGame.init) },
                  demo: { t in
                      switch t {
                      case 3: return InputFrame(pressed:[.click],x:314,y:258)
                      case 23: return InputFrame(pressed:[.click],x:314,y:224)
                      case 43: return InputFrame(pressed:[.alt])
                      case 67: return InputFrame(pressed:[.click],x:348,y:292)
                      default: return InputFrame()
                      }
                  }),
        Cartridge("pack06-07","防御阵型","Defense Grid","塔防","点六角基座建机炮，再点升级。副键切换枪炮或脉冲塔，主键释放轨道炮。优先消灭带核返程的机械兵。方向键移指针，主键建造，副键加主键发炮。",
                  make: { RelicSession($0,RelicCoreGame.init) },
                  demo: { t in
                      switch t {
                      case 5: return InputFrame(pressed:[.click],x:248,y:278)
                      case 38: return InputFrame(pressed:[.alt])
                      case 65: return InputFrame(pressed:[.click],x:456,y:236)
                      default: return InputFrame()
                      }
                  }),
        Cartridge("pack06-08","诅咒的宝藏","Cursed Treasure","塔防","点森林、冻土或高地修建兽巢、墓穴或神庙，再点升级。主键耗魔在指针处降下陨石。阻止敌军带宝石离境。方向键移指针，主键建造，副键加主键施法。",
                  make: { RelicSession($0,RelicCurseGame.init) },
                  demo: { t in
                      switch t {
                      case 4: return InputFrame(pressed:[.click],x:190,y:219)
                      case 24: return InputFrame(pressed:[.click],x:374,y:311)
                      case 57: return InputFrame(pressed:[.action],x:109,y:288)
                      default: return InputFrame()
                      }
                  })
    ]
}
