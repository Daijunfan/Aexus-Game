import Foundation
import OldGamesArcadeCore

enum DropShelf {
    static let games: [Cartridge] = [
        Cartridge("pack15-09", "宝石方块", "Columns", "消除连线", "左右移列，空格或上键轮换宝石，下键加速，副键直落。横竖斜连三，达到采集目标。", make: { DropColumns($0) }, demo: { t in
            let b: Button? = [6: .left, 13: .left, 21: .action, 29: .alt, 48: .right, 55: .action, 73: .alt][t]
            return InputFrame(pressed: b.map { [$0] } ?? [])
        }),
        Cartridge("pack15-10", "马力欧医生", "Dr. Mario", "消除连线", "左右移动胶囊，空格或上键旋转，下键加速，副键直落。横竖连四同色，清除所有病毒。", make: { DropClinic($0) }, demo: { t in
            let b: Button? = [4: .left, 10: .left, 17: .left, 24: .action, 30: .alt, 54: .right, 61: .action, 76: .alt][t]
            return InputFrame(pressed: b.map { [$0] } ?? [])
        }),
        Cartridge("pack15-11", "面板方块", "Panel de Pon", "消除连线", "方向键选一对面板，空格横换，也可直接点格。横竖三连消除，副键催升，别让面板顶出场外。", make: { DropPanels($0) }, demo: { t in
            if t == 8 { return InputFrame(pressed: [.click], x: 457, y: 422) }
            let b: Button? = [46: .right, 61: .down, 74: .action, 98: .alt][t]
            return InputFrame(pressed: b.map { [$0] } ?? [])
        }),
        Cartridge("pack15-12", "吞食方块", "Magical Drop", "消除连线", "左右移动小丑，下键或空格吸取列底同色球，上键或副键抛出手中的球。竖连三引爆同色邻球。", make: { DropCarnival($0) }, demo: { t in
            let b: Button? = [6: .action, 20: .left, 32: .up, 55: .right, 66: .right, 78: .action, 93: .left, 103: .up][t]
            return InputFrame(pressed: b.map { [$0] } ?? [])
        })
    ]
}

struct DropRandom {
    var seed: UInt64
    mutating func color(_ count: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return 1 + Int((seed >> 32) % UInt64(count))
    }
}

struct DropControls {
    var ages: [Button: Int] = [:]
    mutating func tick(_ input: InputFrame) {
        for b in [Button.left, .right, .up, .down] {
            ages[b] = input.held.contains(b) ? (ages[b, default: 0] % 12000) + 1 : 0
        }
    }
    func tap(_ b: Button, _ input: InputFrame) -> Bool {
        let age = ages[b, default: 0]
        return input.pressed.contains(b) || age == 1 || (age >= 20 && (age - 20) % 8 == 0)
    }
}

enum DropArt {
    static let ink: UInt32 = 0x151a2e
    static let paper: UInt32 = 0xf9f2d8
    static let colors: [UInt32] = [0x203246, 0xf45b65, 0x499ef5, 0xf7c84a, 0x4fd6a0, 0xc887f5, 0xff9354]
    static func pigment(_ n: Int) -> UInt32 { colors[min(max(0, n), colors.count-1)] }
    static func polygon(_ c: Canvas, _ points: [(Double,Double)], _ color: UInt32, _ alpha: Double = 1) {
        guard let a = points.first else { return }
        let ctx = c.context
        ctx.beginPath()
        ctx.move(to: CGPoint(x: a.0,y: a.1))
        for p in points.dropFirst() { ctx.addLine(to: CGPoint(x: p.0,y: p.1)) }
        ctx.closePath()
        ctx.setFillColor(c.color(color,alpha))
        ctx.fillPath()
    }
    static func veil(_ c: Canvas, _ outcome: Outcome, _ won: String, _ lost: String) {
        guard outcome != .playing else { return }
        c.rect(252,215,456,91,0x0c1320,0.94)
        c.rect(252,215,456,3,outcome == .won ? 0x64e7a5 : 0xff715e)
        c.text(outcome == .won ? won : lost,290,227,25,paper)
        c.text("按重开键再挑战",290,268,15,0xb7ccd2)
    }
    static func value(_ c: Canvas, _ label: String, _ value: String, _ x: Double, _ y: Double, _ accent: UInt32) {
        c.text(label,x,y,14,accent)
        c.text(value,x,y+19,28,paper)
    }
}

// Returns original indices for all straight runs, including intersecting runs.
func dropMatches(_ a: [Int], _ w: Int, _ h: Int, _ minimum: Int, diagonals: Bool = false) -> Set<Int> {
    let directions = diagonals ? [(1,0),(0,1),(1,1),(-1,1)] : [(1,0),(0,1)]
    var hits = Set<Int>()
    for y in 0..<h {
        for x in 0..<w where a[y*w+x] != 0 {
            let n = a[y*w+x]
            for (dx,dy) in directions {
                let px = x-dx, py = y-dy
                if (0..<w).contains(px), (0..<h).contains(py), a[py*w+px] == n { continue }
                var length = 1
                while (0..<w).contains(x+length*dx), (0..<h).contains(y+length*dy), a[(y+length*dy)*w+x+length*dx] == n {
                    length += 1
                }
                if length >= minimum {
                    for j in 0..<length { hits.insert((y+j*dy)*w+x+j*dx) }
                }
            }
        }
    }
    return hits
}

func dropGravity(_ a: inout [Int], _ w: Int, _ h: Int) {
    for x in 0..<w {
        var dst = h-1
        for y in (0..<h).reversed() where a[y*w+x] != 0 {
            if dst != y { a[dst*w+x] = a[y*w+x]; a[y*w+x] = 0 }
            dst -= 1
        }
    }
}

func dropCell(_ value: Double, start: Double, size: Double, count: Int) -> Int? {
    guard value >= start, value < start+size*Double(count) else { return nil }
    return Int((value-start)/size)
}
