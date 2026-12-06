import Foundation
import TempleCore

// M9 EXCLUSIVE FILE: Sources/TempleLevels/Levels23To32AndVerifier.swift
// Authentic 4-Tier Monolithic Forest Temple Upper Chambers (Levels 23–32, culminating in Level 32 Apex Finale),
// Canonical 32-Node Branching Forest Temple Map DAG (`TempleLevelRegistry.mapNodes`),
// and Strict Topological, Mechanism & Physics-Height Reachability Verifier (`TempleLevelVerifier`).

public enum TempleLevels23To32 {
    public static let all: [TempleLevelSpec] = [
        level23(), level24(), level25(), level26(), level27(),
        level28(), level29(), level30(), level31(), level32()
    ]

    // MARK: - Level 23: Crosswind Bastion (standard)

    private static func level23() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[..................................]##",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#...............<>####()...............#",
            "###################################....#",
            "###################################....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.....######FFF####WWW#############....#",
            "#.....##################################",
            "####.......#...........................#",
            "####.......#...........................#",
            "#######................................#",
            "#######()..............................#",
            "#######################GGG#########....#",
            "###################################....#",
            "#...........................#..........#",
            "#...........................#..........#",
            "#......................................#",
            "#......................................#",
            "########FFF####WWW######################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 23,
            title: "Crosswind Bastion",
            subtitle: "Crate Seal, East Gale & Parallel Sanctuary Lift",
            category: .standard,
            parTimeA: 58.0,
            parTimeB: 90.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(176.0, 640.0),
            waterDoor: Vec2(272.0, 640.0),
            gems: [
                GemSpec(id: "l23_r1", kind: .fireRed, center: Vec2(304.0, 94.4)),
                GemSpec(id: "l23_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l23_r2", kind: .fireRed, center: Vec2(912.0, 286.4)),
                GemSpec(id: "l23_b2", kind: .waterBlue, center: Vec2(560.0, 286.4)),
                GemSpec(id: "l23_r3", kind: .fireRed, center: Vec2(432.0, 478.4)),
                GemSpec(id: "l23_b3", kind: .waterBlue, center: Vec2(656.0, 478.4)),
                GemSpec(id: "l23_r4", kind: .fireRed, center: Vec2(624.0, 702.4)),
                GemSpec(id: "l23_b4", kind: .waterBlue, center: Vec2(688.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l23_lev_gale", basePosition: Vec2(1072.0, 64.0), color: .cyan, targetPlatformIDs: [], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l23_btn_low", basePosition: Vec2(784.0, 64.0), color: .orange, targetPlatformIDs: ["l23_gate_low"]),
                PushButtonSpec(id: "l23_btn_mid1", basePosition: Vec2(496.0, 256.0), color: .yellow, targetPlatformIDs: ["l23_gate_mid"]),
                PushButtonSpec(id: "l23_btn_mid2", basePosition: Vec2(304.0, 256.0), color: .yellow, targetPlatformIDs: ["l23_gate_mid"]),
                PushButtonSpec(id: "l23_btn_lift1", basePosition: Vec2(976.0, 448.0), color: .purple, targetPlatformIDs: ["l23_east_lift"]),
                PushButtonSpec(id: "l23_btn_lift2", basePosition: Vec2(976.0, 640.0), color: .purple, targetPlatformIDs: ["l23_east_lift"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l23_gate_low", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(900.0, 64.0), openOrigin: Vec2(900.0, 128.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l23_gate_mid", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(356.0, 256.0), openOrigin: Vec2(356.0, 320.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l23_east_lift", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(1120.0, 608.0), openOrigin: Vec2(1120.0, 416.0), speed: 145.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l23_crate_1", initialBottomCenter: Vec2(656.0, 64.0))
            ],
            windZones: [
                WindZoneSpec(id: "l23_east_gale", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: ["l23_lev_gale"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (26.0, 4.0), (19.0, 10.0), (15.0, 16.0), (12.0, 22.5), (27.0, 22.5)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 16),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 131),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 16),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 14),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.fireRight], durationTicks: 163),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 31),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 47),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 34),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 88),
                ReplaySegment(input: [.waterRight], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 22),
                ReplaySegment(input: [.waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 14),
                ReplaySegment(input: [.waterRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 95),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 35),
                ReplaySegment(input: [], durationTicks: 3),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 65),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 99),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 17),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 162),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireLeft], durationTicks: 78),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 29),
                ReplaySegment(input: [.waterLeft], durationTicks: 89),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [.fireLeft], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireLeft], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireLeft], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 24),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireRight], durationTicks: 47),
                ReplaySegment(input: [.waterLeft], durationTicks: 34),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterLeft], durationTicks: 20),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 19),
                ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterLeft], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterRight], durationTicks: 24),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterRight], durationTicks: 47),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 71),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 101),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 148),
                ReplaySegment(input: [.waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.waterRight], durationTicks: 16),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 135),
                ReplaySegment(input: [.fireRight], durationTicks: 151),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 24),
                ReplaySegment(input: [.waterLeft], durationTicks: 45),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [.fireLeft], durationTicks: 173),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 135),
                ReplaySegment(input: [.waterRight], durationTicks: 159),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.waterLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 25),
                ReplaySegment(input: [.fireLeft], durationTicks: 173),
                ReplaySegment(input: [], durationTicks: 15),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 241),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 18),
                ReplaySegment(input: [.waterLeft], durationTicks: 3),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 240),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 24: Twin Counterweights (standard)

    private static func level24() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[..................................]##",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "################WWW#####FFF########....#",
            "###################################....#",
            "#.............................#........#",
            "#.............................#........#",
            "#......................................#",
            "#......................................#",
            "#....#########.....#####################",
            "#....#########GGGGG#####################",
            "#............#######...................#",
            "#..............#.......................#",
            "#......................................#",
            "#......................................#",
            "##################################.....#",
            "##################################.....#",
            "#..........................#........####",
            "#..........................#........####",
            "#................................#######",
            "#..............................<>#######",
            "########FFF####WWW######################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 24,
            title: "Twin Counterweights",
            subtitle: "Ballast Crate, Sunken Moat Bridge & Upper Sanctum",
            category: .standard,
            parTimeA: 58.0,
            parTimeB: 92.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(176.0, 640.0),
            waterDoor: Vec2(272.0, 640.0),
            gems: [
                GemSpec(id: "l24_r1", kind: .fireRed, center: Vec2(304.0, 94.4)),
                GemSpec(id: "l24_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l24_r2", kind: .fireRed, center: Vec2(912.0, 286.4)),
                GemSpec(id: "l24_b2", kind: .waterBlue, center: Vec2(336.0, 286.4)),
                GemSpec(id: "l24_r3", kind: .fireRed, center: Vec2(752.0, 478.4)),
                GemSpec(id: "l24_b3", kind: .waterBlue, center: Vec2(784.0, 478.4)),
                GemSpec(id: "l24_r4", kind: .fireRed, center: Vec2(816.0, 670.4)),
                GemSpec(id: "l24_b4", kind: .waterBlue, center: Vec2(560.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l24_lev_low", basePosition: Vec2(720.0, 64.0), color: .yellow, targetPlatformIDs: ["l24_gate_low"], initiallyOn: false),
                LeverSpec(id: "l24_lev_high", basePosition: Vec2(848.0, 448.0), color: .cyan, targetPlatformIDs: ["l24_gate_high"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l24_btn_mid", basePosition: Vec2(656.0, 256.0), color: .purple, targetPlatformIDs: ["l24_gate_mid"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l24_gate_low", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(868.0, 64.0), openOrigin: Vec2(868.0, 128.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l24_gate_mid", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(484.0, 256.0), openOrigin: Vec2(484.0, 320.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l24_moat_ferry", color: .orange, size: Vec2(112.0, 20.0), closedOrigin: Vec2(448.0, 428.0), openOrigin: Vec2(496.0, 428.0), speed: 72.0, rule: .oscillateAlways),
                MovingPlatformSpec(id: "l24_gate_high", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(964.0, 448.0), openOrigin: Vec2(964.0, 512.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l24_crate_mid", initialBottomCenter: Vec2(816.0, 256.0))
            ],
            windZones: [
                WindZoneSpec(id: "l24_west_gale", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .white, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l24_east_gale", rect: Rect2D(x: 1120.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (24.0, 4.0), (18.0, 10.0), (11.0, 16.0), (28.0, 16.0), (14.0, 22.5)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 134),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 191),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 29),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireRight], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireLeft], durationTicks: 47),
                ReplaySegment(input: [.waterRight], durationTicks: 45),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterRight], durationTicks: 20),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 24),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterLeft], durationTicks: 47),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 97),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireLeft], durationTicks: 147),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 84),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 81),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 130),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.waterLeft], durationTicks: 46),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 66),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 14),
                ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 14),
                ReplaySegment(input: [.waterRight], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 80),
                ReplaySegment(input: [.waterRight], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 82),
                ReplaySegment(input: [.fireRight], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 3),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 82),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight], durationTicks: 37),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 51),
                ReplaySegment(input: [.fireRight], durationTicks: 219),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 141),
                ReplaySegment(input: [.waterRight], durationTicks: 25),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.waterRight], durationTicks: 26),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 41),
                ReplaySegment(input: [.waterRight], durationTicks: 214),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 77),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 18),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 3),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 87),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 87),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 117),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 169),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 18),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft], durationTicks: 43),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 25: Reliquary of the Canopy (greenDiamond)

    private static func level25() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#####..............##..............#####",
            "#####..............##..............#####",
            "#####..............##..............#####",
            "#####..............##..............#####",
            "#####..............##..............#####",
            "#####..............##..............#####",
            "#####....######################....#####",
            "#####....######################....#####",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#....#####FFF##############WWW#####....#",
            "#....##############################....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#######GGG#####..........#####GGG#######",
            "###############..........###############",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#................<>##()................#",
            "########FFF##################WWW########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 25,
            title: "Reliquary of the Canopy",
            subtitle: "Triple Emerald Altar & Twin Skyward Gales",
            category: .greenDiamond,
            parTimeA: 46.0,
            parTimeB: 76.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(144.0, 64.0),
            waterSpawn: Vec2(1136.0, 64.0),
            fireDoor: Vec2(528.0, 640.0),
            waterDoor: Vec2(752.0, 640.0),
            gems: [
                GemSpec(id: "l25_g1", kind: .greenEmerald, center: Vec2(624.0, 131.2)),
                GemSpec(id: "l25_r1", kind: .fireRed, center: Vec2(304.0, 94.4)),
                GemSpec(id: "l25_b1", kind: .waterBlue, center: Vec2(976.0, 94.4)),
                GemSpec(id: "l25_g2", kind: .greenEmerald, center: Vec2(112.0, 291.2)),
                GemSpec(id: "l25_g3", kind: .greenEmerald, center: Vec2(1168.0, 291.2)),
                GemSpec(id: "l25_r2", kind: .fireRed, center: Vec2(368.0, 478.4)),
                GemSpec(id: "l25_b2", kind: .waterBlue, center: Vec2(912.0, 478.4)),
                GemSpec(id: "l25_r3", kind: .fireRed, center: Vec2(400.0, 670.4)),
                GemSpec(id: "l25_b3", kind: .waterBlue, center: Vec2(880.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l25_lev_l", basePosition: Vec2(432.0, 64.0), color: .green, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l25_lev_r", basePosition: Vec2(720.0, 64.0), color: .green, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l25_lev_3l", basePosition: Vec2(240.0, 448.0), color: .white, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l25_lev_3r", basePosition: Vec2(1040.0, 448.0), color: .white, targetPlatformIDs: [], initiallyOn: false)
            ],
            windZones: [
                WindZoneSpec(id: "l25_gale_mid_l", rect: Rect2D(x: 480.0, y: 64.0, width: 64.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .green, controlledByTriggerIDs: ["l25_lev_l"]),
                WindZoneSpec(id: "l25_gale_mid_r", rect: Rect2D(x: 736.0, y: 64.0, width: 64.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .green, controlledByTriggerIDs: ["l25_lev_r"]),
                WindZoneSpec(id: "l25_gale_out_l", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l25_gale_out_r", rect: Rect2D(x: 1120.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l25_gale_top_l", rect: Rect2D(x: 160.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .white, controlledByTriggerIDs: ["l25_lev_3l"]),
                WindZoneSpec(id: "l25_gale_top_r", rect: Rect2D(x: 992.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .white, controlledByTriggerIDs: ["l25_lev_3r"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(6.0, 4.0), (33.0, 4.0), (11.0, 10.0), (28.0, 10.0), (15.0, 16.0), (24.0, 16.0), (14.0, 22.5), (25.0, 22.5)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 239),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [.waterRight], durationTicks: 5),
                ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft], durationTicks: 26),
                ReplaySegment(input: [], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 5),
                ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 49),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 3),
                ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 25),
                ReplaySegment(input: [.fireRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 17),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [], durationTicks: 2),
                ReplaySegment(input: [.waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 55),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 34),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight, .waterJump], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 119),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 26),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [], durationTicks: 2),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 67),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 27),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 61),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 34),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireLeft], durationTicks: 28),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireLeft], durationTicks: 48),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 14),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 52),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 25),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 43),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 23),
                ReplaySegment(input: [.waterLeft], durationTicks: 4),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 100),
                ReplaySegment(input: [.fireRight], durationTicks: 29),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 26: Halls of Three Locks (standard)

    private static func level26() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[..................................]##",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.....................<>####().........#",
            "##########WWW###FFF################....#",
            "###################################....#",
            "#........................#.............#",
            "#........................#.............#",
            "#......................................#",
            "#......................................#",
            "#.....##################################",
            "#.....##################################",
            "####.......#...........................#",
            "####.......#...........................#",
            "#######................................#",
            "#######()..............................#",
            "####################GGG###########.....#",
            "##################################.....#",
            "#..........................#........####",
            "#..........................#........####",
            "#................................#######",
            "#..............................<>#######",
            "#########FFF###WWW######################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 26,
            title: "Halls of Three Locks",
            subtitle: "Chromatic Portcullis Cascade & Ballast Block",
            category: .standard,
            parTimeA: 56.0,
            parTimeB: 88.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(176.0, 64.0),
            fireDoor: Vec2(112.0, 640.0),
            waterDoor: Vec2(208.0, 640.0),
            gems: [
                GemSpec(id: "l26_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l26_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l26_r2", kind: .fireRed, center: Vec2(912.0, 286.4)),
                GemSpec(id: "l26_b2", kind: .waterBlue, center: Vec2(592.0, 286.4)),
                GemSpec(id: "l26_r3", kind: .fireRed, center: Vec2(944.0, 478.4)),
                GemSpec(id: "l26_b3", kind: .waterBlue, center: Vec2(1040.0, 478.4)),
                GemSpec(id: "l26_r4", kind: .fireRed, center: Vec2(560.0, 670.4)),
                GemSpec(id: "l26_b4", kind: .waterBlue, center: Vec2(368.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l26_lev_1", basePosition: Vec2(720.0, 64.0), color: .yellow, targetPlatformIDs: ["l26_gate_1"], initiallyOn: false),
                LeverSpec(id: "l26_lev_2", basePosition: Vec2(976.0, 256.0), color: .cyan, targetPlatformIDs: ["l26_gate_2"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l26_btn_3", basePosition: Vec2(656.0, 448.0), color: .purple, targetPlatformIDs: ["l26_gate_3"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l26_gate_1", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(868.0, 64.0), openOrigin: Vec2(868.0, 128.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l26_gate_2", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(356.0, 256.0), openOrigin: Vec2(356.0, 320.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l26_gate_3", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(804.0, 448.0), openOrigin: Vec2(804.0, 512.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l26_crate_3", initialBottomCenter: Vec2(464.0, 448.0))
            ],
            windZones: [
                WindZoneSpec(id: "l26_east_gale", rect: Rect2D(x: 1120.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .purple, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (24.0, 4.0), (19.0, 10.0), (17.0, 16.0), (31.0, 16.0), (19.0, 22.5)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 55),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 118),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 191),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 29),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireRight], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireLeft], durationTicks: 47),
                ReplaySegment(input: [.waterRight], durationTicks: 45),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterRight], durationTicks: 20),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 24),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterLeft], durationTicks: 47),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 15),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 27),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 23),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 14),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 23),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 100),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 200),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireLeft], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireLeft], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireLeft], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 24),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireRight], durationTicks: 47),
                ReplaySegment(input: [.waterLeft], durationTicks: 36),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterLeft], durationTicks: 20),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterLeft], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterRight], durationTicks: 24),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterRight], durationTicks: 47),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 97),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 183),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 71),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 98),
                ReplaySegment(input: [.waterRight], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.waterRight], durationTicks: 67),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 67),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 19),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 87),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 221),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 84),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 103),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 16),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft], durationTicks: 44),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 27: Sanctum of the Emerald Vault (greenDiamond)

    private static func level27() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[........#.........................]##",
            "#[.........#..........................]#",
            "#..........#...........................#",
            "#..........#...........................#",
            "#......................................#",
            "#......................................#",
            "################FFF###WWW##########....#",
            "###################################....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....#########.....#####################",
            "#....#########GGGGG#####################",
            "#............#######...................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....#############################.....#",
            "##################################.....#",
            "#...................................####",
            "#...................................####",
            "#................................#######",
            "#..............................<>#######",
            "##########FFF####WWW####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 27,
            title: "Sanctum of the Emerald Vault",
            subtitle: "Parallel Sanctuary Lift, Toxic Moat & Reliquary Seal",
            category: .greenDiamond,
            parTimeA: 58.0,
            parTimeB: 92.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(208.0, 64.0),
            fireDoor: Vec2(880.0, 640.0),
            waterDoor: Vec2(1008.0, 640.0),
            gems: [
                GemSpec(id: "l27_r1", kind: .fireRed, center: Vec2(368.0, 94.4)),
                GemSpec(id: "l27_b1", kind: .waterBlue, center: Vec2(592.0, 94.4)),
                GemSpec(id: "l27_r2", kind: .fireRed, center: Vec2(720.0, 286.4)),
                GemSpec(id: "l27_b2", kind: .waterBlue, center: Vec2(496.0, 286.4)),
                GemSpec(id: "l27_r3", kind: .fireRed, center: Vec2(560.0, 670.4)),
                GemSpec(id: "l27_b3", kind: .waterBlue, center: Vec2(752.0, 670.4)),
                GemSpec(id: "l27_g1", kind: .greenEmerald, center: Vec2(144.0, 676.8)),
                GemSpec(id: "l27_g2", kind: .greenEmerald, center: Vec2(240.0, 676.8))
            ],
            levers: [
                LeverSpec(id: "l27_lev_vault", basePosition: Vec2(848.0, 448.0), color: .green, targetPlatformIDs: ["l27_gate_vault"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l27_btn_l1", basePosition: Vec2(272.0, 256.0), color: .purple, targetPlatformIDs: ["l27_west_lift"]),
                PushButtonSpec(id: "l27_btn_l2", basePosition: Vec2(272.0, 448.0), color: .purple, targetPlatformIDs: ["l27_west_lift"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l27_west_lift", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 416.0), openOrigin: Vec2(32.0, 224.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l27_moat_ferry", color: .yellow, size: Vec2(112.0, 20.0), closedOrigin: Vec2(448.0, 428.0), openOrigin: Vec2(496.0, 428.0), speed: 72.0, rule: .oscillateAlways),
                MovingPlatformSpec(id: "l27_gate_vault", color: .green, size: Vec2(24.0, 64.0), closedOrigin: Vec2(356.0, 640.0), openOrigin: Vec2(356.0, 704.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            windZones: [
                WindZoneSpec(id: "l27_east_gale", rect: Rect2D(x: 1120.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .green, controlledByTriggerIDs: ["l27_lev_vault"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(8.0, 4.0), (24.0, 4.0), (18.0, 10.0), (22.0, 16.0), (6.0, 22.5), (29.0, 22.5)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 55),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 150),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 143),
                ReplaySegment(input: [.fireRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 46),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireRight], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireLeft], durationTicks: 47),
                ReplaySegment(input: [.waterRight], durationTicks: 45),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterRight], durationTicks: 20),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 24),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterLeft], durationTicks: 47),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 397),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 13),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 115),
                ReplaySegment(input: [.fireLeft], durationTicks: 70),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [.waterRight], durationTicks: 41),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.waterLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 176),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 120),
                ReplaySegment(input: [.waterLeft], durationTicks: 139),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 20),
                ReplaySegment(input: [.fireRight], durationTicks: 48),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 36),
                ReplaySegment(input: [.waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 9),
                ReplaySegment(input: [.waterRight], durationTicks: 173),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 22),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight], durationTicks: 37),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 51),
                ReplaySegment(input: [.fireRight], durationTicks: 219),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 141),
                ReplaySegment(input: [.waterRight], durationTicks: 24),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.waterRight], durationTicks: 27),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 41),
                ReplaySegment(input: [.waterRight], durationTicks: 213),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.waterLeft], durationTicks: 9),
                ReplaySegment(input: [], durationTicks: 4),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 77),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 19),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 12),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 85),
                ReplaySegment(input: [.fireLeft], durationTicks: 5),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 119),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 16),
                ReplaySegment(input: [.fireLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 303),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 140),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 18),
                ReplaySegment(input: [.fireRight], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 123),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight], durationTicks: 110),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 28: Dual Gale Velocity (standard)

    private static func level28() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[..........#............#..........]##",
            "#[...........#............#...........]#",
            "#............#............#............#",
            "#............#............#............#",
            "#......................................#",
            "#..............<>######()..............#",
            "#.....############################.....#",
            "#.....############################.....#",
            "####...............##...............####",
            "####...............##...............####",
            "#######............##............#######",
            "#######()..........##..........<>#######",
            "##########FFF##....##....##WWW##########",
            "###############....##....###############",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#.....###GGG################GGG###.....#",
            "#.....############################.....#",
            "####...............##...............####",
            "####...............##...............####",
            "#######............##............#######",
            "#######()..........##..........<>#######",
            "##########FFF##############WWW##########",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 28,
            title: "Dual Gale Velocity",
            subtitle: "Symmetric Stairwells & Twin Updraft Sprint",
            category: .standard,
            parTimeA: 44.0,
            parTimeB: 70.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(528.0, 64.0),
            waterSpawn: Vec2(752.0, 64.0),
            fireDoor: Vec2(592.0, 672.0),
            waterDoor: Vec2(688.0, 672.0),
            gems: [
                GemSpec(id: "l28_r1", kind: .fireRed, center: Vec2(368.0, 94.4)),
                GemSpec(id: "l28_b1", kind: .waterBlue, center: Vec2(912.0, 94.4)),
                GemSpec(id: "l28_r2", kind: .fireRed, center: Vec2(336.0, 329.6)),
                GemSpec(id: "l28_b2", kind: .waterBlue, center: Vec2(944.0, 329.6)),
                GemSpec(id: "l28_r3", kind: .fireRed, center: Vec2(368.0, 478.4)),
                GemSpec(id: "l28_b3", kind: .waterBlue, center: Vec2(912.0, 478.4)),
                GemSpec(id: "l28_r4", kind: .fireRed, center: Vec2(336.0, 670.4)),
                GemSpec(id: "l28_b4", kind: .waterBlue, center: Vec2(944.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l28_lev_l", basePosition: Vec2(432.0, 256.0), color: .orange, targetPlatformIDs: ["l28_gate_l", "l28_gate_r"], initiallyOn: false),
                LeverSpec(id: "l28_lev_r", basePosition: Vec2(720.0, 256.0), color: .cyan, targetPlatformIDs: ["l28_gate_l", "l28_gate_r"], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l28_gate_l", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(420.0, 640.0), openOrigin: Vec2(420.0, 704.0), speed: 160.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l28_gate_r", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(836.0, 640.0), openOrigin: Vec2(836.0, 704.0), speed: 160.0, rule: .allTriggersActive)
            ],
            windZones: [
                WindZoneSpec(id: "l28_gale_l", rect: Rect2D(x: 480.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .orange, controlledByTriggerIDs: ["l28_lev_l"]),
                WindZoneSpec(id: "l28_gale_r", rect: Rect2D(x: 672.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: ["l28_lev_r"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(8.0, 4.0), (31.0, 4.0), (14.0, 10.0), (25.0, 10.0), (8.0, 16.0), (31.0, 16.0), (19.5, 23.0)]),
            demoClearScript: [
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 138),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 20),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 18),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 24),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 69),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 80),
                ReplaySegment(input: [.waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.waterLeft], durationTicks: 53),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 40),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 25),
                ReplaySegment(input: [], durationTicks: 11),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 55),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 17),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 71),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 17),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 14),
                ReplaySegment(input: [.fireLeft, .waterRight, .waterJump], durationTicks: 17),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 17),
                ReplaySegment(input: [.fireLeft, .waterRight, .waterJump], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 15),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 21),
                ReplaySegment(input: [.fireLeft, .waterRight, .waterJump], durationTicks: 17),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft], durationTicks: 17),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft, .waterJump], durationTicks: 17),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 39),
                ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 181),
                ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 25),
                ReplaySegment(input: [.waterLeft], durationTicks: 15),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 29: Mirror Spire Gauntlet (simultaneous)

    private static func level29() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[......#.........##.........#......]##",
            "#[.......#.........##.........#.......]#",
            "#........#.........##.........#........#",
            "#........#.........##.........#........#",
            "#..................##..................#",
            "#.<>####().........##.........<>####().#",
            "###############....##....###############",
            "###############....##....###############",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#....####GGG################GGG####....#",
            "#....##############################....#",
            "#.......#..........##..........#.......#",
            "#.......#..........##..........#.......#",
            "#..................##..................#",
            "#..................##..................#",
            "###############....##....###############",
            "###############....##....###############",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#######FFF####################WWW#######",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 29,
            title: "Mirror Spire Gauntlet",
            subtitle: "Symmetric Twin Towers & Cross-Locked Sanctums",
            category: .simultaneous,
            parTimeA: 44.0,
            parTimeB: 72.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(1168.0, 64.0),
            fireDoor: Vec2(176.0, 672.0),
            waterDoor: Vec2(1104.0, 672.0),
            gems: [
                GemSpec(id: "l29_r1", kind: .fireRed, center: Vec2(272.0, 94.4)),
                GemSpec(id: "l29_b1", kind: .waterBlue, center: Vec2(1008.0, 94.4)),
                GemSpec(id: "l29_r2", kind: .fireRed, center: Vec2(208.0, 286.4)),
                GemSpec(id: "l29_b2", kind: .waterBlue, center: Vec2(1072.0, 286.4)),
                GemSpec(id: "l29_r3", kind: .fireRed, center: Vec2(336.0, 521.6)),
                GemSpec(id: "l29_b3", kind: .waterBlue, center: Vec2(944.0, 521.6)),
                GemSpec(id: "l29_r4", kind: .fireRed, center: Vec2(400.0, 670.4)),
                GemSpec(id: "l29_b4", kind: .waterBlue, center: Vec2(880.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l29_lev_2l", basePosition: Vec2(400.0, 256.0), color: .cyan, targetPlatformIDs: ["l29_gate_2r"], initiallyOn: false),
                LeverSpec(id: "l29_lev_2r", basePosition: Vec2(880.0, 256.0), color: .red, targetPlatformIDs: ["l29_gate_2l"], initiallyOn: false),
                LeverSpec(id: "l29_lev_3l", basePosition: Vec2(432.0, 448.0), color: .yellow, targetPlatformIDs: ["l29_gate_4l", "l29_gate_4r"], initiallyOn: false),
                LeverSpec(id: "l29_lev_3r", basePosition: Vec2(720.0, 448.0), color: .yellow, targetPlatformIDs: ["l29_gate_4l", "l29_gate_4r"], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l29_gate_2l", color: .red, size: Vec2(24.0, 64.0), closedOrigin: Vec2(260.0, 256.0), openOrigin: Vec2(260.0, 320.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l29_gate_2r", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(996.0, 256.0), openOrigin: Vec2(996.0, 320.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l29_gate_4l", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(292.0, 640.0), openOrigin: Vec2(292.0, 704.0), speed: 160.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l29_gate_4r", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(964.0, 640.0), openOrigin: Vec2(964.0, 704.0), speed: 160.0, rule: .allTriggersActive)
            ],
            windZones: [
                WindZoneSpec(id: "l29_w1_l", rect: Rect2D(x: 480.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l29_w1_r", rect: Rect2D(x: 672.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l29_w2_l", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l29_w2_r", rect: Rect2D(x: 1120.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l29_w3_l", rect: Rect2D(x: 480.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .yellow, controlledByTriggerIDs: ["l29_lev_3l"]),
                WindZoneSpec(id: "l29_w3_r", rect: Rect2D(x: 672.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .yellow, controlledByTriggerIDs: ["l29_lev_3r"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(5.0, 4.0), (34.0, 4.0), (11.0, 10.0), (28.0, 10.0), (13.0, 16.0), (26.0, 16.0), (5.0, 23.0), (34.0, 23.0)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 217),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 34),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 27),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 102),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 4),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 17),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 104),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.waterRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 12),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 5),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 5),
                ReplaySegment(input: [.fireLeft], durationTicks: 20),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 67),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 24),
                ReplaySegment(input: [.fireRight, .waterLeft, .waterJump], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 10),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 84),
                ReplaySegment(input: [.waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 20),
                ReplaySegment(input: [.waterLeft], durationTicks: 16),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.waterRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 32),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 23),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 55),
                ReplaySegment(input: [.fireLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 156),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 30: Twin Pendulum Convergence (simultaneous)

    private static func level30() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[................##................]##",
            "#[.................##.................]#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#######FFF#####....##....#####WWW#######",
            "###############....##....###############",
            "#........#.........##.........#........#",
            "#........#.........##.........#........#",
            "#..................##..................#",
            "#..................##..................#",
            "#....##############################....#",
            "#....##############################....#",
            "#..............#...##...#..............#",
            "#..............#...##...#..............#",
            "#..............#...##...#..............#",
            "#..............#...##...#..............#",
            "#####GGG####...#...##...#...####GGG#####",
            "############...#...##...#...############",
            "#..............#...##...#..............#",
            "#..............#...##...#..............#",
            "#..................##..................#",
            "#..................##..................#",
            "######FFF######################WWW######",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 30,
            title: "Twin Pendulum Convergence",
            subtitle: "Mirrored Four-Tier Descent to the Sunken Sanctum",
            category: .simultaneous,
            parTimeA: 40.0,
            parTimeB: 66.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 640.0),
            waterSpawn: Vec2(1168.0, 640.0),
            fireDoor: Vec2(560.0, 64.0),
            waterDoor: Vec2(720.0, 64.0),
            gems: [
                GemSpec(id: "l30_r1", kind: .fireRed, center: Vec2(272.0, 670.4)),
                GemSpec(id: "l30_b1", kind: .waterBlue, center: Vec2(1008.0, 670.4)),
                GemSpec(id: "l30_r2", kind: .fireRed, center: Vec2(400.0, 478.4)),
                GemSpec(id: "l30_b2", kind: .waterBlue, center: Vec2(880.0, 478.4)),
                GemSpec(id: "l30_r3", kind: .fireRed, center: Vec2(208.0, 329.6)),
                GemSpec(id: "l30_b3", kind: .waterBlue, center: Vec2(1072.0, 329.6)),
                GemSpec(id: "l30_r4", kind: .fireRed, center: Vec2(240.0, 94.4)),
                GemSpec(id: "l30_b4", kind: .waterBlue, center: Vec2(1040.0, 94.4))
            ],
            levers: [
                LeverSpec(id: "l30_lev_3l", basePosition: Vec2(496.0, 448.0), color: .cyan, targetPlatformIDs: ["l30_gate_3r"], initiallyOn: false),
                LeverSpec(id: "l30_lev_3r", basePosition: Vec2(784.0, 448.0), color: .red, targetPlatformIDs: ["l30_gate_3l"], initiallyOn: false),
                LeverSpec(id: "l30_lev_2l", basePosition: Vec2(304.0, 256.0), color: .yellow, targetPlatformIDs: ["l30_gate_1l", "l30_gate_1r"], initiallyOn: false),
                LeverSpec(id: "l30_lev_2r", basePosition: Vec2(976.0, 256.0), color: .yellow, targetPlatformIDs: ["l30_gate_1l", "l30_gate_1r"], initiallyOn: false)
            ],
            platforms: [
                MovingPlatformSpec(id: "l30_gate_3l", color: .red, size: Vec2(24.0, 64.0), closedOrigin: Vec2(292.0, 448.0), openOrigin: Vec2(292.0, 512.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l30_gate_3r", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(964.0, 448.0), openOrigin: Vec2(964.0, 512.0), speed: 160.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l30_gate_1l", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(484.0, 64.0), openOrigin: Vec2(484.0, 128.0), speed: 160.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l30_gate_1r", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(772.0, 64.0), openOrigin: Vec2(772.0, 128.0), speed: 160.0, rule: .allTriggersActive)
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(5.0, 22.5), (34.0, 22.5), (13.0, 16.0), (26.0, 16.0), (8.0, 10.0), (31.0, 10.0), (17.5, 4.0), (21.5, 4.0)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 209),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 34),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 23),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 19),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 37),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 171),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 12),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 15),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 25),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .fireJump, .waterLeft, .waterJump], durationTicks: 10),
                ReplaySegment(input: [.fireRight, .waterLeft, .waterJump], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 83),
                ReplaySegment(input: [.waterLeft], durationTicks: 3),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [], durationTicks: 4),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 18),
                ReplaySegment(input: [.fireRight, .waterLeft, .waterJump], durationTicks: 32),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 5),
                ReplaySegment(input: [.waterLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [.waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [], durationTicks: 1),
                ReplaySegment(input: [.waterRight], durationTicks: 31),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 101),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 196),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 31: Symmetric Altar Ascent (simultaneous)

    private static func level31() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "#####..............................#####",
            "#####..............................#####",
            "#####..............................#####",
            "#####..............................#####",
            "#####..............................#####",
            "#####..........<>######()..........#####",
            "#####....######################....#####",
            "#####....######################....#####",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#....#####FFF##############WWW#####....#",
            "#....##############################....#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "######GGG######....##....######GGG######",
            "###############....##....###############",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#######FFF####################WWW#######",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 31,
            title: "Symmetric Altar Ascent",
            subtitle: "Mirrored Elemental Tiers & Dormant Crown Gales",
            category: .simultaneous,
            parTimeA: 46.0,
            parTimeB: 74.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(1168.0, 64.0),
            fireDoor: Vec2(592.0, 672.0),
            waterDoor: Vec2(688.0, 672.0),
            gems: [
                GemSpec(id: "l31_r1", kind: .fireRed, center: Vec2(272.0, 94.4)),
                GemSpec(id: "l31_b1", kind: .waterBlue, center: Vec2(1008.0, 94.4)),
                GemSpec(id: "l31_r2", kind: .fireRed, center: Vec2(240.0, 329.6)),
                GemSpec(id: "l31_b2", kind: .waterBlue, center: Vec2(1040.0, 329.6)),
                GemSpec(id: "l31_r3", kind: .fireRed, center: Vec2(368.0, 478.4)),
                GemSpec(id: "l31_b3", kind: .waterBlue, center: Vec2(912.0, 478.4)),
                GemSpec(id: "l31_r4", kind: .fireRed, center: Vec2(432.0, 670.4)),
                GemSpec(id: "l31_b4", kind: .waterBlue, center: Vec2(848.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l31_lev_1l", basePosition: Vec2(400.0, 64.0), color: .orange, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l31_lev_1r", basePosition: Vec2(720.0, 64.0), color: .cyan, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l31_lev_3l", basePosition: Vec2(272.0, 448.0), color: .purple, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l31_lev_3r", basePosition: Vec2(1008.0, 448.0), color: .purple, targetPlatformIDs: [], initiallyOn: false)
            ],
            windZones: [
                WindZoneSpec(id: "l31_w1_l", rect: Rect2D(x: 480.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .orange, controlledByTriggerIDs: ["l31_lev_1l"]),
                WindZoneSpec(id: "l31_w1_r", rect: Rect2D(x: 672.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: ["l31_lev_1r"]),
                WindZoneSpec(id: "l31_w2_l", rect: Rect2D(x: 32.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .white, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l31_w2_r", rect: Rect2D(x: 1120.0, y: 256.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .white, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l31_w3_l", rect: Rect2D(x: 160.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .purple, controlledByTriggerIDs: ["l31_lev_3l"]),
                WindZoneSpec(id: "l31_w3_r", rect: Rect2D(x: 992.0, y: 448.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .purple, controlledByTriggerIDs: ["l31_lev_3r"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(6.0, 4.0), (33.0, 4.0), (10.0, 10.5), (29.0, 10.5), (14.0, 16.0), (25.0, 16.0), (19.5, 23.0)]),
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 168),
                ReplaySegment(input: [.waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.waterLeft], durationTicks: 66),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 40),
                ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 21),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 4),
                ReplaySegment(input: [.waterRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 14),
                ReplaySegment(input: [.fireRight], durationTicks: 11),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 2),
                ReplaySegment(input: [.waterLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 61),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 59),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterRight, .waterJump], durationTicks: 12),
                ReplaySegment(input: [.fireLeft, .waterRight, .waterJump], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 107),
                ReplaySegment(input: [.waterRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireLeft], durationTicks: 2),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 20),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 72),
                ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 28),
                ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 61),
                ReplaySegment(input: [.fireRight], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 36),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 49),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 9),
                ReplaySegment(input: [], durationTicks: 14),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 51),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 33),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 25),
                ReplaySegment(input: [.fireRight], durationTicks: 1),
                ReplaySegment(input: [], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 16),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 6),
                ReplaySegment(input: [], durationTicks: 111),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 51),
                ReplaySegment(input: [.waterLeft], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 14),
                ReplaySegment(input: [.fireLeft], durationTicks: 3),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 155),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }

    // MARK: - Level 32: Apex of the Forest Temple (greenDiamond)

    private static func level32() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "########################################",
            "##[........#[..........]#............]##",
            "#[.........#............#.............]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#...........<>########()...............#",
            "##################################.....#",
            "##################################.....#",
            "#...........................#.......####",
            "#...........................#.......####",
            "#................................#######",
            "#..............................<>#######",
            "#....######FFF###WWW####################",
            "#....###################################",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#..............<>##()..................#",
            "#....##################GGG#########....#",
            "###################################....#",
            "#...........................#..........#",
            "#...........................#..........#",
            "#......................................#",
            "#......................................#",
            "#########FFFF##WWWW#####################",
            "########################################"
        ]

        return TempleLevelSpec(
            id: 32,
            title: "Apex of the Forest Temple",
            subtitle: "Crown Sanctuary of Fire, Water & the Royal Emeralds",
            category: .greenDiamond,
            parTimeA: 62.0,
            parTimeB: 96.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(208.0, 64.0),
            fireDoor: Vec2(528.0, 672.0),
            waterDoor: Vec2(624.0, 672.0),
            gems: [
                GemSpec(id: "l32_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l32_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l32_g1", kind: .greenEmerald, center: Vec2(1008.0, 100.8)),
                GemSpec(id: "l32_g2", kind: .greenEmerald, center: Vec2(560.0, 324.8)),
                GemSpec(id: "l32_r2", kind: .fireRed, center: Vec2(400.0, 478.4)),
                GemSpec(id: "l32_b2", kind: .waterBlue, center: Vec2(592.0, 478.4)),
                GemSpec(id: "l32_r3", kind: .fireRed, center: Vec2(816.0, 670.4)),
                GemSpec(id: "l32_b3", kind: .waterBlue, center: Vec2(336.0, 670.4)),
                GemSpec(id: "l32_g3", kind: .greenEmerald, center: Vec2(176.0, 676.8))
            ],
            levers: [
                LeverSpec(id: "l32_lev_gale", basePosition: Vec2(1072.0, 64.0), color: .cyan, targetPlatformIDs: [], initiallyOn: false),
                LeverSpec(id: "l32_lev_crown", basePosition: Vec2(784.0, 448.0), color: .yellow, targetPlatformIDs: ["l32_gate_3"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l32_btn_1", basePosition: Vec2(816.0, 64.0), color: .orange, targetPlatformIDs: ["l32_gate_1"]),
                PushButtonSpec(id: "l32_btn_l1", basePosition: Vec2(272.0, 256.0), color: .purple, targetPlatformIDs: ["l32_west_lift"]),
                PushButtonSpec(id: "l32_btn_l2", basePosition: Vec2(272.0, 448.0), color: .purple, targetPlatformIDs: ["l32_west_lift"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l32_gate_1", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(900.0, 64.0), openOrigin: Vec2(900.0, 128.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l32_west_lift", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 416.0), openOrigin: Vec2(32.0, 224.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l32_gate_3", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(900.0, 448.0), openOrigin: Vec2(900.0, 512.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l32_crate_1", initialBottomCenter: Vec2(688.0, 64.0))
            ],
            windZones: [
                WindZoneSpec(id: "l32_east_gale", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 248.0), acceleration: Vec2(0.0, 1820.0), color: .cyan, controlledByTriggerIDs: ["l32_lev_gale"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (26.0, 4.0), (20.0, 10.5), (15.0, 16.0), (30.0, 16.0), (8.0, 22.5), (27.0, 22.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(576.0, 142.0), text: "UNSEAL THE CROWN EMERALDS TO OPEN THE SANCTUM")
            ],
            demoClearScript: [
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 39),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 134),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 16),
                ReplaySegment(input: [.fireRight], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.fireRight], durationTicks: 175),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 50),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 30),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 87),
                ReplaySegment(input: [.waterRight], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.waterRight], durationTicks: 35),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 46),
                ReplaySegment(input: [.waterRight], durationTicks: 6),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 18),
                ReplaySegment(input: [.fireLeft], durationTicks: 7),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 8),
                ReplaySegment(input: [.waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 7),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 1),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 79),
                ReplaySegment(input: [.fireLeft], durationTicks: 1),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 100),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .fireJump, .waterLeft, .waterJump], durationTicks: 4),
                ReplaySegment(input: [.fireLeft, .waterLeft, .waterJump], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 282),
                ReplaySegment(input: [.fireLeft], durationTicks: 9),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.fireLeft], durationTicks: 4),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 115),
                ReplaySegment(input: [.fireLeft], durationTicks: 61),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireRight], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.waterRight], durationTicks: 41),
                ReplaySegment(input: [], durationTicks: 7),
                ReplaySegment(input: [.waterLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 176),
                ReplaySegment(input: [], durationTicks: 9),
                ReplaySegment(input: [.fireLeft], durationTicks: 10),
                ReplaySegment(input: [], durationTicks: 115),
                ReplaySegment(input: [.waterLeft], durationTicks: 131),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight], durationTicks: 48),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.fireLeft], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 91),
                ReplaySegment(input: [.fireRight, .fireJump, .waterRight], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 95),
                ReplaySegment(input: [.fireRight, .waterRight, .waterJump], durationTicks: 13),
                ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 98),
                ReplaySegment(input: [.waterRight], durationTicks: 8),
                ReplaySegment(input: [.fireLeft, .waterRight], durationTicks: 10),
                ReplaySegment(input: [.waterRight], durationTicks: 172),
                ReplaySegment(input: [.fireRight], durationTicks: 29),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 31),
                ReplaySegment(input: [.fireRight], durationTicks: 21),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 17),
                ReplaySegment(input: [.fireRight], durationTicks: 2),
                ReplaySegment(input: [.fireRight, .fireJump], durationTicks: 38),
                ReplaySegment(input: [.fireRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.fireLeft], durationTicks: 24),
                ReplaySegment(input: [.fireLeft, .fireJump], durationTicks: 25),
                ReplaySegment(input: [.fireLeft], durationTicks: 47),
                ReplaySegment(input: [.waterRight], durationTicks: 43),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 31),
                ReplaySegment(input: [.waterRight], durationTicks: 20),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 19),
                ReplaySegment(input: [.waterRight], durationTicks: 2),
                ReplaySegment(input: [.waterRight, .waterJump], durationTicks: 38),
                ReplaySegment(input: [.waterRight], durationTicks: 17),
                ReplaySegment(input: [], durationTicks: 6),
                ReplaySegment(input: [.waterLeft], durationTicks: 24),
                ReplaySegment(input: [.waterLeft, .waterJump], durationTicks: 25),
                ReplaySegment(input: [.waterLeft], durationTicks: 47),
                ReplaySegment(input: [.fireLeft, .waterLeft], durationTicks: 270),
                ReplaySegment(input: [.waterLeft], durationTicks: 8),
                ReplaySegment(input: [.fireRight, .waterLeft], durationTicks: 10),
                ReplaySegment(input: [.waterLeft], durationTicks: 161),
                ReplaySegment(input: [], durationTicks: 8),
                ReplaySegment(input: [.waterRight], durationTicks: 11),
                ReplaySegment(input: [], durationTicks: 5),
                ReplaySegment(input: [.waterRight], durationTicks: 264),
                ReplaySegment(input: [], durationTicks: 96)
            ]
        )
    }
}

// MARK: - Complete 32-Level Registry & Canonical Branching Forest Temple Map Tree

public enum TempleLevelRegistry {
    public static let allLevels: [TempleLevelSpec] = (
        TempleLevels01To12.all + TempleLevels13To22.all + TempleLevels23To32.all
    ).sorted { $0.id < $1.id }

    public static func level(id: Int) -> TempleLevelSpec {
        allLevels.first(where: { $0.id == id }) ?? TempleLevels01To12.all[0]
    }

    /// Canonical 32-node Forest Temple tree (`1 -> 2 -> 3 -> 4 -> 5 temple branches -> Apex 32`).
    /// Calibrated 1:1 to `steam_official_06.jpg` (`x: 186...1068`, `y: 96...822`, pairwise spacing `>= 70.0pt`).
    public static let mapNodes: [TempleMapNodeSpec] = [
        // 1. Central Winding Trunk (4 Hexagons: 1 -> 2 -> 3 -> 4)
        TempleMapNodeSpec(levelID: 1,  mapPosition: Vec2(630,  96), parentLevelIDs: []),
        TempleMapNodeSpec(levelID: 2,  mapPosition: Vec2(578, 162), parentLevelIDs: [1]),
        TempleMapNodeSpec(levelID: 3,  mapPosition: Vec2(664, 224), parentLevelIDs: [2]),
        TempleMapNodeSpec(levelID: 4,  mapPosition: Vec2(616, 294), parentLevelIDs: [3]),

        // 2. Lower-Left 3-Diamond Vault Chain (5 -> 6 -> 7)
        TempleMapNodeSpec(levelID: 5,  mapPosition: Vec2(486, 246), parentLevelIDs: [4]),
        TempleMapNodeSpec(levelID: 6,  mapPosition: Vec2(384, 224), parentLevelIDs: [5]),
        TempleMapNodeSpec(levelID: 7,  mapPosition: Vec2(282, 244), parentLevelIDs: [6]),

        // 3. Mid-Left 6-Node Wing (Hexagons 8, 9, 10, 11 + Cut-Diamond Leaves 14, 12)
        TempleMapNodeSpec(levelID: 8,  mapPosition: Vec2(492, 356), parentLevelIDs: [4]),
        TempleMapNodeSpec(levelID: 9,  mapPosition: Vec2(382, 394), parentLevelIDs: [8]),
        TempleMapNodeSpec(levelID: 14, mapPosition: Vec2(286, 336), parentLevelIDs: [9]),
        TempleMapNodeSpec(levelID: 10, mapPosition: Vec2(292, 468), parentLevelIDs: [9]),
        TempleMapNodeSpec(levelID: 12, mapPosition: Vec2(186, 456), parentLevelIDs: [10]),
        TempleMapNodeSpec(levelID: 11, mapPosition: Vec2(254, 558), parentLevelIDs: [10]),

        // 4. Central Upper 10-Node Spire -> Dual-Lock Convergence -> Apex Finale 32
        TempleMapNodeSpec(levelID: 13, mapPosition: Vec2(670, 372), parentLevelIDs: [4]),
        TempleMapNodeSpec(levelID: 18, mapPosition: Vec2(604, 444), parentLevelIDs: [13]),
        TempleMapNodeSpec(levelID: 16, mapPosition: Vec2(666, 514), parentLevelIDs: [18]),
        TempleMapNodeSpec(levelID: 15, mapPosition: Vec2(618, 586), parentLevelIDs: [16]),
        TempleMapNodeSpec(levelID: 17, mapPosition: Vec2(530, 636), parentLevelIDs: [15]),
        TempleMapNodeSpec(levelID: 21, mapPosition: Vec2(544, 718), parentLevelIDs: [17]),
        TempleMapNodeSpec(levelID: 19, mapPosition: Vec2(716, 634), parentLevelIDs: [15]),
        TempleMapNodeSpec(levelID: 20, mapPosition: Vec2(704, 718), parentLevelIDs: [19]),
        TempleMapNodeSpec(levelID: 22, mapPosition: Vec2(624, 752), parentLevelIDs: [20, 21]),
        TempleMapNodeSpec(levelID: 32, mapPosition: Vec2(624, 822), parentLevelIDs: [22]),

        // 5. Mid-Right 6-Node Wing (Hexagons 23, 24, 26, 28 + Cut-Diamond Leaves 25, 27)
        TempleMapNodeSpec(levelID: 23, mapPosition: Vec2(758, 344), parentLevelIDs: [4]),
        TempleMapNodeSpec(levelID: 24, mapPosition: Vec2(868, 386), parentLevelIDs: [23]),
        TempleMapNodeSpec(levelID: 25, mapPosition: Vec2(966, 330), parentLevelIDs: [24]),
        TempleMapNodeSpec(levelID: 26, mapPosition: Vec2(958, 462), parentLevelIDs: [24]),
        TempleMapNodeSpec(levelID: 27, mapPosition: Vec2(1068, 450), parentLevelIDs: [26]),
        TempleMapNodeSpec(levelID: 28, mapPosition: Vec2(996, 552), parentLevelIDs: [26]),

        // 6. Lower-Right 3-Triangle Simultaneous Chain (29 -> 30 -> 31)
        TempleMapNodeSpec(levelID: 29, mapPosition: Vec2(748, 244), parentLevelIDs: [4]),
        TempleMapNodeSpec(levelID: 30, mapPosition: Vec2(852, 222), parentLevelIDs: [29]),
        TempleMapNodeSpec(levelID: 31, mapPosition: Vec2(956, 242), parentLevelIDs: [30])
    ]

    public static func isLevelUnlocked(
        levelID: Int,
        progress: [Int: LevelProgressRecord],
        unlockAllPractice: Bool
    ) -> Bool {
        if unlockAllPractice || levelID == 1 { return true }
        guard let node = mapNodes.first(where: { $0.levelID == levelID }) else { return true }
        if node.parentLevelIDs.isEmpty { return true }
        return node.parentLevelIDs.allSatisfy { parentID in
            progress[parentID]?.completed == true
        }
    }
}

// MARK: - Comprehensive 32-Level Topological, Mechanism & Physics-Height Verifier

public enum TempleLevelVerifier {
    public static func verifyAll() -> [LevelVerificationReport] {
        TempleLevelRegistry.allLevels.map { verify(level: $0) }
    }

    public static func verify(level: TempleLevelSpec) -> LevelVerificationReport {
        var issues: [String] = []
        let cols = TempleConstants.gridCols
        let rows = TempleConstants.gridRows

        // 1. Grid dimensions & closed stone outer border
        if level.tiles.count != cols * rows {
            issues.append("Invalid tile count \(level.tiles.count), expected \(cols * rows)")
        } else {
            for c in 0..<cols {
                if level.tile(col: c, row: 0) != .stone {
                    issues.append("Bottom border row 0 col \(c) is not solid .stone")
                    break
                }
                if level.tile(col: c, row: rows - 1) != .stone {
                    issues.append("Top border row \(rows - 1) col \(c) is not solid .stone")
                    break
                }
            }
            for r in 0..<rows {
                if level.tile(col: 0, row: r) != .stone || level.tile(col: cols - 1, row: r) != .stone {
                    issues.append("Side border at row \(r) is not solid .stone")
                    break
                }
            }
        }

        // 2. Spawns & Doors non-buried, non-lethal, clear headroom
        func checkAnchor(_ pt: Vec2, label: String, element: CharacterElement?) {
            let c = min(cols - 1, max(0, Int(pt.x / 32.0)))
            let r = min(rows - 1, max(0, Int(pt.y / 32.0)))
            let bodyTile = level.tile(col: c, row: r)
            let headTile = level.tile(col: c, row: min(rows - 1, r + 1))
            if bodyTile == .stone || headTile == .stone {
                issues.append("\(label) at (\(c), \(r)) is buried inside solid stone")
            }
            if r > 0 {
                let under = level.tile(col: c, row: r - 1)
                if under == .greenGooPool {
                    issues.append("\(label) stands directly over lethal Green Goo")
                }
                if element == .fireboy && under == .waterPool {
                    issues.append("\(label) stands directly over lethal Water Pool")
                }
                if element == .watergirl && under == .firePool {
                    issues.append("\(label) stands directly over lethal Fire Pool")
                }
            }
        }

        checkAnchor(level.fireSpawn, label: "fireSpawn", element: .fireboy)
        checkAnchor(level.waterSpawn, label: "waterSpawn", element: .watergirl)
        checkAnchor(level.fireDoor, label: "fireDoor", element: .fireboy)
        checkAnchor(level.waterDoor, label: "waterDoor", element: .watergirl)

        // 3. Gems & Category Rules
        let fireGems = level.gems.filter { $0.kind == .fireRed }.count
        let waterGems = level.gems.filter { $0.kind == .waterBlue }.count
        let greenGems = level.gems.filter { $0.kind == .greenEmerald }.count

        if level.gems.count < 2 {
            issues.append("Level has fewer than 2 gems (\(level.gems.count))")
        }
        if level.category == .greenDiamond && greenGems == 0 {
            issues.append("GreenDiamond chamber must include at least 1 greenEmerald gem")
        }
        for gem in level.gems {
            let gc = min(cols - 1, max(0, Int(gem.center.x / 32.0)))
            let gr = min(rows - 1, max(0, Int(gem.center.y / 32.0)))
            let gt = level.tile(col: gc, row: gr)
            if gt == .stone {
                issues.append("Gem \(gem.id) buried inside solid stone at (\(gc), \(gr))")
            }
        }

        // 4. Mechanism Pairing, Bounds & Unburied Trigger/Crate Integrity
        let platformIDs = Set(level.platforms.map(\.id))
        let triggerIDs = Set(level.levers.map(\.id)).union(level.buttons.map(\.id))
        var controlledPlatforms = Set<String>()

        for lev in level.levers {
            let lc = min(cols - 1, max(0, Int(lev.basePosition.x / 32.0)))
            let lr = min(rows - 1, max(0, Int(lev.basePosition.y / 32.0)))
            if level.tile(col: lc, row: lr) == .stone {
                issues.append("Lever \(lev.id) buried inside solid stone at (\(lc), \(lr))")
            }
            for pid in lev.targetPlatformIDs {
                if !platformIDs.contains(pid) {
                    issues.append("Lever \(lev.id) references unknown platform \(pid)")
                }
                controlledPlatforms.insert(pid)
            }
        }
        for btn in level.buttons {
            let bc = min(cols - 1, max(0, Int(btn.basePosition.x / 32.0)))
            let br = min(rows - 1, max(0, Int(btn.basePosition.y / 32.0)))
            if level.tile(col: bc, row: br) == .stone {
                issues.append("Button \(btn.id) buried inside solid stone at (\(bc), \(br))")
            }
            for pid in btn.targetPlatformIDs {
                if !platformIDs.contains(pid) {
                    issues.append("Button \(btn.id) references unknown platform \(pid)")
                }
                controlledPlatforms.insert(pid)
            }
        }
        for wz in level.windZones {
            for tid in wz.controlledByTriggerIDs where !triggerIDs.contains(tid) {
                issues.append("WindZone \(wz.id) references unknown trigger \(tid)")
            }
        }
        for plat in level.platforms {
            if plat.rule != .oscillateAlways && !controlledPlatforms.contains(plat.id) {
                issues.append("Platform \(plat.id) has rule \(plat.rule) but zero controlling triggers")
            }
            let minX = min(plat.closedOrigin.x, plat.openOrigin.x)
            let maxX = max(plat.closedOrigin.x, plat.openOrigin.x) + plat.size.x
            let minY = min(plat.closedOrigin.y, plat.openOrigin.y)
            let maxY = max(plat.closedOrigin.y, plat.openOrigin.y) + plat.size.y
            if minX < 0.0 || maxX > TempleConstants.logicalWidth || minY < 0.0 || maxY > TempleConstants.logicalHeight {
                issues.append("Platform \(plat.id) travel envelope exceeds playfield bounds")
            }
        }
        for crate in level.crates {
            let cc = min(cols - 1, max(0, Int(crate.initialBottomCenter.x / 32.0)))
            let cr = min(rows - 1, max(0, Int((crate.initialBottomCenter.y + 4.0) / 32.0)))
            if level.tile(col: cc, row: cr) == .stone {
                issues.append("Crate \(crate.id) buried in stone at (\(cc), \(cr))")
            }
        }

        // 5. Real-Physics Jump-Height (2 tiles=64u, or 3 tiles=96u with crate) Support-Aware BFS Reachability
        let fireReach = computeReachableCells(level: level, start: level.fireSpawn, element: .fireboy)
        let waterReach = computeReachableCells(level: level, start: level.waterSpawn, element: .watergirl)

        func cellIndex(_ pt: Vec2) -> Int {
            let c = min(cols - 1, max(0, Int(pt.x / 32.0)))
            let r = min(rows - 1, max(0, Int(pt.y / 32.0)))
            return r * cols + c
        }

        if !fireReach[cellIndex(level.fireDoor)] {
            issues.append("fireDoor is unreachable from fireSpawn")
        }
        if !waterReach[cellIndex(level.waterDoor)] {
            issues.append("waterDoor is unreachable from waterSpawn")
        }

        for gem in level.gems {
            let idx = cellIndex(gem.center)
            switch gem.kind {
            case .fireRed:
                if !fireReach[idx] {
                    issues.append("Red gem \(gem.id) unreachable by Fireboy")
                }
            case .waterBlue:
                if !waterReach[idx] {
                    issues.append("Blue gem \(gem.id) unreachable by Watergirl")
                }
            case .greenEmerald:
                if !fireReach[idx] && !waterReach[idx] {
                    issues.append("Green emerald \(gem.id) unreachable by both characters")
                }
            }
        }

        for lev in level.levers {
            let idx = cellIndex(lev.basePosition)
            if !fireReach[idx] && !waterReach[idx] {
                issues.append("Lever \(lev.id) unreachable by both characters")
            }
        }
        for btn in level.buttons {
            let idx = cellIndex(btn.basePosition)
            let crateSameRow = level.crates.contains { abs($0.initialBottomCenter.y - btn.basePosition.y) <= 64.0 }
            if !fireReach[idx] && !waterReach[idx] && !crateSameRow {
                issues.append("Button \(btn.id) unreachable by both characters and crates")
            }
        }

        let unionReachCount = (0..<(cols * rows)).filter { fireReach[$0] || waterReach[$0] }.count

        return LevelVerificationReport(
            levelID: level.id,
            title: level.title,
            category: level.category,
            passed: issues.isEmpty,
            fireGems: fireGems,
            waterGems: waterGems,
            greenGems: greenGems,
            mechanismCount: level.levers.count + level.buttons.count + level.platforms.count + level.crates.count + level.windZones.count,
            reachableAreaTiles: unionReachCount,
            issues: issues
        )
    }

    private static func computeReachableCells(
        level: TempleLevelSpec,
        start: Vec2,
        element: CharacterElement
    ) -> [Bool] {
        let cols = TempleConstants.gridCols
        let rows = TempleConstants.gridRows
        var visited = Array(repeating: false, count: cols * rows)

        var platformEnvelope = Array(repeating: false, count: cols * rows)
        for plat in level.platforms {
            let minX = min(plat.closedOrigin.x, plat.openOrigin.x)
            let maxX = max(plat.closedOrigin.x, plat.openOrigin.x) + plat.size.x
            let minY = min(plat.closedOrigin.y, plat.openOrigin.y)
            let maxY = max(plat.closedOrigin.y, plat.openOrigin.y) + plat.size.y + 64.0
            let c0 = max(0, Int(minX / 32.0))
            let c1 = min(cols - 1, Int(maxX / 32.0))
            let r0 = max(0, Int(minY / 32.0))
            let r1 = min(rows - 1, Int(maxY / 32.0))
            if c0 <= c1 && r0 <= r1 {
                for r in r0...r1 {
                    for c in c0...c1 {
                        platformEnvelope[r * cols + c] = true
                    }
                }
            }
        }

        var windEnvelope = Array(repeating: false, count: cols * rows)
        for wz in level.windZones where wz.acceleration.y > 400.0 {
            let c0 = max(0, Int(wz.rect.minX / 32.0))
            let c1 = min(cols - 1, Int(wz.rect.maxX / 32.0))
            let r0 = max(0, Int(wz.rect.minY / 32.0))
            let r1 = min(rows - 1, Int((wz.rect.maxY + 64.0) / 32.0))
            if c0 <= c1 && r0 <= r1 {
                for r in r0...r1 {
                    for c in c0...c1 {
                        windEnvelope[r * cols + c] = true
                    }
                }
            }
        }

        // Authentic physics peak jump is 84.15u (2.63 tiles -> clears 2 tiles=64u; 3 tiles=96u requires a 28u crate)
        let maxJump = level.crates.isEmpty ? 2 : 3

        func isSupport(_ c: Int, _ r: Int) -> Bool {
            guard c >= 0, c < cols, r >= 0, r < rows else { return false }
            if platformEnvelope[r * cols + c] || windEnvelope[r * cols + c] { return true }
            let t = level.tile(col: c, row: r)
            switch t {
            case .stone, .oneWayPlatform,
                 .slopeUpRight, .slopeUpLeft,
                 .halfSlopeUpRightLow, .halfSlopeUpRightHigh,
                 .halfSlopeUpLeftLow, .halfSlopeUpLeftHigh:
                return true
            case .firePool:
                return element == .fireboy
            case .waterPool:
                return element == .watergirl
            default:
                return false
            }
        }

        func canStandOrJumpFrom(_ c: Int, _ r: Int) -> Bool {
            if windEnvelope[r * cols + c] || platformEnvelope[r * cols + c] { return true }
            for k in 0...maxJump {
                let sr = r - k
                if sr < 0 { break }
                if isSupport(c, sr) || (c > 0 && isSupport(c - 1, sr)) || (c + 1 < cols && isSupport(c + 1, sr)) {
                    return true
                }
            }
            return false
        }

        func isPassable(_ c: Int, _ r: Int) -> Bool {
            guard c >= 0, c < cols, r >= 0, r < rows else { return false }
            let t = level.tile(col: c, row: r)
            if t == .stone || t == .ceilingBevelLeft || t == .ceilingBevelRight {
                return platformEnvelope[r * cols + c]
            }
            if t == .greenGooPool && !platformEnvelope[r * cols + c] { return false }
            if element == .fireboy && t == .waterPool && !platformEnvelope[r * cols + c] { return false }
            if element == .watergirl && t == .firePool && !platformEnvelope[r * cols + c] { return false }
            return true
        }

        let sc = min(cols - 1, max(0, Int(start.x / 32.0)))
        let sr = min(rows - 1, max(0, Int(start.y / 32.0)))
        var queue: [(Int, Int)] = [(sc, sr)]
        visited[sr * cols + sc] = true
        var head = 0
        let dirs = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)]

        while head < queue.count {
            let (c, r) = queue[head]
            head += 1
            for (dc, dr) in dirs {
                let nc = c + dc
                let nr = r + dr
                guard isPassable(nc, nr) else { continue }
                let idx = nr * cols + nc
                guard !visited[idx] else { continue }
                if dr > 0 && !canStandOrJumpFrom(c, r) {
                    continue
                }
                visited[idx] = true
                queue.append((nc, nr))
            }
        }

        return visited
    }
}
