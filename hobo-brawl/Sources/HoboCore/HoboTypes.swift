import CoreGraphics
import Foundation

public enum HoboConstants {
    public static let logicalWidth: Double = 600.0
    public static let logicalHeight: Double = 470.0
    public static let groundMinY: Double = 282.0
    public static let groundMaxY: Double = 452.0
    public static let zHitTolerance: Double = 26.0
    public static let bossZHitTolerance: Double = 44.0
    public static let fixedDeltaTime: Double = 1.0 / 120.0
    public static let doubleTapWindow: Double = 0.26
    public static let comboBufferWindow: Double = 0.44
    public static let playerWalkSpeedX: Double = 158.0
    public static let playerWalkSpeedY: Double = 112.0
    public static let playerRunSpeedX: Double = 315.0
    public static let playerRunSpeedY: Double = 150.0
    public static let playerMaxHP: Double = 140.0
    public static let gravityZ: Double = 680.0
}

public enum HoboScreenMode: String, Codable, Sendable, CaseIterable {
    case title
    case credits
    case difficultySelect
    case introCutscene
    case playing
    case pausedCombos
    case checkpointCard
    case endingCutscene
    case congratsSuperhobo
    case gameOver
}

public enum HoboDifficulty: String, Codable, Sendable, CaseIterable {
    case easy
    case normal
    case hard

    public var displayName: String {
        rawValue.uppercased()
    }

    public var enemyHPMultiplier: Double {
        switch self {
        case .easy: return 0.75
        case .normal: return 1.0
        case .hard: return 1.30
        }
    }

    public var enemyDamageMultiplier: Double {
        switch self {
        case .easy: return 0.70
        case .normal: return 1.0
        case .hard: return 1.30
        }
    }

    public var enemyAggressionMultiplier: Double {
        switch self {
        case .easy: return 0.75
        case .normal: return 1.0
        case .hard: return 1.25
        }
    }

    public var scoreMultiplier: Double {
        switch self {
        case .easy: return 0.8
        case .normal: return 1.0
        case .hard: return 1.5
        }
    }
}

public enum HoboAttackButton: String, Codable, Sendable {
    case punchA = "A"
    case kickS = "S"
}

public enum HoboComboID: String, Codable, Sendable, CaseIterable {
    case spitAAS = "AAS"
    case snotSSA = "SSA"
    case belchAS = "AS"
    case fartSA = "SA"
    case vomitASA = "ASA"
    case poopSAS = "SAS"

    public var englishName: String {
        switch self {
        case .spitAAS: return "SPIT"
        case .snotSSA: return "SNOT ROCKET"
        case .belchAS: return "MEGA BELCH"
        case .fartSA: return "TOXIC FART"
        case .vomitASA: return "VOMIT TORRENT"
        case .poopSAS: return "DUNG BLAST"
        }
    }

    public var chineseName: String {
        switch self {
        case .spitAAS: return "枣核钉"
        case .snotSSA: return "鼻妞妞"
        case .belchAS: return "吐槽神功"
        case .fartSA: return "菊花爆"
        case .vomitASA: return "口吐莲花"
        case .poopSAS: return "肚里藏花"
        }
    }

    public var buttonSequence: [HoboAttackButton] {
        switch self {
        case .spitAAS: return [.punchA, .punchA, .kickS]
        case .snotSSA: return [.kickS, .kickS, .punchA]
        case .belchAS: return [.punchA, .kickS]
        case .fartSA: return [.kickS, .punchA]
        case .vomitASA: return [.punchA, .kickS, .punchA]
        case .poopSAS: return [.kickS, .punchA, .kickS]
        }
    }

    public var keyLabels: [String] {
        buttonSequence.map(\.rawValue)
    }

    public var unlockKillThreshold: Int {
        switch self {
        case .spitAAS: return 3
        case .snotSSA: return 7
        case .belchAS: return 12
        case .fartSA: return 18
        case .vomitASA: return 24
        case .poopSAS: return 30
        }
    }

    public var baseDamage: Double {
        switch self {
        case .spitAAS: return 16.0
        case .snotSSA: return 18.0
        case .belchAS: return 21.0
        case .fartSA: return 21.0
        case .vomitASA: return 34.0
        case .poopSAS: return 38.0
        }
    }

    public var effectiveRange: Double {
        switch self {
        case .spitAAS: return 120.0
        case .snotSSA: return 135.0
        case .belchAS: return 96.0
        case .fartSA: return 104.0
        case .vomitASA: return 200.0
        case .poopSAS: return 165.0
        }
    }

    public var stunDuration: Double {
        switch self {
        case .spitAAS: return 1.35
        case .snotSSA: return 1.45
        case .belchAS: return 1.70
        case .fartSA: return 1.70
        case .vomitASA: return 2.35
        case .poopSAS: return 2.50
        }
    }

    public var attacksBehind: Bool {
        switch self {
        case .fartSA, .poopSAS: return true
        default: return false
        }
    }
}

public struct HoboPasswordResolution: Codable, Sendable, Equatable {
    public let canonicalPassword: String
    public let sectionIndex: Int
    public let unlockAllCombos: Bool
    public let unlockedCombos: Set<HoboComboID>

    public init(
        canonicalPassword: String,
        sectionIndex: Int,
        unlockAllCombos: Bool,
        unlockedCombos: Set<HoboComboID>
    ) {
        self.canonicalPassword = canonicalPassword
        self.sectionIndex = sectionIndex
        self.unlockAllCombos = unlockAllCombos
        self.unlockedCombos = unlockedCombos
    }
}

public enum HoboMoveState: Codable, Sendable, Equatable {
    case idle
    case nosePickIdle
    case walk
    case run
    case punch1
    case punch2
    case punch3
    case bellyStrike4
    case kick1
    case headbutt2
    case rearKick3
    case dashBellySlam
    case dashSlideKick
    case pickup
    case throwProp
    case combo(HoboComboID)
    case hurt
    case knockdown
    case gettingUp
    case surrender
    case headExplodeGameOver
}

public enum HoboExpression: String, Codable, Sendable, CaseIterable {
    case grumpy
    case furious
    case sleeping
    case hurt
    case disgusted
    case grossAttack
    case shocked
    case smug
}

public enum HoboPropKind: String, Codable, Sendable, CaseIterable {
    case trashCan
    case glassBottle

    public var throwDamage: Double {
        switch self {
        case .trashCan: return 36.0
        case .glassBottle: return 24.0
        }
    }

    public var hitRadius: Double {
        switch self {
        case .trashCan: return 38.0
        case .glassBottle: return 22.0
        }
    }
}

public struct HoboPropState: Codable, Sendable, Equatable {
    public var id: Int
    public var kind: HoboPropKind
    public var x: Double
    public var groundY: Double
    public var zHeight: Double
    public var vx: Double
    public var vy: Double
    public var vz: Double
    public var rotation: Double
    public var isThrown: Bool
    public var thrownByPlayer: Bool
    public var isBroken: Bool
    public var breakTimer: Double

    public init(
        id: Int,
        kind: HoboPropKind,
        x: Double,
        groundY: Double,
        zHeight: Double = 0,
        vx: Double = 0,
        vy: Double = 0,
        vz: Double = 0,
        rotation: Double = 0,
        isThrown: Bool = false,
        thrownByPlayer: Bool = true,
        isBroken: Bool = false,
        breakTimer: Double = 0
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.groundY = groundY
        self.zHeight = zHeight
        self.vx = vx
        self.vy = vy
        self.vz = vz
        self.rotation = rotation
        self.isThrown = isThrown
        self.thrownByPlayer = thrownByPlayer
        self.isBroken = isBroken
        self.breakTimer = breakTimer
    }
}

public enum HoboProjectileKind: String, Codable, Sendable {
    case spitBlob
    case snotRocket
    case belchCloud
    case fartCloud
    case vomitStream
    case poopShockwave
}

public struct HoboProjectileState: Codable, Sendable, Equatable {
    public var id: Int
    public var kind: HoboProjectileKind
    public var x: Double
    public var groundY: Double
    public var zHeight: Double
    public var vx: Double
    public var radius: Double
    public var damage: Double
    public var stunDuration: Double
    public var remainingTime: Double
    public var maxLifetime: Double
    public var facingRight: Bool
    public var hitEnemyIDs: Set<Int>

    public init(
        id: Int,
        kind: HoboProjectileKind,
        x: Double,
        groundY: Double,
        zHeight: Double,
        vx: Double,
        radius: Double,
        damage: Double,
        stunDuration: Double,
        remainingTime: Double,
        facingRight: Bool,
        hitEnemyIDs: Set<Int> = []
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.groundY = groundY
        self.zHeight = zHeight
        self.vx = vx
        self.radius = radius
        self.damage = damage
        self.stunDuration = stunDuration
        self.remainingTime = remainingTime
        self.maxLifetime = max(0.05, remainingTime)
        self.facingRight = facingRight
        self.hitEnemyIDs = hitEnemyIDs
    }
}

public enum HoboFXParticleKind: String, Codable, Sendable {
    case hitStarPow
    case hitStarSmack
    case glassShard
    case metalDent
    case stinkWave
    case vomitSplash
    case truckSmoke
    case explosionFire
    case dizzyStars
    case sleepZzz
}

public struct HoboFXParticle: Codable, Sendable, Equatable {
    public var id: Int
    public var kind: HoboFXParticleKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var scale: Double
    public var lifetime: Double
    public var maxLifetime: Double
    public var label: String?

    public init(
        id: Int,
        kind: HoboFXParticleKind,
        x: Double,
        y: Double,
        vx: Double = 0,
        vy: Double = 0,
        scale: Double = 1.0,
        maxLifetime: Double = 0.45,
        label: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.scale = scale
        self.lifetime = 0
        self.maxLifetime = max(0.05, maxLifetime)
        self.label = label
    }
}

public enum HoboEnemyArchetype: String, Codable, Sendable, CaseIterable {
    case bartKid
    case smileyHoodieGuy
    case casualCitizen
    case femaleJogger
    case femaleShopper
    case grocerWorker
    case clubGoer
    case bouncer
    case wasteCollector
    case beatCop
    case riotCop
    case bossFootballPlayer
    case bossBusinessman
    case bossAngryCop
    case bossCityDumpTruck

    public var displayName: String {
        switch self {
        case .bartKid: return "STREET PUNK"
        case .smileyHoodieGuy: return "HOODIE SKATER"
        case .casualCitizen: return "CITIZEN"
        case .femaleJogger: return "PARK JOGGER"
        case .femaleShopper: return "SHOPPER"
        case .grocerWorker: return "GROCER CLERK"
        case .clubGoer: return "CLUBBER"
        case .bouncer: return "BOUNCER"
        case .wasteCollector: return "GARBAGEMAN"
        case .beatCop: return "POLICE OFFICER"
        case .riotCop: return "RIOT ENFORCER"
        case .bossFootballPlayer: return "FOOTBALL JOCK"
        case .bossBusinessman: return "MAD EXECUTIVE"
        case .bossAngryCop: return "ANGRY COP"
        case .bossCityDumpTruck: return "CITY DUMP TRUCK"
        }
    }

    public var isBoss: Bool {
        switch self {
        case .bossFootballPlayer, .bossBusinessman, .bossAngryCop, .bossCityDumpTruck:
            return true
        default:
            return false
        }
    }

    public var isVehicle: Bool {
        self == .bossCityDumpTruck
    }

    public var defaultHostile: Bool {
        switch self {
        case .casualCitizen, .femaleJogger, .femaleShopper, .clubGoer:
            return false
        default:
            return true
        }
    }

    public var baseHP: Double {
        switch self {
        case .bartKid, .casualCitizen, .femaleShopper: return 46.0
        case .smileyHoodieGuy, .femaleJogger, .clubGoer: return 54.0
        case .wasteCollector, .grocerWorker: return 64.0
        case .beatCop, .bouncer: return 76.0
        case .riotCop: return 94.0
        case .bossFootballPlayer: return 185.0
        case .bossBusinessman: return 225.0
        case .bossAngryCop: return 265.0
        case .bossCityDumpTruck: return 380.0
        }
    }

    public var moveSpeed: Double {
        switch self {
        case .bossFootballPlayer: return 195.0
        case .bossBusinessman: return 208.0
        case .bossAngryCop: return 198.0
        case .bossCityDumpTruck: return 375.0
        case .femaleJogger, .smileyHoodieGuy: return 128.0
        case .beatCop, .riotCop, .bouncer: return 122.0
        default: return 106.0
        }
    }

    public var baseDamage: Double {
        switch self {
        case .bossCityDumpTruck: return 28.0
        case .bossAngryCop: return 16.0
        case .bossBusinessman: return 14.0
        case .bossFootballPlayer: return 15.0
        case .riotCop: return 12.0
        case .beatCop, .bouncer: return 10.0
        default: return 7.5
        }
    }

    public var scoreValue: Int {
        switch self {
        case .bossCityDumpTruck: return 2500
        case .bossAngryCop: return 1500
        case .bossBusinessman: return 1200
        case .bossFootballPlayer: return 1000
        case .riotCop: return 320
        case .beatCop, .bouncer: return 240
        case .wasteCollector, .grocerWorker: return 180
        default: return 120
        }
    }
}

public enum HoboEnemyAIState: String, Codable, Sendable {
    case neutralStroll
    case alerted
    case chasing
    case seekingProp
    case windupPunch
    case attackingPunch
    case attackingHeadbutt
    case throwingProp
    case hurt
    case disgustedStun
    case knockdown
    case truckIdleBraking
    case truckHornTelegraph
    case truckRamming
    case truckExploding
    case defeated
}

public enum HoboPortraitSubject: Codable, Sendable, Equatable {
    case hobo
    case enemy(HoboEnemyArchetype)
}

public struct HoboBufferedInput: Codable, Sendable, Equatable {
    public var button: HoboAttackButton
    public var timestamp: Double

    public init(button: HoboAttackButton, timestamp: Double) {
        self.button = button
        self.timestamp = timestamp
    }
}

public struct HoboPlayerState: Codable, Sendable, Equatable {
    public var x: Double
    public var groundY: Double
    public var zHeight: Double
    public var vx: Double
    public var vy: Double
    public var vz: Double
    public var facingRight: Bool
    public var hp: Double
    public var maxHP: Double
    public var moveState: HoboMoveState
    public var moveTimer: Double
    public var moveDuration: Double
    public var comboChainStep: Int
    public var inputBuffer: [HoboBufferedInput]
    public var carryingProp: HoboPropKind?
    public var invulnerableTimer: Double
    public var idleTimer: Double
    public var lastHorizontalTapDir: Int
    public var lastHorizontalTapTime: Double
    public var isRunning: Bool
    public var activeHitDispatched: Bool

    public init(
        x: Double = 95.0,
        groundY: Double = 365.0,
        zHeight: Double = 0,
        facingRight: Bool = true,
        hp: Double = HoboConstants.playerMaxHP,
        maxHP: Double = HoboConstants.playerMaxHP
    ) {
        self.x = x
        self.groundY = groundY
        self.zHeight = zHeight
        self.vx = 0
        self.vy = 0
        self.vz = 0
        self.facingRight = facingRight
        self.hp = hp
        self.maxHP = maxHP
        self.moveState = .idle
        self.moveTimer = 0
        self.moveDuration = 0
        self.comboChainStep = 0
        self.inputBuffer = []
        self.carryingProp = nil
        self.invulnerableTimer = 0
        self.idleTimer = 0
        self.lastHorizontalTapDir = 0
        self.lastHorizontalTapTime = -10.0
        self.isRunning = false
        self.activeHitDispatched = false
    }
}

public struct HoboEnemyState: Codable, Sendable, Equatable {
    public var id: Int
    public var archetype: HoboEnemyArchetype
    public var x: Double
    public var groundY: Double
    public var zHeight: Double
    public var vx: Double
    public var vy: Double
    public var vz: Double
    public var facingRight: Bool
    public var hp: Double
    public var maxHP: Double
    public var aiState: HoboEnemyAIState
    public var stateTimer: Double
    public var attackCooldown: Double
    public var stunTimer: Double
    public var carryingProp: HoboPropKind?
    public var variantSeed: Int
    public var isHostile: Bool
    public var truckPassesCompleted: Int
    public var activeHitDispatched: Bool
    public var corpseFadeTimer: Double

    public init(
        id: Int,
        archetype: HoboEnemyArchetype,
        x: Double,
        groundY: Double,
        facingRight: Bool = false,
        hp: Double,
        maxHP: Double,
        carryingProp: HoboPropKind? = nil,
        variantSeed: Int = 0,
        isHostile: Bool = true
    ) {
        self.id = id
        self.archetype = archetype
        self.x = x
        self.groundY = groundY
        self.zHeight = 0
        self.vx = 0
        self.vy = 0
        self.vz = 0
        self.facingRight = facingRight
        self.hp = hp
        self.maxHP = maxHP
        self.aiState = archetype.isVehicle ? .truckHornTelegraph : (isHostile ? .chasing : .neutralStroll)
        self.stateTimer = 0
        self.attackCooldown = 0.45
        self.stunTimer = 0
        self.carryingProp = carryingProp
        self.variantSeed = variantSeed
        self.isHostile = isHostile
        self.truckPassesCompleted = 0
        self.activeHitDispatched = false
        self.corpseFadeTimer = 1.4
    }
}

public enum HoboLandmarkKind: String, Codable, Sendable {
    case cardboardBed
    case cityDumpKeepOutSign
    case fleeingDumpTruckProp
    case brickGraffitiChale
    case brickGraffitiBuy
    case brickGraffitiBarge
    case hotdogsStand
    case grannysCoffeeShop
    case brickGraffitiShizzlez
    case stonerParkArch
    case parkBench
    case parkTreeCluster
    case stopSignCrossing
    case cityDumpsterAlley
    case arusGroceriesAwning
    case nightclubFacade
    case truckYardKeepOutGate
    case shippingContainer
}

public struct HoboLandmarkSpec: Codable, Sendable, Equatable {
    public let kind: HoboLandmarkKind
    public let x: Double
    public let y: Double
    public let scale: Double
    public let textOverride: String?

    public init(
        kind: HoboLandmarkKind,
        x: Double,
        y: Double,
        scale: Double = 1.0,
        textOverride: String? = nil
    ) {
        self.kind = kind
        self.x = x
        self.y = y
        self.scale = scale
        self.textOverride = textOverride
    }
}

public struct HoboEnemySpawnSpec: Codable, Sendable, Equatable {
    public let archetype: HoboEnemyArchetype
    public let offsetX: Double
    public let groundY: Double
    public let initialProp: HoboPropKind?
    public let startsHostile: Bool
    public let variantSeed: Int

    public init(
        archetype: HoboEnemyArchetype,
        offsetX: Double,
        groundY: Double,
        initialProp: HoboPropKind? = nil,
        startsHostile: Bool? = nil,
        variantSeed: Int = 0
    ) {
        self.archetype = archetype
        self.offsetX = offsetX
        self.groundY = groundY
        self.initialProp = initialProp
        self.startsHostile = startsHostile ?? archetype.defaultHostile
        self.variantSeed = variantSeed
    }
}

public struct HoboWaveZone: Codable, Sendable, Equatable {
    public let id: Int
    public let triggerX: Double
    public let lockCameraX: Double
    public let spawns: [HoboEnemySpawnSpec]
    public let isFinalSurrenderWave: Bool

    public init(
        id: Int,
        triggerX: Double,
        lockCameraX: Double,
        spawns: [HoboEnemySpawnSpec],
        isFinalSurrenderWave: Bool = false
    ) {
        self.id = id
        self.triggerX = triggerX
        self.lockCameraX = lockCameraX
        self.spawns = spawns
        self.isFinalSurrenderWave = isFinalSurrenderWave
    }
}

public struct HoboPropPlacement: Codable, Sendable, Equatable {
    public let kind: HoboPropKind
    public let x: Double
    public let groundY: Double

    public init(kind: HoboPropKind, x: Double, groundY: Double) {
        self.kind = kind
        self.x = x
        self.groundY = groundY
    }
}

public enum HoboSectionTheme: String, Codable, Sendable {
    case landfillToAlley
    case coffeeStreetToPark
    case parkExitToNightclub
    case truckYardShowdown
}

public struct HoboSectionBlueprint: Codable, Sendable, Equatable {
    public let index: Int
    public let title: String
    public let subtitle: String
    public let theme: HoboSectionTheme
    public let worldLength: Double
    public let checkpointPasswordAfterClear: String?
    public let superPasswordVariant: String?
    public let landmarks: [HoboLandmarkSpec]
    public let initialProps: [HoboPropPlacement]
    public let waves: [HoboWaveZone]

    public init(
        index: Int,
        title: String,
        subtitle: String,
        theme: HoboSectionTheme,
        worldLength: Double,
        checkpointPasswordAfterClear: String?,
        superPasswordVariant: String? = nil,
        landmarks: [HoboLandmarkSpec],
        initialProps: [HoboPropPlacement],
        waves: [HoboWaveZone]
    ) {
        self.index = index
        self.title = title
        self.subtitle = subtitle
        self.theme = theme
        self.worldLength = worldLength
        self.checkpointPasswordAfterClear = checkpointPasswordAfterClear
        self.superPasswordVariant = superPasswordVariant
        self.landmarks = landmarks
        self.initialProps = initialProps
        self.waves = waves
    }
}

public struct HoboCutsceneBeat: Codable, Sendable, Equatable {
    public let index: Int
    public let title: String
    public let subtitle: String
    public let keyBadges: [String]
    public let duration: Double

    public init(
        index: Int,
        title: String,
        subtitle: String,
        keyBadges: [String] = [],
        duration: Double = 2.2
    ) {
        self.index = index
        self.title = title
        self.subtitle = subtitle
        self.keyBadges = keyBadges
        self.duration = duration
    }
}

public struct HoboCampaignCatalog: Codable, Sendable, Equatable {
    public let sections: [HoboSectionBlueprint]
    public let introBeats: [HoboCutsceneBeat]
    public let endingBeats: [HoboCutsceneBeat]

    public init(
        sections: [HoboSectionBlueprint],
        introBeats: [HoboCutsceneBeat],
        endingBeats: [HoboCutsceneBeat]
    ) {
        self.sections = sections
        self.introBeats = introBeats
        self.endingBeats = endingBeats
    }
}

public enum HoboUIRectLayout {
    // Shared logical 600x470 clickable button rects (top-left origin)
    public static let titlePlayButton = CGRect(x: 12, y: 200, width: 190, height: 66)
    public static let titleCreditsButton = CGRect(x: 12, y: 280, width: 280, height: 38)
    public static let creditsBackButton = CGRect(x: 200, y: 405, width: 200, height: 42)

    public static let diffEasyButton = CGRect(x: 200, y: 96, width: 200, height: 44)
    public static let diffNormalButton = CGRect(x: 200, y: 162, width: 200, height: 44)
    public static let diffHardButton = CGRect(x: 200, y: 228, width: 200, height: 44)
    public static let passwordInputBox = CGRect(x: 170, y: 368, width: 155, height: 36)
    public static let passwordGoButton = CGRect(x: 334, y: 364, width: 92, height: 42)
    public static let diffBackButton = CGRect(x: 16, y: 420, width: 96, height: 34)

    public static let cutsceneSkipButton = CGRect(x: 476, y: 416, width: 102, height: 34)
    public static let pauseResumeButton = CGRect(x: 150, y: 422, width: 140, height: 34)
    public static let pauseMenuButton = CGRect(x: 310, y: 422, width: 140, height: 34)
    public static let checkpointContinueButton = CGRect(x: 190, y: 360, width: 220, height: 48)
    public static let gameOverRetryButton = CGRect(x: 155, y: 310, width: 290, height: 46)
    public static let gameOverMenuButton = CGRect(x: 195, y: 370, width: 210, height: 40)
    public static let hudMuteButton = CGRect(x: 564, y: 426, width: 28, height: 28)

    public static let hoboPortraitFrame = CGRect(x: 12, y: 20, width: 74, height: 92)
    public static let hoboHealthBarFrame = CGRect(x: 12, y: 114, width: 74, height: 11)
    public static let targetPortraitFrame = CGRect(x: 514, y: 20, width: 74, height: 92)
    public static let targetHealthBarFrame = CGRect(x: 514, y: 114, width: 74, height: 11)
}

public struct HoboInputFrame: Sendable {
    public var moveX: Double
    public var moveY: Double
    public var tapLeftEdge: Bool
    public var tapRightEdge: Bool
    public var sprintHeld: Bool
    public var punchPressed: Bool
    public var kickPressed: Bool
    public var pausePressed: Bool
    public var qualityPressed: Bool
    public var mutePressed: Bool
    public var confirmPressed: Bool
    public var skipPressed: Bool
    public var typedCharacters: String
    public var backspacePressed: Bool
    public var mouseClickPoint: CGPoint?
    public var mouseHoverPoint: CGPoint?

    public init(
        moveX: Double = 0,
        moveY: Double = 0,
        tapLeftEdge: Bool = false,
        tapRightEdge: Bool = false,
        sprintHeld: Bool = false,
        punchPressed: Bool = false,
        kickPressed: Bool = false,
        pausePressed: Bool = false,
        qualityPressed: Bool = false,
        mutePressed: Bool = false,
        confirmPressed: Bool = false,
        skipPressed: Bool = false,
        typedCharacters: String = "",
        backspacePressed: Bool = false,
        mouseClickPoint: CGPoint? = nil,
        mouseHoverPoint: CGPoint? = nil
    ) {
        self.moveX = moveX
        self.moveY = moveY
        self.tapLeftEdge = tapLeftEdge
        self.tapRightEdge = tapRightEdge
        self.sprintHeld = sprintHeld
        self.punchPressed = punchPressed
        self.kickPressed = kickPressed
        self.pausePressed = pausePressed
        self.qualityPressed = qualityPressed
        self.mutePressed = mutePressed
        self.confirmPressed = confirmPressed
        self.skipPressed = skipPressed
        self.typedCharacters = typedCharacters
        self.backspacePressed = backspacePressed
        self.mouseClickPoint = mouseClickPoint
        self.mouseHoverPoint = mouseHoverPoint
    }
}

public struct HoboTargetHUDInfo: Codable, Sendable, Equatable {
    public var archetype: HoboEnemyArchetype
    public var hp: Double
    public var maxHP: Double
    public var expression: HoboExpression
    public var displayTimer: Double

    public init(
        archetype: HoboEnemyArchetype,
        hp: Double,
        maxHP: Double,
        expression: HoboExpression = .grumpy,
        displayTimer: Double = 4.0
    ) {
        self.archetype = archetype
        self.hp = hp
        self.maxHP = maxHP
        self.expression = expression
        self.displayTimer = displayTimer
    }
}

public struct HoboGameState: Codable, Sendable, Equatable {
    public var screenMode: HoboScreenMode
    public var difficulty: HoboDifficulty
    public var sectionIndex: Int
    public var elapsedTime: Double
    public var frameTick: Int
    public var cameraX: Double
    public var isCameraLocked: Bool
    public var activeWaveIndex: Int?
    public var completedWaveIDs: Set<Int>
    public var showGoArrow: Bool
    public var player: HoboPlayerState
    public var enemies: [HoboEnemyState]
    public var props: [HoboPropState]
    public var projectiles: [HoboProjectileState]
    public var particles: [HoboFXParticle]
    public var unlockedCombos: Set<HoboComboID>
    public var allCombosCheatActive: Bool
    public var newlyUnlockedComboBanner: HoboComboID?
    public var comboBannerTimer: Double
    public var targetHUD: HoboTargetHUDInfo?
    public var totalKills: Int
    public var sectionKills: Int
    public var score: Int
    public var comboUsageCounts: [String: Int]
    public var passwordBuffer: String
    public var passwordErrorFlashTimer: Double
    public var unlockedCheckpointPassword: String?
    public var cutsceneBeatIndex: Int
    public var cutsceneBeatTimer: Double
    public var isMuted: Bool
    public var highQualityVector: Bool
    public var hoveredRect: CGRect?
    public var nextEntityID: Int

    public init(
        screenMode: HoboScreenMode = .title,
        difficulty: HoboDifficulty = .normal,
        sectionIndex: Int = 0
    ) {
        self.screenMode = screenMode
        self.difficulty = difficulty
        self.sectionIndex = sectionIndex
        self.elapsedTime = 0
        self.frameTick = 0
        self.cameraX = 0
        self.isCameraLocked = false
        self.activeWaveIndex = nil
        self.completedWaveIDs = []
        self.showGoArrow = false
        self.player = HoboPlayerState()
        self.enemies = []
        self.props = []
        self.projectiles = []
        self.particles = []
        self.unlockedCombos = []
        self.allCombosCheatActive = false
        self.newlyUnlockedComboBanner = nil
        self.comboBannerTimer = 0
        self.targetHUD = nil
        self.totalKills = 0
        self.sectionKills = 0
        self.score = 0
        self.comboUsageCounts = [:]
        self.passwordBuffer = ""
        self.passwordErrorFlashTimer = 0
        self.unlockedCheckpointPassword = nil
        self.cutsceneBeatIndex = 0
        self.cutsceneBeatTimer = 0
        self.isMuted = false
        self.highQualityVector = true
        self.hoveredRect = nil
        self.nextEntityID = 1
    }
}

public enum HoboMusicTrack: String, Codable, Sendable, CaseIterable {
    case menuFunk
    case streetPunkBrawl
    case bossRampage
    case prisonChillCredits
}

public enum HoboAudioEvent: String, Codable, Sendable, CaseIterable {
    case uiClick
    case uiConfirm
    case passwordError
    case punchLight
    case punchHeavy
    case bellySlam
    case kickLight
    case headbuttCrack
    case muleKickLaunch
    case slideKickWhoosh
    case propPickup
    case trashCanClang
    case bottleShatter
    case comboSpit
    case comboSnot
    case comboBelch
    case comboFart
    case comboVomit
    case comboPoopBlast
    case comboUnlockedJingle
    case truckHorn
    case truckExplosion
    case policeSiren
    case checkpointFanfare
    case playerHurt
    case gameOverPop
}

public struct HoboAudioDiagnosticsReport: Codable, Sendable {
    public let healthy: Bool
    public let sampleRate: Double
    public let tracksVerified: Int
    public let sfxVerified: Int
    public let maxPeakAmplitude: Double
    public let minRMSAmplitude: Double
    public let hasNaNOrInf: Bool

    public init(
        healthy: Bool,
        sampleRate: Double,
        tracksVerified: Int,
        sfxVerified: Int,
        maxPeakAmplitude: Double,
        minRMSAmplitude: Double,
        hasNaNOrInf: Bool
    ) {
        self.healthy = healthy
        self.sampleRate = sampleRate
        self.tracksVerified = tracksVerified
        self.sfxVerified = sfxVerified
        self.maxPeakAmplitude = maxPeakAmplitude
        self.minRMSAmplitude = minRMSAmplitude
        self.hasNaNOrInf = hasNaNOrInf
    }
}

public struct HoboSavedProgress: Codable, Sendable, Equatable {
    public var unlockedCombos: Set<HoboComboID>
    public var unlockedPasswords: Set<String>
    public var highestSectionReached: Int
    public var superhoboUnlocked: Bool
    public var preferredDifficulty: HoboDifficulty
    public var totalKills: Int
    public var totalCampaignClears: Int

    public init(
        unlockedCombos: Set<HoboComboID> = [],
        unlockedPasswords: Set<String> = [],
        highestSectionReached: Int = 0,
        superhoboUnlocked: Bool = false,
        preferredDifficulty: HoboDifficulty = .normal,
        totalKills: Int = 0,
        totalCampaignClears: Int = 0
    ) {
        self.unlockedCombos = unlockedCombos
        self.unlockedPasswords = unlockedPasswords
        self.highestSectionReached = highestSectionReached
        self.superhoboUnlocked = superhoboUnlocked
        self.preferredDifficulty = preferredDifficulty
        self.totalKills = totalKills
        self.totalCampaignClears = totalCampaignClears
    }
}

public struct HoboHighScoreEntry: Codable, Sendable, Equatable {
    public let id: Int
    public let score: Int
    public let difficulty: HoboDifficulty
    public let sectionsCleared: Int
    public let kills: Int
    public let recordedAtISO: String

    public init(
        id: Int,
        score: Int,
        difficulty: HoboDifficulty,
        sectionsCleared: Int,
        kills: Int,
        recordedAtISO: String
    ) {
        self.id = id
        self.score = score
        self.difficulty = difficulty
        self.sectionsCleared = sectionsCleared
        self.kills = kills
        self.recordedAtISO = recordedAtISO
    }
}

public struct HoboSectionSimulationReport: Codable, Sendable {
    public let sectionIndex: Int
    public let sectionTitle: String
    public let cleared: Bool
    public let framesSimulated: Int
    public let simulatedSeconds: Double
    public let kills: Int
    public let remainingHP: Double
    public let scoreGained: Int
    public let combosTriggered: [String: Int]
    public let checkpointPasswordUnlocked: String?

    public init(
        sectionIndex: Int,
        sectionTitle: String,
        cleared: Bool,
        framesSimulated: Int,
        simulatedSeconds: Double,
        kills: Int,
        remainingHP: Double,
        scoreGained: Int,
        combosTriggered: [String: Int],
        checkpointPasswordUnlocked: String?
    ) {
        self.sectionIndex = sectionIndex
        self.sectionTitle = sectionTitle
        self.cleared = cleared
        self.framesSimulated = framesSimulated
        self.simulatedSeconds = simulatedSeconds
        self.kills = kills
        self.remainingHP = remainingHP
        self.scoreGained = scoreGained
        self.combosTriggered = combosTriggered
        self.checkpointPasswordUnlocked = checkpointPasswordUnlocked
    }
}

public struct HoboCampaignSimulationSummary: Codable, Sendable {
    public let difficulty: HoboDifficulty
    public let allSectionsCleared: Bool
    public let endingTriggered: Bool
    public let superhoboAwarded: Bool
    public let totalFrames: Int
    public let totalSimulatedSeconds: Double
    public let totalKills: Int
    public let totalScore: Int
    public let allSixCombosExecuted: Bool
    public let allSixPasswordsVerified: Bool
    public let sectionReports: [HoboSectionSimulationReport]

    public init(
        difficulty: HoboDifficulty,
        allSectionsCleared: Bool,
        endingTriggered: Bool,
        superhoboAwarded: Bool,
        totalFrames: Int,
        totalSimulatedSeconds: Double,
        totalKills: Int,
        totalScore: Int,
        allSixCombosExecuted: Bool,
        allSixPasswordsVerified: Bool,
        sectionReports: [HoboSectionSimulationReport]
    ) {
        self.difficulty = difficulty
        self.allSectionsCleared = allSectionsCleared
        self.endingTriggered = endingTriggered
        self.superhoboAwarded = superhoboAwarded
        self.totalFrames = totalFrames
        self.totalSimulatedSeconds = totalSimulatedSeconds
        self.totalKills = totalKills
        self.totalScore = totalScore
        self.allSixCombosExecuted = allSixCombosExecuted
        self.allSixPasswordsVerified = allSixPasswordsVerified
        self.sectionReports = sectionReports
    }
}
