import Foundation
import OldGamesArcadeCore

enum TilesShelf {
    static let games: [Cartridge] = [
        Cartridge("pack15-05", "上海麻将", "Mahjong Solitaire", "消除连线", "点选两张相同且左右一侧畅通、上方无牌的牌。方向键切换，空格选牌，副键提示。", make: { ShanghaiTable($0) }, demo: { t in
            if t == 8 { return InputFrame(pressed: [.click], x: 96, y: 154) }
            if t == 43 { return InputFrame(pressed: [.click], x: 565, y: 154) }
            return InputFrame()
        }),
        Cartridge("pack15-06", "同色消除", "SameGame", "消除连线", "点击相连的同色方块，或用方向键和空格消除。方块下落，空列向左收拢。", make: { QuarryGame($0) }, demo: { t in
            if t == 14 { return InputFrame(pressed: [.click], x: 94, y: 442) }
            return InputFrame()
        }),
        Cartridge("pack15-07", "彩球五子连珠", "Color Lines", "消除连线", "选中彩球，再选可沿空格抵达的位置。横竖斜五连消除，无消除则长出三球。", make: { LinesGarden($0) }, demo: { t in
            if t == 8 { return InputFrame(pressed: [.click], x: 390, y: 286) }
            if t == 49 { return InputFrame(pressed: [.click], x: 390, y: 238) }
            return InputFrame()
        }),
        Cartridge("pack15-08", "噗哟噗哟", "Puyo Puyo", "消除连线", "左右移动，下加速，上/主键旋转，副键硬降。四珠相邻消除，连锁能粉碎邻接的灰石。", make: { PuyoWell($0) }, demo: { t in
            if t == 7 { return InputFrame(pressed: [.left]) }
            if t == 18 { return InputFrame(pressed: [.action]) }
            if t == 39 || t == 97 { return InputFrame(pressed: [.alt]) }
            return InputFrame()
        })
    ]
}

struct TilesDice {
    var state: UInt64
    init(_ seed: Int) { state = UInt64(seed) &+ 7 }
    mutating func next(_ upper: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 32) % UInt64(max(1, upper)))
    }
}

let tilesColors: [UInt32] = [0, 0xff657c, 0x43cddc, 0xf5c754, 0x90d077, 0xc090f0, 0xff904f, 0x859fff]
func tileInk(_ id: Int) -> UInt32 { tilesColors.indices.contains(id) ? tilesColors[id] : 0xc2bdbe }

func tileCell(_ input: InputFrame, _ ox: Double, _ oy: Double, _ size: Double, _ w: Int, _ h: Int) -> Int? {
    let x = (input.x - ox) / size, y = (input.y - oy) / size
    guard x >= 0, y >= 0, x < Double(w), y < Double(h) else { return nil }
    return Int(y) * w + Int(x)
}
func tileNudge(_ input: InputFrame, _ i: Int, _ w: Int, _ h: Int) -> Int {
    let x = i % w, y = i / w
    if input.pressed.contains(.left) { return y * w + max(0, x-1) }
    if input.pressed.contains(.right) { return y * w + min(w-1, x+1) }
    if input.pressed.contains(.up) { return max(0, y-1) * w + x }
    if input.pressed.contains(.down) { return min(h-1, y+1) * w + x }
    return i
}
func tileNeighbors(_ i: Int, _ w: Int, _ h: Int) -> [Int] {
    var n: [Int] = []
    if i % w > 0 { n.append(i-1) }
    if i % w < w-1 { n.append(i+1) }
    if i >= w { n.append(i-w) }
    if i < (h-1)*w { n.append(i+w) }
    return n
}
func tileFlood(_ from: Int, _ board: [Int], _ w: Int, _ h: Int) -> Set<Int> {
    guard board.indices.contains(from) else { return [] }
    let value = board[from]
    var reached: Set<Int> = [from], queue = [from], k = 0
    while k < queue.count {
        let i = queue[k]
        k += 1
        for j in tileNeighbors(i,w,h) where board[j] == value && reached.insert(j).inserted { queue.append(j) }
    }
    return reached
}
func tilesFrame(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ tint: UInt32) {
    c.line(x,y,x+w,y,2,tint); c.line(x+w,y,x+w,y+h,2,tint)
    c.line(x+w,y+h,x,y+h,2,tint); c.line(x,y+h,x,y,2,tint)
}
func tilesResult(_ c: Canvas, _ outcome: Outcome) {
    guard outcome != .playing else { return }
    c.rect(0,214,960,98,0x151920,0.95)
    c.text(outcome == .won ? "挑战完成   /   CLEAR" : "本局结束   /   FINISH", 310,232,30,0xffe6ad)
    c.text("从游戏菜单重开或选择下一关", 369,277,16,0xffffff)
}
