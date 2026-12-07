import Foundation

// MARK: - NES Hardware & Timing Constants

public enum NESConstants {
    public static let screenWidth: Int = 256
    public static let screenHeight: Int = 240
    public static let tileSize: Int = 16
    public static let visibleCols: Int = 16
    public static let visibleRows: Int = 15
    public static let tickRate: Double = 60.0988
    public static let tickDuration: Double = 1.0 / 60.0988
    /// 24 NES frames (~0.4s) per 1 game timer unit in SMB1
    public static let framesPerTimerTick: Int = 24
    /// 2.2 seconds intro screen (~132 frames)
    public static let levelIntroFrames: Int = 132
}

// MARK: - Little-Endian RGBA8 Pixel Packing (Zero Channel-Swap Ambiguity)

public enum NESColor {
    /// Packs RGBA bytes so memory layout on little-endian arm64/x86_64 is [R, G, B, A],
    /// matching CGImageAlphaInfo.premultipliedLast / MTLPixelFormat.rgba8Unorm directly.
    @inline(__always)
    public static func pack(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) -> UInt32 {
        return UInt32(r) | (UInt32(g) << 8) | (UInt32(b) << 16) | (UInt32(a) << 24)
    }

    @inline(__always)
    public static func hex(_ rgb: UInt32, alpha: UInt8 = 255) -> UInt32 {
        let r = UInt8((rgb >> 16) & 0xFF)
        let g = UInt8((rgb >> 8) & 0xFF)
        let b = UInt8(rgb & 0xFF)
        return pack(r: r, g: g, b: b, a: alpha)
    }

    @inline(__always)
    public static func unpack(_ pixel: UInt32) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8) {
        return (
            UInt8(pixel & 0xFF),
            UInt8((pixel >> 8) & 0xFF),
            UInt8((pixel >> 16) & 0xFF),
            UInt8((pixel >> 24) & 0xFF)
        )
    }

    public static let transparent: UInt32 = 0
}

// MARK: - Geometry & Level Identifiers

public struct GridPoint: Sendable, Codable, Hashable {
    public var col: Int
    public var row: Int

    public init(col: Int, row: Int) {
        self.col = col
        self.row = row
    }
}

public struct AABB: Sendable, Codable, Hashable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    @inline(__always)
    public func intersects(_ other: AABB) -> Bool {
        return x < other.x + other.width &&
               x + width > other.x &&
               y < other.y + other.height &&
               y + height > other.y
    }
}

public struct LevelID: Sendable, Codable, Hashable, Comparable, CustomStringConvertible {
    public let world: Int
    public let stage: Int

    public init(world: Int, stage: Int) {
        self.world = max(1, min(8, world))
        self.stage = max(1, min(4, stage))
    }

    public init?(code: String) {
        let parts = code.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "-")
        guard parts.count == 2,
              let w = Int(parts[0]), (1...8).contains(w),
              let s = Int(parts[1]), (1...4).contains(s) else {
            return nil
        }
        self.world = w
        self.stage = s
    }

    public var code: String { "\(world)-\(stage)" }
    public var description: String { code }
    public var linearIndex: Int { (world - 1) * 4 + (stage - 1) }

    public var next: LevelID? {
        let idx = linearIndex + 1
        guard idx < 32 else { return nil }
        return LevelID(world: (idx / 4) + 1, stage: (idx % 4) + 1)
    }

    public var previous: LevelID? {
        let idx = linearIndex - 1
        guard idx >= 0 else { return nil }
        return LevelID(world: (idx / 4) + 1, stage: (idx % 4) + 1)
    }

    public static func < (lhs: LevelID, rhs: LevelID) -> Bool {
        lhs.linearIndex < rhs.linearIndex
    }

    public static let all32: [LevelID] = (1...8).flatMap { w in
        (1...4).map { s in LevelID(world: w, stage: s) }
    }

    public static let w1_1 = LevelID(world: 1, stage: 1)
    public static let w1_2 = LevelID(world: 1, stage: 2)
    public static let w1_3 = LevelID(world: 1, stage: 3)
    public static let w1_4 = LevelID(world: 1, stage: 4)
    public static let w2_1 = LevelID(world: 2, stage: 1)
    public static let w2_2 = LevelID(world: 2, stage: 2)
    public static let w2_3 = LevelID(world: 2, stage: 3)
    public static let w2_4 = LevelID(world: 2, stage: 4)
    public static let w3_1 = LevelID(world: 3, stage: 1)
    public static let w3_2 = LevelID(world: 3, stage: 2)
    public static let w3_3 = LevelID(world: 3, stage: 3)
    public static let w3_4 = LevelID(world: 3, stage: 4)
    public static let w4_1 = LevelID(world: 4, stage: 1)
    public static let w4_2 = LevelID(world: 4, stage: 2)
    public static let w4_3 = LevelID(world: 4, stage: 3)
    public static let w4_4 = LevelID(world: 4, stage: 4)
    public static let w5_1 = LevelID(world: 5, stage: 1)
    public static let w5_2 = LevelID(world: 5, stage: 2)
    public static let w5_3 = LevelID(world: 5, stage: 3)
    public static let w5_4 = LevelID(world: 5, stage: 4)
    public static let w6_1 = LevelID(world: 6, stage: 1)
    public static let w6_2 = LevelID(world: 6, stage: 2)
    public static let w6_3 = LevelID(world: 6, stage: 3)
    public static let w6_4 = LevelID(world: 6, stage: 4)
    public static let w7_1 = LevelID(world: 7, stage: 1)
    public static let w7_2 = LevelID(world: 7, stage: 2)
    public static let w7_3 = LevelID(world: 7, stage: 3)
    public static let w7_4 = LevelID(world: 7, stage: 4)
    public static let w8_1 = LevelID(world: 8, stage: 1)
    public static let w8_2 = LevelID(world: 8, stage: 2)
    public static let w8_3 = LevelID(world: 8, stage: 3)
    public static let w8_4 = LevelID(world: 8, stage: 4)
}

// MARK: - Input Buttons

public struct InputButtons: OptionSet, Sendable, Codable, Hashable {
    public let rawValue: UInt16

    public init(rawValue: UInt16) {
        self.rawValue = rawValue
    }

    public static let left   = InputButtons(rawValue: 1 << 0)
    public static let right  = InputButtons(rawValue: 1 << 1)
    public static let up     = InputButtons(rawValue: 1 << 2)
    public static let down   = InputButtons(rawValue: 1 << 3)
    public static let jump   = InputButtons(rawValue: 1 << 4) // NES A
    public static let run    = InputButtons(rawValue: 1 << 5) // NES B (Sprint / Fireball)
    public static let start  = InputButtons(rawValue: 1 << 6) // Enter / Start
    public static let select = InputButtons(rawValue: 1 << 7) // Tab / Select
    public static let pause  = InputButtons(rawValue: 1 << 8) // Esc
}

// MARK: - Level Themes & Tiles

public enum LevelTheme: String, Sendable, Codable, CaseIterable {
    case overworld
    case overworldNight
    case underground
    case athletic
    case athleticNight
    case snow
    case snowNight
    case castle
    case underwater
}

public enum BackgroundScenery: String, Sendable, Codable, CaseIterable {
    case hillsAndClouds
    case treesAndFences
    case snowTrees
    case cloudsOnly
    case castleInterior
    case underwaterCoral
    case none
}

public enum TileKind: UInt8, Sendable, Codable, CaseIterable {
    case empty = 0
    case ground
    case brick
    case hardBlock
    case questionCoin
    case questionPowerUp
    case questionStar
    case questionOneUp
    case brickMultiCoin
    case brickPowerUp
    case brickStar
    case brickOneUp
    case brickVine
    case hiddenCoin
    case hiddenOneUp
    case usedBlock

    // Vertical & Horizontal Pipes
    case pipeTopLeft
    case pipeTopRight
    case pipeBodyLeft
    case pipeBodyRight
    case sidePipeTopLeft
    case sidePipeTopRight
    case sidePipeBottomLeft
    case sidePipeBottomRight

    // Flagpole & Castle
    case flagpoleTop
    case flagpoleShaft
    case castleBrick
    case castleBattlement
    case castleWindowLeft
    case castleWindowRight
    case castleDoorTop
    case castleDoorBottom

    // Bridges, Bowser & Lava
    case bridge
    case bridgeRail
    case bowserBridge
    case bridgeChain
    case axe
    case lavaTop
    case lavaBody

    // Underwater & Treetop / Mushroom Platforms
    case underwaterGround
    case coral
    case treetopLeft
    case treetopMid
    case treetopRight
    case treeTrunk
    case mushroomPlatLeft
    case mushroomPlatMid
    case mushroomPlatRight
    case mushroomStem
    case cloudPlat

    // Spring & Bullet Bill Cannon
    case springTop
    case springBottom
    case cannonTop
    case cannonMid
    case cannonBase

    // Static Collectibles in Grid
    case coinTile

    public var isSolidFromTopAndSides: Bool {
        switch self {
        case .empty, .hiddenCoin, .hiddenOneUp, .flagpoleTop, .flagpoleShaft,
             .castleWindowLeft, .castleWindowRight, .castleDoorTop, .castleDoorBottom,
             .bridgeRail, .bridgeChain, .axe, .lavaTop, .lavaBody, .treeTrunk, .mushroomStem,
             .coinTile:
            return false
        default:
            return true
        }
    }

    public var isBumpable: Bool {
        switch self {
        case .brick, .questionCoin, .questionPowerUp, .questionStar, .questionOneUp,
             .brickMultiCoin, .brickPowerUp, .brickStar, .brickOneUp, .brickVine,
             .hiddenCoin, .hiddenOneUp:
            return true
        default:
            return false
        }
    }
}

// MARK: - Mario State

public enum MarioForm: Int, Sendable, Codable, CaseIterable {
    case small = 0
    case superMario = 1
    case fire = 2
}

public enum MarioPose: String, Sendable, Codable, CaseIterable {
    case idle
    case walk1
    case walk2
    case walk3
    case skid
    case jump
    case crouch
    case climb1
    case climb2
    case swim1
    case swim2
    case swim3
    case throwFire
    case dead
    case transforming
}

public enum FacingDirection: Int, Sendable, Codable {
    case left = -1
    case right = 1
}

public struct MarioState: Sendable, Codable, Equatable {
    /// Top-left bounding box coordinate in world pixels (240px screen height)
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var form: MarioForm
    public var pose: MarioPose
    public var facing: FacingDirection
    public var onGround: Bool
    public var isSkidding: Bool
    public var isCrouching: Bool
    public var starTimer: Int
    public var invincibleTimer: Int
    public var fireThrowTimer: Int
    public var runAnimAccumulator: Double
    public var stompChain: Int
    public var visible: Bool

    public init(
        x: Double = 40,
        y: Double = 192,
        vx: Double = 0,
        vy: Double = 0,
        form: MarioForm = .small,
        pose: MarioPose = .idle,
        facing: FacingDirection = .right,
        onGround: Bool = true,
        isSkidding: Bool = false,
        isCrouching: Bool = false,
        starTimer: Int = 0,
        invincibleTimer: Int = 0,
        fireThrowTimer: Int = 0,
        runAnimAccumulator: Double = 0,
        stompChain: Int = 0,
        visible: Bool = true
    ) {
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.form = form
        self.pose = pose
        self.facing = facing
        self.onGround = onGround
        self.isSkidding = isSkidding
        self.isCrouching = isCrouching
        self.starTimer = starTimer
        self.invincibleTimer = invincibleTimer
        self.fireThrowTimer = fireThrowTimer
        self.runAnimAccumulator = runAnimAccumulator
        self.stompChain = stompChain
        self.visible = visible
    }

    public var hitboxHeight: Double {
        if form == .small || isCrouching { return 16.0 }
        return 32.0
    }

    public var hitbox: AABB {
        AABB(x: x + 2, y: y, width: 12, height: hitboxHeight)
    }
}

// MARK: - Enemies, Items, Projectiles, Platforms & Visual Effects

public enum EnemyKind: String, Sendable, Codable, CaseIterable {
    case goomba
    case koopaGreen
    case koopaRed
    case paratroopaGreen
    case paratroopaRed
    case buzzyBeetle
    case piranhaPlant
    case hammerBro
    case lakitu
    case spiny
    case spinyEgg
    case bulletBill
    case blooper
    case cheepRed
    case cheepGrey
    case podobo
    case fireBarClockwise
    case fireBarCounterClockwise
    case bowser
    case toad
    case princess
}

public enum EnemyPhase: String, Sendable, Codable {
    case walking
    case shellIdle
    case shellSpinning
    case shellReviving
    case hopping
    case flyingVertical
    case flyingHorizontal
    case emerging
    case hiddenInPipe
    case retracting
    case throwing
    case squished
    case flippedDead
    case idle
}

public struct EnemySpawn: Sendable, Codable, Hashable {
    public var kind: EnemyKind
    public var col: Double
    public var row: Double
    /// Optional parameter (e.g. firebar length in fireballs = 6, Bowser true identity, patrol range)
    public var param: Int

    public init(kind: EnemyKind, col: Double, row: Double, param: Int = 0) {
        self.kind = kind
        self.col = col
        self.row = row
        self.param = param
    }
}

public struct EnemyEntity: Sendable, Codable, Identifiable, Equatable {
    public var id: Int
    public var kind: EnemyKind
    public var phase: EnemyPhase
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var facing: FacingDirection
    public var animFrame: Int
    public var timer: Int
    public var hp: Int
    public var anchorX: Double
    public var anchorY: Double
    public var angle: Double
    public var param: Int
    public var activated: Bool
    public var alive: Bool

    public init(
        id: Int,
        kind: EnemyKind,
        phase: EnemyPhase = .walking,
        x: Double,
        y: Double,
        vx: Double = -0.5,
        vy: Double = 0,
        facing: FacingDirection = .left,
        animFrame: Int = 0,
        timer: Int = 0,
        hp: Int = 1,
        anchorX: Double = 0,
        anchorY: Double = 0,
        angle: Double = 0,
        param: Int = 0,
        activated: Bool = false,
        alive: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.phase = phase
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.facing = facing
        self.animFrame = animFrame
        self.timer = timer
        self.hp = hp
        self.anchorX = anchorX
        self.anchorY = anchorY
        self.angle = angle
        self.param = param
        self.activated = activated
        self.alive = alive
    }

    public var width: Double {
        switch kind {
        case .bowser: return 32
        default: return 16
        }
    }

    public var height: Double {
        switch kind {
        case .koopaGreen, .koopaRed, .paratroopaGreen, .paratroopaRed:
            return (phase == .shellIdle || phase == .shellSpinning || phase == .shellReviving) ? 16 : 24
        case .piranhaPlant, .hammerBro, .lakitu, .blooper, .toad, .princess:
            return 24
        case .bowser:
            return 32
        default:
            return 16
        }
    }
}

public enum ItemKind: String, Sendable, Codable, CaseIterable {
    case superMushroom
    case fireFlower
    case oneUpMushroom
    case starman
    case emergingCoin
    case staticCoin
    case vine
}

public struct ItemEntity: Sendable, Codable, Identifiable, Equatable {
    public var id: Int
    public var kind: ItemKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var spawnOriginY: Double
    public var emerging: Bool
    public var animFrame: Int
    public var timer: Int
    public var alive: Bool

    public init(
        id: Int,
        kind: ItemKind,
        x: Double,
        y: Double,
        vx: Double = 0,
        vy: Double = 0,
        spawnOriginY: Double = 0,
        emerging: Bool = true,
        animFrame: Int = 0,
        timer: Int = 0,
        alive: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.spawnOriginY = spawnOriginY
        self.emerging = emerging
        self.animFrame = animFrame
        self.timer = timer
        self.alive = alive
    }
}

public enum ProjectileKind: String, Sendable, Codable {
    case marioFireball
    case hammer
    case bowserFlame
}

public struct ProjectileEntity: Sendable, Codable, Identifiable, Equatable {
    public var id: Int
    public var kind: ProjectileKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var targetY: Double
    public var animFrame: Int
    public var timer: Int
    public var alive: Bool

    public init(
        id: Int,
        kind: ProjectileKind,
        x: Double,
        y: Double,
        vx: Double,
        vy: Double,
        targetY: Double = 0,
        animFrame: Int = 0,
        timer: Int = 0,
        alive: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.targetY = targetY
        self.animFrame = animFrame
        self.timer = timer
        self.alive = alive
    }
}

public enum PlatformKind: String, Sendable, Codable {
    case elevatorUp
    case elevatorDown
    case oscillatingVertical
    case oscillatingHorizontal
    case falling
    case balanceLift
    case cloudRide
}

public struct PlatformSpawn: Sendable, Codable, Hashable {
    public var kind: PlatformKind
    public var col: Double
    public var row: Double
    public var widthSegments: Int // each segment is 8px or 16px (widthPixels = widthSegments * 16)
    public var minPos: Double
    public var maxPos: Double
    public var phase: Double
    public var linkedIndex: Int?

    public init(
        kind: PlatformKind,
        col: Double,
        row: Double,
        widthSegments: Int = 3,
        minPos: Double = 32,
        maxPos: Double = 208,
        phase: Double = 0,
        linkedIndex: Int? = nil
    ) {
        self.kind = kind
        self.col = col
        self.row = row
        self.widthSegments = widthSegments
        self.minPos = minPos
        self.maxPos = maxPos
        self.phase = phase
        self.linkedIndex = linkedIndex
    }
}

public struct MovingPlatform: Sendable, Codable, Identifiable, Equatable {
    public var id: Int
    public var kind: PlatformKind
    public var x: Double
    public var y: Double
    public var width: Double
    public var vx: Double
    public var vy: Double
    public var minPos: Double
    public var maxPos: Double
    public var phase: Double
    public var linkedID: Int?

    public init(
        id: Int,
        kind: PlatformKind,
        x: Double,
        y: Double,
        width: Double,
        vx: Double = 0,
        vy: Double = 0,
        minPos: Double = 32,
        maxPos: Double = 208,
        phase: Double = 0,
        linkedID: Int? = nil
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.width = width
        self.vx = vx
        self.vy = vy
        self.minPos = minPos
        self.maxPos = maxPos
        self.phase = phase
        self.linkedID = linkedID
    }
}

public enum VisualEffectKind: String, Sendable, Codable {
    case brickDebris
    case scorePopup
    case oneUpPopup
    case coinSparkle
    case firework
    case fireballPop
    case bumpedTile
}

public struct VisualEffect: Sendable, Codable, Identifiable, Equatable {
    public var id: Int
    public var kind: VisualEffectKind
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var value: Int
    public var tileKind: TileKind?
    public var timer: Int
    public var maxTimer: Int

    public init(
        id: Int,
        kind: VisualEffectKind,
        x: Double,
        y: Double,
        vx: Double = 0,
        vy: Double = 0,
        value: Int = 0,
        tileKind: TileKind? = nil,
        timer: Int = 0,
        maxTimer: Int = 30
    ) {
        self.id = id
        self.kind = kind
        self.x = x
        self.y = y
        self.vx = vx
        self.vy = vy
        self.value = value
        self.tileKind = tileKind
        self.timer = timer
        self.maxTimer = maxTimer
    }
}

// MARK: - Level Schema, Pipes, Warps, Mazes & SubAreas

public enum PipeDirection: String, Sendable, Codable {
    case down
    case right
    case up
    case none
}

public struct PipeTrigger: Sendable, Codable, Hashable {
    public var col: Int
    public var row: Int
    public var entryDirection: PipeDirection
    /// Target subArea ID within same level (nil = return to main area if exitLevel is nil)
    public var destinationSubArea: Int?
    public var exitLevel: LevelID?
    public var exitCol: Double
    public var exitRow: Double
    public var exitDirection: PipeDirection
    /// If non-nil (e.g. 4, 3, 2 in 1-2 or 8, 6, 7, 5 in 4-2), warps directly to World N-1!
    public var warpWorld: Int?

    public init(
        col: Int,
        row: Int,
        entryDirection: PipeDirection,
        destinationSubArea: Int? = nil,
        exitLevel: LevelID? = nil,
        exitCol: Double = 3,
        exitRow: Double = 11,
        exitDirection: PipeDirection = .none,
        warpWorld: Int? = nil
    ) {
        self.col = col
        self.row = row
        self.entryDirection = entryDirection
        self.destinationSubArea = destinationSubArea
        self.exitLevel = exitLevel
        self.exitCol = exitCol
        self.exitRow = exitRow
        self.exitDirection = exitDirection
        self.warpWorld = warpWorld
    }
}

public struct MazeCheckpoint: Sendable, Codable, Hashable {
    public var checkCol: Int
    public var minRow: Int
    public var maxRow: Int
    public var loopBackCol: Int

    public init(checkCol: Int, minRow: Int, maxRow: Int, loopBackCol: Int) {
        self.checkCol = checkCol
        self.minRow = minRow
        self.maxRow = maxRow
        self.loopBackCol = loopBackCol
    }
}

public struct TextBanner: Sendable, Codable, Hashable {
    public var col: Int
    public var row: Int
    public var text: String

    public init(col: Int, row: Int, text: String) {
        self.col = col
        self.row = row
        self.text = text
    }
}

public enum DecorationKind: String, Sendable, Codable, CaseIterable {
    case cloudSmall
    case cloudMedium
    case cloudLarge
    case hillSmall
    case hillLarge
    case bushSmall
    case bushMedium
    case bushLarge
    case fence
    case treeSmall
    case treeLarge
}

public struct BackgroundDecoration: Sendable, Codable, Hashable {
    public var kind: DecorationKind
    public var col: Int
    public var row: Int

    public init(kind: DecorationKind, col: Int, row: Int) {
        self.kind = kind
        self.col = col
        self.row = row
    }
}

public struct SubAreaDefinition: Sendable, Codable {
    public var id: Int
    public var theme: LevelTheme
    public var scenery: BackgroundScenery
    public var widthCols: Int
    public var heightRows: Int
    public var startCol: Double
    public var startRow: Double
    public var cameraLocked: Bool
    public var tiles: [TileKind]
    public var enemies: [EnemySpawn]
    public var platforms: [PlatformSpawn]
    public var pipes: [PipeTrigger]
    public var banners: [TextBanner]
    /// If Mario falls off a cloud bonus sky sub-area, drop back to main area at this col/row
    public var fallExitCol: Double?

    public init(
        id: Int,
        theme: LevelTheme,
        scenery: BackgroundScenery = .none,
        widthCols: Int = 16,
        heightRows: Int = 15,
        startCol: Double = 2,
        startRow: Double = 2,
        cameraLocked: Bool = true,
        tiles: [TileKind],
        enemies: [EnemySpawn] = [],
        platforms: [PlatformSpawn] = [],
        pipes: [PipeTrigger] = [],
        banners: [TextBanner] = [],
        fallExitCol: Double? = nil
    ) {
        self.id = id
        self.theme = theme
        self.scenery = scenery
        self.widthCols = widthCols
        self.heightRows = heightRows
        self.startCol = startCol
        self.startRow = startRow
        self.cameraLocked = cameraLocked
        self.tiles = tiles
        self.enemies = enemies
        self.platforms = platforms
        self.pipes = pipes
        self.banners = banners
        self.fallExitCol = fallExitCol
    }
}

public struct LevelDefinition: Sendable, Codable {
    public var id: LevelID
    public var title: String
    public var theme: LevelTheme
    public var scenery: BackgroundScenery
    public var timeLimit: Int
    public var widthCols: Int
    public var heightRows: Int
    public var startCol: Double
    public var startRow: Double
    public var checkpointCol: Int
    public var flagpoleCol: Int?
    public var castleCol: Int?
    public var axeCol: Int?
    /// Row-major `row * widthCols + col` (row 0 = top sky, row 13..14 = standard ground)
    public var tiles: [TileKind]
    public var decorations: [BackgroundDecoration]
    public var enemies: [EnemySpawn]
    public var platforms: [PlatformSpawn]
    public var pipes: [PipeTrigger]
    /// Vine target subArea ID when a `.brickVine` is bumped
    public var vineSubAreaID: Int?
    public var mazeCheckpoints: [MazeCheckpoint]
    public var banners: [TextBanner]
    public var subAreas: [SubAreaDefinition]

    public init(
        id: LevelID,
        title: String = "",
        theme: LevelTheme,
        scenery: BackgroundScenery,
        timeLimit: Int = 400,
        widthCols: Int,
        heightRows: Int = 15,
        startCol: Double = 2.5,
        startRow: Double = 12.0,
        checkpointCol: Int = 80,
        flagpoleCol: Int? = nil,
        castleCol: Int? = nil,
        axeCol: Int? = nil,
        tiles: [TileKind],
        decorations: [BackgroundDecoration] = [],
        enemies: [EnemySpawn] = [],
        platforms: [PlatformSpawn] = [],
        pipes: [PipeTrigger] = [],
        vineSubAreaID: Int? = nil,
        mazeCheckpoints: [MazeCheckpoint] = [],
        banners: [TextBanner] = [],
        subAreas: [SubAreaDefinition] = []
    ) {
        self.id = id
        self.title = title.isEmpty ? "WORLD \(id.code)" : title
        self.theme = theme
        self.scenery = scenery
        self.timeLimit = timeLimit
        self.widthCols = widthCols
        self.heightRows = heightRows
        self.startCol = startCol
        self.startRow = startRow
        self.checkpointCol = checkpointCol
        self.flagpoleCol = flagpoleCol
        self.castleCol = castleCol
        self.axeCol = axeCol
        self.tiles = tiles
        self.decorations = decorations
        self.enemies = enemies
        self.platforms = platforms
        self.pipes = pipes
        self.vineSubAreaID = vineSubAreaID
        self.mazeCheckpoints = mazeCheckpoints
        self.banners = banners
        self.subAreas = subAreas
    }

    @inline(__always)
    public func tileAt(col: Int, row: Int) -> TileKind {
        guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return .empty }
        return tiles[row * widthCols + col]
    }
}

// MARK: - Scene Mode, Audio, Save State & Frame Snapshot

public enum GameSceneMode: String, Sendable, Codable, CaseIterable {
    case titleScreen
    case levelIntro
    case playing
    case transformFreeze
    case pipeTransition
    case vineClimbing
    case dying
    case flagpoleSequence
    case bowserDefeatSequence
    case princessEnding
    case timeUp
    case gameOver
    case paused
}

public enum AudioTrack: String, Sendable, Codable, CaseIterable {
    case none
    case overworld
    case underground
    case underwater
    case castle
    case starman
    case levelClear
    case castleClear
    case worldClearEnding
    case playerDown
    case gameOver
}

public enum SoundEffect: String, Sendable, Codable, CaseIterable {
    case jumpSmall
    case jumpSuper
    case stomp
    case kick
    case bump
    case breakBlock
    case coin
    case powerUpAppear
    case powerUpCollect
    case oneUp
    case pipeAndShrink
    case fireball
    case flagpole
    case firework
    case bowserFall
    case bowserFire
    case pause
    case warningHurry
    case timerTick
    case skid
    case vine
}

public struct GhostSample: Sendable, Codable, Equatable {
    public var frame: Int
    public var x: Double
    public var y: Double
    public var form: MarioForm
    public var pose: MarioPose
    public var facing: FacingDirection
    public var subAreaID: Int?

    public init(
        frame: Int,
        x: Double,
        y: Double,
        form: MarioForm,
        pose: MarioPose,
        facing: FacingDirection,
        subAreaID: Int? = nil
    ) {
        self.frame = frame
        self.x = x
        self.y = y
        self.form = form
        self.pose = pose
        self.facing = facing
        self.subAreaID = subAreaID
    }
}

// MARK: - Live Trainer (Cheats) & 32-Stage Select Types

public struct TrainerConfig: Sendable, Codable, Equatable {
    public var infiniteLives: Bool
    public var keepBestPowerUp: Bool
    public var starmanInvincible: Bool
    public var continuousJump: Bool
    public var freezeTimer: Bool
    public var highJump: Bool
    public var superSpeed: Bool

    private enum CodingKeys: String, CodingKey {
        case infiniteLives
        case keepBestPowerUp
        case starmanInvincible
        case continuousJump
        case freezeTimer
        case highJump
        case superSpeed
    }

    public init(
        infiniteLives: Bool = false,
        keepBestPowerUp: Bool = false,
        starmanInvincible: Bool = false,
        continuousJump: Bool = false,
        freezeTimer: Bool = false,
        highJump: Bool = false,
        superSpeed: Bool = false
    ) {
        self.infiniteLives = infiniteLives
        self.keepBestPowerUp = keepBestPowerUp
        self.starmanInvincible = starmanInvincible
        self.continuousJump = continuousJump
        self.freezeTimer = freezeTimer
        self.highJump = highJump
        self.superSpeed = superSpeed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.infiniteLives = try container.decodeIfPresent(Bool.self, forKey: .infiniteLives) ?? false
        self.keepBestPowerUp = try container.decodeIfPresent(Bool.self, forKey: .keepBestPowerUp) ?? false
        self.starmanInvincible = try container.decodeIfPresent(Bool.self, forKey: .starmanInvincible) ?? false
        self.continuousJump = try container.decodeIfPresent(Bool.self, forKey: .continuousJump) ?? false
        self.freezeTimer = try container.decodeIfPresent(Bool.self, forKey: .freezeTimer) ?? false
        self.highJump = try container.decodeIfPresent(Bool.self, forKey: .highJump) ?? false
        self.superSpeed = try container.decodeIfPresent(Bool.self, forKey: .superSpeed) ?? false
    }

    public var hasAnyActive: Bool {
        infiniteLives || keepBestPowerUp || starmanInvincible || continuousJump || freezeTimer || highJump || superSpeed
    }

    public var activeCount: Int {
        (infiniteLives ? 1 : 0) +
        (keepBestPowerUp ? 1 : 0) +
        (starmanInvincible ? 1 : 0) +
        (continuousJump ? 1 : 0) +
        (freezeTimer ? 1 : 0) +
        (highJump ? 1 : 0) +
        (superSpeed ? 1 : 0)
    }

    public mutating func disableAll() {
        infiniteLives = false
        keepBestPowerUp = false
        starmanInvincible = false
        continuousJump = false
        freezeTimer = false
        highJump = false
        superSpeed = false
    }
}

public enum GameOverlayMode: String, Sendable, Codable, Equatable {
    case none
    case pauseMenu
    case trainerPanel
    case stageSelectPanel
}

public struct StageCatalogEntry: Sendable, Codable, Equatable {
    public let levelID: LevelID
    public let code: String
    public let title: String
    public let theme: LevelTheme
    public let themeCategory: String
    public let themeLabelEN: String
    public let themeLabelZH: String

    public init(
        levelID: LevelID,
        code: String,
        title: String,
        theme: LevelTheme,
        themeCategory: String,
        themeLabelEN: String,
        themeLabelZH: String
    ) {
        self.levelID = levelID
        self.code = code
        self.title = title
        self.theme = theme
        self.themeCategory = themeCategory
        self.themeLabelEN = themeLabelEN
        self.themeLabelZH = themeLabelZH
    }
}

public struct SavedGameState: Sendable, Codable {
    public var frameIndex: Int
    public var levelID: LevelID
    public var subAreaID: Int?
    public var score: Int
    public var topScore: Int
    public var coins: Int
    public var lives: Int
    public var timeRemaining: Int
    public var cameraX: Double
    public var mario: MarioState
    public var tiles: [TileKind]
    public var enemies: [EnemyEntity]
    public var items: [ItemEntity]
    public var projectiles: [ProjectileEntity]
    public var platforms: [MovingPlatform]
    public var trainerConfig: TrainerConfig?

    public init(
        frameIndex: Int,
        levelID: LevelID,
        subAreaID: Int?,
        score: Int,
        topScore: Int,
        coins: Int,
        lives: Int,
        timeRemaining: Int,
        cameraX: Double,
        mario: MarioState,
        tiles: [TileKind],
        enemies: [EnemyEntity],
        items: [ItemEntity],
        projectiles: [ProjectileEntity],
        platforms: [MovingPlatform],
        trainerConfig: TrainerConfig? = nil
    ) {
        self.frameIndex = frameIndex
        self.levelID = levelID
        self.subAreaID = subAreaID
        self.score = score
        self.topScore = topScore
        self.coins = coins
        self.lives = lives
        self.timeRemaining = timeRemaining
        self.cameraX = cameraX
        self.mario = mario
        self.tiles = tiles
        self.enemies = enemies
        self.items = items
        self.projectiles = projectiles
        self.platforms = platforms
        self.trainerConfig = trainerConfig
    }
}

public struct PauseMenuItem: Sendable, Codable, Equatable {
    public var label: String
    public var valueText: String

    public init(label: String, valueText: String = "") {
        self.label = label
        self.valueText = valueText
    }
}

public struct SimulationStepOutput: Sendable, Codable {
    public var activeTrack: AudioTrack
    public var hurryUp: Bool
    public var soundEffects: [SoundEffect]
    public var levelCompleted: Bool
    public var gameCleared: Bool

    public init(
        activeTrack: AudioTrack,
        hurryUp: Bool = false,
        soundEffects: [SoundEffect] = [],
        levelCompleted: Bool = false,
        gameCleared: Bool = false
    ) {
        self.activeTrack = activeTrack
        self.hurryUp = hurryUp
        self.soundEffects = soundEffects
        self.levelCompleted = levelCompleted
        self.gameCleared = gameCleared
    }
}

public struct GameWorldSnapshot: Sendable, Codable {
    public var frameIndex: Int
    public var sceneMode: GameSceneMode
    public var levelID: LevelID
    public var subAreaID: Int?
    public var theme: LevelTheme
    public var scenery: BackgroundScenery
    public var score: Int
    public var topScore: Int
    public var coins: Int
    public var lives: Int
    public var timeRemaining: Int
    public var hurryUp: Bool
    public var cameraX: Double
    public var widthCols: Int
    public var heightRows: Int
    public var tiles: [TileKind]
    public var bumpedTiles: [GridPoint: Double]
    public var decorations: [BackgroundDecoration]
    public var banners: [TextBanner]
    public var mario: MarioState
    public var enemies: [EnemyEntity]
    public var items: [ItemEntity]
    public var projectiles: [ProjectileEntity]
    public var platforms: [MovingPlatform]
    public var effects: [VisualEffect]
    public var flagpoleCol: Int?
    public var flagY: Double
    public var castleCol: Int?
    public var castleFlagY: Double
    public var dialogLines: [String]
    public var selectedTitleOption: Int
    public var pauseMenuItems: [PauseMenuItem]
    public var pauseSelectedIndex: Int
    public var crtScanlinesEnabled: Bool
    public var isMuted: Bool
    public var ghostSample: GhostSample?
    public var trainerConfig: TrainerConfig
    public var overlayMode: GameOverlayMode
    public var trainerSelectedIndex: Int
    public var stageSelectSelectedLevel: LevelID
    public var stageSelectEntries: [StageCatalogEntry]
    public var trainerToastText: String

    public init(
        frameIndex: Int,
        sceneMode: GameSceneMode,
        levelID: LevelID,
        subAreaID: Int? = nil,
        theme: LevelTheme,
        scenery: BackgroundScenery,
        score: Int,
        topScore: Int,
        coins: Int,
        lives: Int,
        timeRemaining: Int,
        hurryUp: Bool = false,
        cameraX: Double,
        widthCols: Int,
        heightRows: Int = 15,
        tiles: [TileKind],
        bumpedTiles: [GridPoint: Double] = [:],
        decorations: [BackgroundDecoration] = [],
        banners: [TextBanner] = [],
        mario: MarioState,
        enemies: [EnemyEntity] = [],
        items: [ItemEntity] = [],
        projectiles: [ProjectileEntity] = [],
        platforms: [MovingPlatform] = [],
        effects: [VisualEffect] = [],
        flagpoleCol: Int? = nil,
        flagY: Double = 48,
        castleCol: Int? = nil,
        castleFlagY: Double = 112,
        dialogLines: [String] = [],
        selectedTitleOption: Int = 0,
        pauseMenuItems: [PauseMenuItem] = [],
        pauseSelectedIndex: Int = 0,
        crtScanlinesEnabled: Bool = false,
        isMuted: Bool = false,
        ghostSample: GhostSample? = nil,
        trainerConfig: TrainerConfig = TrainerConfig(),
        overlayMode: GameOverlayMode = .none,
        trainerSelectedIndex: Int = 0,
        stageSelectSelectedLevel: LevelID = .w1_1,
        stageSelectEntries: [StageCatalogEntry] = [],
        trainerToastText: String = ""
    ) {
        self.frameIndex = frameIndex
        self.sceneMode = sceneMode
        self.levelID = levelID
        self.subAreaID = subAreaID
        self.theme = theme
        self.scenery = scenery
        self.score = score
        self.topScore = topScore
        self.coins = coins
        self.lives = lives
        self.timeRemaining = timeRemaining
        self.hurryUp = hurryUp
        self.cameraX = cameraX
        self.widthCols = widthCols
        self.heightRows = heightRows
        self.tiles = tiles
        self.bumpedTiles = bumpedTiles
        self.decorations = decorations
        self.banners = banners
        self.mario = mario
        self.enemies = enemies
        self.items = items
        self.projectiles = projectiles
        self.platforms = platforms
        self.effects = effects
        self.flagpoleCol = flagpoleCol
        self.flagY = flagY
        self.castleCol = castleCol
        self.castleFlagY = castleFlagY
        self.dialogLines = dialogLines
        self.selectedTitleOption = selectedTitleOption
        self.pauseMenuItems = pauseMenuItems
        self.pauseSelectedIndex = pauseSelectedIndex
        self.crtScanlinesEnabled = crtScanlinesEnabled
        self.isMuted = isMuted
        self.ghostSample = ghostSample
        self.trainerConfig = trainerConfig
        self.overlayMode = overlayMode
        self.trainerSelectedIndex = trainerSelectedIndex
        self.stageSelectSelectedLevel = stageSelectSelectedLevel
        self.stageSelectEntries = stageSelectEntries
        self.trainerToastText = trainerToastText
    }
}

// MARK: - Lane 1 <-> Lane 2 Shared Entity Step Context

public struct EntityStepContext {
    public var frameIndex: Int
    public var levelID: LevelID
    public var theme: LevelTheme
    public var widthCols: Int
    public var heightRows: Int
    public var cameraX: Double
    public var tiles: [TileKind]
    public var mario: MarioState
    public var enemies: [EnemyEntity]
    public var items: [ItemEntity]
    public var projectiles: [ProjectileEntity]
    public var effects: [VisualEffect]
    public var soundEffects: [SoundEffect]
    public var scoreDelta: Int
    public var coinsDelta: Int
    public var livesDelta: Int
    public var nextEntityID: Int
    public var triggeredTransform: MarioForm?
    public var triggeredMarioDeath: Bool
    public var triggeredAxeCol: Int?
    public var bumpedCellsThisTick: [GridPoint]
    public var trainerConfig: TrainerConfig

    public init(
        frameIndex: Int,
        levelID: LevelID,
        theme: LevelTheme,
        widthCols: Int,
        heightRows: Int,
        cameraX: Double,
        tiles: [TileKind],
        mario: MarioState,
        enemies: [EnemyEntity],
        items: [ItemEntity],
        projectiles: [ProjectileEntity],
        effects: [VisualEffect],
        nextEntityID: Int,
        bumpedCellsThisTick: [GridPoint] = [],
        trainerConfig: TrainerConfig = TrainerConfig()
    ) {
        self.frameIndex = frameIndex
        self.levelID = levelID
        self.theme = theme
        self.widthCols = widthCols
        self.heightRows = heightRows
        self.cameraX = cameraX
        self.tiles = tiles
        self.mario = mario
        self.enemies = enemies
        self.items = items
        self.projectiles = projectiles
        self.effects = effects
        self.soundEffects = []
        self.scoreDelta = 0
        self.coinsDelta = 0
        self.livesDelta = 0
        self.nextEntityID = nextEntityID
        self.triggeredTransform = nil
        self.triggeredMarioDeath = false
        self.triggeredAxeCol = nil
        self.bumpedCellsThisTick = bumpedCellsThisTick
        self.trainerConfig = trainerConfig
    }

    @inline(__always)
    public mutating func allocateID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    @inline(__always)
    public func tileAt(col: Int, row: Int) -> TileKind {
        guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return .empty }
        return tiles[row * widthCols + col]
    }

    @inline(__always)
    public mutating func setTile(_ kind: TileKind, col: Int, row: Int) {
        guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return }
        tiles[row * widthCols + col] = kind
    }

    @inline(__always)
    public func isSolid(col: Int, row: Int) -> Bool {
        if row < 0 { return false }
        if row >= heightRows { return false }
        if col < 0 || col >= widthCols { return true }
        return tileAt(col: col, row: row).isSolidFromTopAndSides
    }

    public mutating func addPopupScore(_ points: Int, x: Double, y: Double) {
        scoreDelta += points
        let id = allocateID()
        effects.append(VisualEffect(id: id, kind: .scorePopup, x: x, y: y, vy: -0.8, value: points, maxTimer: 36))
    }

    public mutating func addOneUp(x: Double, y: Double) {
        livesDelta += 1
        soundEffects.append(.oneUp)
        let id = allocateID()
        effects.append(VisualEffect(id: id, kind: .oneUpPopup, x: x, y: y, vy: -0.8, value: 1, maxTimer: 40))
    }
}
