import Foundation

public enum AutoPlayBot {
    /// Steps tactical AI decisions during automated simulations or showcase snapshots.
    public static func act(on engine: GameEngine) {
        guard engine.screen == .battle else { return }

        // 1. Collect all visible drops immediately
        for d in engine.drops where !d.collected {
            engine.collectDropsNear(d.pos, radius: 75)
        }

        // 2. Wild West / Kongfu Minecart Tactical Sliding:
        //    - First dodge any incoming Boss missile crosshair targeting a minecart!
        //    - Otherwise slide minecart to the row with the closest approaching zombie!
        for cart in engine.minecarts {
            if engine.hazards.contains(where: { $0.kind == .missileCrosshair && $0.coord.col == cart.col && $0.coord.row == cart.snappedRow }) {
                let safeRow = (cart.rowStart...cart.rowEnd).first { r in
                    !engine.hazards.contains(where: { $0.kind == .missileCrosshair && $0.coord.col == cart.col && $0.coord.row == r })
                } ?? cart.rowStart
                engine.slideMinecart(id: cart.id, toRow: safeRow)
                continue
            }
            if engine.plants.contains(where: { $0.minecartID == cart.id }) {
                if let threat = engine.zombies
                    .filter({ $0.row >= cart.rowStart && $0.row <= cart.rowEnd })
                    .min(by: { $0.pos.x < $1.pos.x }) {
                    if threat.row != cart.snappedRow {
                        engine.slideMinecart(id: cart.id, toRow: threat.row)
                    }
                }
            }
        }

        // 3. Tap ready Coconut Cannons / Fire Gourds / Magnifying Grass when zombies (or 2-row Bosses) are in lane
        for p in engine.plants where !p.isSheep {
            let hasLaneTarget = engine.zombies.contains {
                ($0.row == p.row || ($0.kind.isBoss && $0.bossSecondaryRow == p.row)) && $0.pos.x > p.pos.x
            }
            if p.kind == .coconutCannon || p.kind == .fireGourd {
                if p.armingTimer <= 0.01 && hasLaneTarget {
                    engine.tapPlantAt(col: p.col, row: p.row)
                }
            } else if p.kind == .magnifyingGrass && engine.sun >= 200 {
                if hasLaneTarget {
                    engine.tapPlantAt(col: p.col, row: p.row)
                }
            }
        }

        // 4. Plant Seeds intelligently by tactical role
        for (slotIdx, slot) in engine.seedSlots.enumerated() {
            guard engine.trainer.noSeedCooldown || slot.isReady else { continue }
            let spec = PlantCatalog.spec(for: slot.plant)
            guard engine.trainer.infiniteSun || engine.sun >= spec.sunCost else { continue }

            switch slot.plant {
            case .graveBuster:
                if let g = engine.graves.first(where: { engine.plantAt(col: $0.coord.col, row: $0.coord.row) == nil }) {
                    _ = engine.plantSeed(slotIndex: slotIdx, col: g.coord.col, row: g.coord.row)
                }
            case .powerLily:
                if engine.plantFoodCount < PvZ2Constants.maxPlantFoodSlots {
                    _ = engine.plantSeed(slotIndex: slotIdx, col: 0, row: 0)
                }
            case .tileTurnip:
                if let p = engine.plants.first(where: {
                    let c = GridCoord(col: $0.col, row: $0.row)
                    return engine.powerTiles[c] == nil && $0.minecartID == nil && ($0.kind == .laserBean || $0.kind == .citron || $0.kind == .winterMelon)
                }) {
                    _ = engine.plantSeed(slotIndex: slotIdx, col: p.col, row: p.row)
                }
            case _ where spec.role == .sunProducer:
                let sunCount = engine.plants.filter { PlantCatalog.spec(for: $0.kind).role == .sunProducer }.count
                if sunCount < 5 {
                    for t in engine.taijiTiles where engine.plantAt(col: t.coord.col, row: t.coord.row) == nil {
                        if engine.plantSeed(slotIndex: slotIdx, col: t.coord.col, row: t.coord.row) { return }
                    }
                    for r in 0..<5 {
                        if engine.plantSeed(slotIndex: slotIdx, col: 0, row: r) { return }
                    }
                }
            case .heavenlyPeach:
                // Cap healers at 2 on central support tiles so cols 1..3 remain open for heavy DPS!
                if engine.plants.filter({ $0.kind == .heavenlyPeach }).count < 2 {
                    for r in [1, 3] {
                        if engine.plantSeed(slotIndex: slotIdx, col: 3, row: r) { return }
                    }
                }
            case .torchwood:
                for r in 0..<5 where engine.plants.contains(where: { $0.row == r && ($0.kind == .peashooter || $0.kind == .repeater || $0.kind == .threepeater || $0.kind == .splitPea) }) {
                    if !engine.plants.contains(where: { $0.row == r && $0.kind == .torchwood }) {
                        if engine.plantSeed(slotIndex: slotIdx, col: 3, row: r) { return }
                    }
                }
            case .wallNut, .tallNut, .infiNut, .resistantRadish:
                for r in 0..<5 {
                    if engine.zombies.contains(where: { $0.row == r && !$0.kind.isBoss }) {
                        if engine.plantSeed(slotIndex: slotIdx, col: 4, row: r) { return }
                    }
                }
            case .springBean:
                for r in 0..<5 where !engine.stage.plankRows.contains(r) || engine.zombies.contains(where: { $0.row == r && $0.pos.x < 780 }) {
                    if engine.plantSeed(slotIndex: slotIdx, col: 4, row: r) { return }
                }
            case .potatoMine, .chiliBean, .sunBean, .icebergLettuce:
                if let targetZ = engine.zombies.first(where: { !$0.kind.isBoss && $0.pos.x < 940 }) {
                    for c in [4, 5, 3] {
                        if engine.plantSeed(slotIndex: slotIdx, col: c, row: targetZ.row) { return }
                    }
                }
            case .cherryBomb, .jalapeno, .lavaGuava, .emPeach:
                if let dense = engine.zombies.first(where: { $0.pos.x < 920 }) {
                    let c = max(1, min(6, Int((dense.pos.x - PvZ2Constants.gridOriginX) / PvZ2Constants.cellWidth)))
                    if engine.plantSeed(slotIndex: slotIdx, col: c, row: dense.row) { return }
                }
            default:
                // Offensive shooter / lobber / melee:
                // 1) Prioritize empty Minecarts!
                for cart in engine.minecarts where !engine.plants.contains(where: { $0.minecartID == cart.id }) {
                    if engine.plantSeed(slotIndex: slotIdx, col: cart.col, row: cart.snappedRow) { return }
                }
                // 2) Prioritize empty Kongfu Taiji tiles or Far Future Power Tiles!
                for t in engine.taijiTiles where engine.plantAt(col: t.coord.col, row: t.coord.row) == nil {
                    if engine.plantSeed(slotIndex: slotIdx, col: t.coord.col, row: t.coord.row) { return }
                }
                for (ptCoord, _) in engine.powerTiles where engine.plantAt(col: ptCoord.col, row: ptCoord.row) == nil {
                    if engine.plantSeed(slotIndex: slotIdx, col: ptCoord.col, row: ptCoord.row) { return }
                }
                // 3) Standard columns matching active zombie rows (guarantee every row has a defender, while keeping cols 2..3 open for heavy Boss-killers!)
                let hasBoss = engine.zombies.contains(where: { $0.kind.isBoss }) || engine.stage.isBossStage
                let isMelee = (slot.plant == .bonkChoy || slot.plant == .snapdragon || slot.plant == .spikeweed || slot.plant == .spikerock || slot.plant == .bambooShoot)
                let isCheapFiller = (hasBoss && !isMelee && spec.sunCost <= 100 && engine.seedSlots.contains(where: { PlantCatalog.spec(for: $0.plant).sunCost >= 200 }))
                let targetCols = isMelee ? [3, 4] : (isCheapFiller ? [1] : [1, 2, 3])
                let orderedRows = (0..<5).sorted { rA, rB in
                    let zA = engine.zombies.contains { $0.row == rA || ($0.kind.isBoss && $0.bossSecondaryRow == rA) } ? 0 : 1
                    let zB = engine.zombies.contains { $0.row == rB || ($0.kind.isBoss && $0.bossSecondaryRow == rB) } ? 0 : 1
                    if zA != zB { return zA < zB }
                    let pA = engine.plants.filter { $0.row == rA && PlantCatalog.spec(for: $0.kind).role != .sunProducer }.count
                    let pB = engine.plants.filter { $0.row == rB && PlantCatalog.spec(for: $0.kind).role != .sunProducer }.count
                    return pA < pB
                }
                for r in orderedRows {
                    for c in targetCols {
                        if engine.plantSeed(slotIndex: slotIdx, col: c, row: r) { return }
                    }
                }
            }
        }

        // 4b. Emergency single-player coin Power-Ups (Zap reflectors if stuck, Tactical Cuke on deep breach)!
        if let reflector = engine.zombies.first(where: { ZombieCatalog.spec(for: $0.kind).reflectsProjectiles && $0.pos.x < PvZ2Constants.gridOriginX + 420 }) {
            if engine.plantFoodCount > 0,
               let bypasser = engine.plants.first(where: {
                   !$0.isSheep && $0.plantFoodTimer <= 0.05 && ($0.kind == .laserBean || $0.kind == .lightningReed || $0.kind == .winterMelon || $0.kind == .melonPult || $0.kind == .cabbagePult || $0.kind == .kernelPult || $0.kind == .fireGourd || $0.kind == .snapdragon)
               }) {
                _ = engine.feedPlantFoodAt(col: bypasser.col, row: bypasser.row)
            } else if engine.activePowerUp == nil && engine.profile.coins >= PowerUpKind.powerZap.coinCost {
                if engine.activateTacticalPowerUp(.powerZap) {
                    engine.applyActivePowerUp(at: reflector.pos)
                }
            } else if engine.activePowerUp == .powerZap {
                engine.applyActivePowerUp(at: reflector.pos)
            }
        }
        if engine.zombies.contains(where: { !$0.kind.isBoss && $0.pos.x < PvZ2Constants.gridOriginX + 110 }) {
            if engine.profile.coins >= PowerUpKind.tacticalCuke.coinCost {
                _ = engine.activateTacticalPowerUp(.tacticalCuke)
            }
        }
        if engine.plantFoodCount == 0 && engine.zombies.contains(where: { $0.kind.isBoss }) && engine.profile.coins >= 2000 {
            _ = engine.buyPlantFoodWithCoins()
        }

        // 5. Trigger Plant Food on Power-Tiled offensive plants or aligned Boss-hitters!
        if engine.plantFoodCount > 0 && (engine.zombies.count >= 3 || engine.zombies.contains(where: { $0.kind.isBoss && ($0.bossTelegraphTimer > 0 || engine.plantFoodCount >= 2) })) {
            if let tiledPlant = engine.plants.first(where: {
                !$0.isSheep && PlantCatalog.spec(for: $0.kind).role != .sunProducer && engine.powerTiles[GridCoord(col: $0.col, row: $0.row)] != nil
            }) {
                _ = engine.feedPlantFoodAt(col: tiledPlant.col, row: tiledPlant.row)
            } else if let boss = engine.zombies.first(where: { $0.kind.isBoss }),
                      let alignedBossHitter = engine.plants.first(where: {
                          guard !$0.isSheep && $0.plantFoodTimer <= 0.05 else { return false }
                          let isGlobalUlt = ($0.kind == .winterMelon || $0.kind == .melonPult || $0.kind == .cabbagePult || $0.kind == .kernelPult || $0.kind == .threepeater)
                          let inBossLane = ($0.row == boss.row || $0.row == boss.bossSecondaryRow)
                          let isRowUlt = ($0.kind == .laserBean || $0.kind == .coconutCannon || $0.kind == .fireGourd || $0.kind == .citron || $0.kind == .repeater || $0.kind == .bloomerang || $0.kind == .peashooter)
                          return isGlobalUlt || (inBossLane && isRowUlt)
                      }) {
                _ = engine.feedPlantFoodAt(col: alignedBossHitter.col, row: alignedBossHitter.row)
            } else if let bossHitter = engine.plants.first(where: {
                !$0.isSheep && $0.plantFoodTimer <= 0.05 && ($0.kind == .laserBean || $0.kind == .winterMelon || $0.kind == .melonPult || $0.kind == .cabbagePult || $0.kind == .kernelPult || $0.kind == .coconutCannon || $0.kind == .fireGourd || $0.kind == .citron || $0.kind == .threepeater || $0.kind == .repeater)
            }) {
                _ = engine.feedPlantFoodAt(col: bossHitter.col, row: bossHitter.row)
            } else if let strongPlant = engine.plants.first(where: {
                !$0.isSheep && $0.plantFoodTimer <= 0.05 && ($0.kind == .bloomerang || $0.kind == .lightningReed || $0.kind == .snapdragon || $0.kind == .bonkChoy || $0.kind == .peashooter)
            }) {
                _ = engine.feedPlantFoodAt(col: strongPlant.col, row: strongPlant.row)
            }
        }
    }
}
