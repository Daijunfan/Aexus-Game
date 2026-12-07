import Foundation

public struct DeterministicRNG: Sendable, Equatable {
    private var state: UInt64

    public init(seed: UInt64 = 0x5056_5A32_2026_1206) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func nextDouble() -> Double {
        Double(nextUInt64() >> 11) * (1.0 / 9007199254740992.0)
    }

    public mutating func nextInt(in range: ClosedRange<Int>) -> Int {
        let span = UInt64(max(1, range.upperBound - range.lowerBound + 1))
        return range.lowerBound + Int(nextUInt64() % span)
    }
}

public final class GameEngine: @unchecked Sendable {
    public var screen: AppScreen = .worldMap
    public var selectedEra: EraID = .ancientEgypt
    public var showingAlmanacLab: Bool = false
    public var inspectedPlant: PlantID = .peashooter
    public var isPaused: Bool = false

    public var profile: PlayerProfileState
    public var trainer: TrainerState {
        didSet {
            applyImmediateTrainerSync()
        }
    }

    public private(set) var stage: StageDefinition
    public var pendingLoadout: [PlantID] = []
    public var dialogueIndex: Int = 0

    // Battle runtime state
    public var elapsedBattleTime: Double = 0.0
    public var tickCount: UInt64 = 0
    public var sun: Int = 150
    public var plantFoodCount: Int = 1
    public var seedSlots: [SeedSlotRuntime] = []
    public var selectedSeedIndex: Int? = nil
    public var shovelArmed: Bool = false
    public var plantFoodArmed: Bool = false
    public var activePowerUp: PowerUpKind? = nil
    public var activePowerUpTimer: Double = 0.0
    public var draggedMinecartID: Int? = nil
    public var cursorLogicalPos: Vec2? = nil

    // Lawn objects & entities
    public var minecarts: [MinecartInstance] = []
    public var taijiTiles: [TaijiTileInstance] = []
    public var weaponStands: [WeaponStandInstance] = []
    public var powerTiles: [GridCoord: PowerTileGroup] = [:]
    public var graves: [GraveInstance] = []
    public var plants: [PlantInstance] = []
    public var zombies: [ZombieInstance] = []
    public var projectiles: [ProjectileInstance] = []
    public var drops: [CollectibleDrop] = []
    public var mowers: [LawnMowerInstance] = []
    public var hazards: [HazardZone] = []
    public var fxEvents: [VisualFXEvent] = []
    public var metrics = BattleMetrics()

    // Wave director
    public var currentWaveIndex: Int = -1
    public var waveTimer: Double = 4.0
    public var skySunTimer: Double = 5.5
    public var darkAgesNecromancyTimer: Double = 14.0
    public var bannerText: String? = nil
    public var bannerTimer: Double = 0.0

    private var nextEntityID: Int = 1
    public var rng: DeterministicRNG
    private var pendingAudioCues: [AudioCue] = []

    public init(
        profile: PlayerProfileState = PlayerProfileState(),
        trainer: TrainerState = TrainerState(),
        seed: UInt64 = 0x5056_5A32_2026_1206
    ) {
        self.profile = profile
        self.trainer = trainer
        self.stage = WorldCampaign.stage(era: .ancientEgypt, number: 1)
        self.rng = DeterministicRNG(seed: seed)
        self.pendingLoadout = profile.lastSelectedSeeds
        applyImmediateTrainerSync()
    }

    public func drainAudioCues() -> [AudioCue] {
        let out = pendingAudioCues
        pendingAudioCues.removeAll(keepingCapacity: true)
        return out
    }

    private func emit(_ cue: AudioCue) {
        if pendingAudioCues.count < 32 {
            pendingAudioCues.append(cue)
        }
    }

    private func allocID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    /// Snapshot-safe iteration over active zombies: immune to mid-loop Boss minion wipe or Chicken Wrangler spawning!
    private func forEachZombieSnapshot(_ body: (Int) -> Void) {
        let ids = zombies.map(\.id)
        for zid in ids {
            if let idx = zombies.firstIndex(where: { $0.id == zid }) {
                body(idx)
            }
        }
    }

    // MARK: - Live Zero-Restart Trainer Sync
    public func applyImmediateTrainerSync() {
        if trainer.infiniteSun {
            sun = max(sun, 9990)
        }
        if trainer.infiniteCoins {
            profile.coins = max(profile.coins, 999_990)
        }
        if trainer.infiniteGems {
            profile.gems = max(profile.gems, 99_990)
        }
        if trainer.infinitePlantFood {
            plantFoodCount = PvZ2Constants.maxPlantFoodSlots
        }
        if trainer.noSeedCooldown {
            for i in seedSlots.indices {
                seedSlots[i].cooldownRemaining = 0
            }
        }
        if trainer.unlockAllWorlds {
            profile.unlockedEras = Set(EraID.allCases)
            profile.unlockedPlants = Set(PlantID.allCases)
        }
        // Live update active plant tier, damage, passives, and HP ceiling when toggling Max Tier 5 ON or OFF mid-battle!
        for i in plants.indices {
            let effTier = profile.effectiveTier(for: plants[i].kind, trainer: trainer)
            if plants[i].tier != effTier {
                let spec = PlantCatalog.spec(for: plants[i].kind)
                let newMax = spec.scaledHP(tier: effTier)
                if plants[i].hp > 0 && plants[i].maxHP > 0 {
                    let hpRatio = plants[i].hp / plants[i].maxHP
                    plants[i].hp = newMax * hpRatio
                }
                plants[i].tier = effTier
                plants[i].maxHP = newMax
                if plants[i].kind == .puffShroom && effTier >= 5 {
                    plants[i].lifeRemaining = nil
                }
            }
        }
        if trainer.invinciblePlants {
            for i in plants.indices {
                plants[i].cursedByWizardID = nil
                plants[i].hp = plants[i].maxHP
            }
        }
    }

    // MARK: - Navigation & Stage Launch
    public func openWorldMap(era: EraID? = nil) {
        if let era { selectedEra = era }
        isPaused = false
        screen = .worldMap
        emit(.buttonClick)
    }

    public func prepareStage(_ targetStage: StageDefinition, autoStartBattle: Bool = false) {
        self.stage = targetStage
        self.selectedEra = targetStage.era
        self.showingAlmanacLab = false
        self.isPaused = false
        self.dialogueIndex = 0

        var picks: [PlantID] = []
        for p in targetStage.recommendedSeeds where profile.isPlantAvailable(p, trainer: trainer) {
            if !picks.contains(p) && picks.count < PvZ2Constants.maxSeedSlots {
                picks.append(p)
            }
        }
        for p in profile.lastSelectedSeeds where profile.isPlantAvailable(p, trainer: trainer) {
            if !picks.contains(p) && picks.count < PvZ2Constants.maxSeedSlots {
                picks.append(p)
            }
        }
        for p in PlantID.allCases where profile.isPlantAvailable(p, trainer: trainer) {
            if !picks.contains(p) && picks.count < PvZ2Constants.maxSeedSlots {
                picks.append(p)
            }
        }
        // Keep sun producers at slot 0 so players can immediately plant economy at t = 0
        picks.sort { a, b in
            let ra = PlantCatalog.spec(for: a).role == .sunProducer ? 0 : 1
            let rb = PlantCatalog.spec(for: b).role == .sunProducer ? 0 : 1
            return ra < rb
        }
        self.pendingLoadout = picks

        if autoStartBattle {
            startBattle()
        } else {
            self.screen = .seedSelection
        }
        emit(.buttonClick)
    }

    public func warpToStage(era: EraID, stageNumber: Int, startImmediately: Bool = true) {
        let target = WorldCampaign.stage(era: era, number: stageNumber)
        prepareStage(target, autoStartBattle: startImmediately)
    }

    public func toggleSeedInLoadout(_ plant: PlantID) {
        guard profile.isPlantAvailable(plant, trainer: trainer) else { return }
        if let idx = pendingLoadout.firstIndex(of: plant) {
            if pendingLoadout.count > 1 {
                pendingLoadout.remove(at: idx)
                emit(.buttonClick)
            }
        } else if pendingLoadout.count < PvZ2Constants.maxSeedSlots {
            pendingLoadout.append(plant)
            emit(.buttonClick)
        }
    }

    public func upgradePlantInLab(_ plant: PlantID) -> Bool {
        let current = profile.plantTiers[plant] ?? 1
        guard current < 5 else { return false }
        let shardNeed = PlantSpec.shardCostForNextTier(currentTier: current)
        let coinNeed = PlantSpec.coinCostForNextTier(currentTier: current)
        let haveShards = profile.plantShards[plant] ?? 0
        if trainer.infiniteCoins || (profile.coins >= coinNeed && haveShards >= shardNeed) {
            if !trainer.infiniteCoins {
                profile.coins -= coinNeed
                profile.plantShards[plant] = max(0, haveShards - shardNeed)
            }
            profile.plantTiers[plant] = current + 1
            profile.unlockedPlants.insert(plant)
            emit(.plantFoodGain)
            return true
        }
        // Single-player friendly gem shortcut (zero real-money!) if short on shards:
        let gemShortcut = (5 - current) == 0 ? 0 : current * 15
        if trainer.infiniteGems || profile.gems >= gemShortcut {
            if !trainer.infiniteGems {
                profile.gems -= gemShortcut
            }
            profile.plantTiers[plant] = current + 1
            profile.unlockedPlants.insert(plant)
            emit(.plantFoodGain)
            return true
        }
        return false
    }

    public func startBattle() {
        if pendingLoadout.isEmpty {
            pendingLoadout = [.sunflower, .peashooter, .wallNut, .potatoMine, .cabbagePult, .bloomerang]
        }
        profile.lastSelectedSeeds = pendingLoadout

        elapsedBattleTime = 0.0
        tickCount = 0
        sun = trainer.infiniteSun ? 9990 : stage.startingSun
        plantFoodCount = trainer.infinitePlantFood ? PvZ2Constants.maxPlantFoodSlots : (stage.isBossStage ? 2 : 1)
        selectedSeedIndex = nil
        shovelArmed = false
        plantFoodArmed = false
        activePowerUp = nil
        activePowerUpTimer = 0.0
        draggedMinecartID = nil
        isPaused = false

        seedSlots = pendingLoadout.map { plant in
            let spec = PlantCatalog.spec(for: plant)
            let tier = profile.effectiveTier(for: plant, trainer: trainer)
            let cd = spec.scaledCooldown(tier: tier, noCooldown: trainer.noSeedCooldown)
            let initialWait = (spec.role == .sunProducer || trainer.noSeedCooldown) ? 0.0 : min(2.5, cd * 0.25)
            return SeedSlotRuntime(plant: plant, cooldownRemaining: initialWait, cooldownTotal: max(0.2, cd))
        }

        minecarts = stage.minecartTracks.enumerated().map { idx, spec in
            MinecartInstance(id: idx + 1, spec: spec)
        }
        taijiTiles = stage.taijiTiles.map { TaijiTileInstance(coord: $0) }
        weaponStands = stage.weaponStands.map { WeaponStandInstance(id: allocID(), placement: $0) }
        powerTiles = Dictionary(uniqueKeysWithValues: stage.powerTiles.map { ($0.coord, $0.group) })
        graves = stage.initialGraves.map { GraveInstance(id: allocID(), coord: $0.coord, kind: $0.kind) }
        plants.removeAll()
        zombies.removeAll()
        projectiles.removeAll()
        drops.removeAll()
        hazards.removeAll()
        fxEvents.removeAll()
        metrics = BattleMetrics()
        mowers = (0..<PvZ2Constants.gridRows).map { LawnMowerInstance(row: $0) }

        currentWaveIndex = -1
        waveTimer = 3.2
        skySunTimer = 4.2
        darkAgesNecromancyTimer = 13.0
        bannerText = "\(stage.era.chineseTitle) · \(stage.title)"
        bannerTimer = 3.0

        if let bossKind = stage.bossID {
            spawnBoss(bossKind)
        }

        screen = .battle
        applyImmediateTrainerSync()
    }

    // MARK: - Terrain Queries
    public func isPirateWaterTile(col: Int, row: Int) -> Bool {
        guard stage.era == .pirateSeas else { return false }
        return col >= 5 && !stage.plankRows.contains(row)
    }

    public func isRailTile(col: Int, row: Int) -> MinecartInstance? {
        minecarts.first { $0.col == col && row >= $0.rowStart && row <= $0.rowEnd }
    }

    public func minecartOccupying(col: Int, row: Int) -> MinecartInstance? {
        minecarts.first { $0.col == col && $0.snappedRow == row }
    }

    public func plantAt(col: Int, row: Int) -> PlantInstance? {
        plants.first { $0.col == col && $0.row == row }
    }

    public func graveAt(col: Int, row: Int) -> GraveInstance? {
        graves.first { $0.coord.col == col && $0.coord.row == row }
    }

    public func weaponStandAt(col: Int, row: Int) -> WeaponStandInstance? {
        weaponStands.first { $0.coord.col == col && $0.coord.row == row }
    }

    // MARK: - Player Actions in Battle
    @discardableResult
    public func plantSeed(slotIndex: Int, col: Int, row: Int) -> Bool {
        guard screen == .battle, slotIndex >= 0, slotIndex < seedSlots.count else { return false }
        let coord = GridCoord(col: col, row: row)
        guard coord.isValid else { return false }
        let slot = seedSlots[slotIndex]
        guard trainer.noSeedCooldown || slot.isReady else { return false }

        let kind = slot.plant
        let spec = PlantCatalog.spec(for: kind)
        let effectiveCost = (kind == .puffShroom || kind == .icebergLettuce || kind == .graveBuster) ? 0 : spec.sunCost
        guard trainer.infiniteSun || sun >= effectiveCost else { return false }

        if isPirateWaterTile(col: col, row: row) {
            return false
        }
        if stage.bossID != nil && col >= 7 {
            return false
        }

        let effTier = profile.effectiveTier(for: kind, trainer: trainer)

        // Special 1: Grave Buster must target a Grave!
        if kind == .graveBuster {
            guard graveAt(col: col, row: row) != nil, plantAt(col: col, row: row) == nil else { return false }
        } else if kind == .tileTurnip {
            // Special 2: Tile Turnip can be planted on an empty OR occupied non-rail non-grave tile to create a green α Power Tile!
            if isRailTile(col: col, row: row) != nil || graveAt(col: col, row: row) != nil {
                return false
            }
            if powerTiles[coord] == .alphaGreen {
                return false
            }
            if !trainer.infiniteSun { sun -= effectiveCost }
            if !trainer.noSeedCooldown {
                seedSlots[slotIndex].cooldownRemaining = spec.scaledCooldown(tier: effTier, noCooldown: false)
            }
            powerTiles[coord] = .alphaGreen
            if effTier >= 5 {
                // Tier 5 bonus: light up a second neighboring tile!
                let neighbors = [
                    GridCoord(col: col, row: row - 1),
                    GridCoord(col: col, row: row + 1),
                    GridCoord(col: col + 1, row: row)
                ]
                for nb in neighbors where nb.isValid && powerTiles[nb] == nil && isRailTile(col: nb.col, row: nb.row) == nil {
                    powerTiles[nb] = .alphaGreen
                    break
                }
            }
            addFX(.explosionCircle, pos: coord.center, endPos: coord.center, row: row, label: "能量瓷砖激活!", color: 0x32FF7E, duration: 0.65)
            emit(.plantPlaced)
            selectedSeedIndex = nil
            return true
        } else if kind == .powerLily {
            // Special 3: Power Lily instantly blooms into Plant Foodorb(s)!
            if !trainer.infiniteSun { sun -= effectiveCost }
            if !trainer.noSeedCooldown {
                seedSlots[slotIndex].cooldownRemaining = spec.scaledCooldown(tier: effTier, noCooldown: false)
            }
            spawnDrop(kind: .plantFood, value: 1, pos: coord.center, targetY: coord.center.y + 8)
            if effTier >= 5 && rng.nextDouble() < 0.55 {
                spawnDrop(kind: .plantFood, value: 1, pos: Vec2(coord.center.x + 22, coord.center.y), targetY: coord.center.y + 12)
                sun += 50
            }
            addFX(.healAura, pos: coord.center, endPos: coord.center, row: row, label: "+能量豆!", color: 0x39FF14, duration: 0.8)
            emit(.plantFoodGain)
            selectedSeedIndex = nil
            return true
        } else {
            // Standard plant placement check
            if graveAt(col: col, row: row) != nil || weaponStandAt(col: col, row: row) != nil {
                return false
            }
            if let railTrack = isRailTile(col: col, row: row) {
                // On a rail column, you can ONLY plant inside the Minecart's current cell!
                guard railTrack.snappedRow == row else { return false }
            }
            if plantAt(col: col, row: row) != nil {
                return false
            }
        }

        if !trainer.infiniteSun {
            sun -= effectiveCost
        }
        if !trainer.noSeedCooldown {
            let cd = spec.scaledCooldown(tier: effTier, noCooldown: false)
            seedSlots[slotIndex].cooldownRemaining = cd
            seedSlots[slotIndex].cooldownTotal = max(0.2, cd)
        }

        let ridingCart = minecartOccupying(col: col, row: row)
        let center = ridingCart?.worldCenter ?? coord.center
        let hp = spec.scaledHP(tier: effTier)
        let isPotato = (kind == .potatoMine)
        let plant = PlantInstance(
            id: allocID(),
            kind: kind,
            tier: effTier,
            col: col,
            row: row,
            pos: center,
            hp: hp,
            maxHP: hp,
            armorHP: 0,
            attackTimer: spec.role == .sunProducer ? 3.5 : min(0.65, spec.attackInterval * 0.4),
            armingTimer: isPotato ? (effTier >= 5 ? 0.0 : 8.5) : 0.0,
            isArmed: !isPotato || effTier >= 5,
            hasPlantFoodBlueFlame: false,
            lifeRemaining: (kind == .puffShroom && effTier < 5) ? 55.0 : nil,
            minecartID: ridingCart?.id
        )
        plants.append(plant)
        selectedSeedIndex = nil
        shovelArmed = false
        emit(.plantPlaced)

        // PvZ 2 Tier 4 & Tier 5 signature passive: chance to auto-burst Plant Food on placement!
        let burstChance = spec.autoPlantFoodChanceOnPlant(tier: effTier)
        if burstChance > 0 && spec.role != .instantExplosive && kind != .graveBuster {
            if rng.nextDouble() < burstChance {
                executePlantUltimate(plantID: plant.id, allowPowerTileCascade: false, isFreeTierProc: true)
            }
        }
        return true
    }

    @discardableResult
    public func digPlantAt(col: Int, row: Int) -> Bool {
        guard let idx = plants.firstIndex(where: { $0.col == col && $0.row == row }),
              !plants[idx].isSheep else {
            return false
        }
        let removed = plants.remove(at: idx)
        let refund = Int(Double(PlantCatalog.spec(for: removed.kind).sunCost) * 0.5)
        if refund > 0 && !trainer.infiniteSun {
            sun += refund
        }
        shovelArmed = false
        emit(.digPlant)
        return true
    }

    // MARK: - Plant Food (能量豆) + Power Tile Synchronization!
    @discardableResult
    public func feedPlantFoodAt(col: Int, row: Int) -> Bool {
        guard screen == .battle else { return false }
        guard trainer.infinitePlantFood || plantFoodCount > 0 else { return false }
        guard let target = plantAt(col: col, row: row), !target.isSheep, target.plantFoodTimer <= 0.05 else { return false }

        if !trainer.infinitePlantFood {
            plantFoodCount -= 1
        }
        plantFoodArmed = false
        metrics.plantFoodUsed += 1
        executePlantUltimate(plantID: target.id, allowPowerTileCascade: true, isFreeTierProc: false)
        return true
    }

    public func buyPlantFoodWithCoins() -> Bool {
        let price = 1000
        guard plantFoodCount < PvZ2Constants.maxPlantFoodSlots else { return false }
        guard trainer.infiniteCoins || profile.coins >= price else { return false }
        if !trainer.infiniteCoins {
            profile.coins -= price
        }
        plantFoodCount += 1
        emit(.plantFoodGain)
        return true
    }

    public func executePlantUltimate(plantID: Int, allowPowerTileCascade: Bool, isFreeTierProc: Bool) {
        guard let idx = plants.firstIndex(where: { $0.id == plantID }) else { return }
        plants[idx].hp = plants[idx].maxHP
        plants[idx].isArmed = true
        plants[idx].sleepTimer = 0
        plants[idx].plantFoodTimer = 1.9

        let p = plants[idx]
        let spec = PlantCatalog.spec(for: p.kind)
        let dmgScale = 1.0 + Double(p.tier - 1) * 0.25
        emit(.plantFoodBurst)
        addFX(.floatingBanner, pos: Vec2(p.pos.x, p.pos.y - 40), endPos: Vec2(p.pos.x, p.pos.y - 68), row: p.row, label: isFreeTierProc ? "\(p.tier)阶天降大招!" : "能量豆爆发!", color: 0x39FF14, duration: 1.0)

        // Interrupt Boss telegraph if this row hits the Boss!
        interruptBossIfHit(inRows: [p.row])

        switch p.kind {
        case .sunflower:
            for k in 0..<3 {
                spawnDrop(kind: p.tier >= 5 ? .goldSun : .sun, value: p.tier >= 5 ? 75 : 50, pos: Vec2(p.pos.x + Double(k - 1) * 20, p.pos.y - 16), targetY: p.pos.y + 18)
            }
            if p.tier >= 5 {
                spawnDrop(kind: .goldCoin, value: 100, pos: p.pos, targetY: p.pos.y + 24)
            }
        case .twinSunflower:
            for k in 0..<5 {
                spawnDrop(kind: .goldSun, value: 50, pos: Vec2(p.pos.x + Double(k - 2) * 18, p.pos.y - 18), targetY: p.pos.y + 20)
            }
        case .peashooter, .snowPea, .splitPea:
            plants[idx].plantFoodBurstShotsLeft = 50
            plants[idx].plantFoodShotAccum = 0
            if p.kind == .snowPea {
                for zIdx in zombies.indices where zombies[zIdx].row == p.row {
                    applyChillAndExtinguish(&zombies[zIdx], duration: 8.0, freeze: false)
                }
            }
        case .repeater:
            plants[idx].plantFoodBurstShotsLeft = 70
            plants[idx].plantFoodShotAccum = 0
        case .threepeater:
            plants[idx].plantFoodBurstShotsLeft = 36
            plants[idx].plantFoodShotAccum = 0
        case .wallNut:
            plants[idx].armorHP = max(plants[idx].armorHP, 8000.0 * dmgScale)
        case .tallNut:
            plants[idx].armorHP = max(plants[idx].armorHP, 12000.0 * dmgScale)
        case .infiNut:
            plants[idx].hp = plants[idx].maxHP
            plants[idx].holoProjectorColumnShieldHP = 10000.0 * dmgScale
        case .resistantRadish:
            plants[idx].armorHP = max(plants[idx].armorHP, 6500.0 * dmgScale)
        case .potatoMine:
            plants[idx].armingTimer = 0
            plants[idx].isArmed = true
            spawnBonusClonePlants(kind: .potatoMine, tier: p.tier, count: 2, armed: true)
        case .chiliBean:
            spawnBonusClonePlants(kind: .chiliBean, tier: p.tier, count: 3, armed: true)
        case .cabbagePult, .kernelPult, .melonPult, .winterMelon:
            let style: ProjectileStyle
            let baseDmg: Double
            switch p.kind {
            case .cabbagePult: style = .cabbage; baseDmg = 180 * dmgScale
            case .kernelPult: style = .butter; baseDmg = 130 * dmgScale
            case .melonPult: style = .melon; baseDmg = 260 * dmgScale
            default: style = .winterMelon; baseDmg = 280 * dmgScale
            }
            for z in zombies {
                var lob = ProjectileInstance(
                    id: allocID(), style: style, row: z.row, pos: Vec2(p.pos.x, p.pos.y - 24),
                    vx: max(180, (z.pos.x - p.pos.x) / 0.55), vy: 0, arcHeight: 130, arcProgress: 0,
                    targetX: z.pos.x, damage: baseDmg, splashRadius: (style == .melon || style == .winterMelon) ? 105 : 42,
                    chills: style == .winterMelon, freezes: false, stuns: style == .butter,
                    piercesRemaining: 1, isReflectable: true
                )
                lob.originX = p.pos.x
                projectiles.append(lob)
            }
            for g in graves {
                let targetX = g.coord.center.x
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: style, row: g.coord.row, pos: Vec2(p.pos.x, p.pos.y - 24),
                    vx: max(180, (targetX - p.pos.x) / 0.55), vy: 0, arcHeight: 110, arcProgress: 0,
                    targetX: targetX, damage: baseDmg, splashRadius: 50, isReflectable: false
                ))
            }
            interruptBossIfHit(inRows: [0, 1, 2, 3, 4])
        case .bloomerang:
            // 4-way cross storm of boomerangs!
            for wave in 0..<10 {
                let offset = Double(wave) * 28.0
                // Right & Left along row
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: .boomerang, row: p.row, pos: Vec2(p.pos.x + offset * 0.4, p.pos.y),
                    vx: 460, vy: 0, damage: 65 * dmgScale, piercesRemaining: 12, originX: p.pos.x, isReflectable: false
                ))
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: .boomerang, row: p.row, pos: Vec2(p.pos.x - offset * 0.4, p.pos.y),
                    vx: -460, vy: 0, damage: 65 * dmgScale, piercesRemaining: 12, originX: p.pos.x, isReflectable: false
                ))
            }
            // Also sweep vertical column zombies!
            forEachZombieSnapshot { zIdx in
                if abs(zombies[zIdx].pos.x - p.pos.x) < 95 {
                    damageZombie(at: zIdx, amount: 480 * dmgScale, bypassShield: true)
                }
            }
        case .icebergLettuce:
            emit(.freezeChill)
            addFX(.frostNovaScreen, pos: Vec2(720, 440), endPos: Vec2(720, 440), row: p.row, label: "全屏极寒冰封!", color: 0x64E9FF, duration: 1.1)
            for zIdx in zombies.indices {
                applyChillAndExtinguish(&zombies[zIdx], duration: 12.0, freeze: true)
            }
        case .graveBuster:
            for g in graves where abs(g.coord.col - p.col) <= 1 && abs(g.coord.row - p.row) <= 1 {
                destroyGrave(id: g.id)
            }
        case .bonkChoy:
            addFX(.explosionCircle, pos: p.pos, endPos: p.pos, row: p.row, label: "百裂升龙拳!", color: 0x7CFC00, duration: 0.85)
            dealAreaDamage(center: p.pos, radius: 185, amount: 1500 * dmgScale, chill: false, bypassShield: true)
        case .snapdragon:
            emit(.flameBreath)
            let flameCenter = Vec2(p.pos.x + PvZ2Constants.cellWidth * 1.5, p.pos.y)
            addFX(.flame3x3, pos: flameCenter, endPos: flameCenter, row: p.row, label: "3×3 炼狱龙炎!", color: 0xFF5E1A, duration: 1.0)
            forEachZombieSnapshot { zIdx in
                if abs(zombies[zIdx].row - p.row) <= 1 && zombies[zIdx].pos.x >= p.pos.x - 30 && zombies[zIdx].pos.x <= p.pos.x + PvZ2Constants.cellWidth * 3.4 {
                    if zombies[zIdx].kind != .darkImp {
                        damageZombie(at: zIdx, amount: 1800 * dmgScale, bypassShield: true)
                    }
                }
            }
            destroyWeaponStandsInArea(center: flameCenter, radius: 220)
            interruptBossIfHit(inRows: [max(0, p.row - 1), p.row, min(4, p.row + 1)])
        case .spikeweed, .spikerock:
            let pullX = p.pos.x + 28
            let shred = (p.kind == .spikerock ? 980.0 : 620.0) * dmgScale
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].row == p.row && !zombies[zIdx].kind.isBoss && !ZombieCatalog.spec(for: zombies[zIdx].kind).isFlying {
                    zombies[zIdx].pos.x = min(zombies[zIdx].pos.x, pullX + Double(zIdx % 3) * 12)
                    damageZombie(at: zIdx, amount: shred, bypassShield: true)
                }
            }
        case .springBean:
            emit(.powerToss)
            forEachZombieSnapshot { zIdx in
                if !zombies[zIdx].kind.isBoss {
                    zombies[zIdx].pos.x = min(PvZ2Constants.logicalWidth - 18.0, zombies[zIdx].pos.x + 185.0)
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 1.0)
                    checkPirateSeaDrown(zombieIndex: zIdx)
                }
            }
        case .coconutCannon:
            emit(.heavyCannon)
            plants[idx].armingTimer = 0
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .coconutBall, row: p.row, pos: Vec2(p.pos.x + 36, p.pos.y),
                vx: 440, vy: 0, damage: 1850 * dmgScale, splashRadius: 155, piercesRemaining: 10, isReflectable: true
            ))
        case .cherryBomb, .jalapeno, .lavaGuava:
            triggerInstantPlantDetonation(plant: p, boosted: true)
        case .torchwood:
            plants[idx].hasPlantFoodBlueFlame = true
            plants[idx].hp = plants[idx].maxHP
        case .lightningReed:
            emit(.lightningArc)
            hazards.append(HazardZone(
                id: allocID(), kind: .lightningStormCloud, coord: GridCoord(col: p.col, row: p.row),
                pos: Vec2(p.pos.x + 220, p.pos.y - 30), remaining: 6.5, dpsOrDamage: 460 * dmgScale
            ))
        case .fireGourd:
            emit(.flameBreath)
            plants[idx].armingTimer = 0
            fireGourdFlameRow(from: p, fullRow: true, damage: 1650 * dmgScale)
        case .heavenlyPeach:
            addFX(.healAura, pos: p.pos, endPos: p.pos, row: p.row, label: "瑶池圣光满血!", color: 0xFFD166, duration: 1.0)
            for j in plants.indices where abs(plants[j].col - p.col) <= 2 && abs(plants[j].row - p.row) <= 2 {
                plants[j].hp = plants[j].maxHP
                plants[j].armorHP = max(plants[j].armorHP, 600)
                plants[j].cursedByWizardID = nil
            }
        case .bambooShoot:
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].row == p.row {
                    if !zombies[zIdx].kind.isBoss { zombies[zIdx].pos.x = min(PvZ2Constants.logicalWidth - 18.0, zombies[zIdx].pos.x + 120) }
                    damageZombie(at: zIdx, amount: 960 * dmgScale, bypassShield: true)
                }
            }
        case .laserBean:
            emit(.laserBeam)
            addFX(.hyperLaserRow, pos: Vec2(p.pos.x + 20, p.pos.y), endPos: Vec2(PvZ2Constants.logicalWidth, p.pos.y), row: p.row, label: "超导死光贯穿!", color: 0x00F5FF, duration: 0.9)
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].row == p.row || (zombies[zIdx].kind.isBoss && zombies[zIdx].bossSecondaryRow == p.row) {
                    damageZombie(at: zIdx, amount: 2600 * dmgScale, bypassShield: true)
                }
            }
            for g in graves where g.coord.row == p.row && g.coord.col > p.col {
                destroyGrave(id: g.id)
            }
            for w in weaponStands where w.coord.row == p.row && w.coord.col > p.col {
                destroyWeaponStand(id: w.id)
            }
        case .citron:
            emit(.heavyCannon)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .megaCitronOrb, row: p.row, pos: Vec2(p.pos.x + 32, p.pos.y),
                vx: 430, vy: 0, damage: 2400 * dmgScale, splashRadius: 90, piercesRemaining: 16, isReflectable: false
            ))
        case .emPeach:
            emit(.lightningArc)
            forEachZombieSnapshot { zIdx in
                if ZombieCatalog.spec(for: zombies[zIdx].kind).isMechanical {
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 9.0)
                    zombies[zIdx].shieldFieldHP = 0
                    damageZombie(at: zIdx, amount: 420 * dmgScale, bypassShield: true)
                }
            }
        case .powerLily:
            spawnDrop(kind: .plantFood, value: 1, pos: p.pos, targetY: p.pos.y + 12)
        case .tileTurnip:
            powerTiles[GridCoord(col: p.col, row: p.row)] = .alphaGreen
        case .magnifyingGrass:
            emit(.laserBeam)
            let boostFactor = max(1, plants.filter { $0.kind == .sunflower || $0.kind == .twinSunflower }.count)
            let beamDmg = (900.0 + Double(boostFactor) * 260.0) * dmgScale
            addFX(.hyperLaserRow, pos: p.pos, endPos: Vec2(PvZ2Constants.logicalWidth, p.pos.y), row: p.row, label: "七彩棱镜聚变!", color: 0xFF66CC, duration: 0.95)
            forEachZombieSnapshot { zIdx in
                if abs(zombies[zIdx].row - p.row) <= 1 {
                    damageZombie(at: zIdx, amount: beamDmg, bypassShield: true)
                }
            }
        case .sunBean:
            plants[idx].armorHP = 500
            if let zIdx = zombies.indices.first(where: { zombies[$0].row == p.row && abs(zombies[$0].pos.x - p.pos.x) < 110 && !zombies[$0].kind.isBoss }) {
                for k in 0..<6 {
                    spawnDrop(kind: .goldSun, value: 50, pos: Vec2(zombies[zIdx].pos.x + Double(k - 2) * 14, zombies[zIdx].pos.y), targetY: zombies[zIdx].pos.y + 16)
                }
                damageZombie(at: zIdx, amount: 99999, bypassShield: true)
            }
        case .puffShroom:
            for j in plants.indices where plants[j].kind == .puffShroom && !plants[j].isSheep {
                plants[j].lifeRemaining = plants[j].tier >= 5 ? nil : 55.0
                plants[j].plantFoodBurstShotsLeft = 28
                plants[j].plantFoodShotAccum = 0
            }
        }

        // Far Future Linked Power Tile Cascade!
        if allowPowerTileCascade {
            let originCoord = GridCoord(col: p.col, row: p.row)
            if let tileGroup = powerTiles[originCoord] {
                let linkedPlantIDs = plants.compactMap { other -> Int? in
                    guard other.id != plantID,
                          !other.isSheep,
                          !other.isHologramDown,
                          other.plantFoodTimer <= 0.05,
                          PlantCatalog.spec(for: other.kind).role != .instantExplosive else { return nil }
                    let c = GridCoord(col: other.col, row: other.row)
                    return powerTiles[c] == tileGroup ? other.id : nil
                }
                if !linkedPlantIDs.isEmpty {
                    metrics.powerTileCascadesTriggered += 1
                    emit(.powerTileCascade)
                    let colorHex: UInt32
                    switch tileGroup {
                    case .alphaGreen: colorHex = 0x39FF14
                    case .betaRed: colorHex = 0xFF3860
                    case .gammaCyan: colorHex = 0x00F5FF
                    case .deltaGold: colorHex = 0xFFD60A
                    }
                    for linkedID in linkedPlantIDs {
                        if let linkedPlant = plants.first(where: { $0.id == linkedID }) {
                            addFX(.powerTileLink, pos: p.pos, endPos: linkedPlant.pos, row: linkedPlant.row, label: "同色瓷砖共鸣!", color: colorHex, duration: 0.9)
                        }
                        executePlantUltimate(plantID: linkedID, allowPowerTileCascade: false, isFreeTierProc: false)
                    }
                }
            }
        }
        let _ = spec
    }

    private func spawnBonusClonePlants(kind: PlantID, tier: Int, count: Int, armed: Bool) {
        var candidates: [GridCoord] = []
        for c in 2..<7 {
            for r in 0..<5 {
                let coord = GridCoord(col: c, row: r)
                if !isPirateWaterTile(col: c, row: r) &&
                    isRailTile(col: c, row: r) == nil &&
                    plantAt(col: c, row: r) == nil &&
                    graveAt(col: c, row: r) == nil &&
                    weaponStandAt(col: c, row: r) == nil {
                    candidates.append(coord)
                }
            }
        }
        for _ in 0..<count {
            guard !candidates.isEmpty else { break }
            let pickIdx = rng.nextInt(in: 0...(candidates.count - 1))
            let coord = candidates.remove(at: pickIdx)
            let hp = PlantCatalog.spec(for: kind).scaledHP(tier: tier)
            plants.append(PlantInstance(
                id: allocID(), kind: kind, tier: tier, col: coord.col, row: coord.row,
                pos: coord.center, hp: hp, maxHP: hp, attackTimer: 0.2, armingTimer: 0, isArmed: armed
            ))
        }
    }

    // MARK: - Manual Tap Plants (Coconut Cannon, Magnifying Grass, Fire Gourd)
    @discardableResult
    public func tapPlantAt(col: Int, row: Int) -> Bool {
        guard screen == .battle else { return false }
        guard let idx = plants.firstIndex(where: { $0.col == col && $0.row == row && !$0.isSheep }) else {
            return false
        }
        let p = plants[idx]
        let spec = PlantCatalog.spec(for: p.kind)
        let dmg = spec.scaledDamage(tier: p.tier)

        switch p.kind {
        case .coconutCannon:
            guard p.armingTimer <= 0.01 else { return false }
            plants[idx].armingTimer = p.tier >= 5 ? 4.2 : 8.5
            emit(.heavyCannon)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .coconutBall, row: p.row, pos: Vec2(p.pos.x + 34, p.pos.y),
                vx: 460, vy: 0, damage: dmg, splashRadius: 135, piercesRemaining: 1, isReflectable: true
            ))
            return true
        case .magnifyingGrass:
            let sunShotCost = p.tier >= 5 ? 25 : 50
            guard trainer.infiniteSun || sun >= sunShotCost else { return false }
            if !trainer.infiniteSun { sun -= sunShotCost }
            emit(.laserBeam)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .rainbowPrism, row: p.row, pos: Vec2(p.pos.x + 24, p.pos.y),
                vx: 780, vy: 0, damage: dmg, piercesRemaining: p.tier >= 5 ? 3 : 1, isReflectable: false
            ))
            return true
        case .fireGourd:
            guard p.armingTimer <= 0.01 else { return false }
            plants[idx].armingTimer = p.tier >= 5 ? 3.8 : 7.2
            emit(.flameBreath)
            fireGourdFlameRow(from: p, fullRow: false, damage: dmg)
            return true
        default:
            return false
        }
    }

    private func fireGourdFlameRow(from p: PlantInstance, fullRow: Bool, damage: Double) {
        let reachCols = fullRow ? 9.0 : (p.tier >= 5 ? 5.2 : 3.8)
        let maxX = fullRow ? PvZ2Constants.logicalWidth : (p.pos.x + PvZ2Constants.cellWidth * reachCols)
        addFX(.fireGourdRow, pos: Vec2(p.pos.x + 28, p.pos.y), endPos: Vec2(maxX, p.pos.y), row: p.row, label: "三昧真火!", color: 0xFF6B00, duration: 0.75)
        forEachZombieSnapshot { zIdx in
            if zombies[zIdx].row == p.row && zombies[zIdx].pos.x >= p.pos.x - 10 && zombies[zIdx].pos.x <= maxX && zombies[zIdx].kind != .darkImp {
                damageZombie(at: zIdx, amount: damage, bypassShield: true)
            }
        }
        for w in weaponStands where w.coord.row == p.row && w.coord.center.x >= p.pos.x && w.coord.center.x <= maxX {
            destroyWeaponStand(id: w.id)
        }
    }

    // MARK: - Tactical Power-Ups (闪电手指 / 强力击退 / 冰霜冻结 / 战术黄瓜)
    @discardableResult
    public func activateTacticalPowerUp(_ power: PowerUpKind) -> Bool {
        guard screen == .battle else { return false }
        let cost = trainer.noSeedCooldown ? 0 : power.coinCost
        guard trainer.infiniteCoins || profile.coins >= cost else { return false }
        if !trainer.infiniteCoins {
            profile.coins -= cost
        }
        metrics.tacticalPowerUpsUsed += 1

        if power == .tacticalCuke {
            emit(.tacticalCuke)
            addFX(.tacticalCukeMushroom, pos: Vec2(760, 430), endPos: Vec2(760, 430), row: 2, label: "战术黄瓜全屏清场!!", color: 0x39FF14, duration: 1.55)
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].kind.isBoss {
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 3.0)
                    damageZombie(at: zIdx, amount: 4800, bypassShield: true)
                } else {
                    damageZombie(at: zIdx, amount: 999_999, bypassShield: true)
                }
            }
            activePowerUp = nil
            activePowerUpTimer = 0
            return true
        }

        activePowerUp = power
        activePowerUpTimer = power.activeDuration
        selectedSeedIndex = nil
        shovelArmed = false
        plantFoodArmed = false
        switch power {
        case .powerToss: emit(.powerToss)
        case .powerZap: emit(.powerZap)
        case .powerSnow: emit(.powerSnow)
        case .tacticalCuke: break
        }
        return true
    }

    public func applyActivePowerUp(at point: Vec2) {
        guard screen == .battle, let power = activePowerUp, activePowerUpTimer > 0 else { return }
        switch power {
        case .powerToss:
            forEachZombieSnapshot { zIdx in
                guard zombies[zIdx].pos.distance(to: point) <= 120 else { return }
                let zid = zombies[zIdx].id
                if zombies[zIdx].kind.isBoss {
                    damageZombie(at: zIdx, amount: 120, bypassShield: true)
                } else {
                    zombies[zIdx].pos.x += 230
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 0.9)
                    damageZombie(at: zIdx, amount: 180, bypassShield: true)
                    if let curIdx = zombies.firstIndex(where: { $0.id == zid }) {
                        checkPirateSeaDrown(zombieIndex: curIdx)
                        if let stillIdx = zombies.firstIndex(where: { $0.id == zid }), zombies[stillIdx].pos.x > PvZ2Constants.logicalWidth + 30 {
                            damageZombie(at: stillIdx, amount: 999_999, bypassShield: true)
                        }
                    }
                }
            }
        case .powerZap:
            addFX(.lightningChain, pos: Vec2(point.x, point.y - 90), endPos: point, row: 2, label: "", color: 0x00E5FF, duration: 0.22)
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].pos.distance(to: point) <= 135 {
                    damageZombie(at: zIdx, amount: 95, bypassShield: true)
                }
            }
        case .powerSnow:
            addFX(.explosionCircle, pos: point, endPos: point, row: 2, label: "", color: 0x80F0FF, duration: 0.35)
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].pos.distance(to: point) <= 135 {
                    applyChillAndExtinguish(&zombies[zIdx], duration: 8.5, freeze: true)
                    damageZombie(at: zIdx, amount: 35, bypassShield: true)
                }
            }
        case .tacticalCuke:
            break
        }
    }

    // MARK: - Wild West Minecart Dragging & Sliding
    @discardableResult
    public func beginMinecartDrag(at point: Vec2) -> Bool {
        guard screen == .battle else { return false }
        for cart in minecarts {
            if point.distance(to: cart.worldCenter) <= 64 {
                draggedMinecartID = cart.id
                return true
            }
        }
        return false
    }

    public func updateMinecartDrag(to point: Vec2) {
        guard let cartID = draggedMinecartID,
              let idx = minecarts.firstIndex(where: { $0.id == cartID }) else { return }
        let rawRow = (point.y - PvZ2Constants.gridOriginY) / PvZ2Constants.cellHeight - 0.5
        let clamped = max(Double(minecarts[idx].rowStart), min(Double(minecarts[idx].rowEnd), rawRow))
        let prevRow = minecarts[idx].snappedRow
        minecarts[idx].rowPosition = clamped
        minecarts[idx].targetRow = Int(round(clamped))
        let newRow = minecarts[idx].snappedRow
        if newRow != prevRow {
            metrics.minecartSlidesPerformed += 1
            emit(.minecartSlide)
        }
        syncPlantsOnMinecart(minecarts[idx])
    }

    public func endMinecartDrag() {
        if let cartID = draggedMinecartID,
           let idx = minecarts.firstIndex(where: { $0.id == cartID }) {
            minecarts[idx].targetRow = minecarts[idx].snappedRow
        }
        draggedMinecartID = nil
    }

    @discardableResult
    public func slideMinecart(id: Int, toRow: Int) -> Bool {
        guard let idx = minecarts.firstIndex(where: { $0.id == id }) else { return false }
        let clamped = max(minecarts[idx].rowStart, min(minecarts[idx].rowEnd, toRow))
        if clamped != minecarts[idx].snappedRow {
            metrics.minecartSlidesPerformed += 1
            emit(.minecartSlide)
        }
        minecarts[idx].targetRow = clamped
        minecarts[idx].rowPosition = Double(clamped)
        syncPlantsOnMinecart(minecarts[idx])
        return true
    }

    private func syncPlantsOnMinecart(_ cart: MinecartInstance) {
        let center = cart.worldCenter
        let r = cart.snappedRow
        for i in plants.indices where plants[i].minecartID == cart.id {
            plants[i].pos = center
            plants[i].row = r
            plants[i].col = cart.col
        }
    }

    // MARK: - Collectibles (Sun, Plant Food, Coins, Gems)
    @discardableResult
    public func collectDropsNear(_ point: Vec2, radius: Double = 62.0) -> Int {
        var count = 0
        for i in drops.indices where !drops[i].collected {
            if drops[i].pos.distance(to: point) <= radius {
                collectDrop(at: i)
                count += 1
            }
        }
        return count
    }

    private func collectDrop(at index: Int) {
        guard !drops[index].collected else { return }
        drops[index].collected = true
        switch drops[index].kind {
        case .sun, .goldSun:
            sun += drops[index].value
            emit(.sunCollected)
        case .plantFood:
            if plantFoodCount < PvZ2Constants.maxPlantFoodSlots {
                plantFoodCount += 1
            } else {
                profile.coins += 250
                metrics.coinsEarnedInStage += 250
            }
            emit(.plantFoodGain)
        case .silverCoin, .goldCoin:
            profile.coins += drops[index].value
            metrics.coinsEarnedInStage += drops[index].value
            emit(.coinCollected)
        case .gem:
            profile.gems += drops[index].value
            metrics.gemsEarnedInStage += drops[index].value
            emit(.coinCollected)
        }
    }

    private func spawnDrop(kind: CollectibleDrop.Kind, value: Int, pos: Vec2, targetY: Double) {
        drops.append(CollectibleDrop(
            id: allocID(), kind: kind, value: value, pos: pos,
            targetY: min(PvZ2Constants.logicalHeight - 145, max(150, targetY))
        ))
    }

    // MARK: - 120Hz Deterministic Step
    public func stepFrame(baseDelta: Double = PvZ2Constants.fixedDeltaTime) {
        guard screen == .battle, !isPaused else { return }
        let mult = max(1, min(3, trainer.speedMultiplier))
        for _ in 0..<mult {
            if screen == .battle {
                stepSingleTick(dt: baseDelta)
            }
        }
    }

    public func stepTicks(_ count: Int, dt: Double = PvZ2Constants.fixedDeltaTime) {
        for _ in 0..<count {
            if screen != .battle { break }
            stepSingleTick(dt: dt)
        }
    }

    private func stepSingleTick(dt: Double) {
        tickCount += 1
        elapsedBattleTime += dt

        applyImmediateTrainerSync()

        if bannerTimer > 0 {
            bannerTimer = max(0, bannerTimer - dt)
            if bannerTimer <= 0 { bannerText = nil }
        }

        if activePowerUpTimer > 0 {
            activePowerUpTimer -= dt
            if activePowerUpTimer <= 0 {
                activePowerUp = nil
            } else if let cursor = cursorLogicalPos, activePowerUp == .powerZap {
                if tickCount % 8 == 0 {
                    applyActivePowerUp(at: cursor)
                }
            }
        }

        // Seed packet cooldowns
        for i in seedSlots.indices {
            if trainer.noSeedCooldown {
                seedSlots[i].cooldownRemaining = 0
            } else if seedSlots[i].cooldownRemaining > 0 {
                seedSlots[i].cooldownRemaining = max(0, seedSlots[i].cooldownRemaining - dt)
            }
        }

        // Smooth snap non-dragged minecarts
        for i in minecarts.indices where minecarts[i].id != draggedMinecartID {
            let target = Double(minecarts[i].targetRow)
            let diff = target - minecarts[i].rowPosition
            if abs(diff) > 0.002 {
                minecarts[i].rowPosition += diff * min(1.0, dt * 14.0)
                syncPlantsOnMinecart(minecarts[i])
            } else if minecarts[i].rowPosition != target {
                minecarts[i].rowPosition = target
                syncPlantsOnMinecart(minecarts[i])
            }
        }

        // Kongfu World Yin-Yang Taiji Tiles: continuously produce Plant Food when planted on!
        for i in taijiTiles.indices {
            taijiTiles[i].pulsePhase += dt * 2.4
            let c = taijiTiles[i].coord
            if let occupant = plantAt(col: c.col, row: c.row), !occupant.isSheep, !occupant.isHologramDown {
                taijiTiles[i].qiProgress += dt / 12.0
                if taijiTiles[i].qiProgress >= 1.0 {
                    taijiTiles[i].qiProgress = 0.0
                    metrics.taijiPlantFoodsProduced += 1
                    spawnDrop(kind: .plantFood, value: 1, pos: Vec2(c.center.x, c.center.y - 18), targetY: c.center.y + 14)
                    addFX(.healAura, pos: c.center, endPos: c.center, row: c.row, label: "太极孕育能量豆!", color: 0x39FF14, duration: 0.9)
                    emit(.plantFoodGain)
                }
            }
        }

        // Sky Sun (except Dark Ages!)
        if stage.era.hasSkySun {
            skySunTimer -= dt
            if skySunTimer <= 0 {
                skySunTimer = 7.8 + rng.nextDouble() * 2.5
                let dropX = PvZ2Constants.gridOriginX + 70 + rng.nextDouble() * (Double(PvZ2Constants.gridCols - 1) * PvZ2Constants.cellWidth)
                let targetY = PvZ2Constants.gridOriginY + 60 + rng.nextDouble() * (Double(PvZ2Constants.gridRows - 1) * PvZ2Constants.cellHeight)
                spawnDrop(kind: .sun, value: 50, pos: Vec2(dropX, 108), targetY: targetY)
            }
        } else {
            // Dark Ages periodic Necromancy rune graves!
            darkAgesNecromancyTimer -= dt
            if darkAgesNecromancyTimer <= 0 && graves.count < 8 {
                darkAgesNecromancyTimer = 16.0
                spawnDarkAgesRuneGrave()
            }
        }

        updateWaves(dt: dt)
        updatePlants(dt: dt)
        updateProjectiles(dt: dt)
        updateHazards(dt: dt)
        updateZombies(dt: dt)
        updateMowers(dt: dt)
        updateDropsAndFX(dt: dt)
        checkBattleOutcome()
    }

    // MARK: - Wave Director & Spawning
    private func updateWaves(dt: Double) {
        if currentWaveIndex + 1 < stage.waves.count {
            waveTimer -= dt
            let activeNonBoss = zombies.filter { !$0.kind.isBoss }.count
            if waveTimer <= 0 || (currentWaveIndex >= 0 && activeNonBoss == 0 && waveTimer < 14.0) {
                currentWaveIndex += 1
                let wave = stage.waves[currentWaveIndex]
                if wave.isHugeWaveFlag {
                    bannerText = currentWaveIndex == stage.waves.count - 1 ? "最后一波尸潮来袭！！" : "一大波时空僵尸正在接近！"
                    bannerTimer = 2.8
                    emit(.bossWarning)
                }
                spawnWave(wave)
                waveTimer = stage.isBossStage ? 18.0 : 19.5
            }
        } else if stage.isBossStage, zombies.contains(where: { $0.kind.isBoss }) {
            // Boss battles keep trickling reinforcement waves so Player gets Plant Food drops!
            waveTimer -= dt
            if waveTimer <= 0 && zombies.count < 8 {
                waveTimer = 15.0
                if let sampleWave = stage.waves.randomElement() {
                    spawnWave(sampleWave)
                }
            }
        }
    }

    private func spawnWave(_ wave: WaveSpec) {
        var stagger = 0.0
        for entry in wave.entries {
            for k in 0..<entry.count {
                let row = entry.forcedRow ?? rng.nextInt(in: 0...4)
                let pf = entry.carriesPlantFood && k == 0
                spawnZombie(entry.zombie, row: row, xOffset: stagger, carriesPlantFood: pf, sandstorm: entry.viaSandstorm)
                stagger += 34.0
            }
        }
    }

    @discardableResult
    public func spawnZombie(
        _ kind: ZombieID,
        row: Int,
        xOffset: Double = 0,
        carriesPlantFood: Bool = false,
        sandstorm: Bool = false
    ) -> Int {
        let spec = ZombieCatalog.spec(for: kind)
        var spawnRow = max(0, min(4, row))
        // In Pirate Seas, ground non-swinging non-flying zombies prefer planked rows!
        if stage.era == .pirateSeas && !spec.isFlying && kind != .swashbuckler && kind != .pirateImp && !stage.plankRows.contains(spawnRow) {
            if let plank = stage.plankRows.sorted().first {
                spawnRow = plank
            }
        }
        let y = PvZ2Constants.gridOriginY + (Double(spawnRow) + 0.5) * PvZ2Constants.cellHeight
        let startX = PvZ2Constants.gridOriginX + Double(PvZ2Constants.gridCols) * PvZ2Constants.cellWidth + 32.0 + xOffset
        var z = ZombieInstance(
            id: allocID(),
            kind: kind,
            row: spawnRow,
            pos: Vec2(startX, y),
            hp: spec.baseHP,
            maxHP: spec.baseHP,
            armorHP: spec.armorHP,
            maxArmorHP: spec.armorHP,
            carriesPlantFood: carriesPlantFood
        )
        if kind == .explorerZombie || kind == .torchMonk || kind == .powderKegZombie {
            z.hasTorchLit = true
        }
        if kind == .prospectorZombie {
            z.hasDynamiteLit = true
            z.dynamiteTimer = 4.2
        }
        if kind == .swashbuckler {
            z.isSwinging = true
            z.swingProgress = 0.0
            z.pos = Vec2(PvZ2Constants.gridOriginX + 7.5 * PvZ2Constants.cellWidth, y - 95)
        }
        if kind == .shieldZombie {
            z.shieldFieldHP = 1200.0
        }
        if sandstorm {
            let destCol = rng.nextInt(in: 3...5)
            z.sandstormTargetX = PvZ2Constants.gridOriginX + (Double(destCol) + 0.5) * PvZ2Constants.cellWidth
            bannerText = "沙尘暴奇袭！！"
            bannerTimer = 1.8
        }
        zombies.append(z)
        metrics.zombiesSpawned += 1
        return z.id
    }

    private func spawnBoss(_ kind: ZombieID) {
        let spec = ZombieCatalog.spec(for: kind)
        let r0 = 1
        let y = PvZ2Constants.gridOriginY + (Double(r0) + 1.0) * PvZ2Constants.cellHeight
        let x = PvZ2Constants.gridOriginX + 7.75 * PvZ2Constants.cellWidth
        var boss = ZombieInstance(
            id: allocID(),
            kind: kind,
            row: r0,
            pos: Vec2(x, y),
            hp: spec.baseHP,
            maxHP: spec.baseHP,
            armorHP: 0,
            maxArmorHP: 0,
            carriesPlantFood: false
        )
        boss.bossSecondaryRow = r0 + 1
        boss.bossActionTimer = 5.0
        zombies.append(boss)
        metrics.zombiesSpawned += 1
    }

    private func spawnDarkAgesRuneGrave() {
        var open: [GridCoord] = []
        for c in 4..<8 {
            for r in 0..<5 {
                let coord = GridCoord(col: c, row: r)
                if plantAt(col: c, row: r) == nil && graveAt(col: c, row: r) == nil && isRailTile(col: c, row: r) == nil && !isPirateWaterTile(col: c, row: r) && weaponStandAt(col: c, row: r) == nil {
                    open.append(coord)
                }
            }
        }
        guard !open.isEmpty else { return }
        let pick = open[rng.nextInt(in: 0...(open.count - 1))]
        let roll = rng.nextDouble()
        let kind: GraveKind = roll < 0.45 ? .sunRune : (roll < 0.78 ? .plantFoodRune : .normal)
        graves.append(GraveInstance(id: allocID(), coord: pick, kind: kind))
        addFX(.floatingBanner, pos: pick.center, endPos: Vec2(pick.center.x, pick.center.y - 30), row: pick.row, label: "墓碑破土!", color: 0xB388FF, duration: 1.0)
    }

    // MARK: - Plant Updates
    private func updatePlants(dt: Double) {
        var idx = 0
        while idx < plants.count {
            var p = plants[idx]
            let spec = PlantCatalog.spec(for: p.kind)

            // Puff-shroom temporary lifespan (unless Tier 5)
            if let life = p.lifeRemaining {
                let nextLife = life - dt
                if nextLife <= 0 && !trainer.invinciblePlants {
                    plants.remove(at: idx)
                    continue
                }
                p.lifeRemaining = nextLife
            }

            if p.plantFoodTimer > 0 {
                p.plantFoodTimer = max(0, p.plantFoodTimer - dt)
            }

            // Sheep curse disables actions until Wizard dies (or Heavenly Peach Tier 5 cleanses)
            if p.isSheep {
                plants[idx] = p
                idx += 1
                continue
            }

            // Infi-nut hologram rebuild when HP == 0
            if p.isHologramDown {
                let rebuildSeconds = p.tier >= 5 ? 4.0 : 8.5
                p.regenTimer += dt
                if p.regenTimer >= rebuildSeconds {
                    p.regenTimer = 0
                    p.hp = p.maxHP
                }
                plants[idx] = p
                idx += 1
                continue
            }

            // Arming / Reload timer
            if p.armingTimer > 0 {
                p.armingTimer = max(0, p.armingTimer - dt)
                if p.armingTimer <= 0 && p.kind == .potatoMine {
                    p.isArmed = true
                }
            }
            if p.sleepTimer > 0 {
                p.sleepTimer = max(0, p.sleepTimer - dt)
            }

            // Continuous Plant Food Gatling Volley (Peashooter, Repeater, Snow Pea, Split Pea, Threepeater, Puff-shroom)
            if p.plantFoodBurstShotsLeft > 0 {
                p.plantFoodShotAccum += dt
                if p.plantFoodShotAccum >= 0.032 {
                    p.plantFoodShotAccum = 0
                    p.plantFoodBurstShotsLeft -= 1
                    fireBurstVolleyShot(from: p)
                }
            }

            // Instant explosives (Cherry Bomb, Jalapeno, Lava Guava, E.M.Peach)
            if spec.role == .instantExplosive {
                p.attackTimer -= dt
                if p.attackTimer <= 0 {
                    plants.remove(at: idx)
                    triggerInstantPlantDetonation(plant: p, boosted: false)
                    continue
                }
                plants[idx] = p
                idx += 1
                continue
            }

            // Grave Buster eating grave
            if p.kind == .graveBuster {
                if let gIdx = graves.firstIndex(where: { $0.coord.col == p.col && $0.coord.row == p.row }) {
                    graves[gIdx].beingBustedProgress += dt / 3.2
                    if graves[gIdx].beingBustedProgress >= 1.0 {
                        let gid = graves[gIdx].id
                        destroyGrave(id: gid)
                        if p.tier >= 5 {
                            dealAreaDamage(center: p.pos, radius: 130, amount: 650, chill: false, bypassShield: true)
                        }
                        plants.remove(at: idx)
                        continue
                    }
                } else {
                    plants.remove(at: idx)
                    continue
                }
                plants[idx] = p
                idx += 1
                continue
            }

            // Ground contact traps (Potato Mine, Iceberg Lettuce, Spring Bean)
            if p.kind == .potatoMine && p.isArmed {
                if zombies.contains(where: { $0.row == p.row && !$0.kind.isBoss && !ZombieCatalog.spec(for: $0.kind).isFlying && abs($0.pos.x - p.pos.x) < 42 }) {
                    let radius = p.tier >= 5 ? 155.0 : 88.0
                    emit(.explosion)
                    addFX(.explosionCircle, pos: p.pos, endPos: p.pos, row: p.row, label: "SPUDOW!!", color: 0xFF9F1C, duration: 0.75)
                    dealAreaDamage(center: p.pos, radius: radius, amount: spec.scaledDamage(tier: p.tier), chill: false, bypassShield: true)
                    plants.remove(at: idx)
                    continue
                }
            } else if p.kind == .icebergLettuce {
                if let zIdx = zombies.indices.first(where: { zombies[$0].row == p.row && abs(zombies[$0].pos.x - p.pos.x) < 42 }) {
                    emit(.freezeChill)
                    if p.tier >= 5 {
                        forEachZombieSnapshot { k in
                            if abs(zombies[k].row - p.row) <= 1 && abs(zombies[k].pos.x - p.pos.x) < 145 {
                                applyChillAndExtinguish(&zombies[k], duration: 10.0, freeze: true)
                                damageZombie(at: k, amount: 180, bypassShield: true)
                            }
                        }
                    } else {
                        applyChillAndExtinguish(&zombies[zIdx], duration: 9.0, freeze: true)
                    }
                    plants.remove(at: idx)
                    continue
                }
            } else if p.kind == .springBean && p.sleepTimer <= 0 {
                if let zIdx = zombies.indices.first(where: { zombies[$0].row == p.row && !zombies[$0].kind.isBoss && !ZombieCatalog.spec(for: zombies[$0].kind).isFlying && abs(zombies[$0].pos.x - p.pos.x) < 46 }) {
                    emit(.powerToss)
                    zombies[zIdx].pos.x = min(PvZ2Constants.logicalWidth - 18.0, zombies[zIdx].pos.x + (p.tier >= 5 ? 195.0 : 125.0))
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 0.8)
                    checkPirateSeaDrown(zombieIndex: zIdx)
                    p.sleepTimer = p.tier >= 5 ? 1.5 : 6.5
                }
            }

            // Tier 5 Auto-assist for manual cannons when enemies are lined up (plus manual tap always available!)
            if p.kind == .coconutCannon && p.tier >= 5 && p.armingTimer <= 0 {
                if zombies.contains(where: { $0.row == p.row && $0.pos.x > p.pos.x + 60 }) {
                    p.armingTimer = 4.2
                    emit(.heavyCannon)
                    projectiles.append(ProjectileInstance(
                        id: allocID(), style: .coconutBall, row: p.row, pos: Vec2(p.pos.x + 34, p.pos.y),
                        vx: 460, vy: 0, damage: spec.scaledDamage(tier: p.tier), splashRadius: 140, isReflectable: true
                    ))
                }
            } else if p.kind == .fireGourd && p.tier >= 5 && p.armingTimer <= 0 {
                if zombies.contains(where: { $0.row == p.row && $0.pos.x > p.pos.x && $0.pos.x < p.pos.x + 420 }) {
                    p.armingTimer = 3.8
                    plants[idx] = p
                    fireGourdFlameRow(from: p, fullRow: false, damage: spec.scaledDamage(tier: p.tier))
                    idx += 1
                    continue
                }
            }

            // Periodic Attacks / Sun Production / Healing
            if spec.attackInterval > 0 && !spec.isManualTap {
                p.attackTimer -= dt
                if p.attackTimer <= 0 {
                    if performRegularPlantAction(plant: &p, spec: spec) {
                        p.attackTimer = max(0.2, spec.attackInterval * (p.tier >= 3 ? 0.86 : 1.0))
                    } else {
                        p.attackTimer = 0.22
                    }
                }
            }

            plants[idx] = p
            idx += 1
        }
    }

    private func fireBurstVolleyShot(from p: PlantInstance) {
        let dmg = PlantCatalog.spec(for: p.kind).scaledDamage(tier: p.tier) * 1.15
        switch p.kind {
        case .snowPea:
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .snowPea, row: p.row, pos: Vec2(p.pos.x + 26, p.pos.y - 6),
                vx: 540, vy: 0, damage: dmg, chills: true, freezes: p.tier >= 5 && p.plantFoodBurstShotsLeft % 6 == 0, isReflectable: true
            ))
        case .splitPea:
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .pea, row: p.row, pos: Vec2(p.pos.x + 24, p.pos.y - 6),
                vx: 540, vy: 0, damage: dmg, isReflectable: true
            ))
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .pea, row: p.row, pos: Vec2(p.pos.x - 24, p.pos.y - 6),
                vx: -540, vy: 0, damage: dmg * 1.3, isReflectable: false
            ))
        case .threepeater:
            for dr in -1...1 {
                let r = max(0, min(4, p.row + dr))
                let targetY = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: .pea, row: r, pos: Vec2(p.pos.x + 24, targetY),
                    vx: 520, vy: Double(dr) * 18, damage: dmg, isReflectable: true
                ))
            }
        case .puffShroom:
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .spore, row: p.row, pos: Vec2(p.pos.x + 20, p.pos.y + 8),
                vx: 490, vy: 0, damage: dmg, isReflectable: false
            ))
        default:
            let bigFinish = (p.kind == .repeater && p.plantFoodBurstShotsLeft == 0)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: bigFinish ? .plasmaPea : .pea, row: p.row, pos: Vec2(p.pos.x + 26, p.pos.y - 6),
                vx: 550, vy: 0, damage: bigFinish ? dmg * 8.0 : dmg, splashRadius: bigFinish ? 75 : 0, isReflectable: true
            ))
        }
    }

    private func performRegularPlantAction(plant p: inout PlantInstance, spec: PlantSpec) -> Bool {
        let dmg = spec.scaledDamage(tier: p.tier)
        let hasAheadEnemy = hasTargetInRow(p.row, minX: p.pos.x - 10, maxX: PvZ2Constants.logicalWidth + 140)

        switch p.kind {
        case .sunflower:
            spawnDrop(kind: .sun, value: 50, pos: Vec2(p.pos.x + 8, p.pos.y - 14), targetY: p.pos.y + 18)
            if p.tier >= 5 {
                spawnDrop(kind: .goldSun, value: 75, pos: Vec2(p.pos.x - 12, p.pos.y - 16), targetY: p.pos.y + 20)
            }
            return true
        case .twinSunflower:
            spawnDrop(kind: .sun, value: 50, pos: Vec2(p.pos.x - 14, p.pos.y - 14), targetY: p.pos.y + 18)
            spawnDrop(kind: .sun, value: 50, pos: Vec2(p.pos.x + 14, p.pos.y - 14), targetY: p.pos.y + 18)
            if p.tier >= 5 {
                spawnDrop(kind: .goldSun, value: 50, pos: Vec2(p.pos.x, p.pos.y - 22), targetY: p.pos.y + 22)
            }
            return true
        case .heavenlyPeach:
            let range = p.tier >= 5 ? 2 : 1
            var healedAny = false
            for i in plants.indices where abs(plants[i].col - p.col) <= range && abs(plants[i].row - p.row) <= range {
                if plants[i].hp < plants[i].maxHP || (p.tier >= 5 && plants[i].isSheep) {
                    plants[i].hp = min(plants[i].maxHP, plants[i].hp + 135 * Double(p.tier))
                    if p.tier >= 5 { plants[i].cursedByWizardID = nil }
                    healedAny = true
                }
            }
            if healedAny {
                addFX(.healAura, pos: p.pos, endPos: p.pos, row: p.row, label: "", color: 0xFFB703, duration: 0.5)
            }
            return true
        case .peashooter:
            guard hasAheadEnemy else { return false }
            emit(.peaShot)
            let style: ProjectileStyle = p.tier >= 5 ? .plasmaPea : .pea
            projectiles.append(ProjectileInstance(
                id: allocID(), style: style, row: p.row, pos: Vec2(p.pos.x + 26, p.pos.y - 6),
                vx: 430, vy: 0, damage: p.tier >= 5 ? dmg * 1.65 : dmg, splashRadius: p.tier >= 5 ? 45 : 0, isReflectable: true
            ))
            return true
        case .repeater:
            guard hasAheadEnemy else { return false }
            emit(.peaShot)
            let s1: ProjectileStyle = p.tier >= 5 ? .firePea : .pea
            let s2: ProjectileStyle = p.tier >= 5 ? .snowPea : .pea
            projectiles.append(ProjectileInstance(
                id: allocID(), style: s1, row: p.row, pos: Vec2(p.pos.x + 28, p.pos.y - 6),
                vx: 430, vy: 0, damage: dmg, isReflectable: true
            ))
            projectiles.append(ProjectileInstance(
                id: allocID(), style: s2, row: p.row, pos: Vec2(p.pos.x + 4, p.pos.y - 6),
                vx: 430, vy: 0, damage: dmg, chills: s2 == .snowPea, isReflectable: true
            ))
            return true
        case .snowPea:
            guard hasAheadEnemy else { return false }
            emit(.peaShot)
            let freezeProc = p.tier >= 5 && rng.nextDouble() < 0.35
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .snowPea, row: p.row, pos: Vec2(p.pos.x + 26, p.pos.y - 6),
                vx: 430, vy: 0, damage: dmg, chills: true, freezes: freezeProc, isReflectable: true
            ))
            return true
        case .threepeater:
            let anyThree = (-1...1).contains { dr in
                let r = p.row + dr
                return r >= 0 && r < 5 && hasTargetInRow(r, minX: p.pos.x - 10, maxX: PvZ2Constants.logicalWidth)
            }
            guard anyThree else { return false }
            emit(.peaShot)
            for dr in -1...1 {
                let r = p.row + dr
                guard r >= 0 && r < 5 else { continue }
                let y = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: .pea, row: r, pos: Vec2(p.pos.x + 24, y - 6),
                    vx: 430, vy: 0, damage: dmg, piercesRemaining: p.tier >= 5 ? 2 : 1, isReflectable: true
                ))
            }
            return true
        case .splitPea:
            let hasBehind = zombies.contains { $0.row == p.row && $0.pos.x < p.pos.x + 10 }
            guard hasAheadEnemy || hasBehind else { return false }
            emit(.peaShot)
            if hasAheadEnemy {
                projectiles.append(ProjectileInstance(
                    id: allocID(), style: .pea, row: p.row, pos: Vec2(p.pos.x + 24, p.pos.y - 6),
                    vx: 430, vy: 0, damage: dmg, isReflectable: true
                ))
            }
            if hasBehind {
                for b in 0..<(p.tier >= 5 ? 3 : 2) {
                    projectiles.append(ProjectileInstance(
                        id: allocID(), style: .pea, row: p.row, pos: Vec2(p.pos.x - 20 - Double(b) * 16, p.pos.y - 6),
                        vx: -440, vy: 0, damage: dmg, isReflectable: false
                    ))
                }
            }
            return true
        case .bloomerang:
            guard hasAheadEnemy else { return false }
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .boomerang, row: p.row, pos: Vec2(p.pos.x + 24, p.pos.y - 4),
                vx: 390, vy: 0, damage: dmg, piercesRemaining: p.tier >= 5 ? 6 : 3,
                originX: p.pos.x, isReflectable: p.tier < 5
            ))
            return true
        case .cabbagePult, .kernelPult, .melonPult, .winterMelon:
            guard let targetX = firstLobTargetX(inRow: p.row, minX: p.pos.x) else { return false }
            let style: ProjectileStyle
            var stuns = false
            switch p.kind {
            case .cabbagePult: style = .cabbage
            case .kernelPult:
                let butterChance = p.tier >= 5 ? 0.60 : 0.28
                if rng.nextDouble() < butterChance {
                    style = .butter
                    stuns = true
                } else {
                    style = .kernel
                }
            case .melonPult: style = .melon
            default: style = .winterMelon
            }
            let dist = max(80.0, targetX - p.pos.x)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: style, row: p.row, pos: Vec2(p.pos.x + 12, p.pos.y - 22),
                vx: dist / 0.68, vy: 0, arcHeight: 92, arcProgress: 0, targetX: targetX,
                damage: stuns ? dmg * 1.6 : dmg,
                splashRadius: (style == .melon || style == .winterMelon) ? 96 : (p.tier >= 5 ? 48 : 0),
                chills: style == .winterMelon, freezes: style == .winterMelon && p.tier >= 5, stuns: stuns,
                isReflectable: true
            ))
            return true
        case .bonkChoy:
            let reach = PvZ2Constants.cellWidth * 1.42
            var hitAny = false
            let bonkRow = p.row
            let bonkX = p.pos.x
            let bonkTier = p.tier
            forEachZombieSnapshot { zIdx in
                guard zombies[zIdx].row == bonkRow && abs(zombies[zIdx].pos.x - bonkX) <= reach else { return }
                let zid = zombies[zIdx].id
                damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                if bonkTier >= 5, let cur = zombies.firstIndex(where: { $0.id == zid }), !zombies[cur].kind.isBoss, rng.nextDouble() < 0.25 {
                    zombies[cur].pos.x = min(PvZ2Constants.logicalWidth - 18.0, zombies[cur].pos.x + 26)
                }
                hitAny = true
            }
            for g in graves where g.coord.row == p.row && abs(g.coord.center.x - p.pos.x) <= reach {
                damageGrave(id: g.id, amount: dmg)
                hitAny = true
            }
            return hitAny
        case .snapdragon:
            let minX = p.pos.x - 10
            let maxX = p.pos.x + PvZ2Constants.cellWidth * 2.35
            let hasIn3x2 = zombies.contains { abs($0.row - p.row) <= 1 && $0.pos.x >= minX && $0.pos.x <= maxX } ||
                graves.contains { abs($0.coord.row - p.row) <= 1 && $0.coord.center.x >= minX && $0.coord.center.x <= maxX }
            guard hasIn3x2 else { return false }
            emit(.flameBreath)
            addFX(.flame3x3, pos: Vec2(p.pos.x + 115, p.pos.y), endPos: Vec2(p.pos.x + 115, p.pos.y), row: p.row, label: "", color: p.tier >= 5 ? 0x7B2CBF : 0xFF6B00, duration: 0.42)
            let snapRow = p.row
            let snapTier = p.tier
            forEachZombieSnapshot { zIdx in
                if abs(zombies[zIdx].row - snapRow) <= 1 && zombies[zIdx].pos.x >= minX && zombies[zIdx].pos.x <= maxX && zombies[zIdx].kind != .darkImp {
                    damageZombie(at: zIdx, amount: snapTier >= 5 ? dmg * 1.5 : dmg, bypassShield: true)
                }
            }
            for g in graves where abs(g.coord.row - p.row) <= 1 && g.coord.center.x >= minX && g.coord.center.x <= maxX {
                damageGrave(id: g.id, amount: dmg)
            }
            return true
        case .spikeweed, .spikerock:
            var hit = false
            let spRow = p.row
            let spX = p.pos.x
            let spKind = p.kind
            let spTier = p.tier
            var barrelPopSelfDamage = 0.0
            forEachZombieSnapshot { zIdx in
                guard zombies[zIdx].row == spRow && abs(zombies[zIdx].pos.x - spX) <= 52 else { return }
                let zSpec = ZombieCatalog.spec(for: zombies[zIdx].kind)
                guard !zSpec.isFlying else { return }
                if zombies[zIdx].kind == .barrelRoller || zombies[zIdx].kind == .pianistZombie {
                    let popPos = zombies[zIdx].pos
                    let popRow = zombies[zIdx].row
                    let wasBarrel = zombies[zIdx].kind == .barrelRoller
                    damageZombie(at: zIdx, amount: 99999, bypassShield: true)
                    if wasBarrel {
                        spawnZombie(.pirateImp, row: max(0, popRow - 1), xOffset: -(PvZ2Constants.logicalWidth - popPos.x))
                        spawnZombie(.pirateImp, row: min(4, popRow + 1), xOffset: -(PvZ2Constants.logicalWidth - popPos.x))
                    }
                    if spKind == .spikeweed && spTier < 5 && !trainer.invinciblePlants {
                        barrelPopSelfDamage += 160
                    }
                } else {
                    damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                }
                hit = true
            }
            p.hp -= barrelPopSelfDamage
            return hit
        case .lightningReed:
            guard let primaryIdx = zombies.indices.first(where: { abs(zombies[$0].row - p.row) <= 1 && zombies[$0].pos.x > p.pos.x - 20 }) else {
                return false
            }
            emit(.lightningArc)
            let maxTargets = p.tier >= 5 ? 8 : 4
            let origin = p.pos
            let primaryPos = zombies[primaryIdx].pos
            addFX(.lightningChain, pos: origin, endPos: primaryPos, row: p.row, label: "", color: 0x48CAE4, duration: 0.25)
            // Collect chain IDs first
            let chainIDs = zombies
                .filter { abs($0.row - p.row) <= 1 && $0.pos.distance(to: primaryPos) <= 220 }
                .prefix(maxTargets)
                .map(\.id)
            for zid in chainIDs {
                if let idx = zombies.firstIndex(where: { $0.id == zid }) {
                    if p.tier >= 5 { zombies[idx].stunTimer = max(zombies[idx].stunTimer, 0.35) }
                    damageZombie(at: idx, amount: dmg, bypassShield: true)
                }
            }
            return true
        case .bambooShoot:
            let maxX = p.pos.x + PvZ2Constants.cellWidth * (p.tier >= 5 ? 5.2 : 3.6)
            var hit = false
            let bRow = p.row
            let bMinX = p.pos.x - 20
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].row == bRow && zombies[zIdx].pos.x >= bMinX && zombies[zIdx].pos.x <= maxX && !ZombieCatalog.spec(for: zombies[zIdx].kind).isFlying {
                    damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                    hit = true
                }
            }
            return hit
        case .laserBean:
            guard hasAheadEnemy else { return false }
            emit(.laserBeam)
            addFX(.laserBeamRow, pos: Vec2(p.pos.x + 22, p.pos.y - 6), endPos: Vec2(PvZ2Constants.logicalWidth, p.pos.y - 6), row: p.row, label: "", color: p.tier >= 5 ? 0xFF4DFF : 0x00F5FF, duration: 0.32)
            let lRow = p.row
            let lMinX = p.pos.x - 10
            forEachZombieSnapshot { zIdx in
                if (zombies[zIdx].row == lRow || (zombies[zIdx].kind.isBoss && zombies[zIdx].bossSecondaryRow == lRow)) && zombies[zIdx].pos.x >= lMinX {
                    damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                }
            }
            for g in graves where g.coord.row == p.row && g.coord.center.x > p.pos.x {
                damageGrave(id: g.id, amount: dmg)
            }
            return true
        case .citron:
            guard hasAheadEnemy else { return false }
            emit(.heavyCannon)
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .citronPlasma, row: p.row, pos: Vec2(p.pos.x + 28, p.pos.y),
                vx: 480, vy: 0, damage: dmg, splashRadius: p.tier >= 5 ? 80 : 0, isReflectable: true
            ))
            return true
        case .puffShroom:
            let range = p.tier >= 5 ? 1200.0 : PvZ2Constants.cellWidth * 3.5
            guard hasTargetInRow(p.row, minX: p.pos.x, maxX: p.pos.x + range) else { return false }
            projectiles.append(ProjectileInstance(
                id: allocID(), style: .spore, row: p.row, pos: Vec2(p.pos.x + 18, p.pos.y + 8),
                vx: 430, vy: 0, targetX: p.pos.x + range, damage: dmg, originX: p.pos.x, isReflectable: false
            ))
            return true
        default:
            return false
        }
    }

    private func triggerInstantPlantDetonation(plant p: PlantInstance, boosted: Bool) {
        let spec = PlantCatalog.spec(for: p.kind)
        let dmg = spec.scaledDamage(tier: p.tier) * (boosted ? 1.35 : 1.0)
        switch p.kind {
        case .cherryBomb:
            emit(.explosion)
            addFX(.explosionCircle, pos: p.pos, endPos: p.pos, row: p.row, label: "BOOM!!", color: 0xFF2A55, duration: 0.8)
            dealAreaDamage(center: p.pos, radius: 185, amount: dmg, chill: false, bypassShield: true)
            destroyWeaponStandsInArea(center: p.pos, radius: 185)
            interruptBossIfHit(inRows: [max(0, p.row - 1), p.row, min(4, p.row + 1)])
        case .jalapeno:
            emit(.flameBreath)
            let rows = p.tier >= 5 ? [max(0, p.row - 1), p.row, min(4, p.row + 1)] : [p.row]
            for r in Set(rows) {
                let y = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                addFX(.fireGourdRow, pos: Vec2(PvZ2Constants.gridOriginX, y), endPos: Vec2(PvZ2Constants.logicalWidth, y), row: r, label: "火爆烈焰!", color: 0xFF4500, duration: 0.75)
                forEachZombieSnapshot { zIdx in
                    if zombies[zIdx].row == r || (zombies[zIdx].kind.isBoss && zombies[zIdx].bossSecondaryRow == r) {
                        zombies[zIdx].freezeTimer = 0
                        zombies[zIdx].chillTimer = 0
                        damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                    }
                }
            }
            interruptBossIfHit(inRows: rows)
        case .lavaGuava:
            emit(.explosion)
            addFX(.explosionCircle, pos: p.pos, endPos: p.pos, row: p.row, label: "火山喷发!", color: 0xFF5400, duration: 0.85)
            dealAreaDamage(center: p.pos, radius: 165, amount: dmg, chill: false, bypassShield: true)
            hazards.append(HazardZone(
                id: allocID(), kind: .lavaPool, coord: GridCoord(col: p.col, row: p.row),
                pos: p.pos, remaining: p.tier >= 5 ? 16.0 : 10.0, dpsOrDamage: 185.0 * Double(p.tier >= 5 ? 2 : 1)
            ))
            if boosted {
                for c in (p.col + 1)..<PvZ2Constants.gridCols {
                    let hc = GridCoord(col: c, row: p.row)
                    hazards.append(HazardZone(id: allocID(), kind: .lavaPool, coord: hc, pos: hc.center, remaining: 9.0, dpsOrDamage: 220))
                }
            }
        case .emPeach:
            emit(.lightningArc)
            let radius = (boosted || p.tier >= 5) ? 2000.0 : 240.0
            addFX(.explosionCircle, pos: p.pos, endPos: p.pos, row: p.row, label: "电磁瘫痪!", color: 0xFFA200, duration: 0.85)
            forEachZombieSnapshot { zIdx in
                if zombies[zIdx].pos.distance(to: p.pos) <= radius && ZombieCatalog.spec(for: zombies[zIdx].kind).isMechanical {
                    zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 8.5)
                    zombies[zIdx].shieldFieldHP = 0
                    zombies[zIdx].bossTelegraphTimer = 0
                    damageZombie(at: zIdx, amount: p.tier >= 5 ? 650 : 120, bypassShield: true)
                }
            }
        default:
            break
        }
    }

    private func hasTargetInRow(_ row: Int, minX: Double, maxX: Double) -> Bool {
        if zombies.contains(where: { ($0.row == row || ($0.kind.isBoss && $0.bossSecondaryRow == row)) && $0.pos.x >= minX && $0.pos.x <= maxX }) {
            return true
        }
        if graves.contains(where: { $0.coord.row == row && $0.coord.center.x >= minX && $0.coord.center.x <= maxX }) {
            return true
        }
        if weaponStands.contains(where: { $0.coord.row == row && $0.coord.center.x >= minX && $0.coord.center.x <= maxX }) {
            return true
        }
        return false
    }

    private func firstLobTargetX(inRow row: Int, minX: Double) -> Double? {
        let zX = zombies
            .filter { ($0.row == row || ($0.kind.isBoss && $0.bossSecondaryRow == row)) && $0.pos.x >= minX }
            .map(\.pos.x)
            .min()
        if let zX { return zX }
        return graves.filter { $0.coord.row == row && $0.coord.center.x >= minX }.map(\.coord.center.x).min()
    }

    // MARK: - Projectiles (Torchwood Ignition, Shield Interception, Jester Reflection!)
    private func updateProjectiles(dt: Double) {
        var idx = 0
        while idx < projectiles.count {
            var proj = projectiles[idx]
            proj.pos.x += proj.vx * dt
            proj.pos.y += proj.vy * dt

            if proj.pos.x < 140 || proj.pos.x > PvZ2Constants.logicalWidth + 60 {
                projectiles.remove(at: idx)
                continue
            }
            if proj.style == .spore, let maxRangeX = proj.targetX, proj.pos.x > maxRangeX {
                projectiles.remove(at: idx)
                continue
            }

            // Boomerang turnaround
            if proj.style == .boomerang && !proj.isReturningBoomerang && proj.vx > 0 && proj.pos.x >= PvZ2Constants.logicalWidth - 70 {
                proj.isReturningBoomerang = true
                proj.vx = -abs(proj.vx)
                proj.hitZombieIDs.removeAll()
            }
            if proj.style == .boomerang && proj.isReturningBoomerang && proj.pos.x <= proj.originX {
                projectiles.remove(at: idx)
                continue
            }

            // Torchwood Pea Ignition!
            if !proj.isReflectedToPlants && (proj.style == .pea || proj.style == .snowPea) {
                for tw in plants where tw.kind == .torchwood && tw.row == proj.row && !tw.isSheep && !proj.passedTorchwoodIDs.contains(tw.id) {
                    if abs(proj.pos.x - tw.pos.x) < 26 {
                        proj.passedTorchwoodIDs.insert(tw.id)
                        if proj.style == .snowPea {
                            proj.style = .pea
                            proj.chills = false
                            proj.freezes = false
                        } else if tw.torchFlameLevel >= 3 {
                            proj.style = .plasmaPea
                            proj.damage *= 3.5
                            proj.splashRadius = 64
                        } else if tw.torchFlameLevel == 2 {
                            proj.style = .plasmaPea
                            proj.damage *= 3.0
                            proj.splashRadius = 48
                        } else {
                            proj.style = .firePea
                            proj.damage *= 2.0
                            proj.splashRadius = 34
                        }
                    }
                }
            }

            // Reflected projectile hitting player's plants!
            if proj.isReflectedToPlants {
                if let pIdx = plants.indices.first(where: { plants[$0].row == proj.row && !plants[$0].isHologramDown && abs(plants[$0].pos.x - proj.pos.x) < 34 }) {
                    damagePlant(at: pIdx, amount: min(140, proj.damage))
                    projectiles.remove(at: idx)
                    continue
                }
                projectiles[idx] = proj
                idx += 1
                continue
            }

            // Lobbed projectile landing check
            if proj.arcHeight > 0, let destX = proj.targetX {
                let totalDist = max(40.0, destX - proj.originX)
                proj.arcProgress = min(1.0, max(0.0, (proj.pos.x - proj.originX) / totalDist))
                if proj.arcProgress < 0.85 {
                    projectiles[idx] = proj
                    idx += 1
                    continue
                }
            }

            // Far Future Shield Zombie 3-row EM Barrier interception (for straight projectiles)
            if proj.arcHeight == 0 && proj.style != .boomerang && proj.style != .rainbowPrism && proj.style != .megaCitronOrb {
                if let sIdx = zombies.indices.first(where: {
                    zombies[$0].kind == .shieldZombie &&
                    zombies[$0].shieldFieldHP > 0 &&
                    zombies[$0].stunTimer <= 0 &&
                    abs(zombies[$0].row - proj.row) <= 1 &&
                    abs((zombies[$0].pos.x - 36) - proj.pos.x) < 24
                }) {
                    zombies[sIdx].shieldFieldHP = max(0, zombies[sIdx].shieldFieldHP - (trainer.oneHitKill ? 99999 : proj.damage))
                    projectiles.remove(at: idx)
                    continue
                }
            }

            // Check zombie collision
            if let zIdx = zombies.indices.first(where: {
                let z = zombies[$0]
                let rowMatch = z.row == proj.row || (z.kind.isBoss && z.bossSecondaryRow == proj.row)
                return rowMatch && !proj.hitZombieIDs.contains(z.id) && abs(z.pos.x - proj.pos.x) < 36
            }) {
                let z = zombies[zIdx]
                let zSpec = ZombieCatalog.spec(for: z.kind)

                // Dark Ages Jester reflects physical projectiles ONLY while spinning (not biting/frozen/stunned); Nunchaku Monk reflects straight-line projectiles only!
                let canReflectThis = (z.kind == .jesterZombie) || (z.kind == .drinkingMonk && proj.arcHeight == 0)
                if proj.isReflectable && zSpec.reflectsProjectiles && canReflectThis && !z.isBiting && z.freezeTimer <= 0 && z.stunTimer <= 0 {
                    proj.isReflectedToPlants = true
                    proj.vx = -abs(proj.vx) * 1.15
                    proj.pos.x = z.pos.x - 38
                    metrics.jesterProjectilesReflected += 1
                    emit(.jesterReflect)
                    projectiles[idx] = proj
                    idx += 1
                    continue
                }

                proj.hitZombieIDs.insert(z.id)
                let impactPos = z.pos

                // Pirate Seas Seagull + Butter instant KO!
                if z.kind == .seagullZombie && proj.stuns {
                    damageZombie(at: zIdx, amount: 99999, bypassShield: true)
                } else {
                    if proj.chills || proj.freezes {
                        applyChillAndExtinguish(&zombies[zIdx], duration: 7.5, freeze: proj.freezes)
                    }
                    if proj.style == .firePea || proj.style == .plasmaPea {
                        zombies[zIdx].chillTimer = 0
                        zombies[zIdx].freezeTimer = 0
                    }
                    if proj.stuns {
                        zombies[zIdx].stunTimer = max(zombies[zIdx].stunTimer, 4.0)
                    }
                    if proj.style == .megaCitronOrb && !z.kind.isBoss && z.kind != .gargantuarPrime {
                        damageZombie(at: zIdx, amount: 99999, bypassShield: true)
                    } else {
                        damageZombie(at: zIdx, amount: proj.damage, bypassShield: false)
                    }
                }

                if proj.splashRadius > 0 {
                    let hitID = z.id
                    let sRad = proj.splashRadius
                    let sDmg = proj.damage * 0.55
                    let sChill = proj.chills
                    let sFreeze = proj.freezes
                    forEachZombieSnapshot { k in
                        if zombies[k].id != hitID && zombies[k].pos.distance(to: impactPos) <= sRad {
                            if sChill {
                                applyChillAndExtinguish(&zombies[k], duration: 6.5, freeze: sFreeze)
                            }
                            damageZombie(at: k, amount: sDmg, bypassShield: false)
                        }
                    }
                }

                proj.piercesRemaining -= 1
                if proj.piercesRemaining <= 0 {
                    projectiles.remove(at: idx)
                    continue
                }
            } else if proj.arcHeight == 0 && proj.style != .boomerang && proj.style != .rainbowPrism {
                // Straight projectile hitting Graves or Weapon Stands
                if let g = graves.first(where: { $0.coord.row == proj.row && abs($0.coord.center.x - proj.pos.x) < 32 }) {
                    damageGrave(id: g.id, amount: proj.damage)
                    projectiles.remove(at: idx)
                    continue
                }
                if let w = weaponStands.first(where: { $0.coord.row == proj.row && abs($0.coord.center.x - proj.pos.x) < 32 }) {
                    destroyWeaponStand(id: w.id, damage: proj.damage)
                    projectiles.remove(at: idx)
                    continue
                }
            } else if proj.arcHeight > 0 && proj.arcProgress >= 0.99 {
                // Lobbed projectile hit ground/grave at destination
                if let g = graves.first(where: { $0.coord.row == proj.row && abs($0.coord.center.x - proj.pos.x) < 48 }) {
                    damageGrave(id: g.id, amount: proj.damage)
                }
                projectiles.remove(at: idx)
                continue
            }

            projectiles[idx] = proj
            idx += 1
        }
    }

    // MARK: - Hazards (Lava Pool, Boss Missiles, Lightning Reed Storm Cloud)
    private func updateHazards(dt: Double) {
        var idx = 0
        while idx < hazards.count {
            hazards[idx].remaining -= dt
            hazards[idx].tickAccum += dt

            switch hazards[idx].kind {
            case .lavaPool, .dragonFireRow:
                if hazards[idx].tickAccum >= 0.25 {
                    let dmg = hazards[idx].dpsOrDamage * hazards[idx].tickAccum
                    hazards[idx].tickAccum = 0
                    let hz = hazards[idx]
                    forEachZombieSnapshot { zIdx in
                        if zombies[zIdx].row == hz.coord.row && abs(zombies[zIdx].pos.x - hz.pos.x) < 62 && zombies[zIdx].kind != .darkImp {
                            damageZombie(at: zIdx, amount: dmg, bypassShield: true)
                        }
                    }
                }
            case .lightningStormCloud:
                if let nearest = zombies.min(by: { $0.pos.distance(to: hazards[idx].pos) < $1.pos.distance(to: hazards[idx].pos) }) {
                    let dx = nearest.pos.x - hazards[idx].pos.x
                    let dy = (nearest.pos.y - 34) - hazards[idx].pos.y
                    hazards[idx].pos.x += dx * min(1.0, dt * 4.5)
                    hazards[idx].pos.y += dy * min(1.0, dt * 4.5)
                    if hazards[idx].tickAccum >= 0.22 {
                        hazards[idx].tickAccum = 0
                        if let zIdx = zombies.firstIndex(where: { $0.id == nearest.id }) {
                            addFX(.lightningChain, pos: hazards[idx].pos, endPos: zombies[zIdx].pos, row: zombies[zIdx].row, label: "", color: 0x00F5FF, duration: 0.18)
                            damageZombie(at: zIdx, amount: hazards[idx].dpsOrDamage * 0.22, bypassShield: true)
                        }
                    }
                }
            case .missileCrosshair:
                if hazards[idx].remaining <= 0 {
                    // Missile impacts target coord! If player slid their Minecart away, the plant is SAFE!!
                    let targetCoord = hazards[idx].coord
                    emit(.explosion)
                    addFX(.explosionCircle, pos: targetCoord.center, endPos: targetCoord.center, row: targetCoord.row, label: "导弹轰击!", color: 0xFF3B30, duration: 0.7)
                    if let pIdx = plants.firstIndex(where: { $0.col == targetCoord.col && $0.row == targetCoord.row }) {
                        // Plant Food active plants or Invincible cheat shrug off missiles!
                        if plants[pIdx].plantFoodTimer <= 0 && !trainer.invinciblePlants {
                            damagePlant(at: pIdx, amount: hazards[idx].dpsOrDamage)
                        }
                    }
                    // Far Future Tomorrow-tron missile destroys unshielded Power Tiles (repairable with Tile Turnip!)
                    if stage.era == .farFuture && !trainer.invinciblePlants {
                        powerTiles.removeValue(forKey: targetCoord)
                    }
                    hazards.remove(at: idx)
                    continue
                }
            }

            if hazards[idx].remaining <= 0 {
                hazards.remove(at: idx)
            } else {
                idx += 1
            }
        }
    }

    // MARK: - Zombies & 6 Era Bosses Update
    private func updateZombies(dt: Double) {
        var idx = 0
        while idx < zombies.count {
            var z = zombies[idx]
            let spec = ZombieCatalog.spec(for: z.kind)

            if z.chillTimer > 0 { z.chillTimer = max(0, z.chillTimer - dt) }
            if z.freezeTimer > 0 { z.freezeTimer = max(0, z.freezeTimer - dt) }
            if z.stunTimer > 0 { z.stunTimer = max(0, z.stunTimer - dt) }

            let immobilized = z.freezeTimer > 0 || z.stunTimer > 0
            let chillFactor = z.chillTimer > 0 ? 0.5 : 1.0

            if z.kind.isBoss {
                zombies[idx] = z
                if !immobilized {
                    updateBossBehavior(bossIndex: idx, dt: dt * chillFactor)
                }
                idx += 1
                continue
            }

            // Egypt Sandstorm rapid whirlwind delivery
            if let destX = z.sandstormTargetX {
                z.pos.x -= 360.0 * dt
                if z.pos.x <= destX {
                    z.pos.x = destX
                    z.sandstormTargetX = nil
                }
                zombies[idx] = z
                idx += 1
                continue
            }

            // Pirate Swashbuckler rope swing to col 4
            if z.isSwinging {
                z.swingProgress += dt * 0.95
                let landX = PvZ2Constants.gridOriginX + 4.45 * PvZ2Constants.cellWidth
                let rowY = PvZ2Constants.gridOriginY + (Double(z.row) + 0.5) * PvZ2Constants.cellHeight
                z.pos.x = (PvZ2Constants.gridOriginX + 7.5 * PvZ2Constants.cellWidth) * (1.0 - min(1.0, z.swingProgress)) + landX * min(1.0, z.swingProgress)
                z.pos.y = rowY - sin(min(1.0, z.swingProgress) * .pi) * 85.0
                // Tall-nut or Holographic Barrier intercepts Swashbuckler into water!
                if plants.contains(where: { ($0.kind == .tallNut && $0.row == z.row && abs($0.pos.x - z.pos.x) < 42) || ($0.holoProjectorColumnShieldHP > 0 && abs($0.pos.x - z.pos.x) < 42) }) {
                    z.isSwinging = false
                    z.pos.x += 95
                } else if z.swingProgress >= 1.0 {
                    z.isSwinging = false
                    z.pos.y = rowY
                }
                zombies[idx] = z
                checkPirateSeaDrown(zombieIndex: idx)
                if idx < zombies.count && zombies[idx].id == z.id { idx += 1 }
                continue
            }

            if !immobilized {
                // Wild West Prospector Dynamite Leap to Column 0!!
                if z.kind == .prospectorZombie && z.hasDynamiteLit && !z.walkingRightward && z.pos.x < PvZ2Constants.gridOriginX + 7.6 * PvZ2Constants.cellWidth {
                    z.dynamiteTimer -= dt * chillFactor
                    if z.dynamiteTimer <= 0 {
                        z.hasDynamiteLit = false
                        z.walkingRightward = true
                        z.pos.x = PvZ2Constants.gridOriginX + 18.0
                        addFX(.explosionCircle, pos: z.pos, endPos: z.pos, row: z.row, label: "淘金绕后!", color: 0xFF9500, duration: 0.65)
                    }
                }

                // Era Zombie Special Timers
                z.specialTimer -= dt * chillFactor
                if z.specialTimer <= 0 {
                    zombies[idx] = z
                    performZombieSpecial(zombieIndex: idx)
                    z = zombies[idx]
                }

                // Kongfu Weapon Stand Transformation!
                if z.kind == .kongfuBasic || z.kind == .monkCone {
                    if let standIdx = weaponStands.firstIndex(where: { $0.coord.row == z.row && abs($0.coord.center.x - z.pos.x) < 34 }) {
                        let standKind = weaponStands[standIdx].kind
                        weaponStands.remove(at: standIdx)
                        switch standKind {
                        case .torch:
                            z.kind = .torchMonk
                            z.hasTorchLit = true
                        case .nunchaku:
                            z.kind = .drinkingMonk
                        case .powderKeg:
                            z.kind = .powderKegZombie
                            z.hasTorchLit = true
                        case .broadsword:
                            z.kind = .monkCone
                            z.armorHP = 950
                            z.maxArmorHP = 950
                        }
                        let newSpec = ZombieCatalog.spec(for: z.kind)
                        z.hp = newSpec.baseHP
                        z.maxHP = newSpec.baseHP
                        addFX(.floatingBanner, pos: z.pos, endPos: Vec2(z.pos.x, z.pos.y - 34), row: z.row, label: "夺取兵器进化!", color: 0xFF595E, duration: 0.9)
                    }
                }

                // Check Infi-nut 5-row Holographic Forcefield Barrier!
                let blockedByHoloWall = plants.firstIndex(where: { $0.holoProjectorColumnShieldHP > 0 && abs($0.pos.x + 34 - z.pos.x) < 26 && !z.walkingRightward })
                if let holoIdx = blockedByHoloWall {
                    if !trainer.invinciblePlants {
                        plants[holoIdx].holoProjectorColumnShieldHP = max(0, plants[holoIdx].holoProjectorColumnShieldHP - spec.biteDPS * dt * chillFactor)
                    }
                } else if let bitePlantIdx = findBiteablePlantIndex(for: z, spec: spec) {
                    // Interaction with plant in lane!
                    z.isBiting = true
                    let p = plants[bitePlantIdx]
                    if p.kind == .chiliBean {
                        // Chili Bean eaten -> instant kill + stun gas behind!
                        plants.remove(at: bitePlantIdx)
                        for k in zombies.indices where zombies[k].row == z.row && zombies[k].pos.x >= z.pos.x {
                            zombies[k].stunTimer = max(zombies[k].stunTimer, 6.0)
                        }
                        damageZombie(at: idx, amount: 99999, bypassShield: true)
                        continue
                    } else if p.kind == .sunBean {
                        let mult = p.tier >= 5 ? 2.2 : 1.2
                        plants.remove(at: bitePlantIdx)
                        zombies[idx].sunBeanInfectedMultiplier = mult
                    } else if z.hasTorchLit && !trainer.invinciblePlants {
                        // Explorer / Torch Monk / Lit Powder Keg instant burn!
                        if z.kind == .powderKegZombie {
                            emit(.explosion)
                            addFX(.explosionCircle, pos: z.pos, endPos: z.pos, row: z.row, label: "火药自爆!", color: 0xFF3B30, duration: 0.7)
                            damagePlant(at: bitePlantIdx, amount: 1800)
                            damageZombie(at: idx, amount: 99999, bypassShield: true)
                            continue
                        } else {
                            damagePlant(at: bitePlantIdx, amount: 9999)
                        }
                    } else if z.kind == .mechaFootball {
                        // Far Future Mecha-Football shoves plant 1 cell leftward (respecting rails & Plant Food immunity!)
                        if !trainer.invinciblePlants && p.plantFoodTimer <= 0 {
                            if p.minecartID == nil {
                                let destCol = p.col - 1
                                if destCol < 0 {
                                    plants.remove(at: bitePlantIdx)
                                } else if plantAt(col: destCol, row: p.row) == nil && isRailTile(col: destCol, row: p.row) == nil && graveAt(col: destCol, row: p.row) == nil {
                                    plants[bitePlantIdx].col = destCol
                                    plants[bitePlantIdx].pos = GridCoord(col: destCol, row: p.row).center
                                } else {
                                    damagePlant(at: bitePlantIdx, amount: spec.biteDPS * dt * 2.0)
                                }
                            } else {
                                damagePlant(at: bitePlantIdx, amount: spec.biteDPS * dt * 2.0)
                            }
                        }
                    } else if spec.crushesOnContact && p.armorHP <= 0 && !trainer.invinciblePlants {
                        damagePlant(at: bitePlantIdx, amount: 4200 * dt)
                    } else {
                        if tickCount % 45 == 0 { emit(.zombieGroan) }
                        if p.kind == .wallNut && p.tier >= 5 {
                            z.pos.x += 3.0 * dt * 20.0
                        }
                        damagePlant(at: bitePlantIdx, amount: spec.biteDPS * dt * chillFactor)
                    }
                    zombies[idx] = z
                } else {
                    // Walk forward (or rightward if Prospector!)
                    z.isBiting = false
                    var moveSpeed = spec.speed * chillFactor
                    if z.kind == .pharaohZombie && z.armorHP <= 0 {
                        moveSpeed *= 2.15 // Pharaoh leaps out of shattered sarcophagus!
                    }
                    if z.walkingRightward {
                        z.pos.x += moveSpeed * dt
                        if z.pos.x > PvZ2Constants.logicalWidth + 24 {
                            releaseWizardCurses(wizardID: z.id)
                            zombies.remove(at: idx)
                            continue
                        }
                    } else {
                        z.pos.x -= moveSpeed * dt
                    }
                    zombies[idx] = z
                }
            } else {
                zombies[idx] = z
            }

            checkPirateSeaDrown(zombieIndex: idx)
            if idx < zombies.count && zombies[idx].id == z.id {
                // Gargantuar half-HP Imp throw
                if (z.kind == .mummyGargantuar || z.kind == .darkGargantuar) && !z.gargThrownImp && z.hp < z.maxHP * 0.5 && z.pos.x > PvZ2Constants.gridOriginX + 380 {
                    zombies[idx].gargThrownImp = true
                    let impKind: ZombieID = z.kind == .darkGargantuar ? .darkImp : .pirateImp
                    let id = spawnZombie(impKind, row: z.row)
                    if let impIdx = zombies.firstIndex(where: { $0.id == id }) {
                        zombies[impIdx].pos.x = PvZ2Constants.gridOriginX + 2.4 * PvZ2Constants.cellWidth
                    }
                }
                idx += 1
            }
        }
    }

    private func findBiteablePlantIndex(for z: ZombieInstance, spec: ZombieSpec) -> Int? {
        guard !spec.isFlying || plants.contains(where: { $0.kind == .tallNut && $0.row == z.row && abs($0.pos.x - z.pos.x) < 36 }) else {
            return plants.firstIndex(where: { $0.kind == .tallNut && $0.row == z.row && abs($0.pos.x - z.pos.x) < 36 })
        }
        return plants.firstIndex { p in
            guard p.row == z.row, !p.isHologramDown else { return false }
            let pSpec = PlantCatalog.spec(for: p.kind)
            if pSpec.isLowProfile && p.kind != .potatoMine && p.kind != .icebergLettuce && p.kind != .chiliBean && p.kind != .sunBean {
                return false // Zombies walk over Spikeweed/Spikerock/Bamboo!
            }
            return abs(p.pos.x - z.pos.x) < 34
        }
    }

    private func performZombieSpecial(zombieIndex idx: Int) {
        var z = zombies[idx]
        switch z.kind {
        case .raZombie:
            z.specialTimer = 2.6
            // Pull uncollected sun toward Ra Zombie!
            for dIdx in drops.indices where !drops[dIdx].collected && (drops[dIdx].kind == .sun || drops[dIdx].kind == .goldSun) {
                drops[dIdx].beingPulledByRaID = z.id
                let dx = z.pos.x - drops[dIdx].pos.x
                let dy = z.pos.y - drops[dIdx].pos.y
                if hypot(dx, dy) < 38 {
                    z.stolenSun += drops[dIdx].value
                    drops[dIdx].collected = true
                }
            }
        case .tombRaiser:
            z.specialTimer = 6.8
            var empty: [GridCoord] = []
            for c in 3..<8 {
                for r in 0..<5 where plantAt(col: c, row: r) == nil && graveAt(col: c, row: r) == nil && isRailTile(col: c, row: r) == nil && !isPirateWaterTile(col: c, row: r) && weaponStandAt(col: c, row: r) == nil {
                    empty.append(GridCoord(col: c, row: r))
                }
            }
            if !empty.isEmpty && graves.count < 9 {
                let c = empty[rng.nextInt(in: 0...(empty.count - 1))]
                graves.append(GraveInstance(id: allocID(), coord: c, kind: .normal))
            }
        case .impCannon:
            z.specialTimer = 6.2
            let targetCol = rng.nextInt(in: 2...4)
            let targetRow = rng.nextInt(in: 0...4)
            let id = spawnZombie(.pirateImp, row: targetRow)
            if let impIdx = zombies.firstIndex(where: { $0.id == id }) {
                zombies[impIdx].pos.x = PvZ2Constants.gridOriginX + (Double(targetCol) + 0.5) * PvZ2Constants.cellWidth
            }
        case .pirateCaptain:
            z.specialTimer = 7.5
            if let pIdx = plants.indices.first(where: { !plants[$0].isHologramDown && plants[$0].row == z.row }) {
                damagePlant(at: pIdx, amount: 160)
            }
        case .pianistZombie:
            z.specialTimer = 3.8
            for k in zombies.indices where zombies[k].id != z.id && !zombies[k].kind.isBoss && abs(zombies[k].pos.x - z.pos.x) < 260 {
                let newRow = max(0, min(4, zombies[k].row + (rng.nextDouble() < 0.5 ? -1 : 1)))
                zombies[k].row = newRow
                zombies[k].pos.y = PvZ2Constants.gridOriginY + (Double(newRow) + 0.5) * PvZ2Constants.cellHeight
            }
        case .qigongZombie:
            z.specialTimer = 6.5
            // Kongfu Qigong pull: if Resistant Radish is in this row, BLOCK IT!
            if plants.contains(where: { $0.row == z.row && $0.kind == .resistantRadish && !$0.isSheep }) {
                metrics.qigongPullsBlocked += 1
                addFX(.floatingBanner, pos: Vec2(PvZ2Constants.gridOriginX + 320, z.pos.y - 24), endPos: Vec2(PvZ2Constants.gridOriginX + 320, z.pos.y - 48), row: z.row, label: "白萝卜镇守免疫气功!", color: 0x39FF14, duration: 0.9)
            } else if !trainer.invinciblePlants {
                addFX(.qigongWave, pos: z.pos, endPos: Vec2(PvZ2Constants.gridOriginX, z.pos.y), row: z.row, label: "吸星气功!", color: 0x00F5D4, duration: 0.65)
                // Pull plants from right to left order so they step 1 cell rightward
                let rowPlantIndices = plants.indices
                    .filter { plants[$0].row == z.row && plants[$0].minecartID == nil && plants[$0].plantFoodTimer <= 0 }
                    .sorted { plants[$0].col > plants[$1].col }
                for pIdx in rowPlantIndices {
                    let nextCol = plants[pIdx].col + 1
                    if nextCol < PvZ2Constants.gridCols && plantAt(col: nextCol, row: z.row) == nil && graveAt(col: nextCol, row: z.row) == nil && isRailTile(col: nextCol, row: z.row) == nil && weaponStandAt(col: nextCol, row: z.row) == nil {
                        plants[pIdx].col = nextCol
                        plants[pIdx].pos = GridCoord(col: nextCol, row: z.row).center
                    }
                }
            }
        case .discoTron3000:
            z.specialTimer = 7.0
            for dr in [-1, 1] {
                let r = max(0, min(4, z.row + dr))
                let id = spawnZombie(.jetpackZombie, row: r)
                if let jIdx = zombies.firstIndex(where: { $0.id == id }) {
                    zombies[jIdx].pos.x = max(PvZ2Constants.gridOriginX + 300, z.pos.x - 65)
                }
            }
        case .gargantuarPrime:
            z.specialTimer = 6.8
            if !plants.isEmpty && !trainer.invinciblePlants {
                let pIdx = rng.nextInt(in: 0...(plants.count - 1))
                addFX(.laserBeamRow, pos: z.pos, endPos: plants[pIdx].pos, row: z.row, label: "", color: 0xFF2A55, duration: 0.4)
                damagePlant(at: pIdx, amount: 260)
            }
        case .wizardZombie:
            z.specialTimer = 6.2
            if !trainer.invinciblePlants,
               let pIdx = plants.indices.first(where: { !plants[$0].isSheep && !plants[$0].isHologramDown && plants[$0].plantFoodTimer <= 0 }) {
                plants[pIdx].cursedByWizardID = z.id
                metrics.sheepCursesApplied += 1
                emit(.wizardSheep)
                addFX(.floatingBanner, pos: plants[pIdx].pos, endPos: Vec2(plants[pIdx].pos.x, plants[pIdx].pos.y - 32), row: plants[pIdx].row, label: "咩~ 变羊术!", color: 0xE0AAFF, duration: 0.95)
            }
        default:
            z.specialTimer = 6.0
        }
        zombies[idx] = z
    }

    // MARK: - 6 Era Bosses Multi-Phase AI
    private func updateBossBehavior(bossIndex idx: Int, dt: Double) {
        var boss = zombies[idx]
        if boss.bossTelegraphTimer > 0 {
            boss.bossTelegraphTimer -= dt
            if boss.bossTelegraphTimer <= 0 {
                executeBossTelegraphedAttack(&boss)
            }
            zombies[idx] = boss
            return
        }

        boss.bossActionTimer -= dt
        if boss.bossActionTimer <= 0 {
            // Hop to new adjacent pair of rows occasionally
            let newTopRow = rng.nextInt(in: 0...3)
            boss.row = newTopRow
            boss.bossSecondaryRow = newTopRow + 1
            boss.pos.y = PvZ2Constants.gridOriginY + (Double(newTopRow) + 1.0) * PvZ2Constants.cellHeight
            boss.bossPendingAction = (boss.bossPendingAction + 1) % 2
            boss.bossTelegraphTimer = 2.3
            boss.bossActionTimer = 6.2
            emit(.bossWarning)

            // If War Wagon or Tomorrow-tron missile attack, place targeting crosshairs immediately!
            if (boss.kind == .bossWarWagon || boss.kind == .bossTomorrowTron) && boss.bossPendingAction == 0 {
                placeBossMissileCrosshairs()
            }
        }
        zombies[idx] = boss
    }

    private func placeBossMissileCrosshairs() {
        var targets: [GridCoord] = plants.map { GridCoord(col: $0.col, row: $0.row) }
        if targets.isEmpty {
            targets = [GridCoord(col: 2, row: 2)]
        }
        for _ in 0..<min(2, targets.count) {
            let pick = targets[rng.nextInt(in: 0...(targets.count - 1))]
            hazards.append(HazardZone(
                id: allocID(), kind: .missileCrosshair, coord: pick, pos: pick.center,
                remaining: 2.25, dpsOrDamage: 1800
            ))
        }
        bannerText = "导弹锁定！！快拖动矿车或用能量豆护盾闪避！"
        bannerTimer = 2.0
    }

    private func executeBossTelegraphedAttack(_ boss: inout ZombieInstance) {
        let rows = [boss.row, boss.bossSecondaryRow]
        switch boss.kind {
        case .bossSphinxinator:
            if boss.bossPendingAction == 0 {
                for r in rows {
                    spawnZombie(.pharaohZombie, row: r, carriesPlantFood: r == boss.row)
                }
            } else {
                executeBossTwoRowCharge(rows: rows, label: "狮身人面像重装冲锋!!")
            }
        case .bossPlankWalker:
            if boss.bossPendingAction == 0 {
                for r in [boss.row, boss.bossSecondaryRow] {
                    let id = spawnZombie(.pirateImp, row: r, carriesPlantFood: r == boss.row)
                    if let impIdx = zombies.firstIndex(where: { $0.id == id }) {
                        zombies[impIdx].pos.x = PvZ2Constants.gridOriginX + Double(rng.nextInt(in: 3...5)) * PvZ2Constants.cellWidth
                    }
                }
            } else {
                executeBossTwoRowCharge(rows: rows, label: "海盗机甲跨海冲撞!!")
            }
        case .bossWarWagon:
            if boss.bossPendingAction == 1 {
                spawnZombie(.chickenWrangler, row: boss.row, carriesPlantFood: true)
                spawnZombie(.pianistZombie, row: boss.bossSecondaryRow)
            }
        case .bossGrandmasterMech:
            for r in rows {
                let y = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                addFX(.swordWaveRow, pos: boss.pos, endPos: Vec2(PvZ2Constants.gridOriginX, y), row: r, label: "半月剑气斩!", color: 0x00F5D4, duration: 0.75)
                if !plants.contains(where: { $0.row == r && $0.kind == .resistantRadish && !$0.isSheep }) && !trainer.invinciblePlants {
                    for pIdx in plants.indices.reversed() where plants[pIdx].row == r {
                        damagePlant(at: pIdx, amount: 260)
                    }
                }
            }
            spawnZombie(.torchMonk, row: boss.row, carriesPlantFood: true)
        case .bossTomorrowTron:
            if boss.bossPendingAction == 1 {
                spawnZombie(.shieldZombie, row: boss.row, carriesPlantFood: true)
                spawnZombie(.mechaFootball, row: boss.bossSecondaryRow)
            }
        case .bossDarkDragon:
            for r in rows {
                let hc = GridCoord(col: 3, row: r)
                let y = PvZ2Constants.gridOriginY + (Double(r) + 0.5) * PvZ2Constants.cellHeight
                addFX(.fireGourdRow, pos: boss.pos, endPos: Vec2(PvZ2Constants.gridOriginX, y), row: r, label: "魔龙炼狱吐息!!", color: 0xFF3B30, duration: 0.9)
                if !trainer.invinciblePlants {
                    for pIdx in plants.indices.reversed() where plants[pIdx].row == r && plants[pIdx].plantFoodTimer <= 0 {
                        damagePlant(at: pIdx, amount: 340)
                    }
                }
                let _ = hc
            }
            spawnZombie(boss.bossPendingAction == 0 ? .jesterZombie : .wizardZombie, row: boss.row, carriesPlantFood: true)
        default:
            break
        }
    }

    private func executeBossTwoRowCharge(rows: [Int], label: String) {
        addFX(.floatingBanner, pos: Vec2(780, 220), endPos: Vec2(780, 190), row: rows[0], label: label, color: 0xFF3B30, duration: 1.1)
        guard !trainer.invinciblePlants else { return }
        for r in rows {
            // Armored Wall-nut/Tall-nut sacrifices armor to stop the Boss charge!
            if let shieldIdx = plants.indices.first(where: { plants[$0].row == r && plants[$0].armorHP > 1000 }) {
                plants[shieldIdx].armorHP = 0
                continue
            }
            for pIdx in plants.indices.reversed() where plants[pIdx].row == r && plants[pIdx].col >= 3 {
                damagePlant(at: pIdx, amount: 900)
            }
        }
    }

    private func interruptBossIfHit(inRows rows: [Int]) {
        for i in zombies.indices where zombies[i].kind.isBoss && zombies[i].bossTelegraphTimer > 0 {
            if rows.contains(zombies[i].row) || rows.contains(zombies[i].bossSecondaryRow) {
                zombies[i].bossTelegraphTimer = 0
                zombies[i].stunTimer = 3.2
                metrics.bossAttacksInterrupted += 1
                addFX(.floatingBanner, pos: zombies[i].pos, endPos: Vec2(zombies[i].pos.x, zombies[i].pos.y - 45), row: zombies[i].row, label: "能量豆打断僵王蓄力!!", color: 0xFFD60A, duration: 1.1)
            }
        }
    }

    // MARK: - Damage & Destruction Helpers
    private func applyChillAndExtinguish(_ z: inout ZombieInstance, duration: Double, freeze: Bool) {
        z.chillTimer = max(z.chillTimer, duration)
        if freeze && !z.kind.isBoss {
            z.freezeTimer = max(z.freezeTimer, min(4.5, duration * 0.5))
        }
        // Extinguishes Explorer torch, Kongfu torch, Powder Keg fuse, and Prospector dynamite!
        z.hasTorchLit = false
        z.hasDynamiteLit = false
    }

    private func checkPirateSeaDrown(zombieIndex idx: Int) {
        guard stage.era == .pirateSeas, idx < zombies.count else { return }
        let z = zombies[idx]
        let spec = ZombieCatalog.spec(for: z.kind)
        guard !z.kind.isBoss, !spec.isFlying, !z.isSwinging else { return }
        let col = Int(floor((z.pos.x - PvZ2Constants.gridOriginX) / PvZ2Constants.cellWidth))
        if col >= 5 && !stage.plankRows.contains(z.row) {
            emit(.waterSplash)
            addFX(.waterSplash, pos: z.pos, endPos: z.pos, row: z.row, label: "噗通! 落海秒杀!", color: 0x00BBF9, duration: 0.8)
            metrics.drownedInPirateSea += 1
            killZombie(at: idx)
        }
    }

    private func dealAreaDamage(center: Vec2, radius: Double, amount: Double, chill: Bool, bypassShield: Bool) {
        forEachZombieSnapshot { zIdx in
            if zombies[zIdx].pos.distance(to: center) <= radius {
                if chill {
                    applyChillAndExtinguish(&zombies[zIdx], duration: 8.0, freeze: false)
                }
                damageZombie(at: zIdx, amount: amount, bypassShield: bypassShield)
            }
        }
        for g in graves where g.coord.center.distance(to: center) <= radius {
            damageGrave(id: g.id, amount: amount)
        }
    }

    private func damageZombie(at index: Int, amount: Double, bypassShield: Bool) {
        guard index >= 0, index < zombies.count else { return }
        let effectiveAmount: Double
        if trainer.oneHitKill {
            effectiveAmount = zombies[index].kind.isBoss ? max(amount, 8500) : 999_999
        } else {
            effectiveAmount = amount
        }

        // Chicken Wrangler releases sprint Zombie Chickens on first damage!
        if zombies[index].kind == .chickenWrangler && !zombies[index].hasReleasedChickens && zombies[index].freezeTimer <= 0 {
            zombies[index].hasReleasedChickens = true
            let baseX = zombies[index].pos.x
            let baseRow = zombies[index].row
            for dr in -1...1 {
                let r = max(0, min(4, baseRow + dr))
                for k in 0..<2 {
                    let cid = spawnZombie(.zombieChicken, row: r)
                    if let cIdx = zombies.firstIndex(where: { $0.id == cid }) {
                        zombies[cIdx].pos.x = baseX - Double(k) * 20
                    }
                }
            }
        }

        // Sun Bean infected zombie leaks sun on damage!
        if zombies[index].sunBeanInfectedMultiplier > 0 {
            spawnDrop(kind: .sun, value: 25, pos: zombies[index].pos, targetY: zombies[index].pos.y + 16)
        }

        var rem = effectiveAmount
        if zombies[index].armorHP > 0 {
            let absorbed = min(zombies[index].armorHP, rem)
            zombies[index].armorHP -= absorbed
            rem -= absorbed
        }
        zombies[index].hp -= rem
        let _ = bypassShield

        if zombies[index].hp <= 0 {
            killZombie(at: index)
        }
    }

    private func killZombie(at index: Int) {
        guard index >= 0, index < zombies.count else { return }
        let dead = zombies.remove(at: index)
        metrics.zombiesDefeated += 1

        // Restore all Sheep cursed by this Wizard Zombie & re-sync their effective tier!
        if dead.kind == .wizardZombie {
            releaseWizardCurses(wizardID: dead.id)
        }

        // Return stolen Sun from Ra Zombie!
        if dead.stolenSun > 0 {
            spawnDrop(kind: .goldSun, value: dead.stolenSun, pos: dead.pos, targetY: dead.pos.y + 12)
        }

        // Drop glowing green Plant Food!
        if dead.carriesPlantFood {
            spawnDrop(kind: .plantFood, value: 1, pos: dead.pos, targetY: dead.pos.y + 10)
        }

        // Single-player generous Coins & Gems drops!
        let spec = ZombieCatalog.spec(for: dead.kind)
        if rng.nextDouble() < spec.coinDropChance {
            let isGold = rng.nextDouble() < 0.35 || dead.kind.isBoss
            spawnDrop(kind: isGold ? .goldCoin : .silverCoin, value: isGold ? 100 : 25, pos: Vec2(dead.pos.x + 12, dead.pos.y), targetY: dead.pos.y + 16)
        }
        if dead.kind.isBoss {
            zombies.removeAll() // Boss defeat clears remaining minions!
            for k in 0..<4 {
                spawnDrop(kind: .gem, value: 10, pos: Vec2(dead.pos.x + Double(k - 2) * 24, dead.pos.y), targetY: dead.pos.y + 20)
            }
        }
    }

    private func releaseWizardCurses(wizardID: Int) {
        for i in plants.indices where plants[i].cursedByWizardID == wizardID {
            plants[i].cursedByWizardID = nil
            metrics.sheepCursesRestored += 1
        }
        applyImmediateTrainerSync()
    }

    private func damagePlant(at index: Int, amount: Double) {
        guard index >= 0, index < plants.count else { return }
        if trainer.invinciblePlants || plants[index].plantFoodTimer > 0 { return }
        var rem = amount
        if plants[index].armorHP > 0 {
            let absorbed = min(plants[index].armorHP, rem)
            plants[index].armorHP -= absorbed
            rem -= absorbed
        }
        plants[index].hp -= rem
        if plants[index].hp <= 0 {
            if plants[index].kind == .infiNut {
                // Infi-nut leaves its projector intact to regenerate!
                plants[index].hp = 0
                plants[index].regenTimer = 0
            } else {
                plants.remove(at: index)
            }
        }
    }

    private func damageGrave(id: Int, amount: Double) {
        guard let idx = graves.firstIndex(where: { $0.id == id }) else { return }
        graves[idx].hp -= (trainer.oneHitKill ? 99999 : amount)
        if graves[idx].hp <= 0 {
            destroyGrave(id: id)
        }
    }

    private func destroyGrave(id: Int) {
        guard let idx = graves.firstIndex(where: { $0.id == id }) else { return }
        let removed = graves.remove(at: idx)
        switch removed.kind {
        case .sunRune:
            spawnDrop(kind: .goldSun, value: 125, pos: removed.coord.center, targetY: removed.coord.center.y + 12)
        case .plantFoodRune:
            spawnDrop(kind: .plantFood, value: 1, pos: removed.coord.center, targetY: removed.coord.center.y + 12)
        case .normal:
            if rng.nextDouble() < 0.35 {
                spawnDrop(kind: .silverCoin, value: 25, pos: removed.coord.center, targetY: removed.coord.center.y + 12)
            }
        }
    }

    private func destroyWeaponStand(id: Int, damage: Double = 9999) {
        guard let idx = weaponStands.firstIndex(where: { $0.id == id }) else { return }
        weaponStands[idx].hp -= (trainer.oneHitKill ? 99999 : damage)
        if weaponStands[idx].hp <= 0 {
            weaponStands.remove(at: idx)
        }
    }

    private func destroyWeaponStandsInArea(center: Vec2, radius: Double) {
        weaponStands.removeAll { $0.coord.center.distance(to: center) <= radius }
    }

    // MARK: - Lawn Mowers & Collectibles & Win/Loss
    private func updateMowers(dt: Double) {
        for i in mowers.indices where !mowers[i].consumed {
            if !mowers[i].triggered {
                if zombies.contains(where: { $0.row == mowers[i].row && !$0.walkingRightward && $0.pos.x <= PvZ2Constants.gridOriginX - 8 }) {
                    mowers[i].triggered = true
                    emit(.heavyCannon)
                }
            } else {
                mowers[i].x += 580.0 * dt
                let mRow = mowers[i].row
                let mX = mowers[i].x
                forEachZombieSnapshot { zIdx in
                    if zombies[zIdx].row == mRow && abs(zombies[zIdx].pos.x - mX) < 45 && !zombies[zIdx].kind.isBoss {
                        killZombie(at: zIdx)
                    }
                }
                if mowers[i].x > PvZ2Constants.logicalWidth + 60 {
                    mowers[i].consumed = true
                }
            }
        }
    }

    private func updateDropsAndFX(dt: Double) {
        var idx = 0
        while idx < drops.count {
            if drops[idx].collected {
                drops.remove(at: idx)
                continue
            }
            drops[idx].age += dt
            if let raID = drops[idx].beingPulledByRaID,
               let ra = zombies.first(where: { $0.id == raID }) {
                let dx = ra.pos.x - drops[idx].pos.x
                let dy = ra.pos.y - drops[idx].pos.y
                drops[idx].pos.x += dx * min(1.0, dt * 2.2)
                drops[idx].pos.y += dy * min(1.0, dt * 2.2)
            } else {
                if drops[idx].pos.y < drops[idx].targetY {
                    drops[idx].pos.y = min(drops[idx].targetY, drops[idx].pos.y + 115.0 * dt)
                }
                // Player-friendly single-player QoL: gently auto-magnetize drops after 3.2s so you never lose Plant Food or Coins!
                if drops[idx].age >= 3.2 {
                    let hudTarget: Vec2
                    switch drops[idx].kind {
                    case .sun, .goldSun: hudTarget = Vec2(90, 48)
                    case .plantFood: hudTarget = Vec2(360, 824)
                    default: hudTarget = Vec2(1080, 42)
                    }
                    drops[idx].pos.x += (hudTarget.x - drops[idx].pos.x) * min(1.0, dt * 7.5)
                    drops[idx].pos.y += (hudTarget.y - drops[idx].pos.y) * min(1.0, dt * 7.5)
                    if drops[idx].pos.distance(to: hudTarget) < 28 {
                        collectDrop(at: idx)
                        drops.remove(at: idx)
                        continue
                    }
                }
            }
            idx += 1
        }

        var fIdx = 0
        while fIdx < fxEvents.count {
            fxEvents[fIdx].age += dt
            if fxEvents[fIdx].age >= fxEvents[fIdx].duration {
                fxEvents.remove(at: fIdx)
            } else {
                fIdx += 1
            }
        }
    }

    private func checkBattleOutcome() {
        // Check Defeat: zombie reaches house past mower!
        if zombies.contains(where: { !$0.walkingRightward && $0.pos.x < PvZ2Constants.gridOriginX - 58 }) {
            screen = .defeat
            emit(.defeatStinger)
            return
        }

        // Check Victory: all waves spawned & zero zombies remaining!
        let allWavesDispatched = stage.isBossStage
            ? !zombies.contains(where: { $0.kind.isBoss })
            : (currentWaveIndex >= stage.waves.count - 1 && zombies.isEmpty)

        if allWavesDispatched && elapsedBattleTime > 2.0 {
            // Auto-bank remaining drops
            for i in drops.indices where !drops[i].collected {
                collectDrop(at: i)
            }
            drops.removeAll()
            awardStageVictoryRewards()
            screen = .victory
            emit(.victoryFanfare)
        }
    }

    private func awardStageVictoryRewards() {
        profile.clearedStageIDs.insert(stage.id)
        profile.coins += stage.rewardCoins
        profile.gems += stage.rewardGems
        metrics.coinsEarnedInStage += stage.rewardCoins
        metrics.gemsEarnedInStage += stage.rewardGems

        for p in stage.rewardPlants {
            profile.unlockedPlants.insert(p)
        }
        for p in stage.rewardShardPlants {
            let gain = stage.isBossStage ? 18 : 12
            profile.plantShards[p, default: 0] += gain
            metrics.shardsEarnedInStage[p, default: 0] += gain
        }
        // Mower bonus coins
        let intactMowers = mowers.filter { !$0.triggered && !$0.consumed }.count
        profile.coins += intactMowers * 100
        metrics.coinsEarnedInStage += intactMowers * 100

        // Unlock next Era if Boss defeated (or stage >= 3 unlocks next Era too for flexible exploration!)
        if stage.stageNumber >= 6, let next = WorldCampaign.nextStage(after: stage) {
            profile.unlockedEras.insert(next.era)
        }
    }

    private func addFX(_ kind: VisualFXEvent.Kind, pos: Vec2, endPos: Vec2, row: Int, label: String, color: UInt32, duration: Double) {
        if fxEvents.count < 48 {
            fxEvents.append(VisualFXEvent(
                id: allocID(), kind: kind, pos: pos, endPos: endPos, row: row,
                label: label, colorHex: color, age: 0, duration: duration
            ))
        }
    }
}
