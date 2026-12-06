import Foundation

public struct DeterministicRNG: Sendable, Codable {
    public var state: UInt64

    public init(seed: UInt64 = 0x50565A_48594252) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    public mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) / Double(1 << 53)
    }

    public mutating func nextInt(_ upperBound: Int) -> Int {
        guard upperBound > 1 else { return 0 }
        return Int(nextUInt64() % UInt64(upperBound))
    }

    public mutating func choose<T>(_ array: [T]) -> T? {
        guard !array.isEmpty else { return nil }
        return array[nextInt(array.count)]
    }
}

public struct PlantInstance: Identifiable, Sendable, Codable {
    public var id: Int
    public var plantID: HybridPlantID
    public var row: Int
    public var col: Int
    public var layer: PlantSlotLayer
    public var hp: Double
    public var maxHP: Double
    public var ageSeconds: Double = 0
    public var attackCooldown: Double = 0.6
    public var sunCooldown: Double = 6.0
    public var specialTimer: Double = 0
    public var chewTimer: Double = 0
    public var chillDebuffTimer: Double = 0
    public var isArmed: Bool = false
    public var isGrown: Bool = false
    public var isCowering: Bool = false
    public var torpedoReady: Bool = true
    public var frostPulseMilestonesTriggered: Int = 0
    public var isCobCannonTail: Bool = false
    public var pairedCol: Int? = nil
    public var animPhase: Double = 0
    public var actionFlashTimer: Double = 0

    public init(id: Int, spec: HybridPlantSpec, row: Int, col: Int, rngPhase: Double = 0) {
        self.id = id
        self.plantID = spec.id
        self.row = row
        self.col = col
        self.layer = spec.slotLayer
        self.hp = spec.maxHP
        self.maxHP = spec.maxHP
        self.attackCooldown = max(0.35, spec.attackInterval * 0.45)
        self.sunCooldown = spec.sunProdInterval > 0 ? max(4.0, spec.sunProdInterval * 0.4) : 0
        self.animPhase = rngPhase
        if spec.id == .graveMineBuster {
            self.isArmed = true
        }
    }
}

public struct ZombieInstance: Identifiable, Sendable, Codable {
    public var id: Int
    public var zombieID: HybridZombieID
    public var row: Int
    public var x: Double // 0.0 = left edge of col 0, 9.0 = right spawn edge
    public var hp: Double
    public var maxHP: Double
    public var helmetHP: Double
    public var maxHelmetHP: Double
    public var shieldHP: Double
    public var maxShieldHP: Double
    public var speedCellsPerSec: Double
    public var isHypnotized: Bool = false
    public var isAlliedRedEye: Bool = false
    public var hasVaulted: Bool = false
    public var isFlying: Bool = false
    public var isUnderground: Bool = false
    public var hasSurfaced: Bool = false
    public var isHopping: Bool = false
    public var isEnraged: Bool = false
    public var hasThrownImp: Bool = false
    public var chillTimer: Double = 0
    public var freezeTimer: Double = 0
    public var butterTimer: Double = 0
    public var poisonTimer: Double = 0
    public var shootTimer: Double = 1.6
    public var summonTimer: Double = 4.5
    public var catapultAmmo: Int = 8
    public var animPhase: Double = 0
    public var hitFlashTimer: Double = 0
    public var bossPhaseTimer: Double = 4.0
    public var bossTargetRow: Int = 2
    public var smashCooldown: Double = 0
    public var spawnProtectionTimer: Double = 0
    public var spawnDepth: Int = 0
    public var isBobsledTrooper: Bool = false
    public var suppressDeathrattle: Bool = false

    public init(id: Int, spec: HybridZombieSpec, row: Int, x: Double, hpScale: Double = 1.0, phase: Double = 0) {
        self.id = id
        self.zombieID = spec.id
        self.row = row
        self.x = x
        self.hp = spec.baseHP * hpScale
        self.maxHP = spec.baseHP * hpScale
        self.helmetHP = spec.helmetArmorHP * hpScale
        self.maxHelmetHP = spec.helmetArmorHP * hpScale
        self.shieldHP = spec.shieldArmorHP * hpScale
        self.maxShieldHP = spec.shieldArmorHP * hpScale
        self.speedCellsPerSec = spec.speedCellsPerSec
        self.isFlying = spec.isFlying
        self.isUnderground = (spec.id == .armoredDiggerZombie)
        self.isHopping = (spec.id == .pogoShieldZombie)
        self.animPhase = phase
    }

    public var isAlive: Bool {
        hp > 0
    }

    public var totalRemainingHP: Double {
        guard hp > 0 else { return 0 }
        return max(0, hp) + max(0, helmetHP) + max(0, shieldHP)
    }

    public var totalMaxHP: Double {
        max(1, maxHP + maxHelmetHP + maxShieldHP)
    }
}

public struct ProjectileInstance: Identifiable, Sendable, Codable {
    public var id: Int
    public var kind: ProjectileKind
    public var row: Int
    public var x: Double
    public var yOffset: Double = 0
    public var vx: Double
    public var vy: Double = 0
    public var damage: Double
    public var basePeaDamage: Double
    public var hasIgnitedToFire: Bool = false
    public var isLobbed: Bool = false
    public var lobProgress: Double = 0
    public var startX: Double = 0
    public var sourceCol: Int = 0
    public var targetX: Double = 8.0
    public var targetRow: Int = 0
    public var targetZombieID: Int?
    public var remainingPierces: Int = 1
    public var hitZombieIDs: Set<Int> = []
    public var processedTorchPlantIDs: Set<Int> = []
    public var lastTorchCol: Int = -1
    public var isEnemy: Bool = false
    public var tacoVariant: Int = 0 // 0=butter, 1=spicy, 2=doubleCheese

    public init(
        id: Int,
        kind: ProjectileKind,
        row: Int,
        x: Double,
        vx: Double,
        vy: Double = 0,
        damage: Double,
        isLobbed: Bool = false,
        sourceCol: Int? = nil,
        targetX: Double = 8.0,
        targetRow: Int? = nil,
        targetZombieID: Int? = nil,
        remainingPierces: Int = 1,
        isEnemy: Bool = false,
        tacoVariant: Int = 0
    ) {
        self.id = id
        self.kind = kind
        self.row = row
        self.x = x
        self.startX = x
        self.sourceCol = sourceCol ?? max(0, min(8, Int(floor(x))))
        self.vx = vx
        self.vy = vy
        self.damage = damage
        self.basePeaDamage = damage
        self.hasIgnitedToFire = (kind == .firePea || kind == .plasmaPea)
        self.isLobbed = isLobbed
        self.targetX = targetX
        self.targetRow = targetRow ?? row
        self.targetZombieID = targetZombieID
        self.remainingPierces = remainingPierces
        self.isEnemy = isEnemy
        self.tacoVariant = tacoVariant
    }
}

public struct CollectibleItem: Identifiable, Sendable, Codable {
    public var id: Int
    public var kind: CollectibleKind
    public var x: Double // cell units 0..9
    public var y: Double // row units 0..rowCount
    public var targetY: Double
    public var lifetime: Double = 14.0
    public var collected: Bool = false
    public var collectAnimProgress: Double = 0

    public init(id: Int, kind: CollectibleKind, x: Double, y: Double, targetY: Double) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.targetY = targetY
    }
}

public struct LawnCleanerUnit: Identifiable, Sendable, Codable {
    public enum CleanerStyle: String, Codable, Sendable {
        case lawn
        case pool
        case roof
    }
    public var id: Int
    public var row: Int
    public var x: Double = -0.45
    public var style: CleanerStyle
    public var triggered: Bool = false
    public var consumed: Bool = false

    public init(id: Int, row: Int, style: CleanerStyle) {
        self.id = id
        self.row = row
        self.style = style
    }
}

public struct VisualEffectBurst: Identifiable, Sendable, Codable {
    public enum EffectStyle: String, Codable, Sendable {
        case sunSparkle
        case fireExplosion
        case frostNova
        case hypnoDoomCloud
        case doomNuclearCloud
        case giftBoxConfetti
        case butterSplat
        case coinPop
        case cherryBlast
        case laserBeam
        case bannerText
    }
    public var id: Int
    public var style: EffectStyle
    public var x: Double
    public var row: Double
    public var text: String
    public var age: Double = 0
    public var duration: Double = 0.9

    public init(id: Int, style: EffectStyle, x: Double, row: Double, text: String = "", duration: Double = 0.9) {
        self.id = id
        self.style = style
        self.x = x
        self.row = row
        self.text = text
        self.duration = duration
    }
}

public enum AudioCueEvent: String, Sendable, Codable {
    case plant
    case shovel
    case collectSun
    case collectCoin
    case collectDiamond
    case peaHit
    case fireIgnite
    case frostHit
    case melonImpact
    case explosion
    case doomExplosion
    case cobLaunch
    case hypnoMindControl
    case giftBoxOpen
    case chomp
    case magnetSteal
    case hugeWave
    case finalWave
    case gargantuarThump
    case zomboniEngine
    case lawnMower
    case victory
    case defeat
    case buttonClick
    case buzzer
}

public struct CellState: Sendable, Codable {
    public var basePlant: PlantInstance?
    public var mainPlant: PlantInstance?
    public var outerPlant: PlantInstance?
    public var floatingPlant: PlantInstance?
    public var hasGrave: Bool = false
    public var graveEatenProgress: Double = 0
    public var craterTimer: Double = 0
    public var iceTrailTimer: Double = 0
    public var flameCarpetTimer: Double = 0

    public init() {}

    public var hasSpikeCanopy: Bool {
        guard let mp = mainPlant else { return false }
        return mp.plantID == .spikerockStarfruit || mp.plantID == .cryoSpikerock
    }

    /// Walking zombie bite, vault, pogo, and enemy straight-pea target (excludes floating Sun Bean, intangible Hologram, spikes, and spike-protected bases).
    public var chewableTargetPlant: PlantInstance? {
        if let outer = outerPlant { return outer }
        if let main = mainPlant {
            if main.plantID == .hologramProjector {
                return basePlant
            }
            if hasSpikeCanopy || HybridCatalog.plant(main.plantID).unchewableGround {
                return nil
            }
            return main
        }
        return basePlant
    }

    /// Gargantuar smash, vehicle crush, and catapult target (includes ground spikes, excludes floating Sun Bean & intangible Hologram Projector).
    public var topAttackablePlant: PlantInstance? {
        if let outer = outerPlant { return outer }
        if let main = mainPlant {
            if main.plantID == .hologramProjector {
                return basePlant
            }
            return main
        }
        return basePlant
    }

    public var hasAnyPlant: Bool {
        floatingPlant != nil || outerPlant != nil || mainPlant != nil || basePlant != nil
    }
}

public struct EndlessRunCheckpoint: Sendable, Codable {
    public var cells: [[CellState]]
    public var cleaners: [LawnCleanerUnit]
    public var seedLoadout: [HybridPlantID]
    public var seedSlotCooldowns: [Double]
    public var goldCardPlantedCounts: [HybridPlantID: Int]
    public var sun: Int
    public var currentWave: Int
    public var currentEndlessFlags: Int
    public var elapsedTime: Double
    public var rngState: UInt64
    public var isAwaitingEndlessReseed: Bool
    public var waveTimer: Double

    public init(
        cells: [[CellState]],
        cleaners: [LawnCleanerUnit],
        seedLoadout: [HybridPlantID],
        seedSlotCooldowns: [Double] = [],
        goldCardPlantedCounts: [HybridPlantID: Int] = [:],
        sun: Int,
        currentWave: Int,
        currentEndlessFlags: Int,
        elapsedTime: Double,
        rngState: UInt64,
        isAwaitingEndlessReseed: Bool = false,
        waveTimer: Double = 6.5
    ) {
        self.cells = cells
        self.cleaners = cleaners
        self.seedLoadout = seedLoadout
        self.seedSlotCooldowns = seedSlotCooldowns
        self.goldCardPlantedCounts = goldCardPlantedCounts
        self.sun = sun
        self.currentWave = currentWave
        self.currentEndlessFlags = currentEndlessFlags
        self.elapsedTime = elapsedTime
        self.rngState = rngState
        self.isAwaitingEndlessReseed = isAwaitingEndlessReseed
        self.waveTimer = waveTimer
    }
}
