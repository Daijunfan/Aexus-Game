import Foundation

// MARK: - Core PvZ Fusion Domain Models

public enum FusionTier: String, Codable, Sendable, CaseIterable {
    case base
    case tier1
    case tier2
    case ultimate

    public var badgeText: String {
        switch self {
        case .base: return "基础/配件"
        case .tier1: return "一阶融合"
        case .tier2: return "二阶融合"
        case .ultimate: return "★究极进化"
        }
    }
}

public enum PlantSlotLayer: String, Codable, Sendable {
    case carrier
    case main
    case shell
    case instant
}

public enum PlantTerrainDomain: String, Codable, Sendable {
    case land
    case aquatic
    case anywhere
    case catalyst
}

public enum PlantAttackPattern: String, Codable, Sendable {
    case none
    case straightSingle
    case straightBurst
    case threeLane
    case starFiveWay
    case fumePierce
    case gloomAround
    case lobbed
    case homingFullMap
    case chompMelee
    case groundSpike
    case cobArtillery
    case umbrellaPulse
    case torchAmplifier
    case instantBlast
}

public enum ProjectileElement: String, Codable, Sendable {
    case normal
    case ice
    case fire
    case bluePlasma
    case cherry
    case doom
    case solar
    case starPlasma
    case butterKernel
    case melon
    case spore
    case hypno
    case kelp
    case iron
    case laser
}

public enum FusionBurstEffect: String, Codable, Sendable {
    case none
    case cherryBlast3x3
    case iceFreezeScreen
    case jalapenoLaneFire
    case doomBlast5x5
    case sunShower
}

public enum ArmorDropType: String, Codable, Sendable {
    case none
    case ironBucket
    case footballHelmet
}

public enum SceneKind: String, Codable, Sendable, CaseIterable {
    case day
    case night
    case pool
    case fog
    case roof

    public var rowCount: Int {
        switch self {
        case .pool, .fog: return 6
        case .day, .night, .roof: return 5
        }
    }

    public func isWaterRow(_ row: Int) -> Bool {
        switch self {
        case .pool, .fog: return row == 2 || row == 3
        case .day, .night, .roof: return false
        }
    }

    public var hasSkySun: Bool {
        switch self {
        case .day, .pool, .roof: return true
        case .night, .fog: return false
        }
    }

    public var displayName: String {
        switch self {
        case .day: return "白昼草坪"
        case .night: return "黑夜墓碑"
        case .pool: return "六行泳池"
        case .fog: return "浓雾夜池"
        case .roof: return "倾斜屋顶"
        }
    }
}

public enum GameModeKind: String, Codable, Sendable, CaseIterable {
    case adventure
    case odyssey
    case puzzle
    case survival

    public var displayName: String {
        switch self {
        case .adventure: return "融合冒险"
        case .odyssey: return "究极旅行"
        case .puzzle: return "解谜与我是僵尸"
        case .survival: return "融合无尽生存"
        }
    }

    public var subtitle: String {
        switch self {
        case .adventure: return "白天/黑夜/泳池/浓雾/屋顶 25 关递进解锁经典融合体系"
        case .odyssey: return "全究极配方开放 + 专属神级词条三选一迎战黑曜红眼海"
        case .puzzle: return "6 关融合残局破阵 + 4 关我是僵尸·融合版脑子攻坚"
        case .survival: return "白昼十旗、泳池十旗与 999 旗无尽融合冲榜挑战"
        }
    }
}

public enum StageSubMode: String, Codable, Sendable {
    case standard
    case fusionRiddle
    case iZombie
    case endlessSurvival
}

public enum OdysseyBuffCategory: String, Codable, Sendable {
    case common = "通用强化词条"
    case ultimate = "★ 究极植物专属词条"
    case curse = "⚠️ 悬赏契约词条"
}

public struct OdysseyBuffSpec: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let category: OdysseyBuffCategory
    public let targetPlantId: String?
    public let description: String

    public init(
        id: String,
        title: String,
        category: OdysseyBuffCategory,
        targetPlantId: String? = nil,
        description: String
    ) {
        self.id = id
        self.title = title
        self.category = category
        self.targetPlantId = targetPlantId
        self.description = description
    }
}

public struct PlantSpec: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let englishName: String
    public let tier: FusionTier
    public let layer: PlantSlotLayer
    public let domain: PlantTerrainDomain
    public let sunCost: Int
    public let cooldown: Double
    public let maxHP: Int
    public let damage: Int
    public let shotsPerVolley: Int
    public let attackInterval: Double
    public let splashRadiusTiles: Double
    public let sunProduction: Int
    public let sunInterval: Double
    public let maxStackCount: Int
    public let attackPattern: PlantAttackPattern
    public let element: ProjectileElement
    public let antiCrush: Bool
    public let blocksVaultAndAir: Bool
    public let damageCapPerHit: Int?
    public let reflectDamage: Int
    public let lifestealRatio: Double
    public let exclusiveBuffIds: [String]
    public let summary: String
    public let lore: String

    public init(
        id: String,
        name: String,
        englishName: String,
        tier: FusionTier,
        layer: PlantSlotLayer = .main,
        domain: PlantTerrainDomain = .land,
        sunCost: Int,
        cooldown: Double = 7.5,
        maxHP: Int = 300,
        damage: Int = 0,
        shotsPerVolley: Int = 1,
        attackInterval: Double = 1.4,
        splashRadiusTiles: Double = 0,
        sunProduction: Int = 0,
        sunInterval: Double = 22.0,
        maxStackCount: Int = 1,
        attackPattern: PlantAttackPattern = .none,
        element: ProjectileElement = .normal,
        antiCrush: Bool = false,
        blocksVaultAndAir: Bool = false,
        damageCapPerHit: Int? = nil,
        reflectDamage: Int = 0,
        lifestealRatio: Double = 0,
        exclusiveBuffIds: [String] = [],
        summary: String,
        lore: String
    ) {
        self.id = id
        self.name = name
        self.englishName = englishName
        self.tier = tier
        self.layer = layer
        self.domain = domain
        self.sunCost = sunCost
        self.cooldown = cooldown
        self.maxHP = maxHP
        self.damage = damage
        self.shotsPerVolley = shotsPerVolley
        self.attackInterval = attackInterval
        self.splashRadiusTiles = splashRadiusTiles
        self.sunProduction = sunProduction
        self.sunInterval = sunInterval
        self.maxStackCount = maxStackCount
        self.attackPattern = attackPattern
        self.element = element
        self.antiCrush = antiCrush
        self.blocksVaultAndAir = blocksVaultAndAir
        self.damageCapPerHit = damageCapPerHit
        self.reflectDamage = reflectDamage
        self.lifestealRatio = lifestealRatio
        self.exclusiveBuffIds = exclusiveBuffIds
        self.summary = summary
        self.lore = lore
    }
}

public struct FusionRecipe: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let firstPlantId: String
    public let secondPlantId: String
    public let resultPlantId: String
    public let bidirectional: Bool
    public let requiresUltimateUnlock: Bool
    public let cooldownRefundRatio: Double
    public let onFusionBurst: FusionBurstEffect

    public init(
        id: String? = nil,
        firstPlantId: String,
        secondPlantId: String,
        resultPlantId: String,
        bidirectional: Bool = true,
        requiresUltimateUnlock: Bool = false,
        cooldownRefundRatio: Double = 0.0,
        onFusionBurst: FusionBurstEffect = .none
    ) {
        self.id = id ?? "\(firstPlantId)__plus__\(secondPlantId)__to__\(resultPlantId)"
        self.firstPlantId = firstPlantId
        self.secondPlantId = secondPlantId
        self.resultPlantId = resultPlantId
        self.bidirectional = bidirectional
        self.requiresUltimateUnlock = requiresUltimateUnlock
        self.cooldownRefundRatio = cooldownRefundRatio
        self.onFusionBurst = onFusionBurst
    }
}

public struct FusionResolution: Sendable, Equatable {
    public let recipe: FusionRecipe
    public let resultSpec: PlantSpec
    public let isUltimate: Bool

    public init(recipe: FusionRecipe, resultSpec: PlantSpec) {
        self.recipe = recipe
        self.resultSpec = resultSpec
        self.isUltimate = (resultSpec.tier == .ultimate)
    }
}

public struct ZombieSpec: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let englishName: String
    public let baseHP: Int
    public let armorHP: Int
    public let speedTilesPerSec: Double
    public let biteDPS: Int
    public let iZombieSunCost: Int
    public let isFusionZombie: Bool
    public let isAquatic: Bool
    public let isFlying: Bool
    public let isVehicle: Bool
    public let isGiant: Bool
    public let canVault: Bool
    public let rangedDamage: Int
    public let rangedInterval: Double
    public let rangedElement: ProjectileElement
    public let singleHitDamageCap: Int?
    public let armorDrop: ArmorDropType
    public let summary: String

    public var totalHP: Int { baseHP + armorHP }

    public init(
        id: String,
        name: String,
        englishName: String,
        baseHP: Int,
        armorHP: Int = 0,
        speedTilesPerSec: Double = 0.24,
        biteDPS: Int = 100,
        iZombieSunCost: Int = 75,
        isFusionZombie: Bool = false,
        isAquatic: Bool = false,
        isFlying: Bool = false,
        isVehicle: Bool = false,
        isGiant: Bool = false,
        canVault: Bool = false,
        rangedDamage: Int = 0,
        rangedInterval: Double = 1.6,
        rangedElement: ProjectileElement = .normal,
        singleHitDamageCap: Int? = nil,
        armorDrop: ArmorDropType = .none,
        summary: String
    ) {
        self.id = id
        self.name = name
        self.englishName = englishName
        self.baseHP = baseHP
        self.armorHP = armorHP
        self.speedTilesPerSec = speedTilesPerSec
        self.biteDPS = biteDPS
        self.iZombieSunCost = iZombieSunCost
        self.isFusionZombie = isFusionZombie
        self.isAquatic = isAquatic
        self.isFlying = isFlying
        self.isVehicle = isVehicle
        self.isGiant = isGiant
        self.canVault = canVault
        self.rangedDamage = rangedDamage
        self.rangedInterval = rangedInterval
        self.rangedElement = rangedElement
        self.singleHitDamageCap = singleHitDamageCap
        self.armorDrop = armorDrop
        self.summary = summary
    }
}

public struct PresetCellPlacement: Codable, Sendable, Equatable {
    public let row: Int
    public let col: Int
    public let carrierId: String?
    public let mainPlantId: String?
    public let shellId: String?

    public init(row: Int, col: Int, carrierId: String? = nil, mainPlantId: String? = nil, shellId: String? = nil) {
        self.row = row
        self.col = col
        self.carrierId = carrierId
        self.mainPlantId = mainPlantId
        self.shellId = shellId
    }
}

public struct LevelSpec: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public let mode: GameModeKind
    public let subMode: StageSubMode
    public let code: String
    public let title: String
    public let scene: SceneKind
    public let initialSun: Int
    public let totalWaves: Int
    public let flags: Int
    public let fogStartCol: Int?
    public let graveCount: Int
    public let allowUltimatesByDefault: Bool
    public let offersOdysseyBuffDraft: Bool
    public let presetPlants: [PresetCellPlacement]
    public let recommendedLoadout: [String]
    public let zombiePool: [String]
    public let rewardNote: String

    public init(
        id: String,
        mode: GameModeKind,
        subMode: StageSubMode = .standard,
        code: String,
        title: String,
        scene: SceneKind,
        initialSun: Int,
        totalWaves: Int,
        flags: Int,
        fogStartCol: Int? = nil,
        graveCount: Int = 0,
        allowUltimatesByDefault: Bool = false,
        offersOdysseyBuffDraft: Bool = false,
        presetPlants: [PresetCellPlacement] = [],
        recommendedLoadout: [String],
        zombiePool: [String],
        rewardNote: String
    ) {
        self.id = id
        self.mode = mode
        self.subMode = subMode
        self.code = code
        self.title = title
        self.scene = scene
        self.initialSun = initialSun
        self.totalWaves = totalWaves
        self.flags = flags
        self.fogStartCol = fogStartCol
        self.graveCount = graveCount
        self.allowUltimatesByDefault = allowUltimatesByDefault
        self.offersOdysseyBuffDraft = offersOdysseyBuffDraft
        self.presetPlants = presetPlants
        self.recommendedLoadout = recommendedLoadout
        self.zombiePool = zombiePool
        self.rewardNote = rewardNote
    }
}
