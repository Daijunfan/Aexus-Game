import Foundation

public enum AudioCue: String, Codable, Sendable {
    case buttonClick
    case plantPlaced
    case digPlant
    case sunCollected
    case coinCollected
    case plantFoodGain
    case plantFoodBurst
    case powerTileCascade
    case peaShot
    case heavyCannon
    case laserBeam
    case flameBreath
    case lightningArc
    case explosion
    case freezeChill
    case jesterReflect
    case wizardSheep
    case minecartSlide
    case waterSplash
    case powerToss
    case powerZap
    case powerSnow
    case tacticalCuke
    case zombieGroan
    case bossWarning
    case victoryFanfare
    case defeatStinger
}

public enum AppScreen: String, Codable, Sendable, Equatable {
    case worldMap
    case seedSelection
    case battle
    case victory
    case defeat
}

public struct SeedSlotRuntime: Sendable, Equatable {
    public var plant: PlantID
    public var cooldownRemaining: Double
    public var cooldownTotal: Double

    public init(plant: PlantID, cooldownRemaining: Double = 0, cooldownTotal: Double = 5.0) {
        self.plant = plant
        self.cooldownRemaining = cooldownRemaining
        self.cooldownTotal = max(0.01, cooldownTotal)
    }

    public var isReady: Bool {
        cooldownRemaining <= 0.001
    }
}

public struct MinecartInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public let col: Int
    public let rowStart: Int
    public let rowEnd: Int
    public var rowPosition: Double      // continuous 0.0 ... 4.0
    public var targetRow: Int

    public init(id: Int, spec: MinecartTrackSpec) {
        self.id = id
        self.col = spec.col
        self.rowStart = spec.rowStart
        self.rowEnd = spec.rowEnd
        self.rowPosition = Double(spec.initialRow)
        self.targetRow = spec.initialRow
    }

    public var snappedRow: Int {
        max(rowStart, min(rowEnd, Int(round(rowPosition))))
    }

    public var worldCenter: Vec2 {
        Vec2(
            PvZ2Constants.gridOriginX + (Double(col) + 0.5) * PvZ2Constants.cellWidth,
            PvZ2Constants.gridOriginY + (rowPosition + 0.5) * PvZ2Constants.cellHeight
        )
    }
}

public struct TaijiTileInstance: Sendable, Equatable {
    public let coord: GridCoord
    public var qiProgress: Double = 0.0     // 0.0 ... 1.0 -> spawns Plant Food at 1.0!
    public var pulsePhase: Double = 0.0

    public init(coord: GridCoord) {
        self.coord = coord
    }
}

public struct WeaponStandInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public let coord: GridCoord
    public let kind: WeaponStandKind
    public var hp: Double = 420.0
    public let maxHP: Double = 420.0

    public init(id: Int, placement: WeaponStandPlacement) {
        self.id = id
        self.coord = placement.coord
        self.kind = placement.kind
    }
}

public struct GraveInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public let coord: GridCoord
    public let kind: GraveKind
    public var hp: Double
    public let maxHP: Double
    public var beingBustedProgress: Double = 0.0

    public init(id: Int, coord: GridCoord, kind: GraveKind, hp: Double = 520.0) {
        self.id = id
        self.coord = coord
        self.kind = kind
        self.hp = hp
        self.maxHP = hp
    }
}

public struct PlantInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public let kind: PlantID
    public var tier: Int
    public var col: Int
    public var row: Int
    public var pos: Vec2
    public var hp: Double
    public var maxHP: Double
    public var armorHP: Double = 0.0
    public var attackTimer: Double
    public var armingTimer: Double          // Potato Mine / Coconut reload / Citron charge
    public var isArmed: Bool
    public var plantFoodTimer: Double = 0.0 // > 0 while performing continuous Plant Food ultimate
    public var plantFoodBurstShotsLeft: Int = 0
    public var plantFoodShotAccum: Double = 0.0
    public var hasPlantFoodBlueFlame: Bool = false

    /// 1 = normal orange flame (2x), 2 = permanent Plant Food blue flame (3x), 3 = Tier-5 purple plasma flame (3.5x)
    public var torchFlameLevel: Int {
        if tier >= 5 { return 3 }
        if hasPlantFoodBlueFlame { return 2 }
        return 1
    }

    public var bluePlasmaTorch: Bool {
        torchFlameLevel >= 2
    }
    public var holoProjectorColumnShieldHP: Double = 0.0
    public var regenTimer: Double = 0.0     // Infi-nut hologram rebuild
    public var sleepTimer: Double = 0.0     // Spring Bean nap after bounce
    public var lifeRemaining: Double?       // Puff-shroom lifespan (nil if Tier 5 or permanent)
    public var cursedByWizardID: Int? = nil // Non-nil => turned into a Sheep!
    public var minecartID: Int? = nil

    public var isSheep: Bool {
        cursedByWizardID != nil
    }

    public var isHologramDown: Bool {
        kind == .infiNut && hp <= 0.01
    }
}

public struct ZombieInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public var kind: ZombieID
    public var row: Int
    public var pos: Vec2
    public var hp: Double
    public var maxHP: Double
    public var armorHP: Double
    public var maxArmorHP: Double
    public var carriesPlantFood: Bool
    public var isBiting: Bool = false           // Jester stops spinning & cannot reflect while biting!
    public var walkingRightward: Bool = false   // Prospector after leaping to col 0!
    public var hasTorchLit: Bool = false        // Explorer & Torch Monk
    public var hasDynamiteLit: Bool = false     // Prospector before leaping
    public var dynamiteTimer: Double = 3.2
    public var isSwinging: Bool = false         // Pirate Swashbuckler rope swing
    public var swingProgress: Double = 0.0
    public var sandstormTargetX: Double? = nil  // Egypt Sandstorm whirlwind rush
    public var chillTimer: Double = 0.0
    public var freezeTimer: Double = 0.0
    public var stunTimer: Double = 0.0          // Butter / EM Peach / Chili gas / Boss stun
    public var specialTimer: Double = 3.5       // Ra pull / Tomb bone / Cannon imp / Wizard sheep / Pianist swap / Qigong
    public var sunBeanInfectedMultiplier: Double = 0.0
    public var stolenSun: Int = 0
    public var shieldFieldHP: Double = 0.0      // Far Future Shield Zombie 3-row barrier
    public var hasReleasedChickens: Bool = false
    public var gargThrownImp: Bool = false
    // Boss fields
    public var bossSecondaryRow: Int = 2
    public var bossActionTimer: Double = 4.5
    public var bossTelegraphTimer: Double = 0.0
    public var bossPendingAction: Int = 0
}

public enum ProjectileStyle: String, Codable, Sendable, Equatable {
    case pea
    case snowPea
    case firePea
    case plasmaPea
    case boomerang
    case cabbage
    case kernel
    case butter
    case melon
    case winterMelon
    case coconutBall
    case citronPlasma
    case megaCitronOrb
    case spore
    case rainbowPrism
}

public struct ProjectileInstance: Sendable, Equatable, Identifiable {
    public let id: Int
    public var style: ProjectileStyle
    public var row: Int
    public var pos: Vec2
    public var vx: Double
    public var vy: Double
    public var arcHeight: Double = 0.0
    public var arcProgress: Double = 0.0
    public var targetX: Double? = nil
    public var damage: Double
    public var splashRadius: Double = 0.0
    public var chills: Bool = false
    public var freezes: Bool = false
    public var stuns: Bool = false
    public var piercesRemaining: Int = 1
    public var isReturningBoomerang: Bool = false
    public var originX: Double = 0.0
    public var isReflectable: Bool = true
    public var isReflectedToPlants: Bool = false
    public var passedTorchwoodIDs: Set<Int> = []
    public var hitZombieIDs: Set<Int> = []
}

public struct CollectibleDrop: Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable, Equatable {
        case sun
        case goldSun
        case plantFood
        case silverCoin
        case goldCoin
        case gem
    }

    public let id: Int
    public let kind: Kind
    public var value: Int
    public var pos: Vec2
    public var targetY: Double
    public var age: Double = 0.0
    public var beingPulledByRaID: Int? = nil
    public var autoCollectProgress: Double = 0.0
    public var collected: Bool = false
}

public struct LawnMowerInstance: Sendable, Equatable, Identifiable {
    public let id: Int // 0...4 row
    public let row: Int
    public var x: Double
    public var triggered: Bool = false
    public var consumed: Bool = false

    public init(row: Int) {
        self.id = row
        self.row = row
        self.x = PvZ2Constants.gridOriginX - 44.0
    }
}

public struct HazardZone: Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable, Equatable {
        case lavaPool
        case dragonFireRow
        case missileCrosshair
        case lightningStormCloud
    }

    public let id: Int
    public let kind: Kind
    public var coord: GridCoord
    public var pos: Vec2
    public var remaining: Double
    public var dpsOrDamage: Double
    public var tickAccum: Double = 0.0
}

public struct VisualFXEvent: Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable, Equatable {
        case laserBeamRow
        case hyperLaserRow
        case flame3x3
        case fireGourdRow
        case explosionCircle
        case tacticalCukeMushroom
        case frostNovaScreen
        case powerTileLink
        case lightningChain
        case waterSplash
        case healAura
        case qigongWave
        case swordWaveRow
        case floatingBanner
    }

    public let id: Int
    public let kind: Kind
    public var pos: Vec2
    public var endPos: Vec2
    public var row: Int
    public var label: String
    public var colorHex: UInt32
    public var age: Double = 0.0
    public var duration: Double
}

public struct BattleMetrics: Codable, Sendable, Equatable {
    public var zombiesSpawned: Int = 0
    public var zombiesDefeated: Int = 0
    public var drownedInPirateSea: Int = 0
    public var plantFoodUsed: Int = 0
    public var powerTileCascadesTriggered: Int = 0
    public var taijiPlantFoodsProduced: Int = 0
    public var minecartSlidesPerformed: Int = 0
    public var jesterProjectilesReflected: Int = 0
    public var sheepCursesApplied: Int = 0
    public var sheepCursesRestored: Int = 0
    public var qigongPullsBlocked: Int = 0
    public var bossAttacksInterrupted: Int = 0
    public var tacticalPowerUpsUsed: Int = 0
    public var coinsEarnedInStage: Int = 0
    public var gemsEarnedInStage: Int = 0
    public var shardsEarnedInStage: [PlantID: Int] = [:]

    public init() {}
}
