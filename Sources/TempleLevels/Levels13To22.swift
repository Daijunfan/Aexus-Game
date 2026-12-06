import Foundation
import TempleCore

// M8 EXCLUSIVE FILE: Sources/TempleLevels/Levels13To22.swift
// Authentic Forest Temple Chambers 13–22:
// - Aligned 100% with T_M11_01_CANONICAL_32_MAP_AND_CATEGORIES.md:
//   * .standard (Hexagon):     13, 18, 19, 20, 22
//   * .greenDiamond (Diamond): 14, 15, 21
//   * .simultaneous (▽ Tri):   16, 17
// - Zero oneWayPlatform ('-'), zero hollow 1-tile cages ('#.#'), full 28-row coursed ashlar stonework,
//   45° & 26.57° carved ramps, vaulted arch brackets (']###['), recessed flush elevator pockets,
//   zero ChamberGeodesicField vertical slab leaks, and 10/10 embedded 120Hz Rank-A demoClearScript.

public enum TempleLevels13To22 {
    public static let all: [TempleLevelSpec] = [
        level13(),
        level14(),
        level15(),
        level16(),
        level17(),
        level18(),
        level19(),
        level20(),
        level21(),
        level22()
    ]

    // MARK: - Level 13: Twin Lever Aqueduct (standard)

    @inline(__always)
    private static func seg(_ input: PlayerInputBits, _ durationTicks: Int) -> ReplaySegment {
        ReplaySegment(input: input, durationTicks: durationTicks)
    }

    private static func level13() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "############\\..........................#",
            "################WWW#####FFF########....#",
            "###################################....#",
            "#......................]###[...........#",
            "#.......................###............#",
            "#.......................###............#",
            "#......................................#",
            "#........<>#####().....................#",
            "#....##############################....#",
            "#....###################################",
            "#...............]###[..]###[......]#####",
            "#................###...................#",
            "#................###...................#",
            "#......................................#",
            "#......................................#",
            "#....######FFF########WWW#########.....#",
            "##################################.....#",
            "#####[..........]###[..............#####",
            "#..................................#####",
            "#..............................#########",
            "#............................./#########",
            "#########FFF###WWW######GGG#############",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 48), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 34), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 34), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 34), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterRight], 16),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 32), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 50), seg([.fireRight, .waterLeft], 16),
            seg([.fireLeft], 16), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 34), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterLeft], 16),
            seg([.fireJump], 14), seg([], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft], 16), seg([.fireLeft, .waterLeft], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16),
            seg([.fireRight], 16), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterRight], 16),
            seg([.fireRight, .waterRight], 16), seg([.fireLeft, .waterRight], 16), seg([.waterRight, .waterJump], 14), seg([.waterRight], 18),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft, .waterRight], 16),
            seg([.fireRight, .waterRight], 16), seg([.waterLeft], 16), seg([.waterJump], 14), seg([], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([], 16), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight], 16),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireLeft], 16), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 34), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireRight, .waterRight], 16), seg([.fireLeft], 16), seg([.waterLeft], 16), seg([.fireRight, .waterRight], 16),
            seg([.fireJump], 14), seg([], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireLeft], 16), seg([], 96), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 82), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 13,
            title: "Twin Lever Aqueduct",
            subtitle: "Tiered Conduits & Dual Relay Lifts",
            category: .standard,
            parTimeA: 52.0,
            parTimeB: 84.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(144.0, 736.0),
            waterDoor: Vec2(288.0, 736.0),
            gems: [
                GemSpec(id: "l13_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l13_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l13_b2", kind: .waterBlue, center: Vec2(752.0, 286.4)),
                GemSpec(id: "l13_r2", kind: .fireRed, center: Vec2(400.0, 286.4)),
                GemSpec(id: "l13_r3", kind: .fireRed, center: Vec2(400.0, 542.4)),
                GemSpec(id: "l13_b3", kind: .waterBlue, center: Vec2(464.0, 542.4)),
                GemSpec(id: "l13_r4", kind: .fireRed, center: Vec2(448.0, 729.0)),
                GemSpec(id: "l13_b4", kind: .waterBlue, center: Vec2(560.0, 734.4))
            ],
            levers: [
                LeverSpec(id: "l13_lev_yellow", basePosition: Vec2(928.0, 256.0), color: .yellow, targetPlatformIDs: ["l13_gate_yellow"], initiallyOn: false),
                LeverSpec(id: "l13_lev_cyan", basePosition: Vec2(672.0, 480.0), color: .cyan, targetPlatformIDs: ["l13_gate_cyan"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l13_btn_p1", basePosition: Vec2(240.0, 256.0), color: .purple, targetPlatformIDs: ["l13_elev_west"]),
                PushButtonSpec(id: "l13_btn_p2", basePosition: Vec2(240.0, 480.0), color: .purple, targetPlatformIDs: ["l13_elev_west"]),
                PushButtonSpec(id: "l13_btn_o1", basePosition: Vec2(1008.0, 480.0), color: .orange, targetPlatformIDs: ["l13_elev_east"]),
                PushButtonSpec(id: "l13_btn_o2", basePosition: Vec2(1008.0, 704.0), color: .orange, targetPlatformIDs: ["l13_elev_east"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l13_gate_yellow", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(580.0, 256.0), openOrigin: Vec2(580.0, 192.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l13_elev_west", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 448.0), openOrigin: Vec2(32.0, 224.0), speed: 125.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l13_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(804.0, 480.0), openOrigin: Vec2(804.0, 416.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l13_elev_east", color: .orange, size: Vec2(128.0, 32.0), closedOrigin: Vec2(1120.0, 672.0), openOrigin: Vec2(1120.0, 448.0), speed: 125.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (28.0, 4.0), (15.0, 10.5), (29.0, 10.5), (13.0, 18.0), (30.0, 18.0), (20.5, 24.5), (6.5, 25.0)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 14: The Sunken Emerald Vault (greenDiamond)

    private static func level14() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "############\\..........................#",
            "################FFF#####WWW#######.....#",
            "##################################.....#",
            "#..................................#####",
            "#..................................#####",
            "#..............................#########",
            "#............<>#######()....../#########",
            "#....###################################",
            "#....###################################",
            "#...............]###[..................#",
            "#................###...................#",
            "#................###...................#",
            "#......................................#",
            "#.........<>###()......................#",
            "#....#################GGG#########.....#",
            "##################################.....#",
            "#####[..........]###[.]###[........#####",
            "#......................###.........#####",
            "#...............................########",
            "#............................../########",
            "#########FFF###WWW######################",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 48), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireJump], 14), seg([], 2), seg([.fireRight, .waterRight], 32), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 32), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireRight, .waterRight], 16), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 18),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 34), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterLeft], 16),
            seg([.fireLeft], 80), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireJump], 14), seg([], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .waterLeft], 16), seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 34), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireRight, .waterRight], 16), seg([.fireRight], 16),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16), seg([.waterLeft], 16),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterJump], 14), seg([], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft], 32), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 50),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 34), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireJump], 14), seg([], 2), seg([.fireLeft], 32), seg([.fireJump], 14),
            seg([], 2), seg([.fireLeft], 176), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 14,
            title: "The Sunken Emerald Vault",
            subtitle: "Twin Relay Into the Relic Sanctum",
            category: .greenDiamond,
            parTimeA: 48.0,
            parTimeB: 78.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(144.0, 704.0),
            waterDoor: Vec2(288.0, 704.0),
            gems: [
                GemSpec(id: "l14_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l14_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l14_r2", kind: .fireRed, center: Vec2(416.0, 318.4)),
                GemSpec(id: "l14_b2", kind: .waterBlue, center: Vec2(640.0, 283.2)),
                GemSpec(id: "l14_g1", kind: .greenEmerald, center: Vec2(592.0, 542.1)),
                GemSpec(id: "l14_b3", kind: .waterBlue, center: Vec2(816.0, 702.4)),
                GemSpec(id: "l14_r3", kind: .fireRed, center: Vec2(560.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l14_lev_yellow", basePosition: Vec2(928.0, 256.0), color: .yellow, targetPlatformIDs: ["l14_gate_yellow"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l14_btn_p1", basePosition: Vec2(672.0, 64.0), color: .purple, targetPlatformIDs: ["l14_gate_purple"]),
                PushButtonSpec(id: "l14_btn_p2", basePosition: Vec2(912.0, 64.0), color: .purple, targetPlatformIDs: ["l14_gate_purple"]),
                PushButtonSpec(id: "l14_btn_c1", basePosition: Vec2(240.0, 256.0), color: .cyan, targetPlatformIDs: ["l14_elev_cyan"]),
                PushButtonSpec(id: "l14_btn_c2", basePosition: Vec2(240.0, 480.0), color: .cyan, targetPlatformIDs: ["l14_elev_cyan"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l14_gate_purple", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(772.0, 64.0), openOrigin: Vec2(772.0, 0.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l14_gate_yellow", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(580.0, 256.0), openOrigin: Vec2(580.0, 192.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l14_elev_cyan", color: .cyan, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 448.0), openOrigin: Vec2(32.0, 224.0), speed: 125.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (29.0, 4.0), (14.0, 11.0), (28.0, 11.0), (18.0, 18.0), (29.0, 23.5), (6.5, 24.5)]),
            hints: [
                LevelTutorialHint(position: Vec2(592.0, 590.0), text: "CLAIM THE SACRED EMERALD TO UNSEAL DOORS")
            ],
            demoClearScript: demo
        )
    }

    // MARK: - Level 15: Emerald Gale Reliquary (greenDiamond)

    private static func level15() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[............]###[...................]#",
            "#..............###.....................#",
            "#..............###.....................#",
            "#......................................#",
            "############\\..........................#",
            "##################################.....#",
            "##################################.....#",
            "#.............]###[...]###[........#####",
            "#......................###.........#####",
            "#..............................#########",
            "#........<>####()............./#########",
            "#....###################################",
            "#....###################################",
            "#.....................]###[............#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#....######FFF####WWW####GGG#######....#",
            "###################################....#",
            "#####[.................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.......<>####().......................#",
            "##################FFF###WWW#############",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 50), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight], 16), seg([.fireRight, .waterRight], 32), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 18),
            seg([.waterRight], 16), seg([.fireRight, .waterRight], 80), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.waterLeft], 16),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft], 32),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 34), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .waterRight], 16),
            seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .waterRight], 16), seg([.fireRight], 16), seg([.fireLeft], 16),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([], 16), seg([.fireLeft], 16),
            seg([], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16), seg([.waterJump], 14), seg([], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterJump], 14), seg([], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .waterLeft], 16),
            seg([.fireJump], 14), seg([], 2), seg([.fireJump], 14), seg([], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.waterRight], 16), seg([.fireLeft, .waterRight], 16),
            seg([.fireLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 82), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight], 144), seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterRight], 16),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 18), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 18), seg([.fireLeft], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.waterJump], 14),
            seg([], 2), seg([.fireLeft], 16), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 34), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft], 16), seg([.waterLeft], 16),
            seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 34), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft], 16),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.waterLeft], 16), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 66),
            seg([], 95)
        ]

        return TempleLevelSpec(
            id: 15,
            title: "Emerald Gale Reliquary",
            subtitle: "Ancient Wind Spire & Vaulted Gem",
            category: .greenDiamond,
            parTimeA: 46.0,
            parTimeB: 76.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(144.0, 736.0),
            waterDoor: Vec2(288.0, 736.0),
            gems: [
                GemSpec(id: "l15_r1", kind: .fireRed, center: Vec2(624.0, 94.4)),
                GemSpec(id: "l15_b1", kind: .waterBlue, center: Vec2(816.0, 94.4)),
                GemSpec(id: "l15_b2", kind: .waterBlue, center: Vec2(624.0, 318.4)),
                GemSpec(id: "l15_r2", kind: .fireRed, center: Vec2(400.0, 318.4)),
                GemSpec(id: "l15_g1", kind: .greenEmerald, center: Vec2(416.0, 582.4)),
                GemSpec(id: "l15_r3", kind: .fireRed, center: Vec2(928.0, 734.4)),
                GemSpec(id: "l15_b3", kind: .waterBlue, center: Vec2(672.0, 734.4))
            ],
            levers: [
                LeverSpec(id: "l15_lev_wind", basePosition: Vec2(1008.0, 64.0), color: .cyan, targetPlatformIDs: ["l15_gate_sky"], initiallyOn: false),
                LeverSpec(id: "l15_lev_gold", basePosition: Vec2(672.0, 512.0), color: .yellow, targetPlatformIDs: ["l15_gate_gold"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l15_btn_p1", basePosition: Vec2(240.0, 288.0), color: .purple, targetPlatformIDs: ["l15_elev_west"]),
                PushButtonSpec(id: "l15_btn_p2", basePosition: Vec2(240.0, 512.0), color: .purple, targetPlatformIDs: ["l15_elev_west"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l15_elev_west", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 480.0), openOrigin: Vec2(32.0, 256.0), speed: 125.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l15_gate_gold", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(772.0, 512.0), openOrigin: Vec2(772.0, 448.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l15_gate_sky", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(516.0, 704.0), openOrigin: Vec2(516.0, 640.0), speed: 145.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [
                WindZoneSpec(id: "l15_east_gale", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 256.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: ["l15_lev_wind"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(11.5, 5.0), (29.0, 4.5), (15.5, 11.5), (29.5, 11.5), (12.5, 18.5), (20.5, 24.5), (6.5, 25.0)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 16: Mirrored Altar Synchrony (simultaneous)

    private static func level16() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[......]###[..............]###[......]#",
            "#........###................###........#",
            "#........###................###........#",
            "#........###................###........#",
            "#........###................###........#",
            "#......................................#",
            "#............./##########\\.............#",
            "#....##############################....#",
            "#....##############################....#",
            "####....]###[.....]##[.....]###[....####",
            "####...............##...............####",
            "#####..............##..............#####",
            "#####\\.............##............./#####",
            "#...]##########....##....##########[...#",
            "#....##########....##....##########....#",
            "#...............########...............#",
            "#...............########...............#",
            "#.............############.............#",
            "#............/############\\............#",
            "#....####GG##################GG####....#",
            "#....##############################....#",
            "####..............]##[..............####",
            "####...............##...............####",
            "######.............##.............######",
            "######\\............##............/######",
            "#########FFF################WWW#########",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireJump], 14), seg([], 2), seg([.fireLeft, .waterRight], 16), seg([.waterRight], 16),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.waterRight], 16), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight], 16),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterRight], 16),
            seg([.fireLeft, .waterRight], 16), seg([.fireRight, .waterRight], 16), seg([.fireLeft, .waterRight], 64), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight], 16),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 18), seg([.fireRight], 16),
            seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 34), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 18), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .waterLeft], 16),
            seg([.waterLeft], 16), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 16,
            title: "Mirrored Altar Synchrony",
            subtitle: "Symmetric Dual-Wing Ascension",
            category: .simultaneous,
            parTimeA: 42.0,
            parTimeB: 70.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(512.0, 64.0),
            waterSpawn: Vec2(768.0, 64.0),
            fireDoor: Vec2(560.0, 672.0),
            waterDoor: Vec2(720.0, 672.0),
            gems: [
                GemSpec(id: "l16_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l16_b1", kind: .waterBlue, center: Vec2(944.0, 94.4)),
                GemSpec(id: "l16_r2", kind: .fireRed, center: Vec2(240.0, 286.4)),
                GemSpec(id: "l16_b2", kind: .waterBlue, center: Vec2(1040.0, 286.4)),
                GemSpec(id: "l16_r3", kind: .fireRed, center: Vec2(288.0, 478.4)),
                GemSpec(id: "l16_b3", kind: .waterBlue, center: Vec2(992.0, 478.4)),
                GemSpec(id: "l16_r4", kind: .fireRed, center: Vec2(432.0, 670.4)),
                GemSpec(id: "l16_b4", kind: .waterBlue, center: Vec2(848.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l16_lev_west", basePosition: Vec2(384.0, 448.0), color: .orange, targetPlatformIDs: ["l16_gate_west", "l16_gate_east"], initiallyOn: false),
                LeverSpec(id: "l16_lev_east", basePosition: Vec2(896.0, 448.0), color: .orange, targetPlatformIDs: ["l16_gate_west", "l16_gate_east"], initiallyOn: false)
            ],
            buttons: [],
            platforms: [
                MovingPlatformSpec(id: "l16_gate_west", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(324.0, 640.0), openOrigin: Vec2(324.0, 576.0), speed: 150.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l16_gate_east", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(932.0, 640.0), openOrigin: Vec2(932.0, 576.0), speed: 150.0, rule: .allTriggersActive)
            ],
            crates: [],
            windZones: [],
            torches: TempleLevelBuilder.standardTorches(coords: [(13.5, 4.0), (26.5, 4.0), (7.5, 10.5), (32.5, 10.5), (10.0, 16.0), (30.0, 16.0), (20.0, 23.5)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 17: Twin Gale Convergence (simultaneous)

    private static func level17() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[......]###[..............]###[......]#",
            "#........###................###........#",
            "#........###................###........#",
            "#........###................###........#",
            "#......................................#",
            "#............./##########\\.............#",
            "#....##############################....#",
            "#....##############################....#",
            "####....]###[.....]##[.....]###[....####",
            "####...............##...............####",
            "#####..............##..............#####",
            "###############....##....###############",
            "#...]##########....##....##########[...#",
            "#...............########...............#",
            "#...............########...............#",
            "#..............##########..............#",
            "#......<>###()/##########\\<>###()......#",
            "#...################################...#",
            "#...################################...#",
            "#.................]##[.................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "#..................##..................#",
            "######GG##FFF##############WWW##GG######",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireLeft, .waterRight], 96), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireJump], 14),
            seg([], 2), seg([.waterRight], 16), seg([.fireLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft], 16),
            seg([.waterJump], 14), seg([], 2), seg([.waterJump], 14), seg([], 2),
            seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 18), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 34), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireRight], 16), seg([.waterLeft], 16),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireRight, .waterRight], 16), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireRight, .waterRight], 16),
            seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([], 16), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft], 48), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft], 32), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight], 96), seg([.fireJump], 14), seg([], 2),
            seg([.fireRight], 96), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 17,
            title: "Twin Gale Convergence",
            subtitle: "Mirrored Updrafts & Dual Sanctum Seals",
            category: .simultaneous,
            parTimeA: 40.0,
            parTimeB: 68.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(528.0, 64.0),
            waterSpawn: Vec2(752.0, 64.0),
            fireDoor: Vec2(560.0, 704.0),
            waterDoor: Vec2(720.0, 704.0),
            gems: [
                GemSpec(id: "l17_r1", kind: .fireRed, center: Vec2(368.0, 94.4)),
                GemSpec(id: "l17_b1", kind: .waterBlue, center: Vec2(912.0, 94.4)),
                GemSpec(id: "l17_r2", kind: .fireRed, center: Vec2(336.0, 382.4)),
                GemSpec(id: "l17_b2", kind: .waterBlue, center: Vec2(944.0, 382.4)),
                GemSpec(id: "l17_r3", kind: .fireRed, center: Vec2(288.0, 542.4)),
                GemSpec(id: "l17_b3", kind: .waterBlue, center: Vec2(992.0, 542.4)),
                GemSpec(id: "l17_r4", kind: .fireRed, center: Vec2(432.0, 702.4)),
                GemSpec(id: "l17_b4", kind: .waterBlue, center: Vec2(848.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l17_lev_west", basePosition: Vec2(384.0, 512.0), color: .cyan, targetPlatformIDs: ["l17_gate_west", "l17_gate_east"], initiallyOn: false),
                LeverSpec(id: "l17_lev_east", basePosition: Vec2(896.0, 512.0), color: .cyan, targetPlatformIDs: ["l17_gate_west", "l17_gate_east"], initiallyOn: false)
            ],
            buttons: [],
            platforms: [
                MovingPlatformSpec(id: "l17_gate_west", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(324.0, 672.0), openOrigin: Vec2(324.0, 608.0), speed: 150.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l17_gate_east", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(932.0, 672.0), openOrigin: Vec2(932.0, 608.0), speed: 150.0, rule: .allTriggersActive)
            ],
            crates: [],
            windZones: [
                WindZoneSpec(id: "l17_gale_west", rect: Rect2D(x: 32.0, y: 64.0, width: 96.0, height: 288.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l17_gale_east", rect: Rect2D(x: 1152.0, y: 64.0, width: 96.0, height: 288.0), acceleration: Vec2(0.0, 1780.0), color: .cyan, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(14.0, 4.5), (26.0, 4.5), (10.0, 13.0), (30.0, 13.0), (7.5, 17.5), (32.5, 17.5), (20.0, 24.5)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 18: Toxic Moat & Twin Lifts (standard)

    private static func level18() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "############\\..........................#",
            "######################GGG#########.....#",
            "##################################.....#",
            "#.....................]###[........#####",
            "#......................###.........#####",
            "#..............................#########",
            "#............................./#########",
            "#....######WWW###FFF####################",
            "#....###################################",
            "#................]###[]###[............#",
            "#.................###..................#",
            "#.................###..................#",
            "#......................................#",
            "#.........<>####().....................#",
            "#....#############################.....#",
            "##################################.....#",
            "#####[...........]###[.............#####",
            "#..................................#####",
            "#................................#######",
            "#.............................../#######",
            "#############GGGGGG#####FFF#WWW#########",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 50), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterRight], 16),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.waterLeft], 16),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 82),
            seg([.fireRight], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 16),
            seg([.waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterRight], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft], 64),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 34), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterLeft], 16), seg([.fireRight], 16), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 18), seg([.fireRight, .waterLeft], 32), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .waterRight], 16),
            seg([], 16), seg([.fireLeft], 16), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft], 16), seg([.fireRight], 32), seg([.fireJump], 14), seg([], 2),
            seg([.fireRight], 64), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14),
            seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight], 16),
            seg([.fireLeft, .waterRight], 16), seg([.fireJump], 14), seg([], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 34), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 18), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 48), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18),
            seg([.fireJump], 14), seg([], 2), seg([.fireLeft], 16), seg([], 16),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft], 16),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 34),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 34), seg([.waterRight, .waterJump], 14), seg([.waterRight], 34),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 34), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft], 16), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .waterRight], 16), seg([.fireLeft], 16), seg([], 16),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18), seg([], 16), seg([.waterLeft], 48),
            seg([.waterJump], 14), seg([], 2), seg([.waterLeft], 16), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 18), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 34), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 50), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 18), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 18), seg([.waterRight], 16), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 18,
            title: "Toxic Moat & Twin Lifts",
            subtitle: "Drawbridge Relay Over Bubbling Ooze",
            category: .standard,
            parTimeA: 50.0,
            parTimeB: 82.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(144.0, 704.0),
            waterDoor: Vec2(288.0, 704.0),
            gems: [
                GemSpec(id: "l18_r1", kind: .fireRed, center: Vec2(816.0, 94.4)),
                GemSpec(id: "l18_b1", kind: .waterBlue, center: Vec2(944.0, 94.4)),
                GemSpec(id: "l18_r2", kind: .fireRed, center: Vec2(416.0, 318.4)),
                GemSpec(id: "l18_b2", kind: .waterBlue, center: Vec2(480.0, 318.4)),
                GemSpec(id: "l18_b3", kind: .waterBlue, center: Vec2(400.0, 510.4)),
                GemSpec(id: "l18_r3", kind: .fireRed, center: Vec2(592.0, 510.4)),
                GemSpec(id: "l18_r4", kind: .fireRed, center: Vec2(912.0, 702.4)),
                GemSpec(id: "l18_b4", kind: .waterBlue, center: Vec2(560.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l18_lev_orange", basePosition: Vec2(896.0, 256.0), color: .orange, targetPlatformIDs: ["l18_gate_orange"], initiallyOn: false),
                LeverSpec(id: "l18_lev_cyan", basePosition: Vec2(688.0, 480.0), color: .cyan, targetPlatformIDs: ["l18_gate_cyan"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l18_btn_moat_w", basePosition: Vec2(336.0, 64.0), color: .yellow, targetPlatformIDs: ["l18_moat_bridge"]),
                PushButtonSpec(id: "l18_btn_moat_e", basePosition: Vec2(704.0, 64.0), color: .yellow, targetPlatformIDs: ["l18_moat_bridge"]),
                PushButtonSpec(id: "l18_btn_lift_1", basePosition: Vec2(240.0, 256.0), color: .purple, targetPlatformIDs: ["l18_elev_west"]),
                PushButtonSpec(id: "l18_btn_lift_2", basePosition: Vec2(240.0, 480.0), color: .purple, targetPlatformIDs: ["l18_elev_west"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l18_moat_bridge", color: .yellow, size: Vec2(192.0, 16.0), closedOrigin: Vec2(416.0, 16.0), openOrigin: Vec2(416.0, 48.0), speed: 130.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l18_gate_orange", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(612.0, 256.0), openOrigin: Vec2(612.0, 192.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l18_elev_west", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 448.0), openOrigin: Vec2(32.0, 224.0), speed: 125.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l18_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(772.0, 480.0), openOrigin: Vec2(772.0, 416.0), speed: 145.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [],
            torches: TempleLevelBuilder.standardTorches(coords: [(8.0, 4.0), (27.0, 4.0), (14.0, 11.0), (29.0, 11.0), (15.0, 18.0), (28.0, 23.5), (6.5, 24.5)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 19: Split Sanctum Relay (standard)

    private static func level19() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#............./##########\\.............#",
            "#....####FFF################WWW####....#",
            "#....##############################....#",
            "####..............]##[..............####",
            "####...............##...............####",
            "#####..............##..............#####",
            "#####\\.............##............./#####",
            "#...]###FFF####....##....####WWW###[...#",
            "#....##########....##....##########....#",
            "#.........]###[.########.]###[.........#",
            "#..........###..########..###..........#",
            "#..............##########..............#",
            "#............./##########\\.............#",
            "#....##############################....#",
            "#....##############################....#",
            "####...]##[###[...]##[...]###]##[...####",
            "####....###[.......##.......]###....####",
            "######.............##.............######",
            "######\\............##............/######",
            "############FFF##########WWW############",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireLeft, .waterRight], 32), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireLeft, .waterRight], 16), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.waterRight], 16), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.fireLeft, .waterRight], 16), seg([], 16), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .waterRight], 16), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16), seg([.fireRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 34), seg([.fireRight], 16),
            seg([.waterJump], 14), seg([], 2), seg([.fireRight], 16), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterLeft], 16), seg([.waterRight], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireJump], 14), seg([], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft], 16),
            seg([.fireLeft, .waterLeft], 64), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([], 16), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([], 16), seg([.waterRight], 16), seg([.fireLeft, .waterLeft], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterRight], 16), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight], 32),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 18),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 66),
            seg([], 95)
        ]

        return TempleLevelSpec(
            id: 19,
            title: "Split Sanctum Relay",
            subtitle: "Cross-Wall Switches & Partner Gates",
            category: .standard,
            parTimeA: 48.0,
            parTimeB: 80.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(544.0, 64.0),
            waterSpawn: Vec2(736.0, 64.0),
            fireDoor: Vec2(576.0, 672.0),
            waterDoor: Vec2(704.0, 672.0),
            gems: [
                GemSpec(id: "l19_r1", kind: .fireRed, center: Vec2(432.0, 94.4)),
                GemSpec(id: "l19_b1", kind: .waterBlue, center: Vec2(848.0, 94.4)),
                GemSpec(id: "l19_r2", kind: .fireRed, center: Vec2(240.0, 286.4)),
                GemSpec(id: "l19_b2", kind: .waterBlue, center: Vec2(1056.0, 286.4)),
                GemSpec(id: "l19_r3", kind: .fireRed, center: Vec2(224.0, 473.0)),
                GemSpec(id: "l19_b3", kind: .waterBlue, center: Vec2(1056.0, 473.0)),
                GemSpec(id: "l19_r4", kind: .fireRed, center: Vec2(336.0, 670.4)),
                GemSpec(id: "l19_b4", kind: .waterBlue, center: Vec2(944.0, 670.4))
            ],
            levers: [
                LeverSpec(id: "l19_lev_yellow", basePosition: Vec2(361.6, 64.0), color: .yellow, targetPlatformIDs: ["l19_gate_yellow"], initiallyOn: false),
                LeverSpec(id: "l19_lev_cyan", basePosition: Vec2(1008.0, 256.0), color: .cyan, targetPlatformIDs: ["l19_gate_cyan"], initiallyOn: false),
                LeverSpec(id: "l19_lev_purple", basePosition: Vec2(288.0, 256.0), color: .purple, targetPlatformIDs: ["l19_gate_purple"], initiallyOn: false),
                LeverSpec(id: "l19_lev_green", basePosition: Vec2(880.0, 448.0), color: .green, targetPlatformIDs: ["l19_gate_green"], initiallyOn: false)
            ],
            buttons: [],
            platforms: [
                MovingPlatformSpec(id: "l19_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(292.0, 64.0), openOrigin: Vec2(292.0, 0.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l19_gate_yellow", color: .yellow, size: Vec2(24.0, 64.0), closedOrigin: Vec2(964.0, 64.0), openOrigin: Vec2(964.0, 0.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l19_gate_green", color: .green, size: Vec2(24.0, 64.0), closedOrigin: Vec2(388.0, 256.0), openOrigin: Vec2(388.0, 192.0), speed: 150.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l19_gate_purple", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(868.0, 256.0), openOrigin: Vec2(868.0, 192.0), speed: 150.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [],
            torches: TempleLevelBuilder.standardTorches(coords: [(14.5, 4.0), (25.5, 4.0), (8.5, 10.5), (31.5, 10.5), (9.5, 16.5), (30.5, 16.5), (20.0, 23.5)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 20: The Crate Ferry (standard)

    private static func level20() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[......]###[.........................]#",
            "#........###...........................#",
            "#......................................#",
            "#......................................#",
            "############...........................#",
            "############...........................#",
            "####################WWW##FFF#######....#",
            "###################################....#",
            "#..........................]###[.......#",
            "#...........................###........#",
            "#......................................#",
            "#......................................#",
            "#....######FFF####WWW###################",
            "#....###################################",
            "#..............]###[.......]###[.......#",
            "#...............###....................#",
            "#...............###....................#",
            "#......................................#",
            "#......................................#",
            "#....####################GGG######.....#",
            "##################################.....#",
            "#####[.........]###[...............#####",
            "#..................................#####",
            "#...............................########",
            "#....................<>####()../########",
            "#########FFF###WWW######################",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 66), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight], 32), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterJump], 14), seg([], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight], 16),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireJump], 14), seg([], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft], 32), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 32), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 18),
            seg([.waterLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterRight], 16),
            seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireRight, .waterLeft], 16),
            seg([.waterJump], 14), seg([], 2), seg([.waterJump], 14), seg([], 2),
            seg([.waterJump], 14), seg([], 50), seg([.waterJump], 14), seg([], 2),
            seg([.waterJump], 14), seg([], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireLeft, .waterRight], 16), seg([.waterLeft], 16), seg([.waterRight], 64), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireLeft], 16), seg([.fireLeft, .waterLeft], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireJump], 14), seg([], 2), seg([.fireLeft], 16),
            seg([.fireLeft, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireRight, .waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 34),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireLeft, .waterRight, .waterJump], 14),
            seg([.fireLeft, .waterRight], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireLeft, .waterRight], 16),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterLeft], 16), seg([.fireRight], 16),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterLeft], 32),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 16), seg([.waterLeft], 32),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireRight, .waterLeft], 16), seg([.waterLeft], 32), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 18),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .waterLeft], 48), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft], 32),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 130), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 34), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 34), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 66), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 20,
            title: "The Crate Ferry",
            subtitle: "Carved Stone Block & Sanctum Seal",
            category: .standard,
            parTimeA: 56.0,
            parTimeB: 88.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(128.0, 736.0),
            waterDoor: Vec2(256.0, 736.0),
            gems: [
                GemSpec(id: "l20_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l20_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l20_r2", kind: .fireRed, center: Vec2(800.0, 126.4)),
                GemSpec(id: "l20_b2", kind: .waterBlue, center: Vec2(400.0, 286.4)),
                GemSpec(id: "l20_r3", kind: .fireRed, center: Vec2(400.0, 510.4)),
                GemSpec(id: "l20_b3", kind: .waterBlue, center: Vec2(624.0, 510.4)),
                GemSpec(id: "l20_r4", kind: .fireRed, center: Vec2(464.0, 697.0)),
                GemSpec(id: "l20_b4", kind: .waterBlue, center: Vec2(688.0, 702.4))
            ],
            levers: [
                LeverSpec(id: "l20_lev_cyan", basePosition: Vec2(704.0, 256.0), color: .cyan, targetPlatformIDs: ["l20_gate_cyan"], initiallyOn: false),
                LeverSpec(id: "l20_lev_wind", basePosition: Vec2(816.0, 480.0), color: .orange, targetPlatformIDs: ["l20_gate_wind"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l20_btn_y1", basePosition: Vec2(240.0, 256.0), color: .yellow, targetPlatformIDs: ["l20_elev_yellow"]),
                PushButtonSpec(id: "l20_btn_y2", basePosition: Vec2(240.0, 480.0), color: .yellow, targetPlatformIDs: ["l20_elev_yellow"]),
                PushButtonSpec(id: "l20_btn_crate", basePosition: Vec2(419.2, 672.0), color: .purple, targetPlatformIDs: ["l20_gate_altar"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l20_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(548.0, 256.0), openOrigin: Vec2(548.0, 192.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l20_elev_yellow", color: .yellow, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 448.0), openOrigin: Vec2(32.0, 224.0), speed: 125.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l20_gate_wind", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(932.0, 480.0), openOrigin: Vec2(932.0, 416.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l20_gate_altar", color: .purple, size: Vec2(24.0, 64.0), closedOrigin: Vec2(324.0, 736.0), openOrigin: Vec2(324.0, 672.0), speed: 145.0, rule: .anyTriggerActive)
            ],
            crates: [
                PushBoxSpec(id: "l20_crate_1", initialBottomCenter: Vec2(512.0, 672.0))
            ],
            windZones: [
                WindZoneSpec(id: "l20_east_wind", rect: Rect2D(x: 1120.0, y: 480.0, width: 128.0, height: 224.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: ["l20_lev_wind"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.0), (28.0, 4.5), (13.0, 10.5), (29.0, 10.5), (15.5, 17.5), (24.5, 17.5), (22.0, 23.5), (5.5, 25.0)]),
            hints: [
                LevelTutorialHint(position: Vec2(464.0, 750.0), text: "PUSH CARVED STONE BLOCK ONTO SWITCH")
            ],
            demoClearScript: demo
        )
    }

    // MARK: - Level 21: Prism Seal Reliquary (greenDiamond)

    private static func level21() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[....................................]#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#............./##########\\.............#",
            "#.....############################.....#",
            "#.....############################.....#",
            "#####..............................#####",
            "#####..............................#####",
            "#######..........................#######",
            "#######\\......................../#######",
            "#...]######FFF###......###WWW######[...#",
            "#....############......############....#",
            "#..................##..................#",
            "#..................##..................#",
            "#.................####.................#",
            "#.................####.................#",
            "#....##########..######..##########....#",
            "#....##########..######..##########....#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#.............<>########().............#",
            "#########FFF################WWW#########",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireLeft, .waterRight], 80), seg([.waterRight], 16), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 66),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireJump], 14), seg([], 2),
            seg([.waterJump], 14), seg([], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 50),
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .waterLeft], 80), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireLeft], 16), seg([.waterJump], 14),
            seg([], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterRight], 16),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterRight], 80), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.waterRight], 16),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireLeft, .waterRight], 16), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight, .waterLeft], 16), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 18), seg([.fireRight, .fireJump, .waterLeft], 14),
            seg([.fireRight, .waterLeft], 34), seg([.waterLeft], 16), seg([.fireLeft, .waterRight], 16), seg([.waterRight], 32),
            seg([], 95)
        ]

        return TempleLevelSpec(
            id: 21,
            title: "Prism Seal Reliquary",
            subtitle: "Twin Updrafts & Dual Emerald Crown",
            category: .greenDiamond,
            parTimeA: 52.0,
            parTimeB: 84.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(544.0, 96.0),
            waterSpawn: Vec2(736.0, 96.0),
            fireDoor: Vec2(544.0, 704.0),
            waterDoor: Vec2(736.0, 704.0),
            gems: [
                GemSpec(id: "l21_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l21_b1", kind: .waterBlue, center: Vec2(944.0, 94.4)),
                GemSpec(id: "l21_g1", kind: .greenEmerald, center: Vec2(640.0, 452.8)),
                GemSpec(id: "l21_r2", kind: .fireRed, center: Vec2(304.0, 505.0)),
                GemSpec(id: "l21_b2", kind: .waterBlue, center: Vec2(976.0, 505.0)),
                GemSpec(id: "l21_g2", kind: .greenEmerald, center: Vec2(640.0, 744.0))
            ],
            levers: [
                LeverSpec(id: "l21_lev_west", basePosition: Vec2(288.0, 288.0), color: .red, targetPlatformIDs: ["l21_prism_bridge_w", "l21_prism_bridge_e"], initiallyOn: false),
                LeverSpec(id: "l21_lev_east", basePosition: Vec2(992.0, 288.0), color: .blue, targetPlatformIDs: ["l21_prism_bridge_w", "l21_prism_bridge_e"], initiallyOn: false)
            ],
            buttons: [],
            platforms: [
                MovingPlatformSpec(id: "l21_prism_bridge_w", color: .yellow, size: Vec2(64.0, 16.0), closedOrigin: Vec2(480.0, 192.0), openOrigin: Vec2(480.0, 272.0), speed: 130.0, rule: .allTriggersActive),
                MovingPlatformSpec(id: "l21_prism_bridge_e", color: .yellow, size: Vec2(64.0, 16.0), closedOrigin: Vec2(736.0, 192.0), openOrigin: Vec2(736.0, 272.0), speed: 130.0, rule: .allTriggersActive)
            ],
            crates: [],
            windZones: [
                WindZoneSpec(id: "l21_wind_west", rect: Rect2D(x: 32.0, y: 64.0, width: 128.0, height: 240.0), acceleration: Vec2(0.0, 1760.0), color: .orange, controlledByTriggerIDs: []),
                WindZoneSpec(id: "l21_wind_east", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 240.0), acceleration: Vec2(0.0, 1760.0), color: .cyan, controlledByTriggerIDs: [])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(13.5, 5.0), (26.5, 5.0), (9.5, 11.5), (30.5, 11.5), (12.0, 17.5), (28.0, 17.5), (20.0, 24.0)]),
            hints: [],
            demoClearScript: demo
        )
    }

    // MARK: - Level 22: Inner Sanctum Citadel (standard)

    private static func level22() -> TempleLevelSpec {
        let ascii: [String] = [
            "########################################",
            "#[..........]###[.....................]#",
            "#............###.......................#",
            "#............###.......................#",
            "#......................................#",
            "############\\..........................#",
            "################FFF######WWW######.....#",
            "##################################.....#",
            "#...........]###[...]###[..........#####",
            "#....................###...........#####",
            "#..............................#########",
            "#............................./#########",
            "#....######WWW############GG############",
            "#....###################################",
            "#...................]###[..............#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#...............<>######().............#",
            "#....######FFF#####################....#",
            "###################################....#",
            "#####[.................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#......................................#",
            "#########FFF###WWW####GGG###############",
            "########################################"
        ]

        let demo: [ReplaySegment] = [
            seg([.fireRight, .waterRight], 48), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 16),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 32), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight], 64),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 34), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 18), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.waterRight], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.waterLeft], 16), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2),
            seg([.fireRight, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 50), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 34), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft], 16),
            seg([.fireJump], 14), seg([], 2), seg([.fireLeft, .waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireRight], 16),
            seg([.waterJump], 14), seg([], 2), seg([.waterJump], 14), seg([], 2),
            seg([.waterRight], 16), seg([.waterLeft], 16), seg([.waterRight], 16), seg([.waterLeft], 32),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterJump], 14), seg([], 34),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([], 32), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireLeft], 16), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireRight, .waterLeft], 16), seg([.fireJump], 14), seg([], 2), seg([.fireLeft, .fireJump], 14),
            seg([.fireLeft], 2), seg([.fireJump], 14), seg([], 2), seg([.fireRight], 32),
            seg([.waterRight], 16), seg([.fireLeft, .waterRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18),
            seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 18), seg([.fireLeft, .waterRight], 16), seg([.waterRight], 32),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 18),
            seg([.waterRight, .waterJump], 14), seg([.waterRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterLeft], 16), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 50), seg([.fireRight, .waterRight, .waterJump], 14),
            seg([.fireRight, .waterRight], 2), seg([.fireRight], 16), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.waterRight, .waterJump], 14), seg([.waterRight], 2),
            seg([.fireRight, .waterRight], 16), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterRight, .waterJump], 14),
            seg([.waterRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2), seg([.waterLeft, .waterJump], 14),
            seg([.waterLeft], 2), seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireJump], 14),
            seg([], 2), seg([.fireRight], 48), seg([.fireRight, .fireJump, .waterRight, .waterJump], 14), seg([.fireRight, .waterRight], 2),
            seg([.fireLeft], 16), seg([.fireRight], 16), seg([.fireRight, .fireJump, .waterLeft], 14), seg([.fireRight, .waterLeft], 2),
            seg([.fireRight, .fireJump], 14), seg([.fireRight], 2), seg([.fireRight, .fireJump, .waterRight], 14), seg([.fireRight, .waterRight], 2),
            seg([.waterLeft, .waterJump], 14), seg([.waterLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2),
            seg([.fireRight], 16), seg([.fireJump], 14), seg([], 2), seg([.fireRight], 16),
            seg([.fireLeft, .waterRight, .waterJump], 14), seg([.fireLeft, .waterRight], 2), seg([.fireJump], 14), seg([], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterRight], 16), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 66), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16),
            seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.waterLeft], 16), seg([.fireLeft, .fireJump, .waterLeft], 14),
            seg([.fireLeft, .waterLeft], 18), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14),
            seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .waterLeft], 16),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump], 14), seg([.fireLeft], 18), seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2),
            seg([.fireLeft, .fireJump, .waterLeft, .waterJump], 14), seg([.fireLeft, .waterLeft], 2), seg([.fireLeft, .fireJump, .waterLeft], 14), seg([.fireLeft, .waterLeft], 34),
            seg([.waterRight], 16), seg([], 95)
        ]

        return TempleLevelSpec(
            id: 22,
            title: "Inner Sanctum Citadel",
            subtitle: "Sweeping Stone Ramps & Wind Bastion",
            category: .standard,
            parTimeA: 54.0,
            parTimeB: 86.0,
            tiles: TempleLevelBuilder.parseASCII(ascii),
            fireSpawn: Vec2(112.0, 64.0),
            waterSpawn: Vec2(192.0, 64.0),
            fireDoor: Vec2(144.0, 736.0),
            waterDoor: Vec2(288.0, 736.0),
            gems: [
                GemSpec(id: "l22_r1", kind: .fireRed, center: Vec2(336.0, 94.4)),
                GemSpec(id: "l22_b1", kind: .waterBlue, center: Vec2(528.0, 94.4)),
                GemSpec(id: "l22_b2", kind: .waterBlue, center: Vec2(672.0, 350.4)),
                GemSpec(id: "l22_r2", kind: .fireRed, center: Vec2(400.0, 318.4)),
                GemSpec(id: "l22_b3", kind: .waterBlue, center: Vec2(400.0, 542.4)),
                GemSpec(id: "l22_r3", kind: .fireRed, center: Vec2(592.0, 542.4)),
                GemSpec(id: "l22_b4", kind: .waterBlue, center: Vec2(848.0, 734.4)),
                GemSpec(id: "l22_r4", kind: .fireRed, center: Vec2(560.0, 734.4))
            ],
            levers: [
                LeverSpec(id: "l22_lev_wind", basePosition: Vec2(960.0, 64.0), color: .orange, targetPlatformIDs: ["l22_gate_top"], initiallyOn: false),
                LeverSpec(id: "l22_lev_cyan", basePosition: Vec2(544.0, 512.0), color: .cyan, targetPlatformIDs: ["l22_gate_cyan"], initiallyOn: false)
            ],
            buttons: [
                PushButtonSpec(id: "l22_btn_p1", basePosition: Vec2(240.0, 288.0), color: .purple, targetPlatformIDs: ["l22_elev_west"]),
                PushButtonSpec(id: "l22_btn_p2", basePosition: Vec2(240.0, 512.0), color: .purple, targetPlatformIDs: ["l22_elev_west"])
            ],
            platforms: [
                MovingPlatformSpec(id: "l22_elev_west", color: .purple, size: Vec2(128.0, 32.0), closedOrigin: Vec2(32.0, 480.0), openOrigin: Vec2(32.0, 256.0), speed: 125.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l22_gate_cyan", color: .cyan, size: Vec2(24.0, 64.0), closedOrigin: Vec2(708.0, 512.0), openOrigin: Vec2(708.0, 448.0), speed: 145.0, rule: .anyTriggerActive),
                MovingPlatformSpec(id: "l22_gate_top", color: .orange, size: Vec2(24.0, 64.0), closedOrigin: Vec2(452.0, 704.0), openOrigin: Vec2(452.0, 640.0), speed: 145.0, rule: .anyTriggerActive)
            ],
            crates: [],
            windZones: [
                WindZoneSpec(id: "l22_wind_east", rect: Rect2D(x: 1120.0, y: 64.0, width: 128.0, height: 256.0), acceleration: Vec2(0.0, 1780.0), color: .orange, controlledByTriggerIDs: ["l22_lev_wind"])
            ],
            torches: TempleLevelBuilder.standardTorches(coords: [(7.0, 4.5), (27.5, 4.5), (15.0, 12.0), (29.0, 12.0), (16.0, 18.5), (21.5, 24.5), (6.5, 25.0)]),
            hints: [],
            demoClearScript: demo
        )
    }
}
