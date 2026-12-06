import Foundation

// MARK: - Deterministic 60/120Hz Lawn Fusion & Combat Engine

public struct PlantInstance: Identifiable, Codable, Sendable {
    public let id: UUID
    public var specId: String
    public var hp: Int
    public var maxHP: Int
    public var stackCount: Int
    public var attackTimer: Double
    public var sunTimer: Double
    public var volleyCount: Int
    public var berserkRemaining: Double
    public var berserkCooldown: Double
    public var hasTriggeredBerserk: Bool
    public var potatoMineThresholdStage: Int
    public var quenchedTiers: Int

    public init(spec: PlantSpec, stackCount: Int = 1) {
        self.id = UUID()
        self.specId = spec.id
        self.hp = spec.maxHP
        self.maxHP = spec.maxHP
        self.stackCount = stackCount
        self.attackTimer = spec.attackInterval * 0.45
        self.sunTimer = spec.sunInterval * 0.55
        self.volleyCount = 0
        self.berserkRemaining = 0
        self.berserkCooldown = 0
        self.hasTriggeredBerserk = false
        self.potatoMineThresholdStage = 0
        self.quenchedTiers = 0
    }
}

public struct LawnCell: Codable, Sendable {
    public let row: Int
    public let col: Int
    public var carrier: PlantInstance?
    public var mainPlant: PlantInstance?
    public var shell: PlantInstance?
    public var hasGrave: Bool = false
    public var radiationTimer: Double = 0
    public var scorchTimer: Double = 0

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }
}

public struct ZombieInstance: Identifiable, Codable, Sendable {
    public let id: UUID
    public var specId: String
    public var row: Int
    public var xCol: Double
    public var hp: Int
    public var maxHP: Int
    public var armorHP: Int
    public var maxArmorHP: Int
    public var isHypnotized: Bool
    public var cryoPoints: Double
    public var freezeTimer: Double
    public var chillTimer: Double
    public var enflamedTimer: Double
    public var poisonStacks: Int
    public var poisonTimer: Double
    public var bleedTimer: Double
    public var bleedDPS: Double
    public var tangleStacks: Int
    public var butterTimer: Double
    public var hasVaulted: Bool
    public var hasThrownImp: Bool
    public var rangedTimer: Double
    public var smashCooldown: Double = 0

    public init(spec: ZombieSpec, row: Int, xCol: Double, isHypnotized: Bool = false, hpScale: Double = 1.0) {
        self.id = UUID()
        self.specId = spec.id
        self.row = row
        self.xCol = xCol
        let scaledBase = max(1, Int(Double(spec.baseHP) * hpScale))
        let scaledArmor = Int(Double(spec.armorHP) * hpScale)
        self.hp = scaledBase
        self.maxHP = scaledBase
        self.armorHP = scaledArmor
        self.maxArmorHP = scaledArmor
        self.isHypnotized = isHypnotized
        self.cryoPoints = 0
        self.freezeTimer = 0
        self.chillTimer = 0
        self.enflamedTimer = 0
        self.poisonStacks = 0
        self.poisonTimer = 0
        self.bleedTimer = 0
        self.bleedDPS = 0
        self.tangleStacks = 0
        self.butterTimer = 0
        self.hasVaulted = false
        self.hasThrownImp = false
        self.rangedTimer = spec.rangedInterval
    }

    public var totalRemainingHP: Int { max(0, hp) + max(0, armorHP) }
}

public struct ProjectileInstance: Identifiable, Codable, Sendable {
    public let id: UUID
    public var element: ProjectileElement
    public var isFromZombie: Bool
    public var row: Int
    public var originCol: Int
    public var xCol: Double
    public var yOffsetRows: Double
    public var vxColsPerSec: Double
    public var vyRowsPerSec: Double
    public var damage: Int
    public var splashRadius: Double
    public var pierceRemaining: Int
    public var isLobbed: Bool
    public var isHoming: Bool
    public var passedTorchIds: Set<UUID> = []
    public var refractedUmbrellaIds: Set<UUID> = []
    public var hitZombieIds: Set<UUID> = []

    public init(
        element: ProjectileElement,
        isFromZombie: Bool = false,
        row: Int,
        xCol: Double,
        yOffsetRows: Double = 0,
        vxColsPerSec: Double = 4.6,
        vyRowsPerSec: Double = 0,
        damage: Int,
        splashRadius: Double = 0,
        pierceRemaining: Int = 1,
        isLobbed: Bool = false,
        isHoming: Bool = false
    ) {
        self.id = UUID()
        self.element = element
        self.isFromZombie = isFromZombie
        self.row = row
        self.originCol = max(0, min(8, Int(xCol.rounded())))
        self.xCol = xCol
        self.yOffsetRows = yOffsetRows
        self.vxColsPerSec = vxColsPerSec
        self.vyRowsPerSec = vyRowsPerSec
        self.damage = damage
        self.splashRadius = splashRadius
        self.pierceRemaining = pierceRemaining
        self.isLobbed = isLobbed
        self.isHoming = isHoming
    }
}

public enum DropKind: String, Codable, Sendable {
    case sun
    case silverCoin
    case goldCoin
    case diamond
    case ironBucket
    case footballHelmet
}

public struct DropItem: Identifiable, Codable, Sendable {
    public let id: UUID
    public let kind: DropKind
    public let value: Int
    public var row: Int
    public var xCol: Double
    public var ttl: Double
    public var isCollected: Bool = false

    public init(kind: DropKind, value: Int, row: Int, xCol: Double, ttl: Double = 14.0) {
        self.id = UUID()
        self.kind = kind
        self.value = value
        self.row = row
        self.xCol = xCol
        self.ttl = ttl
    }
}

public enum VisualBurstKind: String, Codable, Sendable {
    case fusionGreen
    case fusionUltimateGold
    case cherryExplosion
    case doomExplosion
    case iceNova
    case flameWave
    case emeraldMeteor
    case solarBeam
    case healPulse
}

public struct VisualBurstEvent: Identifiable, Codable, Sendable {
    public let id: UUID
    public let kind: VisualBurstKind
    public let row: Int
    public let xCol: Double
    public let label: String?
    public var age: Double = 0
    public let duration: Double

    public init(kind: VisualBurstKind, row: Int, xCol: Double, label: String? = nil, duration: Double = 0.85) {
        self.id = UUID()
        self.kind = kind
        self.row = row
        self.xCol = xCol
        self.label = label
        self.duration = duration
    }
}

public enum AudioCue: String, Codable, Sendable {
    case plant
    case fusionNormal
    case fusionUltimate
    case sunCollect
    case cherryExplosion
    case doomExplosion
    case iceFreeze
    case jalapenoFire
    case chomp
    case hitSplat
    case shieldHit
    case cobLaunch
    case hypnosis
    case shovel
    case buzzer
    case waveSiren
    case victory
    case defeat
}

public enum HoverPreviewStatus: Sendable, Equatable {
    case none
    case gloveReturnOrigin
    case normalPlant(plantId: String)
    case stackPlant(plantId: String, newCount: Int)
    case validFusion(resolution: FusionResolution)
    case feedBoost(targetName: String, effectLabel: String)
    case lockedUltimate(resultName: String)
    case invalidTerrain(reason: String)
}

public enum ActionOutcome: Sendable, Equatable {
    case planted(plantId: String)
    case stacked(plantId: String, count: Int)
    case fused(resultPlantId: String, isUltimate: Bool)
    case fedBoost(plantId: String)
    case spawnedIZombie(zombieId: String)
    case shoveled(removedPlantId: String)
    case failed(reason: String)
}

public enum BattlePhase: String, Codable, Sendable {
    case running
    case choosingOdysseyBuff
    case victory
    case defeat
}

// MARK: - Main Deterministic BattleEngine

public final class BattleEngine: @unchecked Sendable {
    public static let fixedStepSeconds: Double = 1.0 / 60.0
    public static let maxDeckSlots: Int = 12

    public private(set) var level: LevelSpec
    public var trainer: TrainerState {
        didSet { applyImmediateTrainerEffects() }
    }

    public private(set) var tick: UInt64 = 0
    public private(set) var elapsedSeconds: Double = 0
    public private(set) var phase: BattlePhase = .running

    public var sun: Int
    public var coins: Int
    public var diamonds: Int

    public private(set) var rows: Int
    public let cols: Int = 9
    public private(set) var grid: [[LawnCell]]
    public private(set) var lawnMowersAvailable: [Bool]
    public private(set) var brainsRemaining: [Bool]

    public private(set) var seedDeck: [String]
    public private(set) var cardCooldowns: [String: Double] = [:]
    public private(set) var gloveCooldown: Double = 0
    public let gloveMaxCooldown: Double = 8.0

    public private(set) var zombies: [ZombieInstance] = []
    public private(set) var projectiles: [ProjectileInstance] = []
    public private(set) var drops: [DropItem] = []
    public private(set) var visualBursts: [VisualBurstEvent] = []
    public private(set) var pendingAudioCues: [AudioCue] = []

    public private(set) var currentWave: Int = 0
    public private(set) var waveTimer: Double = 5.5
    public private(set) var skySunTimer: Double = 4.5
    public private(set) var fogClearedTimer: Double = 0

    public private(set) var discoveredFusionIds: Set<String>
    public private(set) var activeOdysseyBuffs: Set<String> = []
    public private(set) var candidateOdysseyBuffs: [OdysseyBuffSpec] = []
    public private(set) var totalFusionsPerformed: Int = 0
    public private(set) var totalZombiesDefeated: Int = 0
    public private(set) var survivalFlagsCleared: Int = 0

    private var rngState: UInt64
    private var customDeckReplaceCursor: Int = 0

    public init(
        level: LevelSpec,
        trainer: TrainerState = TrainerState(),
        initialCoins: Int = 2500,
        initialDiamonds: Int = 50,
        discoveredFusionIds: Set<String> = [],
        activeOdysseyBuffs: Set<String> = [],
        seed: UInt64 = 0x5056_5A46_2026
    ) {
        self.level = level
        self.trainer = trainer
        self.sun = level.initialSun
        self.coins = initialCoins
        self.diamonds = initialDiamonds
        self.rows = level.scene.rowCount
        self.discoveredFusionIds = discoveredFusionIds
        self.activeOdysseyBuffs = activeOdysseyBuffs
        self.rngState = seed == 0 ? 1 : seed

        var builtGrid: [[LawnCell]] = []
        for r in 0..<level.scene.rowCount {
            var rowCells: [LawnCell] = []
            for c in 0..<9 {
                rowCells.append(LawnCell(row: r, col: c))
            }
            builtGrid.append(rowCells)
        }
        self.grid = builtGrid
        self.lawnMowersAvailable = Array(repeating: level.subMode != .iZombie, count: level.scene.rowCount)
        self.brainsRemaining = Array(repeating: level.subMode == .iZombie, count: level.scene.rowCount)
        self.seedDeck = level.recommendedLoadout

        setupPresetBoard()
        applyImmediateTrainerEffects()
    }

    public static func roofElevation(atCol x: Double) -> Double {
        if x < 4.2 {
            return max(0.0, x) * 0.25
        }
        return 1.05
    }

    public static func isSubmergedOnlyAquatic(_ plantId: String) -> Bool {
        plantId == "tangle_kelp" || plantId == "sea_shroom"
    }

    public func nextRandomUnit() -> Double {
        rngState ^= rngState >> 12
        rngState ^= rngState << 25
        rngState ^= rngState >> 27
        let val = rngState &* 2685821657736338717
        return Double(val >> 11) / Double(1 << 53)
    }

    public func nextRandomInt(_ upperBound: Int) -> Int {
        guard upperBound > 1 else { return 0 }
        return Int(nextRandomUnit() * Double(upperBound)) % upperBound
    }

    public func drainAudioCues() -> [AudioCue] {
        let out = pendingAudioCues
        pendingAudioCues.removeAll(keepingCapacity: true)
        return out
    }

    public var ultimatesUnlockedInMatch: Bool {
        level.allowUltimatesByDefault || trainer.unlockAllUltimateRecipes
    }

    private func setupPresetBoard() {
        for preset in level.presetPlants {
            guard preset.row >= 0, preset.row < rows, preset.col >= 0, preset.col < cols else { continue }
            if let cid = preset.carrierId, let cSpec = PlantCatalog.spec(cid) {
                grid[preset.row][preset.col].carrier = PlantInstance(spec: cSpec)
            }
            if let mid = preset.mainPlantId, let mSpec = PlantCatalog.spec(mid) {
                if level.scene.isWaterRow(preset.row) && mSpec.domain == .land && grid[preset.row][preset.col].carrier == nil {
                    if let lily = PlantCatalog.spec("lily_pad") {
                        grid[preset.row][preset.col].carrier = PlantInstance(spec: lily)
                    }
                } else if level.scene == .roof && mSpec.layer == .main && grid[preset.row][preset.col].carrier == nil {
                    if let pot = PlantCatalog.spec("flower_pot") {
                        grid[preset.row][preset.col].carrier = PlantInstance(spec: pot)
                    }
                }
                grid[preset.row][preset.col].mainPlant = PlantInstance(spec: mSpec)
            }
            if let sid = preset.shellId, let sSpec = PlantCatalog.spec(sid) {
                grid[preset.row][preset.col].shell = PlantInstance(spec: sSpec)
            }
        }
        if level.graveCount > 0 {
            var placed = 0
            var guardTrips = 0
            while placed < level.graveCount && guardTrips < 60 {
                guardTrips += 1
                let r = nextRandomInt(rows)
                let c = 5 + nextRandomInt(4)
                if grid[r][c].mainPlant == nil && !grid[r][c].hasGrave {
                    grid[r][c].hasGrave = true
                    placed += 1
                }
            }
        }
    }

    public func applyImmediateTrainerEffects() {
        if trainer.infiniteSun && sun < 9990 { sun = 9990 }
        if trainer.infiniteCoins && coins < 999_990 { coins = 999_990 }
        if trainer.infiniteDiamonds && diamonds < 9_999 { diamonds = 9_999 }
        if trainer.noCooldown {
            for k in cardCooldowns.keys { cardCooldowns[k] = 0 }
            gloveCooldown = 0
        }
        if trainer.unlockAllUltimateRecipes {
            for fid in FusionRegistry.uniqueFusionResultIds {
                discoveredFusionIds.insert(fid)
            }
        }
        if trainer.autoCollect {
            collectAllDrops()
        }
    }

    public func switchStage(_ newLevel: LevelSpec) {
        self.level = newLevel
        self.tick = 0
        self.elapsedSeconds = 0
        self.phase = .running
        self.sun = newLevel.initialSun
        self.rows = newLevel.scene.rowCount
        var builtGrid: [[LawnCell]] = []
        for r in 0..<newLevel.scene.rowCount {
            var rowCells: [LawnCell] = []
            for c in 0..<9 { rowCells.append(LawnCell(row: r, col: c)) }
            builtGrid.append(rowCells)
        }
        self.grid = builtGrid
        self.lawnMowersAvailable = Array(repeating: newLevel.subMode != .iZombie, count: newLevel.scene.rowCount)
        self.brainsRemaining = Array(repeating: newLevel.subMode == .iZombie, count: newLevel.scene.rowCount)
        self.seedDeck = newLevel.recommendedLoadout
        self.customDeckReplaceCursor = 0
        self.cardCooldowns.removeAll()
        self.gloveCooldown = 0
        self.zombies.removeAll()
        self.projectiles.removeAll()
        self.drops.removeAll()
        self.visualBursts.removeAll()
        self.currentWave = 0
        self.waveTimer = 4.5
        self.skySunTimer = 4.0
        self.fogClearedTimer = 0
        self.survivalFlagsCleared = 0
        self.candidateOdysseyBuffs.removeAll()
        if newLevel.mode != .odyssey && newLevel.mode != .survival {
            self.activeOdysseyBuffs.removeAll()
        }
        setupPresetBoard()
        applyImmediateTrainerEffects()
    }

    private func validateResultTerrain(_ resultSpec: PlantSpec, row: Int, col: Int) -> String? {
        let isWater = level.scene.isWaterRow(row)
        if resultSpec.domain == .aquatic && !isWater {
            return "水生融合植物只能在泳池水路合成"
        }
        if isWater && resultSpec.domain != .aquatic && resultSpec.layer != .shell && grid[row][col].carrier == nil {
            return "水路合成陆生植物需先有荷叶底座"
        }
        if level.scene == .roof && resultSpec.layer != .carrier && resultSpec.layer != .instant && grid[row][col].carrier == nil {
            return "屋顶需先放置花盆底座"
        }
        return nil
    }

    public func previewPlacement(cardOrPlantId: String, row: Int, col: Int, ignoreCostAndCD: Bool = false) -> HoverPreviewStatus {
        guard row >= 0, row < rows, col >= 0, col < cols else { return .none }
        if level.subMode == .iZombie {
            guard ZombieCatalog.spec(cardOrPlantId) != nil else { return .invalidTerrain(reason: "我是僵尸模式请投放僵尸") }
            return col >= 4 ? .normalPlant(plantId: cardOrPlantId) : .invalidTerrain(reason: "请在红线右侧第 5~9 列投放僵尸")
        }

        guard let incomingSpec = PlantCatalog.spec(cardOrPlantId) else { return .none }
        let cell = grid[row][col]
        if cell.hasGrave {
            return .invalidTerrain(reason: "墓碑阻挡")
        }

        if let existingShell = cell.shell {
            if let res = FusionRegistry.resolvePair(existingPlantId: existingShell.specId, incomingPlantId: cardOrPlantId, allowUltimates: true) {
                if res.recipe.requiresUltimateUnlock && !ultimatesUnlockedInMatch {
                    return .lockedUltimate(resultName: res.resultSpec.name)
                }
                return .validFusion(resolution: res)
            }
        }

        if let existingMain = cell.mainPlant {
            if let res = FusionRegistry.resolvePair(existingPlantId: existingMain.specId, incomingPlantId: cardOrPlantId, allowUltimates: true) {
                if let terrainErr = validateResultTerrain(res.resultSpec, row: row, col: col) {
                    return .invalidTerrain(reason: terrainErr)
                }
                if res.recipe.requiresUltimateUnlock && !ultimatesUnlockedInMatch {
                    return .lockedUltimate(resultName: res.resultSpec.name)
                }
                return .validFusion(resolution: res)
            }
            if existingMain.specId == cardOrPlantId && incomingSpec.maxStackCount > 1 {
                if existingMain.stackCount < incomingSpec.maxStackCount {
                    return .stackPlant(plantId: cardOrPlantId, newCount: existingMain.stackCount + 1)
                } else {
                    return .invalidTerrain(reason: "同格叠栈已满 (\(incomingSpec.maxStackCount)/\(incomingSpec.maxStackCount))")
                }
            }
            if incomingSpec.layer == .shell {
                if Self.isSubmergedOnlyAquatic(existingMain.specId) {
                    return .invalidTerrain(reason: "潜水植物外层不可套南瓜头")
                }
                return cell.shell == nil
                    ? .normalPlant(plantId: cardOrPlantId)
                    : .invalidTerrain(reason: "已有外层南瓜护罩")
            }
            if cardOrPlantId == "cherry_bomb" && (existingMain.specId == "ultimate_cherrizilla" || existingMain.specId == "cherry_nut") {
                let nm = PlantCatalog.spec(existingMain.specId)?.name ?? existingMain.specId
                return .feedBoost(targetName: nm, effectLabel: "🍒 樱桃充能 +4000 HP & 3×3 高爆")
            }
            if (cardOrPlantId == "ice_shroom" || cardOrPlantId == "jalapeno") &&
                (existingMain.specId == "ultimate_obsidian_tall_nut" || existingMain.specId == "ultimate_obsidian_mine_nut") {
                let nm = PlantCatalog.spec(existingMain.specId)?.name ?? existingMain.specId
                return .feedBoost(targetName: nm, effectLabel: "💎 冰火淬炼 ➔ 血上限升至 96000 HP")
            }
            if cardOrPlantId == "blover" {
                return .normalPlant(plantId: cardOrPlantId)
            }
            return .invalidTerrain(reason: "这两株植物暂无融合配方")
        }

        if let existingCarrier = cell.carrier {
            if let res = FusionRegistry.resolvePair(existingPlantId: existingCarrier.specId, incomingPlantId: cardOrPlantId, allowUltimates: true) {
                if let terrainErr = validateResultTerrain(res.resultSpec, row: row, col: col) {
                    return .invalidTerrain(reason: terrainErr)
                }
                if res.recipe.requiresUltimateUnlock && !ultimatesUnlockedInMatch {
                    return .lockedUltimate(resultName: res.resultSpec.name)
                }
                return .validFusion(resolution: res)
            }
        }

        let isWater = level.scene.isWaterRow(row)
        if isWater {
            if incomingSpec.layer == .carrier {
                guard cell.carrier == nil && cell.shell == nil && cardOrPlantId == "lily_pad" else {
                    return .invalidTerrain(reason: cardOrPlantId == "flower_pot" ? "花盆不能放在水面上" : "已有荷叶底座")
                }
                return .normalPlant(plantId: cardOrPlantId)
            }
            if Self.isSubmergedOnlyAquatic(cardOrPlantId) {
                guard cell.carrier == nil && cell.shell == nil else {
                    return .invalidTerrain(reason: "水草与海蘑菇需种在无荷叶水面上")
                }
                return .normalPlant(plantId: cardOrPlantId)
            }
            if incomingSpec.domain == .aquatic || incomingSpec.domain == .anywhere {
                return .normalPlant(plantId: cardOrPlantId)
            }
            if incomingSpec.layer == .shell {
                guard cell.shell == nil else { return .invalidTerrain(reason: "已有南瓜护罩") }
                guard cell.carrier != nil else { return .invalidTerrain(reason: "水路需先种植睡莲荷叶") }
                return .normalPlant(plantId: cardOrPlantId)
            }
            if cell.carrier != nil {
                return .normalPlant(plantId: cardOrPlantId)
            }
            return .invalidTerrain(reason: "水路需先种植睡莲荷叶")
        } else {
            if incomingSpec.domain == .aquatic {
                return .invalidTerrain(reason: "水生植物只能种在泳池水路")
            }
            if level.scene == .roof && incomingSpec.layer != .carrier && incomingSpec.domain != .anywhere && cell.carrier == nil {
                return .invalidTerrain(reason: "屋顶需先放置花盆")
            }
            if incomingSpec.layer == .carrier && (cell.carrier != nil || cell.shell != nil) {
                return .invalidTerrain(reason: "已有承载花盆")
            }
            if incomingSpec.layer == .shell && cell.shell != nil {
                return .invalidTerrain(reason: "已有南瓜护罩")
            }
            return .normalPlant(plantId: cardOrPlantId)
        }
    }

    public func previewGlove(fromRow: Int, fromCol: Int, toRow: Int, toCol: Int) -> HoverPreviewStatus {
        guard fromRow >= 0, fromRow < rows, fromCol >= 0, fromCol < cols,
              toRow >= 0, toRow < rows, toCol >= 0, toCol < cols else {
            return .none
        }
        if fromRow == toRow && fromCol == toCol {
            return .gloveReturnOrigin
        }
        if level.subMode == .iZombie {
            return .invalidTerrain(reason: "我是僵尸模式禁用融合手套")
        }
        let srcCell = grid[fromRow][fromCol]
        guard let movingInst = srcCell.mainPlant ?? srcCell.shell ?? srcCell.carrier else {
            return .none
        }
        let rawPreview = previewPlacement(cardOrPlantId: movingInst.specId, row: toRow, col: toCol, ignoreCostAndCD: true)
        if case .stackPlant(let pid, _) = rawPreview,
           let dstMain = grid[toRow][toCol].mainPlant,
           let spec = PlantCatalog.spec(pid) {
            let transferred = min(spec.maxStackCount - dstMain.stackCount, movingInst.stackCount)
            return .stackPlant(plantId: pid, newCount: dstMain.stackCount + transferred)
        }
        return rawPreview
    }

    public func previewGloveMove(fromRow: Int, fromCol: Int, toRow: Int, toCol: Int) -> HoverPreviewStatus {
        previewGlove(fromRow: fromRow, fromCol: fromCol, toRow: toRow, toCol: toCol)
    }

    @discardableResult
    public func plantCard(_ cardId: String, row: Int, col: Int, freePlacement: Bool = false) -> ActionOutcome {
        if level.subMode == .iZombie {
            return deployIZombie(zombieId: cardId, row: row, col: col, freePlacement: freePlacement)
        }
        guard let spec = PlantCatalog.spec(cardId) else {
            return .failed(reason: "未知植物卡片")
        }
        if !freePlacement {
            let cd = cardCooldowns[cardId] ?? 0
            if cd > 0.01 && !trainer.noCooldown {
                pendingAudioCues.append(.buzzer)
                return .failed(reason: "卡片冷却中")
            }
            if sun < spec.sunCost && !trainer.infiniteSun {
                pendingAudioCues.append(.buzzer)
                return .failed(reason: "阳光不足（需 \(spec.sunCost)）")
            }
        }

        let preview = previewPlacement(cardOrPlantId: cardId, row: row, col: col)
        switch preview {
        case .none, .gloveReturnOrigin:
            return .failed(reason: "无效位置")
        case .invalidTerrain(let reason):
            pendingAudioCues.append(.buzzer)
            return .failed(reason: reason)
        case .lockedUltimate(let rname):
            pendingAudioCues.append(.buzzer)
            return .failed(reason: "【\(rname)】需在究极旅行模式或开启『一键解锁全部究极配方』合成")
        case .stackPlant(_, let newCount):
            deductCostAndTriggerCooldown(spec: spec, refundRatio: 0, freePlacement: freePlacement)
            grid[row][col].mainPlant?.stackCount = newCount
            grid[row][col].mainPlant?.hp = spec.maxHP
            pendingAudioCues.append(.plant)
            return .stacked(plantId: cardId, count: newCount)
        case .feedBoost:
            deductCostAndTriggerCooldown(spec: spec, refundRatio: 0.5, freePlacement: freePlacement)
            if var main = grid[row][col].mainPlant {
                if cardId == "cherry_bomb" {
                    main.hp = min(main.maxHP, main.hp + 4000)
                    grid[row][col].mainPlant = main
                    dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 1, radiusCols: 1.6, damage: 1800, element: .cherry)
                    visualBursts.append(VisualBurstEvent(kind: .healPulse, row: row, xCol: Double(col), label: "+4000HP"))
                    pendingAudioCues.append(.cherryExplosion)
                } else if cardId == "ice_shroom" || cardId == "jalapeno" {
                    main.quenchedTiers = min(2, main.quenchedTiers + 1)
                    let baseCap = activeOdysseyBuffs.contains("buff_obsidian_immortal") ? 96_000 : min(96_000, 32_000 + main.quenchedTiers * 32_000)
                    main.maxHP = max(main.maxHP, baseCap)
                    main.hp = min(main.maxHP, main.hp + 32_000)
                    grid[row][col].mainPlant = main
                    if cardId == "ice_shroom" {
                        freezeAllZombies(duration: 5.0, damage: 40)
                        pendingAudioCues.append(.iceFreeze)
                    } else {
                        dealLaneDamage(row: row, damage: 1800, element: .fire)
                        pendingAudioCues.append(.jalapenoFire)
                    }
                    visualBursts.append(VisualBurstEvent(kind: .fusionUltimateGold, row: row, xCol: Double(col), label: "★淬炼 \(main.maxHP)HP"))
                }
                return .fedBoost(plantId: main.specId)
            }
            return .failed(reason: "目标植物不存在")
        case .normalPlant:
            deductCostAndTriggerCooldown(spec: spec, refundRatio: 0, freePlacement: freePlacement)
            if spec.layer == .instant {
                triggerInstantPlantEffect(spec: spec, row: row, col: col)
                return .planted(plantId: cardId)
            }
            var inst = PlantInstance(spec: spec)
            applyMaxHPModifiers(to: &inst, spec: spec)
            if level.scene.isWaterRow(row) && spec.domain == .aquatic && spec.layer == .main && grid[row][col].carrier != nil {
                grid[row][col].carrier = nil
                if !freePlacement && !trainer.infiniteSun { sun = min(99_990, sun + 25) }
            }
            switch spec.layer {
            case .carrier: grid[row][col].carrier = inst
            case .shell: grid[row][col].shell = inst
            case .main, .instant: grid[row][col].mainPlant = inst
            }
            pendingAudioCues.append(.plant)
            return .planted(plantId: cardId)
        case .validFusion(let resolution):
            let hadPadForCattail = (level.scene.isWaterRow(row) && grid[row][col].mainPlant == nil &&
                                    grid[row][col].carrier?.specId == "lily_pad" && cardId == "cattail")
            let cdRefund = resolution.recipe.cooldownRefundRatio
            deductCostAndTriggerCooldown(spec: spec, refundRatio: cdRefund, freePlacement: freePlacement)
            if hadPadForCattail && !freePlacement && !trainer.infiniteSun {
                sun = min(99_990, sun + 25)
            }
            if activeOdysseyBuffs.contains("buff_common_fast_cd") && !trainer.infiniteSun && !freePlacement {
                sun += Int(Double(spec.sunCost) * 0.35)
            }
            performCellFusion(resolution: resolution, row: row, col: col)
            return .fused(resultPlantId: resolution.resultSpec.id, isUltimate: resolution.isUltimate)
        }
    }

    @discardableResult
    public func moveOrFuseWithGlove(fromRow: Int, fromCol: Int, toRow: Int, toCol: Int) -> ActionOutcome {
        guard fromRow >= 0, fromRow < rows, fromCol >= 0, fromCol < cols,
              toRow >= 0, toRow < rows, toCol >= 0, toCol < cols else {
            return .failed(reason: "越界坐标")
        }
        if level.subMode == .iZombie {
            return .failed(reason: "我是僵尸模式不可使用融合手套")
        }
        if fromRow == toRow && fromCol == toCol {
            return .failed(reason: "原位放下已取消")
        }
        if gloveCooldown > 0.01 && !trainer.noCooldown {
            pendingAudioCues.append(.buzzer)
            return .failed(reason: "融合手套冷却中")
        }
        let srcCell = grid[fromRow][fromCol]
        let movingInst: PlantInstance
        let movingSlot: PlantSlotLayer
        if let main = srcCell.mainPlant {
            movingInst = main
            movingSlot = .main
        } else if let sh = srcCell.shell {
            movingInst = sh
            movingSlot = .shell
        } else if let car = srcCell.carrier {
            movingInst = car
            movingSlot = .carrier
        } else {
            return .failed(reason: "起始格没有植物")
        }

        let preview = previewGlove(fromRow: fromRow, fromCol: fromCol, toRow: toRow, toCol: toCol)
        switch preview {
        case .validFusion(let resolution):
            let carriedStack = (movingSlot == .main && resolution.resultSpec.maxStackCount > 1) ? movingInst.stackCount : 1
            if carriedStack > 1 {
                grid[fromRow][fromCol].mainPlant = nil
            } else {
                clearSlot(movingSlot, row: fromRow, col: fromCol)
            }
            if movingSlot == .main && level.scene.isWaterRow(fromRow) &&
                grid[fromRow][fromCol].mainPlant == nil && grid[fromRow][fromCol].carrier == nil,
               let orphanShell = grid[fromRow][fromCol].shell {
                grid[fromRow][fromCol].shell = nil
                if grid[toRow][toCol].shell == nil {
                    grid[toRow][toCol].shell = orphanShell
                } else if !trainer.infiniteSun {
                    sun = min(99_990, sun + (PlantCatalog.spec(orphanShell.specId)?.sunCost ?? 125))
                }
            }
            triggerGloveCooldown()
            performCellFusion(resolution: resolution, row: toRow, col: toCol, incomingStackBonus: carriedStack - 1)
            return .fused(resultPlantId: resolution.resultSpec.id, isUltimate: resolution.isUltimate)
        case .normalPlant:
            switch movingSlot {
            case .main:
                grid[fromRow][fromCol].mainPlant = nil
                if level.scene.isWaterRow(fromRow) && grid[fromRow][fromCol].carrier == nil,
                   let orphanShell = grid[fromRow][fromCol].shell {
                    grid[fromRow][fromCol].shell = nil
                    if grid[toRow][toCol].shell == nil {
                        grid[toRow][toCol].shell = orphanShell
                    } else if !trainer.infiniteSun {
                        let refund = PlantCatalog.spec(orphanShell.specId)?.sunCost ?? 125
                        sun = min(99_990, sun + refund)
                    }
                }
                if level.scene.isWaterRow(toRow) && PlantCatalog.spec(movingInst.specId)?.domain == .aquatic && grid[toRow][toCol].carrier != nil {
                    grid[toRow][toCol].carrier = nil
                    if !trainer.infiniteSun { sun = min(99_990, sun + 25) }
                }
                grid[toRow][toCol].mainPlant = movingInst
            case .shell:
                grid[fromRow][fromCol].shell = nil
                grid[toRow][toCol].shell = movingInst
            case .carrier:
                grid[fromRow][fromCol].carrier = nil
                grid[toRow][toCol].carrier = movingInst
            case .instant:
                break
            }
            triggerGloveCooldown()
            pendingAudioCues.append(.plant)
            return .planted(plantId: movingInst.specId)
        case .stackPlant(let pid, _):
            guard var dstMain = grid[toRow][toCol].mainPlant,
                  let spec = PlantCatalog.spec(pid) else {
                return .failed(reason: "目标叠栈植物不存在")
            }
            let space = max(0, spec.maxStackCount - dstMain.stackCount)
            let moved = min(space, movingInst.stackCount)
            guard moved > 0 else { return .failed(reason: "同格叠栈已满") }
            dstMain.stackCount += moved
            dstMain.hp = max(dstMain.hp, spec.maxHP)
            grid[toRow][toCol].mainPlant = dstMain
            if var srcMain = grid[fromRow][fromCol].mainPlant {
                srcMain.stackCount -= moved
                grid[fromRow][fromCol].mainPlant = srcMain.stackCount > 0 ? srcMain : nil
            }
            triggerGloveCooldown()
            pendingAudioCues.append(.plant)
            return .stacked(plantId: movingInst.specId, count: dstMain.stackCount)
        case .feedBoost:
            return .failed(reason: "请直接使用手牌喂养强化")
        case .lockedUltimate(let rname):
            pendingAudioCues.append(.buzzer)
            return .failed(reason: "【\(rname)】需在旅行模式或开启全究极配方解锁")
        case .invalidTerrain(let reason):
            pendingAudioCues.append(.buzzer)
            return .failed(reason: reason)
        case .none, .gloveReturnOrigin:
            return .failed(reason: "无法移动到目标格")
        }
    }

    @discardableResult
    public func shovelCell(row: Int, col: Int) -> ActionOutcome {
        guard row >= 0, row < rows, col >= 0, col < cols else { return .failed(reason: "无效坐标") }
        if level.subMode == .iZombie {
            pendingAudioCues.append(.buzzer)
            return .failed(reason: "我是僵尸模式不可铲除守方植物")
        }
        if let sh = grid[row][col].shell {
            grid[row][col].shell = nil
            pendingAudioCues.append(.shovel)
            return .shoveled(removedPlantId: sh.specId)
        }
        if let main = grid[row][col].mainPlant {
            grid[row][col].mainPlant = nil
            pendingAudioCues.append(.shovel)
            return .shoveled(removedPlantId: main.specId)
        }
        if let car = grid[row][col].carrier {
            grid[row][col].carrier = nil
            pendingAudioCues.append(.shovel)
            return .shoveled(removedPlantId: car.specId)
        }
        return .failed(reason: "本格无植物可铲除")
    }

    private func clearSlot(_ slot: PlantSlotLayer, row: Int, col: Int) {
        switch slot {
        case .main:
            if var m = grid[row][col].mainPlant, m.stackCount > 1 {
                m.stackCount -= 1
                grid[row][col].mainPlant = m
            } else {
                grid[row][col].mainPlant = nil
            }
        case .shell:
            grid[row][col].shell = nil
        case .carrier:
            grid[row][col].carrier = nil
        case .instant:
            break
        }
    }

    private func triggerGloveCooldown() {
        if trainer.noCooldown {
            gloveCooldown = 0
        } else {
            gloveCooldown = activeOdysseyBuffs.contains("buff_common_fast_cd") ? gloveMaxCooldown * 0.4 : gloveMaxCooldown
        }
    }

    private func deductCostAndTriggerCooldown(spec: PlantSpec, refundRatio: Double, freePlacement: Bool) {
        guard !freePlacement else { return }
        if !trainer.infiniteSun {
            sun = max(0, sun - spec.sunCost)
        }
        if trainer.noCooldown {
            cardCooldowns[spec.id] = 0
        } else {
            var cd = spec.cooldown * max(0.0, 1.0 - refundRatio)
            if activeOdysseyBuffs.contains("buff_common_fast_cd") { cd *= 0.5 }
            cardCooldowns[spec.id] = cd
        }
    }

    private func applyMaxHPModifiers(to inst: inout PlantInstance, spec: PlantSpec) {
        if (spec.id == "ultimate_obsidian_tall_nut" || spec.id == "ultimate_obsidian_mine_nut") &&
            activeOdysseyBuffs.contains("buff_obsidian_immortal") {
            inst.maxHP = 96_000
            inst.hp = 96_000
        } else if spec.id == "ultimate_mecha_pumpkin" && activeOdysseyBuffs.contains("buff_mecha_overdrive") {
            inst.maxHP = 32_000
            inst.hp = 32_000
        }
    }

    private func performCellFusion(resolution: FusionResolution, row: Int, col: Int, incomingStackBonus: Int = 0) {
        let rSpec = resolution.resultSpec
        discoveredFusionIds.insert(rSpec.id)
        totalFusionsPerformed += 1

        var fusedInst = PlantInstance(spec: rSpec)
        if let oldMain = grid[row][col].mainPlant {
            if rSpec.maxStackCount > 1 {
                fusedInst.stackCount = min(rSpec.maxStackCount, max(1, oldMain.stackCount + incomingStackBonus))
            } else if oldMain.stackCount > 1 && !trainer.infiniteSun {
                let unitRefund = max(25, PlantCatalog.spec(oldMain.specId)?.sunCost ?? 25)
                sun = min(99_990, sun + (oldMain.stackCount - 1) * unitRefund)
            }
        } else if rSpec.maxStackCount > 1 && incomingStackBonus > 0 {
            fusedInst.stackCount = min(rSpec.maxStackCount, 1 + incomingStackBonus)
        }
        applyMaxHPModifiers(to: &fusedInst, spec: rSpec)

        if rSpec.layer == .instant {
            grid[row][col].mainPlant = nil
            triggerInstantPlantEffect(spec: rSpec, row: row, col: col)
        } else if rSpec.layer == .shell {
            grid[row][col].shell = fusedInst
        } else {
            if level.scene.isWaterRow(row) && rSpec.domain == .aquatic {
                grid[row][col].carrier = nil
            }
            grid[row][col].mainPlant = fusedInst
        }

        switch resolution.recipe.onFusionBurst {
        case .none: break
        case .cherryBlast3x3:
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 1, radiusCols: 1.6, damage: 1800, element: .cherry)
            visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.cherryExplosion)
        case .iceFreezeScreen:
            freezeAllZombies(duration: 5.0, damage: 40)
            visualBursts.append(VisualBurstEvent(kind: .iceNova, row: row, xCol: Double(col)))
            pendingAudioCues.append(.iceFreeze)
        case .jalapenoLaneFire:
            dealLaneDamage(row: row, damage: 1800, element: .fire)
            visualBursts.append(VisualBurstEvent(kind: .flameWave, row: row, xCol: Double(col)))
            pendingAudioCues.append(.jalapenoFire)
        case .doomBlast5x5:
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 2, radiusCols: 2.6, damage: 1800, element: .doom)
            visualBursts.append(VisualBurstEvent(kind: .doomExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.doomExplosion)
        case .sunShower:
            spawnDrop(kind: .sun, value: 100, row: row, xCol: Double(col))
        }

        visualBursts.append(VisualBurstEvent(
            kind: resolution.isUltimate ? .fusionUltimateGold : .fusionGreen,
            row: row,
            xCol: Double(col),
            label: "★ \(rSpec.name)"
        ))
        pendingAudioCues.append(resolution.isUltimate ? .fusionUltimate : .fusionNormal)
    }

    private func triggerInstantPlantEffect(spec: PlantSpec, row: Int, col: Int) {
        switch spec.id {
        case "cherry_bomb":
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 1, radiusCols: 1.6, damage: 1800, element: .cherry)
            visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.cherryExplosion)
        case "sun_bomb":
            let hits = dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 1, radiusCols: 1.7, damage: 1800, element: .solar)
            let bonusSun = max(75, hits * 50)
            spawnDrop(kind: .sun, value: bonusSun, row: row, xCol: Double(col))
            visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col), label: "+\(bonusSun)☀️"))
            pendingAudioCues.append(.cherryExplosion)
        case "ice_shroom":
            freezeAllZombies(duration: 5.0, damage: 40)
            visualBursts.append(VisualBurstEvent(kind: .iceNova, row: row, xCol: Double(col)))
            pendingAudioCues.append(.iceFreeze)
        case "jalapeno":
            dealLaneDamage(row: row, damage: 1800, element: .fire)
            visualBursts.append(VisualBurstEvent(kind: .flameWave, row: row, xCol: Double(col)))
            pendingAudioCues.append(.jalapenoFire)
        case "doom_shroom":
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 2, radiusCols: 2.6, damage: 1800, element: .doom)
            visualBursts.append(VisualBurstEvent(kind: .doomExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.doomExplosion)
        case "blover":
            fogClearedTimer = 24.0
            for idx in zombies.indices.reversed() {
                if let zs = ZombieCatalog.spec(zombies[idx].specId), zs.isFlying && !zombies[idx].isHypnotized {
                    zombies.remove(at: idx)
                    totalZombiesDefeated += 1
                }
            }
            visualBursts.append(VisualBurstEvent(kind: .fusionGreen, row: row, xCol: Double(col), label: "狂风驱雾"))
            pendingAudioCues.append(.plant)
        case "squash":
            dealAreaDamage(centerRow: row, centerCol: Double(col) + 0.4, radiusRows: 0, radiusCols: 0.9, damage: 1800, element: .normal)
            pendingAudioCues.append(.chomp)
        default:
            break
        }
    }

    private func deployIZombie(zombieId: String, row: Int, col: Int, freePlacement: Bool) -> ActionOutcome {
        guard row >= 0, row < rows, col >= 4, col < cols else {
            return .failed(reason: "请在右侧第 5~9 列投放僵尸")
        }
        guard let zSpec = ZombieCatalog.spec(zombieId) else {
            return .failed(reason: "未知僵尸卡片")
        }
        if !freePlacement && !trainer.infiniteSun && sun < zSpec.iZombieSunCost {
            pendingAudioCues.append(.buzzer)
            return .failed(reason: "阳光不足（需 \(zSpec.iZombieSunCost)）")
        }
        if !freePlacement && !trainer.infiniteSun {
            sun -= zSpec.iZombieSunCost
        }
        let z = ZombieInstance(spec: zSpec, row: row, xCol: Double(col) + 0.3)
        zombies.append(z)
        pendingAudioCues.append(.plant)
        return .spawnedIZombie(zombieId: zombieId)
    }

    public func selectOdysseyBuff(_ buffId: String) {
        activeOdysseyBuffs.insert(buffId)
        if buffId == "buff_common_sun_boom" && !trainer.infiniteSun {
            sun += 500
        }
        for r in 0..<rows {
            for c in 0..<cols {
                if var main = grid[r][c].mainPlant, let sp = PlantCatalog.spec(main.specId) {
                    if (sp.id == "ultimate_obsidian_tall_nut" || sp.id == "ultimate_obsidian_mine_nut") && buffId == "buff_obsidian_immortal" {
                        main.maxHP = 96_000
                        main.hp = min(96_000, main.hp + 64_000)
                        grid[r][c].mainPlant = main
                    }
                }
                if var sh = grid[r][c].shell, sh.specId == "ultimate_mecha_pumpkin" && buffId == "buff_mecha_overdrive" {
                    sh.maxHP = 32_000
                    sh.hp = min(32_000, sh.hp + 16_000)
                    grid[r][c].shell = sh
                }
            }
        }
        candidateOdysseyBuffs.removeAll()
        if phase == .choosingOdysseyBuff {
            phase = .running
        }
    }

    public func triggerOdysseyBuffDraft() {
        let pool = PlantCatalog.odysseyBuffs.filter { !activeOdysseyBuffs.contains($0.id) }
        guard !pool.isEmpty else { return }
        var picks: [OdysseyBuffSpec] = []
        var indices = Array(pool.indices)
        while picks.count < min(3, pool.count) && !indices.isEmpty {
            let pickIdx = nextRandomInt(indices.count)
            picks.append(pool[indices.remove(at: pickIdx)])
        }
        candidateOdysseyBuffs = picks
        phase = .choosingOdysseyBuff
    }

    public func advanceVisualFrame() {
        let subSteps = trainer.speedMultiplier.rawValue
        for _ in 0..<subSteps {
            stepSingleTick()
        }
    }

    public func stepTicks(_ count: Int) {
        for _ in 0..<max(0, count) {
            stepSingleTick()
        }
    }

    public func stepSingleTick() {
        guard phase == .running else { return }
        let dt = Self.fixedStepSeconds
        tick &+= 1
        elapsedSeconds += dt

        applyImmediateTrainerEffects()

        for i in visualBursts.indices.reversed() {
            visualBursts[i].age += dt
            if visualBursts[i].age >= visualBursts[i].duration {
                visualBursts.remove(at: i)
            }
        }
        for i in drops.indices.reversed() {
            drops[i].ttl -= dt
            if drops[i].isCollected || drops[i].ttl <= 0 {
                drops.remove(at: i)
            }
        }

        if !trainer.noCooldown {
            for k in Array(cardCooldowns.keys) {
                let nextVal = (cardCooldowns[k] ?? 0) - dt
                cardCooldowns[k] = nextVal <= 0 ? 0 : nextVal
            }
            gloveCooldown = max(0, gloveCooldown - dt)
        }
        if fogClearedTimer > 0 { fogClearedTimer = max(0, fogClearedTimer - dt) }

        if level.scene.hasSkySun && level.subMode != .iZombie && level.subMode != .fusionRiddle {
            skySunTimer -= dt
            if skySunTimer <= 0 {
                skySunTimer = 7.2
                let sunVal = activeOdysseyBuffs.contains("buff_common_sun_boom") ? 50 : 25
                spawnDrop(kind: .sun, value: sunVal, row: nextRandomInt(rows), xCol: 1.2 + nextRandomUnit() * 6.5)
            }
        }

        if level.subMode != .iZombie {
            updateWaveDirector(dt: dt)
        }

        updatePlantsAndCells(dt: dt)
        updateProjectiles(dt: dt)
        updateZombies(dt: dt)
    }

    private func updateWaveDirector(dt: Double) {
        if currentWave < level.totalWaves {
            waveTimer -= dt
            if waveTimer <= 0 || (currentWave > 0 && zombies.filter({ !$0.isHypnotized }).isEmpty && waveTimer < 9.0) {
                spawnNextWave()
            }
        } else if zombies.filter({ !$0.isHypnotized }).isEmpty {
            phase = .victory
            pendingAudioCues.append(.victory)
        }
    }

    public func spawnNextWave() {
        guard currentWave < level.totalWaves, !level.zombiePool.isEmpty else { return }
        currentWave += 1
        let wavesPerFlag = level.subMode == .endlessSurvival ? 2 : max(3, level.totalWaves / max(1, level.flags))
        let isFlagWave = (currentWave % wavesPerFlag == 0) || (currentWave == level.totalWaves)

        if isFlagWave {
            pendingAudioCues.append(.waveSiren)
            if level.mode == .survival {
                survivalFlagsCleared += 1
                if survivalFlagsCleared % 2 == 0 && level.offersOdysseyBuffDraft {
                    triggerOdysseyBuffDraft()
                }
            } else if level.offersOdysseyBuffDraft && currentWave == level.totalWaves / 2 {
                triggerOdysseyBuffDraft()
            }
        }

        let baseCount = 2 + currentWave / 2 + (isFlagWave ? 3 : 0) + (activeOdysseyBuffs.contains("buff_curse_titan_bounty") ? 2 : 0)
        let hpScale = 1.0 + Double(max(0, currentWave - 4)) * (level.mode == .odyssey || level.subMode == .endlessSurvival ? 0.14 : 0.05)

        if isFlagWave, let flagSpec = ZombieCatalog.spec("flag_zombie") {
            let r = pickValidRow(for: flagSpec)
            zombies.append(ZombieInstance(spec: flagSpec, row: r, xCol: 8.9, hpScale: hpScale))
        }

        for i in 0..<baseCount {
            let maxPoolIdx = min(level.zombiePool.count, max(1, (currentWave * level.zombiePool.count + level.totalWaves - 1) / max(1, level.totalWaves)))
            let pickId = level.zombiePool[nextRandomInt(maxPoolIdx)]
            guard let zSpec = ZombieCatalog.spec(pickId) else { continue }
            let r = pickValidRow(for: zSpec)
            let xOffset = 8.8 + Double(i) * 0.28 + nextRandomUnit() * 0.35
            zombies.append(ZombieInstance(spec: zSpec, row: r, xCol: xOffset, hpScale: hpScale))
        }

        if isFlagWave && level.scene == .night {
            for r in 0..<rows {
                for c in 0..<cols where grid[r][c].hasGrave {
                    if let amb = ZombieCatalog.spec(level.zombiePool.first ?? "conehead_zombie") {
                        zombies.append(ZombieInstance(spec: amb, row: r, xCol: Double(c) + 0.2, hpScale: hpScale))
                    }
                }
            }
        }

        waveTimer = isFlagWave ? 17.0 : 12.5
    }

    private func pickValidRow(for zSpec: ZombieSpec) -> Int {
        if zSpec.isAquatic {
            let waterRows = (0..<rows).filter { level.scene.isWaterRow($0) }
            if !waterRows.isEmpty { return waterRows[nextRandomInt(waterRows.count)] }
        }
        let landRows = (0..<rows).filter { !level.scene.isWaterRow($0) || !zSpec.isVehicle }
        if !landRows.isEmpty { return landRows[nextRandomInt(landRows.count)] }
        return nextRandomInt(rows)
    }


    // MARK: - Plant Updates, Combat, Projectiles, Zombies & Live Deck

    private func updatePlantsAndCells(dt: Double) {
        var seleneCount = 0
        for r in 0..<rows {
            for c in 0..<cols where grid[r][c].mainPlant?.specId == "ultimate_selene_cabbage" {
                seleneCount += 1
            }
        }
        let perSeleneHeal = activeOdysseyBuffs.contains("buff_selene_moonlight") ? 180.0 : 65.0
        let moonHealPerSec = Double(seleneCount) * perSeleneHeal
        if seleneCount > 0 && level.scene == .fog {
            fogClearedTimer = max(fogClearedTimer, 2.5)
        }

        for r in 0..<rows {
            for c in 0..<cols {
                if grid[r][c].scorchTimer > 0 {
                    grid[r][c].scorchTimer = max(0, grid[r][c].scorchTimer - dt)
                }
                if grid[r][c].radiationTimer > 0 {
                    grid[r][c].radiationTimer = max(0, grid[r][c].radiationTimer - dt)
                    if tick % 4 == 0 {
                        let radDPS = activeOdysseyBuffs.contains("buff_cob_fallout") ? 360.0 : 220.0
                        let radDmg = max(1, Int(radDPS * dt * 4.0))
                        let radTargetIds: [UUID] = zombies.compactMap { z in
                            guard !z.isHypnotized, z.hp > 0, z.row == r, abs(z.xCol - Double(c)) <= 1.2 else { return nil }
                            if let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return nil }
                            return z.id
                        }
                        for tid in radTargetIds {
                            if let liveIdx = zombies.firstIndex(where: { $0.id == tid }) {
                                damageZombie(index: liveIdx, rawDamage: radDmg, element: .ice, bypassShieldDoor: true)
                            }
                        }
                    }
                }

                if var carrier = grid[r][c].carrier {
                    if trainer.invinciblePlants {
                        carrier.hp = carrier.maxHP
                    }
                    grid[r][c].carrier = carrier
                }

                if var main = grid[r][c].mainPlant, let spec = PlantCatalog.spec(main.specId) {
                    if spec.id == "plantern" || spec.id == "lumos_starfruit" || spec.id == "ultimate_magnetar" {
                        if level.scene == .fog {
                            fogClearedTimer = max(fogClearedTimer, 2.0)
                        }
                    }
                    if main.berserkRemaining > 0 {
                        main.berserkRemaining = max(0, main.berserkRemaining - dt)
                    }
                    if main.berserkCooldown > 0 {
                        main.berserkCooldown = max(0, main.berserkCooldown - dt)
                    }

                    if trainer.invinciblePlants {
                        main.hp = main.maxHP
                    } else if tick % 15 == 0 {
                        let quarterSec = dt * 15.0
                        var regen = moonHealPerSec * quarterSec
                        if activeOdysseyBuffs.contains("buff_common_regen_soil") {
                            regen += Double(main.maxHP) * 0.03 * quarterSec
                        }
                        if spec.id == "ultimate_obsidian_tall_nut" || spec.id == "ultimate_obsidian_mine_nut" {
                            let obsRate = activeOdysseyBuffs.contains("buff_obsidian_aegis") ? 1200.0 : 120.0
                            regen += obsRate * quarterSec
                        }
                        if spec.id == "ultimate_spikesidian" && activeOdysseyBuffs.contains("buff_spike_resonance") {
                            regen += 800.0 * quarterSec
                        }
                        if regen >= 1.0 && main.hp < main.maxHP {
                            main.hp = min(main.maxHP, main.hp + Int(regen))
                        }
                    }

                    if spec.sunProduction > 0 && level.subMode != .iZombie {
                        let sunRateMul = activeOdysseyBuffs.contains("buff_solar_flare") ? 0.55 : 1.0
                        main.sunTimer -= dt
                        if main.sunTimer <= 0 {
                            main.sunTimer = max(3.5, spec.sunInterval * sunRateMul)
                            var produced = spec.sunProduction * max(1, main.stackCount)
                            if activeOdysseyBuffs.contains("buff_common_sun_boom") {
                                produced *= 2
                            }
                            spawnDrop(kind: .sun, value: produced, row: r, xCol: Double(c) + 0.25)
                            if spec.id == "marigold" || spec.id == "gold_cabbage" || spec.id == "gold_leaf" || spec.id == "ultimate_emerald_leaf" {
                                spawnDrop(kind: .goldCoin, value: 50, row: r, xCol: Double(c) + 0.45)
                            }
                        }
                    } else if spec.id == "marigold" && level.subMode != .iZombie {
                        main.sunTimer -= dt
                        if main.sunTimer <= 0 {
                            main.sunTimer = max(6.0, spec.sunInterval)
                            spawnDrop(kind: .goldCoin, value: 50, row: r, xCol: Double(c) + 0.35)
                        }
                    }

                    if spec.attackPattern != .none && spec.attackPattern != .torchAmplifier && spec.attackPattern != .instantBlast {
                        var speedMul = 1.0
                        if activeOdysseyBuffs.contains("buff_common_crit_fury") { speedMul *= 1.20 }
                        if main.berserkRemaining > 0 { speedMul *= 2.0 }
                        if spec.id == "ultimate_cherrizilla" && activeOdysseyBuffs.contains("buff_cherrizilla_blood") { speedMul *= 1.40 }
                        if (spec.id == "ultimate_cherry_gatling" || spec.id == "ultimate_doom_gatling") && activeOdysseyBuffs.contains("buff_cherry_barrage") {
                            speedMul *= 1.35
                        }
                        if spec.id == "ultimate_coblivion_cannon" && activeOdysseyBuffs.contains("buff_cob_double") {
                            speedMul *= 2.0
                        }
                        main.attackTimer -= dt * speedMul
                        if main.attackTimer <= 0 {
                            if executePlantAttack(inst: &main, spec: spec, row: r, col: c) {
                                main.attackTimer = max(0.18, spec.attackInterval)
                            } else {
                                main.attackTimer = 0.12
                            }
                        }
                    }
                    grid[r][c].mainPlant = main
                }

                if var sh = grid[r][c].shell, let shSpec = PlantCatalog.spec(sh.specId) {
                    if trainer.invinciblePlants {
                        sh.hp = sh.maxHP
                    } else if tick % 15 == 0 {
                        let quarterSec = dt * 15.0
                        var regen = moonHealPerSec * quarterSec
                        if activeOdysseyBuffs.contains("buff_common_regen_soil") {
                            regen += Double(sh.maxHP) * 0.03 * quarterSec
                        }
                        if regen >= 1.0 && sh.hp < sh.maxHP {
                            sh.hp = min(sh.maxHP, sh.hp + Int(regen))
                        }
                    }
                    if shSpec.attackPattern != .none {
                        let speedMul = (shSpec.id == "ultimate_mecha_pumpkin" && activeOdysseyBuffs.contains("buff_mecha_overdrive")) ? 2.0 : 1.0
                        sh.attackTimer -= dt * speedMul
                        if sh.attackTimer <= 0 {
                            if executePlantAttack(inst: &sh, spec: shSpec, row: r, col: c) {
                                sh.attackTimer = max(0.20, shSpec.attackInterval)
                            } else {
                                sh.attackTimer = 0.15
                            }
                        }
                    }
                    grid[r][c].shell = sh
                }
            }
        }
    }

    private func hasHostileInLane(_ row: Int, fromCol: Double, allowFlying: Bool = false) -> Bool {
        zombies.contains { z in
            guard !z.isHypnotized, z.hp > 0, z.row == row, z.xCol >= fromCol - 0.35 else { return false }
            if !allowFlying, let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return false }
            return true
        }
    }

    private func executePlantAttack(inst: inout PlantInstance, spec: PlantSpec, row: Int, col: Int) -> Bool {
        if spec.id == "magnet_shroom" || spec.id == "magnet_starfruit" {
            let magnetId = zombies.first { z in
                !z.isHypnotized && z.armorHP > 0 && abs(z.row - row) <= 2 && abs(z.xCol - Double(col)) <= 4.5 &&
                (ZombieCatalog.spec(z.specId)?.armorDrop ?? .none) != .none
            }?.id
            if let mid = magnetId, let zIdx = zombies.firstIndex(where: { $0.id == mid }),
               let zs = ZombieCatalog.spec(zombies[zIdx].specId) {
                let dropKind: DropKind = (zs.armorDrop == .footballHelmet) ? .footballHelmet : .ironBucket
                if spec.id == "magnet_shroom" {
                    zombies[zIdx].armorHP = 0
                } else {
                    zombies[zIdx].armorHP = max(0, zombies[zIdx].armorHP - 550)
                }
                spawnDrop(kind: dropKind, value: 1, row: zombies[zIdx].row, xCol: zombies[zIdx].xCol)
                pendingAudioCues.append(.shieldHit)
                if spec.id == "magnet_shroom" {
                    inst.volleyCount &+= 1
                    return true
                }
            } else if spec.id == "magnet_shroom" {
                return false
            }
        }

        var dmg = spec.damage
        if activeOdysseyBuffs.contains("buff_curse_titan_bounty") {
            dmg = Int(Double(dmg) * 1.75)
        }
        if activeOdysseyBuffs.contains("buff_common_crit_fury") && nextRandomUnit() < 0.35 {
            dmg = Int(Double(dmg) * 2.4)
        }

        let allowAir = (spec.id == "cactus" || spec.id == "cattail" || spec.id == "ice_cattail" ||
                        spec.id == "kelp_cattail" || spec.id == "fire_cattail" || spec.id == "starfruit" ||
                        spec.id == "magnet_starfruit" || spec.id == "lumos_starfruit" || spec.id == "ultimate_magnetar" ||
                        spec.element == .laser || spec.element == .iron)

        switch spec.attackPattern {
        case .none, .torchAmplifier, .instantBlast:
            return false

        case .straightSingle, .straightBurst:
            guard hasHostileInLane(row, fromCol: Double(col), allowFlying: allowAir) else { return false }
            inst.volleyCount &+= 1
            var shots = max(1, spec.shotsPerVolley * max(1, inst.stackCount))
            if (spec.id == "ultimate_cherry_gatling" || spec.id == "ultimate_doom_gatling") &&
                activeOdysseyBuffs.contains("buff_cherry_barrage") {
                shots *= 2
            }
            let pierce: Int
            if (spec.id == "ultimate_icicle_gatling" || spec.id == "ultimate_solar_gatling") &&
                activeOdysseyBuffs.contains("buff_icicle_pierce") {
                pierce = 99
            } else if spec.id == "ultimate_icicle_gatling" || spec.id == "ultimate_solar_gatling" || spec.id == "icicle_puff" {
                pierce = 3
            } else if spec.element == .laser || spec.id == "cactus" {
                pierce = 2
            } else {
                pierce = 1
            }

            for s in 0..<shots {
                let p = ProjectileInstance(
                    element: spec.element,
                    row: row,
                    xCol: Double(col) + 0.42 - Double(s) * 0.14,
                    vxColsPerSec: spec.element == .laser ? 7.8 : 4.8,
                    damage: max(1, dmg),
                    splashRadius: spec.splashRadiusTiles,
                    pierceRemaining: pierce
                )
                projectiles.append(p)
            }

            if spec.id == "ultimate_doom_gatling" {
                let doomPeriod = activeOdysseyBuffs.contains("buff_doom_noreload") ? 2 : 4
                if inst.volleyCount % doomPeriod == 0,
                   let frontZ = zombies.filter({ !$0.isHypnotized && $0.hp > 0 && $0.row == row && $0.xCol >= Double(col) }).min(by: { $0.xCol < $1.xCol }) {
                    dealAreaDamage(centerRow: row, centerCol: frontZ.xCol, radiusRows: 2, radiusCols: 2.5, damage: 1800, element: .doom)
                    visualBursts.append(VisualBurstEvent(kind: .doomExplosion, row: row, xCol: frontZ.xCol, label: "★机枪核爆"))
                    pendingAudioCues.append(.doomExplosion)
                }
            }
            return true

        case .threeLane:
            let anyLane = (-1...1).contains { dr in
                let nr = row + dr
                return nr >= 0 && nr < rows && hasHostileInLane(nr, fromCol: Double(col), allowFlying: allowAir)
            }
            guard anyLane else { return false }
            inst.volleyCount &+= 1
            let perLane = max(1, spec.shotsPerVolley / 3)
            for dr in -1...1 {
                let nr = row + dr
                guard nr >= 0, nr < rows else { continue }
                for s in 0..<perLane {
                    projectiles.append(ProjectileInstance(
                        element: spec.element,
                        row: nr,
                        xCol: Double(col) + 0.42 - Double(s) * 0.15,
                        vxColsPerSec: 4.8,
                        damage: max(1, dmg),
                        splashRadius: spec.splashRadiusTiles
                    ))
                }
            }
            return true

        case .starFiveWay:
            guard zombies.contains(where: { !$0.isHypnotized && $0.hp > 0 }) else { return false }
            inst.volleyCount &+= 1
            let isHomingStar = (spec.id == "magnet_starfruit" || spec.id == "ultimate_magnetar")
            let dirs: [(Double, Double)] = [
                (-4.2, 0.0),
                (0.0, -3.6),
                (0.0, 3.6),
                (3.6, -2.2),
                (3.6, 2.2)
            ]
            let pierce = spec.id == "ultimate_magnetar" ? 2 : 1
            for (vx, vy) in dirs {
                projectiles.append(ProjectileInstance(
                    element: spec.element,
                    row: row,
                    xCol: Double(col) + 0.35,
                    vxColsPerSec: vx,
                    vyRowsPerSec: vy,
                    damage: max(1, dmg),
                    splashRadius: spec.splashRadiusTiles,
                    pierceRemaining: pierce,
                    isHoming: isHomingStar
                ))
            }
            if spec.id == "ultimate_magnetar" {
                let meteorEvery = activeOdysseyBuffs.contains("buff_magnetar_meteor") ? 4 : 8
                if inst.volleyCount % meteorEvery == 0,
                   let tankiest = zombies.filter({ !$0.isHypnotized && $0.hp > 0 }).max(by: { $0.totalRemainingHP < $1.totalRemainingHP }) {
                    dealAreaDamage(centerRow: tankiest.row, centerCol: tankiest.xCol, radiusRows: 1, radiusCols: 1.5, damage: 1800, element: .starPlasma)
                    visualBursts.append(VisualBurstEvent(kind: .emeraldMeteor, row: tankiest.row, xCol: tankiest.xCol, label: "★群星陨落"))
                }
            }
            return true

        case .fumePierce:
            let maxRange = (spec.id == "ultimate_oblivion_shroom" || spec.id == "doom_fume_shroom") ? 6.2 : 4.6
            let fumeTargetIds: [UUID] = zombies.compactMap { z in
                guard !z.isHypnotized, z.hp > 0, z.row == row,
                      z.xCol >= Double(col) - 0.2, z.xCol <= Double(col) + maxRange else { return nil }
                if let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return nil }
                return z.id
            }
            guard !fumeTargetIds.isEmpty else { return false }
            inst.volleyCount &+= 1
            for tid in fumeTargetIds {
                if let zi = zombies.firstIndex(where: { $0.id == tid }) {
                    if spec.id == "ultimate_oblivion_shroom" {
                        zombies[zi].hp -= max(1, dmg)
                        if zombies[zi].hp <= 0 {
                            finalizeZombieDeath(at: zi)
                        }
                    } else {
                        damageZombie(index: zi, rawDamage: max(1, dmg), element: spec.element, bypassShieldDoor: true)
                    }
                }
            }
            if spec.id == "empress_hypno" && inst.volleyCount % 4 == 0,
               let bSpec = ZombieCatalog.spec("buckethead_zombie") {
                zombies.append(ZombieInstance(spec: bSpec, row: row, xCol: min(8.2, Double(col) + 0.8), isHypnotized: true))
                pendingAudioCues.append(.hypnosis)
            }
            return true

        case .gloomAround:
            let gloomTargetIds: [UUID] = zombies.compactMap { z in
                guard !z.isHypnotized, z.hp > 0,
                      abs(z.row - row) <= 1, abs(z.xCol - Double(col)) <= 1.65 else { return nil }
                if let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return nil }
                return z.id
            }
            guard !gloomTargetIds.isEmpty else { return false }
            inst.volleyCount &+= 1
            for _ in 0..<max(1, spec.shotsPerVolley) {
                for tid in gloomTargetIds {
                    if let zi = zombies.firstIndex(where: { $0.id == tid }) {
                        damageZombie(index: zi, rawDamage: max(1, dmg), element: spec.element, bypassShieldDoor: true)
                    }
                }
            }
            return true

        case .lobbed:
            guard hasHostileInLane(row, fromCol: Double(col), allowFlying: false) else { return false }
            inst.volleyCount &+= 1
            let count = max(1, spec.shotsPerVolley)
            for s in 0..<count {
                projectiles.append(ProjectileInstance(
                    element: spec.element,
                    row: row,
                    xCol: Double(col) + 0.35 - Double(s) * 0.18,
                    vxColsPerSec: 4.3,
                    damage: max(1, dmg),
                    splashRadius: spec.splashRadiusTiles,
                    isLobbed: true
                ))
            }
            return true

        case .homingFullMap:
            guard zombies.contains(where: { !$0.isHypnotized && $0.hp > 0 }) else { return false }
            inst.volleyCount &+= 1
            let count = max(1, spec.shotsPerVolley * max(1, inst.stackCount))
            for s in 0..<count {
                projectiles.append(ProjectileInstance(
                    element: spec.element,
                    row: row,
                    xCol: Double(col) + 0.35 - Double(s) * 0.12,
                    vxColsPerSec: 4.5,
                    damage: max(1, dmg),
                    splashRadius: spec.splashRadiusTiles,
                    isHoming: true
                ))
            }
            return true

        case .chompMelee:
            let reach = (spec.tier == .ultimate || spec.id == "chompzilla") ? 2.1 : 1.35
            guard let target = zombies
                .filter({ !$0.isHypnotized && $0.hp > 0 && $0.row == row && $0.xCol >= Double(col) - 0.35 && $0.xCol <= Double(col) + reach })
                .min(by: { $0.xCol < $1.xCol }) else {
                return false
            }
            inst.volleyCount &+= 1
            let targetX = target.xCol
            var dealt = 0
            if let zi = zombies.firstIndex(where: { $0.id == target.id }) {
                let beforeHP = zombies[zi].totalRemainingHP
                damageZombie(index: zi, rawDamage: max(1, dmg), element: spec.element, bypassShieldDoor: true)
                let afterHP = zombies.first(where: { $0.id == target.id })?.totalRemainingHP ?? 0
                dealt = max(dmg / 2, beforeHP - afterHP)
            }
            if spec.splashRadiusTiles > 0 {
                let splashIds = zombies.compactMap { z -> UUID? in
                    guard z.id != target.id, !z.isHypnotized, z.hp > 0,
                          abs(z.row - row) <= 1, abs(z.xCol - targetX) <= spec.splashRadiusTiles else { return nil }
                    return z.id
                }
                for sid in splashIds {
                    if let szi = zombies.firstIndex(where: { $0.id == sid }) {
                        damageZombie(index: szi, rawDamage: max(1, dmg / 2), element: spec.element, bypassShieldDoor: true)
                    }
                }
            }
            if spec.lifestealRatio > 0 {
                let lsMul = (spec.id == "ultimate_cherrizilla" && activeOdysseyBuffs.contains("buff_cherrizilla_blood")) ? 3.0 : 1.0
                let heal = max(50, Int(Double(dealt) * spec.lifestealRatio * lsMul))
                if spec.id == "ultimate_cherrizilla" && activeOdysseyBuffs.contains("buff_cherrizilla_blood") {
                    inst.maxHP = min(32_000, inst.maxHP + 150)
                }
                inst.hp = min(inst.maxHP, inst.hp + heal)
            }
            if spec.id == "ultimate_cherrizilla" && activeOdysseyBuffs.contains("buff_cherrizilla_nova") {
                dealLaneDamage(row: row, damage: 600, element: .cherry)
                visualBursts.append(VisualBurstEvent(kind: .flameWave, row: row, xCol: targetX, label: "★红莲震爆"))
            }
            if spec.id == "ultimate_garzilla" {
                let poisonIds = zombies.compactMap { z -> UUID? in
                    (!z.isHypnotized && z.hp > 0 && abs(z.row - row) <= 1 && abs(z.xCol - targetX) <= 1.8) ? z.id : nil
                }
                for pid in poisonIds {
                    if let pzi = zombies.firstIndex(where: { $0.id == pid }) {
                        zombies[pzi].poisonStacks = min(10, zombies[pzi].poisonStacks + 3)
                        zombies[pzi].poisonTimer = 6.0
                        let zRow = zombies[pzi].row
                        let candidates = [zRow - 1, zRow + 1].filter { nr in
                            nr >= 0 && nr < rows && level.scene.isWaterRow(nr) == level.scene.isWaterRow(zRow)
                        }
                        if !candidates.isEmpty {
                            zombies[pzi].row = candidates[nextRandomInt(candidates.count)]
                        }
                    }
                }
            }
            if spec.id == "potato_mine" {
                inst.hp = 0
                grid[row][col].mainPlant = nil
                pendingAudioCues.append(.cherryExplosion)
                return true
            }
            pendingAudioCues.append(.chomp)
            return true

        case .groundSpike:
            let spikeTargetIds: [UUID] = zombies.compactMap { z in
                guard !z.isHypnotized, z.hp > 0, z.row == row, abs(z.xCol - Double(col)) <= 0.68 else { return nil }
                if let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return nil }
                return z.id
            }
            guard !spikeTargetIds.isEmpty else { return false }
            inst.volleyCount &+= 1
            for tid in spikeTargetIds {
                guard let zi = zombies.firstIndex(where: { $0.id == tid }),
                      let zs = ZombieCatalog.spec(zombies[zi].specId) else { continue }
                if zs.isVehicle {
                    damageZombie(index: zi, rawDamage: 99_999, element: .doom, bypassShieldDoor: true)
                    if spec.id == "spikeweed" {
                        inst.hp = 0
                    } else if spec.id != "ultimate_spikesidian" {
                        inst.hp = max(1, inst.hp - 200)
                    }
                    continue
                }
                var spikeDmg = max(1, dmg)
                if spec.id == "ultimate_spikesidian" {
                    zombies[zi].armorHP = max(0, zombies[zi].armorHP - 180)
                    zombies[zi].bleedTimer = 4.0
                    zombies[zi].bleedDPS = activeOdysseyBuffs.contains("buff_spike_bleed") ? 180.0 : 90.0
                    if activeOdysseyBuffs.contains("buff_spike_bleed") {
                        spikeDmg += max(25, Int(Double(zombies[zi].maxHP + zombies[zi].maxArmorHP) * 0.035))
                        if zs.isGiant { spikeDmg *= 3 }
                    }
                }
                damageZombie(index: zi, rawDamage: spikeDmg, element: spec.element, bypassShieldDoor: true)
            }
            if inst.hp <= 0 {
                grid[row][col].mainPlant = nil
            }
            return true

        case .cobArtillery:
            guard let clusterTarget = zombies.filter({ !$0.isHypnotized && $0.hp > 0 }).max(by: { $0.totalRemainingHP < $1.totalRemainingHP }) else {
                return false
            }
            inst.volleyCount &+= 1
            let tRow = clusterTarget.row
            let tCol = max(0, min(cols - 1, Int(clusterTarget.xCol.rounded())))
            let salvos = (spec.id == "ultimate_coblivion_cannon" && activeOdysseyBuffs.contains("buff_cob_double")) ? 2 : 1
            for _ in 0..<salvos {
                triggerCobImpact(spec: spec, targetRow: tRow, targetCol: tCol, damage: max(1800, dmg))
            }
            return true

        case .umbrellaPulse:
            let radius = activeOdysseyBuffs.contains("buff_emerald_prism") ? 9.0 : 2.2
            let pulseIds: [UUID] = zombies.compactMap { z in
                (!z.isHypnotized && z.hp > 0 && abs(z.row - row) <= 1 && abs(z.xCol - Double(col)) <= radius) ? z.id : nil
            }
            inst.volleyCount &+= 1
            for pid in pulseIds {
                if let zi = zombies.firstIndex(where: { $0.id == pid }) {
                    zombies[zi].xCol = min(8.8, zombies[zi].xCol + 0.25)
                    if dmg > 0 {
                        damageZombie(index: zi, rawDamage: dmg, element: spec.element, bypassShieldDoor: true)
                    }
                }
            }
            if spec.id == "ultimate_emerald_leaf" || spec.id == "ultimate_ruby_leaf" {
                let meteorInterval = activeOdysseyBuffs.contains("buff_emerald_meteor") ? 3 : 5
                if inst.volleyCount % meteorInterval == 0,
                   let targetZ = zombies.filter({ !$0.isHypnotized && $0.hp > 0 }).max(by: { $0.totalRemainingHP < $1.totalRemainingHP }) {
                    let mElem: ProjectileElement = spec.id == "ultimate_ruby_leaf" ? .cherry : .starPlasma
                    dealAreaDamage(centerRow: targetZ.row, centerCol: targetZ.xCol, radiusRows: 1, radiusCols: 1.6, damage: 1200, element: mElem)
                    visualBursts.append(VisualBurstEvent(kind: .emeraldMeteor, row: targetZ.row, xCol: targetZ.xCol, label: spec.id == "ultimate_ruby_leaf" ? "★红莲星落" : "★翡翠星落"))
                    if level.subMode != .iZombie {
                        spawnDrop(kind: .goldCoin, value: 100, row: row, xCol: Double(col) + 0.3)
                    }
                }
            }
            return !pulseIds.isEmpty || spec.tier == .ultimate
        }
    }

    private func triggerCobImpact(spec: PlantSpec, targetRow: Int, targetCol: Int, damage: Int) {
        let rad = spec.splashRadiusTiles > 2.0 ? 2 : 1
        dealAreaDamage(centerRow: targetRow, centerCol: Double(targetCol), radiusRows: rad, radiusCols: max(1.6, spec.splashRadiusTiles), damage: damage, element: spec.element)
        if spec.id == "cryo_cob_cannon" || spec.id == "ultimate_coblivion_cannon" {
            freezeAllZombies(duration: 4.0, damage: 80)
        }
        if spec.id == "ultimate_coblivion_cannon" {
            let radDur = activeOdysseyBuffs.contains("buff_cob_fallout") ? 12.0 : 7.0
            for rr in max(0, targetRow - 1)...min(rows - 1, targetRow + 1) {
                for cc in max(0, targetCol - 1)...min(cols - 1, targetCol + 1) {
                    grid[rr][cc].radiationTimer = max(grid[rr][cc].radiationTimer, radDur)
                }
            }
        }
        visualBursts.append(VisualBurstEvent(
            kind: spec.element == .doom ? .doomExplosion : .iceNova,
            row: targetRow,
            xCol: Double(targetCol),
            label: "🚀 \(spec.name)"
        ))
        pendingAudioCues.append(.cobLaunch)
        pendingAudioCues.append(spec.element == .doom ? .doomExplosion : .cherryExplosion)
    }

    @discardableResult
    public func fireCobManual(fromRow: Int, fromCol: Int, targetRow: Int, targetCol: Int) -> Bool {
        guard fromRow >= 0, fromRow < rows, fromCol >= 0, fromCol < cols,
              targetRow >= 0, targetRow < rows, targetCol >= 0, targetCol < cols else {
            return false
        }
        guard var main = grid[fromRow][fromCol].mainPlant,
              let spec = PlantCatalog.spec(main.specId),
              spec.attackPattern == .cobArtillery else {
            return false
        }
        guard main.attackTimer <= 1.2 || trainer.noCooldown else {
            pendingAudioCues.append(.buzzer)
            return false
        }
        let salvos = (spec.id == "ultimate_coblivion_cannon" && activeOdysseyBuffs.contains("buff_cob_double")) ? 2 : 1
        for _ in 0..<salvos {
            triggerCobImpact(spec: spec, targetRow: targetRow, targetCol: targetCol, damage: max(1800, spec.damage))
        }
        main.attackTimer = trainer.noCooldown ? 0 : spec.attackInterval
        grid[fromRow][fromCol].mainPlant = main
        return true
    }

    private func updateProjectiles(dt: Double) {
        var counterShotsToAppend: [ProjectileInstance] = []

        for idx in projectiles.indices.reversed() {
            var proj = projectiles[idx]

            if proj.isHoming && !proj.isFromZombie {
                if let best = zombies
                    .filter({ !$0.isHypnotized && $0.hp > 0 && !proj.hitZombieIds.contains($0.id) })
                    .min(by: {
                        hypot($0.xCol - proj.xCol, Double($0.row) - (Double(proj.row) + proj.yOffsetRows)) <
                        hypot($1.xCol - proj.xCol, Double($1.row) - (Double(proj.row) + proj.yOffsetRows))
                    }) {
                    let curRowF = Double(proj.row) + proj.yOffsetRows
                    let dx = best.xCol - proj.xCol
                    let dy = Double(best.row) - curRowF
                    let dist = max(0.05, hypot(dx, dy))
                    let spd = 5.4
                    proj.vxColsPerSec = (dx / dist) * spd
                    proj.vyRowsPerSec = (dy / dist) * spd
                }
            }

            proj.xCol += proj.vxColsPerSec * dt
            proj.yOffsetRows += proj.vyRowsPerSec * dt

            let effectiveRow = Int((Double(proj.row) + proj.yOffsetRows).rounded())
            if proj.xCol < -0.6 || proj.xCol > 9.6 || effectiveRow < 0 || effectiveRow >= rows {
                projectiles.remove(at: idx)
                continue
            }

            // Roof slope occlusion for straight non-homing shots fired from columns 0..3
            if level.scene == .roof && !proj.isFromZombie && !proj.isLobbed && !proj.isHoming &&
                proj.element != .laser && proj.element != .bluePlasma && proj.originCol < 4 {
                let muzzleHeight = Self.roofElevation(atCol: Double(proj.originCol)) + 0.34
                let groundAtProj = Self.roofElevation(atCol: proj.xCol)
                if groundAtProj > muzzleHeight {
                    projectiles.remove(at: idx)
                    continue
                }
            }

            let tileCol = max(0, min(cols - 1, Int(proj.xCol.rounded())))

            if !proj.isFromZombie {
                // Torchwood, Blazing, Cherry & Squash Torchwood amplification
                if let mp = grid[effectiveRow][tileCol].mainPlant,
                   (mp.specId == "torchwood" || mp.specId == "blazing_torchwood" || mp.specId == "cherry_torchwood" || mp.specId == "squash_torchwood"),
                   !proj.passedTorchIds.contains(mp.id) {
                    proj.passedTorchIds.insert(mp.id)
                    if proj.element == .normal {
                        switch mp.specId {
                        case "blazing_torchwood":
                            proj.element = .bluePlasma
                            proj.damage = Int(Double(proj.damage) * 3.0)
                            proj.splashRadius = max(proj.splashRadius, 0.85)
                            proj.pierceRemaining = max(proj.pierceRemaining, 2)
                        case "cherry_torchwood":
                            proj.element = .cherry
                            proj.damage = Int(Double(proj.damage) * 2.2)
                            proj.splashRadius = max(proj.splashRadius, 1.0)
                        case "squash_torchwood":
                            proj.element = .fire
                            proj.damage = Int(Double(proj.damage) * 2.5)
                            proj.splashRadius = max(proj.splashRadius, 1.1)
                        default:
                            proj.element = .fire
                            proj.damage = Int(Double(proj.damage) * 2.0)
                            proj.splashRadius = max(proj.splashRadius, 0.75)
                        }
                    } else if proj.element == .ice {
                        proj.element = .normal
                    } else if proj.element == .fire && mp.specId == "blazing_torchwood" {
                        proj.element = .bluePlasma
                        proj.damage = Int(Double(proj.damage) * 1.6)
                        proj.pierceRemaining = max(proj.pierceRemaining, 2)
                    }
                }

                // Emerald / Ruby Leaf UUID-deduplicated prism refraction
                if let mp = grid[effectiveRow][tileCol].mainPlant,
                   (mp.specId == "ultimate_emerald_leaf" || mp.specId == "ultimate_ruby_leaf"),
                   !proj.refractedUmbrellaIds.contains(mp.id) {
                    proj.refractedUmbrellaIds.insert(mp.id)
                    let mult = activeOdysseyBuffs.contains("buff_emerald_prism") ? 2.2 : 1.6
                    proj.damage = max(1, Int(Double(proj.damage) * mult))
                    if level.scene == .roof {
                        proj.isLobbed = true
                    }
                }

                // Zombie collision check
                let allowFlyingHit = proj.isHoming || proj.element == .starPlasma || proj.element == .laser || proj.element == .iron
                if let hitIdx = zombies.firstIndex(where: { z in
                    guard !z.isHypnotized, z.hp > 0, !proj.hitZombieIds.contains(z.id),
                          z.row == effectiveRow, abs(z.xCol - proj.xCol) <= 0.42 else { return false }
                    if !allowFlyingHit, let zs = ZombieCatalog.spec(z.specId), zs.isFlying { return false }
                    return true
                }) {
                    let hitZ = zombies[hitIdx]
                    proj.hitZombieIds.insert(hitZ.id)
                    let hitX = hitZ.xCol
                    let bypassShield = proj.isLobbed || proj.element == .laser || proj.element == .doom || proj.element == .spore
                    damageZombie(index: hitIdx, rawDamage: proj.damage, element: proj.element, bypassShieldDoor: bypassShield)

                    if proj.element == .solar && level.subMode != .iZombie && nextRandomUnit() < 0.22 {
                        spawnDrop(kind: .sun, value: 25, row: effectiveRow, xCol: hitX)
                    }
                    if proj.splashRadius > 0.1 {
                        let splashTargetIds = zombies.compactMap { z -> UUID? in
                            guard z.id != hitZ.id, !z.isHypnotized, z.hp > 0,
                                  abs(z.row - effectiveRow) <= 1, abs(z.xCol - hitX) <= proj.splashRadius else { return nil }
                            return z.id
                        }
                        for sid in splashTargetIds {
                            if let szi = zombies.firstIndex(where: { $0.id == sid }) {
                                damageZombie(index: szi, rawDamage: max(1, proj.damage / 2), element: proj.element, bypassShieldDoor: true)
                            }
                        }
                        if proj.element == .cherry {
                            healCherrySymbiosisPlants(centerRow: effectiveRow, centerCol: hitX, radiusRows: 1, radiusCols: proj.splashRadius)
                        }
                    }
                    pendingAudioCues.append(.hitSplat)
                    proj.pierceRemaining -= 1
                    if proj.pierceRemaining <= 0 {
                        projectiles.remove(at: idx)
                    } else {
                        projectiles[idx] = proj
                    }
                    continue
                }
            } else {
                // Enemy zombie projectile: check 3x3 Umbrella deflection first
                var deflectedById: String? = nil
                for ur in max(0, effectiveRow - 1)...min(rows - 1, effectiveRow + 1) {
                    for uc in max(0, tileCol - 1)...min(cols - 1, tileCol + 1) {
                        if let ump = grid[ur][uc].mainPlant?.specId,
                           (ump == "umbrella_leaf" || ump == "gold_leaf" || ump == "ultimate_emerald_leaf" || ump == "ultimate_ruby_leaf") {
                            deflectedById = ump
                            break
                        }
                    }
                    if deflectedById != nil { break }
                }
                if let ump = deflectedById {
                    if ump == "ultimate_emerald_leaf" || ump == "ultimate_ruby_leaf" {
                        counterShotsToAppend.append(ProjectileInstance(
                            element: ump == "ultimate_ruby_leaf" ? .cherry : .starPlasma,
                            row: effectiveRow,
                            xCol: proj.xCol,
                            vxColsPerSec: 5.5,
                            damage: 320,
                            splashRadius: 1.0,
                            isHoming: true
                        ))
                    }
                    projectiles.remove(at: idx)
                    continue
                }

                let cell = grid[effectiveRow][tileCol]
                let isFlatGroundSpikeOnly = !proj.isLobbed && cell.shell == nil &&
                    (cell.mainPlant.flatMap { PlantCatalog.spec($0.specId)?.attackPattern == .groundSpike } ?? false)
                if !isFlatGroundSpikeOnly && (cell.mainPlant != nil || cell.shell != nil || cell.carrier != nil) {
                    if abs(proj.xCol - Double(tileCol)) <= 0.42 {
                        damageCellPlants(
                            row: effectiveRow,
                            col: tileCol,
                            rawDamage: proj.damage,
                            isCrush: false,
                            isCherryShot: proj.element == .cherry,
                            attackerZombieIndex: nil
                        )
                        projectiles.remove(at: idx)
                        continue
                    }
                }
            }

            projectiles[idx] = proj
        }

        if !counterShotsToAppend.isEmpty {
            projectiles.append(contentsOf: counterShotsToAppend)
        }
    }

    private func updateZombies(dt: Double) {
        let stepIds: [UUID] = zombies.reversed().map(\.id)

        for zid in stepIds {
            guard var zi = zombies.firstIndex(where: { $0.id == zid }) else { continue }
            guard let zSpec = ZombieCatalog.spec(zombies[zi].specId) else {
                zombies.remove(at: zi)
                continue
            }

            if zombies[zi].freezeTimer > 0 { zombies[zi].freezeTimer = max(0, zombies[zi].freezeTimer - dt) }
            if zombies[zi].chillTimer > 0 { zombies[zi].chillTimer = max(0, zombies[zi].chillTimer - dt) }
            if zombies[zi].butterTimer > 0 { zombies[zi].butterTimer = max(0, zombies[zi].butterTimer - dt) }
            if zombies[zi].enflamedTimer > 0 { zombies[zi].enflamedTimer = max(0, zombies[zi].enflamedTimer - dt) }
            if zombies[zi].smashCooldown > 0 { zombies[zi].smashCooldown = max(0, zombies[zi].smashCooldown - dt) }

            if zombies[zi].poisonTimer > 0 {
                zombies[zi].poisonTimer = max(0, zombies[zi].poisonTimer - dt)
                if tick % 15 == 0 {
                    let pdmg = max(5, zombies[zi].poisonStacks * 18)
                    damageZombie(index: zi, rawDamage: pdmg, element: .spore, bypassShieldDoor: true)
                    guard let refreshed = zombies.firstIndex(where: { $0.id == zid }) else { continue }
                    zi = refreshed
                }
            }

            if zombies[zi].bleedTimer > 0 {
                zombies[zi].bleedTimer = max(0, zombies[zi].bleedTimer - dt)
                if tick % 12 == 0 {
                    let bdmg = max(5, Int(zombies[zi].bleedDPS * dt * 12.0))
                    damageZombie(index: zi, rawDamage: bdmg, element: .doom, bypassShieldDoor: true)
                    guard let refreshed = zombies.firstIndex(where: { $0.id == zid }) else { continue }
                    zi = refreshed
                }
            }

            // Gargantuar throws Imp below 50% HP
            if zSpec.isGiant && !zombies[zi].isHypnotized && !zombies[zi].hasThrownImp &&
                zombies[zi].hp <= zombies[zi].maxHP / 2 && zombies[zi].xCol > 3.5 {
                zombies[zi].hasThrownImp = true
                if let impSpec = ZombieCatalog.spec("imp") {
                    zombies.append(ZombieInstance(spec: impSpec, row: zombies[zi].row, xCol: max(1.8, zombies[zi].xCol - 3.0)))
                }
                guard let refreshed = zombies.firstIndex(where: { $0.id == zid }) else { continue }
                zi = refreshed
            }

            // Hypnotized zombie marches right and fights hostile zombies
            if zombies[zi].isHypnotized {
                let myRow = zombies[zi].row
                let myX = zombies[zi].xCol
                if let foeId = zombies.first(where: { !$0.isHypnotized && $0.hp > 0 && $0.row == myRow && abs($0.xCol - myX) <= 0.55 })?.id {
                    let bite = max(1, Int(Double(zSpec.biteDPS) * dt))
                    if let foeIdx = zombies.firstIndex(where: { $0.id == foeId }) {
                        let foeSpec = ZombieCatalog.spec(zombies[foeIdx].specId)
                        let foeBite = max(1, Int(Double(foeSpec?.biteDPS ?? 100) * dt))
                        damageZombie(index: foeIdx, rawDamage: bite, element: .normal, bypassShieldDoor: true)
                        if let selfIdx = zombies.firstIndex(where: { $0.id == zid }) {
                            zombies[selfIdx].hp -= foeBite
                            if zombies[selfIdx].hp <= 0 {
                                zombies.remove(at: selfIdx)
                            }
                        }
                    }
                } else {
                    if zombies[zi].freezeTimer <= 0 && zombies[zi].butterTimer <= 0 {
                        zombies[zi].xCol += zSpec.speedTilesPerSec * dt
                    }
                    if zombies[zi].xCol > 9.4 {
                        zombies.remove(at: zi)
                    }
                }
                continue
            }

            let immobilized = (zombies[zi].freezeTimer > 0 || zombies[zi].butterTimer > 0)

            // Ranged fusion / catapult zombies fire projectiles at plants
            if !immobilized && zSpec.rangedDamage > 0 && zombies[zi].xCol <= 8.5 {
                zombies[zi].rangedTimer -= dt
                if zombies[zi].rangedTimer <= 0 {
                    zombies[zi].rangedTimer = zSpec.rangedInterval
                    let rowHasPlant = (0..<cols).contains { c in
                        Double(c) < zombies[zi].xCol &&
                        (grid[zombies[zi].row][c].mainPlant != nil || grid[zombies[zi].row][c].shell != nil || grid[zombies[zi].row][c].carrier != nil)
                    }
                    if rowHasPlant {
                        projectiles.append(ProjectileInstance(
                            element: zSpec.rangedElement,
                            isFromZombie: true,
                            row: zombies[zi].row,
                            xCol: zombies[zi].xCol - 0.25,
                            vxColsPerSec: -4.2,
                            damage: zSpec.rangedDamage,
                            isLobbed: zSpec.id == "catapult_zombie"
                        ))
                    }
                }
            }

            var engagedPlant = false
            let frontCol = Int((zombies[zi].xCol - 0.15).rounded())
            if !immobilized && frontCol >= 0 && frontCol < cols {
                let cell = grid[zombies[zi].row][frontCol]
                let mainSpec = cell.mainPlant.flatMap { PlantCatalog.spec($0.specId) }
                let blocksAir = mainSpec?.blocksVaultAndAir ?? false
                let isGroundSpike = mainSpec?.attackPattern == .groundSpike

                let canInteractWithCell: Bool
                if zSpec.isFlying {
                    canInteractWithCell = blocksAir
                } else if isGroundSpike && cell.shell == nil {
                    canInteractWithCell = false
                } else {
                    canInteractWithCell = (cell.shell != nil || cell.mainPlant != nil || cell.carrier != nil)
                }

                if canInteractWithCell && abs(zombies[zi].xCol - Double(frontCol) - 0.25) <= 0.42 {
                    if zSpec.canVault && !zombies[zi].hasVaulted {
                        zombies[zi].hasVaulted = true
                        if !blocksAir {
                            zombies[zi].xCol = max(-0.2, Double(frontCol) - 0.55)
                        } else {
                            pendingAudioCues.append(.shieldHit)
                        }
                    } else if zSpec.isGiant || zSpec.isVehicle {
                        engagedPlant = true
                        if zombies[zi].smashCooldown <= 0 {
                            zombies[zi].smashCooldown = zSpec.isGiant ? 1.45 : 0.55
                            damageCellPlants(
                                row: zombies[zi].row,
                                col: frontCol,
                                rawDamage: zSpec.biteDPS,
                                isCrush: true,
                                isCherryShot: false,
                                attackerZombieIndex: zi
                            )
                            if let liveIdx = zombies.firstIndex(where: { $0.id == zid }) {
                                zi = liveIdx
                                let stillBlocked = (grid[zombies[zi].row][frontCol].mainPlant.flatMap({ PlantCatalog.spec($0.specId)?.antiCrush }) ?? false) ||
                                                   (grid[zombies[zi].row][frontCol].shell.flatMap({ PlantCatalog.spec($0.specId)?.antiCrush }) ?? false) ||
                                                   trainer.invinciblePlants
                                if zSpec.isVehicle && stillBlocked {
                                    zombies[zi].xCol = min(8.8, zombies[zi].xCol + 0.42)
                                }
                            } else {
                                continue
                            }
                        }
                    } else {
                        engagedPlant = true
                        let biteRaw = max(1, Int((Double(zSpec.biteDPS) * dt).rounded(.up)))
                        damageCellPlants(
                            row: zombies[zi].row,
                            col: frontCol,
                            rawDamage: biteRaw,
                            isCrush: false,
                            isCherryShot: false,
                            attackerZombieIndex: zi
                        )
                        guard let liveIdx = zombies.firstIndex(where: { $0.id == zid }) else { continue }
                        zi = liveIdx
                    }
                }
            }

            if !immobilized && !engagedPlant {
                var spd = zSpec.speedTilesPerSec
                if (zSpec.id == "newspaper_zombie" || zSpec.id == "gatling_newspaper_zombie") && zombies[zi].armorHP <= 0 {
                    spd *= 2.1
                }
                if zombies[zi].chillTimer > 0 { spd *= 0.5 }
                if activeOdysseyBuffs.contains("buff_curse_titan_bounty") { spd *= 1.18 }
                zombies[zi].xCol -= spd * dt
            }

            if zombies[zi].xCol <= -0.25 {
                let r = zombies[zi].row
                if level.subMode == .iZombie {
                    if brainsRemaining[r] {
                        brainsRemaining[r] = false
                        sun = min(99_990, sun + 75)
                        pendingAudioCues.append(.chomp)
                    }
                    zombies.remove(at: zi)
                    if !brainsRemaining.contains(true) {
                        phase = .victory
                        pendingAudioCues.append(.victory)
                    }
                } else if lawnMowersAvailable[r] {
                    lawnMowersAvailable[r] = false
                    let mowIds = zombies.compactMap { z -> UUID? in
                        (!z.isHypnotized && z.row == r) ? z.id : nil
                    }
                    for mid in mowIds {
                        if let mzi = zombies.firstIndex(where: { $0.id == mid }) {
                            zombies.remove(at: mzi)
                            totalZombiesDefeated += 1
                        }
                    }
                    visualBursts.append(VisualBurstEvent(kind: .flameWave, row: r, xCol: 2.0, label: "🚜 小推车清场"))
                    pendingAudioCues.append(.cherryExplosion)
                } else {
                    phase = .defeat
                    pendingAudioCues.append(.defeat)
                    return
                }
            }
        }

        if level.subMode == .iZombie && phase == .running && brainsRemaining.contains(true) {
            let anyFriendlyZombie = zombies.contains { !$0.isHypnotized && $0.hp > 0 }
            let minZombieCost = seedDeck.compactMap { ZombieCatalog.spec($0)?.iZombieSunCost }.min() ?? 50
            if !anyFriendlyZombie && !trainer.infiniteSun && sun < minZombieCost {
                phase = .defeat
                pendingAudioCues.append(.defeat)
            }
        }
    }

    public func damageCellPlants(
        row: Int,
        col: Int,
        rawDamage: Int,
        isCrush: Bool,
        isCherryShot: Bool,
        attackerZombieIndex: Int?
    ) {
        guard row >= 0, row < rows, col >= 0, col < cols else { return }

        if isCherryShot, var main = grid[row][col].mainPlant,
           (main.specId == "cherry_nut" || main.specId == "super_cherry_shooter" ||
            main.specId == "ultimate_cherry_gatling" || main.specId == "ultimate_cherrizilla") {
            main.hp = min(main.maxHP, main.hp + 250)
            grid[row][col].mainPlant = main
            return
        }

        if trainer.invinciblePlants {
            if let targetSpecId = grid[row][col].shell?.specId ?? grid[row][col].mainPlant?.specId,
               let sp = PlantCatalog.spec(targetSpecId) {
                applyPlantCounterEffects(spec: sp, row: row, col: col, attackerZombieIndex: attackerZombieIndex)
            }
            return
        }

        let innerMainSpec = grid[row][col].mainPlant.flatMap { PlantCatalog.spec($0.specId) }
        let innerAntiCrush = innerMainSpec?.antiCrush ?? false

        if var sh = grid[row][col].shell, let shSpec = PlantCatalog.spec(sh.specId) {
            var applied = rawDamage
            if isCrush {
                if shSpec.antiCrush || innerAntiCrush {
                    applied = min(applied, shSpec.damageCapPerHit ?? 400)
                } else {
                    applied = max(applied, sh.hp)
                }
            } else if let cap = shSpec.damageCapPerHit {
                applied = min(applied, cap)
            }
            if activeOdysseyBuffs.contains("buff_common_regen_soil") && sh.maxHP >= 4000 {
                applied = max(1, Int(Double(applied) * 0.75))
            }
            sh.hp -= applied
            applyPlantCounterEffects(spec: shSpec, row: row, col: col, attackerZombieIndex: attackerZombieIndex)
            if sh.hp <= 0 {
                grid[row][col].shell = nil
            } else {
                grid[row][col].shell = sh
            }
            return
        }

        if var main = grid[row][col].mainPlant, let mainSpec = PlantCatalog.spec(main.specId) {
            var applied = rawDamage
            if isCrush && !mainSpec.antiCrush {
                applied = max(applied, 99_999)
            }
            if let cap = mainSpec.damageCapPerHit {
                let effectiveCap: Int
                if (mainSpec.id == "ultimate_obsidian_tall_nut" || mainSpec.id == "ultimate_obsidian_mine_nut") &&
                    activeOdysseyBuffs.contains("buff_obsidian_immortal") {
                    effectiveCap = 100
                } else {
                    effectiveCap = cap
                }
                applied = min(applied, effectiveCap)
            }
            if activeOdysseyBuffs.contains("buff_common_regen_soil") && main.maxHP >= 4000 {
                applied = max(1, Int(Double(applied) * 0.75))
            }

            // Neighboring Obsidian Tall-nut / Mine-nut Aegis 85% share
            if mainSpec.id != "ultimate_obsidian_tall_nut" && mainSpec.id != "ultimate_obsidian_mine_nut" &&
                activeOdysseyBuffs.contains("buff_obsidian_aegis") {
                let hasAdjacentObsidian = [col - 1, col + 1].contains { nc in
                    guard nc >= 0, nc < cols, let nm = grid[row][nc].mainPlant else { return false }
                    return nm.specId == "ultimate_obsidian_tall_nut" || nm.specId == "ultimate_obsidian_mine_nut"
                }
                if hasAdjacentObsidian {
                    let redirected = Int(Double(applied) * 0.85)
                    applied = max(1, applied - redirected)
                    distributeObsidianNetworkDamage(totalCapped: min(redirected, 100))
                }
            }

            if mainSpec.id == "ultimate_obsidian_tall_nut" || mainSpec.id == "ultimate_obsidian_mine_nut" {
                distributeObsidianNetworkDamage(totalCapped: applied)
                applyPlantCounterEffects(spec: mainSpec, row: row, col: col, attackerZombieIndex: attackerZombieIndex)
                return
            }

            if level.subMode == .iZombie && mainSpec.sunProduction > 0 && tick % 12 == 0 {
                sun = min(99_990, sun + 25)
            }

            if main.berserkRemaining > 0 {
                main.hp = max(1, main.hp - applied)
                grid[row][col].mainPlant = main
                applyPlantCounterEffects(spec: mainSpec, row: row, col: col, attackerZombieIndex: attackerZombieIndex)
                return
            }

            main.hp -= applied

            if mainSpec.id == "potato_nut" {
                if main.potatoMineThresholdStage == 0 && main.hp <= 2700 {
                    main.potatoMineThresholdStage = 1
                    dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 0, radiusCols: 1.2, damage: 500, element: .doom)
                    visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col), label: "🥔反甲地雷"))
                    pendingAudioCues.append(.cherryExplosion)
                } else if main.potatoMineThresholdStage <= 1 && main.hp <= 1300 {
                    main.potatoMineThresholdStage = 2
                    dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 0, radiusCols: 1.2, damage: 500, element: .doom)
                    visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col), label: "🥔二段地雷"))
                    pendingAudioCues.append(.cherryExplosion)
                }
            }

            if mainSpec.id == "ultimate_cherrizilla" && main.hp <= 0 && main.berserkCooldown <= 0 {
                main.hp = 1
                main.berserkRemaining = 5.0
                main.berserkCooldown = 30.0
                main.hasTriggeredBerserk = true
                grid[row][col].mainPlant = main
                visualBursts.append(VisualBurstEvent(kind: .fusionUltimateGold, row: row, xCol: Double(col), label: "🔥战神不屈狂暴"))
                pendingAudioCues.append(.fusionUltimate)
                applyPlantCounterEffects(spec: mainSpec, row: row, col: col, attackerZombieIndex: attackerZombieIndex)
                return
            }

            applyPlantCounterEffects(spec: mainSpec, row: row, col: col, attackerZombieIndex: attackerZombieIndex)

            if main.hp <= 0 {
                grid[row][col].mainPlant = nil
                if level.subMode == .iZombie && mainSpec.sunProduction > 0 {
                    sun = min(99_990, sun + 150)
                }
                triggerPlantDeathEffects(spec: mainSpec, row: row, col: col)
            } else {
                grid[row][col].mainPlant = main
            }
            return
        }

        if var car = grid[row][col].carrier {
            car.hp -= rawDamage
            if car.hp <= 0 {
                grid[row][col].carrier = nil
            } else {
                grid[row][col].carrier = car
            }
        }
    }

    private func distributeObsidianNetworkDamage(totalCapped: Int) {
        guard totalCapped > 0 else { return }
        var coords: [(r: Int, c: Int, hp: Int)] = []
        for r in 0..<rows {
            for c in 0..<cols {
                if let m = grid[r][c].mainPlant,
                   (m.specId == "ultimate_obsidian_tall_nut" || m.specId == "ultimate_obsidian_mine_nut"),
                   m.hp > 0 {
                    coords.append((r, c, m.hp))
                }
            }
        }
        guard !coords.isEmpty else { return }
        coords.sort { a, b in
            if a.hp != b.hp { return a.hp > b.hp }
            if a.r != b.r { return a.r < b.r }
            return a.c < b.c
        }
        let n = coords.count
        let quotient = totalCapped / n
        let remainder = totalCapped % n

        for (idx, item) in coords.enumerated() {
            let share = quotient + (idx < remainder ? 1 : 0)
            guard share > 0, var m = grid[item.r][item.c].mainPlant else { continue }
            m.hp -= share
            if m.hp <= 0 {
                grid[item.r][item.c].mainPlant = nil
            } else {
                grid[item.r][item.c].mainPlant = m
                if m.specId == "ultimate_obsidian_mine_nut" && nextRandomUnit() < 0.35 {
                    dealAreaDamage(centerRow: item.r, centerCol: Double(item.c), radiusRows: 1, radiusCols: 1.4, damage: 500, element: .doom)
                }
            }
        }
    }

    private func applyPlantCounterEffects(spec: PlantSpec, row: Int, col: Int, attackerZombieIndex: Int?) {
        guard let initZi = attackerZombieIndex, initZi >= 0, initZi < zombies.count else { return }
        let attackerId = zombies[initZi].id

        if spec.reflectDamage > 0 {
            var refl = spec.reflectDamage
            if (spec.id == "ultimate_obsidian_tall_nut" || spec.id == "ultimate_obsidian_mine_nut") &&
                activeOdysseyBuffs.contains("buff_obsidian_aegis") {
                refl *= 2
            }
            if let zi = zombies.firstIndex(where: { $0.id == attackerId }) {
                damageZombie(index: zi, rawDamage: refl, element: spec.element, bypassShieldDoor: true)
            }
        }

        guard let zi = zombies.firstIndex(where: { $0.id == attackerId }) else { return }

        if spec.id == "sun_nut" && level.subMode != .iZombie && nextRandomUnit() < 0.25 {
            spawnDrop(kind: .sun, value: 15, row: row, xCol: Double(col) + 0.25)
        }

        if spec.id == "garlic" || spec.id == "ultimate_garzilla" {
            zombies[zi].poisonStacks = min(10, zombies[zi].poisonStacks + (spec.id == "ultimate_garzilla" ? 3 : 1))
            zombies[zi].poisonTimer = 6.0
            let candidates = [row - 1, row + 1].filter { nr in
                nr >= 0 && nr < rows && level.scene.isWaterRow(nr) == level.scene.isWaterRow(row)
            }
            if let newRow = candidates.isEmpty ? nil : candidates[nextRandomInt(candidates.count)] {
                zombies[zi].row = newRow
            }
        }

        if spec.id == "hypno_shroom" && level.subMode != .iZombie && !ZombieCatalog.spec(zombies[zi].specId)!.isVehicle {
            zombies[zi].isHypnotized = true
            pendingAudioCues.append(.hypnosis)
            grid[row][col].mainPlant = nil
        } else if spec.id == "hypno_nut" && level.subMode != .iZombie && !ZombieCatalog.spec(zombies[zi].specId)!.isVehicle && nextRandomUnit() < 0.24 {
            zombies[zi].isHypnotized = true
            pendingAudioCues.append(.hypnosis)
        }
    }

    private func triggerPlantDeathEffects(spec: PlantSpec, row: Int, col: Int) {
        switch spec.id {
        case "potato_mine", "potato_nut":
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 0, radiusCols: 1.3, damage: 1800, element: .doom)
            visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.cherryExplosion)
        case "cherry_nut", "cherry_chomper", "ultimate_cherrizilla":
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 1, radiusCols: 1.6, damage: 1800, element: .cherry)
            visualBursts.append(VisualBurstEvent(kind: .cherryExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.cherryExplosion)
        case "sun_nut":
            if level.subMode != .iZombie {
                spawnDrop(kind: .sun, value: 50, row: row, xCol: Double(col))
            }
        case "glacier_tall_nut":
            freezeAllZombies(duration: 4.0, damage: 60)
            pendingAudioCues.append(.iceFreeze)
        case "flame_tall_nut":
            dealLaneDamage(row: row, damage: 1800, element: .fire)
            pendingAudioCues.append(.jalapenoFire)
        case "iron_doom_shroom":
            dealAreaDamage(centerRow: row, centerCol: Double(col), radiusRows: 2, radiusCols: 2.5, damage: 1800, element: .doom)
            visualBursts.append(VisualBurstEvent(kind: .doomExplosion, row: row, xCol: Double(col)))
            pendingAudioCues.append(.doomExplosion)
        case "tangle_kelp":
            let kelpIds = zombies.compactMap { z -> UUID? in
                (!z.isHypnotized && z.row == row && abs(z.xCol - Double(col)) <= 1.1) ? z.id : nil
            }
            if let firstId = kelpIds.first, let kzi = zombies.firstIndex(where: { $0.id == firstId }) {
                damageZombie(index: kzi, rawDamage: 99_999, element: .kelp, bypassShieldDoor: true)
            }
        default:
            break
        }
    }

    public func damageZombie(index: Int, rawDamage: Int, element: ProjectileElement, bypassShieldDoor: Bool = false) {
        guard index >= 0, index < zombies.count else { return }
        guard let zSpec = ZombieCatalog.spec(zombies[index].specId) else { return }

        if trainer.oneHitKill && !zombies[index].isHypnotized {
            zombies[index].armorHP = 0
            zombies[index].hp = 0
            finalizeZombieDeath(at: index)
            return
        }

        if element == .hypno && level.subMode != .iZombie && !zSpec.isVehicle && !zSpec.isGiant && nextRandomUnit() < 0.28 {
            zombies[index].isHypnotized = true
            pendingAudioCues.append(.hypnosis)
            return
        }

        var dmg = max(1, rawDamage)

        // Elemental Fusion Reactions: Cryo-Shatter, Thermal Shock & Melt
        switch element {
        case .ice:
            if zombies[index].enflamedTimer > 0 {
                dmg = Int(Double(dmg) * 1.8) + 60
                zombies[index].enflamedTimer = 0
            }
            if zombies[index].freezeTimer > 0 {
                let mult = activeOdysseyBuffs.contains("buff_icicle_pierce") ? 12 : 4
                dmg *= mult
            }
            zombies[index].chillTimer = max(zombies[index].chillTimer, 5.0)
            zombies[index].cryoPoints += 34
            if zombies[index].cryoPoints >= 100 {
                zombies[index].cryoPoints = 0
                zombies[index].freezeTimer = max(zombies[index].freezeTimer, 3.2)
            }
        case .fire, .bluePlasma:
            if zombies[index].freezeTimer > 0 {
                dmg = Int(Double(dmg) * 2.5) + 120
                zombies[index].freezeTimer = 0
                zombies[index].chillTimer = 0
            } else if zombies[index].chillTimer > 0 {
                dmg = Int(Double(dmg) * 1.5) + 40
                zombies[index].chillTimer = 0
            }
            zombies[index].enflamedTimer = 4.5
        case .butterKernel:
            if nextRandomUnit() < 0.35 {
                zombies[index].butterTimer = max(zombies[index].butterTimer, 3.2)
            }
        case .kelp:
            zombies[index].tangleStacks += 1
            zombies[index].chillTimer = max(zombies[index].chillTimer, 3.0)
            if level.scene.isWaterRow(zombies[index].row) && !zSpec.isGiant && (zombies[index].tangleStacks >= 3 || rawDamage >= 1000) {
                dmg = max(dmg, 99_999)
            } else {
                dmg += max(15, Int(Double(zombies[index].maxHP) * 0.04))
            }
        case .spore:
            zombies[index].poisonStacks = min(10, zombies[index].poisonStacks + 1)
            zombies[index].poisonTimer = max(zombies[index].poisonTimer, 4.0)
        default:
            break
        }

        if let cap = zSpec.singleHitDamageCap, element != .doom {
            dmg = min(dmg, cap)
        }

        let isScreenDoor = (zSpec.id == "screen_door_zombie")
        if zombies[index].armorHP > 0 && !(isScreenDoor && bypassShieldDoor) {
            if dmg >= zombies[index].armorHP {
                let leftover = dmg - zombies[index].armorHP
                zombies[index].armorHP = 0
                if zSpec.armorDrop != .none && level.subMode != .iZombie && nextRandomUnit() < 0.45 {
                    let dk: DropKind = zSpec.armorDrop == .footballHelmet ? .footballHelmet : .ironBucket
                    spawnDrop(kind: dk, value: 1, row: zombies[index].row, xCol: zombies[index].xCol)
                }
                zombies[index].hp -= leftover
            } else {
                zombies[index].armorHP -= dmg
            }
        } else {
            zombies[index].hp -= dmg
        }

        if zombies[index].hp <= 0 {
            finalizeZombieDeath(at: index)
        }
    }

    private func finalizeZombieDeath(at index: Int) {
        guard index >= 0, index < zombies.count else { return }
        let dead = zombies.remove(at: index)
        guard !dead.isHypnotized else { return }
        totalZombiesDefeated += 1

        if level.subMode != .iZombie {
            if let zs = ZombieCatalog.spec(dead.specId), zs.armorDrop != .none && nextRandomUnit() < 0.35 {
                let dk: DropKind = zs.armorDrop == .footballHelmet ? .footballHelmet : .ironBucket
                spawnDrop(kind: dk, value: 1, row: dead.row, xCol: dead.xCol)
            }
            if activeOdysseyBuffs.contains("buff_curse_titan_bounty") {
                spawnDrop(kind: .sun, value: 25, row: dead.row, xCol: dead.xCol)
            }
            let roll = nextRandomUnit()
            if roll < 0.03 {
                spawnDrop(kind: .diamond, value: 1, row: dead.row, xCol: dead.xCol)
            } else if roll < 0.22 {
                spawnDrop(kind: .silverCoin, value: 10, row: dead.row, xCol: dead.xCol)
            }
        }
    }

    @discardableResult
    public func dealAreaDamage(
        centerRow: Int,
        centerCol: Double,
        radiusRows: Int,
        radiusCols: Double,
        damage: Int,
        element: ProjectileElement
    ) -> Int {
        let targetIds: [UUID] = zombies.compactMap { z in
            guard !z.isHypnotized, z.hp > 0,
                  abs(z.row - centerRow) <= radiusRows,
                  abs(z.xCol - centerCol) <= radiusCols else { return nil }
            return z.id
        }
        for tid in targetIds {
            if let zi = zombies.firstIndex(where: { $0.id == tid }) {
                damageZombie(index: zi, rawDamage: damage, element: element, bypassShieldDoor: true)
            }
        }
        if element == .cherry {
            healCherrySymbiosisPlants(centerRow: centerRow, centerCol: centerCol, radiusRows: radiusRows, radiusCols: radiusCols)
        }
        return targetIds.count
    }

    private func healCherrySymbiosisPlants(centerRow: Int, centerCol: Double, radiusRows: Int, radiusCols: Double) {
        let globalCluster = activeOdysseyBuffs.contains("buff_cherry_cluster")
        for r in max(0, centerRow - radiusRows)...min(rows - 1, centerRow + radiusRows) {
            for c in 0..<cols where abs(Double(c) - centerCol) <= max(1.5, radiusCols) {
                if var mp = grid[r][c].mainPlant,
                   (globalCluster || mp.specId == "cherry_nut" || mp.specId == "ultimate_cherrizilla") {
                    mp.hp = min(mp.maxHP, mp.hp + 450)
                    grid[r][c].mainPlant = mp
                }
            }
        }
    }

    public func dealLaneDamage(row: Int, damage: Int, element: ProjectileElement) {
        guard row >= 0, row < rows else { return }
        let laneIds: [UUID] = zombies.compactMap { z in
            (!z.isHypnotized && z.hp > 0 && z.row == row) ? z.id : nil
        }
        for lid in laneIds {
            if let zi = zombies.firstIndex(where: { $0.id == lid }) {
                damageZombie(index: zi, rawDamage: damage, element: element, bypassShieldDoor: true)
            }
        }
    }

    public func freezeAllZombies(duration: Double, damage: Int) {
        let freezeIds: [UUID] = zombies.compactMap { z in
            (!z.isHypnotized && z.hp > 0) ? z.id : nil
        }
        for fid in freezeIds {
            if let zi = zombies.firstIndex(where: { $0.id == fid }) {
                zombies[zi].freezeTimer = max(zombies[zi].freezeTimer, duration)
                zombies[zi].chillTimer = max(zombies[zi].chillTimer, duration + 4.0)
                if damage > 0 {
                    damageZombie(index: zi, rawDamage: damage, element: .ice, bypassShieldDoor: true)
                }
            }
        }
    }

    public func spawnDrop(kind: DropKind, value: Int, row: Int, xCol: Double) {
        let clampedRow = max(0, min(rows - 1, row))
        let clampedX = max(0.2, min(8.4, xCol))
        var item = DropItem(kind: kind, value: value, row: clampedRow, xCol: clampedX)
        if trainer.autoCollect {
            creditDrop(item)
            item.isCollected = true
            return
        }
        drops.append(item)
    }

    public func collectDrop(id: UUID) {
        guard let idx = drops.firstIndex(where: { $0.id == id && !$0.isCollected }) else { return }
        creditDrop(drops[idx])
        drops.remove(at: idx)
    }

    public func collectAllDrops() {
        guard !drops.isEmpty else { return }
        for item in drops where !item.isCollected {
            creditDrop(item)
        }
        drops.removeAll()
    }

    private func creditDrop(_ item: DropItem) {
        switch item.kind {
        case .sun:
            sun = min(99_990, sun + item.value)
            pendingAudioCues.append(.sunCollect)
        case .silverCoin, .goldCoin:
            coins = min(9_999_990, coins + item.value)
            pendingAudioCues.append(.sunCollect)
        case .diamond:
            diamonds = min(999_999, diamonds + item.value)
            pendingAudioCues.append(.sunCollect)
        case .ironBucket:
            _ = addCustomCardToDeck("iron_bucket")
            sun = min(99_990, sun + 25)
            pendingAudioCues.append(.shieldHit)
        case .footballHelmet:
            _ = addCustomCardToDeck("football_helmet")
            sun = min(99_990, sun + 50)
            pendingAudioCues.append(.shieldHit)
        }
    }

    @discardableResult
    public func forceSpawnZombie(_ zombieId: String, row: Int, xCol: Double = 8.4) -> ZombieInstance? {
        guard let spec = ZombieCatalog.spec(zombieId) else { return nil }
        let r = max(0, min(rows - 1, row))
        let z = ZombieInstance(spec: spec, row: r, xCol: xCol)
        zombies.append(z)
        return z
    }

    public func clearAllHostileZombies() {
        zombies.removeAll { !$0.isHypnotized }
    }

    @discardableResult
    public func addCustomCardToDeck(_ cardId: String) -> Bool {
        guard level.subMode != .iZombie, PlantCatalog.spec(cardId) != nil else {
            return false
        }
        if seedDeck.contains(cardId) {
            return true
        }
        if seedDeck.count < Self.maxDeckSlots {
            seedDeck.append(cardId)
            customDeckReplaceCursor = 0
            return true
        }
        let slot = max(0, Self.maxDeckSlots - 2 + (customDeckReplaceCursor % 2))
        customDeckReplaceCursor += 1
        seedDeck[slot] = cardId
        return true
    }

    public func removeCardFromDeck(at index: Int) {
        guard level.subMode != .iZombie, seedDeck.count > 1, index >= 0, index < seedDeck.count else {
            return
        }
        seedDeck.remove(at: index)
        customDeckReplaceCursor = 0
    }

    @discardableResult
    public func toggleCardInDeck(_ cardId: String) -> Bool {
        guard level.subMode != .iZombie, PlantCatalog.spec(cardId) != nil else {
            return false
        }
        if let existing = seedDeck.firstIndex(of: cardId) {
            if seedDeck.count > 1 {
                seedDeck.remove(at: existing)
                customDeckReplaceCursor = 0
                return false
            }
            return true
        }
        return addCustomCardToDeck(cardId)
    }

    public func toggleOdysseyBuff(_ buffId: String) {
        if activeOdysseyBuffs.contains(buffId) {
            activeOdysseyBuffs.remove(buffId)
            if buffId == "buff_obsidian_immortal" {
                for r in 0..<rows {
                    for c in 0..<cols {
                        if var m = grid[r][c].mainPlant,
                           (m.specId == "ultimate_obsidian_tall_nut" || m.specId == "ultimate_obsidian_mine_nut") {
                            let preservedCap = min(96_000, 32_000 + m.quenchedTiers * 32_000)
                            m.maxHP = preservedCap
                            m.hp = min(m.hp, preservedCap)
                            grid[r][c].mainPlant = m
                        }
                    }
                }
            } else if buffId == "buff_mecha_overdrive" {
                for r in 0..<rows {
                    for c in 0..<cols {
                        if var sh = grid[r][c].shell, sh.specId == "ultimate_mecha_pumpkin" {
                            sh.maxHP = 16_000
                            sh.hp = min(sh.hp, 16_000)
                            grid[r][c].shell = sh
                        }
                    }
                }
            }
        } else {
            selectOdysseyBuff(buffId)
        }
    }
}
