import Foundation

public struct LawnCellState: Codable, Sendable {
    public let row: Int
    public let col: Int
    public var carrierId: String?
    public var carrierHP: Double = 0
    public var mainPlantId: String?
    public var mainHP: Double = 0
    public var mainMaxHP: Double = 0
    public var attackTimer: Double = 0.6
    public var sunTimer: Double = 8.0
    public var specialTimer: Double = 6.0
    public var shotCount: Int = 0
    public var undyingTimer: Double = 0
    public var undyingCooldown: Double = 0
    public var damageAccumulated: Double = 0
    public var shellId: String?
    public var shellHP: Double = 0
    public var shellMaxHP: Double = 0
    public var shellAttackTimer: Double = 0.8
    public var hasTombstone: Bool = false
    public var tombstoneHP: Double = 0
    public var iceTrailTimer: Double = 0
    public var radiationTimer: Double = 0

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }

    public var isEmptyOfPlants: Bool {
        carrierId == nil && mainPlantId == nil && shellId == nil
    }
}

public struct ActiveZombie: Identifiable, Codable, Sendable {
    public let id: Int
    public let specId: String
    public var row: Int
    public var x: Double // In tile coordinates: 0.0 (house/brains) .. 9.2 (right spawn)
    public var hp: Double
    public var maxHP: Double
    public var armorHP: Double
    public var maxArmorHP: Double
    public var chillTimer: Double = 0
    public var freezeTimer: Double = 0
    public var burnTimer: Double = 0
    public var burnDPS: Double = 0
    public var isHypnotized: Bool = false
    public var hasVaulted: Bool = false
    public var hasThrownImp: Bool = false
    public var rangedShootTimer: Double = 1.6
    public var animPhase: Double = 0

    public var totalHP: Double { max(0, hp) + max(0, armorHP) }
}

public struct ActiveProjectile: Identifiable, Codable, Sendable {
    public let id: Int
    public var kind: ProjectileKind
    public var row: Int
    public var x: Double
    public var yOffset: Double = 0
    public var vx: Double // tiles/sec (+ right for plants, - left for zombie shots)
    public var vyLane: Double = 0 // for 5-way starfruit / homing
    public var continuousRow: Double
    public var damage: Double
    public var splashRadius: Double
    public var chillSeconds: Double
    public var burnDPS: Double
    public var fromZombie: Bool = false
    public var pierceRemaining: Int = 1
    public var targetZombieId: Int? = nil
    public var passedTorchCols: Set<Int> = []
    public var passedUmbrellaCols: Set<Int> = []
    public var hitZombieIds: Set<Int> = []
    public var age: Double = 0
}

public enum CollectibleKind: String, Codable, Sendable {
    case sun
    case silverCoin
    case goldCoin
    case diamond
    case ironBucket
    case footballHelmet
}

public struct ActiveCollectible: Identifiable, Codable, Sendable {
    public let id: Int
    public let kind: CollectibleKind
    public var x: Double // tile coords 0..9
    public var y: Double // row coords 0..6
    public var targetY: Double
    public var value: Int
    public var age: Double = 0
    public var isAutoCollecting: Bool = false
}

public enum VisualBurstKind: String, Codable, Sendable {
    case emeraldFusion
    case goldenUltimateFusion
    case cherryExplosion
    case doomExplosion
    case jalapenoRowFlame
    case cryoNova
    case solarBurst
    case meteorStrike
    case emeraldStarfall
}

public struct ActiveVisualBurst: Identifiable, Codable, Sendable {
    public let id: Int
    public let kind: VisualBurstKind
    public let row: Double
    public let col: Double
    public let label: String?
    public var age: Double = 0
    public let duration: Double
}

public enum AudioCue: String, Codable, Sendable {
    case plant
    case fusionEmerald
    case fusionUltimate
    case collectSun
    case collectCoin
    case cherryExplosion
    case doomExplosion
    case jalapenoFire
    case freeze
    case chomp
    case splat
    case shieldHit
    case cobLaunch
    case hypnosis
    case waveSiren
    case win
    case lose
    case buttonClick
    case buzzer
}

public enum CellActionPreview: Sendable {
    case none
    case fuse(FusionPreview)
    case plantNew(plantId: String, row: Int, col: Int)
    case placeShell(shellId: String, row: Int, col: Int)
    case moveGlovePlant(plantId: String, fromRow: Int, fromCol: Int, toRow: Int, toCol: Int)
    case deployZombie(zombieId: String, row: Int, col: Int)
    case removeWithShovel(row: Int, col: Int)
}

public enum BattleOutcome: String, Codable, Sendable {
    case ongoing
    case victory
    case defeat
}

public final class BattleEngine: @unchecked Sendable {
    public private(set) var stage: StageSpec
    public var trainer: TrainerState {
        didSet {
            applyImmediateTrainerInvariants()
        }
    }

    public private(set) var tickCount: UInt64 = 0
    public private(set) var elapsedTime: Double = 0
    public var sun: Int
    public var coins: Int
    public var diamonds: Int

    public private(set) var grid: [[LawnCellState]]
    public private(set) var lawnMowersAvailable: [Bool]
    public private(set) var brainsAvailable: [Bool] // For I, Zombie mode

    public private(set) var deckIds: [String] // Plant IDs (or Zombie IDs in I, Zombie)
    public private(set) var cardCooldowns: [Double]
    public var selectedDeckIndex: Int? = nil
    public var isShovelSelected: Bool = false
    public var isGloveSelected: Bool = false
    public var glovePickedSource: (row: Int, col: Int)? = nil
    public private(set) var gloveCooldown: Double = 0

    public private(set) var zombies: [ActiveZombie] = []
    public private(set) var projectiles: [ActiveProjectile] = []
    public private(set) var collectibles: [ActiveCollectible] = []
    public private(set) var visualBursts: [ActiveVisualBurst] = []
    public private(set) var pendingAudioCues: [AudioCue] = []

    public private(set) var discoveredPlantIds: Set<String> = []
    public private(set) var activeModifierIds: Set<String> = []
    public private(set) var pendingModifierChoices: [OdysseyModifier] = []

    public private(set) var currentWave: Int = 0
    public private(set) var flagsCompleted: Int = 0
    public private(set) var totalZombiesDefeated: Int = 0
    public private(set) var totalFusionsPerformed: Int = 0
    public private(set) var fogClearedTimer: Double = 0
    public private(set) var moonHealTimer: Double = 0
    public private(set) var outcome: BattleOutcome = .ongoing

    private var nextEntityId: Int = 1
    private var skySunTimer: Double = 4.5
    private var waveSpawnTimer: Double = 5.5
    private var rngState: UInt64 = 0x9E3779B97F4A7C15

    public var onRecipeDiscovered: ((String) -> Void)?
    public var onStageCompleted: ((StageSpec, Int) -> Void)?

    public init(
        stage: StageSpec,
        trainer: TrainerState = TrainerState(),
        initialCoins: Int = 2500,
        initialDiamonds: Int = 20,
        knownDiscoveredIds: Set<String> = []
    ) {
        self.stage = stage
        self.trainer = trainer
        self.sun = stage.initialSun
        self.coins = initialCoins
        self.diamonds = initialDiamonds
        self.discoveredPlantIds = knownDiscoveredIds
        for b in PlantCatalog.basePlants {
            self.discoveredPlantIds.insert(b.id)
        }
        for c in PlantCatalog.catalystItems {
            self.discoveredPlantIds.insert(c.id)
        }

        let rows = stage.scene.rowCount
        let cols = stage.scene.colCount
        var g: [[LawnCellState]] = []
        for r in 0..<rows {
            var rowArr: [LawnCellState] = []
            for c in 0..<cols {
                rowArr.append(LawnCellState(row: r, col: c))
            }
            g.append(rowArr)
        }
        self.grid = g
        self.lawnMowersAvailable = Array(repeating: stage.puzzleSubmode != .iZombieAttack, count: rows)
        self.brainsAvailable = Array(repeating: stage.puzzleSubmode == .iZombieAttack, count: rows)

        if !stage.presetDeck.isEmpty {
            self.deckIds = stage.presetDeck
        } else {
            self.deckIds = ["sunflower", "peashooter", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "ice_shroom", "jalapeno", "tall_nut", "iron_bucket"]
        }
        self.cardCooldowns = Array(repeating: 0.0, count: self.deckIds.count)

        setupPreplacedEntities()
        if stage.mode == .odyssey {
            offerModifierDraft()
        }
        applyImmediateTrainerInvariants()
    }

    public func switchStage(_ newStage: StageSpec) {
        let savedTrainer = self.trainer
        let savedCoins = self.coins
        let savedDiamonds = self.diamonds
        let savedDiscovered = self.discoveredPlantIds

        self.stage = newStage
        self.tickCount = 0
        self.elapsedTime = 0
        self.sun = newStage.initialSun
        self.coins = savedCoins
        self.diamonds = savedDiamonds
        self.discoveredPlantIds = savedDiscovered

        let rows = newStage.scene.rowCount
        let cols = newStage.scene.colCount
        var g: [[LawnCellState]] = []
        for r in 0..<rows {
            var rowArr: [LawnCellState] = []
            for c in 0..<cols {
                rowArr.append(LawnCellState(row: r, col: c))
            }
            g.append(rowArr)
        }
        self.grid = g
        self.lawnMowersAvailable = Array(repeating: newStage.puzzleSubmode != .iZombieAttack, count: rows)
        self.brainsAvailable = Array(repeating: newStage.puzzleSubmode == .iZombieAttack, count: rows)
        self.deckIds = newStage.presetDeck.isEmpty
            ? ["sunflower", "peashooter", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "ice_shroom", "jalapeno", "tall_nut", "iron_bucket"]
            : newStage.presetDeck
        self.cardCooldowns = Array(repeating: 0.0, count: self.deckIds.count)
        self.selectedDeckIndex = nil
        self.isShovelSelected = false
        self.isGloveSelected = false
        self.glovePickedSource = nil
        self.gloveCooldown = 0
        self.zombies.removeAll()
        self.projectiles.removeAll()
        self.collectibles.removeAll()
        self.visualBursts.removeAll()
        self.pendingAudioCues.removeAll()
        self.activeModifierIds.removeAll()
        self.pendingModifierChoices.removeAll()
        self.currentWave = 0
        self.flagsCompleted = 0
        self.totalZombiesDefeated = 0
        self.totalFusionsPerformed = 0
        self.fogClearedTimer = 0
        self.moonHealTimer = 0
        self.outcome = .ongoing
        self.skySunTimer = 4.0
        self.waveSpawnTimer = 5.0

        setupPreplacedEntities()
        if newStage.mode == .odyssey {
            offerModifierDraft()
        }
        self.trainer = savedTrainer
        applyImmediateTrainerInvariants()
    }

    private func setupPreplacedEntities() {
        for entry in stage.preplacedPlants {
            guard entry.row >= 0, entry.row < grid.count, entry.col >= 0, entry.col < grid[0].count else { continue }
            if let cid = entry.carrierId, let cSpec = PlantCatalog.byId[cid] {
                grid[entry.row][entry.col].carrierId = cid
                grid[entry.row][entry.col].carrierHP = Double(cSpec.maxHP)
            }
            if let mSpec = PlantCatalog.byId[entry.mainPlantId] {
                setMainPlant(row: entry.row, col: entry.col, spec: mSpec)
            }
            if let sid = entry.shellId, let sSpec = PlantCatalog.byId[sid] {
                grid[entry.row][entry.col].shellId = sid
                grid[entry.row][entry.col].shellHP = Double(sSpec.maxHP)
                grid[entry.row][entry.col].shellMaxHP = Double(sSpec.maxHP)
            }
        }
        if stage.graveCount > 0 {
            var placed = 0
            var safety = 0
            while placed < stage.graveCount && safety < 80 {
                safety += 1
                let r = nextRandomInt(bound: grid.count)
                let c = 5 + nextRandomInt(bound: 4)
                if !stage.scene.isWaterRow(r) && grid[r][c].isEmptyOfPlants && !grid[r][c].hasTombstone {
                    grid[r][c].hasTombstone = true
                    grid[r][c].tombstoneHP = 700
                    placed += 1
                }
            }
        }
    }

    public var allowOdysseyFusions: Bool {
        trainer.unlockAllUltimateRecipes ||
        stage.mode == .odyssey ||
        stage.mode == .survival ||
        stage.mode == .puzzle ||
        stage.id == "adv_5_5"
    }

    public func applyImmediateTrainerInvariants() {
        if trainer.infiniteSun {
            sun = max(sun, 9990)
        }
        if trainer.infiniteCoins {
            coins = max(coins, 999_990)
        }
        if trainer.infiniteDiamonds {
            diamonds = max(diamonds, 9_999)
        }
        if trainer.noCooldown {
            for i in cardCooldowns.indices {
                cardCooldowns[i] = 0
            }
            gloveCooldown = 0
        }
        if trainer.unlockAllUltimateRecipes {
            for p in PlantCatalog.allPlants {
                discoveredPlantIds.insert(p.id)
            }
        }
        if trainer.invinciblePlants {
            for r in grid.indices {
                for c in grid[r].indices {
                    if grid[r][c].mainPlantId != nil {
                        grid[r][c].mainHP = grid[r][c].mainMaxHP
                    }
                    if grid[r][c].shellId != nil {
                        grid[r][c].shellHP = grid[r][c].shellMaxHP
                    }
                }
            }
        }
    }

    public func drainAudioCues() -> [AudioCue] {
        let cues = pendingAudioCues
        pendingAudioCues.removeAll()
        return cues
    }

    // MARK: - Modifier Draft & Direct Activation
    public func offerModifierDraft() {
        let unpicked = ZombieAndStageCatalog.allModifiers.filter { !activeModifierIds.contains($0.id) }
        guard !unpicked.isEmpty else { return }
        let commons = unpicked.filter { $0.category == .commonBuff }
        let ultimates = unpicked.filter { $0.category == .ultimateSynergy }
        let curses = unpicked.filter { $0.category == .highRiskCurse }

        var picks: [OdysseyModifier] = []
        if let c = commons.randomElement() { picks.append(c) }
        if let u = ultimates.randomElement() { picks.append(u) }
        if let k = (curses + ultimates + commons).filter({ m in !picks.contains(where: { $0.id == m.id }) }).randomElement() {
            picks.append(k)
        }
        while picks.count < min(3, unpicked.count) {
            if let extra = unpicked.first(where: { m in !picks.contains(where: { $0.id == m.id }) }) {
                picks.append(extra)
            } else {
                break
            }
        }
        pendingModifierChoices = picks
    }

    public func selectModifier(_ modifierId: String) {
        activeModifierIds.insert(modifierId)
        pendingModifierChoices.removeAll()
        pendingAudioCues.append(.fusionUltimate)

        if modifierId == "CUR_TITAN_BOUNTY" {
            sun += 2500
        }
        if modifierId == "ULT_OBSIDIAN_IMMORTAL" {
            for r in grid.indices {
                for c in grid[r].indices {
                    if grid[r][c].mainPlantId == "ultimate_obsidian_tall_nut" || grid[r][c].mainPlantId == "ultimate_obsidian_mine_nut" {
                        grid[r][c].mainMaxHP = 96_000
                        grid[r][c].mainHP = 96_000
                    }
                }
            }
        }
        if modifierId == "ULT_CHERRIZILLA_FEAST" {
            for r in grid.indices {
                for c in grid[r].indices {
                    if grid[r][c].mainPlantId == "ultimate_cherrizilla" || grid[r][c].mainPlantId == "ultimate_garzilla" {
                        grid[r][c].mainMaxHP = max(grid[r][c].mainMaxHP, 16_000)
                        grid[r][c].mainHP = min(32_000, grid[r][c].mainHP + 4_000)
                    }
                }
            }
        }
    }

    public func toggleModifierLive(_ modifierId: String) {
        if activeModifierIds.contains(modifierId) {
            activeModifierIds.remove(modifierId)
        } else {
            selectModifier(modifierId)
        }
    }

    // MARK: - Real-Time Hover Fusion & Placement Evaluation
    public func evaluateHoverAction(row: Int, col: Int) -> CellActionPreview {
        guard row >= 0, row < grid.count, col >= 0, col < grid[0].count else { return .none }
        let cell = grid[row][col]

        if isShovelSelected {
            guard stage.puzzleSubmode != .iZombieAttack else { return .none }
            if !cell.isEmptyOfPlants {
                return .removeWithShovel(row: row, col: col)
            }
            return .none
        }

        // Fusion Glove Lawn-to-Lawn Action
        if isGloveSelected {
            guard stage.puzzleSubmode != .iZombieAttack else { return .none }
            guard gloveCooldown <= 0 || trainer.noCooldown else { return .none }
            if let src = glovePickedSource {
                if src.row == row && src.col == col { return .none }
                let srcCell = grid[src.row][src.col]
                // Check shell-to-shell fusion or main-to-main fusion
                if let heldMain = srcCell.mainPlantId {
                    if let preview = checkFusionOnCell(cell: cell, catalystId: heldMain, row: row, col: col) {
                        return .fuse(preview)
                    }
                    if cell.mainPlantId == nil && canPlacePlantOnTerrain(plantId: heldMain, cell: cell, row: row) {
                        return .moveGlovePlant(plantId: heldMain, fromRow: src.row, fromCol: src.col, toRow: row, toCol: col)
                    }
                } else if let heldShell = srcCell.shellId {
                    if let preview = checkFusionOnCell(cell: cell, catalystId: heldShell, row: row, col: col) {
                        return .fuse(preview)
                    }
                }
            }
            return .none
        }

        // Seed Bank Card Selection
        guard let idx = selectedDeckIndex, idx >= 0, idx < deckIds.count else { return .none }
        let cardId = deckIds[idx]

        // I, Zombie Deployment Mode
        if stage.puzzleSubmode == .iZombieAttack {
            guard let zSpec = ZombieAndStageCatalog.zombiesById[cardId] else { return .none }
            let cost = effectiveZombieCost(zSpec)
            guard sun >= cost || trainer.infiniteSun else { return .none }
            if col >= 5 {
                return .deployZombie(zombieId: cardId, row: row, col: col)
            }
            return .none
        }

        guard let heldSpec = PlantCatalog.byId[cardId] else { return .none }
        let cost = effectivePlantCost(heldSpec)
        let cdReady = cardCooldowns[idx] <= 0.01 || trainer.noCooldown
        guard (sun >= cost || trainer.infiniteSun) && cdReady else { return .none }

        // 1. Check real-time Fusion on occupied cell FIRST!
        if let preview = checkFusionOnCell(cell: cell, catalystId: cardId, row: row, col: col) {
            return .fuse(preview)
        }

        // 2. Check Pumpkin Shell placement
        if heldSpec.placement == .pumpkinShell {
            if !cell.hasTombstone && (cell.mainPlantId != nil || cell.carrierId != nil || (!stage.scene.isWaterRow(row) && !stage.scene.requiresFlowerPot)) {
                if cell.shellId == nil || (cell.shellId == cardId && cell.shellHP < cell.shellMaxHP) {
                    return .placeShell(shellId: cardId, row: row, col: col)
                }
            }
            return .none
        }

        // 3. Check Carrier placement (Lily Pad / Flower Pot)
        if heldSpec.placement == .lilyPadCarrier {
            if stage.scene.isWaterRow(row) && cell.carrierId == nil && cell.mainPlantId == nil {
                return .plantNew(plantId: cardId, row: row, col: col)
            }
            return .none
        }
        if heldSpec.placement == .flowerPotCarrier {
            if !stage.scene.isWaterRow(row) && cell.carrierId == nil && cell.mainPlantId == nil && !cell.hasTombstone {
                return .plantNew(plantId: cardId, row: row, col: col)
            }
            return .none
        }

        // 4. Instant plants (Cherry Bomb, Jalapeno, Ice-shroom, Doom-shroom, Blover) or Catalyst placement on empty/metal cell
        if heldSpec.placement == .instantOrCatalyst {
            if heldSpec.tier == .catalyst {
                if let mid = cell.mainPlantId, mid.contains("bucket") || mid.contains("football") || mid.contains("steel") || mid.contains("iron") {
                    return .plantNew(plantId: cardId, row: row, col: col)
                }
                if cell.mainPlantId == nil && !cell.hasTombstone && (!stage.scene.isWaterRow(row) || cell.carrierId == "lily_pad") {
                    return .plantNew(plantId: cardId, row: row, col: col)
                }
                return .none
            }
            return .plantNew(plantId: cardId, row: row, col: col)
        }

        // 5. Standard / Aquatic / Spike placement on empty main slot
        if cell.mainPlantId == nil && !cell.hasTombstone && canPlacePlantOnTerrain(plantId: cardId, cell: cell, row: row) {
            return .plantNew(plantId: cardId, row: row, col: col)
        }

        return .none
    }

    private func checkFusionOnCell(cell: LawnCellState, catalystId: String, row: Int, col: Int) -> FusionPreview? {
        guard !cell.hasTombstone else { return nil }
        let allowUlt = allowOdysseyFusions

        // Layer A: Shell fusion (e.g. Pumpkin + Iron Bucket -> Steel Pumpkin, Pumpkin + Plantern -> Laser Pumpkin)
        if let existingShell = cell.shellId,
           let recipe = FusionRegistry.findRecipe(existingId: existingShell, catalystId: catalystId, allowOdysseyRecipes: allowUlt),
           recipe.targetLayer == .pumpkinShell,
           let resSpec = PlantCatalog.byId[recipe.resultId] {
            let bName = PlantCatalog.byId[existingShell]?.nameCN ?? existingShell
            let cName = PlantCatalog.byId[catalystId]?.nameCN ?? catalystId
            let aura: HoverAuraKind = resSpec.tier == .ultimate ? .goldenUltimate : .emeraldFusion
            let star = resSpec.tier == .ultimate ? "★" : ""
            return FusionPreview(
                row: row, col: col,
                basePlantId: existingShell, catalystPlantId: catalystId, resultPlantId: recipe.resultId,
                aura: aura, targetLayer: .pumpkinShell,
                formulaText: "\(bName) + \(cName) ➔ \(star)\(resSpec.nameCN)\(star)"
            )
        }

        // Layer B: Main plant fusion (e.g. Peashooter + Cherry Bomb -> Cherry-Shooter, Glacier Tall-nut + Flame Tall-nut -> Obsidian Tall-nut!)
        if let existingMain = cell.mainPlantId,
           let recipe = FusionRegistry.findRecipe(existingId: existingMain, catalystId: catalystId, allowOdysseyRecipes: allowUlt),
           recipe.targetLayer == .mainPlant,
           let resSpec = PlantCatalog.byId[recipe.resultId] {
            let bName = PlantCatalog.byId[existingMain]?.nameCN ?? existingMain
            let cName = PlantCatalog.byId[catalystId]?.nameCN ?? catalystId
            let aura: HoverAuraKind = resSpec.tier == .ultimate ? .goldenUltimate : .emeraldFusion
            let star = resSpec.tier == .ultimate ? "★" : ""
            return FusionPreview(
                row: row, col: col,
                basePlantId: existingMain, catalystPlantId: catalystId, resultPlantId: recipe.resultId,
                aura: aura, targetLayer: .mainPlant,
                formulaText: "\(bName) + \(cName) ➔ \(star)\(resSpec.nameCN)\(star)"
            )
        }

        // Layer C: Carrier upgrade (Lily Pad + Cattail -> Cattail)
        if cell.mainPlantId == nil,
           let existingCarrier = cell.carrierId,
           let recipe = FusionRegistry.findRecipe(existingId: existingCarrier, catalystId: catalystId, allowOdysseyRecipes: allowUlt),
           let resSpec = PlantCatalog.byId[recipe.resultId] {
            let bName = PlantCatalog.byId[existingCarrier]?.nameCN ?? existingCarrier
            let cName = PlantCatalog.byId[catalystId]?.nameCN ?? catalystId
            return FusionPreview(
                row: row, col: col,
                basePlantId: existingCarrier, catalystPlantId: catalystId, resultPlantId: recipe.resultId,
                aura: .emeraldFusion, targetLayer: .carrierUpgrade,
                formulaText: "\(bName) + \(cName) ➔ \(resSpec.nameCN)"
            )
        }

        return nil
    }

    private func canPlacePlantOnTerrain(plantId: String, cell: LawnCellState, row: Int) -> Bool {
        guard let spec = PlantCatalog.byId[plantId] else { return false }
        let isWater = stage.scene.isWaterRow(row)
        switch spec.placement {
        case .aquaticOnly:
            return isWater && (cell.carrierId == nil || plantId == "cattail" || plantId.contains("cattail"))
        case .groundSpike:
            if isWater { return false }
            if stage.scene.requiresFlowerPot { return cell.carrierId == "flower_pot" }
            return cell.iceTrailTimer <= 0 || spec.antiCrush
        case .landStandard:
            if isWater { return cell.carrierId == "lily_pad" }
            if stage.scene.requiresFlowerPot { return cell.carrierId == "flower_pot" }
            return true
        default:
            return false
        }
    }

    // MARK: - Execute Click / Plant / Stack-Fuse on Cell
    @discardableResult
    public func performActionAt(row: Int, col: Int) -> Bool {
        guard outcome == .ongoing else { return false }
        guard row >= 0, row < grid.count, col >= 0, col < grid[0].count else { return false }

        // First check if clicking on a collectible near (row, col)
        if collectNearbyItems(row: Double(row), col: Double(col), radius: 0.85) > 0 {
            return true
        }

        // If Fusion Glove is selected and clicking back on the picked source cell, cancel pickup with 0 cooldown!
        if isGloveSelected, let src = glovePickedSource, src.row == row && src.col == col {
            glovePickedSource = nil
            pendingAudioCues.append(.buttonClick)
            return true
        }

        // If Fusion Glove is selected and no source picked yet, pick up the plant on (row, col)!
        if isGloveSelected && glovePickedSource == nil {
            guard stage.puzzleSubmode != .iZombieAttack else { return false }
            if grid[row][col].mainPlantId != nil || grid[row][col].shellId != nil {
                glovePickedSource = (row, col)
                pendingAudioCues.append(.buttonClick)
                return true
            }
            return false
        }

        let action = evaluateHoverAction(row: row, col: col)
        switch action {
        case .none:
            if selectedDeckIndex != nil || (isGloveSelected && glovePickedSource != nil) {
                pendingAudioCues.append(.buzzer)
            }
            return false

        case .removeWithShovel(let r, let c):
            if grid[r][c].shellId != nil {
                grid[r][c].shellId = nil
                grid[r][c].shellHP = 0
            } else if grid[r][c].mainPlantId != nil {
                grid[r][c].mainPlantId = nil
                grid[r][c].mainHP = 0
            } else if grid[r][c].carrierId != nil {
                grid[r][c].carrierId = nil
                grid[r][c].carrierHP = 0
            }
            isShovelSelected = false
            pendingAudioCues.append(.plant)
            return true

        case .deployZombie(let zombieId, let r, let c):
            guard let zSpec = ZombieAndStageCatalog.zombiesById[zombieId] else { return false }
            let cost = effectiveZombieCost(zSpec)
            if !trainer.infiniteSun { sun = max(0, sun - cost) }
            spawnZombie(specId: zombieId, row: r, x: Double(c) + 0.35)
            pendingAudioCues.append(.plant)
            return true

        case .moveGlovePlant(let pid, let fr, let fc, let tr, let tc):
            guard let spec = PlantCatalog.byId[pid] else { return false }
            let oldHP = grid[fr][fc].mainHP
            let oldMax = grid[fr][fc].mainMaxHP
            grid[fr][fc].mainPlantId = nil
            grid[fr][fc].mainHP = 0
            setMainPlant(row: tr, col: tc, spec: spec)
            let healBonus = activeModifierIds.contains("BUF_GLOVE_HASTE") ? oldMax * 0.30 : 0
            grid[tr][tc].mainHP = min(grid[tr][tc].mainMaxHP, oldHP + healBonus)
            glovePickedSource = nil
            isGloveSelected = false
            gloveCooldown = trainer.noCooldown ? 0 : (activeModifierIds.contains("BUF_GLOVE_HASTE") ? 1.0 : 8.0)
            pendingAudioCues.append(.plant)
            return true

        case .placeShell(let shellId, let r, let c):
            guard let sSpec = PlantCatalog.byId[shellId] else { return false }
            consumeSelectedCardCostAndCooldown(plantSpec: sSpec, isSuperCherryRefund: false)
            grid[r][c].shellId = shellId
            grid[r][c].shellMaxHP = Double(sSpec.maxHP)
            grid[r][c].shellHP = Double(sSpec.maxHP)
            pendingAudioCues.append(.plant)
            return true

        case .plantNew(let plantId, let r, let c):
            guard let pSpec = PlantCatalog.byId[plantId] else { return false }
            consumeSelectedCardCostAndCooldown(plantSpec: pSpec, isSuperCherryRefund: false)

            if pSpec.placement == .instantOrCatalyst {
                if pSpec.tier == .catalyst {
                    if grid[r][c].mainPlantId != nil {
                        grid[r][c].mainHP = min(grid[r][c].mainMaxHP, grid[r][c].mainHP + 1200)
                    } else {
                        setMainPlant(row: r, col: c, spec: pSpec)
                    }
                    pendingAudioCues.append(.shieldHit)
                } else {
                    triggerInstantPlantEffect(plantId: plantId, row: r, col: c)
                }
                return true
            }

            if pSpec.placement == .lilyPadCarrier || pSpec.placement == .flowerPotCarrier {
                grid[r][c].carrierId = plantId
                grid[r][c].carrierHP = Double(pSpec.maxHP)
            } else {
                setMainPlant(row: r, col: c, spec: pSpec)
            }
            pendingAudioCues.append(.plant)
            return true

        case .fuse(let preview):
            guard let resSpec = PlantCatalog.byId[preview.resultPlantId] else { return false }
            let recipe = FusionRegistry.findRecipe(
                existingId: preview.basePlantId,
                catalystId: preview.catalystPlantId,
                allowOdysseyRecipes: allowOdysseyFusions
            )

            if isGloveSelected, let src = glovePickedSource {
                // Consume source plant from lawn
                if preview.targetLayer == .pumpkinShell && grid[src.row][src.col].mainPlantId == nil {
                    grid[src.row][src.col].shellId = nil
                    grid[src.row][src.col].shellHP = 0
                } else {
                    grid[src.row][src.col].mainPlantId = nil
                    grid[src.row][src.col].mainHP = 0
                }
                glovePickedSource = nil
                isGloveSelected = false
                gloveCooldown = trainer.noCooldown ? 0 : (activeModifierIds.contains("BUF_GLOVE_HASTE") ? 1.0 : 6.0)
            } else if let cSpec = PlantCatalog.byId[preview.catalystPlantId] {
                let superCherryRefund = (preview.resultPlantId == "super_cherry_shooter" && preview.catalystPlantId == "cherry_bomb")
                consumeSelectedCardCostAndCooldown(plantSpec: cSpec, isSuperCherryRefund: superCherryRefund)
                if activeModifierIds.contains("BUF_FUSION_REFUND") && (resSpec.tier == .tier2 || resSpec.tier == .ultimate) {
                    sun += cSpec.sunCost / 2
                    freezeAllZombies(chillOnly: true, duration: 2.0)
                }
            }

            // Evolve cell in-place!
            switch preview.targetLayer {
            case .pumpkinShell:
                grid[row][col].shellId = resSpec.id
                grid[row][col].shellMaxHP = Double(resSpec.maxHP)
                grid[row][col].shellHP = Double(resSpec.maxHP)
            case .carrierUpgrade:
                grid[row][col].carrierId = "lily_pad"
                setMainPlant(row: row, col: col, spec: resSpec)
            case .mainPlant:
                setMainPlant(row: row, col: col, spec: resSpec)
            }

            totalFusionsPerformed += 1
            discoveredPlantIds.insert(resSpec.id)
            onRecipeDiscovered?(resSpec.id)

            // Trigger spectacular fusion visual burst + on-fusion combat effect!
            let burstKind: VisualBurstKind = (resSpec.tier == .ultimate) ? .goldenUltimateFusion : .emeraldFusion
            spawnVisualBurst(kind: burstKind, row: Double(row), col: Double(col), label: "融合成功：\(resSpec.nameCN)!", duration: 1.35)
            pendingAudioCues.append(resSpec.tier == .ultimate ? .fusionUltimate : .fusionEmerald)

            if let burst = recipe?.onFusionBurst {
                executeOnFusionBurst(burst, resultSpec: resSpec, row: row, col: col)
            }
            if resSpec.id == "sun_bomb" {
                // Sun-bomb triggers immediate solar cherry detonation + sun shower!
                dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 1.6, damage: 1800, spawnSunPerHit: 75)
                grid[row][col].mainPlantId = nil
                grid[row][col].mainHP = 0
            }
            return true
        }
    }

    private func setMainPlant(row: Int, col: Int, spec: PlantSpec) {
        grid[row][col].mainPlantId = spec.id
        var hp = Double(spec.maxHP)
        if (spec.id == "ultimate_obsidian_tall_nut" || spec.id == "ultimate_obsidian_mine_nut") && activeModifierIds.contains("ULT_OBSIDIAN_IMMORTAL") {
            hp = 96_000
        }
        grid[row][col].mainMaxHP = hp
        grid[row][col].mainHP = hp
        grid[row][col].attackTimer = max(0.25, spec.attackInterval * 0.45)
        grid[row][col].sunTimer = max(4.0, spec.sunInterval * 0.55)
        grid[row][col].specialTimer = 5.0
        grid[row][col].shotCount = 0
        grid[row][col].undyingTimer = 0
        grid[row][col].undyingCooldown = 0
        grid[row][col].damageAccumulated = 0
    }

    private func effectivePlantCost(_ spec: PlantSpec) -> Int {
        if activeModifierIds.contains("BUF_SEED_HASTE") && spec.placement == .instantOrCatalyst {
            return spec.sunCost / 2
        }
        return spec.sunCost
    }

    private func effectiveZombieCost(_ zSpec: ZombieSpec) -> Int {
        zSpec.sunCostIZombie
    }

    private func consumeSelectedCardCostAndCooldown(plantSpec: PlantSpec, isSuperCherryRefund: Bool) {
        let cost = effectivePlantCost(plantSpec)
        if !trainer.infiniteSun {
            sun = max(0, sun - cost)
        }
        if let idx = selectedDeckIndex, idx >= 0, idx < cardCooldowns.count {
            if trainer.noCooldown {
                cardCooldowns[idx] = 0
            } else {
                var cd = plantSpec.cooldown
                if activeModifierIds.contains("BUF_SEED_HASTE") { cd *= 0.5 }
                if isSuperCherryRefund { cd *= 0.10 }
                cardCooldowns[idx] = cd
            }
        }
        if !trainer.noCooldown {
            selectedDeckIndex = nil
        }
    }

    private func triggerInstantPlantEffect(plantId: String, row: Int, col: Int) {
        switch plantId {
        case "cherry_bomb":
            dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 1.6, damage: 1800, isCherry: true)
            spawnVisualBurst(kind: .cherryExplosion, row: Double(row), col: Double(col), label: "BOOM!", duration: 0.75)
            pendingAudioCues.append(.cherryExplosion)
        case "jalapeno":
            dealRowFlame(row: row, damage: 1800)
            spawnVisualBurst(kind: .jalapenoRowFlame, row: Double(row), col: 4.0, label: "烈焰清行!", duration: 0.80)
            pendingAudioCues.append(.jalapenoFire)
        case "ice_shroom":
            freezeAllZombies(chillOnly: false, duration: 5.5)
            spawnVisualBurst(kind: .cryoNova, row: Double(row), col: Double(col), label: "全屏冰封!", duration: 0.90)
            pendingAudioCues.append(.freeze)
        case "doom_shroom":
            dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 2.7, damage: 2200)
            spawnVisualBurst(kind: .doomExplosion, row: Double(row), col: Double(col), label: "DOOM!", duration: 1.1)
            pendingAudioCues.append(.doomExplosion)
        case "blover":
            fogClearedTimer = 24.0
            for i in zombies.indices.reversed() {
                if let zs = ZombieAndStageCatalog.zombiesById[zombies[i].specId], zs.traits.contains(.balloonFlying) {
                    zombies.remove(at: i)
                    totalZombiesDefeated += 1
                }
            }
            spawnVisualBurst(kind: .emeraldFusion, row: Double(row), col: Double(col), label: "狂风驱雾!", duration: 0.8)
            pendingAudioCues.append(.plant)
        default:
            break
        }
    }

    private func executeOnFusionBurst(_ burst: OnFusionBurstKind, resultSpec: PlantSpec, row: Int, col: Int) {
        switch burst {
        case .cherryBlast3x3:
            dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 1.5, damage: 1800, isCherry: true)
            spawnVisualBurst(kind: .cherryExplosion, row: Double(row), col: Double(col), label: nil, duration: 0.65)
            pendingAudioCues.append(.cherryExplosion)
        case .jalapenoRowFire:
            dealRowFlame(row: row, damage: 1800)
            spawnVisualBurst(kind: .jalapenoRowFlame, row: Double(row), col: 4.0, label: nil, duration: 0.7)
            pendingAudioCues.append(.jalapenoFire)
        case .iceScreenFreeze:
            freezeAllZombies(chillOnly: false, duration: 5.0)
            spawnVisualBurst(kind: .cryoNova, row: Double(row), col: Double(col), label: nil, duration: 0.75)
            pendingAudioCues.append(.freeze)
        case .doomBlast5x5:
            dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 2.5, damage: 1800)
            spawnVisualBurst(kind: .doomExplosion, row: Double(row), col: Double(col), label: nil, duration: 0.9)
            pendingAudioCues.append(.doomExplosion)
        case .sunShower:
            for k in 0..<3 {
                spawnCollectible(kind: .sun, x: Double(col) + Double(k - 1) * 0.35, y: Double(row), targetY: Double(row) + 0.25, value: 25)
            }
            spawnVisualBurst(kind: .solarBurst, row: Double(row), col: Double(col), label: "+75☀️", duration: 0.75)
        case .ultimateAscension, .standardGlow:
            break
        }
    }

    // MARK: - Main Fixed-Step Simulation Loop (60Hz / 120Hz + 1x/2x/3x Speed)
    public func step(dt rawDt: Double) {
        guard outcome == .ongoing else { return }
        applyImmediateTrainerInvariants()

        let clampedRaw = max(0.0, min(0.1, rawDt))
        let scaledTotal = clampedRaw * Double(max(1, min(3, trainer.gameSpeedMultiplier)))
        let maxSubstep = 1.0 / 60.0
        var remaining = scaledTotal
        while remaining > 1e-6 {
            let h = min(remaining, maxSubstep)
            stepSingleSubframe(h)
            remaining -= h
            if outcome != .ongoing { break }
        }
    }

    private func stepSingleSubframe(_ dt: Double) {
        tickCount &+= 1
        elapsedTime += dt

        // 1. Cooldowns & Environmental Timers
        for i in cardCooldowns.indices {
            if trainer.noCooldown {
                cardCooldowns[i] = 0
            } else if cardCooldowns[i] > 0 {
                cardCooldowns[i] = max(0, cardCooldowns[i] - dt)
            }
        }
        if gloveCooldown > 0 {
            gloveCooldown = trainer.noCooldown ? 0 : max(0, gloveCooldown - dt)
        }
        if fogClearedTimer > 0 { fogClearedTimer = max(0, fogClearedTimer - dt) }
        if moonHealTimer > 0 { moonHealTimer = max(0, moonHealTimer - dt) }

        // Natural Sky Sun
        if stage.scene.hasNaturalSkySun && stage.puzzleSubmode == .none {
            skySunTimer -= dt
            if skySunTimer <= 0 {
                skySunTimer = activeModifierIds.contains("CUR_BLITZ_OVERDRIVE") ? 4.2 : 7.5
                let x = 1.0 + Double(nextRandomInt(bound: 70)) / 10.0
                let ty = 0.6 + Double(nextRandomInt(bound: grid.count * 8)) / 10.0
                let val = activeModifierIds.contains("BUF_SUN_REACTOR") ? 50 : 25
                spawnCollectible(kind: .sun, x: x, y: -0.4, targetY: min(Double(grid.count) - 0.4, ty), value: val)
            }
        }

        // Wave Spawning (except I, Zombie)
        if stage.puzzleSubmode != .iZombieAttack {
            updateWaveSpawner(dt)
        }

        // 2. Update Lawn Plants & Shells
        updateGridPlants(dt)

        // 3. Update Projectiles
        updateProjectiles(dt)

        // 4. Update Zombies
        updateZombies(dt)

        // 5. Update Collectibles & Visual Bursts
        updateCollectiblesAndBursts(dt)

        // 6. Check Win / Loss Conditions
        evaluateBattleOutcome()
    }

    private func updateWaveSpawner(_ dt: Double) {
        guard stage.endless || currentWave < stage.totalWaves else { return }
        waveSpawnTimer -= dt
        let aliveEnemies = zombies.filter { !$0.isHypnotized }.count
        if waveSpawnTimer <= 0 || (currentWave > 0 && aliveEnemies == 0 && waveSpawnTimer > 1.2) {
            currentWave += 1
            let baseInterval = activeModifierIds.contains("CUR_BLITZ_OVERDRIVE") ? 9.5 : 13.5
            waveSpawnTimer = baseInterval

            let wavesPerFlag = max(4, stage.totalWaves / max(1, stage.flagsCount))
            let isFlagWave = (currentWave % wavesPerFlag == 0)
            if isFlagWave {
                flagsCompleted += 1
                pendingAudioCues.append(.waveSiren)
                if (stage.mode == .odyssey || stage.mode == .survival) && flagsCompleted % 2 == 0 {
                    offerModifierDraft()
                }
            }

            let intensity = max(1, min(14, 1 + currentWave / 2 + (isFlagWave ? 4 : 0) + (stage.mode == .odyssey ? 2 : 0)))
            spawnWaveZombies(count: intensity, isFlagWave: isFlagWave)
        }
    }

    private func spawnWaveZombies(count: Int, isFlagWave: Bool) {
        guard !stage.zombiePool.isEmpty else { return }
        if isFlagWave {
            spawnZombie(specId: "flag_zombie", row: nextRandomInt(bound: grid.count), x: 9.1)
        }
        for i in 0..<count {
            let poolLimit = min(stage.zombiePool.count, max(2, 2 + currentWave / 2))
            let pickIdx = nextRandomInt(bound: poolLimit)
            var zid = stage.zombiePool[pickIdx]
            let row = nextRandomInt(bound: grid.count)
            let isWater = stage.scene.isWaterRow(row)

            if let zs = ZombieAndStageCatalog.zombiesById[zid] {
                if isWater && !zs.isAquatic && zs.traits.contains(.zomboniVehicle) {
                    zid = stage.zombiePool.first(where: { ZombieAndStageCatalog.zombiesById[$0]?.isAquatic == true }) ?? "conehead_zombie"
                } else if !isWater && zs.isAquatic {
                    zid = stage.zombiePool.first(where: { ZombieAndStageCatalog.zombiesById[$0]?.isAquatic == false }) ?? "normal_zombie"
                }
            }
            spawnZombie(specId: zid, row: row, x: 9.0 + Double(i) * 0.28)
        }
        if activeModifierIds.contains("CUR_TITAN_BOUNTY") {
            let r = nextRandomInt(bound: grid.count)
            if !stage.scene.isWaterRow(r) {
                spawnZombie(specId: "obsidian_gargantuar", row: r, x: 9.4)
            }
        }
    }

    public func spawnZombie(specId: String, row: Int, x: Double, hypnotized: Bool = false) {
        guard let spec = ZombieAndStageCatalog.zombiesById[specId] else { return }
        let endlessScale = stage.endless ? (1.0 + Double(flagsCompleted) * 0.12) : 1.0
        let z = ActiveZombie(
            id: allocateId(),
            specId: specId,
            row: max(0, min(grid.count - 1, row)),
            x: x,
            hp: Double(spec.maxHP) * endlessScale,
            maxHP: Double(spec.maxHP) * endlessScale,
            armorHP: Double(spec.armorHP) * endlessScale,
            maxArmorHP: Double(spec.armorHP) * endlessScale,
            isHypnotized: hypnotized,
            animPhase: Double(nextRandomInt(bound: 100)) / 100.0
        )
        zombies.append(z)
    }

    private func updateGridPlants(_ dt: Double) {
        let hasteMul = activeModifierIds.contains("CUR_BLITZ_OVERDRIVE") ? 1.5 : 1.0
        let seleneCount = countPlants(id: "ultimate_selene_cabbage")

        for r in grid.indices {
            for c in grid[r].indices {
                if grid[r][c].iceTrailTimer > 0 { grid[r][c].iceTrailTimer = max(0, grid[r][c].iceTrailTimer - dt) }
                if grid[r][c].radiationTimer > 0 {
                    grid[r][c].radiationTimer = max(0, grid[r][c].radiationTimer - dt)
                    // Radiation melts ground enemy zombies in 3x3 (skips flying Balloon zombies)
                    for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized {
                        let isFlying = ZombieAndStageCatalog.zombiesById[zombies[zi].specId]?.traits.contains(.balloonFlying) == true
                        if !isFlying && abs(zombies[zi].row - r) <= 1 && abs(zombies[zi].x - Double(c)) <= 1.5 {
                            applyDamageToZombie(index: zi, amount: 220 * dt, ignoreArmor: true)
                        }
                    }
                }

                // Passive regeneration (Symbiotic / Moon Heal / Obsidian)
                if let mid = grid[r][c].mainPlantId {
                    if activeModifierIds.contains("BUF_SYMBIOTIC_REGEN") {
                        grid[r][c].mainHP = min(grid[r][c].mainMaxHP, grid[r][c].mainHP + grid[r][c].mainMaxHP * 0.03 * dt)
                    }
                    if seleneCount > 0 {
                        grid[r][c].mainHP = min(grid[r][c].mainMaxHP, grid[r][c].mainHP + Double(60 * seleneCount) * dt)
                    }
                    if mid == "ultimate_obsidian_tall_nut" || mid == "ultimate_obsidian_mine_nut" {
                        grid[r][c].mainHP = min(grid[r][c].mainMaxHP, grid[r][c].mainHP + 160 * dt)
                    }
                    if grid[r][c].undyingCooldown > 0 {
                        grid[r][c].undyingCooldown = max(0, grid[r][c].undyingCooldown - dt)
                    }
                    if grid[r][c].undyingTimer > 0 {
                        grid[r][c].undyingTimer -= dt
                        if grid[r][c].undyingTimer <= 0 && grid[r][c].mainHP <= 1.5 {
                            grid[r][c].mainPlantId = nil
                            grid[r][c].mainHP = 0
                            clearInvalidGlovePickIfNeeded(row: r, col: c)
                            continue
                        }
                    }
                }

                // Shell autonomous drone attacks (Laser Pumpkin / Ultimate Mecha Pumpkin)
                if let sid = grid[r][c].shellId, let sSpec = PlantCatalog.byId[sid], sSpec.attackPattern != .none {
                    grid[r][c].shellAttackTimer -= dt * hasteMul
                    if grid[r][c].shellAttackTimer <= 0 {
                        if hasEnemyTarget(for: sSpec, row: r, col: c) {
                            grid[r][c].shellAttackTimer = sSpec.attackInterval
                            firePlantAttack(spec: sSpec, row: r, col: c, shotNumber: 1)
                        } else {
                            grid[r][c].shellAttackTimer = 0.25
                        }
                    }
                }

                guard let mid = grid[r][c].mainPlantId, let spec = PlantCatalog.byId[mid] else { continue }

                // Sun / Coin Production
                if spec.sunProduction > 0 && stage.puzzleSubmode == .none {
                    grid[r][c].sunTimer -= dt * (activeModifierIds.contains("CUR_BLITZ_OVERDRIVE") ? 1.8 : 1.0)
                    if grid[r][c].sunTimer <= 0 {
                        grid[r][c].sunTimer = spec.sunInterval
                        if spec.id == "marigold" {
                            spawnCollectible(kind: .silverCoin, x: Double(c) + 0.3, y: Double(r), targetY: Double(r) + 0.2, value: 25)
                        } else {
                            let val = activeModifierIds.contains("BUF_SUN_REACTOR") ? spec.sunProduction * 2 : spec.sunProduction
                            spawnCollectible(kind: .sun, x: Double(c) + 0.3, y: Double(r), targetY: Double(r) + 0.2, value: val)
                        }
                    }
                }

                // Special periodic abilities (Magnetar Meteor, Emerald Starfall, Magnet-shroom armor strip, Spikesidian blade wave)
                grid[r][c].specialTimer -= dt
                if grid[r][c].specialTimer <= 0 {
                    if spec.id == "ultimate_magnetar" {
                        grid[r][c].specialTimer = activeModifierIds.contains("ULT_MAGNETAR_METEOR") ? 4.5 : 10.0
                        if let targetZ = zombies.first(where: { !$0.isHypnotized }) {
                            dealAreaExplosion(centerRow: targetZ.row, centerCol: Int(targetZ.x), radiusTiles: 2.2, damage: 1800)
                            spawnVisualBurst(kind: .meteorStrike, row: Double(targetZ.row), col: targetZ.x, label: "群星坠落!", duration: 0.95)
                            pendingAudioCues.append(.doomExplosion)
                        }
                    } else if (spec.id == "ultimate_emerald_leaf" || spec.id == "ultimate_ruby_leaf") && activeModifierIds.contains("ULT_EMERALD_STARFALL") {
                        grid[r][c].specialTimer = 6.0
                        if zombies.contains(where: { !$0.isHypnotized }) {
                            for zi in zombies.indices where !zombies[zi].isHypnotized {
                                applyDamageToZombie(index: zi, amount: 800, ignoreArmor: false)
                            }
                            spawnCollectible(kind: .diamond, x: Double(c), y: Double(r), targetY: Double(r) + 0.2, value: 1)
                            spawnVisualBurst(kind: .emeraldStarfall, row: Double(r), col: Double(c), label: "翡翠星落!", duration: 0.9)
                        }
                    } else if spec.id == "magnet_shroom" || spec.id == "magnet_starfruit" || spec.id == "ultimate_magnetar" {
                        grid[r][c].specialTimer = 8.0
                        if let zi = zombies.firstIndex(where: { !$0.isHypnotized && $0.armorHP > 0 && abs($0.row - r) <= 2 && abs($0.x - Double(c)) <= 3.5 }) {
                            let zSpec = ZombieAndStageCatalog.zombiesById[zombies[zi].specId]
                            zombies[zi].armorHP = 0
                            if zSpec?.dropFootballHelmetChance ?? 0 > 0.3 {
                                spawnCollectible(kind: .footballHelmet, x: Double(c) + 0.4, y: Double(r), targetY: Double(r) + 0.3, value: 1)
                            } else {
                                spawnCollectible(kind: .ironBucket, x: Double(c) + 0.4, y: Double(r), targetY: Double(r) + 0.3, value: 1)
                            }
                            pendingAudioCues.append(.shieldHit)
                        }
                    } else if spec.id == "ultimate_spikesidian" && activeModifierIds.contains("ULT_SPIKESIDIAN_WAVE") {
                        grid[r][c].specialTimer = 1.4
                        for dr in -1...1 {
                            let tr = r + dr
                            if tr >= 0 && tr < grid.count {
                                spawnProjectile(kind: .icicleSpear, row: tr, x: Double(c) + 0.4, vx: 6.5, damage: 160, splash: 0, chill: 2.0, burn: 0, pierce: 8)
                            }
                        }
                    } else {
                        grid[r][c].specialTimer = 6.0
                    }
                }

                // Main Attack Pattern
                guard spec.attackPattern != .none else { continue }
                var fireRateScale = hasteMul
                if spec.id == "ultimate_cherry_gatling" && activeModifierIds.contains("ULT_CHERRY_BARRAGE") { fireRateScale *= 1.4 }
                if spec.id == "ultimate_coblivion_cannon" && activeModifierIds.contains("ULT_COBLIVION_SALVO") { fireRateScale *= 2.0 }

                grid[r][c].attackTimer -= dt * fireRateScale
                if grid[r][c].attackTimer <= 0 {
                    if hasEnemyTarget(for: spec, row: r, col: c) {
                        grid[r][c].attackTimer = spec.attackInterval
                        grid[r][c].shotCount += 1
                        firePlantAttack(spec: spec, row: r, col: c, shotNumber: grid[r][c].shotCount)
                    } else {
                        grid[r][c].attackTimer = 0.2
                    }
                }
            }
        }
    }

    private func hasEnemyTarget(for spec: PlantSpec, row: Int, col: Int) -> Bool {
        if spec.attackPattern == .hypnoSummoner { return true }
        for z in zombies where !z.isHypnotized && z.hp > 0 {
            switch spec.attackPattern {
            case .homingFullMap, .starFiveWay, .cobArtillery:
                return true
            case .threeLane:
                if abs(z.row - row) <= 1 && z.x >= Double(col) - 0.2 { return true }
            case .spikeUnderfoot:
                if z.row == row && abs(z.x - Double(col)) <= 0.65 { return true }
            case .chomperMelee:
                if z.row == row && z.x >= Double(col) - 0.3 && z.x <= Double(col) + spec.rangeTiles { return true }
            default:
                if z.row == row && z.x >= Double(col) - 0.1 && z.x <= Double(col) + spec.rangeTiles { return true }
            }
        }
        return false
    }

    private func firePlantAttack(spec: PlantSpec, row: Int, col: Int, shotNumber: Int) {
        let bountyScale = activeModifierIds.contains("CUR_TITAN_BOUNTY") ? 1.65 : 1.0
        let critScale = (activeModifierIds.contains("BUF_CRIT_BARRAGE") && nextRandomInt(bound: 100) < 30) ? 2.2 : 1.0
        let dmg = Double(spec.damage) * bountyScale * critScale
        let pKind = spec.projectile ?? .pea

        switch spec.attackPattern {
        case .none:
            break
        case .singleStraight:
            spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.55, vx: 5.8, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS)
        case .doubleStraight:
            for k in 0..<2 {
                spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.45 + Double(k) * 0.28, vx: 6.0, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS)
            }
        case .quadGatling:
            let count = (spec.id == "ultimate_cherry_gatling" && activeModifierIds.contains("ULT_CHERRY_BARRAGE")) ? 8 : 4
            for k in 0..<count {
                var shotKind = pKind
                var shotDmg = dmg
                var shotSplash = spec.splashRadiusTiles
                if spec.id == "ultimate_doom_gatling" {
                    let nukeMod = activeModifierIds.contains("ULT_DOOM_NUKE4") ? 3 : 4
                    if k == count - 1 && shotNumber % nukeMod == 0 {
                        shotKind = .doomNuke
                        shotDmg = 1800 * bountyScale
                        shotSplash = 2.5
                    }
                }
                spawnProjectile(kind: shotKind, row: row, x: Double(col) + 0.4 + Double(k) * 0.18, vx: 6.4, damage: shotDmg, splash: shotSplash, chill: spec.chillSeconds, burn: spec.burnDPS)
            }
        case .hexaBarrage:
            let infPierce = activeModifierIds.contains("ULT_ICICLE_PIERCE") ? 99 : 3
            for k in 0..<6 {
                spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.4 + Double(k) * 0.14, vx: 7.2, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS, pierce: infPierce)
            }
            if spec.id == "ultimate_solar_gatling" && activeModifierIds.contains("ULT_SOLAR_FLARE") && shotNumber % 6 == 0 {
                dealRowFlame(row: row, damage: 2400)
                spawnCollectible(kind: .sun, x: Double(col) + 0.5, y: Double(row), targetY: Double(row) + 0.2, value: 100)
            }
        case .threeLane:
            for dr in -1...1 {
                let tr = row + dr
                if tr >= 0 && tr < grid.count {
                    spawnProjectile(kind: pKind, row: tr, x: Double(col) + 0.5, vx: 5.8, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS)
                }
            }
        case .fumePierce:
            // Instant piercing fume wave across rangeTiles!
            for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized && zombies[zi].row == row {
                let dist = zombies[zi].x - Double(col)
                if dist >= -0.2 && dist <= spec.rangeTiles {
                    if spec.chillSeconds > 0 { zombies[zi].chillTimer = max(zombies[zi].chillTimer, spec.chillSeconds) }
                    if spec.burnDPS > 0 { zombies[zi].burnTimer = 4.0; zombies[zi].burnDPS = spec.burnDPS }
                    if spec.hypnotizeOnBite && zombies[zi].hp < zombies[zi].maxHP * 0.35 && !ZombieAndStageCatalog.zombiesById[zombies[zi].specId]!.traits.contains(.gargantuarSmash) {
                        zombies[zi].isHypnotized = true
                        pendingAudioCues.append(.hypnosis)
                        if spec.id == "ultimate_oblivion_shroom" {
                            dealAreaExplosion(centerRow: row, centerCol: Int(zombies[zi].x), radiusTiles: 1.0, damage: 450)
                        }
                        continue
                    }
                    applyDamageToZombie(index: zi, amount: dmg, ignoreArmor: true)
                }
            }
            spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.6, vx: 8.5, damage: 0, splash: 0, chill: 0, burn: 0, pierce: 99)
        case .lobbedSingle:
            spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.5, vx: 5.2, yOffset: -0.35, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS)
        case .lobbedSolarVolley:
            for k in 0..<3 {
                spawnProjectile(kind: pKind, row: row, x: Double(col) + 0.4 + Double(k) * 0.25, vx: 5.6, yOffset: -0.4, damage: dmg, splash: spec.splashRadiusTiles, chill: spec.chillSeconds, burn: spec.burnDPS)
            }
        case .homingFullMap:
            if let target = zombies.filter({ !$0.isHypnotized }).min(by: { $0.x < $1.x }) {
                for k in 0..<2 {
                    var proj = ActiveProjectile(
                        id: allocateId(), kind: pKind, row: row, x: Double(col) + 0.4 + Double(k) * 0.2,
                        vx: 6.2, continuousRow: Double(row), damage: dmg,
                        splashRadius: spec.splashRadiusTiles, chillSeconds: spec.chillSeconds, burnDPS: spec.burnDPS,
                        pierceRemaining: 1, targetZombieId: target.id
                    )
                    proj.yOffset = -0.15
                    projectiles.append(proj)
                }
            }
        case .starFiveWay:
            let dirs: [(Double, Double)] = [(6.0, 0), (-5.5, 0), (0.5, -3.8), (0.5, 3.8), (4.8, -2.6), (4.8, 2.6)]
            let pierce = (spec.id == "ultimate_magnetar" && activeModifierIds.contains("ULT_MAGNETAR_METEOR")) ? 99 : 1
            for (vx, vy) in dirs {
                var proj = ActiveProjectile(
                    id: allocateId(), kind: pKind, row: row, x: Double(col) + 0.5,
                    vx: vx, vyLane: vy, continuousRow: Double(row), damage: dmg,
                    splashRadius: spec.splashRadiusTiles, chillSeconds: spec.chillSeconds, burnDPS: spec.burnDPS,
                    pierceRemaining: pierce
                )
                if spec.id == "magnet_starfruit" || spec.id == "ultimate_magnetar",
                   let target = zombies.first(where: { !$0.isHypnotized }) {
                    proj.targetZombieId = target.id
                }
                projectiles.append(proj)
            }
        case .chomperMelee:
            var totalDealt = 0.0
            for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized && zombies[zi].row == row {
                let dist = zombies[zi].x - Double(col)
                if dist >= -0.3 && dist <= spec.rangeTiles {
                    let isBoss = ZombieAndStageCatalog.zombiesById[zombies[zi].specId]?.traits.contains(.gargantuarSmash) ?? false
                    if spec.id == "ultimate_cherrizilla" && activeModifierIds.contains("ULT_CHERRIZILLA_FEAST") && zombies[zi].totalHP < (zombies[zi].maxHP + zombies[zi].maxArmorHP) * 0.5 {
                        totalDealt += zombies[zi].totalHP
                        applyDamageToZombie(index: zi, amount: 999_999, ignoreArmor: true)
                        grid[row][col].mainMaxHP = min(32_000, grid[row][col].mainMaxHP + 600)
                    } else if !isBoss && (spec.id == "chomper" || spec.id == "sun_chomper" || spec.id == "cherry_chomper") {
                        totalDealt += zombies[zi].totalHP
                        applyDamageToZombie(index: zi, amount: 999_999, ignoreArmor: true)
                        if spec.id == "sun_chomper" {
                            spawnCollectible(kind: .sun, x: Double(col) + 0.4, y: Double(row), targetY: Double(row) + 0.2, value: 100)
                        }
                        break
                    } else {
                        totalDealt += dmg
                        applyDamageToZombie(index: zi, amount: dmg, ignoreArmor: false)
                    }
                }
            }
            if spec.id == "cherry_chomper" || spec.id == "ultimate_cherrizilla" {
                dealAreaExplosion(centerRow: row, centerCol: min(8, col + 1), radiusTiles: 1.5, damage: 350, isCherry: true)
                spawnVisualBurst(kind: .cherryExplosion, row: Double(row), col: Double(min(8, col + 1)), label: nil, duration: 0.45)
            }
            if spec.lifestealRatio > 0 && totalDealt > 0 {
                let ratio = (spec.id.contains("cherrizilla") && activeModifierIds.contains("ULT_CHERRIZILLA_FEAST")) ? spec.lifestealRatio * 3.0 : spec.lifestealRatio
                grid[row][col].mainHP = min(grid[row][col].mainMaxHP, grid[row][col].mainHP + totalDealt * ratio)
            }
            pendingAudioCues.append(.chomp)
        case .spikeUnderfoot:
            for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized && zombies[zi].row == row {
                if abs(zombies[zi].x - Double(col)) <= 0.65 {
                    let zs = ZombieAndStageCatalog.zombiesById[zombies[zi].specId]
                    if zs?.traits.contains(.zomboniVehicle) == true || zs?.traits.contains(.catapultVehicle) == true {
                        applyDamageToZombie(index: zi, amount: 999_999, ignoreArmor: true)
                        if !spec.antiCrush {
                            grid[row][col].mainPlantId = nil
                            grid[row][col].mainHP = 0
                            break
                        }
                    } else {
                        var spikeDmg = dmg
                        if spec.id == "ultimate_spikesidian" && activeModifierIds.contains("ULT_SPIKESIDIAN_BLEED") {
                            spikeDmg += (zombies[zi].maxHP + zombies[zi].maxArmorHP) * 0.04
                            if zs?.traits.contains(.gargantuarSmash) == true { spikeDmg *= 3.0 }
                        }
                        if spec.chillSeconds > 0 { zombies[zi].chillTimer = max(zombies[zi].chillTimer, spec.chillSeconds) }
                        applyDamageToZombie(index: zi, amount: spikeDmg, ignoreArmor: spec.id == "ultimate_spikesidian")
                    }
                }
            }
        case .cobArtillery:
            if let target = zombies.filter({ !$0.isHypnotized }).max(by: { $0.totalHP < $1.totalHP }) {
                let shots = (spec.id == "ultimate_coblivion_cannon" && activeModifierIds.contains("ULT_COBLIVION_SALVO")) ? 2 : 1
                for _ in 0..<shots {
                    dealAreaExplosion(centerRow: target.row, centerCol: Int(target.x.rounded()), radiusTiles: spec.splashRadiusTiles, damage: dmg)
                    if spec.chillSeconds > 0 {
                        freezeAllZombies(chillOnly: false, duration: 4.0)
                    }
                    if spec.id == "ultimate_coblivion_cannon" {
                        let tc = max(0, min(grid[0].count - 1, Int(target.x.rounded())))
                        grid[target.row][tc].radiationTimer = activeModifierIds.contains("ULT_COBLIVION_FALLOUT") ? 12.0 : 7.0
                    }
                    spawnVisualBurst(kind: .doomExplosion, row: Double(target.row), col: target.x, label: spec.id == "ultimate_coblivion_cannon" ? "湮灭冰核!" : "轰击!", duration: 0.95)
                }
                pendingAudioCues.append(.cobLaunch)
            }
        case .hypnoSummoner:
            let zType = (nextRandomInt(bound: 2) == 0) ? "buckethead_zombie" : "football_zombie"
            spawnZombie(specId: zType, row: row, x: Double(col) + 0.5, hypnotized: true)
            pendingAudioCues.append(.hypnosis)
        }
    }

    private func spawnProjectile(
        kind: ProjectileKind, row: Int, x: Double, vx: Double, yOffset: Double = 0,
        damage: Double, splash: Double, chill: Double, burn: Double, pierce: Int = 1, fromZombie: Bool = false
    ) {
        projectiles.append(ActiveProjectile(
            id: allocateId(), kind: kind, row: row, x: x, yOffset: yOffset, vx: vx,
            continuousRow: Double(row), damage: damage, splashRadius: splash,
            chillSeconds: chill, burnDPS: burn, fromZombie: fromZombie, pierceRemaining: pierce
        ))
    }

    private func updateProjectiles(_ dt: Double) {
        var spawnedExtras: [ActiveProjectile] = []

        for i in projectiles.indices.reversed() {
            projectiles[i].age += dt

            // Homing steering
            if let tid = projectiles[i].targetZombieId,
               let target = zombies.first(where: { $0.id == tid && !$0.isHypnotized && $0.hp > 0 }) {
                let dx = target.x - projectiles[i].x
                let dy = Double(target.row) - projectiles[i].continuousRow
                let dist = max(0.05, hypot(dx, dy))
                let spd = 6.8
                projectiles[i].vx = (dx / dist) * spd
                projectiles[i].vyLane = (dy / dist) * spd
            }

            projectiles[i].x += projectiles[i].vx * dt
            projectiles[i].continuousRow += projectiles[i].vyLane * dt
            projectiles[i].row = max(0, min(grid.count - 1, Int(projectiles[i].continuousRow.rounded())))

            if projectiles[i].x < -0.6 || projectiles[i].x > 9.8 || projectiles[i].continuousRow < -0.6 || projectiles[i].continuousRow > Double(grid.count) - 0.3 || projectiles[i].age > 4.5 {
                projectiles.remove(at: i)
                continue
            }

            // Enemy Zombie Projectile hitting Player Plants!
            if projectiles[i].fromZombie {
                let c = Int(projectiles[i].x)
                let r = projectiles[i].row
                if c >= 0 && c < grid[0].count {
                    let mid = grid[r][c].mainPlantId
                    // Short plants immune to straight zombie bullets!
                    let isShort = (mid == "puff_shroom" || mid == "gatling_puff" || mid == "icicle_puff" || mid == "ultimate_icicle_gatling" || mid == "ultimate_solar_gatling" || mid == "potato_nut" || mid == "ultimate_obsidian_mine_nut" || PlantCatalog.byId[mid ?? ""]?.placement == .groundSpike)
                    if !isShort && (mid != nil || grid[r][c].shellId != nil) {
                        if projectiles[i].kind == .cherryBullet && (mid == "cherry_nut" || mid == "super_cherry_shooter" || mid == "ultimate_cherry_gatling" || mid == "ultimate_cherrizilla" || mid == "ultimate_garzilla") {
                            // Cherry-nut & Cherrizilla absorb enemy cherry bullets to HEAL main & shell!
                            grid[r][c].mainHP = min(grid[r][c].mainMaxHP, grid[r][c].mainHP + 200)
                            if grid[r][c].shellId != nil {
                                grid[r][c].shellHP = min(grid[r][c].shellMaxHP, grid[r][c].shellHP + 120)
                            }
                        } else {
                            damagePlantCell(row: r, col: c, amount: projectiles[i].damage, isCrush: false)
                        }
                        projectiles.remove(at: i)
                    }
                }
                continue
            }

            // Rooftop slope check for non-lobbed straight projectiles fired from col < 4 past col 5 (unless bounced/arced over crest by Emerald/Ruby Umbrella Leaf!)
            if stage.scene == .roofSlope5x9 && projectiles[i].passedUmbrellaCols.isEmpty && projectiles[i].yOffset >= -0.05 && projectiles[i].vyLane == 0 && projectiles[i].x > 5.2 && projectiles[i].age > 0.35 {
                projectiles.remove(at: i)
                continue
            }

            // Torchwood & Umbrella Leaf Mid-Flight Amplification!
            let colIdx = Int(projectiles[i].x)
            let rowIdx = projectiles[i].row
            if colIdx >= 0 && colIdx < grid[0].count {
                if !projectiles[i].passedTorchCols.contains(colIdx), let mid = grid[rowIdx][colIdx].mainPlantId {
                    if mid == "torchwood" || mid == "blazing_torchwood" || mid == "cherry_torchwood" || mid == "squash_torchwood" {
                        projectiles[i].passedTorchCols.insert(colIdx)
                        if projectiles[i].kind == .pea || projectiles[i].kind == .snowPea || projectiles[i].kind == .cherryBullet || projectiles[i].kind == .ironBall {
                            if mid == "blazing_torchwood" {
                                projectiles[i].kind = .bluePlasmaPea
                                projectiles[i].damage *= 3.0
                                projectiles[i].burnDPS = 60
                            } else if mid == "cherry_torchwood" {
                                projectiles[i].kind = .cherryBombOrb
                                projectiles[i].damage *= 2.2
                                projectiles[i].splashRadius = max(1.1, projectiles[i].splashRadius)
                            } else {
                                projectiles[i].kind = .firePea
                                projectiles[i].damage *= 2.0
                                projectiles[i].burnDPS = 35
                            }
                            projectiles[i].chillSeconds = 0
                            if mid == "squash_torchwood" {
                                grid[rowIdx][colIdx].shotCount += 1
                                if grid[rowIdx][colIdx].shotCount % 8 == 0 {
                                    dealAreaExplosion(centerRow: rowIdx, centerCol: min(8, colIdx + 2), radiusTiles: 1.0, damage: 1200)
                                    spawnVisualBurst(kind: .cherryExplosion, row: Double(rowIdx), col: Double(min(8, colIdx + 2)), label: "烈焰窝瓜!", duration: 0.55)
                                }
                            }
                        }
                    }
                }

                if !projectiles[i].passedUmbrellaCols.contains(colIdx),
                   let mid = grid[rowIdx][colIdx].mainPlantId,
                   let mSpec = PlantCatalog.byId[mid], mSpec.prismBounceBonus > 0 {
                    projectiles[i].passedUmbrellaCols.insert(colIdx)
                    let mult = activeModifierIds.contains("ULT_EMERALD_PRISM") ? 3.0 : (1.0 + mSpec.prismBounceBonus)
                    projectiles[i].damage *= mult
                    if (mid == "ultimate_emerald_leaf" || mid == "ultimate_ruby_leaf"),
                       let extraTarget = zombies.first(where: { !$0.isHypnotized }) {
                        spawnedExtras.append(ActiveProjectile(
                            id: allocateId(), kind: .plasmaStar, row: rowIdx, x: projectiles[i].x,
                            vx: 6.5, continuousRow: Double(rowIdx), damage: projectiles[i].damage * 0.5,
                            splashRadius: 0.5, chillSeconds: 0, burnDPS: 0, targetZombieId: extraTarget.id
                        ))
                    }
                }
            }

            if projectiles[i].damage <= 0 { continue }

            // Check collision with enemy zombies (deduplicating pierced zombies via hitZombieIds!)
            if let hitIdx = zombies.firstIndex(where: { z in
                !z.isHypnotized && z.hp > 0 && !projectiles[i].hitZombieIds.contains(z.id) && z.row == projectiles[i].row && abs(z.x - projectiles[i].x) <= 0.46
            }) {
                let hitZombieId = zombies[hitIdx].id
                projectiles[i].hitZombieIds.insert(hitZombieId)
                let p = projectiles[i]
                var hitDmg = p.damage
                if (p.kind == .icicleSpear || p.kind == .solarLance || p.kind == .snowPea) && (zombies[hitIdx].freezeTimer > 0 || zombies[hitIdx].chillTimer > 0) {
                    hitDmg *= activeModifierIds.contains("ULT_ICICLE_PIERCE") ? 12.0 : 4.0
                } else if p.burnDPS > 0 && (zombies[hitIdx].freezeTimer > 0 || zombies[hitIdx].chillTimer > 0) {
                    // Ice-Fire Melt Reaction Bonus (+35% damage instead of zero-benefit thaw)
                    hitDmg *= 1.35
                }
                if p.kind == .solarLance {
                    spawnCollectible(kind: .sun, x: zombies[hitIdx].x, y: Double(zombies[hitIdx].row), targetY: Double(zombies[hitIdx].row) + 0.2, value: 15)
                }

                if p.splashRadius > 0.1 {
                    dealAreaExplosion(
                        centerRow: p.row,
                        centerCol: Int(p.x.rounded()),
                        radiusTiles: p.splashRadius,
                        damage: hitDmg,
                        isCherry: p.kind == .cherryBombOrb || p.kind == .cherryBullet
                    )
                    if p.kind == .cherryBombOrb || p.kind == .doomNuke {
                        spawnVisualBurst(kind: p.kind == .doomNuke ? .doomExplosion : .cherryExplosion, row: Double(p.row), col: p.x, label: nil, duration: 0.5)
                    }
                } else {
                    if p.chillSeconds > 0 { zombies[hitIdx].chillTimer = max(zombies[hitIdx].chillTimer, p.chillSeconds) }
                    if p.burnDPS > 0 { zombies[hitIdx].burnTimer = 4.0; zombies[hitIdx].burnDPS = p.burnDPS }
                    if p.kind == .kelpThorn && zombies[hitIdx].x >= 1.0 && stage.scene.isWaterRow(zombies[hitIdx].row) && zombies[hitIdx].totalHP < 650 {
                        hitDmg = 999_999
                    }
                    let ignoreArmor = (p.kind == .fumePurple || p.kind == .icicleSpear || p.kind == .solarLance)
                    applyDamageToZombie(index: hitIdx, amount: hitDmg, ignoreArmor: ignoreArmor)
                }
                pendingAudioCues.append(.splat)

                projectiles[i].pierceRemaining -= 1
                if projectiles[i].pierceRemaining <= 0 {
                    projectiles.remove(at: i)
                }
            }
        }

        if !spawnedExtras.isEmpty {
            projectiles.append(contentsOf: spawnedExtras)
        }
    }

    private func updateZombies(_ dt: Double) {
        let blitzSpeed = activeModifierIds.contains("CUR_BLITZ_OVERDRIVE") ? 1.25 : 1.0

        for i in zombies.indices.reversed() {
            guard i < zombies.count else { continue }
            zombies[i].animPhase += dt * 1.8

            // Burn DoT
            if zombies[i].burnTimer > 0 {
                zombies[i].burnTimer -= dt
                applyDamageToZombie(index: i, amount: zombies[i].burnDPS * dt, ignoreArmor: true)
                if i >= zombies.count { continue }
            }

            if zombies[i].freezeTimer > 0 {
                zombies[i].freezeTimer = max(0, zombies[i].freezeTimer - dt)
                continue
            }
            if zombies[i].chillTimer > 0 {
                zombies[i].chillTimer = max(0, zombies[i].chillTimer - dt)
            }

            guard let zSpec = ZombieAndStageCatalog.zombiesById[zombies[i].specId] else { continue }

            // Hypnotized Allied Zombie Logic (walks RIGHT and fights enemy zombies!)
            if zombies[i].isHypnotized {
                let hypnoId = zombies[i].id
                if let enemyIdx = zombies.firstIndex(where: { !$0.isHypnotized && $0.row == zombies[i].row && abs($0.x - zombies[i].x) <= 0.5 }) {
                    zombies[i].hp -= 90 * dt
                    applyDamageToZombie(index: enemyIdx, amount: 180 * dt, ignoreArmor: false)
                    if let curIdx = zombies.firstIndex(where: { $0.id == hypnoId }), zombies[curIdx].hp <= 0 {
                        zombies.remove(at: curIdx)
                    }
                } else {
                    zombies[i].x += 0.35 * dt
                    if zombies[i].x > 9.5 { zombies.remove(at: i) }
                }
                continue
            }

            // Fusion Zombie Ranged Shooting (Pea Zombie, Cherry-Shooter Zombie, Gatling Newspaper Zombie)
            if zSpec.traits.contains(.peaShooterHead) || zSpec.traits.contains(.cherryShooterHead) || zSpec.traits.contains(.gatlingRageHead) {
                zombies[i].rangedShootTimer -= dt
                if zombies[i].rangedShootTimer <= 0 && zombies[i].x < 8.6 {
                    let enraged = zSpec.traits.contains(.gatlingRageHead) && zombies[i].armorHP <= 0
                    zombies[i].rangedShootTimer = enraged ? 0.55 : 1.65
                    let isCherry = zSpec.traits.contains(.cherryShooterHead) || zSpec.traits.contains(.gatlingRageHead)
                    spawnProjectile(
                        kind: isCherry ? .cherryBullet : .pea,
                        row: zombies[i].row, x: zombies[i].x - 0.3, vx: -4.8,
                        damage: isCherry ? 60 : 20, splash: 0, chill: 0, burn: 0, fromZombie: true
                    )
                }
            }

            // Gargantuar Imp Throw at <50% HP
            if zSpec.traits.contains(.gargantuarSmash) && !zombies[i].hasThrownImp && zombies[i].hp < zombies[i].maxHP * 0.5 && zombies[i].x > 3.2 {
                zombies[i].hasThrownImp = true
                spawnZombie(specId: "imp", row: zombies[i].row, x: 2.2)
            }

            // Check Plant Interaction at current tile
            let r = zombies[i].row
            let c = Int(zombies[i].x)
            var isBlockedByPlant = false

            if c >= 0 && c < grid[0].count {
                let cell = grid[r][c]
                let mid = cell.mainPlantId
                let mSpec = mid.flatMap { PlantCatalog.byId[$0] }
                let isGroundSpikeOnly = (mSpec?.placement == .groundSpike && cell.shellId == nil)
                let isFlyingBalloon = zSpec.traits.contains(.balloonFlying)

                if isFlyingBalloon && mSpec?.blocksVaultAndAir == true {
                    // Obsidian Tall-nut / Tall-nut / Cactus / Cattail blocks Balloon!
                    isBlockedByPlant = true
                } else if !isFlyingBalloon && (!cell.isEmptyOfPlants && !isGroundSpikeOnly) {
                    // Pole Vaulter / Dolphin / Pogo Jump check
                    if zSpec.traits.contains(.pogoJump) && zombies[i].armorHP > 0 {
                        if mSpec?.blocksVaultAndAir == true {
                            zombies[i].armorHP = 0
                            isBlockedByPlant = true
                        } else {
                            zombies[i].x -= 0.95
                            continue
                        }
                    } else if (zSpec.traits.contains(.poleVault) || zSpec.traits.contains(.dolphinJump)) && !zombies[i].hasVaulted {
                        zombies[i].hasVaulted = true
                        if mSpec?.blocksVaultAndAir == true {
                            isBlockedByPlant = true
                        } else {
                            zombies[i].x -= 1.05
                        }
                    } else if zSpec.traits.contains(.zomboniVehicle) {
                        grid[r][c].iceTrailTimer = 18.0
                        if trainer.invinciblePlants || mSpec?.antiCrush == true || (cell.shellId.flatMap({ PlantCatalog.byId[$0]?.antiCrush }) == true) {
                            zombies[i].x += 0.35
                            damagePlantCell(row: r, col: c, amount: 200, isCrush: true)
                            applyDamageToZombie(index: i, amount: 650, ignoreArmor: true)
                            continue
                        } else {
                            damagePlantCell(row: r, col: c, amount: 99_999, isCrush: true)
                        }
                    } else {
                        isBlockedByPlant = true
                    }
                }

                if isBlockedByPlant {
                    // Hypnotize on bite check (Hypno-shroom / Hypno-nut)
                    if mSpec?.hypnotizeOnBite == true && !zSpec.traits.contains(.gargantuarSmash) {
                        if mid == "hypno_shroom" {
                            grid[r][c].mainPlantId = nil
                            grid[r][c].mainHP = 0
                            zombies[i].isHypnotized = true
                            pendingAudioCues.append(.hypnosis)
                            continue
                        } else if nextRandomInt(bound: 100) < 18 {
                            zombies[i].isHypnotized = true
                            pendingAudioCues.append(.hypnosis)
                            continue
                        }
                    }

                    // Garlic lane diversion!
                    if mid == "garlic" || mid == "ultimate_garzilla" {
                        let newRow = r == 0 ? 1 : (r == grid.count - 1 ? r - 1 : (nextRandomInt(bound: 2) == 0 ? r - 1 : r + 1))
                        if !stage.scene.isWaterRow(newRow) {
                            zombies[i].row = newRow
                        }
                    }

                    let isSmash = zSpec.traits.contains(.gargantuarSmash)
                    let biteAmount = isSmash ? zSpec.biteDPS * dt * 2.5 : zSpec.biteDPS * dt
                    let reflected = damagePlantCell(row: r, col: c, amount: biteAmount, isCrush: isSmash)
                    if reflected > 0 && i < zombies.count {
                        applyDamageToZombie(index: i, amount: reflected * dt * 2.2, ignoreArmor: false)
                    }
                }
            }

            if !isBlockedByPlant && i < zombies.count {
                var spd = zSpec.speedTilesPerSec * blitzSpeed
                if zSpec.traits.contains(.newspaperRage) && zombies[i].armorHP <= 0 { spd *= 2.1 }
                if zombies[i].chillTimer > 0 { spd *= 0.5 }
                zombies[i].x -= spd * dt

                // Lawn Mower / Brain / House Check!
                if zombies[i].x <= 0.15 {
                    if stage.puzzleSubmode == .iZombieAttack {
                        if brainsAvailable[r] {
                            brainsAvailable[r] = false
                            sun += 75
                            pendingAudioCues.append(.chomp)
                        }
                        zombies.remove(at: i)
                    } else if lawnMowersAvailable[r] {
                        lawnMowersAvailable[r] = false
                        // Lawn mower wipes entire row!
                        for k in zombies.indices.reversed() where !zombies[k].isHypnotized && zombies[k].row == r {
                            zombies.remove(at: k)
                            totalZombiesDefeated += 1
                        }
                        spawnVisualBurst(kind: .jalapenoRowFlame, row: Double(r), col: 4.0, label: "小推车出击!", duration: 0.8)
                        pendingAudioCues.append(.cobLaunch)
                        break
                    } else if zombies[i].x <= -0.35 {
                        outcome = .defeat
                        pendingAudioCues.append(.lose)
                        return
                    }
                }
            }
        }
    }

    @discardableResult
    private func damagePlantCell(row: Int, col: Int, amount: Double, isCrush: Bool, allowGuardRedirect: Bool = true) -> Double {
        if trainer.invinciblePlants { return 200 }

        // Check if adjacent Obsidian Tall-nut has ULT_OBSIDIAN_GUARD to intercept 100% of damage (single-hop to prevent recursion)!
        if allowGuardRedirect && activeModifierIds.contains("ULT_OBSIDIAN_GUARD") && grid[row][col].mainPlantId != "ultimate_obsidian_tall_nut" {
            for dc in [-1, 1] {
                let nc = col + dc
                if nc >= 0 && nc < grid[0].count && grid[row][nc].mainPlantId == "ultimate_obsidian_tall_nut" {
                    return damagePlantCell(row: row, col: nc, amount: amount, isCrush: isCrush, allowGuardRedirect: false)
                }
            }
        }

        // Shell absorbs first
        if let sid = grid[row][col].shellId, let sSpec = PlantCatalog.byId[sid] {
            var eff = amount
            if let cap = sSpec.damageCap { eff = min(eff, Double(cap)) }
            grid[row][col].shellHP -= eff
            if grid[row][col].shellHP <= 0 {
                grid[row][col].shellId = nil
                grid[row][col].shellHP = 0
                clearInvalidGlovePickIfNeeded(row: row, col: col)
            }
            return Double(sSpec.thornsDamage)
        }

        guard let mid = grid[row][col].mainPlantId, let mSpec = PlantCatalog.byId[mid] else {
            if grid[row][col].carrierId != nil {
                grid[row][col].carrierHP -= amount
                if grid[row][col].carrierHP <= 0 { grid[row][col].carrierId = nil }
            }
            return 0
        }

        var eff = amount
        if mid == "ultimate_obsidian_tall_nut" || mid == "ultimate_obsidian_mine_nut" {
            let cap = activeModifierIds.contains("ULT_OBSIDIAN_IMMORTAL") ? 150.0 : 500.0
            eff = min(eff, cap)
            // Share damage evenly across living ally Obsidian nuts (>1 HP) without 1-HP immortality or damage evaporation!
            var allies: [(Int, Int)] = []
            for rr in grid.indices {
                for cc in grid[rr].indices where !(rr == row && cc == col) {
                    let p = grid[rr][cc].mainPlantId
                    if (p == "ultimate_obsidian_tall_nut" || p == "ultimate_obsidian_mine_nut") && grid[rr][cc].mainHP > 1.0 {
                        allies.append((rr, cc))
                    }
                }
            }
            let idealShare = eff / Double(allies.count + 1)
            var absorbedByAllies = 0.0
            for (rr, cc) in allies {
                let canGive = max(0.0, grid[rr][cc].mainHP - 1.0)
                let give = min(idealShare, canGive)
                grid[rr][cc].mainHP -= give
                absorbedByAllies += give
            }
            grid[row][col].mainHP -= (eff - absorbedByAllies)
        } else {
            if let cap = mSpec.damageCap { eff = min(eff, Double(cap)) }
            grid[row][col].mainHP -= eff
        }

        grid[row][col].damageAccumulated += eff

        // Sun-nut drops sun when bitten; Potato-nut / Obsidian Mine-nut explodes every 800 damage!
        if mid == "sun_nut" && grid[row][col].damageAccumulated >= 600 {
            grid[row][col].damageAccumulated = 0
            spawnCollectible(kind: .sun, x: Double(col) + 0.2, y: Double(row), targetY: Double(row) + 0.25, value: 25)
        } else if (mid == "potato_nut" || mid == "ultimate_obsidian_mine_nut") && grid[row][col].damageAccumulated >= 800 {
            grid[row][col].damageAccumulated = 0
            dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 1.0, damage: 500)
            spawnVisualBurst(kind: .cherryExplosion, row: Double(row), col: Double(col), label: "内爆!", duration: 0.45)
        }

        if grid[row][col].mainHP <= 0 {
            // Cherrizilla 1-HP Undying Berserk (with 35s internal cooldown to prevent infinite re-entry)!
            if mSpec.undyingSeconds > 0 && grid[row][col].undyingTimer <= 0 && grid[row][col].undyingCooldown <= 0 {
                grid[row][col].mainHP = 1.0
                let dur = activeModifierIds.contains("ULT_CHERRIZILLA_BLAST") ? 10.0 : mSpec.undyingSeconds
                grid[row][col].undyingTimer = dur
                grid[row][col].undyingCooldown = dur + 30.0
                return Double(mSpec.thornsDamage)
            }
            if grid[row][col].undyingTimer > 0 {
                grid[row][col].mainHP = 1.0
                return Double(mSpec.thornsDamage)
            }

            // In I, Zombie mode, eating Sunflowers rewards 200 Sun!
            if stage.puzzleSubmode == .iZombieAttack && (mSpec.sunProduction > 0 || mid.contains("sun")) {
                sun += 200
                spawnVisualBurst(kind: .solarBurst, row: Double(row), col: Double(col), label: "+200☀️", duration: 0.65)
            } else if mid == "sun_nut" {
                spawnCollectible(kind: .sun, x: Double(col), y: Double(row), targetY: Double(row) + 0.2, value: 75)
            }

            if mSpec.deathExplosionDamage > 0 && stage.puzzleSubmode != .iZombieAttack {
                dealAreaExplosion(centerRow: row, centerCol: col, radiusTiles: 1.5, damage: Double(mSpec.deathExplosionDamage), isCherry: mid == "cherry_nut")
                spawnVisualBurst(kind: .cherryExplosion, row: Double(row), col: Double(col), label: "BOOM!", duration: 0.6)
            }

            grid[row][col].mainPlantId = nil
            grid[row][col].mainHP = 0
            clearInvalidGlovePickIfNeeded(row: row, col: col)
        }

        let mult = (mid == "ultimate_obsidian_tall_nut" && activeModifierIds.contains("ULT_OBSIDIAN_GUARD")) ? 2.0 : 1.0
        return Double(mSpec.thornsDamage) * mult
    }

    private func dealAreaExplosion(centerRow: Int, centerCol: Int, radiusTiles: Double, damage: Double, isCherry: Bool = false, spawnSunPerHit: Int = 0) {
        for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized {
            let dr = Double(zombies[zi].row - centerRow)
            let dc = zombies[zi].x - Double(centerCol)
            if hypot(dr, dc) <= radiusTiles + 0.45 {
                if spawnSunPerHit > 0 {
                    spawnCollectible(kind: .sun, x: zombies[zi].x, y: Double(zombies[zi].row), targetY: Double(zombies[zi].row) + 0.2, value: spawnSunPerHit)
                }
                applyDamageToZombie(index: zi, amount: damage, ignoreArmor: true)
            }
        }
        // Cherry explosions heal friendly Cherry-Nut & Cherrizilla (and all nearby plants with ULT_CHERRY_CLUSTER)!
        if isCherry {
            let r0 = max(0, centerRow - 1)
            let r1 = min(grid.count - 1, centerRow + 1)
            let c0 = max(0, centerCol - 1)
            let c1 = min(grid[0].count - 1, centerCol + 1)
            if r0 <= r1 && c0 <= c1 {
                for rr in r0...r1 {
                    for cc in c0...c1 {
                        let p = grid[rr][cc].mainPlantId
                        if p == "cherry_nut" || p == "ultimate_cherrizilla" || activeModifierIds.contains("ULT_CHERRY_CLUSTER") {
                            grid[rr][cc].mainHP = min(grid[rr][cc].mainMaxHP, grid[rr][cc].mainHP + 650)
                        }
                    }
                }
            }
        }
    }

    private func dealRowFlame(row: Int, damage: Double) {
        guard row >= 0, row < grid.count else { return }
        for c in grid[row].indices { grid[row][c].iceTrailTimer = 0 }
        for zi in zombies.indices.reversed() where !zombies[zi].isHypnotized && zombies[zi].row == row {
            applyDamageToZombie(index: zi, amount: damage, ignoreArmor: true)
        }
    }

    private func freezeAllZombies(chillOnly: Bool, duration: Double) {
        for zi in zombies.indices where !zombies[zi].isHypnotized {
            if !chillOnly { zombies[zi].freezeTimer = max(zombies[zi].freezeTimer, duration) }
            zombies[zi].chillTimer = max(zombies[zi].chillTimer, duration + 4.0)
        }
    }

    private func applyDamageToZombie(index: Int, amount: Double, ignoreArmor: Bool) {
        guard index >= 0, index < zombies.count else { return }
        let eff = trainer.oneHitKill ? 999_999.0 : amount
        let zSpec = ZombieAndStageCatalog.zombiesById[zombies[index].specId]
        var dmg = eff
        if zSpec?.traits.contains(.obsidianArmor) == true && !trainer.oneHitKill {
            dmg = min(dmg, 1200)
        }

        if !ignoreArmor && zombies[index].armorHP > 0 {
            if dmg <= zombies[index].armorHP {
                zombies[index].armorHP -= dmg
                dmg = 0
            } else {
                dmg -= zombies[index].armorHP
                zombies[index].armorHP = 0
            }
        }
        zombies[index].hp -= dmg

        if zombies[index].hp <= 0 {
            let dead = zombies.remove(at: index)
            totalZombiesDefeated += 1
            if let zs = zSpec, stage.puzzleSubmode != .iZombieAttack {
                let roll = Double(nextRandomInt(bound: 100)) / 100.0
                if roll < zs.dropIronBucketChance {
                    spawnCollectible(kind: .ironBucket, x: dead.x, y: Double(dead.row), targetY: Double(dead.row) + 0.25, value: 1)
                } else if roll < zs.dropIronBucketChance + zs.dropFootballHelmetChance {
                    spawnCollectible(kind: .footballHelmet, x: dead.x, y: Double(dead.row), targetY: Double(dead.row) + 0.25, value: 1)
                } else if nextRandomInt(bound: 100) < 22 {
                    spawnCollectible(kind: nextRandomInt(bound: 5) == 0 ? .goldCoin : .silverCoin, x: dead.x, y: Double(dead.row), targetY: Double(dead.row) + 0.25, value: 10)
                }
            }
        }
    }

    private func spawnCollectible(kind: CollectibleKind, x: Double, y: Double, targetY: Double, value: Int) {
        collectibles.append(ActiveCollectible(
            id: allocateId(), kind: kind,
            x: max(0.3, min(8.5, x)), y: y, targetY: targetY, value: value
        ))
    }

    private func spawnVisualBurst(kind: VisualBurstKind, row: Double, col: Double, label: String?, duration: Double) {
        visualBursts.append(ActiveVisualBurst(id: allocateId(), kind: kind, row: row, col: col, label: label, duration: duration))
    }

    private func updateCollectiblesAndBursts(_ dt: Double) {
        for i in visualBursts.indices.reversed() {
            visualBursts[i].age += dt
            if visualBursts[i].age >= visualBursts[i].duration {
                visualBursts.remove(at: i)
            }
        }
        for i in collectibles.indices.reversed() {
            collectibles[i].age += dt
            if trainer.autoCollect {
                collectibles[i].isAutoCollecting = true
            }
            if collectibles[i].isAutoCollecting {
                let dx = 0.2 - collectibles[i].x
                let dy = -0.3 - collectibles[i].y
                let dist = hypot(dx, dy)
                if dist < 0.45 {
                    redeemCollectible(collectibles.remove(at: i))
                    continue
                } else {
                    collectibles[i].x += (dx / dist) * 14.0 * dt
                    collectibles[i].y += (dy / dist) * 14.0 * dt
                }
            } else {
                if collectibles[i].y < collectibles[i].targetY {
                    collectibles[i].y = min(collectibles[i].targetY, collectibles[i].y + 1.4 * dt)
                }
                if collectibles[i].age > 14.0 {
                    collectibles.remove(at: i)
                }
            }
        }
    }

    @discardableResult
    public func collectNearbyItems(row: Double, col: Double, radius: Double = 0.95) -> Int {
        var count = 0
        for i in collectibles.indices where !collectibles[i].isAutoCollecting {
            if hypot(collectibles[i].x - col, collectibles[i].y - row) <= radius {
                redeemCollectible(collectibles[i])
                count += 1
            }
        }
        if count > 0 {
            collectibles.removeAll { c in
                !c.isAutoCollecting && hypot(c.x - col, c.y - row) <= radius
            }
        }
        return count
    }

    private func redeemCollectible(_ item: ActiveCollectible) {
        switch item.kind {
        case .sun:
            sun += item.value
            pendingAudioCues.append(.collectSun)
        case .silverCoin:
            coins += 25
            pendingAudioCues.append(.collectCoin)
        case .goldCoin:
            coins += 100
            pendingAudioCues.append(.collectCoin)
        case .diamond:
            diamonds += max(1, item.value)
            coins += 1000
            pendingAudioCues.append(.collectCoin)
        case .ironBucket:
            if stage.puzzleSubmode != .iZombieAttack {
                if let idx = deckIds.firstIndex(of: "iron_bucket") {
                    cardCooldowns[idx] = 0
                } else if deckIds.count < 14 {
                    deckIds.append("iron_bucket")
                    cardCooldowns.append(0)
                }
            }
            sun += 50
            pendingAudioCues.append(.shieldHit)
        case .footballHelmet:
            if stage.puzzleSubmode != .iZombieAttack {
                if let idx = deckIds.firstIndex(of: "football_helmet") {
                    cardCooldowns[idx] = 0
                } else if deckIds.count < 14 {
                    deckIds.append("football_helmet")
                    cardCooldowns.append(0)
                }
            }
            sun += 75
            pendingAudioCues.append(.shieldHit)
        }
    }

    private func evaluateBattleOutcome() {
        if stage.puzzleSubmode == .iZombieAttack {
            let minZombieCost = deckIds.compactMap { ZombieAndStageCatalog.zombiesById[$0]?.sunCostIZombie }.min() ?? 50
            let pendingSun = collectibles.filter { $0.kind == .sun }.reduce(0) { $0 + $1.value }
            let activePlayerZombies = zombies.filter { !$0.isHypnotized }
            if !brainsAvailable.contains(true) {
                outcome = .victory
                pendingAudioCues.append(.win)
                onStageCompleted?(stage, flagsCompleted)
            } else if activePlayerZombies.isEmpty && (sun + pendingSun) < minZombieCost && !trainer.infiniteSun {
                outcome = .defeat
                pendingAudioCues.append(.lose)
            }
            return
        }

        if !stage.endless && currentWave >= stage.totalWaves && zombies.filter({ !$0.isHypnotized }).isEmpty {
            outcome = .victory
            pendingAudioCues.append(.win)
            onStageCompleted?(stage, flagsCompleted)
        }
    }

    public func countPlants(id: String) -> Int {
        var c = 0
        for row in grid {
            for cell in row where cell.mainPlantId == id || cell.shellId == id {
                c += 1
            }
        }
        return c
    }

    public func clearAllEnemyZombies() {
        for i in zombies.indices.reversed() where !zombies[i].isHypnotized {
            zombies.remove(at: i)
            totalZombiesDefeated += 1
        }
    }

    public func triggerImmediateWave() {
        waveSpawnTimer = 0.01
    }

    /// Zero-restart Trainer supply drop: grants +150 sun and unlocks/refreshes Iron Bucket & Football Helmet catalysts in-place without resetting the battle!
    public func spawnCatalystSupplyDrop() {
        sun += 150
        guard stage.puzzleSubmode != .iZombieAttack else { return }
        for catId in ["iron_bucket", "football_helmet"] {
            if let idx = deckIds.firstIndex(of: catId) {
                cardCooldowns[idx] = 0
            } else if deckIds.count < 14 {
                deckIds.append(catId)
                cardCooldowns.append(0)
            }
        }
        collectibles.append(ActiveCollectible(id: allocateId(), kind: .ironBucket, x: 2.2, y: 0.4, targetY: 1.2, value: 1))
        collectibles.append(ActiveCollectible(id: allocateId(), kind: .footballHelmet, x: 3.2, y: 0.4, targetY: 1.2, value: 1))
    }

    public func replaceDeck(_ newDeck: [String], cooldowns: [Double]) {
        self.deckIds = newDeck
        self.cardCooldowns = cooldowns
    }

    private func clearInvalidGlovePickIfNeeded(row: Int, col: Int) {
        if let src = glovePickedSource, src.row == row && src.col == col {
            if grid[row][col].mainPlantId == nil && grid[row][col].shellId == nil {
                glovePickedSource = nil
            }
        }
    }

    public func _setCellForTest(row: Int, col: Int, cell: LawnCellState) {
        guard row >= 0, row < grid.count, col >= 0, col < grid[0].count else { return }
        grid[row][col] = cell
    }

    private func allocateId() -> Int {
        defer { nextEntityId += 1 }
        return nextEntityId
    }

    private func nextRandomInt(bound: Int) -> Int {
        guard bound > 1 else { return 0 }
        rngState ^= rngState >> 12
        rngState ^= rngState << 25
        rngState ^= rngState >> 27
        let prod = rngState &* 0x2545F4914F6CDD1D
        return Int(prod % UInt64(bound))
    }
}
