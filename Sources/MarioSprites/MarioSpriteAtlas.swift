import Foundation
import MarioCore

// MARK: - Authentic 1985 NES Mario Sprite Atlas (Small 16x16, Super/Fire 16x32, 4-Phase Starman)
// Flat literal arrays for instant Swift 6 type-checking and zero per-frame heap allocation.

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

    private static let normalPalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "R": NESPalette.marioRed,
        "B": NESPalette.marioBrown,
        "S": NESPalette.marioSkin
    ]

    private static let firePalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "W": NESPalette.pureWhite,   // #FCFCFC pure white cap & tunic
        "R": NESPalette.marioRed,    // #D82800 red overalls, hair & boots (authentic 2C02 3-color sprite)
        "B": NESPalette.marioRed,    // #D82800 shared red channel on 2C02 hardware
        "S": NESPalette.marioSkin    // #FCA044 orange skin
    ]

    private static func mapSuperGridToFire(_ rows: [String]) -> [String] {
        var capRowsSeen = 0
        let total = rows.count
        return rows.enumerated().map { (y, row) in
            let hasR = row.contains("R")
            if hasR && capRowsSeen < 4 && y < 16 {
                capRowsSeen += 1
                return String(row.map { $0 == "R" ? "W" : $0 })
            }
            if y >= 13 && y <= total - 8 && hasR {
                return String(row.map { $0 == "B" ? "W" : $0 })
            }
            return row
        }
    }

    private static let starPalettes: [[Character: UInt32]] = [
        [".": NESColor.transparent, "R": NESPalette.marioSkin, "B": NESPalette.marioRed, "S": NESPalette.pureWhite],
        [".": NESColor.transparent, "R": NESPalette.pipeGreen, "B": NESPalette.pureWhite, "S": NESPalette.marioSkin],
        [".": NESColor.transparent, "R": NESPalette.marioRed, "B": NESPalette.questionOrange, "S": NESPalette.pureWhite],
        [".": NESColor.transparent, "R": NESPalette.undergroundTeal, "B": NESPalette.cloudCyan, "S": NESPalette.brickHighlight]
    ]

    private static let smallGrids: [[String]] = [
        // 0: idle
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBR......",
            "...BBBRBBRBBB...",
            "..BBBBRRRRBBBB..",
            "..SSBRSRRSBRSS..",
            "..SSSRRRRRRSSS..",
            "..SSRRRRRRRRSS..",
            "....RRR..RRR....",
            "...BBB....BBB...",
            "..BBBB....BBBB.."
        ],
        // 1: walk1
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBBBBR......",
            "...BBBBBRRBBB...",
            "..BBBBBRRRRBBSS.",
            "..SS.BRSRRRRRSS.",
            ".....RRRRRRRR...",
            "....RRRRRRRRR...",
            "...BBB...BBBB...",
            "..BBBB....BBB...",
            "..........BBBB.."
        ],
        // 2: walk2
        [
            "................",
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBR......",
            "...BBBBBRRBB....",
            "...BBBBRRRRRS...",
            "....BBRSRRRSS...",
            "....RRRRRRRR....",
            "....BBBBBBBB....",
            "....BBBBBBBB....",
            "....BBBB........"
        ],
        // 3: walk3
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "...BBBRBBRBB....",
            "..SSBBRRRRBBBB..",
            "..SSRRRRSRRBSS..",
            "...RRRRRRRRBB...",
            "...RRRRRRRRR....",
            "..BBBB..RRRR....",
            "..BBB....BBBB...",
            "..........BBBB..",
            "................"
        ],
        // 4: skid
        [
            "....RRRRR.......",
            "...RRRRRRRRR....",
            ".....SBSSBBB....",
            ".....SBSSBSB....",
            "...SSBBSSBBBS...",
            "...BBBBSSSSBB...",
            "....SSSSSSS.....",
            "....BBRRRRBB....",
            "...SSBRRRRRBB...",
            "...SSRRRRRRSS...",
            "....BRSRRRRBS...",
            "....RRRRRRRR....",
            "....RRRRRRRRBB..",
            ".....RRRRBBBB...",
            "......BBBBBB....",
            "......BBBB......"
        ],
        // 5: jump
        [
            ".............SSS",
            ".....RRRRR...SSS",
            "....RRRRRRRRRSS.",
            "....BBBSSBS..BB.",
            "...BSBSSSBS.BBB.",
            "...BSBBSSBBSSBB.",
            "...BBSSSSBBBBBB.",
            ".....SSSSSSSBBB.",
            "..BBBBBRBBRBB...",
            ".BBBBBRRRRRR....",
            "SSB..BRSRRRRR...",
            "SSS..RRRRRRRRB..",
            ".S..RRRRRRRRBBB.",
            "...RRRRRRRRBBBB.",
            "..BBBB......BBB.",
            ".BBBB..........."
        ],
        // 6: crouch
        [
            "................",
            "................",
            "................",
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            "....BBRRRRBB....",
            "...BBBRSRRRBB...",
            "..SSBRRRRRRBSS..",
            "..SSRRRRRRRRSS..",
            "...BBBBBBBBBB...",
            "...BBBB..BBBB...",
            "..BBBB....BBBB.."
        ],
        // 7: climb1
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS.SS.",
            "....BBRRRRBBBB..",
            "....BBBRRRRRSS..",
            "....BBBBRSRRR...",
            ".....RRRRRRRR...",
            ".....RRRRRRRR...",
            "......RRRRBBBB..",
            ".......BBBBBB...",
            "........BBBB....",
            "................"
        ],
        // 8: climb2
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRRRRBB.SS.",
            "....BBBRRRRRBBB.",
            "....BBBBRSRRSS..",
            ".....RRRRRRRR...",
            ".....RRRRRRRRB..",
            ".....RRRRRBBBB..",
            "......BBBBBBB...",
            "......BBBB......",
            "................"
        ],
        // 9: swim1
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBR..SSS.",
            "...BBBBRRRRBBSS.",
            "..BBBBBRSRRRBB..",
            ".BBBB.RRRRRRR...",
            ".BB..RRRRRRRR...",
            "....BBBB..RRR...",
            "...BBBB....BB...",
            "...........BBB..",
            "................"
        ],
        // 10: swim2
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBRBBB...",
            "...BBBBRRRRRSS..",
            "..BBBBBRSRRRSS..",
            "..SS..RRRRRR....",
            ".....RRRRRRRR...",
            "....BBBB..BBBB..",
            "...BBBB....BBB..",
            "................",
            "................"
        ],
        // 11: swim3
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "...BBBRBBR......",
            "..SSBBRRRRRB....",
            "..SSBBBRSRRRBB..",
            "......RRRRRRRSS.",
            ".....RRRRRRRRSS.",
            "...BBBB...BBBB..",
            "..BBBB.....BBB..",
            "................",
            "................"
        ],
        // 12: throwFire
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBRBBBB..",
            "...BBBBRRRRBBSS.",
            "..BBBBBRSRRRRSS.",
            "..SS..RRRRRRR...",
            ".....RRRRRRRR...",
            "....RRRR..RRR...",
            "...BBBB....BBB..",
            "..BBBB.....BBBB.",
            "................"
        ],
        // 13: dead
        [
            ".....RRRRR......",
            "....RRRRRRRR....",
            "...BBSSSSSSBB...",
            "..BSBSBSSBSBSB..",
            "..BSSSSSSSSSSB..",
            "...BBSSSSSSBB...",
            ".SS.BBBBBBBB.SS.",
            "SSBBBRRRRRRBBBSS",
            "SSBBBRSRRRSRBBSS",
            "..BB.RRRRRR.BB..",
            "....RRRRRRRR....",
            "...RRRR..RRRR...",
            "..BBBB....BBBB..",
            ".BBBB......BBBB.",
            ".BBB........BBB.",
            "................"
        ],
        // 14: transforming
        [
            ".....RRRRR......",
            "....RRRRRRRRR...",
            "....BBBSSBS.....",
            "...BSBSSSBS.....",
            "...BSBBSSBBSS...",
            "...BBSSSSBBBB...",
            ".....SSSSSSS....",
            "....BBRBBR......",
            "...BBBRBBRBBB...",
            "..BBBBRRRRBBBB..",
            "..SSBRSRRSBRSS..",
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
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRBBR...",
            "..BBBBBBRRBBRBB.",
            ".BBBBBBBRRRRBBBB",
            ".BBBBBBBRRRRBBBB",
            ".SSSBBBBRSRRSBSS",
            ".SSSSBBBRRRRRSSS",
            ".SSSSRRRRRRRRSSS",
            "..SSRRRRRRRRRRSS",
            "...RRRRRRRRRRRR.",
            "...RRRRRRRRRRRR.",
            "...RRRRRRRRRRRR.",
            "...RRRRR..RRRRR.",
            "...RRRRR..RRRRR.",
            "...RRRRR..RRRRR.",
            "...RRRR....RRRR.",
            "...BBBB....BBBB.",
            "..BBBBB....BBBBB",
            "..BBBBB....BBBBB",
            ".BBBBBB....BBBBB",
            ".BBBBBB....BBBBB",
            ".BBBBBB....BBBBB"
        ],
        // 1: walk1
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRRR....",
            "..BBBBBBRRRRBBB.",
            ".BBBBBBBRRRRBBSS",
            ".BBBBBBBRSRRRRSS",
            "..SSBBBBRRRRRRSS",
            "..SS.RRRRRRRRR..",
            "....RRRRRRRRRR..",
            "...RRRRRRRRRRRR.",
            "...RRRRRRRRRRRR.",
            "...RRRRRRRRRRRR.",
            "...RRRRR...RRRRR",
            "..RRRRR....RRRRR",
            "..RRRR......RRRR",
            "..BBBB......BBBB",
            ".BBBBB......BBBB",
            ".BBBBB.......BBB",
            "BBBBBB.......BBB",
            "BBBBBB.......BBB",
            ".BBBB........BBB",
            "............BBBB",
            "............BBBB"
        ],
        // 2: walk2
        [
            "................",
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRBBR...",
            "..BBBBBBRRRRBB..",
            "..BBBBBBRRRRRBS.",
            "..BBBBBRSRRRRSS.",
            "...BBBBRRRRRRSS.",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRR..RRRR..",
            "....RRRR..RRRR..",
            "....RRRR..RRRR..",
            "....BBBB..BBBB..",
            "....BBBBBBBBBB..",
            "....BBBBBBBBBB..",
            "....BBBBBBBBBB..",
            "....BBBBBBBBBB..",
            "...BBBBBBBBBB...",
            "...BBBBBBBBBB..."
        ],
        // 3: walk3
        [
            "................",
            "................",
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBRRBBRBB..",
            "..SSBBBRRRRBBBB.",
            ".SSSBBRRRRRRBBBB",
            ".SSSRRRRSRRRBBSS",
            "..SSRRRRRRRRBBSS",
            "...RRRRRRRRRRRSS",
            "...RRRRRRRRRRR..",
            "...RRRRRRRRRRR..",
            "...RRRRRRRRRRR..",
            "..RRRRR..RRRRR..",
            "..RRRR....RRRR..",
            ".RRRR.....RRRR..",
            ".BBBB......RRRR.",
            "BBBBB......BBBB.",
            "BBBB.......BBBBB",
            "BBBB........BBBB",
            ".BBB........BBBB",
            "............BBBB",
            "............BBBB"
        ],
        // 4: skid
        [
            "................",
            "................",
            ".....RRRRRRR....",
            "...RRRRRRRRRR...",
            "..RRRRRRRRRRR...",
            "....SBSSSSBBBB..",
            "....SBSSSSBSBB..",
            "..SSBBSSSBBBSBB.",
            ".SSSBBSSSBBBSBB.",
            ".BBBBSSSSSSBBB..",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRRRBB..",
            "..SSBBBBRRRRRBB.",
            ".SSSSBBRRRRRRSS.",
            ".SSSSRRRRSRRRSS.",
            "..SSRRRRRRRRR...",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...RRRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            ".....RRRRRRRRBB.",
            ".....RRRRRRRRBBB",
            "......RRRRBBBBBB",
            "......RRRRBBBBBB",
            ".......BBBBBBBBB",
            ".......BBBBBBBB.",
            "........BBBBBB..",
            "........BBBBBB..",
            "........BBBBBB..",
            "........BBBBBB.."
        ],
        // 5: jump
        [
            "............SSSS",
            "....RRRRRRR.SSSS",
            "...RRRRRRRRRRSSS",
            "...RRRRRRRRRRBBB",
            "...BBBBSSSBSBBBB",
            "..BBSBSSSSBSBBBB",
            "..BBSBBSSSBBSSBB",
            "..BBSBBSSSBBSSBB",
            "..BBBSSSSSSBBBBB",
            "...SSSSSSSSSSBBB",
            "..BBBBSSSSSSBBB.",
            ".BBBBBBRRBBRBB..",
            "BBBBBBBRRRRRR...",
            "SSSBBBBRSRRRRR..",
            "SSSS..RRRRRRRR..",
            ".SS..RRRRRRRRRR.",
            "....RRRRRRRRRRR.",
            "...RRRRRRRRRRRRB",
            "...RRRRRRRRRRRBB",
            "..RRRRR....RRRBB",
            "..RRRR......BBBB",
            ".BBBB.......BBBB",
            ".BBBB........BBB",
            "BBBB.........BBB",
            "BBBB............",
            "BBBB............",
            ".BBB............",
            "................",
            "................",
            "................",
            "................",
            "................"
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
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "...BBBBBRRRRBB..",
            "..BBBBBBRSRRRBB.",
            ".SSBBBBBRRRRRBSS",
            ".SSSRRRRRRRRRRSS",
            ".SSSRRRRRRRRRRSS",
            "..BBRRRRRRRRRBB.",
            "..BBRRRRRRRRRBB.",
            "...RRRRRRRRRRR..",
            "...RRRR...RRRR..",
            "..BBBBB...BBBBB.",
            "..BBBBB...BBBBB.",
            ".BBBBBB...BBBBBB",
            ".BBBBBB...BBBBBB",
            ".BBBBBB...BBBBBB",
            "..BBBBB...BBBBB.",
            "..BBBBB...BBBBB."
        ],
        // 7: climb1
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRRR.SS.",
            "...BBBBBRRRRRBBB",
            "...BBBBBRSRRRSSS",
            "....BBBBRRRRRRS.",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            ".....RRRRRRRRR..",
            ".....RRRRRRRRR..",
            ".....RRRRRRRR...",
            "......RRRRRRR...",
            "......RRRRBBBB..",
            ".......RRRBBBBB.",
            ".......BBBBBBBB.",
            "........BBBBBBB.",
            ".........BBBBBB.",
            ".........BBBBB..",
            "..........BBBB..",
            "................",
            "................",
            "................"
        ],
        // 8: climb2
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRRR....",
            "...BBBBBRRRR.SS.",
            "...BBBBBRSRRRBBB",
            "....BBBBRRRRRSSS",
            "....RRRRRRRRRRS.",
            "....RRRRRRRRRR..",
            "....RRRRRRRRRR..",
            ".....RRRRRRRRR..",
            ".....RRRRRRRRR..",
            ".....RRRRRRRRB..",
            ".....RRRRRRRBBB.",
            ".....RRRRRBBBBB.",
            "......RRRRBBBBB.",
            "......BBBBBBBB..",
            ".......BBBBBB...",
            ".......BBBBB....",
            "........BBBB....",
            "................",
            "................",
            "................",
            "................"
        ],
        // 9: swim1
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRBBR...",
            "..BBBBBBRRRR.SSS",
            ".BBBBBBBRSRRRBSS",
            ".BBBBB..RRRRRRBB",
            ".BBBB..RRRRRRRR.",
            "..BB...RRRRRRRR.",
            "......RRRRRRRRR.",
            ".....RRRRRRRRRR.",
            "....RRRRR..RRRR.",
            "...RRRRR....RRR.",
            "..BBBBB.....BBB.",
            "..BBBB.......BBB",
            ".BBBB........BBB",
            ".BBB..........BB",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ],
        // 10: swim2
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRBBRBB.",
            "..BBBBBBRRRRRBBS",
            ".BBBBBBBRSRRRRSS",
            "..SSS..RRRRRRRSS",
            "..SS...RRRRRRRR.",
            "......RRRRRRRRR.",
            ".....RRRRRRRRRR.",
            ".....RRRRR.RRRR.",
            "....RRRRR...RRRR",
            "...BBBBB....BBBB",
            "...BBBB......BBB",
            "..BBBB.......BBB",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ],
        // 11: swim3
        [
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "..BBBBBBRRBBR...",
            ".SSSBBBBRRRRRB..",
            ".SSSSBBBRSRRRRBB",
            "..SS....RRRRRRSS",
            ".......RRRRRRRSS",
            "......RRRRRRRRSS",
            ".....RRRRRRRRR..",
            "....RRRRR..RRRR.",
            "...RRRRR....RRRR",
            "..BBBBB.....BBBB",
            "..BBBB.......BBB",
            ".BBBB...........",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ],
        // 12: throwFire
        [
            "................",
            "................",
            "................",
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...RRRRRRRRRRR..",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBSBBSSSBBSSS.",
            "..BBBSSSSSSBBBB.",
            "...SSSSSSSSSS...",
            "....SSSSSSSS....",
            "...BBBBBRRBBRBB.",
            "..BBBBBBRRRRBBBB",
            ".BBBBBBBRSRRRBSS",
            "..SSS..RRRRRRRSS",
            "..SS...RRRRRRRSS",
            "......RRRRRRRR..",
            ".....RRRRRRRRR..",
            ".....RRRRRRRRRR.",
            "....RRRRR..RRRR.",
            "....RRRR....RRRR",
            "...RRRR.....RRRR",
            "...BBBB.....BBBB",
            "..BBBBB.....BBBB",
            "..BBBBB......BBB",
            ".BBBBBB......BBB",
            ".BBBBBB......BBB",
            ".BBBBB......BBBB",
            "..BBBB......BBBB",
            "..BBBB......BBBB"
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
            ".....RRRRRR.....",
            "....RRRRRRRR....",
            "...RRRRRRRRRR...",
            "..BBBSSSSSSBBB..",
            ".BBSBSBSSSBSBSB.",
            ".BBSSSSSSSSSSBB.",
            "..BBBSSSSSSBBB..",
            ".SS.BBBBBBBB.SS.",
            "SSSBBBRRRRRRBBSS",
            "SSBBBBRSRRSBBBSS",
            ".SBB.RRRRRR.BBS.",
            "....RRRRRRRR....",
            "....RRRRRRRR....",
            "...RRRR..RRRR...",
            "...RRRR..RRRR...",
            "..BBBB....BBBB..",
            ".BBBBB....BBBBB.",
            ".BBBB......BBBB.",
            "BBBBB......BBBBB",
            "BBBB........BBBB",
            "................",
            "................",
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
            "....RRRRRRR.....",
            "...RRRRRRRRRR...",
            "...BBBBSSSBS....",
            "..BBSBSSSSBS....",
            "..BBSBBSSSBBSS..",
            "..BBBSSSSSBBBB..",
            "....SSSSSSSSS...",
            "...BBBBRRRBBR...",
            "..BBBBBRRRBBRBB.",
            ".BBBBBBBRRRRBBBB",
            ".SSBBBBBRSRRSBSS",
            ".SSSRRRRRRRRRRSS",
            "..SSRRRRRRRRRRSS",
            "...RRRRRRRRRRRR.",
            "...RRRRR..RRRRR.",
            "...RRRR....RRRR.",
            "..BBBB......BBBB",
            "..BBBB......BBBB",
            ".BBBBBB....BBBBB",
            ".BBBBBB....BBBBB",
            ".BBBBBB....BBBBB",
            "..BBBB......BBBB",
            "..BBBB......BBBB",
            "..BBBB......BBBB"
        ]
    ]

    private static let smallNormalSprites: [PixelSprite] = smallGrids.map {
        PixelSprite.fromGrid($0, palette: normalPalette)
    }

    private static let superNormalSprites: [PixelSprite] = superGrids.map {
        PixelSprite.fromGrid($0, palette: normalPalette)
    }

    private static let fireNormalSprites: [PixelSprite] = superGrids.map {
        PixelSprite.fromGrid(mapSuperGridToFire($0), palette: firePalette)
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
            return fireNormalSprites[pIdx]
        }
    }
}
