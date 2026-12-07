import Foundation
import HoboCore

public enum HoboCampaignBuilder {
    /// Builds the complete 2008 SeethingSwarm Hobo 1 campaign catalog:
    /// - 4 authentic side-scrolling street sections (Landfill & Hotdogs Alley, Granny's Coffee & Stoner Park,
    ///   Arus Groceries & Nightclub, Truck Yard & Final Showdown)
    /// - All 18 street landmarks & graffiti pieces synchronized 1:1 with HoboStreetBackdropRenderer's
    ///   terrain transitions and HoboMasterCompositor's showcase camera windows
    /// - Throwable trash cans & glass bottles, neutral-vs-hostile enemy waves, 3 human bosses +
    ///   the unique City Dump Truck vehicle boss, and the final 6-officer police surround wave
    /// - 11-beat Intro comic & tutorial sequence + 5-beat Prison Cell Nap ending & SUPERHOBO unlock
    public static func buildCatalog() -> HoboCampaignCatalog {
        HoboCampaignCatalog(
            sections: [
                buildSection1LandfillAndAlley(),
                buildSection2CoffeeAndStonerPark(),
                buildSection3GroceriesAndNightclub(),
                buildSection4TruckYardShowdown()
            ],
            introBeats: buildIntroBeats(),
            endingBeats: buildEndingBeats()
        )
    }

    // MARK: - Section 1 (Index 0): Landfill & Hotdogs Alley -> Boss: Football Player -> Password: HOTDOGS

    private static func buildSection1LandfillAndAlley() -> HoboSectionBlueprint {
        // Synchronized with HoboStreetBackdropRenderer dumpTransitionX = 690.0 and showcase shot1 cameraX = 320 (320..920)
        let landmarks: [HoboLandmarkSpec] = [
            HoboLandmarkSpec(
                kind: .cardboardBed,
                x: 95.0,
                y: 348.0,
                scale: 1.0,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .cityDumpKeepOutSign,
                x: 365.0,
                y: 264.0,
                scale: 1.0,
                textOverride: "CITY DUMP"
            ),
            HoboLandmarkSpec(
                kind: .fleeingDumpTruckProp,
                x: 555.0,
                y: 286.0,
                scale: 1.0,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .brickGraffitiChale,
                x: 840.0,
                y: 156.0,
                scale: 1.0,
                textOverride: "CHALE WAS HERE"
            ),
            HoboLandmarkSpec(
                kind: .brickGraffitiBuy,
                x: 1260.0,
                y: 152.0,
                scale: 1.0,
                textOverride: "BUY!!"
            ),
            HoboLandmarkSpec(
                kind: .brickGraffitiBarge,
                x: 1640.0,
                y: 162.0,
                scale: 1.0,
                textOverride: "BARGE"
            ),
            HoboLandmarkSpec(
                kind: .hotdogsStand,
                x: 2080.0,
                y: 268.0,
                scale: 1.04,
                textOverride: "HOTDOGS"
            )
        ]

        let initialProps: [HoboPropPlacement] = [
            HoboPropPlacement(kind: .glassBottle, x: 230.0, groundY: 342.0),
            HoboPropPlacement(kind: .trashCan, x: 490.0, groundY: 410.0),
            HoboPropPlacement(kind: .glassBottle, x: 860.0, groundY: 336.0),
            HoboPropPlacement(kind: .trashCan, x: 1120.0, groundY: 418.0),
            HoboPropPlacement(kind: .glassBottle, x: 1460.0, groundY: 348.0),
            HoboPropPlacement(kind: .trashCan, x: 1740.0, groundY: 412.0),
            HoboPropPlacement(kind: .trashCan, x: 1980.0, groundY: 338.0),
            HoboPropPlacement(kind: .glassBottle, x: 2210.0, groundY: 424.0)
        ]

        // 10 enemies total in Section 1 -> unlocks AAS Spit (3 kills) & SSA Snot (7 kills), matching HOTDOGS
        let waves: [HoboWaveZone] = [
            HoboWaveZone(
                id: 1,
                triggerX: 280.0,
                lockCameraX: 120.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 480.0,
                        groundY: 368.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 101
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .wasteCollector,
                        offsetX: 595.0,
                        groundY: 332.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 102
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .wasteCollector,
                        offsetX: 655.0,
                        groundY: 412.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 103
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 2,
                triggerX: 860.0,
                lockCameraX: 680.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .casualCitizen,
                        offsetX: 1020.0,
                        groundY: 344.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 104
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bartKid,
                        offsetX: 1135.0,
                        groundY: 382.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 105
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .smileyHoodieGuy,
                        offsetX: 1210.0,
                        groundY: 418.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 106
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 3,
                triggerX: 1440.0,
                lockCameraX: 1240.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1680.0,
                        groundY: 348.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 107
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1765.0,
                        groundY: 406.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 108
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 4,
                triggerX: 1980.0,
                lockCameraX: 1800.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .bartKid,
                        offsetX: 2180.0,
                        groundY: 336.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 109
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bossFootballPlayer,
                        offsetX: 2295.0,
                        groundY: 384.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 110
                    )
                ],
                isFinalSurrenderWave: false
            )
        ]

        return HoboSectionBlueprint(
            index: 0,
            title: "SECTION 1 — CITY DUMP & HOTDOGS ALLEY",
            subtitle: "Landfill Cardboard Pile to Downtown Hotdogs Stand",
            theme: .landfillToAlley,
            worldLength: 2400.0,
            checkpointPasswordAfterClear: "HOTDOGS",
            superPasswordVariant: "SUPERDOGS",
            landmarks: landmarks,
            initialProps: initialProps,
            waves: waves
        )
    }

    // MARK: - Section 2 (Index 1): Granny's Coffee & Stoner Park -> Boss: Businessman -> Password: PARKLIFE

    private static func buildSection2CoffeeAndStonerPark() -> HoboSectionBlueprint {
        // Synchronized with HoboStreetBackdropRenderer parkStartWorldX = 1040.0 and showcase shot2 cameraX = 1150 (1150..1750)
        let landmarks: [HoboLandmarkSpec] = [
            HoboLandmarkSpec(
                kind: .grannysCoffeeShop,
                x: 330.0,
                y: 268.0,
                scale: 1.0,
                textOverride: "GRANNY'S COFFEE"
            ),
            HoboLandmarkSpec(
                kind: .brickGraffitiShizzlez,
                x: 750.0,
                y: 156.0,
                scale: 1.0,
                textOverride: "SHIZZLEZ!"
            ),
            HoboLandmarkSpec(
                kind: .stonerParkArch,
                x: 1215.0,
                y: 268.0,
                scale: 1.02,
                textOverride: "WELCOME TO STONER PARK"
            ),
            HoboLandmarkSpec(
                kind: .parkBench,
                x: 1475.0,
                y: 278.0,
                scale: 1.0,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .parkTreeCluster,
                x: 1650.0,
                y: 268.0,
                scale: 1.05,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .parkTreeCluster,
                x: 1960.0,
                y: 268.0,
                scale: 1.04,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .parkBench,
                x: 2180.0,
                y: 278.0,
                scale: 1.0,
                textOverride: nil
            )
        ]

        let initialProps: [HoboPropPlacement] = [
            HoboPropPlacement(kind: .trashCan, x: 280.0, groundY: 412.0),
            HoboPropPlacement(kind: .glassBottle, x: 560.0, groundY: 338.0),
            HoboPropPlacement(kind: .trashCan, x: 940.0, groundY: 418.0),
            HoboPropPlacement(kind: .glassBottle, x: 1290.0, groundY: 342.0),
            HoboPropPlacement(kind: .trashCan, x: 1590.0, groundY: 422.0),
            HoboPropPlacement(kind: .glassBottle, x: 1860.0, groundY: 336.0),
            HoboPropPlacement(kind: .trashCan, x: 2090.0, groundY: 416.0),
            HoboPropPlacement(kind: .glassBottle, x: 2320.0, groundY: 346.0)
        ]

        // 11 enemies in Section 2 (cumulative 21) -> unlocks AS Belch (12 kills) & SA Fart (18 kills), matching PARKLIFE
        let waves: [HoboWaveZone] = [
            HoboWaveZone(
                id: 5,
                triggerX: 310.0,
                lockCameraX: 140.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .casualCitizen,
                        offsetX: 470.0,
                        groundY: 350.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 201
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .femaleShopper,
                        offsetX: 560.0,
                        groundY: 408.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 202
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .smileyHoodieGuy,
                        offsetX: 660.0,
                        groundY: 374.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 203
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 6,
                triggerX: 900.0,
                lockCameraX: 720.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .femaleJogger,
                        offsetX: 1090.0,
                        groundY: 338.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 204
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bartKid,
                        offsetX: 1185.0,
                        groundY: 392.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 205
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1265.0,
                        groundY: 420.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 206
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 7,
                triggerX: 1500.0,
                lockCameraX: 1320.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .femaleJogger,
                        offsetX: 1680.0,
                        groundY: 344.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 207
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .smileyHoodieGuy,
                        offsetX: 1775.0,
                        groundY: 410.0,
                        initialProp: .trashCan,
                        startsHostile: true,
                        variantSeed: 208
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1855.0,
                        groundY: 372.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 209
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 8,
                triggerX: 2080.0,
                lockCameraX: 1900.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 2270.0,
                        groundY: 342.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 210
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bossBusinessman,
                        offsetX: 2385.0,
                        groundY: 386.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 211
                    )
                ],
                isFinalSurrenderWave: false
            )
        ]

        return HoboSectionBlueprint(
            index: 1,
            title: "SECTION 2 — GRANNY'S COFFEE & STONER PARK",
            subtitle: "Commercial Coffee Strip into Lush Stoner Park",
            theme: .coffeeStreetToPark,
            worldLength: 2500.0,
            checkpointPasswordAfterClear: "PARKLIFE",
            superPasswordVariant: "SUPERPARK",
            landmarks: landmarks,
            initialProps: initialProps,
            waves: waves
        )
    }

    // MARK: - Section 3 (Index 2): Groceries & Nightclub -> Boss: Angry Cop -> Password: PUSSYCAT

    private static func buildSection3GroceriesAndNightclub() -> HoboSectionBlueprint {
        // Synchronized with HoboStreetBackdropRenderer parkExitWorldX = 410, nightclubDistrictX = 1680, shot3 cameraX = 1780 (1780..2380)
        let landmarks: [HoboLandmarkSpec] = [
            HoboLandmarkSpec(
                kind: .parkTreeCluster,
                x: 210.0,
                y: 268.0,
                scale: 1.0,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .stopSignCrossing,
                x: 475.0,
                y: 276.0,
                scale: 1.0,
                textOverride: "STOP"
            ),
            HoboLandmarkSpec(
                kind: .cityDumpsterAlley,
                x: 890.0,
                y: 268.0,
                scale: 1.0,
                textOverride: "CITY DUMPSTER"
            ),
            HoboLandmarkSpec(
                kind: .arusGroceriesAwning,
                x: 1390.0,
                y: 268.0,
                scale: 1.02,
                textOverride: "ARUS GROCERIES"
            ),
            HoboLandmarkSpec(
                kind: .nightclubFacade,
                x: 2020.0,
                y: 268.0,
                scale: 1.04,
                textOverride: "NIGHTCLUB"
            )
        ]

        let initialProps: [HoboPropPlacement] = [
            HoboPropPlacement(kind: .glassBottle, x: 260.0, groundY: 346.0),
            HoboPropPlacement(kind: .trashCan, x: 540.0, groundY: 414.0),
            HoboPropPlacement(kind: .trashCan, x: 880.0, groundY: 338.0),
            HoboPropPlacement(kind: .glassBottle, x: 1180.0, groundY: 420.0),
            HoboPropPlacement(kind: .trashCan, x: 1460.0, groundY: 348.0),
            HoboPropPlacement(kind: .glassBottle, x: 1720.0, groundY: 416.0),
            HoboPropPlacement(kind: .glassBottle, x: 1990.0, groundY: 336.0),
            HoboPropPlacement(kind: .trashCan, x: 2220.0, groundY: 422.0),
            HoboPropPlacement(kind: .glassBottle, x: 2440.0, groundY: 350.0)
        ]

        // 12 enemies in Section 3 (cumulative 33, plus Angry Cop's backups) -> unlocks ASA Vomit (24) & SAS Poop Blast (30)
        let waves: [HoboWaveZone] = [
            HoboWaveZone(
                id: 9,
                triggerX: 320.0,
                lockCameraX: 150.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .femaleShopper,
                        offsetX: 510.0,
                        groundY: 346.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 301
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .grocerWorker,
                        offsetX: 615.0,
                        groundY: 396.0,
                        initialProp: .trashCan,
                        startsHostile: true,
                        variantSeed: 302
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 695.0,
                        groundY: 358.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 303
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 10,
                triggerX: 940.0,
                lockCameraX: 760.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .grocerWorker,
                        offsetX: 1140.0,
                        groundY: 340.0,
                        initialProp: .trashCan,
                        startsHostile: true,
                        variantSeed: 304
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .grocerWorker,
                        offsetX: 1235.0,
                        groundY: 416.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 305
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .riotCop,
                        offsetX: 1310.0,
                        groundY: 378.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 306
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 11,
                triggerX: 1560.0,
                lockCameraX: 1380.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .clubGoer,
                        offsetX: 1740.0,
                        groundY: 342.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 307
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .clubGoer,
                        offsetX: 1825.0,
                        groundY: 414.0,
                        initialProp: nil,
                        startsHostile: false,
                        variantSeed: 308
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bouncer,
                        offsetX: 1920.0,
                        groundY: 378.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 309
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 12,
                triggerX: 2180.0,
                lockCameraX: 2000.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .bouncer,
                        offsetX: 2360.0,
                        groundY: 342.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 310
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .riotCop,
                        offsetX: 2440.0,
                        groundY: 420.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 311
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bossAngryCop,
                        offsetX: 2515.0,
                        groundY: 384.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 312
                    )
                ],
                isFinalSurrenderWave: false
            )
        ]

        return HoboSectionBlueprint(
            index: 2,
            title: "SECTION 3 — ARUS GROCERIES & NIGHTCLUB",
            subtitle: "Stop Crossing, Dumpster Alley, Groceries & Nightclub",
            theme: .parkExitToNightclub,
            worldLength: 2600.0,
            checkpointPasswordAfterClear: "PUSSYCAT",
            superPasswordVariant: nil,
            landmarks: landmarks,
            initialProps: initialProps,
            waves: waves
        )
    }

    // MARK: - Section 4 (Index 3): Truck Yard Showdown -> Boss: City Dump Truck + Final Police Surround -> SUPERHOBO

    private static func buildSection4TruckYardShowdown() -> HoboSectionBlueprint {
        // Synchronized with HoboStreetBackdropRenderer yardGateWorldX = 420.0 and showcase shot4 cameraX = 1280 (1280..1880)
        // Container x seeds (780 % 3 == 0 olive-green, 1420 % 3 == 1 rust-oxide, 1982 % 3 == 2 steel-blue) showcase all 3 palettes!
        let landmarks: [HoboLandmarkSpec] = [
            HoboLandmarkSpec(
                kind: .truckYardKeepOutGate,
                x: 375.0,
                y: 268.0,
                scale: 1.02,
                textOverride: "TRUCK YARD"
            ),
            HoboLandmarkSpec(
                kind: .shippingContainer,
                x: 780.0,
                y: 258.0,
                scale: 1.0,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .shippingContainer,
                x: 1420.0,
                y: 258.0,
                scale: 1.04,
                textOverride: nil
            ),
            HoboLandmarkSpec(
                kind: .shippingContainer,
                x: 1982.0,
                y: 258.0,
                scale: 1.02,
                textOverride: nil
            )
        ]

        let initialProps: [HoboPropPlacement] = [
            HoboPropPlacement(kind: .trashCan, x: 250.0, groundY: 344.0),
            HoboPropPlacement(kind: .glassBottle, x: 480.0, groundY: 418.0),
            HoboPropPlacement(kind: .trashCan, x: 780.0, groundY: 338.0),
            HoboPropPlacement(kind: .glassBottle, x: 1040.0, groundY: 422.0),
            HoboPropPlacement(kind: .trashCan, x: 1320.0, groundY: 334.0),
            HoboPropPlacement(kind: .glassBottle, x: 1560.0, groundY: 428.0),
            HoboPropPlacement(kind: .trashCan, x: 1740.0, groundY: 336.0),
            HoboPropPlacement(kind: .trashCan, x: 1960.0, groundY: 424.0),
            HoboPropPlacement(kind: .glassBottle, x: 2160.0, groundY: 338.0),
            HoboPropPlacement(kind: .trashCan, x: 2310.0, groundY: 418.0)
        ]

        // 11 enemies in Section 4 (cumulative 44): Gate crew -> City Dump Truck vehicle boss -> Final 6-officer arrest wave
        let waves: [HoboWaveZone] = [
            HoboWaveZone(
                id: 13,
                triggerX: 340.0,
                lockCameraX: 160.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .wasteCollector,
                        offsetX: 540.0,
                        groundY: 344.0,
                        initialProp: .trashCan,
                        startsHostile: true,
                        variantSeed: 401
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .wasteCollector,
                        offsetX: 625.0,
                        groundY: 414.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 402
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .riotCop,
                        offsetX: 705.0,
                        groundY: 378.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 403
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 14,
                triggerX: 1380.0,
                lockCameraX: 1200.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .wasteCollector,
                        offsetX: 1560.0,
                        groundY: 424.0,
                        initialProp: .glassBottle,
                        startsHostile: true,
                        variantSeed: 404
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .bossCityDumpTruck,
                        offsetX: 1680.0,
                        groundY: 376.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 405
                    )
                ],
                isFinalSurrenderWave: false
            ),
            HoboWaveZone(
                id: 15,
                triggerX: 1980.0,
                lockCameraX: 1800.0,
                spawns: [
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1865.0,
                        groundY: 338.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 406
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 1915.0,
                        groundY: 420.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 407
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 2190.0,
                        groundY: 334.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 408
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .riotCop,
                        offsetX: 2255.0,
                        groundY: 382.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 409
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: 2310.0,
                        groundY: 426.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 410
                    ),
                    HoboEnemySpawnSpec(
                        archetype: .riotCop,
                        offsetX: 2355.0,
                        groundY: 362.0,
                        initialProp: nil,
                        startsHostile: true,
                        variantSeed: 411
                    )
                ],
                isFinalSurrenderWave: true
            )
        ]

        return HoboSectionBlueprint(
            index: 3,
            title: "SECTION 4 — TRUCK YARD & FINAL SHOWDOWN",
            subtitle: "City Dump Truck Boss & Police Squad Showdown",
            theme: .truckYardShowdown,
            worldLength: 2400.0,
            checkpointPasswordAfterClear: nil,
            superPasswordVariant: "SUPERHOBO",
            landmarks: landmarks,
            initialProps: initialProps,
            waves: waves
        )
    }

    // MARK: - Original 11-Beat Intro Cutscene & Tutorial Cards (Intro_1.png .. Intro_11.png)

    private static func buildIntroBeats() -> [HoboCutsceneBeat] {
        [
            HoboCutsceneBeat(
                index: 0,
                title: "AFTERNOON NAP AT THE CITY DUMP",
                subtitle: "Hobo snores peacefully on his cozy bed of flattened cardboard boxes in the middle of the landfill.",
                keyBadges: ["ZZZ"],
                duration: 2.3
            ),
            HoboCutsceneBeat(
                index: 1,
                title: "FOOTSTEPS IN THE GARBAGE",
                subtitle: "A grumpy patrol officer marches into the dump, tapping his baton and glaring at the sleeping vagrant.",
                keyBadges: [],
                duration: 2.2
            ),
            HoboCutsceneBeat(
                index: 2,
                title: "SMACK! WAKE-UP BATON!",
                subtitle: "WHACK! The cop slams his nightstick right into Hobo's face to chase him out of the landfill!",
                keyBadges: ["POW!"],
                duration: 2.4
            ),
            HoboCutsceneBeat(
                index: 3,
                title: "CITY DUMP — KEEP OUT!",
                subtitle: "The officer points angrily at the green 'CITY DUMP / KEEP OUT!' sign and barks at Hobo to scram.",
                keyBadges: [],
                duration: 2.3
            ),
            HoboCutsceneBeat(
                index: 4,
                title: "WRONG SIDE OF THE TRASHCAN!",
                subtitle: "Nobody ruins Hobo's nap! Eyes bloodshot and fists clenched, Hobo rises to take it out on EVERYONE!",
                keyBadges: [],
                duration: 2.4
            ),
            HoboCutsceneBeat(
                index: 5,
                title: "PRESS [A] TO PUNCH",
                subtitle: "Press A four times (A-A-A-A) to throw three heavy punches and finish with a gut-launching Belly Strike!",
                keyBadges: ["A"],
                duration: 2.1
            ),
            HoboCutsceneBeat(
                index: 6,
                title: "PRESS [S] TO KICK AND STUFF",
                subtitle: "Press S three times (S-S-S) for a front kick, a skull-rattling Headbutt, and a launching Rear Kick!",
                keyBadges: ["S"],
                duration: 2.1
            ),
            HoboCutsceneBeat(
                index: 7,
                title: "FIGHT TO UNLOCK COMBOS LIKE THESE",
                subtitle: "Knock out enemies to unlock 6 disgusting A & S combos: Spit, Snot, Belch, Fart, Vomit, and Dung Blast!",
                keyBadges: ["A", "A", "S"],
                duration: 2.3
            ),
            HoboCutsceneBeat(
                index: 8,
                title: "PRESS [A] TO PICK UP AND THROW OBJECTS",
                subtitle: "Walk close to street trash cans or glass bottles and press A to lift them, then press A again to hurl!",
                keyBadges: ["A"],
                duration: 2.2
            ),
            HoboCutsceneBeat(
                index: 9,
                title: "ARROW KEYS TO MOVE · DOUBLE-TAP TO RUN",
                subtitle: "Double-tap Left or Right to Sprint! Press Run+A for a Belly Slam, Run+S for a Slide Kick, and Q for Quality.",
                keyBadges: ["LEFT", "RIGHT", "Q"],
                duration: 2.4
            ),
            HoboCutsceneBeat(
                index: 10,
                title: "PRESS [P] TO PAUSE & SEE COMBOS",
                subtitle: "Press P at any time during the brawl to pause the game and inspect your unlocked combo list!",
                keyBadges: ["P"],
                duration: 2.2
            )
        ]
    }

    // MARK: - Original 5-Beat Prison Cell Surrender Ending & Credits (Ending_1.png .. Ending_5.png)

    private static func buildEndingBeats() -> [HoboCutsceneBeat] {
        [
            HoboCutsceneBeat(
                index: 0,
                title: "ALL BRAWLED OUT... I SURRENDER",
                subtitle: "After trashing the City Dump Truck and flooring the last squad of cops, a sleepy Hobo calmly raises both hands.",
                keyBadges: [],
                duration: 2.6
            ),
            HoboCutsceneBeat(
                index: 1,
                title: "?! SPEECHLESS POLICE FORCE",
                subtitle: "Surrounding officers stare in total shock with giant '?!' over their heads as Hobo willingly lets them cuff him!",
                keyBadges: ["?!"],
                duration: 2.5
            ),
            HoboCutsceneBeat(
                index: 2,
                title: "HOME SWEET HOME",
                subtitle: "Locked inside a quiet gray prison cell marked 'HOME SWEET HOME' and 'MIKKO IS MY MONKEY!', Hobo finally gets peace.",
                keyBadges: ["ZZZ"],
                duration: 3.0
            ),
            HoboCutsceneBeat(
                index: 3,
                title: "HOBO — CREDITS",
                subtitle: "Created by SeethingSwarm · Armor Games (2008) · Music: Gporev, Electronika, Snazzypadgett & Jordan Reed · SFX: SoundSnap",
                keyBadges: ["ZZZ"],
                duration: 3.4
            ),
            HoboCutsceneBeat(
                index: 4,
                title: "CONGRATS! PASSWORD: SUPERHOBO",
                subtitle: "USE THIS PASSWORD TO START THE GAME WITH ALL COMBOS UNLOCKED: SUPERHOBO (Plus SUPERDOGS & SUPERPARK!)",
                keyBadges: ["SUPERHOBO"],
                duration: 3.6
            )
        ]
    }
}
