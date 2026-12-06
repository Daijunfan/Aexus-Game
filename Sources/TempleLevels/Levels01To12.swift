import Foundation
import TempleCore

// M7 EXCLUSIVE FILE: Sources/TempleLevels/Levels01To12.swift
// Authentic 1:1 & Canonical Forest Temple Chambers (Levels 01–12):
// - Standard Hexagon Chambers (.standard): L01 (FBWGL1), L02 (FBWGL2), L03 (FBWGL3), L04 (FBWGL4), L08, L09, L10, L11
// - Cut-Diamond Emerald Vaults (.greenDiamond): L05 (FBWGL5 Showcase), L06, L07, L12
// - Zero one-way thin platforms ('-'), zero floating hollow stone cages ('#.#'), 100% supported corbels & Rank-A 120Hz clear scripts.

public enum TempleLevels01To12 {
    public static let all: [TempleLevelSpec] = [
        level01(), level02(), level03(), level04(),
        level05(), level06(), level07(), level08(),
        level09(), level10(), level11(), level12()
    ]

    // MARK: - Level 01: The Forest Entrance (standard)

    private static func level01() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#...............#########..............#",
            "#......................................#",
            "#........../##.........................#",
            "#.....##################################",
            "####...................................#",
            "####...................................#",
            "####...................................#",
            "###################################....#",
            "#......................................#",
            "#......................................#",
            "#...............<>######().............#",
            "#......#################################",
            "#......................................#",
            "#......................................#",
            "#####..................................#",
            "##################()...................#",
            "#################################......#",
            "#......................................#",
            "#..................................#####",
            "#####..............................#####",
            "#[............................../#######",
            "#...................../###GGG###########",
            "##########FFF###WWW#####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 1,
            title: "The Forest Entrance",
            subtitle: "Elemental Pools, Lever, Relay & Crate",
            category: .standard,
            parTimeA: 52.0,
            parTimeB: 82.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(86.4, 64.0),
            waterSpawn: Vec2(86.4, 160.0),
            fireDoor: Vec2(1040.0, 672.0),
            waterDoor: Vec2(1168.0, 672.0),
            gems: [
                GemSpec(id: "l01_r1", kind: .fireRed, center: Vec2(368.0, 94.4)),
                GemSpec(id: "l01_b1", kind: .waterBlue, center: Vec2(560.0, 94.4)),
                GemSpec(id: "l01_r2", kind: .fireRed, center: Vec2(640.0, 478.4)),
                GemSpec(id: "l01_b2", kind: .waterBlue, center: Vec2(704.0, 478.4)),
                GemSpec(id: "l01_r3", kind: .fireRed, center: Vec2(608.0, 795.2)),
                GemSpec(id: "l01_r4", kind: .fireRed, center: Vec2(704.0, 795.2)),
                GemSpec(id: "l01_b3", kind: .waterBlue, center: Vec2(608.0, 699.2)),
                GemSpec(id: "l01_b4", kind: .waterBlue, center: Vec2(704.0, 699.2))
            ],
            levers: [
                LeverSpec(id: "l01_lev_yellow", basePosition: Vec2(416.0, 288.0), color: .yellow, targetPlatformIDs: ["l01_yellow_lift"], initiallyOn: true)
            ],
            buttons: [
                PushButtonSpec(id: "l01_btn_p1", basePosition: Vec2(384.0, 416.0), color: .purple, targetPlatformIDs: ["l01_purple_lift"]),
                PushButtonSpec(id: "l01_btn_p2", basePosition: Vec2(960.0, 544.0), color: .purple, targetPlatformIDs: ["l01_purple_lift"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l01_yellow_lift", color: .yellow, size: Vec2(128.0, 16.0), closedOrigin: Vec2(32.0, 336.0), openOrigin: Vec2(32.0, 400.0), speed: 130.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l01_purple_lift", color: .purple, size: Vec2(128.0, 16.0), closedOrigin: Vec2(1120.0, 528.0), openOrigin: Vec2(1120.0, 400.0), speed: 135.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l01_crate", initialBottomCenter: Vec2(480.0, 544.0))
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(9.5, 4.5), (21.0, 5.0), (29.0, 10.5), (6.5, 11.0), (21.0, 15.2), (31.0, 14.5), (20.0, 18.5), (29.0, 23.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(196.0, 212.0), text: "MOVE WATERGIRL WITH AWD"),
                LevelTutorialHint(position: Vec2(216.0, 106.0), text: "MOVE FIREBOY WITH ARROW KEYS"),
                LevelTutorialHint(position: Vec2(464.0, 150.0), text: "NEVER MIX FIRE AND WATER!"),
                LevelTutorialHint(position: Vec2(880.0, 172.0), text: "GREEN MUD HARMS THEM BOTH!"),
                LevelTutorialHint(position: Vec2(400.0, 356.0), text: "LEVERS REMAIN AS YOU LEAVE THEM"),
                LevelTutorialHint(position: Vec2(400.0, 480.0), text: "PUSHERS MUST BE HELD")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 109), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 61),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 130), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 114), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47),
                ReplaySegment(input: [], durationTicks: 1), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 444), ReplaySegment(input: [.fireLeft], durationTicks: 13), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 20),
                ReplaySegment(input: [.fireLeft], durationTicks: 46), ReplaySegment(input: [.fireRight], durationTicks: 32), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 21),
                ReplaySegment(input: [.fireRight], durationTicks: 52), ReplaySegment(input: [.waterLeft], durationTicks: 12), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 20),
                ReplaySegment(input: [.waterLeft], durationTicks: 46), ReplaySegment(input: [.waterRight], durationTicks: 32), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 21),
                ReplaySegment(input: [.waterRight], durationTicks: 52), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 58), ReplaySegment(input: [.waterRight], durationTicks: 5),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 14), ReplaySegment(input: [.waterRight], durationTicks: 390), ReplaySegment(input: [], durationTicks: 30),
                ReplaySegment(input: [.fireRight], durationTicks: 130), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 123), ReplaySegment(input: [.fireRight], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 14), ReplaySegment(input: [.fireRight], durationTicks: 89), ReplaySegment(input: [], durationTicks: 24),
                ReplaySegment(input: [.fireRight], durationTicks: 54), ReplaySegment(input: [], durationTicks: 30), ReplaySegment(input: [.waterLeft], durationTicks: 130),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 105), ReplaySegment(input: [.fireLeft], durationTicks: 237), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 260),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 12), ReplaySegment(input: [.fireLeft], durationTicks: 23),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 16), ReplaySegment(input: [.fireLeft], durationTicks: 12), ReplaySegment(input: [], durationTicks: 2),
                ReplaySegment(input: [.fireRight], durationTicks: 5), ReplaySegment(input: [], durationTicks: 46), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 21),
                ReplaySegment(input: [.fireLeft], durationTicks: 42), ReplaySegment(input: [.fireRight], durationTicks: 28), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 16),
                ReplaySegment(input: [.fireRight], durationTicks: 64), ReplaySegment(input: [.waterLeft], durationTicks: 33), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 16),
                ReplaySegment(input: [.waterLeft], durationTicks: 11), ReplaySegment(input: [], durationTicks: 3), ReplaySegment(input: [.waterRight], durationTicks: 5),
                ReplaySegment(input: [], durationTicks: 46), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 21), ReplaySegment(input: [.waterLeft], durationTicks: 42),
                ReplaySegment(input: [.waterRight], durationTicks: 28), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 16), ReplaySegment(input: [.waterRight], durationTicks: 64),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 84), ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 282),
                ReplaySegment(input: [.waterRight], durationTicks: 6), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 8), ReplaySegment(input: [.waterRight], durationTicks: 74),
                ReplaySegment(input: [], durationTicks: 19), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 02: Twin Gateways & Mud Spans (standard)

    private static func level02() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[..........]##[..........]##[........]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "###########WWW###FFF#######()..........#",
            "#............................####......#",
            "#......................................#",
            "#..................................#####",
            "#..................................#####",
            "#......#####GGGGG#####GGGGG#############",
            "#............###.......................#",
            "#####........]#[.......................#",
            "#####..................................#",
            "###########()..........................#",
            "##################FFF###WWW######......#",
            "#............###.....###...............#",
            "#....................]#[...........#####",
            "#.....................#............#####",
            "#............................./#########",
            "#............................/##########",
            "########FFF###WWW#######################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 2,
            title: "Twin Gateways & Mud Spans",
            subtitle: "Parallel Button Gates & Venom Ferries",
            category: .standard,
            parTimeA: 54.0,
            parTimeB: 84.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(86.4, 64.0),
            waterSpawn: Vec2(169.6, 64.0),
            fireDoor: Vec2(105.6, 576.0),
            waterDoor: Vec2(224.0, 576.0),
            gems: [
                GemSpec(id: "l02_r1", kind: .fireRed, center: Vec2(304.0, 94.4)),
                GemSpec(id: "l02_b1", kind: .waterBlue, center: Vec2(496.0, 94.4)),
                GemSpec(id: "l02_b2", kind: .waterBlue, center: Vec2(816.0, 286.4)),
                GemSpec(id: "l02_r2", kind: .fireRed, center: Vec2(624.0, 286.4)),
                GemSpec(id: "l02_r3", kind: .fireRed, center: Vec2(336.0, 443.2)),
                GemSpec(id: "l02_b3", kind: .waterBlue, center: Vec2(675.2, 443.2)),
                GemSpec(id: "l02_r4", kind: .fireRed, center: Vec2(592.0, 606.4)),
                GemSpec(id: "l02_b4", kind: .waterBlue, center: Vec2(400.0, 606.4))
            ],
            buttons: [
                PushButtonSpec(id: "l02_btn_p1", basePosition: Vec2(624.0, 64.0), color: .purple, targetPlatformIDs: ["l02_gate_purple"]),
                PushButtonSpec(id: "l02_btn_p2", basePosition: Vec2(832.0, 64.0), color: .purple, targetPlatformIDs: ["l02_gate_purple"]),
                PushButtonSpec(id: "l02_btn_w1", basePosition: Vec2(534.4, 256.0), color: .white, targetPlatformIDs: ["l02_gate_white"]),
                PushButtonSpec(id: "l02_btn_w2", basePosition: Vec2(310.4, 288.0), color: .white, targetPlatformIDs: ["l02_gate_white"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l02_gate_purple", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(708.0, 64.0), openOrigin: Vec2(708.0, 0.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l02_gate_white", color: .white, size: Vec2(24.0, 64.0), closedOrigin: Vec2(452.0, 256.0), openOrigin: Vec2(452.0, 192.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l02_ferry_1", color: .yellow, size: Vec2(96.0, 16.0), closedOrigin: Vec2(384.0, 416.0), openOrigin: Vec2(448.0, 416.0), speed: 88.0, rule: .oscillateAlways),
                MovingPlatformSpec(id: "l02_ferry_2", color: .orange, size: Vec2(96.0, 16.0), closedOrigin: Vec2(704.0, 416.0), openOrigin: Vec2(768.0, 416.0), speed: 88.0, rule: .oscillateAlways)
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(6.0, 4.5), (12.0, 4.5), (30.0, 10.5), (9.5, 11.0), (14.0, 15.5), (24.0, 15.5), (21.0, 21.5), (5.0, 21.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(590.0, 150.0), text: "HOLD EITHER BUTTON TO OPEN GATE"),
                LevelTutorialHint(position: Vec2(624.0, 504.0), text: "LEAP ACROSS MOVING STONE BRIDGES")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 31), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 103),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 58), ReplaySegment(input: [.fireRight], durationTicks: 14),
                ReplaySegment(input: [], durationTicks: 5), ReplaySegment(input: [.fireLeft], durationTicks: 14), ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.waterRight], durationTicks: 81), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 3), ReplaySegment(input: [.fireRight], durationTicks: 4),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 15), ReplaySegment(input: [.fireRight], durationTicks: 220), ReplaySegment(input: [.waterRight], durationTicks: 136),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 39), ReplaySegment(input: [.waterRight], durationTicks: 8),
                ReplaySegment(input: [], durationTicks: 1), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 12), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 6), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 108),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 56), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 56), ReplaySegment(input: [.waterLeft], durationTicks: 5), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 5), ReplaySegment(input: [], durationTicks: 8), ReplaySegment(input: [.waterLeft], durationTicks: 107),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 3), ReplaySegment(input: [.fireLeft], durationTicks: 4), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 15),
                ReplaySegment(input: [.fireLeft], durationTicks: 133), ReplaySegment(input: [.waterLeft], durationTicks: 26), ReplaySegment(input: [.fireLeft], durationTicks: 15),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 20), ReplaySegment(input: [.fireLeft], durationTicks: 46), ReplaySegment(input: [.fireRight], durationTicks: 26),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 21), ReplaySegment(input: [.fireRight], durationTicks: 55), ReplaySegment(input: [.waterLeft], durationTicks: 24),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 20), ReplaySegment(input: [.waterLeft], durationTicks: 46), ReplaySegment(input: [.waterRight], durationTicks: 25),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 21), ReplaySegment(input: [.waterRight], durationTicks: 56), ReplaySegment(input: [.fireRight], durationTicks: 49),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 37), ReplaySegment(input: [.fireRight], durationTicks: 47), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 37),
                ReplaySegment(input: [.fireRight], durationTicks: 56), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 37), ReplaySegment(input: [.fireRight], durationTicks: 47),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 37), ReplaySegment(input: [.fireRight], durationTicks: 56), ReplaySegment(input: [.waterRight], durationTicks: 48),
                ReplaySegment(input: [], durationTicks: 109), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 47),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 56), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.waterRight], durationTicks: 72), ReplaySegment(input: [.fireRight], durationTicks: 64), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 21),
                ReplaySegment(input: [.fireRight], durationTicks: 45), ReplaySegment(input: [.fireLeft], durationTicks: 38), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 21),
                ReplaySegment(input: [.fireLeft], durationTicks: 61), ReplaySegment(input: [.waterRight], durationTicks: 73), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 21),
                ReplaySegment(input: [.waterRight], durationTicks: 45), ReplaySegment(input: [.waterLeft], durationTicks: 38), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 21),
                ReplaySegment(input: [.waterLeft], durationTicks: 61), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 163), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 60), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 97),
                ReplaySegment(input: [.fireLeft], durationTicks: 5), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 9), ReplaySegment(input: [.fireLeft], durationTicks: 69),
                ReplaySegment(input: [], durationTicks: 17), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 03: Sanctum of Rising Gales (standard)

    private static func level03() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[................]##[................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.....##########WWW#####FFF########....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "####...................................#",
            "#[.....................................#",
            "#......................................#",
            "#..../######GGG##########..............#",
            "######.................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#............................######....#",
            "#.........###......................#####",
            "#.........]#[......................#####",
            "#..........#.......................#####",
            "#..........#.......................#####",
            "#..................................#####",
            "#..................................#####",
            "###############WWW###FFF################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 3,
            title: "Sanctum of Rising Gales",
            subtitle: "Updraft Shafts & Sealed Return",
            category: .standard,
            parTimeA: 48.0,
            parTimeB: 78.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(982.4, 288.0),
            waterSpawn: Vec2(1065.6, 288.0),
            fireDoor: Vec2(112.0, 64.0),
            waterDoor: Vec2(233.6, 64.0),
            gems: [
                GemSpec(id: "l03_r1", kind: .fireRed, center: Vec2(816.0, 702.4)),
                GemSpec(id: "l03_b1", kind: .waterBlue, center: Vec2(560.0, 702.4)),
                GemSpec(id: "l03_r2", kind: .fireRed, center: Vec2(336.0, 699.2)),
                GemSpec(id: "l03_b2", kind: .waterBlue, center: Vec2(272.0, 699.2)),
                GemSpec(id: "l03_r3", kind: .fireRed, center: Vec2(352.0, 475.2)),
                GemSpec(id: "l03_b3", kind: .waterBlue, center: Vec2(544.0, 475.2)),
                GemSpec(id: "l03_r4", kind: .fireRed, center: Vec2(720.0, 94.4)),
                GemSpec(id: "l03_b4", kind: .waterBlue, center: Vec2(528.0, 94.4))
            ],
            levers: [
                LeverSpec(id: "l03_lev_cyan", basePosition: Vec2(672.0, 448.0), color: .cyan, targetPlatformIDs: ["l03_gate_cyan"], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l03_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(356.0, 64.0), openOrigin: Vec2(356.0, 0.0), speed: 160.0, rule: .anyTriggerActive)
            ],
            windZones: [
                WindZoneSpec(id: "l03_east_gale", rect: Rect2D(x: 1120.0, y: 256.0, width: 128.0, height: 464.0), acceleration: Vec2(0.0, 1780.0), color: .yellow, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(26.5, 11.5), (30.0, 23.0), (13.0, 23.0), (9.0, 16.5), (15.0, 16.5), (27.0, 4.5), (5.0, 4.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(1020.0, 390.0), text: "RIDE THE GOLDEN UPDRAFT"),
                LevelTutorialHint(position: Vec2(656.0, 524.0), text: "PULL LEVER TO UNSEAL LOWER SANCTUM")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 74), ReplaySegment(input: [.fireRight], durationTicks: 32), ReplaySegment(input: [], durationTicks: 112),
                ReplaySegment(input: [.waterLeft], durationTicks: 43), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 109), ReplaySegment(input: [.fireLeft], durationTicks: 41),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 28), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 96),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 219), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [.fireRight], durationTicks: 3), ReplaySegment(input: [], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 71), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 221),
                ReplaySegment(input: [.fireRight], durationTicks: 1), ReplaySegment(input: [], durationTicks: 75), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 65),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 62), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 155), ReplaySegment(input: [.fireLeft], durationTicks: 7), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 71), ReplaySegment(input: [], durationTicks: 20), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 04: Elemental Causeways (standard)

    private static func level04() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#######FFF####FFF####FFF#######........#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#######WWW####WWW####WWW###########....#",
            "#......................................#",
            "#......................................#",
            "#..................................#####",
            "#.....................................]#",
            "#......................................#",
            "#......#########GGG######GGG############",
            "#......................................#",
            "#......................................#",
            "#.......###.....###....................#",
            "#.......]#[.....]#[....................#",
            "#####....#.......#.....................#",
            "#[.......#.......#.....................#",
            "#......................................#",
            "#......................................#",
            "#######################FFF##WWW#########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 4,
            title: "Elemental Causeways",
            subtitle: "Split Lakes & Venom Gauntlet",
            category: .standard,
            parTimeA: 50.0,
            parTimeB: 80.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(96.0, 704.0),
            waterSpawn: Vec2(96.0, 544.0),
            fireDoor: Vec2(1072.0, 64.0),
            waterDoor: Vec2(1174.4, 64.0),
            gems: [
                GemSpec(id: "l04_r1", kind: .fireRed, center: Vec2(272.0, 731.2)),
                GemSpec(id: "l04_r2", kind: .fireRed, center: Vec2(496.0, 731.2)),
                GemSpec(id: "l04_r3", kind: .fireRed, center: Vec2(720.0, 731.2)),
                GemSpec(id: "l04_b1", kind: .waterBlue, center: Vec2(272.0, 571.2)),
                GemSpec(id: "l04_b2", kind: .waterBlue, center: Vec2(496.0, 571.2)),
                GemSpec(id: "l04_b3", kind: .waterBlue, center: Vec2(720.0, 571.2)),
                GemSpec(id: "l04_r4", kind: .fireRed, center: Vec2(784.0, 94.4)),
                GemSpec(id: "l04_b4", kind: .waterBlue, center: Vec2(944.0, 94.4))
            ],
            levers: [
                LeverSpec(id: "l04_lev_yellow", basePosition: Vec2(352.0, 352.0), color: .yellow, targetPlatformIDs: ["l04_gate_yellow"], initiallyOn: true)
            ],
            buttons: [
                PushButtonSpec(id: "l04_btn_p1", basePosition: Vec2(448.0, 64.0), color: .purple, targetPlatformIDs: ["l04_gate_purple"]),
                PushButtonSpec(id: "l04_btn_p2", basePosition: Vec2(672.0, 64.0), color: .purple, targetPlatformIDs: ["l04_gate_purple"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l04_gate_yellow", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(292.0, 0.0), openOrigin: Vec2(292.0, 64.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l04_gate_purple", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(548.0, 64.0), openOrigin: Vec2(548.0, 0.0), speed: 160.0, rule: .anyTriggerActive)
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(11.5, 23.5), (26.0, 23.5), (11.5, 18.5), (26.0, 18.5), (21.5, 13.0), (13.5, 5.0), (26.5, 5.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(560.0, 780.0), text: "EACH GUARDIAN WALKS THEIR OWN ELEMENT")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 558), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 113), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 44), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 110),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 188), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 55),
                ReplaySegment(input: [], durationTicks: 22), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 87), ReplaySegment(input: [.waterRight], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 15), ReplaySegment(input: [.waterRight], durationTicks: 93), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight], durationTicks: 5), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 15), ReplaySegment(input: [.fireRight], durationTicks: 74),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 23), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 62),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 69), ReplaySegment(input: [.waterRight], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 5), ReplaySegment(input: [.waterRight], durationTicks: 44), ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 05: Vault of the Forest Emerald (greenDiamond)

    private static func level05() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[............###......###............]#",
            "#.............]#[......]#[.............#",
            "#..............#........#..............#",
            "#......................................#",
            "#......................................#",
            "#....###FFF##..##########..##WWW###....#",
            "#..............##......##..............#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#........#####FFF######WWW#####........#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....####GGG#####......#####GGG####....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.............../######\\...............#",
            "#########FFF################WWW#########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 5,
            title: "Vault of the Forest Emerald",
            subtitle: "Sunken Reliquary & Twin Gales",
            category: .greenDiamond,
            parTimeA: 46.0,
            parTimeB: 74.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(214.4, 672.0),
            waterSpawn: Vec2(1065.6, 672.0),
            fireDoor: Vec2(585.6, 672.0),
            waterDoor: Vec2(694.4, 672.0),
            gems: [
                GemSpec(id: "l05_emerald", kind: .greenEmerald, center: Vec2(640.0, 123.2)),
                GemSpec(id: "l05_r1", kind: .fireRed, center: Vec2(304.0, 702.4)),
                GemSpec(id: "l05_b1", kind: .waterBlue, center: Vec2(976.0, 702.4)),
                GemSpec(id: "l05_r2", kind: .fireRed, center: Vec2(368.0, 507.2)),
                GemSpec(id: "l05_b2", kind: .waterBlue, center: Vec2(912.0, 507.2)),
                GemSpec(id: "l05_r3", kind: .fireRed, center: Vec2(502.4, 315.2)),
                GemSpec(id: "l05_b3", kind: .waterBlue, center: Vec2(777.6, 315.2)),
                GemSpec(id: "l05_r4", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l05_b4", kind: .waterBlue, center: Vec2(944.0, 94.4))
            ],
            levers: [
                LeverSpec(id: "l05_lev_shrine", basePosition: Vec2(640.0, 96.0), color: .green, targetPlatformIDs: ["l05_gate_west", "l05_gate_east"], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l05_gate_west", color: .green, size: Vec2(24.0, 64.0), closedOrigin: Vec2(484.0, 672.0), openOrigin: Vec2(484.0, 608.0), speed: 165.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l05_gate_east", color: .green, size: Vec2(24.0, 64.0), closedOrigin: Vec2(772.0, 672.0), openOrigin: Vec2(772.0, 608.0), speed: 165.0, rule: .anyTriggerActive)
            ],
            windZones: [
                WindZoneSpec(id: "l05_gale_west", rect: Rect2D(x: 32.0, y: 64.0, width: 128.0, height: 656.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: ["l05_lev_shrine"]),
                WindZoneSpec(id: "l05_gale_east", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 656.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: ["l05_lev_shrine"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(11.5, 23.0), (27.5, 23.0), (19.5, 17.5), (12.0, 11.5), (27.0, 11.5), (14.0, 5.0), (25.0, 5.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(640.0, 198.0), text: "CLAIM THE FOREST EMERALD TO UNSEAL DOORS")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 180), ReplaySegment(input: [], durationTicks: 4), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 135),
                ReplaySegment(input: [], durationTicks: 53), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 40), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 117), ReplaySegment(input: [], durationTicks: 65), ReplaySegment(input: [.fireRight], durationTicks: 5),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 274), ReplaySegment(input: [.fireLeft], durationTicks: 4), ReplaySegment(input: [], durationTicks: 232),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 5), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 10), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 164), ReplaySegment(input: [.fireRight, .waterLeft, .waterJump], durationTicks: 5), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 32),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft], durationTicks: 5), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 122), ReplaySegment(input: [.fireRight], durationTicks: 12),
                ReplaySegment(input: [], durationTicks: 18), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 06: Emerald Gale Reliquary (greenDiamond)

    private static func level06() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "###################WWW###FFF#######....#",
            "#...............###....................#",
            "#...............]#[....................#",
            "#................#.....................#",
            "#................#.....................#",
            "#......................................#",
            "#......................................#",
            "#....##############################....#",
            "#...............###................#####",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#..............#.......................#",
            "#################################......#",
            "#......................................#",
            "#..................................#####",
            "#..................................#####",
            "#............................../########",
            "#............................/##########",
            "#########FFF####WWW#####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 6,
            title: "Emerald Gale Reliquary",
            subtitle: "Twin Emeralds of the Sealed Vault",
            category: .greenDiamond,
            parTimeA: 48.0,
            parTimeB: 78.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(86.4, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(112.0, 672.0),
            waterDoor: Vec2(233.6, 672.0),
            gems: [
                GemSpec(id: "l06_g1", kind: .greenEmerald, center: Vec2(672.0, 481.6)),
                GemSpec(id: "l06_g2", kind: .greenEmerald, center: Vec2(768.0, 481.6)),
                GemSpec(id: "l06_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l06_b1", kind: .waterBlue, center: Vec2(560.0, 94.4)),
                GemSpec(id: "l06_r2", kind: .fireRed, center: Vec2(912.0, 283.2)),
                GemSpec(id: "l06_b2", kind: .waterBlue, center: Vec2(336.0, 283.2)),
                GemSpec(id: "l06_r3", kind: .fireRed, center: Vec2(848.0, 702.4)),
                GemSpec(id: "l06_b3", kind: .waterBlue, center: Vec2(656.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l06_lev_cyan", basePosition: Vec2(928.0, 448.0), color: .cyan, targetPlatformIDs: [], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l06_btn_purple", basePosition: Vec2(528.0, 256.0), color: .purple, targetPlatformIDs: ["l06_gate_vault"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l06_gate_vault", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(548.0, 448.0), openOrigin: Vec2(548.0, 384.0), speed: 165.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l06_crate", initialBottomCenter: Vec2(768.0, 256.0))
            ],
            windZones: [
                WindZoneSpec(id: "l06_west_gale", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 240.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l06_east_gale", rect: Rect2D(x: 1120.0, y: 416.0, width: 128.0, height: 304.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: ["l06_lev_cyan"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.5), (23.0, 4.5), (27.0, 10.0), (11.0, 10.0), (11.0, 16.5), (29.0, 16.5), (30.0, 23.0), (12.0, 23.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(704.0, 524.0), text: "UNSEAL THE TWIN EMERALD RELIQUARY")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 123),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 229), ReplaySegment(input: [.fireRight], durationTicks: 43),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 373),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 30), ReplaySegment(input: [.waterRight], durationTicks: 9), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 23),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 11), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 26), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 194), ReplaySegment(input: [.waterLeft], durationTicks: 11), ReplaySegment(input: [], durationTicks: 62),
                ReplaySegment(input: [.fireRight], durationTicks: 10), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 96), ReplaySegment(input: [.waterRight], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 485), ReplaySegment(input: [.waterRight], durationTicks: 9), ReplaySegment(input: [], durationTicks: 77),
                ReplaySegment(input: [.fireLeft], durationTicks: 9), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 107), ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 56), ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 53),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 229), ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 6), ReplaySegment(input: [.fireLeft], durationTicks: 62), ReplaySegment(input: [], durationTicks: 19),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 07: Twin Spire Emerald Sanctum (greenDiamond)

    private static func level07() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[...........###........###...........]#",
            "#............]#[........]#[............#",
            "#.............#..........#.............#",
            "#.............#..........#.............#",
            "#......................................#",
            "#......................................#",
            "#....##############################....#",
            "#............###........###............#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....###FFF####....##....####WWW###....#",
            "#####..............##..............#####",
            "#................######................#",
            "#................######................#",
            "#............../########\\..............#",
            "#.....###GGG################GGG###.....#",
            "#......................................#",
            "####...............##...............####",
            "####...............##...............####",
            "######\\............##............/######",
            "##########FFF##############WWW##########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 7,
            title: "Twin Spire Emerald Sanctum",
            subtitle: "Conjoined Seals & Crown Emerald",
            category: .greenDiamond,
            parTimeA: 44.0,
            parTimeB: 72.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(544.0, 64.0),
            waterSpawn: Vec2(736.0, 64.0),
            fireDoor: Vec2(576.0, 640.0),
            waterDoor: Vec2(704.0, 640.0),
            gems: [
                GemSpec(id: "l07_emerald", kind: .greenEmerald, center: Vec2(534.4, 670.4)),
                GemSpec(id: "l07_r1", kind: .fireRed, center: Vec2(368.0, 94.4)),
                GemSpec(id: "l07_b1", kind: .waterBlue, center: Vec2(912.0, 94.4)),
                GemSpec(id: "l07_r2", kind: .fireRed, center: Vec2(432.0, 251.2)),
                GemSpec(id: "l07_b2", kind: .waterBlue, center: Vec2(848.0, 251.2)),
                GemSpec(id: "l07_r3", kind: .fireRed, center: Vec2(304.0, 414.4)),
                GemSpec(id: "l07_b3", kind: .waterBlue, center: Vec2(976.0, 414.4)),
                GemSpec(id: "l07_r4", kind: .fireRed, center: Vec2(320.0, 667.2)),
                GemSpec(id: "l07_b4", kind: .waterBlue, center: Vec2(960.0, 667.2))
            ],
            levers: [
                LeverSpec(id: "l07_lev_west", basePosition: Vec2(384.0, 640.0), color: .yellow, targetPlatformIDs: ["l07_gate_west", "l07_gate_east"], initiallyOn: false),
                LeverSpec(id: "l07_lev_east", basePosition: Vec2(896.0, 640.0), color: .yellow, targetPlatformIDs: ["l07_gate_west", "l07_gate_east"], initiallyOn: true)
            ],
            platforms: [
                MovingPlatformSpec(id: "l07_gate_west", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(452.0, 640.0), openOrigin: Vec2(452.0, 576.0), speed: 165.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l07_gate_east", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(804.0, 640.0), openOrigin: Vec2(804.0, 576.0), speed: 165.0, rule: .allTriggersActive)
            ],
            windZones: [
                WindZoneSpec(id: "l07_gale_west", rect: Rect2D(x: 32.0, y: 352.0, width: 128.0, height: 336.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l07_gale_east", rect: Rect2D(x: 1120.0, y: 352.0, width: 128.0, height: 336.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(14.0, 3.8), (25.0, 3.8), (14.0, 9.2), (25.0, 9.2), (10.0, 15.0), (29.0, 15.0), (9.5, 22.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(640.0, 748.0), text: "UNITE BOTH SEALS TO CLAIM THE CROWN EMERALD")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 203), ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 21), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 41),
                ReplaySegment(input: [], durationTicks: 4), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 32), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 58), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 95),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8), ReplaySegment(input: [], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 28), ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 17), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 221),
                ReplaySegment(input: [], durationTicks: 98), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 203), ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.waterRight], durationTicks: 36), ReplaySegment(input: [.waterLeft], durationTicks: 38), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 98), ReplaySegment(input: [.waterLeft], durationTicks: 1), ReplaySegment(input: [], durationTicks: 19),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 08: Counterweight Stronghold (standard)

    private static func level08() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[................]##[................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "##########.............................#",
            "##########.............................#",
            "##########.............................#",
            "########################FFF########....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......#######GGG##################....#",
            "#..........###.........................#",
            "#####......]#[.........................#",
            "#####..................................#",
            "######\\.........#......................#",
            "#################################......#",
            "#..........###.........................#",
            "#..................................#####",
            "#..................................#####",
            "#............................./#########",
            "#.........................../###########",
            "#########FFF####WWW#####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 8,
            title: "Counterweight Stronghold",
            subtitle: "Stone Ballast & Altar Step",
            category: .standard,
            parTimeA: 55.0,
            parTimeB: 85.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(86.4, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(105.6, 672.0),
            waterDoor: Vec2(224.0, 672.0),
            gems: [
                GemSpec(id: "l08_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l08_b1", kind: .waterBlue, center: Vec2(560.0, 94.4)),
                GemSpec(id: "l08_r2", kind: .fireRed, center: Vec2(880.0, 283.2)),
                GemSpec(id: "l08_b2", kind: .waterBlue, center: Vec2(288.0, 283.2)),
                GemSpec(id: "l08_r3", kind: .fireRed, center: Vec2(400.0, 443.2)),
                GemSpec(id: "l08_b3", kind: .waterBlue, center: Vec2(656.0, 443.2)),
                GemSpec(id: "l08_r4", kind: .fireRed, center: Vec2(816.0, 606.4)),
                GemSpec(id: "l08_b4", kind: .waterBlue, center: Vec2(960.0, 603.2))
            ],
            levers: [
                LeverSpec(id: "l08_lev_purple", basePosition: Vec2(768.0, 416.0), color: .purple, targetPlatformIDs: ["l08_lift_purple"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l08_btn_orange", basePosition: Vec2(560.0, 256.0), color: .orange, targetPlatformIDs: ["l08_gate_orange"]),
                PushButtonSpec(id: "l08_btn_top", basePosition: Vec2(1024.0, 576.0), color: .purple, targetPlatformIDs: ["l08_lift_purple"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l08_gate_orange", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(388.0, 256.0), openOrigin: Vec2(388.0, 192.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l08_lift_purple", color: .purple, size: Vec2(128.0, 16.0), closedOrigin: Vec2(1120.0, 560.0), openOrigin: Vec2(1120.0, 400.0), speed: 135.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l08_crate_1", initialBottomCenter: Vec2(784.0, 256.0)),
                PushBoxSpec(id: "l08_crate_2", initialBottomCenter: Vec2(544.0, 576.0))
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.5), (23.0, 4.5), (29.0, 10.0), (16.0, 10.0), (11.0, 14.5), (27.0, 14.5), (20.0, 21.0), (5.0, 23.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(640.0, 318.0), text: "LEAVE STONE BLOCK ON BUTTON TO HOLD GATE")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 123),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 228), ReplaySegment(input: [.fireRight], durationTicks: 44),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 353),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 29), ReplaySegment(input: [.waterRight], durationTicks: 9), ReplaySegment(input: [.fireLeft], durationTicks: 22),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 37), ReplaySegment(input: [.fireLeft], durationTicks: 140), ReplaySegment(input: [.waterLeft], durationTicks: 28),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterLeft], durationTicks: 140), ReplaySegment(input: [.fireLeft], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 20), ReplaySegment(input: [.fireLeft], durationTicks: 46), ReplaySegment(input: [.fireRight], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 21), ReplaySegment(input: [.fireRight], durationTicks: 56), ReplaySegment(input: [.waterLeft], durationTicks: 37),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 20), ReplaySegment(input: [.waterLeft], durationTicks: 46), ReplaySegment(input: [.waterRight], durationTicks: 21),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 21), ReplaySegment(input: [.waterRight], durationTicks: 56), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 79),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 1), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 36), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 176), ReplaySegment(input: [.waterRight], durationTicks: 179), ReplaySegment(input: [], durationTicks: 24),
                ReplaySegment(input: [.fireLeft], durationTicks: 39), ReplaySegment(input: [.fireRight], durationTicks: 141), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 28),
                ReplaySegment(input: [.waterLeft], durationTicks: 65), ReplaySegment(input: [], durationTicks: 5), ReplaySegment(input: [.waterRight], durationTicks: 14),
                ReplaySegment(input: [], durationTicks: 140), ReplaySegment(input: [.fireRight], durationTicks: 52), ReplaySegment(input: [], durationTicks: 30),
                ReplaySegment(input: [.waterLeft], durationTicks: 70), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterLeft], durationTicks: 52),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 76), ReplaySegment(input: [.fireLeft], durationTicks: 233), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 163),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 12), ReplaySegment(input: [.fireLeft], durationTicks: 22),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 16), ReplaySegment(input: [.fireLeft], durationTicks: 13), ReplaySegment(input: [], durationTicks: 2),
                ReplaySegment(input: [.fireRight], durationTicks: 5), ReplaySegment(input: [], durationTicks: 45), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 21),
                ReplaySegment(input: [.fireLeft], durationTicks: 42), ReplaySegment(input: [.waterLeft], durationTicks: 32), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 16),
                ReplaySegment(input: [.waterLeft], durationTicks: 12), ReplaySegment(input: [], durationTicks: 3), ReplaySegment(input: [.waterRight], durationTicks: 5),
                ReplaySegment(input: [], durationTicks: 45), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 21), ReplaySegment(input: [.waterLeft], durationTicks: 42),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 23), ReplaySegment(input: [.fireLeft], durationTicks: 7), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 70), ReplaySegment(input: [], durationTicks: 18), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 09: Divided Cloister Relay (standard)

    private static func level09() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....####FFF################WWW####....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#..................##..................#",
            "#..................##..................#",
            "#....####GGG#########..................#",
            "#.................]##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................#########GGG####....#",
            "#..................##...###............#",
            "#..................##...]#[............#",
            "#..................##....#.............#",
            "#..................##..................#",
            "#..................##..................#",
            "#######FFF##################WWW#########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 9,
            title: "Divided Cloister Relay",
            subtitle: "Cross-Sanctum Levers & Gales",
            category: .standard,
            parTimeA: 46.0,
            parTimeB: 76.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(726.4, 64.0),
            fireDoor: Vec2(576.0, 640.0),
            waterDoor: Vec2(704.0, 640.0),
            gems: [
                GemSpec(id: "l09_r1", kind: .fireRed, center: Vec2(272.0, 94.4)),
                GemSpec(id: "l09_b1", kind: .waterBlue, center: Vec2(944.0, 94.4)),
                GemSpec(id: "l09_b2", kind: .waterBlue, center: Vec2(848.0, 283.2)),
                GemSpec(id: "l09_r2", kind: .fireRed, center: Vec2(432.0, 475.2)),
                GemSpec(id: "l09_r3", kind: .fireRed, center: Vec2(336.0, 670.4)),
                GemSpec(id: "l09_b3", kind: .waterBlue, center: Vec2(944.0, 670.4)),
                GemSpec(id: "l09_r4", kind: .fireRed, center: Vec2(480.0, 667.2)),
                GemSpec(id: "l09_b4", kind: .waterBlue, center: Vec2(800.0, 667.2))
            ],
            levers: [
                LeverSpec(id: "l09_lev_cyan", basePosition: Vec2(512.0, 64.0), color: .cyan, targetPlatformIDs: ["l09_gate_cyan"], initiallyOn: false),
                LeverSpec(id: "l09_lev_orange", basePosition: Vec2(800.0, 256.0), color: .orange, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l09_lev_purple", basePosition: Vec2(496.0, 448.0), color: .purple, targetPlatformIDs: [], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l09_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(804.0, 64.0), openOrigin: Vec2(804.0, 0.0), speed: 165.0, rule: .anyTriggerActive)
            ],
            windZones: [
                WindZoneSpec(id: "l09_east_low_gale", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 240.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l09_west_mid_gale", rect: Rect2D(x: 32.0, y: 64.0, width: 128.0, height: 432.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: ["l09_lev_orange"]),
                WindZoneSpec(id: "l09_west_top_gale", rect: Rect2D(x: 32.0, y: 416.0, width: 128.0, height: 272.0), acceleration: Vec2(0.0, 1780.0), color: .purple, controlledByTriggerIDs: ["l09_lev_purple"]),
                WindZoneSpec(id: "l09_east_top_gale", rect: Rect2D(x: 1120.0, y: 256.0, width: 128.0, height: 432.0), acceleration: Vec2(0.0, 1780.0), color: .purple, controlledByTriggerIDs: ["l09_lev_purple"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(12.0, 4.5), (31.0, 4.5), (26.0, 10.5), (12.0, 16.5), (14.0, 22.5), (25.0, 22.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(640.0, 520.0), text: "UNLOCK EACH OTHER ACROSS THE DIVIDE")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight], durationTicks: 203), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 222), ReplaySegment(input: [.waterRight], durationTicks: 27),
                ReplaySegment(input: [], durationTicks: 73), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 15), ReplaySegment(input: [.waterLeft], durationTicks: 102),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterLeft], durationTicks: 105), ReplaySegment(input: [.waterRight], durationTicks: 77),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 108), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 15), ReplaySegment(input: [.fireRight], durationTicks: 82), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 37),
                ReplaySegment(input: [.fireRight], durationTicks: 79), ReplaySegment(input: [.fireLeft], durationTicks: 50), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 37),
                ReplaySegment(input: [.fireLeft], durationTicks: 93), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 4), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [.waterLeft], durationTicks: 60), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 184), ReplaySegment(input: [.fireRight], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 9), ReplaySegment(input: [.fireRight], durationTicks: 103), ReplaySegment(input: [], durationTicks: 21),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 10: Tempest Drawbridge (standard)

    private static func level10() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "##############WWW#####FFF########......#",
            "#......................................#",
            "#..................................#####",
            "#..................................#####",
            "#............................../########",
            "#..........<>####()........../##########",
            "#....#################GGG###############",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#######################WWW#######......#",
            "#......................................#",
            "#..................................#####",
            "#..................................#####",
            "#.............................../#######",
            "#............................./#########",
            "##############GGGG########FFF###########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 10,
            title: "Tempest Drawbridge",
            subtitle: "Venom Moat & Gale Ramparts",
            category: .standard,
            parTimeA: 50.0,
            parTimeB: 80.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(96.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(112.0, 640.0),
            waterDoor: Vec2(233.6, 640.0),
            gems: [
                GemSpec(id: "l10_r1", kind: .fireRed, center: Vec2(880.0, 94.4)),
                GemSpec(id: "l10_b1", kind: .waterBlue, center: Vec2(640.0, 91.2)),
                GemSpec(id: "l10_b2", kind: .waterBlue, center: Vec2(784.0, 286.4)),
                GemSpec(id: "l10_r2", kind: .fireRed, center: Vec2(368.0, 283.2)),
                GemSpec(id: "l10_r3", kind: .fireRed, center: Vec2(464.0, 507.2)),
                GemSpec(id: "l10_b3", kind: .waterBlue, center: Vec2(512.0, 507.2)),
                GemSpec(id: "l10_r4", kind: .fireRed, center: Vec2(752.0, 670.4)),
                GemSpec(id: "l10_b4", kind: .waterBlue, center: Vec2(496.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l10_lev_cyan", basePosition: Vec2(496.0, 256.0), color: .cyan, targetPlatformIDs: [], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l10_btn_y1", basePosition: Vec2(352.0, 64.0), color: .yellow, targetPlatformIDs: ["l10_bridge_yellow"]),
                PushButtonSpec(id: "l10_btn_y2", basePosition: Vec2(752.0, 64.0), color: .yellow, targetPlatformIDs: ["l10_bridge_yellow"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l10_bridge_yellow", color: .yellow, size: Vec2(128.0, 16.0), closedOrigin: Vec2(576.0, 64.0), openOrigin: Vec2(448.0, 64.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            windZones: [
                WindZoneSpec(id: "l10_west_gale", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 240.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: ["l10_lev_cyan"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(8.0, 4.5), (21.0, 4.5), (29.0, 10.5), (12.0, 10.5), (19.0, 16.5), (27.0, 22.5), (10.0, 22.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(480.0, 152.0), text: "EXTEND DRAWBRIDGE OVER BOILING VENOM")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 127), ReplaySegment(input: [.fireRight], durationTicks: 10), ReplaySegment(input: [], durationTicks: 4),
                ReplaySegment(input: [.fireLeft], durationTicks: 15), ReplaySegment(input: [], durationTicks: 71), ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 16),
                ReplaySegment(input: [.waterRight], durationTicks: 155), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 2), ReplaySegment(input: [.fireRight], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 14), ReplaySegment(input: [.fireRight], durationTicks: 21), ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 16),
                ReplaySegment(input: [.fireRight], durationTicks: 135), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 31), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 118), ReplaySegment(input: [.fireRight], durationTicks: 10), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [], durationTicks: 1), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 125), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 182), ReplaySegment(input: [.waterLeft], durationTicks: 120), ReplaySegment(input: [.fireRight], durationTicks: 36),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 55), ReplaySegment(input: [.fireLeft], durationTicks: 73), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 89),
                ReplaySegment(input: [.waterRight], durationTicks: 17), ReplaySegment(input: [], durationTicks: 56), ReplaySegment(input: [.fireRight], durationTicks: 99),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 225), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 9), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 28),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 9), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 176), ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 21), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 44), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 21), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 138),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 94), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 139), ReplaySegment(input: [.fireLeft], durationTicks: 6), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 7),
                ReplaySegment(input: [.fireLeft], durationTicks: 70), ReplaySegment(input: [], durationTicks: 20), ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 11: Socketed Gale Stronghold (standard)

    private static func level11() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#########..............................#",
            "#########..............................#",
            "#########..............................#",
            "####################FFF###WWW######....#",
            "#.........................###..........#",
            "#.........................]#[..........#",
            "#..........................#...........#",
            "#......................................#",
            "#...................#..................#",
            "#......############################....#",
            "#.........................###......#####",
            "#......................................#",
            "#####..................................#",
            "##########()...........................#",
            "######################GGG########......#",
            "#......................................#",
            "#..................................#####",
            "#..................................#####",
            "#............................../########",
            "#............................/##########",
            "#########FFF####WWW#####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 11,
            title: "Socketed Gale Stronghold",
            subtitle: "Socketed Ballast & High Altar",
            category: .standard,
            parTimeA: 54.0,
            parTimeB: 84.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(86.4, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(99.2, 704.0),
            waterDoor: Vec2(208.0, 704.0),
            gems: [
                GemSpec(id: "l11_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l11_b1", kind: .waterBlue, center: Vec2(560.0, 94.4)),
                GemSpec(id: "l11_r2", kind: .fireRed, center: Vec2(880.0, 283.2)),
                GemSpec(id: "l11_b2", kind: .waterBlue, center: Vec2(592.0, 283.2)),
                GemSpec(id: "l11_r3", kind: .fireRed, center: Vec2(768.0, 443.2)),
                GemSpec(id: "l11_b3", kind: .waterBlue, center: Vec2(992.0, 443.2)),
                GemSpec(id: "l11_b4", kind: .waterBlue, center: Vec2(880.0, 638.4)),
                GemSpec(id: "l11_r4", kind: .fireRed, center: Vec2(688.0, 638.4))
            ],
            levers: [
                LeverSpec(id: "l11_lev_yellow", basePosition: Vec2(480.0, 256.0), color: .yellow, targetPlatformIDs: ["l11_lift_yellow"], initiallyOn: true)
            ],
            buttons: [
                PushButtonSpec(id: "l11_btn_purple", basePosition: Vec2(624.0, 416.0), color: .purple, targetPlatformIDs: ["l11_gate_purple"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l11_lift_yellow", color: .yellow, size: Vec2(128.0, 16.0), closedOrigin: Vec2(32.0, 336.0), openOrigin: Vec2(32.0, 400.0), speed: 130.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l11_gate_purple", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(868.0, 416.0), openOrigin: Vec2(868.0, 352.0), speed: 165.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l11_crate_1", initialBottomCenter: Vec2(416.0, 416.0)),
                PushBoxSpec(id: "l11_crate_2", initialBottomCenter: Vec2(480.0, 608.0))
            ],
            windZones: [
                WindZoneSpec(id: "l11_east_gale", rect: Rect2D(x: 1120.0, y: 384.0, width: 128.0, height: 272.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.5), (24.0, 4.5), (28.0, 10.0), (13.0, 10.0), (15.0, 15.5), (31.0, 15.5), (17.0, 22.5), (4.5, 23.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(540.0, 480.0), text: "SOCKET THE BLOCK TO UNLOCK THE GALE")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 123),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 229), ReplaySegment(input: [.fireRight], durationTicks: 43),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47), ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 34), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 18), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 141),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 266), ReplaySegment(input: [.fireLeft], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 20), ReplaySegment(input: [.fireLeft], durationTicks: 46), ReplaySegment(input: [.fireRight], durationTicks: 32),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 21), ReplaySegment(input: [.fireRight], durationTicks: 52), ReplaySegment(input: [.waterLeft], durationTicks: 12),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 20), ReplaySegment(input: [.waterLeft], durationTicks: 46), ReplaySegment(input: [.waterRight], durationTicks: 32),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 21), ReplaySegment(input: [.waterRight], durationTicks: 52), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 248),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 31), ReplaySegment(input: [.waterLeft], durationTicks: 9), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 22),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 11), ReplaySegment(input: [.fireRight, .fireJump, .waterRight, .waterJump], durationTicks: 26), ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 11),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 261), ReplaySegment(input: [.waterRight], durationTicks: 11), ReplaySegment(input: [], durationTicks: 62),
                ReplaySegment(input: [.fireLeft], durationTicks: 11), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 105), ReplaySegment(input: [.waterLeft], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 30), ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 71),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 62), ReplaySegment(input: [.waterLeft], durationTicks: 18),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 157), ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 37), ReplaySegment(input: [.waterRight], durationTicks: 12),
                ReplaySegment(input: [.fireLeft], durationTicks: 22), ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 16), ReplaySegment(input: [.fireLeft], durationTicks: 13),
                ReplaySegment(input: [], durationTicks: 2), ReplaySegment(input: [.fireRight], durationTicks: 5), ReplaySegment(input: [], durationTicks: 45),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 22), ReplaySegment(input: [.fireLeft], durationTicks: 41), ReplaySegment(input: [.waterLeft], durationTicks: 32),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 16), ReplaySegment(input: [.waterLeft], durationTicks: 12), ReplaySegment(input: [], durationTicks: 3),
                ReplaySegment(input: [.waterRight], durationTicks: 5), ReplaySegment(input: [], durationTicks: 45), ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 22),
                ReplaySegment(input: [.waterLeft], durationTicks: 41), ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 15), ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 7), ReplaySegment(input: [.fireLeft], durationTicks: 63), ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }

    // MARK: - Level 12: Pendulum Emerald Citadel (greenDiamond)

    private static func level12() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#................######................#",
            "#................######................#",
            "#................######................#",
            "#................######................#",
            "#................######................#",
            "#................######................#",
            "#................######................#",
            "#....###GGG###...######...###GGG###....#",
            "#.............############.............#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#....###FFF####....##....####WWW###....#",
            "#####..............##..............#####",
            "#................######................#",
            "#................######................#",
            "#............../########\\..............#",
            "########GGGG################GGGG########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 12,
            title: "Pendulum Emerald Citadel",
            subtitle: "Twin Ferries & Crown Emerald",
            category: .greenDiamond,
            parTimeA: 44.0,
            parTimeB: 72.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(1168.0, 64.0),
            fireDoor: Vec2(592.0, 672.0),
            waterDoor: Vec2(688.0, 672.0),
            gems: [
                GemSpec(id: "l12_emerald_w", kind: .greenEmerald, center: Vec2(406.4, 478.4)),
                GemSpec(id: "l12_emerald_e", kind: .greenEmerald, center: Vec2(873.6, 478.4)),
                GemSpec(id: "l12_r1", kind: .fireRed, center: Vec2(192.0, 91.2)),
                GemSpec(id: "l12_b1", kind: .waterBlue, center: Vec2(1088.0, 91.2)),
                GemSpec(id: "l12_r2", kind: .fireRed, center: Vec2(304.0, 254.4)),
                GemSpec(id: "l12_b2", kind: .waterBlue, center: Vec2(976.0, 254.4)),
                GemSpec(id: "l12_r3", kind: .fireRed, center: Vec2(224.0, 475.2)),
                GemSpec(id: "l12_b3", kind: .waterBlue, center: Vec2(1056.0, 475.2))
            ],
            platforms: [
                MovingPlatformSpec(id: "l12_ferry_west", color: .yellow, size: Vec2(96.0, 16.0), closedOrigin: Vec2(256.0, 64.0), openOrigin: Vec2(288.0, 64.0), speed: 80.0, rule: .oscillateAlways),
                MovingPlatformSpec(id: "l12_ferry_east", color: .yellow, size: Vec2(96.0, 16.0), closedOrigin: Vec2(928.0, 64.0), openOrigin: Vec2(896.0, 64.0), speed: 80.0, rule: .oscillateAlways)
            ],
            windZones: [
                WindZoneSpec(id: "l12_outer_west", rect: Rect2D(x: 32.0, y: 192.0, width: 128.0, height: 304.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l12_outer_east", rect: Rect2D(x: 1120.0, y: 192.0, width: 128.0, height: 304.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l12_inner_west", rect: Rect2D(x: 448.0, y: 416.0, width: 96.0, height: 304.0), acceleration: Vec2(0.0, 1780.0), color: .purple, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l12_inner_east", rect: Rect2D(x: 736.0, y: 416.0, width: 96.0, height: 304.0), acceleration: Vec2(0.0, 1780.0), color: .purple, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(6.0, 4.0), (33.0, 4.0), (11.0, 9.5), (28.0, 9.5), (10.0, 16.5), (29.0, 16.5), (11.0, 23.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(640.0, 748.0), text: "CLAIM BOTH EMERALDS ON YOUR ASCENT")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 67), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 107),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8), ReplaySegment(input: [], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 28), ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 19), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 93),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 16), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 110), ReplaySegment(input: [], durationTicks: 86),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 101), ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 37), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 92),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 27), ReplaySegment(input: [], durationTicks: 79), ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 39),
                ReplaySegment(input: [], durationTicks: 4), ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 38), ReplaySegment(input: [], durationTicks: 25),
                ReplaySegment(input: [], durationTicks: 90)
            ]
        )
    }
}
