import Foundation

public enum PvZ2Constants {
    public static let appTitle = "Plants vs. Zombies 2"
    public static let appSubtitle = "It's About Time — Native macOS HD Edition"
    public static let bundleIdentifier = "com.oldgames.pvz2"
    public static let versionString = "2.0.0"
    public static let logicalWidth: Double = 1440.0
    public static let logicalHeight: Double = 900.0
    public static let gridCols: Int = 9
    public static let gridRows: Int = 5
    public static let gridOriginX: Double = 258.0
    public static let gridOriginY: Double = 128.0
    public static let cellWidth: Double = 110.0
    public static let cellHeight: Double = 122.0
    public static let fixedTickRate: Double = 120.0
    public static let fixedDeltaTime: Double = 1.0 / 120.0
    public static let maxPlantFoodSlots: Int = 5
    public static let maxSeedSlots: Int = 8
}

public struct Vec2: Codable, Sendable, Equatable, Hashable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = Vec2(0, 0)

    public func distance(to other: Vec2) -> Double {
        hypot(x - other.x, y - other.y)
    }
}

public struct GridCoord: Codable, Sendable, Equatable, Hashable {
    public var col: Int
    public var row: Int

    public init(col: Int, row: Int) {
        self.col = col
        self.row = row
    }

    public var isValid: Bool {
        col >= 0 && col < PvZ2Constants.gridCols && row >= 0 && row < PvZ2Constants.gridRows
    }

    public var center: Vec2 {
        Vec2(
            PvZ2Constants.gridOriginX + (Double(col) + 0.5) * PvZ2Constants.cellWidth,
            PvZ2Constants.gridOriginY + (Double(row) + 0.5) * PvZ2Constants.cellHeight
        )
    }

    public static func fromPoint(_ pt: Vec2) -> GridCoord? {
        let c = Int(floor((pt.x - PvZ2Constants.gridOriginX) / PvZ2Constants.cellWidth))
        let r = Int(floor((pt.y - PvZ2Constants.gridOriginY) / PvZ2Constants.cellHeight))
        let coord = GridCoord(col: c, row: r)
        return coord.isValid ? coord : nil
    }
}

public enum EraID: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case ancientEgypt = "ancient_egypt"
    case pirateSeas = "pirate_seas"
    case wildWest = "wild_west"
    case kongfuWorld = "kongfu_world"
    case farFuture = "far_future"
    case darkAges = "dark_ages"

    public var id: String { rawValue }

    public var index: Int {
        switch self {
        case .ancientEgypt: return 0
        case .pirateSeas: return 1
        case .wildWest: return 2
        case .kongfuWorld: return 3
        case .farFuture: return 4
        case .darkAges: return 5
        }
    }

    public var chineseTitle: String {
        switch self {
        case .ancientEgypt: return "神秘埃及"
        case .pirateSeas: return "海盗港湾"
        case .wildWest: return "狂野西部"
        case .kongfuWorld: return "功夫世界"
        case .farFuture: return "未来世界"
        case .darkAges: return "黑暗时代"
        }
    }

    public var englishTitle: String {
        switch self {
        case .ancientEgypt: return "Ancient Egypt"
        case .pirateSeas: return "Pirate Seas"
        case .wildWest: return "Wild West"
        case .kongfuWorld: return "Kongfu World"
        case .farFuture: return "Far Future"
        case .darkAges: return "Dark Ages"
        }
    }

    public var yearLabel: String {
        switch self {
        case .ancientEgypt: return "2500 BC"
        case .pirateSeas: return "1679 AD"
        case .wildWest: return "1850 AD"
        case .kongfuWorld: return "1688 AD"
        case .farFuture: return "2323 AD"
        case .darkAges: return "948 AD"
        }
    }

    public var mechanicSummary: String {
        switch self {
        case .ancientEgypt: return "太阳神吸阳 · 法老棺材 · 墓碑吞噬 · 沙尘暴奇袭"
        case .pirateSeas: return "断层海面 · 登船跳板 · 飞索海盗 · 小鬼火炮"
        case .wildWest: return "鼠标拖拽轨道矿车 · 淘金绕后 · 钢琴换道 · 闪电鸡群"
        case .kongfuWorld: return "八卦太极产能量豆 · 武林兵器架 · 火把武僧 · 气功吸星"
        case .farFuture: return "同色联动能量瓷砖 · 电磁护盾 · 喷气机甲 · 明日博士"
        case .darkAges: return "夜晚能量/阳光墓碑 · 小丑弹反子弹 · 大法师变羊 · 暗黑巨龙"
        }
    }

    public var hasSkySun: Bool {
        self != .darkAges
    }
}

public enum PlantID: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    // Classic & Starter
    case sunflower
    case twinSunflower
    case peashooter
    case repeater
    case snowPea
    case wallNut
    case tallNut
    case potatoMine
    case cabbagePult
    // Ancient Egypt
    case bloomerang
    case icebergLettuce
    case graveBuster
    case bonkChoy
    // Pirate Seas
    case kernelPult
    case snapdragon
    case spikeweed
    case spikerock
    case springBean
    case coconutCannon
    case threepeater
    case cherryBomb
    // Wild West
    case splitPea
    case chiliBean
    case lightningReed
    case melonPult
    case winterMelon
    case jalapeno
    case torchwood
    // Kongfu World
    case resistantRadish
    case fireGourd
    case heavenlyPeach
    case bambooShoot
    // Far Future
    case laserBean
    case citron
    case emPeach
    case infiNut
    case powerLily
    case tileTurnip
    case magnifyingGrass
    // Dark Ages & Specials
    case sunBean
    case puffShroom
    case lavaGuava

    public var id: String { rawValue }
}

public enum ZombieID: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    // Egypt
    case mummyBasic
    case mummyCone
    case mummyBucket
    case raZombie
    case explorerZombie
    case tombRaiser
    case pharaohZombie
    case mummyGargantuar
    case bossSphinxinator
    // Pirate
    case pirateBasic
    case pirateCone
    case pirateBucket
    case swashbuckler
    case seagullZombie
    case barrelRoller
    case impCannon
    case pirateCaptain
    case pirateImp
    case bossPlankWalker
    // Wild West
    case cowboyBasic
    case cowboyCone
    case cowboyBucket
    case prospectorZombie
    case pianistZombie
    case ponchoZombie
    case chickenWrangler
    case zombieChicken
    case bossWarWagon
    // Kongfu
    case kongfuBasic
    case monkCone
    case torchMonk
    case qigongZombie
    case drinkingMonk
    case powderKegZombie
    case bronzeGargantuar
    case bossGrandmasterMech
    // Far Future
    case futureBasic
    case roboCone
    case jetpackZombie
    case shieldZombie
    case mechaFootball
    case discoTron3000
    case gargantuarPrime
    case bossTomorrowTron
    // Dark Ages
    case peasantBasic
    case peasantCone
    case knightZombie
    case jesterZombie
    case wizardZombie
    case darkImp
    case darkGargantuar
    case bossDarkDragon

    public var id: String { rawValue }

    public var isBoss: Bool {
        switch self {
        case .bossSphinxinator, .bossPlankWalker, .bossWarWagon,
             .bossGrandmasterMech, .bossTomorrowTron, .bossDarkDragon:
            return true
        default:
            return false
        }
    }
}

public enum PowerUpKind: String, Codable, CaseIterable, Sendable, Hashable {
    case powerToss = "power_toss"
    case powerZap = "power_zap"
    case powerSnow = "power_snow"
    case tacticalCuke = "tactical_cuke"

    public var chineseName: String {
        switch self {
        case .powerToss: return "强力击退"
        case .powerZap: return "闪电手指"
        case .powerSnow: return "冰霜冻结"
        case .tacticalCuke: return "战术黄瓜"
        }
    }

    public var hotkeyLabel: String {
        switch self {
        case .powerToss: return "1"
        case .powerZap: return "2"
        case .powerSnow: return "3"
        case .tacticalCuke: return "4"
        }
    }

    public var coinCost: Int {
        switch self {
        case .powerToss: return 800
        case .powerZap: return 1000
        case .powerSnow: return 900
        case .tacticalCuke: return 1500
        }
    }

    public var activeDuration: Double {
        switch self {
        case .powerToss: return 6.0
        case .powerZap: return 6.0
        case .powerSnow: return 6.0
        case .tacticalCuke: return 0.1
        }
    }
}

public enum PowerTileGroup: String, Codable, CaseIterable, Sendable, Hashable {
    case alphaGreen = "green"
    case betaRed = "red"
    case gammaCyan = "cyan"
    case deltaGold = "gold"

    public var symbolLabel: String {
        switch self {
        case .alphaGreen: return "■"
        case .betaRed: return "●"
        case .gammaCyan: return "▲"
        case .deltaGold: return "◆"
        }
    }
}

public enum WeaponStandKind: String, Codable, CaseIterable, Sendable, Hashable {
    case broadsword
    case nunchaku
    case torch
    case powderKeg

    public var chineseName: String {
        switch self {
        case .broadsword: return "青龙大刀架"
        case .nunchaku: return "旋风双截棍架"
        case .torch: return "少林火把架"
        case .powderKeg: return "霹雳火药桶架"
        }
    }
}

public enum GraveKind: String, Codable, Sendable, Equatable, Hashable {
    case normal
    case sunRune
    case plantFoodRune
}

public struct MinecartTrackSpec: Codable, Sendable, Equatable, Hashable {
    public var col: Int
    public var rowStart: Int
    public var rowEnd: Int
    public var initialRow: Int

    public init(col: Int, rowStart: Int, rowEnd: Int, initialRow: Int) {
        self.col = col
        self.rowStart = rowStart
        self.rowEnd = rowEnd
        self.initialRow = initialRow
    }
}

public struct WeaponStandPlacement: Codable, Sendable, Equatable, Hashable {
    public var coord: GridCoord
    public var kind: WeaponStandKind

    public init(col: Int, row: Int, kind: WeaponStandKind) {
        self.coord = GridCoord(col: col, row: row)
        self.kind = kind
    }
}

public struct PowerTilePlacement: Codable, Sendable, Equatable, Hashable {
    public var coord: GridCoord
    public var group: PowerTileGroup

    public init(col: Int, row: Int, group: PowerTileGroup) {
        self.coord = GridCoord(col: col, row: row)
        self.group = group
    }
}

public struct GravePlacement: Codable, Sendable, Equatable, Hashable {
    public var coord: GridCoord
    public var kind: GraveKind

    public init(col: Int, row: Int, kind: GraveKind) {
        self.coord = GridCoord(col: col, row: row)
        self.kind = kind
    }
}

public struct DialogueLine: Codable, Sendable, Equatable, Hashable {
    public enum Speaker: String, Codable, Sendable, Hashable {
        case crazyDave = "疯狂戴夫"
        case penny = "时空车潘妮"
        case zomboss = "僵王博士"
    }

    public var speaker: Speaker
    public var text: String

    public init(_ speaker: Speaker, _ text: String) {
        self.speaker = speaker
        self.text = text
    }
}

/// Live zero-restart Trainer state. Every flag can be toggled mid-battle without resetting positions or waves.
public struct TrainerState: Codable, Sendable, Equatable {
    public var infiniteSun: Bool = false
    public var infiniteCoins: Bool = false
    public var infiniteGems: Bool = false
    public var infinitePlantFood: Bool = false
    public var noSeedCooldown: Bool = false
    public var unlockAllWorlds: Bool = false
    public var allPlantsMaxTier: Bool = false
    public var invinciblePlants: Bool = false
    public var oneHitKill: Bool = false
    public var speedMultiplier: Int = 1 // 1, 2, 3

    public init() {}

    public var hasAnyActiveCheat: Bool {
        infiniteSun || infiniteCoins || infiniteGems || infinitePlantFood ||
        noSeedCooldown || unlockAllWorlds || allPlantsMaxTier ||
        invinciblePlants || oneHitKill || speedMultiplier > 1
    }

    public mutating func disableAll() {
        infiniteSun = false
        infiniteCoins = false
        infiniteGems = false
        infinitePlantFood = false
        noSeedCooldown = false
        unlockAllWorlds = false
        allPlantsMaxTier = false
        invinciblePlants = false
        oneHitKill = false
        speedMultiplier = 1
    }
}

public struct PlayerProfileState: Codable, Sendable, Equatable {
    public var coins: Int
    public var gems: Int
    public var unlockedEras: Set<EraID>
    public var clearedStageIDs: Set<String>
    public var unlockedPlants: Set<PlantID>
    public var plantTiers: [PlantID: Int]      // 1...5
    public var plantShards: [PlantID: Int]     // fragments collected from single-player stages
    public var lastSelectedSeeds: [PlantID]

    public init(
        coins: Int = 6500,
        gems: Int = 120,
        unlockedEras: Set<EraID> = [.ancientEgypt],
        clearedStageIDs: Set<String> = [],
        unlockedPlants: Set<PlantID> = [
            .sunflower, .peashooter, .wallNut, .potatoMine,
            .cabbagePult, .bloomerang, .icebergLettuce, .graveBuster
        ],
        plantTiers: [PlantID: Int] = [:],
        plantShards: [PlantID: Int] = [:],
        lastSelectedSeeds: [PlantID] = [
            .sunflower, .peashooter, .wallNut, .potatoMine,
            .cabbagePult, .bloomerang, .icebergLettuce, .bonkChoy
        ]
    ) {
        self.coins = coins
        self.gems = gems
        self.unlockedEras = unlockedEras
        self.clearedStageIDs = clearedStageIDs
        self.unlockedPlants = unlockedPlants
        var tiers = plantTiers
        for plant in PlantID.allCases where tiers[plant] == nil {
            tiers[plant] = 1
        }
        self.plantTiers = tiers
        self.plantShards = plantShards
        self.lastSelectedSeeds = lastSelectedSeeds
    }

    public func effectiveTier(for plant: PlantID, trainer: TrainerState) -> Int {
        if trainer.allPlantsMaxTier {
            return 5
        }
        return max(1, min(5, plantTiers[plant] ?? 1))
    }

    public func isPlantAvailable(_ plant: PlantID, trainer: TrainerState) -> Bool {
        if trainer.unlockAllWorlds || trainer.allPlantsMaxTier {
            return true
        }
        return unlockedPlants.contains(plant)
    }

    public func isEraUnlocked(_ era: EraID, trainer: TrainerState) -> Bool {
        if trainer.unlockAllWorlds || era == .ancientEgypt {
            return true
        }
        return unlockedEras.contains(era)
    }
}
