import Foundation

public enum MatchOutcome: String, Codable, Sendable {
    case ongoing
    case victory
    case defeat
}

public struct SeedSlotState: Identifiable, Sendable, Codable {
    public var id: Int
    public var plantID: HybridPlantID
    public var remainingCooldown: Double = 0
    public var maxCooldown: Double

    public init(id: Int, plantID: HybridPlantID) {
        self.id = id
        self.plantID = plantID
        self.maxCooldown = HybridCatalog.plant(plantID).cooldownSeconds
    }
}

public final class HybridSimulationEngine: @unchecked Sendable {
    public private(set) var stage: StageDefinition
    public var cells: [[CellState]]
    public var zombies: [ZombieInstance] = []
    public var projectiles: [ProjectileInstance] = []
    public var collectibles: [CollectibleItem] = []
    public private(set) var cleaners: [LawnCleanerUnit] = []
    public private(set) var effects: [VisualEffectBurst] = []
    public private(set) var seedSlots: [SeedSlotState] = []
    public private(set) var pendingAudioCues: [AudioCueEvent] = []

    public var cheats: LiveCheatState = LiveCheatState() {
        didSet {
            applyImmediateCheatEffects()
        }
    }

    public var earnedSun: Int
    public var earnedCoins: Int
    public var earnedDiamonds: Int
    public var goldCardPlantedCounts: [HybridPlantID: Int] = [:]

    public var sun: Int {
        get { cheats.infiniteSun ? max(earnedSun, 9990) : earnedSun }
        set { earnedSun = max(0, newValue) }
    }
    public var coins: Int {
        get { cheats.infiniteCoins ? max(earnedCoins, 999_990) : earnedCoins }
        set { earnedCoins = max(0, newValue) }
    }
    public var diamonds: Int {
        get { cheats.infiniteDiamonds ? max(earnedDiamonds, 9_999) : earnedDiamonds }
        set { earnedDiamonds = max(0, newValue) }
    }
    public var earnedUnlockedPlants: Set<HybridPlantID>
    public var unlockedPlants: Set<HybridPlantID> {
        get {
            cheats.unlockAllGoldCards
                ? Set(HybridPlantID.allCases)
                : earnedUnlockedPlants.union(HybridCatalog.starterUnlockedPlants)
        }
        set {
            earnedUnlockedPlants = newValue.union(HybridCatalog.starterUnlockedPlants)
        }
    }

    public private(set) var outcome: MatchOutcome = .ongoing
    public private(set) var isAwaitingEndlessReseed: Bool = false
    private var lastReseededWave: Int = 0
    public private(set) var elapsedTime: Double = 0
    public private(set) var currentWave: Int = 0
    public private(set) var totalWaves: Int
    public private(set) var currentEndlessFlags: Int = 0
    public private(set) var waveTimer: Double = 7.5
    public private(set) var skySunTimer: Double = 5.5
    public private(set) var fogBlownAwayTimer: Double = 0
    public private(set) var bannerMessage: String = ""
    public private(set) var bannerTimer: Double = 0

    public private(set) var totalZombiesKilled: Int = 0
    public private(set) var blindBoxesOpenedInMatch: Int = 0
    public private(set) var blindBoxPityCounter: Int = 0

    private var pendingZombieSpawns: [ZombieInstance] = []
    private var nextEntityID: Int = 1
    public var rng: DeterministicRNG

    public static let maxSeedBankSlots = 10

    public init(
        stage: StageDefinition,
        loadout: [HybridPlantID]? = nil,
        unlockedPlants: Set<HybridPlantID> = HybridCatalog.starterUnlockedPlants,
        coins: Int = 1200,
        diamonds: Int = 3,
        cheats: LiveCheatState = LiveCheatState(),
        seed: UInt64 = 0x50565A_48594252
    ) {
        self.stage = stage
        self.earnedSun = stage.startingSun
        self.earnedCoins = coins
        self.earnedDiamonds = diamonds
        self.earnedUnlockedPlants = unlockedPlants.union(HybridCatalog.starterUnlockedPlants)
        self.cheats = cheats
        self.rng = DeterministicRNG(seed: seed)
        self.totalWaves = stage.mode == .endless ? 9999 : max(1, stage.flagCount * stage.wavesPerFlag)
        let rows = stage.scene.rowCount
        let cols = stage.scene.columnCount
        self.cells = Array(repeating: Array(repeating: CellState(), count: cols), count: rows)

        configureLoadout(customLoadout: loadout)
        setupInitialBoard()
        applyImmediateCheatEffects()
    }

    private func allocID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    public func drainAudioCues() -> [AudioCueEvent] {
        let out = pendingAudioCues
        pendingAudioCues.removeAll(keepingCapacity: true)
        return out
    }

    public func warpToStage(_ newStage: StageDefinition, customLoadout: [HybridPlantID]? = nil) {
        self.stage = newStage
        self.outcome = .ongoing
        self.isAwaitingEndlessReseed = false
        self.lastReseededWave = 0
        self.elapsedTime = 0
        self.currentWave = 0
        self.currentEndlessFlags = 0
        self.totalWaves = newStage.mode == .endless ? 9999 : max(1, newStage.flagCount * newStage.wavesPerFlag)
        self.waveTimer = 6.5
        self.skySunTimer = 4.5
        self.fogBlownAwayTimer = 0
        self.earnedSun = newStage.startingSun
        self.goldCardPlantedCounts.removeAll()
        self.zombies.removeAll()
        self.pendingZombieSpawns.removeAll()
        self.projectiles.removeAll()
        self.collectibles.removeAll()
        self.effects.removeAll()
        let rows = newStage.scene.rowCount
        let cols = newStage.scene.columnCount
        self.cells = Array(repeating: Array(repeating: CellState(), count: cols), count: rows)
        configureLoadout(customLoadout: customLoadout)
        setupInitialBoard()
        applyImmediateCheatEffects()
        showBanner("\(newStage.code) · \(newStage.titleZh)", duration: 2.6)
    }

    /// Resumes Pool Endless after re-picking seed cards WITHOUT wiping any of the 6x9 4-layer plants, HP, growth timers, sun, or coins!
    public func resumeEndlessAfterReseed(newLoadout: [HybridPlantID]) {
        guard stage.mode == .endless else { return }
        configureLoadout(customLoadout: newLoadout)
        for i in seedSlots.indices {
            seedSlots[i].remainingCooldown = 0
        }
        isAwaitingEndlessReseed = false
        lastReseededWave = currentWave
        waveTimer = 4.0
        showBanner("🌊 泳池无尽第 \(currentEndlessFlags + 1) 旗继续推进！阵型100%保留", duration: 2.4)
    }

    public func advanceEndlessFlagCycle(newLoadout: [HybridPlantID]? = nil) {
        guard stage.mode == .endless else { return }
        let picks = newLoadout ?? seedSlots.map(\.plantID)
        resumeEndlessAfterReseed(newLoadout: picks)
    }

    public func exportEndlessCheckpoint() -> EndlessRunCheckpoint? {
        guard stage.mode == .endless, outcome == .ongoing else { return nil }
        return EndlessRunCheckpoint(
            cells: cells,
            cleaners: cleaners,
            seedLoadout: seedSlots.map(\.plantID),
            seedSlotCooldowns: seedSlots.map(\.remainingCooldown),
            goldCardPlantedCounts: goldCardPlantedCounts,
            sun: earnedSun,
            currentWave: currentWave,
            currentEndlessFlags: currentEndlessFlags,
            elapsedTime: elapsedTime,
            rngState: rng.state,
            isAwaitingEndlessReseed: isAwaitingEndlessReseed,
            waveTimer: waveTimer
        )
    }

    public func restoreEndlessCheckpoint(_ cp: EndlessRunCheckpoint) {
        self.stage = StageCatalog.endlessStage
        self.outcome = .ongoing
        self.isAwaitingEndlessReseed = cp.isAwaitingEndlessReseed
        self.lastReseededWave = cp.currentWave
        self.totalWaves = 9999
        self.cells = cp.cells
        self.cleaners = cp.cleaners
        self.goldCardPlantedCounts = cp.goldCardPlantedCounts
        self.earnedSun = cp.sun
        self.currentWave = cp.currentWave
        self.currentEndlessFlags = cp.currentEndlessFlags
        self.elapsedTime = cp.elapsedTime
        self.waveTimer = cp.waveTimer
        self.rng = DeterministicRNG(seed: cp.rngState)
        self.zombies.removeAll()
        self.pendingZombieSpawns.removeAll()
        self.projectiles.removeAll()
        self.collectibles.removeAll()
        self.effects.removeAll()
        configureLoadout(customLoadout: cp.seedLoadout)
        if !cheats.noCooldown && cp.seedSlotCooldowns.count == seedSlots.count {
            for i in seedSlots.indices {
                seedSlots[i].remainingCooldown = cp.seedSlotCooldowns[i]
            }
        }
        var maxID = nextEntityID
        for row in cells {
            for cell in row {
                if let p = cell.basePlant { maxID = max(maxID, p.id + 1) }
                if let p = cell.mainPlant { maxID = max(maxID, p.id + 1) }
                if let p = cell.outerPlant { maxID = max(maxID, p.id + 1) }
                if let p = cell.floatingPlant { maxID = max(maxID, p.id + 1) }
            }
        }
        for cl in cleaners { maxID = max(maxID, cl.id + 1) }
        nextEntityID = maxID
        applyImmediateCheatEffects()
    }

    public func configureLoadout(customLoadout: [HybridPlantID]? = nil) {
        let chosen: [HybridPlantID]
        if let fixed = stage.fixedLoadout, !fixed.isEmpty {
            chosen = fixed
        } else if let customLoadout, !customLoadout.isEmpty {
            chosen = Array(customLoadout.prefix(Self.maxSeedBankSlots))
        } else {
            chosen = buildSmartDefaultLoadout(for: stage)
        }
        self.seedSlots = chosen.enumerated().map { idx, pid in
            SeedSlotState(id: idx, plantID: pid)
        }
        if cheats.noCooldown {
            for i in seedSlots.indices { seedSlots[i].remainingCooldown = 0 }
        }
    }

    public func buildSmartDefaultLoadout(for stage: StageDefinition) -> [HybridPlantID] {
        let poolSet: Set<HybridPlantID> = cheats.unlockAllGoldCards
            ? Set(HybridPlantID.allCases)
            : unlockedPlants.union(HybridCatalog.starterUnlockedPlants)

        var picks: [HybridPlantID] = []
        func tryAdd(_ pid: HybridPlantID) {
            if poolSet.contains(pid) && !picks.contains(pid) && picks.count < Self.maxSeedBankSlots {
                picks.append(pid)
            }
        }

        if stage.scene == .pool || stage.scene == .fog {
            tryAdd(.peaLilyPad)
            tryAdd(.iceCattail)
            tryAdd(.seaNutTorpedo)
        }
        if stage.scene.isRoof {
            tryAdd(.potPuffShroom)
            tryAdd(.tacoPult)
            tryAdd(.goldenMelonPult)
        }
        if stage.scene == .fog {
            tryAdd(.solarPlantern)
            tryAdd(.frostBlover)
            tryAdd(.dualCactus)
        }
        if stage.scene == .night {
            tryAdd(.graveMineBuster)
            tryAdd(.sunScaredyShroom)
        }

        for core in [
            HybridPlantID.peaSunflower, .sunBean, .sunPotatoMine, .torchNut,
            .burgerShooter, .frostTallNut, .winterMelonFume, .sunPumpkinCactus,
            .garlicChomper, .squashNut, .doomCobCannon, .caishenMarigold,
            .hologramProjector, .mysteryGiftBox, .dualCactus, .solarTwinSunflower
        ] {
            tryAdd(core)
        }
        for fallback in HybridCatalog.allPlants where picks.count < Self.maxSeedBankSlots {
            tryAdd(fallback.id)
        }
        return picks
    }

    private func setupInitialBoard() {
        cleaners.removeAll()
        for r in 0..<stage.scene.rowCount {
            let style: LawnCleanerUnit.CleanerStyle
            if stage.scene.isWaterRow(r) {
                style = .pool
            } else if stage.scene.isRoof {
                style = .roof
            } else {
                style = .lawn
            }
            cleaners.append(LawnCleanerUnit(id: allocID(), row: r, style: style))
        }

        // Pre-place 3 starter Pot Puff-shrooms on col 0-2 in Roof stages for authentic PvZ roof feel
        if stage.scene.isRoof {
            for r in 0..<stage.scene.rowCount {
                for c in 0..<3 {
                    let spec = HybridCatalog.plant(.potPuffShroom)
                    cells[r][c].basePlant = PlantInstance(
                        id: allocID(), spec: spec, row: r, col: c, rngPhase: rng.nextDouble() * 6.28
                    )
                }
            }
        }

        // Spawn graves on Night stages (columns 4..8)
        if stage.initialGraveCount > 0 {
            var candidates: [(Int, Int)] = []
            for r in 0..<stage.scene.rowCount {
                for c in 4..<stage.scene.columnCount where !stage.scene.isWaterRow(r) {
                    candidates.append((r, c))
                }
            }
            for _ in 0..<min(stage.initialGraveCount, candidates.count) {
                let idx = rng.nextInt(candidates.count)
                let (gr, gc) = candidates.remove(at: idx)
                cells[gr][gc].hasGrave = true
            }
        }

        // Boss stage spawns Dr. Zomboss Hybrid Mech immediately!
        if stage.bossStage {
            spawnZombie(.hybridZombossMech, row: 2, x: 7.05, hpScale: stage.mode == .challenge ? 1.25 : 1.0)
            showBanner("⚠️ 警报：杂交僵王博士机甲降临！", duration: 3.2)
        }
    }

    public func applyImmediateCheatEffects() {
        // Infinite Sun/Coins/Diamonds are computed dynamically in `sun`/`coins`/`diamonds` getters
        // so toggling ON then OFF restores exact `earnedSun`/`earnedCoins`/`earnedDiamonds` with zero pollution!
        if cheats.noCooldown {
            for i in seedSlots.indices {
                seedSlots[i].remainingCooldown = 0
            }
        }
        if cheats.invinciblePlants {
            for r in cells.indices {
                for c in cells[r].indices {
                    if cells[r][c].basePlant != nil {
                        cells[r][c].basePlant!.hp = cells[r][c].basePlant!.maxHP
                    }
                    if cells[r][c].mainPlant != nil {
                        cells[r][c].mainPlant!.hp = cells[r][c].mainPlant!.maxHP
                    }
                    if cells[r][c].outerPlant != nil {
                        cells[r][c].outerPlant!.hp = cells[r][c].outerPlant!.maxHP
                    }
                    if cells[r][c].floatingPlant != nil {
                        cells[r][c].floatingPlant!.hp = cells[r][c].floatingPlant!.maxHP
                    }
                }
            }
        }
    }

    /// Computes authentic PvZ Hybrid dynamic Sun cost (Gold cards escalate +100 per planted copy; Hologram Projector discounts non-diamond by 25 per projector, clamped >= 0).
    public func effectiveSunCost(for plantID: HybridPlantID) -> Int {
        let spec = HybridCatalog.plant(plantID)
        var cost = spec.sunCost

        // 金卡动态递增机制（含瞬发金卡、1x2加农炮单株计费与无尽局持久化累计种植次数，每次 +100；盲盒开出不计费）
        if spec.tier == .gold {
            let escalationCount = goldCardPlantedCounts[plantID, default: 0]
            cost += escalationCount * 100
        }

        // 全息卡牌投影减费光环（非钻卡每株投影立减 25 阳光，最低减至 0；全息自身为钻卡恒为 150）
        if spec.tier != .diamond && cost > 0 {
            let holoCount = countActivePlants(of: .hologramProjector)
            cost = max(0, cost - holoCount * 25)
        }
        return cost
    }

    public func countActivePlants(of plantID: HybridPlantID) -> Int {
        var total = 0
        for row in cells {
            for cell in row {
                if cell.basePlant?.plantID == plantID { total += 1 }
                if let mp = cell.mainPlant, mp.plantID == plantID, !mp.isCobCannonTail { total += 1 }
                if cell.outerPlant?.plantID == plantID { total += 1 }
                if cell.floatingPlant?.plantID == plantID { total += 1 }
            }
        }
        return total
    }

    public func canPlant(_ plantID: HybridPlantID, row: Int, col: Int) -> Bool {
        guard outcome == .ongoing,
              !isAwaitingEndlessReseed,
              row >= 0, row < cells.count,
              col >= 0, col < cells[row].count else { return false }

        let spec = HybridCatalog.plant(plantID)
        let cell = cells[row][col]
        let isWater = stage.scene.isWaterRow(row)

        // Grave check: Grave Mine Buster devours grave; airborne Floating Sun Bean or Frost Blover can also be placed
        if cell.hasGrave {
            return plantID == .graveMineBuster || plantID == .frostBlover || spec.slotLayer == .floating
        }

        // Doom Crater blocks ground layers for 25s while allowing airborne Floating Sun Bean & global Frost Blover
        if cell.craterTimer > 0 && plantID != .frostBlover && spec.slotLayer != .floating {
            return false
        }

        // Ice trail blocks ground planting unless fire instant or airborne
        if cell.iceTrailTimer > 0 && plantID != .torchJalapenoBean && plantID != .frostBlover && spec.slotLayer != .floating {
            return false
        }

        // Instant global Blover can be dropped anywhere valid
        if plantID == .frostBlover {
            return true
        }

        // 1x2 Dual-Tile Doom Cob Cannon placement check across (row, col) and (row, col + 1)
        if plantID == .doomCobCannon {
            guard col + 1 < cells[row].count else { return false }
            for cc in [col, col + 1] {
                let target = cells[row][cc]
                if target.hasGrave || target.craterTimer > 0 || target.iceTrailTimer > 0 || target.mainPlant != nil || target.outerPlant != nil {
                    return false
                }
                if isWater && target.basePlant?.plantID != .peaLilyPad {
                    return false
                }
                if stage.scene.isRoof && target.basePlant?.plantID != .potPuffShroom {
                    return false
                }
            }
            return true
        }

        switch spec.slotLayer {
        case .floating:
            return cell.floatingPlant == nil
        case .base:
            if spec.aquaticOnly {
                return isWater && cell.basePlant == nil && cell.mainPlant == nil
            } else {
                return !isWater && cell.basePlant == nil && cell.mainPlant == nil
            }
        case .pumpkin:
            if cell.outerPlant != nil || cell.hasSpikeCanopy || cell.mainPlant?.plantID == .doomCobCannon { return false }
            if isWater {
                return cell.basePlant != nil || cell.mainPlant != nil || spec.amphibious
            }
            if stage.scene.isRoof {
                return cell.basePlant != nil || cell.mainPlant != nil
            }
            return true
        case .main:
            if cell.mainPlant != nil { return false }
            if plantID == .spikerockStarfruit || plantID == .cryoSpikerock {
                return !isWater && !stage.scene.isRoof && cell.basePlant == nil && cell.outerPlant == nil
            }
            if plantID == .sunPotatoMine {
                return !isWater && !stage.scene.isRoof && cell.basePlant == nil
            }
            if spec.aquaticOnly {
                return isWater && cell.basePlant == nil
            }
            if isWater {
                return spec.amphibious || cell.basePlant != nil || plantID == .mysteryGiftBox || plantID == .goldenMysteryBox
            }
            if stage.scene.isRoof {
                // On clay roof tiles, even water-amphibious plants (like Ice Cattail) require a Pot base unless instant consumable or Gift Box!
                return cell.basePlant != nil || plantID == .torchJalapenoBean || plantID == .hypnoDoomShroom || plantID == .frostBlover || plantID == .mysteryGiftBox || plantID == .goldenMysteryBox
            }
            return true
        }
    }

    public func isSlotLockedByRevokedCheat(_ slotIndex: Int) -> Bool {
        guard slotIndex >= 0, slotIndex < seedSlots.count else { return true }
        if stage.fixedLoadout != nil || cheats.unlockAllGoldCards { return false }
        return !unlockedPlants.contains(seedSlots[slotIndex].plantID)
    }

    @discardableResult
    public func tryPlantFromSlot(_ slotIndex: Int, row: Int, col: Int) -> Bool {
        guard slotIndex >= 0, slotIndex < seedSlots.count else { return false }
        if isSlotLockedByRevokedCheat(slotIndex) {
            pendingAudioCues.append(.buzzer)
            return false
        }
        let slot = seedSlots[slotIndex]
        if !cheats.noCooldown && slot.remainingCooldown > 0.01 {
            pendingAudioCues.append(.buzzer)
            return false
        }
        let pid = slot.plantID
        let cost = effectiveSunCost(for: pid)
        if !cheats.infiniteSun && sun < cost {
            pendingAudioCues.append(.buzzer)
            return false
        }
        guard placePlant(pid, row: row, col: col) else {
            pendingAudioCues.append(.buzzer)
            return false
        }
        if !cheats.infiniteSun {
            earnedSun = max(0, earnedSun - cost)
        }
        seedSlots[slotIndex].remainingCooldown = cheats.noCooldown ? 0 : slot.maxCooldown
        return true
    }

    private func installCobCannonPair(row: Int, col: Int) {
        let spec = HybridCatalog.plant(.doomCobCannon)
        let phase = rng.nextDouble() * 6.28
        var head = PlantInstance(id: allocID(), spec: spec, row: row, col: col, rngPhase: phase)
        head.isCobCannonTail = false
        head.pairedCol = col + 1

        var tail = PlantInstance(id: allocID(), spec: spec, row: row, col: col + 1, rngPhase: phase)
        tail.isCobCannonTail = true
        tail.pairedCol = col
        tail.attackCooldown = head.attackCooldown

        cells[row][col].mainPlant = head
        cells[row][col + 1].mainPlant = tail
    }

    @discardableResult
    public func placePlant(_ plantID: HybridPlantID, row: Int, col: Int) -> Bool {
        guard canPlant(plantID, row: row, col: col) else { return false }
        let spec = HybridCatalog.plant(plantID)
        if spec.tier == .gold {
            goldCardPlantedCounts[plantID, default: 0] += 1
        }

        // Instant Frost Blover
        if plantID == .frostBlover {
            triggerFrostBlover(atRow: row, col: col)
            pendingAudioCues.append(.frostHit)
            return true
        }

        // Instant Torch Jalapeno Bean
        if plantID == .torchJalapenoBean {
            triggerRowFireBlast(row: row, damage: spec.attackDamage, leaveCarpet: true)
            pendingAudioCues.append(.explosion)
            return true
        }

        // Instant Hypno Doom-shroom
        if plantID == .hypnoDoomShroom {
            triggerHypnoDoomShroom(centerRow: row, centerCol: col)
            pendingAudioCues.append(.doomExplosion)
            return true
        }

        // 1x2 Dual-Tile Doom Cob Cannon
        if plantID == .doomCobCannon {
            installCobCannonPair(row: row, col: col)
            pendingAudioCues.append(.plant)
            return true
        }

        // Grave Mine Buster on a Grave: devour grave, pop sun + coin, leave armed Sun Potato Mine!
        if plantID == .graveMineBuster && cells[row][col].hasGrave {
            cells[row][col].hasGrave = false
            spawnCollectible(.giantSun, x: Double(col) + 0.5, y: Double(row) + 0.2, targetY: Double(row) + 0.55)
            spawnCollectible(.silverCoin, x: Double(col) + 0.7, y: Double(row) + 0.2, targetY: Double(row) + 0.65)
            let mineSpec = HybridCatalog.plant(.sunPotatoMine)
            var mine = PlantInstance(id: allocID(), spec: mineSpec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
            mine.isArmed = true
            cells[row][col].mainPlant = mine
            effects.append(VisualEffectBurst(id: allocID(), style: .sunSparkle, x: Double(col) + 0.5, row: Double(row), text: "吞碑埋雷 +50☀️"))
            pendingAudioCues.append(.plant)
            return true
        }

        let instance = PlantInstance(id: allocID(), spec: spec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
        switch spec.slotLayer {
        case .base:
            cells[row][col].basePlant = instance
        case .main:
            cells[row][col].mainPlant = instance
        case .pumpkin:
            cells[row][col].outerPlant = instance
        case .floating:
            cells[row][col].floatingPlant = instance
        }
        pendingAudioCues.append(.plant)
        return true
    }

    @discardableResult
    public func shovelPlant(row: Int, col: Int) -> Bool {
        guard row >= 0, row < cells.count, col >= 0, col < cells[row].count else { return false }
        if cells[row][col].floatingPlant != nil {
            cells[row][col].floatingPlant = nil
            pendingAudioCues.append(.shovel)
            return true
        }
        if cells[row][col].outerPlant != nil {
            cells[row][col].outerPlant = nil
            pendingAudioCues.append(.shovel)
            return true
        }
        if let main = cells[row][col].mainPlant {
            cells[row][col].mainPlant = nil
            if main.plantID == .doomCobCannon, let pc = main.pairedCol, pc >= 0, pc < cells[row].count {
                cells[row][pc].mainPlant = nil
            }
            pendingAudioCues.append(.shovel)
            return true
        }
        if cells[row][col].basePlant != nil {
            cells[row][col].basePlant = nil
            pendingAudioCues.append(.shovel)
            return true
        }
        return false
    }

    @discardableResult
    public func manualFireDoomCob(atRow targetRow: Int, col targetCol: Int) -> Bool {
        for r in cells.indices {
            for c in cells[r].indices {
                if var main = cells[r][c].mainPlant,
                   main.plantID == .doomCobCannon,
                   !main.isCobCannonTail,
                   main.attackCooldown <= 0.1 {
                    let cd = HybridCatalog.plant(.doomCobCannon).attackInterval
                    main.attackCooldown = cd
                    main.actionFlashTimer = 0.45
                    cells[r][c].mainPlant = main
                    if let pc = main.pairedCol, pc >= 0, pc < cells[r].count, var tail = cells[r][pc].mainPlant {
                        tail.attackCooldown = cd
                        tail.actionFlashTimer = 0.45
                        cells[r][pc].mainPlant = tail
                    }
                    launchDoomCobMissile(fromRow: r, fromCol: c, targetRow: targetRow, targetX: Double(targetCol) + 0.5)
                    return true
                }
            }
        }
        return false
    }

    public func triggerInstantClearAllZombies() {
        for r in 0..<cells.count {
            effects.append(VisualEffectBurst(id: allocID(), style: .doomNuclearCloud, x: 4.5, row: Double(r), text: "⚡ 全屏天罚"))
        }
        totalZombiesKilled += zombies.filter { !$0.isHypnotized }.count
        zombies.removeAll { !$0.isHypnotized }
        pendingAudioCues.append(.doomExplosion)
    }

    public func forceNextWave() {
        waveTimer = 0.01
    }

    public func collectAllItemsOnBoard() -> Int {
        var count = 0
        for i in collectibles.indices where !collectibles[i].collected {
            redeemCollectible(&collectibles[i])
            count += 1
        }
        return count
    }

    @discardableResult
    public func collectAt(boardX: Double, boardRow: Double, radius: Double = 0.72) -> Bool {
        var hit = false
        for i in collectibles.indices where !collectibles[i].collected {
            let dx = collectibles[i].x - boardX
            let dy = collectibles[i].y - boardRow
            if dx * dx + dy * dy <= radius * radius {
                redeemCollectible(&collectibles[i])
                hit = true
            }
        }
        return hit
    }

    private func redeemCollectible(_ item: inout CollectibleItem) {
        guard !item.collected else { return }
        item.collected = true
        switch item.kind {
        case .normalSun:
            earnedSun = min(99990, earnedSun + 25)
            pendingAudioCues.append(.collectSun)
        case .smallSun:
            earnedSun = min(99990, earnedSun + 15)
            pendingAudioCues.append(.collectSun)
        case .giantSun:
            earnedSun = min(99990, earnedSun + 50)
            pendingAudioCues.append(.collectSun)
        case .silverCoin:
            earnedCoins = min(9_999_990, earnedCoins + 10)
            pendingAudioCues.append(.collectCoin)
            fireGoldMagnetCoinShrapnelIfActive(damage: 90)
        case .goldCoin:
            earnedCoins = min(9_999_990, earnedCoins + 50)
            pendingAudioCues.append(.collectCoin)
            fireGoldMagnetCoinShrapnelIfActive(damage: 160)
        case .blueDiamond:
            earnedDiamonds = min(99_999, earnedDiamonds + 1)
            earnedCoins = min(9_999_990, earnedCoins + 200)
            pendingAudioCues.append(.collectDiamond)
            fireGoldMagnetCoinShrapnelIfActive(damage: 320)
        }
    }

    private func fireGoldMagnetCoinShrapnelIfActive(damage: Double) {
        guard projectiles.count < 160, let target = selectHighestPriorityTarget() else { return }
        for r in cells.indices {
            for c in cells[r].indices {
                if cells[r][c].mainPlant?.plantID == .goldMagnetNut {
                    projectiles.append(ProjectileInstance(
                        id: allocID(), kind: .goldIngot, row: r, x: Double(c) + 0.65,
                        vx: 6.0, damage: damage, sourceCol: c, targetRow: target.row, targetZombieID: target.id
                    ))
                    return
                }
            }
        }
    }

    public func isCellFogged(row: Int, col: Int) -> Bool {
        guard stage.scene.hasFog, fogBlownAwayTimer <= 0, col >= 5 else { return false }
        for r in max(0, row - 2)...min(cells.count - 1, row + 2) {
            for c in max(0, col - 2)...min(cells[r].count - 1, col + 2) {
                if cells[r][c].mainPlant?.plantID == .solarPlantern {
                    return false
                }
            }
        }
        return true
    }

    public func showBanner(_ text: String, duration: Double = 2.4) {
        bannerMessage = text
        bannerTimer = duration
    }

    // MARK: - Main Simulation Tick

    public func step(dt rawDt: Double) {
        guard outcome == .ongoing else { return }
        let clamped = min(max(rawDt, 0.0), 0.05)
        let totalSimDt = clamped * Double(max(1, cheats.speedMultiplier))
        guard totalSimDt > 0 else { return }
        let maxSubstep = 1.0 / 60.0
        let substeps = max(1, Int(ceil(totalSimDt / maxSubstep)))
        let stepDt = totalSimDt / Double(substeps)
        for _ in 0..<substeps {
            stepSingleTick(dt: stepDt)
            if outcome != .ongoing { break }
        }
    }

    private func stepSingleTick(dt: Double) {
        guard !isAwaitingEndlessReseed else { return }
        if !pendingZombieSpawns.isEmpty {
            zombies.append(contentsOf: pendingZombieSpawns)
            pendingZombieSpawns.removeAll(keepingCapacity: true)
        }

        elapsedTime += dt
        if bannerTimer > 0 { bannerTimer = max(0, bannerTimer - dt) }
        if fogBlownAwayTimer > 0 { fogBlownAwayTimer = max(0, fogBlownAwayTimer - dt) }

        applyImmediateCheatEffects()

        // Seed packet recharge
        for i in seedSlots.indices {
            if cheats.noCooldown {
                seedSlots[i].remainingCooldown = 0
            } else if seedSlots[i].remainingCooldown > 0 {
                seedSlots[i].remainingCooldown = max(0, seedSlots[i].remainingCooldown - dt)
            }
        }

        // Natural sky sun
        if stage.scene.hasNaturalSkySun {
            skySunTimer -= dt
            if skySunTimer <= 0 {
                skySunTimer = 7.5 + rng.nextDouble() * 3.0
                let rx = 0.8 + rng.nextDouble() * 7.2
                let ry = 0.6 + rng.nextDouble() * Double(max(1, cells.count - 1))
                spawnCollectible(.normalSun, x: rx, y: -0.3, targetY: ry)
            }
        }

        updateCellsAndPlants(dt: dt)
        updateProjectiles(dt: dt)
        updateZombies(dt: dt)
        updateCleaners(dt: dt)
        updateCollectiblesAndEffects(dt: dt)
        updateWaveDirector(dt: dt)
    }

    // MARK: - Plants Update

    private func updateCellsAndPlants(dt: Double) {
        let hasGoldMagnet = countActivePlants(of: .goldMagnetNut) > 0 || countActivePlants(of: .caishenMarigold) > 0
        if hasGoldMagnet {
            for i in collectibles.indices where !collectibles[i].collected {
                switch collectibles[i].kind {
                case .silverCoin, .goldCoin, .blueDiamond:
                    redeemCollectible(&collectibles[i])
                default: break
                }
            }
        }

        for r in 0..<cells.count {
            for c in 0..<cells[r].count {
                if cells[r][c].craterTimer > 0 {
                    cells[r][c].craterTimer = max(0, cells[r][c].craterTimer - dt)
                }
                if cells[r][c].iceTrailTimer > 0 {
                    cells[r][c].iceTrailTimer = max(0, cells[r][c].iceTrailTimer - dt)
                }
                if cells[r][c].flameCarpetTimer > 0 {
                    cells[r][c].flameCarpetTimer = max(0, cells[r][c].flameCarpetTimer - dt)
                    cells[r][c].iceTrailTimer = 0
                    for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == r && !zombies[zi].isFlying {
                        if abs(zombies[zi].x - (Double(c) + 0.5)) < 0.6 {
                            applyDamageToZombie(index: zi, amount: 95.0 * dt, bypassShield: true, isFire: true, isCold: false)
                        }
                    }
                }

                let speedBuff = hasAdjacentPlanternBuff(row: r, col: c) ? 1.20 : 1.0

                if var base = cells[r][c].basePlant {
                    tickSinglePlant(&base, row: r, col: c, dt: dt, speedBuff: speedBuff)
                    cells[r][c].basePlant = base.hp > 0 ? base : nil
                }
                if var main = cells[r][c].mainPlant {
                    let transformed = tickMainGiftBoxIfNeeded(&main, row: r, col: c, dt: dt)
                    if !transformed {
                        tickSinglePlant(&main, row: r, col: c, dt: dt, speedBuff: speedBuff)
                        if main.hp > 0 {
                            cells[r][c].mainPlant = main
                            if main.plantID == .doomCobCannon && !main.isCobCannonTail,
                               let pc = main.pairedCol, pc >= 0, pc < cells[r].count,
                               var tail = cells[r][pc].mainPlant {
                                tail.hp = main.hp
                                tail.maxHP = main.maxHP
                                tail.attackCooldown = main.attackCooldown
                                tail.chillDebuffTimer = main.chillDebuffTimer
                                tail.actionFlashTimer = main.actionFlashTimer
                                cells[r][pc].mainPlant = tail
                            }
                        } else {
                            cells[r][c].mainPlant = nil
                            if main.plantID == .doomCobCannon, let pc = main.pairedCol, pc >= 0, pc < cells[r].count {
                                cells[r][pc].mainPlant = nil
                            }
                        }
                    }
                }
                if var outer = cells[r][c].outerPlant {
                    tickSinglePlant(&outer, row: r, col: c, dt: dt, speedBuff: speedBuff)
                    cells[r][c].outerPlant = outer.hp > 0 ? outer : nil
                }
                if var floating = cells[r][c].floatingPlant {
                    tickSinglePlant(&floating, row: r, col: c, dt: dt, speedBuff: speedBuff)
                    cells[r][c].floatingPlant = floating.hp > 0 ? floating : nil
                }
            }
        }
    }

    private func hasAdjacentPlanternBuff(row: Int, col: Int) -> Bool {
        for rr in max(0, row - 1)...min(cells.count - 1, row + 1) {
            for cc in max(0, col - 1)...min(cells[rr].count - 1, col + 1) {
                if cells[rr][cc].mainPlant?.plantID == .solarPlantern {
                    return true
                }
            }
        }
        return false
    }

    /// 5-Step Atomic Gift Box Unboxing: vacates cell first, chooses context-legal plant, provisions free carrier only when grounded, and routes to exact layer.
    private func tickMainGiftBoxIfNeeded(_ plant: inout PlantInstance, row: Int, col: Int, dt: Double) -> Bool {
        guard plant.plantID == .mysteryGiftBox || plant.plantID == .goldenMysteryBox else { return false }
        plant.ageSeconds += dt
        plant.animPhase += dt * 10.0
        guard plant.ageSeconds >= 0.75 else { return false }

        // Step 1: Vacate mainPlant immediately (never blocked by invinciblePlants, never increments goldCardPlantedCounts)
        let isGolden = (plant.plantID == .goldenMysteryBox)
        cells[row][col].mainPlant = nil

        let isWater = stage.scene.isWaterRow(row)
        let isRoof = stage.scene.isRoof
        let chosenID = rollBlindBoxPlant(isGolden: isGolden, row: row, col: col)
        blindBoxesOpenedInMatch += 1

        if isGolden {
            spawnCollectible(.normalSun, x: Double(col) + 0.5, y: Double(row) + 0.15, targetY: Double(row) + 0.55)
        }

        let spec = HybridCatalog.plant(chosenID)
        effects.append(VisualEffectBurst(
            id: allocID(), style: .giftBoxConfetti,
            x: Double(col) + 0.5, row: Double(row),
            text: "🎁 开出: \(spec.nameZh)!", duration: 1.5
        ))
        pendingAudioCues.append(.giftBoxOpen)

        // Step 3: Instant AoE / global triggers
        if chosenID == .hypnoDoomShroom {
            triggerHypnoDoomShroom(centerRow: row, centerCol: col)
            return true
        }
        if chosenID == .torchJalapenoBean {
            triggerRowFireBlast(row: row, damage: 1800, leaveCarpet: true)
            return true
        }
        if chosenID == .frostBlover {
            triggerFrostBlover(atRow: row, col: col)
            return true
        }

        // Step 4 & 5: Layer-specific placement & automatic carrier provisioning
        if spec.slotLayer == .floating {
            // Airborne Sun Bean NEVER spawns a free Lily Pad or Flower Pot!
            var replacement = PlantInstance(id: allocID(), spec: spec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
            replacement.layer = .floating
            cells[row][col].floatingPlant = replacement
            return true
        }

        if spec.slotLayer == .pumpkin {
            if isWater && cells[row][col].basePlant == nil && !spec.amphibious {
                let padSpec = HybridCatalog.plant(.peaLilyPad)
                cells[row][col].basePlant = PlantInstance(id: allocID(), spec: padSpec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
            } else if isRoof && !isWater && cells[row][col].basePlant == nil {
                let potSpec = HybridCatalog.plant(.potPuffShroom)
                cells[row][col].basePlant = PlantInstance(id: allocID(), spec: potSpec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
            }
            var replacement = PlantInstance(id: allocID(), spec: spec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
            replacement.layer = .pumpkin
            cells[row][col].outerPlant = replacement
            return true
        }

        if chosenID == .doomCobCannon {
            for cc in [col, col + 1] where cc < cells[row].count {
                if isWater && cells[row][cc].basePlant == nil {
                    let padSpec = HybridCatalog.plant(.peaLilyPad)
                    cells[row][cc].basePlant = PlantInstance(id: allocID(), spec: padSpec, row: row, col: cc, rngPhase: rng.nextDouble() * 6.28)
                } else if isRoof && !isWater && cells[row][cc].basePlant == nil {
                    let potSpec = HybridCatalog.plant(.potPuffShroom)
                    cells[row][cc].basePlant = PlantInstance(id: allocID(), spec: potSpec, row: row, col: cc, rngPhase: rng.nextDouble() * 6.28)
                }
            }
            installCobCannonPair(row: row, col: col)
            return true
        }

        // Standard .main plants: auto-add Pea Lily Pad on bare water (for non-amphibious/non-aquatic) or Pot Puff-shroom on bare roof (ALWAYS, including amphibious Ice Cattail!)
        if isWater && cells[row][col].basePlant == nil && !spec.aquaticOnly && !spec.amphibious {
            let padSpec = HybridCatalog.plant(.peaLilyPad)
            cells[row][col].basePlant = PlantInstance(
                id: allocID(), spec: padSpec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28
            )
        } else if isRoof && !isWater && cells[row][col].basePlant == nil {
            let potSpec = HybridCatalog.plant(.potPuffShroom)
            cells[row][col].basePlant = PlantInstance(
                id: allocID(), spec: potSpec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28
            )
        }

        var replacement = PlantInstance(id: allocID(), spec: spec, row: row, col: col, rngPhase: rng.nextDouble() * 6.28)
        replacement.layer = .main
        if chosenID == .sunPotatoMine { replacement.isArmed = true }
        cells[row][col].mainPlant = replacement
        return true
    }

    private func rollBlindBoxPlant(isGolden: Bool, row: Int, col: Int) -> HybridPlantID {
        blindBoxPityCounter += 1
        let forceLegend = isGolden || blindBoxPityCounter >= 4
        let isWater = stage.scene.isWaterRow(row)
        let isRoof = stage.scene.isRoof
        let cell = cells[row][col]

        let candidates = HybridCatalog.allPlants.filter { p in
            guard p.id != .mysteryGiftBox && p.id != .goldenMysteryBox &&
                  p.id != .peaLilyPad && p.id != .potPuffShroom &&
                  p.id != .graveMineBuster else { return false }

            if p.slotLayer == .floating {
                return cell.floatingPlant == nil && !isGolden
            }
            if p.slotLayer == .pumpkin {
                return cell.outerPlant == nil && !cell.hasSpikeCanopy
            }
            if p.aquaticOnly {
                return isWater && cell.basePlant == nil
            }
            if p.id == .sunPotatoMine {
                return !isWater && !isRoof && cell.basePlant == nil
            }
            if p.id == .spikerockStarfruit || p.id == .cryoSpikerock {
                return !isWater && !isRoof && cell.basePlant == nil && cell.outerPlant == nil
            }
            if p.id == .doomCobCannon {
                guard col + 1 < cells[row].count && cell.outerPlant == nil else { return false }
                let right = cells[row][col + 1]
                guard right.mainPlant == nil && right.outerPlant == nil &&
                      !right.hasGrave && right.craterTimer <= 0 && right.iceTrailTimer <= 0 else { return false }
                if isWater && right.basePlant != nil && right.basePlant?.plantID != .peaLilyPad { return false }
                if isRoof && right.basePlant != nil && right.basePlant?.plantID != .potPuffShroom { return false }
                return true
            }
            return true
        }

        if forceLegend {
            blindBoxPityCounter = 0
            let highTier = candidates.filter { $0.tier == .gold || $0.tier == .diamond }
            if let pick = rng.choose(highTier) {
                return pick.id
            }
        }
        return rng.choose(candidates)?.id ?? .burgerShooter
    }

    private func tickSinglePlant(_ plant: inout PlantInstance, row: Int, col: Int, dt: Double, speedBuff: Double) {
        let spec = HybridCatalog.plant(plant.plantID)
        plant.ageSeconds += dt
        plant.animPhase += dt * 4.2
        if plant.actionFlashTimer > 0 { plant.actionFlashTimer = max(0, plant.actionFlashTimer - dt) }
        if plant.chillDebuffTimer > 0 { plant.chillDebuffTimer = max(0, plant.chillDebuffTimer - dt) }
        if plant.chewTimer > 0 { plant.chewTimer = max(0, plant.chewTimer - dt) }

        if cheats.invinciblePlants {
            plant.hp = plant.maxHP
        }

        // Tail half of 1x2 Doom Cob Cannon mirrors head state and never fires independently
        if plant.isCobCannonTail {
            return
        }

        let effectiveRate = (plant.chillDebuffTimer > 0 ? 0.55 : 1.0) * speedBuff

        // Growth evolutions
        if plant.plantID == .sunBean && !plant.isGrown && plant.ageSeconds >= 90.0 {
            plant.isGrown = true
        }
        if plant.plantID == .solarTwinSunflower && !plant.isGrown && plant.ageSeconds >= 45.0 {
            plant.isGrown = true
        }
        if plant.plantID == .supremeVipNut && !plant.isGrown && plant.ageSeconds >= 100.0 {
            plant.isGrown = true
            plant.maxHP += 4000
            plant.hp += 4000
        }
        if plant.plantID == .sunPotatoMine && !plant.isArmed && plant.ageSeconds >= 10.0 {
            plant.isArmed = true
        }

        // Supreme VIP Nut passive regen + sun/gold
        if plant.plantID == .supremeVipNut {
            plant.hp = min(plant.maxHP, plant.hp + 90.0 * dt)
        }

        // Hologram Projector 3x3 heal pulse
        if plant.plantID == .hologramProjector {
            plant.specialTimer += dt
            if plant.specialTimer >= 8.0 {
                plant.specialTimer = 0
                for rr in max(0, row - 1)...min(cells.count - 1, row + 1) {
                    for cc in max(0, col - 1)...min(cells[rr].count - 1, col + 1) {
                        if cells[rr][cc].mainPlant != nil {
                            cells[rr][cc].mainPlant!.hp = min(cells[rr][cc].mainPlant!.maxHP, cells[rr][cc].mainPlant!.hp + 180)
                        }
                        if cells[rr][cc].outerPlant != nil {
                            cells[rr][cc].outerPlant!.hp = min(cells[rr][cc].outerPlant!.maxHP, cells[rr][cc].outerPlant!.hp + 180)
                        }
                    }
                }
                effects.append(VisualEffectBurst(id: allocID(), style: .sunSparkle, x: Double(col) + 0.5, row: Double(row), text: "💠全息充能"))
            }
        }

        // Sun / Currency production
        if spec.sunProdInterval > 0 {
            plant.sunCooldown -= dt * effectiveRate
            if plant.sunCooldown <= 0 {
                plant.sunCooldown = spec.sunProdInterval
                plant.actionFlashTimer = 0.35
                produceResources(from: plant, row: row, col: col)
            }
        }

        // Sun Scaredy-shroom cower check
        if plant.plantID == .sunScaredyShroom {
            let nearbyEnemy = zombies.contains { z in
                !z.isHypnotized && abs(z.row - row) <= 1 && abs(z.x - (Double(col) + 0.5)) <= 1.6
            }
            plant.isCowering = nearbyEnemy
            if nearbyEnemy { return }
        }

        // Armed Sun Potato Mine / Grave Mine trigger
        if (plant.plantID == .sunPotatoMine || plant.plantID == .graveMineBuster) && plant.isArmed {
            let triggered = zombies.contains { z in
                !z.isHypnotized && !z.isFlying && !z.isUnderground && z.row == row && abs(z.x - (Double(col) + 0.5)) <= 0.55
            }
            if triggered {
                detonateSunPotatoMine(row: row, col: col)
                plant.hp = 0
                return
            }
        }

        // Squash Nut low-HPslam check
        if plant.plantID == .squashNut && plant.hp < plant.maxHP * 0.32 {
            let hasCloseEnemy = zombies.contains { z in
                !z.isHypnotized && !z.isFlying && z.row == row && abs(z.x - (Double(col) + 0.5)) <= 1.2
            }
            if hasCloseEnemy {
                triggerSquashSlam(row: row, col: col, damage: 1800)
                plant.hp = 0
                return
            }
        }

        // Frost Tall-nut HP milestone frost shockwaves
        if plant.plantID == .frostTallNut {
            let lost = Int((plant.maxHP - plant.hp) / 2000.0)
            if lost > plant.frostPulseMilestonesTriggered {
                plant.frostPulseMilestonesTriggered = lost
                triggerRowFrostWave(row: row, damage: 110, freezeSeconds: 2.5)
            }
        }

        // Ground spikes continuous damage on non-vehicle walkers (vehicle tire-puncture is resolved deterministically on contact!)
        if plant.plantID == .spikerockStarfruit || plant.plantID == .cryoSpikerock {
            for zi in zombies.indices where !zombies[zi].isHypnotized && !zombies[zi].isFlying && !zombies[zi].isUnderground && zombies[zi].row == row {
                if abs(zombies[zi].x - (Double(col) + 0.5)) <= 0.52 {
                    let isIntactVeh = HybridCatalog.zombie(zombies[zi].zombieID).isVehicle && !zombies[zi].isBobsledTrooper && zombies[zi].zombieID != .hybridZombossMech
                    if !isIntactVeh {
                        let dps = plant.plantID == .cryoSpikerock ? 65.0 : 42.0
                        applyDamageToZombie(index: zi, amount: dps * dt, bypassShield: true, isFire: false, isCold: plant.plantID == .cryoSpikerock)
                    }
                }
            }
        }

        // Attack interval logic
        guard spec.attackInterval > 0 else { return }
        plant.attackCooldown -= dt * effectiveRate
        if plant.attackCooldown <= 0 {
            if performPlantAttack(&plant, spec: spec, row: row, col: col) {
                plant.attackCooldown = spec.attackInterval
                plant.actionFlashTimer = 0.28
            } else {
                plant.attackCooldown = 0.22
            }
        }
    }

    private func produceResources(from plant: PlantInstance, row: Int, col: Int) {
        let bx = Double(col) + 0.45 + (rng.nextDouble() - 0.5) * 0.25
        let by = Double(row) + 0.25
        let ty = Double(row) + 0.62

        switch plant.plantID {
        case .sunBean:
            spawnCollectible(plant.isGrown ? .normalSun : .smallSun, x: bx, y: by, targetY: ty)
        case .solarTwinSunflower:
            if plant.isGrown {
                spawnCollectible(.giantSun, x: bx - 0.12, y: by, targetY: ty)
                spawnCollectible(.normalSun, x: bx + 0.14, y: by, targetY: ty)
            } else {
                spawnCollectible(.normalSun, x: bx - 0.1, y: by, targetY: ty)
                spawnCollectible(.smallSun, x: bx + 0.1, y: by, targetY: ty)
            }
        case .sunPumpkinCactus:
            spawnCollectible(.giantSun, x: bx, y: by, targetY: ty)
        case .burgerShooter:
            spawnCollectible(.normalSun, x: bx, y: by, targetY: ty)
            if rng.nextDouble() < 0.45 {
                spawnCollectible(.silverCoin, x: bx + 0.18, y: by, targetY: ty + 0.08)
            }
        case .supremeVipNut:
            spawnCollectible(.giantSun, x: bx - 0.1, y: by, targetY: ty)
            spawnCollectible(.goldCoin, x: bx + 0.15, y: by, targetY: ty)
        case .diamondSunflower:
            spawnCollectible(.giantSun, x: bx - 0.12, y: by, targetY: ty)
            if rng.nextDouble() < 0.22 {
                spawnCollectible(.blueDiamond, x: bx + 0.15, y: by, targetY: ty)
            } else {
                spawnCollectible(.goldCoin, x: bx + 0.15, y: by, targetY: ty)
            }
        default:
            spawnCollectible(.normalSun, x: bx, y: by, targetY: ty)
        }
    }

    private func performPlantAttack(_ plant: inout PlantInstance, spec: HybridPlantSpec, row: Int, col: Int) -> Bool {
        let projStartIdx = projectiles.count
        defer {
            if projectiles.count > projStartIdx {
                for idx in projStartIdx..<projectiles.count {
                    projectiles[idx].sourceCol = col
                }
            }
        }
        let originX = Double(col) + 0.65
        let laneEnemies = zombies.enumerated().filter { _, z in
            !z.isHypnotized && !z.isUnderground && z.row == row && z.x > Double(col) - 0.15 && z.x <= 9.3
        }
        let anyEnemyOnBoard = zombies.contains { !$0.isHypnotized && !$0.isUnderground && $0.x <= 9.3 }

        switch plant.plantID {
        case .peaSunflower, .peaLilyPad:
            guard !laneEnemies.isEmpty else { return false }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .pea, row: row, x: originX, vx: 4.8, damage: spec.attackDamage))
            return true

        case .potPuffShroom:
            let shortRange = laneEnemies.contains { $0.element.x <= Double(col) + 3.6 }
            guard shortRange else { return false }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .spore, row: row, x: originX, vx: 4.6, damage: spec.attackDamage))
            return true

        case .sunScaredyShroom:
            guard !laneEnemies.isEmpty else { return false }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .sunSpore, row: row, x: originX, vx: 5.0, damage: spec.attackDamage))
            return true

        case .dualCactus, .sunPumpkinCactus:
            let hasTarget = laneEnemies.contains { !$0.element.isFlying || true }
            guard hasTarget else { return false }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .cactusThorn, row: row, x: originX, vx: 5.5, damage: spec.attackDamage, remainingPierces: 3))
            projectiles.append(ProjectileInstance(id: allocID(), kind: .cactusThorn, row: row, x: originX - 0.25, vx: 5.5, damage: spec.attackDamage, remainingPierces: 3))
            return true

        case .iceCattail:
            guard anyEnemyOnBoard else { return false }
            if let best = selectHighestPriorityTarget() {
                for offset in [0.0, -0.22] {
                    projectiles.append(ProjectileInstance(
                        id: allocID(), kind: .homingIceSpike, row: row,
                        x: originX + offset, vx: 5.4, damage: spec.attackDamage,
                        targetRow: best.row, targetZombieID: best.id
                    ))
                }
                return true
            }
            return false

        case .garlicChomper:
            guard plant.chewTimer <= 0 else { return false }
            if let (zi, z) = laneEnemies.first(where: { !$0.element.isFlying && abs($0.element.x - (Double(col) + 0.65)) <= 1.25 }) {
                let zSpec = HybridCatalog.zombie(z.zombieID)
                let isGiant = z.zombieID == .armoredGargantuar || z.zombieID == .zomboniGargantuar || z.zombieID == .redEyeGargantuar || z.zombieID == .hybridZombossMech || zSpec.isVehicle
                pendingAudioCues.append(.chomp)
                if !isGiant {
                    // Instant devour!
                    zombies[zi].hp = -9999
                    zombies[zi].helmetHP = 0
                    zombies[zi].shieldHP = 0
                    plant.chewTimer = 8.5
                    plant.hp = min(plant.maxHP, plant.hp + 120)
                } else {
                    applyDamageToZombie(index: zi, amount: 180, bypassShield: true, isFire: false, isCold: false)
                    divertZombieToAdjacentLane(index: zi)
                }
                return true
            }
            return false

        case .winterMelonFume:
            guard !laneEnemies.isEmpty else { return false }
            // 1) 5-cell piercing cryo fume ignoring screen doors
            for (zi, z) in laneEnemies where !z.isFlying && z.x <= Double(col) + 5.3 {
                applyDamageToZombie(index: zi, amount: 40, bypassShield: true, isFire: false, isCold: true)
            }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .fumeIceWave, row: row, x: originX, vx: 7.0, damage: 15, remainingPierces: 6))
            // 2) Lobbed Winter Melon at foremost zombie in lane
            if let front = laneEnemies.min(by: { $0.element.x < $1.element.x })?.element {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .winterMelon, row: row, x: originX,
                    vx: 3.8, damage: spec.attackDamage, isLobbed: true, targetX: max(originX + 0.5, front.x)
                ))
            }
            return true

        case .burgerShooter:
            guard anyEnemyOnBoard else { return false }
            let pool: [ProjectileKind] = [.firePea, .snowPea, .plasmaPea, .star, .butter, .cactusThorn, .melon, .winterMelon, .pea]
            for i in 0..<8 {
                let kind = rng.choose(pool) ?? .firePea
                let spreadVy = (Double(i) - 3.5) * 0.28
                let isLob = (kind == .melon || kind == .winterMelon || kind == .butter)
                let tx = laneEnemies.first?.element.x ?? (5.5 + rng.nextDouble() * 2.8)
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: kind, row: row, x: originX - Double(i % 3) * 0.12,
                    vx: isLob ? 4.0 : 5.2, vy: isLob ? 0 : spreadVy,
                    damage: spec.attackDamage, isLobbed: isLob, targetX: max(originX + 0.8, tx),
                    remainingPierces: kind == .cactusThorn || kind == .star ? 2 : 1
                ))
            }
            return true

        case .frostTallNut:
            guard !laneEnemies.isEmpty else { return false }
            for k in 0..<6 {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .snowPea, row: row,
                    x: originX - Double(k) * 0.14, vx: 5.0, damage: 20
                ))
            }
            return true

        case .goldMagnetNut:
            let metallicTargets = zombies.enumerated().filter { _, z in
                !z.isHypnotized && z.hp > 0 && abs(z.row - row) <= 2 && z.x <= Double(col) + 5.5 &&
                (z.helmetHP > 0 || z.shieldHP > 0) && HybridCatalog.zombie(z.zombieID).hasMetallicArmor &&
                z.zombieID != .hybridZombossMech
            }.sorted { $0.element.x < $1.element.x }
            guard !metallicTargets.isEmpty else { return false }

            pendingAudioCues.append(.magnetSteal)
            for (k, match) in metallicTargets.prefix(3).enumerated() {
                let zi = match.offset
                if zombies[zi].shieldHP > 0 {
                    zombies[zi].shieldHP = 0
                    zombies[zi].isHopping = false
                } else {
                    zombies[zi].helmetHP = 0
                }
                if zombies[zi].zombieID == .pogoShieldZombie {
                    zombies[zi].isHopping = false
                }
                if zombies[zi].zombieID == .armoredDiggerZombie && zombies[zi].isUnderground {
                    zombies[zi].isUnderground = false
                    zombies[zi].hasSurfaced = zombies[zi].x < 8.6
                    zombies[zi].butterTimer = max(zombies[zi].butterTimer, 1.0)
                }
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .stolenHelmet, row: row, x: originX - Double(k) * 0.16,
                    vx: 5.6, damage: 220, remainingPierces: 4
                ))
            }
            return true

        case .goldenMelonPult:
            guard !laneEnemies.isEmpty else { return false }
            let sorted = laneEnemies.sorted { $0.element.x < $1.element.x }
            for idx in 0..<min(2, sorted.count) {
                let target = sorted[idx].element
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .goldenMelon, row: row, x: originX - Double(idx) * 0.2,
                    vx: 3.9, damage: spec.attackDamage, isLobbed: true, targetX: max(originX + 0.5, target.x)
                ))
            }
            return true

        case .caishenMarigold:
            guard anyEnemyOnBoard else { return false }
            let roll = rng.nextDouble()
            if roll < 0.12 {
                // Diamond snipe!
                if let best = selectHighestPriorityTarget() {
                    projectiles.append(ProjectileInstance(
                        id: allocID(), kind: .goldIngot, row: row, x: originX,
                        vx: 6.2, damage: 650, targetRow: best.row, targetZombieID: best.id
                    ))
                    spawnCollectible(.blueDiamond, x: Double(col) + 0.5, y: Double(row) + 0.2, targetY: Double(row) + 0.6)
                }
            } else if roll < 0.45 {
                for k in 0..<3 {
                    if let best = selectHighestPriorityTarget() {
                        projectiles.append(ProjectileInstance(
                            id: allocID(), kind: .goldIngot, row: row, x: originX - Double(k) * 0.18,
                            vx: 5.8, damage: 180, targetRow: best.row, targetZombieID: best.id
                        ))
                    }
                }
                earnedCoins = min(9_999_990, earnedCoins + 50)
            } else {
                for k in 0..<5 {
                    projectiles.append(ProjectileInstance(
                        id: allocID(), kind: .goldIngot, row: row, x: originX - Double(k) * 0.14,
                        vx: 5.6, damage: 85, remainingPierces: 2
                    ))
                }
                earnedCoins = min(9_999_990, earnedCoins + 20)
            }
            return true

        case .doomCobCannon:
            guard anyEnemyOnBoard else { return false }
            let bestCluster = findDensestZombieCoordinate() ?? (row, 6.5)
            launchDoomCobMissile(fromRow: row, fromCol: col, targetRow: bestCluster.0, targetX: bestCluster.1)
            return true

        case .butterGloomShroom:
            var hitAny = false
            for (zi, z) in zombies.enumerated() where !z.isHypnotized && !z.isFlying && !z.isUnderground {
                if abs(z.row - row) <= 1 && abs(z.x - (Double(col) + 0.5)) <= 1.75 {
                    hitAny = true
                    applyDamageToZombie(index: zi, amount: spec.attackDamage, bypassShield: true, isFire: false, isCold: false)
                    if rng.nextDouble() < 0.32 && z.zombieID != .hybridZombossMech {
                        zombies[zi].butterTimer = max(zombies[zi].butterTimer, 3.0)
                    }
                }
            }
            if hitAny {
                effects.append(VisualEffectBurst(id: allocID(), style: .butterSplat, x: Double(col) + 0.5, row: Double(row), duration: 0.45))
            }
            return hitAny

        case .spikerockStarfruit:
            guard anyEnemyOnBoard else { return false }
            let dirs: [(Double, Double)] = [
                (-4.6, 0.0),    // backward against diggers!
                (0.0, -4.2),    // straight up
                (0.0, 4.2),     // straight down
                (4.0, -2.3),    // forward-up diagonal
                (4.0, 2.3)      // forward-down diagonal
            ]
            for (vx, vy) in dirs {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .star, row: row, x: Double(col) + 0.5,
                    vx: vx, vy: vy, damage: spec.attackDamage, remainingPierces: 2
                ))
            }
            return true

        case .tacoPult:
            guard !laneEnemies.isEmpty else { return false }
            if let front = laneEnemies.min(by: { $0.element.x < $1.element.x })?.element {
                let variant = rng.nextInt(3)
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .taco, row: row, x: originX,
                    vx: 4.0, damage: spec.attackDamage * (variant == 2 ? 2.0 : 1.0),
                    isLobbed: true, targetX: max(originX + 0.5, front.x), tacoVariant: variant
                ))
                return true
            }
            return false

        case .gatlingTorchPea:
            guard !laneEnemies.isEmpty else { return false }
            for k in 0..<4 {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .plasmaPea, row: row,
                    x: originX - Double(k) * 0.16, vx: 5.5, damage: spec.attackDamage
                ))
            }
            pendingAudioCues.append(.fireIgnite)
            return true

        case .seaNutTorpedo:
            guard !laneEnemies.isEmpty else { return false }
            if plant.torpedoReady,
               let (zi, z) = laneEnemies.first(where: { abs($0.element.x - (Double(col) + 0.6)) <= 1.5 && $0.element.totalRemainingHP >= 450 && $0.element.zombieID != .hybridZombossMech }) {
                plant.torpedoReady = false
                zombies[zi].hp = -9999
                zombies[zi].helmetHP = 0
                zombies[zi].shieldHP = 0
                effects.append(VisualEffectBurst(id: allocID(), style: .fireExplosion, x: z.x, row: Double(row), text: "🌊深水鱼雷秒杀!"))
                pendingAudioCues.append(.explosion)
                return true
            }
            projectiles.append(ProjectileInstance(id: allocID(), kind: .spore, row: row, x: originX, vx: 4.8, damage: spec.attackDamage))
            return true

        case .cherryRepeater:
            guard !laneEnemies.isEmpty else { return false }
            for k in 0..<2 {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .cherryPea, row: row,
                    x: originX - Double(k) * 0.22, vx: 4.8, damage: spec.attackDamage
                ))
            }
            return true

        case .hypnoPeashooter:
            guard !laneEnemies.isEmpty else { return false }
            projectiles.append(ProjectileInstance(
                id: allocID(), kind: .hypnoPea, row: row, x: originX, vx: 4.8, damage: spec.attackDamage
            ))
            return true

        case .supremeVipNut:
            var pushed = false
            for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == row && abs(zombies[zi].x - (Double(col) + 0.6)) <= 1.35 {
                if zombies[zi].zombieID != .hybridZombossMech {
                    zombies[zi].x = min(8.9, zombies[zi].x + 0.65)
                }
                applyDamageToZombie(index: zi, amount: spec.attackDamage, bypassShield: true, isFire: false, isCold: false)
                pushed = true
            }
            return pushed

        case .diamondSunflower:
            guard !laneEnemies.isEmpty else { return false }
            for (zi, _) in laneEnemies {
                applyDamageToZombie(index: zi, amount: spec.attackDamage, bypassShield: true, isFire: false, isCold: false)
            }
            effects.append(VisualEffectBurst(id: allocID(), style: .laserBeam, x: Double(col) + 0.6, row: Double(row), duration: 0.32))
            return true

        default:
            return false
        }
    }

    private func selectHighestPriorityTarget() -> ZombieInstance? {
        zombies
            .filter { !$0.isHypnotized && $0.totalRemainingHP > 0 && $0.x <= 9.2 }
            .min { a, b in
                if a.isFlying != b.isFlying { return a.isFlying }
                return a.x < b.x
            }
    }

    private func findDensestZombieCoordinate() -> (Int, Double)? {
        let enemies = zombies.filter { !$0.isHypnotized && $0.totalRemainingHP > 0 && $0.x <= 8.8 }
        guard !enemies.isEmpty else { return nil }
        var bestScore = -1.0
        var bestCoord = (enemies[0].row, enemies[0].x)
        for cand in enemies {
            var score = 0.0
            for other in enemies where abs(other.row - cand.row) <= 1 && abs(other.x - cand.x) <= 1.6 {
                score += Double(HybridCatalog.zombie(other.zombieID).threatWeight)
            }
            if score > bestScore {
                bestScore = score
                bestCoord = (cand.row, cand.x)
            }
        }
        return bestCoord
    }

    private func launchDoomCobMissile(fromRow: Int, fromCol: Int, targetRow: Int, targetX: Double) {
        pendingAudioCues.append(.cobLaunch)
        projectiles.append(ProjectileInstance(
            id: allocID(), kind: .doomCobRocket, row: fromRow,
            x: Double(fromCol) + 1.0, vx: 5.5, damage: 1800,
            isLobbed: true, sourceCol: fromCol, targetX: min(max(0.5, targetX), 8.5), targetRow: targetRow
        ))
    }

    // MARK: - Special Instant & AoE Triggers

    private func triggerFrostBlover(atRow row: Int, col: Int) {
        fogBlownAwayTimer = 30.0
        projectiles.removeAll { $0.kind == .bossFireball }
        for zi in zombies.indices where !zombies[zi].isHypnotized {
            if zombies[zi].isFlying {
                zombies[zi].hp = -9999
                zombies[zi].helmetHP = 0
                effects.append(VisualEffectBurst(id: allocID(), style: .frostNova, x: zombies[zi].x, row: Double(zombies[zi].row), text: "吹飞气球!"))
            } else {
                if zombies[zi].zombieID != .hybridZombossMech {
                    zombies[zi].x = min(8.95, zombies[zi].x + 0.55)
                }
                applyDamageToZombie(index: zi, amount: 80, bypassShield: true, isFire: false, isCold: true)
                if !HybridCatalog.zombie(zombies[zi].zombieID).chillImmune {
                    zombies[zi].freezeTimer = max(zombies[zi].freezeTimer, 2.2)
                }
            }
        }
        // Fire 6 ice peas down every row (authentic Ice Blover bonus — elevated wind clears roof slope!)
        for r in 0..<cells.count {
            for k in 0..<6 {
                projectiles.append(ProjectileInstance(
                    id: allocID(), kind: .snowPea, row: r,
                    x: 0.4 + Double(k) * 0.25, vx: 5.6, damage: 20, sourceCol: 4
                ))
            }
        }
        effects.append(VisualEffectBurst(id: allocID(), style: .frostNova, x: Double(col) + 0.5, row: Double(row), text: "❄️寒冰飓风清雾!"))
    }

    private func triggerRowFireBlast(row: Int, damage: Double, leaveCarpet: Bool) {
        for c in 0..<cells[row].count {
            cells[row][c].iceTrailTimer = 0
            if leaveCarpet {
                cells[row][c].flameCarpetTimer = 7.0
            }
        }
        // Destroy Boss Iceballs in this row!
        projectiles.removeAll { $0.kind == .bossIceball && $0.row == row }

        for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == row {
            applyDamageToZombie(index: zi, amount: damage, bypassShield: true, isFire: true, isCold: false)
        }
        effects.append(VisualEffectBurst(id: allocID(), style: .fireExplosion, x: 4.5, row: Double(row), text: "🔥烈焰焚行!"))
    }

    private func triggerRowFrostWave(row: Int, damage: Double, freezeSeconds: Double) {
        projectiles.removeAll { $0.kind == .bossFireball && $0.row == row }
        for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == row {
            applyDamageToZombie(index: zi, amount: damage, bypassShield: true, isFire: false, isCold: true)
            if !HybridCatalog.zombie(zombies[zi].zombieID).chillImmune {
                zombies[zi].freezeTimer = max(zombies[zi].freezeTimer, freezeSeconds)
            }
        }
        effects.append(VisualEffectBurst(id: allocID(), style: .frostNova, x: 4.5, row: Double(row), text: "❄️极寒冰封!"))
        pendingAudioCues.append(.frostHit)
    }

    private func triggerHypnoDoomShroom(centerRow: Int, centerCol: Int) {
        if centerRow >= 0 && centerRow < cells.count && centerCol >= 0 && centerCol < cells[centerRow].count {
            let isWater = stage.scene.isWaterRow(centerRow)
            if !isWater && !stage.scene.isRoof &&
               cells[centerRow][centerCol].basePlant == nil &&
               cells[centerRow][centerCol].mainPlant == nil &&
               cells[centerRow][centerCol].outerPlant == nil {
                cells[centerRow][centerCol].craterTimer = 25.0
            }
        }
        let cx = Double(centerCol) + 0.5
        for zi in zombies.indices where !zombies[zi].isHypnotized {
            if abs(zombies[zi].row - centerRow) <= 2 && abs(zombies[zi].x - cx) <= 2.8 {
                if zombies[zi].zombieID == .hybridZombossMech {
                    applyDamageToZombie(index: zi, amount: 1800, bypassShield: true, isFire: false, isCold: false)
                } else if zombies[zi].totalRemainingHP <= 900 && !cheats.oneHitKill {
                    hypnotizeZombie(index: zi)
                } else {
                    applyDamageToZombie(index: zi, amount: 1200, bypassShield: true, isFire: false, isCold: false)
                    if zombies[zi].hp > 0 {
                        hypnotizeZombie(index: zi)
                    }
                }
            }
        }
        effects.append(VisualEffectBurst(
            id: allocID(), style: .hypnoDoomCloud,
            x: cx, row: Double(centerRow), text: "💜魅惑核爆!", duration: 1.4
        ))
        pendingAudioCues.append(.hypnoMindControl)
    }

    private func detonateSunPotatoMine(row: Int, col: Int) {
        let cx = Double(col) + 0.5
        for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == row && abs(zombies[zi].x - cx) <= 1.15 {
            applyDamageToZombie(index: zi, amount: 1800, bypassShield: true, isFire: true, isCold: false)
        }
        spawnCollectible(.normalSun, x: cx - 0.18, y: Double(row) + 0.2, targetY: Double(row) + 0.6)
        spawnCollectible(.normalSun, x: cx + 0.18, y: Double(row) + 0.2, targetY: Double(row) + 0.6)
        effects.append(VisualEffectBurst(id: allocID(), style: .fireExplosion, x: cx, row: Double(row), text: "💥爆阳 +50☀️"))
        pendingAudioCues.append(.explosion)
    }

    private func triggerSquashSlam(row: Int, col: Int, damage: Double) {
        let cx = Double(col) + 0.55
        for zi in zombies.indices where !zombies[zi].isHypnotized && !zombies[zi].isFlying && zombies[zi].row == row && abs(zombies[zi].x - cx) <= 1.25 {
            applyDamageToZombie(index: zi, amount: damage, bypassShield: true, isFire: false, isCold: false)
        }
        effects.append(VisualEffectBurst(id: allocID(), style: .fireExplosion, x: cx, row: Double(row), text: "💢窝瓜泰山压顶!"))
        pendingAudioCues.append(.gargantuarThump)
    }

    private func hypnotizeZombie(index zi: Int) {
        guard zombies[zi].zombieID != .hybridZombossMech else { return }
        zombies[zi].isHypnotized = true
        zombies[zi].isFlying = false
        zombies[zi].isUnderground = false
        zombies[zi].hasSurfaced = false
        zombies[zi].isHopping = false
        zombies[zi].chillTimer = 0
        zombies[zi].freezeTimer = 0
        zombies[zi].butterTimer = 0
        zombies[zi].poisonTimer = 0
        zombies[zi].hp = max(zombies[zi].hp, zombies[zi].maxHP)
    }

    private func divertZombieToAdjacentLane(index zi: Int) {
        let zID = zombies[zi].zombieID
        let zSpec = HybridCatalog.zombie(zID)
        // Vehicles, Gargantuars, and Zomboss cannot be lane-diverted by Garlic Chomper
        if zSpec.isVehicle || zID == .armoredGargantuar || zID == .redEyeGargantuar || zID == .zomboniGargantuar || zID == .hybridZombossMech {
            zombies[zi].poisonTimer = 5.0
            return
        }
        let curRow = zombies[zi].row
        var candidates: [Int] = []
        if curRow > 0 && stage.scene.isWaterRow(curRow - 1) == stage.scene.isWaterRow(curRow) {
            candidates.append(curRow - 1)
        }
        if curRow + 1 < cells.count && stage.scene.isWaterRow(curRow + 1) == stage.scene.isWaterRow(curRow) {
            candidates.append(curRow + 1)
        }
        if let nextRow = rng.choose(candidates) {
            zombies[zi].row = nextRow
        }
        zombies[zi].poisonTimer = 5.0
    }

    // MARK: - Projectiles Update

    private func updateProjectiles(dt: Double) {
        var survivors: [ProjectileInstance] = []
        survivors.reserveCapacity(projectiles.count)

        for var p in projectiles {
            // Enemy / Boss projectiles
            if p.isEnemy || p.kind == .bossFireball || p.kind == .bossIceball {
                if tickEnemyProjectile(&p, dt: dt) {
                    survivors.append(p)
                }
                continue
            }

            // Homing projectiles (Ice Cattail & Caishen Gold Ingot)
            if p.kind == .homingIceSpike || (p.kind == .goldIngot && p.targetZombieID != nil) {
                if let tid = p.targetZombieID,
                   let target = zombies.first(where: { $0.id == tid && !$0.isHypnotized && $0.totalRemainingHP > 0 }) {
                    let dx = target.x - p.x
                    let dy = Double(target.row) - (Double(p.row) + p.yOffset)
                    let dist = max(0.05, hypot(dx, dy))
                    let speed = 5.8
                    p.x += (dx / dist) * speed * dt
                    p.yOffset += (dy / dist) * speed * dt
                    if dist <= 0.42 {
                        if let zi = zombies.firstIndex(where: { $0.id == tid }) {
                            if p.kind == .homingIceSpike && zombies[zi].isFlying {
                                zombies[zi].isFlying = false
                            }
                            applyDamageToZombie(
                                index: zi, amount: p.damage,
                                bypassShield: p.kind == .goldIngot,
                                isFire: false, isCold: p.kind == .homingIceSpike
                            )
                        }
                        continue
                    }
                    if p.x >= -0.5 && p.x <= 9.8 {
                        survivors.append(p)
                    }
                    continue
                } else {
                    p.targetZombieID = selectHighestPriorityTarget()?.id
                }
            }

            // Lobbed ballistic projectiles (bypass roof slope & screen-door shields!)
            if p.isLobbed {
                let totalSpan = max(0.6, abs(p.targetX - p.startX))
                let flightDuration = max(0.35, totalSpan / max(2.2, p.vx))
                p.lobProgress += dt / flightDuration
                p.x = p.startX + (p.targetX - p.startX) * min(1.0, p.lobProgress)
                let arc = 4.0 * p.lobProgress * (1.0 - p.lobProgress)
                p.yOffset = -arc * (p.kind == .doomCobRocket ? 2.4 : 1.15)

                if p.lobProgress >= 1.0 {
                    resolveLobbedImpact(p)
                    continue
                }
                survivors.append(p)
                continue
            }

            // Straight / Diagonal projectiles
            p.x += p.vx * dt
            p.yOffset += (p.vy * dt) / 1.0

            let effectiveRowDouble = Double(p.row) + p.yOffset
            let currentRow = Int(effectiveRowDouble.rounded())
            guard p.x >= -0.6 && p.x <= 9.6 && currentRow >= 0 && currentRow < cells.count else {
                continue
            }

            // Torch-nut ignition check (instance-exact deduplication via processedTorchPlantIDs: SnowPea -> Pea on 1st Torch-nut -> 2x FirePea on 2nd Torch-nut, strictly capped at 2x)!
            let colIdx = Int(p.x)
            if colIdx >= 0 && colIdx < cells[currentRow].count,
               let torch = cells[currentRow][colIdx].mainPlant,
               torch.plantID == .torchNut,
               !p.processedTorchPlantIDs.contains(torch.id) {
                p.processedTorchPlantIDs.insert(torch.id)
                p.lastTorchCol = colIdx
                switch p.kind {
                case .snowPea:
                    p.kind = .pea
                    p.damage = p.basePeaDamage
                    p.hasIgnitedToFire = false
                case .pea:
                    if !p.hasIgnitedToFire {
                        p.kind = .firePea
                        p.damage = p.basePeaDamage * 2.0
                        p.hasIgnitedToFire = true
                        pendingAudioCues.append(.fireIgnite)
                    }
                default:
                    break
                }
            }

            // Counter Boss Fireball / Iceball in lane
            if p.kind == .firePea || p.kind == .plasmaPea {
                if let bi = projectiles.firstIndex(where: { $0.kind == .bossIceball && $0.row == currentRow && abs($0.x - p.x) < 0.5 }) {
                    projectiles[bi].damage -= p.damage
                }
            } else if p.kind == .snowPea {
                if let bi = projectiles.firstIndex(where: { $0.kind == .bossFireball && $0.row == currentRow && abs($0.x - p.x) < 0.5 }) {
                    projectiles[bi].damage -= p.damage * 2.0
                }
            }

            // Hit check against enemy zombies
            var consumed = false
            for zi in zombies.indices {
                let z = zombies[zi]
                guard !z.isHypnotized && !z.isUnderground && z.totalRemainingHP > 0 else { continue }
                guard !p.hitZombieIDs.contains(z.id) else { continue }
                guard z.row == currentRow && abs(z.x - p.x) <= 0.42 else { continue }

                if z.isFlying && p.kind != .cactusThorn && p.kind != .star && p.kind != .homingIceSpike {
                    continue
                }
                if z.isFlying && p.kind == .cactusThorn {
                    zombies[zi].isFlying = false
                }

                let bypassShield = (p.kind == .cactusThorn || p.kind == .fumeIceWave || p.kind == .plasmaPea || p.kind == .stolenHelmet || p.kind == .goldIngot)
                let isFire = (p.kind == .firePea || p.kind == .plasmaPea)
                let isCold = (p.kind == .snowPea || p.kind == .fumeIceWave)
                applyDamageToZombie(index: zi, amount: p.damage, bypassShield: bypassShield, isFire: isFire, isCold: isCold)

                // Splash / Special on-hit effects
                if isFire {
                    for ozi in zombies.indices where ozi != zi && !zombies[ozi].isHypnotized && zombies[ozi].row == currentRow && abs(zombies[ozi].x - z.x) <= 0.85 {
                        applyDamageToZombie(index: ozi, amount: p.damage * 0.4, bypassShield: true, isFire: true, isCold: false)
                    }
                } else if p.kind == .cherryPea {
                    for ozi in zombies.indices where !zombies[ozi].isHypnotized && abs(zombies[ozi].row - currentRow) <= 1 && abs(zombies[ozi].x - z.x) <= 1.15 {
                        applyDamageToZombie(index: ozi, amount: p.damage * 0.75, bypassShield: true, isFire: true, isCold: false)
                    }
                    effects.append(VisualEffectBurst(id: allocID(), style: .cherryBlast, x: z.x, row: Double(currentRow), duration: 0.45))
                    pendingAudioCues.append(.explosion)
                } else if p.kind == .hypnoPea {
                    // Intact front screen door blocks front Hypno-Pea hypnosis!
                    if (bypassShield || zombies[zi].shieldHP <= 0) && rng.nextDouble() < 0.22 && z.zombieID != .hybridZombossMech {
                        hypnotizeZombie(index: zi)
                        pendingAudioCues.append(.hypnoMindControl)
                    }
                }

                p.hitZombieIDs.insert(z.id)
                p.remainingPierces -= 1
                pendingAudioCues.append(isFire ? .fireIgnite : .peaHit)
                if p.remainingPierces <= 0 {
                    consumed = true
                    break
                }
            }

            // Authentic Roof Slope & Ridge Block (`blockedByRoofTileAfterHitCheck`, aligned with visual ridge at x = 4.5):
            // Sloped columns 0..3 hit adjacent col + 1 zombies cleanly above, then impact rising clay tiles / ridge curb at x > sourceCol + 1.65;
            // Flat rooftop columns 4..8 (`sourceCol >= 4`), high Cactus thorns, Starfruit stars, homing spikes, fume waves, lobbed pults, and enemy shots are unobstructed!
            if !consumed && blockedByRoofTileAfterHitCheck(p) {
                consumed = true
            }

            if !consumed {
                survivors.append(p)
            }
        }

        projectiles = survivors
    }

    private func resolveLobbedImpact(_ p: ProjectileInstance) {
        let hitRow = p.kind == .doomCobRocket ? p.targetRow : p.row
        let hx = p.targetX

        if p.kind == .doomCobRocket {
            for zi in zombies.indices where !zombies[zi].isHypnotized {
                if abs(zombies[zi].row - hitRow) <= 2 && abs(zombies[zi].x - hx) <= 2.4 {
                    applyDamageToZombie(index: zi, amount: p.damage, bypassShield: true, isFire: true, isCold: false)
                }
            }
            effects.append(VisualEffectBurst(
                id: allocID(), style: .doomNuclearCloud,
                x: hx, row: Double(hitRow), text: "☢️毁灭核打击!", duration: 1.35
            ))
            pendingAudioCues.append(.doomExplosion)
            return
        }

        pendingAudioCues.append(.melonImpact)
        for zi in zombies.indices where !zombies[zi].isHypnotized && !zombies[zi].isUnderground {
            let rowDist = abs(zombies[zi].row - hitRow)
            let xDist = abs(zombies[zi].x - hx)
            guard rowDist <= 1 && xDist <= 1.25 else { continue }

            let isPrimary = (rowDist == 0 && xDist <= 0.65)
            let dmg = isPrimary ? p.damage : p.damage * 0.55
            let isCold = (p.kind == .winterMelon)
            applyDamageToZombie(index: zi, amount: dmg, bypassShield: true, isFire: false, isCold: isCold)

            if p.kind == .butter && isPrimary && zombies[zi].zombieID != .hybridZombossMech {
                zombies[zi].butterTimer = max(zombies[zi].butterTimer, 3.2)
            } else if p.kind == .taco {
                if p.tacoVariant == 0 && isPrimary && zombies[zi].zombieID != .hybridZombossMech {
                    zombies[zi].butterTimer = max(zombies[zi].butterTimer, 3.0)
                } else if p.tacoVariant == 1 {
                    applyDamageToZombie(index: zi, amount: 45, bypassShield: true, isFire: true, isCold: false)
                }
            } else if p.kind == .goldenMelon && isPrimary {
                let roll = rng.nextDouble()
                if roll < 0.30 {
                    if !HybridCatalog.zombie(zombies[zi].zombieID).chillImmune {
                        zombies[zi].chillTimer = max(zombies[zi].chillTimer, 5.0)
                    }
                } else if roll < 0.48 {
                    spawnCollectible(.giantSun, x: hx, y: Double(hitRow) + 0.2, targetY: Double(hitRow) + 0.6)
                } else if roll < 0.60 {
                    zombies[zi].helmetHP = 0
                    zombies[zi].shieldHP = 0
                    spawnCollectible(.goldCoin, x: hx, y: Double(hitRow) + 0.2, targetY: Double(hitRow) + 0.65)
                } else if roll < 0.66 && zombies[zi].zombieID != .hybridZombossMech {
                    hypnotizeZombie(index: zi)
                } else if rng.nextDouble() < 0.35 {
                    spawnCollectible(.silverCoin, x: hx, y: Double(hitRow) + 0.2, targetY: Double(hitRow) + 0.65)
                }
            }
        }
    }

    private func tickEnemyProjectile(_ p: inout ProjectileInstance, dt: Double) -> Bool {
        if p.kind == .bossFireball || p.kind == .bossIceball {
            if p.damage <= 0 {
                effects.append(VisualEffectBurst(
                    id: allocID(), style: p.kind == .bossFireball ? .frostNova : .fireExplosion,
                    x: p.x, row: Double(p.row), text: "元素抵消!"
                ))
                return false
            }
            p.x += p.vx * dt
            let col = Int(p.x)
            if col >= 0 && col < cells[p.row].count && !cheats.invinciblePlants {
                // Crush non-unchewable plants in path unless neutralized!
                if let main = cells[p.row][col].mainPlant,
                   !HybridCatalog.plant(main.plantID).unchewableGround {
                    if (main.plantID == .frostTallNut || main.plantID == .supremeVipNut) && p.kind == .bossFireball {
                        damageCellTopPlant(row: p.row, col: col, amount: 1000, chillPlant: false, isCrushAttack: true)
                        return false
                    }
                    if (main.plantID == .torchNut || main.plantID == .jalapenoNut || main.plantID == .supremeVipNut) && p.kind == .bossIceball {
                        damageCellTopPlant(row: p.row, col: col, amount: 800, chillPlant: false, isCrushAttack: true)
                        return false
                    }
                    handlePlantDeath(main, row: p.row, col: col)
                    cells[p.row][col].outerPlant = nil
                    cells[p.row][col].mainPlant = nil
                    if main.plantID == .doomCobCannon, let pc = main.pairedCol, pc >= 0, pc < cells[p.row].count {
                        cells[p.row][pc].outerPlant = nil
                        cells[p.row][pc].mainPlant = nil
                    }
                }
            }
            return p.x >= -0.3
        }

        // Enemy Pea or Enemy IceBall
        if p.isLobbed {
            p.lobProgress += dt * 1.15
            p.x = p.startX + (p.targetX - p.startX) * min(1.0, p.lobProgress)
            p.yOffset = -4.0 * p.lobProgress * (1.0 - p.lobProgress) * 1.1
            if p.lobProgress >= 1.0 {
                let col = min(max(0, Int(p.targetX)), cells[p.row].count - 1)
                damageCellTopPlant(row: p.row, col: col, amount: p.damage, chillPlant: true)
                return false
            }
            return true
        } else {
            p.x += p.vx * dt
            let col = Int(p.x)
            if col >= 0 && col < cells[p.row].count {
                if cells[p.row][col].chewableTargetPlant != nil {
                    damageCellTopPlant(row: p.row, col: col, amount: p.damage, chillPlant: false)
                    return false
                }
            }
            return p.x >= -0.4
        }
    }

    /// Normalized roof height [0.0 .. 1.0]: sloped columns 0..3 climb linearly toward visual ridge x=4.5, columns 4..8 sit on flat rooftop 1.0.
    public func roofElevation(atX x: Double) -> Double {
        guard stage.scene.isRoof else { return 0.0 }
        if x >= 4.5 { return 1.0 }
        return max(0.0, x / 4.5)
    }

    private func blockedByRoofTileAfterHitCheck(_ p: ProjectileInstance) -> Bool {
        guard stage.scene.isRoof,
              !p.isLobbed,
              !p.isEnemy,
              p.vx > 0,
              abs(p.vy) < 0.01,
              p.sourceCol <= 3 else { return false }

        let isLowStraightShot =
            p.kind == .pea || p.kind == .snowPea || p.kind == .firePea || p.kind == .plasmaPea ||
            p.kind == .spore || p.kind == .sunSpore || p.kind == .hypnoPea || p.kind == .cherryPea ||
            p.kind == .stolenHelmet || (p.kind == .goldIngot && p.targetZombieID == nil)
        guard isLowStraightShot else { return false }

        let launchCenter = Double(p.sourceCol) + 0.5
        let launchElev = roofElevation(atX: launchCenter)
        let groundElev = roofElevation(atX: p.x)
        return (groundElev - launchElev) > 0.255 || (p.x - launchCenter) > 1.15
    }

    private func damageCellTopPlant(row: Int, col: Int, amount: Double, chillPlant: Bool, isCrushAttack: Bool = false) {
        guard !cheats.invinciblePlants else { return }
        if var outer = cells[row][col].outerPlant {
            outer.hp -= amount
            if chillPlant { outer.chillDebuffTimer = 4.0 }
            cells[row][col].outerPlant = outer.hp > 0 ? outer : nil
            return
        }
        if var main = cells[row][col].mainPlant, main.plantID != .hologramProjector {
            var actual = (main.plantID == .sunScaredyShroom && main.isCowering) ? amount * 0.2 : amount
            if isCrushAttack {
                if main.plantID == .frostTallNut || main.plantID == .supremeVipNut {
                    actual = min(actual, 1000.0)
                } else if main.plantID == .cryoSpikerock {
                    actual = min(actual, main.maxHP / 9.0)
                } else if main.plantID == .spikerockStarfruit {
                    actual = main.maxHP
                }
            }
            main.hp -= actual
            if chillPlant { main.chillDebuffTimer = 4.0 }
            if main.hp <= 0 {
                handlePlantDeath(main, row: row, col: col)
                cells[row][col].mainPlant = nil
                if main.plantID == .doomCobCannon, let pc = main.pairedCol, pc >= 0, pc < cells[row].count {
                    cells[row][pc].mainPlant = nil
                }
            } else {
                cells[row][col].mainPlant = main
                if main.plantID == .doomCobCannon, let pc = main.pairedCol, pc >= 0, pc < cells[row].count, var partner = cells[row][pc].mainPlant {
                    partner.hp = main.hp
                    if chillPlant { partner.chillDebuffTimer = 4.0 }
                    cells[row][pc].mainPlant = partner
                }
            }
            return
        }
        if var base = cells[row][col].basePlant {
            base.hp -= amount
            if base.hp <= 0 {
                cells[row][col].basePlant = nil
                let isWater = stage.scene.isWaterRow(row)
                if isWater || stage.scene.isRoof {
                    if let mp = cells[row][col].mainPlant {
                        let mSpec = HybridCatalog.plant(mp.plantID)
                        if (isWater && !mSpec.aquaticOnly && !mSpec.amphibious) || (stage.scene.isRoof && !isWater) {
                            cells[row][col].outerPlant = nil
                            cells[row][col].mainPlant = nil
                            if mp.plantID == .doomCobCannon, let pc = mp.pairedCol, pc >= 0, pc < cells[row].count {
                                cells[row][pc].mainPlant = nil
                            }
                        }
                    } else if stage.scene.isRoof || isWater {
                        cells[row][col].outerPlant = nil
                    }
                }
            } else {
                cells[row][col].basePlant = base
            }
        }
    }

    private func handlePlantDeath(_ plant: PlantInstance, row: Int, col: Int) {
        switch plant.plantID {
        case .jalapenoNut:
            triggerRowFireBlast(row: row, damage: 1800, leaveCarpet: false)
            pendingAudioCues.append(.explosion)
        case .frostTallNut:
            for r in 0..<cells.count {
                triggerRowFrostWave(row: r, damage: 120, freezeSeconds: 3.5)
            }
        case .squashNut:
            triggerSquashSlam(row: row, col: col, damage: 1800)
        case .supremeVipNut:
            for _ in 0..<4 {
                spawnCollectible(.giantSun, x: Double(col) + 0.5, y: Double(row) + 0.2, targetY: Double(row) + 0.6)
            }
        default:
            break
        }
    }

    // MARK: - Zombies Update

    private func applyDamageToZombie(index zi: Int, amount: Double, bypassShield: Bool, isFire: Bool, isCold: Bool) {
        guard zi >= 0 && zi < zombies.count else { return }
        guard zombies[zi].spawnProtectionTimer <= 0 else { return }
        if cheats.oneHitKill && !zombies[zi].isHypnotized {
            zombies[zi].shieldHP = 0
            zombies[zi].helmetHP = 0
            zombies[zi].hp = -9999
            return
        }

        let spec = HybridCatalog.zombie(zombies[zi].zombieID)
        zombies[zi].hitFlashTimer = 0.14

        let blockedColdByFrontShield = (!bypassShield && zombies[zi].shieldHP > 0 && (zombies[zi].zombieID == .bucketScreenDoorZombie || zombies[zi].zombieID == .pogoShieldZombie))
        if isFire {
            zombies[zi].chillTimer = 0
            zombies[zi].freezeTimer = 0
        } else if isCold && !spec.chillImmune && !blockedColdByFrontShield {
            zombies[zi].chillTimer = max(zombies[zi].chillTimer, 5.5)
        }

        var rem = amount
        if !bypassShield && zombies[zi].shieldHP > 0 {
            let absorbed = min(zombies[zi].shieldHP, rem)
            zombies[zi].shieldHP -= absorbed
            rem -= absorbed
            if zombies[zi].shieldHP <= 0 && zombies[zi].zombieID == .newspaperGatlingZombie && !zombies[zi].isEnraged {
                zombies[zi].isEnraged = true
                zombies[zi].speedCellsPerSec *= 2.1
            }
        }
        if rem > 0 && zombies[zi].helmetHP > 0 {
            let absorbed = min(zombies[zi].helmetHP, rem)
            zombies[zi].helmetHP -= absorbed
            rem -= absorbed
        }
        if rem > 0 {
            zombies[zi].hp -= rem
        }
    }

    private func updateZombies(dt: Double) {
        var spawnedExtras: [ZombieInstance] = []
        var deadIndices: [Int] = []

        let rowHasFlagAura: [Bool] = (0..<cells.count).map { r in
            zombies.contains { !$0.isHypnotized && $0.row == r && $0.zombieID == .flagFrenzyZombie && $0.hp > 0 }
        }

        for zi in zombies.indices {
            if zombies[zi].hp <= 0 {
                deadIndices.append(zi)
                continue
            }

            zombies[zi].animPhase += dt * 4.5
            if zombies[zi].spawnProtectionTimer > 0 { zombies[zi].spawnProtectionTimer = max(0, zombies[zi].spawnProtectionTimer - dt) }
            if zombies[zi].smashCooldown > 0 { zombies[zi].smashCooldown = max(0, zombies[zi].smashCooldown - dt) }
            if zombies[zi].hitFlashTimer > 0 { zombies[zi].hitFlashTimer = max(0, zombies[zi].hitFlashTimer - dt) }
            if zombies[zi].chillTimer > 0 { zombies[zi].chillTimer = max(0, zombies[zi].chillTimer - dt) }
            if zombies[zi].poisonTimer > 0 {
                zombies[zi].poisonTimer = max(0, zombies[zi].poisonTimer - dt)
                zombies[zi].hp -= 28.0 * dt
                if zombies[zi].hp <= 0 {
                    deadIndices.append(zi)
                    continue
                }
            }
            if zombies[zi].freezeTimer > 0 {
                zombies[zi].freezeTimer = max(0, zombies[zi].freezeTimer - dt)
                continue
            }
            if zombies[zi].butterTimer > 0 {
                zombies[zi].butterTimer = max(0, zombies[zi].butterTimer - dt)
                continue
            }

            // Allied Hypnotized Zombie / Allied Red-Eye Gargantuar (including hypnotized Disco summons)!
            if zombies[zi].isHypnotized {
                if zombies[zi].zombieID == .flameDiscoZombie && zombies[zi].hp > 0 && zombies[zi].spawnDepth < 3 {
                    zombies[zi].summonTimer -= dt
                    if zombies[zi].summonTimer <= 0 {
                        zombies[zi].summonTimer = 8.5
                        let offsets: [(Int, Double)] = [(0, -0.75), (0, 0.75), (-1, 0.0), (1, 0.0)]
                        let dancerSpec = HybridCatalog.zombie(.flameBackupDancer)
                        for (dr, dx) in offsets {
                            let nr = zombies[zi].row + dr
                            if nr >= 0 && nr < cells.count && !stage.scene.isWaterRow(nr) {
                                var dancer = ZombieInstance(
                                    id: allocID(), spec: dancerSpec, row: nr,
                                    x: min(8.6, max(0.4, zombies[zi].x + dx)), phase: rng.nextDouble() * 6.28
                                )
                                dancer.isHypnotized = true
                                dancer.spawnDepth = zombies[zi].spawnDepth + 1
                                spawnedExtras.append(dancer)
                            }
                        }
                    }
                }
                zombies[zi].x += (zombies[zi].isAlliedRedEye ? 0.34 : 0.28) * dt
                for ozi in zombies.indices where ozi != zi && !zombies[ozi].isHypnotized && zombies[ozi].row == zombies[zi].row && zombies[ozi].hp > 0 {
                    if abs(zombies[ozi].x - zombies[zi].x) <= 0.55 {
                        let allyDPS = zombies[zi].isAlliedRedEye ? 1400.0 : 260.0
                        applyDamageToZombie(index: ozi, amount: allyDPS * dt, bypassShield: true, isFire: false, isCold: false)
                        zombies[zi].hp -= 95.0 * dt
                        zombies[zi].x -= 0.15 * dt
                    }
                }
                if zombies[zi].x > 9.6 {
                    zombies[zi].suppressDeathrattle = true
                    zombies[zi].hp = -1
                }
                continue
            }

            // Boss AI: Dr. Zomboss Hybrid Mech
            if zombies[zi].zombieID == .hybridZombossMech {
                tickZombossMech(index: zi, dt: dt, spawnedExtras: &spawnedExtras)
                continue
            }

            let spec = HybridCatalog.zombie(zombies[zi].zombieID)

            // Digger tunneling to left edge then walking rightward!
            if zombies[zi].isUnderground {
                zombies[zi].x -= 0.65 * dt
                if zombies[zi].x <= 0.35 {
                    zombies[zi].x = 0.35
                    zombies[zi].isUnderground = false
                    zombies[zi].hasSurfaced = true
                }
                continue
            }

            // Ranged zombie shooters (Conehead Pea, Enraged Newspaper Gatling, Pea Zomboni, Balloon Bomber, Cryo Catapult)
            zombies[zi].shootTimer -= dt
            if zombies[zi].shootTimer <= 0 {
                switch zombies[zi].zombieID {
                case .coneheadPeaZombie:
                    zombies[zi].shootTimer = 2.2
                    projectiles.append(ProjectileInstance(id: allocID(), kind: .enemyPea, row: zombies[zi].row, x: zombies[zi].x - 0.2, vx: -4.2, damage: 20, isEnemy: true))
                case .newspaperGatlingZombie where zombies[zi].isEnraged:
                    zombies[zi].shootTimer = 1.4
                    for k in 0..<3 {
                        projectiles.append(ProjectileInstance(id: allocID(), kind: .enemyPea, row: zombies[zi].row, x: zombies[zi].x - Double(k) * 0.15, vx: -4.8, damage: 18, isEnemy: true))
                    }
                case .peaZomboni:
                    zombies[zi].shootTimer = 1.65
                    projectiles.append(ProjectileInstance(id: allocID(), kind: .enemyPea, row: zombies[zi].row, x: zombies[zi].x - 0.3, vx: -4.6, damage: 22, isEnemy: true))
                    projectiles.append(ProjectileInstance(id: allocID(), kind: .enemyPea, row: zombies[zi].row, x: zombies[zi].x - 0.5, vx: -4.6, damage: 22, isEnemy: true))
                case .balloonBomberZombie where zombies[zi].isFlying:
                    zombies[zi].shootTimer = 3.2
                    let c = Int(zombies[zi].x)
                    if c >= 0 && c < cells[zombies[zi].row].count {
                        damageCellTopPlant(row: zombies[zi].row, col: c, amount: 95, chillPlant: false)
                    }
                case .cryoCatapultZombie where zombies[zi].catapultAmmo > 0 && zombies[zi].x <= 7.8:
                    zombies[zi].shootTimer = 2.5
                    if let targetCol = (0..<cells[zombies[zi].row].count).first(where: { cells[zombies[zi].row][$0].topAttackablePlant != nil }) {
                        zombies[zi].catapultAmmo -= 1
                        projectiles.append(ProjectileInstance(
                            id: allocID(), kind: .enemyIceBall, row: zombies[zi].row,
                            x: zombies[zi].x - 0.2, vx: -3.6, damage: 85,
                            isLobbed: true, targetX: Double(targetCol) + 0.5, isEnemy: true
                        ))
                    }
                default:
                    zombies[zi].shootTimer = 2.0
                }
            }

            // Flame Disco Zombie summoning Flame Backup Dancers
            if zombies[zi].zombieID == .flameDiscoZombie && zombies[zi].hp > 0 && zombies[zi].spawnDepth < 3 {
                zombies[zi].summonTimer -= dt
                if zombies[zi].summonTimer <= 0 {
                    zombies[zi].summonTimer = 8.5
                    let offsets: [(Int, Double)] = [(0, -0.75), (0, 0.75), (-1, 0.0), (1, 0.0)]
                    let dancerSpec = HybridCatalog.zombie(.flameBackupDancer)
                    for (dr, dx) in offsets {
                        let nr = zombies[zi].row + dr
                        if nr >= 0 && nr < cells.count && !stage.scene.isWaterRow(nr) {
                            var dancer = ZombieInstance(
                                id: allocID(), spec: dancerSpec, row: nr,
                                x: min(8.6, max(0.4, zombies[zi].x + dx)), phase: rng.nextDouble() * 6.28
                            )
                            dancer.spawnDepth = zombies[zi].spawnDepth + 1
                            spawnedExtras.append(dancer)
                        }
                    }
                }
            }

            // Gargantuar half-HP Imp / Blind-Box throw (with strict hp > 0 & spawnDepth inheritance against indirect loops)!
            if (zombies[zi].zombieID == .armoredGargantuar || zombies[zi].zombieID == .redEyeGargantuar) &&
               !zombies[zi].hasThrownImp && zombies[zi].hp > 0 && zombies[zi].hp < zombies[zi].maxHP * 0.5 &&
               zombies[zi].x > 3.5 && zombies[zi].spawnDepth < 3 {
                zombies[zi].hasThrownImp = true
                let thrownType: HybridZombieID = zombies[zi].zombieID == .redEyeGargantuar ? .blindBoxZombie : .hybridBrowncoat
                let thrownSpec = HybridCatalog.zombie(thrownType)
                var thrown = ZombieInstance(
                    id: allocID(), spec: thrownSpec, row: zombies[zi].row,
                    x: max(1.8, zombies[zi].x - 3.0), phase: rng.nextDouble() * 6.28
                )
                thrown.spawnDepth = zombies[zi].spawnDepth + 1
                spawnedExtras.append(thrown)
            }

            // Vehicle ice-trail laying
            if zombies[zi].zombieID == .peaZomboni || zombies[zi].zombieID == .zomboniGargantuar {
                let col = Int(zombies[zi].x)
                if col >= 0 && col < cells[zombies[zi].row].count && !stage.scene.isWaterRow(zombies[zi].row) {
                    cells[zombies[zi].row][col].iceTrailTimer = 18.0
                }
            }

            // Check plant collision in current cell
            let row = zombies[zi].row
            let checkCol = Int(zombies[zi].x - 0.15)
            var blockedByPlant = false

            let isIntactVehicle = spec.isVehicle && !zombies[zi].isBobsledTrooper && zombies[zi].zombieID != .hybridZombossMech
            let isCrusher = isIntactVehicle || zombies[zi].zombieID == .armoredGargantuar || zombies[zi].zombieID == .redEyeGargantuar

            if !zombies[zi].isFlying && checkCol >= 0 && checkCol < cells[row].count {
                let candidatePlant = isCrusher ? cells[row][checkCol].topAttackablePlant : cells[row][checkCol].chewableTargetPlant
                if let targetPlant = candidatePlant {
                    let pSpec = HybridCatalog.plant(targetPlant.plantID)

                    // Vaulting / Pogo / Balloon checks
                    if (zombies[zi].zombieID == .poleVaultingNutZombie || zombies[zi].zombieID == .armoredDolphinRider) && !zombies[zi].hasVaulted {
                        zombies[zi].hasVaulted = true
                        zombies[zi].speedCellsPerSec *= 0.58
                        if !pSpec.blocksVaultAndPogo {
                            zombies[zi].x -= 1.05
                        } else {
                            blockedByPlant = true
                        }
                    } else if zombies[zi].zombieID == .pogoShieldZombie && zombies[zi].isHopping {
                        if pSpec.blocksVaultAndPogo {
                            zombies[zi].isHopping = false
                            blockedByPlant = true
                        } else {
                            zombies[zi].x -= 0.95 * dt * 2.4
                        }
                    } else {
                        blockedByPlant = true
                        handleZombieBiteOrCrush(zombieIndex: zi, row: row, col: checkCol, targetPlant: targetPlant, dt: dt)
                        if zombies[zi].hp <= 0 {
                            deadIndices.append(zi)
                            continue
                        }
                    }
                }
            }

            // Catapult holds position while firing basketballs/ice-melons
            if zombies[zi].zombieID == .cryoCatapultZombie && zombies[zi].catapultAmmo > 0 && zombies[zi].x <= 7.6 {
                let anyPlantInRow = cells[row].contains { $0.topAttackablePlant != nil }
                if anyPlantInRow { blockedByPlant = true }
            }

            if !blockedByPlant {
                var mult = 1.0
                if zombies[zi].chillTimer > 0 && !spec.chillImmune { mult *= 0.5 }
                if zombies[zi].poisonTimer > 0 { mult *= 0.65 }
                if rowHasFlagAura[row] { mult *= 1.22 }
                let dir = zombies[zi].hasSurfaced ? 1.0 : -1.0
                zombies[zi].x += dir * zombies[zi].speedCellsPerSec * mult * dt

                if zombies[zi].hasSurfaced && zombies[zi].x >= 8.8 {
                    zombies[zi].hasSurfaced = false
                }
            }

            // Left house breach check
            if zombies[zi].x < -0.35 && !zombies[zi].isHypnotized {
                if let cleanerIdx = cleaners.firstIndex(where: { $0.row == row && !$0.consumed }) {
                    if !cleaners[cleanerIdx].triggered {
                        cleaners[cleanerIdx].triggered = true
                        pendingAudioCues.append(.lawnMower)
                    }
                } else {
                    outcome = .defeat
                    pendingAudioCues.append(.defeat)
                    showBanner("🧠 僵尸吃掉了你的脑子！", duration: 5.0)
                    return
                }
            }
        }

        // Process zombie deaths & deathrattles (supports both enemy & hypnotized deathrattles, suppressed cleanly when swept by Lawn Cleaner!)
        for zi in deadIndices.reversed() {
            let dead = zombies.remove(at: zi)
            if !dead.isHypnotized {
                totalZombiesKilled += 1

                let dropRoll = rng.nextDouble()
                if dead.zombieID == .hybridZombossMech {
                    for k in 0..<5 {
                        spawnCollectible(.blueDiamond, x: 5.5 + Double(k) * 0.4, y: 1.5, targetY: 2.8)
                    }
                    zombies.removeAll { !$0.isHypnotized }
                    pendingZombieSpawns.removeAll()
                    projectiles.removeAll { $0.isEnemy || $0.kind == .bossFireball || $0.kind == .bossIceball }
                    outcome = .victory
                    pendingAudioCues.append(.victory)
                    showBanner("🏆 大获全胜！成功击毁杂交僵王机甲！", duration: 5.0)
                    return
                } else if !dead.suppressDeathrattle {
                    if dropRoll < 0.04 {
                        spawnCollectible(.blueDiamond, x: max(0.5, min(8.5, dead.x)), y: Double(dead.row) + 0.1, targetY: Double(dead.row) + 0.6)
                    } else if dropRoll < 0.16 {
                        spawnCollectible(.goldCoin, x: max(0.5, min(8.5, dead.x)), y: Double(dead.row) + 0.1, targetY: Double(dead.row) + 0.6)
                    } else if dropRoll < 0.38 {
                        spawnCollectible(.silverCoin, x: max(0.5, min(8.5, dead.x)), y: Double(dead.row) + 0.1, targetY: Double(dead.row) + 0.6)
                    }
                }
            }

            // Deathrattles (skip if suppressed, swept off left/right edge, or beyond depth fuse)
            guard !dead.suppressDeathrattle && dead.x >= 0.0 && dead.x <= 9.2 && dead.spawnDepth < 3 else { continue }

            if dead.zombieID == .flameBackupDancer {
                if dead.isHypnotized {
                    for ozi in zombies.indices where !zombies[ozi].isHypnotized && zombies[ozi].row == dead.row && abs(zombies[ozi].x - dead.x) <= 1.0 {
                        applyDamageToZombie(index: ozi, amount: 180, bypassShield: true, isFire: true, isCold: false)
                    }
                } else {
                    let c = min(max(0, Int(dead.x)), cells[dead.row].count - 1)
                    damageCellTopPlant(row: dead.row, col: c, amount: 180, chillPlant: false)
                }
                effects.append(VisualEffectBurst(id: allocID(), style: .fireExplosion, x: dead.x, row: Double(dead.row), duration: 0.5))
            } else if dead.zombieID == .frostBobsledSquad && !dead.isBobsledTrooper {
                let trooperSpec = HybridCatalog.zombie(.frostBobsledSquad)
                for k in 0..<4 {
                    var trooper = ZombieInstance(
                        id: allocID(), spec: trooperSpec, row: dead.row,
                        x: min(8.8, max(0.3, dead.x + Double(k) * 0.22)),
                        phase: rng.nextDouble() * 6.28
                    )
                    trooper.isBobsledTrooper = true
                    trooper.isHypnotized = dead.isHypnotized
                    trooper.hp = 320
                    trooper.maxHP = 320
                    trooper.helmetHP = 180
                    trooper.maxHelmetHP = 180
                    trooper.speedCellsPerSec = 0.34
                    trooper.spawnProtectionTimer = 0.20
                    trooper.spawnDepth = dead.spawnDepth + 1
                    spawnedExtras.append(trooper)
                }
                effects.append(VisualEffectBurst(id: allocID(), style: .frostNova, x: dead.x, row: Double(dead.row), text: "🛷雪橇破碎·4名冰霜队员散开!"))
            } else if dead.zombieID == .zomboniGargantuar {
                let gSpec = HybridCatalog.zombie(.armoredGargantuar)
                var ejected = ZombieInstance(id: allocID(), spec: gSpec, row: dead.row, x: max(0.4, dead.x + 0.15), hpScale: 0.65)
                ejected.isHypnotized = dead.isHypnotized
                ejected.spawnProtectionTimer = 0.20
                ejected.spawnDepth = dead.spawnDepth + 1
                spawnedExtras.append(ejected)
                effects.append(VisualEffectBurst(id: allocID(), style: .frostNova, x: dead.x, row: Double(dead.row), text: "冰车破碎·巨人跳车!"))
            } else if dead.zombieID == .blindBoxZombie {
                let surprisePool: [HybridZombieID] = stage.scene.isWaterRow(dead.row)
                    ? [.duckyBucketDiver, .armoredDolphinRider]
                    : [.coneheadPeaZombie, .bucketScreenDoorZombie, .frostFootballZombie, .newspaperGatlingZombie, .peaZomboni, .armoredGargantuar]
                let picked = rng.choose(surprisePool) ?? .bucketScreenDoorZombie
                let sSpec = HybridCatalog.zombie(picked)
                var surprise = ZombieInstance(id: allocID(), spec: sSpec, row: dead.row, x: min(8.7, max(0.4, dead.x + 0.15)))
                surprise.isHypnotized = dead.isHypnotized
                surprise.spawnProtectionTimer = 0.20
                surprise.spawnDepth = dead.spawnDepth + 1
                spawnedExtras.append(surprise)
                effects.append(VisualEffectBurst(
                    id: allocID(), style: .giftBoxConfetti,
                    x: dead.x, row: Double(dead.row),
                    text: "🎲盲盒开出: \(sSpec.nameZh)!", duration: 1.4
                ))
                pendingAudioCues.append(.giftBoxOpen)
            }
        }

        // Materialize summons & deathrattles immediately (protected for 0.20s against same-frame AoE / 3x One-Hit-Kill chaining)
        zombies.append(contentsOf: spawnedExtras)
    }

    private func handleZombieBiteOrCrush(zombieIndex zi: Int, row: Int, col: Int, targetPlant: PlantInstance, dt: Double) {
        let zSpec = HybridCatalog.zombie(zombies[zi].zombieID)

        // Red-Eye Hypno-shroom instant transformation into Allied Red-Eye Gargantuar!
        if targetPlant.plantID == .redEyeShroom && zombies[zi].zombieID != .hybridZombossMech {
            cells[row][col].mainPlant = nil
            let redSpec = HybridCatalog.zombie(.redEyeGargantuar)
            var ally = ZombieInstance(id: allocID(), spec: redSpec, row: row, x: Double(col) + 0.5)
            ally.isHypnotized = true
            ally.isAlliedRedEye = true
            ally.hp = 3800
            ally.maxHP = 3800
            zombies[zi] = ally
            effects.append(VisualEffectBurst(id: allocID(), style: .hypnoDoomCloud, x: Double(col) + 0.5, row: Double(row), text: "👹变异己方红眼巨人!"))
            pendingAudioCues.append(.hypnoMindControl)
            return
        }

        // Torch-nut / Sun Pumpkin Cactus / Jalapeno Nut contact retaliation
        if targetPlant.plantID == .torchNut {
            applyDamageToZombie(index: zi, amount: 48.0 * dt, bypassShield: true, isFire: true, isCold: false)
        } else if targetPlant.plantID == .jalapenoNut {
            applyDamageToZombie(index: zi, amount: 38.0 * dt, bypassShield: true, isFire: true, isCold: false)
        } else if targetPlant.plantID == .sunPumpkinCactus {
            applyDamageToZombie(index: zi, amount: 30.0 * dt, bypassShield: true, isFire: false, isCold: false)
        } else if targetPlant.plantID == .frostTallNut {
            if !zSpec.chillImmune { zombies[zi].chillTimer = 4.0 }
        } else if targetPlant.plantID == .garlicChomper {
            divertZombieToAdjacentLane(index: zi)
        }

        // Gargantuar / intact Vehicle discrete smash vs Tall-Ice-nut 8-smash cap & Spikerock tire-puncture / 3-smash cap!
        let isIntactVehicle = zSpec.isVehicle && !zombies[zi].isBobsledTrooper && zombies[zi].zombieID != .hybridZombossMech
        let isCrusher = isIntactVehicle || zombies[zi].zombieID == .armoredGargantuar || zombies[zi].zombieID == .redEyeGargantuar
        if isCrusher {
            if targetPlant.plantID == .squashNut {
                triggerSquashSlam(row: row, col: col, damage: 1800)
                cells[row][col].mainPlant = nil
            } else if isIntactVehicle && (targetPlant.plantID == .spikerockStarfruit || targetPlant.plantID == .cryoSpikerock) && cells[row][col].outerPlant == nil {
                // Classic Spikerock tire-puncture: shatters intact Zomboni / Bobsled / Catapult immediately and consumes 1 discrete spike charge!
                zombies[zi].shieldHP = 0
                zombies[zi].helmetHP = 0
                zombies[zi].hp = -9999
                damageCellTopPlant(row: row, col: col, amount: 500, chillPlant: false, isCrushAttack: true)
                pendingAudioCues.append(.explosion)
            } else if zombies[zi].smashCooldown <= 0 {
                zombies[zi].smashCooldown = 1.0
                pendingAudioCues.append(.gargantuarThump)
                let topBefore = cells[row][col].mainPlant?.plantID
                damageCellTopPlant(row: row, col: col, amount: max(2200.0, zSpec.dpsBite), chillPlant: false, isCrushAttack: true)
                if isIntactVehicle && (topBefore == .frostTallNut || topBefore == .supremeVipNut) && cells[row][col].outerPlant == nil {
                    applyDamageToZombie(index: zi, amount: 1800, bypassShield: true, isFire: false, isCold: topBefore == .frostTallNut)
                }
            }
        } else {
            let chillBite = (zombies[zi].zombieID == .frostFootballZombie || zombies[zi].isBobsledTrooper)
            damageCellTopPlant(row: row, col: col, amount: zSpec.dpsBite * dt, chillPlant: chillBite, isCrushAttack: false)
        }
    }

    private func tickZombossMech(index zi: Int, dt: Double, spawnedExtras: inout [ZombieInstance]) {
        zombies[zi].bossPhaseTimer -= dt
        guard zombies[zi].bossPhaseTimer <= 0 else { return }
        zombies[zi].bossPhaseTimer = 4.6

        let nextRow = rng.nextInt(cells.count)
        zombies[zi].row = nextRow
        zombies[zi].bossTargetRow = nextRow

        let action = rng.nextInt(3)
        if action == 0 {
            // Summon 2 elite hybrid zombies
            let pool: [HybridZombieID] = [.blindBoxZombie, .peaZomboni, .frostFootballZombie, .bucketScreenDoorZombie, .armoredGargantuar]
            for _ in 0..<2 {
                let r = rng.nextInt(cells.count)
                let zt = rng.choose(pool) ?? .blindBoxZombie
                spawnedExtras.append(ZombieInstance(id: allocID(), spec: HybridCatalog.zombie(zt), row: r, x: 7.4))
            }
            showBanner("🤖 僵王机甲空投盲盒与冰车军团！", duration: 1.8)
        } else if action == 1 {
            // Breathe Boss Iceball (countered by Fire!)
            projectiles.append(ProjectileInstance(
                id: allocID(), kind: .bossIceball, row: nextRow,
                x: 7.3, vx: -1.65, damage: 320, isEnemy: true
            ))
            showBanner("❄️ 僵王吐出极寒冰球（火炬/辣椒可破）！", duration: 2.0)
        } else {
            // Breathe Boss Fireball (countered by Ice!)
            projectiles.append(ProjectileInstance(
                id: allocID(), kind: .bossFireball, row: nextRow,
                x: 7.3, vx: -1.65, damage: 320, isEnemy: true
            ))
            showBanner("🔥 僵王吐出烈焰火球（寒冰植物可破）！", duration: 2.0)
        }
    }

    // MARK: - Cleaners, Collectibles & Wave Director

    private func updateCleaners(dt: Double) {
        var sweptAny = false
        for i in cleaners.indices where cleaners[i].triggered && !cleaners[i].consumed {
            let prevX = cleaners[i].x
            cleaners[i].x += 6.8 * dt
            let r = cleaners[i].row
            let cx = cleaners[i].x
            for zi in zombies.indices where !zombies[zi].isHypnotized && zombies[zi].row == r && zombies[zi].x >= prevX - 0.75 && zombies[zi].x <= cx + 0.65 {
                if zombies[zi].zombieID == .hybridZombossMech {
                    applyDamageToZombie(index: zi, amount: 1500 * dt, bypassShield: true, isFire: false, isCold: false)
                } else {
                    zombies[zi].x = -1.0 // marks cleaner sweep (ignores spawnProtectionTimer & suppresses all deathrattles!)
                    zombies[zi].suppressDeathrattle = true
                    zombies[zi].hp = -9999
                    zombies[zi].helmetHP = 0
                    zombies[zi].shieldHP = 0
                    sweptAny = true
                }
            }
            if cleaners[i].x > 9.6 {
                cleaners[i].consumed = true
            }
        }
        if sweptAny {
            let before = zombies.count
            zombies.removeAll { !$0.isHypnotized && $0.zombieID != .hybridZombossMech && $0.x <= -0.99 && $0.hp <= -9000 }
            totalZombiesKilled += max(0, before - zombies.count)
        }
    }

    private func updateCollectiblesAndEffects(dt: Double) {
        for i in collectibles.indices {
            if collectibles[i].collected {
                collectibles[i].collectAnimProgress += dt * 4.5
                continue
            }
            if collectibles[i].y < collectibles[i].targetY {
                collectibles[i].y = min(collectibles[i].targetY, collectibles[i].y + 1.35 * dt)
            }
            if cheats.autoCollect {
                redeemCollectible(&collectibles[i])
                continue
            }
            collectibles[i].lifetime -= dt
        }
        collectibles.removeAll { ($0.collected && $0.collectAnimProgress >= 1.0) || (!$0.collected && $0.lifetime <= 0) }

        for i in effects.indices {
            effects[i].age += dt
        }
        effects.removeAll { $0.age >= $0.duration }
    }

    private func updateWaveDirector(dt: Double) {
        if stage.bossStage {
            let bossAlive = zombies.contains { $0.zombieID == .hybridZombossMech && $0.hp > 0 }
            if !bossAlive {
                zombies.removeAll { !$0.isHypnotized }
                pendingZombieSpawns.removeAll()
                projectiles.removeAll { $0.isEnemy || $0.kind == .bossFireball || $0.kind == .bossIceball }
                outcome = .victory
                pendingAudioCues.append(.victory)
                showBanner("🏆 大获全胜！成功击毁杂交僵王机甲！", duration: 5.0)
                return
            }
        }

        let activeHostiles = zombies.filter { !$0.isHypnotized && $0.hp > 0 }.count + pendingZombieSpawns.filter { !$0.isHypnotized }.count

        // Pool Endless: every 2 Flags (10 waves) once current wave hostiles are cleared, auto-collect all loot & enter SeedChooser while 100% preserving board!
        let reseedEveryWaves = max(2, stage.wavesPerFlag * 2)
        if stage.mode == .endless && currentWave > 0 && currentWave % reseedEveryWaves == 0 && activeHostiles == 0 && lastReseededWave != currentWave {
            _ = collectAllItemsOnBoard()
            isAwaitingEndlessReseed = true
            lastReseededWave = currentWave
            showBanner("🌊 无尽第 \(currentEndlessFlags) 旗突破！保留全场阵型重新选卡", duration: 4.0)
            return
        }

        if currentWave < totalWaves {
            waveTimer -= dt
            if activeHostiles == 0 && currentWave > 0 && waveTimer > 1.8 {
                waveTimer = 1.8
            }
            if waveTimer <= 0 {
                spawnNextWave()
            }
        } else if activeHostiles == 0 && !stage.bossStage {
            outcome = .victory
            pendingAudioCues.append(.victory)
            showBanner("🏆 关卡突破！获得丰厚杂交战利品！", duration: 5.0)
        }
    }

    private func spawnNextWave() {
        currentWave += 1
        let isFlagWave = (currentWave % stage.wavesPerFlag == 0)
        let isFinalWave = (stage.mode != .endless && currentWave == totalWaves)

        if stage.mode == .endless && isFlagWave {
            currentEndlessFlags += 1
        }

        if isFinalWave {
            pendingAudioCues.append(.finalWave)
            showBanner("🚩 最后一波！杂交军团总攻！", duration: 2.8)
        } else if isFlagWave {
            pendingAudioCues.append(.hugeWave)
            showBanner("🚩 一大波杂交僵尸正在接近！", duration: 2.6)
        }

        let hpScale: Double
        if stage.mode == .endless {
            hpScale = 1.0 + Double(currentEndlessFlags) * 0.14
        } else {
            hpScale = 1.0
        }

        var budget = 2 + currentWave * 2 + (isFlagWave ? 6 : 0) + (isFinalWave ? 8 : 0)
        if stage.mode == .challenge || stage.mode == .blindBox {
            budget += 4
        }

        if isFlagWave {
            let flagRow = pickValidRow(for: .flagFrenzyZombie)
            spawnZombie(.flagFrenzyZombie, row: flagRow, x: 8.95, hpScale: hpScale)
        }

        // Night Final Wave: graves erupt extra zombies!
        if isFinalWave && stage.scene == .night {
            for r in 0..<cells.count {
                for c in 0..<cells[r].count where cells[r][c].hasGrave {
                    let zt = rng.choose([HybridZombieID.coneheadPeaZombie, .bucketScreenDoorZombie, .blindBoxZombie]) ?? .coneheadPeaZombie
                    spawnZombie(zt, row: r, x: Double(c) + 0.5, hpScale: hpScale)
                }
            }
        }

        let pool = stage.zombiePool.filter { $0 != .hybridZombossMech && $0 != .flagFrenzyZombie }
        guard !pool.isEmpty else {
            waveTimer = 16.0
            return
        }

        var guardLoops = 0
        while budget > 0 && guardLoops < 28 {
            guardLoops += 1
            guard let candidate = rng.choose(pool) else { break }
            let spec = HybridCatalog.zombie(candidate)
            if currentWave <= 2 && spec.threatWeight >= 6 && stage.mode == .adventure && !stage.bossStage {
                continue
            }
            let row = pickValidRow(for: candidate)
            let spawnX = 8.95 + rng.nextDouble() * 0.85
            spawnZombie(candidate, row: row, x: spawnX, hpScale: hpScale)
            budget -= max(1, spec.threatWeight)
        }

        waveTimer = stage.mode == .endless ? 14.5 : 17.0
    }

    private func pickValidRow(for zombieID: HybridZombieID) -> Int {
        let spec = HybridCatalog.zombie(zombieID)
        let validRows = (0..<cells.count).filter { r in
            if spec.aquaticOnly {
                return stage.scene.isWaterRow(r)
            }
            if stage.scene.isWaterRow(r) {
                return zombieID == .balloonBomberZombie || zombieID == .duckyBucketDiver || zombieID == .armoredDolphinRider
            }
            return true
        }
        return rng.choose(validRows) ?? 0
    }

    @discardableResult
    public func spawnZombie(_ zombieID: HybridZombieID, row: Int, x: Double, hpScale: Double = 1.0) -> ZombieInstance {
        let spec = HybridCatalog.zombie(zombieID)
        let instance = ZombieInstance(id: allocID(), spec: spec, row: row, x: x, hpScale: hpScale, phase: rng.nextDouble() * 6.28)
        zombies.append(instance)
        return instance
    }

    public func spawnCollectible(_ kind: CollectibleKind, x: Double, y: Double, targetY: Double) {
        collectibles.append(CollectibleItem(id: allocID(), kind: kind, x: x, y: y, targetY: targetY))
    }
}
