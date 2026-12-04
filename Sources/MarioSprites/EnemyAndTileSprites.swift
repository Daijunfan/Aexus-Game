import Foundation
import MarioCore

// MARK: - Authentic 1985 NES CHR-ROM Enemy, Tile, Item, Projectile, Scenery & Flag Sprite Atlas
// Pixel-exact reconstructions from 1985 Super Mario Bros. CHR-ROM & NTSC 2C02 palettes.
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

    private static func themedBlockPalette(
        base: Character = "M",
        highlight: Character = "H",
        shadow: Character = "K",
        for theme: LevelTheme
    ) -> [Character: UInt32] {
        var pal = basePalette
        switch theme {
        case .overworld, .overworldNight, .athletic:
            pal[base] = NESPalette.brickRed
            pal[highlight] = NESPalette.brickHighlight
            pal[shadow] = NESPalette.nightBlack
        case .athleticNight:
            pal[base] = NESPalette.brickRed
            pal[highlight] = NESPalette.brickHighlight
            pal[shadow] = NESPalette.castleGrey
        case .underground:
            // Authentic 1985 1-2 / Coin Vault 2C02 underground palette ($1C teal + $3C cyan + $0F/$0C shadow)
            pal[base] = NESPalette.undergroundTeal
            pal[highlight] = NESPalette.undergroundCyan
            pal[shadow] = NESPalette.nightBlack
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

    // MARK: - 16x16 Canonical CHR-ROM Tile Grids

    // 1:1 1985 CHR-ROM ($B4-$B7) asymmetric 4-stone rounded cobblestone ground
    private static let groundGrid: [String] = [
        "MHHHHHHHHKMHHHHM",
        "HMMMMMMMMKHMMMMK",
        "HMMMMMMMMKHMMMMK",
        "HMMMMMMMMKHMMMMK",
        "HMMMMMMMMKHKMMMK",
        "HMMMMMMMMKMKKKKM",
        "HMMMMMMMMKHHHHHK",
        "HMMMMMMMMKHMMMMK",
        "HMMMMMMMMKHMMMMK",
        "HMMMMMMMMKHMMMMK",
        "KKMMMMMMKHMMMMMK",
        "HHKKMMMMKHMMMMMK",
        "HMHHKKKKHMMMMMMK",
        "HMMMHHHKHMMMMMMK",
        "HMMMMMMKHMMMMMKK",
        "MKKKKKKMHKKKKKKM"
    ]

    // 1:1 1985 CHR-ROM Overworld brick (sunlit top edge + 4 courses of staggered mortar)
    private static let brickOverworldGrid: [String] = [
        "HHHHHHHHHHHHHHHH",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "KKKKKKKKKKKKKKKK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Underground / Castle seamless 4-course masonry brick (zero top-row striping when stacked)
    private static let brickMasonryGrid: [String] = [
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "KKKKKKKKKKKKKKKK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Indoor Castle 4-color 3D ashlar stone masonry ($5E/$5F from `mw_SMB_W1-4_Fake_Bowser_Screenshot.png`)
    private static let castleStoneAshlarGrid: [String] = [
        "WWKGWWWWWWKGWWWW",
        "BBKGWBBBBBKGWBBB",
        "BBKGWBBBBBKGWBBB",
        "BBKGWBBBBBKGWBBB",
        "BBKGWBBBBBKGWBBB",
        "BBKGWBBBBBKGWBBB",
        "KKKGKKKKKKKGKKKK",
        "GGGGGGGGGGGGGGGG",
        "WWWWWWKGWWWWWWKG",
        "WBBBBBKGWBBBBBKG",
        "WBBBBBKGWBBBBBKG",
        "WBBBBBKGWBBBBBKG",
        "WBBBBBKGWBBBBBKG",
        "WBBBBBKGWBBBBBKG",
        "KKKKKKKGKKKKKKKG",
        "GGGGGGGGGGGGGGGG"
    ]

    private static let castleAshlarPalette: [Character: UInt32] = [
        ".": NESColor.transparent,
        "W": NESPalette.pureWhite,    // #FCFCFC top-left highlight bevel
        "B": NESPalette.castleSilver, // #BCBCBC light stone face
        "K": NESPalette.castleGrey,   // #747474 bottom-right shadow bevel
        "G": NESPalette.nightBlack    // #000000 1px dark mortar seam
    ]

    // 1:1 1985 CHR-ROM Castle battlement crenels (`ref_nes_w1_1_fullmap.png` tile row 8)
    private static let castleBattlementGrid: [String] = [
        "HHHH.......HHHHH",
        "MMMH.......HMMMM",
        "MMMH.......HMMMM",
        "MMMH.......HMMMM",
        "MMMH.......HMMMM",
        "MMMH.......HMMMM",
        "MMMH.......HMMMM",
        "KKKHHHHHHHHHKKKK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "MMMMMMMKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "MMMKMMMMMMMKMMMM",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Castle tall arrow-slit windows (`ref_nes_w1_1_fullmap.png` tile row 9)
    private static let castleWindowLeftGrid: [String] = [
        "MMMMMMMKKKKKKKKK",
        "MMMMMMMKKKKKKKKK",
        "MMMMMMMKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "MMMMMMMKKKKKKKKK",
        "MMMMMMMKKKKKKKKK",
        "MMMMMMMKKKKKKKKK",
        "KKKKKKKKKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "MMMKMMMMKKKKKKKK",
        "KKKKKKKKKKKKKKKK"
    ]

    private static let castleWindowRightGrid: [String] = [
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKMMMMMMMK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKMMMKMMMM",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Castle arched doorway top (`ref_nes_w1_1_fullmap.png` tile row 11)
    private static let castleDoorTopGrid: [String] = [
        "MMMMMKKKKKKMMMMK",
        "MMMKKKKKKKKKKMMK",
        "MMKKKKKKKKKKKKMK",
        "KKKKKKKKKKKKKKKK",
        "MKKKKKKKKKKKKKKM",
        "MKKKKKKKKKKKKKKM",
        "KKKKKKKKKKKKKKKK",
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

    // 1:1 1985 CHR-ROM Staircase / Pyramid 45-degree mitered bevel block (`Exact W1-1 Stair HardBlock`)
    private static let hardBlockGrid: [String] = [
        "MHHHHHHHHHHHHHHK",
        "HMHHHHHHHHHHHHKK",
        "HHMHHHHHHHHHHKKK",
        "HHHMHHHHHHHHKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHHMMMMMMMMKKKK",
        "HHHKKKKKKKKKMKKK",
        "HHKKKKKKKKKKKMKK",
        "HKKKKKKKKKKKKKMK",
        "KKKKKKKKKKKKKKKM"
    ]

    // 1:1 1985 CHR-ROM Question Block (`Exact W1-1 Question Block` + `mw_SMB_Castle_Question_Block.png`)
    private static let questionGrid: [String] = [
        ".MMMMMMMMMMMMMM.",
        "MSSSSSSSSSSSSSSK",
        "MSKSSSSSSSSSSKSK",
        "MSSSSMMMMMSSSSSK",
        "MSSSMMKKKMMSSSSK",
        "MSSSMMKSSMMKSSSK",
        "MSSSMMKSSMMKSSSK",
        "MSSSSKKSMMMKSSSK",
        "MSSSSSSMMKKKSSSK",
        "MSSSSSSMMKSSSSSK",
        "MSSSSSSSKKSSSSSK",
        "MSSSSSSMMSSSSSSK",
        "MSSSSSSMMKSSSSSK",
        "MSKSSSSSKKSSSKSK",
        "MSSSSSSSSSSSSSSK",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Empty / Used Block (`mw_SMB1_Empty_Block.png`)
    private static let usedBlockGrid: [String] = [
        ".KKKKKKKKKKKKKK.",
        "KMMMMMMMMMMMMMMK",
        "KMKMMMMMMMMMMKMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMMMMMMMMMMMMMMK",
        "KMKMMMMMMMMMMKMK",
        "KMMMMMMMMMMMMMMK",
        ".KKKKKKKKKKKKKK."
    ]

    // 1:1 1985 CHR-ROM Warp Pipes (`mw_SMBWarpPipeForked.png` with authentic 2-bit dithered cylinder shading)
    private static let pipeTopLeftGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KLLLLLLLLLLLLLLL",
        "KGGGGGLLLLLLGGGG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KLLLGGLLLLLLGLLG",
        "KKKKKKKKKKKKKKKK",
        "..KKKKKKKKKKKKKK"
    ]

    private static let pipeTopRightGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "LLLLLLLLLLLLLLLK",
        "GGGGGGGGGGGGGGGK",
        "GGGGGGGGGLGLGLLK",
        "GGGGGGGGGGLGLLLK",
        "GGGGGGGGGLGLGLLK",
        "GGGGGGGGGGLGLLLK",
        "GGGGGGGGGLGLGLLK",
        "GGGGGGGGGGLGLLLK",
        "GGGGGGGGGLGLGLLK",
        "GGGGGGGGGGLGLLLK",
        "GGGGGGGGGLGLGLLK",
        "GGGGGGGGGGLGLLLK",
        "GGGGGGGGGLGLGLLK",
        "KKKKKKKKKKKKKKKK",
        "KKKKKKKKKKKKKK.."
    ]

    private static let pipeBodyLeftGrid: [String] = Array(repeating: "..KLLLGGLLLLLGLL", count: 16)

    private static let pipeBodyRightGrid: [String] = (0..<16).map { r in
        (r & 1) == 0 ? "GGGGGGGGLGLLLK.." : "GGGGGGGGGLGLLK.."
    }

    private static let sidePipeTopLeftGrid: [String] = [
        "KKKKKKKKKKKKKKK.",
        "KLLLLLLLLLLLLLKK",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KGGGGGGGGGGGGGKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKL"
    ]

    private static let sidePipeTopRightGrid: [String] = [
        "................",
        "KKKKKKKKKKKKKKKK",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "GGGGGGGGGGGGGGGG",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL"
    ]

    private static let sidePipeBottomLeftGrid: [String] = [
        "KLLLLLLLLLLLLLKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGGGGGGGGGGGGGKL",
        "KGLGLGLGLGLGLGKL",
        "KLGLGLGLGLGLGLKL",
        "KGLGLGLGLGLGLGKL",
        "KLLLLLLLLLLLLLKL",
        "KLLLLLLLLLLLLLKK",
        "KKKKKKKKKKKKKKK."
    ]

    private static let sidePipeBottomRightGrid: [String] = [
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GGGGGGGGGGGGGGGG",
        "GLGLGLGLGLGLGLGL",
        "LGLGLGLGLGLGLGLG",
        "GLGLGLGLGLGLGLGL",
        "LLLLLLLLLLLLLLLL",
        "LLLLLLLLLLLLLLLL",
        "KKKKKKKKKKKKKKKK",
        "................"
    ]

    // 1:1 1985 CHR-ROM Flagpole Ball & Shaft (`Exact Flagpole Ball` from `ref_nes_w1_1_fullmap.png`)
    private static let flagpoleTopGrid: [String] = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "......KKKK......",
        ".....KLGGGK.....",
        "....KLGGGGGK....",
        "....KLGGGGGK....",
        "....KGGGGGGK....",
        "....KGGGGGGK....",
        ".....KGGGGK.....",
        "......KKKK......",
        ".......LL.......",
        ".......LL......."
    ]

    private static let flagpoleShaftGrid: [String] = Array(repeating: ".......LL.......", count: 16)

    // 1:1 1985 CHR-ROM Suspension Bridge (`mw_SMB_Bridge.png` split cleanly across row-1 rail & row walkable logs)
    private static let bridgeRailGrid: [String] = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "L......LL......L",
        "LK.....LKL.....K",
        "L.K...KLL.K...KL",
        "L.K...KLL.K...KL",
        "L..KKK.LL..KKK.L",
        "L......LL......L",
        "L......LL......L",
        "L......LL......L"
    ]

    private static let bridgeGrid: [String] = [
        "KKK...KKKKK...KK",
        "HHHK.KHHHHHK.KHH",
        "HHMMMMMHHHMMMMMH",
        "HHMMMMMHHHMMMMMH",
        "HHMMMMMHHHMMMMMH",
        "HHMMMMMHHHMMMMMH",
        "HHHK.KHHHHHK.KHH",
        "KKK...KKKKK...KK",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................"
    ]

    // 1:1 1985 CHR-ROM Bowser Bridge (`mw_SMB_Bowser_Bridge.png`)
    private static let bowserBridgeGrid: [String] = [
        ".WWW.WWW.WWW.WWW",
        ".WWW.WWW.WWW.WWW",
        ".WWW.WWW.WWW.WWW",
        ".WWW.WWW.WWW.WWW",
        ".AAA.AAA.AAA.AAA",
        "RAAARAAARAAARAAA",
        "RAAARAAARAAARAAA",
        "RAAARAAARAAARAAA",
        "RAAARAAARAAARAAA",
        "RAAARAAARAAARAAA",
        "RAAARAAARAAARAAA",
        ".AAA.AAA.AAA.AAA",
        ".RRR.RRR.RRR.RRR",
        ".RRR.RRR.RRR.RRR",
        ".RRR.RRR.RRR.RRR",
        ".RRR.RRR.RRR.RRR"
    ]

    // 1:1 1985 CHR-ROM Bowser Bridge Diagonal Chain (`mw_SMB_W1-4_Fake_Bowser_Screenshot.png`)
    private static let bridgeChainGrid: [String] = [
        ".............WEW",
        "............W.EE",
        "............EE.E",
        "..........WE...E",
        "..........EE...E",
        "........WE.....E",
        ".......W.E.....A",
        ".......EE.......",
        ".....WE.........",
        "....W.E.........",
        "....EE..........",
        "..WE............",
        "..EE............",
        "WE..............",
        ".EA.............",
        "EE.............."
    ]

    // 1:1 1985 CHR-ROM Castle Axe (`1-4 Axe Tile` with 4-phase gold/amber/bronze shimmer)
    private static let axeBaseGrid: [String] = [
        ".SK.........S...",
        "SASS..MA..SSKS..",
        "SASSSSAASSSSKS..",
        "ASSSSSMASSSSS.S.",
        "ASSSSSMASSSSS.S.",
        "ASSSSSMASSSSS.S.",
        "ASSSSSMASSSSS.S.",
        "ASSSSSMASSSSS.S.",
        "SASSSSMASSSSKS..",
        ".ASS..MA...SKS..",
        ".SK...AA....S...",
        "......MA........",
        "......AA........",
        "......MA........",
        "......AA........",
        "......MA........"
    ]

    // 1:1 1985 CHR-ROM Castle Molten Lava Waves (`mw_SMB_W1-4_Fake_Bowser_Screenshot.png`)
    private static let lavaTopGrids: [[String]] = [
        [
            "...W.......W....",
            "..WRW.....WRW...",
            ".WRRW....WRRW...",
            "WRRRW..WWRRRW..W",
            "RRRRRWWRRRRRRWWR",
            "WRRRRRRRWRRRRRRR",
            "RWRRRRWWWRRRRRWW",
            "RWRRWWRRRWRRWWRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR"
        ],
        [
            ".......W.......W",
            "......WRW.....WR",
            "W....WRRW....WRR",
            "RW..WWRRRW..WWRR",
            "RRWWRRRRRRWWRRRR",
            "RRRRWRRRRRRRWRRR",
            "RRWWWRRRRRWWWRRR",
            "WWRRRWRRWWRRRWRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR",
            "RRRRRRRRRRRRRRRR"
        ]
    ]

    private static let lavaBodyGrid: [String] = Array(repeating: "RRRRRRRRRRRRRRRR", count: 16)

    // 1:1 1985 CHR-ROM Underwater Knotted Sea-Rock Ground (`mw_SMB_NES_World_2-2_Screenshot.png`)
    private static let underwaterGroundGrid: [String] = [
        "GGQQQQQQQQQQQQKG",
        "GQQQQGGGGGGGGGKK",
        "QQQGGQQQGGGGQQQK",
        "KQGGQQQQQGGQGGGQ",
        "GKGQQGGGGKQQGGGG",
        "GKGQQGGGGKQGGGGG",
        "GKGQGGGGGGKGGGGG",
        "KGGQGGGGGGKKGGGK",
        "QGKGQGGGGGKKKKQK",
        "QKQQQQGGGGKKKQKK",
        "QKQGGGQGGGGKKQGK",
        "QQGGGGGKGGKKQGGK",
        "QQGGGGGKGKKKQGKK",
        "QGGGGGGKKQQQQGKK",
        "QGGGGKKKKQGGGGKG",
        "GKKKKKKGKKKKKKKG"
    ]

    // 1:1 1985 CHR-ROM Underwater Coral Reef Block (`WaterPaletteData` 3-color: coralPink P, pureWhite W, crimson V)
    private static let coralGrid: [String] = [
        "...PPP....PPP...",
        "..PWWPV..PWWPV..",
        ".PWWWPPVVPWWWPV.",
        ".PWWPPPPPPWWWPV.",
        "..PPPPVVVPPPPVV.",
        "...PPVVVVVPPVV..",
        "..PPWWVVVVPPPV..",
        ".PWWPPVVVVPPWWV.",
        ".PWWPVVPPVVPPWV.",
        "..PPPVV..VVPPVV.",
        "...PPPV..VPPPV..",
        "..PWWPP..PPWWPV.",
        "..PWWPPVVPPWWPV.",
        "...PPPVVVVPPPV..",
        "...PPPPVVPPPPV..",
        "....VVVVVVVVV..."
    ]

    private static let treetopLeftGrid: [String] = [
        "....KKKKKKKKKKKK",
        "..KKLLLLLLLLLLLL",
        ".KLLLLLLGGGGLLLL",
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
        "LLLLGGGGLLLLGGGG",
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
        "LLLLGGGGLLLLLLK.",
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

    private static let treeTrunkGrid: [String] = (0..<16).map { r in
        (r & 3) == 0 ? "...KHHMMMMBBK..." : "...KHMMMMMBBK..."
    }

    private static let mushroomPlatLeftGrid: [String] = [
        ".....KKKKKKKKKKK",
        "...KKRRRRRRRRRRR",
        "..KRRRRWWWRRRRRR",
        ".KRRRRWWWWWRRRRR",
        ".KRRRRWWWWWRRRRR",
        "KRRRRRRWWWRRRRRR",
        "KRRRRRRRRRRRRRRR",
        "KWWWRRRRRRRRWWWR",
        "KWWWWRRRRRRWWWWW",
        "KWWWRRRRRRRRWWWR",
        ".KRRRRRRRRRRRRRR",
        "..KKKKKKKKKKKKKK",
        ".....KHHHHHHHHHH",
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
        "HHHHHHHHHHHHHHHH",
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
        "RWWWRRRRRRRRWWWK",
        "WWWWWRRRRRRWWWWK",
        "RWWWRRRRRRRRWWWK",
        "RRRRRRRRRRRRRRK.",
        "KKKKKKKKKKKKKK..",
        "HHHHHHHHHHK.....",
        "SSSSSSSSSK......",
        "KKKKKKKKK.......",
        "................"
    ]

    private static let mushroomStemGrid: [String] = [
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK...",
        "....KHHSSSMMK..."
    ]

    // 1:1 1985 CHR-ROM Cloud Platform (`mw_SMB_Coin_Heaven_Lift.png` / Cloud Bonus tile)
    private static let cloudPlatGrid: [String] = [
        "..KKKK....KKKK..",
        ".KWWWWK..KWWWWK.",
        "KWWWWWWKKWWWWWWK",
        "KWWWWWWWWWWWWWWK",
        "KWWWWKWWWWKWWWWK",
        "KWWWWKWWWWKWWWWK",
        "KWWWWWWWWWWWWWWK",
        "KWWWWWWWWWWWWWWK",
        "KUWWWWWWWWWWWWUK",
        "KUUWWWWWWWWWWUUK",
        ".KUUUWWWWWWUUUK.",
        "..KKKKUUUUUUKK..",
        "......KKKKKK....",
        "................",
        "................",
        "................"
    ]

    private static let springTopGrid: [String] = [
        "KKKKKKKKKKKKKKKK",
        "KRRRRRRRRRRRRRRK",
        "KRRWWWWWWWWWWWRK",
        "KKKKKKKKKKKKKKKK",
        "..KKWW......WWKK",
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
        "...KKWW....WWKK."
    ]

    private static let springBottomGrid: [String] = [
        "..KKWW......WWKK",
        "...KKWW....WWKK.",
        "....KKWW..WWKK..",
        ".....KKWWWWKK...",
        "....KKWWWWWWKK..",
        "...KKWW....WWKK.",
        "..KKWW......WWKK",
        "...KKWWWWWWWWKK.",
        "KKKKKKKKKKKKKKKK",
        "KRRRRRRRRRRRRRRK",
        "KRRWWWWWWWWWWWRK",
        "KKKKKKKKKKKKKKKK",
        "..KWWK....KWWK..",
        "..KAAK....KAAK..",
        ".KAAAAK..KAAAAK.",
        "KKKKKKKKKKKKKKKK"
    ]

    // 1:1 1985 CHR-ROM Bill Blaster Cannon with Skull Emblem (`mw_Bill_Blaster_Sprite_SMB.png`)
    private static let cannonTopGrid: [String] = [
        "HHH..........HHH",
        "HKKKHHHHHHHHHHKK",
        "HHHKKKKKKKKKKHHH",
        "HHHKHHHHHHHHHHHH",
        "HKKKHHHHHHHHHHKK",
        "HKKKKKKKKKKKKHKK",
        "HKKKKKKKKKKKKHKK",
        "HKKKKKKKKKKKKHKK",
        "HKKKKKHHHHKKKHKK",
        "HKKKKHKKKKMKKHKK",
        "HKKKHKKHHKKMKHKK",
        "HKKKHKHKKMKMKHKK",
        "HKKKHKHKKMKMKHKK",
        "HKKKHKKMMKKMHHKK",
        "HHHKHKKKKKKMKHHH",
        "HKK.HKKKKKKM.HKK"
    ]

    private static let cannonMidGrid: [String] = [
        "...HKKKKKKKKM...",
        "...HKKKKKKKKM...",
        "..HKKKKKKKKKKM..",
        "..HKKKKKKKKKKM..",
        ".HKKMMMMMMMMKKM.",
        ".HKMMMHHHHMMMKK.",
        "HKKMMHHHHHHMMKM.",
        "HKKMMHMHHMHMMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHHHHHHHHMKKM",
        "HKKMMMHMMHMMMKKM",
        "HKKMMMHHHHMMMKKM",
        "HKKKMMMMMMMMKKKM",
        "HKKKKKKKKKKKKKKM"
    ]

    private static let cannonBaseGrid: [String] = [
        ".HKKMMMMMMMMKKM.",
        ".HKMMMHHHHMMMKK.",
        "HKKMMHHHHHHMMKM.",
        "HKKMMHMHHMHMMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHMMHHMMHMKKM",
        "HKKMHHHHHHHHMKKM",
        "HKKMMMHMMHMMMKKM",
        "HKKMMMHHHHMMMKKM",
        "HKKKMMMMMMMMKKKM",
        "HKKKKKKKKKKKKKKM",
        ".HKKMMMMMMMMKKM.",
        "HKKMMMHHHHMMMKKM",
        "HKKKMMMMMMMMKKKM",
        "HKKKKKKKKKKKKKKM"
    ]

    // 1:1 1985 CHR-ROM Coin Tile (`mw_SMB_World_1-1_Bonus_Area.png` & `mw_SMB_NES_World_2-2_Screenshot.png`)
    private static let coinTileGrid: [String] = [
        "................",
        "................",
        ".....SSSSKK.....",
        "....SSSSSSKK....",
        "....SSMMSSKK....",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "...SSMSSKSSKK...",
        "....SSKKSSKK....",
        "....SSSSSSKK....",
        ".....SSSSKK....."
    ]

    // MARK: - Pre-Baked Tile Cache: [themeIndex][tileIndex][animPhase (0..3)]

    private static let transparentTile = PixelSprite.empty(width: 16, height: 16)

    private static let tileCache: [[[PixelSprite]]] = {
        let themes = LevelTheme.allCases
        let kinds = TileKind.allCases
        let questionColors: [UInt32] = [
            NESPalette.marioSkin,      // #FCA044 bright gold
            NESPalette.questionOrange, // #E45C10 warm amber
            NESPalette.questionBronze, // #AC7C00 deep bronze
            NESPalette.questionOrange  // #E45C10 warm amber
        ]

        return themes.map { theme in
            let tPal = themedBlockPalette(for: theme)

            // Theme-matched pipe palette (Overworld/Athletic green, Underground dark-teal/green, Snow silver-white)
            var pipePal = basePalette
            switch theme {
            case .snow, .snowNight:
                pipePal["G"] = NESPalette.castleSilver
                pipePal["L"] = NESPalette.pureWhite
            case .underground:
                pipePal["G"] = NESPalette.pipeGreen
                pipePal["L"] = NESPalette.pipeLightGreen
            case .castle:
                pipePal["G"] = NESPalette.castleGrey
                pipePal["L"] = NESPalette.castleSilver
            case .underwater:
                pipePal["G"] = NESPalette.pipeGreen
                pipePal["L"] = NESPalette.seafoamGreen
            default:
                break
            }

            // Theme-matched castle masonry palette (brick-red in Overworld/Night/Snow end-castles; grey stone in X-4 Castles)
            var castlePal = basePalette
            if theme == .castle {
                castlePal["M"] = NESPalette.castleSilver
                castlePal["H"] = NESPalette.pureWhite
                castlePal["K"] = NESPalette.castleGrey
            } else if theme == .snow || theme == .snowNight {
                castlePal["M"] = NESPalette.castleGrey
                castlePal["H"] = NESPalette.pureWhite
                castlePal["K"] = NESPalette.nightBlack
            }

            // Bill Blaster palette (pure 2C02 $30/$10/$00 in Castle & Night so zero non-2C02 colors exist!)
            var cannonPal = basePalette
            if theme == .castle || theme == .underground || theme == .overworldNight || theme == .athleticNight || theme == .snowNight {
                cannonPal["H"] = NESPalette.pureWhite
                cannonPal["M"] = NESPalette.castleSilver
                cannonPal["K"] = NESPalette.castleGrey
            }

            return kinds.map { kind in
                (0..<4).map { phase in
                    switch kind {
                    case .empty, .hiddenCoin, .hiddenOneUp:
                        return transparentTile

                    case .ground:
                        if theme == .underwater {
                            return PixelSprite.fromGrid(underwaterGroundGrid, palette: basePalette)
                        }
                        if theme == .castle {
                            return PixelSprite.fromGrid(castleStoneAshlarGrid, palette: castleAshlarPalette)
                        }
                        return PixelSprite.fromGrid(groundGrid, palette: tPal)

                    case .brick, .brickMultiCoin, .brickPowerUp, .brickStar, .brickOneUp, .brickVine:
                        if theme == .underground || theme == .castle {
                            return PixelSprite.fromGrid(brickMasonryGrid, palette: tPal)
                        }
                        return PixelSprite.fromGrid(brickOverworldGrid, palette: tPal)

                    case .hardBlock:
                        return PixelSprite.fromGrid(hardBlockGrid, palette: tPal)

                    case .questionCoin, .questionPowerUp, .questionStar, .questionOneUp:
                        var qPal = basePalette
                        qPal["S"] = questionColors[phase]
                        if theme == .underground {
                            qPal["M"] = NESPalette.brickRed
                            qPal["K"] = NESPalette.undergroundNavy
                        } else if theme == .castle {
                            qPal["M"] = NESPalette.brickRed
                            qPal["K"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(questionGrid, palette: qPal)

                    case .usedBlock:
                        var uPal = basePalette
                        switch theme {
                        case .underground:
                            uPal["M"] = NESPalette.undergroundTeal
                            uPal["K"] = NESPalette.undergroundCyan
                        case .castle:
                            uPal["M"] = NESPalette.castleGrey
                            uPal["K"] = NESPalette.castleSilver
                        case .snow, .snowNight:
                            uPal["M"] = NESPalette.castleSilver
                            uPal["K"] = NESPalette.nightBlack
                        default:
                            uPal["M"] = NESPalette.brickRed
                            uPal["K"] = NESPalette.nightBlack
                        }
                        return PixelSprite.fromGrid(usedBlockGrid, palette: uPal)

                    case .pipeTopLeft:
                        return PixelSprite.fromGrid(pipeTopLeftGrid, palette: pipePal)
                    case .pipeTopRight:
                        return PixelSprite.fromGrid(pipeTopRightGrid, palette: pipePal)
                    case .pipeBodyLeft:
                        return PixelSprite.fromGrid(pipeBodyLeftGrid, palette: pipePal)
                    case .pipeBodyRight:
                        return PixelSprite.fromGrid(pipeBodyRightGrid, palette: pipePal)
                    case .sidePipeTopLeft:
                        return PixelSprite.fromGrid(sidePipeTopLeftGrid, palette: pipePal)
                    case .sidePipeTopRight:
                        return PixelSprite.fromGrid(sidePipeTopRightGrid, palette: pipePal)
                    case .sidePipeBottomLeft:
                        return PixelSprite.fromGrid(sidePipeBottomLeftGrid, palette: pipePal)
                    case .sidePipeBottomRight:
                        return PixelSprite.fromGrid(sidePipeBottomRightGrid, palette: pipePal)

                    case .flagpoleTop:
                        return PixelSprite.fromGrid(flagpoleTopGrid, palette: basePalette)
                    case .flagpoleShaft:
                        return PixelSprite.fromGrid(flagpoleShaftGrid, palette: basePalette)

                    case .castleBrick:
                        if theme == .castle {
                            return PixelSprite.fromGrid(castleStoneAshlarGrid, palette: castleAshlarPalette)
                        }
                        var owCastlePal = basePalette
                        if theme == .snow || theme == .snowNight {
                            owCastlePal["M"] = NESPalette.castleSilver
                        }
                        return PixelSprite.fromGrid(brickMasonryGrid, palette: owCastlePal)

                    case .castleBattlement:
                        return PixelSprite.fromGrid(castleBattlementGrid, palette: castlePal)
                    case .castleWindowLeft:
                        var wPal = castlePal
                        wPal["K"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(castleWindowLeftGrid, palette: wPal)
                    case .castleWindowRight:
                        var wPal = castlePal
                        wPal["K"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(castleWindowRightGrid, palette: wPal)
                    case .castleDoorTop:
                        var dPal = castlePal
                        dPal["K"] = NESPalette.nightBlack
                        return PixelSprite.fromGrid(castleDoorTopGrid, palette: dPal)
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
                        var aPal = basePalette
                        aPal["S"] = questionColors[phase]
                        return PixelSprite.fromGrid(axeBaseGrid, palette: aPal)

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
                        if theme == .snow || theme == .snowNight || theme == .athleticNight {
                            trPal["G"] = NESPalette.castleSilver
                            trPal["L"] = NESPalette.pureWhite
                            trPal["D"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(treetopLeftGrid, palette: trPal)

                    case .treetopMid:
                        var trPal = basePalette
                        if theme == .snow || theme == .snowNight || theme == .athleticNight {
                            trPal["G"] = NESPalette.castleSilver
                            trPal["L"] = NESPalette.pureWhite
                            trPal["D"] = NESPalette.castleGrey
                        }
                        return PixelSprite.fromGrid(treetopMidGrid, palette: trPal)

                    case .treetopRight:
                        var trPal = basePalette
                        if theme == .snow || theme == .snowNight || theme == .athleticNight {
                            trPal["G"] = NESPalette.castleSilver
                            trPal["L"] = NESPalette.pureWhite
                            trPal["D"] = NESPalette.castleGrey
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
                        return PixelSprite.fromGrid(cannonTopGrid, palette: cannonPal)
                    case .cannonMid:
                        return PixelSprite.fromGrid(cannonMidGrid, palette: cannonPal)
                    case .cannonBase:
                        return PixelSprite.fromGrid(cannonBaseGrid, palette: cannonPal)

                    case .coinTile:
                        var cPal = basePalette
                        cPal["S"] = questionColors[phase]
                        if theme == .underground {
                            cPal["K"] = NESPalette.undergroundTeal
                        } else if theme == .underwater {
                            cPal["M"] = NESPalette.skyBlue
                        } else if theme == .castle {
                            cPal["K"] = NESPalette.castleGrey
                        }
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
    private static func nesShimmerPhase4(frame: Int) -> Int {
        let positive = frame >= 0 ? frame : -frame
        switch (positive / 8) % 8 {
        case 0, 1, 2, 3, 4: return 0 // 40f steady bright gold (#FCA044), locked in unison with HUD coin
        case 5:             return 1 //  8f warm amber (#E45C10)
        case 6:             return 2 //  8f deep bronze (#AC7C00)
        default:            return 3 //  8f warm amber (#E45C10)
        }
    }

    @inline(__always)
    public static func tileSprite(kind: TileKind, theme: LevelTheme, frame: Int) -> PixelSprite {
        return tileCache[themeIndex(theme)][Int(kind.rawValue)][nesShimmerPhase4(frame: frame)]
    }

    // MARK: - Pre-Baked 1985 CHR-ROM Enemy Sprites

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

    // 1:1 1985 CHR-ROM Goomba (`mw_Goomba_SMB.png` + hardware H-flip waddle frame)
    private static let goombaCanonicalGrid: [String] = [
        "......MMMM......",
        ".....MMMMMM.....",
        "....MMMMMMMM....",
        "...MMMMMMMMMM...",
        "..MKKMMMMMMKKM..",
        ".MMMHKMMMMKHMMM.",
        ".MMMHKKKKKKHMMM.",
        "MMMMNKNMMNKNMMMM",
        "MMMMNNNMMNNNMMMM",
        "MMMMMMMMMMMMMMMM",
        ".MMMMNNNNNNMMMM.",
        "....NNNNNNNN....",
        "....NNNNNNNNKK..",
        "...KKNNNNNKKKKK.",
        "...KKKNNNKKKKKK.",
        "....KKK..KKKKK.."
    ]

    private static let goombaSquishedGrid: [String] = [
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "......MMMM......",
        "...MMMMMMMMMM...",
        ".MMKKKMMMMKKKMM.",
        "MMNNNNKKKKNNNNMM",
        "MMMMMMMMMMMMMMMM",
        "...NNNNNNNNNN...",
        "....NNNNNNNN....",
        ".KKKKK....KKKKK."
    ]

    private static func makeGoombaWalkSet(body: UInt32, flesh: UInt32, dark: UInt32) -> [DirectionalPair] {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "M": body,
            "N": flesh,
            "H": flesh,
            "K": dark
        ]
        let f0 = PixelSprite.fromGrid(goombaCanonicalGrid, palette: pal)
        let f1 = f0.flippedHorizontally()
        return [DirectionalPair(f0), DirectionalPair(f1)]
    }

    private static func makeGoombaSquished(body: UInt32, flesh: UInt32, dark: UInt32) -> PixelSprite {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "M": body,
            "N": flesh,
            "K": dark
        ]
        return PixelSprite.fromGrid(goombaSquishedGrid, palette: pal)
    }

    private static let goombaOverworldFrames = makeGoombaWalkSet(
        body: NESPalette.brickRed, flesh: NESPalette.brickHighlight, dark: NESPalette.nightBlack
    )
    private static let goombaUndergroundFrames = makeGoombaWalkSet(
        body: NESPalette.undergroundTeal, flesh: NESPalette.undergroundCyan, dark: NESPalette.undergroundNavy
    )
    private static let goombaCastleFrames = makeGoombaWalkSet(
        body: NESPalette.castleSilver, flesh: NESPalette.pureWhite, dark: NESPalette.castleGrey
    )

    private static let goombaSquishedOverworld = makeGoombaSquished(
        body: NESPalette.brickRed, flesh: NESPalette.brickHighlight, dark: NESPalette.nightBlack
    )
    private static let goombaSquishedUnderground = makeGoombaSquished(
        body: NESPalette.undergroundTeal, flesh: NESPalette.undergroundCyan, dark: NESPalette.undergroundNavy
    )
    private static let goombaSquishedCastle = makeGoombaSquished(
        body: NESPalette.castleSilver, flesh: NESPalette.pureWhite, dark: NESPalette.castleGrey
    )

    // 1:1 1985 CHR-ROM Koopa Troopa & Paratroopa (`mw_SMB_World_8-1_Screenshot.png`, 3-color NES sprite)
    private static let koopaWalkGrid1: [String] = [
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GSWWSS........",
        "..GSWWSS........",
        "..GSSWSS........",
        ".SSSSSSS........",
        ".SGSSSSS........",
        ".SSSSSS.GGGG....",
        ".SSS.SSGGWWGGG..",
        ".SS..SSGWGGGSGG.",
        "..S.SSWGGGSGSGGG",
        "....SSWGGSGGGSGS",
        "....SSWSGGGGGGSG",
        "...SSWWGSGGGGGSG",
        "....SGWGGGGGSGS.",
        "....SGSGGGSGSGGG",
        ".....WGGGGGSGGGG",
        ".....WWGGGSGSWWW",
        "....SSWWWGGWWW..",
        "...SSSSSWWWWWSSS",
        "..SSSSS......SSS",
        "..SSSSS.....SSSS",
        "..SSSS......SSSS"
    ]

    private static let koopaWalkGrid2: [String] = [
        "................",
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GSWWSS........",
        "..GSWWSS........",
        "..GSSWSS........",
        ".SSSSSSS.GGGG...",
        ".SGSSSSGGWWGGG..",
        ".SSSSSSGWGGGSGG.",
        "..SSSSSWGGGSGSGG",
        "...SSSSWGGSGGGSG",
        "....SSWSGGGGGGSG",
        "....SSWWGSGGGGGS",
        "....SGWGGGGGSGS.",
        "....SGSGGGSGSGGG",
        ".....WGGGGGSGGGG",
        ".....WWGGGSGSWWW",
        "....SSWWWGGWWW..",
        "....SSSSWWWWW...",
        "....SSSS..SSSS..",
        "...SSSSS..SSSSS.",
        "...SSSS....SSSS.",
        "...SSSS....SSSS."
    ]

    private static let paratroopaGrid1: [String] = [
        "................",
        "....W.........WW",
        "...WWW.......WWW",
        "...WWWS.....WWWW",
        "..SGWWSS...WWWWW",
        "..SGWWSS..WWSWW.",
        "..SGWWSS..WSWWWW",
        "..SSSSSS.WWSWWWW",
        ".SSSWSSS.WSWWWW.",
        ".SGSSSSS.WSWWW.W",
        ".SSSSSS..WSWWWWW",
        ".SSS.SS.GGWSWWW.",
        ".SS..SS.GGWWWGGG",
        ".SS.SSWGGGSGSGGG",
        "..S.SSWGGSGGGSGS",
        "....SSWSGGGGGGSG",
        "...SSWWGSGGGGGSG",
        "....SGWGGGGGSGS.",
        "....SGSGGGSGSGGG",
        ".....WGGGGGSGGGG",
        ".....WWGGGSGSWWW",
        "....SSWWWGGWWW..",
        "...SSSSSWWWWWSSS",
        "..SSSSS......SSS"
    ]

    private static let paratroopaGrid2: [String] = [
        "................",
        "................",
        "....GGG.........",
        "...GWWWG........",
        "..GSWWSS..WWWW..",
        "..GSWWSS.WWWWWW.",
        "..GSSWSSWWWWWWWW",
        ".SSSSSSSWWSWWWWW",
        ".SGSSSSSWWWWWWW.",
        ".SSSSSSGWWSWWWW.",
        "..SSSSSWGGWWWW..",
        "...SSSSWGGSGGGSG",
        "....SSWSGGGGGGSG",
        "....SSWWGSGGGGGS",
        "....SGWGGGGGSGS.",
        "....SGSGGGSGSGGG",
        ".....WGGGGGSGGGG",
        ".....WWGGGSGSWWW",
        "....SSWWWGGWWW..",
        "....SSSSWWWWW...",
        "....SSSS..SSSS..",
        "...SSSSS..SSSSS.",
        "...SSSS....SSSS.",
        "...SSSS....SSSS."
    ]

    private static let koopaShellIdleGrid: [String] = [
        "................",
        ".....GGGGGG.....",
        "...GGWWWWWWGG...",
        "..GWGGSSSSGGWG..",
        ".GWGSSGGGGSSGWG.",
        ".GWGSGGGGGGSGWG.",
        "GWGSSGGSSGGSSGWG",
        "GWGSGGSGGSGGSGWG",
        "GWGSSSSSSSSSSGWG",
        "GWGGGGGGGGGGGGWG",
        ".GWWWWWWWWWWWWG.",
        ".WWWWWWWWWWWWWW.",
        "..WWSSSSSSSSWW..",
        "...SSSSSSSSSS...",
        "....SSSSSSSS....",
        "................"
    ]

    private static let koopaShellReviveGrid: [String] = [
        "................",
        ".....GGGGGG.....",
        "...GGWWWWWWGG...",
        "..GWGGSSSSGGWG..",
        ".GWGSSGGGGSSGWG.",
        ".GWGSGGGGGGSGWG.",
        "GWGSSGGSSGGSSGWG",
        "GWGSGGSGGSGGSGWG",
        "GWGSSSSSSSSSSGWG",
        "GWGGGGGGGGGGGGWG",
        ".GWWWWWWWWWWWWG.",
        ".WWWWWWWWWWWWWW.",
        "..WWSSSSSSSSWW..",
        "..SSSS....SSSS..",
        ".SSSSS....SSSSS.",
        ".SSSS......SSSS."
    ]

    private static let koopaGreenWalk: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid1, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid2, palette: basePalette))
    ]

    private static let koopaUndergroundWalk: [DirectionalPair] = {
        var uPal = basePalette
        uPal["G"] = NESPalette.undergroundTeal
        uPal["S"] = NESPalette.marioRed
        uPal["W"] = NESPalette.undergroundCyan
        return [
            DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid1, palette: uPal)),
            DirectionalPair(PixelSprite.fromGrid(koopaWalkGrid2, palette: uPal))
        ]
    }()

    private static let koopaRedWalk: [DirectionalPair] = {
        var rPal = basePalette
        rPal["G"] = NESPalette.marioRed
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
        return [
            DirectionalPair(PixelSprite.fromGrid(paratroopaGrid1, palette: rPal)),
            DirectionalPair(PixelSprite.fromGrid(paratroopaGrid2, palette: rPal))
        ]
    }()

    private static let koopaGreenShells: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(koopaShellIdleGrid, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(koopaShellReviveGrid, palette: basePalette))
    ]

    private static let koopaUndergroundShells: [DirectionalPair] = {
        var uPal = basePalette
        uPal["G"] = NESPalette.undergroundTeal
        uPal["S"] = NESPalette.marioRed
        uPal["W"] = NESPalette.undergroundCyan
        return [
            DirectionalPair(PixelSprite.fromGrid(koopaShellIdleGrid, palette: uPal)),
            DirectionalPair(PixelSprite.fromGrid(koopaShellReviveGrid, palette: uPal))
        ]
    }()

    private static let koopaRedShells: [DirectionalPair] = {
        var rPal = basePalette
        rPal["G"] = NESPalette.marioRed
        return [
            DirectionalPair(PixelSprite.fromGrid(koopaShellIdleGrid, palette: rPal)),
            DirectionalPair(PixelSprite.fromGrid(koopaShellReviveGrid, palette: rPal))
        ]
    }()

    // 1:1 1985 CHR-ROM Buzzy Beetle & Shell (`mw_Buzzy_Beetle_SMB.png` & `mw_SMB_Buzzy_Shell.png`)
    private static let buzzyWalkGrid1: [String] = [
        "................",
        "......KKKK......",
        "....KKKKKKKK....",
        "...KKKKKKKKKK...",
        "..KKKKKKKMMKKK..",
        ".KKKKKKKKMHMMK..",
        ".KKKKKKKKKMMKK..",
        "MMMMKKKKKKKKKKK.",
        ".KKMMKKKKKKKKKK.",
        ".KKKMKKKKKKKKKK.",
        "KKHKMKKKKKKKKKK.",
        "KKKKMKKKKKKKKKK.",
        "KKKKMKKKKKKKKKK.",
        ".KKHMMKKKKKMMMMM",
        "..HHHMMKKMMMHHH.",
        ".HHHH.MMMM..HHHH"
    ]

    private static let buzzyWalkGrid2: [String] = [
        "................",
        "......KKKK......",
        "....KKKKKKKK....",
        "...KKKKKKKKKK...",
        "..KKKKKKKMMKKK..",
        ".KKKKKKKKMHMMK..",
        ".KKKKKKKKKMMKK..",
        "MMMMKKKKKKKKKKK.",
        ".KKMMKKKKKKKKKK.",
        ".KKKMKKKKKKKKKK.",
        "KKHKMKKKKKKKKKK.",
        "KKKKMKKKKKKKKKK.",
        "KKKKMKKKKKKKKKK.",
        ".KKHMMKKKKKMMMMM",
        "...HHHMMMMMHHH..",
        "..HHHH..MM..HHHH"
    ]

    private static let buzzyShellGrid: [String] = [
        "................",
        "......KKKK......",
        "....KKKKKKKK....",
        "...KKKKMMKKKK...",
        "..KKKKMHHMKKKK..",
        "..KKKKKMMKKKKK..",
        "..KKKKKKKKKKKK..",
        ".KKKKKKKKKKKKKK.",
        ".KKKKKKKKKKKKKK.",
        ".KKKKKKKKKKKKKK.",
        ".KKKKKKKKKKKKKK.",
        ".KKKKKKKKKKKKKK.",
        ".KKKKKKKKKKKKKK.",
        "MMMMMKKKKKKMMMMM",
        "....MMMKKMMM....",
        "......MMMM......"
    ]

    private static func makeBuzzyWalk(shell: UInt32, rim: UInt32, highlight: UInt32) -> [DirectionalPair] {
        let pal: [Character: UInt32] = [".": NESColor.transparent, "K": shell, "M": rim, "H": highlight]
        return [
            DirectionalPair(PixelSprite.fromGrid(buzzyWalkGrid1, palette: pal)),
            DirectionalPair(PixelSprite.fromGrid(buzzyWalkGrid2, palette: pal))
        ]
    }

    private static func makeBuzzyShell(shell: UInt32, rim: UInt32, highlight: UInt32) -> DirectionalPair {
        let pal: [Character: UInt32] = [".": NESColor.transparent, "K": shell, "M": rim, "H": highlight]
        return DirectionalPair(PixelSprite.fromGrid(buzzyShellGrid, palette: pal))
    }

    private static let buzzyOverworldWalk = makeBuzzyWalk(
        shell: NESPalette.nightBlack, rim: NESPalette.brickRed, highlight: NESPalette.brickHighlight
    )
    private static let buzzyUndergroundWalk = makeBuzzyWalk(
        shell: NESPalette.undergroundNavy, rim: NESPalette.undergroundTeal, highlight: NESPalette.undergroundCyan
    )
    private static let buzzyCastleWalk = makeBuzzyWalk(
        shell: NESPalette.castleGrey, rim: NESPalette.castleSilver, highlight: NESPalette.pureWhite
    )

    private static let buzzyOverworldShell = makeBuzzyShell(
        shell: NESPalette.nightBlack, rim: NESPalette.brickRed, highlight: NESPalette.brickHighlight
    )
    private static let buzzyUndergroundShell = makeBuzzyShell(
        shell: NESPalette.undergroundNavy, rim: NESPalette.undergroundTeal, highlight: NESPalette.undergroundCyan
    )
    private static let buzzyCastleShell = makeBuzzyShell(
        shell: NESPalette.castleGrey, rim: NESPalette.castleSilver, highlight: NESPalette.pureWhite
    )

    // 1:1 1985 CHR-ROM Piranha Plant (serrated white teeth + spotted head + leafy stem)
    private static let piranhaOpenGrid: [String] = [
        "..GG........GG..",
        ".GWWG......GWWG.",
        ".GWWWG....GWWWG.",
        ".GSSGWG..GWGSSG.",
        "GGGGGGW..WGGGGGG",
        "GGWWGGG..GGGWWGG",
        "GGWWGGGGGGGGWWGG",
        ".GGGGGGGGGGGGGG.",
        ".GGWWGGGGGGWWGG.",
        "..GGGGGGGGGGGG..",
        "...WWWWWWWWWW...",
        "....SSSSSSSS....",
        ".....GGGGGG.....",
        ".....GSSSSG.....",
        "..GGGGSSSSGGGG..",
        ".GSSSGSSSSGSSSG.",
        "GSSSSGSSSSGSSSSG",
        "GGGGGGSSSSGGGGGG",
        "..GGG.GSSG.GGG..",
        "......GSSG......",
        ".....GGSSGG.....",
        "...GGGSSSSGGG...",
        "..GSSGSSSSGSSG..",
        "......GGGG......"
    ]

    private static let piranhaClosedGrid: [String] = [
        "......GGGG......",
        "....GGWWWWGG....",
        "...GGWWWWWWGG...",
        "..GGWWGGGGWWGG..",
        ".GGGGGGGGGGGGGG.",
        ".GGWWGGGGGGWWGG.",
        "GGGGGGGGGGGGGGGG",
        "GGWWGGGGGGGGWWGG",
        ".GGGGGGGGGGGGGG.",
        "..GGGWWWWWWGGG..",
        "...WWWWWWWWWW...",
        "....SSSSSSSS....",
        ".....GGGGGG.....",
        ".....GSSSSG.....",
        "..GGGGSSSSGGGG..",
        ".GSSSGSSSSGSSSG.",
        "GSSSSGSSSSGSSSSG",
        "GGGGGGSSSSGGGGGG",
        "..GGG.GSSG.GGG..",
        "......GSSG......",
        ".....GGSSGG.....",
        "...GGGSSSSGGG...",
        "..GSSGSSSSGSSG..",
        "......GGGG......"
    ]

    private static let piranhaOverworldFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(piranhaOpenGrid, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(piranhaClosedGrid, palette: basePalette))
    ]

    private static let piranhaDarkFrames: [DirectionalPair] = {
        var dPal = basePalette
        dPal["G"] = NESPalette.undergroundTeal
        dPal["S"] = NESPalette.marioRed
        dPal["W"] = NESPalette.undergroundCyan
        return [
            DirectionalPair(PixelSprite.fromGrid(piranhaOpenGrid, palette: dPal)),
            DirectionalPair(PixelSprite.fromGrid(piranhaClosedGrid, palette: dPal))
        ]
    }()

    // 1:1 1985 CHR-ROM Hammer Bro (helmet, chin-strap, shell & raised hammer frame)
    private static let hammerBroWalkFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "....GGGGGGGG....",
            "...GWWWWWWWWG...",
            "..GWGGGGGGGGWG..",
            "..GWGSKSSSKGWG..",
            "..GWSSSSSSSSWG..",
            ".SSSWWSSSSWW....",
            "SSSSSGGGGGGG....",
            ".SS.GGWWWWGGG...",
            "...WWGGGGSSSGG..",
            "..WWSSGGGGSSSGG.",
            "..SSSSWWWWGGGSSG",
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
            "..SSSSS....SSSSS",
            "..SSSSS....SSSSS"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            ".......KKKKK....",
            "......KWWWWW....",
            "....GGGSSKGGGG..",
            "...GWWWWSWWWWG..",
            "..GWGGGGGGGGWG..",
            "..GWGSKSSSKGWG..",
            "..GWSSSSSSSSWG..",
            ".SSSWWSSSSWWSS..",
            "SSSSSGGGGGGGSSS.",
            "..SSGGWWWWGGGSS.",
            "....WWGGGGSSSGG.",
            "....WWWWGGGGSSSG",
            ".....GGGGGGGGG..",
            ".....WWWWWWWWW..",
            ".....GGGGGGGGG..",
            ".....SSSSSSSSS..",
            ".....SSS..SSS...",
            "....SSSS..SSSS..",
            "....GGGG..GGGG..",
            "...GGGGG..GGGGG.",
            "...GGGGG..GGGGG.",
            "...SSSSS..SSSSS.",
            "...SSSSS..SSSSS.",
            "...SSSS...SSSS.."
        ], palette: basePalette))
    ]

    // 1:1 1985 CHR-ROM Lakitu (`mw_Lakitu_throwing_Spiny_SMB1.png`)
    private static let lakituFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "....SSSSS.......",
            "...SSSSSSS......",
            "..GGG.GGGSS.....",
            ".GWWWGWWWGSS....",
            ".GWWWWWWWGSG....",
            ".GWWGWKWWGSGG...",
            ".GWWGWKWWGSGG...",
            "..GGG.GGGGGGG...",
            "..SSSGGGGSSSGG..",
            ".SSSSSGGSSSSSG..",
            "GSSSSSSWWSSSSG..",
            "GWSSSSWWWWSSSWG.",
            "GWWWWWWWWWWWWWG.",
            "GWWWWWWWWWWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWWWWWWWWWWG",
            "GWGWWWWWWWWWWGWG",
            ".GWWWGWWWWGWWWG.",
            ".GWWWWGGGGWWWWG.",
            ".GWWWWWWWWWWWWG.",
            "..GWWWWGGWWWWG..",
            "...GGGG..GGGG..."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "................",
            "................",
            "....SSSSS.......",
            "...SSSSSSS......",
            "..GGG.GGGSS.....",
            ".GWWWGWWWGSS....",
            ".GWWGWKWWGSG....",
            "..GGG.GGGGGGG...",
            "..SSSGGGGSSSGG..",
            ".SSSSSGGSSSSSG..",
            "GSSSSSSWWSSSSG..",
            "GWSSSSWWWWSSSWG.",
            "GWWWWWWWWWWWWWG.",
            "GWWWWWWWWWWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWGWWGWWWWWG",
            "GWWWWWWWWWWWWWWG",
            "GWGWWWWWWWWWWGWG",
            ".GWWWGWWWWGWWWG.",
            ".GWWWWGGGGWWWWG.",
            ".GWWWWWWWWWWWWG.",
            "..GWWWWGGWWWWG..",
            "...GGGG..GGGG..."
        ], palette: basePalette))
    ]

    // 1:1 1985 CHR-ROM Spiny & Spiny Egg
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
            ".RRRR......RRRR.",
            ".RRRR......RRRR.",
            "..RRR......RRR.."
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
            "..RRRR....RRRR..",
            "..RRRR....RRRR..",
            "...RRR....RRR..."
        ], palette: basePalette))
    ]

    private static let spinyEggFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWGGGWW.....",
            "...WGGGGGGGW....",
            "..WGGRRRRGGGW...",
            ".WGGGRRRRGGGGW..",
            ".WGGGGGGGGGGGW..",
            "WGGGGGGGGGGGGGW.",
            "WGGGGGGRRRRGGGW.",
            "WGGGGGGRRRRGGGW.",
            "WGGGGGGGGGGGGGW.",
            ".WGGRRRRGGGGGW..",
            ".WGGRRRRGGGGGW..",
            "..WGGGGGGGGGW...",
            "...WGGGGGGGW....",
            "....WWGGGWW.....",
            "......WWWW......"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWRRRWW.....",
            "...WRRRRRRRW....",
            "..WRRGGGGRRRW...",
            ".WRRRGGGGRRRRW..",
            ".WRRRRRRRRRRRW..",
            "WRRRRRRRRRRRRRW.",
            "WRRRRRRGGGGRRRW.",
            "WRRRRRRGGGGRRRW.",
            "WRRRRRRRRRRRRRW.",
            ".WRRGGGGRRRRRW..",
            ".WRRGGGGRRRRRW..",
            "..WRRRRRRRRRW...",
            "...WRRRRRRRW....",
            "....WWRRRWW.....",
            "......WWWW......"
        ], palette: basePalette))
    ]

    // 1:1 1985 CHR-ROM Bullet Bill (`mw_Bullet_Bill_Super_Mario_Bros.png` & `mw_SMB_Bullet_Bill_6-3.png`)
    private static let bulletBillGrid: [String] = [
        "................",
        "......KKKKKKK.KK",
        "....KKKHHHHHK.HH",
        "...KKKHKKKKKKMKK",
        "..KHKKKKKKKKKHKK",
        ".KHHKKKKKKKKKMKK",
        "KHKHKKKKKKMMKMKK",
        "KKHKKKKKHKKHMKKK",
        "KKKKKKHHHHHHMKKK",
        "KKKKKKHHHHHKKMKK",
        ".KKKKKHHHKKKKMKK",
        "..KKKKKKKKKKKMKK",
        "...KKKKKKKKKKMKK",
        "....KKKKKKKKK.KK",
        "......KKKKKKK.KK",
        "................"
    ]

    private static let bulletBillOverworldPair = DirectionalPair(PixelSprite.fromGrid(bulletBillGrid, palette: basePalette))
    private static let bulletBillDarkThemePair: DirectionalPair = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.castleGrey,
            "M": NESPalette.castleSilver,
            "H": NESPalette.pureWhite
        ]
        return DirectionalPair(PixelSprite.fromGrid(bulletBillGrid, palette: pal))
    }()

    // 1:1 1985 CHR-ROM Blooper (`mw_SMB_NES_World_2-2_Screenshot.png`)
    private static let blooperFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWEEEEWW....",
            "...WWEWWWWWEW...",
            "..WEWWWWWWWWEW..",
            "..WWEWWWWWWWEWW.",
            ".WWWEWWWWWWWWEWW",
            "WWWEWWWWWWWWWEWW",
            "...EWWWWWWWWWE..",
            "...WWWWWWWWWWW..",
            "...WKKKKKKKKW...",
            "...KWWKKKKWWK...",
            "...KWWKWWKWWK...",
            "...KWWKWWKWWK...",
            "..WKWWKKKKWWKW..",
            "..WWEEWWWWEEWW..",
            "..EWWWWWWWWWWE..",
            "..WW.WWWWWW.WW..",
            "..EW.EW..WE.WE..",
            "..WW.WW..WW.WW..",
            "..EW.EW..WE.WE..",
            "...W.WW..WW.W...",
            "...W.EW..WE.W...",
            "...W..W..W..W...",
            "......W..W......"
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "......WWWW......",
            "....WWEEEEWW....",
            "...WWEWWWWWEW...",
            "..WEWWWWWWWWEW..",
            "..WWEWWWWWWWEWW.",
            ".WWWEWWWWWWWWEWW",
            "WWWEWWWWWWWWWEWW",
            "...EWWWWWWWWWE..",
            "...WWWWWWWWWWW..",
            "...WKKKKKKKKW...",
            "...KWWKKKKWWK...",
            "...KWWKWWKWWK...",
            "...KWWKWWKWWK...",
            "..WKWWKKKKWWKW..",
            "..WWEEWWWWEEWW..",
            "...EWWWWWWWWE...",
            "....WW.WW.WW....",
            "....EW.WW.WE....",
            "....WW.WW.WW....",
            ".....W.WW.W.....",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette))
    ]

    // 1:1 1985 CHR-ROM Cheep-Cheep (`mw_SMB_Sprite_Cheep_Cheep_(Gray).png`)
    private static let cheepGrid1: [String] = [
        "...SSSS.........",
        "....SSSSS.WW....",
        "...RRRRRRWWWW...",
        ".WRWWRRRRWWWW...",
        "WWWWWWRRRWWWW...",
        "WRKRWWRRWWWWW...",
        "WRKRWWRRWWWW....",
        "WWWWWWRRWWWR....",
        ".WRWWRRRRRRR....",
        "SSSRRRRRRRRRR...",
        ".RSSRRRRRRRRR..S",
        "..RSSRRRRRRRRSSS",
        "..RSSWWRRRRRRSSS",
        ".SSSSWWWRRRRRSS.",
        "..WWWWWWWWR.SSS.",
        "....WWWWW....S.."
    ]

    private static let cheepGrid2: [String] = [
        "...SSSS.........",
        "....SSSSS.......",
        "...RRRRRR.......",
        ".WRWWRRRRRRR....",
        "WWWWWWRRRRRRR...",
        "WRKRWWRRRWWWW...",
        "WRKRWWRRRWWWWW..",
        "WWWWWWRRRWWWW...",
        ".WRWWRRRRRRRR...",
        "SSSRRRRRRRRRR..S",
        ".RSSRRRRRRRRRSSS",
        "..RSSRRRRRRRRSSS",
        "..RSSWWRRRRRRSS.",
        ".SSSSWWWRRRR.SS.",
        "..WWWWWWWWR...S.",
        "....WWWWW......."
    ]

    private static let cheepRedFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid(cheepGrid1, palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid(cheepGrid2, palette: basePalette))
    ]

    private static let cheepGreyFrames: [DirectionalPair] = {
        var gPal = basePalette
        gPal["R"] = NESPalette.castleSilver
        return [
            DirectionalPair(PixelSprite.fromGrid(cheepGrid1, palette: gPal)),
            DirectionalPair(PixelSprite.fromGrid(cheepGrid2, palette: gPal))
        ]
    }()

    // 1:1 1985 CHR-ROM Podoboo Lava Fireball (`mw_Podoboo_Sprite_SMB.png`)
    private static let podoboFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            ".....RRRRRR.....",
            "....RRRRRRRR....",
            "...RRRSSSSRRR...",
            "..RRRSSSSSSRRR..",
            "..RRSSSWWSSSRR..",
            ".RRRSSWWWWSSRRR.",
            ".RRSSWWWWWWSSRR.",
            ".RRSSWWWWWWSSRR.",
            ".RRSSWWWWWWSSRR.",
            ".RRSSSWWWWSSSRR.",
            ".RRSSSSWWSSSSRR.",
            ".RRRSRSSSSRSRRR.",
            "..RRRRRSSRRRRR..",
            "..RRRRRSSRRRRR..",
            "...RR.RRRR.RR...",
            "....R..RR..R...."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            ".....OOOOOO.....",
            "....OOOOOOOO....",
            "...OOSSSSSSOO...",
            "..OOSSSSSSSSOO..",
            "..OOSSSWWSSSOO..",
            ".OOOSSWWWWSSOOO.",
            ".OOSSWWWWWWSSOO.",
            ".OOSSWWSSWWSSOO.",
            ".OOSSWWWWWWSSOO.",
            ".OOSSSWWWWSSSOO.",
            ".OOSSSSWWSSSSOO.",
            ".RRRRORRRRORRRR.",
            "..RRRRRSSRRRRR..",
            "...RR..RR..RR...",
            "....R..RR..R....",
            ".......RR......."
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

    // 1:1 1985 CHR-ROM Bowser (`mw_SMB_Bowser_Sprite.png`, 32x32 3-color dragon-king sprite)
    private static let bowserFrames: [DirectionalPair] = [
        DirectionalPair(PixelSprite.fromGrid([
            "............WWW.................",
            "........GGWWWS..................",
            ".......GGGWWSS..................",
            ".....WWGGGGSSG..................",
            ".S..GWWGGGGGGG..................",
            "S.SGGWWGGGGGGGG.................",
            "SSSWWWGGGSGGGGG.................",
            "SSSSWGGGSSSGGGG.................",
            "WSSSGGSSWGSGGGGWWGGGW...........",
            ".W.SSSSGGGSGGGGWWGGWWSG.........",
            ".W.WWGWGGWSGGGGWWGWWWSSGWWW.....",
            "....W...GSSGGGWWWGGWSSGGWWS.....",
            "........WSSGGWWWGGGGGGGGGSSGW...",
            "........SSGGWWWGGGGGGGGGGGGGW...",
            "......WSSSGGWWWGGGGGGWWWGGGGG...",
            ".......SS..GGWWWWWWGGWWSGGGWWW..",
            ".............GGSSSWWGGSSGGGWWWS.",
            ".........SSS..W.SSSWWGGGGGGGGSS.",
            "........SSW.SSS.WSSGWGGGGGGGGGW.",
            "........SS..SSSS..GGWGGGWWWGGGSW",
            "........SW.SSSSSSWGGWWGGWWSGGG..",
            "........S..SSSSSGGGGWWGGGSSGGWW.",
            ".........W.SSSSSGGGGWWGGGGGGGWWW",
            "...........WSSS.GGGGGWGGGGWWGSS.",
            "................GGGGGWWGGGSGGSG.",
            ".................GGGGGWWWGGGGGG.",
            "..................GGGGGWWWWGGGG.",
            "..................SGGGGGGWWWWWWW",
            ".................WWSSGGSSSSWWWWW",
            "................WWWSSSSSSSSSSWW.",
            "....................WWSSWWSSSS..",
            "...................WWWSWWWSSSSS."
        ], palette: basePalette)),
        DirectionalPair(PixelSprite.fromGrid([
            "............WWW.................",
            "........GGWWWS..................",
            ".......GGGWWSS..................",
            ".....WWGGGGSSG..................",
            ".S..GWWGGGGGGG..................",
            "S.SGGWWGGGGGGGG.................",
            "SSSWWWGGGSGGGGG.................",
            "SSSSWGGGSSSGGGG.................",
            "WSSSGGSSWGSGGGGWWGGGW...........",
            ".W.SSSSGGGSGGGGWWGGWWSG.........",
            "...WWSSSSSSGGGGWWGWWWSSGWWW.....",
            ".....WSSSSSGGGWWWGGWSSGGWWS.....",
            ".......SSSSGGWWWGGGGGGGGGSSGW...",
            "........SSGGWWWGGGGGGGGGGGGGW...",
            "..........GGWWWGGGGGGWWWGGGGG...",
            "...........GGWWWWWWGGWWSGGGWWW..",
            "...........SSGGSSSWWGGSSGGGWWWS.",
            "..........SSSSW.SSSWWGGGGGGGGSS.",
            ".........SSWSSS.WSSGWGGGGGGGGGW.",
            ".........SS.SSSS..GGWGGGWWWGGGSW",
            "..........W.SSSSSWGGWWGGWWSGGG..",
            "...........SSSSSGGGGWWGGGSSGGWW.",
            "...........SSSSSGGGGWWGGGGGGGWWW",
            "............SSS.GGGGGWGGGGWWGSS.",
            "................GGGGGWWGGGSGGSG.",
            ".................GGGGGWWWGGGGGG.",
            "..................GGGGGWWWWGGGG.",
            ".................SGGGGGGWWWWWWW.",
            "................WWSSGGSSSSWWWWW.",
            "...............WWWSSSSSSSSSSWW..",
            "..................WWSS..WWSSSS..",
            ".................WWWS..WWWSSSSS."
        ], palette: basePalette))
    ]

    public static func enemySprite(enemy: EnemyEntity, theme: LevelTheme, frame: Int) -> PixelSprite {
        if enemy.phase == .hiddenInPipe {
            return PixelSprite.empty(width: Int(enemy.width), height: Int(enemy.height))
        }
        let positive = (frame + enemy.animFrame) >= 0 ? (frame + enemy.animFrame) : -(frame + enemy.animFrame)
        let toggle = (positive / 8) % 2
        let upsideDown = (enemy.phase == .flippedDead)
        let isDarkSky = (theme == .castle || theme == .overworldNight || theme == .athleticNight || theme == .snowNight)

        switch enemy.kind {
        case .goomba:
            if enemy.phase == .squished {
                if theme == .underground { return goombaSquishedUnderground }
                if theme == .castle { return goombaSquishedCastle }
                return goombaSquishedOverworld
            }
            let frames: [DirectionalPair]
            if theme == .underground {
                frames = goombaUndergroundFrames
            } else if theme == .castle {
                frames = goombaCastleFrames
            } else {
                frames = goombaOverworldFrames
            }
            return frames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .koopaGreen:
            let useUnderground = (theme == .underground || theme == .castle)
            let shells = useUnderground ? koopaUndergroundShells : koopaGreenShells
            let walks = useUnderground ? koopaUndergroundWalk : koopaGreenWalk
            if enemy.phase == .shellIdle || enemy.phase == .shellSpinning {
                return shells[0].resolve(facing: enemy.facing, upsideDown: upsideDown)
            } else if enemy.phase == .shellReviving {
                return shells[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)
            }
            return walks[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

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
            let shellPair: DirectionalPair
            let walkFrames: [DirectionalPair]
            if theme == .underground {
                shellPair = buzzyUndergroundShell
                walkFrames = buzzyUndergroundWalk
            } else if isDarkSky || theme == .snow {
                shellPair = buzzyCastleShell
                walkFrames = buzzyCastleWalk
            } else {
                shellPair = buzzyOverworldShell
                walkFrames = buzzyOverworldWalk
            }
            if enemy.phase == .shellIdle || enemy.phase == .shellSpinning || enemy.phase == .shellReviving {
                return shellPair.resolve(facing: enemy.facing, upsideDown: upsideDown)
            }
            return walkFrames[toggle].resolve(facing: enemy.facing, upsideDown: upsideDown)

        case .piranhaPlant:
            let frames = (theme == .underground || theme == .castle) ? piranhaDarkFrames : piranhaOverworldFrames
            return frames[toggle].resolve(facing: .left, upsideDown: upsideDown)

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
            let pair = (isDarkSky || theme == .underground || theme == .snow) ? bulletBillDarkThemePair : bulletBillOverworldPair
            return pair.resolve(facing: enemy.facing, upsideDown: upsideDown)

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
            return SMBTitleAndEndingArt.toadRetainerSprite()

        case .princess:
            return SMBTitleAndEndingArt.princessPeachSprite()
        }
    }

    // MARK: - Pre-Baked 1985 CHR-ROM Item Sprites (16x16)

    // 1:1 1985 CHR-ROM Super Mushroom & 1-UP Mushroom (`mw_SMB_Supermushroom.png` & `mw_SMB_1-up_Mushroom_Sprite.png`)
    private static let superMushroomSprite: PixelSprite = {
        let grid: [String] = [
            "......SSSS......",
            ".....SSSSRR.....",
            "....SSSSRRRR....",
            "...SSSSSRRRRR...",
            "..SSSSSSSRRRSS..",
            ".SSRRRSSSSSSSSS.",
            ".SRRRRRSSSSSSSS.",
            "SSRRRRRSSSSSRRSS",
            "SSRRRRRSSSSSRRRS",
            "SSSRRRSSSSSSSRRS",
            "SSSSSSSSSSSSSSSS",
            ".SRRRWWWWWWRRRS.",
            "....WWWWWWWW....",
            "....WWWWWWSW....",
            "....WWWWWWSW....",
            ".....WWWWSW....."
        ]
        return PixelSprite.fromGrid(grid, palette: basePalette)
    }()

    private static let oneUpMushroomSprite: PixelSprite = {
        let grid: [String] = [
            "......SSSS......",
            ".....SSSSGG.....",
            "....SSSSGGGG....",
            "...SSSSSGGGGG...",
            "..SSSSSSSGGGSS..",
            ".SSGGGSSSSSSSSS.",
            ".SGGGGGSSSSSSSS.",
            "SSGGGGGSSSSSGGSS",
            "SSGGGGGSSSSSGGGS",
            "SSSGGGSSSSSSSGGS",
            "SSSSSSSSSSSSSSSS",
            ".SGGGWWWWWWGGGS.",
            "....WWWWWWWW....",
            "....WWWWWWSW....",
            "....WWWWWWSW....",
            ".....WWWWSW....."
        ]
        return PixelSprite.fromGrid(grid, palette: basePalette)
    }()

    private static let fireFlowerFrames: [PixelSprite] = {
        let outerColors: [UInt32] = [NESPalette.marioRed, NESPalette.questionOrange, NESPalette.pipeGreen, NESPalette.marioSkin]
        let innerColors: [UInt32] = [NESPalette.marioSkin, NESPalette.pureWhite, NESPalette.marioSkin, NESPalette.marioRed]
        return (0..<4).map { i in
            var fPal = basePalette
            fPal["R"] = outerColors[i]
            fPal["S"] = innerColors[i]
            return PixelSprite.fromGrid([
                "....RRRRRRRR....",
                "..RRRRSSSSRRRR..",
                ".RRRSSWWWWSSRRR.",
                "RRRSWWWWWWWWSRRR",
                "RRRSWWGWWGWWSRRR",
                "RRRSWWGWWGWWSRRR",
                "RRRSWWWWWWWWSRRR",
                ".RRRSSWWWWSSRRR.",
                "..RRRRSSSSRRRR..",
                "......GGGG......",
                ".GGG..GGGG..GGG.",
                "GGGGGGGGGGGGGGGG",
                "GGGGGGGGGGGGGGGG",
                ".GGGG.GGGG.GGGG.",
                "..GG..GGGG..GG..",
                "......GGGG......"
            ], palette: fPal)
        }
    }()

    private static let starmanFrames: [PixelSprite] = {
        let bodyColors: [UInt32] = [NESPalette.marioSkin, NESPalette.pureWhite, NESPalette.marioRed, NESPalette.pipeLightGreen]
        let trimColors: [UInt32] = [NESPalette.brickRed, NESPalette.marioSkin, NESPalette.marioSkin, NESPalette.pipeGreen]
        return (0..<4).map { i in
            var sPal = basePalette
            sPal["S"] = bodyColors[i]
            sPal["M"] = trimColors[i]
            return PixelSprite.fromGrid([
                ".......MM.......",
                "......MSSM......",
                "......MSSM......",
                ".....MSSSSM.....",
                "MMMMMMSSSSMMMMMM",
                "MSSSSSSSSSSSSSSM",
                ".MSSSSMSSMSSSSM.",
                "..MSSSMSSMSSSM..",
                "...MSSSSSSSSM...",
                "...MSSSSSSSSM...",
                "..MSSSSSSSSSSM..",
                "..MSSSSMMSSSSM..",
                ".MSSSSM..MSSSSM.",
                ".MSSMM....MMSSM.",
                "MMMM........MMMM",
                "................"
            ], palette: sPal)
        }
    }()

    private static let emergingCoinFrames: [PixelSprite] = [
        PixelSprite.fromGrid(coinTileGrid, palette: basePalette),
        PixelSprite.fromGrid([
            "................",
            "......KKKK......",
            ".....KSSSSK.....",
            ".....KSHSZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHSZK.....",
            ".....KSSSSK.....",
            "......KKKK......",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "................",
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
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "................",
            "......KKKK......",
            ".....KSSSSK.....",
            ".....KSHSZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHKZK.....",
            ".....KSHSZK.....",
            ".....KSSSSK.....",
            "......KKKK......",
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
            "......GLGG......",
            "..GGGGGLGG......",
            ".GLLLLGLGG......",
            ".GGGGGGGGG......",
            "..GGGGGLGG......",
            "......GLGGGGGG..",
            "......GLGGLLLLG.",
            "......GGGGGGGGG.",
            "......GLGGGGGG..",
            "..GGGGGLGG......",
            ".GLLLLGLGG......",
            ".GGGGGGGGG......",
            "..GGGGGLGG......",
            "......GLGGGGGG..",
            "......GLGGLLLLG.",
            "......GLGGGGGG.."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "......GLGG......",
            "......GLGGGGGG..",
            "......GLGGLLLLG.",
            "......GGGGGGGGG.",
            "......GLGGGGGG..",
            "..GGGGGLGG......",
            ".GLLLLGLGG......",
            ".GGGGGGGGG......",
            "..GGGGGLGG......",
            "......GLGGGGGG..",
            "......GLGGLLLLG.",
            "......GGGGGGGGG.",
            "......GLGGGGGG..",
            "..GGGGGLGG......",
            ".GLLLLGLGG......",
            "..GGGGGLGG......"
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
            return staticCoinFrames[nesShimmerPhase4(frame: positive)]
        case .vine:
            return vineFrames[(positive / 12) % 2]
        }
    }

    // MARK: - Pre-Baked 1985 CHR-ROM Projectile Sprites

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
            "....WWWWWWWW....",
            "...WGGGGGGGGW...",
            "...WGWWWWWWGW...",
            "...WGGGGGGGGW...",
            "....WWWWWWWW....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WSSW.....",
            ".......WWWW.....",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "..........WWWW..",
            ".........WGGGGW.",
            ".........WGWWGW.",
            ".........WGWWGW.",
            ".WWWWWWWWWGGGGW.",
            "WSSSSSSSSSWGWWGW",
            "WSSSSSSSSSWGWWGW",
            ".WWWWWWWWWGGGGW.",
            ".........WGGGGW.",
            "..........WWWW..",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................"
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "................",
            ".....WWWW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            ".....WSSW.......",
            "....WWWWWWWW....",
            "...WGGGGGGGGW...",
            "...WGWWWWWWGW...",
            "...WGGGGGGGGW...",
            "....WWWWWWWW...."
        ], palette: basePalette),
        PixelSprite.fromGrid([
            "..WWWW..........",
            ".WGGGGW.........",
            ".WGWWGW.........",
            ".WGWWGW.........",
            ".WGGGGWWWWWWWWW.",
            "WGWWGWSSSSSSSSSW",
            "WGWWGWSSSSSSSSSW",
            ".WGGGGWWWWWWWWW.",
            ".WGGGGW.........",
            "..WWWW..........",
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

    public static func projectileSprite(projectile: ProjectileEntity, frame: Int) -> PixelSprite {
        let positive = (frame + projectile.animFrame) >= 0 ? (frame + projectile.animFrame) : -(frame + projectile.animFrame)
        switch projectile.kind {
        case .marioFireball:
            return fireballFrames[(positive / 3) % 4]
        case .hammer:
            return hammerFrames[(positive / 4) % 4]
        case .bowserFlame:
            return bowserFlameLeftFrames[(positive / 4) % 2]
        }
    }

    // MARK: - Pre-Baked 1985 CHR-ROM Scenery Decorations & Goal Flags

    // 1:1 1985 CHR-ROM Billowy Cloud (`Full Cloud Small 48x24` & `Lakitu` Large Cloud: 3/4/5 tiles wide)
    private static func buildCloud(lobeCount: Int, palette: [Character: UInt32]) -> PixelSprite {
        let left: [String] = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            ".............KKK",
            "............KWWW",
            "...........KWWWW",
            "...........WWWWW",
            ".........KKWWWWW",
            "........KWWWWWWW",
            "........KWWWWWWW",
            ".........KWWWWWW",
            "..........KWWUWW",
            "...........KWWUW",
            "............KWWU",
            "............KWWW",
            ".............KKK",
            "................",
            "................",
            "................"
        ]
        let mid: [String] = [
            "......KKKK......",
            ".....KWWWWK.....",
            "...KKWWWWWWK....",
            "..KWWWWWWWWK.K..",
            "..KWWWWWWWWWKWW.",
            "..KWWWWWWUWWWWWK",
            ".KWWWUUWWUWWWWWK",
            "KWWUWWWWWWWWWWWK",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWWWWWW",
            "WWWWWWWWWWWUWWWW",
            "WUWWWWWWUWWWWWWW",
            "UUUWWWUUUUWWWWUW",
            "WWUUUUUWWUUUUUWW",
            "WWWWUUWWWWUUUWWW",
            "KWWWWWWKWWWWWWWW",
            ".KKWWWK.KKWWWWKK",
            "...KKK....KKKK.."
        ]
        let right: [String] = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "K..K............",
            "K.KWK...........",
            "WKWWK...........",
            "WWWK.K..........",
            "WWWWKWK.........",
            "WWWWWWK.........",
            "WWWWWWK.........",
            "WWWWWK..........",
            "WWWWK...........",
            "WWWWWK..........",
            "WWWWWWK.........",
            "WWWWWWW.........",
            "WWWWWKK.........",
            "KWWWKK..........",
            ".KK.............",
            "................"
        ]
        let count = max(1, lobeCount)
        let rows = (0..<24).map { r in
            var s = left[r]
            for _ in 0..<count { s += mid[r] }
            s += right[r]
            return s
        }
        return PixelSprite.fromGrid(rows, palette: palette)
    }

    // 1:1 1985 CHR-ROM 3/4/5-Lobe Bush (`Full Bush Small 48x16` — identical top silhouette to 1985 Cloud!)
    private static func buildBush(lobeCount: Int, palette: [Character: UInt32]) -> PixelSprite {
        let left: [String] = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            ".............KKK",
            "............KLLL",
            "...........KLLLL",
            "...........LLLLL",
            ".........KKLLLLL",
            "........KLLLLLLL",
            "........KLLLLLLL",
            ".........KLLLLLL"
        ]
        let mid: [String] = [
            "......KKKK......",
            ".....KLLLLK.....",
            "...KKLLLLLLK....",
            "..KLLLLLLLLK.K..",
            "..KLLLLLLLLLKLK.",
            "..KLLLLLLGLLLLLK",
            ".KLLLGGLLGLLLLLK",
            "KLLGLLLLLLLLLLLK",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL",
            "LLLLLLLLLLLLLLLL"
        ]
        let right: [String] = [
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "................",
            "K..K............",
            "K.KLK...........",
            "LKLLK...........",
            "LLLK.K..........",
            "LLLLKLK.........",
            "LLLLLLK.........",
            "LLLLLLK.........",
            "LLLLLK.........."
        ]
        let count = max(1, lobeCount)
        let rows = (0..<16).map { r in
            var s = left[r]
            for _ in 0..<count { s += mid[r] }
            s += right[r]
            return s
        }
        return PixelSprite.fromGrid(rows, palette: palette)
    }

    // 1:1 1985 CHR-ROM Rounded-Apex Spotted Hill (`mw_SMB_Title_Screen.png` & `ref_nes_w1_1_fullmap.png` exact symmetric slopes & $34 spots)
    private static let hillSmallGrid: [String] = [
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        "................................................",
        ".....................KKKKKK.....................",
        "..................KKKGGGGGGKKK..................",
        "................KKGGGGGGGGGGGGKK................",
        "...............KGGGGGGGGGGGGGKGGK...............",
        "..............KGGGGGGGGGGGGGKKKGGK..............",
        ".............KGGGGGGGGGGGGGGKKKGGGK.............",
        "............KGGGGGGGGGGGGGGGKKKGGGGK............",
        "...........KGGGGGGGGGGGGGKKGKKKGGGGGK...........",
        "..........KGGGGGGGGGGGGGGKKGGKGGGGGGGK..........",
        ".........KGGGGGGGGGGGGGGGKKGGGGGGGGGGGK.........",
        "........KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGK........",
        ".......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......",
        "......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......",
        ".....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....",
        "....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....",
        "...KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...",
        "..KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..",
        ".KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.",
        "KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK"
    ]

    private static let hillLargeGrid: [String] = [
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        "................................................................................",
        ".....................................KKKKKK.....................................",
        "..................................KKKGGGGGGKKK..................................",
        "................................KKGGGGGGGGGGGGKK................................",
        "...............................KGGGGGGGGGGGGGKGGK...............................",
        "..............................KGGGGGGGGGGGGGKKKGGK..............................",
        ".............................KGGGGGGGGGGGGGGKKKGGGK.............................",
        "............................KGGGGGGGGGGGGGGGKKKGGGGK............................",
        "...........................KGGGGGGGGGGGGGKKGKKKGGGGGK...........................",
        "..........................KGGGGGGGGGGGGGGKKGGKGGGGGGGK..........................",
        ".........................KGGGGGGGGGGGGGGGKKGGGGGGGGGGGK.........................",
        "........................KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGK........................",
        ".......................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......................",
        "......................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......................",
        ".....................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....................",
        "....................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....................",
        "...................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...................",
        "..................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..................",
        ".................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.................",
        "................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK................",
        "...............KGGGGGGGGGGGGGKGGGGGGGGGGGGGGGGGGGGGGGKGGGGGGGGGGK...............",
        "..............KGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGK..............",
        ".............KGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGGK.............",
        "............KGGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGGGK............",
        "...........KGGGGGGGGGGGGGKKGKKKGGGGGGGGGGGGGGGGGGKKGKKKGGGGGGGGGGGGGK...........",
        "..........KGGGGGGGGGGGGGGKKGGKGGGGGGGGGGGGGGGGGGGKKGGKGGGGGGGGGGGGGGGK..........",
        ".........KGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGK.........",
        "........KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGK........",
        ".......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......",
        "......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......",
        ".....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....",
        "....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....",
        "...KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...",
        "..KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..",
        ".KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.",
        "KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK"
    ]

    private static let fenceSprite = PixelSprite.fromGrid([
        "...KK......KK...",
        "..KWWK....KWWK..",
        ".KWWWWK..KWWWWK.",
        ".KWSSWK..KWSSWK.",
        "KKKKWWWWKKKKWWWW",
        "KWWWWWWWWWWWWWWK",
        "KWSSSSSSSSSSSSWK",
        "KKKKKKKKKKKKKKKK",
        ".KWSSWK..KWSSWK.",
        ".KWSSWK..KWSSWK.",
        "KKKKWWWWKKKKWWWW",
        "KWWWWWWWWWWWWWWK",
        "KWSSSSSSSSSSSSWK",
        "KKKKKKKKKKKKKKKK",
        ".KWSSWK..KWSSWK.",
        ".KWSSWK..KWSSWK."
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
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK....."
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
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK.....",
            ".....KHMMBK....."
        ], palette: palette)
    }

    // Pre-Baked Decoration Cache: [0=Overworld, 1=Snow, 2=NightDark][decorationIndex]
    private static let decorationCache: [[PixelSprite]] = {
        let kinds = DecorationKind.allCases

        var snowPal = basePalette
        snowPal["G"] = NESPalette.castleSilver
        snowPal["L"] = NESPalette.pureWhite
        snowPal["D"] = NESPalette.castleGrey

        var nightPal = basePalette
        nightPal["K"] = NESPalette.darkGreen

        var cloudNightPal = basePalette
        cloudNightPal["K"] = NESPalette.cloudCyan

        return [0, 1, 2].map { variant in
            let pal = (variant == 1) ? snowPal : ((variant == 2) ? nightPal : basePalette)
            let cPal = (variant == 2) ? cloudNightPal : basePalette
            return kinds.map { kind in
                switch kind {
                case .cloudSmall:  return buildCloud(lobeCount: 1, palette: cPal)
                case .cloudMedium: return buildCloud(lobeCount: 2, palette: cPal)
                case .cloudLarge:  return buildCloud(lobeCount: 3, palette: cPal)
                case .hillSmall:   return PixelSprite.fromGrid(hillSmallGrid, palette: pal)
                case .hillLarge:   return PixelSprite.fromGrid(hillLargeGrid, palette: pal)
                case .bushSmall:   return buildBush(lobeCount: 1, palette: pal)
                case .bushMedium:  return buildBush(lobeCount: 2, palette: pal)
                case .bushLarge:   return buildBush(lobeCount: 3, palette: pal)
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
        let variant: Int
        if theme == .snow || theme == .snowNight {
            variant = 1
        } else if theme == .overworldNight || theme == .athleticNight {
            variant = 2
        } else {
            variant = 0
        }
        return decorationCache[variant][decorationIndex(kind)]
    }

    // 1:1 1985 CHR-ROM White Pennant Flag with Green Skull Emblem (`ref_nes_w1_1_fullmap.png` y=41..56, flush beside shaft col +7)
    private static let prebakedFlagpoleFlag = PixelSprite.fromGrid([
        "WWWWWWWWWWWWWWWW",
        ".WWWWWWWWGGGGGWW",
        "..WWWWWWGGWGWGGW",
        "...WWWWWGWWGWWGW",
        "....WWWWGWGGGWGW",
        ".....WWWGGGWGGGW",
        "......WWGGGGGGGW",
        ".......WWWGGGWWW",
        "........WWWWWWWW",
        ".........WWWWWWW",
        "..........WWWWWW",
        "...........WWWWW",
        "............WWWW",
        ".............WWW",
        "..............WW",
        "...............W"
    ], palette: basePalette)

    // 1:1 1985 CHR-ROM Rising Castle Victory Star Flag
    private static let prebakedCastleStarFlag = PixelSprite.fromGrid([
        ".WW.............",
        ".WRRR...........",
        ".WRRRRR.........",
        ".WRRWRRRR.......",
        ".WRWWWRRRRR.....",
        ".WWWWWRRRRRRR...",
        ".WRRWWWRRRRRRRR.",
        ".WRWWWRRRRRRRRR.",
        ".WRRWRRRRRRRR...",
        ".WRRRRRRRRR.....",
        ".WRRRRRRR.......",
        ".WRRRRR.........",
        ".WRRR...........",
        ".WW.............",
        ".WW.............",
        ".WW............."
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
