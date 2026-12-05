import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum BastionCartridges {
    static let all: [Cartridge] = [
        Cartridge("pack06-09","像素垃圾怪兽","PixelJunk Monsters","塔防","方向键移动，站在树旁按主键造塔，留在塔旁按住主键跳舞升级。点击地面走向目标，点树抵达后造塔。守住村里的孩子。", make: { ForestDance($0) }, demo: { t in
            InputFrame(held: [.action], pressed: t == 1 ? [.action] : [])
        }),
        Cartridge("pack06-10","别碰我的城堡","Defend Your Castle","塔防","抓住攻城者拖向空中再放手，或把他们拖进蓝色教堂招为弓手。方向键与主键也能移动手掌、抓放俘虏。", make: { CastleToss($0) }, demo: { t in
            let y = max(118, 395 - Double(max(0, t - 5)) * 7)
            return InputFrame(held: (4...43).contains(t) ? [.click] : [], pressed: t == 4 ? [.click] : [], x: 134, y: y)
        }),
        Cartridge("pack06-11","风暴之屋","Storm the House","塔防","瞄准敌人点击或按住主键射击，副键换弹，方向键调准星。用战利品点击枪手或加固按钮。守过整次袭击。", make: { HouseStorm($0) }, demo: { t in
            InputFrame(held: [.click], x: 143 + Double(t) * 0.48, y: 326)
        }),
        Cartridge("pack06-12","最后庇护所","The Last Shelter","塔防","点击能源地块建造当前炮型，点击受损炮台维修。副键切换机炮和迫击炮，方向键选节点，主键施工。保住反应堆。", make: { ShelterGrid($0) }, demo: { t in
            InputFrame(pressed: t == 1 || t == 33 ? [.click] : t == 30 ? [.alt] : [], x: t < 30 ? 263 : 487, y: t < 30 ? 248 : 338)
        })
    ]
}

struct BPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ b: BPoint) -> Double { hypot(b.x - x, b.y - y) }
    mutating func approach(_ target: BPoint, speed: Double) {
        let d = distance(target)
        guard d > 0.01 else { return }
        let scale = min(speed / d, 1)
        x += (target.x - x) * scale
        y += (target.y - y) * scale
    }
    mutating func move(_ keys: Set<Button>, speed: Double) {
        let dx = (keys.contains(.right) ? 1.0 : 0) - (keys.contains(.left) ? 1.0 : 0)
        let dy = (keys.contains(.down) ? 1.0 : 0) - (keys.contains(.up) ? 1.0 : 0)
        let k = speed / max(1, hypot(dx, dy))
        x = max(12, min(948, x + dx * k))
        y = max(79, min(468, y + dy * k))
    }
}
func bPointer(_ f: InputFrame) -> BPoint {
    BPoint(f.x.isFinite ? max(0, min(960, f.x)) : 480, f.y.isFinite ? max(0, min(540, f.y)) : 270)
}
func bPoly(_ c: Canvas, _ pts: [BPoint], _ color: UInt32) {
    guard let first = pts.first else { return }
    c.context.beginPath()
    c.context.move(to: CGPoint(x: first.x, y: first.y))
    for p in pts.dropFirst() { c.context.addLine(to: CGPoint(x: p.x, y: p.y)) }
    c.context.closePath()
    c.context.setFillColor(c.color(color))
    c.context.fillPath()
}
func bBar(_ c: Canvas, _ p: BPoint, _ width: Double, _ value: Double, _ tint: UInt32) {
    c.rect(p.x, p.y, width, 5, 0x13242b)
    c.rect(p.x, p.y, width * max(0, min(1, value)), 5, tint)
}
func bTop(_ c: Canvas, _ name: String, _ sub: String, _ info: String, _ tint: UInt32) {
    c.rect(0,0,960,67,0x142124)
    c.rect(22,16,4,37,tint)
    c.text(name,37,9,23,0xfff4d8)
    c.text(sub,38,40,13,tint)
    c.text(info,530,20,17,0xffeedb)
}
func bFooter(_ c: Canvas, _ hint: String, _ tint: UInt32) {
    c.rect(0,480,960,60,0x101c20)
    c.rect(24,500,6,12,tint)
    c.text(hint,42,494,17,0xf2ebd8)
}
func bResult(_ c: Canvas, _ o: Outcome, _ score: Int) {
    guard o != .playing else { return }
    c.rect(278,184,404,154,0x111e23,0.96)
    c.rect(302,207,44,5,o == .won ? 0x8ce0a4 : 0xf98762)
    c.text(o == .won ? "防线守住了" : "防线失守",302,226,32,0xffebcf)
    c.text("得分 \(score)     ·     可重新开始本关",304,290,18,0xccdcd2)
}

final class BastionChips {
    private var tones: [ArcadeTone] = []
    func cue(_ hz: Double, _ seconds: Double, _ volume: Double, _ voice: Int) {
        guard tones.count < 12 else { return }
        tones.append(ArcadeTone(hz,seconds,volume,voice))
    }
    func drain() -> [ArcadeTone] {
        let result = tones
        tones.removeAll(keepingCapacity: true)
        return result
    }
}

protocol BastionSound: ArcadeAudioSource {
    var chips: BastionChips { get }
}
extension BastionSound {
    func drainAudioEvents() -> [ArcadeTone] { chips.drain() }
}
