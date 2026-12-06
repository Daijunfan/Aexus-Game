import Foundation

// MARK: - Canonical World Geometry & Physics Constants (Y-Up Coordinate System)
// Logical Canvas: 1280 x 900 (Playfield Grid: 40 cols x 28 rows of 32x32 = 1280 x 896, plus 4pt top crown)
// Origin (0, 0) is BOTTOM-LEFT. Row 0 is y: 0..<32 (bottom stone floor); Row 27 is y: 864..<896 (ceiling).

public enum TempleConstants {
    public static let logicalWidth: Double = 1280.0
    public static let logicalHeight: Double = 900.0
    public static let playfieldHeight: Double = 896.0
    public static let gridCols: Int = 40
    public static let gridRows: Int = 28
    public static let tileSize: Double = 32.0
    public static let fixedDeltaTime: Double = 1.0 / 120.0
    public static let ticksPerSecond: Int = 120

    // Character collision & kinematics
    public static let characterWidth: Double = 22.0
    public static let characterHeight: Double = 38.0
    public static let maxRunSpeed: Double = 235.0
    public static let groundAcceleration: Double = 1850.0
    public static let groundFriction: Double = 1650.0
    public static let airAcceleration: Double = 1320.0
    public static let airDrag: Double = 420.0
    public static let gravity: Double = -1230.0
    public static let maxFallSpeed: Double = -680.0
    public static let jumpVelocity: Double = 455.0   // Peak ~84.15u (clears 2 tiles=64u; 3 tiles=96u requires crate/slope/platform)
    public static let coyoteTimeSeconds: Double = 0.080
    public static let jumpBufferSeconds: Double = 0.100

    // Pushable Crate
    public static let crateSize: Double = 28.0
    public static let singlePushSpeed: Double = 108.0
    public static let dualPushSpeed: Double = 158.0

    // Doors & Gems
    public static let doorWidth: Double = 44.0
    public static let doorHeight: Double = 64.0
    public static let gemPickupRadius: Double = 20.0
    public static let greenGemPickupRadius: Double = 25.0
}

// MARK: - Basic Math Primitives

public struct Vec2: Sendable, Codable, Equatable, Hashable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public static let zero = Vec2(0, 0)

    public static func + (lhs: Vec2, rhs: Vec2) -> Vec2 { Vec2(lhs.x + rhs.x, lhs.y + rhs.y) }
    public static func - (lhs: Vec2, rhs: Vec2) -> Vec2 { Vec2(lhs.x - rhs.x, lhs.y - rhs.y) }
    public static func * (lhs: Vec2, rhs: Double) -> Vec2 { Vec2(lhs.x * rhs, lhs.y * rhs) }

    public var length: Double { (x * x + y * y).squareRoot() }
    public func distance(to other: Vec2) -> Double { (self - other).length }
    public func interpolated(to target: Vec2, alpha: Double) -> Vec2 {
        Vec2(x + (target.x - x) * alpha, y + (target.y - y) * alpha)
    }
}

public struct GridCoord: Sendable, Codable, Equatable, Hashable {
    public var col: Int
    public var row: Int // 0 = bottom row, 27 = top row

    public init(col: Int, row: Int) {
        self.col = col
        self.row = row
    }

    public var bottomCenterWorld: Vec2 {
        Vec2((Double(col) + 0.5) * TempleConstants.tileSize, Double(row) * TempleConstants.tileSize)
    }

    public var centerWorld: Vec2 {
        Vec2((Double(col) + 0.5) * TempleConstants.tileSize, (Double(row) + 0.5) * TempleConstants.tileSize)
    }
}

public struct Rect2D: Sendable, Codable, Equatable, Hashable {
    public var x: Double // minX (left)
    public var y: Double // minY (bottom)
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public static func fromBottomCenter(_ bottomCenter: Vec2, width: Double, height: Double) -> Rect2D {
        Rect2D(x: bottomCenter.x - width * 0.5, y: bottomCenter.y, width: width, height: height)
    }

    public var minX: Double { x }
    public var maxX: Double { x + width }
    public var minY: Double { y }
    public var maxY: Double { y + height }
    public var center: Vec2 { Vec2(x + width * 0.5, y + height * 0.5) }
    public var bottomCenter: Vec2 { Vec2(x + width * 0.5, y) }

    public func intersects(_ other: Rect2D) -> Bool {
        minX < other.maxX && maxX > other.minX && minY < other.maxY && maxY > other.minY
    }

    public func contains(_ point: Vec2) -> Bool {
        point.x >= minX && point.x <= maxX && point.y >= minY && point.y <= maxY
    }

    public func insetBy(dx: Double, dy: Double) -> Rect2D {
        Rect2D(x: x + dx, y: y + dy, width: max(0, width - dx * 2), height: max(0, height - dy * 2))
    }
}

// MARK: - Characters, Inputs & Replay Frames

public enum CharacterElement: String, Sendable, Codable, Equatable, CaseIterable {
    case fireboy
    case watergirl
}

public struct PlayerInputBits: OptionSet, Sendable, Codable, Equatable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }

    public static let fireLeft   = PlayerInputBits(rawValue: 1 << 0)
    public static let fireRight  = PlayerInputBits(rawValue: 1 << 1)
    public static let fireJump   = PlayerInputBits(rawValue: 1 << 2)
    public static let waterLeft  = PlayerInputBits(rawValue: 1 << 3)
    public static let waterRight = PlayerInputBits(rawValue: 1 << 4)
    public static let waterJump  = PlayerInputBits(rawValue: 1 << 5)

    public var fireAxis: Double {
        let l = contains(.fireLeft) ? -1.0 : 0.0
        let r = contains(.fireRight) ? 1.0 : 0.0
        return l + r
    }

    public var waterAxis: Double {
        let l = contains(.waterLeft) ? -1.0 : 0.0
        let r = contains(.waterRight) ? 1.0 : 0.0
        return l + r
    }
}

public struct ReplaySegment: Sendable, Codable, Equatable {
    public var inputRawValue: UInt8
    public var durationTicks: Int

    public init(input: PlayerInputBits, durationTicks: Int) {
        self.inputRawValue = input.rawValue
        self.durationTicks = durationTicks
    }

    public var input: PlayerInputBits { PlayerInputBits(rawValue: inputRawValue) }
}

public struct GhostTwinFrame: Sendable, Codable, Equatable {
    public var firePosition: Vec2
    public var waterPosition: Vec2
    public var fireFacingRight: Bool
    public var waterFacingRight: Bool

    public init(firePosition: Vec2, waterPosition: Vec2, fireFacingRight: Bool, waterFacingRight: Bool) {
        self.firePosition = firePosition
        self.waterPosition = waterPosition
        self.fireFacingRight = fireFacingRight
        self.waterFacingRight = waterFacingRight
    }
}

// MARK: - Tiles, Slopes, Liquid Pools & Mechanisms

public enum TileKind: UInt8, Sendable, Codable, Equatable, CaseIterable {
    case empty = 0
    case stone = 1
    case slopeUpRight = 2          // 45° '/' bottom-left to top-right
    case slopeUpLeft = 3           // 45° '\' top-left to bottom-right
    case halfSlopeUpRightLow = 4   // 26.57° low half: y0+0 -> y0+16
    case halfSlopeUpRightHigh = 5  // 26.57° high half: y0+16 -> y0+32
    case halfSlopeUpLeftLow = 6    // 26.57° low half: y0+16 (left) <- y0+0 (right)
    case halfSlopeUpLeftHigh = 7   // 26.57° high half: y0+32 (left) <- y0+16 (right)
    case ceilingBevelLeft = 8      // Decorative/solid upper-left stone corner bevel
    case ceilingBevelRight = 9     // Decorative/solid upper-right stone corner bevel
    case oneWayPlatform = 10       // Thin stone/moss ledge passable from below
    case firePool = 11             // Recessed stone basin filled with glowing lava (kills Watergirl)
    case waterPool = 12            // Recessed stone basin filled with glowing water (kills Fireboy)
    case greenGooPool = 13         // Recessed stone basin filled with toxic green ooze (kills BOTH)

    public var isSolidFullBlock: Bool {
        self == .stone
    }

    public var isPool: Bool {
        self == .firePool || self == .waterPool || self == .greenGooPool
    }

    public var isFloorSlope: Bool {
        switch self {
        case .slopeUpRight, .slopeUpLeft,
             .halfSlopeUpRightLow, .halfSlopeUpRightHigh,
             .halfSlopeUpLeftLow, .halfSlopeUpLeftHigh:
            return true
        default:
            return false
        }
    }

    /// Surface height offset [0...32] within this tile at localX in [0...32], if walkable surface.
    public func surfaceOffset(atLocalX lx: Double) -> Double? {
        let clamped = min(max(lx, 0.0), TempleConstants.tileSize)
        let t = clamped / TempleConstants.tileSize
        switch self {
        case .stone, .oneWayPlatform:
            return TempleConstants.tileSize
        case .slopeUpRight:
            return clamped
        case .slopeUpLeft:
            return TempleConstants.tileSize - clamped
        case .halfSlopeUpRightLow:
            return t * 16.0
        case .halfSlopeUpRightHigh:
            return 16.0 + t * 16.0
        case .halfSlopeUpLeftLow:
            return (1.0 - t) * 16.0
        case .halfSlopeUpLeftHigh:
            return 16.0 + (1.0 - t) * 16.0
        case .firePool, .waterPool, .greenGooPool:
            // Recessed basin floor at 20u so immune character wades naturally & jumps right out
            return 20.0
        default:
            return nil
        }
    }
}

public enum MechanismColor: String, Sendable, Codable, Equatable, CaseIterable {
    case yellow
    case purple
    case red
    case blue
    case green
    case orange
    case cyan
    case white
}

public struct LeverSpec: Sendable, Codable, Equatable {
    public var id: String
    public var basePosition: Vec2 // Bottom-center resting on floor
    public var color: MechanismColor
    public var targetPlatformIDs: [String]
    public var initiallyOn: Bool

    public init(
        id: String,
        basePosition: Vec2,
        color: MechanismColor,
        targetPlatformIDs: [String],
        initiallyOn: Bool = false
    ) {
        self.id = id
        self.basePosition = basePosition
        self.color = color
        self.targetPlatformIDs = targetPlatformIDs
        self.initiallyOn = initiallyOn
    }
}

public struct PushButtonSpec: Sendable, Codable, Equatable {
    public var id: String
    public var basePosition: Vec2 // Bottom-center resting on floor
    public var color: MechanismColor
    public var targetPlatformIDs: [String]

    public init(
        id: String,
        basePosition: Vec2,
        color: MechanismColor,
        targetPlatformIDs: [String]
    ) {
        self.id = id
        self.basePosition = basePosition
        self.color = color
        self.targetPlatformIDs = targetPlatformIDs
    }
}

public enum PlatformActivationRule: String, Sendable, Codable, Equatable {
    case anyTriggerActive   // Standard OR-logic: any linked button held OR linked lever ON
    case allTriggersActive  // Cooperative AND-logic: all linked triggers active
    case oscillateAlways    // Continuous rhythmic shuttle between closedOrigin & openOrigin
    case oscillateWhenActive
}

public struct MovingPlatformSpec: Sendable, Codable, Equatable {
    public var id: String
    public var color: MechanismColor
    public var size: Vec2
    public var closedOrigin: Vec2 // Bottom-left when inactive
    public var openOrigin: Vec2   // Bottom-left when active
    public var speed: Double
    public var rule: PlatformActivationRule

    public init(
        id: String,
        color: MechanismColor,
        size: Vec2,
        closedOrigin: Vec2,
        openOrigin: Vec2,
        speed: Double = 115.0,
        rule: PlatformActivationRule = .anyTriggerActive
    ) {
        self.id = id
        self.color = color
        self.size = size
        self.closedOrigin = closedOrigin
        self.openOrigin = openOrigin
        self.speed = speed
        self.rule = rule
    }
}

public struct PushBoxSpec: Sendable, Codable, Equatable {
    public var id: String
    public var initialBottomCenter: Vec2

    public init(id: String, initialBottomCenter: Vec2) {
        self.id = id
        self.initialBottomCenter = initialBottomCenter
    }
}

public struct WindZoneSpec: Sendable, Codable, Equatable {
    public var id: String
    public var rect: Rect2D
    public var acceleration: Vec2 // e.g. Vec2(0, 1650) upward temple air shaft
    public var color: MechanismColor
    public var controlledByTriggerIDs: [String] // Empty = always active

    public init(
        id: String,
        rect: Rect2D,
        acceleration: Vec2 = Vec2(0, 1680),
        color: MechanismColor = .white,
        controlledByTriggerIDs: [String] = []
    ) {
        self.id = id
        self.rect = rect
        self.acceleration = acceleration
        self.color = color
        self.controlledByTriggerIDs = controlledByTriggerIDs
    }
}

public enum GemKind: String, Sendable, Codable, Equatable, CaseIterable {
    case fireRed
    case waterBlue
    case greenEmerald
}

public struct GemSpec: Sendable, Codable, Equatable {
    public var id: String
    public var kind: GemKind
    public var center: Vec2

    public init(id: String, kind: GemKind, center: Vec2) {
        self.id = id
        self.kind = kind
        self.center = center
    }
}

public struct TorchSpec: Sendable, Codable, Equatable {
    public var center: Vec2
    public var intensity: Double

    public init(center: Vec2, intensity: Double = 1.0) {
        self.center = center
        self.intensity = intensity
    }
}

// MARK: - 32-Level Temple Schema & Map Node Graph

public enum TempleLevelCategory: String, Sendable, Codable, Equatable, CaseIterable {
    case standard       // Hexagon node on Temple Map
    case simultaneous   // Triangle node on Temple Map (symmetric/mirrored speed puzzle)
    case greenDiamond   // Diamond node on Temple Map (vault with required giant Green Emerald)
}

public enum LevelGradeRank: String, Sendable, Codable, Equatable, Comparable {
    case none = "-"
    case rankC = "C"
    case rankB = "B"
    case rankA = "A"

    private var sortOrder: Int {
        switch self {
        case .none: return 0
        case .rankC: return 1
        case .rankB: return 2
        case .rankA: return 3
        }
    }

    public static func < (lhs: LevelGradeRank, rhs: LevelGradeRank) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

public struct TempleMapNodeSpec: Sendable, Codable, Equatable {
    public var levelID: Int // 1...32
    public var mapPosition: Vec2 // Normalized or 1280x900 canvas coordinates (x: 140...1140, y: 110...790)
    public var parentLevelIDs: [Int]

    public init(levelID: Int, mapPosition: Vec2, parentLevelIDs: [Int]) {
        self.levelID = levelID
        self.mapPosition = mapPosition
        self.parentLevelIDs = parentLevelIDs
    }
}

public struct LevelTutorialHint: Sendable, Codable, Equatable {
    public var position: Vec2
    public var text: String

    public init(position: Vec2, text: String) {
        self.position = position
        self.text = text
    }
}

public struct TempleLevelSpec: Sendable, Codable, Equatable {
    public var id: Int // 1...32
    public var title: String
    public var subtitle: String
    public var category: TempleLevelCategory
    public var parTimeA: Double // Seconds for Rank A (with all gems)
    public var parTimeB: Double // Seconds for Rank B
    public var tiles: [TileKind] // Count == 40 * 28 = 1120, row-major from row=0 (bottom) to row=27 (top)
    public var fireSpawn: Vec2   // Bottom-center
    public var waterSpawn: Vec2  // Bottom-center
    public var fireDoor: Vec2    // Bottom-center
    public var waterDoor: Vec2   // Bottom-center
    public var gems: [GemSpec]
    public var levers: [LeverSpec]
    public var buttons: [PushButtonSpec]
    public var platforms: [MovingPlatformSpec]
    public var crates: [PushBoxSpec]
    public var windZones: [WindZoneSpec]
    public var torches: [TorchSpec]
    public var hints: [LevelTutorialHint]
    public var demoClearScript: [ReplaySegment] // Optional built-in deterministic clear script

    public init(
        id: Int,
        title: String,
        subtitle: String,
        category: TempleLevelCategory,
        parTimeA: Double,
        parTimeB: Double,
        tiles: [TileKind],
        fireSpawn: Vec2,
        waterSpawn: Vec2,
        fireDoor: Vec2,
        waterDoor: Vec2,
        gems: [GemSpec],
        levers: [LeverSpec] = [],
        buttons: [PushButtonSpec] = [],
        platforms: [MovingPlatformSpec] = [],
        crates: [PushBoxSpec] = [],
        windZones: [WindZoneSpec] = [],
        torches: [TorchSpec] = [],
        hints: [LevelTutorialHint] = [],
        demoClearScript: [ReplaySegment] = []
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.category = category
        self.parTimeA = parTimeA
        self.parTimeB = parTimeB
        self.tiles = tiles
        self.fireSpawn = fireSpawn
        self.waterSpawn = waterSpawn
        self.fireDoor = fireDoor
        self.waterDoor = waterDoor
        self.gems = gems
        self.levers = levers
        self.buttons = buttons
        self.platforms = platforms
        self.crates = crates
        self.windZones = windZones
        self.torches = torches
        self.hints = hints
        self.demoClearScript = demoClearScript
    }

    @inline(__always)
    public func tile(col: Int, row: Int) -> TileKind {
        guard col >= 0, col < TempleConstants.gridCols, row >= 0, row < TempleConstants.gridRows else {
            return .stone // Out-of-bounds is solid temple wall
        }
        let idx = row * TempleConstants.gridCols + col
        guard idx >= 0 && idx < tiles.count else { return .stone }
        return tiles[idx]
    }
}

// MARK: - Live Runtime State (Mutated Deterministically at 120Hz)

public enum CharacterDeathCause: String, Sendable, Codable, Equatable {
    case waterHazard
    case fireHazard
    case greenGooHazard
    case crushed
}

public struct CharacterState: Sendable, Codable, Equatable {
    public var element: CharacterElement
    public var position: Vec2 // Bottom-center
    public var previousPosition: Vec2
    public var velocity: Vec2
    public var facingRight: Bool
    public var isGrounded: Bool
    public var isOnSlope: Bool
    public var slopeNormal: Vec2
    public var coyoteTimer: Double
    public var jumpBufferTimer: Double
    public var jumpHeld: Bool
    public var pushingCrate: Bool
    public var atMatchingDoor: Bool
    public var runCyclePhase: Double
    public var squashStretch: Vec2 // (scaleX, scaleY), springs smoothly back to (1, 1)
    public var hairWavePhase: Double
    public var deathCause: CharacterDeathCause?
    public var deathAnimTimer: Double
    public var ridingPlatformID: String?

    public init(element: CharacterElement, spawn: Vec2, facingRight: Bool = true) {
        self.element = element
        self.position = spawn
        self.previousPosition = spawn
        self.velocity = .zero
        self.facingRight = facingRight
        self.isGrounded = false
        self.isOnSlope = false
        self.slopeNormal = Vec2(0, 1)
        self.coyoteTimer = 0
        self.jumpBufferTimer = 0
        self.jumpHeld = false
        self.pushingCrate = false
        self.atMatchingDoor = false
        self.runCyclePhase = 0
        self.squashStretch = Vec2(1, 1)
        self.hairWavePhase = 0
        self.deathCause = nil
        self.deathAnimTimer = 0
        self.ridingPlatformID = nil
    }

    public var isAlive: Bool { deathCause == nil }

    public var collisionRect: Rect2D {
        Rect2D.fromBottomCenter(position, width: TempleConstants.characterWidth, height: TempleConstants.characterHeight)
    }

    public func interpolatedPosition(alpha: Double) -> Vec2 {
        previousPosition.interpolated(to: position, alpha: alpha)
    }
}

public struct LeverRuntimeState: Sendable, Codable, Equatable {
    public var spec: LeverSpec
    public var isOn: Bool
    public var handleAngle: Double // Smooth radians: -0.62 (OFF/left) ... +0.62 (ON/right)
    public var toggleCooldown: Double

    public init(spec: LeverSpec) {
        self.spec = spec
        self.isOn = spec.initiallyOn
        self.handleAngle = spec.initiallyOn ? 0.62 : -0.62
        self.toggleCooldown = 0
    }
}

public struct PushButtonRuntimeState: Sendable, Codable, Equatable {
    public var spec: PushButtonSpec
    public var isPressed: Bool
    public var depressAmount: Double // 0.0 (up) ... 1.0 (fully depressed)

    public init(spec: PushButtonSpec) {
        self.spec = spec
        self.isPressed = false
        self.depressAmount = 0.0
    }
}

public struct MovingPlatformRuntimeState: Sendable, Codable, Equatable {
    public var spec: MovingPlatformSpec
    public var origin: Vec2
    public var previousOrigin: Vec2
    public var frameDelta: Vec2
    public var isActivated: Bool
    public var oscillationForward: Bool

    public init(spec: MovingPlatformSpec) {
        self.spec = spec
        self.origin = spec.closedOrigin
        self.previousOrigin = spec.closedOrigin
        self.frameDelta = .zero
        self.isActivated = false
        self.oscillationForward = true
    }

    public var rect: Rect2D {
        Rect2D(x: origin.x, y: origin.y, width: spec.size.x, height: spec.size.y)
    }
}

public struct PushBoxRuntimeState: Sendable, Codable, Equatable {
    public var spec: PushBoxSpec
    public var position: Vec2 // Bottom-center
    public var previousPosition: Vec2
    public var velocity: Vec2
    public var isGrounded: Bool
    public var ridingPlatformID: String?

    public init(spec: PushBoxSpec) {
        self.spec = spec
        self.position = spec.initialBottomCenter
        self.previousPosition = spec.initialBottomCenter
        self.velocity = .zero
        self.isGrounded = false
        self.ridingPlatformID = nil
    }

    public var rect: Rect2D {
        Rect2D.fromBottomCenter(position, width: TempleConstants.crateSize, height: TempleConstants.crateSize)
    }
}

public struct GemRuntimeState: Sendable, Codable, Equatable {
    public var spec: GemSpec
    public var isCollected: Bool
    public var collectAnimProgress: Double // 0.0 -> 1.0 sparkle burst after pickup

    public init(spec: GemSpec) {
        self.spec = spec
        self.isCollected = false
        self.collectAnimProgress = 0.0
    }
}

public enum VisualParticleKind: String, Sendable, Codable, Equatable {
    case fireEmber
    case waterBubble
    case toxicBubble
    case steamPuff
    case gemSparkle
    case crateDust
    case doorRuneGlow
    case victoryConfetti
}

public struct VisualParticle: Sendable, Codable, Equatable {
    public var kind: VisualParticleKind
    public var position: Vec2
    public var velocity: Vec2
    public var age: Double
    public var lifetime: Double
    public var size: Double
    public var colorSeed: UInt32

    public init(
        kind: VisualParticleKind,
        position: Vec2,
        velocity: Vec2,
        age: Double = 0,
        lifetime: Double = 0.75,
        size: Double = 5.0,
        colorSeed: UInt32 = 0
    ) {
        self.kind = kind
        self.position = position
        self.velocity = velocity
        self.age = age
        self.lifetime = lifetime
        self.size = size
        self.colorSeed = colorSeed
    }
}

public enum WorldPlayStatus: String, Sendable, Codable, Equatable {
    case playing
    case dying      // Brief 0.55s steam/evaporation animation (instant R/Space/Enter skip supported!)
    case failed
    case doorOpening
    case completed
}

// MARK: - Audio Cue Events

public enum TempleAudioCue: String, Sendable, Codable, Equatable, CaseIterable {
    case jumpFireboy
    case jumpWatergirl
    case pickupFireGem
    case pickupWaterGem
    case pickupGreenDiamond
    case leverToggle
    case buttonPress
    case buttonRelease
    case platformSlideTick
    case crateScrape
    case hazardSteamDeath
    case doorStoneOpen
    case levelVictoryFanfare
    case uiStoneClick
}

// MARK: - Storage, Progress & Verification Models

public struct LevelProgressRecord: Sendable, Codable, Equatable {
    public var levelID: Int
    public var completed: Bool
    public var bestTimeSeconds: Double?
    public var bestGemsCollected: Int
    public var totalGems: Int
    public var bestRank: LevelGradeRank
    public var attempts: Int
    public var clears: Int

    public init(
        levelID: Int,
        completed: Bool = false,
        bestTimeSeconds: Double? = nil,
        bestGemsCollected: Int = 0,
        totalGems: Int = 0,
        bestRank: LevelGradeRank = .none,
        attempts: Int = 0,
        clears: Int = 0
    ) {
        self.levelID = levelID
        self.completed = completed
        self.bestTimeSeconds = bestTimeSeconds
        self.bestGemsCollected = bestGemsCollected
        self.totalGems = totalGems
        self.bestRank = bestRank
        self.attempts = attempts
        self.clears = clears
    }
}

public struct StoredGhostReplay: Sendable, Codable, Equatable {
    public var levelID: Int
    public var clearTimeSeconds: Double
    public var rank: LevelGradeRank
    public var segments: [ReplaySegment]

    public init(levelID: Int, clearTimeSeconds: Double, rank: LevelGradeRank, segments: [ReplaySegment]) {
        self.levelID = levelID
        self.clearTimeSeconds = clearTimeSeconds
        self.rank = rank
        self.segments = segments
    }
}

public struct LevelVerificationReport: Sendable, Codable, Equatable {
    public var levelID: Int
    public var title: String
    public var category: TempleLevelCategory
    public var passed: Bool
    public var fireGems: Int
    public var waterGems: Int
    public var greenGems: Int
    public var mechanismCount: Int
    public var reachableAreaTiles: Int
    public var issues: [String]

    public init(
        levelID: Int,
        title: String,
        category: TempleLevelCategory,
        passed: Bool,
        fireGems: Int,
        waterGems: Int,
        greenGems: Int,
        mechanismCount: Int,
        reachableAreaTiles: Int,
        issues: [String]
    ) {
        self.levelID = levelID
        self.title = title
        self.category = category
        self.passed = passed
        self.fireGems = fireGems
        self.waterGems = waterGems
        self.greenGems = greenGems
        self.mechanismCount = mechanismCount
        self.reachableAreaTiles = reachableAreaTiles
        self.issues = issues
    }
}

public struct SimulationRunResult: Sendable, Codable, Equatable {
    public var levelID: Int
    public var title: String
    public var status: WorldPlayStatus
    public var ticksExecuted: Int
    public var elapsedSeconds: Double
    public var fireGemsCollected: Int
    public var waterGemsCollected: Int
    public var greenGemsCollected: Int
    public var totalGems: Int
    public var rank: LevelGradeRank
    public var fireFinalPosition: Vec2
    public var waterFinalPosition: Vec2
    public var deathCause: CharacterDeathCause?

    public init(
        levelID: Int,
        title: String,
        status: WorldPlayStatus,
        ticksExecuted: Int,
        elapsedSeconds: Double,
        fireGemsCollected: Int,
        waterGemsCollected: Int,
        greenGemsCollected: Int,
        totalGems: Int,
        rank: LevelGradeRank,
        fireFinalPosition: Vec2,
        waterFinalPosition: Vec2,
        deathCause: CharacterDeathCause?
    ) {
        self.levelID = levelID
        self.title = title
        self.status = status
        self.ticksExecuted = ticksExecuted
        self.elapsedSeconds = elapsedSeconds
        self.fireGemsCollected = fireGemsCollected
        self.waterGemsCollected = waterGemsCollected
        self.greenGemsCollected = greenGemsCollected
        self.totalGems = totalGems
        self.rank = rank
        self.fireFinalPosition = fireFinalPosition
        self.waterFinalPosition = waterFinalPosition
        self.deathCause = deathCause
    }
}

// MARK: - UI Screen Modes & Hit-Testing Contract

public enum AppScreenMode: Sendable, Equatable {
    case title
    case templeMap
    case playing(levelID: Int)
    case paused(levelID: Int)
    case victory(levelID: Int)
    case gameOver(levelID: Int)
}

public enum UIInteractiveAction: Sendable, Equatable, Hashable {
    case startGame
    case toggleMusic
    case toggleSFX
    case backToTitle
    case toggleUnlockAllPractice
    case selectLevel(Int)
    case pauseGame
    case resumeGame
    case restartLevel
    case returnToMap
    case nextLevel
    case toggleGhost
}

public struct UIHitRegion: Sendable, Equatable {
    public var rect: Rect2D
    public var action: UIInteractiveAction
    public var label: String

    public init(rect: Rect2D, action: UIInteractiveAction, label: String) {
        self.rect = rect
        self.action = action
        self.label = label
    }
}

public struct AppPresentationState: Sendable {
    public var screenMode: AppScreenMode
    public var animationTime: Double
    public var musicEnabled: Bool
    public var sfxEnabled: Bool
    public var ghostEnabled: Bool
    public var unlockAllPractice: Bool
    public var selectedLevelID: Int
    public var hoveredAction: UIInteractiveAction?
    public var hoveredLevelID: Int?
    public var progressByLevel: [Int: LevelProgressRecord]
    public var interpolationAlpha: Double

    public init(
        screenMode: AppScreenMode = .title,
        animationTime: Double = 0.0,
        musicEnabled: Bool = true,
        sfxEnabled: Bool = true,
        ghostEnabled: Bool = true,
        unlockAllPractice: Bool = false,
        selectedLevelID: Int = 1,
        hoveredAction: UIInteractiveAction? = nil,
        hoveredLevelID: Int? = nil,
        progressByLevel: [Int: LevelProgressRecord] = [:],
        interpolationAlpha: Double = 1.0
    ) {
        self.screenMode = screenMode
        self.animationTime = animationTime
        self.musicEnabled = musicEnabled
        self.sfxEnabled = sfxEnabled
        self.ghostEnabled = ghostEnabled
        self.unlockAllPractice = unlockAllPractice
        self.selectedLevelID = selectedLevelID
        self.hoveredAction = hoveredAction
        self.hoveredLevelID = hoveredLevelID
        self.progressByLevel = progressByLevel
        self.interpolationAlpha = interpolationAlpha
    }
}
