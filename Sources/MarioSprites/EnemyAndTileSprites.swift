import Foundation
import MarioCore

// MARK: - Authentic 1985 NES Enemy, Tile, Item, Projectile, Scenery & Flag Sprite Atlas
// Pre-baked at static initialization for 100% zero per-frame heap allocation.

public enum EnemyAndTileSprites {

    // MARK: - Shared Master Character Palette
    private static let basePalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "K": NESPalette.nightBlack,       // #000000
        "W": NESPalette.pureWhite,        // #FCFCFC
        "R": NESPalette.marioRed,         // #D82800
        "B": NESPalette.marioBrown,       // #887000
        "S": NESPalette.marioSkin,        // #FCA044
        "C": NESPalette.fireCream,        // #FCE0A8
        "G": NESPalette.pipeGreen,        // #00A800
        "L": NESPalette.pipeLightGreen,   // #80D010
        "D": NESPalette.darkGreen,        // #005800
        "F": NESPalette.forestGreen,      // #007800
        "M": NESPalette.brickRed,         // #C84C0C
        "H": NESPalette.brickHighlight,   // #FCBCB0
        "O": NESPalette.questionOrange,   // #E45C10
        "Z": NESPalette.questionBronze,   // #AC7C00
        "T": NESPalette.undergroundTeal,  // #008888
        "Y": NESPalette.undergroundCyan,  // #BCFCFC
        "N": NESPalette.undergroundNavy,  // #004058
        "A": NESPalette.castleGrey,       // #747474
        "E": NESPalette.castleSilver,     // #BCBCBC
        "U": NESPalette.cloudCyan,        // #3CBCFC
        "J": NESPalette.royalBlue,        // #0058F8
        "I": NESPalette.beetleNavy,       // #0000BC
        "P": NESPalette.coralPink,        // #F85898
        "V": NESPalette.crimson,          // #E40058
        "Q": NESPalette.seafoamGreen      // #B8F8B8
    ]

    private static func themedPalette(
        base: Character = "M",
        highlight: Character = "H",
        shadow: Character = "K",
        for theme: LevelTheme
    ) -> [Character: UInt32] {
        var pal = basePalette
        switch theme {
        case .overworld, .overworldNight, .athletic, .athleticNight:
            pal[base] = NESPalette.brickRed
            pal[highlight] = NESPalette.brickHighlight
            pal[shadow] = NESPalette.nightBlack
        case .underground:
            pal[base] = NESPalette.royalBlue         // #0058F8 authentic blue-cyan brick
            pal[highlight] = NESPalette.cloudCyan    // #3CBCFC crisp cyan highlight
            pal[shadow] = NESPalette.nightBlack      // #000000 mortar
        case .castle:
            pal[base] = NESPalette.castleGrey
            pal[highlight] = NESPalette.castleSilver
            pal[shadow] = NESPalette.nightBlack
        case .snow, .snowNight:
            pal[base] = NESPalette.castleSilver
            pal[highlight] = NESPalette.pureWhite
            pal[shadow] = NESPalette.castleGrey
        case .underwater:
            pal[base] = NESPalette.pipeGreen
            pal[highlight] = NESPalette.seafoamGreen
            pal[shadow] = NESPalette.nightBlack
        }
        return pal
    }

    // MARK: - 16x16 Canonical Tile Grids

    private static let groundGrid: [String] = [
        "KHHHHHHHHKHHHHHK",
        "HMMMMMMMMHMMMMMH",
        "HMMMMMMMMHMMMMMH",
        "HMMMMMMMMHMMMMMH",
        "HMMMMMMMMKMMMMMK",
        "HMMMMMMMKKKKKKKK",
        "HMMMMMMKKHHHHHHH",
        "KMMMMMKKHMMMMMMH",
        "KKKKKKKKHMMMMMMH",
        "HHHHHHHKHMMMMMMK",
        "HMMMMMMHKMMMMMKK",
        "HMMMMMMMKKKKKKKK",
        "HMMMMMMMKKHHHHHK",
        "HMMMMMMMKHMMMMMH",
        "KMMMMMMMKKMMMMMK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let brickGrid: [String] = [
        "HHHHHHHHHHHHHHHH",
        "MMMKKMMMMMMMKKMM",
        "MMMKKMMMMMMMKKMM",
        "KKKKKKKKKKKKKKKK",
        "MMMMMMMKKMMMMMMM",
        "MMMMMMMKKMMMMMMM",
        "MMMMMMMKKMMMMMMM",
        "KKKKKKKKKKKKKKKK",
        "MMMKKMMMMMMMKKMM",
        "MMMKKMMMMMMMKKMM",
        "MMMKKMMMMMMMKKMM",
        "KKKKKKKKKKKKKKKK",
        "MMMMMMMKKMMMMMMM",
        "MMMMMMMKKMMMMMMM",
        "MMMMMMMKKMMMMMMM",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleBrickGrid: [String] = [
        "EEEEEEEEEEEEEEEE",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "KKKKKKKKKKKKKKKK",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleBattlementGrid: [String] = [
        "KKKK....KKKK....",
        "EAAK....EAAK....",
        "EAAK....EAAK....",
        "EAAK....EAAK....",
        "EAAKKKKKEAAKKKKK",
        "EEEEEEEEEEEEEEEE",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "KKKKKKKKKKKKKKKK",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleWindowLeftGrid: [String] = [
        "EEEEEEEEEEEEEEEE",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "AAAAAAAAKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleWindowRightGrid: [String] = [
        "EEEEEEEEEEEEEEEE",
        "AAAKKAAAAAAAKKAA",
        "AAAKKAAAAAAAKKAA",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKAAAAAAAA",
        "KKKKKKKKKKKKKKKK",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "AAAAAAAKKAAAAAAA",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleDoorTopGrid: [String] = [
        "EEEEEEEEEEEEEEEE",
        "AAAKKAAAAAAAKKAA",
        "AAAKKKKKKKKAKKAA",
        "AAKKKKKKKKKKAAAA",
        "AKKKKKKKKKKKKAAA",
        "KKKKKKKKKKKKKKAA",
        "KKKKKKKKKKKKKKAA",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleDoorBottomGrid: [String] = Array(repeating: "KKKKKKKKKKKKKKKK", count: 16)

    private static let hardBlockGrid: [String] = [
        "KHHHHHHHHHHHHHHK",
        "HHHHHHHHHHHHHHKK",
        "HHMMMMMMMMMMMMKK",
        "HHMKMMMMMMMMKMKK",
        "HHMMKMMMMMMKMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMMMMMMMMMMMKK",
        "HHMMKMMMMMMKMMKK",
        "HHMKMMMMMMMMKMKK",
        "HHKKKKKKKKKKKKKK",
        "HKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let questionGrid: [String] = [
        ".HHHHHHHHHHHHHH.",
        "HSSSSSSSSSSSSSSK",
        "HSKSSSSSSSSSSKSK",
        "HSSSSMMMMMSSSSSK",
        "HSSSMMHHHMMSSSSK",
        "HSSSMHKSSMMSSSSK",
        "HSSSSSSSMHMSSSSK",
        "HSSSSSSMMHMSSSSK",
        "HSSSSSSMMKSSSSSK",
        "HSSSSSSSKKSSSSSK",
        "HSSSSSSMMSSSSSSK",
        "HSSSSSSMMKSSSSSK",
        "HSKSSSSSKKSSSKSK",
        "HSSSSSSSSSSSSSSK",
        "HKKKKKKKKKKKKKKK",
        ".KKKKKKKKKKKKKK."
    ]

    private static let usedBlockGrid: [String] = [
        ".KKKKKKKKKKKKKK.",
        "KZZZZZZZZZZZZZZK",
        "KZKZZZZZZZZZZKZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZZZZZZZZZZZZZZK",
        "KZKZZZZZZZZZZKZK",
        "KZZZZZZZZZZZZZZK",
        ".KKKKKKKKKKKKKK."
    ]

    private static let pipeTopLeftGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KLLLLLLLLLLLLLLL",
        "KLLLGGGGGGGGGGGG",
        "KLLLGGGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KLLLLLGGGGGGGGGG",
        "KKKKKKKKKKKKKKKK",
        "..KLLLLLGGGGGGGG",
        "..KLLLLLGGGGGGGG"
    ]

    private static let pipeTopRightGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "LLLLLLLLLLLGGGGK",
        "GGGGGGGGGGLGGDGK",
        "GGGGGGGGGGLGGDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "GGGGGGGGGLGGDDGK",
        "KKKKKKKKKKKKKKKK",
        "GGGGGGGLGGDDGK..",
        "GGGGGGGLGGDDGK.."
    ]

    private static let pipeBodyLeftGrid: [String] = Array(repeating: "..KLLLLLGGGGGGGG", count: 16)
    private static let pipeBodyRightGrid: [String] = Array(repeating: "GGGGGGGLGGDDGK..", count: 16)

    private static let sidePipeTopLeftGrid: [String] = [
        "KKKKKKKKKKKKKK..",
        "KLLLLLLLLLLLLK..",
        "KLLLLLLLLLLLLKKK",
        "KLLLGGGGGGGGGLGK",
        "KLLLGGGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KLLLLLGGGGGGGLGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK"
    ]

    private static let sidePipeTopRightGrid: [String] = [
        "................",
        "................",
        "KKKKKKKKKKKKKKKK",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "LLLLLLLLLLLLLLLL",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG"
    ]

    private static let sidePipeBottomLeftGrid: [String] = [
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGGGGGGGGGGGK",
        "KGGGGDDDDDDDDDGK",
        "KGGGGDDDDDDDDDGK",
        "KGGGGDDDDDDDDDGK",
        "KGGGGGGGGGGGGDGK",
        "KGGGGGGGGGGGGDGK",
        "KDDDDDDDDDDDDDGK",
        "KDDDDDDDDDDDDKKK",
        "KGGGGGGGGGGGGK..",
        "KKKKKKKKKKKKKK..",
        "................"
    ]

    private static let sidePipeBottomRightGrid: [String] = [
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "DDDDDDDDDDDDDDDD",
        "DDDDDDDDDDDDDDDD",
        "GGGGGGGGGGGGGGGG",
        "DDDDDDDDDDDDDDDD",
        "DDDDDDDDDDDDDDDD",
        "DDDDDDDDDDDDDDDD",
        "KKKKKKKKKKKKKKKK",
        "................",
        "................",
        "................"
    ]

    private static let flagpoleTopGrid: [String] = [
        "................",
        "................",
        "................",
        "................",
        ".....KKKKKK.....",
        "...KKLLLLLLKK...",
        "..KLLWWLLLLGGK..",
        "..KLWWWLLLLGGK..",
        "..KLLLLLLLLGGK..",
        "..KLLGGGGGGGGK..",
        "...KKGGGGGGKK...",
        ".....KKKKKK.....",
        ".......KLK......",
        ".......KLK......",
        ".......KLK......",
        ".......KLK......"
    ]

    private static let flagpoleShaftGrid: [String] = Array(repeating: ".......KLG......", count: 16)

    private static let bridgeGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KSSSKSSSKSSSKSSK",
        "KSSSKSSSKSSSKSSK",
        "KMMMKMMMKMMMKMMK",
        "KKKKKKKKKKKKKKKK",
        ".KK..KK..KK..KK.",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let bridgeRailGrid: [String] = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".......KK.......",
        "......KWWK......",
        ".....KWWWWK.....",
        "...KKWWKKWWKK...",
        ".KKWWKKWWKKWWKK.",
        "KWWKK..WW..KKWWK",
        "KKK....WW....KKK",
        ".......WW.......",
        ".......WW......."
    ]

    private static let bowserBridgeGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KRRWWWRRKRRWWWRK",
        "KRRRRRRRKRRRRRRK",
        "KRRRRRRRKRRRRRRK",
        "KMMMMMMMKMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "..KKKK....KKKK..",
        "..KAAK....KAAK..",
        "...KK......KK...",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let bridgeChainGrid: [String] = [
        "............KKK.",
        "...........KWWWK",
        "..........KWKKWK",
        ".........KWWKKWK",
        "........KWKKWWK.",
        ".......KWWKKK...",
        "......KWKKWK....",
        ".....KWWKKWK....",
        "....KWKKWWK.....",
        "...KWWKKK.......",
        "..KWKKWK........",
        ".KWWKKWK........",
        "KWKKWWK.........",
        "WWKKK...........",
        "KK..............",
        "................"
    ]

    private static let axeFramesGrids: [[String]] = [
        [
            ".....KKKKKK.....",
            "...KKSSSSSSKK...",
            "..KSSWWWWSSSSK..",
            ".KSSWWSSSSSSSSK.",
            ".KSSSKKKKSSSSSK.",
            ".KSSKBBBBKSSSSK.",
            "..KK..KBBKSSSSK.",
            "......KBBKSSSK..",
            ".....KBBBBKKK...",
            ".....KBBK.......",
            "....KBBK........",
            "....KBBK........",
            "...KBBBBK.......",
            "...KBBBBK.......",
            "...KKKKKK.......",
            "................"
        ],
        [
            ".....KKKKKK.....",
            "...KKOOOOOOKK...",
            "..KOOWWWWOOOOK..",
            ".KOOWWOOOOOOOOK.",
            ".KOOOKKKKOOOOOK.",
            ".KOOKBBBBKOOOOK.",
            "..KK..KBBKOOOOK.",
            "......KBBKOOOK..",
            ".....KBBBBKKK...",
            ".....KBBK.......",
            "....KBBK........",
            "....KBBK........",
            "...KBBBBK.......",
            "...KBBBBK.......",
            "...KKKKKK.......",
            "................"
        ]
    ]

    private static let lavaTopGrids: [[String]] = [
        [
            "................",
            "................",
            "..WWW......WWW..",
            ".WSSSW....WSSSW.",
            "WSSSSSW..WSSSSSW",
            "RRRRRRRWWRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRWWWRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRWWWR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR"
        ],
        [
            "................",
            "................",
            "......WWW......W",
            ".....WSSSW....WS",
            "W...WSSSSSW..WSS",
            "RWWRRRRRRRRWWRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRWWWRRRR",
            "RRRRRRRRRRRRRRRR",
            "RWWWRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR"
        ]
    ]

    private static let lavaBodyGrid: [String] = [
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRWWWRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRWWWRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRWWWRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRWWWR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR"
    ]

    private static let underwaterGroundGrid: [String] = [
        "KQQQQQQQQKQQQQQK",
        "QGGGGGGGGQGGGGGQ",
        "QGGGGGGGGQGGGGGQ",
        "QGGGGGGGGKGGGGGK",
        "QGGGGGGGKKKKKKKK",
        "QGGGGGGKKQQQQQQQ",
        "KGGGGGKKQGGGGGGQ",
        "KKKKKKKKQGGGGGGQ",
        "QQQQQQQKQGGGGGGK",
        "QGGGGGGQKGGGGGKK",
        "QGGGGGGGKKKKKKKK",
        "QGGGGGGGKKQQQQQK",
        "QGGGGGGGKHGGGGGQ",
        "KGGGGGGGKKGGGGGK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let coralGrid: [String] = [
        "..KKK......KKK..",
        ".KPPPK....KPPPK.",
        ".KPWPK.KK.KPWPK.",
        ".KPPPKKPPKKPPPK.",
        "..KPPPKPPPKPPK..",
        "...KPPPPPPPPK...",
        "..KPPPPVVPPPPK..",
        ".KPPPVVVVVPPPPK.",
        ".KPWPVVVPKPPPPK.",
        "..KPPVVPK.KPPK..",
        "...KPPPK..KPK...",
        "...KPVPK.KPPK...",
        "..KPPVPPKPPPK...",
        "..KPPPPVVPPK....",
        "..KPPPPVVPPK....",
        "..KKKKKKKKKK...."
    ]

    private static let treetopLeftGrid: [String] = [
        "....KKKKKKKKKKKK",
        "..KKLLLLLLLLLLLL",
        ".KLLLLLLLLLLLLLL",
        ".KLLLGGGGGGGGGGG",
        "KLLLGGGGGGGGGGGG",
        "KLLGGGGGGGGGGGGG",
        "KLLGGGGGGGGGGGGG",
        "KLLGGGGGGGGGGGGG",
        "KLLGGGGGGGGGGGGG",
        "KLGGGGGGGGGGGGGG",
        "KLGGGGGGGGGGGGGG",
        ".KGGGGDDDDDDDDDD",
        ".KDDDDDDDDDDDDDD",
        "..KKDDDDDDDDDDDD",
        "....KKKKKKKKKKKK",
        "................"
    ]

    private static let treetopMidGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "LLLLLLLLLLLLLLLL",
        "LLLLGGGGLLLLLLLL",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "DDDDDDDDDDDDDDDD",
        "DDDDDDDDDDDDDDDD",
        "DDDDDDDDDDDDDDDD",
        "KKKKKKKKKKKKKKKK",
        "................"
    ]

    private static let treetopRightGrid: [String] = [
        "KKKKKKKKKKKK....",
        "LLLLLLLLLLLLKK..",
        "LLLLLLLLGGLLLLK.",
        "GGGGGGGGGGGGLLK.",
        "GGGGGGGGGGGGGGLK",
        "GGGGGGGGGGGGGGLK",
        "GGGGGGGGGGGGGGLK",
        "GGGGGGGGGGGGGGLK",
        "GGGGGGGGGGGGGGLK",
        "GGGGGGGGGGGGDDGK",
        "GGGGGGGGGGGGDDGK",
        "DDDDDDDDDDDDDDK.",
        "DDDDDDDDDDDDDDK.",
        "DDDDDDDDDDDDKK..",
        "KKKKKKKKKKKK....",
        "................"
    ]

    private static let treeTrunkGrid: [String] = Array(repeating: "...KKMMBBMMKK...", count: 16)

    private static let mushroomPlatLeftGrid: [String] = [
        ".....KKKKKKKKKKK",
        "...KKRRRRRRRRRRR",
        "..KRRRRWWWRRRRRR",
        ".KRRRRWWWWWRRRRR",
        ".KRRRRWWWWWRRRRR",
        "KRRRRRRWWWRRRRRR",
        "KRRRRRRRRRRRRRRR",
        "KRRRRRRRRRRRWWWR",
        "KWWWRRRRRRRRWWWW",
        "KWWWRRRRRRRRWWWW",
        ".KRRRRRRRRRRRRRR",
        "..KKKKKKKKKKKKKK",
        ".....KSSSSSSSSSS",
        "......KSSSSSSSSS",
        ".......KKKKKKKKK",
        "................"
    ]

    private static let mushroomPlatMidGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "RRRRRRRRRRRRRRRR",
        "RRRRRWWWWWRRRRRR",
        "RRRRWWWWWWWRRRRR",
        "RRRRWWWWWWWRRRRR",
        "RRRRRWWWWWRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "RRRRRRRRRRRRRRRR",
        "WRRRRRRRRRWWWWWR",
        "RRRRRRRRRRWWWWWR",
        "RRRRRRRRRRRRRRRR",
        "KKKKKKKKKKKKKKKK",
        "SSSSSSSSSSSSSSSS",
        "SSSSSSSSSSSSSSSS",
        "KKKKKKKKKKKKKKKK",
        "................"
    ]

    private static let mushroomPlatRightGrid: [String] = [
        "KKKKKKKKKKK.....",
        "RRRRRRRRRRRKK...",
        "RRRRRRWWWRRRRK..",
        "RRRRRWWWWWRRRRK.",
        "RRRRRWWWWWRRRRK.",
        "RRRRRRWWWRRRRRRK",
        "RRRRRRRRRRRRRRRK",
        "RRRRRRRRRRRRRRRK",
        "WWWWRRRRRRRRWWWK",
        "WWWWRRRRRRRRWWWK",
        "RRRRRRRRRRRRRRK.",
        "KKKKKKKKKKKKKK..",
        "SSSSSSSSSSK.....",
        "SSSSSSSSSK......",
        "KKKKKKKKK.......",
        "................"
    ]

    private static let mushroomStemGrid: [String] = Array(repeating: "....KSSSMMSSK...", count: 16)

    private static let cloudPlatGrid: [String] = [
        "....KKKKKKKK....",
        "..KKWWWWWWWWKK..",
        ".KWWWWWWWWWWWWK.",
        "KWWWWWWWWWWWWWWK",
        "KWWWWKWWWWKWWWWK",
        "KWWWWKWWWWKWWWWK",
        "KWWWWWWWWWWWWWWK",
        "KWWWWWWWWWWWWWWK",
        "KUWWWWWWWWWWWWUK",
        ".KUUWWWWWWWWUUK.",
        "..KKUUUUUUUUKK..",
        "....KKKKKKKK....",
        "................",
        "................",
        "................",
        "................"
    ]

    private static let springTopGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KRRRRRRRRRRRRRRK",
        "KRRWWWWWWWWWWWRK",
        "KKKKKKKKKKKKKKKK",
        "...KKWW....WWKK.",
        "....KKWW..WWKK..",
        ".....KKWWWWKK...",
        "....KKWWWWWWKK..",
        "...KKWW....WWKK.",
        "..KKWW......WWKK",
        "...KKWW....WWKK.",
        "....KKWW..WWKK..",
        ".....KKWWWWKK...",
        "....KKWWWWWWKK..",
        "...KKWW....WWKK.",
        "..KKWW......WWKK"
    ]

    private static let springBottomGrid: [String] = [
        "...KKWW....WWKK.",
        "....KKWW..WWKK..",
        ".....KKWWWWKK...",
        "....KKWWWWWWKK..",
        "...KKWW....WWKK.",
        "..KKWW......WWKK",
        "...KKWW....WWKK.",
        "....KKWWWWWWKK..",
        "KKKKKKKKKKKKKKKK",
        "KRRRRRRRRRRRRRRK",
        "KRRWWWWWWWWWWWRK",
        "KKKKKKKKKKKKKKKK",
        "..KAAK....KAAK..",
        "..KAAK....KAAK..",
        ".KAAAAK..KAAAAK.",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let cannonTopGrid: [String] = [
        "..KKKKKKKKKKKK..",
        ".KAAKKKKKKKKAAK.",
        "KAAKKKKKKKKKKAAK",
        "KAKKKKKWWKKKKKAK",
        "KKKKKKWWWWKKKKKK",
        "KKKKKWWKKWWKKKKK",
        "KKKKKKWWWWKKKKKK",
        "KKKKKKWKKWKKKKKK",
        "KAKKKKKKKKKKKKAK",
        "KAAKKKKKKKKKKAAK",
        ".KAAKKKKKKKKAAK.",
        "..KKKKKKKKKKKK..",
        "...KAAAAAAAAK...",
        "..KAAAAAAAAAAK..",
        ".KAAKKKKKKKKAAK.",
        ".KKKKKKKKKKKKKK."
    ]

    private static let cannonMidGrid: [String] = [
        "..KKKKKKKKKKKK..",
        ".KAAEEEEEEEEAAK.",
        ".KAEEEEEEEEEEAK.",
        "..KKKKKKKKKKKK..",
        "...KKKKKKKKKK...",
        "...KAAKKKKAAK...",
        "..KAAKKKKKKAAK..",
        "..KAKKKKKKKKAK..",
        "..KAKKKKKKKKAK..",
        "..KAKKKKKKKKAK..",
        "..KAAKKKKKKAAK..",
        "...KAAKKKKAAK...",
        "...KKKKKKKKKK...",
        "..KAAAAAAAAAAK..",
        "..KAAKKKKKKAAK..",
        "..KKKKKKKKKKKK.."
    ]

    private static let cannonBaseGrid: [String] = [
        "..KKKKKKKKKKKK..",
        "..KAAEEEEEEAAK..",
        "..KAAKKKKKKAAK..",
        "..KAAKKKKKKAAK..",
        "..KAAKKKKKKAAK..",
        "..KAAKKKKKKAAK..",
        "..KAAKKKKKKAAK..",
        "..KAAKKKKKKAAK..",
        ".KAAAEEEEEEAAAK.",
        ".KAAKKKKKKKKAAK.",
        ".KAAKKKKKKKKAAK.",
        "KAAAAEEEEEEAAAAK",
        "KAAKKKKKKKKKKAAK",
        "KAAKKKKKKKKKKAAK",
        "KAAAAAAAAAAAAAAK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let coinTileGrid: [String] = [
        "....KKKKKKKK....",
        "...KSSSSSSSSK...",
        "..KSSHHHHSSSSK..",
        "..KSHSSSSSSZSK..",
        ".KSSHSSKKSSZZSK.",
        ".KSSHSSKZSSZZSK.",
        ".KSSHSSKZSSZZSK.",
        ".KSSHSSKZSSZZSK.",
        ".KSSHSSKZSSZZSK.",
        ".KSSHSSKZSSZZSK.",
        ".KSSHSSKKSSZZSK.",
        "..KSHSSSSSSZSK..",
        "..KSSZZZZZZZZK..",
        "...KSSSSSSSSK...",
        "....KKKKKKKK....",
        "................"
    ]

    // Pre-baked Tile Cache: [themeIndex][tileIndex][animPhase (0..3)]
    private static let transparentTile = PixelSprite.empty(width: 16, height: 16)

    private static let tileCache: [[[PixelSprite]]] = {
        let themes = LevelTheme.allCases
        let kinds = TileKind.allCases
        let questionColors: [UInt32] = [
            NESPalette.marioSkin,
            NESPalette.questionOrange,
            NESPalette.questionBronze,
            NESPalette.questionOrange
        ]
        return themes.map { theme in
            let tPal = themedPalette(for: theme)
            return kinds.map { kind in
                (0..<4).map { phase in
                    switch kind {
                    case .empty, .hiddenCoin, .hiddenOneUp:
                        return transparentTile
                    case .ground:
                        return PixelSprite.fromGrid(groundGrid, palette: tPal)
                    case .brick, .brickMultiCoin, .brickPowerUp, .brickStar, .brickOneUp, .brickVine:
                        return PixelSprite.fromGrid(brickGrid, palette: tPal)
                    case .hardBlock:
                        return PixelSprite.fromGrid(hardBlockGrid, palette: tPal)
                    case .questionCoin, .questionPowerUp, .questionStar, .questionOneUp:
                        var qPal = basePalette
                        qPal["S"] = questionColors[phase]
                        if theme == .underground {
                            qPal["M"] = NESPalette.undergroundNavy
                        } else if theme == .castle {
                            qPal["M"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(questionGrid, palette: qPal)
                    case .usedBlock:
                        var uPal = basePalette
                        if theme == .underground {
                            uPal["Z"] = NESPalette.undergroundTeal
                        } else if theme == .castle {
                            uPal["Z"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(usedBlockGrid, palette: uPal)
                    case .pipeTopLeft:
                        var pPal = basePalette
                        if theme == .snow || theme == .snowNight {
                            pPal["G"] = NESPalette.castleSilver; pPal["L"] = NESPalette.pureWhite; pPal["D"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(pipeTopLeftGrid, palette: pPal)
                    case .pipeTopRight:
                        var pPal = basePalette
                        pPal["D"] = NESPalette.nightBlack
                        if theme == .snow || theme == .snowNight {
                            pPal["G"] = NESPalette.castleSilver; pPal["L"] = NESPalette.pureWhite; pPal["D"] = NESPalette.nightBlack
                        }
                        return PixelSprite.fromGrid(pipeTopRightGrid, palette: pPal)
                    case .pipeBodyLeft:
                        var pPal = basePalette
                        pPal["D"] = NESPalette.nightBlack
                        if theme == .snow || theme == .snowNight {
                            pPal["G"] = NESPalette.castleSilver; pPal["L"] = NESPalette.pureWhite; pPal["D"] = NESPalette.nightBlack
                        }
                        return PixelSprite.fromGrid(pipeBodyLeftGrid, palette: pPal)
                    case .pipeBodyRight:
                        var pPal = basePalette
                        pPal["D"] = NESPalette.nightBlack
                        if theme == .snow || theme == .snowNight {
                            pPal["G"] = NESPalette.castleSilver; pPal["L"] = NESPalette.pureWhite; pPal["D"] = NESPalette.nightBlack
                        }
                        return PixelSprite.fromGrid(pipeBodyRightGrid, palette: pPal)
                    case .sidePipeTopLeft:
                        var pPal = basePalette; pPal["D"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(sidePipeTopLeftGrid, palette: pPal)
                    case .sidePipeTopRight:
                        var pPal = basePalette; pPal["D"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(sidePipeTopRightGrid, palette: pPal)
                    case .sidePipeBottomLeft:
                        var pPal = basePalette; pPal["D"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(sidePipeBottomLeftGrid, palette: pPal)
                    case .sidePipeBottomRight:
                        var pPal = basePalette; pPal["D"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(sidePipeBottomRightGrid, palette: pPal)
                    case .flagpoleTop:
                        return PixelSprite.fromGrid(flagpoleTopGrid, palette: basePalette)
                    case .flagpoleShaft:
                        return PixelSprite.fromGrid(flagpoleShaftGrid, palette: basePalette)
                    case .castleBrick:
                        var cPal = basePalette
                        if theme == .overworld || theme == .overworldNight {
                            cPal["A"] = NESPalette.brickRed; cPal["E"] = NESPalette.brickHighlight
                        }
                        return PixelSprite.fromGrid(castleBrickGrid, palette: cPal)
                    case .castleBattlement:
                        var cPal = basePalette
                        if theme == .overworld || theme == .overworldNight {
                            cPal["A"] = NESPalette.brickRed; cPal["E"] = NESPalette.brickHighlight
                        }
                        return PixelSprite.fromGrid(castleBattlementGrid, palette: cPal)
                    case .castleWindowLeft:
                        var cPal = basePalette
                        if theme == .overworld || theme == .overworldNight {
                            cPal["A"] = NESPalette.brickRed; cPal["E"] = NESPalette.brickHighlight
                        }
                        return PixelSprite.fromGrid(castleWindowLeftGrid, palette: cPal)
                    case .castleWindowRight:
                        var cPal = basePalette
                        if theme == .overworld || theme == .overworldNight {
                            cPal["A"] = NESPalette.brickRed; cPal["E"] = NESPalette.brickHighlight
                        }
                        return PixelSprite.fromGrid(castleWindowRightGrid, palette: cPal)
                    case .castleDoorTop:
                        var cPal = basePalette
                        if theme == .overworld || theme == .overworldNight {
                            cPal["A"] = NESPalette.brickRed; cPal["E"] = NESPalette.brickHighlight
                        }
                        return PixelSprite.fromGrid(castleDoorTopGrid, palette: cPal)
                    case .castleDoorBottom:
                        return PixelSprite.fromGrid(castleDoorBottomGrid, palette: basePalette)
                    case .bridge:
                        return PixelSprite.fromGrid(bridgeGrid, palette: basePalette)
                    case .bridgeRail:
                        return PixelSprite.fromGrid(bridgeRailGrid, palette: basePalette)
                    case .bowserBridge:
                        return PixelSprite.fromGrid(bowserBridgeGrid, palette: basePalette)
                    case .bridgeChain:
                        return PixelSprite.fromGrid(bridgeChainGrid, palette: basePalette)
                    case .axe:
                        return PixelSprite.fromGrid(axeFramesGrids[phase % 2], palette: basePalette)
                    case .lavaTop:
                        return PixelSprite.fromGrid(lavaTopGrids[phase % 2], palette: basePalette)
                    case .lavaBody:
                        return PixelSprite.fromGrid(lavaBodyGrid, palette: basePalette)
                    case .underwaterGround:
                        return PixelSprite.fromGrid(underwaterGroundGrid, palette: basePalette)
                    case .coral:
                        return PixelSprite.fromGrid(coralGrid, palette: basePalette)
                    case .treetopLeft:
                        var trPal = basePalette
                        if theme == .snow || theme == .snowNight {
                            trPal["G"] = NESPalette.pureWhite; trPal["L"] = NESPalette.pureWhite; trPal["D"] = NESPalette.castleSilver
                        }
                        return PixelSprite.fromGrid(treetopLeftGrid, palette: trPal)
                    case .treetopMid:
                        var trPal = basePalette
                        if theme == .snow || theme == .snowNight {
                            trPal["G"] = NESPalette.pureWhite; trPal["L"] = NESPalette.pureWhite; trPal["D"] = NESPalette.castleSilver
                        }
                        return PixelSprite.fromGrid(treetopMidGrid, palette: trPal)
                    case .treetopRight:
                        var trPal = basePalette
                        if theme == .snow || theme == .snowNight {
                            trPal["G"] = NESPalette.pureWhite; trPal["L"] = NESPalette.pureWhite; trPal["D"] = NESPalette.castleSilver
                        }
                        return PixelSprite.fromGrid(treetopRightGrid, palette: trPal)
                    case .treeTrunk:
                        return PixelSprite.fromGrid(treeTrunkGrid, palette: basePalette)
                    case .mushroomPlatLeft:
                        return PixelSprite.fromGrid(mushroomPlatLeftGrid, palette: basePalette)
                    case .mushroomPlatMid:
                        return PixelSprite.fromGrid(mushroomPlatMidGrid, palette: basePalette)
                    case .mushroomPlatRight:
                        return PixelSprite.fromGrid(mushroomPlatRightGrid, palette: basePalette)
                    case .mushroomStem:
                        return PixelSprite.fromGrid(mushroomStemGrid, palette: basePalette)
                    case .cloudPlat:
                        return PixelSprite.fromGrid(cloudPlatGrid, palette: basePalette)
                    case .springTop:
                        return PixelSprite.fromGrid(springTopGrid, palette: basePalette)
                    case .springBottom:
                        return PixelSprite.fromGrid(springBottomGrid, palette: basePalette)
                    case .cannonTop:
                        return PixelSprite.fromGrid(cannonTopGrid, palette: basePalette)
                    case .cannonMid:
                        return PixelSprite.fromGrid(cannonMidGrid, palette: basePalette)
                    case .cannonBase:
                        return PixelSprite.fromGrid(cannonBaseGrid, palette: basePalette)
                    case .coinTile:
                        var cPal = basePalette
                        cPal["S"] = questionColors[phase]
                        return PixelSprite.fromGrid(coinTileGrid, palette: cPal)
                    }
                }
            }
        }
    }()

    @inline(__always)
    private static func themeIndex(_ theme: LevelTheme) -> Int {
        switch theme {
        case .overworld:      return 0
        case .overworldNight: return 1
        case .underground:    return 2
        case .athletic:       return 3
        case .athleticNight:  return 4
        case .snow:           return 5
        case .snowNight:      return 6
        case .castle:         return 7
        case .underwater:     return 8
        }
    }

    @inline(__always)
    public static func tileSprite(kind: TileKind, theme: LevelTheme, frame: Int) -> PixelSprite {
        let positive = frame >= 0 ? frame : -frame
        let phase = (positive / 8) % 4
        return tileCache[themeIndex(theme)][Int(kind.rawValue)][phase]
    }

    // MARK: - Pre-baked Enemy Sprites (Facing Left Canonical + Pre-baked Right/Flipped Variants)

    private struct DirectionalPair: Sendable {
        let left: PixelSprite
        let right: PixelSprite
        let flippedLeft: PixelSprite
        let flippedRight: PixelSprite

        init(_ sprite: PixelSprite) {
            self.left = sprite
            self.right = sprite.flippedHorizontally()
            self.flippedLeft = sprite.flippedVertically()
            self.flippedRight = self.right.flippedVertically()
        }

        @inline(__always)
        func resolve(facing: FacingDirection, upsideDown: Bool) -> PixelSprite {
            if upsideDown {
                return facing == .right ? flippedRight : flippedLeft
            }
            return facing == .right ? right : left
        }
    }

    private static let goombaOverworldFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......MMMM......",
            ".....MMMMMM.....",
            "....MMMMMMMM....",
            "...MMMMMMMMMM...",
            "..MMKKMMMMKKMM..",
            ".MMMWKMMMMKWMMM.",
            ".MMMWKMMMMKWMMM.",
            "MMMMWKMMMMKWMMMM",
            "MMMMMMMMMMMMMMMM",
            ".MMMMSSSSSSMMMM.",
            "...SSSSSSSSSS...",
            "..SSSSSSSSSSSS..",
            "..SSSKKSSSSSS...",
            "..KKKKK...KKKK..",
            "..KKKK....KKKKK.",
            "..KKK......KKKK."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......MMMM......",
            ".....MMMMMM.....",
            "....MMMMMMMM....",
            "...MMMMMMMMMM...",
            "..MMKKMMMMKKMM..",
            ".MMMWKMMMMKWMMM.",
            ".MMMWKMMMMKWMMM.",
            "MMMMWKMMMMKWMMMM",
            "MMMMMMMMMMMMMMMM",
            ".MMMMSSSSSSMMMM.",
            "...SSSSSSSSSS...",
            "..SSSSSSSSSSSS..",
            "...SSSSSSKKSSS..",
            "..KKKK...KKKKK..",
            ".KKKKK....KKKK..",
            ".KKKK......KKK.."
        ], palette: basePalette))
    ]

    private static let goombaUndergroundFrames: [DirectionalPair] = {
        var uPal = basePalette
        uPal["M"] = NESPalette.undergroundTeal
        uPal["S"] = NESPalette.undergroundCyan
        return [
            DirectionalPair(PixelSprite.fromGrid([
                "......MMMM......",
                ".....MMMMMM.....",
                "....MMMMMMMM....",
                "...MMMMMMMMMM...",
                "..MMKKMMMMKKMM..",
                ".MMMWKMMMMKWMMM.",
                ".MMMWKMMMMKWMMM.",
                "MMMMWKMMMMKWMMMM",
                "MMMMMMMMMMMMMMMM",
                ".MMMMSSSSSSMMMM.",
                "...SSSSSSSSSS...",
                "..SSSSSSSSSSSS..",
                "..SSSKKSSSSSS...",
                "..KKKKK...KKKK..",
                "..KKKK....KKKKK.",
                "..KKK......KKKK."
            ], palette: uPal)),
            DirectionalPair(PixelSprite.fromGrid([
                "......MMMM......",
                ".....MMMMMM.....",
                "....MMMMMMMM....",
                "...MMMMMMMMMM...",
                "..MMKKMMMMKKMM..",
                ".MMMWKMMMMKWMMM.",
                ".MMMWKMMMMKWMMM.",
                "MMMMWKMMMMKWMMMM",
                "MMMMMMMMMMMMMMMM",
                ".MMMMSSSSSSMMMM.",
                "...SSSSSSSSSS...",
                "..SSSSSSSSSSSS..",
                "...SSSSSSKKSSS..",
                "..KKKK...KKKKK..",
                ".KKKKK....KKKK..",
                ".KKKK......KKK.."
            ], palette: uPal))
        ]
    }()

    private static let goombaSquishedOverworld = PixelSprite.fromGrid([
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "....MMMMMMMM....",
        "..MMMMMMMMMMMM..",
        ".MMKKMMMMMMKKMM.",
        "MMWWKMMMMMMKWWMM",
        "MMMMMMMMMMMMMMMM",
        ".MMSSSSSSSSSSMM.",
        "..KKKKK..KKKKK..",
        "..KKKK....KKKK.."
    ], palette: basePalette)

    private static let goombaSquishedUnderground: PixelSprite = {
        var uPal = basePalette
        uPal["M"] = NESPalette.undergroundTeal
        uPal["S"] = NESPalette.undergroundCyan
        return PixelSprite.fromGrid([
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "....MMMMMMMM....",
            "..MMMMMMMMMMMM..",
            ".MMKKMMMMMMKKMM.",
            "MMWWKMMMMMMKWWMM",
            "MMMMMMMMMMMMMMMM",
            ".MMSSSSSSSSSSMM.",
            "..KKKKK..KKKKK..",
            "..KKKK....KKKK.."
        ], palette: uPal)
    }()

    private static let koopaWalkGrid1: [String] = [
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GWKWWG........",
        "..GWKWWG........",
        "..GWWWWG........",
        ".SSSGGGG........",
        "SSSSSGGGGGGG....",
        ".SSSSGLLLLLLG...",
        "...SSGLLGGLLGG..",
        "....SGGGGLLLLGG.",
        "....SGLLGGLLLGG.",
        "..SSSGGGGGGGGGG.",
        ".SSSSGLLLLLLLGGG",
        "..SS.GGGGGGGGGGG",
        ".....WWWWWWWWWWG",
        ".....SSSSSSSSSS.",
        ".....SSSS..SSSS.",
        "....SSSS....SSSS",
        "....SSS.....SSSS",
        "...BBBB......BBB",
        "..BBBBB.....BBBB",
        "..BBBBB....BBBBB",
        "..BBBBB....BBBBB"
    ]

    private static let koopaWalkGrid2: [String] = [
        "................",
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GWKWWG........",
        "..GWKWWG........",
        "..GWWWWG........",
        ".SSSGGGGGGG.....",
        "SSSSSGLLLLLLG...",
        ".SSSSGLLGGLLGG..",
        "...SSGGGGLLLLGG.",
        "...SSGLLGGLLLGG.",
        "..SSSGGGGGGGGGG.",
        "..SSSGLLLLLLLGGG",
        ".....GGGGGGGGGGG",
        ".....WWWWWWWWWWG",
        ".....SSSSSSSSSS.",
        "......SSS..SSS..",
        ".....SSSS..SSSS.",
        ".....SSS....SSS.",
        "....BBBB....BBBB",
        "...BBBBB...BBBBB",
        "...BBBB.....BBBB",
        "...BBBB.....BBBB"
    ]

    private static let paratroopaGrid1: [String] = [
        "........WWWW....",
        "....GGGWWWWW....",
        "...GWWWWWWWW....",
        "..GWKWWWWWW.....",
        "..GWKWWGWWW.....",
        "..GWWWWGWW......",
        ".SSSGGGGGGGG....",
        "SSSSSGLLLLLLG...",
        ".SSSSGLLGGLLGG..",
        "...SSGGGGLLLLGG.",
        "....SGLLGGLLLGG.",
        "..SSSGGGGGGGGGG.",
        ".SSSSGLLLLLLLGGG",
        "..SS.GGGGGGGGGGG",
        ".....WWWWWWWWWWG",
        ".....SSSSSSSSSS.",
        ".....SSSS..SSSS.",
        "....SSSS....SSSS",
        "....SSS.....SSSS",
        "...BBBB......BBB",
        "..BBBBB.....BBBB",
        "..BBBBB....BBBBB",
        "..BBBBB....BBBBB",
        "..BBBBB....BBBBB"
    ]

    private static let paratroopaGrid2: [String] = [
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GWKWWGWWWW....",
        "..GWKWWWWWWWW...",
        "..GWWWWWWWWWW...",
        ".SSSGGGGWWWWW...",
        "SSSSSGLLGWWW....",
        ".SSSSGLLGGLLGG..",
        "...SSGGGGLLLLGG.",
        "...SSGLLGGLLLGG.",
        "..SSSGGGGGGGGGG.",
        "..SSSGLLLLLLLGGG",
        ".....GGGGGGGGGGG",
        ".....WWWWWWWWWWG",
        ".....SSSSSSSSSS.",
        "......SSS..SSS..",
        ".....SSSS..SSSS.",
        ".....SSS....SSS.",
        "....BBBB....BBBB",
        "...BBBBB...BBBBB",
        "...BBBB.....BBBB",
        "...BBBB.....BBBB",
        "...BBBB.....BBBB"
    ]

    private static let koopaShellIdleGrid: [String] = [
        "................",
        "................",
        ".....GGGGGG.....",
        "...GGLLLLLLGG...",
        "..GLLLGGGGLLLG..",
        ".GLLGGLLLLGGLLG.",
        ".GLLGLLLLLLGLLG.",
        "GLLGGLLGGLLGGLLG",
        "GLLGLLLGGLLLGLLG",
        "GLLGGGGGGGGGGLLG",
        "GLLLLLLLLLLLLLLG",
        ".GGGGGGGGGGGGGG.",
        ".WWWWWWWWWWWWWW.",
        "..WWWWWWWWWWWW..",
        "..KKKKKKKKKKKK..",
        "................"
    ]

    private static let koopaShellReviveGrid: [String] = [
        "................",
        ".....GGGGGG.....",
        "...GGLLLLLLGG...",
        "..GLLLGGGGLLLG..",
        ".GLLGGLLLLGGLLG.",
        ".GLLGLLLLLLGLLG.",
        "GLLGGLLGGLLGGLLG",
        "GLLGLLLGGLLLGLLG",
        "GLLGGGGGGGGGGLLG",
        "GLLLLLLLLLLLLLLG",
        ".GGGGGGGGGGGGGG.",
        ".WWWWWWWWWWWWWW.",
        "..WWSSSSSSSSWW..",
        "..SSSKKKKKKSSS..",
        ".BBBB......BBBB.",
        ".BBBB......BBBB."
    ]

    private static let koopaGreenWalk: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid1, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid2, palette: basePalette))
    ]

    private static let koopaRedWalk: [DirectionalPair] = {
        var rPal = basePalette
        rPal["G"] = NESPalette.marioRed
        rPal["L"] = NESPalette.questionOrange
        return [
            DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid1, palette: rPal)),
            DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid2, palette: rPal))
        ]
    }()

    private static let paratroopaGreenWalk: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(paratroopaGrid1, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(paratroopaGrid2, palette: basePalette))
    ]

    private static let paratroopaRedWalk: [DirectionalPair] = {
        var rPal = basePalette
        rPal["G"] = NESPalette.marioRed
        rPal["L"] = NESPalette.questionOrange
        return [
            DirectionalPair(PixelSprite.fromGrid(paratroopaGrid1, palette: rPal)),
            DirectionalPair(PixelSprite.fromGrid(paratroopaGrid2, palette: rPal))
        ]
    }()

    private static let koopaGreenShells: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(koopaShellIdleGrid, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(koopaShellReviveGrid, palette: basePalette))
    ]

    private static let koopaRedShells: [DirectionalPair] = {
        var rPal = basePalette
        rPal["G"] = NESPalette.marioRed
        rPal["L"] = NESPalette.questionOrange
        return [
            DirectionalPair(PixelSprite.fromGrid(koopaShellIdleGrid, palette: rPal)),
            DirectionalPair(PixelSprite.fromGrid(koopaShellReviveGrid, palette: rPal))
        ]
    }()

    private static let buzzyWalkFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "....KKKKKKKK....",
            "..KKIIIIIIIIKK..",
            ".KIIIJJJJJJIIIK.",
            ".KIIJJJJJJJJIIK.",
            "KIIJJJJJJJJJJIIK",
            "KIIJJJJJJJJJJIIK",
            "KIIIJJJJJJJJIIIK",
            "KSSSSSSSSIIIIIIK",
            "KSWKSSWKSSIIIIIK",
            "KSWKSSWKSSIIIIIK",
            ".SSSSSSSSSIIIIK.",
            "..KKKKKKKKKKKK..",
            "..SSSS....SSSS..",
            ".SSSS......SSSS.",
            ".KKKK......KKKK.",
            ".KKKK......KKKK."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "....KKKKKKKK....",
            "..KKIIIIIIIIKK..",
            ".KIIIJJJJJJIIIK.",
            ".KIIJJJJJJJJIIK.",
            "KIIJJJJJJJJJJIIK",
            "KIIJJJJJJJJJJIIK",
            "KIIIJJJJJJJJIIIK",
            "KSSSSSSSSIIIIIIK",
            "KSWKSSWKSSIIIIIK",
            "KSWKSSWKSSIIIIIK",
            ".SSSSSSSSSIIIIK.",
            "..KKKKKKKKKKKK..",
            "...SSSS..SSSS...",
            "...SSSS..SSSS...",
            "..KKKK....KKKK..",
            "..KKKK....KKKK.."
        ], palette: basePalette))
    ]

    private static let buzzyShellPair = DirectionalPair(PixelSprite.fromGrid([
        "................",
        "....KKKKKKKK....",
        "..KKIIIIIIIIKK..",
        ".KIIIJJJJJJIIIK.",
        "KIIJJJJWWJJJJIIK",
        "KIIJJJWWWWJJJIIK",
        "KIIJJJJJJJJJJIIK",
        "KIIJJJJJJJJJJIIK",
        "KIIIJJJJJJJJIIIK",
        "KIIIIIIIIIIIIIIK",
        ".KIIIIIIIIIIIIK.",
        ".KWWWWWWWWWWWWK.",
        "..KKKKKKKKKKKK..",
        "................",
        "................",
        "................"
    ], palette: basePalette))

    private static let piranhaFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "..GG........GG..",
            ".GWWG......GWWG.",
            ".GWWWG....GWWWG.",
            ".GGGGWG..GWGGGG.",
            "GGGGGGW..WGGGGGG",
            "GGWWGGGGGGGGWWGG",
            "GGWWGGGGGGGGWWGG",
            ".GGGGGGGGGGGGGG.",
            ".GGWWGGGGGGWWGG.",
            "..GGGGGGGGGGGG..",
            "...WWWWWWWWWW...",
            ".....GGGGGG.....",
            ".....GLLLLG.....",
            "..GGGGLLLLGGGG..",
            ".GLLLGLLLLGLLLG.",
            "GLLLLGLLLLGLLLLG",
            "GGGGGGLLLLGGGGGG",
            "..GGG.GLLG.GGG..",
            "......GLLG......",
            ".....GGLLGG.....",
            "...GGGLLLLGGG...",
            "..GLLGLLLLGLLG..",
            "..GGGGLLLLGGGG..",
            "......GGGG......"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......GGGG......",
            "....GGGGGGGG....",
            "...GGWWGGWWGG...",
            "..GGWWGGGGWWGG..",
            ".GGGGGGGGGGGGGG.",
            ".GGGGWWGGWWGGGG.",
            "GGGGGGGGGGGGGGGG",
            "GGWWGGGGGGGGWWGG",
            ".GGGGGGGGGGGGGG.",
            "..GGGGWWWWGGGG..",
            "...WWWWWWWWWW...",
            ".....GGGGGG.....",
            ".....GLLLLG.....",
            "..GGGGLLLLGGGG..",
            ".GLLLGLLLLGLLLG.",
            "GLLLLGLLLLGLLLLG",
            "GGGGGGLLLLGGGGGG",
            "..GGG.GLLG.GGG..",
            "......GLLG......",
            ".....GGLLGG.....",
            "...GGGLLLLGGG...",
            "..GLLGLLLLGLLG..",
            "..GGGGLLLLGGGG..",
            "......GGGG......"
        ], palette: basePalette))
    ]

    private static let hammerBroWalkFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "....GGGGGGGG....",
            "...GWWWWWWWWG...",
            "..GWGGGGGGGGWG..",
            "..GWGSSKSSSGWG..",
            "..GWSSSSSSSSWG..",
            ".SSSWWSSSSWW....",
            "SSSSSGGGGGGG....",
            ".SS.GGLLLLGGG...",
            "...WWGGGGLLLGG..",
            "..WWSSGGGGLLLGG.",
            "..SSSSWWWWGGGLLG",
            "...SS.WWWWGGGGGG",
            ".....GGGGGGGGG..",
            ".....WWWWWWWWW..",
            ".....GGGGGGGGG..",
            ".....SSSSSSSSS..",
            "....SSSS..SSSS..",
            "....SSS....SSSS.",
            "...SSSS.....SSS.",
            "...GGGG.....GGGG",
            "..GGGGG....GGGGG",
            "..GGGGG....GGGGG",
            "..BBBBB....BBBBB",
            "..BBBBB....BBBBB"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            ".......KKKKK....",
            "......KAAAAAK...",
            "....GGGBBKGGGG..",
            "...GWWWWBWWWWG..",
            "..GWGGGGGGGGWG..",
            "..GWGSSKSSSGWG..",
            "..GWSSSSSSSSWG..",
            ".SSSWWSSSSWWSS..",
            "SSSSSGGGGGGGSSS.",
            "..SSGGLLLLGGGSS.",
            "....WWGGGGLLLGG.",
            "....WWWWGGGGLLLG",
            ".....GGGGGGGGG..",
            ".....WWWWWWWWW..",
            ".....GGGGGGGGG..",
            ".....SSSSSSSSS..",
            ".....SSS..SSS...",
            "....SSSS..SSSS..",
            "....GGGG..GGGG..",
            "...GGGGG..GGGGG.",
            "...GGGGG..GGGGG.",
            "...BBBBB..BBBBB.",
            "...BBBBB..BBBBB.",
            "................"
        ], palette: basePalette))
    ]

    private static let lakituFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            ".....GGGGGG.....",
            "....GLLLLLLG....",
            "...GKKKKKKKKG...",
            "...GKWKSSKWKG...",
            "...GKWWSSWWKG...",
            "...GKKKKKKKKG...",
            "....SSSSSSSS....",
            "...GGGGGGGGGG...",
            "..WWWWWWWWWWWW..",
            ".WWWWWWWWWWWWWW.",
            "WWWWWWWWWWWWWWWW",
            "WWWKKWWWWWWKKWWW",
            "WWWKKWWWWWWKKWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWKKKKWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "UWWWWWWWWWWWWWWU",
            ".UUWWWWWWWWWWUU.",
            "..UUUUWWWWUUUU..",
            "...UUUUUUUUUU...",
            ".....UUUUUU.....",
            "......KKKK......",
            "................"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "................",
            "................",
            ".....GGGGGG.....",
            "....GLLLLLLG....",
            "...GKKKKKKKKG...",
            "...GKWKSSKWKG...",
            "...GKKKKKKKKG...",
            "...GGGGGGGGGG...",
            "..WWWWWWWWWWWW..",
            ".WWWWWWWWWWWWWW.",
            "WWWWWWWWWWWWWWWW",
            "WWWKKWWWWWWKKWWW",
            "WWWKKWWWWWWKKWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWKKKKWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "UWWWWWWWWWWWWWWU",
            ".UUWWWWWWWWWWUU.",
            "..UUUUWWWWUUUU..",
            "...UUUUUUUUUU...",
            ".....UUUUUU.....",
            "......KKKK......",
            "................"
        ], palette: basePalette))
    ]

    private static let spinyFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "..W....WW....W..",
            "..WW..WWWW..WW..",
            "..RRR.RRRR.RRR..",
            ".RRRRRRRRRRRRRR.",
            ".RRWRRRRRRWRRRR.",
            "RRRRRRRRRRRRRRRR",
            "RSSSSRRRRRRRRRRR",
            "RSWKSSRRRRRRRRRR",
            "RSSSSSSRRRRRRRRR",
            ".WWWWWWWWWWWWWW.",
            "..SSSSSSSSSSSS..",
            "..SSSS....SSSS..",
            ".SSSS......SSSS.",
            ".BBBB......BBBB.",
            ".BBBB......BBBB.",
            ".BBBB......BBBB."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "...W...WW...W...",
            "..WW..WWWW..WW..",
            "..RRRRRRRRRRRR..",
            ".RRRRRRRRRRRRRR.",
            ".RRRWRRRRRWRRRR.",
            "RRRRRRRRRRRRRRRR",
            "RSSSSRRRRRRRRRRR",
            "RSWKSSRRRRRRRRRR",
            "RSSSSSSRRRRRRRRR",
            ".WWWWWWWWWWWWWW.",
            "..SSSSSSSSSSSS..",
            "...SSSS..SSSS...",
            "...SSSS..SSSS...",
            "..BBBB....BBBB..",
            "..BBBB....BBBB..",
            "..BBBB....BBBB.."
        ], palette: basePalette))
    ]

    private static let spinyEggFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWGGGGWW....",
            "...WGGGGGGGGW...",
            "..WGGRRRRGGGGW..",
            ".WGGGRRRRGGGGGW.",
            ".WGGGGGGGGGGGGW.",
            "WGGGGGGGGGGGGGGW",
            "WGGGGGGRRRRGGGGW",
            "WGGGGGGRRRRGGGGW",
            "WGGGGGGGGGGGGGGW",
            ".WGGRRRRGGGGGGW.",
            ".WGGRRRRGGGGGGW.",
            "..WGGGGGGGGGGW..",
            "...WGGGGGGGGW...",
            "....WWGGGGWW....",
            "......WWWW......"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWRRRRWW....",
            "...WRRRRRRRRW...",
            "..WRRGGGGRRRRW..",
            ".WRRRGGGGRRRRRW.",
            ".WRRRRRRRRRRRRW.",
            "WRRRRRRRRRRRRRRW",
            "WRRRRRRGGGGRRRRW",
            "WRRRRRRGGGGRRRRW",
            "WRRRRRRRRRRRRRRW",
            ".WRRGGGGRRRRRRW.",
            ".WRRGGGGRRRRRRW.",
            "..WRRRRRRRRRRW..",
            "...WRRRRRRRRW...",
            "....WWRRRRWW....",
            "......WWWW......"
        ], palette: basePalette))
    ]

    private static let bulletBillPair = DirectionalPair(PixelSprite.fromGrid([
        "................",
        ".....KKKKKKKKKK.",
        "...KKKKKKKKKKKKW",
        "..KKKKWWKKKKKKKK",
        ".KKKKWKKWKKKKKKW",
        "KKKKKWKKWKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKWWWWKKKKW",
        "KKKKKKWWWWWWKKKK",
        "KKKKKKKWWWWKKKKW",
        ".KKKKKKKKKKKKKKK",
        "..KKKKKKKKKKKKKW",
        "...KKKKKKKKKKKK.",
        ".....KKKKKKKKKK.",
        "................",
        "................"
    ], palette: basePalette))

    private static let blooperFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWWWWWWW....",
            "...WWWWWWWWWW...",
            "..WWWWWWWWWWWW..",
            ".WWWWWWWWWWWWWW.",
            ".WWWWWWWWWWWWWW.",
            "WWWWKKKKKKKKWWWW",
            "WWWKWWKKKKWWKWWW",
            "WWWKWWKKKKWWKWWW",
            "WWWWKKKKKKKKWWWW",
            ".WWWWWWWWWWWWWW.",
            "..WWWWWWWWWWWW..",
            "...WWWWWWWWWW...",
            "..WWWWWWWWWWWW..",
            ".WWW..WWWW..WWW.",
            ".WW...WWWW...WW.",
            "WW....WWWW....WW",
            "WW...WW..WW...WW",
            ".WW..WW..WW..WW.",
            "..WW.WW..WW.WW..",
            "..WW..W..W..WW..",
            "..WW........WW..",
            "................",
            "................"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWWWWWWW....",
            "...WWWWWWWWWW...",
            "..WWWWWWWWWWWW..",
            ".WWWWWWWWWWWWWW.",
            ".WWWWWWWWWWWWWW.",
            "WWWWKKKKKKKKWWWW",
            "WWWKWWKKKKWWKWWW",
            "WWWKWWKKKKWWKWWW",
            "WWWWKKKKKKKKWWWW",
            ".WWWWWWWWWWWWWW.",
            "..WWWWWWWWWWWW..",
            "...WWWWWWWWWW...",
            "....WWWWWWWW....",
            "....WW.WW.WW....",
            "....WW.WW.WW....",
            "....WW.WW.WW....",
            ".....W.WW.W.....",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette))
    ]

    private static let cheepRedFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......RRRRR.....",
            "....RRRRRRRR....",
            "...RRWWWRRRRR...",
            "..RRWKWWWRRRRR..",
            ".RRRRWWWRWWWWRR.",
            "SSRRRRRRWWWWWW.R",
            "SSSRRRRRWWWW..RR",
            ".RRRRRRRRRRRRRRR",
            "..RRRRRRRRRRRRRR",
            "...RRRRSSSSRRRR.",
            "....SSSSSSSSSS..",
            ".....SSSSSSSS...",
            ".......RRRR.....",
            "................",
            "................",
            "................"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......RRRRR.....",
            "....RRRRRRRR....",
            "...RRWWWRRRRR...",
            "..RRWKWWWRRRRR..",
            ".RRRRWWWRRRRRRR.",
            "SSRRRRRRRWWWWR.R",
            "SSSRRRRRRWWWWWRR",
            ".RRRRRRRRRWWWWRR",
            "..RRRRRRRRRRRRRR",
            "...RRRRSSSSRRRR.",
            "....SSSSSSSSSS..",
            ".....SSSSSSSS...",
            ".......RRRR.....",
            "................",
            "................",
            "................"
        ], palette: basePalette))
    ]

    private static let cheepGreyFrames: [DirectionalPair] = {
        var gPal = basePalette
        gPal["R"] = NESPalette.castleGrey
        gPal["S"] = NESPalette.castleSilver
        return [
            DirectionalPair(PixelSprite.fromGrid([
                "......RRRRR.....",
                "....RRRRRRRR....",
                "...RRWWWRRRRR...",
                "..RRWKWWWRRRRR..",
                ".RRRRWWWRWWWWRR.",
                "SSRRRRRRWWWWWW.R",
                "SSSRRRRRWWWW..RR",
                ".RRRRRRRRRRRRRRR",
                "..RRRRRRRRRRRRRR",
                "...RRRRSSSSRRRR.",
                "....SSSSSSSSSS..",
                ".....SSSSSSSS...",
                ".......RRRR.....",
                "................",
                "................",
                "................"
            ], palette: gPal)),
            DirectionalPair(PixelSprite.fromGrid([
                "......RRRRR.....",
                "....RRRRRRRR....",
                "...RRWWWRRRRR...",
                "..RRWKWWWRRRRR..",
                ".RRRRWWWRRRRRRR.",
                "SSRRRRRRRWWWWR.R",
                "SSSRRRRRRWWWWWRR",
                ".RRRRRRRRRWWWWRR",
                "..RRRRRRRRRRRRRR",
                "...RRRRSSSSRRRR.",
                "....SSSSSSSSSS..",
                ".....SSSSSSSS...",
                ".......RRRR.....",
                "................",
                "................",
                "................"
            ], palette: gPal))
        ]
    }()

    private static let podoboFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......RRRR......",
            "....RRRRRRRR....",
            "...RRSSSSSSRR...",
            "..RRSSWWWWSSRR..",
            ".RRSSWWKKWWSSRR.",
            ".RRSSWWKKWWSSRR.",
            "RRSSSSWWWWSSSSRR",
            "RRSSSSSSSSSSSSRR",
            "RRRRSSSSSSSSRRRR",
            ".RRRRRRRRRRRRRR.",
            ".RRR..RRRR..RRR.",
            "..RR..RRRR..RR..",
            "..R....RR....R..",
            ".......RR.......",
            "................",
            "................"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......OOOO......",
            "....OOOOOOOO....",
            "...OOSSSSSSOO...",
            "..OOSSWWWWSSOO..",
            ".OOSSWWKKWWSSOO.",
            ".OOSSWWKKWWSSOO.",
            "OOSSSSWWWWSSSSOO",
            "OOSSSSSSSSSSSSOO",
            "OOOOSSSSSSSSOOOO",
            ".RRRRRRRRRRRRRR.",
            "..RR.RRRRRR.RR..",
            "...R..RRRR..R...",
            ".......RR.......",
            "................",
            "................",
            "................"
        ], palette: basePalette))
    ]

    private static let fireBarFrames: [PixelSprite] = [
        PixelSprite.fromGrid([
            "................",
            "................",
            "................",
            "................",
            ".....RRRRRR.....",
            "....RRSSSSRR....",
            "....RSSWWSSR....",
            "....RSSWWSSR....",
            "....RRSSSSRR....",
            ".....RRRRRR.....",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "................",
            "................",
            "................",
            "................",
            ".....OOOOOO.....",
            "....OOWWWWOO....",
            "....OWWRRWWO....",
            "....OWWRRWWO....",
            "....OOWWWWOO....",
            ".....OOOOOO.....",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette)
    ]

    private static let bowserFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            ".........WW..........WW.........",
            "........WWWW........WWWW........",
            ".......WWSSWW..RR..WWSSWW..WW...",
            "......WWSSSSRRRRRRRRSSSSWWWW....",
            ".....GGGGGGGGRRRRRRGGGGGGGG.....",
            "....GGGGWWGGGGGGGGGGGGGGGGGGWW..",
            "...GGGGWKWWGGGGGGGGGGGGLLLGGGGW.",
            "...GGGGWKWWGGGGGGGGGGGLLLLLGGG..",
            "..SSGGGGWWGGGGGGGGGGGLLLLLLLGG..",
            ".SSSSGGGGGGGGGGGGGGGLLLGGGLLLGGW",
            "SSSSWWGGGGGGGGGGGGGGLLGGGGGLLGG.",
            "SS.WWWWSSGGGGGGGGGGGLLGGWGGLLGG.",
            "...RRSSSSSSGGGGGGGGLLLGGWWGLLLGG",
            "..RRRRSSSSSSSGGGGGGLLLLGGGGLLLGG",
            "...RRRRWWSSSSSSGGGGLLLLGGGGLLLGG",
            "....WWWWWSSSSSSSSGGGLLLLLLLLLLGG",
            ".......SSSSSSSSSSWWWWWWWWWWLLLGG",
            "......SSSSGGGGGGGWWWWWWWWWWWLLGG",
            ".....SSSSGGGGGGGGGGGWWWWWWWWWLGG",
            "....SSSS..GGGGGGGGGGGGWWWWWWWWGG",
            "...SSSS...SSSSSSSSGGGGGGWWWWWWGG",
            "...WW....SSSSSSSSSSGGGGGGGWWWWGG",
            ".........SSSSSSSSSSSGGGGGGGGWWGG",
            ".........SSSSSSSSSSSSGGGGGGGGG..",
            "........GGGGGGGGSSSSSSGGGGGGG...",
            ".......GGGGGGGGGGSSSSSGGGGGG....",
            "......GGGGGG..GGGGSSSSGGGGG.....",
            ".....GGGGGG....GGGGGGGGGGG......",
            "....GGGGGG......GGGGGGGGGG......",
            "...WWGGGG.......WWGGGGGGGG......",
            "..WWWWGGG......WWWWGGGGGG.......",
            "..WWWGGGG......WWWGGGGGG........"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            ".........WW..........WW.........",
            "........WWWW........WWWW........",
            ".......WWSSWW..RR..WWSSWW..WW...",
            "......WWSSSSRRRRRRRRSSSSWWWW....",
            ".....GGGGGGGGRRRRRRGGGGGGGG.....",
            "....GGGGWWGGGGGGGGGGGGGGGGGGWW..",
            "...GGGGWKWWGGGGGGGGGGGGLLLGGGGW.",
            "...GGGGWKWWGGGGGGGGGGGLLLLLGGG..",
            "..SSGGGGWWGGGGGGGGGGGLLLLLLLGG..",
            ".SSSSGGGGGGGGGGGGGGGLLLGGGLLLGGW",
            "SSSSWWSSGGGGGGGGGGGGLLGGGGGLLGG.",
            "SS.WWWWSSSSGGGGGGGGGLLGGWGGLLGG.",
            "....SSSSSSSSGGGGGGGLLLGGWWGLLLGG",
            ".....WWSSSSSSGGGGGGLLLLGGGGLLLGG",
            "......SSSSSSSSSGGGGLLLLGGGGLLLGG",
            ".......SSSSSSSSSSGGGLLLLLLLLLLGG",
            "......SSSSGGGGGGGWWWWWWWWWWLLLGG",
            ".....SSSSGGGGGGGGWWWWWWWWWWWLLGG",
            "....SSSS.GGGGGGGGGGGWWWWWWWWWLGG",
            "...SSSS...GGGGGGGGGGGGWWWWWWWWGG",
            "...WW.....SSSSSSSSGGGGGGWWWWWWGG",
            ".........SSSSSSSSSSGGGGGGGWWWWGG",
            ".........SSSSSSSSSSSGGGGGGGGWWGG",
            ".........SSSSSSSSSSSSGGGGGGGGG..",
            ".........GGGGGGGSSSSSSGGGGGGG...",
            "........GGGGGGGGGSSSSSGGGGGG....",
            ".......GGGGGG..GGGGSSSGGGGG.....",
            "......GGGGGG....GGGGGGGGGG......",
            ".....WWGGGG......WWGGGGGGG......",
            "....WWWWGGG.....WWWWGGGGG.......",
            "....WWWGGGG.....WWWGGGGGG.......",
            ".....GGGG........GGGGGG........."
        ], palette: basePalette))
    ]

    private static let toadPair = DirectionalPair(PixelSprite.fromGrid([
        "....WWWWWWWW....",
        "..WWWWWWWWWWWW..",
        ".WWWRRRWWWRRRWW.",
        "WWWRRRRRWRRRRRWW",
        "WWWRRRRRWRRRRRWW",
        "WWWWRRRWWWRRRWWW",
        "WWWWWWWWWWWWWWWW",
        ".WWWWWWWWWWWWWW.",
        "...SSSSSSSSSS...",
        "...SSKSSSSKSS...",
        "...SSKSSSSKSS...",
        "...SSSSSSSSSS...",
        "....SSSSSSSS....",
        "..SSJJJWWJJJSS..",
        ".SSSJJJWWJJJSSS.",
        ".SS.JJJWWJJJ.SS.",
        "....JJJWWJJJ....",
        "....WWWWWWWW....",
        "....WWWWWWWW....",
        "....WWW..WWW....",
        "...BBBB..BBBB...",
        "..BBBBB..BBBBB..",
        "..BBBBB..BBBBB..",
        "..BBBBB..BBBBB.."
    ], palette: basePalette))

    private static let princessPair = DirectionalPair(PixelSprite.fromGrid([
        ".....S.SS.S.....",
        ".....SSSSSS.....",
        "....OOOOOOOO....",
        "...OOOOOOOOOO...",
        "..OOSSSSSSSSOO..",
        "..OOSSKSSKSSOO..",
        "..OOSSSSSSSSOO..",
        "..OOOSSSSSSOOO..",
        "...OOSSSSSSOO...",
        "....WWPPPPWW....",
        "...WWWPPPPWWW...",
        "..SSPPPPPPPPSS..",
        "..SSPPPPPPPPSS..",
        "....PPPPPPPP....",
        "...PPPPPPPPPP...",
        "...PPPPPPPPPP...",
        "..PPPPWWWWPPPP..",
        "..PPPPPPPPPPPP..",
        ".PPPPPPPPPPPPPP.",
        ".PPPPPPPPPPPPPP.",
        "PPPPPPPPPPPPPPPP",
        "PPPPWWWWWWWWPPPP",
        "PPPPPPPPPPPPPPPP",
        "WWWWWWWWWWWWWWWW"
    ], palette: basePalette))

    public static func enemySprite(enemy: EnemyEntity, theme: LevelTheme, frame: Int) -> PixelSprite {
        if enemy.phase == .hiddenInPipe {
            return PixelSprite.empty(width: Int(enemy.width), height: Int(enemy.height))
        }
        let positive = (frame + enemy.animFrame) >= 0 ? (frame + enemy.animFrame) : -(frame + enemy.animFrame)
        let toggle = (positive / 8) % 2
        let upsideDown = (enemy.phase == .flippedDead)

        switch enemy.kind {
        case .goomba:
            let useUnderground = (theme == .underground || theme == .castle)
            if enemy.phase == .squished {
                return useUnderground ? goombaSquishedUnderground : goombaSquishedOverworld
            }
            let frames = useUnderground ? goombaUndergroundFrames : goombaOverworldFrames
            return frames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .koopaGreen:
            if enemy.phase == .shellIdle || enemy.phase == .shellSpinning {
                return koopaGreenShells[0].resolve(facing: enemy.facing, upsideDown: upsideDown)
            } else if enemy.phase == .shellReviving {
                return koopaGreenShells[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)
            }
            return koopaGreenWalk[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .koopaRed:
            if enemy.phase == .shellIdle || enemy.phase == .shellSpinning {
                return koopaRedShells[0].resolve(facing: enemy.facing, upsideDown: upsideDown)
            } else if enemy.phase == .shellReviving {
                return koopaRedShells[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)
            }
            return koopaRedWalk[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .paratroopaGreen:
            return paratroopaGreenWalk[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .paratroopaRed:
            return paratroopaRedWalk[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .buzzyBeetle:
            if enemy.phase == .shellIdle || enemy.phase == .shellSpinning || enemy.phase == .shellReviving {
                return buzzyShellPair.resolve(facing: enemy.facing, upsideDown: upsideDown)
            }
            return buzzyWalkFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .piranhaPlant:
            return piranhaFrames[toggle].resolve(facing: .left, upsideDown: upsideDown)

        case .hammerBro:
            let idx = (enemy.phase == .throwing) ? 1 : toggle
            return hammerBroWalkFrames[idx].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .lakitu:
            let idx = (enemy.phase == .throwing) ? 1 : 0
            return lakituFrames[idx].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .spiny:
            return spinyFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .spinyEgg:
            return spinyEggFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .bulletBill:
            return bulletBillPair.resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .blooper:
            return blooperFrames[toggle].resolve(facing: .left, upsideDown: upsideDown)

        case .cheepRed:
            return cheepRedFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .cheepGrey:
            return cheepGreyFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .podobo:
            let fallingDown = enemy.vy > 0.1 || upsideDown
            return podoboFrames[toggle].resolve(facing: .left, upsideDown: fallingDown)

        case .fireBarClockwise, .fireBarCounterClockwise:
            return fireBarFrames[(positive / 4) % 2]

        case .bowser:
            return bowserFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .toad:
            return toadPair.left

        case .princess:
            return princessPair.left
        }
    }

    // MARK: - Pre-baked Item Sprites (16x16)

    private static let superMushroomSprite = PixelSprite.fromGrid([
        ".....KKKKKK.....",
        "...KKRRRRRRKK...",
        "..KRRWWWWWRRRK..",
        ".KRRWWWWWWWRRRK.",
        ".KRRWWWWWWWRWWK.",
        "KRRRRWWWWWRWWWRK",
        "KRRRRRRRRRRWWWRK",
        "KWWWRRRRRRRRWWWK",
        "KWWWRRRRRRRRRRRK",
        "KKKKKKKKKKKKKKKK",
        "..KKSSSSSSSSKK..",
        "..KSSSKSSKSSSK..",
        "..KSSSKSSKSSSK..",
        "..KSSSSSSSSSSK..",
        "...KKSSSSSSKK...",
        "....KKKKKKKK...."
    ], palette: basePalette)

    private static let oneUpMushroomSprite: PixelSprite = {
        var gPal = basePalette
        gPal["R"] = NESPalette.pipeGreen
        gPal["W"] = NESPalette.marioSkin
        return PixelSprite.fromGrid([
            ".....KKKKKK.....",
            "...KKRRRRRRKK...",
            "..KRRWWWWWRRRK..",
            ".KRRWWWWWWWRRRK.",
            ".KRRWWWWWWWRWWK.",
            "KRRRRWWWWWRWWWRK",
            "KRRRRRRRRRRWWWRK",
            "KWWWRRRRRRRRWWWK",
            "KWWWRRRRRRRRRRRK",
            "KKKKKKKKKKKKKKKK",
            "..KKSSSSSSSSKK..",
            "..KSSSKSSKSSSK..",
            "..KSSSKSSKSSSK..",
            "..KSSSSSSSSSSK..",
            "...KKSSSSSSKK...",
            "....KKKKKKKK...."
        ], palette: gPal)
    }()

    private static let fireFlowerFrames: [PixelSprite] = {
        let outerColors: [UInt32] = [NESPalette.marioRed, NESPalette.questionOrange, NESPalette.pipeGreen, NESPalette.marioSkin]
        let innerColors: [UInt32] = [NESPalette.marioSkin, NESPalette.pureWhite, NESPalette.marioSkin, NESPalette.marioRed]
        return (0..<4).map { i in
            var fPal = basePalette
            fPal["R"] = outerColors[i]
            fPal["S"] = innerColors[i]
            return PixelSprite.fromGrid([
                "....KKKKKKKK....",
                "..KKRRRRRRRRKK..",
                ".KRRSSSSSSSSRRK.",
                "KRRSSWWWWWWSSRRK",
                "KRRSWWKWWKWWSRRK",
                "KRRSWWKWWKWWSRRK",
                "KRRSSWWWWWWSSRRK",
                ".KRRSSSSSSSSRRK.",
                "..KKRRRRRRRRKK..",
                "....KKGGGGKK....",
                ".KKK..KGGK..KKK.",
                "KGGGK.KGGK.KGGGK",
                "KGGGGKKGGKKGGGGK",
                ".KGGGGGGGGGGGGK.",
                "..KKKKGGGGKKKK..",
                "......KKKK......"
            ], palette: fPal)
        }
    }()

    private static let starmanFrames: [PixelSprite] = {
        let bodyColors: [UInt32] = [NESPalette.marioSkin, NESPalette.pureWhite, NESPalette.marioRed, NESPalette.pipeLightGreen]
        return (0..<4).map { i in
            var sPal = basePalette
            sPal["S"] = bodyColors[i]
            return PixelSprite.fromGrid([
                ".......KK.......",
                "......KSSK......",
                "......KSSK......",
                ".....KSSSSK.....",
                "KKKKKKSSSSKKKKKK",
                "KSSSSSSSSSSSSSSK",
                ".KSSSSKSSKSSSSK.",
                "..KSSSKSSKSSSK..",
                "...KSSSSSSSSK...",
                "...KSSSSSSSSK...",
                "..KSSSSSSSSSSK..",
                "..KSSSSKKSSSSK..",
                ".KSSSSK..KSSSSK.",
                ".KSSKK....KKSSK.",
                "KKKK........KKKK",
                "................"
            ], palette: sPal)
        }
    }()

    private static let emergingCoinFrames: [PixelSprite] = [
        PixelSprite.fromGrid(coinTileGrid, palette: basePalette),
        PixelSprite.fromGrid([
            ".....KKKKKK.....",
            "....KSSSSSSK....",
            "....KSHSSZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSSZSK....",
            "....KSSSSSSK....",
            ".....KKKKKK.....",
            "................",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "......KKKK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KHSK......",
            "......KKKK......",
            "................",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            ".....KKKKKK.....",
            "....KSSSSSSK....",
            "....KSHSSZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSKZSK....",
            "....KSHSSZSK....",
            "....KSSSSSSK....",
            ".....KKKKKK.....",
            "................",
            "................"
        ], palette: basePalette)
    ]

    private static let staticCoinFrames: [PixelSprite] = {
        let golds = [NESPalette.marioSkin, NESPalette.questionOrange, NESPalette.questionBronze, NESPalette.questionOrange]
        return golds.map { c in
            var cPal = basePalette
            cPal["S"] = c
            return PixelSprite.fromGrid(coinTileGrid, palette: cPal)
        }
    }()

    private static let vineFrames: [PixelSprite] = [
        PixelSprite.fromGrid([
            "......KLLK......",
            "..KKKKKGGK......",
            ".KLLLLKGGK......",
            ".KGGGGKGGK......",
            "..KKKKKLLK......",
            "......KGGKKKKK..",
            "......KGGKLLLLK.",
            "......KGGKGGGGK.",
            "......KLLKKKKK..",
            "..KKKKKGGK......",
            ".KLLLLKGGK......",
            ".KGGGGKGGK......",
            "..KKKKKLLK......",
            "......KGGKKKKK..",
            "......KGGKLLLLK.",
            "......KLLKKKKK.."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "......KLLK......",
            "......KGGKKKKK..",
            "......KGGKLLLLK.",
            "......KGGKGGGGK.",
            "......KLLKKKKK..",
            "..KKKKKGGK......",
            ".KLLLLKGGK......",
            ".KGGGGKGGK......",
            "..KKKKKLLK......",
            "......KGGKKKKK..",
            "......KGGKLLLLK.",
            "......KGGKGGGGK.",
            "......KLLKKKKK..",
            "..KKKKKGGK......",
            ".KLLLLKGGK......",
            "..KKKKKLLK......"
        ], palette: basePalette)
    ]

    public static func itemSprite(item: ItemEntity, frame: Int) -> PixelSprite {
        let positive = (frame + item.animFrame) >= 0 ? (frame + item.animFrame) : -(frame + item.animFrame)
        switch item.kind {
        case .superMushroom:
            return superMushroomSprite
        case .oneUpMushroom:
            return oneUpMushroomSprite
        case .fireFlower:
            return fireFlowerFrames[(positive / 4) % 4]
        case .starman:
            return starmanFrames[(positive / 4) % 4]
        case .emergingCoin:
            return emergingCoinFrames[(positive / 3) % 4]
        case .staticCoin:
            return staticCoinFrames[(positive / 8) % 4]
        case .vine:
            return vineFrames[(positive / 12) % 2]
        }
    }

    // MARK: - Pre-baked Projectile Sprites

    private static let fireballFrames: [PixelSprite] = [
        PixelSprite.fromGrid([
            "..RRRR..",
            ".RRSSRR.",
            "RRSSWWRR",
            "RSSWWSSR",
            "RSSSSSSR",
            ".RRRRRR.",
            "..RRRR..",
            "........"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "..OOOO..",
            ".OORROO.",
            "OORRWWRR",
            "ORRWWRRO",
            "OORRSROO",
            ".OOOOOO.",
            "....OO..",
            "........"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "........",
            "..RRRR..",
            ".RRRRRR.",
            "RSSSSSSR",
            "RSSWWSSR",
            "RRSSWWRR",
            ".RRSSRR.",
            "..RRRR.."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "........",
            "..OO....",
            ".OOOOOO.",
            "OORSRROO",
            "ORRWWRRO",
            "RRWWRROO",
            ".OORROO.",
            "..OOOO.."
        ], palette: basePalette)
    ]

    private static let hammerFrames: [PixelSprite] = [
        PixelSprite.fromGrid([
            "....KKKKKKKK....",
            "...KAAAAAAAAK...",
            "...KAEEEEEEAK...",
            "...KAAAAAAAAK...",
            "....KKKKKKKK....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KBBK.....",
            ".......KKKK.....",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "..........KKKK..",
            ".........KAAAAK.",
            ".........KAEEAK.",
            ".........KAEEAK.",
            ".KKKKKKKKKAAAAK.",
            "KBBBBBBBBBKAEEAK",
            "KBBBBBBBBBKAEEAK",
            ".KKKKKKKKKAAAAK.",
            ".........KAAAAK.",
            "..........KKKK..",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "................",
            ".....KKKK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            ".....KBBK.......",
            "....KKKKKKKK....",
            "...KAAAAAAAAK...",
            "...KAEEEEEEAK...",
            "...KAAAAAAAAK...",
            "....KKKKKKKK...."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "..KKKK..........",
            ".KAAAAK.........",
            ".KAEEAK.........",
            ".KAEEAK.........",
            ".KAAAAKKKKKKKKK.",
            "KAEEAKBBBBBBBBBK",
            "KAEEAKBBBBBBBBBK",
            ".KAAAAKKKKKKKKK.",
            ".KAAAAK.........",
            "..KKKK..........",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette)
    ]

    private static let bowserFlameLeftFrames: [PixelSprite] = [
        PixelSprite.fromGrid([
            "....RRRRRRRRRR..RRRR....",
            "..RRRRSSSSSSSSRRRRRR..RR",
            ".RRSSSSWWWWWWSSSSSSRRRR.",
            "RRSSWWWWWWWWWWWWSSSSRRRR",
            "RRSSWWWWWWWWWWWWSSSSRRRR",
            ".RRSSSSWWWWWWSSSSSSRRRR.",
            "..RRRRSSSSSSSSRRRRRR..RR",
            "....RRRRRRRRRR..RRRR...."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "...RRRRRRRRRRRR....RRR..",
            ".RRRRSSSSSSSSSSRRRRRRR..",
            "RRSSSSWWWWWWWWSSSSRRRRRR",
            "RSSWWWWWWWWWWWWWWSSSRRRR",
            "RSSWWWWWWWWWWWWWWSSSRRRR",
            "RRSSSSWWWWWWWWSSSSRRRRRR",
            ".RRRRSSSSSSSSSSRRRRRRR..",
            "...RRRRRRRRRRRR....RRR.."
        ], palette: basePalette)
    ]

    private static let bowserFlameRightFrames: [PixelSprite] = bowserFlameLeftFrames.map { $0.flippedHorizontally() }

    public static func projectileSprite(projectile: ProjectileEntity, frame: Int) -> PixelSprite {
        let positive = (frame + projectile.animFrame) >= 0 ? (frame + projectile.animFrame) : -(frame + projectile.animFrame)
        switch projectile.kind {
        case .marioFireball:
            return fireballFrames[(positive / 3) % 4]
        case .hammer:
            return hammerFrames[(positive / 4) % 4]
        case .bowserFlame:
            let idx = (positive / 4) % 2
            return bowserFlameLeftFrames[idx]
        }
    }

    // MARK: - Pre-baked Scenery Decorations & Goal Flags

    private static func buildCloud(midCount: Int, palette: [Character: UInt32]) -> PixelSprite {
        let left = [
            "..........KKKKKK",
            "........KKWWWWWW",
            ".......KWWWWWWWW",
            "......KWWWWWWWWW",
            ".....KWWWWWWWWWW",
            "...KKWWWWWWWWWWW",
            "..KWWWWWWWWWWWWW",
            ".KWWWWWWWWWWWWWW",
            ".KWWWWWWWWWWWWWW",
            "KWWWWWWWWWWWWWWW",
            "KWWWWWWWWWWWWWWW",
            "KWWWWWWWWWWKWWWW",
            "KWWWWWWWWWWKWWWW",
            "KWWWWWWWWWWWWWWW",
            "KWWWWWWWWWWWWWWW",
            ".KWWWWWWWWWWWWWW",
            ".KUWWWWWWWWWWWWW",
            "..KUUWWWWWWWWWWW",
            "...KKUUUUWWWWUUU",
            ".....KKKKUUUUUUU",
            ".........KKKKKKK",
            "................",
            "................",
            "................"
        ]
        let mid = [
            "KKKKKK....KKKKKK",
            "WWWWWWKKKKWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWKWWWWWWKWWWWWW",
            "WWKWWWWWWKWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "UUUUWWWWUUUUWWWW",
            "UUUUUUUUUUUUUUUU",
            "KKKKKKKKKKKKKKKK",
            "................",
            "................",
            "................"
        ]
        let right = [
            "KKKKKK..........",
            "WWWWWWKK........",
            "WWWWWWWWK.......",
            "WWWWWWWWWK......",
            "WWWWWWWWWWK.....",
            "WWWWWWWWWWWKK...",
            "WWWWWWWWWWWWWK..",
            "WWWWWWWWWWWWWWK.",
            "WWWWWWWWWWWWWWK.",
            "WWWWWWWWWWWWWWWK",
            "WWWWWWWWWWWWWWWK",
            "WWWWKWWWWWWWWWWK",
            "WWWWKWWWWWWWWWWK",
            "WWWWWWWWWWWWWWWK",
            "WWWWWWWWWWWWWWWK",
            "WWWWWWWWWWWWWWK.",
            "WWWWWWWWWWWWWUK.",
            "WWWWWWWWWWWUUK..",
            "UUUWWWWUUUUKK...",
            "UUUUUUUKKKK.....",
            "KKKKKKK.........",
            "................",
            "................",
            "................"
        ]
        let rows = (0..<24).map { r in
            var s = left[r]
            for _ in 0..<midCount { s += mid[r] }
            s += right[r]
            return s
        }
        return PixelSprite.fromGrid(rows, palette: palette)
    }

    private static func buildBush(midCount: Int, palette: [Character: UInt32]) -> PixelSprite {
        let left = [
            "..........KKKKKK",
            "........KKLLLLLL",
            ".......KLLLLLLLL",
            "......KLLLLLLLLL",
            "....KKLLLLLLLLLL",
            "...KLLLLLLLLLLLL",
            "..KLLLLLLGLLLLLL",
            ".KLLLLLLLGLLLLLL",
            ".KLLLLLLLLLLLLLL",
            "KLLLLLLLLLLLLLLL",
            "KLLLLLLLLLLLLLLL",
            "KLLLGGGGLLLLLLLL",
            "KLLGGGGGGGGLLLLL",
            "KLLGGGGGGGGGGLLL",
            "KGGGGGGGGGGGGGGG",
            "GGGGGGGGGGGGGGGG"
        ]
        let mid = [
            "KKKKKK....KKKKKK",
            "LLLLLLKKKKLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLGLLLLLLGLLLL",
            "LLLLGLLLLLLGLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLGGGGLLLLGGGG",
            "LLGGGGGGGGLLGGGG",
            "GGGGGGGGGGGGGGGG",
            "GGGGGGGGGGGGGGGG",
            "GGGGGGGGGGGGGGGG"
        ]
        let right = [
            "KKKKKK..........",
            "LLLLLLKK........",
            "LLLLLLLLK.......",
            "LLLLLLLLLK......",
            "LLLLLLLLLLKK....",
            "LLLLLLLLLLLLK...",
            "LLLLLLGLLLLLLK..",
            "LLLLLLGLLLLLLLK.",
            "LLLLLLLLLLLLLLK.",
            "LLLLLLLLLLLLLLLK",
            "LLLLLLLLLLLLLLLK",
            "LLLLLLLLGGGGLLLK",
            "LLLLLGGGGGGGGLGK",
            "LLLGGGGGGGGGGGGK",
            "GGGGGGGGGGGGGGGK",
            "GGGGGGGGGGGGGGGG"
        ]
        let rows = (0..<16).map { r in
            var s = left[r]
            for _ in 0..<midCount { s += mid[r] }
            s += right[r]
            return s
        }
        return PixelSprite.fromGrid(rows, palette: palette)
    }

    private static func buildHill(widthPx: Int, heightPx: Int, palette: [Character: UInt32]) -> PixelSprite {
        let cx = widthPx / 2
        let spots: [(Int, Int)] = [
            (10, -4), (10, 4),
            (22, -13), (22, 0), (22, 13),
            (34, -22), (34, -7), (34, 8), (34, 22)
        ]
        var rows = [String]()
        rows.reserveCapacity(heightPx)
        for y in 0..<heightPx {
            let halfW = min(cx, 3 + y)
            let leftX = cx - halfW
            let rightX = cx + halfW - 1
            var chars = [Character]()
            chars.reserveCapacity(widthPx)
            for x in 0..<widthPx {
                if x < leftX || x > rightX {
                    chars.append(".")
                } else if x == leftX || x == rightX || (y == 0 && x >= leftX && x <= rightX) {
                    chars.append("K")
                } else if y == 1 && (x == leftX + 1 || x == rightX - 1) {
                    chars.append("K")
                } else if x <= leftX + 2 && y > 1 {
                    chars.append("L")
                } else {
                    let relX = x - cx
                    var isSpot = false
                    for (sy, sx) in spots {
                        if y >= sy && y <= sy + 2 && (relX == sx || relX == sx + 1) {
                            isSpot = true
                            break
                        }
                    }
                    chars.append(isSpot ? "K" : "G")
                }
            }
            rows.append(String(chars))
        }
        return PixelSprite.fromGrid(rows, palette: palette)
    }

    private static let fenceSprite = PixelSprite.fromGrid([
        "...KK......KK...",
        "..KWWK....KWWK..",
        ".KWWWWK..KWWWWK.",
        ".KWEEWK..KWEEWK.",
        "KKKKWWWWKKKKWWWW",
        "KWWWWWWWWWWWWWWK",
        "KWEEEEEEEEEEEEWK",
        "KKKKKKKKKKKKKKKK",
        ".KWEEWK..KWEEWK.",
        ".KWEEWK..KWEEWK.",
        "KKKKWWWWKKKKWWWW",
        "KWWWWWWWWWWWWWWK",
        "KWEEEEEEEEEEEEWK",
        "KKKKKKKKKKKKKKKK",
        ".KWEEWK..KWEEWK.",
        ".KWEEWK..KWEEWK."
    ], palette: basePalette)

    private static func buildSmallTree(palette: [Character: UInt32]) -> PixelSprite {
        PixelSprite.fromGrid([
            "....KKKKKKKK....",
            "..KKLLLLLLLLKK..",
            ".KLLLLGGGGGGGGK.",
            ".KLLLGGGGGGGGGK.",
            "KLLLGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLLGGGGGGDDDDGGK",
            ".KGGGGGGDDDDDDK.",
            ".KDDDDDDDDDDDDK.",
            "..KKDDDDDDDDKK..",
            "....KKKKKKKK....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK....."
        ], palette: palette)
    }

    private static func buildLargeTree(palette: [Character: UInt32]) -> PixelSprite {
        PixelSprite.fromGrid([
            "....KKKKKKKK....",
            "..KKLLLLLLLLKK..",
            ".KLLLLGGGGGGGGK.",
            "KLLLGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            ".KGGGGDDDDDDDDK.",
            "..KKDDDDDDDDKK..",
            "...KKLLLLLLKK...",
            ".KKLLLGGGGGGGKK.",
            "KLLLGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLLGGGGGGGGGGGGK",
            "KLGGGGGGDDDDDDGK",
            ".KGGGGDDDDDDDDK.",
            ".KDDDDDDDDDDDDK.",
            "..KKDDDDDDDDKK..",
            "....KKKKKKKK....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK.....",
            ".....KMBBMK....."
        ], palette: palette)
    }

    // Pre-baked Decoration Cache: [isSnow ? 1 : 0][decorationIndex]
    private static let decorationCache: [[PixelSprite]] = {
        let kinds = DecorationKind.allCases
        var snowPal = basePalette
        snowPal["G"] = NESPalette.castleSilver
        snowPal["L"] = NESPalette.pureWhite
        snowPal["D"] = NESPalette.castleGrey

        return [basePalette, snowPal].map { pal in
            kinds.map { kind in
                switch kind {
                case .cloudSmall:  return buildCloud(midCount: 0, palette: basePalette)
                case .cloudMedium: return buildCloud(midCount: 1, palette: basePalette)
                case .cloudLarge:  return buildCloud(midCount: 2, palette: basePalette)
                case .hillSmall:   return buildHill(widthPx: 48, heightPx: 32, palette: pal)
                case .hillLarge:   return buildHill(widthPx: 80, heightPx: 48, palette: pal)
                case .bushSmall:   return buildBush(midCount: 0, palette: pal)
                case .bushMedium:  return buildBush(midCount: 1, palette: pal)
                case .bushLarge:   return buildBush(midCount: 2, palette: pal)
                case .fence:       return fenceSprite
                case .treeSmall:   return buildSmallTree(palette: pal)
                case .treeLarge:   return buildLargeTree(palette: pal)
                }
            }
        }
    }()

    @inline(__always)
    private static func decorationIndex(_ kind: DecorationKind) -> Int {
        switch kind {
        case .cloudSmall:  return 0
        case .cloudMedium: return 1
        case .cloudLarge:  return 2
        case .hillSmall:   return 3
        case .hillLarge:   return 4
        case .bushSmall:   return 5
        case .bushMedium:  return 6
        case .bushLarge:   return 7
        case .fence:       return 8
        case .treeSmall:   return 9
        case .treeLarge:   return 10
        }
    }

    @inline(__always)
    public static func decorationSprite(kind: DecorationKind, theme: LevelTheme) -> PixelSprite {
        let snowIdx = (theme == .snow || theme == .snowNight) ? 1 : 0
        return decorationCache[snowIdx][decorationIndex(kind)]
    }

    private static let prebakedFlagpoleFlag = PixelSprite.fromGrid([
        "..............KK",
        "............KKLK",
        "..........KKLLLK",
        "........KKLLWWLK",
        "......KKLLWWWWLK",
        "....KKLLLLWKWWLK",
        "..KKLLLLLLWWWWLK",
        "KKLLLLLLLLLWWLLK",
        "..KKLLLLGGWWLLGK",
        "....KKGGGGGGGGGK",
        "......KKGGGGGGGK",
        "........KKGGGGGK",
        "..........KKGGGK",
        "............KKGK",
        "..............KK",
        "................"
    ], palette: basePalette)

    private static let prebakedCastleStarFlag = PixelSprite.fromGrid([
        ".KK.............",
        ".KRKK...........",
        ".KRRRKK.........",
        ".KRRWRRKK.......",
        ".KRWWWRRRKK.....",
        ".KWWWWWRRRRKK...",
        ".KRRWWWRRRRRRKK.",
        ".KRWWWRRRRRRRRK.",
        ".KRRWRRRRRRRKK..",
        ".KRRRRRRRRKK....",
        ".KRRRRRRKK......",
        ".KRRRRKK........",
        ".KRRKK..........",
        ".KK.............",
        ".KK.............",
        ".KK............."
    ], palette: basePalette)

    @inline(__always)
    public static func flagpoleFlagSprite() -> PixelSprite {
        prebakedFlagpoleFlag
    }

    @inline(__always)
    public static func castleStarFlagSprite() -> PixelSprite {
        prebakedCastleStarFlag
    }
}
