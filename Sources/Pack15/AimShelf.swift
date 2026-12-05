import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum AimShelf {
    static let games: [Cartridge] = [
        Cartridge("pack15-01", "祖玛", "Zuma", "消除连线", "瞄准并点击射珠；方向键转动，空格发射，副键换珠。消灭进入石门前的整条珠链。",
                  make: { AimZuma($0) }, demo: { t in InputFrame(pressed: [4, 55, 107].contains(t) ? [.click] : [], x: 232, y: 135) }),
        Cartridge("pack15-02", "泡泡龙", "Puzzle Bobble", "消除连线", "鼠标点击或方向键瞄准、空格射击，可借墙反弹。凑三泡，打掉所有浮岛。",
                  make: { AimBubble($0) }, demo: { t in InputFrame(pressed: [2, 75].contains(t) ? [.click] : [], x: 354, y: 139) }),
        Cartridge("pack15-03", "宝石迷阵", "Bejeweled", "消除连线", "点选相邻宝石交换，或用方向键和空格选择；预算耗尽前达成目标。四连造爆石。",
                  make: { AimGems($0) }, demo: { t in InputFrame(pressed: [4, 20].contains(t) ? [.click] : [], x: 290.0 + (t < 12 ? 48 : 96), y: 108) }),
        Cartridge("pack15-04", "连连看", "Shisen-Sho", "消除连线", "点击同样花牌；路径最多转两弯，可以绕场外。方向键与空格亦可操作。副键提示。",
                  make: { AimShisen($0) }, demo: { t in InputFrame(pressed: [4, 27].contains(t) ? [.click] : [], x: t < 20 ? 187 : 243, y: 152) })
    ]
}

struct AimRandom {
    var seed: UInt64
    mutating func pick(_ limit: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Int((seed >> 32) % UInt64(max(1, limit)))
    }
}

enum AimArt {
    static let colors: [UInt32] = [0xe65353, 0x30b6d2, 0xefbb49, 0x64bf62, 0xb57ade, 0xf48549]
    static let ink: UInt32 = 0x19282d
    static func color(_ k: Int) -> UInt32 { colors[max(0,k) % colors.count] }
    static func ball(_ c: Canvas, _ x: Double, _ y: Double, _ r: Double, _ k: Int) {
        c.circle(x, y+2, r+1, ink)
        c.circle(x, y, r, color(k))
        c.circle(x-r*0.30,y-r*0.38,r*0.21,0xffffff,0.76)
        let d = r*0.26
        switch k % 5 {
        case 0: c.circle(x,y+1,d,ink,0.55)
        case 1: c.line(x-d,y+d,x+d,y-d,2,ink,0.6)
        case 2: c.line(x-d,y,x+d,y,2,ink,0.6)
        case 3: c.line(x,y-d,x-d,y+d,2,ink,0.6); c.line(x,y-d,x+d,y+d,2,ink,0.6)
        default: c.circle(x-d,y,d/2,ink,0.7); c.circle(x+d,y,d/2,ink,0.7)
        }
    }
    static func polygon(_ c: Canvas, _ points: [CGPoint], _ rgb: UInt32, _ alpha: Double = 1) {
        guard let first = points.first else { return }
        let g = c.context
        g.beginPath(); g.move(to: first)
        for p in points.dropFirst() { g.addLine(to: p) }
        g.closePath(); g.setFillColor(c.color(rgb,alpha)); g.fillPath()
    }
    static func endPanel(_ c: Canvas,_ outcome: Outcome) {
        guard outcome != .playing else { return }
        c.rect(307,228,346,82,ink,0.96)
        c.text(outcome == .won ? "挑战完成" : "本局结束", 425,239,23,0xffe5ad)
        c.text("按动作键或点击，再来一局",388,277,15,0xf5f1e2)
    }
    static func direction(_ frame: InputFrame) -> (Int, Int) {
        let b = frame.pressed
        return ((b.contains(.right) ? 1 : 0) - (b.contains(.left) ? 1 : 0),
                (b.contains(.down) ? 1 : 0) - (b.contains(.up) ? 1 : 0))
    }
}
