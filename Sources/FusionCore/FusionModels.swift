import Foundation

public enum SceneType: String, Codable, CaseIterable, Sendable {
    case dayGrass5x9 = "day"
    case nightGrave5x9 = "night"
    case poolYard6x9 = "pool"
    case fogPool6x9 = "fog"
    case roofSlope5x9 = "roof"

    public var rowCount: Int {
        switch self {
        case .poolYard6x9, .fogPool6x9: return 6
        case .dayGrass5x9, .nightGrave5x9, .roofSlope5x9: return 5
        }
    }

    public var colCount: Int { 9 }

    public var hasNaturalSkySun: Bool {
        switch self {
        case .dayGrass5x9, .poolYard6x9, .roofSlope5x9: return true
        case .nightGrave5x9, .fogPool6x9: return false
        }
    }

    public var isNightMushroomAwake: Bool {
        true
    }

    public var titleCN: String {
        switch self {
        case .dayGrass5x9: return "白天草坪"
        case .nightGrave5x9: return "黑夜墓碑"
        case .poolYard6x9: return "泳池庭院"
        case .fogPool6x9: return "浓雾泳池"
        case .roofSlope5x9: return "屋顶斜坡"
        }
    }

    public func isWaterRow(_ row: Int) -> Bool {
        switch self {
        case .poolYard6x9, .fogPool6x9:
            return row == 2 || row == 3
        default:
            return false
        }
    }

    public var requiresFlowerPot: Bool {
        self == .roofSlope5x9
    }
}

public enum GameMode: String, Codable, CaseIterable, Sendable {
    case adventure = "adventure"
    case odyssey = "odyssey"
    case puzzle = "puzzle"
    case survival = "survival"

    public var titleCN: String {
        switch self {
        case .adventure: return "融合冒险"
        case .odyssey: return "究极旅行"
        case .puzzle: return "我是僵尸·解谜"
        case .survival: return "十旗·无尽生存"
        }
    }

    public var subtitleCN: String {
        switch self {
        case .adventure: return "五大地形 25 关递进解锁底材与融合配方"
        case .odyssey: return "三选一专属词条构筑 · 究极植物迎战黑曜石巨人海"
        case .puzzle: return "我是僵尸融合进攻 & 残局叠种解谜挑战"
        case .survival: return "十旗生存突破与无限旗数尸潮冲榜"
        }
    }
}

public enum FusionTier: Int, Codable, CaseIterable, Comparable, Sendable {
    case base = 0
    case catalyst = 1
    case tier1 = 2
    case tier2 = 3
    case ultimate = 4

    public static func < (lhs: FusionTier, rhs: FusionTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var badgeCN: String {
        switch self {
        case .base: return "基础植物"
        case .catalyst: return "金属催化"
        case .tier1: return "一阶融合"
        case .tier2: return "二阶进阶"
        case .ultimate: return "★究极进化★"
        }
    }
}

public enum PlantPlacementKind: String, Codable, Sendable {
    case landStandard
    case lilyPadCarrier
    case aquaticOnly
    case flowerPotCarrier
    case pumpkinShell
    case groundSpike
    case instantOrCatalyst
}

public enum PlantAttackPattern: String, Codable, Sendable {
    case none
    case singleStraight
    case doubleStraight
    case quadGatling
    case hexaBarrage
    case threeLane
    case fumePierce
    case lobbedSingle
    case lobbedSolarVolley
    case homingFullMap
    case starFiveWay
    case chomperMelee
    case spikeUnderfoot
    case cobArtillery
    case hypnoSummoner
}

public enum ProjectileKind: String, Codable, Sendable {
    case pea
    case snowPea
    case firePea
    case bluePlasmaPea
    case cherryBullet
    case cherryBombOrb
    case ironBall
    case footballDart
    case fumePurple
    case fumeIce
    case fumeFire
    case fumeDoom
    case fumeHypno
    case cabbage
    case solarCabbage
    case kernel
    case butter
    case melon
    case winterMelon
    case fireMelon
    case star
    case plasmaStar
    case homingThorn
    case kelpThorn
    case icicleSpear
    case solarLance
    case miniDoom
    case doomNuke
    case cobNuke
}

public struct PlantSpec: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let nameCN: String
    public let nameEN: String
    public let tier: FusionTier
    public let sunCost: Int
    public let cooldown: Double
    public let maxHP: Int
    public let placement: PlantPlacementKind
    public let attackPattern: PlantAttackPattern
    public let projectile: ProjectileKind?
    public let damage: Int
    public let attackInterval: Double
    public let rangeTiles: Double
    public let splashRadiusTiles: Double
    public let sunProduction: Int
    public let sunInterval: Double
    public let damageCap: Int?
    public let thornsDamage: Int
    public let lifestealRatio: Double
    public let antiCrush: Bool
    public let blocksVaultAndAir: Bool
    public let chillSeconds: Double
    public let burnDPS: Double
    public let hypnotizeOnBite: Bool
    public let deathExplosionDamage: Int
    public let undyingSeconds: Double
    public let prismBounceBonus: Double
    public let requiresOdysseyUnlock: Bool
    public let exclusiveModifierIds: [String]
    public let summaryCN: String
    public let loreCN: String

    public init(
        id: String,
        nameCN: String,
        nameEN: String,
        tier: FusionTier,
        sunCost: Int,
        cooldown: Double = 7.5,
        maxHP: Int = 300,
        placement: PlantPlacementKind = .landStandard,
        attackPattern: PlantAttackPattern = .none,
        projectile: ProjectileKind? = nil,
        damage: Int = 0,
        attackInterval: Double = 1.5,
        rangeTiles: Double = 9.0,
        splashRadiusTiles: Double = 0.0,
        sunProduction: Int = 0,
        sunInterval: Double = 24.0,
        damageCap: Int? = nil,
        thornsDamage: Int = 0,
        lifestealRatio: Double = 0.0,
        antiCrush: Bool = false,
        blocksVaultAndAir: Bool = false,
        chillSeconds: Double = 0.0,
        burnDPS: Double = 0.0,
        hypnotizeOnBite: Bool = false,
        deathExplosionDamage: Int = 0,
        undyingSeconds: Double = 0.0,
        prismBounceBonus: Double = 0.0,
        requiresOdysseyUnlock: Bool = false,
        exclusiveModifierIds: [String] = [],
        summaryCN: String,
        loreCN: String
    ) {
        self.id = id
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.tier = tier
        self.sunCost = sunCost
        self.cooldown = cooldown
        self.maxHP = maxHP
        self.placement = placement
        self.attackPattern = attackPattern
        self.projectile = projectile
        self.damage = damage
        self.attackInterval = attackInterval
        self.rangeTiles = rangeTiles
        self.splashRadiusTiles = splashRadiusTiles
        self.sunProduction = sunProduction
        self.sunInterval = sunInterval
        self.damageCap = damageCap
        self.thornsDamage = thornsDamage
        self.lifestealRatio = lifestealRatio
        self.antiCrush = antiCrush
        self.blocksVaultAndAir = blocksVaultAndAir
        self.chillSeconds = chillSeconds
        self.burnDPS = burnDPS
        self.hypnotizeOnBite = hypnotizeOnBite
        self.deathExplosionDamage = deathExplosionDamage
        self.undyingSeconds = undyingSeconds
        self.prismBounceBonus = prismBounceBonus
        self.requiresOdysseyUnlock = requiresOdysseyUnlock
        self.exclusiveModifierIds = exclusiveModifierIds
        self.summaryCN = summaryCN
        self.loreCN = loreCN
    }
}

public enum OnFusionBurstKind: String, Codable, Sendable {
    case standardGlow
    case cherryBlast3x3
    case jalapenoRowFire
    case iceScreenFreeze
    case doomBlast5x5
    case sunShower
    case ultimateAscension
}

public enum FusionTargetLayer: String, Codable, Sendable {
    case mainPlant
    case pumpkinShell
    case carrierUpgrade
}

public struct FusionRecipe: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let firstId: String
    public let secondId: String
    public let resultId: String
    public let bidirectional: Bool
    public let targetLayer: FusionTargetLayer
    public let onFusionBurst: OnFusionBurstKind
    public let requiresOdyssey: Bool

    public init(
        firstId: String,
        secondId: String,
        resultId: String,
        bidirectional: Bool = true,
        targetLayer: FusionTargetLayer = .mainPlant,
        onFusionBurst: OnFusionBurstKind = .standardGlow,
        requiresOdyssey: Bool = false
    ) {
        self.id = "\(firstId)+\(secondId)->\(resultId)"
        self.firstId = firstId
        self.secondId = secondId
        self.resultId = resultId
        self.bidirectional = bidirectional
        self.targetLayer = targetLayer
        self.onFusionBurst = onFusionBurst
        self.requiresOdyssey = requiresOdyssey
    }
}

public enum HoverAuraKind: String, Codable, Sendable {
    case emeraldFusion
    case goldenUltimate
}

public struct FusionPreview: Codable, Hashable, Sendable {
    public let row: Int
    public let col: Int
    public let basePlantId: String
    public let catalystPlantId: String
    public let resultPlantId: String
    public let aura: HoverAuraKind
    public let targetLayer: FusionTargetLayer
    public let formulaText: String

    public init(
        row: Int,
        col: Int,
        basePlantId: String,
        catalystPlantId: String,
        resultPlantId: String,
        aura: HoverAuraKind,
        targetLayer: FusionTargetLayer,
        formulaText: String
    ) {
        self.row = row
        self.col = col
        self.basePlantId = basePlantId
        self.catalystPlantId = catalystPlantId
        self.resultPlantId = resultPlantId
        self.aura = aura
        self.targetLayer = targetLayer
        self.formulaText = formulaText
    }
}

public enum ModifierCategory: String, Codable, Sendable {
    case commonBuff = "通用强化"
    case ultimateSynergy = "究极专属词条"
    case highRiskCurse = "高危挑战契约"
}

public struct OdysseyModifier: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let nameCN: String
    public let category: ModifierCategory
    public let targetPlantId: String?
    public let descriptionCN: String

    public init(id: String, nameCN: String, category: ModifierCategory, targetPlantId: String? = nil, descriptionCN: String) {
        self.id = id
        self.nameCN = nameCN
        self.category = category
        self.targetPlantId = targetPlantId
        self.descriptionCN = descriptionCN
    }
}

public enum ZombieTrait: String, Codable, Sendable {
    case standard
    case poleVault
    case newspaperRage
    case screenDoorShield
    case snorkelSubmerged
    case dolphinJump
    case zomboniVehicle
    case balloonFlying
    case pogoJump
    case bungeeSteal
    case catapultVehicle
    case gargantuarSmash
    case peaShooterHead
    case cherryShooterHead
    case gatlingRageHead
    case obsidianArmor
}

public struct ZombieSpec: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let nameCN: String
    public let nameEN: String
    public let maxHP: Int
    public let armorHP: Int
    public let speedTilesPerSec: Double
    public let biteDPS: Double
    public let isAquatic: Bool
    public let isFusionZombie: Bool
    public let sunCostIZombie: Int
    public let dropIronBucketChance: Double
    public let dropFootballHelmetChance: Double
    public let traits: [ZombieTrait]
    public let summaryCN: String

    public init(
        id: String,
        nameCN: String,
        nameEN: String,
        maxHP: Int,
        armorHP: Int = 0,
        speedTilesPerSec: Double = 0.23,
        biteDPS: Double = 100.0,
        isAquatic: Bool = false,
        isFusionZombie: Bool = false,
        sunCostIZombie: Int = 75,
        dropIronBucketChance: Double = 0.0,
        dropFootballHelmetChance: Double = 0.0,
        traits: [ZombieTrait] = [.standard],
        summaryCN: String
    ) {
        self.id = id
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.maxHP = maxHP
        self.armorHP = armorHP
        self.speedTilesPerSec = speedTilesPerSec
        self.biteDPS = biteDPS
        self.isAquatic = isAquatic
        self.isFusionZombie = isFusionZombie
        self.sunCostIZombie = sunCostIZombie
        self.dropIronBucketChance = dropIronBucketChance
        self.dropFootballHelmetChance = dropFootballHelmetChance
        self.traits = traits
        self.summaryCN = summaryCN
    }
}

public enum PuzzleSubmode: String, Codable, Sendable {
    case none
    case fusionRiddle
    case iZombieAttack
}

public struct PreplacedPlantEntry: Codable, Hashable, Sendable {
    public let row: Int
    public let col: Int
    public let mainPlantId: String
    public let carrierId: String?
    public let shellId: String?

    public init(row: Int, col: Int, mainPlantId: String, carrierId: String? = nil, shellId: String? = nil) {
        self.row = row
        self.col = col
        self.mainPlantId = mainPlantId
        self.carrierId = carrierId
        self.shellId = shellId
    }
}

public struct StageSpec: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let code: String
    public let nameCN: String
    public let mode: GameMode
    public let puzzleSubmode: PuzzleSubmode
    public let scene: SceneType
    public let initialSun: Int
    public let totalWaves: Int
    public let flagsCount: Int
    public let endless: Bool
    public let graveCount: Int
    public let fogStartCol: Int?
    public let unlockedRewardPlantId: String?
    public let featuredFusionIds: [String]
    public let presetDeck: [String]
    public let preplacedPlants: [PreplacedPlantEntry]
    public let zombiePool: [String]
    public let briefingCN: String

    public init(
        id: String,
        code: String,
        nameCN: String,
        mode: GameMode,
        puzzleSubmode: PuzzleSubmode = .none,
        scene: SceneType,
        initialSun: Int = 150,
        totalWaves: Int = 10,
        flagsCount: Int = 1,
        endless: Bool = false,
        graveCount: Int = 0,
        fogStartCol: Int? = nil,
        unlockedRewardPlantId: String? = nil,
        featuredFusionIds: [String] = [],
        presetDeck: [String] = [],
        preplacedPlants: [PreplacedPlantEntry] = [],
        zombiePool: [String],
        briefingCN: String
    ) {
        self.id = id
        self.code = code
        self.nameCN = nameCN
        self.mode = mode
        self.puzzleSubmode = puzzleSubmode
        self.scene = scene
        self.initialSun = initialSun
        self.totalWaves = totalWaves
        self.flagsCount = flagsCount
        self.endless = endless
        self.graveCount = graveCount
        self.fogStartCol = fogStartCol
        self.unlockedRewardPlantId = unlockedRewardPlantId
        self.featuredFusionIds = featuredFusionIds
        self.presetDeck = presetDeck
        self.preplacedPlants = preplacedPlants
        self.zombiePool = zombiePool
        self.briefingCN = briefingCN
    }
}

public struct TrainerState: Codable, Equatable, Sendable {
    public var infiniteSun: Bool = false
    public var infiniteCoins: Bool = false
    public var infiniteDiamonds: Bool = false
    public var noCooldown: Bool = false
    public var unlockAllUltimateRecipes: Bool = false
    public var invinciblePlants: Bool = false
    public var oneHitKill: Bool = false
    public var autoCollect: Bool = false
    public var gameSpeedMultiplier: Int = 1

    public init(
        infiniteSun: Bool = false,
        infiniteCoins: Bool = false,
        infiniteDiamonds: Bool = false,
        noCooldown: Bool = false,
        unlockAllUltimateRecipes: Bool = false,
        invinciblePlants: Bool = false,
        oneHitKill: Bool = false,
        autoCollect: Bool = false,
        gameSpeedMultiplier: Int = 1
    ) {
        self.infiniteSun = infiniteSun
        self.infiniteCoins = infiniteCoins
        self.infiniteDiamonds = infiniteDiamonds
        self.noCooldown = noCooldown
        self.unlockAllUltimateRecipes = unlockAllUltimateRecipes
        self.invinciblePlants = invinciblePlants
        self.oneHitKill = oneHitKill
        self.autoCollect = autoCollect
        self.gameSpeedMultiplier = max(1, min(3, gameSpeedMultiplier))
    }

    public var hasAnyActiveCheat: Bool {
        infiniteSun || infiniteCoins || infiniteDiamonds || noCooldown ||
        unlockAllUltimateRecipes || invinciblePlants || oneHitKill ||
        autoCollect || gameSpeedMultiplier != 1
    }

    public mutating func resetAll() {
        self = TrainerState()
    }
}
