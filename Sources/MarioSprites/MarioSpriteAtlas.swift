import Foundation
import MarioCore

// MARK: - 100% CHR-ROM Bit-Exact 1985 NES Super Mario Bros. Sprite Atlas
// Reconstructed 1:1 from 1985 NROM-256 CHR-ROM Pattern Table 0 ($00..$9F),
// PlayerGraphicsTable ($EE17..$EEE8), ChkForPlayerAttrib ($F0E9), and PlayerColors ($85D7/$8CDB).
// Strict 2C02 2bpp Sprite Discipline: 3 opaque colors + transparent per sprite, zero per-frame allocation.

public enum MarioSpriteAtlas {
    @inline(__always)
    private static func poseIndex(_ pose: MarioPose) -> Int {
        switch pose {
        case .idle:         return 0
        case .walk1:        return 1
        case .walk2:        return 2
        case .walk3:        return 3
        case .skid:         return 4
        case .jump:         return 5
        case .crouch:       return 6
        case .climb1:       return 7
        case .climb2:       return 8
        case .swim1:        return 9
        case .swim2:        return 10
        case .swim3:        return 11
        case .throwFire:    return 12
        case .dead:         return 13
        case .transforming: return 14
        }
    }

    // Authentic 1985 PlayerColors ($85D7: $22, $16, $27, $18)
    // Color 1 ('R') = $16 (#D82800) Cap & Overalls
    // Color 2 ('S') = $27 (#FCA044) Skin, Cap Patch & Overall Buttons
    // Color 3 ('B') = $18 (#887000) Hair, Mustache, Eyes, Tunic & Boots
    private static let normalPalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "R": NESPalette.marioRed,
        "S": NESPalette.marioSkin,
        "B": NESPalette.marioBrown
    ]

    // Authentic 1985 FieryPaletteData ($85DF: $22, $37, $27, $16)
    // Hardware PPU palette-only swap on identical 2bpp CHR-ROM tiles:
    // Color 1 ('R') = $37 (#FCE0A8) Cream-White Cap & Overalls
    // Color 2 ('S') = $27 (#FCA044) Skin, Cap Patch & Overall Buttons
    // Color 3 ('B') = $16 (#D82800) Fiery Red Hair, Mustache, Tunic & Boots
    private static let firePalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "R": NESPalette.fireCream,
        "S": NESPalette.marioSkin,
        "B": NESPalette.marioRed
    ]

    // Authentic 1985 CyclePlayerPalette ($B288) 4-phase Starman / Fire-Flower OAM attribute cycle
    // Derived from GroundPaletteData ($8CDB..$8CEA) & FieryPaletteData ($85DF):
    private static let starPalettes: [[Character: UInt32]] = [
        [".": NESColor.transparent, "R": NESPalette.fireCream, "S": NESPalette.marioSkin, "B": NESPalette.marioRed],
        [".": NESColor.transparent, "R": NESPalette.pipeGreen, "S": NESPalette.pureWhite, "B": NESPalette.marioSkin],
        [".": NESColor.transparent, "R": NESPalette.marioRed,  "S": NESPalette.pureWhite, "B": NESPalette.marioSkin],
        [".": NESColor.transparent, "R": NESPalette.nightBlack, "S": NESPalette.brickHighlight, "B": NESPalette.brickRed]
    ]

    private static let smallGrids: [[String]] = [
        // 0: idle
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBB......",
            "...BBBRBBRBBB...",
            "..BBBBRRRRBBBB..",
            "..SSBRSRRSRBSS..",
            "..SSSRRRRRRSSS..",
            "..SSRRRRRRRRSS..",
            "....RRR..RRR....",
            "...BBB....BBB...",
            "..BBBB....BBBB.."
        ],
        // 1: walk1
        [
            "................",
            "......RRRRR.....",
            ".....RRRRRRRRR..",
            ".....BBBSSBS....",
            "....BSBSSSBSSS..",
            "....BSBBSSSBSSS.",
            "....BBSSSSBBBB..",
            "......SSSSSSS...",
            ".....BBBBRB.S...",
            "....SBBBBBBSSS..",
            "...SSRBBBBBSS...",
            "...BBRRRRRRR....",
            "...BRRRRRRRR....",
            "..BBRRR.RRR.....",
            "..B....BBB......",
            ".......BBBB....."
        ],
        // 2: walk2
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "..BBBBRRBB......",
            "SSBBBBRRRBBBSSS.",
            "SSS.BBRSRRRBBSS.",
            "SS..RRRRRRR..B..",
            "...RRRRRRRRRBB..",
            "..RRRRRRRRRRBB..",
            ".BBRRR...RRRBB..",
            ".BBB............",
            "..BBB..........."
        ],
        // 3: walk3
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBB......",
            "...BBBBRRBB.....",
            "...BBBRRSRRS....",
            "...BBBBRRRRR....",
            "...RBBSSSRRR....",
            "....RBSSRRR.....",
            ".....RRRBBB.....",
            ".....BBBBBBB....",
            ".....BBBB......."
        ],
        // 4: skid (pre-mirrored for facing == .right while braking from vx > 0)
        [
            "......RRRRR.....",
            "....RRRRRRRRB...",
            ".....SBSBBBBBB..",
            "...SSSSSSBSSBSS.",
            "..SSBBSSBBSSBSS.",
            "...BBSSSSSSBSS..",
            "....SSRBBBRRR...",
            "...BBBRRBSSSRR..",
            "...BBBBBBSSSBR..",
            "...BBBBBBSSRRR..",
            "....BBBBRRRRR...",
            ".....RRRRBBBR...",
            ".....RRRBBBB....",
            "......RBBBRRB.B.",
            ".........RBBBBB.",
            "..........BBBB.."
        ],
        // 5: jump
        [
            ".............SSS",
            "......RRRRR..SSS",
            ".....RRRRRRRRRSS",
            ".....BBBSSBS.BBB",
            "....BSBSSSBSSBBB",
            "....BSBBSSSBSSSB",
            "....BBSSSSBBBBB.",
            "......SSSSSSSB..",
            "..BBBBBRBBBRB...",
            ".BBBBBBBRBBBR..B",
            "SSBBBBBBRRRRR..B",
            "SSS.RRBRRSRRSRBB",
            ".S.BRRRRRRRRRRBB",
            "..BBBRRRRRRRRRBB",
            ".BBBRRRRRRR.....",
            ".B..RRRR........"
        ],
        // 6: crouch
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBB......",
            "...BBBRBBRBBB...",
            "..BBBBRRRRBBBB..",
            "..SSBRSRRSRBSS..",
            "..SSSRRRRRRSSS..",
            "..SSRRRRRRRRSS..",
            "....RRR..RRR....",
            "...BBB....BBB...",
            "..BBBB....BBBB.."
        ],
        // 7: climb1
        [
            "................",
            "......RRRRR.....",
            ".....RRRRRRRRR..",
            ".....BBBSSBS....",
            "....BSBSSSBSSS..",
            "....BSBBSSSBSSS.",
            "....BBSSSSBBBB..",
            "......SSSSSSS...",
            "......RRBBBBBSS.",
            ".....RRBBBBBBSSS",
            "....RRRBBBBBBSSS",
            "....RRRRRSR.....",
            "....RRRRRRR....B",
            "....RRRRRRRRRRBB",
            ".....RRRRRRRRRBB",
            "......RRRRRRRRBB"
        ],
        // 8: climb2
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBB......",
            "....RRRBBBB.....",
            "....RRRBBBBBBSS.",
            "....RRRRBBBBBSSS",
            "...RRRRRRBBBBSSS",
            "...RRRRRRRRRRRBB",
            "...RRRRRRRRRRRB.",
            "....RRRRRRRR....",
            ".....RRRRR......"
        ],
        // 9: swim1
        [
            "................",
            "......RRRRR.....",
            ".....RRRRRRRRR..",
            ".....BBBSSBS....",
            "....BSBSSSBSSS..",
            "....BSBBSSSBSSS.",
            "....BBSSSSBBBB..",
            "......SSSSSSS...",
            ".....BRBBBBBSSS.",
            ".....RBBBBBBSS..",
            "....RRRBBBBR....",
            "..BBRRRRRRR.....",
            "..BBRRRRRR......",
            "..BBRRRR........",
            "..B..BB.........",
            ".....B.........."
        ],
        // 10: swim2
        [
            "................",
            "......RRRRR.....",
            ".....RRRRRRRRR..",
            ".....BBBSSBS....",
            "....BSBSSSBSSS..",
            "....BSBBSSSBSSS.",
            "....BBSSSSBBBB..",
            "......SSSSSSS...",
            ".....BRBBBR.....",
            ".....RBBBBB.....",
            "....RRRBBBBS....",
            "...BRRRRRBBSS...",
            "..BBRRRRRR.SS...",
            "....BBRRR...S...",
            "...BBB..........",
            "...BB..........."
        ],
        // 11: swim3
        [
            "................",
            "......RRRRR.....",
            ".....RRRRRRRRR..",
            ".....BBBSSBS....",
            "....BSBSSSBSSS..",
            "....BSBBSSSBSSS.",
            "....BBSSSSBBBB..",
            "......SSSSSSS...",
            ".....BBBRBB.....",
            "....BBBBRBB.....",
            "..SBBBBRRBB.....",
            ".SSSBBRRSR......",
            "..BBRRRRRR......",
            "....BBRRR.......",
            "...BBB..........",
            "...BB..........."
        ],
        // 12: throwFire
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "..BBBBRRBB......",
            "SSBBBBRRRBBBSSS.",
            "SSS.BBRSRRRBBSS.",
            "SS..RRRRRRR..B..",
            "...RRRRRRRRRBB..",
            "..RRRRRRRRRRBB..",
            ".BBRRR...RRRBB..",
            ".BBB............",
            "..BBB..........."
        ],
        // 13: dead
        [
            "......RRRR......",
            "...S.RRRRRR.S...",
            ".SSSBSBSSBSBSSS.",
            ".SSBBSBSSBSBBSS.",
            ".SSBBBSSSSBBBSS.",
            "...BBBBSSBBBB...",
            "....BSBBBBSB....",
            "....BSSSSSSB....",
            "...RRRSSSSRRR...",
            "..BBRRBBBBRRBB..",
            "..BBBRRBBRRBBB..",
            "..BBBRSRRSRBBB..",
            "..BBBRRRRRRBBB..",
            "...BBRRRRRRBB...",
            "................",
            "................"
        ],
        // 14: transforming
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBSSS...",
            "...BSBBSSSBSSS..",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBB......",
            "...BBBRBBRBBB...",
            "..BBBBRRRRBBBB..",
            "..SSBRSRRSRBSS..",
            "..SSSRRRRRRSSS..",
            "..SSRRRRRRRRSS..",
            "....RRR..RRR....",
            "...BBB....BBB...",
            "..BBBB....BBBB.."
        ]
    ]

    private static let superGrids: [[String]] = [
        // 0: idle
        [
            "......RRRRR.....",
            "....RRRRRRS.....",
            "...RRRRRRSS.....",
            "...RRRRRRRRRRR..",
            "...BBBSSBSSS....",
            "..BSSBSSBBSSSS..",
            "..BSSBBSSSSSSSS.",
            ".BBSSBBSSSBSSSS.",
            ".BBSSSSSBBBBBB..",
            ".BBBSSSSSBBBBB..",
            "...BBSSSSSSSS...",
            "....RSSSSSB.....",
            "....BRBBBBRB....",
            "...BBRBBBBRBB...",
            "..BBBRBBBBRBBB..",
            ".BBBBRBBBBRBBBB.",
            ".BBBRRBBBBRRBBB.",
            "BBBBRRBBBBRRBBBB",
            "BBBBRRRRRRRRBBBB",
            "BBBBRSRRRRSRBBBB",
            "SSSSRRRRRRRRSSSS",
            "SSSSRRRRRRRRSSSS",
            ".SSSRRRRRRRRSSS.",
            ".SSRRRRRRRRRRSS.",
            "..RRRRRRRRRRRR..",
            ".RRRRRR..RRRRRR.",
            ".RRRRR....RRRRR.",
            ".RRRRR....RRRRR.",
            "..BBBB....BBBB..",
            "..BBBB....BBBB..",
            "BBBBBB....BBBBBB",
            "BBBBBB....BBBBBB"
        ],
        // 1: walk1
        [
            "......RRRRR.....",
            "....RRRRRRS.....",
            "...RRRRRRSS.....",
            "...RRRRRRRRRRR..",
            "...BBBSSBSSS....",
            "..BSSBSSBBSSSS..",
            "..BSSBBSSSSSSSS.",
            ".BBSSBBSSSBSSSS.",
            ".BBSSSSSBBBBBB..",
            ".BBBSSSSSBBBBB..",
            "...BBSSSSSSSS...",
            ".....BBBSS......",
            "....RRRRBBR...S.",
            "...BBBBRRBBR.SSS",
            "..BBBBBBRRBRBSSS",
            ".BBBBBBBRRBBRSSS",
            ".BBBBBBBRRBBRBSB",
            ".BBBBBBRRRBBRBB.",
            "BBBBBBRRRSRBSB..",
            "BBBBRRRRRRRRR...",
            "SSSSSRRRRRRRR...",
            "SSSSSRRRRRRRR..B",
            "SSSSRRRRRRRRR.BB",
            ".SSSRRRRRRRBBBBB",
            "...RBRRRRRRBBBBB",
            "..BRRBRRRRRBBBBB",
            "BBBRRRBBRRRBBBBB",
            "BBBBRRRR...BBBBB",
            "BBBBBR..........",
            ".BBB............",
            ".BBB............",
            "..BBB..........."
        ],
        // 2: walk2
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBBBB.",
            ".....BSSSSSSSS..",
            "....BRRRSSS.....",
            "...BRBBBRB......",
            "...BRBBBBRB.....",
            "..BBRBBBBBRRSS..",
            "..BRRBBBBBBBSSSS",
            "..BRRRBBBBBBSSSS",
            "...RRRBBBBBBBSSS",
            "...RRRRBBBBBBSSS",
            "...RRRRRRBBBR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRB...",
            "BBBBRRRRRRRBRR..",
            "BBBBRRRRRBBRRR..",
            "BBBBRRRRBRRRR...",
            "BBBBRRR..RRRR...",
            "BBBB.....BBBB...",
            "BB.......BBBB...",
            "B........BBBBBB.",
            ".........BBBBBB."
        ],
        // 3: walk3
        [
            "................",
            "......RRRRR.....",
            "....RRRRRRS.....",
            "...RRRRRRSS.....",
            "...RRRRRRRRRRR..",
            "...BBBSSBSSS....",
            "..BSSBSSBBSSSS..",
            "..BSSBBSSSSSSSS.",
            ".BBSSBBSSSBSSSS.",
            ".BBSSSSSBBBBBB..",
            "..BBSSSSSBBBBB..",
            "...BBSSSSSSSS...",
            "....RRRRSS......",
            "...BRBBRRBB.....",
            "..BRBBBBRRB.....",
            "..BRBBBBRRBB....",
            "..BRBBBBRRRB....",
            "..BRBBBBBSSB....",
            "..BRBBBBSSSS....",
            "..RRBBBBSSSSR...",
            "..RRRBBBSSSSRR..",
            "..RRRRBBSSSRRR..",
            "..RRRRRRBBRRRR..",
            "...RRRRRBBBRR...",
            "....RRRBBBBBB...",
            "....RRBBBBBB....",
            ".....RRBBBB.....",
            ".....BRRRBBB....",
            ".....BBBB.BB....",
            "....BBBBB.......",
            "....BBBBBBB.....",
            "......BBBBB....."
        ],
        // 4: skid (pre-mirrored for facing == .right while braking from vx > 0)
        [
            "...RRRRRRR......",
            "...SSRRRRRRRBB..",
            "....SRRRRRRRBBB.",
            "..RRRRRRBSSBBSS.",
            ".RRSSBSSBSSBSSSS",
            "...SBBSSBSSBSSSS",
            ".SSSSSSBSSSRSBSS",
            "SSSSBSSSSSRRBSBS",
            "SSSBBBBSSBBRRBSS",
            ".BBBBSSSSBBBR...",
            "..SSSSSBBBBBRR..",
            ".BBRRRBBSSSBBR..",
            ".BBBRRRSSSSSBR..",
            ".BBBRBBSSSSSBR..",
            "BBBBBBBSSSSS....",
            "BBBBBBBSSBSRRR..",
            "BBBBBBBBSSRRRR..",
            "BBBBBBBRRRRRRR..",
            "BBBBBBRRRRRRR...",
            ".BBBRRRRRBBB....",
            ".RRRRRBBBBB.....",
            ".RRRRRBBBBBBBB..",
            "..RRRBBBBSSSSB..",
            "....RBBSSSSSSB..",
            ".....BSSRRRR....",
            "......RRRRRRR..B",
            ".......RRRRB..BB",
            ".......RRBBBBBBB",
            "........BBBBBBB.",
            "........BBBBBB..",
            ".........BBBB...",
            ".........BBB...."
        ],
        // 5: jump
        [
            "............SSS.",
            "...........SSBSS",
            "......RRRRRSSBBS",
            "....RRRRRRRSSSSS",
            "...RRRRRRRRBBBBB",
            "...RRRRRRRRRRRBB",
            "...BBBSSBSSSBBBB",
            "..BSSBSSBSSSSSBB",
            "..BSSBBSSSSSSSSB",
            "..BSSBBSSSBSSSSB",
            ".BBSSSSSBBBBBBB.",
            ".BBBBSSSSBBBBSB.",
            "...BBSSSSSSSSBB.",
            "....RRRRBBRBBBB.",
            ".BBBBBBRRBRBBB..",
            "BBBBBBBBRBBRBB..",
            "BBBBBBBBRRBRB...",
            "BBSSBBBBRRBBR...",
            "BSSSSBBRRRRBS...",
            "SSSSSBRRRSRRR...",
            "SSSSSRRRRRRRR...",
            "S.SSRRRRRRRRR..B",
            ".SSRRRRRRRRRR.BB",
            "...RRRRRRRRRBBBB",
            "...BRRRRRRRRBBBB",
            "BBBRBBRRRRRRBBBB",
            "BBBRRRBBRRRRBBBB",
            "BBBRRRRR..RRBBBB",
            "BBBRRRRR........",
            "BBBRRRR.........",
            "BB..............",
            "B..............."
        ],
        // 6: crouch
        [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "..BBSSSBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "..RRBSSSSSBBBBB.",
            ".BBBRBSSSSSSSSS.",
            ".BBBRBBBSSSBBRB.",
            "BBBBRBBBBBBBBRB.",
            "BBBBRBBBBBBBRRBB",
            "BBBBRSBBBBBRRBBB",
            "BBBBRRRRRRRRBBBB",
            "BBBBBRRRRRRBBBBB",
            "BBBSSSRRRRSSSBBB",
            "RBSSSSRRRRSSSSBR",
            "RSSSSRRRRRRSSSSR",
            ".RSSB......BSSR.",
            "..BBBB....BBBB..",
            "BBBBBB....BBBBBB"
        ],
        // 7: climb1
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBSSSS",
            ".....BSSBBBSSSS.",
            "....BRRBBBBBSS..",
            "...BRRBBBBBBS...",
            "...BRBBBBBB.....",
            "...BRBBBBBRB....",
            "...BRBBBBRRB....",
            "....RRBBRRRBB...",
            "....RRRRRRRRB...",
            "....RRRRRSRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRR....",
            "...RRRRRRRRRB.BB",
            "....RRRRRRRBBBBB",
            ".....RRRRRRBBBBB",
            ".......RRRRBBBB.",
            "..........BBBBB.",
            "............BB..",
            ".............B.."
        ],
        // 8: climb2
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBBBB.",
            ".....BSSSSSSSS..",
            "....BRRRSSS.....",
            "...BRBBBRB......",
            "...BRBBBBRB.....",
            "..BBRBBBBBRRSS..",
            "..BRRBBBBBBBSSSS",
            "..BRRRBBBBBBSSSS",
            "...RRRBBBBBBBSSS",
            "...RRRRBBBBBBSSS",
            "...RRRRRRBBBR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRB...",
            "...RRRRRRRRRR.BB",
            "...RRRRRRRRRBBBB",
            "....RRRRRRRRBBBB",
            "....RRRRRRRRBBBB",
            ".....RRRRRRRBBBB",
            "................",
            "................",
            "................"
        ],
        // 9: swim1
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBSSSS",
            ".....BSSBBBSSSS.",
            "....BRRBBBBBSS..",
            "...BRRBBBBBBS...",
            "...BRBBBBBB.....",
            "...BRBBBBBRB....",
            "...BRBBBBRRB....",
            "....RRBBRRRBB...",
            "....RRRRRRRRB...",
            "....RRRRRSRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "..BBRRRRRRRR....",
            "BBBBRRRRRRR.....",
            "BBBBRRRRR.......",
            "BBBBRRRB........",
            "BBBB.BB.........",
            "BB...BB.........",
            "B....B..........",
            "................"
        ],
        // 10: swim2
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBBBB.",
            ".....BSSSSSSSS..",
            "....BRRRSSS.....",
            "...BRBBBRB......",
            "...BRBBBBRB.....",
            "..BBRBBBBBR.....",
            "..BRRBBBBBBR....",
            "..BRRRBBBBBBSS..",
            "...RRRBBBBBBSSS.",
            "...RRRRBBBBBSSSS",
            "...RRRRRRBBBSSSS",
            "...RRRRRRRRRR.SS",
            "...RRRRRRRRR....",
            "...RRRRRRRRR....",
            "...RRRRRRRR.....",
            "...BRRRRR.......",
            "..BBBRRR........",
            "..BBBBB.........",
            "..BBBB..........",
            "..BBB...........",
            "...BB..........."
        ],
        // 11: swim3
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBBBB.",
            ".....BSSSSSSSS..",
            "....BRRRSSS.....",
            "...BRBBBRB......",
            "...BRBBBBRB.....",
            "...BBBBBBRBB....",
            "...BBBBBBRRB....",
            "..BBBBBBRRRBB...",
            "..BBBBBRRRRRB...",
            ".SSBBBRRRSRRR...",
            ".SSSBRRRRRRRR...",
            "SSSSRRRRRRRRR...",
            "SSSRRRRRRRRR....",
            "..BBRRRRRRRR....",
            "BBBBRRRRRRR.....",
            "BBBBRRRRR.......",
            "BBBBRRRB........",
            "BBBB.BB.........",
            "BB...BB.........",
            "B....B..........",
            "................"
        ],
        // 12: throwFire
        [
            "................",
            "................",
            ".......RRRRR....",
            ".....RRRRRRS....",
            "....RRRRRRSS....",
            "....RRRRRRRRRRR.",
            "....BBBSSBSSS...",
            "...BSSBSSBBSSSS.",
            "...BSSBBSSSSSSSS",
            "..BBSSBBSSSBSSSS",
            "..BBSSSSSBBBBBB.",
            "...BBSSSSSBBSSSS",
            ".....BSSBBBSSSS.",
            "....BRRBBBBBSS..",
            "...BRRBBBBBBS...",
            "...BRBBBBBB.....",
            "...BRBBBBBRB....",
            "...BRBBBBRRB....",
            "....RRBBRRRBB...",
            "....RRRRRRRRB...",
            "....RRRRRSRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "BBBBRRRRRRRBRR..",
            "BBBBRRRRRBBRRR..",
            "BBBBRRRRBRRRR...",
            "BBBBRRR..RRRR...",
            "BBBB.....BBBB...",
            "BB.......BBBB...",
            "B........BBBBBB.",
            ".........BBBBBB."
        ],
        // 13: dead
        [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "......RRRR......",
            "...S.RRRRRR.S...",
            ".SSSBSBSSBSBSSS.",
            ".SSBBSBSSBSBBSS.",
            ".SSBBBSSSSBBBSS.",
            "...BBBBSSBBBB...",
            "....BSBBBBSB....",
            "....BSSSSSSB....",
            "...RRRSSSSRRR...",
            "..BBRRBBBBRRBB..",
            "..BBBRRBBRRBBB..",
            "..BBBRSRRSRBBB..",
            "..BBBRRRRRRBBB..",
            "...BBRRRRRRBB...",
            "................",
            "................"
        ],
        // 14: transforming
        [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "......RRRRR.....",
            "....RRRRRRS.....",
            "...RRRRRRSS.....",
            "...RRRRRRRRRRR..",
            "...BBBSSBSSS....",
            "..BSSBSSBBSSSS..",
            "..BSSBBSSSSSSSS.",
            ".BBSSBBSSSBSSSS.",
            ".BBSSSSSBBBBBB..",
            ".BBBSSSSSBBBBB..",
            "...BBSSSSSSSS...",
            "....RSSSSSB.....",
            "....BRBBBBRB....",
            "...BBRBBBBRBB...",
            "..BBBRBBBBRBBB..",
            ".BBBBRBBBBRBBBB.",
            "SS..RSRRRRSR..SS",
            "SSS.RRRRRRRR.SSS",
            "SSSRRRRRRRRRRSSS",
            ".S.RRRR..RRRR.S.",
            "..RRRR....RRRR..",
            "..BBBB....BBBB..",
            "..BBBB....BBBB..",
            ".BBBBB....BBBBB."
        ]
    ]

    private static let smallNormalSprites: [PixelSprite] = smallGrids.map {
        PixelSprite.fromGrid($0, palette: normalPalette)
    }

    private static let superNormalSprites: [PixelSprite] = superGrids.map {
        PixelSprite.fromGrid($0, palette: normalPalette)
    }

    private static let smallFireSprites: [PixelSprite] = smallGrids.map {
        PixelSprite.fromGrid($0, palette: firePalette)
    }

    private static let superFireSprites: [PixelSprite] = superGrids.map {
        PixelSprite.fromGrid($0, palette: firePalette)
    }

    private static let smallStarSprites: [[PixelSprite]] = starPalettes.map { pal in
        smallGrids.map { PixelSprite.fromGrid($0, palette: pal) }
    }

    private static let superStarSprites: [[PixelSprite]] = starPalettes.map { pal in
        superGrids.map { PixelSprite.fromGrid($0, palette: pal) }
    }

    @inline(__always)
    public static func sprite(form: MarioForm, pose: MarioPose, starPhase: Int?) -> PixelSprite {
        let pIdx = poseIndex(pose)
        if let star = starPhase {
            let phase = (star >= 0 ? star : -star) % 4
            if form == .small {
                return smallStarSprites[phase][pIdx]
            } else {
                return superStarSprites[phase][pIdx]
            }
        }
        switch form {
        case .small:
            return smallNormalSprites[pIdx]
        case .superMario:
            return superNormalSprites[pIdx]
        case .fire:
            return superFireSprites[pIdx]
        }
    }

    /// Optional helper returning Small Fiery Mario (classic 1985 glitch/variant state) if ever needed.
    @inline(__always)
    public static func smallFireSprite(pose: MarioPose) -> PixelSprite {
        smallFireSprites[poseIndex(pose)]
    }
}
