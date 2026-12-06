import Foundation
import MarioCore

// MARK: - Level Verification Report

public struct LevelVerificationReport: Sendable, Codable, Equatable {
    public let levelCode: String
    public let title: String
    public let theme: String
    public let widthCols: Int
    public let enemyCount: Int
    public let pipeCount: Int
    public let subAreaCount: Int
    public let maxTraversableGap: Int
    public let hasValidGoal: Bool
    public let passed: Bool
    public let issues: [String]

    public init(
        levelCode: String,
        title: String,
        theme: String,
        widthCols: Int,
        enemyCount: Int,
        pipeCount: Int,
        subAreaCount: Int,
        maxTraversableGap: Int,
        hasValidGoal: Bool,
        passed: Bool,
        issues: [String]
    ) {
        self.levelCode = levelCode
        self.title = title
        self.theme = theme
        self.widthCols = widthCols
        self.enemyCount = enemyCount
        self.pipeCount = pipeCount
        self.subAreaCount = subAreaCount
        self.maxTraversableGap = maxTraversableGap
        self.hasValidGoal = hasValidGoal
        self.passed = passed
        self.issues = issues
    }
}

// MARK: - 32-Level Master Registry

public enum MarioLevelRegistry {
    private static let cachedLevels: [LevelDefinition] = {
        let combined = World1And2Levels.all() + World3To5Levels.all() + World6To8Levels.all()
        var uniqueByID: [LevelID: LevelDefinition] = [:]
        uniqueByID.reserveCapacity(32)
        for lvl in combined {
            if uniqueByID[lvl.id] == nil {
                uniqueByID[lvl.id] = lvl
            }
        }
        return uniqueByID.values.sorted { $0.id < $1.id }
    }()

    private static let cachedMap: [LevelID: LevelDefinition] = {
        var map: [LevelID: LevelDefinition] = [:]
        map.reserveCapacity(cachedLevels.count)
        for lvl in cachedLevels {
            map[lvl.id] = lvl
        }
        return map
    }()

    private static let stageTitlesByID: [LevelID: String] = [
        .w1_1: "GREEN HILLS",
        .w1_2: "WARP CAVERN",
        .w1_3: "TREETOP HEIGHTS",
        .w1_4: "BOWSER CASTLE 1",
        .w2_1: "SPRING MEADOW",
        .w2_2: "CORAL REEF",
        .w2_3: "CHEEP BRIDGE",
        .w2_4: "BOWSER CASTLE 2",
        .w3_1: "STARLIGHT NIGHT",
        .w3_2: "KOOPA PARADE",
        .w3_3: "NIGHT LIFTS",
        .w3_4: "BOWSER CASTLE 3",
        .w4_1: "LAKITU PLAINS",
        .w4_2: "WARP UNDERGROUND",
        .w4_3: "MUSHROOM SKY",
        .w4_4: "MAZE CASTLE 4",
        .w5_1: "SNOWY OUTPOST",
        .w5_2: "HAMMER PASS",
        .w5_3: "BULLET RIDGE",
        .w5_4: "BOWSER CASTLE 5",
        .w6_1: "MIDNIGHT LAKITU",
        .w6_2: "PIPE LABYRINTH",
        .w6_3: "FROST BRIDGES",
        .w6_4: "BOWSER CASTLE 6",
        .w7_1: "CANNON VALLEY",
        .w7_2: "DEEP SEA TRENCH",
        .w7_3: "CHEEP BRIDGE 2",
        .w7_4: "MAZE CASTLE 7",
        .w8_1: "DARK LAND RUN",
        .w8_2: "CANNON GAUNTLET",
        .w8_3: "HAMMER FORTRESS",
        .w8_4: "FINAL CASTLE"
    ]

    public static func themeMetadata(for theme: LevelTheme) -> (category: String, labelEN: String, labelZH: String) {
        switch theme {
        case .underground:
            return ("underground", "UNDERGROUND", "地下")
        case .underwater:
            return ("underwater", "UNDERWATER", "水下")
        case .castle:
            return ("castle", "CASTLE", "城堡")
        case .overworld, .overworldNight, .athletic, .athleticNight, .snow, .snowNight:
            return ("overworld", "OVERWORLD", "地上")
        }
    }

    public static let stageCatalogEntries: [StageCatalogEntry] = LevelID.all32.map { id in
        let def = cachedMap[id]
        let theme = def?.theme ?? .overworld
        let meta = themeMetadata(for: theme)
        let title = stageTitlesByID[id] ?? def?.title ?? "WORLD \(id.code)"
        return StageCatalogEntry(
            levelID: id,
            code: id.code,
            title: title,
            theme: theme,
            themeCategory: meta.category,
            themeLabelEN: meta.labelEN,
            themeLabelZH: meta.labelZH
        )
    }

    private static let cachedStageEntriesByID: [LevelID: StageCatalogEntry] = {
        var map: [LevelID: StageCatalogEntry] = [:]
        map.reserveCapacity(stageCatalogEntries.count)
        for entry in stageCatalogEntries {
            map[entry.levelID] = entry
        }
        return map
    }()

    public static func allLevels() -> [LevelDefinition] {
        cachedLevels
    }

    public static func levelMap() -> [LevelID: LevelDefinition] {
        cachedMap
    }

    public static func level(for id: LevelID) -> LevelDefinition {
        if let found = cachedMap[id] {
            return found
        }
        return cachedLevels.first ?? LevelBuilder(id: id, theme: .overworld, scenery: .hillsAndClouds).build()
    }

    public static func stageEntry(for id: LevelID) -> StageCatalogEntry {
        if let found = cachedStageEntriesByID[id] {
            return found
        }
        let def = level(for: id)
        let meta = themeMetadata(for: def.theme)
        return StageCatalogEntry(
            levelID: id,
            code: id.code,
            title: stageTitlesByID[id] ?? def.title,
            theme: def.theme,
            themeCategory: meta.category,
            themeLabelEN: meta.labelEN,
            themeLabelZH: meta.labelZH
        )
    }

    public static func stageEntry(code: String) -> StageCatalogEntry? {
        guard let id = LevelID(code: code) else { return nil }
        return stageEntry(for: id)
    }

    public static func nextLevel(after id: LevelID) -> LevelID? {
        id.next
    }

    public static func previousLevel(before id: LevelID) -> LevelID? {
        id.previous
    }
}

// MARK: - Topological & Playability Verifier

public enum LevelVerifier {
    /// Maximum raw gap (in 16px columns) Mario can clear with a full sprint jump on flat terrain.
    private static let maxRunningJumpGapCols: Int = 11
    /// Maximum gap clearable when assisted by a Jumpspring right before the chasm.
    private static let maxSpringAssistedGapCols: Int = 18
    /// Maximum seabed pit width in underwater levels where Mario swims freely.
    private static let maxUnderwaterPitCols: Int = 28

    public static func verify(_ level: LevelDefinition) -> LevelVerificationReport {
        var issues: [String] = []

        // 1. Grid dimensions & buffer integrity
        if level.heightRows != NESConstants.visibleRows {
            issues.append("Invalid heightRows \(level.heightRows) (expected \(NESConstants.visibleRows))")
        }
        if level.widthCols < 64 {
            issues.append("Level widthCols \(level.widthCols) is too short (< 64 cols)")
        }
        let expectedTileCount = level.widthCols * level.heightRows
        if level.tiles.count != expectedTileCount {
            issues.append("Tile buffer count \(level.tiles.count) != \(level.widthCols)x\(level.heightRows) (\(expectedTileCount))")
        }
        if level.timeLimit < 100 || level.timeLimit > 999 {
            issues.append("Invalid timeLimit \(level.timeLimit)")
        }

        // 2. Spawn safety check (not embedded in solid wall, not suspended over bottomless death pit)
        let startC = Int(level.startCol.rounded(.down))
        let startR = Int(level.startRow.rounded(.down))
        if startC < 0 || startC >= level.widthCols || startR < 0 || startR >= level.heightRows {
            issues.append("Start coordinate (\(level.startCol), \(level.startRow)) out of bounds")
        } else if level.tiles.count == expectedTileCount {
            if level.tileAt(col: startC, row: startR).isSolidFromTopAndSides {
                issues.append("Start cell (\(startC), \(startR)) is blocked by solid tile \(level.tileAt(col: startC, row: startR))")
            }
            if startR > 0 && level.tileAt(col: startC, row: startR - 1).isSolidFromTopAndSides {
                issues.append("Headroom cell (\(startC), \(startR - 1)) above spawn is blocked by solid tile")
            }
            if level.theme != .underwater {
                var hasSpawnFooting = false
                if startR + 1 < level.heightRows {
                    for r in (startR + 1)..<level.heightRows {
                        if level.tileAt(col: startC, row: r).isSolidFromTopAndSides {
                            hasSpawnFooting = true
                            break
                        }
                    }
                }
                if !hasSpawnFooting {
                    for plat in level.platforms {
                        let pStart = Int(plat.col.rounded(.down))
                        let pEnd = pStart + max(1, plat.widthSegments) - 1
                        if (pStart...pEnd).contains(startC) && plat.row >= Double(startR) {
                            hasSpawnFooting = true
                            break
                        }
                    }
                }
                if !hasSpawnFooting {
                    issues.append("No solid ground or platform beneath spawn column \(startC)")
                }
            }
        }

        // 3. Goal & Stage-Type Contract Verification
        let hasValidGoal = validateGoal(for: level, issues: &issues)

        // 4. PipeTriggers, SubAreas & MazeCheckpoints Validation
        let bypassedCols = validatePipesSubAreasAndMazes(for: level, issues: &issues)

        // 5. Traversable Chasm / Gap Analysis (Forward + Reverse Backtrack Symmetry)
        let maxGap = analyzeTraversableGaps(
            for: level,
            bypassedCols: bypassedCols,
            issues: &issues
        )

        // 6. Bidirectional Backtracking Safety (Left-Boundary Footing & Mid-Stage One-Way Cliff Guards)
        validateBidirectionalBacktracking(
            for: level,
            bypassedCols: bypassedCols,
            issues: &issues
        )

        let passed = hasValidGoal && issues.isEmpty
        return LevelVerificationReport(
            levelCode: level.id.code,
            title: level.title,
            theme: level.theme.rawValue,
            widthCols: level.widthCols,
            enemyCount: level.enemies.count,
            pipeCount: level.pipes.count,
            subAreaCount: level.subAreas.count,
            maxTraversableGap: maxGap,
            hasValidGoal: hasValidGoal,
            passed: passed,
            issues: issues
        )
    }

    public static func verifyAll() -> [LevelVerificationReport] {
        let levels = MarioLevelRegistry.allLevels()
        let byID = Dictionary(levels.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        // Fingerprint check to guard against copy-pasted duplicate placeholder stages
        var seenFingerprints: [String: LevelID] = [:]
        var duplicateNotes: [LevelID: String] = [:]
        for lvl in levels {
            let fp = layoutFingerprint(for: lvl)
            if let earlierID = seenFingerprints[fp] {
                duplicateNotes[lvl.id] = "Identical tile/enemy layout to \(earlierID.code)"
            } else {
                seenFingerprints[fp] = lvl.id
            }
        }

        var reports: [LevelVerificationReport] = []
        reports.reserveCapacity(LevelID.all32.count)

        for expectedID in LevelID.all32 {
            guard let lvl = byID[expectedID] else {
                reports.append(
                    LevelVerificationReport(
                        levelCode: expectedID.code,
                        title: "WORLD \(expectedID.code)",
                        theme: "missing",
                        widthCols: 0,
                        enemyCount: 0,
                        pipeCount: 0,
                        subAreaCount: 0,
                        maxTraversableGap: 0,
                        hasValidGoal: false,
                        passed: false,
                        issues: ["Missing level \(expectedID.code) in MarioLevelRegistry"]
                    )
                )
                continue
            }

            let base = verify(lvl)
            if let dupIssue = duplicateNotes[expectedID] {
                var mergedIssues = base.issues
                mergedIssues.append(dupIssue)
                reports.append(
                    LevelVerificationReport(
                        levelCode: base.levelCode,
                        title: base.title,
                        theme: base.theme,
                        widthCols: base.widthCols,
                        enemyCount: base.enemyCount,
                        pipeCount: base.pipeCount,
                        subAreaCount: base.subAreaCount,
                        maxTraversableGap: base.maxTraversableGap,
                        hasValidGoal: base.hasValidGoal,
                        passed: false,
                        issues: mergedIssues
                    )
                )
            } else {
                reports.append(base)
            }
        }

        return reports
    }

    // MARK: - Internal Validators

    private static func validateGoal(for level: LevelDefinition, issues: inout [String]) -> Bool {
        let expectedCount = level.widthCols * level.heightRows
        let hasValidGrid = (level.tiles.count == expectedCount && level.widthCols > 0 && level.heightRows > 0)

        if level.id.stage == 4 {
            guard let axeCol = level.axeCol else {
                issues.append("Castle stage \(level.id.code) is missing axeCol")
                return false
            }
            if axeCol <= Int(level.startCol) || axeCol >= level.widthCols {
                issues.append("Castle stage \(level.id.code) has out-of-bounds axeCol \(axeCol)")
                return false
            }
            if hasValidGrid {
                var foundAxeTile = false
                for r in 0..<level.heightRows {
                    if level.tileAt(col: axeCol, row: r) == .axe {
                        foundAxeTile = true
                        break
                    }
                }
                if !foundAxeTile {
                    issues.append("Castle stage \(level.id.code) has no .axe tile at column \(axeCol)")
                }

                var foundBridge = false
                let bridgeScanStart = max(0, axeCol - 20)
                for c in bridgeScanStart..<axeCol {
                    for r in 0..<level.heightRows {
                        if level.tileAt(col: c, row: r) == .bowserBridge {
                            foundBridge = true
                            break
                        }
                    }
                    if foundBridge { break }
                }
                if !foundBridge {
                    issues.append("Castle stage \(level.id.code) is missing .bowserBridge before axeCol \(axeCol)")
                }
            }

            let hasBowser = level.enemies.contains { $0.kind == .bowser }
            if !hasBowser {
                issues.append("Castle stage \(level.id.code) is missing .bowser enemy spawn")
            }

            if level.id == .w8_4 {
                let hasPrincess = level.enemies.contains { $0.kind == .princess }
                if !hasPrincess {
                    issues.append("Final castle 8-4 must spawn .princess")
                }
            } else {
                let hasRetainer = level.enemies.contains { $0.kind == .toad || $0.kind == .princess }
                if !hasRetainer {
                    issues.append("Castle stage \(level.id.code) is missing .toad NPC spawn")
                }
            }
            return level.axeCol != nil && hasBowser
        } else {
            let hasFlagAndCastle: Bool = {
                guard let flagCol = level.flagpoleCol, let castleCol = level.castleCol else {
                    return false
                }
                if flagCol <= Int(level.startCol) || flagCol >= level.widthCols {
                    issues.append("flagpoleCol \(flagCol) is out of valid bounds")
                    return false
                }
                if castleCol <= flagCol || castleCol >= level.widthCols {
                    issues.append("castleCol \(castleCol) must be > flagpoleCol \(flagCol) and < widthCols \(level.widthCols)")
                    return false
                }
                return true
            }()

            let hasExitPipeGoal = level.pipes.contains { $0.exitLevel != nil || $0.warpWorld != nil } ||
                level.subAreas.contains { sub in sub.pipes.contains { $0.exitLevel != nil || $0.warpWorld != nil } }

            if !hasFlagAndCastle && !hasExitPipeGoal {
                issues.append("Stage \(level.id.code) is missing flagpoleCol/castleCol or exit warp pipe")
                return false
            }
            return true
        }
    }

    private static func validatePipesSubAreasAndMazes(
        for level: LevelDefinition,
        issues: inout [String]
    ) -> IndexSet {
        var bypassedCols = IndexSet()
        let subMap = Dictionary(level.subAreas.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        if level.subAreas.count != subMap.count {
            issues.append("Duplicate SubAreaDefinition IDs in \(level.id.code)")
        }

        if let vineSubID = level.vineSubAreaID, subMap[vineSubID] == nil {
            issues.append("vineSubAreaID \(vineSubID) does not match any subArea in \(level.id.code)")
        }

        for pipe in level.pipes {
            if pipe.col < 0 || pipe.col >= level.widthCols || pipe.row < 0 || pipe.row >= level.heightRows {
                issues.append("PipeTrigger at (\(pipe.col), \(pipe.row)) is out of main level bounds")
                continue
            }
            if let warpW = pipe.warpWorld, !(1...8).contains(warpW) {
                issues.append("PipeTrigger at col \(pipe.col) has invalid warpWorld \(warpW)")
            }
            if pipe.entryDirection == .down {
                let t = level.tileAt(col: pipe.col, row: pipe.row)
                if t != .pipeTopLeft && t != .pipeTopRight {
                    issues.append("Down-entering PipeTrigger at (\(pipe.col), \(pipe.row)) is misaligned with pipeTop tiles (\(t))")
                }
                let leftCol = (t == .pipeTopRight) ? max(0, pipe.col - 1) : pipe.col
                let rightCol = min(level.widthCols - 1, leftCol + 1)
                if pipe.row < 2 {
                    issues.append("Down-entering PipeTrigger at (\(pipe.col), \(pipe.row)) lacks vertical headroom")
                } else {
                    for c in [leftCol, rightCol] {
                        for hr in (pipe.row - 2)...(pipe.row - 1) where hr >= 0 {
                            if level.tileAt(col: c, row: hr).isSolidFromTopAndSides {
                                issues.append("Down-entering PipeTrigger at (\(pipe.col), \(pipe.row)) has blocked 32px Super Mario headroom at (\(c), \(hr))")
                            }
                        }
                    }
                }
            } else if pipe.entryDirection == .right {
                let t0 = level.tileAt(col: pipe.col, row: pipe.row)
                let t1 = level.tileAt(col: min(level.widthCols - 1, pipe.col + 1), row: pipe.row)
                let validMouth = (t0 == .sidePipeTopLeft || t0 == .sidePipeBottomLeft || t1 == .sidePipeTopLeft || t1 == .sidePipeBottomLeft)
                if !validMouth {
                    issues.append("Right-entering PipeTrigger at (\(pipe.col), \(pipe.row)) is misaligned with sidePipe tiles")
                }
                if pipe.col > 0 && level.tileAt(col: pipe.col - 1, row: pipe.row).isSolidFromTopAndSides &&
                   level.tileAt(col: pipe.col - 1, row: min(level.heightRows - 1, pipe.row + 1)).isSolidFromTopAndSides {
                    issues.append("Right-entering PipeTrigger mouth at (\(pipe.col), \(pipe.row)) is sealed shut at col \(pipe.col - 1)")
                }
            }
            if let destSubID = pipe.destinationSubArea {
                guard let sub = subMap[destSubID] else {
                    issues.append("PipeTrigger at col \(pipe.col) references missing subArea \(destSubID)")
                    continue
                }
                let exC = Int(pipe.exitCol.rounded(.down))
                let exR = Int(pipe.exitRow.rounded(.down))
                if exC < 0 || exC >= sub.widthCols || exR < 0 || exR >= sub.heightRows {
                    issues.append("PipeTrigger at col \(pipe.col) has out-of-bounds subArea \(destSubID) exit (\(pipe.exitCol), \(pipe.exitRow))")
                }
                // If sub-area returns forward in main level, record optional pipe-transit span when entry is mandatory right/down exit
                for retPipe in sub.pipes where retPipe.destinationSubArea == nil && retPipe.exitLevel == nil && retPipe.warpWorld == nil {
                    let mainExitCol = Int(retPipe.exitCol.rounded(.down))
                    if pipe.entryDirection == .right && mainExitCol > pipe.col + 2 {
                        let lo = max(0, pipe.col + 1)
                        let hi = min(level.widthCols - 1, mainExitCol - 1)
                        if lo <= hi {
                            bypassedCols.insert(integersIn: lo...hi)
                        }
                    }
                }
            } else if pipe.exitLevel == nil && pipe.warpWorld == nil {
                let exC = Int(pipe.exitCol.rounded(.down))
                let exR = Int(pipe.exitRow.rounded(.down))
                if exC < 0 || exC >= level.widthCols || exR < 0 || exR >= level.heightRows {
                    issues.append("Intra-level PipeTrigger at col \(pipe.col) has out-of-bounds target (\(pipe.exitCol), \(pipe.exitRow))")
                } else {
                    if !hasSafeFootingInMain(level: level, col: exC, fromRow: exR) {
                        issues.append("Intra-level PipeTrigger target (\(pipe.exitCol), \(pipe.exitRow)) lacks safe non-lava footing")
                    }
                    if pipe.entryDirection == .right && exC > pipe.col + 2 {
                        let lo = max(0, pipe.col + 1)
                        let hi = min(level.widthCols - 1, exC - 1)
                        if lo <= hi {
                            bypassedCols.insert(integersIn: lo...hi)
                        }
                        // Underwater cavern -> surface flagpole exit must have a full-height dividing wall preventing leftward backtrack clipping
                        if level.theme == .underwater {
                            let hasSealingWall = (lo...hi).contains { wc in
                                (2...12).allSatisfy { wr in level.tileAt(col: wc, row: wr).isSolidFromTopAndSides }
                            }
                            if !hasSealingWall {
                                issues.append("Underwater surface exit pipe at col \(pipe.col) -> \(exC) lacks full-height dividing wall for bidirectional camera")
                            }
                        }
                    }
                }
            }
        }

        for sub in level.subAreas {
            if sub.heightRows != NESConstants.visibleRows {
                issues.append("SubArea \(sub.id) has invalid heightRows \(sub.heightRows)")
            }
            if sub.widthCols < 16 || sub.tiles.count != sub.widthCols * sub.heightRows {
                issues.append("SubArea \(sub.id) has invalid grid size \(sub.widthCols)x\(sub.heightRows) (tiles=\(sub.tiles.count))")
            }
            if sub.pipes.isEmpty && sub.fallExitCol == nil {
                issues.append("SubArea \(sub.id) has neither exit PipeTrigger nor fallExitCol")
            }
            let subStartC = Int(sub.startCol.rounded(.down))
            let subStartR = Int(sub.startRow.rounded(.down))
            if subStartC < 0 || subStartC >= sub.widthCols || subStartR < 0 || subStartR >= sub.heightRows {
                issues.append("SubArea \(sub.id) start (\(sub.startCol), \(sub.startRow)) is out of bounds")
            } else if sub.tiles.count == sub.widthCols * sub.heightRows {
                let st = sub.tiles[subStartR * sub.widthCols + subStartC]
                if st.isSolidFromTopAndSides {
                    issues.append("SubArea \(sub.id) start (\(subStartC), \(subStartR)) is embedded in solid tile \(st)")
                }
            }
            if let fallCol = sub.fallExitCol {
                let fc = Int(fallCol.rounded(.down))
                if fc < 0 || fc >= level.widthCols {
                    issues.append("SubArea \(sub.id) has out-of-bounds fallExitCol \(fallCol)")
                } else {
                    if !hasSafeFootingInMain(level: level, col: fc, fromRow: 2) {
                        issues.append("SubArea \(sub.id) fallExitCol \(fallCol) drops into pit or lava")
                    }
                    let hitsPiranha = level.enemies.contains {
                        $0.kind == .piranhaPlant && abs($0.col - fallCol) <= 1.2
                    }
                    if hitsPiranha {
                        issues.append("SubArea \(sub.id) fallExitCol \(fallCol) drops directly onto a Piranha Plant")
                    }
                }
            }
            for sp in sub.pipes {
                if sp.col < 0 || sp.col >= sub.widthCols || sp.row < 0 || sp.row >= sub.heightRows {
                    issues.append("SubArea \(sub.id) PipeTrigger (\(sp.col), \(sp.row)) is out of bounds")
                } else if sub.tiles.count == sub.widthCols * sub.heightRows {
                    if sp.entryDirection == .down {
                        let st = sub.tiles[sp.row * sub.widthCols + sp.col]
                        if st != .pipeTopLeft && st != .pipeTopRight {
                            issues.append("SubArea \(sub.id) down PipeTrigger (\(sp.col), \(sp.row)) is misaligned with pipeTop tiles")
                        }
                    } else if sp.entryDirection == .right {
                        let st0 = sub.tiles[sp.row * sub.widthCols + sp.col]
                        let st1 = sub.tiles[sp.row * sub.widthCols + min(sub.widthCols - 1, sp.col + 1)]
                        let ok = (st0 == .sidePipeTopLeft || st0 == .sidePipeBottomLeft || st1 == .sidePipeTopLeft || st1 == .sidePipeBottomLeft)
                        if !ok {
                            issues.append("SubArea \(sub.id) right PipeTrigger (\(sp.col), \(sp.row)) is misaligned with sidePipe tiles")
                        }
                    }
                }
                if let nestedSub = sp.destinationSubArea {
                    if subMap[nestedSub] == nil {
                        issues.append("SubArea \(sub.id) PipeTrigger references missing subArea \(nestedSub)")
                    }
                } else if sp.exitLevel == nil && sp.warpWorld == nil {
                    let exC = Int(sp.exitCol.rounded(.down))
                    let exR = Int(sp.exitRow.rounded(.down))
                    if exC < 0 || exC >= level.widthCols || exR < 0 || exR >= level.heightRows {
                        issues.append("SubArea \(sub.id) return PipeTrigger target (\(sp.exitCol), \(sp.exitRow)) is out of main bounds")
                    } else if !hasSafeFootingInMain(level: level, col: exC, fromRow: exR) {
                        issues.append("SubArea \(sub.id) return PipeTrigger target (\(sp.exitCol), \(sp.exitRow)) lacks safe footing in main level")
                    }
                }
            }
        }

        for cp in level.mazeCheckpoints {
            if cp.checkCol <= 0 || cp.checkCol >= level.widthCols {
                issues.append("MazeCheckpoint checkCol \(cp.checkCol) out of bounds")
                continue
            }
            if cp.loopBackCol < 0 || cp.loopBackCol >= cp.checkCol {
                issues.append("MazeCheckpoint loopBackCol \(cp.loopBackCol) must be in 0..<\(cp.checkCol)")
            } else if !hasSafeFootingInMain(level: level, col: cp.loopBackCol, fromRow: 2) {
                issues.append("MazeCheckpoint loopBackCol \(cp.loopBackCol) lacks safe non-lava footing")
            }
            if cp.minRow < 0 || cp.maxRow >= level.heightRows || cp.minRow > cp.maxRow {
                issues.append("MazeCheckpoint row window \(cp.minRow)...\(cp.maxRow) is invalid")
            } else if cp.maxRow >= 3 {
                // Corridor-selection maze checkpoint (e.g. 4-4, 7-4): verify target row band has a standable corridor floor
                let hasPassableCorridor = (cp.minRow...cp.maxRow).contains { r in
                    !level.tileAt(col: cp.checkCol, row: r).isSolidFromTopAndSides &&
                    r + 1 < level.heightRows &&
                    level.tileAt(col: cp.checkCol, row: r + 1).isSolidFromTopAndSides
                }
                if !hasPassableCorridor {
                    issues.append("MazeCheckpoint at col \(cp.checkCol) (\(cp.minRow)...\(cp.maxRow)) has no standable corridor floor")
                }
            }
        }

        return bypassedCols
    }

    private static func analyzeTraversableGaps(
        for level: LevelDefinition,
        bypassedCols: IndexSet,
        issues: inout [String]
    ) -> Int {
        guard level.widthCols > 0, level.tiles.count == level.widthCols * level.heightRows else {
            return 0
        }

        let goalCol = min(
            level.widthCols - 1,
            level.flagpoleCol ?? level.axeCol ?? (level.widthCols - 1)
        )
        guard goalCol > 0 else { return 0 }

        var supported = Array(repeating: false, count: level.widthCols)
        var springCols = IndexSet()

        for c in 0..<level.widthCols {
            if bypassedCols.contains(c) {
                supported[c] = true
            }
            for r in 2..<level.heightRows {
                let t = level.tileAt(col: c, row: r)
                if t == .springTop || t == .springBottom {
                    springCols.insert(c)
                }
                if t.isSolidFromTopAndSides {
                    supported[c] = true
                }
            }
        }

        // Factor in moving platforms (including horizontal travel span)
        for plat in level.platforms {
            let widthColsSpan = max(1, plat.widthSegments)
            let baseStart = Int(plat.col.rounded(.down))
            var minC = baseStart
            var maxC = baseStart + widthColsSpan - 1

            if plat.kind == .oscillatingHorizontal {
                if plat.maxPos > Double(level.widthCols) || plat.minPos > Double(level.widthCols) {
                    // Pixel-space horizontal oscillation bounds
                    minC = min(minC, Int((plat.minPos / 16.0).rounded(.down)))
                    maxC = max(maxC, Int(((plat.maxPos + Double(widthColsSpan * 16)) / 16.0).rounded(.down)))
                } else if plat.maxPos > plat.minPos {
                    // Column-space or local amplitude bounds
                    minC = min(minC, Int(plat.minPos.rounded(.down)))
                    maxC = max(maxC, Int(plat.maxPos.rounded(.up)) + widthColsSpan - 1)
                } else {
                    minC -= 3
                    maxC += 3
                }
            } else if plat.kind == .cloudRide {
                maxC = max(maxC, min(goalCol, baseStart + 36))
            }

            let clampedLo = max(0, minC)
            let clampedHi = min(level.widthCols - 1, maxC)
            if clampedLo <= clampedHi {
                for c in clampedLo...clampedHi {
                    supported[c] = true
                }
            }
        }

        var maxGap = 0
        var currentGapStart: Int? = nil

        for c in 0...goalCol {
            if !supported[c] {
                if currentGapStart == nil {
                    currentGapStart = c
                }
            } else if let gapStart = currentGapStart {
                let gapLen = c - gapStart
                if gapLen > maxGap {
                    maxGap = gapLen
                }
                checkGapLimit(
                    gapStart: gapStart,
                    gapLen: gapLen,
                    theme: level.theme,
                    springCols: springCols,
                    issues: &issues
                )
                currentGapStart = nil
            }
        }

        if let gapStart = currentGapStart {
            let gapLen = (goalCol + 1) - gapStart
            if gapLen > maxGap {
                maxGap = gapLen
            }
            checkGapLimit(
                gapStart: gapStart,
                gapLen: gapLen,
                theme: level.theme,
                springCols: springCols,
                issues: &issues
            )
        }

        return maxGap
    }

    private static func checkGapLimit(
        gapStart: Int,
        gapLen: Int,
        theme: LevelTheme,
        springCols: IndexSet,
        issues: inout [String]
    ) {
        if theme == .underwater {
            if gapLen > maxUnderwaterPitCols {
                issues.append("Underwater chasm of \(gapLen) cols at col \(gapStart) exceeds limit (\(maxUnderwaterPitCols))")
            }
            return
        }

        let springSearchLo = max(0, gapStart - 5)
        let hasSpringLaunch = springCols.contains(integersIn: springSearchLo...gapStart)
        let allowed = hasSpringLaunch ? maxSpringAssistedGapCols : maxRunningJumpGapCols
        if gapLen > allowed {
            issues.append("Untraversable chasm of \(gapLen) cols at col \(gapStart)..<\(gapStart + gapLen) (max allowed \(allowed))")
        }
    }

    private static func hasSafeFootingInMain(level: LevelDefinition, col: Int, fromRow: Int) -> Bool {
        guard col >= 0, col < level.widthCols, level.tiles.count == level.widthCols * level.heightRows else {
            return false
        }
        if level.theme == .underwater {
            return true
        }
        let startR = max(0, min(level.heightRows - 1, fromRow))
        for r in startR..<level.heightRows {
            let t = level.tileAt(col: col, row: r)
            if t == .lavaTop || t == .lavaBody {
                return false
            }
            if t.isSolidFromTopAndSides {
                return true
            }
        }
        for plat in level.platforms {
            let pStart = Int(plat.col.rounded(.down))
            let pEnd = pStart + max(1, plat.widthSegments) - 1
            if (pStart...pEnd).contains(col) {
                return true
            }
        }
        return false
    }

    /// Validates bidirectional camera backtracking safety:
    /// 1. Stage left border (0...startCol) has solid non-lava footing so walking left to x = 0 never kills Mario.
    /// 2. No mid-stage (startCol + 4 ..< goalCol - 16) open-topped vertical cliff of >= 7 tiles (>= 112px) traps Mario on its right side without a right-side stepping block, springboard, or moving platform.
    private static func validateBidirectionalBacktracking(
        for level: LevelDefinition,
        bypassedCols: IndexSet,
        issues: inout [String]
    ) {
        guard level.widthCols > 0, level.tiles.count == level.widthCols * level.heightRows else { return }
        if level.theme == .underwater { return }

        // 1. Left-border footing check under unlocked minAllowedX = 0
        let startC = max(0, min(level.widthCols - 1, Int(level.startCol.rounded(.down))))
        for c in 0...startC {
            if !hasSafeFootingInMain(level: level, col: c, fromRow: 2) {
                issues.append("Bidirectional left-border hazard: column \(c) near stage start lacks solid non-lava footing")
                break
            }
        }

        // 2. Mid-stage unclimbable reverse vertical cliff check (open-topped pillars topRow in 3...6 continuous to row 12)
        if level.theme == .athletic || level.theme == .athleticNight || level.theme == .snowNight {
            return
        }
        let rawGoal = level.flagpoleCol ?? level.axeCol ?? (level.widthCols - 1)
        let scanStart = min(level.widthCols - 1, startC + 4)
        let scanEnd = max(scanStart, rawGoal - 16)
        guard scanStart < scanEnd else { return }

        for c in scanStart..<scanEnd where !bypassedCols.contains(c) {
            // Skip full-height room/section divider walls connected to ceiling row 2 (e.g. 1-2/4-2 Warp Zone walls, 8-4 pipe rooms)
            if level.tileAt(col: c, row: 2).isSolidFromTopAndSides {
                continue
            }
            guard level.tileAt(col: c, row: 12).isSolidFromTopAndSides else { continue }
            var topSolidRow = 12
            while topSolidRow > 2 && level.tileAt(col: c, row: topSolidRow - 1).isSolidFromTopAndSides {
                topSolidRow -= 1
            }
            guard topSolidRow >= 3 && topSolidRow <= 6 else { continue }
            if c + 1 < level.widthCols && level.tileAt(col: c + 1, row: topSolidRow).isSolidFromTopAndSides {
                continue
            }

            let rightLookMax = min(level.widthCols - 1, c + 8)
            guard c + 1 <= rightLookMax else { continue }

            var hasRightSideReturnAid = false
            for rc in (c + 1)...rightLookMax {
                for rr in (topSolidRow + 1)...11 {
                    let rt = level.tileAt(col: rc, row: rr)
                    if rt.isSolidFromTopAndSides || rt == .springTop || rt == .springBottom {
                        hasRightSideReturnAid = true
                        break
                    }
                }
                if hasRightSideReturnAid { break }
                if level.tileAt(col: rc, row: 12) == .springBottom || level.tileAt(col: rc, row: 11) == .springTop {
                    hasRightSideReturnAid = true
                    break
                }
            }
            if !hasRightSideReturnAid {
                hasRightSideReturnAid = level.platforms.contains { plat in
                    let pStart = Int(plat.col.rounded(.down))
                    let pEnd = pStart + max(1, plat.widthSegments) - 1
                    return pEnd >= c + 1 && pStart <= rightLookMax
                }
            }
            if !hasRightSideReturnAid {
                issues.append("Bidirectional backtrack trap: \(13 - topSolidRow)-tile vertical cliff at col \(c) (topRow=\(topSolidRow)) has no right-side return step or lift")
            }
        }
    }

    private static func layoutFingerprint(for level: LevelDefinition) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        func mix(_ byte: UInt8) {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        for b in level.theme.rawValue.utf8 { mix(b) }
        mix(UInt8(truncatingIfNeeded: level.widthCols))
        mix(UInt8(truncatingIfNeeded: level.widthCols >> 8))
        for t in level.tiles { mix(t.rawValue) }
        for e in level.enemies {
            for b in e.kind.rawValue.utf8 { mix(b) }
            mix(UInt8(truncatingIfNeeded: Int(e.col * 2)))
            mix(UInt8(truncatingIfNeeded: Int(e.row * 2)))
        }
        return String(hash, radix: 16)
    }
}
