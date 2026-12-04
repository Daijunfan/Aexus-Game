import Foundation
import MarioCore

/// Authentic 1985 NES *Super Mario Bros.* level definitions for Worlds 3, 4, and 5
/// (Stages 3-1 through 5-4, 12 distinct full-length stages + secret underground, cloud,
/// underwater, and Warp Zone sub-areas, verified for seamless bidirectional camera scrolling).
public enum World3To5Levels {
    public static func all() -> [LevelDefinition] {
        [
            buildWorld3_1(),
            buildWorld3_2(),
            buildWorld3_3(),
            buildWorld3_4(),
            buildWorld4_1(),
            buildWorld4_2(),
            buildWorld4_3(),
            buildWorld4_4(),
            buildWorld5_1(),
            buildWorld5_2(),
            buildWorld5_3(),
            buildWorld5_4()
        ]
    }

    // MARK: - Shared Helpers

    private static func addCoinRow(_ b: inout LevelBuilder, cols: ClosedRange<Int>, row: Int) {
        for c in cols {
            b.set(.coinTile, col: c, row: row)
        }
    }

    private static func cutLavaPit(_ b: inout LevelBuilder, cols: ClosedRange<Int>) {
        b.fillRect(.empty, colRange: cols, rowRange: 4...12)
        for c in cols {
            b.set(.lavaTop, col: c, row: 13)
            b.set(.lavaBody, col: c, row: 14)
        }
    }

    private static func addBridgeSpan(_ b: inout LevelBuilder, cols: ClosedRange<Int>, bridgeRow: Int) {
        for c in cols {
            if bridgeRow - 1 >= 2 {
                b.set(.bridgeRail, col: c, row: bridgeRow - 1)
            }
            b.set(.bridge, col: c, row: bridgeRow)
        }
    }

    private static func addTreesAndFencesScenery(_ b: inout LevelBuilder) {
        var base = 0
        while base < b.widthCols {
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 4, row: 3))
            b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: base + 11, row: 10))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 14, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 15, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .treeSmall, col: base + 19, row: 11))
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 22, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .treeSmall, col: base + 29, row: 11))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 33, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: base + 38, row: 10))
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base + 41, row: 3))
            base += 48
        }
    }

    private static func addCloudSkyScenery(_ b: inout LevelBuilder) {
        var base = 0
        while base < b.widthCols {
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 3, row: 3))
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 11, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 20, row: 11))
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base + 28, row: 3))
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 37, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 43, row: 2))
            base += 48
        }
    }

    private static func addBalanceLiftPair(
        _ b: inout LevelBuilder,
        leftCol: Int,
        leftRow: Double,
        rightCol: Int,
        rightRow: Double,
        widthSegments: Int = 3,
        minY: Double = 56,
        maxY: Double = 192
    ) {
        let leftIndex = b.platforms.count
        let rightIndex = leftIndex + 1
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: Double(leftCol),
                row: leftRow,
                widthSegments: widthSegments,
                minPos: minY,
                maxPos: maxY,
                phase: 0,
                linkedIndex: rightIndex
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: Double(rightCol),
                row: rightRow,
                widthSegments: widthSegments,
                minPos: minY,
                maxPos: maxY,
                phase: .pi,
                linkedIndex: leftIndex
            )
        )
    }

    /// Builds an underground coin & power-up bonus chamber matching SMB1 `$c2` (`L_UndergroundArea3`) variants.
    private static func makeUndergroundBonusSubArea(
        id: Int,
        variant: Int,
        exitCol: Double,
        exitRow: Double
    ) -> SubAreaDefinition {
        var sub = LevelBuilder(
            id: .w3_1,
            theme: .underground,
            scenery: .none,
            widthCols: 16,
            heightRows: 15,
            startCol: 2.0,
            startRow: 3.0
        )
        sub.fillGround(from: 0, to: 15, groundTile: .ground)
        sub.fillRect(.brick, colRange: 0...0, rowRange: 2...12)

        switch variant {
        case 3:
            // World 3-1 diamond brick & coin vault (ROM $c2 page 4; cols 1..3 open drop shaft)
            sub.fillCeiling(from: 4, to: 10, row: 2, tile: .brick)
            sub.fillRect(.brick, colRange: 4...4, rowRange: 6...9)
            sub.fillRect(.brick, colRange: 5...5, rowRange: 6...7)
            sub.set(.brickPowerUp, col: 6, row: 6)
            sub.fillRect(.brick, colRange: 7...9, rowRange: 6...7)
            sub.fillRect(.brick, colRange: 10...10, rowRange: 6...9)
            addCoinRow(&sub, cols: 5...9, row: 5)
            addCoinRow(&sub, cols: 6...8, row: 4)
            addCoinRow(&sub, cols: 5...9, row: 9)
            addCoinRow(&sub, cols: 6...8, row: 10)
        case 4:
            // World 4-1 / 4-2 raised brick shelf with 17 coins + hidden power-up
            sub.fillCeiling(from: 4, to: 11, row: 2, tile: .brick)
            sub.fillRect(.brick, colRange: 3...3, rowRange: 9...11)
            sub.fillRect(.brick, colRange: 4...9, rowRange: 9...9)
            sub.fillRect(.brick, colRange: 10...10, rowRange: 9...11)
            sub.set(.brickPowerUp, col: 11, row: 9)
            addCoinRow(&sub, cols: 3...10, row: 8)
            addCoinRow(&sub, cols: 3...11, row: 12)
        default:
            // World 5-1 double-row upper coin gallery + multi-coin brick
            sub.fillCeiling(from: 4, to: 11, row: 2, tile: .brick)
            sub.fillRect(.brick, colRange: 3...3, rowRange: 6...7)
            sub.fillRect(.brick, colRange: 4...8, rowRange: 7...7)
            sub.fillRect(.brick, colRange: 9...9, rowRange: 3...7)
            sub.set(.brickMultiCoin, col: 10, row: 7)
            addCoinRow(&sub, cols: 4...8, row: 5)
            addCoinRow(&sub, cols: 4...8, row: 6)
        }

        // Seamless L-joint right-hand exit pipe + continuous vertical pipe shaft (cols 14..15, rows 2..12)
        sub.addForkedExitPipe(mouthCol: 13, topRow: 11, shaftTopRow: 2)

        let exitPipe = PipeTrigger(
            col: 13,
            row: 11,
            entryDirection: .right,
            destinationSubArea: nil,
            exitCol: exitCol,
            exitRow: exitRow,
            exitDirection: .up
        )

        return SubAreaDefinition(
            id: id,
            theme: .underground,
            scenery: .none,
            widthCols: 16,
            heightRows: 15,
            startCol: 2.0,
            startRow: 3.0,
            cameraLocked: true,
            tiles: sub.tiles,
            pipes: [exitPipe]
        )
    }

    /// Builds a sky beanstalk Coin Heaven bonus area (`$34` night or `$2b` day).
    private static func makeCloudCoinHeavenSubArea(
        id: Int,
        night: Bool,
        fallExitCol: Double
    ) -> SubAreaDefinition {
        let width = 76
        var sub = LevelBuilder(
            id: .w3_1,
            theme: night ? .athleticNight : .athletic,
            scenery: .cloudsOnly,
            widthCols: width,
            heightRows: 15,
            startCol: 3.0,
            startRow: 11.0
        )
        // Starting cloud platform and landing cloud platform; cloud ride carries Mario across sky coins
        sub.fillRect(.cloudPlat, colRange: 0...11, rowRange: 12...12)
        sub.fillRect(.cloudPlat, colRange: 58...70, rowRange: 12...12)

        addCoinRow(&sub, cols: 14...29, row: 6)
        addCoinRow(&sub, cols: 33...48, row: 5)
        addCoinRow(&sub, cols: 50...56, row: 6)
        addCoinRow(&sub, cols: 61...66, row: 11)

        if night {
            for c in stride(from: 34, through: 50, by: 4) {
                sub.set(.brick, col: c, row: 8)
            }
        }

        let cloudPlatform = PlatformSpawn(
            kind: .cloudRide,
            col: 12.0,
            row: 11.0,
            widthSegments: 3,
            minPos: 12.0 * 16.0,
            maxPos: 58.0 * 16.0,
            phase: 0
        )

        return SubAreaDefinition(
            id: id,
            theme: night ? .athleticNight : .athletic,
            scenery: .cloudsOnly,
            widthCols: width,
            heightRows: 15,
            startCol: 3.0,
            startRow: 11.0,
            cameraLocked: false,
            tiles: sub.tiles,
            platforms: [cloudPlatform],
            fallExitCol: fallExitCol
        )
    }

    // MARK: - World 3-1 (Night Overworld: Hammer Bros, Spring, Vine Cloud Heaven & 1-UP Staircase)

    private static func buildWorld3_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w3_1,
            theme: .overworldNight,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 216,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 96
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening question blocks & bricks (1985 ROM L_GroundArea5)
        b.set(.questionCoin, col: 16, row: 9)
        b.set(.questionCoin, col: 19, row: 8)
        b.set(.questionPowerUp, col: 22, row: 8)
        b.fillRect(.brick, colRange: 26...28, rowRange: 9...9)

        // Pipe trio & underground bonus entrance at col 38
        b.addPipe(col: 32, height: 3, hasPiranha: true)
        b.addPipe(col: 38, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 38,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )
        b.cutPit(cols: 45...47)
        b.addPipe(col: 57, height: 3, hasPiranha: true)
        b.set(.brick, col: 61, row: 9)
        b.addPipe(col: 67, height: 2, hasPiranha: false) // Bonus exit pipe

        // High bridge over water chasm + hidden 1-UP block & Starman brick
        b.addAscendingStairs(startCol: 73, height: 4)
        b.cutPit(cols: 77...84)
        addBridgeSpan(&b, cols: 77...84, bridgeRow: 8)
        b.set(.hiddenOneUp, col: 82, row: 5)
        b.fillRect(.hardBlock, colRange: 85...85, rowRange: 9...12)
        b.cutPit(cols: 86...87)
        b.fillRect(.hardBlock, colRange: 88...88, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 89...89, rowRange: 11...12)
        b.set(.brickStar, col: 90, row: 5)
        b.fillRect(.brick, colRange: 91...92, rowRange: 5...5)

        // Twin-deck Hammer Bros arena
        b.addPipe(col: 103, height: 4, hasPiranha: true)
        b.fillRect(.brick, colRange: 111...121, rowRange: 9...9)
        b.fillRect(.brick, colRange: 111...112, rowRange: 5...5)
        b.set(.questionCoin, col: 113, row: 5)
        b.fillRect(.brick, colRange: 114...116, rowRange: 5...5)
        b.set(.questionPowerUp, col: 117, row: 5)
        b.fillRect(.brick, colRange: 118...120, rowRange: 5...5)

        // Jumpspring + gap + vine brick to Night Cloud Coin Heaven
        b.addSpring(col: 126)
        b.cutPit(cols: 128...131)
        b.fillRect(.brick, colRange: 129...131, rowRange: 8...8)
        b.fillRect(.brick, colRange: 129...130, rowRange: 5...5)
        b.set(.brickVine, col: 131, row: 5)
        b.vineSubAreaID = 1

        // Bidirectional 4-step plateau staircase & twin double-decker question formations
        b.addAscendingStairs(startCol: 136, height: 4, topLandingExtraCols: 2)
        b.cutPit(cols: 142...143)

        b.set(.brick, col: 150, row: 5)
        b.set(.questionCoin, col: 151, row: 5)
        b.set(.brick, col: 152, row: 5)
        b.set(.brick, col: 150, row: 9)
        b.set(.questionCoin, col: 151, row: 9)
        b.set(.brick, col: 152, row: 9)

        b.set(.brick, col: 155, row: 5)
        b.set(.questionCoin, col: 156, row: 5)
        b.set(.brick, col: 157, row: 5)
        b.set(.brick, col: 155, row: 9)
        b.set(.questionPowerUp, col: 156, row: 9)
        b.set(.brick, col: 157, row: 9)

        b.set(.brick, col: 166, row: 9)
        b.set(.brickMultiCoin, col: 167, row: 9)
        b.fillRect(.brick, colRange: 168...170, rowRange: 9...9)

        // Bidirectional stepped hurdle before pit 177..179 (3-high -> 4-high -> 2-high)
        b.fillRect(.hardBlock, colRange: 174...174, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 175...175, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 176...176, rowRange: 11...12)
        b.cutPit(cols: 177...179)

        // Classic 3-1 8-step final staircase (famous infinite 1-UP shell bounce setup)
        b.addAscendingStairs(startCol: 183, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 200, castleCol: 204)

        // Enemies (exact ROM placements)
        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .paratroopaGreen, col: 25, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 28, row: 10.5),
            EnemySpawn(kind: .goomba, col: 36, row: 12.0),
            EnemySpawn(kind: .goomba, col: 52, row: 12.0),
            EnemySpawn(kind: .goomba, col: 53.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 55, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 65, row: 11.5),
            EnemySpawn(kind: .goomba, col: 80, row: 7.0),
            EnemySpawn(kind: .goomba, col: 81.5, row: 7.0),
            EnemySpawn(kind: .goomba, col: 83, row: 7.0),
            EnemySpawn(kind: .goomba, col: 98, row: 12.0),
            EnemySpawn(kind: .goomba, col: 99.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 101.5, row: 11.5),
            EnemySpawn(kind: .hammerBro, col: 113, row: 7.5),
            EnemySpawn(kind: .hammerBro, col: 117, row: 11.5),
            EnemySpawn(kind: .goomba, col: 139, row: 8.0),
            EnemySpawn(kind: .goomba, col: 140.5, row: 8.0),
            EnemySpawn(kind: .koopaGreen, col: 149, row: 11.5),
            EnemySpawn(kind: .koopaRed, col: 152, row: 3.5),
            EnemySpawn(kind: .goomba, col: 158, row: 12.0),
            EnemySpawn(kind: .goomba, col: 159.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 161, row: 12.0),
            EnemySpawn(kind: .paratroopaGreen, col: 165, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 171, row: 11.5),
            // Iconic twin Koopas descending final staircase for 1-UP shell bounce
            EnemySpawn(kind: .koopaRed, col: 188, row: 6.5),
            EnemySpawn(kind: .koopaGreen, col: 190, row: 4.5)
        ])

        b.subAreas = [
            makeUndergroundBonusSubArea(id: 0, variant: 3, exitCol: 67.5, exitRow: 10.0),
            makeCloudCoinHeavenSubArea(id: 1, night: true, fallExitCol: 163.0)
        ]

        return b.build()
    }

    // MARK: - World 3-2 (Night Flatland Shell-Chain Gauntlet)

    private static func buildWorld3_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w3_2,
            theme: .overworldNight,
            scenery: .treesAndFences,
            timeLimit: 300,
            widthCols: 224,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 102
        )
        b.fillGround()
        addTreesAndFencesScenery(&b)

        // Low shell-ricochet block, coin trio & elevated power-up pillar (ROM L_GroundArea22)
        b.set(.hardBlock, col: 49, row: 12)
        addCoinRow(&b, cols: 55...57, row: 9)
        b.fillRect(.hardBlock, colRange: 60...60, rowRange: 10...12)
        b.set(.questionPowerUp, col: 60, row: 6)

        // Starman + 10-coin brick framed between twin 2-high pillars
        b.fillRect(.hardBlock, colRange: 75...75, rowRange: 11...12)
        b.set(.brickStar, col: 77, row: 5)
        b.set(.brickMultiCoin, col: 77, row: 9)
        b.fillRect(.hardBlock, colRange: 79...79, rowRange: 11...12)
        b.cutPit(cols: 80...81)

        // Mid-stage twin gap island
        b.cutPit(cols: 123...124)
        b.fillRect(.hardBlock, colRange: 126...126, rowRange: 11...12)
        b.set(.brick, col: 126, row: 6)
        b.cutPit(cols: 128...129)

        // Late pipe with 4-coin overhead arc & final staircase
        addCoinRow(&b, cols: 168...171, row: 6)
        b.addPipe(col: 169, height: 3, hasPiranha: true)
        b.addAscendingStairs(startCol: 192, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 209, castleCol: 213)

        // Dense Koopa & Goomba formations designed for high-combo shell kicks & Starman sprints
        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .koopaGreen, col: 17, row: 11.5),
            EnemySpawn(kind: .goomba, col: 26, row: 12.0),
            EnemySpawn(kind: .goomba, col: 27.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 29, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 36, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 37.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 39, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 46, row: 11.5),
            EnemySpawn(kind: .koopaRed, col: 47.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 66, row: 11.5),
            EnemySpawn(kind: .goomba, col: 71, row: 12.0),
            EnemySpawn(kind: .goomba, col: 72.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 74, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 78, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 92, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 111, row: 11.5),
            EnemySpawn(kind: .goomba, col: 118, row: 12.0),
            EnemySpawn(kind: .goomba, col: 119.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 121, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 134, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 143, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 144.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 146, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 153, row: 11.5),
            EnemySpawn(kind: .koopaRed, col: 154.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 163, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 164.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 166, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 175, row: 11.5),
            EnemySpawn(kind: .goomba, col: 181, row: 12.0),
            EnemySpawn(kind: .goomba, col: 182.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 184, row: 12.0),
            EnemySpawn(kind: .goomba, col: 188, row: 12.0),
            EnemySpawn(kind: .goomba, col: 189.5, row: 12.0)
        ])

        return b.build()
    }

    // MARK: - World 3-3 (Night Athletic Treetops & Twin Balance Lifts)

    private static func buildWorld3_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w3_3,
            theme: .athleticNight,
            scenery: .cloudsOnly,
            timeLimit: 300,
            widthCols: 188,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 78
        )
        b.fillGround(from: 0, to: 15)
        addCloudSkyScenery(&b)
        b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: 6, row: 10))
        b.decorations.append(BackgroundDecoration(kind: .fence, col: 9, row: 12))
        b.decorations.append(BackgroundDecoration(kind: .fence, col: 10, row: 12))

        // Opening multi-tier treetop canopies & oscillating lifts (ROM L_GroundArea1)
        b.addTreetopPlatform(startCol: 18, length: 6, row: 10)
        b.addTreetopPlatform(startCol: 23, length: 6, row: 7)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 30.0,
                row: 6.0,
                widthSegments: 3,
                minPos: 29.0 * 16.0,
                maxPos: 36.0 * 16.0,
                phase: 0
            )
        )
        b.addTreetopPlatform(startCol: 32, length: 4, row: 12)
        addCoinRow(&b, cols: 33...34, row: 11)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 37.0,
                row: 10.0,
                widthSegments: 3,
                minPos: 36.0 * 16.0,
                maxPos: 42.0 * 16.0,
                phase: .pi * 0.5
            )
        )
        b.addTreetopPlatform(startCol: 42, length: 7, row: 12)
        addCoinRow(&b, cols: 43...43, row: 6)
        addCoinRow(&b, cols: 47...49, row: 6)

        b.addTreetopPlatform(startCol: 48, length: 5, row: 9)
        b.addTreetopPlatform(startCol: 52, length: 12, row: 11)
        b.addTreetopPlatform(startCol: 53, length: 6, row: 7)
        b.set(.questionPowerUp, col: 55, row: 3)
        addCoinRow(&b, cols: 58...60, row: 9)
        b.addTreetopPlatform(startCol: 60, length: 5, row: 4)
        addCoinRow(&b, cols: 61...62, row: 3)

        // Bidirectional oscillating vertical lift bridging cols 64..69 into wide canopy
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 65.5,
                row: 8.5,
                widthSegments: 3,
                minPos: 64.0,
                maxPos: 192.0,
                phase: 0
            )
        )
        b.addTreetopPlatform(startCol: 70, length: 19, row: 13)
        b.addTreetopPlatform(startCol: 72, length: 3, row: 7)
        addCoinRow(&b, cols: 73...73, row: 6)
        b.addTreetopPlatform(startCol: 76, length: 3, row: 7)
        addCoinRow(&b, cols: 77...77, row: 6)
        b.addTreetopPlatform(startCol: 80, length: 3, row: 7)
        addCoinRow(&b, cols: 81...81, row: 6)
        b.addTreetopPlatform(startCol: 84, length: 3, row: 4)
        addCoinRow(&b, cols: 85...85, row: 3)

        // First Balance Lift pulley pair
        addBalanceLiftPair(&b, leftCol: 90, leftRow: 8.0, rightCol: 97, rightRow: 10.0)
        b.addTreetopPlatform(startCol: 93, length: 4, row: 11)
        addCoinRow(&b, cols: 90...90, row: 5)
        addCoinRow(&b, cols: 97...97, row: 5)
        addCoinRow(&b, cols: 99...99, row: 5)

        // Mid-late horizontal lifts & overlapping treetops
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 102.0,
                row: 11.0,
                widthSegments: 3,
                minPos: 101.0 * 16.0,
                maxPos: 107.0 * 16.0,
                phase: 0
            )
        )
        b.addTreetopPlatform(startCol: 106, length: 4, row: 9)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 111.0,
                row: 9.0,
                widthSegments: 3,
                minPos: 110.0 * 16.0,
                maxPos: 116.0 * 16.0,
                phase: .pi
            )
        )

        b.addTreetopPlatform(startCol: 116, length: 5, row: 5)
        addCoinRow(&b, cols: 117...119, row: 4)
        b.addTreetopPlatform(startCol: 118, length: 6, row: 11)
        b.addTreetopPlatform(startCol: 120, length: 4, row: 7)
        addCoinRow(&b, cols: 120...120, row: 10)
        addCoinRow(&b, cols: 121...122, row: 6)

        b.addTreetopPlatform(startCol: 127, length: 4, row: 12)
        b.addTreetopPlatform(startCol: 132, length: 14, row: 10)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 147.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 146.0 * 16.0,
                maxPos: 152.0 * 16.0,
                phase: 0
            )
        )

        // Second Balance Lift pulley pair right before the goal cliff
        addBalanceLiftPair(&b, leftCol: 153, leftRow: 7.5, rightCol: 159, rightRow: 10.5)

        b.fillGround(from: 164, to: 187)
        b.fillRect(.hardBlock, colRange: 167...168, rowRange: 8...12)
        b.addGoalFlagAndCastle(flagCol: 175, castleCol: 179)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .goomba, col: 26, row: 6.0),
            EnemySpawn(kind: .koopaRed, col: 56, row: 5.5),
            EnemySpawn(kind: .koopaRed, col: 59, row: 9.5),
            EnemySpawn(kind: .koopaRed, col: 79, row: 11.5),
            EnemySpawn(kind: .paratroopaRed, col: 125, row: 6.0),
            EnemySpawn(kind: .koopaRed, col: 137, row: 8.5),
            EnemySpawn(kind: .koopaRed, col: 141, row: 8.5)
        ])

        return b.build()
    }

    // MARK: - World 3-4 (Castle of Narrow Firebar Piers, Twin Firebar Gates & Podoboo)

    private static func buildWorld3_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w3_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 300,
            widthCols: 190,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 94
        )
        b.fillGround(from: 0, to: 185, groundTile: .castleBrick)
        b.fillRect(.castleBrick, colRange: 0...185, rowRange: 2...3)

        // Entrance decorative masonry (leaving startCol 2.5 completely open at rows 4...12)
        b.set(.castleBrick, col: 0, row: 10)
        b.fillRect(.castleBrick, colRange: 0...1, rowRange: 11...12)

        // Section 1: Four lava gaps with 3 narrow firebar piers + leaping Podoboos (ROM L_CastleArea4)
        cutLavaPit(&b, cols: 15...17)
        b.fillRect(.castleBrick, colRange: 18...20, rowRange: 11...14)
        b.set(.usedBlock, col: 19, row: 11)

        cutLavaPit(&b, cols: 21...23)
        b.fillRect(.castleBrick, colRange: 24...26, rowRange: 11...14)
        b.set(.usedBlock, col: 25, row: 11)

        cutLavaPit(&b, cols: 27...29)
        b.fillRect(.castleBrick, colRange: 30...32, rowRange: 11...14)
        b.set(.usedBlock, col: 31, row: 11)

        cutLavaPit(&b, cols: 33...35)

        // Section 2: Supply alcove with low ceiling & 3 question blocks
        b.fillRect(.castleBrick, colRange: 38...52, rowRange: 4...4)
        b.set(.questionCoin, col: 44, row: 9)
        b.set(.questionPowerUp, col: 45, row: 9)
        b.set(.questionCoin, col: 46, row: 9)
        cutLavaPit(&b, cols: 49...51)

        // Section 3: Three signature dual-firebar gates (top + bottom counter-rotating bars)
        for gateCol in [58, 70, 84] {
            b.fillRect(.castleBrick, colRange: (gateCol - 2)...(gateCol + 2), rowRange: 4...4)
            b.fillRect(.castleBrick, colRange: (gateCol - 1)...(gateCol + 1), rowRange: 12...12)
            b.set(.usedBlock, col: gateCol, row: 5)
            b.set(.usedBlock, col: gateCol, row: 11)
        }
        addCoinRow(&b, cols: 87...90, row: 6)

        // Section 4: Narrow stone islands over bubbling lava & Podoboo gauntlet
        cutLavaPit(&b, cols: 98...100)
        b.fillRect(.castleBrick, colRange: 101...105, rowRange: 10...14)
        cutLavaPit(&b, cols: 106...108)
        b.fillRect(.castleBrick, colRange: 109...113, rowRange: 11...14)
        cutLavaPit(&b, cols: 114...116)
        b.fillRect(.castleBrick, colRange: 117...121, rowRange: 11...14)
        cutLavaPit(&b, cols: 122...124)
        b.fillRect(.castleBrick, colRange: 125...133, rowRange: 10...14)
        cutLavaPit(&b, cols: 134...136)

        // Elevated approach ledge into Bowser's bridge
        b.fillRect(.castleBrick, colRange: 147...151, rowRange: 11...12)

        // Section 5: Bowser Arena & authentic Toad royal hall (world 3)
        b.addBowserArena(bridgeStartCol: 152, bridgeLength: 13, worldNumber: 3)
        b.fillRect(.brick, colRange: 156...157, rowRange: 5...5)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 158.0,
                row: 7.0,
                widthSegments: 3,
                minPos: 155.0 * 16.0,
                maxPos: 163.0 * 16.0,
                phase: 0
            )
        )

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .podobo, col: 16.0, row: 12.5),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 19.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 25.0, row: 11.0, param: 6),
            EnemySpawn(kind: .podobo, col: 28.0, row: 12.5),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 31.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 58.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 58.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 70.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 70.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 84.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 84.0, row: 11.0, param: 6),
            EnemySpawn(kind: .podobo, col: 99.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 107.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 115.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 123.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 135.0, row: 12.5)
        ])

        return b.build()
    }

    // MARK: - World 4-1 (Daytime Lakitu & Spiny Bombardment + 4-Question Clusters)

    private static func buildWorld4_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w4_1,
            theme: .overworld,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 240,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 98
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening pipe, twin-height question blocks, pit & coin arch (ROM L_GroundArea3)
        b.addPipe(col: 21, height: 3, hasPiranha: true)
        b.set(.questionCoin, col: 25, row: 5)
        b.set(.questionPowerUp, col: 25, row: 9)
        b.cutPit(cols: 32...33)

        b.set(.coinTile, col: 41, row: 9)
        addCoinRow(&b, cols: 42...43, row: 8)
        b.set(.coinTile, col: 44, row: 9)

        // Iconic 2x2 spaced question block square
        b.set(.questionCoin, col: 64, row: 5)
        b.set(.questionCoin, col: 64, row: 9)
        b.set(.questionCoin, col: 66, row: 5)
        b.set(.questionCoin, col: 66, row: 9)
        b.cutPit(cols: 78...81)

        // Four-question row + hidden 1-UP block at col 92, row 5
        for c in 90...93 {
            b.set(.questionCoin, col: c, row: 9)
        }
        b.set(.hiddenOneUp, col: 92, row: 5)

        // Three tall hurdles with 4-coin overhead rows + enterable bonus pipe at col 132
        b.fillRect(.hardBlock, colRange: 103...103, rowRange: 10...12)
        addCoinRow(&b, cols: 105...108, row: 6)

        b.addPipe(col: 116, height: 4, hasPiranha: true)
        addCoinRow(&b, cols: 119...122, row: 6)

        b.addPipe(col: 132, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 132,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )
        addCoinRow(&b, cols: 135...138, row: 6)

        // Signature 4-1 8-question-block double-tier formation over 2-col pit
        b.set(.questionCoin, col: 146, row: 9)
        b.set(.questionCoin, col: 147, row: 9)
        b.set(.questionPowerUp, col: 148, row: 9)
        b.fillRect(.brick, colRange: 149...150, rowRange: 9...9)
        b.cutPit(cols: 149...150)
        for c in 151...153 {
            b.set(.questionCoin, col: c, row: 9)
        }
        for c in 148...151 {
            b.set(.questionCoin, col: c, row: 5)
        }

        // Bonus exit pipe at col 163 & late-stage pit hurdles
        b.addPipe(col: 163, height: 2, hasPiranha: false)
        b.cutPit(cols: 174...176)
        b.cutPit(cols: 180...181)
        b.fillRect(.hardBlock, colRange: 189...189, rowRange: 10...12)
        b.cutPit(cols: 190...191)

        // Final 8-step staircase + 10-coin brick right before flagpole
        b.addAscendingStairs(startCol: 208, height: 8, topLandingExtraCols: 1)
        b.set(.brickMultiCoin, col: 220, row: 9)
        b.addGoalFlagAndCastle(flagCol: 225, castleCol: 229)

        // Persistent Lakitu aerial bombardment across stage
        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .lakitu, col: 30, row: 3.0),
            EnemySpawn(kind: .spiny, col: 72, row: 12.0),
            EnemySpawn(kind: .lakitu, col: 124, row: 3.0),
            EnemySpawn(kind: .spiny, col: 169, row: 12.0),
            EnemySpawn(kind: .lakitu, col: 196, row: 3.0)
        ])

        b.subAreas = [
            makeUndergroundBonusSubArea(id: 0, variant: 4, exitCol: 163.5, exitRow: 10.0)
        ]

        return b.build()
    }

    // MARK: - World 4-2 (Underground Cavern + Vine Warp 8/7/6 + Ceiling Warp 5)

    private static func buildWorld4_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w4_2,
            theme: .underground,
            scenery: .none,
            timeLimit: 400,
            widthCols: 254,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 98
        )
        b.fillGround(from: 0, to: 253, groundTile: .ground)
        b.fillCeiling(from: 5, to: 191, row: 2, tile: .brick)

        // Opening triple gap & enclosed brick power-up pocket (ROM L_UndergroundArea2)
        b.cutPit(cols: 11...12)
        b.cutPit(cols: 15...16)
        b.cutPit(cols: 18...20)
        b.fillRect(.brick, colRange: 20...29, rowRange: 3...5)

        b.fillRect(.brick, colRange: 22...27, rowRange: 9...9)
        b.fillRect(.brick, colRange: 22...26, rowRange: 10...11)
        addCoinRow(&b, cols: 27...29, row: 12)
        b.set(.brickPowerUp, col: 28, row: 9)

        // Low-ceiling tunnel with 10-coin brick & twin question block decks
        b.fillRect(.brick, colRange: 30...46, rowRange: 3...5)
        b.fillRect(.ground, colRange: 30...46, rowRange: 10...12)
        b.set(.brickMultiCoin, col: 43, row: 5)

        b.set(.questionCoin, col: 50, row: 5)
        b.set(.questionCoin, col: 51, row: 5)
        b.set(.questionCoin, col: 50, row: 9)
        b.set(.questionCoin, col: 51, row: 9)
        b.set(.questionCoin, col: 54, row: 9)
        b.set(.questionPowerUp, col: 55, row: 9)
        b.set(.questionCoin, col: 56, row: 9)

        // Elevator gap #1
        b.fillRect(.empty, colRange: 57...61, rowRange: 2...14)
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorDown,
                col: 58.0,
                row: 7.0,
                widthSegments: 3,
                minPos: 24.0,
                maxPos: 224.0
            )
        )

        // Legendary 4-2 Hidden Coin Staircase + Vine Brick -> Warp Zone 8 / 7 / 6!
        b.fillRect(.empty, colRange: 62...66, rowRange: 2...2) // Open sky shaft for vine & ceiling climb
        b.set(.hiddenCoin, col: 63, row: 8)
        b.set(.hiddenCoin, col: 64, row: 7)
        b.set(.hiddenCoin, col: 65, row: 8)
        b.set(.hiddenCoin, col: 66, row: 9)
        b.set(.brickVine, col: 64, row: 5)
        b.fillRect(.brick, colRange: 65...66, rowRange: 5...5)
        b.vineSubAreaID = 1

        // Pipe & Buzzy Beetle cavern + enterable bonus pipe at col 84 (4-high col 78 pipe keeps generous ceiling clearance)
        b.addPipe(col: 72, height: 3, hasPiranha: true)
        b.set(.brick, col: 76, row: 9)
        b.set(.brickMultiCoin, col: 77, row: 9)
        b.addPipe(col: 78, height: 4, hasPiranha: true)
        b.set(.brick, col: 80, row: 9)
        b.set(.brickStar, col: 81, row: 9)
        b.addPipe(col: 84, height: 3, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 84,
                row: 10,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )
        b.set(.brick, col: 87, row: 8)
        b.addPipe(col: 89, height: 3, hasPiranha: true)

        // Stepped pipe hurdle & double-elevator chasm
        b.fillRect(.hardBlock, colRange: 103...103, rowRange: 11...12)
        b.fillRect(.hardBlock, colRange: 104...104, rowRange: 10...12)
        b.cutPit(cols: 105...106)
        b.addPipe(col: 107, height: 4, hasPiranha: true)
        b.cutPit(cols: 109...110)
        b.fillRect(.hardBlock, colRange: 111...112, rowRange: 10...12)

        b.cutPit(cols: 113...117)
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorDown,
                col: 114.0,
                row: 6.0,
                widthSegments: 3,
                minPos: 24.0,
                maxPos: 224.0
            )
        )
        b.set(.brick, col: 119, row: 5)
        b.set(.brickPowerUp, col: 120, row: 5)
        b.set(.brick, col: 121, row: 5)
        b.fillRect(.brick, colRange: 118...121, rowRange: 9...9)

        b.cutPit(cols: 122...126)
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorUp,
                col: 123.0,
                row: 10.0,
                widthSegments: 3,
                minPos: 24.0,
                maxPos: 224.0
            )
        )

        // Bonus exit pipe at col 131 + ascending triple pipes + 3rd elevator
        b.addPipe(col: 131, height: 2, hasPiranha: false)
        b.addPipe(col: 138, height: 3, hasPiranha: true)
        b.addPipe(col: 142, height: 4, hasPiranha: true)
        b.cutPit(cols: 144...145)

        b.addAscendingStairs(startCol: 151, height: 3)
        b.fillRect(.empty, colRange: 154...158, rowRange: 2...14)
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorUp,
                col: 155.0,
                row: 10.0,
                widthSegments: 3,
                minPos: 32.0,
                maxPos: 224.0
            )
        )

        // 10-coin brick gallery + ceiling access staircase for Warp Zone 5 (4-high col 180 pipe allows smooth bidirectional hops)
        b.set(.brickPowerUp, col: 161, row: 9)
        addCoinRow(&b, cols: 162...171, row: 8)
        b.fillRect(.brick, colRange: 162...171, rowRange: 9...9)
        b.addAscendingStairs(startCol: 173, height: 4)
        b.fillRect(.brick, colRange: 176...177, rowRange: 6...6)
        b.addPipe(col: 180, height: 4, hasPiranha: true)
        b.cutPit(cols: 182...183)

        // Normal underground exit L-joint pipe at col 186 -> outdoor flagpole section at col 228
        b.addForkedExitPipe(mouthCol: 186, topRow: 11, shaftTopRow: 3)
        b.fillRect(.brick, colRange: 189...191, rowRange: 2...12)
        b.pipes.append(
            PipeTrigger(
                col: 186,
                row: 11,
                entryDirection: .right,
                destinationSubArea: nil,
                exitCol: 228.5,
                exitRow: 9.0,
                exitDirection: .up
            )
        )

        // Authentic 16-column Underground Warp Zone (World 5) at w0 = 198 (cols 198..213; pre-room roof 192..197):
        // - Left 1-col wall at col 198 (rows 2..12), 2-row ceiling at cols 198..208 (rows 2..3), right 3-col drop gap at 209..211, 2-col right wall at 212..213
        b.fillRect(.brick, colRange: 192...197, rowRange: 2...12)
        b.fillRect(.brick, colRange: 198...198, rowRange: 2...12)
        b.fillRect(.brick, colRange: 198...208, rowRange: 2...3)
        b.fillRect(.brick, colRange: 212...213, rowRange: 2...12)
        b.addPipe(col: 204, height: 3, hasPiranha: false)
        b.pipes.append(
            PipeTrigger(
                col: 204,
                row: 10,
                entryDirection: .down,
                warpWorld: 5
            )
        )
        b.banners.append(TextBanner(col: 200, row: 6, text: "WELCOME TO WARP ZONE!"))
        b.banners.append(TextBanner(col: 204, row: 8, text: "5"))

        // Solid 12-column camera isolation barrier sealing Warp Zone 5 from outdoor flagpole area (offscreen core cols 217..219 also seal rows 0..1 roof)
        b.fillRect(.brick, colRange: 214...219, rowRange: 2...14)
        b.fillRect(.brick, colRange: 217...219, rowRange: 0...1)
        b.fillRect(.hardBlock, colRange: 220...225, rowRange: 2...14)

        // Outdoor flagpole & 5x5 castle goal area (cols 226...253)
        b.addPipe(col: 228, height: 3, hasPiranha: false)
        b.addAscendingStairs(startCol: 232, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 243, castleCol: 247)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .goomba, col: 36, row: 9.0),
            EnemySpawn(kind: .goomba, col: 38, row: 9.0),
            EnemySpawn(kind: .goomba, col: 40, row: 9.0),
            EnemySpawn(kind: .koopaGreen, col: 76, row: 11.5),
            EnemySpawn(kind: .buzzyBeetle, col: 83, row: 12.0),
            EnemySpawn(kind: .buzzyBeetle, col: 88, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 100, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 102, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 136, row: 11.5),
            EnemySpawn(kind: .buzzyBeetle, col: 150, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 168, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 170, row: 11.5),
            EnemySpawn(kind: .buzzyBeetle, col: 179, row: 12.0)
        ])

        // SubArea 1: Authentic ROM $2f Overworld Mushroom Ledge -> Warp Zone 8 / 7 / 6
        var warpSub = LevelBuilder(
            id: .w4_2,
            theme: .overworld,
            scenery: .treesAndFences,
            widthCols: 64,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0
        )
        warpSub.fillGround(from: 0, to: 10)
        warpSub.fillGround(from: 39, to: 63)
        warpSub.addMushroomPlatform(startCol: 12, length: 4, row: 9)
        addCoinRow(&warpSub, cols: 12...15, row: 8)
        warpSub.addMushroomPlatform(startCol: 16, length: 4, row: 5)
        addCoinRow(&warpSub, cols: 16...19, row: 4)
        warpSub.addMushroomPlatform(startCol: 18, length: 4, row: 11)
        warpSub.addMushroomPlatform(startCol: 22, length: 5, row: 11)
        warpSub.addMushroomPlatform(startCol: 23, length: 4, row: 5)
        addCoinRow(&warpSub, cols: 23...26, row: 4)
        warpSub.addMushroomPlatform(startCol: 27, length: 4, row: 7)
        addCoinRow(&warpSub, cols: 27...30, row: 6)
        warpSub.addMushroomPlatform(startCol: 31, length: 5, row: 4)
        addCoinRow(&warpSub, cols: 31...35, row: 3)
        warpSub.addMushroomPlatform(startCol: 32, length: 7, row: 10)
        addCoinRow(&warpSub, cols: 35...37, row: 9)

        warpSub.addAscendingStairs(startCol: 40, height: 8, topLandingExtraCols: 1)
        warpSub.addPipe(col: 50, height: 3, hasPiranha: false)
        warpSub.addPipe(col: 54, height: 3, hasPiranha: false)
        warpSub.addPipe(col: 58, height: 3, hasPiranha: false)
        warpSub.fillRect(.hardBlock, colRange: 62...63, rowRange: 2...12)

        let vineWarpZone = SubAreaDefinition(
            id: 1,
            theme: .overworld,
            scenery: .treesAndFences,
            widthCols: 64,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            cameraLocked: false,
            tiles: warpSub.tiles,
            pipes: [
                PipeTrigger(col: 50, row: 10, entryDirection: .down, warpWorld: 8),
                PipeTrigger(col: 54, row: 10, entryDirection: .down, warpWorld: 7),
                PipeTrigger(col: 58, row: 10, entryDirection: .down, warpWorld: 6)
            ],
            banners: [
                TextBanner(col: 50, row: 6, text: "WELCOME TO WARP ZONE!"),
                TextBanner(col: 50, row: 8, text: "8"),
                TextBanner(col: 54, row: 8, text: "7"),
                TextBanner(col: 58, row: 8, text: "6")
            ],
            fallExitCol: 70.0
        )

        b.subAreas = [
            makeUndergroundBonusSubArea(id: 0, variant: 4, exitCol: 131.5, exitRow: 10.0),
            vineWarpZone
        ]

        return b.build()
    }

    // MARK: - World 4-3 (Daytime Giant Red Mushroom Platforms & Quadruple Balance Lifts)

    private static func buildWorld4_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w4_3,
            theme: .athletic,
            scenery: .cloudsOnly,
            timeLimit: 300,
            widthCols: 184,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 80
        )
        b.fillGround(from: 0, to: 14)
        addCloudSkyScenery(&b)

        // Giant Red Mushroom Ledge cluster #1 (ROM L_GroundArea13 + overlapping lower caps for bidirectional traversal)
        b.addMushroomPlatform(startCol: 16, length: 5, row: 12)
        b.addMushroomPlatform(startCol: 20, length: 5, row: 5)
        addCoinRow(&b, cols: 21...23, row: 4)

        b.addMushroomPlatform(startCol: 24, length: 7, row: 9)
        addCoinRow(&b, cols: 25...29, row: 8)
        b.addMushroomPlatform(startCol: 33, length: 4, row: 11)
        b.addMushroomPlatform(startCol: 34, length: 3, row: 4)
        b.addMushroomPlatform(startCol: 38, length: 7, row: 12)
        addCoinRow(&b, cols: 40...42, row: 11)
        b.addMushroomPlatform(startCol: 42, length: 5, row: 6)
        b.set(.questionPowerUp, col: 46, row: 3)
        b.addMushroomPlatform(startCol: 47, length: 4, row: 9)

        // Balance Lift Pair #1 + central mushroom cap
        addCoinRow(&b, cols: 52...52, row: 6)
        addBalanceLiftPair(&b, leftCol: 53, leftRow: 7.5, rightCol: 60, rightRow: 10.0)
        b.addMushroomPlatform(startCol: 56, length: 3, row: 8)
        addCoinRow(&b, cols: 61...61, row: 4)

        // Twin vertical oscillating lifts into central mushroom cluster
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 65.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 56.0,
                maxPos: 192.0,
                phase: 0
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 70.0,
                row: 6.0,
                widthSegments: 3,
                minPos: 56.0,
                maxPos: 192.0,
                phase: .pi
            )
        )

        b.addMushroomPlatform(startCol: 75, length: 7, row: 12)
        b.addMushroomPlatform(startCol: 77, length: 3, row: 7)
        addCoinRow(&b, cols: 77...79, row: 6)
        b.addMushroomPlatform(startCol: 81, length: 3, row: 4)
        addCoinRow(&b, cols: 81...83, row: 3)
        b.addMushroomPlatform(startCol: 84, length: 4, row: 9)
        addCoinRow(&b, cols: 85...86, row: 8)
        b.addMushroomPlatform(startCol: 87, length: 5, row: 5)

        // Triple consecutive Balance Lift Pairs (#2, #3, #4) with mushroom stepping caps
        addBalanceLiftPair(&b, leftCol: 94, leftRow: 7.5, rightCol: 102, rightRow: 10.5)
        b.addMushroomPlatform(startCol: 98, length: 3, row: 9)

        addBalanceLiftPair(&b, leftCol: 107, leftRow: 7.5, rightCol: 113, rightRow: 10.5)
        addCoinRow(&b, cols: 111...112, row: 6)
        b.addMushroomPlatform(startCol: 116, length: 3, row: 11)

        addBalanceLiftPair(&b, leftCol: 121, leftRow: 7.5, rightCol: 128, rightRow: 10.5)
        addCoinRow(&b, cols: 122...122, row: 4)
        b.addMushroomPlatform(startCol: 124, length: 3, row: 10)

        // Final mushroom caps (with bidirectional lower cap at cols 140..143) & vertical lift onto goal cliff
        b.addMushroomPlatform(startCol: 133, length: 5, row: 9)
        addCoinRow(&b, cols: 133...137, row: 8)
        b.addMushroomPlatform(startCol: 140, length: 4, row: 9)
        b.addMushroomPlatform(startCol: 139, length: 4, row: 5)
        b.addMushroomPlatform(startCol: 144, length: 7, row: 12)
        b.addMushroomPlatform(startCol: 152, length: 5, row: 10)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 158.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 64.0,
                maxPos: 192.0,
                phase: 0
            )
        )

        b.fillGround(from: 163, to: 183)
        b.fillRect(.hardBlock, colRange: 165...166, rowRange: 9...12)
        b.addGoalFlagAndCastle(flagCol: 171, castleCol: 175)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .koopaRed, col: 27, row: 7.5),
            EnemySpawn(kind: .koopaRed, col: 29, row: 7.5),
            EnemySpawn(kind: .paratroopaRed, col: 37, row: 5.0),
            EnemySpawn(kind: .koopaRed, col: 41, row: 10.5),
            EnemySpawn(kind: .koopaRed, col: 78, row: 10.5),
            EnemySpawn(kind: .koopaRed, col: 89, row: 3.5),
            EnemySpawn(kind: .paratroopaRed, col: 131, row: 6.0),
            EnemySpawn(kind: .koopaRed, col: 147, row: 10.5)
        ])

        return b.build()
    }

    // MARK: - World 4-4 (Dual-Section Infinite Loop Maze Castle: Top Path -> Bottom Path)

    private static func buildWorld4_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w4_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 400,
            widthCols: 200,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 88
        )
        b.fillGround(from: 0, to: 199, groundTile: .castleBrick)
        b.fillRect(.castleBrick, colRange: 0...199, rowRange: 2...2)

        // Opening lava bridge piers (ROM L_CastleArea2)
        cutLavaPit(&b, cols: 7...8)
        cutLavaPit(&b, cols: 11...13)
        b.set(.questionPowerUp, col: 16, row: 9)

        // MAZE SECTION 1 (cols 24...82):
        // Upper corridor = rows 3...5 (standing on row 6) -> CORRECT PATH!
        // Lower corridor = rows 7...12 (standing on row 13) -> WRONG PATH (loops 80 -> 24)!
        b.fillRect(.castleBrick, colRange: 26...27, rowRange: 11...12)
        b.fillRect(.castleBrick, colRange: 29...30, rowRange: 9...12)
        b.fillRect(.castleBrick, colRange: 32...34, rowRange: 7...9)
        b.fillRect(.castleBrick, colRange: 36...44, rowRange: 6...6)
        b.addPipe(col: 40, height: 3, hasPiranha: true) // Decoy lower-path obstacle

        // Second stepped access shaft (cols 45...53) into continuous upper corridor (cols 54...82)
        b.fillRect(.castleBrick, colRange: 46...47, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 49...51, rowRange: 8...9)
        b.fillRect(.castleBrick, colRange: 54...82, rowRange: 6...6)
        b.set(.usedBlock, col: 60, row: 11)
        b.set(.usedBlock, col: 70, row: 11)
        addCoinRow(&b, cols: 60...64, row: 4) // Subtle reward along true upper route

        b.mazeCheckpoints.append(
            MazeCheckpoint(
                checkCol: 80,
                minRow: 3,
                maxRow: 5,
                loopBackCol: 24
            )
        )

        // Transition chamber between Maze 1 and Maze 2 (cols 84...95)
        cutLavaPit(&b, cols: 85...86)
        b.fillRect(.castleBrick, colRange: 87...95, rowRange: 12...14)
        cutLavaPit(&b, cols: 91...92)

        // MAZE SECTION 2 (cols 96...146):
        // Upper tier (rows 3...5 on row 6) & Middle tier (rows 7...9 on row 10) -> WRONG!
        // Bottom corridor (rows 11...12 standing on row 13) -> CORRECT PATH (otherwise 144 -> 96)!
        b.fillRect(.castleBrick, colRange: 96...106, rowRange: 6...6)
        b.fillRect(.castleBrick, colRange: 110...145, rowRange: 6...6)
        b.fillRect(.castleBrick, colRange: 96...101, rowRange: 10...10)
        b.fillRect(.castleBrick, colRange: 106...111, rowRange: 10...10)
        b.fillRect(.castleBrick, colRange: 116...145, rowRange: 10...10)
        // Drop-down shafts at cols 102...105 and 112...115 lead cleanly into bottom tunnel (rows 11...12)
        b.set(.usedBlock, col: 120, row: 9)
        b.set(.usedBlock, col: 132, row: 6)
        addCoinRow(&b, cols: 124...127, row: 12)

        b.mazeCheckpoints.append(
            MazeCheckpoint(
                checkCol: 144,
                minRow: 11,
                maxRow: 12,
                loopBackCol: 96
            )
        )

        // Pre-Bowser lava hurdles & Bowser Arena + authentic Toad royal hall (world 4)
        cutLavaPit(&b, cols: 150...152)
        cutLavaPit(&b, cols: 156...158)
        b.fillRect(.castleBrick, colRange: 159...161, rowRange: 11...12)

        b.addBowserArena(bridgeStartCol: 162, bridgeLength: 13, worldNumber: 4)
        b.set(.usedBlock, col: 164, row: 10)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .fireBarClockwise, col: 60.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 70.0, row: 11.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 120.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 132.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 164.0, row: 10.0, param: 6),
            EnemySpawn(kind: .podobo, col: 168.0, row: 12.5)
        ])

        return b.build()
    }

    // MARK: - World 5-1 (Snow Daylight Bullet Bill Barrage & Green Paratroopas)

    private static func buildWorld5_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w5_1,
            theme: .snow,
            scenery: .snowTrees,
            timeLimit: 300,
            widthCols: 216,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 98
        )
        b.fillGround()
        addTreesAndFencesScenery(&b)

        // Twin pipe barrier & overhanging Starman bunker (ROM L_GroundArea11)
        b.addPipe(col: 44, height: 3, hasPiranha: true)
        b.cutPit(cols: 49...50)
        b.addPipe(col: 51, height: 3, hasPiranha: true)

        b.fillRect(.hardBlock, colRange: 89...93, rowRange: 9...9)
        b.fillRect(.hardBlock, colRange: 89...89, rowRange: 10...12)
        b.set(.brick, col: 90, row: 5)
        b.set(.brickStar, col: 91, row: 5)
        b.set(.brick, col: 92, row: 5)
        b.cutPit(cols: 92...95)

        // Bullet Bill Cannon array + hidden 1-UP + elevated bonus pipe
        b.addCannon(col: 111, height: 2)
        b.cutPit(cols: 114...115)
        b.fillRect(.hardBlock, colRange: 116...116, rowRange: 10...12)
        b.addCannon(col: 131, height: 3)

        b.fillRect(.hardBlock, colRange: 147...147, rowRange: 9...12)
        b.set(.hiddenOneUp, col: 148, row: 9)
        b.fillRect(.brick, colRange: 149...150, rowRange: 9...9)
        b.cutPit(cols: 152...154)

        // Elevated enterable pipe sitting on row 9 shelf -> Underground Bonus SubArea 0
        b.fillRect(.hardBlock, colRange: 156...157, rowRange: 9...9)
        b.addPipe(col: 156, height: 2, baseRow: 8, hasPiranha: false)
        b.pipes.append(
            PipeTrigger(
                col: 156,
                row: 7,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.0,
                exitRow: 3.0
            )
        )

        b.addCannon(col: 159, height: 2)
        b.addPipe(col: 163, height: 2, hasPiranha: false) // Bonus exit pipe
        b.addCannon(col: 170, height: 2)

        // Closing staircase + bidirectional stepped summit before flagpole (zero pocket softlock & smooth leftward return)
        b.addAscendingStairs(startCol: 182, height: 4, topLandingExtraCols: 1)
        b.fillRect(.hardBlock, colRange: 187...188, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 189...190, rowRange: 7...12)
        b.fillRect(.hardBlock, colRange: 191...191, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 192...192, rowRange: 11...12)
        b.addGoalFlagAndCastle(flagCol: 199, castleCol: 203)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .koopaGreen, col: 16, row: 11.5),
            EnemySpawn(kind: .goomba, col: 22, row: 12.0),
            EnemySpawn(kind: .goomba, col: 23.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 25, row: 12.0),
            EnemySpawn(kind: .goomba, col: 33, row: 12.0),
            EnemySpawn(kind: .goomba, col: 34.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 36, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 41, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 42.5, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 61, row: 11.5),
            EnemySpawn(kind: .goomba, col: 68, row: 12.0),
            EnemySpawn(kind: .goomba, col: 69.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 71, row: 12.0),
            EnemySpawn(kind: .goomba, col: 79, row: 12.0),
            EnemySpawn(kind: .goomba, col: 80.5, row: 12.0),
            EnemySpawn(kind: .paratroopaGreen, col: 87, row: 11.5),
            EnemySpawn(kind: .goomba, col: 105, row: 12.0),
            EnemySpawn(kind: .goomba, col: 106.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 108, row: 12.0),
            EnemySpawn(kind: .goomba, col: 123, row: 12.0),
            EnemySpawn(kind: .goomba, col: 124.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 127, row: 11.5),
            EnemySpawn(kind: .goomba, col: 138, row: 12.0),
            EnemySpawn(kind: .goomba, col: 139.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 145, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 176, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 181, row: 9.5)
        ])

        b.subAreas = [
            makeUndergroundBonusSubArea(id: 0, variant: 5, exitCol: 163.5, exitRow: 10.0)
        ]

        return b.build()
    }

    // MARK: - World 5-2 (Hammer Bros Twin Decks, Jumpspring, Underwater Tunnel & Cloud Vine)

    private static func buildWorld5_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w5_2,
            theme: .overworld,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 216,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 98
        )
        b.fillGround()
        b.addStandardOverworldScenery()

        // Opening stairs + elevated Bullet Bill cannon + jumpspring gap (ROM L_GroundArea18)
        b.addAscendingStairs(startCol: 12, height: 4)
        b.fillRect(.hardBlock, colRange: 16...18, rowRange: 9...9)
        b.addCannon(col: 17, height: 2, baseRow: 8)
        addCoinRow(&b, cols: 21...23, row: 4)
        b.addSpring(col: 25)
        b.cutPit(cols: 26...28)

        b.fillRect(.brick, colRange: 29...33, rowRange: 5...5)
        b.set(.brickPowerUp, col: 34, row: 5)
        addCoinRow(&b, cols: 29...31, row: 8)
        b.fillRect(.brick, colRange: 29...34, rowRange: 9...9)

        // First Hammer Bro post & enterable pipe to Underwater Coral SubArea 0
        b.addAscendingStairs(startCol: 44, height: 4)
        b.fillRect(.hardBlock, colRange: 48...48, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 49...49, rowRange: 11...12)

        b.addPipe(col: 55, height: 3, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 55,
                row: 10,
                entryDirection: .down,
                destinationSubArea: 0,
                exitCol: 2.5,
                exitRow: 4.0
            )
        )

        // Bidirectional stepped monoliths across pit 66..67 (4-high -> 5-high -> 3-high right step)
        b.addAscendingStairs(startCol: 62, height: 4)
        b.cutPit(cols: 66...67)
        b.fillRect(.hardBlock, colRange: 68...68, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 69...69, rowRange: 8...12)
        b.fillRect(.hardBlock, colRange: 70...70, rowRange: 10...12)

        // 5-question-block row + hidden coin stepping stone to Vine Brick (Cloud Heaven SubArea 1)
        for c in 78...82 {
            b.set(.questionCoin, col: c, row: 9)
        }
        b.set(.hiddenCoin, col: 84, row: 9)
        b.set(.brickVine, col: 85, row: 5)
        b.fillRect(.brick, colRange: 86...87, rowRange: 5...5)
        addCoinRow(&b, cols: 86...87, row: 4)
        b.fillRect(.brick, colRange: 89...91, rowRange: 8...8)
        addCoinRow(&b, cols: 89...90, row: 12)
        b.cutPit(cols: 92...95)
        b.vineSubAreaID = 1

        // Cannon, underwater exit pipe at col 115 & Twin-Deck Hammer Bros Starman Fortress
        b.addCannon(col: 107, height: 2)
        b.addPipe(col: 115, height: 2, hasPiranha: false)
        b.fillRect(.brick, colRange: 118...124, rowRange: 5...5)
        b.set(.brickStar, col: 125, row: 5)
        b.fillRect(.brick, colRange: 118...125, rowRange: 9...9)
        b.cutPit(cols: 127...128)
        b.fillRect(.hardBlock, colRange: 129...129, rowRange: 10...12)

        // Buzzy Beetle stretch + low multi-coin/power-up bricks & brick-bridged chasm
        b.set(.brickMultiCoin, col: 141, row: 10)
        b.set(.brickPowerUp, col: 142, row: 10)
        b.cutPit(cols: 144...146)
        b.fillRect(.brick, colRange: 147...150, rowRange: 9...9)
        b.cutPit(cols: 148...150)
        b.fillRect(.brick, colRange: 153...157, rowRange: 5...5)

        b.set(.brickPowerUp, col: 168, row: 9)
        b.cutPit(cols: 170...171)
        addCoinRow(&b, cols: 172...173, row: 4)
        b.fillRect(.brick, colRange: 172...175, rowRange: 5...5)
        b.addPipe(col: 173, height: 2, hasPiranha: true)
        b.cutPit(cols: 176...177)

        // Stepped pillar climb to flagpole
        b.addAscendingStairs(startCol: 183, height: 2)
        b.cutPit(cols: 185...185)
        b.fillRect(.hardBlock, colRange: 186...186, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 187...187, rowRange: 8...12)
        b.cutPit(cols: 188...188)
        b.fillRect(.hardBlock, colRange: 189...189, rowRange: 6...12)
        b.fillRect(.hardBlock, colRange: 190...191, rowRange: 5...12)
        b.addGoalFlagAndCastle(flagCol: 200, castleCol: 204)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .koopaGreen, col: 23, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 40, row: 11.5),
            EnemySpawn(kind: .hammerBro, col: 47, row: 9.5),
            EnemySpawn(kind: .goomba, col: 63, row: 10.0),
            EnemySpawn(kind: .goomba, col: 65, row: 8.0),
            EnemySpawn(kind: .hammerBro, col: 80, row: 7.5),
            EnemySpawn(kind: .paratroopaGreen, col: 105, row: 11.5),
            EnemySpawn(kind: .hammerBro, col: 120, row: 7.5),
            EnemySpawn(kind: .hammerBro, col: 123, row: 3.5),
            EnemySpawn(kind: .buzzyBeetle, col: 135, row: 12.0),
            EnemySpawn(kind: .buzzyBeetle, col: 136.5, row: 12.0),
            EnemySpawn(kind: .buzzyBeetle, col: 138, row: 12.0),
            EnemySpawn(kind: .goomba, col: 155, row: 12.0),
            EnemySpawn(kind: .goomba, col: 156.5, row: 12.0),
            EnemySpawn(kind: .koopaRed, col: 156, row: 3.5),
            EnemySpawn(kind: .paratroopaGreen, col: 163, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 166, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 186, row: 7.5)
        ])

        // SubArea 0: Authentic ROM $00 (`L_WaterArea1`) Underwater Coral & Blooper Tunnel
        var waterSub = LevelBuilder(
            id: .w5_2,
            theme: .underwater,
            scenery: .underwaterCoral,
            widthCols: 64,
            heightRows: 15,
            startCol: 2.5,
            startRow: 4.0
        )
        waterSub.fillGround(from: 0, to: 63, groundTile: .underwaterGround)
        waterSub.fillRect(.coral, colRange: 11...15, rowRange: 6...6)
        waterSub.fillRect(.coral, colRange: 12...12, rowRange: 10...12)
        waterSub.fillRect(.coral, colRange: 20...20, rowRange: 9...12)
        waterSub.cutPit(cols: 22...24)
        addCoinRow(&waterSub, cols: 22...31, row: 7)
        waterSub.cutPit(cols: 28...30)
        waterSub.fillRect(.underwaterGround, colRange: 38...43, rowRange: 4...4)
        waterSub.fillRect(.coral, colRange: 38...38, rowRange: 5...8)
        waterSub.fillRect(.coral, colRange: 43...43, rowRange: 5...8)
        addCoinRow(&waterSub, cols: 40...41, row: 12)
        addCoinRow(&waterSub, cols: 48...51, row: 8)
        waterSub.fillRect(.underwaterGround, colRange: 48...51, rowRange: 9...9)
        addCoinRow(&waterSub, cols: 53...56, row: 5)
        waterSub.fillRect(.underwaterGround, colRange: 53...56, rowRange: 6...6)
        waterSub.addAscendingStairs(startCol: 57, height: 2)
        waterSub.fillRect(.underwaterGround, colRange: 61...63, rowRange: 2...12)
        waterSub.addForkedExitPipe(mouthCol: 60, topRow: 11, shaftTopRow: 9)

        let underwaterBonus = SubAreaDefinition(
            id: 0,
            theme: .underwater,
            scenery: .underwaterCoral,
            widthCols: 64,
            heightRows: 15,
            startCol: 2.5,
            startRow: 4.0,
            cameraLocked: false,
            tiles: waterSub.tiles,
            enemies: [
                EnemySpawn(kind: .blooper, col: 18, row: 8.0),
                EnemySpawn(kind: .cheepGrey, col: 27, row: 9.0),
                EnemySpawn(kind: .blooper, col: 35, row: 7.0),
                EnemySpawn(kind: .cheepRed, col: 45, row: 6.0),
                EnemySpawn(kind: .blooper, col: 50, row: 6.0)
            ],
            pipes: [
                PipeTrigger(
                    col: 60,
                    row: 11,
                    entryDirection: .right,
                    destinationSubArea: nil,
                    exitCol: 115.5,
                    exitRow: 10.0,
                    exitDirection: .up
                )
            ]
        )

        b.subAreas = [
            underwaterBonus,
            makeCloudCoinHeavenSubArea(id: 1, night: false, fallExitCol: 131.0)
        ]

        return b.build()
    }

    // MARK: - World 5-3 (High Treetop Canopies, Red Paratroopa Patrols & Aerial Bullet Bills)

    private static func buildWorld5_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w5_3,
            theme: .athletic,
            scenery: .cloudsOnly,
            timeLimit: 300,
            widthCols: 188,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 82
        )
        b.fillGround(from: 0, to: 15)
        addCloudSkyScenery(&b)
        b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: 5, row: 10))
        b.decorations.append(BackgroundDecoration(kind: .fence, col: 8, row: 12))
        // Opening cannon gives World 5-3 authentic Bullet Bill aerial pressure
        b.addCannon(col: 13, height: 2)

        // Stepped treetop ascent & high coin ridge (with lower canopy at cols 46..50 row 9 for bidirectional backtracking)
        b.addTreetopPlatform(startCol: 18, length: 5, row: 12)
        b.addTreetopPlatform(startCol: 25, length: 8, row: 9)
        b.addTreetopPlatform(startCol: 27, length: 5, row: 5)
        addCoinRow(&b, cols: 28...30, row: 4)

        b.addTreetopPlatform(startCol: 34, length: 4, row: 12)
        addCoinRow(&b, cols: 35...36, row: 11)
        b.addTreetopPlatform(startCol: 38, length: 6, row: 8)
        b.addTreetopPlatform(startCol: 46, length: 5, row: 9)
        b.addTreetopPlatform(startCol: 44, length: 7, row: 4)
        addCoinRow(&b, cols: 45...48, row: 3)
        b.addTreetopPlatform(startCol: 53, length: 5, row: 12)
        addCoinRow(&b, cols: 54...56, row: 7)

        // Vertical lift to central twin-deck canopy + power-up
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 59.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 56.0,
                maxPos: 192.0,
                phase: 0
            )
        )
        b.addTreetopPlatform(startCol: 64, length: 6, row: 12)
        b.set(.questionPowerUp, col: 65, row: 9)
        b.addTreetopPlatform(startCol: 65, length: 5, row: 5)
        addCoinRow(&b, cols: 66...69, row: 4)

        b.addTreetopPlatform(startCol: 72, length: 6, row: 12)
        b.addTreetopPlatform(startCol: 79, length: 5, row: 9)
        b.addTreetopPlatform(startCol: 85, length: 7, row: 6)
        b.addCannon(col: 90, height: 2, baseRow: 5)

        // Dual horizontal sky lifts with floating coin arcs
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 94.0,
                row: 10.0,
                widthSegments: 3,
                minPos: 93.0 * 16.0,
                maxPos: 100.0 * 16.0,
                phase: 0
            )
        )
        addCoinRow(&b, cols: 95...97, row: 5)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 103.0,
                row: 11.0,
                widthSegments: 3,
                minPos: 102.0 * 16.0,
                maxPos: 109.0 * 16.0,
                phase: .pi
            )
        )
        addCoinRow(&b, cols: 104...106, row: 6)

        // Late-stage Red Paratroopa canopy sequence (row 10 at cols 129..132 keeps bidirectional jump height <= 3 tiles)
        b.addTreetopPlatform(startCol: 111, length: 5, row: 11)
        b.addTreetopPlatform(startCol: 118, length: 9, row: 7)
        b.addCannon(col: 125, height: 2, baseRow: 6)
        b.addTreetopPlatform(startCol: 129, length: 4, row: 10)
        addCoinRow(&b, cols: 129...131, row: 9)
        b.addTreetopPlatform(startCol: 135, length: 5, row: 9)
        addCoinRow(&b, cols: 139...141, row: 5)
        b.addTreetopPlatform(startCol: 142, length: 6, row: 9)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 150.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 149.0 * 16.0,
                maxPos: 156.0 * 16.0,
                phase: 0
            )
        )

        // Goal cliff & 3-tier monumental staircase
        b.fillGround(from: 158, to: 187)
        b.fillRect(.hardBlock, colRange: 164...165, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 166...167, rowRange: 7...12)
        b.fillRect(.hardBlock, colRange: 168...169, rowRange: 5...12)
        b.addGoalFlagAndCastle(flagCol: 176, castleCol: 180)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .koopaRed, col: 29, row: 7.5),
            EnemySpawn(kind: .goomba, col: 46, row: 3.0),
            EnemySpawn(kind: .goomba, col: 48, row: 3.0),
            EnemySpawn(kind: .paratroopaRed, col: 78, row: 5.5),
            EnemySpawn(kind: .goomba, col: 88, row: 5.0),
            EnemySpawn(kind: .paratroopaRed, col: 116, row: 6.0),
            EnemySpawn(kind: .koopaRed, col: 121, row: 5.5),
            EnemySpawn(kind: .paratroopaRed, col: 134, row: 5.5),
            EnemySpawn(kind: .koopaRed, col: 145, row: 7.5),
            EnemySpawn(kind: .koopaRed, col: 161, row: 11.5)
        ])

        return b.build()
    }

    // MARK: - World 5-4 (Extended Long-Firebar Fortress, Elevator Chasm & Bowser)

    private static func buildWorld5_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w5_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 300,
            widthCols: 192,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 104
        )
        b.fillGround(from: 0, to: 191, groundTile: .castleBrick)
        b.fillRect(.castleBrick, colRange: 0...191, rowRange: 2...3)
        b.set(.castleBrick, col: 0, row: 10)
        b.fillRect(.castleBrick, colRange: 0...1, rowRange: 11...12)

        // Section 1: Lava chasm with stepped stone islands + Giant 9-Fireball Long Firebar!
        cutLavaPit(&b, cols: 15...21)
        b.fillRect(.castleBrick, colRange: 18...20, rowRange: 9...9)

        cutLavaPit(&b, cols: 22...27)
        b.fillRect(.castleBrick, colRange: 23...26, rowRange: 7...7)
        b.set(.usedBlock, col: 24, row: 7)
        b.set(.questionPowerUp, col: 24, row: 4)

        cutLavaPit(&b, cols: 28...33)
        b.fillRect(.castleBrick, colRange: 29...31, rowRange: 9...9)

        // Section 2: Extended Two-Story Split Firebar Gauntlet (cols 38...86)
        b.fillRect(.castleBrick, colRange: 38...85, rowRange: 4...5)
        b.fillRect(.castleBrick, colRange: 39...84, rowRange: 9...9)
        for pivotCol in [44, 51, 58, 65, 72, 79] {
            b.set(.usedBlock, col: pivotCol, row: 9)
        }
        b.set(.usedBlock, col: 58, row: 5)
        b.set(.usedBlock, col: 72, row: 5)

        // Section 3: Twin Elevator Lava Shaft (cols 88...101)
        cutLavaPit(&b, cols: 88...99)
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorUp,
                col: 89.0,
                row: 11.0,
                widthSegments: 3,
                minPos: 48.0,
                maxPos: 216.0
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .elevatorDown,
                col: 95.0,
                row: 7.0,
                widthSegments: 3,
                minPos: 48.0,
                maxPos: 216.0
            )
        )
        b.fillRect(.castleBrick, colRange: 100...102, rowRange: 10...14)
        b.set(.usedBlock, col: 101, row: 10)

        // Section 4: Double-row coin chamber + Podoboo pillar jumps + rhythm ceiling run
        addCoinRow(&b, cols: 108...112, row: 8)
        addCoinRow(&b, cols: 108...112, row: 12)
        b.set(.usedBlock, col: 110, row: 11)

        cutLavaPit(&b, cols: 116...118)
        b.fillRect(.castleBrick, colRange: 119...122, rowRange: 10...14)
        cutLavaPit(&b, cols: 123...125)
        b.fillRect(.castleBrick, colRange: 126...129, rowRange: 10...14)
        cutLavaPit(&b, cols: 130...132)

        for lowCol in [136, 142, 148] {
            b.fillRect(.castleBrick, colRange: lowCol...(lowCol + 1), rowRange: 4...5)
        }
        b.fillRect(.castleBrick, colRange: 151...153, rowRange: 11...12)

        // Section 5: Bowser Arena & authentic Toad royal hall (world 5)
        b.addBowserArena(bridgeStartCol: 154, bridgeLength: 13, worldNumber: 5)
        b.fillRect(.brick, colRange: 155...161, rowRange: 5...5)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 160.0,
                row: 7.0,
                widthSegments: 3,
                minPos: 156.0 * 16.0,
                maxPos: 164.0 * 16.0,
                phase: 0
            )
        )

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .podobo, col: 16.0, row: 12.5),
            // Signature extended 9-fireball long clockwise bar in 5-4!
            EnemySpawn(kind: .fireBarClockwise, col: 24.0, row: 7.0, param: 9),
            EnemySpawn(kind: .podobo, col: 32.0, row: 12.5),
            EnemySpawn(kind: .fireBarClockwise, col: 44.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 51.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 58.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 58.0, row: 9.0, param: 8),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 65.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 72.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 72.0, row: 9.0, param: 8),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 79.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 101.0, row: 10.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 110.0, row: 11.0, param: 8),
            EnemySpawn(kind: .podobo, col: 117.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 124.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 131.0, row: 12.5),
            EnemySpawn(kind: .podobo, col: 159.0, row: 12.5)
        ])

        return b.build()
    }
}
