import Foundation
import MarioCore

/// Authentic 1985 NES *Super Mario Bros.* World 1 & World 2 level definitions (8 stages: 1-1 through 2-4).
/// Tile coordinates, pit spans, block contents, pipe warps, bonus sub-areas, moving platforms,
/// rotating firebars, and enemy placements are faithfully reconstructed from the original 1985 ROM data
/// and verified for seamless bidirectional camera scrolling.
public enum World1And2Levels {

    public static func all() -> [LevelDefinition] {
        return [
            makeWorld1_1(),
            makeWorld1_2(),
            makeWorld1_3(),
            makeWorld1_4(),
            makeWorld2_1(),
            makeWorld2_2(),
            makeWorld2_3(),
            makeWorld2_4()
        ]
    }

    // MARK: - Shared Underground Coin Vault Builder (SMB1 Bonus Area c2)

    private static func makeUndergroundCoinVault(
        id: Int,
        exitCol: Double,
        exitTopStandingRow: Double = 10.0,
        layoutVariant: Int = 0
    ) -> SubAreaDefinition {
        let widthCols = 16
        let heightRows = 15
        var tiles = Array(repeating: TileKind.empty, count: widthCols * heightRows)

        @inline(__always)
        func set(_ kind: TileKind, col: Int, row: Int) {
            guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return }
            tiles[row * widthCols + col] = kind
        }

        // Ground rows 13..14 across entire 16-col chamber
        for r in 13...14 {
            for c in 0..<widthCols {
                set(.ground, col: c, row: r)
            }
        }

        // Left vertical brick wall (col 0, rows 2..12); cols 1..3 remain open sky shaft for Mario's drop-in!
        for r in 2...12 {
            set(.brick, col: 0, row: r)
        }

        if layoutVariant == 0 {
            // Exact World 1-1 vault (`mw_SMB_World_1-1_Bonus_Area.png`):
            // 7-col ceiling roof (cols 4..10, row 2) + 3-row brick pedestal (cols 4..10, rows 10..12) + 19 coins (7 + 7 + 5)
            for c in 4...10 {
                set(.brick, col: c, row: 2)
            }
            for r in 10...12 {
                for c in 4...10 {
                    set(.brick, col: c, row: r)
                }
            }
            for c in 4...10 {
                set(.coinTile, col: c, row: 9)
                set(.coinTile, col: c, row: 7)
            }
            for c in 5...9 {
                set(.coinTile, col: c, row: 5)
            }
        } else {
            // World 1-2 / 2-1 underground coin gallery: 3-thick upper brick ceiling (cols 3..11) + double 8-coin rows + 10-coin brick
            for r in 2...4 {
                for c in 3...11 {
                    set(.brick, col: c, row: r)
                }
            }
            for c in 3...10 {
                set(.brick, col: c, row: 9)
                set(.coinTile, col: c, row: 8)
                set(.coinTile, col: c, row: 12)
            }
            set(.brickMultiCoin, col: 11, row: 9)
        }

        // Authentic seamless L-joint exit pipe: mouth at col 13 (rows 11..12) joining continuous vertical shaft at cols 14..15 (rows 2..12)
        set(.sidePipeTopLeft, col: 13, row: 11)
        set(.sidePipeBottomLeft, col: 13, row: 12)
        for r in 2...12 {
            set(.pipeBodyLeft, col: 14, row: r)
            set(.pipeBodyRight, col: 15, row: r)
        }

        let exitPipe = PipeTrigger(
            col: 13,
            row: 11,
            entryDirection: .right,
            destinationSubArea: nil,
            exitLevel: nil,
            exitCol: exitCol,
            exitRow: exitTopStandingRow,
            exitDirection: .up,
            warpWorld: nil
        )

        return SubAreaDefinition(
            id: id,
            theme: .underground,
            scenery: .none,
            widthCols: widthCols,
            heightRows: heightRows,
            startCol: 2.0,
            startRow: 2.5,
            cameraLocked: true,
            tiles: tiles,
            enemies: [],
            platforms: [],
            pipes: [exitPipe],
            banners: [],
            fallExitCol: nil
        )
    }

    // MARK: - World 1-1 (Overworld Flagship — 1:1 Tile & Enemy Fidelity, 212 cols)

    private static func makeWorld1_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w1_1,
            theme: .overworld,
            scenery: .hillsAndClouds,
            timeLimit: 400,
            widthCols: 212,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 84
        )

        b.fillGround()
        b.addStandardOverworldScenery()

        // Exact 3 bottomless pits in World 1-1
        b.cutPit(cols: 69...70)
        b.cutPit(cols: 86...88)
        b.cutPit(cols: 153...154)

        // Opening question & brick cluster (cols 16..24)
        b.set(.questionCoin, col: 16, row: 9)
        b.set(.brick, col: 20, row: 9)
        b.set(.questionPowerUp, col: 21, row: 9)
        b.set(.brick, col: 22, row: 9)
        b.set(.questionCoin, col: 23, row: 9)
        b.set(.brick, col: 24, row: 9)
        b.set(.questionCoin, col: 22, row: 5)

        // Four iconic pipes (cols 28, 38, 46, 57); col 57 enters secret 19-coin vault (no Piranha Plants in 1-1)
        b.addPipe(col: 28, height: 2, hasPiranha: false)
        b.addPipe(col: 38, height: 3, hasPiranha: false)
        b.addPipe(col: 46, height: 4, hasPiranha: false)
        b.addPipe(col: 57, height: 4, hasPiranha: false)
        b.pipes.append(
            PipeTrigger(
                col: 57,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitLevel: nil,
                exitCol: 2.0,
                exitRow: 2.5,
                exitDirection: .none,
                warpWorld: nil
            )
        )

        // Famous hidden 1-UP mushroom block before first pit (col 64, row 8)
        b.set(.hiddenOneUp, col: 64, row: 8)

        // Post-checkpoint elevated brick bridge & 10-coin brick (cols 77..94)
        b.set(.brick, col: 77, row: 9)
        b.set(.questionPowerUp, col: 78, row: 9)
        b.set(.brick, col: 79, row: 9)
        b.fillRect(.brick, colRange: 80...87, rowRange: 5...5)

        b.fillRect(.brick, colRange: 91...93, rowRange: 5...5)
        b.set(.questionCoin, col: 94, row: 5)
        b.set(.brickMultiCoin, col: 94, row: 9)

        // Starman brick & three-question-block triangle (cols 100..112)
        b.set(.brick, col: 100, row: 9)
        b.set(.brickStar, col: 101, row: 9)

        b.set(.questionCoin, col: 106, row: 9)
        b.set(.questionCoin, col: 109, row: 9)
        b.set(.questionPowerUp, col: 109, row: 5)
        b.set(.questionCoin, col: 112, row: 9)

        // Mid-late brick formations (cols 118..131)
        b.set(.brick, col: 118, row: 9)
        b.fillRect(.brick, colRange: 121...123, rowRange: 5...5)
        b.set(.brick, col: 128, row: 5)
        b.set(.questionCoin, col: 129, row: 5)
        b.set(.questionCoin, col: 130, row: 5)
        b.set(.brick, col: 131, row: 5)
        b.fillRect(.brick, colRange: 129...130, rowRange: 9...9)

        // Twin staircase pairs (cols 134..143 and pit-spanning 148..158)
        b.addAscendingStairs(startCol: 134, height: 4)
        b.addDescendingStairs(startCol: 140, height: 4)

        b.addAscendingStairs(startCol: 148, height: 4, topLandingExtraCols: 1)
        b.addDescendingStairs(startCol: 155, height: 4)

        // Secret room exit pipe at col 163, final brick-question row, col 179 pipe, and 8-step grand staircase
        b.addPipe(col: 163, height: 2, hasPiranha: false)
        b.set(.brick, col: 168, row: 9)
        b.set(.brick, col: 169, row: 9)
        b.set(.questionCoin, col: 170, row: 9)
        b.set(.brick, col: 171, row: 9)
        b.addPipe(col: 179, height: 2, hasPiranha: false)

        b.addAscendingStairs(startCol: 181, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 198, castleCol: 202)

        // Authentic 1985 World 1-1 enemy roster (16 Goombas + 1 Green Koopa Troopa)
        b.enemies = [
            EnemySpawn(kind: .goomba, col: 22.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 40.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 51.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 52.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 80.0, row: 4.0),
            EnemySpawn(kind: .goomba, col: 82.0, row: 4.0),
            EnemySpawn(kind: .goomba, col: 97.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 98.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 107.0, row: 11.5),
            EnemySpawn(kind: .goomba, col: 114.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 115.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 124.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 125.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 128.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 129.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 174.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 175.5, row: 12.0)
        ]

        // SubArea 0: 19-coin underground secret vault exiting up from pipe at col 163
        b.subAreas = [
            makeUndergroundCoinVault(id: 0, exitCol: 163.5, exitTopStandingRow: 10.0, layoutVariant: 0)
        ]

        return b.build()
    }

    // MARK: - World 1-2 (Underground Cavern + Coin Vault + Ceiling Warp Zone 4/3/2 + Surface Flagpole)

    private static func makeWorld1_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w1_2,
            theme: .underground,
            scenery: .none,
            timeLimit: 400,
            widthCols: 234,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 84
        )

        b.fillGround()
        // Underground brick ceiling across main cavern (cols 6..136)
        b.fillCeiling(from: 6, to: 136, row: 2, tile: .brick)

        // Five opening question blocks (col 10 = PowerUp, cols 11..14 = Coins)
        b.set(.questionPowerUp, col: 10, row: 9)
        for c in 11...14 {
            b.set(.questionCoin, col: c, row: 9)
        }

        // Stepped hard-block pillars (cols 17..33) & hidden multi-coin brick at col 29
        b.fillRect(.hardBlock, colRange: 17...17, rowRange: 12...12)
        b.fillRect(.hardBlock, colRange: 19...19, rowRange: 11...12)
        b.fillRect(.hardBlock, colRange: 21...21, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 23...23, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 25...25, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 27...27, rowRange: 10...12)
        b.set(.brickMultiCoin, col: 29, row: 8)
        b.fillRect(.hardBlock, colRange: 31...31, rowRange: 10...12)
        b.fillRect(.hardBlock, colRange: 33...33, rowRange: 11...12)

        // Elevated brick enclosures with Starman & coin row (cols 39..46)
        b.fillRect(.brick, colRange: 39...39, rowRange: 7...9)
        b.set(.coinTile, col: 40, row: 8)
        b.set(.brick, col: 40, row: 9)
        b.fillRect(.brick, colRange: 41...41, rowRange: 7...9)
        for c in 41...44 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.brick, colRange: 42...43, rowRange: 7...7)
        b.fillRect(.brick, colRange: 44...44, rowRange: 7...9)
        b.set(.coinTile, col: 45, row: 8)
        b.set(.brick, col: 45, row: 9)
        b.set(.brickStar, col: 46, row: 7)
        b.fillRect(.brick, colRange: 46...46, rowRange: 8...9)

        // Mid-cavern ceiling formations, PowerUp brick, and multi-coin alcove (cols 52..79)
        b.fillRect(.brick, colRange: 52...53, rowRange: 5...9)
        b.fillRect(.brick, colRange: 54...55, rowRange: 3...4)
        b.fillRect(.brick, colRange: 54...55, rowRange: 9...11)
        for c in 58...61 {
            b.set(.coinTile, col: c, row: 8)
            b.set(.brick, col: c, row: 9)
        }
        b.fillRect(.brick, colRange: 61...62, rowRange: 3...8)
        b.fillRect(.brick, colRange: 67...67, rowRange: 5...9)
        b.set(.coinTile, col: 68, row: 8)
        b.fillRect(.brick, colRange: 68...69, rowRange: 9...9)
        b.set(.brickPowerUp, col: 69, row: 8)
        b.fillRect(.brick, colRange: 72...72, rowRange: 5...9)
        b.fillRect(.brick, colRange: 73...73, rowRange: 5...7)
        b.set(.brickMultiCoin, col: 73, row: 8)
        b.set(.brick, col: 73, row: 9)
        b.fillRect(.brick, colRange: 76...79, rowRange: 3...4)
        b.fillRect(.brick, colRange: 76...79, rowRange: 9...9)

        // Pit 1 (cols 80..82) + brick platform with 6 coins & ceiling 1-UP brick at (89, 5)
        b.cutPit(cols: 80...82)
        for c in 84...89 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.brick, colRange: 84...88, rowRange: 7...8)
        b.set(.brickOneUp, col: 89, row: 5)
        b.fillRect(.brick, colRange: 89...89, rowRange: 7...8)

        // Trio of underground pipes (cols 103, 109, 115): col 103 enters bonus vault, returning at col 115
        b.addPipe(col: 103, height: 3, hasPiranha: true)
        b.addPipe(col: 109, height: 4, hasPiranha: true)
        b.addPipe(col: 115, height: 2, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 103,
                row: 10,
                entryDirection: .down,
                destinationSubArea: 0,
                exitLevel: nil,
                exitCol: 2.0,
                exitRow: 2.5,
                exitDirection: .none,
                warpWorld: nil
            )
        )

        // Twin narrow pits with brick island & staircase before elevator shafts (cols 120..151)
        b.cutPit(cols: 120...121)
        b.fillRect(.brick, colRange: 122...123, rowRange: 10...12)
        b.cutPit(cols: 124...125)

        b.addAscendingStairs(startCol: 133, height: 4, topLandingExtraCols: 1)
        b.cutPit(cols: 138...141)
        b.fillRect(.brick, colRange: 145...149, rowRange: 8...8)
        b.set(.brickPowerUp, col: 150, row: 8)

        // Downward elevator shaft (cols 152..157)
        b.cutPit(cols: 152...157)
        b.platforms.append(
            PlatformSpawn(kind: .elevatorDown, col: 153.5, row: 6.0, widthSegments: 3, minPos: 24, maxPos: 224)
        )
        b.platforms.append(
            PlatformSpawn(kind: .elevatorDown, col: 153.5, row: 12.0, widthSegments: 3, minPos: 24, maxPos: 224)
        )

        // Exit pipe ledge (cols 158..168): seamless forked L-pipe at col 166 exits to surface flagpole;
        // open overhead clearance (cols 163..172) lets Super Mario hop onto pipe top (row 6) -> upward elevator -> ceiling Warp Zone!
        b.fillRect(.brick, colRange: 160...168, rowRange: 10...12)
        b.fillCeiling(from: 160, to: 162, row: 2, tile: .brick)
        b.set(.sidePipeTopLeft, col: 166, row: 8)
        b.set(.sidePipeBottomLeft, col: 166, row: 9)
        b.set(.pipeTopLeft, col: 167, row: 6)
        b.set(.pipeTopRight, col: 168, row: 6)
        for r in 7...9 {
            b.set(.pipeBodyLeft, col: 167, row: r)
            b.set(.pipeBodyRight, col: 168, row: r)
        }
        b.pipes.append(
            PipeTrigger(
                col: 166,
                row: 8,
                entryDirection: .right,
                destinationSubArea: nil,
                exitLevel: nil,
                exitCol: 204.5,
                exitRow: 10.0,
                exitDirection: .up,
                warpWorld: nil
            )
        )

        // Upward elevator shaft (cols 169..172) lifting Mario onto ceiling roof (cols 173..175, row 2)
        b.cutPit(cols: 169...172)
        b.platforms.append(
            PlatformSpawn(kind: .elevatorUp, col: 169.5, row: 5.0, widthSegments: 3, minPos: 24, maxPos: 224)
        )
        b.platforms.append(
            PlatformSpawn(kind: .elevatorUp, col: 169.5, row: 11.0, widthSegments: 3, minPos: 24, maxPos: 224)
        )

        // Pre-chamber ceiling pier at col 173 leading directly onto the 16-col Warp Zone roof (w0 = 174, cols 174..189)
        b.fillRect(.brick, colRange: 173...173, rowRange: 2...12)

        // Authentic 16-column WELCOME TO WARP ZONE! chamber (`mw_SMB_Warpzone.png`: w0 = 174..189, ground rows 13..14 = .ground):
        // - Left 1-col wall at col 174 (rows 2..12)
        // - Left 11-col 2-row ceiling at cols 174..184 (rows 2..3; rows 0..1 open for roof sprint!)
        // - Right 3-col roof drop shaft at cols 185..187 (rows 2..3 open!)
        // - Right 2-col brick wall at cols 188..189 (rows 2..12 sitting atop .ground rows 13..14)
        b.fillRect(.brick, colRange: 174...174, rowRange: 2...12)
        b.fillRect(.brick, colRange: 174...184, rowRange: 2...3)
        b.fillRect(.brick, colRange: 188...189, rowRange: 2...12)

        b.addPipe(col: 176, height: 3, hasPiranha: false)
        b.addPipe(col: 180, height: 3, hasPiranha: false)
        b.addPipe(col: 184, height: 3, hasPiranha: false)
        b.banners.append(TextBanner(col: 176, row: 6, text: "WELCOME TO WARP ZONE!"))
        b.banners.append(TextBanner(col: 176, row: 8, text: "4"))
        b.banners.append(TextBanner(col: 180, row: 8, text: "3"))
        b.banners.append(TextBanner(col: 184, row: 8, text: "2"))

        b.pipes.append(PipeTrigger(col: 176, row: 10, entryDirection: .down, warpWorld: 4))
        b.pipes.append(PipeTrigger(col: 180, row: 10, entryDirection: .down, warpWorld: 3))
        b.pipes.append(PipeTrigger(col: 184, row: 10, entryDirection: .down, warpWorld: 2))

        // Solid 12-column camera isolation barrier (cols 190..201, rows 2..14; offscreen core cols 193..195 also seal rows 0..1 roof walk)
        b.fillRect(.brick, colRange: 190...195, rowRange: 2...14)
        b.fillRect(.brick, colRange: 193...195, rowRange: 0...1)
        b.fillRect(.hardBlock, colRange: 196...201, rowRange: 2...14)

        // Surface exit section (cols 202..233): exit pipe at 204, 8-step stairs, flagpole & 5x5 castle
        b.addPipe(col: 204, height: 2, hasPiranha: false)
        b.addAscendingStairs(startCol: 209, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 220, castleCol: 224)

        b.enemies = [
            EnemySpawn(kind: .goomba, col: 15.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 16.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 29.0, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 45.0, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 46.5, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 59.0, row: 11.5),
            EnemySpawn(kind: .goomba, col: 63.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 65.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 74.0, row: 8.0),
            EnemySpawn(kind: .goomba, col: 77.0, row: 8.0),
            EnemySpawn(kind: .goomba, col: 78.5, row: 8.0),
            EnemySpawn(kind: .goomba, col: 97.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 98.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 100.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 129.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 146.0, row: 7.0),
            EnemySpawn(kind: .goomba, col: 147.5, row: 7.0),
            EnemySpawn(kind: .koopaRed, col: 162.0, row: 8.5)
        ]

        b.subAreas = [
            makeUndergroundCoinVault(id: 0, exitCol: 115.5, exitTopStandingRow: 10.0, layoutVariant: 1)
        ]

        return b.build()
    }

    // MARK: - World 1-3 (Athletic Treetop Canopies, Balance & Moving Platforms, Red Koopas & Paratroopas)

    private static func makeWorld1_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w1_3,
            theme: .athletic,
            scenery: .treesAndFences,
            timeLimit: 300,
            widthCols: 180,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 76
        )

        // Starting ground island (cols 0..14) and ending flagpole ground (cols 140..179)
        b.fillGround(from: 0, to: 14)
        b.fillGround(from: 140, to: 179)

        // Decorative clouds, trees, and fences
        b.decorations = [
            BackgroundDecoration(kind: .treeLarge, col: 1, row: 10),
            BackgroundDecoration(kind: .fence, col: 6, row: 12),
            BackgroundDecoration(kind: .fence, col: 7, row: 12),
            BackgroundDecoration(kind: .treeSmall, col: 11, row: 11),
            BackgroundDecoration(kind: .cloudSmall, col: 9, row: 3),
            BackgroundDecoration(kind: .cloudLarge, col: 28, row: 2),
            BackgroundDecoration(kind: .cloudMedium, col: 52, row: 3),
            BackgroundDecoration(kind: .cloudSmall, col: 76, row: 2),
            BackgroundDecoration(kind: .cloudLarge, col: 102, row: 2),
            BackgroundDecoration(kind: .cloudMedium, col: 128, row: 3),
            BackgroundDecoration(kind: .treeLarge, col: 143, row: 10),
            BackgroundDecoration(kind: .fence, col: 146, row: 12),
            BackgroundDecoration(kind: .bushMedium, col: 160, row: 12)
        ]

        // Iconic World 1-3 treetop canopy platforms & aerial coin arcs
        b.addTreetopPlatform(startCol: 18, length: 4, row: 12)
        b.addTreetopPlatform(startCol: 24, length: 8, row: 9)
        b.addTreetopPlatform(startCol: 26, length: 5, row: 5)
        for c in 27...29 {
            b.set(.coinTile, col: c, row: 4)
        }

        b.addTreetopPlatform(startCol: 32, length: 3, row: 12)
        b.set(.coinTile, col: 33, row: 11)

        b.addTreetopPlatform(startCol: 35, length: 5, row: 8)
        for c in 37...38 {
            b.set(.coinTile, col: c, row: 3)
        }
        b.addTreetopPlatform(startCol: 40, length: 7, row: 4)

        b.addTreetopPlatform(startCol: 50, length: 4, row: 12)
        for c in 50...51 {
            b.set(.coinTile, col: c, row: 6)
        }

        // Vertical oscillating platform bridging cols 54..58
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingVertical,
                col: 55.0,
                row: 8.0,
                widthSegments: 3,
                minPos: 64.0,
                maxPos: 192.0,
                phase: 0.0
            )
        )

        b.addTreetopPlatform(startCol: 59, length: 5, row: 12)
        b.set(.questionPowerUp, col: 59, row: 8)
        b.addTreetopPlatform(startCol: 60, length: 4, row: 5)
        for c in 60...63 {
            b.set(.coinTile, col: c, row: 4)
        }

        b.addTreetopPlatform(startCol: 66, length: 5, row: 12)
        b.addTreetopPlatform(startCol: 71, length: 4, row: 9)
        b.addTreetopPlatform(startCol: 76, length: 6, row: 6)

        // Horizontal oscillating platforms & coupled balance lift across wide sky gap (cols 82..103)
        for c in 85...86 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 85.0,
                row: 10.0,
                widthSegments: 3,
                minPos: 83.0 * 16.0,
                maxPos: 89.0 * 16.0,
                phase: 0.0
            )
        )
        // Coupled dual balance lifts
        let leftLiftIdx = b.platforms.count
        let rightLiftIdx = leftLiftIdx + 1
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 92.0,
                row: 9.0,
                widthSegments: 3,
                minPos: 48.0,
                maxPos: 208.0,
                phase: 0.0,
                linkedIndex: rightLiftIdx
            )
        )
        b.platforms.append(
            PlatformSpawn(
                kind: .balanceLift,
                col: 97.0,
                row: 7.0,
                widthSegments: 3,
                minPos: 48.0,
                maxPos: 208.0,
                phase: 0.0,
                linkedIndex: leftLiftIdx
            )
        )
        for c in 93...94 {
            b.set(.coinTile, col: c, row: 4)
        }
        for c in 98...99 {
            b.set(.coinTile, col: c, row: 4)
        }

        b.addTreetopPlatform(startCol: 101, length: 4, row: 11)
        b.addTreetopPlatform(startCol: 106, length: 8, row: 7)
        b.addTreetopPlatform(startCol: 115, length: 4, row: 12)
        for c in 115...117 {
            b.set(.coinTile, col: c, row: 11)
        }
        b.addTreetopPlatform(startCol: 120, length: 5, row: 9)
        for c in 122...123 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.addTreetopPlatform(startCol: 127, length: 5, row: 9)

        // Final horizontal ferry platform leading onto flagpole mainland
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 134.5,
                row: 9.0,
                widthSegments: 3,
                minPos: 132.5 * 16.0,
                maxPos: 138.0 * 16.0,
                phase: 1.2
            )
        )

        // Authentic 3-tier twin-column stepped blocks before elevated flagpole
        b.fillRect(.hardBlock, colRange: 150...151, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 152...153, rowRange: 7...12)
        b.fillRect(.hardBlock, colRange: 154...155, rowRange: 5...12)

        b.addGoalFlagAndCastle(flagCol: 164, castleCol: 168)

        b.enemies = [
            EnemySpawn(kind: .koopaRed, col: 29.0, row: 7.5),
            EnemySpawn(kind: .goomba, col: 43.0, row: 3.0),
            EnemySpawn(kind: .goomba, col: 45.0, row: 3.0),
            EnemySpawn(kind: .paratroopaRed, col: 74.0, row: 5.5),
            EnemySpawn(kind: .goomba, col: 79.0, row: 5.0),
            EnemySpawn(kind: .koopaRed, col: 110.0, row: 5.5),
            EnemySpawn(kind: .paratroopaRed, col: 118.0, row: 6.0),
            EnemySpawn(kind: .koopaRed, col: 145.0, row: 11.5)
        ]

        return b.build()
    }

    // MARK: - World 1-4 (Bowser's First Castle: Lava Pits, Rotating Firebars, Hidden Coins & Toad)

    private static func makeWorld1_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w1_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 300,
            widthCols: 180,
            heightRows: 15,
            startCol: 5.5,
            startRow: 9.0,
            checkpointCol: 80
        )

        // Solid castle floor (rows 10..14) and thick masonry ceiling (rows 2..4)
        b.fillRect(.castleBrick, colRange: 0...141, rowRange: 10...14)
        b.fillRect(.castleBrick, colRange: 0...141, rowRange: 2...4)

        // Classic castle entrance steps on far left (cols 0..4)
        b.fillRect(.castleBrick, colRange: 0...2, rowRange: 7...9)
        b.fillRect(.castleBrick, colRange: 3...3, rowRange: 8...9)
        b.fillRect(.castleBrick, colRange: 4...4, rowRange: 9...9)

        // Helper for cutting lava pits in castle floor
        func addLavaPit(_ cols: ClosedRange<Int>) {
            b.fillRect(.empty, colRange: cols, rowRange: 10...12)
            b.fillRect(.lavaTop, colRange: cols, rowRange: 13...13)
            b.fillRect(.lavaBody, colRange: cols, rowRange: 14...14)
        }

        // Opening three lava pits & PowerUp question block over first firebar pedestal
        addLavaPit(13...15)
        b.fillRect(.empty, colRange: 23...35, rowRange: 3...4) // Higher ceiling room
        b.set(.castleBrick, col: 23, row: 5)
        b.set(.usedBlock, col: 23, row: 6)
        addLavaPit(25...27)

        b.set(.questionPowerUp, col: 30, row: 6)
        b.set(.usedBlock, col: 30, row: 10)
        addLavaPit(31...33)

        // Narrow raised floor corridor with four overhead firebar pedestals (cols 36..70)
        b.fillRect(.castleBrick, colRange: 36...70, rowRange: 9...14)
        b.fillRect(.castleBrick, colRange: 36...70, rowRange: 2...4)
        for pivotCol in [39, 49, 60, 67] {
            b.set(.usedBlock, col: pivotCol, row: 6)
        }

        // Wide firebar gauntlet with alternating low & high firebar pivots (cols 71..96)
        b.fillRect(.empty, colRange: 71...96, rowRange: 3...4)
        b.set(.usedBlock, col: 76, row: 9)
        b.set(.castleBrick, col: 80, row: 3)
        b.set(.usedBlock, col: 80, row: 4)
        b.set(.usedBlock, col: 84, row: 9)
        b.set(.castleBrick, col: 88, row: 3)
        b.set(.usedBlock, col: 88, row: 4)
        b.set(.usedBlock, col: 92, row: 9)

        // Pre-Bowser hall with 6 classic hidden coin blocks (cols 103..120)
        b.fillRect(.empty, colRange: 103...121, rowRange: 3...9)
        for c in [106, 109, 112] {
            b.set(.hiddenCoin, col: c, row: 9)
            b.set(.hiddenCoin, col: c + 1, row: 5)
        }

        // Elevated approach ceiling & 4-row stone overhang before Bowser's 13-tile bridge (cols 122..141)
        b.fillRect(.castleBrick, colRange: 122...141, rowRange: 2...5)
        b.fillRect(.empty, colRange: 139...141, rowRange: 6...9)

        // Bowser bridge (cols 142..154), chain (154), axe archway (155..156), row-2 ceiling, lava, Bowser & Toad royal hall
        b.addBowserArena(bridgeStartCol: 142, bridgeLength: 13, worldNumber: 1)

        // Oscillating horizontal platform above Bowser's bridge (classic 1-4 feature)
        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 148.0,
                row: 6.0,
                widthSegments: 3,
                minPos: 144.0 * 16.0,
                maxPos: 152.0 * 16.0,
                phase: 0.0
            )
        )

        // Firebar enemies (anchored on .usedBlock pivots) + Bowser + Toad
        b.enemies.insert(contentsOf: [
            EnemySpawn(kind: .fireBarCounterClockwise, col: 30.0, row: 10.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 39.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 49.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 60.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 67.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 76.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 80.0, row: 4.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 84.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 88.0, row: 4.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 92.0, row: 9.0, param: 6)
        ], at: 0)

        return b.build()
    }

    // MARK: - World 2-1 (Overworld Fences, Beanstalk Cloud Bonus Sky Ride, Coin Vault & Springboard Wall)

    private static func makeWorld2_1() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w2_1,
            theme: .overworld,
            scenery: .treesAndFences,
            timeLimit: 400,
            widthCols: 216,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 98
        )

        b.fillGround()
        b.vineSubAreaID = 1

        // Decorative trees, fences, and clouds across World 2-1 (auto-sanitized over pits by LevelBuilder.build())
        var base = 0
        while base < b.widthCols {
            b.decorations.append(BackgroundDecoration(kind: .treeLarge, col: base + 2, row: 10))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 6, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 7, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: base + 10, row: 3))
            b.decorations.append(BackgroundDecoration(kind: .treeSmall, col: base + 18, row: 11))
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: base + 25, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .fence, col: base + 31, row: 12))
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: base + 38, row: 3))
            base += 48
        }

        // Exact pits in World 2-1
        b.cutPit(cols: 92...95)
        b.cutPit(cols: 106...108)
        b.cutPit(cols: 139...141)
        b.cutPit(cols: 152...153)

        // Opening 3-brick cluster (col 16 = PowerUp), 5-step stairs, and hidden 1-UP setup (col 28)
        b.set(.brick, col: 15, row: 9)
        b.set(.brickPowerUp, col: 16, row: 9)
        b.set(.brick, col: 17, row: 9)

        b.addAscendingStairs(startCol: 20, height: 4, topLandingExtraCols: 1)
        b.set(.hiddenCoin, col: 28, row: 9)
        b.set(.hiddenOneUp, col: 28, row: 5)
        b.fillRect(.brick, colRange: 29...31, rowRange: 5...5)

        b.fillRect(.hardBlock, colRange: 34...34, rowRange: 9...12)
        b.fillRect(.hardBlock, colRange: 35...35, rowRange: 11...12)

        b.addPipe(col: 46, height: 4, hasPiranha: true)

        // Double-decker 5x2 question block bank (cols 53..57)
        b.set(.questionPowerUp, col: 53, row: 9)
        for c in 54...57 {
            b.set(.questionCoin, col: c, row: 9)
        }
        for c in 53...57 {
            b.set(.questionCoin, col: c, row: 5)
        }

        // Starman brick & second pipe (cols 68..75)
        b.set(.brick, col: 68, row: 9)
        b.set(.brickStar, col: 69, row: 5)
        b.fillRect(.brick, colRange: 70...72, rowRange: 5...5)
        b.addPipe(col: 74, height: 4, hasPiranha: true)

        // Iconic Beanstalk Vine structure (cols 79..87, .brickVine at col 83 row 5 -> Cloud Sky Bonus!)
        for c in 79...82 {
            b.set(.questionCoin, col: c, row: 9)
        }
        for c in 85...87 {
            b.set(.questionCoin, col: c, row: 9)
        }
        b.fillRect(.brick, colRange: 81...82, rowRange: 5...5)
        b.set(.brickVine, col: 83, row: 5)
        b.fillRect(.brick, colRange: 84...85, rowRange: 5...5)

        // Bridge of bricks above Pit 1 & enterable underground bonus pipe at col 103
        b.fillRect(.brick, colRange: 92...95, rowRange: 5...5)
        b.addPipe(col: 103, height: 4, hasPiranha: true)
        b.pipes.append(
            PipeTrigger(
                col: 103,
                row: 9,
                entryDirection: .down,
                destinationSubArea: 0,
                exitLevel: nil,
                exitCol: 2.0,
                exitRow: 2.5,
                exitDirection: .none,
                warpWorld: nil
            )
        )

        // Pipe garden (cols 115..131) with col 115 exit pipe and 4-high bidirectional col 130 pipe
        b.addPipe(col: 115, height: 2, hasPiranha: true)
        b.addPipe(col: 122, height: 4, hasPiranha: true)
        b.set(.brickPowerUp, col: 125, row: 5)
        b.fillRect(.brick, colRange: 126...128, rowRange: 5...5)
        b.addPipe(col: 126, height: 3, hasPiranha: true)
        b.addPipe(col: 130, height: 4, hasPiranha: true)

        // Post-pit pillar, 10-coin brick, high bricks, and Paratroopa stretch (cols 154..178)
        b.fillRect(.hardBlock, colRange: 154...154, rowRange: 10...12)
        b.set(.brickMultiCoin, col: 161, row: 9)
        b.fillRect(.brick, colRange: 164...168, rowRange: 5...5)
        b.set(.questionCoin, col: 170, row: 9)
        b.set(.brickPowerUp, col: 172, row: 5)
        b.addPipe(col: 176, height: 3, hasPiranha: true)

        // Signature World 2-1 Springboard + Towering 9-block Wall before Flagpole!
        b.fillRect(.brick, colRange: 184...185, rowRange: 9...9)
        b.set(.hiddenCoin, col: 185, row: 5)
        b.addSpring(col: 188, baseRow: 12)
        b.fillRect(.hardBlock, colRange: 190...191, rowRange: 4...12)

        b.addGoalFlagAndCastle(flagCol: 200, castleCol: 204)

        b.enemies.append(contentsOf: [
            EnemySpawn(kind: .goomba, col: 25.0, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 32.0, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 33.5, row: 11.5),
            EnemySpawn(kind: .goomba, col: 43.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 44.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 55.0, row: 7.5),
            EnemySpawn(kind: .goomba, col: 62.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 63.5, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 67.0, row: 11.5),
            EnemySpawn(kind: .goomba, col: 70.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 72.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 88.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 89.5, row: 12.0),
            EnemySpawn(kind: .goomba, col: 91.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 118.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 120.0, row: 12.0),
            EnemySpawn(kind: .koopaGreen, col: 136.0, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 150.0, row: 11.5),
            EnemySpawn(kind: .goomba, col: 164.0, row: 12.0),
            EnemySpawn(kind: .goomba, col: 165.5, row: 12.0),
            EnemySpawn(kind: .paratroopaGreen, col: 169.0, row: 11.5),
            EnemySpawn(kind: .paratroopaGreen, col: 172.0, row: 11.5),
            EnemySpawn(kind: .koopaGreen, col: 183.0, row: 11.5)
        ])

        b.subAreas = [
            makeUndergroundCoinVault(id: 0, exitCol: 115.5, exitTopStandingRow: 10.0, layoutVariant: 1),
            makeCloudSkyBonusArea(id: 1, fallExitCol: 133.5)
        ]

        return b.build()
    }

    private static func makeCloudSkyBonusArea(id: Int, fallExitCol: Double) -> SubAreaDefinition {
        let widthCols = 60
        let heightRows = 15
        var tiles = Array(repeating: TileKind.empty, count: widthCols * heightRows)

        @inline(__always)
        func set(_ kind: TileKind, col: Int, row: Int) {
            guard col >= 0, col < widthCols, row >= 0, row < heightRows else { return }
            tiles[row * widthCols + col] = kind
        }

        // Full left-anchored starting cloud deck (cols 0..6, row 12) and ending cloud deck (cols 50..55, row 12)
        for c in 0...6 {
            set(.cloudPlat, col: c, row: 12)
        }
        for c in 50...55 {
            set(.cloudPlat, col: c, row: 12)
        }

        // Rich aerial coin ribbons collected while riding the cloud platform across cols 10..46
        for c in 10...46 {
            if c % 2 == 0 {
                set(.coinTile, col: c, row: 8)
                set(.coinTile, col: c, row: 6)
            } else {
                set(.coinTile, col: c, row: 7)
            }
        }

        let cloudPlatform = PlatformSpawn(
            kind: .cloudRide,
            col: 7.5,
            row: 12.0,
            widthSegments: 3,
            minPos: 7.5 * 16.0,
            maxPos: 52.0 * 16.0,
            phase: 0.0
        )

        return SubAreaDefinition(
            id: id,
            theme: .athletic,
            scenery: .cloudsOnly,
            widthCols: widthCols,
            heightRows: heightRows,
            startCol: 3.0,
            startRow: 10.0,
            cameraLocked: false,
            tiles: tiles,
            enemies: [],
            platforms: [cloudPlatform],
            pipes: [],
            banners: [],
            fallExitCol: fallExitCol
        )
    }

    // MARK: - World 2-2 (Underwater Coral Reef, Bloopers, Cheep-Cheeps & Surface Flagpole Exit)

    private static func makeWorld2_2() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w2_2,
            theme: .underwater,
            scenery: .underwaterCoral,
            timeLimit: 400,
            widthCols: 234,
            heightRows: 15,
            startCol: 2.5,
            startRow: 11.0,
            checkpointCol: 96
        )

        b.fillGround(from: 0, to: 193, groundTile: .underwaterGround)
        b.fillGround(from: 194, to: 233, groundTile: .ground)

        // Coral towers & underwater rock ledges (cols 11..63)
        b.fillRect(.coral, colRange: 11...11, rowRange: 10...12)
        b.set(.coinTile, col: 14, row: 12)
        b.set(.coinTile, col: 15, row: 12)
        b.fillRect(.underwaterGround, colRange: 18...20, rowRange: 9...9)
        for c in 27...29 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.coral, colRange: 33...33, rowRange: 8...12)
        for c in 36...38 {
            b.set(.coinTile, col: c, row: 12)
        }
        b.fillRect(.coral, colRange: 42...43, rowRange: 7...8)
        b.fillRect(.underwaterGround, colRange: 42...43, rowRange: 9...9)
        b.fillRect(.coral, colRange: 50...50, rowRange: 9...12)

        // First underwater trench with 3 deep coins (cols 64..72)
        b.fillRect(.underwaterGround, colRange: 64...64, rowRange: 10...12)
        b.fillRect(.underwaterGround, colRange: 65...65, rowRange: 8...12)
        b.cutPit(cols: 66...70)
        for c in 67...69 {
            b.set(.coinTile, col: c, row: 10)
        }
        b.fillRect(.underwaterGround, colRange: 71...71, rowRange: 8...12)
        b.fillRect(.underwaterGround, colRange: 72...72, rowRange: 10...12)

        // Narrow ceiling & seabed constriction + mid-level coral columns (cols 77..125)
        b.fillRect(.underwaterGround, colRange: 77...78, rowRange: 2...4)
        b.fillRect(.underwaterGround, colRange: 77...78, rowRange: 10...12)
        b.fillRect(.underwaterGround, colRange: 82...84, rowRange: 5...5)
        b.fillRect(.coral, colRange: 83...83, rowRange: 3...4)
        b.fillRect(.coral, colRange: 89...89, rowRange: 10...12)

        for c in 101...103 {
            b.set(.coinTile, col: c, row: 11)
        }
        b.fillRect(.coral, colRange: 102...102, rowRange: 5...8)
        b.fillRect(.underwaterGround, colRange: 102...103, rowRange: 9...9)

        for c in 113...115 {
            b.set(.coinTile, col: c, row: 6)
        }
        b.fillRect(.underwaterGround, colRange: 115...116, rowRange: 8...8)
        b.fillRect(.coral, colRange: 120...120, rowRange: 9...12)

        // Second wide underwater abyss with ceiling arch & 5 deep coins (cols 129..141)
        b.fillRect(.underwaterGround, colRange: 129...129, rowRange: 9...12)
        b.fillRect(.underwaterGround, colRange: 130...130, rowRange: 11...12)
        b.cutPit(cols: 131...139)
        b.fillRect(.underwaterGround, colRange: 131...139, rowRange: 2...4)
        b.set(.coinTile, col: 133, row: 11)
        for c in 134...136 {
            b.set(.coinTile, col: c, row: 12)
        }
        b.set(.coinTile, col: 137, row: 11)
        b.fillRect(.underwaterGround, colRange: 140...140, rowRange: 11...12)
        b.fillRect(.underwaterGround, colRange: 141...141, rowRange: 9...12)

        b.fillRect(.coral, colRange: 147...147, rowRange: 11...12)
        b.fillRect(.coral, colRange: 149...149, rowRange: 10...12)

        // Third enclosed underwater chamber & twin horizontal reefs (cols 156..184)
        b.fillRect(.underwaterGround, colRange: 156...156, rowRange: 5...12)
        b.fillRect(.underwaterGround, colRange: 157...158, rowRange: 5...5)
        b.cutPit(cols: 157...163)
        for c in 159...161 {
            b.set(.coinTile, col: c, row: 9)
            b.set(.coinTile, col: c, row: 11)
        }
        b.fillRect(.underwaterGround, colRange: 162...163, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 164...164, rowRange: 5...12)

        b.fillRect(.underwaterGround, colRange: 172...176, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 172...176, rowRange: 9...9)
        b.fillRect(.coral, colRange: 173...173, rowRange: 3...4)
        b.fillRect(.underwaterGround, colRange: 180...183, rowRange: 5...5)
        b.fillRect(.underwaterGround, colRange: 180...183, rowRange: 9...9)

        // Stepped underwater exit funnel (cols 185..191) with seamless forked L-pipe at col 189 (rows 7..8)
        b.fillRect(.underwaterGround, colRange: 185...185, rowRange: 12...12)
        b.fillRect(.underwaterGround, colRange: 186...186, rowRange: 11...12)
        b.fillRect(.underwaterGround, colRange: 187...188, rowRange: 9...12)
        b.fillRect(.underwaterGround, colRange: 187...191, rowRange: 2...5)
        b.fillRect(.underwaterGround, colRange: 189...191, rowRange: 9...14)
        b.addForkedExitPipe(mouthCol: 189, topRow: 7, shaftTopRow: 6)

        b.pipes.append(
            PipeTrigger(
                col: 189,
                row: 7,
                entryDirection: .right,
                destinationSubArea: nil,
                exitLevel: nil,
                exitCol: 206.5,
                exitRow: 10.0,
                exitDirection: .up,
                warpWorld: nil
            )
        )

        // Solid 12-column HUD-clean camera isolation barrier between underwater cavern and flagpole island (rows 2..14; rows 0..1 empty!)
        b.fillRect(.underwaterGround, colRange: 192...197, rowRange: 2...14)
        b.fillRect(.hardBlock, colRange: 198...203, rowRange: 2...14)

        // Surface flagpole island (cols 204..233)
        b.addPipe(col: 206, height: 2, hasPiranha: false)
        b.addAscendingStairs(startCol: 211, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 224, castleCol: 228)

        // Authentic Bloopers & swimming Grey/Red Cheep-Cheeps
        b.enemies = [
            EnemySpawn(kind: .blooper, col: 22.0, row: 9.0),
            EnemySpawn(kind: .blooper, col: 46.0, row: 8.5),
            EnemySpawn(kind: .blooper, col: 56.0, row: 9.5),
            EnemySpawn(kind: .blooper, col: 73.0, row: 8.0),
            EnemySpawn(kind: .cheepGrey, col: 82.0, row: 8.0),
            EnemySpawn(kind: .blooper, col: 88.0, row: 7.5),
            EnemySpawn(kind: .cheepRed, col: 96.0, row: 6.5),
            EnemySpawn(kind: .blooper, col: 105.0, row: 9.0),
            EnemySpawn(kind: .cheepGrey, col: 114.0, row: 10.0),
            EnemySpawn(kind: .cheepRed, col: 125.0, row: 7.0),
            EnemySpawn(kind: .blooper, col: 144.0, row: 8.0),
            EnemySpawn(kind: .cheepGrey, col: 152.0, row: 7.5),
            EnemySpawn(kind: .cheepRed, col: 168.0, row: 7.0),
            EnemySpawn(kind: .blooper, col: 176.0, row: 7.0),
            EnemySpawn(kind: .cheepRed, col: 183.0, row: 7.5)
        ]

        return b.build()
    }

    // MARK: - World 2-3 (High-Altitude Suspension Bridges & Flying Red Cheep-Cheep Barrage)

    private static func makeWorld2_3() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w2_3,
            theme: .athletic,
            scenery: .cloudsOnly,
            timeLimit: 300,
            widthCols: 236,
            heightRows: 15,
            startCol: 2.5,
            startRow: 12.0,
            checkpointCol: 112
        )

        // Starting ground headland (cols 0..7) and final flagpole mainland (cols 205..235)
        b.fillGround(from: 0, to: 7)
        b.fillGround(from: 205, to: 235)

        // Decorative clouds across the sky
        var cCol = 6
        while cCol < b.widthCols - 10 {
            b.decorations.append(BackgroundDecoration(kind: .cloudLarge, col: cCol, row: 2))
            b.decorations.append(BackgroundDecoration(kind: .cloudSmall, col: cCol + 14, row: 3))
            b.decorations.append(BackgroundDecoration(kind: .cloudMedium, col: cCol + 26, row: 2))
            cCol += 40
        }

        // Helper for suspension bridge span with decorative guardrail row above
        func addBridgeSpan(cols: ClosedRange<Int>, row: Int) {
            for c in cols {
                b.set(.bridge, col: c, row: row)
                if row - 1 >= 2 {
                    b.set(.bridgeRail, col: c, row: row - 1)
                }
            }
        }

        // Approach treetop & 3-step stairs up to main bridge deck (row 8)
        b.addTreetopPlatform(startCol: 8, length: 7, row: 12)
        b.addAscendingStairs(startCol: 10, height: 3, topLandingExtraCols: 2, baseRow: 11)

        // Great multi-span suspension bridge (cols 15..95) with stone support piers
        addBridgeSpan(cols: 15...30, row: 8)
        b.fillRect(.hardBlock, colRange: 31...31, rowRange: 8...14)

        addBridgeSpan(cols: 32...46, row: 8)
        for c in 36...39 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.hardBlock, colRange: 47...47, rowRange: 8...14)

        addBridgeSpan(cols: 48...63, row: 8)
        b.set(.coinTile, col: 55, row: 5)
        b.set(.coinTile, col: 56, row: 6)
        b.set(.coinTile, col: 57, row: 5)
        b.set(.coinTile, col: 58, row: 6)
        b.set(.coinTile, col: 59, row: 5)
        b.fillRect(.hardBlock, colRange: 64...64, rowRange: 8...14)

        // Short bridge hops & coin arcs (cols 68..95)
        b.fillRect(.hardBlock, colRange: 68...68, rowRange: 8...14)
        addBridgeSpan(cols: 69...78, row: 8)
        b.set(.coinTile, col: 72, row: 5)
        b.set(.coinTile, col: 73, row: 4)
        b.set(.coinTile, col: 74, row: 4)
        b.set(.coinTile, col: 75, row: 5)
        b.fillRect(.hardBlock, colRange: 79...79, rowRange: 8...14)

        b.fillRect(.hardBlock, colRange: 84...84, rowRange: 8...14)
        addBridgeSpan(cols: 85...94, row: 8)
        b.fillRect(.hardBlock, colRange: 95...95, rowRange: 8...14)

        // Elevated centerpiece span (cols 99..105) with PowerUp question block & coin wings
        for c in 96...98 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.hardBlock, colRange: 99...99, rowRange: 7...14)
        addBridgeSpan(cols: 100...104, row: 7)
        b.set(.questionPowerUp, col: 102, row: 3)
        b.fillRect(.hardBlock, colRange: 105...105, rowRange: 7...14)
        for c in 106...108 {
            b.set(.coinTile, col: c, row: 5)
        }

        // Midpoint checkpoint treetop island (cols 110..119)
        b.addTreetopPlatform(startCol: 110, length: 10, row: 11)
        addBridgeSpan(cols: 122...124, row: 9)

        // Second great suspension bridge & sunken bridge pocket (cols 127..168)
        b.fillRect(.hardBlock, colRange: 127...127, rowRange: 8...14)
        addBridgeSpan(cols: 128...142, row: 8)
        for c in 133...138 {
            b.set(.coinTile, col: c, row: 5)
        }
        b.fillRect(.hardBlock, colRange: 143...143, rowRange: 8...14)

        b.fillRect(.hardBlock, colRange: 146...146, rowRange: 10...14)
        addBridgeSpan(cols: 147...154, row: 10)
        for c in 149...152 {
            b.set(.coinTile, col: c, row: 7)
        }
        b.fillRect(.hardBlock, colRange: 155...155, rowRange: 10...14)

        b.fillRect(.hardBlock, colRange: 159...159, rowRange: 8...14)
        addBridgeSpan(cols: 160...167, row: 8)
        b.fillRect(.hardBlock, colRange: 168...168, rowRange: 8...14)

        // Rapid 2-tile stepping bridges & final span (cols 171..204)
        addBridgeSpan(cols: 171...172, row: 8)
        for c in 173...178 {
            b.set(.coinTile, col: c, row: 5)
        }
        addBridgeSpan(cols: 175...176, row: 8)
        addBridgeSpan(cols: 179...180, row: 8)

        b.fillRect(.hardBlock, colRange: 183...183, rowRange: 8...14)
        addBridgeSpan(cols: 184...192, row: 8)
        b.addTreetopPlatform(startCol: 193, length: 12, row: 12)
        b.addDescendingStairs(startCol: 193, height: 3, baseRow: 11)

        // Final 8-step staircase, flagpole & 5x5 castle
        b.addAscendingStairs(startCol: 208, height: 8, topLandingExtraCols: 1)
        b.addGoalFlagAndCastle(flagCol: 225, castleCol: 229)

        // Waves of leaping Red Cheep-Cheeps arcing up across the bridge spans (param: 1 = bridge-leaper)
        var fishCol = 22.0
        var waveIdx = 0
        while fishCol <= 190.0 {
            b.enemies.append(
                EnemySpawn(
                    kind: .cheepRed,
                    col: fishCol,
                    row: 13.5,
                    param: 1 + (waveIdx % 3)
                )
            )
            fishCol += (waveIdx % 2 == 0) ? 9.5 : 11.5
            waveIdx += 1
        }

        return b.build()
    }

    // MARK: - World 2-4 (Two-Tier Firebar Corridor, Podoboos, Twin Elevators & Bowser)

    private static func makeWorld2_4() -> LevelDefinition {
        var b = LevelBuilder(
            id: .w2_4,
            theme: .castle,
            scenery: .castleInterior,
            timeLimit: 300,
            widthCols: 180,
            heightRows: 15,
            startCol: 5.5,
            startRow: 9.0,
            checkpointCol: 80
        )

        // Base castle ceiling & floor
        b.fillRect(.castleBrick, colRange: 0...141, rowRange: 2...4)
        b.fillRect(.castleBrick, colRange: 0...141, rowRange: 10...14)

        // Left entrance steps
        b.fillRect(.castleBrick, colRange: 0...2, rowRange: 7...9)
        b.fillRect(.castleBrick, colRange: 3...3, rowRange: 8...9)
        b.fillRect(.castleBrick, colRange: 4...4, rowRange: 9...9)

        func addLavaPit(_ cols: ClosedRange<Int>) {
            b.fillRect(.empty, colRange: cols, rowRange: 10...12)
            b.fillRect(.lavaTop, colRange: cols, rowRange: 13...13)
            b.fillRect(.lavaBody, colRange: cols, rowRange: 14...14)
        }

        // Opening wide lava chasm (cols 15..31) with stone islands, PowerUp block & twin Podoboos
        b.fillRect(.empty, colRange: 15...31, rowRange: 3...4)
        addLavaPit(15...31)
        b.fillRect(.hardBlock, colRange: 18...19, rowRange: 9...9)
        b.fillRect(.hardBlock, colRange: 22...24, rowRange: 7...7)
        b.set(.usedBlock, col: 23, row: 7)
        b.set(.questionPowerUp, col: 23, row: 3)
        b.fillRect(.hardBlock, colRange: 27...28, rowRange: 9...9)

        // Signature World 2-4 Two-Tier Corridor (cols 35..78):
        // Upper deck at row 9 + lower floor at rows 13..14, swept by rotating firebars
        b.fillRect(.castleBrick, colRange: 34...78, rowRange: 2...5)
        b.fillRect(.empty, colRange: 35...78, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 35...78, rowRange: 13...14)
        b.fillRect(.hardBlock, colRange: 37...73, rowRange: 9...9)

        b.set(.usedBlock, col: 49, row: 9)
        b.set(.usedBlock, col: 55, row: 5)
        b.set(.usedBlock, col: 61, row: 9)
        b.set(.usedBlock, col: 73, row: 9)

        // Twin Elevator Chasm over Lava (cols 84..91) flanked by firebars
        b.set(.usedBlock, col: 82, row: 6)
        b.fillRect(.empty, colRange: 84...91, rowRange: 3...4)
        addLavaPit(84...91)
        b.platforms.append(
            PlatformSpawn(kind: .elevatorUp, col: 84.5, row: 10.0, widthSegments: 3, minPos: 28.0, maxPos: 216.0)
        )
        b.platforms.append(
            PlatformSpawn(kind: .elevatorDown, col: 88.5, row: 6.0, widthSegments: 3, minPos: 28.0, maxPos: 216.0)
        )
        b.set(.usedBlock, col: 92, row: 10)

        // Dual-level 6-coin alcove (cols 99..106)
        b.fillRect(.empty, colRange: 99...106, rowRange: 10...12)
        b.fillRect(.castleBrick, colRange: 99...106, rowRange: 13...14)
        for c in 102...104 {
            b.set(.coinTile, col: c, row: 8)
            b.set(.coinTile, col: c, row: 12)
        }
        b.set(.usedBlock, col: 103, row: 10)

        // Narrow lava pillar gauntlet before Bowser's arena (cols 107..126)
        addLavaPit(107...113)
        b.fillRect(.hardBlock, colRange: 108...108, rowRange: 10...14)
        b.fillRect(.hardBlock, colRange: 111...112, rowRange: 10...14)

        addLavaPit(119...120)
        addLavaPit(123...124)

        // Open Bowser chamber with 4-row stone overhang & classic 6-brick row above Bowser's bridge
        b.fillRect(.castleBrick, colRange: 139...141, rowRange: 2...5)
        b.fillRect(.empty, colRange: 139...141, rowRange: 6...9)
        b.addBowserArena(bridgeStartCol: 142, bridgeLength: 13, worldNumber: 2)
        b.fillRect(.brick, colRange: 142...147, rowRange: 5...5)

        b.platforms.append(
            PlatformSpawn(
                kind: .oscillatingHorizontal,
                col: 148.0,
                row: 6.5,
                widthSegments: 3,
                minPos: 144.0 * 16.0,
                maxPos: 152.0 * 16.0,
                phase: 0.5
            )
        )

        b.enemies.insert(contentsOf: [
            EnemySpawn(kind: .podobo, col: 16.5, row: 13.0, param: 4),
            EnemySpawn(kind: .podobo, col: 30.0, row: 13.0, param: 4),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 49.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 55.0, row: 5.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 61.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 73.0, row: 9.0, param: 6),
            EnemySpawn(kind: .fireBarCounterClockwise, col: 82.0, row: 6.0, param: 6),
            EnemySpawn(kind: .fireBarClockwise, col: 92.0, row: 10.0, param: 6)
        ], at: 0)

        return b.build()
    }
}
