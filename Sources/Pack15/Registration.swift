import OldGamesArcadeCore

private final class ReplayableCartridge: ArcadeGame {
    private let cartridge: Cartridge
    private let level: Int
    private var game: any ArcadeGame

    init(_ cartridge: Cartridge, _ level: Int) {
        self.cartridge = cartridge
        self.level = level
        self.game = cartridge.make(level)
    }
    var outcome: Outcome { game.outcome }
    var score: Int { game.score }
    var stateKey: String { game.stateKey }
    func draw(_ c: Canvas) { game.draw(c) }
    func step(_ f: InputFrame) {
        if game.outcome != .playing && !f.pressed.isDisjoint(with: [.action,.click]) {
            game = cartridge.make(level)
        } else {
            game.step(f)
        }
    }
}

private enum LastShelf {
    static let games: [Cartridge] = [
        Cartridge("pack15-13","宝石拼字","Bookworm","消除连线",
                  "点击相邻字母拼英文单词，再点末字或右键提交。方向键与动作键也能拼字。副键撤选，空选时洗牌。避免火焰烧到底层。",
                  make: { LibraryWorm($0) }, demo: { t in
            let points = [(5,114,204),(19,172,231),(34,230,204),(48,288,231),(63,288,231)]
            guard let p = points.first(where: { $0.0 == t }) else { return InputFrame() }
            return InputFrame(pressed:[.click],x:Double(p.1),y:Double(p.2))
        }),
        Cartridge("pack15-14","音光方块","Lumines","消除连线",
                  "左右移动，动作键旋转，下键加速，副键或点击场内直落。拼出同色二乘二方阵，扫描线掠过后结算。连续扫描消除可翻倍得分。",
                  make: { WaveSquares($0) }, demo: { t in
            let actions: [Int: Button] = [3:.left,10:.left,18:.action,23:.alt,49:.right,63:.right,76:.action,92:.alt]
            return InputFrame(pressed:actions[t].map { [$0] } ?? [])
        }),
        Cartridge("pack15-15","串珠接龙","Chain Factor","消除连线",
                  "左右选列，动作键或点击投珠。横向或纵向连续段的长度等于珠上数字时消除，邻近爆破击碎外壳。留意底部加压。",
                  make: { FactorDiscs($0) }, demo: { t in
            let actions: [Int: Button] = [5:.action,37:.left,44:.left,51:.action,86:.right,93:.action]
            return InputFrame(pressed:actions[t].map { [$0] } ?? [])
        })
    ]
}

public enum Pack15Games {
    public static let all: [Cartridge] = (AimShelf.games + TilesShelf.games + DropShelf.games + LastShelf.games).map { entry in
        Cartridge(entry.id, entry.title, entry.english, entry.category, entry.instructions,
                  make: { ReplayableCartridge(entry,$0) }, demo: entry.demo)
    }
}
