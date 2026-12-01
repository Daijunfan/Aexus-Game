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
    public let widthCols: Int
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

    /// Places classic end-of-stage flagpole (`flagCol`) and brick castle (`castleCol`)
    public mutating func addGoalFlagAndCastle(flagCol: Int, castleCol: Int) {
        self.flagpoleCol = flagCol
        self.castleCol = castleCol
        set(.hardBlock, col: flagCol, row: 12)
        for r in 3...11 {
            set(.flagpoleShaft, col: flagCol, row: r)
        }
        set(.flagpoleTop, col: flagCol, row: 2)

        // 5-col classic castle at castleCol..castleCol+4, rows 8..12
        for c in castleCol...(castleCol + 4) {
            set(.castleBattlement, col: c, row: 8)
            for r in 9...12 {
                set(.castleBrick, col: c, row: r)
            }
        }
        for c in (castleCol + 1)...(castleCol + 3) {
            set(.castleBattlement, col: c, row: 6)
            set(.castleBrick, col: c, row: 7)
        }
        set(.castleWindowLeft, col: castleCol + 1, row: 7)
        set(.castleWindowRight, col: castleCol + 3, row: 7)
        set(.castleDoorTop, col: castleCol + 2, row: 11)
        set(.castleDoorBottom, col: castleCol + 2, row: 12)
    }

    /// Places classic Bowser bridge (13 tiles wide), chain, axe, and lava pit underneath
    public mutating func addBowserArena(bridgeStartCol: Int, bridgeLength: Int = 13, worldNumber: Int) {
        let axeC = bridgeStartCol + bridgeLength
        self.axeCol = axeC
        for c in bridgeStartCol..<(bridgeStartCol + bridgeLength) {
            set(.bowserBridge, col: c, row: 10)
            set(.lavaTop, col: c, row: 13)
            set(.lavaBody, col: c, row: 14)
        }
        set(.bridgeChain, col: axeC - 1, row: 9)
        set(.axe, col: axeC, row: 8)
        // Solid walkway after axe leading to Toad or Princess
        fillRect(.castleBrick, colRange: axeC...(min(widthCols - 1, axeC + 16)), rowRange: 11...14)
        enemies.append(EnemySpawn(kind: .bowser, col: Double(bridgeStartCol + bridgeLength - 4), row: 8.0, param: worldNumber))
        let npcKind: EnemyKind = (worldNumber == 8) ? .princess : .toad
        enemies.append(EnemySpawn(kind: npcKind, col: Double(min(widthCols - 3, axeC + 8)), row: 9.5, param: worldNumber))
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
                    set(.treeTrunk, col: c, row: r)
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
            set(.mushroomStem, col: stemCol, row: r)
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

    public func build() -> LevelDefinition {
        LevelDefinition(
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
            decorations: decorations,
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
