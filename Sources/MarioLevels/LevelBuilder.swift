import Foundation
import MarioCore

/// Shared ergonomic tilemap builder for all 32 levels (World 1-1 through World 8-4).
/// Standard NES coordinate convention:
/// - `heightRows = 15` (240px = 15 * 16px)
/// - `row 0..1` = HUD sky rows
/// - `row 12` = standing row on ground (feet on row 13)
/// - `row 13..14` = 2-row standard ground (`y = 208..239`)
/// - Standard low block row = `row 9` (3 tiles above ground row 13, 48px clearance for Super Mario)
/// - Standard high block row = `row 5` (4 tiles above row 9)
public struct LevelBuilder: Sendable {
    public let id: LevelID
    public var title: String
    public var theme: LevelTheme
    public var scenery: BackgroundScenery
    public var timeLimit: Int
    public var widthCols: Int
    public let heightRows: Int
    public var startCol: Double
    public var startRow: Double
    public var checkpointCol: Int
    public var flagpoleCol: Int?
    public var castleCol: Int?
    public var axeCol: Int?
    public var tiles: [TileKind]
    public var decorations: [BackgroundDecoration] = []
    public var enemies: [EnemySpawn] = []
    public var platforms: [PlatformSpawn] = []
    public var pipes: [PipeTrigger] = []
    public var vineSubAreaID: Int? = nil
    public var mazeCheckpoints: [MazeCheckpoint] = []
    public var banners: [TextBanner] = []
    public var subAreas: [SubAreaDefinition] = []

    public init(
        id: LevelID,
        theme: LevelTheme,
        scenery: BackgroundScenery,
        timeLimit: Int = 400,
        widthCols: Int = 212,
        heightRows: Int = 15,
        startCol: Double = 2.5,
        startRow: Double = 12.0,
        checkpointCol: Int = 84
    ) {
        self.id = id
        self.title = "WORLD \(id.code)"
        self.theme = theme
        self.scenery = scenery
        self.timeLimit = timeLimit
        self.widthCols = widthCols
        self.heightRows = heightRows
        self.startCol = startCol
        self.startRow = startRow
        self.checkpointCol = checkpointCol
        self.tiles = Array(repeating: .empty, count: widthCols * heightRows)
    }

    /// Expands level grid horizontally if needed while preserving all existing row-major tiles.
    public mutating func ensureMinWidthCols(_ minCols: Int) {
        guard minCols > widthCols else { return }
        var expanded = Array(repeating: TileKind.empty, count: minCols * heightRows)
        for r in 0..<heightRows {
            let oldBase = r * widthCols
            let newBase = r * minCols
            for c in 0..<widthCols {
                expanded[newBase + c] = tiles[oldBase + c]
            }
        }
        self.tiles = expanded
        self.widthCols = minCols
    }

    @inline(__always)
    public mutating func set(_ kind: TileKind, col: Int, row: Int) {
        guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return }
        tiles[row * widthCols + col] = kind
    }

    @inline(__always)
    public func get(col: Int, row: Int) -> TileKind {
        guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return .empty }
        return tiles[row * widthCols + col]
    }

    public mutating func fillRect(_ kind: TileKind, colRange: ClosedRange<Int>, rowRange: ClosedRange<Int>) {
        for r in rowRange {
            for c in colRange {
                set(kind, col: c, row: r)
            }
        }
    }

    public mutating func fillGround(from startC: Int = 0, to endC: Int? = nil, groundTile: TileKind? = nil) {
        let tile = groundTile ?? (theme == .underwater ? .underwaterGround : (theme == .castle ? .castleBrick : .ground))
        let last = min(widthCols - 1, endC ?? (widthCols - 1))
        guard startC <= last else { return }
        fillRect(tile, colRange: startC...last, rowRange: 13...14)
    }

    public mutating func cutPit(cols: ClosedRange<Int>) {
        fillRect(.empty, colRange: cols, rowRange: 13...14)
    }

    public mutating func fillCeiling(from startC: Int, to endC: Int, row: Int = 2, tile: TileKind = .brick) {
        guard startC <= endC else { return }
        for c in startC...endC {
            set(tile, col: c, row: row)
        }
    }

    /// Places a vertical 2-column pipe whose base sits at `baseRow` (default 12, directly above ground row 13)
    public mutating func addPipe(col: Int, height: Int, baseRow: Int = 12, hasPiranha: Bool = false) {
        guard height >= 2 else { return }
        let topRow = baseRow - height + 1
        set(.pipeTopLeft, col: col, row: topRow)
        set(.pipeTopRight, col: col + 1, row: topRow)
        if height > 1 {
            for r in (topRow + 1)...baseRow {
                set(.pipeBodyLeft, col: col, row: r)
                set(.pipeBodyRight, col: col + 1, row: r)
            }
        }
        if hasPiranha {
            enemies.append(EnemySpawn(kind: .piranhaPlant, col: Double(col) + 0.5, row: Double(topRow) - 0.5))
        }
    }

    /// Places a horizontal 2-row right-entering side pipe at `col`, rows `topRow` and `topRow + 1`
    public mutating func addSidePipe(col: Int, topRow: Int = 11, length: Int = 3) {
        set(.sidePipeTopLeft, col: col, row: topRow)
        set(.sidePipeBottomLeft, col: col, row: topRow + 1)
        if length >= 2 {
            for c in (col + 1)..<(col + length) {
                set(.sidePipeTopRight, col: c, row: topRow)
                set(.sidePipeBottomRight, col: c, row: topRow + 1)
            }
        }
    }

    /// Places an authentic 1985 L-joint exit pipe (horizontal mouth at `mouthCol`, `topRow..topRow+1`
    /// seamlessly joined into a continuous 2-column vertical pipe shaft at `mouthCol+1..mouthCol+2`, `shaftTopRow..topRow+1`).
    public mutating func addForkedExitPipe(mouthCol: Int, topRow: Int = 11, shaftTopRow: Int = 2) {
        set(.sidePipeTopLeft, col: mouthCol, row: topRow)
        set(.sidePipeBottomLeft, col: mouthCol, row: topRow + 1)
        let loRow = min(shaftTopRow, topRow)
        let hiRow = topRow + 1
        for r in loRow...hiRow {
            set(.pipeBodyLeft, col: mouthCol + 1, row: r)
            set(.pipeBodyRight, col: mouthCol + 2, row: r)
        }
    }

    /// Ascending staircase (left-to-right) of `.hardBlock`
    public mutating func addAscendingStairs(startCol: Int, height: Int, topLandingExtraCols: Int = 0, baseRow: Int = 12) {
        for step in 0..<height {
            let col = startCol + step
            let stepHeight = step + 1
            for h in 0..<stepHeight {
                set(.hardBlock, col: col, row: baseRow - h)
            }
        }
        if topLandingExtraCols > 0 {
            for extra in 0..<topLandingExtraCols {
                let col = startCol + height + extra
                for h in 0..<height {
                    set(.hardBlock, col: col, row: baseRow - h)
                }
            }
        }
    }

    /// Descending staircase (left-to-right) of `.hardBlock`
    public mutating func addDescendingStairs(startCol: Int, height: Int, baseRow: Int = 12) {
        for step in 0..<height {
            let col = startCol + step
            let stepHeight = height - step
            for h in 0..<stepHeight {
                set(.hardBlock, col: col, row: baseRow - h)
            }
        }
    }

    /// Places classic 1985 end-of-stage flagpole (`flagCol`) and authentic 5x5 brick castle (`castleCol..castleCol+4`, rows 8..12)
    public mutating func addGoalFlagAndCastle(flagCol: Int, castleCol: Int) {
        self.flagpoleCol = flagCol
        self.castleCol = castleCol
        set(.hardBlock, col: flagCol, row: 12)
        for r in 3...11 {
            set(.flagpoleShaft, col: flagCol, row: r)
        }
        set(.flagpoleTop, col: flagCol, row: 2)

        // Ensure sky above 5x5 castle (rows 6..7) and outer upper corners (row 8..9 at +0 and +4) remain open
        fillRect(.empty, colRange: castleCol...(castleCol + 4), rowRange: 6...9)

        // Upper 3-column turret: battlements at row 8, arched windows + center masonry at row 9
        for c in (castleCol + 1)...(castleCol + 3) {
            set(.castleBattlement, col: c, row: 8)
        }
        set(.castleWindowLeft, col: castleCol + 1, row: 9)
        set(.castleBrick, col: castleCol + 2, row: 9)
        set(.castleWindowRight, col: castleCol + 3, row: 9)

        // Lower 5-column fortress body (rows 10..12): outer battlements at +0/+4, solid inner masonry at +1..+3, dark arch doorway at +2
        set(.castleBattlement, col: castleCol, row: 10)
        for c in (castleCol + 1)...(castleCol + 3) {
            set(.castleBrick, col: c, row: 10)
        }
        set(.castleBattlement, col: castleCol + 4, row: 10)

        for c in castleCol...(castleCol + 4) {
            set(.castleBrick, col: c, row: 11)
            set(.castleBrick, col: c, row: 12)
        }
        set(.castleDoorTop, col: castleCol + 2, row: 11)
        set(.castleDoorBottom, col: castleCol + 2, row: 12)
    }

    /// Places authentic 1985 Bowser bridge (13 tiles wide), chain, axe archway, lava pit, and spacious 20+ col Toad/Princess royal chamber
    public mutating func addBowserArena(bridgeStartCol: Int, bridgeLength: Int = 13, worldNumber: Int) {
        let axeC = bridgeStartCol + bridgeLength
        self.axeCol = axeC
        let pierEnd = axeC + 1
        // Guarantee >= 22 columns after pierEnd so the 16-column ending screen (axeC+2...axeC+17 / axeC+3...axeC+19) has zero side walls!
        ensureMinWidthCols(pierEnd + 23)
        let lastCol = widthCols - 1

        // 4-row stone entrance overhang on left edge of Bowser bridge (rows 2..5)
        if bridgeStartCol >= 2 {
            fillRect(.castleBrick, colRange: (bridgeStartCol - 2)...(bridgeStartCol - 1), rowRange: 2...5)
        }

        // Continuous 2-row stone ceiling (rows 2..3) across Bowser arena & Toad/Princess royal hall
        if max(0, bridgeStartCol - 2) <= lastCol {
            fillRect(.castleBrick, colRange: max(0, bridgeStartCol - 2)...lastCol, rowRange: 2...3)
        }

        // Clear arena airspace (rows 4..9) and lay 13-tile Bowser bridge at row 10 with bubbling lava at rows 13..14
        for c in bridgeStartCol..<axeC {
            for r in 4...9 {
                if get(col: c, row: r) == .castleBrick {
                    set(.empty, col: c, row: r)
                }
            }
            set(.bowserBridge, col: c, row: 10)
            set(.empty, col: c, row: 11)
            set(.empty, col: c, row: 12)
            set(.lavaTop, col: c, row: 13)
            set(.lavaBody, col: c, row: 14)
        }

        set(.bridgeChain, col: axeC - 1, row: 9)
        set(.axe, col: axeC, row: 8)

        // Authentic 2-column Axe Archway (hanging masonry at rows 2..5 + bridge abutment pier at rows 10..14)
        if axeC <= pierEnd {
            fillRect(.castleBrick, colRange: axeC...pierEnd, rowRange: 2...5)
            for c in axeC...pierEnd {
                for r in 6...9 where !(c == axeC && r == 8) {
                    set(.empty, col: c, row: r)
                }
            }
            fillRect(.castleBrick, colRange: axeC...pierEnd, rowRange: 10...14)
        }

        // Open 20-column Toad / Princess Royal Hall after the axe pier: 2-row ceiling (2..3), open black rows 4..12, 2-row floor (13..14)
        if pierEnd + 1 <= lastCol {
            fillRect(.castleBrick, colRange: (pierEnd + 1)...lastCol, rowRange: 2...3)
            if pierEnd + 1 <= lastCol - 1 {
                fillRect(.empty, colRange: (pierEnd + 1)...(lastCol - 1), rowRange: 4...12)
            }
            fillRect(.castleBrick, colRange: (pierEnd + 1)...lastCol, rowRange: 13...14)
            // Far offscreen sealing wall on final column
            fillRect(.castleBrick, colRange: lastCol...lastCol, rowRange: 2...14)
        }

        enemies.append(EnemySpawn(kind: .bowser, col: Double(bridgeStartCol + bridgeLength - 4), row: 8.0, param: worldNumber))
        let npcKind: EnemyKind = (worldNumber == 8) ? .princess : .toad
        enemies.append(EnemySpawn(kind: npcKind, col: Double(axeC + 11), row: 11.5, param: worldNumber))
    }

    public mutating func addTreetopPlatform(startCol: Int, length: Int, row: Int) {
        guard length >= 2 else { return }
        set(.treetopLeft, col: startCol, row: row)
        if length > 2 {
            for c in (startCol + 1)..<(startCol + length - 1) {
                set(.treetopMid, col: c, row: row)
            }
        }
        set(.treetopRight, col: startCol + length - 1, row: row)
        if startCol + 1 <= startCol + length - 2 {
            for c in (startCol + 1)...(startCol + length - 2) {
                for r in (row + 1)...14 {
                    if !get(col: c, row: r).isSolidFromTopAndSides {
                        set(.treeTrunk, col: c, row: r)
                    }
                }
            }
        }
    }

    public mutating func addMushroomPlatform(startCol: Int, length: Int, row: Int) {
        guard length >= 3 else { return }
        set(.mushroomPlatLeft, col: startCol, row: row)
        for c in (startCol + 1)..<(startCol + length - 1) {
            set(.mushroomPlatMid, col: c, row: row)
        }
        set(.mushroomPlatRight, col: startCol + length - 1, row: row)
        let stemCol = startCol + length / 2
        for r in (row + 1)...14 {
            if !get(col: stemCol, row: r).isSolidFromTopAndSides {
                set(.mushroomStem, col: stemCol, row: r)
            }
        }
    }

    public mutating func addCannon(col: Int, height: Int, baseRow: Int = 12) {
        let topRow = baseRow - max(2, height) + 1
        set(.cannonTop, col: col, row: topRow)
        if topRow + 1 <= baseRow {
            set(.cannonMid, col: col, row: topRow + 1)
        }
        if topRow + 2 <= baseRow {
            for r in (topRow + 2)...baseRow {
                set(.cannonBase, col: col, row: r)
            }
        }
    }

    public mutating func addSpring(col: Int, baseRow: Int = 12) {
        set(.springTop, col: col, row: baseRow - 1)
        set(.springBottom, col: col, row: baseRow)
    }

    public mutating func addStandardOverworldScenery() {
        var base = 0
        while base < widthCols {
            decorations.append(BackgroundDecoration(kind: .hillLarge, col: base, row: 10))
            decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 8, row: 3))
            decorations.append(BackgroundDecoration(kind: .bushLarge, col: base + 11, row: 12))
            decorations.append(BackgroundDecoration(kind: .hillSmall, col: base + 16, row: 11))
            decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 19, row: 2))
            decorations.append(BackgroundDecoration(kind: .bushSmall, col: base + 23, row: 12))
            decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base + 27, row: 3))
            decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 36, row: 2))
            decorations.append(BackgroundDecoration(kind: .bushMedium, col: base + 41, row: 12))
            base += 48
        }
    }

    private static func groundSpanCols(for kind: DecorationKind) -> Int? {
        switch kind {
        case .cloudSmall, .cloudMedium, .cloudLarge:
            return nil
        case .hillLarge, .bushLarge:
            return 5
        case .bushMedium:
            return 4
        case .hillSmall, .bushSmall:
            return 3
        case .treeLarge:
            return 2
        case .fence, .treeSmall:
            return 1
        }
    }

    public func build() -> LevelDefinition {
        // Filter out ground-resting decorations that overhang a pit/lava chasm or clip behind the 5x5 end-of-stage castle
        let sanitizedDecorations = decorations.filter { dec in
            guard let span = Self.groundSpanCols(for: dec.kind) else {
                return dec.col >= 0 && dec.col < widthCols
            }
            guard dec.col >= 0, dec.col + span <= widthCols else {
                return false
            }
            if let cCol = castleCol {
                let decEnd = dec.col + span - 1
                if dec.col <= cCol + 5 && decEnd >= cCol {
                    return false
                }
            }
            for c in dec.col..<(dec.col + span) {
                if !get(col: c, row: 13).isSolidFromTopAndSides {
                    return false
                }
            }
            return true
        }

        return LevelDefinition(
            id: id,
            title: title,
            theme: theme,
            scenery: scenery,
            timeLimit: timeLimit,
            widthCols: widthCols,
            heightRows: heightRows,
            startCol: startCol,
            startRow: startRow,
            checkpointCol: checkpointCol,
            flagpoleCol: flagpoleCol,
            castleCol: castleCol,
            axeCol: axeCol,
            tiles: tiles,
            decorations: sanitizedDecorations,
            enemies: enemies,
            platforms: platforms,
            pipes: pipes,
            vineSubAreaID: vineSubAreaID,
            mazeCheckpoints: mazeCheckpoints,
            banners: banners,
            subAreas: subAreas
        )
    }
}
