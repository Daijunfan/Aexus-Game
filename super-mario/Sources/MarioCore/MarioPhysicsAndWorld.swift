import Foundation

// MARK: - 1985 NES Super Mario Bros. Physics Constants (60.0988 Hz, 16x16 Tiles)

private enum SMBPhysics {
    // Horizontal movement (derived from 1985 smbdis.asm subpixel tables)
    static let minWalkSpeed: Double = 0.07421875        // 0x0130 / 256
    static let walkAcceleration: Double = 0.037109375   // 0x0098 / 256
    static let runAcceleration: Double = 0.0556640625   // 0x00E4 / 256
    static let releaseDeceleration: Double = 0.05078125 // 0x00D0 / 256
    static let skidDeceleration: Double = 0.1015625     // 0x01A0 / 256
    static let skidTurnaroundSpeed: Double = 0.5625     // 0x0900 / 256
    static let airDashTakeoffThreshold: Double = 1.8125 // 0x1D00 / 256
    static let maxWalkSpeed: Double = 1.5625            // 0x1900 / 256 (~1.56 px/f)
    static let maxRunSpeed: Double = 2.5625             // 0x2900 / 256 (~2.56 px/f)

    // Smooth bidirectional arcade camera deadzone anchors (within 256px screen width)
    static let cameraRightPushAnchorX: Double = 124.0   // Push camera right past x = 124px on screen
    static let cameraLeftPullAnchorX: Double = 88.0     // Pull camera left below x = 88px on screen (5.5-tile sightline)

    // Underwater horizontal movement
    static let maxUnderwaterFloorSpeed: Double = 1.0625
    static let maxUnderwaterSwimSpeed: Double = 1.5625
    static let underwaterAcceleration: Double = 0.035
    static let underwaterDrag: Double = 0.025

    // Three-tier speed-dependent variable jump & split gravity
    static let midJumpSpeedThreshold: Double = 1.0      // 0x1000 / 256
    static let dashJumpSpeedThreshold: Double = 2.3125  // 0x2500 / 256

    static let jumpVelSlow: Double = -4.95              // ~67px (4.15 tiles, clears 4-tile pipes)
    static let jumpVelMid: Double = -5.12               // ~73px (4.55 tiles)
    static let jumpVelDash: Double = -5.45              // ~82px (5.10 tiles, classic sprint jump)

    static let holdGravitySlow: Double = 0.185
    static let holdGravityMid: Double = 0.180
    static let holdGravityDash: Double = 0.185

    static let fallGravitySlow: Double = 0.47
    static let fallGravityMid: Double = 0.45
    static let fallGravityDash: Double = 0.50

    static let maxFallSpeed: Double = 4.5

    // Underwater vertical physics & pit whirlpool suction
    static let underwaterGravity: Double = 0.065
    static let underwaterPitSuction: Double = 0.016
    static let underwaterMaxSinkSpeed: Double = 1.55
    static let underwaterSwimImpulse: Double = -1.85
    static let underwaterSurfaceImpulse: Double = -0.55
    static let underwaterSurfaceCeilingY: Double = 24.0

    // Springs, vines, stomp bounce & fireballs
    static let springLowLaunchVy: Double = -5.8
    static let springHighLaunchVy: Double = -8.8
    static let heldStompBounceVy: Double = -4.85
    static let vineClimbSpeed: Double = 1.25
    static let fireballSpeedX: Double = 4.0
    static let fireballBounceVy: Double = -3.4
    static let fireballGravity: Double = 0.42

    // Corner clipping & 1-tile gap lip step-up tolerances
    static let cornerClipTolerance: Double = 4.5
    static let floorLipStepUpTolerance: Double = 4.5

    // Sequence timings (in 60.0988Hz frames)
    static let transformFreezeFrames: Int = 48          // ~0.8s grow/shrink freeze
    static let postShrinkInvincibleFrames: Int = 120    // ~2.0s post-damage flicker
    static let starmanDurationFrames: Int = 720         // ~12.0s starman invincibility
    static let multiCoinWindowFrames: Int = 270         // ~4.5s 10-coin brick window
    static let multiCoinMaxHits: Int = 10
    static let pipeSlideFrames: Int = 30
    static let deathFreezeFrames: Int = 16
    static let deathTotalFrames: Int = 150
    static let timeUpScreenFrames: Int = 120
    static let gameOverScreenFrames: Int = 180
}

// MARK: - Internal Sub-State Structures

private enum PipeTransitionPhase: Sendable {
    case entering
    case exiting
}

private struct ActivePipeTransition: Sendable {
    var trigger: PipeTrigger
    var phase: PipeTransitionPhase
    var framesRemaining: Int
    var dx: Double
    var dy: Double
}

private enum FlagpoleSubPhase: Sendable {
    case slidingDown
    case poleTurnPause
    case walkingToCastle
    case countingTime
    case raisingCastleFlag
    case fireworks
    case completeWait
}

private struct FlagpoleSequenceState: Sendable {
    var subPhase: FlagpoleSubPhase
    var flagCol: Int
    var castleDoorX: Double
    var poleBottomFeetY: Double
    var pendingFireworks: Int
    var fireworksLaunched: Int
    var timer: Int
}

private enum BowserDefeatSubPhase: Sendable {
    case preFreeze
    case collapsingBridge
    case bowserFalling
    case scrollingToNPC
}

private struct BowserSequenceState: Sendable {
    var subPhase: BowserDefeatSubPhase
    var axeCol: Int
    var npcStopX: Double
    var timer: Int
}

private struct MultiCoinBrickState: Sendable {
    var hits: Int
    var remainingFrames: Int
}

struct ExactSimulationSnapshot: Sendable {
    let currentSnapshot: GameWorldSnapshot
    let classicOneWayCamera: Bool
    let activeLevel: LevelDefinition
    let activePipes: [PipeTrigger]
    let savedMainAreaTiles: [TileKind]?
    let savedMainCameraX: Double
    let savedMainDefeatedSpawns: Set<Int>?
    let entitySpawnIndexByID: [Int: Int]
    let defeatedSpawnIndices: Set<Int>
    let reachedCheckpoint: Bool
    let passedMazeCols: Set<Int>
    let hardMode: Bool
    let selectedHardModeWorld: Int
    let twoPlayerMode: Bool
    let previousInput: InputButtons
    let activeHoldGravity: Double
    let activeFallGravity: Double
    let takeoffSpeed: Double
    let activeVineX: Double?
    let sprintMomentumFrames: Int
    let didJumpAirborne: Bool
    let swimStrokeTimer: Int
    let skidSoundCooldown: Int
    let nextEntityID: Int
    let timerSubFrameCount: Int
    let levelPlayFrameCount: Int
    let modeTimer: Int
    let diedFromTimeUp: Bool
    let resumeModeBeforePause: GameSceneMode
    let activeBumpFrames: [GridPoint: Int]
    fileprivate let multiCoinStates: [GridPoint: MultiCoinBrickState]
    let transformOriginForm: MarioForm
    let transformTargetForm: MarioForm
    fileprivate let activePipeTransition: ActivePipeTransition?
    fileprivate let flagpoleState: FlagpoleSequenceState?
    fileprivate let bowserState: BowserSequenceState?
    let trainerToastFramesRemaining: Int
}

// MARK: - Lane 1: GameSimulation Engine

public final class GameSimulation: @unchecked Sendable {
    public var currentSnapshot: GameWorldSnapshot
    /// Live real-time trainer (cheats) configuration, mirrored directly in `currentSnapshot.trainerConfig`.
    public var trainerConfig: TrainerConfig {
        get { currentSnapshot.trainerConfig }
        set { setTrainerConfig(newValue) }
    }
    /// Optional 1985 hardware one-way camera lock. Defaults to `false` so bidirectional scrolling is active out of the box.
    public var classicOneWayCamera: Bool
    public var pauseMenuItems: [PauseMenuItem] {
        didSet {
            currentSnapshot.pauseMenuItems = pauseMenuItems
        }
    }
    public var pauseSelectedIndex: Int {
        didSet {
            currentSnapshot.pauseSelectedIndex = pauseSelectedIndex
        }
    }

    // Immutable level catalog
    private let levels: [LevelID: LevelDefinition]
    private let defaultStartingLevel: LevelID

    // Active level, sub-area & bidirectional spawn-persistence state
    private var activeLevel: LevelDefinition
    private var activePipes: [PipeTrigger] = []
    private var savedMainAreaTiles: [TileKind]?
    private var savedMainCameraX: Double = 0
    private var savedMainDefeatedSpawns: Set<Int>?
    private var entitySpawnIndexByID: [Int: Int] = [:]
    private var defeatedSpawnIndices: Set<Int> = []
    private var reachedCheckpoint: Bool = false
    private var passedMazeCols: Set<Int> = []
    private var hardMode: Bool = false
    private var selectedHardModeWorld: Int = 1
    private var twoPlayerMode: Bool = false

    // Input edge tracking & physics state
    private var previousInput: InputButtons = []
    private var activeHoldGravity: Double = SMBPhysics.holdGravitySlow
    private var activeFallGravity: Double = SMBPhysics.fallGravitySlow
    private var takeoffSpeed: Double = 0
    private var activeVineX: Double?
    private var sprintMomentumFrames: Int = 0
    private var didJumpAirborne: Bool = false
    private var swimStrokeTimer: Int = 0
    private var skidSoundCooldown: Int = 0

    // Timers & entity IDs
    private var nextEntityID: Int = 1
    private var timerSubFrameCount: Int = 0
    private var levelPlayFrameCount: Int = 0
    private var modeTimer: Int = 0
    private var diedFromTimeUp: Bool = false
    private var resumeModeBeforePause: GameSceneMode = .playing
    private var queuedSoundEffects: [SoundEffect] = []

    // Block animations & multi-coin counters
    private var activeBumpFrames: [GridPoint: Int] = [:]
    private var multiCoinStates: [GridPoint: MultiCoinBrickState] = [:]

    // Transform, pipe, flagpole & Bowser states
    private var transformOriginForm: MarioForm = .small
    private var transformTargetForm: MarioForm = .superMario
    private var activePipeTransition: ActivePipeTransition?
    private var flagpoleState: FlagpoleSequenceState?
    private var bowserState: BowserSequenceState?

    // Ghost replay samples
    private var ghostSamplesByFrame: [Int: GhostSample] = [:]

    // Trainer toast auto-dismiss counter
    private var trainerToastFramesRemaining: Int = 0

    public init(
        levels: [LevelID: LevelDefinition],
        startingLevel: LevelID = .w1_1,
        topScore: Int = 0,
        classicOneWayCamera: Bool = false
    ) {
        self.levels = levels
        self.defaultStartingLevel = startingLevel
        self.classicOneWayCamera = classicOneWayCamera
        self.selectedHardModeWorld = startingLevel.world

        let initialLevel = Self.resolveLevel(startingLevel, in: levels)
        self.activeLevel = initialLevel

        let defaultPauseItems = Self.makeDefaultPauseItems(
            levelID: initialLevel.id,
            scanlines: false,
            muted: false
        )
        self.pauseMenuItems = defaultPauseItems
        self.pauseSelectedIndex = 0

        let initialMario = MarioState(
            x: initialLevel.startCol * Double(NESConstants.tileSize),
            y: (initialLevel.startRow + 1.0) * Double(NESConstants.tileSize) - 16.0,
            form: .small,
            pose: .idle,
            facing: .right,
            onGround: true
        )

        self.currentSnapshot = GameWorldSnapshot(
            frameIndex: 0,
            sceneMode: .titleScreen,
            levelID: initialLevel.id,
            subAreaID: nil,
            theme: initialLevel.theme,
            scenery: initialLevel.scenery,
            score: 0,
            topScore: max(0, topScore),
            coins: 0,
            lives: 3,
            timeRemaining: initialLevel.timeLimit,
            hurryUp: false,
            cameraX: 0,
            widthCols: initialLevel.widthCols,
            heightRows: initialLevel.heightRows,
            tiles: initialLevel.tiles,
            bumpedTiles: [:],
            decorations: initialLevel.decorations,
            banners: initialLevel.banners,
            mario: initialMario,
            enemies: [],
            items: [],
            projectiles: [],
            platforms: [],
            effects: [],
            flagpoleCol: initialLevel.flagpoleCol,
            flagY: 48.0,
            castleCol: initialLevel.castleCol,
            castleFlagY: 128.0,
            dialogLines: [],
            selectedTitleOption: 0,
            pauseMenuItems: defaultPauseItems,
            pauseSelectedIndex: 0,
            crtScanlinesEnabled: false,
            isMuted: false,
            ghostSample: nil
        )

        loadAreaFromCurrentLevel(
            subAreaID: nil,
            preserveForm: false,
            useCheckpoint: false,
            overrideCol: nil,
            overrideRow: nil
        )
        currentSnapshot.sceneMode = .titleScreen
        currentSnapshot.enemies = []
        entitySpawnIndexByID.removeAll()
        defeatedSpawnIndices.removeAll()
    }

    // MARK: - Live Trainer (Cheats) & 32-Stage Direct Jump API

    public func setTrainerConfig(_ config: TrainerConfig) {
        let previous = currentSnapshot.trainerConfig
        currentSnapshot.trainerConfig = config

        // 1. Infinite lives: immediately raise to >= 99 while active
        if config.infiniteLives && currentSnapshot.lives < 99 {
            currentSnapshot.lives = 99
        }

        // 2. Keep best power-up: smoothly upgrade to Fire Mario in-place without level restart or ceiling clipping
        if config.keepBestPowerUp {
            upgradeMarioToFireSafely()
        }

        // 3. Starman invincibility: activate immediately on enable; clear cleanly on disable so BGM & collision revert at once
        if config.starmanInvincible {
            if currentSnapshot.mario.starTimer < SMBPhysics.starmanDurationFrames {
                currentSnapshot.mario.starTimer = SMBPhysics.starmanDurationFrames
            }
        } else if previous.starmanInvincible {
            currentSnapshot.mario.starTimer = 0
        }

        // 4. Freeze timer: suppress hurry-up warning if timer is still above 100
        if config.freezeTimer && currentSnapshot.timeRemaining > 100 {
            currentSnapshot.hurryUp = false
        }
    }

    @discardableResult
    public func toggleInfiniteLives() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.infiniteLives.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.infiniteLives ? "INFINITE LIVES ON" : "INFINITE LIVES OFF")
        return config.infiniteLives
    }

    @discardableResult
    public func toggleKeepBestPowerUp() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.keepBestPowerUp.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.keepBestPowerUp ? "FIRE POWER LOCK ON" : "FIRE POWER LOCK OFF")
        return config.keepBestPowerUp
    }

    @discardableResult
    public func toggleStarmanInvincible() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.starmanInvincible.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.starmanInvincible ? "STARMAN INVINCIBLE ON" : "STARMAN INVINCIBLE OFF")
        return config.starmanInvincible
    }

    @discardableResult
    public func toggleContinuousJump() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.continuousJump.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.continuousJump ? "CONTINUOUS JUMP ON" : "CONTINUOUS JUMP OFF")
        return config.continuousJump
    }

    @discardableResult
    public func toggleFreezeTimer() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.freezeTimer.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.freezeTimer ? "FREEZE TIMER ON" : "FREEZE TIMER OFF")
        return config.freezeTimer
    }

    @discardableResult
    public func toggleHighJump() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.highJump.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.highJump ? "HIGH JUMP 1.3X ON" : "HIGH JUMP OFF")
        return config.highJump
    }

    @discardableResult
    public func toggleSuperSpeed() -> Bool {
        var config = currentSnapshot.trainerConfig
        config.superSpeed.toggle()
        setTrainerConfig(config)
        showTrainerToast(config.superSpeed ? "SUPER SPEED 1.6X ON" : "SUPER SPEED OFF")
        return config.superSpeed
    }

    @discardableResult
    public func fillCoinsToMax() -> Int {
        currentSnapshot.coins = 99
        addScore(2000)
        queuedSoundEffects.append(.coin)
        currentSnapshot.effects.append(
            VisualEffect(
                id: allocateEntityID(),
                kind: .coinSparkle,
                x: currentSnapshot.mario.x,
                y: max(16.0, currentSnapshot.mario.y - 12.0),
                vy: -0.6,
                maxTimer: 20
            )
        )
        showTrainerToast("MAX COINS 99")
        return currentSnapshot.coins
    }

    @discardableResult
    public func spawnStarmanItem() -> Bool {
        let pos = findSafeSummonPosition(preferFloor: false)
        let dir: Double = (currentSnapshot.mario.facing == .left) ? -1.0 : 1.0
        currentSnapshot.items.append(
            ItemEntity(
                id: allocateEntityID(),
                kind: .starman,
                x: pos.x,
                y: pos.y,
                vx: dir * 1.25,
                vy: -3.2,
                spawnOriginY: pos.y,
                emerging: false,
                animFrame: 0,
                timer: 0,
                alive: true
            )
        )
        queuedSoundEffects.append(.powerUpAppear)
        showTrainerToast("STARMAN SPAWNED")
        return true
    }

    @discardableResult
    public func spawnFireFlowerItem() -> Bool {
        let pos = findSafeSummonPosition(preferFloor: true)
        currentSnapshot.items.append(
            ItemEntity(
                id: allocateEntityID(),
                kind: .fireFlower,
                x: pos.x,
                y: pos.y,
                vx: 0,
                vy: 0,
                spawnOriginY: pos.y,
                emerging: false,
                animFrame: 0,
                timer: 0,
                alive: true
            )
        )
        queuedSoundEffects.append(.powerUpAppear)
        showTrainerToast("FIRE FLOWER SPAWNED")
        return true
    }

    private func findSafeSummonPosition(preferFloor: Bool) -> (x: Double, y: Double) {
        let mario = currentSnapshot.mario
        let dir = (mario.facing == .left) ? -1 : 1
        let baseCol = Int(floor((mario.x + 8.0) / 16.0))
        let baseRow = max(2, min(currentSnapshot.heightRows - 3, Int(floor((mario.y + mario.hitboxHeight - 8.0) / 16.0))))
        let offsets = [2 * dir, 1 * dir, 3 * dir, 0, -1 * dir]
        for dc in offsets {
            let c = max(1, min(max(1, currentSnapshot.widthCols - 2), baseCol + dc))
            let probeTile = tileAt(col: c, row: baseRow)
            guard !probeTile.isSolidFromTopAndSides && probeTile != .lavaTop && probeTile != .lavaBody else { continue }
            if preferFloor {
                var hitLava = false
                for r in baseRow..<currentSnapshot.heightRows {
                    let t = tileAt(col: c, row: r)
                    if t == .lavaTop || t == .lavaBody {
                        hitLava = true
                        break
                    }
                    if isSolidTile(col: c, row: r) && !isSolidTile(col: c, row: max(0, r - 1)) {
                        return (Double(c * 16), Double((r - 1) * 16))
                    }
                }
                if hitLava { continue }
            }
            let rawY = preferFloor ? Double(baseRow * 16) : max(24.0, mario.y - 16.0)
            return (Double(c * 16), rawY)
        }
        return (mario.x, max(24.0, mario.y - 16.0))
    }

    public func disableAllCheats() {
        var config = currentSnapshot.trainerConfig
        config.disableAll()
        setTrainerConfig(config)
        showTrainerToast("ALL CHEATS OFF")
    }

    public func setOverlayMode(_ mode: GameOverlayMode) {
        currentSnapshot.overlayMode = mode
    }

    public func setTrainerSelectedIndex(_ index: Int) {
        currentSnapshot.trainerSelectedIndex = max(0, index)
    }

    public func setStageSelectSelectedLevel(_ level: LevelID) {
        currentSnapshot.stageSelectSelectedLevel = level
    }

    public func setStageSelectEntries(_ entries: [StageCatalogEntry]) {
        currentSnapshot.stageSelectEntries = entries
    }

    public func showTrainerToast(_ text: String, durationFrames: Int = 120) {
        currentSnapshot.trainerToastText = text
        trainerToastFramesRemaining = text.isEmpty ? 0 : max(1, durationFrames)
    }

    public func currentActiveAudioTrack() -> AudioTrack {
        resolveActiveAudioTrack()
    }

    public func jumpToStage(_ level: LevelID, preserveTrainer: Bool = true, skipIntro: Bool = true) {
        if !preserveTrainer {
            var cleared = currentSnapshot.trainerConfig
            cleared.disableAll()
            setTrainerConfig(cleared)
        }

        let activeTrainer = currentSnapshot.trainerConfig
        let keepForm = activeTrainer.keepBestPowerUp || currentSnapshot.mario.form != .small

        reachedCheckpoint = false
        savedMainAreaTiles = nil
        savedMainDefeatedSpawns = nil
        activePipeTransition = nil
        flagpoleState = nil
        bowserState = nil
        activeVineX = nil
        diedFromTimeUp = false
        previousInput = []
        currentSnapshot.overlayMode = .none

        activeLevel = Self.resolveLevel(level, in: levels)
        currentSnapshot.stageSelectSelectedLevel = activeLevel.id

        loadAreaFromCurrentLevel(
            subAreaID: nil,
            preserveForm: keepForm,
            useCheckpoint: false,
            overrideCol: nil,
            overrideRow: nil
        )

        if activeTrainer.infiniteLives {
            currentSnapshot.lives = max(currentSnapshot.lives, 99)
        } else if currentSnapshot.lives <= 0 {
            currentSnapshot.lives = 3
        }
        if activeTrainer.keepBestPowerUp {
            upgradeMarioToFireSafely()
        }
        if activeTrainer.starmanInvincible {
            currentSnapshot.mario.starTimer = SMBPhysics.starmanDurationFrames
        }

        if skipIntro {
            currentSnapshot.sceneMode = .playing
            currentSnapshot.dialogLines = []
            syncDefaultStageInPauseMenu()
        } else {
            enterLevelIntro()
        }
    }

    private func upgradeMarioToFireSafely() {
        // Cancel any in-progress shrink animation if Keep Best Power-Up is enabled mid-shrink
        if currentSnapshot.sceneMode == .transformFreeze && transformTargetForm == .small {
            currentSnapshot.sceneMode = .playing
            modeTimer = 0
            currentSnapshot.mario.pose = .idle
        }

        var mario = currentSnapshot.mario
        guard mario.form != .fire else { return }

        if mario.form == .small {
            let feetY = mario.y + 16.0
            let canStand = canUncrouchAt(x: mario.x, crouchedTopY: mario.y)
            mario.form = .fire
            if canStand {
                mario.isCrouching = false
                mario.y = max(0.0, feetY - 32.0)
            } else {
                // Keep crouched (16px hitbox) when headroom is blocked so Mario never clips into solid ceiling tiles
                mario.isCrouching = true
                mario.y = max(0.0, feetY - 16.0)
            }
        } else {
            mario.form = .fire
        }

        currentSnapshot.mario = mario
    }

    // MARK: - Public Lifecycle & Control API

    public func setClassicOneWayCamera(_ enabled: Bool) {
        self.classicOneWayCamera = enabled
    }

    public func resetToTitle(topScore: Int) {
        let best = max(currentSnapshot.topScore, topScore)
        let targetTitleID = hardMode
            ? LevelID(world: max(1, min(8, selectedHardModeWorld)), stage: 1)
            : defaultStartingLevel
        let titleLevel = Self.resolveLevel(targetTitleID, in: levels)
        activeLevel = titleLevel
        reachedCheckpoint = false
        savedMainAreaTiles = nil
        savedMainDefeatedSpawns = nil
        activePipeTransition = nil
        flagpoleState = nil
        bowserState = nil
        activeVineX = nil
        diedFromTimeUp = false
        previousInput = []

        loadAreaFromCurrentLevel(
            subAreaID: nil,
            preserveForm: false,
            useCheckpoint: false,
            overrideCol: nil,
            overrideRow: nil
        )
        currentSnapshot.score = 0
        currentSnapshot.coins = 0
        currentSnapshot.lives = 3
        currentSnapshot.topScore = best
        currentSnapshot.selectedTitleOption = 0
        currentSnapshot.dialogLines = []
        currentSnapshot.enemies = []
        entitySpawnIndexByID.removeAll()
        defeatedSpawnIndices.removeAll()
        currentSnapshot.sceneMode = .titleScreen
    }

    public func startNewGame(from level: LevelID = .w1_1, twoPlayer: Bool = false) {
        self.twoPlayerMode = twoPlayer
        self.reachedCheckpoint = false
        self.savedMainAreaTiles = nil
        self.savedMainDefeatedSpawns = nil
        self.activeVineX = nil
        self.previousInput = []

        activeLevel = Self.resolveLevel(level, in: levels)
        currentSnapshot.score = 0
        currentSnapshot.coins = 0
        currentSnapshot.lives = currentSnapshot.trainerConfig.infiniteLives ? 99 : 3
        currentSnapshot.mario.form = currentSnapshot.trainerConfig.keepBestPowerUp ? .fire : .small
        currentSnapshot.overlayMode = .none
        currentSnapshot.stageSelectSelectedLevel = activeLevel.id

        loadAreaFromCurrentLevel(
            subAreaID: nil,
            preserveForm: currentSnapshot.trainerConfig.keepBestPowerUp,
            useCheckpoint: false,
            overrideCol: nil,
            overrideRow: nil
        )
        if currentSnapshot.trainerConfig.starmanInvincible {
            currentSnapshot.mario.starTimer = SMBPhysics.starmanDurationFrames
        }
        enterLevelIntro()
    }

    public func warpToLevel(_ level: LevelID, preserveForm: Bool = false) {
        reachedCheckpoint = false
        savedMainAreaTiles = nil
        savedMainDefeatedSpawns = nil
        activePipeTransition = nil
        flagpoleState = nil
        bowserState = nil
        activeVineX = nil
        diedFromTimeUp = false

        activeLevel = Self.resolveLevel(level, in: levels)
        loadAreaFromCurrentLevel(
            subAreaID: nil,
            preserveForm: preserveForm,
            useCheckpoint: false,
            overrideCol: nil,
            overrideRow: nil
        )
        currentSnapshot.sceneMode = .playing
        syncDefaultStageInPauseMenu()
    }

    public func restoreState(_ savedState: SavedGameState) {
        activeLevel = Self.resolveLevel(savedState.levelID, in: levels)
        savedMainAreaTiles = nil
        savedMainDefeatedSpawns = nil
        entitySpawnIndexByID.removeAll()
        defeatedSpawnIndices.removeAll()
        activePipeTransition = nil
        flagpoleState = nil
        bowserState = nil
        activeVineX = nil
        activeBumpFrames.removeAll()
        multiCoinStates.removeAll()
        let restoredCol = Int(floor((savedState.mario.x + 8.0) / 16.0))
        passedMazeCols = (savedState.subAreaID == nil)
            ? Set(activeLevel.mazeCheckpoints.filter { $0.checkCol < restoredCol }.map(\.checkCol))
            : []
        previousInput = []
        timerSubFrameCount = max(0, savedState.frameIndex) % NESConstants.framesPerTimerTick
        let restoredSpeed = abs(savedState.mario.vx)
        takeoffSpeed = restoredSpeed
        sprintMomentumFrames = restoredSpeed > SMBPhysics.maxWalkSpeed ? 6 : 0
        didJumpAirborne = !savedState.mario.onGround
        swimStrokeTimer = 0
        skidSoundCooldown = 0
        if restoredSpeed >= SMBPhysics.dashJumpSpeedThreshold {
            activeHoldGravity = SMBPhysics.holdGravityDash
            activeFallGravity = SMBPhysics.fallGravityDash
        } else if restoredSpeed >= SMBPhysics.midJumpSpeedThreshold {
            activeHoldGravity = SMBPhysics.holdGravityMid
            activeFallGravity = SMBPhysics.fallGravityMid
        } else {
            activeHoldGravity = SMBPhysics.holdGravitySlow
            activeFallGravity = SMBPhysics.fallGravitySlow
        }

        let theme: LevelTheme
        let scenery: BackgroundScenery
        let widthCols: Int
        let heightRows: Int
        let decorations: [BackgroundDecoration]
        let banners: [TextBanner]
        let flagpoleCol: Int?
        let castleCol: Int?
        let sourceSpawns: [EnemySpawn]

        if let subID = savedState.subAreaID,
           let sub = activeLevel.subAreas.first(where: { $0.id == subID }) {
            theme = sub.theme
            scenery = sub.scenery
            widthCols = sub.widthCols
            heightRows = sub.heightRows
            decorations = []
            banners = sub.banners
            flagpoleCol = nil
            castleCol = nil
            activePipes = sub.pipes
            savedMainAreaTiles = activeLevel.tiles
            sourceSpawns = sub.enemies
        } else {
            theme = activeLevel.theme
            scenery = activeLevel.scenery
            widthCols = activeLevel.widthCols
            heightRows = activeLevel.heightRows
            decorations = activeLevel.decorations
            banners = activeLevel.banners
            flagpoleCol = activeLevel.flagpoleCol
            castleCol = activeLevel.castleCol
            activePipes = activeLevel.pipes
            sourceSpawns = activeLevel.enemies
        }

        let maxLoadedID = [
            savedState.enemies.map(\.id).max() ?? 0,
            savedState.items.map(\.id).max() ?? 0,
            savedState.projectiles.map(\.id).max() ?? 0,
            savedState.platforms.map(\.id).max() ?? 0
        ].max() ?? 0
        nextEntityID = max(nextEntityID, maxLoadedID + 1)

        // Reconcile restored live enemies with spawn table so bidirectional respawning never duplicates active enemies
        var matchedSpawns = Set<Int>()
        for enemy in savedState.enemies where enemy.alive {
            if let sIdx = Self.matchSpawnIndex(for: enemy, in: sourceSpawns, excluding: matchedSpawns) {
                matchedSpawns.insert(sIdx)
                entitySpawnIndexByID[enemy.id] = sIdx
            }
        }

        let expectedCount = widthCols * heightRows
        let safeTiles: [TileKind]
        if savedState.tiles.count == expectedCount {
            safeTiles = savedState.tiles
        } else {
            safeTiles = activeLevel.tiles
        }

        currentSnapshot.frameIndex = savedState.frameIndex
        currentSnapshot.sceneMode = .playing
        currentSnapshot.levelID = savedState.levelID
        currentSnapshot.subAreaID = savedState.subAreaID
        currentSnapshot.theme = theme
        currentSnapshot.scenery = scenery
        currentSnapshot.score = savedState.score
        currentSnapshot.topScore = max(currentSnapshot.topScore, savedState.topScore, savedState.score)
        currentSnapshot.coins = savedState.coins
        currentSnapshot.lives = max(1, savedState.lives)
        currentSnapshot.timeRemaining = savedState.timeRemaining
        currentSnapshot.hurryUp = savedState.timeRemaining > 0 && savedState.timeRemaining <= 100
        currentSnapshot.cameraX = savedState.cameraX
        currentSnapshot.widthCols = widthCols
        currentSnapshot.heightRows = heightRows
        currentSnapshot.tiles = safeTiles
        currentSnapshot.bumpedTiles = [:]
        currentSnapshot.decorations = decorations
        currentSnapshot.banners = banners
        currentSnapshot.mario = savedState.mario
        currentSnapshot.enemies = savedState.enemies
        currentSnapshot.items = savedState.items
        currentSnapshot.projectiles = savedState.projectiles
        currentSnapshot.platforms = savedState.platforms
        currentSnapshot.effects = []
        currentSnapshot.flagpoleCol = flagpoleCol
        currentSnapshot.flagY = 48.0
        currentSnapshot.castleCol = castleCol
        currentSnapshot.castleFlagY = 128.0
        currentSnapshot.dialogLines = []
        currentSnapshot.overlayMode = .none
        currentSnapshot.stageSelectSelectedLevel = savedState.levelID
        if let savedTrainer = savedState.trainerConfig {
            setTrainerConfig(savedTrainer)
        } else {
            setTrainerConfig(currentSnapshot.trainerConfig)
        }
        alignCastleNPCsToFloor()
        syncDefaultStageInPauseMenu()
    }

    public func exportSavedState() -> SavedGameState {
        SavedGameState(
            frameIndex: currentSnapshot.frameIndex,
            levelID: currentSnapshot.levelID,
            subAreaID: currentSnapshot.subAreaID,
            score: currentSnapshot.score,
            topScore: currentSnapshot.topScore,
            coins: currentSnapshot.coins,
            lives: currentSnapshot.lives,
            timeRemaining: currentSnapshot.timeRemaining,
            cameraX: currentSnapshot.cameraX,
            mario: currentSnapshot.mario,
            tiles: currentSnapshot.tiles,
            enemies: currentSnapshot.enemies,
            items: currentSnapshot.items,
            projectiles: currentSnapshot.projectiles,
            platforms: currentSnapshot.platforms,
            trainerConfig: currentSnapshot.trainerConfig
        )
    }

    func saveExactSnapshot() -> ExactSimulationSnapshot {
        ExactSimulationSnapshot(
            currentSnapshot: currentSnapshot,
            classicOneWayCamera: classicOneWayCamera,
            activeLevel: activeLevel,
            activePipes: activePipes,
            savedMainAreaTiles: savedMainAreaTiles,
            savedMainCameraX: savedMainCameraX,
            savedMainDefeatedSpawns: savedMainDefeatedSpawns,
            entitySpawnIndexByID: entitySpawnIndexByID,
            defeatedSpawnIndices: defeatedSpawnIndices,
            reachedCheckpoint: reachedCheckpoint,
            passedMazeCols: passedMazeCols,
            hardMode: hardMode,
            selectedHardModeWorld: selectedHardModeWorld,
            twoPlayerMode: twoPlayerMode,
            previousInput: previousInput,
            activeHoldGravity: activeHoldGravity,
            activeFallGravity: activeFallGravity,
            takeoffSpeed: takeoffSpeed,
            activeVineX: activeVineX,
            sprintMomentumFrames: sprintMomentumFrames,
            didJumpAirborne: didJumpAirborne,
            swimStrokeTimer: swimStrokeTimer,
            skidSoundCooldown: skidSoundCooldown,
            nextEntityID: nextEntityID,
            timerSubFrameCount: timerSubFrameCount,
            levelPlayFrameCount: levelPlayFrameCount,
            modeTimer: modeTimer,
            diedFromTimeUp: diedFromTimeUp,
            resumeModeBeforePause: resumeModeBeforePause,
            activeBumpFrames: activeBumpFrames,
            multiCoinStates: multiCoinStates,
            transformOriginForm: transformOriginForm,
            transformTargetForm: transformTargetForm,
            activePipeTransition: activePipeTransition,
            flagpoleState: flagpoleState,
            bowserState: bowserState,
            trainerToastFramesRemaining: trainerToastFramesRemaining
        )
    }

    func restoreExactSnapshot(_ exact: ExactSimulationSnapshot) {
        currentSnapshot = exact.currentSnapshot
        classicOneWayCamera = exact.classicOneWayCamera
        activeLevel = exact.activeLevel
        activePipes = exact.activePipes
        savedMainAreaTiles = exact.savedMainAreaTiles
        savedMainCameraX = exact.savedMainCameraX
        savedMainDefeatedSpawns = exact.savedMainDefeatedSpawns
        entitySpawnIndexByID = exact.entitySpawnIndexByID
        defeatedSpawnIndices = exact.defeatedSpawnIndices
        reachedCheckpoint = exact.reachedCheckpoint
        passedMazeCols = exact.passedMazeCols
        hardMode = exact.hardMode
        selectedHardModeWorld = exact.selectedHardModeWorld
        twoPlayerMode = exact.twoPlayerMode
        previousInput = exact.previousInput
        activeHoldGravity = exact.activeHoldGravity
        activeFallGravity = exact.activeFallGravity
        takeoffSpeed = exact.takeoffSpeed
        activeVineX = exact.activeVineX
        sprintMomentumFrames = exact.sprintMomentumFrames
        didJumpAirborne = exact.didJumpAirborne
        swimStrokeTimer = exact.swimStrokeTimer
        skidSoundCooldown = exact.skidSoundCooldown
        nextEntityID = exact.nextEntityID
        timerSubFrameCount = exact.timerSubFrameCount
        levelPlayFrameCount = exact.levelPlayFrameCount
        modeTimer = exact.modeTimer
        diedFromTimeUp = exact.diedFromTimeUp
        resumeModeBeforePause = exact.resumeModeBeforePause
        queuedSoundEffects.removeAll(keepingCapacity: true)
        activeBumpFrames = exact.activeBumpFrames
        multiCoinStates = exact.multiCoinStates
        transformOriginForm = exact.transformOriginForm
        transformTargetForm = exact.transformTargetForm
        activePipeTransition = exact.activePipeTransition
        flagpoleState = exact.flagpoleState
        bowserState = exact.bowserState
        trainerToastFramesRemaining = exact.trainerToastFramesRemaining
    }

    public func setGhostSamples(_ samples: [GhostSample]) {
        ghostSamplesByFrame.removeAll(keepingCapacity: true)
        for sample in samples {
            ghostSamplesByFrame[sample.frame] = sample
        }
        updateCurrentGhostSample()
    }

    public func setCRTScanlines(_ enabled: Bool) {
        currentSnapshot.crtScanlinesEnabled = enabled
        syncDefaultStageInPauseMenu()
    }

    public func setMuted(_ muted: Bool) {
        currentSnapshot.isMuted = muted
        syncDefaultStageInPauseMenu()
    }

    public func togglePause() {
        switch currentSnapshot.sceneMode {
        case .paused:
            currentSnapshot.sceneMode = resumeModeBeforePause
            currentSnapshot.overlayMode = .none
            queuedSoundEffects.append(.pause)
        case .playing, .vineClimbing:
            resumeModeBeforePause = currentSnapshot.sceneMode
            currentSnapshot.sceneMode = .paused
            currentSnapshot.overlayMode = .pauseMenu
            syncDefaultStageInPauseMenu()
            queuedSoundEffects.append(.pause)
        default:
            break
        }
    }

    // MARK: - Main 60.0988Hz Deterministic Step

    @discardableResult
    public func step(input: InputButtons) -> SimulationStepOutput {
        currentSnapshot.frameIndex += 1
        if trainerToastFramesRemaining > 0 {
            trainerToastFramesRemaining -= 1
            if trainerToastFramesRemaining == 0 {
                currentSnapshot.trainerToastText = ""
            }
        }
        let justPressed = input.subtracting(previousInput)
        defer { previousInput = input }

        var soundEffects = queuedSoundEffects
        queuedSoundEffects.removeAll(keepingCapacity: true)
        var levelCompleted = false
        var gameCleared = false

        // Handle Esc / Pause button edge during gameplay or pause
        if justPressed.contains(.pause) {
            if currentSnapshot.sceneMode == .paused {
                currentSnapshot.sceneMode = resumeModeBeforePause
                currentSnapshot.overlayMode = .none
                soundEffects.append(.pause)
            } else if currentSnapshot.sceneMode == .playing || currentSnapshot.sceneMode == .vineClimbing {
                resumeModeBeforePause = currentSnapshot.sceneMode
                currentSnapshot.sceneMode = .paused
                currentSnapshot.overlayMode = .pauseMenu
                syncDefaultStageInPauseMenu()
                soundEffects.append(.pause)
                return SimulationStepOutput(
                    activeTrack: .none,
                    hurryUp: currentSnapshot.hurryUp,
                    soundEffects: soundEffects,
                    levelCompleted: false,
                    gameCleared: false
                )
            }
        }

        switch currentSnapshot.sceneMode {
        case .titleScreen:
            stepTitleScreen(justPressed: justPressed, soundEffects: &soundEffects)

        case .levelIntro:
            stepLevelIntro()

        case .paused:
            break

        case .playing:
            stepPlaying(
                input: input,
                justPressed: justPressed,
                soundEffects: &soundEffects
            )

        case .transformFreeze:
            stepTransformFreeze()

        case .pipeTransition:
            stepPipeTransition(soundEffects: &soundEffects)

        case .vineClimbing:
            stepVineClimbing(
                input: input,
                justPressed: justPressed,
                soundEffects: &soundEffects
            )

        case .dying:
            stepDying()

        case .flagpoleSequence:
            stepFlagpoleSequence(
                soundEffects: &soundEffects,
                levelCompleted: &levelCompleted
            )

        case .bowserDefeatSequence:
            stepBowserDefeatSequence(soundEffects: &soundEffects)

        case .princessEnding:
            stepPrincessEnding(
                justPressed: justPressed,
                levelCompleted: &levelCompleted,
                gameCleared: &gameCleared
            )

        case .timeUp:
            stepTimeUp()

        case .gameOver:
            stepGameOver(justPressed: justPressed)
        }

        if currentSnapshot.score > currentSnapshot.topScore {
            currentSnapshot.topScore = currentSnapshot.score
        }

        let track = resolveActiveAudioTrack()
        return SimulationStepOutput(
            activeTrack: track,
            hurryUp: currentSnapshot.hurryUp,
            soundEffects: soundEffects,
            levelCompleted: levelCompleted,
            gameCleared: gameCleared
        )
    }

    // MARK: - Scene Mode Step Implementations

    private func stepTitleScreen(justPressed: InputButtons, soundEffects: inout [SoundEffect]) {
        if justPressed.contains(.select) || justPressed.contains(.down) || justPressed.contains(.up) {
            currentSnapshot.selectedTitleOption = (currentSnapshot.selectedTitleOption == 0) ? 1 : 0
            soundEffects.append(.coin)
        }
        // Authentic 1985 Second Quest ("PUSH BUTTON B TO SELECT A WORLD") world selector on Title Screen
        if hardMode && justPressed.contains(.run) {
            selectedHardModeWorld = (selectedHardModeWorld % 8) + 1
            let selectedID = LevelID(world: selectedHardModeWorld, stage: 1)
            activeLevel = Self.resolveLevel(selectedID, in: levels)
            currentSnapshot.levelID = activeLevel.id
            soundEffects.append(.timerTick)
        }
        if justPressed.contains(.start) || justPressed.contains(.jump) {
            let startID: LevelID
            if hardMode {
                startID = LevelID(world: max(1, min(8, selectedHardModeWorld)), stage: 1)
            } else {
                startID = defaultStartingLevel
                hardMode = false
            }
            startNewGame(
                from: startID,
                twoPlayer: currentSnapshot.selectedTitleOption == 1
            )
        }
    }

    private func stepLevelIntro() {
        modeTimer -= 1
        if modeTimer <= 0 {
            currentSnapshot.sceneMode = .playing
            currentSnapshot.dialogLines = []
        }
    }

    private func stepTimeUp() {
        modeTimer -= 1
        if modeTimer <= 0 {
            let preserveFire = currentSnapshot.trainerConfig.keepBestPowerUp
            if preserveFire {
                currentSnapshot.mario.form = .fire
            }
            loadAreaFromCurrentLevel(
                subAreaID: nil,
                preserveForm: preserveFire,
                useCheckpoint: reachedCheckpoint,
                overrideCol: nil,
                overrideRow: nil
            )
            if currentSnapshot.trainerConfig.starmanInvincible {
                currentSnapshot.mario.starTimer = SMBPhysics.starmanDurationFrames
            }
            enterLevelIntro()
        }
    }

    private func stepGameOver(justPressed: InputButtons) {
        modeTimer -= 1
        if modeTimer <= 0 || justPressed.contains(.start) {
            resetToTitle(topScore: currentSnapshot.topScore)
        }
    }

    private func stepTransformFreeze() {
        modeTimer -= 1
        let toggle = (modeTimer / 4) % 2 == 0
        currentSnapshot.mario.pose = toggle ? .transforming : .idle
        currentSnapshot.mario.visible = true
        advanceBumpedTilesAndMultiCoinTimers()
        if modeTimer <= 0 {
            let feetY = currentSnapshot.mario.y + currentSnapshot.mario.hitboxHeight
            currentSnapshot.mario.form = transformTargetForm
            currentSnapshot.mario.isCrouching = false
            currentSnapshot.mario.y = feetY - currentSnapshot.mario.hitboxHeight
            currentSnapshot.mario.pose = .idle
            currentSnapshot.sceneMode = .playing
        }
    }

    private func stepDying() {
        modeTimer += 1
        currentSnapshot.mario.pose = .dead
        currentSnapshot.mario.visible = true
        advanceEffectsOnly()

        if modeTimer > SMBPhysics.deathFreezeFrames {
            currentSnapshot.mario.y += currentSnapshot.mario.vy
            currentSnapshot.mario.vy = min(SMBPhysics.maxFallSpeed, currentSnapshot.mario.vy + 0.22)
        }

        if modeTimer >= SMBPhysics.deathTotalFrames {
            if currentSnapshot.trainerConfig.infiniteLives {
                currentSnapshot.lives = max(currentSnapshot.lives, 99)
            } else {
                currentSnapshot.lives -= 1
            }

            let preserveFire = currentSnapshot.trainerConfig.keepBestPowerUp
            currentSnapshot.mario.form = preserveFire ? .fire : .small

            if !currentSnapshot.trainerConfig.infiniteLives && currentSnapshot.lives <= 0 {
                currentSnapshot.lives = 0
                currentSnapshot.sceneMode = .gameOver
                modeTimer = SMBPhysics.gameOverScreenFrames
            } else if diedFromTimeUp {
                diedFromTimeUp = false
                currentSnapshot.sceneMode = .timeUp
                modeTimer = SMBPhysics.timeUpScreenFrames
            } else {
                loadAreaFromCurrentLevel(
                    subAreaID: nil,
                    preserveForm: preserveFire,
                    useCheckpoint: reachedCheckpoint,
                    overrideCol: nil,
                    overrideRow: nil
                )
                if currentSnapshot.trainerConfig.starmanInvincible {
                    currentSnapshot.mario.starTimer = SMBPhysics.starmanDurationFrames
                }
                enterLevelIntro()
            }
        }
    }

    private func stepPipeTransition(soundEffects: inout [SoundEffect]) {
        guard var trans = activePipeTransition else {
            currentSnapshot.sceneMode = .playing
            return
        }
        advanceBumpedTilesAndMultiCoinTimers()
        advanceEffectsOnly()

        currentSnapshot.mario.x += trans.dx
        currentSnapshot.mario.y += trans.dy
        if abs(trans.dx) > 0.01 {
            let walkCycle: [MarioPose] = [.walk1, .walk2, .walk3]
            currentSnapshot.mario.pose = walkCycle[(currentSnapshot.frameIndex / 4) % 3]
        }
        trans.framesRemaining -= 1

        if trans.framesRemaining > 0 {
            activePipeTransition = trans
            return
        }

        switch trans.phase {
        case .entering:
            let trigger = trans.trigger
            if let warpWorld = trigger.warpWorld {
                activePipeTransition = nil
                let target = LevelID(world: warpWorld, stage: 1)
                let keepForm = currentSnapshot.mario.form != .small
                reachedCheckpoint = false
                savedMainAreaTiles = nil
                savedMainDefeatedSpawns = nil
                activeLevel = Self.resolveLevel(target, in: levels)
                loadAreaFromCurrentLevel(
                    subAreaID: nil,
                    preserveForm: keepForm,
                    useCheckpoint: false,
                    overrideCol: nil,
                    overrideRow: nil
                )
                enterLevelIntro()
                return
            }

            if let exitLevel = trigger.exitLevel, exitLevel != currentSnapshot.levelID {
                activePipeTransition = nil
                let keepForm = currentSnapshot.mario.form != .small
                reachedCheckpoint = false
                savedMainAreaTiles = nil
                savedMainDefeatedSpawns = nil
                activeLevel = Self.resolveLevel(exitLevel, in: levels)
                loadAreaFromCurrentLevel(
                    subAreaID: nil,
                    preserveForm: keepForm,
                    useCheckpoint: false,
                    overrideCol: trigger.exitCol,
                    overrideRow: trigger.exitRow
                )
                currentSnapshot.sceneMode = .playing
                return
            }

            if let destSubID = trigger.destinationSubArea {
                // Enter sub-area within current level
                if currentSnapshot.subAreaID == nil {
                    savedMainAreaTiles = currentSnapshot.tiles
                    savedMainCameraX = currentSnapshot.cameraX
                    savedMainDefeatedSpawns = defeatedSpawnIndices
                }
                let targetSub = activeLevel.subAreas.first(where: { $0.id == destSubID })
                let useSubStart = (trigger.exitDirection == .none) &&
                    abs(trigger.exitCol - 3.0) < 0.01 &&
                    abs(trigger.exitRow - 11.0) < 0.01
                let spawnCol = useSubStart ? (targetSub?.startCol ?? trigger.exitCol) : trigger.exitCol
                let spawnRow = useSubStart ? (targetSub?.startRow ?? trigger.exitRow) : trigger.exitRow

                loadAreaFromCurrentLevel(
                    subAreaID: destSubID,
                    preserveForm: true,
                    useCheckpoint: false,
                    overrideCol: spawnCol,
                    overrideRow: spawnRow
                )

                if trigger.exitDirection == .up {
                    startPipeExitUp(col: spawnCol, topStandingRow: spawnRow, soundEffects: &soundEffects)
                } else {
                    activePipeTransition = nil
                    currentSnapshot.sceneMode = .playing
                }
            } else {
                // Return from sub-area to main area (or intra-area pipe teleport)
                let preservedDefeats = (currentSnapshot.subAreaID != nil)
                    ? savedMainDefeatedSpawns
                    : defeatedSpawnIndices
                loadAreaFromCurrentLevel(
                    subAreaID: nil,
                    preserveForm: true,
                    useCheckpoint: false,
                    overrideCol: trigger.exitCol,
                    overrideRow: trigger.exitRow,
                    restoringMainTiles: savedMainAreaTiles,
                    restoringDefeatedSpawns: preservedDefeats
                )
                savedMainAreaTiles = nil
                savedMainDefeatedSpawns = nil

                if trigger.exitDirection == .up {
                    startPipeExitUp(col: trigger.exitCol, topStandingRow: trigger.exitRow, soundEffects: &soundEffects)
                } else {
                    activePipeTransition = nil
                    currentSnapshot.sceneMode = .playing
                }
            }

        case .exiting:
            activePipeTransition = nil
            currentSnapshot.mario.vx = 0
            currentSnapshot.mario.vy = 0
            currentSnapshot.mario.onGround = true
            currentSnapshot.mario.pose = .idle
            currentSnapshot.sceneMode = .playing
        }
    }

    private func startPipeExitUp(col: Double, topStandingRow: Double, soundEffects: inout [SoundEffect]) {
        let gridCol = Int(floor(col))
        let baseRow = max(0, Int(floor(topStandingRow)))
        var foundPipeRow: Int? = nil
        for candidateRow in baseRow...min(currentSnapshot.heightRows - 1, baseRow + 2) {
            let tk = tileAt(col: gridCol, row: candidateRow)
            if tk == .pipeTopLeft || tk == .pipeTopRight {
                foundPipeRow = candidateRow
                break
            }
        }

        let standingFeetY: Double
        var exitX = col * 16.0
        if let pipeRow = foundPipeRow {
            standingFeetY = Double(pipeRow * 16)
            if tileAt(col: gridCol, row: pipeRow) == .pipeTopLeft {
                exitX = Double(gridCol * 16) + 8.0
            } else if tileAt(col: gridCol, row: pipeRow) == .pipeTopRight {
                exitX = Double((gridCol - 1) * 16) + 8.0
            }
        } else {
            let gridRow = Int(round(topStandingRow))
            let tAtRow = tileAt(col: gridCol, row: gridRow)
            let resolvedRow = tAtRow.isSolidFromTopAndSides ? Double(gridRow - 1) : topStandingRow
            standingFeetY = (resolvedRow + 1.0) * 16.0
        }
        let targetY = standingFeetY - currentSnapshot.mario.hitboxHeight
        let slideDist = currentSnapshot.mario.hitboxHeight
        currentSnapshot.mario.x = exitX
        currentSnapshot.mario.y = targetY + slideDist
        currentSnapshot.mario.vx = 0
        currentSnapshot.mario.vy = 0
        currentSnapshot.mario.pose = .idle
        soundEffects.append(.pipeAndShrink)

        let maxCam = Double(max(0, currentSnapshot.widthCols * 16 - NESConstants.screenWidth))
        currentSnapshot.cameraX = isCameraLocked() ? 0.0 : max(0, min(maxCam, currentSnapshot.mario.x - 96.0))

        let frames = SMBPhysics.pipeSlideFrames
        activePipeTransition = ActivePipeTransition(
            trigger: PipeTrigger(col: Int(col), row: Int(topStandingRow), entryDirection: .up),
            phase: .exiting,
            framesRemaining: frames,
            dx: 0,
            dy: -slideDist / Double(frames)
        )
        currentSnapshot.sceneMode = .pipeTransition
    }

    private func stepVineClimbing(
        input: InputButtons,
        justPressed: InputButtons,
        soundEffects: inout [SoundEffect]
    ) {
        tickGameTimer(soundEffects: &soundEffects)
        if currentSnapshot.sceneMode != .vineClimbing { return }

        advanceBumpedTilesAndMultiCoinTimers()
        advanceEffectsOnly()

        var mario = currentSnapshot.mario
        mario.vx = 0
        mario.vy = 0
        mario.isCrouching = false

        // Authentic 1985 vine side-flip on Left / Right press
        if let vineX = activeVineX {
            if justPressed.contains(.left) {
                mario.x = vineX - 6.0
                mario.facing = .right
            } else if justPressed.contains(.right) {
                mario.x = vineX + 4.0
                mario.facing = .left
            }
        }

        if input.contains(.up) {
            mario.y -= SMBPhysics.vineClimbSpeed
            mario.pose = ((currentSnapshot.frameIndex / 6) % 2 == 0) ? .climb1 : .climb2
        } else if input.contains(.down) {
            let maxY = Double(currentSnapshot.heightRows * 16) - mario.hitboxHeight - 32.0
            mario.y = min(maxY, mario.y + SMBPhysics.vineClimbSpeed)
            mario.pose = ((currentSnapshot.frameIndex / 6) % 2 == 0) ? .climb1 : .climb2
        } else {
            mario.pose = .climb1
        }

        if justPressed.contains(.jump) {
            mario.vy = -3.8
            if input.contains(.left) {
                mario.vx = -1.25
                mario.facing = .left
            } else if input.contains(.right) {
                mario.vx = 1.25
                mario.facing = .right
            }
            takeoffSpeed = abs(mario.vx)
            activeHoldGravity = SMBPhysics.holdGravitySlow
            activeFallGravity = SMBPhysics.fallGravitySlow
            mario.onGround = false
            mario.pose = .jump
            didJumpAirborne = true
            activeVineX = nil
            currentSnapshot.mario = mario
            currentSnapshot.sceneMode = .playing
            soundEffects.append(mario.form == .small ? .jumpSmall : .jumpSuper)
            return
        }

        // Climb past top of screen -> transition to cloud sky bonus subArea if configured
        if mario.y <= 8.0, let vineSubID = activeLevel.vineSubAreaID,
           let sub = activeLevel.subAreas.first(where: { $0.id == vineSubID }) {
            currentSnapshot.mario = mario
            savedMainAreaTiles = currentSnapshot.tiles
            savedMainCameraX = currentSnapshot.cameraX
            savedMainDefeatedSpawns = defeatedSpawnIndices
            activeVineX = nil
            loadAreaFromCurrentLevel(
                subAreaID: vineSubID,
                preserveForm: true,
                useCheckpoint: false,
                overrideCol: sub.startCol,
                overrideRow: sub.startRow
            )
            currentSnapshot.sceneMode = .playing
            return
        }

        mario.y = max(8.0, mario.y)
        currentSnapshot.mario = mario
    }

    // MARK: - Active Gameplay Frame Step

    private func stepPlaying(
        input: InputButtons,
        justPressed: InputButtons,
        soundEffects: inout [SoundEffect]
    ) {
        levelPlayFrameCount += 1
        updateCurrentGhostSample()
        advanceBumpedTilesAndMultiCoinTimers()

        // 1. Tick stage countdown timer (skip inside Warp Zone chambers)
        let inWarpChamber = activePipes.contains {
            $0.warpWorld != nil && abs(Double($0.col * 16) - currentSnapshot.mario.x) < 256.0
        } && currentSnapshot.banners.contains { $0.text.uppercased().contains("WARP") }

        if !inWarpChamber {
            tickGameTimer(soundEffects: &soundEffects)
            if currentSnapshot.sceneMode != .playing {
                return
            }
        }

        if currentSnapshot.trainerConfig.infiniteLives && currentSnapshot.lives < 99 {
            currentSnapshot.lives = 99
        }
        if currentSnapshot.trainerConfig.keepBestPowerUp && currentSnapshot.mario.form != .fire {
            upgradeMarioToFireSafely()
        }

        var mario = currentSnapshot.mario
        let wasGroundedAtTickStart = mario.onGround

        // 2. Tick Mario transient timers (starman, post-damage flicker, fire throw pose, skid audio)
        if currentSnapshot.trainerConfig.starmanInvincible {
            mario.starTimer = max(mario.starTimer, 240)
        } else if mario.starTimer > 0 {
            mario.starTimer -= 1
        }
        if mario.invincibleTimer > 0 {
            mario.invincibleTimer -= 1
            mario.visible = (mario.invincibleTimer % 4) < 2
        } else {
            mario.visible = true
        }
        if mario.fireThrowTimer > 0 {
            mario.fireThrowTimer -= 1
        }
        if swimStrokeTimer > 0 {
            swimStrokeTimer -= 1
        }
        if skidSoundCooldown > 0 {
            skidSoundCooldown -= 1
        }

        // 3. Check vertical/horizontal pipe entry before movement (including swimming into underwater side pipes)
        if (mario.onGround || currentSnapshot.theme == .underwater),
           tryEnterPipe(mario: &mario, input: input, soundEffects: &soundEffects) {
            currentSnapshot.mario = mario
            return
        }

        // 4. Crouch handling for Super / Fire Mario
        updateCrouchState(mario: &mario, input: input)

        // 5. Fireball throwing (edge-triggered on .run when Fire Mario and not crouching)
        if mario.form == .fire && !mario.isCrouching && justPressed.contains(.run) {
            let activeFireballs = currentSnapshot.projectiles.reduce(into: 0) { count, proj in
                if proj.alive && proj.kind == .marioFireball { count += 1 }
            }
            if activeFireballs < 2 {
                let fbID = allocateEntityID()
                let spawnX = (mario.facing == .right) ? (mario.x + 12.0) : (mario.x - 4.0)
                let spawnY = mario.y + 8.0
                let speedX = (mario.facing == .right) ? SMBPhysics.fireballSpeedX : -SMBPhysics.fireballSpeedX
                currentSnapshot.projectiles.append(
                    ProjectileEntity(
                        id: fbID,
                        kind: .marioFireball,
                        x: spawnX,
                        y: spawnY,
                        vx: speedX,
                        vy: 3.0
                    )
                )
                mario.fireThrowTimer = 8
                soundEffects.append(.fireball)
            }
        }

        // 6. Horizontal & vertical velocity update (Overworld/Castle vs Underwater)
        if currentSnapshot.theme == .underwater {
            applyUnderwaterMovement(
                mario: &mario,
                input: input,
                justPressed: justPressed,
                soundEffects: &soundEffects
            )
        } else {
            applyStandardMovement(
                mario: &mario,
                input: input,
                justPressed: justPressed,
                soundEffects: &soundEffects
            )
        }

        // 7. Step moving platforms first so platform deltas carry Mario accurately
        stepMovingPlatforms(mario: &mario, soundEffects: &soundEffects)

        // 8. Horizontal translation & X-axis solid tile resolution (bidirectional by default!)
        let prevMarioX = mario.x
        mario.x += mario.vx
        let minAllowedX: Double = (classicOneWayCamera && !isCameraLocked())
            ? currentSnapshot.cameraX
            : 0.0
        let maxAllowedX = Double(max(16, currentSnapshot.widthCols * 16) - 16)
        if mario.x < minAllowedX {
            mario.x = minAllowedX
            if mario.vx < 0 { mario.vx = 0 }
        } else if mario.x > maxAllowedX {
            mario.x = maxAllowedX
            if mario.vx > 0 { mario.vx = 0 }
        }

        var hitSidePipe = false
        resolveHorizontalTileCollisions(
            mario: &mario,
            prevX: prevMarioX,
            hitSidePipe: &hitSidePipe,
            soundEffects: &soundEffects
        )

        // Check side-pipe entry right as Mario pushes against a horizontal pipe mouth
        if (mario.onGround || currentSnapshot.theme == .underwater) && input.contains(.right) {
            if tryEnterPipe(mario: &mario, input: input, soundEffects: &soundEffects) {
                currentSnapshot.mario = mario
                return
            }
        }

        // 9. Vertical translation, gravity & Y-axis ceiling/floor/spring/platform resolution
        var bumpedCellsThisTick: [GridPoint] = []
        var deferredPowerUps: [(kind: ItemKind, col: Int, row: Int)] = []

        let prevMarioY = mario.y
        let prevFeetY = mario.y + mario.hitboxHeight
        mario.y += mario.vy

        if currentSnapshot.theme == .underwater {
            var waterGrav = SMBPhysics.underwaterGravity
            if mario.y > 132.0 && isOverUnderwaterAbyss(marioX: mario.x) {
                waterGrav += SMBPhysics.underwaterPitSuction
            }
            mario.vy = min(SMBPhysics.underwaterMaxSinkSpeed, mario.vy + waterGrav)
            if mario.y < SMBPhysics.underwaterSurfaceCeilingY {
                mario.y = SMBPhysics.underwaterSurfaceCeilingY
                if mario.vy < 0 { mario.vy = 0 }
            }
        } else {
            let g = (mario.vy < 0 && input.contains(.jump)) ? activeHoldGravity : activeFallGravity
            mario.vy = min(SMBPhysics.maxFallSpeed, mario.vy + g)
        }

        let preLandingVy = mario.vy

        resolveVerticalCollisions(
            mario: &mario,
            prevY: prevMarioY,
            prevFeetY: prevFeetY,
            input: input,
            bumpedCellsThisTick: &bumpedCellsThisTick,
            deferredPowerUps: &deferredPowerUps,
            soundEffects: &soundEffects
        )

        let justLandedFromAirThisTick = !wasGroundedAtTickStart && mario.onGround && preLandingVy > 0.35

        if wasGroundedAtTickStart && !mario.onGround && !didJumpAirborne {
            // Walked off a ledge without jumping: lock airborne speed tier & fall gravity cleanly
            takeoffSpeed = abs(mario.vx)
            activeFallGravity = (takeoffSpeed >= SMBPhysics.dashJumpSpeedThreshold)
                ? SMBPhysics.fallGravityDash
                : SMBPhysics.fallGravitySlow
        }

        // 10. Check static grid coins, lava hazards, flagpole, Bowser axe, vine grab & pits
        currentSnapshot.mario = mario
        if evaluateGridTriggersAndGoals(input: input, soundEffects: &soundEffects) {
            return
        }
        mario = currentSnapshot.mario

        // 11. Update smooth bidirectional camera (or optional 1985 one-way lock) & castle maze loops
        let prevCameraX = currentSnapshot.cameraX
        updateCameraAndMazeCheckpoints(mario: &mario, prevMarioX: prevMarioX)
        currentSnapshot.mario = mario

        // Re-awaken unkilled off-screen spawns when scrolling bidirectionally into unexplored/revisited edges
        if !classicOneWayCamera && abs(currentSnapshot.cameraX - prevCameraX) > 0.001 {
            replenishOffscreenUnkilledEnemies(prevCameraX: prevCameraX)
        }

        // 12. Invoke Lane 2 Entity System (enemies, items, projectiles, stomp/shell/Bowser interactions)
        let prevForm = mario.form
        let prevVyBeforeEntity = mario.vy
        let prevFeetBeforeEntity = mario.y + mario.hitboxHeight

        var preStepEnemyStates: [Int: EnemyEntity] = [:]
        preStepEnemyStates.reserveCapacity(currentSnapshot.enemies.count)
        for enemy in currentSnapshot.enemies {
            preStepEnemyStates[enemy.id] = enemy
            if enemy.phase == .squished || enemy.phase == .flippedDead {
                if let sIdx = entitySpawnIndexByID[enemy.id] {
                    defeatedSpawnIndices.insert(sIdx)
                }
            }
        }

        var prevFireballPos: [Int: (Double, Double)] = [:]
        for p in currentSnapshot.projectiles where p.alive && p.kind == .marioFireball {
            prevFireballPos[p.id] = (p.x, p.y)
        }
        var prevEmergingCoinTimers: [Int: Int] = [:]
        for it in currentSnapshot.items where it.alive && it.kind == .emergingCoin {
            prevEmergingCoinTimers[it.id] = it.timer
        }
        var prevEffectTimers: [Int: Int] = [:]
        for ef in currentSnapshot.effects {
            prevEffectTimers[ef.id] = ef.timer
        }

        var entityMario = currentSnapshot.mario
        if justLandedFromAirThisTick {
            // Preserve downward landing velocity into entity step so landing on a floor tile simultaneous
            // with touching a ground enemy's head resolves as an authentic stomp rather than side damage
            entityMario.vy = preLandingVy
            entityMario.onGround = false
        }

        var entityCtx = EntityStepContext(
            frameIndex: currentSnapshot.frameIndex,
            levelID: currentSnapshot.levelID,
            theme: currentSnapshot.theme,
            widthCols: currentSnapshot.widthCols,
            heightRows: currentSnapshot.heightRows,
            cameraX: currentSnapshot.cameraX,
            tiles: currentSnapshot.tiles,
            mario: entityMario,
            enemies: currentSnapshot.enemies,
            items: currentSnapshot.items,
            projectiles: currentSnapshot.projectiles,
            effects: currentSnapshot.effects,
            nextEntityID: nextEntityID,
            bumpedCellsThisTick: bumpedCellsThisTick,
            trainerConfig: currentSnapshot.trainerConfig
        )

        for spawn in deferredPowerUps {
            MarioEntitySystem.spawnPowerUp(
                in: &entityCtx,
                kind: spawn.kind,
                col: spawn.col,
                row: spawn.row
            )
        }

        MarioEntitySystem.stepAll(context: &entityCtx)

        if justLandedFromAirThisTick && entityCtx.mario.vy > 0 {
            entityCtx.mario.vy = 0
            entityCtx.mario.onGround = true
        }

        // Reconcile permanently killed/pit-fallen enemies vs camera-distance culled enemies
        reconcilePostStepEnemySpawns(
            preStepEnemies: preStepEnemyStates,
            postStepEnemies: entityCtx.enemies
        )

        // Authentic 1985 variable-height stomp bounce when holding Jump (A)
        if prevVyBeforeEntity >= -0.25 &&
           entityCtx.mario.vy < -3.0 &&
           !entityCtx.mario.onGround &&
           entityCtx.soundEffects.contains(.stomp) {
            activeHoldGravity = SMBPhysics.holdGravityMid
            activeFallGravity = SMBPhysics.fallGravityMid
            if input.contains(.jump) {
                entityCtx.mario.vy = min(entityCtx.mario.vy, SMBPhysics.heldStompBounceVy)
            }
        }

        // Write back EntityStepContext state
        nextEntityID = entityCtx.nextEntityID
        currentSnapshot.tiles = entityCtx.tiles
        currentSnapshot.mario = entityCtx.mario
        currentSnapshot.enemies = entityCtx.enemies
        currentSnapshot.items = entityCtx.items
        currentSnapshot.projectiles = entityCtx.projectiles
        currentSnapshot.effects = entityCtx.effects

        if entityCtx.scoreDelta != 0 {
            addScore(entityCtx.scoreDelta)
        }
        if entityCtx.coinsDelta > 0 {
            addCoins(entityCtx.coinsDelta, soundEffects: &soundEffects)
        }
        if entityCtx.livesDelta != 0 {
            currentSnapshot.lives = max(0, currentSnapshot.lives + entityCtx.livesDelta)
        }
        if !entityCtx.soundEffects.isEmpty {
            soundEffects.append(contentsOf: entityCtx.soundEffects)
        }

        // Step any fireballs / emerging coins / effects not stepped by Lane 2
        stepFallbackProjectilesItemsAndEffects(
            prevFireballPos: prevFireballPos,
            prevEmergingCoinTimers: prevEmergingCoinTimers,
            prevEffectTimers: prevEffectTimers,
            soundEffects: &soundEffects
        )

        // Handle entity-triggered death, axe, or form transformation
        if entityCtx.triggeredMarioDeath {
            if currentSnapshot.trainerConfig.starmanInvincible {
                // Starman invincibility blocks all enemy/projectile deaths
                currentSnapshot.mario.starTimer = max(currentSnapshot.mario.starTimer, 240)
            } else if currentSnapshot.trainerConfig.keepBestPowerUp {
                // Keep best power-up blocks enemy/projectile death and grants brief i-frames
                upgradeMarioToFireSafely()
                currentSnapshot.mario.invincibleTimer = max(currentSnapshot.mario.invincibleTimer, 60)
            } else {
                triggerMarioDeath(pitFall: false)
                return
            }
        }

        if let axeC = entityCtx.triggeredAxeCol {
            triggerBowserAxeSequence(axeCol: axeC, soundEffects: &soundEffects)
            return
        }

        if let targetForm = entityCtx.triggeredTransform {
            if currentSnapshot.trainerConfig.keepBestPowerUp && targetForm != .fire {
                // Never downgrade from Fire while keepBestPowerUp is active
                upgradeMarioToFireSafely()
                currentSnapshot.mario.invincibleTimer = max(currentSnapshot.mario.invincibleTimer, 60)
            } else {
                applyMarioTransformation(
                    from: prevForm,
                    to: targetForm,
                    anchorFeetY: prevFeetBeforeEntity,
                    soundEffects: &soundEffects
                )
                return
            }
        }

        // Check if Mario wants to latch onto an active vine item
        if input.contains(.up) {
            let mBox = currentSnapshot.mario.hitbox
            if let vine = currentSnapshot.items.first(where: {
                $0.alive && $0.kind == .vine &&
                AABB(x: $0.x + 4, y: $0.y, width: 8, height: max(16, $0.spawnOriginY - $0.y + 16)).intersects(mBox)
            }) {
                activeVineX = vine.x
                currentSnapshot.mario.x = vine.x - 4.0
                currentSnapshot.mario.facing = .right
                currentSnapshot.mario.vx = 0
                currentSnapshot.mario.vy = 0
                currentSnapshot.mario.pose = .climb1
                currentSnapshot.sceneMode = .vineClimbing
                return
            }
        }

        // 13. Finalize Mario animation pose for this tick
        updateMarioPose()
    }

    // MARK: - Horizontal & Vertical Movement Physics

    private func updateCrouchState(mario: inout MarioState, input: InputButtons) {
        if mario.form == .small {
            if mario.isCrouching {
                mario.isCrouching = false
            }
            return
        }

        if mario.onGround {
            if input.contains(.down) {
                if !mario.isCrouching {
                    // Keep feet planted when shrinking hitbox 32 -> 16
                    mario.isCrouching = true
                    mario.y += 16.0
                }
            } else if mario.isCrouching {
                // Only stand up if ceiling 16px above head is clear; otherwise slide out cleanly
                if canUncrouchAt(x: mario.x, crouchedTopY: mario.y) {
                    mario.isCrouching = false
                    mario.y -= 16.0
                } else if abs(mario.vx) < 0.4 {
                    mario.vx = (mario.facing == .right) ? 0.65 : -0.65
                }
            }
        }
    }

    private func canUncrouchAt(x: Double, crouchedTopY: Double) -> Bool {
        let testTopY = crouchedTopY - 16.0
        guard testTopY >= 0 else { return true }
        let topRow = Int(floor((testTopY + 1.0) / 16.0))
        let colL = Int(floor((x + 2.05) / 16.0))
        let colR = Int(floor((x + 13.95) / 16.0))
        for c in colL...colR {
            if isSolidTile(col: c, row: topRow) {
                return false
            }
        }
        return true
    }

    private func applyStandardMovement(
        mario: inout MarioState,
        input: InputButtons,
        justPressed: InputButtons,
        soundEffects: inout [SoundEffect]
    ) {
        let moveLeft = input.contains(.left) && !input.contains(.right) && !(mario.isCrouching && mario.onGround)
        let moveRight = input.contains(.right) && !input.contains(.left) && !(mario.isCrouching && mario.onGround)
        let holdingRun = input.contains(.run)

        if holdingRun && (moveLeft || moveRight) {
            sprintMomentumFrames = 10
        } else if mario.onGround && sprintMomentumFrames > 0 {
            sprintMomentumFrames -= 1
        }

        let speedMul = currentSnapshot.trainerConfig.superSpeed ? 1.60 : 1.0
        let accelMul = currentSnapshot.trainerConfig.superSpeed ? 1.65 : 1.0
        let maxSpeed = ((holdingRun || sprintMomentumFrames > 0) ? SMBPhysics.maxRunSpeed : SMBPhysics.maxWalkSpeed) * speedMul
        let accel = (holdingRun ? SMBPhysics.runAcceleration : SMBPhysics.walkAcceleration) * accelMul

        if mario.onGround {
            mario.isSkidding = false
            if moveRight {
                if mario.vx < -SMBPhysics.skidTurnaroundSpeed {
                    mario.vx += SMBPhysics.skidDeceleration
                    mario.isSkidding = true
                    if skidSoundCooldown == 0 {
                        soundEffects.append(.skid)
                        skidSoundCooldown = 7
                    }
                } else {
                    mario.facing = .right
                    if mario.vx < 0 {
                        mario.vx = SMBPhysics.minWalkSpeed
                    } else if mario.vx < SMBPhysics.minWalkSpeed {
                        mario.vx = SMBPhysics.minWalkSpeed
                    } else if mario.vx <= maxSpeed {
                        mario.vx = min(maxSpeed, mario.vx + accel)
                    } else {
                        mario.vx = max(maxSpeed, mario.vx - SMBPhysics.releaseDeceleration)
                    }
                }
            } else if moveLeft {
                if mario.vx > SMBPhysics.skidTurnaroundSpeed {
                    mario.vx -= SMBPhysics.skidDeceleration
                    mario.isSkidding = true
                    if skidSoundCooldown == 0 {
                        soundEffects.append(.skid)
                        skidSoundCooldown = 7
                    }
                } else {
                    mario.facing = .left
                    if mario.vx > 0 {
                        mario.vx = -SMBPhysics.minWalkSpeed
                    } else if mario.vx > -SMBPhysics.minWalkSpeed {
                        mario.vx = -SMBPhysics.minWalkSpeed
                    } else if mario.vx >= -maxSpeed {
                        mario.vx = max(-maxSpeed, mario.vx - accel)
                    } else {
                        mario.vx = min(-maxSpeed, mario.vx + SMBPhysics.releaseDeceleration)
                    }
                }
            } else {
                // Ground friction deceleration (also applies while crouch-sliding!)
                if mario.vx > 0 {
                    mario.vx = max(0, mario.vx - SMBPhysics.releaseDeceleration)
                } else if mario.vx < 0 {
                    mario.vx = min(0, mario.vx + SMBPhysics.releaseDeceleration)
                }
            }

            // Three-tier speed-dependent jump initiation (1985 smbdis.asm + optional High Jump trainer multiplier)
            if justPressed.contains(.jump) {
                let speed = abs(mario.vx)
                takeoffSpeed = speed
                if speed >= SMBPhysics.dashJumpSpeedThreshold {
                    mario.vy = SMBPhysics.jumpVelDash
                    activeHoldGravity = SMBPhysics.holdGravityDash
                    activeFallGravity = SMBPhysics.fallGravityDash
                } else if speed >= SMBPhysics.midJumpSpeedThreshold {
                    mario.vy = SMBPhysics.jumpVelMid
                    activeHoldGravity = SMBPhysics.holdGravityMid
                    activeFallGravity = SMBPhysics.fallGravityMid
                } else {
                    mario.vy = SMBPhysics.jumpVelSlow
                    activeHoldGravity = SMBPhysics.holdGravitySlow
                    activeFallGravity = SMBPhysics.fallGravitySlow
                }
                if currentSnapshot.trainerConfig.highJump {
                    mario.vy *= 1.26
                    activeHoldGravity *= 0.84
                }
                mario.onGround = false
                mario.isSkidding = false
                didJumpAirborne = true
                soundEffects.append(mario.form == .small ? .jumpSmall : .jumpSuper)
            }
        } else {
            // Authentic 1985 smbdis.asm airborne horizontal control (+ optional Super Speed trainer multiplier):
            mario.isSkidding = false
            let baseAirCap = (takeoffSpeed >= SMBPhysics.airDashTakeoffThreshold || abs(mario.vx) > SMBPhysics.maxWalkSpeed)
                ? SMBPhysics.maxRunSpeed
                : SMBPhysics.maxWalkSpeed
            let airCap = baseAirCap * speedMul

            if input.contains(.right) && !input.contains(.left) {
                if mario.vx >= 0 {
                    let fwdAccel = ((abs(mario.vx) >= SMBPhysics.maxWalkSpeed)
                        ? SMBPhysics.runAcceleration
                        : SMBPhysics.walkAcceleration) * accelMul
                    mario.vx = min(airCap, mario.vx + fwdAccel)
                } else {
                    let revDecel: Double
                    if abs(mario.vx) >= SMBPhysics.maxWalkSpeed {
                        revDecel = SMBPhysics.runAcceleration * accelMul
                    } else if takeoffSpeed >= SMBPhysics.airDashTakeoffThreshold {
                        revDecel = SMBPhysics.releaseDeceleration * accelMul
                    } else {
                        revDecel = SMBPhysics.walkAcceleration * accelMul
                    }
                    mario.vx = min(airCap, mario.vx + revDecel)
                }
            } else if input.contains(.left) && !input.contains(.right) {
                if mario.vx <= 0 {
                    let fwdAccel = ((abs(mario.vx) >= SMBPhysics.maxWalkSpeed)
                        ? SMBPhysics.runAcceleration
                        : SMBPhysics.walkAcceleration) * accelMul
                    mario.vx = max(-airCap, mario.vx - fwdAccel)
                } else {
                    let revDecel: Double
                    if abs(mario.vx) >= SMBPhysics.maxWalkSpeed {
                        revDecel = SMBPhysics.runAcceleration * accelMul
                    } else if takeoffSpeed >= SMBPhysics.airDashTakeoffThreshold {
                        revDecel = SMBPhysics.releaseDeceleration * accelMul
                    } else {
                        revDecel = SMBPhysics.walkAcceleration * accelMul
                    }
                    mario.vx = max(-airCap, mario.vx - revDecel)
                }
            }

            // Trainer: Continuous mid-air multi-jump (strict rising-edge trigger, crisp upward impulse)
            if currentSnapshot.trainerConfig.continuousJump && justPressed.contains(.jump) {
                let speed = abs(mario.vx)
                takeoffSpeed = max(takeoffSpeed, speed)
                mario.vy = currentSnapshot.trainerConfig.highJump ? -6.10 : -4.85
                activeHoldGravity = currentSnapshot.trainerConfig.highJump
                    ? SMBPhysics.holdGravityMid * 0.84
                    : SMBPhysics.holdGravityMid
                activeFallGravity = SMBPhysics.fallGravityMid
                mario.onGround = false
                mario.isSkidding = false
                didJumpAirborne = true
                mario.pose = .jump
                soundEffects.append(mario.form == .small ? .jumpSmall : .jumpSuper)
            }
        }
    }

    private func applyUnderwaterMovement(
        mario: inout MarioState,
        input: InputButtons,
        justPressed: InputButtons,
        soundEffects: inout [SoundEffect]
    ) {
        mario.isSkidding = false
        let moveLeft = input.contains(.left) && !input.contains(.right) && !(mario.isCrouching && mario.onGround)
        let moveRight = input.contains(.right) && !input.contains(.left) && !(mario.isCrouching && mario.onGround)
        let waterSpeedMul = currentSnapshot.trainerConfig.superSpeed ? 1.60 : 1.0
        let maxSpeed = (mario.onGround ? SMBPhysics.maxUnderwaterFloorSpeed : SMBPhysics.maxUnderwaterSwimSpeed) * waterSpeedMul
        let waterAccel = SMBPhysics.underwaterAcceleration * waterSpeedMul

        if moveRight {
            mario.facing = .right
            mario.vx = min(maxSpeed, mario.vx + waterAccel)
        } else if moveLeft {
            mario.facing = .left
            mario.vx = max(-maxSpeed, mario.vx - waterAccel)
        } else {
            if mario.vx > 0 {
                mario.vx = max(0, mario.vx - SMBPhysics.underwaterDrag)
            } else if mario.vx < 0 {
                mario.vx = min(0, mario.vx + SMBPhysics.underwaterDrag)
            }
        }

        if justPressed.contains(.jump) {
            let nearSurface = mario.y <= SMBPhysics.underwaterSurfaceCeilingY + 12.0
            if currentSnapshot.trainerConfig.continuousJump || currentSnapshot.trainerConfig.highJump {
                mario.vy = nearSurface ? -1.2 : (currentSnapshot.trainerConfig.highJump ? -2.85 : -2.6)
            } else {
                mario.vy = nearSurface ? SMBPhysics.underwaterSurfaceImpulse : SMBPhysics.underwaterSwimImpulse
            }
            mario.onGround = false
            didJumpAirborne = false
            swimStrokeTimer = 14
            soundEffects.append(.stomp)
        }
    }

    private func isOverUnderwaterAbyss(marioX: Double) -> Bool {
        let centerCol = Int(floor((marioX + 8.0) / 16.0))
        guard centerCol >= 0, centerCol < currentSnapshot.widthCols, currentSnapshot.heightRows >= 14 else {
            return false
        }
        for r in 12..<currentSnapshot.heightRows {
            if isSolidTile(col: centerCol, row: r) {
                return false
            }
        }
        return true
    }

    // MARK: - Tile, Block Bump & Moving Platform Collisions

    private func resolveHorizontalTileCollisions(
        mario: inout MarioState,
        prevX: Double,
        hitSidePipe: inout Bool,
        soundEffects: inout [SoundEffect]
    ) {
        let feetY = mario.y + mario.hitboxHeight
        let topY = mario.y + 1.5
        let bottomY = feetY - 1.5
        guard bottomY > 0 && topY < Double(currentSnapshot.heightRows * 16) else { return }

        let rowTop = max(0, Int(floor(topY / 16.0)))
        let rowBottom = min(currentSnapshot.heightRows - 1, Int(floor(bottomY / 16.0)))
        guard rowTop <= rowBottom else { return }

        @inline(__always)
        func isTraversableExposedFloorLip(col: Int, row: Int) -> Bool {
            guard row == rowBottom, row > 0, mario.vy >= 0 else { return false }
            let surfaceTopY = Double(row * 16)
            let sinkIntoLip = feetY - surfaceTopY
            guard sinkIntoLip >= 0 && sinkIntoLip <= SMBPhysics.floorLipStepUpTolerance else { return false }
            // Only glide onto exposed top surfaces where Mario's body above `row` has clear headroom
            let neededClearRows = (mario.hitboxHeight > 20.0) ? 2 : 1
            for checkUp in 1...neededClearRows {
                if row - checkUp >= 0 && isSolidTile(col: col, row: row - checkUp) {
                    return false
                }
            }
            return true
        }

        if mario.x >= prevX {
            let rightEdge = mario.x + 14.0
            let colR = Int(floor(rightEdge / 16.0))
            for r in rowTop...rowBottom {
                let kind = tileAt(col: colR, row: r)
                if kind == .coinTile {
                    collectGridCoin(col: colR, row: r, soundEffects: &soundEffects)
                    continue
                }
                if isSolidTile(col: colR, row: r) {
                    if isTraversableExposedFloorLip(col: colR, row: r) {
                        continue
                    }
                    if kind == .sidePipeTopLeft || kind == .sidePipeBottomLeft {
                        hitSidePipe = true
                    }
                    mario.x = Double(colR * 16) - 14.0
                    if mario.vx > 0 { mario.vx = 0 }
                    mario.isSkidding = false
                    break
                }
            }
        }

        if mario.x <= prevX {
            let leftEdge = mario.x + 2.0
            let colL = Int(floor(leftEdge / 16.0))
            for r in rowTop...rowBottom {
                let kind = tileAt(col: colL, row: r)
                if kind == .coinTile {
                    collectGridCoin(col: colL, row: r, soundEffects: &soundEffects)
                    continue
                }
                if isSolidTile(col: colL, row: r) {
                    if isTraversableExposedFloorLip(col: colL, row: r) {
                        continue
                    }
                    mario.x = Double((colL + 1) * 16) - 2.0
                    if mario.vx < 0 { mario.vx = 0 }
                    mario.isSkidding = false
                    break
                }
            }
        }
    }

    private func resolveVerticalCollisions(
        mario: inout MarioState,
        prevY: Double,
        prevFeetY: Double,
        input: InputButtons,
        bumpedCellsThisTick: inout [GridPoint],
        deferredPowerUps: inout [(kind: ItemKind, col: Int, row: Int)],
        soundEffects: inout [SoundEffect]
    ) {
        if mario.vy < 0 {
            // Upward ceiling & hidden block collision with authentic Corner Correction
            mario.onGround = false
            guard mario.y >= 0 && mario.y < Double(currentSnapshot.heightRows * 16) else { return }

            let headRow = Int(floor(mario.y / 16.0))
            let tileBottomY = Double((headRow + 1) * 16)

            func hitsCeilingTile(_ col: Int) -> Bool {
                let kind = tileAt(col: col, row: headRow)
                if kind == .hiddenCoin || kind == .hiddenOneUp {
                    return prevY >= tileBottomY - 4.0
                }
                return isSolidTile(col: col, row: headRow)
            }

            var colL = Int(floor((mario.x + 2.5) / 16.0))
            var colR = Int(floor((mario.x + 13.5) / 16.0))

            // Corner Correction: if clipping outer 4px of a solid block with an open shaft beside it, nudge sideways
            if colL != colR {
                let hitL = hitsCeilingTile(colL)
                let hitR = hitsCeilingTile(colR)
                if !hitL && hitR {
                    let kindR = tileAt(col: colR, row: headRow)
                    let overlapR = (mario.x + 14.0) - Double(colR * 16)
                    if kindR != .hiddenCoin && kindR != .hiddenOneUp &&
                       overlapR <= SMBPhysics.cornerClipTolerance &&
                       !isSolidTile(col: colL, row: min(currentSnapshot.heightRows - 1, headRow + 1)) {
                        mario.x = Double(colR * 16) - 14.05
                    }
                } else if hitL && !hitR {
                    let kindL = tileAt(col: colL, row: headRow)
                    let overlapL = Double((colL + 1) * 16) - (mario.x + 2.0)
                    if kindL != .hiddenCoin && kindL != .hiddenOneUp &&
                       overlapL <= SMBPhysics.cornerClipTolerance &&
                       !isSolidTile(col: colR, row: min(currentSnapshot.heightRows - 1, headRow + 1)) {
                        mario.x = Double((colL + 1) * 16) - 1.95
                    }
                }
                colL = Int(floor((mario.x + 2.5) / 16.0))
                colR = Int(floor((mario.x + 13.5) / 16.0))
            }

            var candidateCols: [Int] = []
            for c in colL...colR where hitsCeilingTile(c) {
                candidateCols.append(c)
            }

            if !candidateCols.isEmpty {
                let marioCenterX = mario.x + 8.0
                let targetCol = candidateCols.min { a, b in
                    abs(Double(a * 16 + 8) - marioCenterX) < abs(Double(b * 16 + 8) - marioCenterX)
                } ?? candidateCols[0]

                mario.y = tileBottomY
                handleCeilingBlockHit(
                    col: targetCol,
                    row: headRow,
                    mario: &mario,
                    bumpedCellsThisTick: &bumpedCellsThisTick,
                    deferredPowerUps: &deferredPowerUps,
                    soundEffects: &soundEffects
                )
            }
        } else {
            // Downward floor, springboard & moving platform landing
            mario.onGround = false
            let feetY = mario.y + mario.hitboxHeight
            let footRow = Int(floor(feetY / 16.0))

            if footRow >= 0 && footRow < currentSnapshot.heightRows {
                let colL = Int(floor((mario.x + 2.05) / 16.0))
                let colR = Int(floor((mario.x + 13.95) / 16.0))
                let rowTopY = Double(footRow * 16)

                if prevFeetY <= rowTopY + 6.5 {
                    var hitSpring = false
                    var hitSolidFloor = false
                    for c in colL...colR {
                        let kind = tileAt(col: c, row: footRow)
                        if kind == .springTop {
                            hitSpring = true
                            break
                        }
                        if isSolidTile(col: c, row: footRow) &&
                           !isSolidTile(col: c, row: max(0, footRow - 1)) {
                            hitSolidFloor = true
                        } else if isSolidTile(col: c, row: footRow) && prevFeetY <= rowTopY + 1.5 {
                            hitSolidFloor = true
                        }
                    }

                    if hitSpring {
                        mario.y = rowTopY - mario.hitboxHeight
                        let highBounce = input.contains(.jump)
                        mario.vy = highBounce ? SMBPhysics.springHighLaunchVy : SMBPhysics.springLowLaunchVy
                        takeoffSpeed = abs(mario.vx)
                        activeHoldGravity = SMBPhysics.holdGravityDash
                        activeFallGravity = SMBPhysics.fallGravityMid
                        mario.onGround = false
                        didJumpAirborne = true
                        soundEffects.append(.jumpSuper)
                        return
                    } else if hitSolidFloor {
                        mario.y = rowTopY - mario.hitboxHeight
                        mario.vy = 0
                        mario.onGround = true
                        mario.stompChain = 0
                        didJumpAirborne = false
                        takeoffSpeed = abs(mario.vx)
                    }
                }
            }

            // Moving platform one-way top landing (horizontal carry already applied once per tick in stepMovingPlatforms)
            if !mario.onGround {
                for plat in currentSnapshot.platforms {
                    let overlapsX = (mario.x + 13.95) > plat.x && (mario.x + 2.05) < (plat.x + plat.width)
                    guard overlapsX else { continue }
                    let prevPlatY = plat.y - plat.vy
                    if prevFeetY <= max(plat.y, prevPlatY) + 6.5 && (mario.y + mario.hitboxHeight) >= plat.y {
                        mario.y = plat.y - mario.hitboxHeight
                        mario.vy = 0
                        mario.onGround = true
                        mario.stompChain = 0
                        didJumpAirborne = false
                        takeoffSpeed = abs(mario.vx)
                        break
                    }
                }
            }
        }
    }

    private func handleCeilingBlockHit(
        col: Int,
        row: Int,
        mario: inout MarioState,
        bumpedCellsThisTick: inout [GridPoint],
        deferredPowerUps: inout [(kind: ItemKind, col: Int, row: Int)],
        soundEffects: inout [SoundEffect]
    ) {
        let kind = tileAt(col: col, row: row)
        let pt = GridPoint(col: col, row: row)

        switch kind {
        case .questionCoin, .hiddenCoin:
            setTile(.usedBlock, col: col, row: row)
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            awardBlockCoin(col: col, row: row, soundEffects: &soundEffects)
            mario.vy = 0.8

        case .questionPowerUp, .brickPowerUp:
            setTile(.usedBlock, col: col, row: row)
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            let itemKind: ItemKind = (mario.form == .small) ? .superMushroom : .fireFlower
            deferredPowerUps.append((kind: itemKind, col: col, row: row))
            soundEffects.append(.powerUpAppear)
            mario.vy = 0.8

        case .questionStar, .brickStar:
            setTile(.usedBlock, col: col, row: row)
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            deferredPowerUps.append((kind: .starman, col: col, row: row))
            soundEffects.append(.powerUpAppear)
            mario.vy = 0.8

        case .questionOneUp, .brickOneUp, .hiddenOneUp:
            setTile(.usedBlock, col: col, row: row)
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            deferredPowerUps.append((kind: .oneUpMushroom, col: col, row: row))
            soundEffects.append(.powerUpAppear)
            mario.vy = 0.8

        case .brickVine:
            setTile(.usedBlock, col: col, row: row)
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            deferredPowerUps.append((kind: .vine, col: col, row: row))
            soundEffects.append(.vine)
            mario.vy = 0.8

        case .brickMultiCoin:
            var state = multiCoinStates[pt] ?? MultiCoinBrickState(
                hits: 0,
                remainingFrames: SMBPhysics.multiCoinWindowFrames
            )
            state.hits += 1
            registerBlockBump(at: pt, into: &bumpedCellsThisTick)
            awardBlockCoin(col: col, row: row, soundEffects: &soundEffects)

            if state.hits >= SMBPhysics.multiCoinMaxHits || state.remainingFrames <= 0 {
                setTile(.usedBlock, col: col, row: row)
                multiCoinStates.removeValue(forKey: pt)
            } else {
                multiCoinStates[pt] = state
            }
            mario.vy = 0.8

        case .brick:
            if mario.form == .small {
                registerBlockBump(at: pt, into: &bumpedCellsThisTick)
                soundEffects.append(.bump)
                mario.vy = 0.8
            } else {
                // Super / Fire Mario smashes brick into 4 parabolic fragments with crisp downward recoil!
                setTile(.empty, col: col, row: row)
                activeBumpFrames.removeValue(forKey: pt)
                currentSnapshot.bumpedTiles.removeValue(forKey: pt)
                bumpedCellsThisTick.append(pt)
                addScore(50)
                soundEffects.append(.breakBlock)
                spawnBrickDebris(col: col, row: row)
                mario.vy = 1.0
            }

        default:
            soundEffects.append(.bump)
            mario.vy = 0.8
        }
    }

    private func registerBlockBump(at pt: GridPoint, into list: inout [GridPoint]) {
        activeBumpFrames[pt] = 8
        currentSnapshot.bumpedTiles[pt] = -3.0
        list.append(pt)
    }

    private func awardBlockCoin(col: Int, row: Int, soundEffects: inout [SoundEffect]) {
        addScore(200)
        addCoins(1, soundEffects: &soundEffects)
        let originX = Double(col * 16)
        let originY = Double((row - 1) * 16)
        let coinID = allocateEntityID()
        currentSnapshot.items.append(
            ItemEntity(
                id: coinID,
                kind: .emergingCoin,
                x: originX,
                y: originY,
                vx: 0,
                vy: -4.2,
                spawnOriginY: originY,
                emerging: true,
                animFrame: 0,
                timer: 0,
                alive: true
            )
        )
    }

    private func spawnBrickDebris(col: Int, row: Int) {
        let baseX = Double(col * 16)
        let baseY = Double(row * 16)
        let specs: [(dx: Double, dy: Double, vx: Double, vy: Double)] = [
            (0, 0, -1.8, -5.4),
            (8, 0,  1.8, -5.4),
            (0, 8, -1.5, -3.4),
            (8, 8,  1.5, -3.4)
        ]
        for s in specs {
            currentSnapshot.effects.append(
                VisualEffect(
                    id: allocateEntityID(),
                    kind: .brickDebris,
                    x: baseX + s.dx,
                    y: baseY + s.dy,
                    vx: s.vx,
                    vy: s.vy,
                    maxTimer: 52
                )
            )
        }
    }

    // MARK: - Moving Platforms

    private func stepMovingPlatforms(mario: inout MarioState, soundEffects: inout [SoundEffect]) {
        guard !currentSnapshot.platforms.isEmpty else { return }
        let marioFeetY = mario.y + mario.hitboxHeight

        func isMarioOnPlatform(_ p: MovingPlatform) -> Bool {
            guard mario.onGround else { return false }
            let overlapsX = (mario.x + 13.95) > p.x && (mario.x + 2.05) < (p.x + p.width)
            let onTop = abs(marioFeetY - p.y) <= 3.5
            return overlapsX && onTop
        }

        var updated = currentSnapshot.platforms
        var balancePulleyDeltas: [Int: Double] = [:]
        var carriedPlatformIndex: Int? = nil

        for i in updated.indices {
            var p = updated[i]
            let standing = isMarioOnPlatform(p)
            if standing && carriedPlatformIndex == nil {
                carriedPlatformIndex = i
            }

            switch p.kind {
            case .elevatorUp:
                p.vx = 0
                p.vy = -1.0
                p.y += p.vy
                if p.y < p.minPos {
                    p.y = p.maxPos
                }

            case .elevatorDown:
                p.vx = 0
                p.vy = 1.0
                p.y += p.vy
                if p.y > p.maxPos {
                    p.y = p.minPos
                }

            case .oscillatingVertical:
                let oldY = p.y
                p.phase += 0.035
                let mid = 0.5 * (p.minPos + p.maxPos)
                let amp = 0.5 * (p.maxPos - p.minPos)
                p.y = mid + amp * sin(p.phase)
                p.vx = 0
                p.vy = p.y - oldY

            case .oscillatingHorizontal:
                let oldX = p.x
                p.phase += 0.032
                let mid = 0.5 * (p.minPos + p.maxPos)
                let amp = 0.5 * (p.maxPos - p.minPos)
                p.x = mid + amp * sin(p.phase)
                p.vx = p.x - oldX
                p.vy = 0

            case .falling:
                p.vx = 0
                if standing {
                    p.vy = min(2.6, p.vy + 0.14)
                    p.y += p.vy
                } else {
                    if p.vy > 0 {
                        p.vy = max(0, p.vy - 0.14)
                        p.y += p.vy
                    } else {
                        // Gently recover sunken falling platforms toward initial rest height (stored in minPos)
                        // so bidirectional backtracking never softlocks across wide athletic chasms
                        let restY = max(32.0, p.minPos)
                        let marioBlockingFromAbove = (mario.x + 14.0) > p.x &&
                            (mario.x + 2.0) < (p.x + p.width) &&
                            (mario.y + mario.hitboxHeight) > (p.y - 2.0) &&
                            mario.y < (p.y + 12.0)
                        if p.y > restY && !marioBlockingFromAbove {
                            let offscreen = (p.x + p.width < currentSnapshot.cameraX - 24.0) ||
                                            (p.x > currentSnapshot.cameraX + Double(NESConstants.screenWidth) + 24.0)
                            if offscreen && p.y > Double(currentSnapshot.heightRows * 16) {
                                p.y = restY
                            } else {
                                p.y = max(restY, p.y - 0.75)
                            }
                        }
                    }
                }

            case .balanceLift:
                p.vx = 0
                if p.linkedID == nil && p.phase < -900 {
                    // Pulley rope snapped: free-fall
                    p.vy = min(4.0, p.vy + 0.22)
                } else if standing {
                    p.vy = min(2.2, p.vy + 0.08)
                    if let partnerID = p.linkedID {
                        balancePulleyDeltas[partnerID, default: 0] -= p.vy
                    }
                } else {
                    p.vy *= 0.88
                    if abs(p.vy) < 0.02 { p.vy = 0 }
                }

            case .cloudRide:
                p.vy = 0
                if standing || p.phase > 0 {
                    p.phase = 1
                    p.vx = 1.25
                    p.x += p.vx
                    // If Mario backtracked far left of the cloud ride's start station while cloud drifted off-screen, reset it
                    let startX = p.minPos
                    if !standing &&
                       startX > 0 &&
                       p.x > currentSnapshot.cameraX + Double(NESConstants.screenWidth) + 48.0 &&
                       mario.x < startX - 32.0 {
                        p.x = startX
                        p.vx = 0
                        p.phase = 0
                    }
                } else {
                    p.vx = 0
                }
            }

            updated[i] = p
        }

        // Apply coupled balance lift motion & pulley snap check
        for i in updated.indices where updated[i].kind == .balanceLift {
            if let partnerDelta = balancePulleyDeltas[updated[i].id] {
                updated[i].vy = partnerDelta
            }
            updated[i].y += updated[i].vy

            if let partnerID = updated[i].linkedID,
               (updated[i].y <= updated[i].minPos || updated[i].y >= updated[i].maxPos) {
                addScore(1000)
                updated[i].linkedID = nil
                updated[i].phase = -999
                if let pIdx = updated.firstIndex(where: { $0.id == partnerID }) {
                    updated[pIdx].linkedID = nil
                    updated[pIdx].phase = -999
                }
            }
        }

        if let rIdx = carriedPlatformIndex {
            let plat = updated[rIdx]
            mario.y = plat.y - mario.hitboxHeight
            if abs(plat.vx) > 0.0001 {
                let prevX = mario.x
                mario.x += plat.vx
                var dummyPipe = false
                resolveHorizontalTileCollisions(
                    mario: &mario,
                    prevX: prevX,
                    hitSidePipe: &dummyPipe,
                    soundEffects: &soundEffects
                )
            }
        }

        currentSnapshot.platforms = updated
    }

    // MARK: - Pipes, Grid Triggers, Smooth Bidirectional Camera & Maze Loops

    private func tryEnterPipe(
        mario: inout MarioState,
        input: InputButtons,
        soundEffects: inout [SoundEffect]
    ) -> Bool {
        let marioCenterX = mario.x + 8.0
        let marioFeetY = mario.y + mario.hitboxHeight

        for trigger in activePipes {
            switch trigger.entryDirection {
            case .down:
                guard mario.onGround && input.contains(.down) else { continue }
                var pipeTopRow = trigger.row
                let curTile = tileAt(col: trigger.col, row: trigger.row)
                let belowTile = tileAt(col: trigger.col, row: trigger.row + 1)
                if curTile != .pipeTopLeft && curTile != .pipeTopRight &&
                   (belowTile == .pipeTopLeft || belowTile == .pipeTopRight) {
                    pipeTopRow = trigger.row + 1
                }
                var pipeLeftCol = trigger.col
                if tileAt(col: trigger.col, row: pipeTopRow) == .pipeTopRight {
                    pipeLeftCol = trigger.col - 1
                }
                let pipeLeftX = Double(pipeLeftCol * 16)
                let pipeTopY = Double(pipeTopRow * 16)

                if marioCenterX >= pipeLeftX + 4.5 &&
                   marioCenterX <= pipeLeftX + 27.5 &&
                   abs(marioFeetY - pipeTopY) <= 6.0 {
                    mario.x = pipeLeftX + 8.0
                    mario.vx = 0
                    mario.vy = 0
                    mario.isCrouching = false
                    mario.pose = .idle
                    soundEffects.append(.pipeAndShrink)

                    let frames = SMBPhysics.pipeSlideFrames
                    activePipeTransition = ActivePipeTransition(
                        trigger: trigger,
                        phase: .entering,
                        framesRemaining: frames,
                        dx: 0,
                        dy: mario.hitboxHeight / Double(frames)
                    )
                    currentSnapshot.sceneMode = .pipeTransition
                    return true
                }

            case .right:
                guard (mario.onGround || currentSnapshot.theme == .underwater) && input.contains(.right) else { continue }
                var mouthCol = trigger.col
                let tHere = tileAt(col: trigger.col, row: trigger.row)
                let tRight = tileAt(col: trigger.col + 1, row: trigger.row)
                if !tHere.isSolidFromTopAndSides && tRight.isSolidFromTopAndSides {
                    mouthCol = trigger.col + 1
                }
                var topPipeRow = trigger.row
                let mouthTile = tileAt(col: mouthCol, row: trigger.row)
                if mouthTile == .sidePipeBottomLeft || mouthTile == .sidePipeBottomRight {
                    topPipeRow = trigger.row - 1
                }
                let pipeMouthX = Double(mouthCol * 16)
                let pipeTopY = Double(topPipeRow * 16) - 8.0
                let pipeBottomY = Double((topPipeRow + 2) * 16) + 10.0

                if (mario.x + 14.0) >= pipeMouthX - 6.0 &&
                   mario.x <= pipeMouthX + 8.0 &&
                   marioFeetY >= pipeTopY + 10.0 &&
                   marioFeetY <= pipeBottomY {
                    mario.vx = 0
                    mario.vy = 0
                    mario.facing = .right
                    mario.pose = .walk1
                    soundEffects.append(.pipeAndShrink)

                    let frames = SMBPhysics.pipeSlideFrames
                    activePipeTransition = ActivePipeTransition(
                        trigger: trigger,
                        phase: .entering,
                        framesRemaining: frames,
                        dx: 20.0 / Double(frames),
                        dy: 0
                    )
                    currentSnapshot.sceneMode = .pipeTransition
                    return true
                }

            case .up, .none:
                continue
            }
        }
        return false
    }

    private func evaluateGridTriggersAndGoals(
        input: InputButtons,
        soundEffects: inout [SoundEffect]
    ) -> Bool {
        let mario = currentSnapshot.mario
        let hb = mario.hitbox

        // Pit fall / cloud bonus sky drop check
        if mario.y > Double(currentSnapshot.heightRows * 16) + 4.0 {
            if let subID = currentSnapshot.subAreaID,
               let sub = activeLevel.subAreas.first(where: { $0.id == subID }),
               let fallExitCol = sub.fallExitCol {
                let preservedDefeats = savedMainDefeatedSpawns
                loadAreaFromCurrentLevel(
                    subAreaID: nil,
                    preserveForm: true,
                    useCheckpoint: false,
                    overrideCol: fallExitCol,
                    overrideRow: 1.5,
                    restoringMainTiles: savedMainAreaTiles,
                    restoringDefeatedSpawns: preservedDefeats
                )
                savedMainAreaTiles = nil
                savedMainDefeatedSpawns = nil
                currentSnapshot.mario.vy = 1.5
                activeFallGravity = 0.25
                return true
            } else {
                triggerMarioDeath(pitFall: true)
                return true
            }
        }

        // Overlapping grid cells (static coins, lava, axe)
        let colL = max(0, Int(floor(hb.x / 16.0)))
        let colR = min(currentSnapshot.widthCols - 1, Int(floor((hb.x + hb.width - 0.01) / 16.0)))
        let rowT = max(0, Int(floor(hb.y / 16.0)))
        let rowB = min(currentSnapshot.heightRows - 1, Int(floor((hb.y + hb.height - 0.01) / 16.0)))

        if colL <= colR && rowT <= rowB {
            for r in rowT...rowB {
                for c in colL...colR {
                    let kind = tileAt(col: c, row: r)
                    switch kind {
                    case .coinTile:
                        collectGridCoin(col: c, row: r, soundEffects: &soundEffects)
                    case .lavaTop, .lavaBody:
                        triggerMarioDeath(pitFall: false)
                        return true
                    case .axe:
                        triggerBowserAxeSequence(axeCol: c, soundEffects: &soundEffects)
                        return true
                    default:
                        break
                    }
                }
            }
        }

        // Explicit axeCol proximity check
        if currentSnapshot.subAreaID == nil, let axeC = activeLevel.axeCol {
            let axeX = Double(axeC * 16)
            if (hb.x + hb.width) >= axeX + 2.0 &&
               hb.x <= axeX + 14.0 &&
               (hb.y + hb.height) >= Double(7 * 16) &&
               hb.y <= Double(11 * 16) {
                triggerBowserAxeSequence(axeCol: axeC, soundEffects: &soundEffects)
                return true
            }
        }

        // End-of-stage Flagpole check
        if currentSnapshot.subAreaID == nil, let flagCol = currentSnapshot.flagpoleCol {
            let poleCenterX = Double(flagCol * 16) + 8.0
            if (hb.x + hb.width) >= poleCenterX - 4.0 &&
               hb.x <= poleCenterX + 6.0 &&
               (hb.y + hb.height) >= 32.0 {
                triggerFlagpoleSequence(flagCol: flagCol, soundEffects: &soundEffects)
                return true
            }
        }

        return false
    }

    private func updateCameraAndMazeCheckpoints(mario: inout MarioState, prevMarioX: Double) {
        if isCameraLocked() {
            currentSnapshot.cameraX = 0.0
        } else {
            let maxCamX = Double(max(0, currentSnapshot.widthCols * 16 - NESConstants.screenWidth))

            // Authentic 1985 ScrollLockObject_Warp: frame the 16-column Warp Zone room [w0, w0+15]
            // (left wall at w0, pipes at w0+2/6/10, banner at w0+2, right roof shaft at w0+11..13, 2-col right wall at w0+14..15)
            var warpLockedCamX: Double? = nil
            var warpRoofCapCamX: Double? = nil
            let warpPipes = activePipes.filter { $0.warpWorld != nil }
            if !warpPipes.isEmpty,
               let firstWarpCol = warpPipes.map(\.col).min(),
               let lastWarpCol = warpPipes.map(\.col).max() {
                var lockCol = max(0, firstWarpCol - 2)
                if firstWarpCol == lastWarpCol {
                    if let warpBanner = currentSnapshot.banners.first(where: {
                        $0.text.uppercased().contains("WARP") && abs($0.col - firstWarpCol) <= 16
                    }) {
                        lockCol = max(0, warpBanner.col - 2)
                    } else {
                        lockCol = max(0, firstWarpCol - 6)
                    }
                }
                let roomMinX = Double(lockCol * 16)
                let roomMaxX = Double(max(lockCol + 15, lastWarpCol + 5) * 16)
                if mario.x >= roomMinX && mario.x <= roomMaxX {
                    let clampedRoomCam = min(maxCamX, roomMinX)
                    if mario.y >= 64.0 {
                        warpLockedCamX = clampedRoomCam
                    } else {
                        warpRoofCapCamX = clampedRoomCam
                    }
                }
            }

            if let fixedWarpCam = warpLockedCamX {
                currentSnapshot.cameraX = fixedWarpCam
            } else {
                if classicOneWayCamera {
                    let targetCam = mario.x - SMBPhysics.cameraRightPushAnchorX
                    if targetCam > currentSnapshot.cameraX {
                        currentSnapshot.cameraX = min(maxCamX, targetCam)
                    }
                } else {
                    // Smooth bidirectional deadzone camera: zero-jitter center window with 5.5-tile sightline left & right
                    let screenX = mario.x - currentSnapshot.cameraX
                    if screenX > SMBPhysics.cameraRightPushAnchorX {
                        currentSnapshot.cameraX = max(0.0, min(maxCamX, mario.x - SMBPhysics.cameraRightPushAnchorX))
                    } else if screenX < SMBPhysics.cameraLeftPullAnchorX {
                        currentSnapshot.cameraX = max(0.0, min(maxCamX, mario.x - SMBPhysics.cameraLeftPullAnchorX))
                    } else {
                        currentSnapshot.cameraX = max(0.0, min(maxCamX, currentSnapshot.cameraX))
                    }
                }
                if let roofCap = warpRoofCapCamX, currentSnapshot.cameraX > roofCap {
                    currentSnapshot.cameraX = roofCap
                }
            }
        }

        if currentSnapshot.subAreaID == nil {
            if mario.x >= Double(activeLevel.checkpointCol * 16) {
                reachedCheckpoint = true
            }

            // Castle loop maze checkpoints (4-4, 7-4, 8-4)
            if !activeLevel.mazeCheckpoints.isEmpty {
                let marioCol = Int(floor((mario.x + 8.0) / 16.0))
                let feetRow = Int(floor((mario.y + mario.hitboxHeight - 2.0) / 16.0))
                let midRow = Int(floor((mario.y + mario.hitboxHeight * 0.5) / 16.0))

                // If Mario backtracked or took a decoy pipe backward before an earlier checkpoint, re-arm downstream checkpoints
                passedMazeCols = passedMazeCols.filter { $0 <= marioCol }

                // Only evaluate forward rightward crossings so walking leftward never triggers backward loop teleports
                if mario.x >= prevMarioX {
                    for cp in activeLevel.mazeCheckpoints where !passedMazeCols.contains(cp.checkCol) {
                        if marioCol >= cp.checkCol && marioCol <= cp.checkCol + 2 {
                            let onCorrectRow = (cp.minRow...cp.maxRow).contains(feetRow) ||
                                               (cp.minRow...cp.maxRow).contains(midRow)
                            if onCorrectRow {
                                passedMazeCols.insert(cp.checkCol)
                            } else {
                                // Loop Mario & camera seamlessly back to loopBackCol
                                let shiftPx = Double(cp.checkCol - cp.loopBackCol) * 16.0
                                mario.x = max(0, mario.x - shiftPx)
                                currentSnapshot.cameraX = max(0, currentSnapshot.cameraX - shiftPx)
                                passedMazeCols = passedMazeCols.filter { $0 < cp.loopBackCol }
                                respawnEnemiesInCols(from: max(0, cp.loopBackCol - 2), to: cp.checkCol + 8)
                                break
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Bidirectional Enemy Spawn Persistence & Off-Screen Replenishment

    private func activeSpawnList() -> [EnemySpawn] {
        if let subID = currentSnapshot.subAreaID,
           let sub = activeLevel.subAreas.first(where: { $0.id == subID }) {
            return sub.enemies
        }
        return activeLevel.enemies
    }

    private func reconcilePostStepEnemySpawns(
        preStepEnemies: [Int: EnemyEntity],
        postStepEnemies: [EnemyEntity]
    ) {
        let pitLineY = Double(currentSnapshot.heightRows * 16) + 8.0
        var survivingIDs = Set<Int>()
        survivingIDs.reserveCapacity(postStepEnemies.count)

        for enemy in postStepEnemies where enemy.alive {
            survivingIDs.insert(enemy.id)
            if enemy.phase == .squished || enemy.phase == .flippedDead || enemy.y > pitLineY {
                if let sIdx = entitySpawnIndexByID[enemy.id] {
                    defeatedSpawnIndices.insert(sIdx)
                }
            }
        }

        // Distinguish killed/pit-fallen enemies from unkilled enemies culled solely by camera distance
        for (oldID, oldEnemy) in preStepEnemies where !survivingIDs.contains(oldID) {
            guard let sIdx = entitySpawnIndexByID.removeValue(forKey: oldID) else { continue }
            let wasKilledOrFellInPit =
                oldEnemy.phase == .squished ||
                oldEnemy.phase == .flippedDead ||
                oldEnemy.y + Double(max(0.0, oldEnemy.vy)) >= pitLineY ||
                oldEnemy.kind == .bowser
            if wasKilledOrFellInPit {
                defeatedSpawnIndices.insert(sIdx)
            }
        }
    }

    private func replenishOffscreenUnkilledEnemies(prevCameraX: Double) {
        let spawns = activeSpawnList()
        guard !spawns.isEmpty else { return }

        var liveSpawnIndices = Set<Int>()
        for enemy in currentSnapshot.enemies where enemy.alive {
            if let sIdx = entitySpawnIndexByID[enemy.id] {
                liveSpawnIndices.insert(sIdx)
            }
        }

        let camX = currentSnapshot.cameraX
        let screenW = Double(NESConstants.screenWidth)
        let scrollingLeft = camX < prevCameraX
        let marioX = currentSnapshot.mario.x

        for (sIdx, sp) in spawns.enumerated() {
            if liveSpawnIndices.contains(sIdx) || defeatedSpawnIndices.contains(sIdx) {
                continue
            }
            if sp.kind == .toad || sp.kind == .princess || sp.kind == .bowser || sp.kind == .lakitu {
                continue
            }
            if (sp.kind == .cheepRed || sp.kind == .cheepGrey) && currentSnapshot.theme != .underwater {
                continue
            }

            let spawnX = sp.col * 16.0
            // Never pop an enemy onto the visible 256px screen or within 64px of Mario
            if abs(spawnX - marioX) < 64.0 {
                continue
            }

            let inOffscreenWakeBand: Bool
            if scrollingLeft {
                inOffscreenWakeBand = (spawnX >= camX - 64.0 && spawnX <= camX - 18.0)
            } else {
                inOffscreenWakeBand = (spawnX >= camX + screenW + 18.0 && spawnX <= camX + screenW + 64.0)
            }

            if inOffscreenWakeBand {
                var adjusted = sp
                if hardMode && adjusted.kind == .goomba {
                    adjusted.kind = .buzzyBeetle
                }
                let newID = allocateEntityID()
                let recreated = MarioEntitySystem.makeEnemy(from: adjusted, id: newID)
                entitySpawnIndexByID[newID] = sIdx
                currentSnapshot.enemies.append(recreated)
            }
        }
    }

    private static func matchSpawnIndex(
        for enemy: EnemyEntity,
        in spawns: [EnemySpawn],
        excluding used: Set<Int>
    ) -> Int? {
        var bestIdx: Int? = nil
        var bestDist: Double = 96.0
        for (idx, sp) in spawns.enumerated() where !used.contains(idx) {
            let sameFamily = (sp.kind == enemy.kind) ||
                (sp.kind == .paratroopaGreen && enemy.kind == .koopaGreen) ||
                (sp.kind == .paratroopaRed && enemy.kind == .koopaRed) ||
                (sp.kind == .goomba && enemy.kind == .buzzyBeetle)
            guard sameFamily else { continue }
            let refX = (enemy.anchorX != 0) ? enemy.anchorX : enemy.x
            let dist = abs(sp.col * 16.0 - refX)
            if dist < bestDist {
                bestDist = dist
                bestIdx = idx
            }
        }
        return bestIdx
    }

    // MARK: - Flagpole Victory Sequence

    private func triggerFlagpoleSequence(flagCol: Int, soundEffects: inout [SoundEffect]) {
        let timerOnesDigit = currentSnapshot.timeRemaining % 10
        let fireworksCount = (timerOnesDigit == 1 || timerOnesDigit == 3 || timerOnesDigit == 6) ? timerOnesDigit : 0

        let grabFeetY = currentSnapshot.mario.y + currentSnapshot.mario.hitboxHeight
        let polePoints: Int
        if grabFeetY <= 72 {
            polePoints = 5000
        } else if grabFeetY <= 112 {
            polePoints = 2000
        } else if grabFeetY <= 144 {
            polePoints = 800
        } else if grabFeetY <= 176 {
            polePoints = 400
        } else {
            polePoints = 100
        }

        addScore(polePoints)
        currentSnapshot.effects.append(
            VisualEffect(
                id: allocateEntityID(),
                kind: .scorePopup,
                x: Double(flagCol * 16) + 12.0,
                y: max(40.0, min(176.0, grabFeetY - 12.0)),
                vy: -0.9,
                value: polePoints,
                maxTimer: 56
            )
        )
        soundEffects.append(.flagpole)

        // Clear active hostile projectiles & enemies during victory slide
        currentSnapshot.projectiles.removeAll()
        currentSnapshot.enemies.removeAll { $0.kind != .toad && $0.kind != .princess }

        currentSnapshot.mario.x = Double(flagCol * 16) - 6.0
        currentSnapshot.mario.vx = 0
        currentSnapshot.mario.vy = 0
        currentSnapshot.mario.isCrouching = false
        currentSnapshot.mario.isSkidding = false
        currentSnapshot.mario.invincibleTimer = 0
        currentSnapshot.mario.starTimer = 0
        currentSnapshot.mario.visible = true
        currentSnapshot.mario.facing = .right
        currentSnapshot.mario.pose = .climb1

        let castleDoorCol = (currentSnapshot.castleCol ?? (flagCol + 4)) + 2
        let baseBlockTopY = (tileAt(col: flagCol, row: 12).isSolidFromTopAndSides) ? Double(12 * 16) : Double(13 * 16)

        flagpoleState = FlagpoleSequenceState(
            subPhase: .slidingDown,
            flagCol: flagCol,
            castleDoorX: Double(castleDoorCol * 16),
            poleBottomFeetY: baseBlockTopY,
            pendingFireworks: fireworksCount,
            fireworksLaunched: 0,
            timer: 0
        )
        currentSnapshot.sceneMode = .flagpoleSequence
    }

    private func stepFlagpoleSequence(
        soundEffects: inout [SoundEffect],
        levelCompleted: inout Bool
    ) {
        guard var state = flagpoleState else {
            advanceToNextLevelAfterClear()
            levelCompleted = true
            return
        }

        advanceBumpedTilesAndMultiCoinTimers()
        advanceEffectsOnly()
        var mario = currentSnapshot.mario

        switch state.subPhase {
        case .slidingDown:
            let targetMarioY = state.poleBottomFeetY - mario.hitboxHeight
            var marioAtBottom = false
            if mario.y < targetMarioY {
                mario.y = min(targetMarioY, mario.y + 2.0)
                mario.pose = ((currentSnapshot.frameIndex / 6) % 2 == 0) ? .climb1 : .climb2
            } else {
                mario.y = targetMarioY
                mario.pose = .climb1
                marioAtBottom = true
            }

            var flagAtBottom = false
            if currentSnapshot.flagY < 168.0 {
                currentSnapshot.flagY = min(168.0, currentSnapshot.flagY + 2.0)
            } else {
                flagAtBottom = true
            }

            if marioAtBottom && flagAtBottom {
                mario.x = Double(state.flagCol * 16) + 6.0
                mario.facing = .left
                state.subPhase = .poleTurnPause
                state.timer = 14
            }

        case .poleTurnPause:
            state.timer -= 1
            if state.timer <= 0 {
                mario.facing = .right
                mario.vx = 1.25
                mario.vy = 0
                state.subPhase = .walkingToCastle
            }

        case .walkingToCastle:
            mario.vx = 1.25
            mario.x += mario.vx
            mario.y += mario.vy
            mario.vy = min(SMBPhysics.maxFallSpeed, mario.vy + 0.38)

            // Keep Mario walking solidly on blocks/ground toward the castle door
            let feetY = mario.y + mario.hitboxHeight
            let footRow = Int(floor(feetY / 16.0))
            if footRow >= 0 && footRow < currentSnapshot.heightRows {
                let colM = Int(floor((mario.x + 8.0) / 16.0))
                if isSolidTile(col: colM, row: footRow) {
                    var surfaceRow = footRow
                    while surfaceRow > 6 && isSolidTile(col: colM, row: surfaceRow - 1) {
                        surfaceRow -= 1
                    }
                    mario.y = Double(surfaceRow * 16) - mario.hitboxHeight
                    mario.vy = 0
                    mario.onGround = true
                }
            }

            mario.runAnimAccumulator += 0.22
            let walkFrames: [MarioPose] = [.walk1, .walk2, .walk3]
            mario.pose = walkFrames[Int(mario.runAnimAccumulator) % 3]

            let maxCamX = Double(max(0, currentSnapshot.widthCols * 16 - NESConstants.screenWidth))
            let targetCam = mario.x - 112.0
            if targetCam > currentSnapshot.cameraX {
                currentSnapshot.cameraX = min(maxCamX, targetCam)
            }

            if mario.x >= state.castleDoorX {
                mario.x = state.castleDoorX
                mario.vx = 0
                mario.visible = false
                state.subPhase = .countingTime
                state.timer = 0
            }

        case .countingTime:
            if currentSnapshot.timeRemaining > 0 {
                // Authentic 1985 1-by-1 rolling digit countdown (60 ticks/sec, 50 pts per timer unit)
                currentSnapshot.timeRemaining -= 1
                addScore(50)
                if currentSnapshot.frameIndex % 3 == 0 {
                    soundEffects.append(.timerTick)
                }
            } else {
                state.subPhase = .raisingCastleFlag
            }

        case .raisingCastleFlag:
            // Align with authentic 5x5 castle (top battlement at row 8 -> y = 128, rising 32px to y = 96)
            let raisedTargetY: Double = {
                if let cCol = currentSnapshot.castleCol,
                   cCol + 2 < currentSnapshot.widthCols,
                   tileAt(col: cCol + 2, row: 6) != .empty {
                    return 80.0
                }
                return 96.0
            }()
            if currentSnapshot.castleFlagY > raisedTargetY {
                currentSnapshot.castleFlagY = max(raisedTargetY, currentSnapshot.castleFlagY - 1.2)
            } else if state.pendingFireworks > 0 {
                state.subPhase = .fireworks
                state.timer = 12
            } else {
                state.subPhase = .completeWait
                state.timer = 36
            }

        case .fireworks:
            state.timer -= 1
            if state.timer <= 0 {
                if state.fireworksLaunched < state.pendingFireworks {
                    let castleBaseX = Double((currentSnapshot.castleCol ?? (state.flagCol + 4)) * 16 + 32)
                    let offsets: [(Double, Double)] = [
                        (-20, 56), (22, 48), (-4, 40), (28, 64), (-28, 44), (10, 52)
                    ]
                    let off = offsets[state.fireworksLaunched % offsets.count]
                    currentSnapshot.effects.append(
                        VisualEffect(
                            id: allocateEntityID(),
                            kind: .firework,
                            x: castleBaseX + off.0,
                            y: off.1,
                            value: 500,
                            maxTimer: 26
                        )
                    )
                    addScore(500)
                    soundEffects.append(.firework)
                    state.fireworksLaunched += 1
                    state.timer = 28
                } else {
                    state.subPhase = .completeWait
                    state.timer = 32
                }
            }

        case .completeWait:
            state.timer -= 1
            if state.timer <= 0 {
                currentSnapshot.mario = mario
                flagpoleState = nil
                levelCompleted = true
                advanceToNextLevelAfterClear()
                return
            }
        }

        currentSnapshot.mario = mario
        flagpoleState = state
    }

    // MARK: - Bowser Bridge Collapse & Ending Sequence

    private func triggerBowserAxeSequence(axeCol: Int, soundEffects: inout [SoundEffect]) {
        // Clear axe and chain tiles immediately
        for r in 7...10 {
            let t = tileAt(col: axeCol, row: r)
            if t == .axe || t == .bridgeChain {
                setTile(.empty, col: axeCol, row: r)
            }
            let tLeft = tileAt(col: axeCol - 1, row: r)
            if tLeft == .bridgeChain {
                setTile(.empty, col: axeCol - 1, row: r)
            }
        }

        currentSnapshot.projectiles.removeAll()
        currentSnapshot.mario.vx = 0
        currentSnapshot.mario.vy = 0
        currentSnapshot.mario.invincibleTimer = 0
        currentSnapshot.mario.visible = true
        currentSnapshot.mario.facing = .right
        currentSnapshot.mario.pose = .idle
        soundEffects.append(.breakBlock)

        let npcX: Double
        let minHallStopX = Double((axeCol + 5) * 16)
        if let npc = currentSnapshot.enemies.first(where: { $0.kind == .toad || $0.kind == .princess }) {
            npcX = max(minHallStopX, npc.x - 28.0)
        } else {
            npcX = Double(min(currentSnapshot.widthCols - 4, axeCol + 8) * 16)
        }

        bowserState = BowserSequenceState(
            subPhase: .preFreeze,
            axeCol: axeCol,
            npcStopX: npcX,
            timer: 10
        )
        currentSnapshot.sceneMode = .bowserDefeatSequence
    }

    private func stepBowserDefeatSequence(soundEffects: inout [SoundEffect]) {
        guard var state = bowserState else {
            enterPrincessEnding()
            return
        }

        advanceEffectsOnly()

        switch state.subPhase {
        case .preFreeze:
            state.timer -= 1
            if state.timer <= 0 {
                state.subPhase = .collapsingBridge
                state.timer = 0
            }

        case .collapsingBridge:
            state.timer -= 1
            if state.timer <= 0 {
                var removedBridgeTile = false
                let minSearchCol = max(0, state.axeCol - 20)
                if minSearchCol <= state.axeCol {
                    for c in stride(from: state.axeCol, through: minSearchCol, by: -1) {
                        for r in 9...11 where tileAt(col: c, row: r) == .bowserBridge {
                            setTile(.empty, col: c, row: r)
                            removedBridgeTile = true
                        }
                        if removedBridgeTile {
                            soundEffects.append(.breakBlock)
                            state.timer = 3
                            break
                        }
                    }
                }

                if !removedBridgeTile {
                    let hasLiveBowser = currentSnapshot.enemies.contains { $0.alive && $0.kind == .bowser }
                    if hasLiveBowser {
                        soundEffects.append(.bowserFall)
                        state.subPhase = .bowserFalling
                    } else {
                        state.subPhase = .scrollingToNPC
                    }
                }
            }

        case .bowserFalling:
            var anyStillVisible = false
            for idx in currentSnapshot.enemies.indices where currentSnapshot.enemies[idx].alive && currentSnapshot.enemies[idx].kind == .bowser {
                currentSnapshot.enemies[idx].vx = 0
                currentSnapshot.enemies[idx].vy = min(5.5, currentSnapshot.enemies[idx].vy + 0.30)
                currentSnapshot.enemies[idx].y += currentSnapshot.enemies[idx].vy
                if currentSnapshot.enemies[idx].y < Double(currentSnapshot.heightRows * 16 + 32) {
                    anyStillVisible = true
                } else {
                    currentSnapshot.enemies[idx].alive = false
                }
            }
            if !anyStillVisible {
                addScore(5000)
                state.subPhase = .scrollingToNPC
            }

        case .scrollingToNPC:
            var mario = currentSnapshot.mario
            // Settle Mario onto post-axe castle walkway and walk right to Toad / Princess
            if mario.x < state.npcStopX {
                mario.vx = 1.25
                mario.x = min(state.npcStopX, mario.x + mario.vx)
                mario.runAnimAccumulator += 0.22
                let walkFrames: [MarioPose] = [.walk1, .walk2, .walk3]
                mario.pose = walkFrames[Int(mario.runAnimAccumulator) % 3]
            } else {
                mario.vx = 0
                mario.pose = .idle
            }

            mario.y += mario.vy
            mario.vy = min(SMBPhysics.maxFallSpeed, mario.vy + 0.38)
            let feetY = mario.y + mario.hitboxHeight
            let footRow = Int(floor(feetY / 16.0))
            if footRow >= 0 && footRow < currentSnapshot.heightRows {
                let colM = Int(floor((mario.x + 8.0) / 16.0))
                if isSolidTile(col: colM, row: footRow) {
                    var surfaceRow = footRow
                    while surfaceRow > 6 && isSolidTile(col: colM, row: surfaceRow - 1) {
                        surfaceRow -= 1
                    }
                    mario.y = Double(surfaceRow * 16) - mario.hitboxHeight
                    mario.vy = 0
                    mario.onGround = true
                }
            }
            currentSnapshot.mario = mario

            let maxCamX = Double(max(0, currentSnapshot.widthCols * 16 - NESConstants.screenWidth))
            let hallCamX = Double((state.axeCol + 2) * 16)
            let desiredCamX = min(maxCamX, max(hallCamX, state.npcStopX - 192.0))
            if currentSnapshot.cameraX < desiredCamX {
                currentSnapshot.cameraX = min(desiredCamX, currentSnapshot.cameraX + 1.5)
            }

            if mario.x >= state.npcStopX && currentSnapshot.cameraX >= desiredCamX - 0.5 {
                bowserState = nil
                enterPrincessEnding()
                return
            }
        }

        bowserState = state
    }

    private func alignCastleNPCsToFloor() {
        for idx in currentSnapshot.enemies.indices {
            let kind = currentSnapshot.enemies[idx].kind
            guard kind == .toad || kind == .princess else { continue }
            let col = max(0, min(currentSnapshot.widthCols - 1, Int(floor((currentSnapshot.enemies[idx].x + 8.0) / 16.0))))
            let startRow = max(2, Int(floor(currentSnapshot.enemies[idx].y / 16.0)))
            if startRow < currentSnapshot.heightRows {
                for r in startRow..<currentSnapshot.heightRows {
                    if isSolidTile(col: col, row: r) {
                        currentSnapshot.enemies[idx].y = Double(r * 16) - currentSnapshot.enemies[idx].height
                        currentSnapshot.enemies[idx].anchorY = currentSnapshot.enemies[idx].y
                        break
                    }
                }
            }
        }
    }

    private func enterPrincessEnding() {
        alignCastleNPCsToFloor()
        currentSnapshot.mario.vx = 0
        currentSnapshot.mario.vy = 0
        currentSnapshot.mario.pose = .idle
        currentSnapshot.mario.facing = .right
        currentSnapshot.sceneMode = .princessEnding

        if currentSnapshot.levelID == .w8_4 {
            currentSnapshot.dialogLines = [
                "THANK YOU MARIO!",
                "YOUR QUEST IS OVER.",
                "WE PRESENT YOU A NEW QUEST.",
                "PUSH BUTTON B",
                "TO SELECT A WORLD"
            ]
            hardMode = true
            selectedHardModeWorld = 1
            modeTimer = 240
        } else {
            currentSnapshot.dialogLines = [
                "THANK YOU MARIO!",
                "BUT OUR PRINCESS IS IN",
                "ANOTHER CASTLE!"
            ]
            modeTimer = 160
        }
    }

    private func stepPrincessEnding(
        justPressed: InputButtons,
        levelCompleted: inout Bool,
        gameCleared: inout Bool
    ) {
        if currentSnapshot.levelID == .w8_4 {
            // Emit completion flag immediately on first ending frame so simulation runners detect 8-4 clear
            if modeTimer == 240 {
                levelCompleted = true
                gameCleared = true
            }
            modeTimer -= 1
            if modeTimer <= 0 || justPressed.contains(.start) || justPressed.contains(.run) {
                resetToTitle(topScore: currentSnapshot.topScore)
            }
        } else {
            modeTimer -= 1
            if modeTimer <= 0 {
                levelCompleted = true
                advanceToNextLevelAfterClear()
            }
        }
    }

    private func advanceToNextLevelAfterClear() {
        let keepForm = currentSnapshot.mario.form != .small
        reachedCheckpoint = false
        savedMainAreaTiles = nil
        savedMainDefeatedSpawns = nil
        if let nextID = currentSnapshot.levelID.next {
            activeLevel = Self.resolveLevel(nextID, in: levels)
            loadAreaFromCurrentLevel(
                subAreaID: nil,
                preserveForm: keepForm,
                useCheckpoint: false,
                overrideCol: nil,
                overrideRow: nil
            )
            enterLevelIntro()
        } else {
            resetToTitle(topScore: currentSnapshot.topScore)
        }
    }

    // MARK: - Transformations, Death, Score, Coins & Timer

    private func applyMarioTransformation(
        from oldForm: MarioForm,
        to newForm: MarioForm,
        anchorFeetY: Double,
        soundEffects: inout [SoundEffect]
    ) {
        if currentSnapshot.trainerConfig.keepBestPowerUp && newForm != .fire {
            upgradeMarioToFireSafely()
            currentSnapshot.mario.invincibleTimer = max(
                currentSnapshot.mario.invincibleTimer,
                60
            )
            return
        }

        transformOriginForm = oldForm
        transformTargetForm = newForm
        currentSnapshot.mario.form = newForm
        currentSnapshot.mario.isCrouching = false
        currentSnapshot.mario.y = anchorFeetY - currentSnapshot.mario.hitboxHeight
        currentSnapshot.mario.pose = .transforming

        if newForm == .small && oldForm != .small {
            currentSnapshot.mario.invincibleTimer = max(
                currentSnapshot.mario.invincibleTimer,
                SMBPhysics.postShrinkInvincibleFrames
            )
            if !soundEffects.contains(.pipeAndShrink) {
                soundEffects.append(.pipeAndShrink)
            }
        } else if !soundEffects.contains(.powerUpCollect) {
            soundEffects.append(.powerUpCollect)
        }

        modeTimer = SMBPhysics.transformFreezeFrames
        currentSnapshot.sceneMode = .transformFreeze
    }

    private func triggerMarioDeath(pitFall: Bool) {
        guard currentSnapshot.sceneMode != .dying else { return }
        currentSnapshot.mario.vx = 0
        currentSnapshot.mario.vy = pitFall ? 0.0 : -4.4
        currentSnapshot.mario.pose = .dead
        currentSnapshot.mario.isCrouching = false
        currentSnapshot.mario.starTimer = 0
        currentSnapshot.mario.invincibleTimer = 0
        currentSnapshot.mario.visible = true
        currentSnapshot.projectiles.removeAll()
        activeVineX = nil
        modeTimer = 0
        currentSnapshot.sceneMode = .dying
    }

    private func tickGameTimer(soundEffects: inout [SoundEffect]) {
        if currentSnapshot.trainerConfig.freezeTimer {
            if currentSnapshot.timeRemaining > 100 {
                currentSnapshot.hurryUp = false
            }
            return
        }

        timerSubFrameCount += 1
        guard timerSubFrameCount >= NESConstants.framesPerTimerTick else { return }
        timerSubFrameCount = 0

        if currentSnapshot.timeRemaining > 0 {
            currentSnapshot.timeRemaining -= 1
            if currentSnapshot.timeRemaining == 100 && !currentSnapshot.hurryUp {
                currentSnapshot.hurryUp = true
                soundEffects.append(.warningHurry)
            }
        }

        if currentSnapshot.timeRemaining <= 0 {
            currentSnapshot.timeRemaining = 0
            diedFromTimeUp = true
            triggerMarioDeath(pitFall: false)
        }
    }

    private func collectGridCoin(col: Int, row: Int, soundEffects: inout [SoundEffect]) {
        setTile(.empty, col: col, row: row)
        addScore(200)
        addCoins(1, soundEffects: &soundEffects)
        currentSnapshot.effects.append(
            VisualEffect(
                id: allocateEntityID(),
                kind: .coinSparkle,
                x: Double(col * 16),
                y: Double(row * 16),
                maxTimer: 16
            )
        )
    }

    private func addScore(_ points: Int) {
        currentSnapshot.score = max(0, currentSnapshot.score + points)
        if currentSnapshot.score > currentSnapshot.topScore {
            currentSnapshot.topScore = currentSnapshot.score
        }
    }

    private func addCoins(_ delta: Int, soundEffects: inout [SoundEffect]) {
        guard delta > 0 else { return }
        currentSnapshot.coins += delta
        if !soundEffects.contains(.coin) {
            soundEffects.append(.coin)
        }
        while currentSnapshot.coins >= 100 {
            currentSnapshot.coins -= 100
            currentSnapshot.lives += 1
            soundEffects.append(.oneUp)
            currentSnapshot.effects.append(
                VisualEffect(
                    id: allocateEntityID(),
                    kind: .oneUpPopup,
                    x: currentSnapshot.mario.x,
                    y: currentSnapshot.mario.y - 8.0,
                    vy: -0.8,
                    value: 1,
                    maxTimer: 40
                )
            )
        }
    }

    // MARK: - Fallback Kinematics for Fireballs, Emerging Coins & Effects

    private func stepFallbackProjectilesItemsAndEffects(
        prevFireballPos: [Int: (Double, Double)],
        prevEmergingCoinTimers: [Int: Int],
        prevEffectTimers: [Int: Int],
        soundEffects: inout [SoundEffect]
    ) {
        // Step Mario fireballs only if Lane 2 did not already move them this tick
        for i in currentSnapshot.projectiles.indices {
            guard currentSnapshot.projectiles[i].alive,
                  currentSnapshot.projectiles[i].kind == .marioFireball else { continue }
            var fb = currentSnapshot.projectiles[i]
            if let prev = prevFireballPos[fb.id],
               (abs(fb.x - prev.0) > 0.001 || abs(fb.y - prev.1) > 0.001) {
                continue
            }

            fb.x += fb.vx
            fb.y += fb.vy
            fb.vy = min(5.0, fb.vy + SMBPhysics.fireballGravity)
            fb.animFrame = (fb.animFrame + 1) % 4
            fb.timer += 1

            if fb.x < currentSnapshot.cameraX - 32.0 ||
               fb.x > currentSnapshot.cameraX + Double(NESConstants.screenWidth) + 32.0 ||
               fb.y > Double(currentSnapshot.heightRows * 16) + 16.0 {
                fb.alive = false
                currentSnapshot.projectiles[i] = fb
                continue
            }

            let centerCol = Int(floor((fb.x + 4.0) / 16.0))
            let footRow = Int(floor((fb.y + 8.0) / 16.0))
            let midRow = Int(floor((fb.y + 4.0) / 16.0))
            let frontCol = Int(floor(((fb.vx >= 0) ? (fb.x + 8.0) : fb.x) / 16.0))

            if isSolidTile(col: frontCol, row: midRow) {
                fb.alive = false
                soundEffects.append(.bump)
                currentSnapshot.effects.append(
                    VisualEffect(
                        id: allocateEntityID(),
                        kind: .fireballPop,
                        x: fb.x - 4.0,
                        y: fb.y - 4.0,
                        maxTimer: 12
                    )
                )
            } else if fb.vy > 0 && isSolidTile(col: centerCol, row: footRow) {
                fb.y = Double(footRow * 16) - 8.0
                fb.vy = SMBPhysics.fireballBounceVy
            }

            currentSnapshot.projectiles[i] = fb
        }
        currentSnapshot.projectiles.removeAll { !$0.alive }

        // Step emerging block coins if Lane 2 did not advance them
        for i in currentSnapshot.items.indices {
            guard currentSnapshot.items[i].alive,
                  currentSnapshot.items[i].kind == .emergingCoin else { continue }
            if let prevT = prevEmergingCoinTimers[currentSnapshot.items[i].id],
               currentSnapshot.items[i].timer == prevT {
                currentSnapshot.items[i].y += currentSnapshot.items[i].vy
                currentSnapshot.items[i].vy += 0.36
                currentSnapshot.items[i].timer += 1
                currentSnapshot.items[i].animFrame = (currentSnapshot.items[i].timer / 2) % 4
                if currentSnapshot.items[i].timer >= 24 ||
                   (currentSnapshot.items[i].vy > 0 && currentSnapshot.items[i].y >= currentSnapshot.items[i].spawnOriginY) {
                    currentSnapshot.items[i].alive = false
                    currentSnapshot.effects.append(
                        VisualEffect(
                            id: allocateEntityID(),
                            kind: .scorePopup,
                            x: currentSnapshot.items[i].x,
                            y: currentSnapshot.items[i].spawnOriginY - 8.0,
                            vy: -0.8,
                            value: 200,
                            maxTimer: 32
                        )
                    )
                }
            }
        }
        currentSnapshot.items.removeAll { !$0.alive }

        // Step visual effects not advanced by Lane 2
        for i in currentSnapshot.effects.indices {
            let id = currentSnapshot.effects[i].id
            if let prevT = prevEffectTimers[id], currentSnapshot.effects[i].timer == prevT {
                stepSingleEffect(&currentSnapshot.effects[i])
            }
        }
        let maxEffectY1 = Double(currentSnapshot.heightRows * 16 + 48)
        currentSnapshot.effects.removeAll {
            $0.timer >= $0.maxTimer || $0.y > maxEffectY1
        }
    }

    private func advanceEffectsOnly() {
        for i in currentSnapshot.effects.indices {
            stepSingleEffect(&currentSnapshot.effects[i])
        }
        let maxEffectY2 = Double(currentSnapshot.heightRows * 16 + 48)
        currentSnapshot.effects.removeAll {
            $0.timer >= $0.maxTimer || $0.y > maxEffectY2
        }
    }

    private func stepSingleEffect(_ effect: inout VisualEffect) {
        effect.timer += 1
        effect.x += effect.vx
        effect.y += effect.vy
        if effect.kind == .brickDebris {
            effect.vy += 0.38
        }
    }

    private func advanceBumpedTilesAndMultiCoinTimers() {
        if !activeBumpFrames.isEmpty {
            var nextBumps: [GridPoint: Int] = [:]
            var nextOffsets: [GridPoint: Double] = [:]
            for (pt, rem) in activeBumpFrames {
                let nextRem = rem - 1
                if nextRem > 0 {
                    nextBumps[pt] = nextRem
                    let phase = Double(9 - nextRem) / 9.0
                    nextOffsets[pt] = -6.0 * sin(phase * .pi)
                }
            }
            activeBumpFrames = nextBumps
            currentSnapshot.bumpedTiles = nextOffsets
        } else if !currentSnapshot.bumpedTiles.isEmpty {
            currentSnapshot.bumpedTiles.removeAll()
        }

        if !multiCoinStates.isEmpty {
            for key in Array(multiCoinStates.keys) {
                if var st = multiCoinStates[key] {
                    st.remainingFrames = max(0, st.remainingFrames - 1)
                    multiCoinStates[key] = st
                }
            }
        }
    }

    // MARK: - Pose, Audio Track & Ghost Lookup

    private func updateMarioPose() {
        var mario = currentSnapshot.mario
        if mario.fireThrowTimer > 0 {
            mario.pose = .throwFire
        } else if mario.isCrouching {
            mario.pose = .crouch
        } else if currentSnapshot.theme == .underwater && !mario.onGround {
            let speedDiv = (swimStrokeTimer > 0) ? 4 : 8
            let swimCycle: [MarioPose] = [.swim1, .swim2, .swim3]
            mario.pose = swimCycle[(currentSnapshot.frameIndex / speedDiv) % 3]
        } else if !mario.onGround {
            if didJumpAirborne || abs(mario.vy) > 0.6 {
                mario.pose = .jump
            }
        } else if mario.isSkidding {
            mario.pose = .skid
        } else if abs(mario.vx) > 0.05 {
            mario.runAnimAccumulator += abs(mario.vx) * 0.14 + 0.08
            let walkCycle: [MarioPose] = [.walk1, .walk2, .walk3]
            mario.pose = walkCycle[Int(mario.runAnimAccumulator) % 3]
        } else {
            mario.pose = .idle
            mario.runAnimAccumulator = 0
        }
        currentSnapshot.mario = mario
    }

    private func resolveActiveAudioTrack() -> AudioTrack {
        switch currentSnapshot.sceneMode {
        case .titleScreen, .levelIntro, .timeUp, .paused:
            return .none
        case .gameOver:
            return .gameOver
        case .dying:
            return .playerDown
        case .flagpoleSequence:
            if let fp = flagpoleState, fp.subPhase == .slidingDown {
                return .none
            }
            return .levelClear
        case .bowserDefeatSequence:
            if let bs = bowserState, bs.subPhase == .scrollingToNPC {
                return (currentSnapshot.levelID == .w8_4) ? .worldClearEnding : .castleClear
            }
            return .none
        case .princessEnding:
            return (currentSnapshot.levelID == .w8_4) ? .worldClearEnding : .castleClear
        case .playing, .transformFreeze, .pipeTransition, .vineClimbing:
            if currentSnapshot.trainerConfig.starmanInvincible || currentSnapshot.mario.starTimer > 0 {
                return .starman
            }
            switch currentSnapshot.theme {
            case .overworld, .overworldNight, .athletic, .athleticNight, .snow, .snowNight:
                return .overworld
            case .underground:
                return .underground
            case .underwater:
                return .underwater
            case .castle:
                return .castle
            }
        }
    }

    private func updateCurrentGhostSample() {
        guard let sample = ghostSamplesByFrame[levelPlayFrameCount],
              sample.subAreaID == currentSnapshot.subAreaID else {
            currentSnapshot.ghostSample = nil
            return
        }
        currentSnapshot.ghostSample = sample
    }

    // MARK: - Area Loading & Level Helpers

    private func enterLevelIntro() {
        currentSnapshot.sceneMode = .levelIntro
        modeTimer = NESConstants.levelIntroFrames
        syncDefaultStageInPauseMenu()
    }

    private func loadAreaFromCurrentLevel(
        subAreaID: Int?,
        preserveForm: Bool,
        useCheckpoint: Bool,
        overrideCol: Double?,
        overrideRow: Double?,
        restoringMainTiles: [TileKind]? = nil,
        restoringDefeatedSpawns: Set<Int>? = nil
    ) {
        let keptForm: MarioForm = currentSnapshot.trainerConfig.keepBestPowerUp
            ? .fire
            : (preserveForm ? currentSnapshot.mario.form : .small)
        let keptStarTimer: Int = currentSnapshot.trainerConfig.starmanInvincible
            ? SMBPhysics.starmanDurationFrames
            : (preserveForm ? currentSnapshot.mario.starTimer : 0)
        activeBumpFrames.removeAll()
        multiCoinStates.removeAll()
        activePipeTransition = nil
        flagpoleState = nil
        bowserState = nil
        activeVineX = nil
        takeoffSpeed = 0
        sprintMomentumFrames = 0
        didJumpAirborne = false
        swimStrokeTimer = 0
        entitySpawnIndexByID.removeAll(keepingCapacity: true)
        defeatedSpawnIndices = restoringDefeatedSpawns ?? []

        if subAreaID == nil && restoringMainTiles == nil {
            levelPlayFrameCount = 0
            timerSubFrameCount = 0
            passedMazeCols.removeAll()
            defeatedSpawnIndices.removeAll()
            currentSnapshot.timeRemaining = activeLevel.timeLimit
            currentSnapshot.hurryUp = false
        }

        if let subID = subAreaID,
           let sub = activeLevel.subAreas.first(where: { $0.id == subID }) {
            let spawnCol = overrideCol ?? sub.startCol
            let spawnRow = overrideRow ?? sub.startRow
            let hitboxH: Double = (keptForm == .small) ? 16.0 : 32.0
            let spawnX = spawnCol * 16.0
            let spawnY = (spawnRow + 1.0) * 16.0 - hitboxH

            currentSnapshot.levelID = activeLevel.id
            currentSnapshot.subAreaID = subID
            currentSnapshot.theme = sub.theme
            currentSnapshot.scenery = sub.scenery
            currentSnapshot.widthCols = sub.widthCols
            currentSnapshot.heightRows = sub.heightRows
            currentSnapshot.tiles = sub.tiles
            currentSnapshot.bumpedTiles = [:]
            currentSnapshot.decorations = []
            currentSnapshot.banners = sub.banners
            currentSnapshot.flagpoleCol = nil
            currentSnapshot.castleCol = nil
            currentSnapshot.dialogLines = []

            let maxCam = Double(max(0, sub.widthCols * 16 - NESConstants.screenWidth))
            currentSnapshot.cameraX = sub.cameraLocked ? 0.0 : max(0.0, min(maxCam, spawnX - 88.0))

            currentSnapshot.mario = MarioState(
                x: spawnX,
                y: max(0.0, spawnY),
                vx: 0,
                vy: 0,
                form: keptForm,
                pose: .idle,
                facing: .right,
                onGround: isStandingSolid(x: spawnX, feetY: max(0.0, spawnY) + hitboxH, tiles: sub.tiles, widthCols: sub.widthCols, heightRows: sub.heightRows),
                starTimer: currentSnapshot.trainerConfig.starmanInvincible ? SMBPhysics.starmanDurationFrames : currentSnapshot.mario.starTimer
            )

            currentSnapshot.enemies = instantiateEnemies(from: sub.enemies, skippingDefeated: defeatedSpawnIndices)
            currentSnapshot.platforms = instantiatePlatforms(from: sub.platforms)
            activePipes = sub.pipes
            currentSnapshot.items = []
            currentSnapshot.projectiles = []
            currentSnapshot.effects = []
        } else {
            let mainTiles = restoringMainTiles ?? activeLevel.tiles
            var spawnCol = overrideCol ?? activeLevel.startCol
            var spawnRow = overrideRow ?? activeLevel.startRow

            if overrideCol == nil && useCheckpoint && reachedCheckpoint {
                let (cpCol, cpRow) = findSafeCheckpointSpawn(near: activeLevel.checkpointCol, tiles: mainTiles)
                spawnCol = cpCol
                spawnRow = cpRow
            }

            let hitboxH: Double = (keptForm == .small) ? 16.0 : 32.0
            let spawnX = spawnCol * 16.0
            let spawnY = (spawnRow + 1.0) * 16.0 - hitboxH

            currentSnapshot.levelID = activeLevel.id
            currentSnapshot.subAreaID = nil
            currentSnapshot.theme = activeLevel.theme
            currentSnapshot.scenery = activeLevel.scenery
            currentSnapshot.widthCols = activeLevel.widthCols
            currentSnapshot.heightRows = activeLevel.heightRows
            currentSnapshot.tiles = mainTiles
            currentSnapshot.bumpedTiles = [:]
            currentSnapshot.decorations = activeLevel.decorations
            currentSnapshot.banners = activeLevel.banners
            currentSnapshot.flagpoleCol = activeLevel.flagpoleCol
            currentSnapshot.flagY = 48.0
            currentSnapshot.castleCol = activeLevel.castleCol
            currentSnapshot.castleFlagY = 128.0
            currentSnapshot.dialogLines = []

            let maxCam = Double(max(0, activeLevel.widthCols * 16 - NESConstants.screenWidth))
            if spawnCol <= activeLevel.startCol + 1.0 {
                currentSnapshot.cameraX = 0.0
            } else {
                currentSnapshot.cameraX = max(0.0, min(maxCam, spawnX - 88.0))
            }

            currentSnapshot.mario = MarioState(
                x: spawnX,
                y: max(0.0, spawnY),
                vx: 0,
                vy: 0,
                form: keptForm,
                pose: .idle,
                facing: .right,
                onGround: isStandingSolid(x: spawnX, feetY: max(0.0, spawnY) + hitboxH, tiles: mainTiles, widthCols: activeLevel.widthCols, heightRows: activeLevel.heightRows),
                starTimer: keptStarTimer
            )

            currentSnapshot.enemies = instantiateEnemies(from: activeLevel.enemies, skippingDefeated: defeatedSpawnIndices)
            alignCastleNPCsToFloor()
            currentSnapshot.platforms = instantiatePlatforms(from: activeLevel.platforms)
            activePipes = activeLevel.pipes
            currentSnapshot.items = []
            currentSnapshot.projectiles = []
            currentSnapshot.effects = []
        }

        updateCurrentGhostSample()
    }

    private func findSafeCheckpointSpawn(near checkpointCol: Int, tiles: [TileKind]) -> (Double, Double) {
        let w = activeLevel.widthCols
        let h = activeLevel.heightRows
        let searchCols = (0...12).flatMap { d in d == 0 ? [checkpointCol] : [checkpointCol - d, checkpointCol + d] }
        for c in searchCols where c >= 2 && c < w - 4 {
            for r in stride(from: h - 2, through: 4, by: -1) {
                let ground = tiles[r * w + c]
                let above1 = tiles[(r - 1) * w + c]
                let above2 = tiles[(r - 2) * w + c]
                if ground.isSolidFromTopAndSides &&
                   ground != .pipeTopLeft && ground != .pipeTopRight &&
                   !above1.isSolidFromTopAndSides && above1 != .lavaTop &&
                   !above2.isSolidFromTopAndSides {
                    return (Double(c), Double(r - 1))
                }
            }
        }
        return (activeLevel.startCol, activeLevel.startRow)
    }

    private func instantiateEnemies(from spawns: [EnemySpawn], skippingDefeated: Set<Int> = []) -> [EnemyEntity] {
        var list: [EnemyEntity] = []
        list.reserveCapacity(spawns.count)
        for (idx, sp) in spawns.enumerated() where !skippingDefeated.contains(idx) {
            var adjusted = sp
            if hardMode && adjusted.kind == .goomba {
                adjusted.kind = .buzzyBeetle
            }
            let id = allocateEntityID()
            let enemy = MarioEntitySystem.makeEnemy(from: adjusted, id: id)
            entitySpawnIndexByID[id] = idx
            list.append(enemy)
        }
        return list
    }

    private func respawnEnemiesInCols(from startCol: Int, to endCol: Int) {
        currentSnapshot.enemies.removeAll { enemy in
            let c = Int(floor(enemy.x / 16.0))
            let shouldRemove = c >= startCol && c <= endCol && enemy.kind != .bowser && enemy.kind != .toad && enemy.kind != .princess
            if shouldRemove {
                entitySpawnIndexByID.removeValue(forKey: enemy.id)
            }
            return shouldRemove
        }
        for (idx, sp) in activeLevel.enemies.enumerated() {
            let c = Int(sp.col)
            guard c >= startCol && c <= endCol &&
                  sp.kind != .bowser && sp.kind != .toad && sp.kind != .princess else {
                continue
            }
            defeatedSpawnIndices.remove(idx)
            var adjusted = sp
            if hardMode && adjusted.kind == .goomba {
                adjusted.kind = .buzzyBeetle
            }
            let newID = allocateEntityID()
            let enemy = MarioEntitySystem.makeEnemy(from: adjusted, id: newID)
            entitySpawnIndexByID[newID] = idx
            currentSnapshot.enemies.append(enemy)
        }
    }

    private func instantiatePlatforms(from spawns: [PlatformSpawn]) -> [MovingPlatform] {
        var result: [MovingPlatform] = []
        result.reserveCapacity(spawns.count)
        var assignedIDs: [Int] = []

        for sp in spawns {
            let id = allocateEntityID()
            assignedIDs.append(id)
            let startX = sp.col * 16.0
            let startY = sp.row * 16.0
            let effectiveMinPos: Double
            switch sp.kind {
            case .falling:
                effectiveMinPos = (abs(sp.minPos - 32.0) < 0.01) ? startY : sp.minPos
            case .cloudRide:
                effectiveMinPos = (abs(sp.minPos - 32.0) < 0.01) ? startX : sp.minPos
            default:
                effectiveMinPos = sp.minPos
            }
            result.append(
                MovingPlatform(
                    id: id,
                    kind: sp.kind,
                    x: startX,
                    y: startY,
                    width: Double(max(1, sp.widthSegments) * 16),
                    vx: 0,
                    vy: 0,
                    minPos: effectiveMinPos,
                    maxPos: sp.maxPos,
                    phase: sp.phase,
                    linkedID: nil
                )
            )
        }

        for (idx, sp) in spawns.enumerated() {
            if let linkedIdx = sp.linkedIndex, linkedIdx >= 0 && linkedIdx < assignedIDs.count {
                result[idx].linkedID = assignedIDs[linkedIdx]
            }
        }
        return result
    }

    private func isCameraLocked() -> Bool {
        if let subID = currentSnapshot.subAreaID,
           let sub = activeLevel.subAreas.first(where: { $0.id == subID }) {
            return sub.cameraLocked
        }
        return currentSnapshot.widthCols <= NESConstants.visibleCols
    }

    private func isStandingSolid(
        x: Double,
        feetY: Double,
        tiles: [TileKind],
        widthCols: Int,
        heightRows: Int
    ) -> Bool {
        let footRow = Int(floor(feetY / 16.0))
        guard footRow >= 0 && footRow < heightRows else { return false }
        let colL = max(0, min(widthCols - 1, Int(floor((x + 2.05) / 16.0))))
        let colR = max(0, min(widthCols - 1, Int(floor((x + 13.95) / 16.0))))
        for c in colL...colR {
            if tiles[footRow * widthCols + c].isSolidFromTopAndSides {
                return true
            }
        }
        return false
    }

    @inline(__always)
    private func allocateEntityID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    @inline(__always)
    private func tileAt(col: Int, row: Int) -> TileKind {
        guard col >= 0, col < currentSnapshot.widthCols,
              row >= 0, row < currentSnapshot.heightRows else {
            return .empty
        }
        return currentSnapshot.tiles[row * currentSnapshot.widthCols + col]
    }

    @inline(__always)
    private func setTile(_ kind: TileKind, col: Int, row: Int) {
        guard col >= 0, col < currentSnapshot.widthCols,
              row >= 0, row < currentSnapshot.heightRows else {
            return
        }
        currentSnapshot.tiles[row * currentSnapshot.widthCols + col] = kind
    }

    @inline(__always)
    private func isSolidTile(col: Int, row: Int) -> Bool {
        if row < 0 || row >= currentSnapshot.heightRows { return false }
        if col < 0 || col >= currentSnapshot.widthCols { return false }
        return tileAt(col: col, row: row).isSolidFromTopAndSides
    }

    private func syncDefaultStageInPauseMenu() {
        guard pauseMenuItems.count == 9 else { return }
        pauseMenuItems[1].valueText = currentSnapshot.levelID.code
        pauseMenuItems[4].valueText = currentSnapshot.crtScanlinesEnabled ? "ON" : "OFF"
        pauseMenuItems[6].valueText = currentSnapshot.isMuted ? "MUTED" : "ON"
    }

    private static func makeDefaultPauseItems(
        levelID: LevelID,
        scanlines: Bool,
        muted: Bool
    ) -> [PauseMenuItem] {
        [
            PauseMenuItem(label: "RESUME GAME"),
            PauseMenuItem(label: "STAGE SELECT", valueText: levelID.code),
            PauseMenuItem(label: "QUICK SAVE"),
            PauseMenuItem(label: "QUICK LOAD"),
            PauseMenuItem(label: "CRT SCANLINES", valueText: scanlines ? "ON" : "OFF"),
            PauseMenuItem(label: "GHOST SHADOW", valueText: "OFF"),
            PauseMenuItem(label: "AUDIO", valueText: muted ? "MUTED" : "ON"),
            PauseMenuItem(label: "RESTART LEVEL"),
            PauseMenuItem(label: "TITLE SCREEN")
        ]
    }

    private static func resolveLevel(_ id: LevelID, in levels: [LevelID: LevelDefinition]) -> LevelDefinition {
        if let found = levels[id] {
            return found
        }
        if let fallbackW1 = levels[.w1_1] {
            return fallbackW1
        }
        if let anyLevel = levels.values.min(by: { $0.id < $1.id }) {
            return anyLevel
        }
        // Safe minimal fallback if initialized with an empty map
        var tiles = Array(repeating: TileKind.empty, count: 64 * 15)
        for r in 13...14 {
            for c in 0..<64 {
                tiles[r * 64 + c] = .ground
            }
        }
        return LevelDefinition(
            id: id,
            theme: .overworld,
            scenery: .hillsAndClouds,
            widthCols: 64,
            heightRows: 15,
            flagpoleCol: 54,
            castleCol: 58,
            tiles: tiles
        )
    }
}
