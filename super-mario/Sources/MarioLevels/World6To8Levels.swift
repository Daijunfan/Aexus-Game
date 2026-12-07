import Foundation
import MarioCore

/// Authentic 1985 NES Super Mario Bros. World 6, World 7, and World 8 level definitions (12 stages: 6-1 through 8-4).
/// Built against the canonical 15-row (240px) grid and `SMBDIS.ASM` landmark topology.
public enum World6To8Levels {
    public static func all() -> [LevelDefinition] {
        [
            buildW6_1(),
            buildW6_2(),
            buildW6_3(),
            buildW6_4(),
            buildW7_1(),
            buildW7_2(),
            buildW7_3(),
            buildW7_4(),
            buildW8_1(),
            buildW8_2(),
            buildW8_3(),
            buildW8_4()
        ]
    }

    // MARK: - Shared Sub-Area Builders

    /// Classic underground brick vault packed with coins and a right-hand exit side-pipe returning to `returnExitCol`.
    private static func makeUndergroundCoinSubArea(
        id: Int,
        returnExitCol: Double,
        returnExitRow: Double = 10.0,
        includePowerUp: Bool = false
    ) -> SubAreaDefinition {
        let w = 16
        let h = 15
        var tiles = Array(repeating: TileKind.empty, count: w * h)

        func put(_ kind: TileKind, _ c: Int, _ r: Int) {
            guard c >= 0, c < w, r >= 0, r < h else { return }
            tiles[r * w + c] = kind
        }

        // Ceiling (leaving cols 1..3 open drop shaft per 1985 Bonus Room!), left wall, and 2-row underground floor
        for c in 0..<w {
            if c == 0 || c >= 4 {
                put(.brick, c, 2)
            }
            put(.ground, c, 13)
            put(.ground, c, 14)
        }
        for r in 2...12 {
            put(.brick, 0, r)
        }

        // Central brick pedestal + 3-row coin arc (19+ coins)
        for c in 4...10 {
            put(.brick, c, 10)
            put(.coinTile, c, 9)
            put(.coinTile, c, 7)
        }
        for c in 5...9 {
            put(.coinTile, c, 5)
        }
        if includePowerUp {
            put(.questionPowerUp, 7, 10)
        }

        // Seamless 1985 forked L-joint exit pipe (eliminating 2px seam at col 14..15)
        put(.sidePipeTopLeft, 13, 11)
        put(.sidePipeBottomLeft, 13, 12)
        for r in 2...12 {
            put(.pipeBodyLeft, 14, r)
            put(.pipeBodyRight, 15, r)
        }

        let exitPipe = PipeTrigger(
            col: 13,
            row: 11,
            entryDirection: .right,
            destinationSubArea: nil,
            exitLevel: nil,
            exitCol: returnExitCol,
            exitRow: returnExitRow,
            exitDirection: .up
        )

        return SubAreaDefinition(
            id: id,
            theme: .underground,
            scenery: .none,
            widthCols: w,
            heightRows: h,
            startCol: 2.0,
            startRow: 3.0,
            cameraLocked: true,
            tiles: tiles,
            enemies: [],
            platforms: [],
            pipes: [exitPipe],
            banners: []
        )
    }

    // MARK: - World 6-1: Night Terraced Staircases & Dual Lakitu Spiny Assault

    private static func buildW6_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w6_1,
            theme: .overworldNight,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 196,
            checkpointCol: 88
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening question pair & 2-tile pit (cols 16..21)
        b.set(.questionCoin, col: 16, row: 8)
        b.set(.questionPowerUp, col: 17, row: 8)
        b.cutPit(cols: 20...21)

        // Signature diagonal terraced hardBlock hillside (cols 26..37)
        b.fillRect(.hardBlock, colRange: 26...31, rowRange: 12...12)
        b.fillRect(.hardBlock, colRange: 29...33, rowRange: 11...11)
        b.fillRect(.hardBlock, colRange: 32...35, rowRange: 10...10)
        b.fillRect(.hardBlock, colRange: 35...37, rowRange: 9...9)
        b.set(.brickPowerUp, col: 36, row: 5)
        b.set(.brick, col: 37, row: 5)

        b.cutPit(cols: 39...40)
        b.set(.brick, col: 41, row: 9)
        b.set(.brick, col: 42, row: 9)
        b.set(.brickMultiCoin, col: 43, row: 9)

        // Mid-section pit, coin arc, and 4-step cliff jump (cols 57..77)
        b.cutPit(cols: 57...58)
        for c in 62...64 {
            b.set(.coinTile, col: c, row: 9)
        }
        b.addAscendingStairs(startCol: 69, height: 4, topLandingExtraCols: 1)
        b.cutPit(cols: 74...76)
        b.set(.coinTile, col: 75, row: 7)
        b.set(.coinTile, col: 76, row: 7)

        // Stepped monoliths + hidden 1-UP at col 90 (authentic L_GroundArea15 landmark, bidirectional safe)
        b.fillRect(.hardBlock, colRange: 84...84, rowRange: 12...12)
        b.fillRect(.hardBlock, colRange: 85...85, rowRange: 11...12)
        b.fillRect(.hardBlock, colRange: 87...87, rowRange: 8...12)
        b.fillRect(.hardBlock, colRange: 88...88, rowRange: 7...12)
        b.fillRect(.hardBlock, colRange: 89...89, rowRange: 6...12)
        b.fillRect(.brick, colRange: 90...92, rowRange: 6...6)
        b.set(.hiddenOneUp, col: 90, row: 9)
        b.fillRect(.hardBlock, colRange: 91...91, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 92...92, rowRange: 11...12)
        b.cutPit(cols: 93...95)

        // Pipe & dual-tier hidden coin blocks (cols 102..116)
        b.addPipe(col: 102, height: 3, hasPiranha: true)
        for c in 105...107 {
            b.set(.coinTile, col: c, row: 8)
        }
        b.set(.hiddenCoin, col: 113, row: 5)
        b.set(.hiddenCoin, col: 113, row: 9)

        // Famous terraced-bridged 7-col chasm (cols 122..136, shell-proof & bidirectional)
        b.addAscendingStairs(startCol: 122, height: 5)
        b.cutPit(cols: 127...133)
        b.fillRect(.brick, colRange: 127...128, rowRange: 8...8)
        b.fillRect(.hardBlock, colRange: 129...134, rowRange: 12...12)
        b.set(.questionPowerUp, col: 130, row: 8)
        b.set(.questionCoin, col: 131, row: 8)
        b.cutPit(cols: 136...136)

        // Late-stage 6-step terraced ridge (with right-side return steps for leftward backtracking) & final 8-step flagpole climb
        b.addAscendingStairs(startCol: 143, height: 6)
        b.fillRect(.hardBlock, colRange: 149...149, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 150...150, rowRange: 11...12)
        b.fillRect(.brick, colRange: 152...153, rowRange: 7...7)
        b.set(.brick, col: 155, row: 9)
        b.addAscendingStairs(startCol: 165, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 182, castleCol: 186)

        // Lakitu + Spiny patrol
        b.enemies.append(EnemySpawn(kind: .lakitu, col: 32.0, row: 3.5))
        b.enemies.append(EnemySpawn(kind: .spiny, col: 48.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .spiny, col: 65.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .lakitu, col: 112.0, row: 3.5))
        b.enemies.append(EnemySpawn(kind: .spiny, col: 140.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 160.0, row: 12.0))

        return b.build()
    }

    // MARK: - World 6-2: Piranha Plant Pipe Forest + Underwater / Coin / Vine Cloud Sub-Areas

    private static func buildW6_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w6_2,
            theme: .overworldNight,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 228,
            checkpointCol: 100
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening brick cluster & Warp Pipe #1 (col 19 -> Underground Coin Vault subArea 0 -> exits col 131)
        b.fillRect(.brick, colRange: 10...12, rowRange: 9...9)
        b.addPipe(col: 19, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 19,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )

        b.set(.brick, col: 23, row: 5)
        b.set(.brickMultiCoin, col: 24, row: 5)
        b.set(.hiddenCoin, col: 24, row: 9)
        b.set(.brick, col: 25, row: 5)

        // Dense Piranha Pipe Maze Cluster A (cols 28..64)
        b.addPipe(col: 28, height: 4, hasPiranha: true)
        b.fillRect(.hardBlock, colRange: 32...33, rowRange: 8...8)
        b.addPipe(col: 32, height: 2, baseRow: 7, hasPiranha: true)
        b.addPipe(col: 35, height: 2, hasPiranha: true)
        b.addPipe(col: 38, height: 2, hasPiranha: true)
        b.addPipe(col: 46, height: 4, hasPiranha: true)

        b.set(.brick, col: 51, row: 9)
        b.set(.brickPowerUp, col: 52, row: 9)
        b.set(.brick, col: 53, row: 9)

        // Warp Pipe #2 (col 56 -> Underwater Coral Sub-Area 1 -> exits col 115)
        b.addPipe(col: 56, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 56,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 1,
                exitCol: 2.5,
                exitRow: 3.0
            )
        )

        // Dense Piranha Pipe Maze Cluster B + Vine Block to Cloud Heaven (cols 62..118)
        b.fillRect(.hardBlock, colRange: 62...63, rowRange: 9...9)
        b.addPipe(col: 62, height: 2, baseRow: 8, hasPiranha: true)
        b.fillRect(.brick, colRange: 67...71, rowRange: 5...5)
        b.addPipe(col: 67, height: 2, hasPiranha: true)
        b.addPipe(col: 74, height: 2, hasPiranha: true)

        b.fillRect(.brick, colRange: 77...80, rowRange: 5...5)
        b.set(.brickVine, col: 81, row: 5)
        b.vineSubAreaID = 2
        b.set(.hiddenCoin, col: 82, row: 9)

        b.addPipe(col: 80, height: 2, hasPiranha: false)
        b.addPipe(col: 84, height: 2, hasPiranha: false)
        b.addPipe(col: 87, height: 4, hasPiranha: true)
        b.addPipe(col: 94, height: 3, hasPiranha: true)
        b.addPipe(col: 102, height: 4, hasPiranha: true)
        b.addPipe(col: 106, height: 2, hasPiranha: true)

        b.set(.brick, col: 110, row: 9)
        b.fillRect(.hardBlock, colRange: 111...112, rowRange: 9...9)
        b.addPipe(col: 111, height: 3, baseRow: 8, hasPiranha: true)
        b.set(.brick, col: 113, row: 9)
        b.addPipe(col: 115, height: 2, hasPiranha: false) // Return pipe from Underwater Sub-Area 1

        // Brick sky-bridge over 6-col pit + Starman brick (cols 119..158)
        b.fillRect(.brick, colRange: 119...128, rowRange: 5...5)
        b.cutPit(cols: 123...127)
        b.addPipe(col: 131, height: 2, hasPiranha: false) // Return pipe from Underground Sub-Area 0
        b.addPipe(col: 135, height: 2, hasPiranha: true)

        b.fillRect(.brick, colRange: 138...139, rowRange: 8...8)
        b.set(.brickStar, col: 140, row: 5)
        b.set(.brick, col: 141, row: 5)
        b.cutPit(cols: 141...141)
        b.cutPit(cols: 143...143)
        b.fillRect(.brick, colRange: 144...146, rowRange: 9...9)
        b.fillRect(.brick, colRange: 145...146, rowRange: 5...5)

        b.addAscendingStairs(startCol: 149, height: 3)
        b.cutPit(cols: 152...152)
        b.addPipe(col: 153, height: 3, hasPiranha: true)
        b.fillRect(.hardBlock, colRange: 156...156, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 157...157, rowRange: 11...12)

        // Final Pipe Forest Cluster C & 8-step Flagpole Climb (cols 160..225)
        b.fillRect(.brick, colRange: 160...162, rowRange: 5...5)
        b.fillRect(.brick, colRange: 160...162, rowRange: 9...9)
        b.fillRect(.hardBlock, colRange: 167...168, rowRange: 9...9)
        b.addPipe(col: 167, height: 3, baseRow: 8, hasPiranha: true)
        b.addPipe(col: 174, height: 4, hasPiranha: true)
        b.addPipe(col: 179, height: 2, hasPiranha: false)
        b.addPipe(col: 182, height: 3, hasPiranha: true)
        b.addPipe(col: 185, height: 4, hasPiranha: true)
        b.addPipe(col: 191, height: 3, hasPiranha: true)

        b.addPipe(col: 198, height: 4, hasPiranha: false)
        b.addAscendingStairs(startCol: 201, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 216, castleCol: 220)

        // Ground & aerial enemies
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 26.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 43.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 54.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 68.0, row: 4.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 70.0, row: 4.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 92.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 121.0, row: 4.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 163.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 171.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 172.5, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 196.0, row: 9.5))

        // SubAreas: 0 = Underground Coin Vault, 1 = L_WaterArea1 Underwater Reef, 2 = Vine Cloud Bonus
        let sub0 = makeUndergroundCoinSubArea(id: 0, returnExitCol: 131.5, returnExitRow: 10.0, includePowerUp: true)
        let sub1 = makeW6_2WaterSubArea(id: 1, returnExitCol: 115.5, returnExitRow: 10.0)
        let sub2 = makeCloudVineBonusSubArea(id: 2, fallExitCol: 133.2)
        b.subAreas = [sub0, sub1, sub2]

        return b.build()
    }

    private static func makeW6_2WaterSubArea(id: Int, returnExitCol: Double, returnExitRow: Double) -> SubAreaDefinition {
        let w = 64
        let h = 15
        var tiles = Array(repeating: TileKind.empty, count: w * h)

        func put(_ kind: TileKind, _ c: Int, _ r: Int) {
            guard c >= 0, c < w, r >= 0, r < h else { return }
            tiles[r * w + c] = kind
        }

        for c in 0..<w {
            put(.underwaterGround, c, 13)
            put(.underwaterGround, c, 14)
        }
        // Coral pillars, underwater rock ledges & coin stream (modeled after L_WaterArea1)
        for c in 10...14 { put(.underwaterGround, c, 6) }
        for r in 10...12 { put(.coral, 12, r) }
        for r in 9...12 { put(.coral, 20, r) }
        for c in 22...31 { put(.coinTile, c, 7) }
        for r in 9...12 { put(.coral, 34, r) }
        for c in 38...43 { put(.underwaterGround, c, 4) }
        for c in 40...42 { put(.coinTile, c, 11) }
        for c in 48...51 {
            put(.underwaterGround, c, 9)
            put(.coinTile, c, 8)
        }
        for c in 52...55 {
            put(.underwaterGround, c, 6)
            put(.coinTile, c, 5)
        }
        // Ceiling funnel & solid sea-cliff guiding swimmer cleanly into exit pipe at col 59 (rows 11..12)
        for c in 54...58 {
            for r in 2...9 { put(.underwaterGround, c, r) }
        }
        for c in 59..<w {
            for r in 2...10 { put(.underwaterGround, c, r) }
        }
        put(.sidePipeTopLeft, 59, 11)
        put(.sidePipeBottomLeft, 59, 12)
        for c in 60..<w {
            put(.sidePipeTopRight, c, 11)
            put(.sidePipeBottomRight, c, 12)
        }

        let enemies: [EnemySpawn] = [
            EnemySpawn(kind: .blooper, col: 18.0, row: 8.5),
            EnemySpawn(kind: .cheepGrey, col: 27.0, row: 9.0),
            EnemySpawn(kind: .blooper, col: 36.0, row: 7.5),
            EnemySpawn(kind: .cheepRed, col: 45.0, row: 6.0),
            EnemySpawn(kind: .blooper, col: 50.0, row: 6.5)
        ]

        let exitPipe = PipeTrigger(
            col: 59,
            row: 11,
            entryDirection: .right,
            destinationSubArea: nil,
            exitLevel: nil,
            exitCol: returnExitCol,
            exitRow: returnExitRow,
            exitDirection: .up
        )

        return SubAreaDefinition(
            id: id,
            theme: .underwater,
            scenery: .underwaterCoral,
            widthCols: w,
            heightRows: h,
            startCol: 2.5,
            startRow: 3.0,
            cameraLocked: false,
            tiles: tiles,
            enemies: enemies,
            platforms: [],
            pipes: [exitPipe],
            banners: []
        )
    }

    private static func makeCloudVineBonusSubArea(id: Int, fallExitCol: Double) -> SubAreaDefinition {
        let w = 48
        let h = 15
        var tiles = Array(repeating: TileKind.empty, count: w * h)

        func put(_ kind: TileKind, _ c: Int, _ r: Int) {
            guard c >= 0, c < w, r >= 0, r < h else { return }
            tiles[r * w + c] = kind
        }

        for c in 2...44 {
            put(.cloudPlat, c, 12)
        }
        for c in 8...38 where c % 2 == 0 {
            put(.coinTile, c, 8)
            put(.coinTile, c, 6)
        }

        let cloudPlat = PlatformSpawn(
            kind: .cloudRide,
            col: 6.0,
            row: 10.0,
            widthSegments: 3,
            minPos: 96,
            maxPos: 640
        )

        return SubAreaDefinition(
            id: id,
            theme: .athleticNight,
            scenery: .cloudsOnly,
            widthCols: w,
            heightRows: h,
            startCol: 3.0,
            startRow: 10.0,
            cameraLocked: false,
            tiles: tiles,
            enemies: [],
            platforms: [cloudPlat],
            pipes: [],
            banners: [],
            fallExitCol: fallExitCol
        )
    }

    // MARK: - World 6-3: Snow-Night Narrow Ledges, Jumpspring & Falling Platforms

    private static func buildW6_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w6_3,
            theme: .snowNight,
            scenery: .snowTrees,
            timeLimit: 300,
            widthCols: 204,
            checkpointCol: 94
        )
        // Entry snow cliff & ending snow cliff; deep chasm across cols 15...163
        b.fillGround(from: 0, to: 14)
        b.fillGround(from: 164, to: 203)
        b.addCannon(col: 13, height: 2)
        b.fillRect(.hardBlock, colRange: 164...165, rowRange: 11...12)

        // Decorative snow trees & clouds
        for base in stride(from: 2, to: 200, by: 24) {
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 4, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: base, row: 10))
            b.decorations.append(BackgroundDecoration(kind: .treeSmall, col: base + 10, row: 11))
        }

        // Narrow snow-capped treetop platforms & Jumpspring launch (cols 18..68)
        b.addTreetopPlatform(startCol: 18, length: 4, row: 11)
        b.addTreetopPlatform(startCol: 24, length: 4, row: 9)
        b.set(.coinTile, col: 28, row: 4)
        b.set(.coinTile, col: 29, row: 4)
        b.addTreetopPlatform(startCol: 31, length: 4, row: 9)

        // Jumpspring platform launching Mario up to high coin trail
        b.addTreetopPlatform(startCol: 37, length: 4, row: 12)
        b.addSpring(col: 39, baseRow: 11)
        for c in 43...49 {
            b.set(.coinTile, col: c, row: 4)
        }
        b.addTreetopPlatform(startCol: 44, length: 4, row: 11)
        b.addTreetopPlatform(startCol: 51, length: 5, row: 9)
        b.set(.questionPowerUp, col: 54, row: 5)
        b.addTreetopPlatform(startCol: 62, length: 5, row: 9)

        // Twin Balance-Lift Section #1 (cols 70..88)
        let bal1LeftIdx = b.platforms.count
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 70.0,
                row: 7.5,
                widthSegments: 3,
                minPos: 56,
                maxPos: 192,
                linkedIndex: bal1LeftIdx + 1
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 76.0,
                row: 10.5,
                widthSegments: 3,
                minPos: 56,
                maxPos: 192,
                linkedIndex: bal1LeftIdx
            )
        )
        b.set(.coinTile, col: 73, row: 5)
        b.set(.coinTile, col: 74, row: 5)

        b.addTreetopPlatform(startCol: 82, length: 6, row: 9)
        b.addCannon(col: 86, height: 2, baseRow: 8)
        b.addTreetopPlatform(startCol: 91, length: 5, row: 10)
        b.set(.brickStar, col: 93, row: 6)
        b.addTreetopPlatform(startCol: 100, length: 4, row: 8)
        b.addTreetopPlatform(startCol: 108, length: 4, row: 10)

        // Horizontal shuttle + Twin Balance-Lift Section #2 (cols 114..134)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 114.0,
                row: 9.0,
                widthSegments: 3,
                minPos: 113.0 * 16.0,
                maxPos: 118.0 * 16.0
            )
        )
        let bal2LeftIdx = b.platforms.count
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 122.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 56,
                maxPos: 192,
                linkedIndex: bal2LeftIdx + 1
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 128.0,
                row: 10.5,
                widthSegments: 3,
                minPos: 56,
                maxPos: 192,
                linkedIndex: bal2LeftIdx
            )
        )
        b.addTreetopPlatform(startCol: 133, length: 4, row: 9)

        // Signature 4 consecutive `.falling` platforms (authentic E_GroundArea14 finale!)
        b.platforms.append(PlatformSpawn(kind: .falling, col: 140.0, row: 9.0, widthSegments: 3))
        b.platforms.append(PlatformSpawn(kind: .falling, col: 146.0, row: 8.0, widthSegments: 3))
        b.platforms.append(PlatformSpawn(kind: .falling, col: 152.0, row: 10.0, widthSegments: 3))
        b.platforms.append(PlatformSpawn(kind: .falling, col: 158.0, row: 9.0, widthSegments: 3))
        for c in [141, 147, 153, 159] {
            b.set(.coinTile, col: c, row: 6)
        }

        // Final snow landing staircase & Flagpole
        b.addAscendingStairs(startCol: 173, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 189, castleCol: 194)

        // Authentic 1985 World 6-3 aerial Bullet Bill barrage + Red Paratroopas (ref/mw_SMB_Bullet_Bill_6-3.png)
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 35.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .bulletBill, col: 50.0, row: 6.0))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 64.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .bulletBill, col: 80.0, row: 5.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 89.0, row: 7.0))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 93.0, row: 8.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 106.0, row: 6.5))
        b.enemies.append(EnemySpawn(kind: .bulletBill, col: 118.0, row: 5.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 135.0, row: 7.0))
        b.enemies.append(EnemySpawn(kind: .bulletBill, col: 151.0, row: 5.0))
        b.enemies.append(EnemySpawn(kind: .bulletBill, col: 168.0, row: 6.5))

        return b.build()
    }

    // MARK: - World 6-4: Dual-Direction Firebar Gauntlet & Hammer-Throwing Bowser Castle

    private static func buildW6_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w6_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 300,
            widthCols: 186,
            startCol: 2.5,
            startRow: 8.0,
            checkpointCol: 86
        )
        b.fillGround()
        b.fillRect(.castleBrick, colRange: 0...185, rowRange: 2...3)

        // Castle entrance descending ledge (cols 0..6)
        b.fillRect(.castleBrick, colRange: 0...3, rowRange: 9...12)
        b.fillRect(.castleBrick, colRange: 4...5, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 6...6, rowRange: 11...12)

        // Lava Pit #1 + Podobo (cols 13..15)
        b.fillRect(.lavaTop, colRange: 13...15, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 13...15, rowRange: 14...14)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 14.0, row: 12.5))

        // Narrow Firebar Corridor + Lava Pits #2 & #3 (cols 22..40)
        b.fillRect(.castleBrick, colRange: 20...40, rowRange: 3...4)
        b.set(.usedBlock, col: 23, row: 7)
        b.enemies.append(EnemySpawn(kind: .fireBarCounterClockwise, col: 23.0, row: 7.0, param: 6))

        b.fillRect(.lavaTop, colRange: 27...28, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 27...28, rowRange: 14...14)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 27.5, row: 12.5))

        b.set(.questionPowerUp, col: 31, row: 9)
        b.set(.usedBlock, col: 31, row: 11)
        b.enemies.append(EnemySpawn(kind: .fireBarClockwise, col: 31.0, row: 11.0, param: 5))

        b.fillRect(.lavaTop, colRange: 35...36, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 35...36, rowRange: 14...14)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 35.5, row: 12.5))

        // Mid-Castle Alternating Clockwise / Counter-Clockwise Firebar Gallery (cols 46..72)
        for (col, cw) in [(47, false), (56, true), (65, false)] {
            b.set(.usedBlock, col: col, row: 7)
            b.enemies.append(
                EnemySpawn(
                    kind: cw ? .fireBarClockwise : .fireBarCounterClockwise,
                    col: Double(col),
                    row: 7.0,
                    param: 6
                )
            )
        }
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 61.0, row: 12.0))

        // Checkerboard Upper/Lower Firebar Hall (cols 76..98)
        for col in [77, 85, 93] {
            b.set(.usedBlock, col: col, row: 9)
            b.enemies.append(EnemySpawn(kind: .fireBarCounterClockwise, col: Double(col), row: 9.0, param: 6))
        }
        for col in [81, 89] {
            b.set(.usedBlock, col: col, row: 5)
            b.enemies.append(EnemySpawn(kind: .fireBarClockwise, col: Double(col), row: 5.0, param: 6))
        }

        // Hidden supply blocks + World 6 Elite Hammer Bro Castle Guard (cols 104..124)
        b.set(.hiddenCoin, col: 105, row: 9)
        b.set(.hiddenCoin, col: 107, row: 9)
        b.set(.hiddenOneUp, col: 109, row: 6)
        b.set(.hiddenCoin, col: 111, row: 9)
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 118.0, row: 11.5))

        // Lava stepping pillars before Bowser Bridge (cols 126..143)
        b.fillRect(.lavaTop, colRange: 126...128, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 126...128, rowRange: 14...14)
        b.fillRect(.lavaTop, colRange: 133...135, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 133...135, rowRange: 14...14)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 134.0, row: 12.5))
        b.fillRect(.castleBrick, colRange: 142...147, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 144...147, rowRange: 2...5)

        // World 6 Hammer-Throwing Bowser Arena (param: 6 -> Blooper true form + hammer volleys)
        b.addBowserArena(bridgeStartCol: 148, bridgeLength: 13, worldNumber: 6)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 152.0, row: 12.5))
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 154.0,
                row: 6.0,
                widthSegments: 3,
                minPos: 151.0 * 16.0,
                maxPos: 158.0 * 16.0
            )
        )

        return b.build()
    }

    // MARK: - World 7-1: Multi-Height Bullet Bill Battery & Twin Hammer Bros Fortresses

    private static func buildW7_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w7_1,
            theme: .overworld,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 204,
            checkpointCol: 94
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening Multi-Height Bullet Bill Cannon Battery (authentic L_GroundArea20)
        b.addCannon(col: 19, height: 2)
        b.set(.brickPowerUp, col: 27, row: 5)
        b.fillRect(.brick, colRange: 28...29, rowRange: 5...5)
        b.addCannon(col: 28, height: 3)
        b.addCannon(col: 36, height: 2)

        // 4-question-block row (cols 39..42) + stepped cannons
        for c in 39...42 {
            b.set(c == 41 ? .questionPowerUp : .questionCoin, col: c, row: 8)
        }
        b.addCannon(col: 46, height: 3)
        b.addCannon(col: 56, height: 3)

        b.fillRect(.brick, colRange: 62...63, rowRange: 9...9)
        b.set(.hardBlock, col: 64, row: 9)
        b.addCannon(col: 64, height: 2, baseRow: 8)
        b.set(.brickMultiCoin, col: 65, row: 9)
        b.set(.brick, col: 66, row: 9)
        b.addCannon(col: 69, height: 2)

        b.cutPit(cols: 73...74)
        b.addPipe(col: 76, height: 3, hasPiranha: true)

        // Dual-Deck Hammer Bros Fortress #1 (cols 82..88)
        b.fillRect(.brick, colRange: 82...88, rowRange: 5...5)
        b.fillRect(.brick, colRange: 82...88, rowRange: 9...9)

        // Hidden 1-UP over Bonus Warp Pipe (col 93 -> Underground Vault subArea 0 -> exits col 115)
        b.set(.hiddenOneUp, col: 93, row: 5)
        b.addPipe(col: 93, height: 3, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 93,
                row: 10,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )

        // Mid-field Cannons & Piranha Pipes (cols 104..130)
        b.addCannon(col: 104, height: 2)
        b.addPipe(col: 109, height: 3, hasPiranha: true)
        b.addPipe(col: 115, height: 2, hasPiranha: false) // Return pipe from subArea 0
        b.addCannon(col: 122, height: 2)
        b.addPipe(col: 128, height: 2, hasPiranha: true)

        // Dual-Deck Hammer Bros Fortress #2 (cols 134..138)
        b.fillRect(.brick, colRange: 134...138, rowRange: 5...5)
        b.fillRect(.brick, colRange: 134...138, rowRange: 9...9)
        b.fillRect(.hardBlock, colRange: 141...141, rowRange: 10...12)

        // Final Cannon + Jumpspring Launch into Double Staircase (cols 146..190)
        b.addCannon(col: 146, height: 3)
        b.fillRect(.brick, colRange: 149...150, rowRange: 8...8)
        b.set(.brickPowerUp, col: 150, row: 4)
        b.addSpring(col: 151, baseRow: 12)
        b.cutPit(cols: 152...152)
        b.addAscendingStairs(startCol: 154, height: 5)
        b.fillRect(.hardBlock, colRange: 159...159, rowRange: 10...12)
        b.addAscendingStairs(startCol: 164, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 182, castleCol: 186)

        // Paratroopas, Quad Hammer Bros, and Buzzy Beetle
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 26.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 44.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 53.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 66.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 84.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 86.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 113.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 135.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 137.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 170.0, row: 4.0))

        b.subAreas = [
            makeUndergroundCoinSubArea(id: 0, returnExitCol: 115.5, returnExitRow: 10.0)
        ]

        return b.build()
    }

    // MARK: - World 7-2: Deep-Sea Coral Reefs & Dense Blooper Armada

    private static func buildW7_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w7_2,
            theme: .underwater,
            scenery: .underwaterCoral,
            timeLimit: 400,
            widthCols: 230,
            startCol: 2.5,
            startRow: 10.0,
            checkpointCol: 98
        )
        b.fillGround(from: 0, to: 189, groundTile: .underwaterGround)
        b.fillGround(from: 202, to: 229, groundTile: .ground)

        // Coral Reef Columns & Seabed Coins (cols 11..62 — authentic L_WaterArea2 underwater rock)
        b.fillRect(.coral, colRange: 11...11, rowRange: 10...12)
        b.set(.coinTile, col: 14, row: 12)
        b.set(.coinTile, col: 15, row: 12)
        b.fillRect(.underwaterGround, colRange: 18...20, rowRange: 9...9)
        b.fillRect(.coral, colRange: 24...24, rowRange: 11...12)
        for c in 27...29 { b.set(.coinTile, col: c, row: 5) }

        b.fillRect(.coral, colRange: 33...33, rowRange: 8...12)
        for c in 36...38 { b.set(.coinTile, col: c, row: 12) }
        b.fillRect(.underwaterGround, colRange: 42...43, rowRange: 9...9)
        b.fillRect(.coral, colRange: 42...42, rowRange: 7...8)
        b.fillRect(.coral, colRange: 50...50, rowRange: 9...12)
        b.fillRect(.coral, colRange: 58...58, rowRange: 10...12)

        // Abyssal Trench #1 (cols 64..72)
        b.fillRect(.underwaterGround, colRange: 64...64, rowRange: 10...12)
        b.fillRect(.underwaterGround, colRange: 65...65, rowRange: 8...12)
        b.cutPit(cols: 66...70)
        for c in 67...69 { b.set(.coinTile, col: c, row: 10) }
        b.fillRect(.underwaterGround, colRange: 71...71, rowRange: 8...12)
        b.fillRect(.underwaterGround, colRange: 72...72, rowRange: 10...12)

        // Upper Reef Arch & Coral Pillars (cols 77..125)
        b.fillRect(.underwaterGround, colRange: 77...79, rowRange: 2...4)
        b.fillRect(.underwaterGround, colRange: 82...84, rowRange: 5...5)
        b.fillRect(.coral, colRange: 83...83, rowRange: 3...4)
        b.fillRect(.coral, colRange: 89...89, rowRange: 10...12)

        for c in 98...100 { b.set(.coinTile, col: c, row: 11) }
        b.fillRect(.underwaterGround, colRange: 102...103, rowRange: 9...9)
        b.fillRect(.coral, colRange: 102...102, rowRange: 5...8)
        for c in 111...113 { b.set(.coinTile, col: c, row: 6) }
        b.fillRect(.underwaterGround, colRange: 115...116, rowRange: 8...8)
        b.fillRect(.coral, colRange: 120...120, rowRange: 9...12)

        // Sunken Grotto Trench #2 (cols 129..141)
        b.fillRect(.underwaterGround, colRange: 129...129, rowRange: 9...12)
        b.fillRect(.underwaterGround, colRange: 130...130, rowRange: 11...12)
        b.fillRect(.underwaterGround, colRange: 131...131, rowRange: 2...4)
        b.fillRect(.underwaterGround, colRange: 132...139, rowRange: 4...4)
        b.cutPit(cols: 131...139)
        for c in 134...136 { b.set(.coinTile, col: c, row: 11) }
        b.set(.coinTile, col: 133, row: 10)
        b.set(.coinTile, col: 137, row: 10)
        b.fillRect(.underwaterGround, colRange: 140...140, rowRange: 11...12)
        b.fillRect(.underwaterGround, colRange: 141...141, rowRange: 9...12)

        b.fillRect(.coral, colRange: 147...147, rowRange: 11...12)
        b.fillRect(.coral, colRange: 149...149, rowRange: 10...12)

        // Narrow Current Gate Trench #3 (cols 156..164)
        b.fillRect(.underwaterGround, colRange: 156...156, rowRange: 5...12)
        b.fillRect(.underwaterGround, colRange: 157...158, rowRange: 5...5)
        b.cutPit(cols: 157...163)
        for c in 159...161 {
            b.set(.coinTile, col: c, row: 9)
            b.set(.coinTile, col: c, row: 12)
        }
        b.fillRect(.underwaterGround, colRange: 162...163, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 164...164, rowRange: 5...12)

        // Double-Deck Underwater Reef Tunnel & Exit Side-Pipe (cols 170..189)
        b.fillRect(.underwaterGround, colRange: 171...175, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 171...175, rowRange: 9...9)
        b.fillRect(.coral, colRange: 173...173, rowRange: 3...4)
        b.fillRect(.underwaterGround, colRange: 179...182, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 179...180, rowRange: 9...9)

        b.fillRect(.underwaterGround, colRange: 183...186, rowRange: 2...9)
        b.fillRect(.underwaterGround, colRange: 187...189, rowRange: 2...9)
        b.addForkedExitPipe(mouthCol: 187, topRow: 11, shaftTopRow: 10)
        b.pipes.append(
            PipeTrigger(
                col: 187,
                row: 11,
                entryDirection: .right,
                destinationSubArea: nil,
                exitLevel: nil,
                exitCol: 204.5,
                exitRow: 10.0,
                exitDirection: .up
            )
        )

        // Solid 12-column HUD-clean camera isolation barrier (rows 2..14; rows 0..1 empty sky!) between underwater cavern & surface flagpole island
        b.fillRect(.underwaterGround, colRange: 190...195, rowRange: 2...14)
        b.fillRect(.hardBlock, colRange: 196...201, rowRange: 2...14)

        // Surface/Goal Reception Pipe, Staircase & Flagpole
        b.addPipe(col: 204, height: 2, hasPiranha: false)
        b.addAscendingStairs(startCol: 208, height: 5, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 218, castleCol: 222)

        // World 7 Dense Blooper + Cheep-Cheep Armada (12 Bloopers + 6 Cheep-Cheeps)
        let blooperCoords: [(Double, Double)] = [
            (22.0, 9.5), (27.0, 7.5), (45.0, 9.5), (53.0, 7.5),
            (61.0, 10.0), (76.0, 7.5), (85.0, 8.5), (93.0, 10.5),
            (106.0, 9.0), (124.0, 8.0), (150.0, 8.5), (176.0, 7.5)
        ]
        for (cx, ry) in blooperCoords {
            b.enemies.append(EnemySpawn(kind: .blooper, col: cx, row: ry))
        }
        b.enemies.append(EnemySpawn(kind: .cheepGrey, col: 35.0, row: 8.0))
        b.enemies.append(EnemySpawn(kind: .cheepRed, col: 68.0, row: 7.0))
        b.enemies.append(EnemySpawn(kind: .cheepGrey, col: 97.0, row: 6.0))
        b.enemies.append(EnemySpawn(kind: .cheepRed, col: 118.0, row: 10.0))
        b.enemies.append(EnemySpawn(kind: .cheepGrey, col: 138.0, row: 8.0))
        b.enemies.append(EnemySpawn(kind: .cheepRed, col: 168.0, row: 7.5))

        return b.build()
    }

    // MARK: - World 7-3: Gale Suspension Bridge — Flying Cheep-Cheeps + Red & Green Paratroopas

    private static func buildW7_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w7_3,
            theme: .athletic,
            scenery: .treesAndFences,
            timeLimit: 300,
            widthCols: 236,
            checkpointCol: 112
        )
        // Entry & Goal headlands; open abyss below suspension bridges across cols 15...205
        b.fillGround(from: 0, to: 14)
        b.fillGround(from: 206, to: 235)

        for base in stride(from: 4, to: 230, by: 28) {
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 14, row: 3))
        }

        // Helper for suspension bridge span with decorative rail & stone support piers
        func addBridgeSpan(from startC: Int, to endC: Int, row: Int = 8) {
            b.fillRect(.hardBlock, colRange: startC...startC, rowRange: (row + 1)...14)
            b.fillRect(.hardBlock, colRange: endC...endC, rowRange: (row + 1)...14)
            for c in startC...endC {
                b.set(.bridge, col: c, row: row)
                if row > 2 {
                    b.set(.bridgeRail, col: c, row: row - 1)
                }
            }
        }

        // Launch stairs onto Triple Main Bridge (cols 10..63)
        b.addAscendingStairs(startCol: 10, height: 3, topLandingExtraCols: 2)
        addBridgeSpan(from: 15, to: 30, row: 8)
        addBridgeSpan(from: 32, to: 46, row: 8)
        for c in 36...39 { b.set(.coinTile, col: c, row: 5) }
        addBridgeSpan(from: 48, to: 63, row: 8)
        for (c, r) in [(54, 5), (55, 6), (56, 5), (57, 6), (58, 5)] {
            b.set(.coinTile, col: c, row: r)
        }

        // Mid-air Bridge Spans + High Power-Up Span + Mushroom Island (cols 67..120)
        addBridgeSpan(from: 67, to: 78, row: 8)
        b.set(.coinTile, col: 72, row: 4)
        b.set(.coinTile, col: 73, row: 4)
        addBridgeSpan(from: 83, to: 95, row: 8)
        addBridgeSpan(from: 99, to: 106, row: 7)
        b.set(.questionPowerUp, col: 102, row: 4)
        b.addMushroomPlatform(startCol: 110, length: 9, row: 10)
        for c in 112...116 { b.set(.coinTile, col: c, row: 7) }

        // Second Bridge Chain: High, Low & Stepping Spans (cols 122..204)
        addBridgeSpan(from: 122, to: 125, row: 8)
        addBridgeSpan(from: 128, to: 143, row: 8)
        for c in 133...138 { b.set(.coinTile, col: c, row: 5) }

        addBridgeSpan(from: 147, to: 155, row: 10)
        for c in 149...152 { b.set(.coinTile, col: c, row: 7) }

        addBridgeSpan(from: 159, to: 168, row: 8)
        addBridgeSpan(from: 171, to: 174, row: 8)
        addBridgeSpan(from: 177, to: 180, row: 8)
        for c in 173...178 { b.set(.coinTile, col: c, row: 5) }

        addBridgeSpan(from: 183, to: 193, row: 8)
        b.addMushroomPlatform(startCol: 195, length: 9, row: 10)

        // Goal Staircase & Flagpole
        b.addAscendingStairs(startCol: 208, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 224, castleCol: 228)

        // Signature World 7-3 Combined Assault: Koopas + Paratroopas ON bridge + Leaping Red Cheep-Cheeps!
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 38.0, row: 6.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 52.0, row: 6.0))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 74.0, row: 6.5))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 91.0, row: 6.5))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 115.0, row: 8.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 138.0, row: 5.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 165.0, row: 6.0))
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 188.0, row: 6.0))

        // Arcing Flying Red Cheep-Cheeps across the bridge spans
        for col in [24.0, 44.0, 62.0, 86.0, 104.0, 132.0, 152.0, 176.0, 192.0] {
            b.enemies.append(EnemySpawn(kind: .cheepRed, col: col, row: 13.5, param: 1))
        }

        return b.build()
    }

    // MARK: - World 7-4: High-Difficulty Three-Stage MazeCheckpoints Castle

    private static func buildW7_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w7_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 400,
            widthCols: 232,
            startCol: 2.5,
            startRow: 8.0,
            checkpointCol: 104
        )
        b.fillGround()
        b.fillCeiling(from: 0, to: 187, row: 2, tile: .castleBrick)
        b.fillRect(.castleBrick, colRange: 188...231, rowRange: 2...3)
        b.fillRect(.castleBrick, colRange: 190...193, rowRange: 2...5)

        // Castle entry stairs & twin falling-platform lava crossing (cols 0..32, bidirectional pier-supported)
        b.fillRect(.castleBrick, colRange: 0...3, rowRange: 9...12)
        b.fillRect(.castleBrick, colRange: 4...5, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 14...15, rowRange: 11...12)
        b.fillRect(.lavaTop, colRange: 16...24, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 16...24, rowRange: 14...14)
        b.fillRect(.castleBrick, colRange: 25...26, rowRange: 11...12)
        b.platforms.append(PlatformSpawn(kind: .falling, col: 16.5, row: 9.5, widthSegments: 3))
        b.platforms.append(PlatformSpawn(kind: .falling, col: 21.0, row: 9.5, widthSegments: 3))
        b.enemies.append(EnemySpawn(kind: .podobo, col: 20.0, row: 12.5))

        // Helper to build a 3-tier split maze hall (symmetric forward & backward tier-switching steps):
        // - Lower tier: standing on row 13 (`mario row 11..12`), ceiling at row 9
        // - Middle tier: standing on row 9 (`mario row 7..8`), ceiling at row 5
        // - Upper tier: standing on row 5 (`mario row 3..4`), ceiling at row 2
        func buildThreeTierMazeSection(startC: Int, endC: Int) {
            b.fillRect(.hardBlock, colRange: (startC - 5)...(startC - 4), rowRange: 10...10)
            b.fillRect(.hardBlock, colRange: (startC - 2)...(startC - 1), rowRange: 7...7)
            let shaftCol = endC - 14
            b.fillRect(.castleBrick, colRange: startC...(shaftCol - 1), rowRange: 9...9)
            b.fillRect(.castleBrick, colRange: (shaftCol + 4)...endC, rowRange: 9...9)
            b.set(.hardBlock, col: shaftCol + 1, row: 10)
            b.set(.hardBlock, col: shaftCol + 2, row: 11)
            b.fillRect(.castleBrick, colRange: startC...(shaftCol + 1), rowRange: 5...5)
            b.fillRect(.castleBrick, colRange: (shaftCol + 6)...endC, rowRange: 5...5)
            b.set(.hardBlock, col: shaftCol + 3, row: 7)
            b.set(.hardBlock, col: endC + 2, row: 10)
        }

        // Maze Segment 1 (cols 42..72): Correct Route = LOWER TIER (rows 10...12)
        buildThreeTierMazeSection(startC: 42, endC: 72)
        b.set(.coinTile, col: 56, row: 12)
        b.set(.coinTile, col: 58, row: 12)
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 60.0, row: 8.0)) // guards wrong middle tier
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 71, minRow: 10, maxRow: 12, loopBackCol: 34)
        )

        // Inter-maze lava gap & supply block (cols 75..81)
        b.fillRect(.lavaTop, colRange: 76...77, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 76...77, rowRange: 14...14)
        b.set(.questionPowerUp, col: 80, row: 9)

        // Maze Segment 2 (cols 88..118): Correct Route = MIDDLE TIER (rows 6...8)
        buildThreeTierMazeSection(startC: 88, endC: 118)
        b.set(.usedBlock, col: 103, row: 11)
        b.enemies.append(EnemySpawn(kind: .fireBarClockwise, col: 103.0, row: 11.0, param: 5)) // punishes wrong lower tier
        b.set(.coinTile, col: 104, row: 8)
        b.set(.coinTile, col: 106, row: 8)
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 117, minRow: 6, maxRow: 8, loopBackCol: 80)
        )

        // Maze Segment 3 (cols 130..162): Correct Route = UPPER TIER (rows 3...4)
        buildThreeTierMazeSection(startC: 130, endC: 162)
        b.set(.usedBlock, col: 146, row: 9)
        b.enemies.append(EnemySpawn(kind: .fireBarCounterClockwise, col: 146.0, row: 9.0, param: 5))
        b.set(.coinTile, col: 148, row: 4)
        b.set(.coinTile, col: 150, row: 4)
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 161, minRow: 3, maxRow: 4, loopBackCol: 122)
        )

        // Final Lava Pillar Gauntlet before Bowser (cols 168..192)
        for pitStart in [170, 176, 182] {
            b.fillRect(.lavaTop, colRange: pitStart...(pitStart + 1), rowRange: 13...13)
            b.fillRect(.lavaBody, colRange: pitStart...(pitStart + 1), rowRange: 14...14)
        }
        b.enemies.append(EnemySpawn(kind: .podobo, col: 176.5, row: 12.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 187.0, row: 11.5))

        // World 7 Bowser Arena (param: 7 -> HammerBro true form + fire & hammers)
        b.addBowserArena(bridgeStartCol: 194, bridgeLength: 13, worldNumber: 7)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 198.0, row: 12.5))

        return b.build()
    }

    // MARK: - World 8-1: Iconic 388-Column Hardcore Marathon & Narrow-Pit Sprint Jumps

    private static func buildW8_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w8_1,
            theme: .overworld,
            scenery: .hillsAndClouds,
            timeLimit: 300,
            widthCols: 390,
            checkpointCol: 184
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening pipe & Rapid 1-Tile Sprint Gaps Series #1 (cols 35..64)
        b.addPipe(col: 35, height: 4, hasPiranha: true)
        for pitCol in [46, 48, 51, 54, 57] {
            b.cutPit(cols: pitCol...pitCol)
        }
        b.set(.coinTile, col: 64, row: 8)

        // Pipe Trio, Hidden 1-UP at col 80, and Bonus Pipe at col 104 (cols 76..118)
        b.addPipe(col: 76, height: 4, hasPiranha: true)
        b.set(.hiddenOneUp, col: 80, row: 8)
        b.addPipe(col: 82, height: 3, hasPiranha: true)
        b.set(.coinTile, col: 89, row: 8)
        b.addPipe(col: 94, height: 4, hasPiranha: true)
        b.set(.coinTile, col: 98, row: 8)

        b.addPipe(col: 104, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 104,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )
        b.set(.coinTile, col: 109, row: 4)
        b.set(.coinTile, col: 110, row: 4)
        b.addPipe(col: 115, height: 2, hasPiranha: false) // Return pipe from subArea 0

        // Pipe & Enclosed Multi-Coin Brick Bastion (cols 140..164)
        b.addPipe(col: 140, height: 3, hasPiranha: true)
        b.fillRect(.hardBlock, colRange: 153...153, rowRange: 9...12)
        b.fillRect(.brick, colRange: 154...157, rowRange: 5...5)
        b.set(.brickMultiCoin, col: 158, row: 5)
        b.set(.hiddenCoin, col: 158, row: 9)
        b.fillRect(.brick, colRange: 159...162, rowRange: 5...5)
        b.fillRect(.hardBlock, colRange: 163...163, rowRange: 9...12)

        // Rapid 1-Tile Sprint Gaps Series #2 + Starman Brick Row (cols 169..204)
        for pitCol in [169, 171, 174, 176, 179] {
            b.cutPit(cols: pitCol...pitCol)
        }
        b.fillRect(.brick, colRange: 184...185, rowRange: 8...8)
        b.set(.brickStar, col: 186, row: 8)
        b.fillRect(.brick, colRange: 187...191, rowRange: 8...8)
        b.set(.brickPowerUp, col: 189, row: 8)
        for pitCol in [197, 199, 201] {
            b.cutPit(cols: pitCol...pitCol)
        }

        // Famous 6-Col Running Jump Chasm & 3-Pipe Canyon (cols 210..250)
        b.fillRect(.hardBlock, colRange: 210...210, rowRange: 11...12)
        b.cutPit(cols: 221...226)
        b.set(.coinTile, col: 223, row: 8)
        b.set(.coinTile, col: 224, row: 8)

        b.cutPit(cols: 237...237)
        b.addPipe(col: 238, height: 3, hasPiranha: true)
        b.cutPit(cols: 240...241)
        b.addPipe(col: 242, height: 4, hasPiranha: true)
        b.cutPit(cols: 244...245)
        b.addPipe(col: 246, height: 4, hasPiranha: true)

        // Staircase (bidirectional terraced) & High-Speed Double Chasms (cols 275..326)
        b.addAscendingStairs(startCol: 275, height: 6)
        b.fillRect(.hardBlock, colRange: 281...281, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 282...282, rowRange: 11...12)
        b.set(.coinTile, col: 283, row: 8)
        b.set(.coinTile, col: 284, row: 8)
        b.cutPit(cols: 290...292)
        b.set(.coinTile, col: 291, row: 8)
        b.cutPit(cols: 295...297)
        b.set(.coinTile, col: 296, row: 8)

        b.fillRect(.hardBlock, colRange: 303...303, rowRange: 11...12)
        b.fillRect(.hardBlock, colRange: 307...307, rowRange: 11...12)
        b.cutPit(cols: 314...318)
        b.set(.coinTile, col: 316, row: 8)
        b.set(.coinTile, col: 317, row: 8)
        b.cutPit(cols: 320...323)
        b.set(.coinTile, col: 321, row: 8)
        b.set(.coinTile, col: 322, row: 8)

        // Final Pipes & Signature Slotted 8-1 Pillar Staircase (cols 344..386)
        b.addPipe(col: 344, height: 3, hasPiranha: true)
        b.addPipe(col: 355, height: 2, hasPiranha: false)

        b.cutPit(cols: 359...359)
        b.fillRect(.hardBlock, colRange: 360...360, rowRange: 11...12)
        b.cutPit(cols: 361...361)
        b.fillRect(.hardBlock, colRange: 362...362, rowRange: 9...12)
        b.cutPit(cols: 363...363)
        b.fillRect(.hardBlock, colRange: 364...364, rowRange: 7...12)
        b.cutPit(cols: 365...365)
        b.fillRect(.hardBlock, colRange: 366...367, rowRange: 5...12)

        b.addGoalFlagAndCastle(flagCol: 376, castleCol: 380)

        // Authentic 8-1 Enemy Battalions (Buzzy Beetles, Goomba Trios, Koopa Trios, Paratroopas)
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 18.0, row: 12.0))
        for g in [26.0, 27.5, 29.0, 32.0, 33.5] {
            b.enemies.append(EnemySpawn(kind: .goomba, col: g, row: 12.0))
        }
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 45.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 61.0, row: 11.5))
        for g in [71.0, 72.5, 74.0] {
            b.enemies.append(EnemySpawn(kind: .goomba, col: g, row: 12.0))
        }
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 81.0, row: 12.0))
        for g in [111.0, 112.5, 114.0] {
            b.enemies.append(EnemySpawn(kind: .goomba, col: g, row: 12.0))
        }
        for k in [119.0, 127.0, 129.0, 133.0, 135.0] {
            b.enemies.append(EnemySpawn(kind: .koopaGreen, col: k, row: 11.5))
        }
        for g in [149.0, 150.5, 152.0] {
            b.enemies.append(EnemySpawn(kind: .goomba, col: g, row: 12.0))
        }
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 166.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 172.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 178.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 212.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 254.0, row: 12.0))
        for g in [260.0, 261.5, 267.0, 268.5] {
            b.enemies.append(EnemySpawn(kind: .goomba, col: g, row: 12.0))
        }
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 285.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 305.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 332.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .koopaRed, col: 342.0, row: 11.5))

        b.subAreas = [
            makeUndergroundCoinSubArea(id: 0, returnExitCol: 115.5, returnExitRow: 10.0)
        ]

        return b.build()
    }

    // MARK: - World 8-2: Lakitu Ambush + Spring Cliff + Bullet Bill Battery

    private static func buildW8_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w8_2,
            theme: .overworld,
            scenery: .treesAndFences,
            timeLimit: 400,
            widthCols: 228,
            checkpointCol: 104
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening Cliff Staircase & Lakitu High Wall (cols 15..36)
        b.cutPit(cols: 15...15)
        b.addAscendingStairs(startCol: 17, height: 4)
        b.cutPit(cols: 21...21)
        b.fillRect(.hardBlock, colRange: 22...22, rowRange: 7...12)
        b.fillRect(.hardBlock, colRange: 23...23, rowRange: 6...12)
        b.fillRect(.hardBlock, colRange: 24...25, rowRange: 5...12)
        b.fillRect(.hardBlock, colRange: 26...26, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 27...27, rowRange: 11...12)

        for c in 29...32 {
            b.set(c == 30 ? .questionPowerUp : .questionCoin, col: c, row: 8)
        }
        b.cutPit(cols: 36...36)

        // Signature Jumpspring Cliff + 32-Tile Sky Brick Highway + 1-UP Brick (cols 43..75)
        b.set(.brick, col: 43, row: 5)
        b.set(.brickOneUp, col: 44, row: 5)
        b.addSpring(col: 44, baseRow: 12)
        b.fillRect(.brick, colRange: 45...75, rowRange: 5...5)
        for pitCol in [45, 50, 52, 56, 63] {
            b.cutPit(cols: pitCol...pitCol)
        }

        // Bullet Bill Cannon Gauntlet (cols 77..132)
        b.fillRect(.brick, colRange: 77...78, rowRange: 9...9)
        b.cutPit(cols: 78...79)
        b.cutPit(cols: 84...84)
        b.addCannon(col: 85, height: 2)
        b.addCannon(col: 93, height: 3)
        b.set(.brick, col: 99, row: 9)
        b.set(.brickPowerUp, col: 100, row: 9)
        b.addCannon(col: 105, height: 2)
        b.fillRect(.brick, colRange: 110...111, rowRange: 9...9)
        b.addCannon(col: 115, height: 2)
        b.set(.brick, col: 118, row: 9)
        b.addCannon(col: 119, height: 4)
        b.set(.brickMultiCoin, col: 120, row: 9)
        b.addCannon(col: 125, height: 3)

        // Piranha Pipes, 6-Col Chasm & Secret Vault Pipe at col 156 (cols 131..166)
        b.addPipe(col: 131, height: 2, hasPiranha: true)
        b.cutPit(cols: 138...138)
        b.addPipe(col: 142, height: 2, hasPiranha: true)
        b.cutPit(cols: 144...144)
        b.cutPit(cols: 146...146)
        b.cutPit(cols: 148...153)

        b.addPipe(col: 156, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 156,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )
        b.addPipe(col: 163, height: 2, hasPiranha: false) // Return pipe from subArea 0

        // Final Cannon Cliff & Slotted Staircase (cols 174..224)
        b.cutPit(cols: 174...174)
        b.addCannon(col: 175, height: 2)
        b.cutPit(cols: 176...178)
        b.addAscendingStairs(startCol: 182, height: 5)
        b.fillRect(.hardBlock, colRange: 187...187, rowRange: 10...12)
        b.addCannon(col: 191, height: 3)

        b.addAscendingStairs(startCol: 199, height: 3)
        b.cutPit(cols: 202...202)
        b.fillRect(.hardBlock, colRange: 203...203, rowRange: 8...12)
        b.cutPit(cols: 204...205)
        b.fillRect(.hardBlock, colRange: 206...207, rowRange: 5...12)
        b.addGoalFlagAndCastle(flagCol: 216, castleCol: 220)

        // Lakitu, Paratroopas, and Buzzy Beetles
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 18.0, row: 9.5))
        b.enemies.append(EnemySpawn(kind: .lakitu, col: 22.0, row: 3.0))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 58.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 68.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 91.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 111.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 121.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 123.5, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 139.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 170.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 184.0, row: 8.0))
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 189.0, row: 12.0))

        b.subAreas = [
            makeUndergroundCoinSubArea(id: 0, returnExitCol: 163.5, returnExitRow: 10.0)
        ]

        return b.build()
    }

    // MARK: - World 8-3: Fortress Outer Wall & 8-Hammer-Bro Elite Defense Line

    private static func buildW8_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w8_3,
            theme: .overworld,
            scenery: .treesAndFences,
            timeLimit: 300,
            widthCols: 230,
            checkpointCol: 108
        )
        b.fillGround()

        // Fortress exterior battlement wall accents & clouds
        for base in stride(from: 6, to: 220, by: 32) {
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base + 2, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 8, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .treeSmall, col: base + 14, row: 11))
        }

        // Opening Cannons & Flanking Pipe (cols 18..58, matching ref/mw_SMB_Fortress_Screenshot.png)
        b.addCannon(col: 18, height: 2)
        b.addCannon(col: 34, height: 3)
        b.addPipe(col: 50, height: 4, hasPiranha: true)
        b.addPipe(col: 57, height: 3, hasPiranha: true)

        // Hammer Bro Double-Deck Bastion #1 + V-Canyon Stairs (cols 60..77)
        b.fillRect(.brick, colRange: 60...67, rowRange: 9...9)
        b.fillRect(.brick, colRange: 60...65, rowRange: 5...5)
        b.set(.brickPowerUp, col: 66, row: 5)
        b.set(.brick, col: 67, row: 5)

        b.cutPit(cols: 69...70)
        b.addDescendingStairs(startCol: 71, height: 4)
        b.cutPit(cols: 75...76)

        // Mid-field Cannon, Guard Pillars & Flanking Pipe (cols 86..113)
        b.addCannon(col: 86, height: 2)
        b.fillRect(.hardBlock, colRange: 95...95, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 107...108, rowRange: 9...12)
        b.addPipe(col: 112, height: 3, hasPiranha: true)

        // Hammer Bro Double-Deck Bastion #2 + Twin Pit Pipe (cols 115..130)
        b.fillRect(.brick, colRange: 115...122, rowRange: 9...9)
        b.fillRect(.brick, colRange: 115...122, rowRange: 5...5)
        b.set(.brickPowerUp, col: 116, row: 5)

        b.cutPit(cols: 124...125)
        b.addPipe(col: 126, height: 4, hasPiranha: true)
        b.cutPit(cols: 128...129)

        // Ground Elite Hammer Bro Corridor (cols 135..192 — clean level ground per 1985 SMB1)
        b.addPipe(col: 168, height: 3, hasPiranha: true)
        b.set(.brickMultiCoin, col: 190, row: 9)

        // Iconic 8-3 Floating Stepping-Stone Staircase over Chasm (cols 195..207, bidirectional return-stepped)
        b.fillRect(.hardBlock, colRange: 195...195, rowRange: 11...12)
        b.cutPit(cols: 196...204)
        b.set(.hardBlock, col: 198, row: 11)
        b.set(.hardBlock, col: 200, row: 9)
        b.set(.hardBlock, col: 202, row: 7)
        b.fillRect(.hardBlock, colRange: 204...205, rowRange: 5...5)
        b.fillRect(.hardBlock, colRange: 205...205, rowRange: 6...12)
        b.fillRect(.hardBlock, colRange: 206...206, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 207...207, rowRange: 11...12)

        b.addGoalFlagAndCastle(flagCol: 214, castleCol: 219)

        // Authentic 8-Hammer-Bro Defense Line + Paratroopas + Koopa
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 30.0, row: 10.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 63.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 65.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .paratroopaRed, col: 92.0, row: 8.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 117.0, row: 7.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 119.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .koopaGreen, col: 135.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 146.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 159.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 177.0, row: 11.5))
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 185.0, row: 11.5))

        return b.build()
    }

    // MARK: - World 8-4: Ultimate Pipe-Maze Castle + Underwater Firebar Tunnel + True Bowser & Princess

    private static func buildW8_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w8_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 400,
            widthCols: 288,
            startCol: 2.5,
            startRow: 8.0,
            checkpointCol: 130
        )
        b.fillGround()
        b.fillRect(.castleBrick, colRange: 0...287, rowRange: 2...3)
        b.fillRect(.castleBrick, colRange: 246...249, rowRange: 2...5)

        // ---------------------------------------------------------------------
        // SECTION 1 (cols 0..64): Lava Moat, Return Pipe (col 18), Decoy Pipe & Correct Pipe #1 (col 52)
        // ---------------------------------------------------------------------
        b.fillRect(.castleBrick, colRange: 0...4, rowRange: 9...12)
        b.fillRect(.castleBrick, colRange: 5...6, rowRange: 10...12)
        b.fillRect(.lavaTop, colRange: 11...15, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 11...15, rowRange: 14...14)

        b.addPipe(col: 18, height: 3, hasPiranha: false) // Loopback anchor pipe
        b.enemies.append(EnemySpawn(kind: .goomba, col: 27.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 28.5, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .goomba, col: 30.0, row: 12.0))

        // Decoy Pipe A (col 36 -> loops back to col 18)
        b.addPipe(col: 36, height: 3, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 36,
                row: 10,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 18.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )

        // Correct Pipe #1 (col 52 -> advances to Section 2 col 70)
        b.addPipe(col: 52, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 52,
                row: 9,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 70.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )
        // Walking past Pipe #1 triggers classic 8-4 endless loopback (`LoopCmdYPosition = $F0` equivalent)
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 61, minRow: 0, maxRow: 1, loopBackCol: 18)
        )
        b.fillRect(.castleBrick, colRange: 64...67, rowRange: 2...14)

        // ---------------------------------------------------------------------
        // SECTION 2 (cols 68..124): Moving Platform Lava Chasm & Elevated Correct Pipe #2 (col 90)
        // ---------------------------------------------------------------------
        b.addPipe(col: 70, height: 3, hasPiranha: false)
        b.fillRect(.lavaTop, colRange: 75...85, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 75...85, rowRange: 14...14)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 77.0,
                row: 11.0,
                widthSegments: 3,
                minPos: 75.0 * 16.0,
                maxPos: 83.0 * 16.0
            )
        )

        // Stepping stones (both sides for bidirectional recovery) + Elevated stone deck + Correct Pipe #2 (col 90 -> Section 3 col 130)
        b.set(.hardBlock, col: 87, row: 11)
        b.fillRect(.hardBlock, colRange: 88...93, rowRange: 9...9)
        b.set(.hardBlock, col: 95, row: 11)
        b.addPipe(col: 90, height: 2, baseRow: 8, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 90,
                row: 7,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 130.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )

        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 102.0, row: 12.0))
        b.addPipe(col: 108, height: 4, hasPiranha: true) // Decoy pipe
        b.pipes.append(
            PipeTrigger(
                col: 108,
                row: 9,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 18.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 119, minRow: 0, maxRow: 1, loopBackCol: 18)
        )
        b.fillRect(.castleBrick, colRange: 124...127, rowRange: 2...14)

        // ---------------------------------------------------------------------
        // SECTION 3 (cols 128..186): Paratroopas, Decoy Pipe & Suspended Correct Pipe #3 (col 162)
        // ---------------------------------------------------------------------
        b.addPipe(col: 130, height: 3, hasPiranha: false)
        b.set(.questionPowerUp, col: 136, row: 9)
        b.enemies.append(EnemySpawn(kind: .buzzyBeetle, col: 139.0, row: 12.0))
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 144.0, row: 10.5))

        // Decoy Pipe C (col 148 -> loops back to col 18)
        b.addPipe(col: 148, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 148,
                row: 9,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 18.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )

        // Stepping blocks (bidirectional) + hidden coin block leading up to Correct Pipe #3 (col 162 -> Section 4 col 192)
        b.set(.hardBlock, col: 157, row: 10)
        b.set(.hiddenCoin, col: 159, row: 9)
        b.fillRect(.hardBlock, colRange: 161...164, rowRange: 9...9)
        b.set(.hardBlock, col: 166, row: 11)
        b.addPipe(col: 162, height: 2, baseRow: 8, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 162,
                row: 7,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 192.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )
        b.enemies.append(EnemySpawn(kind: .paratroopaGreen, col: 172.0, row: 10.5))
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 182, minRow: 0, maxRow: 1, loopBackCol: 18)
        )
        b.fillRect(.castleBrick, colRange: 186...189, rowRange: 2...14)

        // ---------------------------------------------------------------------
        // SECTION 4 (cols 190..226): Flying Cheep-Cheep Hall & Pipe #4 into Underwater Firebar Tunnel
        // ---------------------------------------------------------------------
        b.addPipe(col: 192, height: 3, hasPiranha: false)
        b.enemies.append(EnemySpawn(kind: .cheepRed, col: 200.0, row: 12.5, param: 1))
        b.enemies.append(EnemySpawn(kind: .cheepRed, col: 210.0, row: 12.5, param: 1))

        b.addPipe(col: 204, height: 4, hasPiranha: true) // Decoy pipe
        b.pipes.append(
            PipeTrigger(
                col: 204,
                row: 9,
                entryDirection: .down,
                destinationSubArea: nil,
                exitCol: 18.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )

        // Correct Pipe #4 (col 215 -> Underwater Firebar Tunnel `subArea 0`!)
        b.addPipe(col: 215, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 215,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 3.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )
        b.mazeCheckpoints.append(
            MazeCheckpoint(checkCol: 222, minRow: 0, maxRow: 1, loopBackCol: 18)
        )
        b.fillRect(.castleBrick, colRange: 225...228, rowRange: 2...14)

        // ---------------------------------------------------------------------
        // SECTION 5 (cols 229..279): Final Hammer Bro Guard, Podobo Lava Pit, True Bowser & Princess!
        // ---------------------------------------------------------------------
        b.addPipe(col: 230, height: 3, hasPiranha: false) // Return pipe from Underwater SubArea 0
        b.enemies.append(EnemySpawn(kind: .hammerBro, col: 238.0, row: 11.5))

        b.fillRect(.lavaTop, colRange: 243...245, rowRange: 13...13)
        b.fillRect(.lavaBody, colRange: 243...245, rowRange: 14...14)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 244.0, row: 12.5))

        // True Bowser Final Showdown (`worldNumber: 8` -> spawns `.bowser` param=8 + `.princess`!)
        b.addBowserArena(bridgeStartCol: 250, bridgeLength: 13, worldNumber: 8)
        b.enemies.append(EnemySpawn(kind: .podobo, col: 254.0, row: 12.5))

        b.subAreas = [
            makeW8_4UnderwaterFirebarSubArea(id: 0, returnExitCol: 230.5, returnExitRow: 9.0)
        ]

        return b.build()
    }

    /// Authentic 1985 `L_WaterArea3`: World 8-4's submerged castle tunnel filled with rotating Firebars and Bloopers.
    private static func makeW8_4UnderwaterFirebarSubArea(
        id: Int,
        returnExitCol: Double,
        returnExitRow: Double
    ) -> SubAreaDefinition {
        let w = 74
        let h = 15
        var tiles = Array(repeating: TileKind.empty, count: w * h)

        func put(_ kind: TileKind, _ c: Int, _ r: Int) {
            guard c >= 0, c < w, r >= 0, r < h else { return }
            tiles[r * w + c] = kind
        }

        // Castle stone ceiling & seabed floor
        for c in 0..<w {
            put(.castleBrick, c, 2)
            put(.castleBrick, c, 3)
            put(.castleBrick, c, 13)
            put(.castleBrick, c, 14)
        }
        for r in 2...12 {
            put(.castleBrick, 0, r)
        }

        // Entry pipe at col 3
        put(.pipeTopLeft, 3, 10)
        put(.pipeTopRight, 4, 10)
        for r in 11...12 {
            put(.pipeBodyLeft, 3, r)
            put(.pipeBodyRight, 4, r)
        }

        // Narrow stone choke-gates & 5 Firebar anchors (modeled directly on L_WaterArea3 + E_WaterArea3)
        for c in 10...14 {
            put(.castleBrick, c, 4)
            put(.castleBrick, c, 12)
        }
        put(.usedBlock, 20, 8)
        put(.usedBlock, 31, 10)
        put(.usedBlock, 40, 7)
        for c in 38...41 {
            put(.castleBrick, c, 12)
        }
        put(.usedBlock, 52, 9)
        put(.usedBlock, 58, 8)

        // Castle ceiling funnel & stone cliff guiding swimmer directly into right-entering exit pipe at col 68 (rows 11..12)
        for c in 63...67 {
            for r in 2...9 {
                put(.castleBrick, c, r)
            }
        }
        for c in 68..<w {
            for r in 2...10 {
                put(.castleBrick, c, r)
            }
        }
        put(.sidePipeTopLeft, 68, 11)
        put(.sidePipeBottomLeft, 68, 12)
        for c in 69..<w {
            put(.sidePipeTopRight, c, 11)
            put(.sidePipeBottomRight, c, 12)
        }

        let enemies: [EnemySpawn] = [
            EnemySpawn(kind: .fireBarClockwise, col: 20.0, row: 8.0, param: 6),
            EnemySpawn(kind: .blooper, col: 27.0, row: 9.5),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 31.0, row: 10.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 40.0, row: 7.0, param: 6),
            EnemySpawn(kind: .blooper, col: 47.0, row: 9.0),
            EnemySpawn(kind: .fireBarClockwise, col: 52.0, row: 9.0, param: 6),
            EnemySpawn(kind: .blooper, col: 55.0, row: 7.5),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 58.0, row: 8.0, param: 6)
        ]

        let exitPipe = PipeTrigger(
            col: 68,
            row: 11,
            entryDirection: .right,
            destinationSubArea: nil,
            exitLevel: nil,
            exitCol: returnExitCol,
            exitRow: returnExitRow,
            exitDirection: .up
        )

        return SubAreaDefinition(
            id: id,
            theme: .underwater,
            scenery: .castleInterior,
            widthCols: w,
            heightRows: h,
            startCol: 3.5,
            startRow: 8.5,
            cameraLocked: false,
            tiles: tiles,
            enemies: enemies,
            platforms: [],
            pipes: [exitPipe],
            banners: []
        )
    }
}
