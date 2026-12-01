import Foundation
import MarioCore

// MARK: - PixelSprite (Pre-baked RGBA8 Nearest-Neighbor Sprite)

public struct PixelSprite: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public let pixels: [UInt32]

    public init(width: Int, height: Int, pixels: [UInt32]) {
        let w = max(0, width)
        let h = max(0, height)
        let expected = w * h
        self.width = w
        self.height = h
        if pixels.count == expected {
            self.pixels = pixels
        } else if pixels.count > expected {
            self.pixels = Array(pixels.prefix(expected))
        } else {
            var padded = pixels
            padded.append(contentsOf: repeatElement(NESColor.transparent, count: expected - pixels.count))
            self.pixels = padded
        }
    }

    @inline(__always)
    public func pixel(x: Int, y: Int) -> UInt32 {
        guard x >= 0, x < width, y >= 0, y < height else { return NESColor.transparent }
        return pixels[y * width + x]
    }

    public func flippedHorizontally() -> PixelSprite {
        guard width > 1, height > 0 else { return self }
        var out = [UInt32](repeating: NESColor.transparent, count: width * height)
        for y in 0..<height {
            let rowBase = y * width
            for x in 0..<width {
                out[rowBase + x] = pixels[rowBase + (width - 1 - x)]
            }
        }
        return PixelSprite(width: width, height: height, pixels: out)
    }

    public func flippedVertically() -> PixelSprite {
        guard width > 0, height > 1 else { return self }
        var out = [UInt32](repeating: NESColor.transparent, count: width * height)
        for y in 0..<height {
            let srcBase = (height - 1 - y) * width
            let dstBase = y * width
            for x in 0..<width {
                out[dstBase + x] = pixels[srcBase + x]
            }
        }
        return PixelSprite(width: width, height: height, pixels: out)
    }

    public static func empty(width: Int, height: Int) -> PixelSprite {
        PixelSprite(
            width: width,
            height: height,
            pixels: [UInt32](repeating: NESColor.transparent, count: max(0, width * height))
        )
    }

    public static func fromGrid(_ rows: [String], palette: [Character: UInt32]) -> PixelSprite {
        let h = rows.count
        let w = rows.first?.count ?? 0
        guard w > 0, h > 0 else { return .empty(width: 0, height: 0) }
        var buf = [UInt32]()
        buf.reserveCapacity(w * h)
        for row in rows {
            var colCount = 0
            for ch in row {
                if colCount >= w { break }
                buf.append(palette[ch] ?? NESColor.transparent)
                colCount += 1
            }
            while colCount < w {
                buf.append(NESColor.transparent)
                colCount += 1
            }
        }
        return PixelSprite(width: w, height: h, pixels: buf)
    }
}

// MARK: - Authentic 1985 NES 2C02 NTSC Palette

public enum NESPalette {
    // Required flagship constants
    public static let skyBlue: UInt32         = NESColor.hex(0x5C94FC) // $22
    public static let nightBlack: UInt32      = NESColor.hex(0x000000) // $0F
    public static let underwaterBlue: UInt32  = NESColor.hex(0x2038EC) // $12
    public static let brickRed: UInt32        = NESColor.hex(0xC84C0C) // $17
    public static let brickHighlight: UInt32  = NESColor.hex(0xFCBCB0) // $36
    public static let pipeGreen: UInt32       = NESColor.hex(0x00A800) // $1A
    public static let pipeLightGreen: UInt32  = NESColor.hex(0x80D010) // $29
    public static let marioRed: UInt32        = NESColor.hex(0xD82800) // $16
    public static let marioBrown: UInt32      = NESColor.hex(0x887000) // $18
    public static let marioSkin: UInt32       = NESColor.hex(0xFCA044) // $27
    public static let pureWhite: UInt32       = NESColor.hex(0xFCFCFC) // $30

    // Extended authentic SMB 2C02 colors
    public static let fireCream: UInt32       = NESColor.hex(0xFCE0A8) // $37 Fire Mario tunic/cap
    public static let questionOrange: UInt32  = NESColor.hex(0xE45C10) // $26/? shimmer mid
    public static let questionBronze: UInt32  = NESColor.hex(0xAC7C00) // ? shimmer dark
    public static let darkGreen: UInt32       = NESColor.hex(0x005800) // $0A deep foliage/hill shadow
    public static let forestGreen: UInt32     = NESColor.hex(0x007800) // $09 underground pipe shadow
    public static let seafoamGreen: UInt32    = NESColor.hex(0xB8F8B8) // $3A underwater highlight
    public static let undergroundTeal: UInt32 = NESColor.hex(0x008888) // $1C underground brick/ground
    public static let undergroundCyan: UInt32 = NESColor.hex(0xBCFCFC) // $3C underground highlight
    public static let undergroundNavy: UInt32 = NESColor.hex(0x004058) // $0C underground deep shadow
    public static let castleGrey: UInt32      = NESColor.hex(0x747474) // $00 castle stone
    public static let castleSilver: UInt32    = NESColor.hex(0xBCBCBC) // $10 castle highlight
    public static let cloudCyan: UInt32       = NESColor.hex(0x3CBCFC) // $21 cloud shadow rim
    public static let royalBlue: UInt32       = NESColor.hex(0x0058F8) // $11 Toad vest / beetle
    public static let beetleNavy: UInt32      = NESColor.hex(0x0000BC) // $02 Buzzy Beetle shell
    public static let coralPink: UInt32       = NESColor.hex(0xF85898) // $25 underwater coral / Peach dress
    public static let crimson: UInt32         = NESColor.hex(0xE40058) // $15 coral shadow

    /// Complete 64-entry NES 2C02 NTSC hardware master palette ($00 ... $3F)
    public static let master2C02: [UInt32] = [
        // $00..$0F
        NESColor.hex(0x747474), NESColor.hex(0x24188C), NESColor.hex(0x0000A8), NESColor.hex(0x44009C),
        NESColor.hex(0x8C0074), NESColor.hex(0xA80010), NESColor.hex(0xA40000), NESColor.hex(0x7C0800),
        NESColor.hex(0x402C00), NESColor.hex(0x004400), NESColor.hex(0x005000), NESColor.hex(0x003C14),
        NESColor.hex(0x183C5C), NESColor.hex(0x000000), NESColor.hex(0x000000), NESColor.hex(0x000000),
        // $10..$1F
        NESColor.hex(0xBCBCBC), NESColor.hex(0x0070EC), NESColor.hex(0x2038EC), NESColor.hex(0x8000F0),
        NESColor.hex(0xBC00BC), NESColor.hex(0xE40058), NESColor.hex(0xD82800), NESColor.hex(0xC84C0C),
        NESColor.hex(0x887000), NESColor.hex(0x009400), NESColor.hex(0x00A800), NESColor.hex(0x009038),
        NESColor.hex(0x008088), NESColor.hex(0x000000), NESColor.hex(0x000000), NESColor.hex(0x000000),
        // $20..$2F
        NESColor.hex(0xFCFCFC), NESColor.hex(0x3CBCFC), NESColor.hex(0x5C94FC), NESColor.hex(0xCC88FC),
        NESColor.hex(0xF478FC), NESColor.hex(0xFC5898), NESColor.hex(0xFC7460), NESColor.hex(0xFCA044),
        NESColor.hex(0xFCB800), NESColor.hex(0x80D010), NESColor.hex(0x4CDC48), NESColor.hex(0x58F898),
        NESColor.hex(0x00E8D8), NESColor.hex(0x787878), NESColor.hex(0x000000), NESColor.hex(0x000000),
        // $30..$3F
        NESColor.hex(0xFCFCFC), NESColor.hex(0xA8E4FC), NESColor.hex(0xC4D4FC), NESColor.hex(0xD4C8FC),
        NESColor.hex(0xFCC4FC), NESColor.hex(0xFCC4D8), NESColor.hex(0xFCBCB0), NESColor.hex(0xFCE0A8),
        NESColor.hex(0xFCE4A0), NESColor.hex(0xE0FCA0), NESColor.hex(0xA8F0BC), NESColor.hex(0xB0FCCC),
        NESColor.hex(0x9CFCFC), NESColor.hex(0xC4C4C4), NESColor.hex(0x000000), NESColor.hex(0x000000)
    ]

    @inline(__always)
    public static func color2C02(_ index: Int) -> UInt32 {
        master2C02[index & 0x3F]
    }

    @inline(__always)
    public static func backgroundColor(for theme: LevelTheme) -> UInt32 {
        switch theme {
        case .overworld, .athletic, .snow:
            return skyBlue
        case .underwater:
            return underwaterBlue
        case .overworldNight, .underground, .athleticNight, .snowNight, .castle:
            return nightBlack
        }
    }

    /// Authentic 4-step NES Question Block / HUD Coin shimmer (#FCA044 -> #E45C10 -> #AC7C00 -> #E45C10)
    @inline(__always)
    public static func questionGold(frame: Int) -> UInt32 {
        let positive = frame >= 0 ? frame : -frame
        let phase = (positive / 8) % 4
        switch phase {
        case 0:  return marioSkin       // #FCA044 bright gold
        case 1:  return questionOrange  // #E45C10 warm amber
        case 2:  return questionBronze  // #AC7C00 deep bronze
        default: return questionOrange  // #E45C10 warm amber
        }
    }
}

// MARK: - Authentic 8x8 NES Arcade Bitmap Font & HUD Icons

public enum NESBitmapFont {
    private static let blankGlyph: [UInt8] = [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
    private static let crossGlyphRows: [UInt8] = [0x00, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x00, 0x00]
    private static let copyrightGlyphRows: [UInt8] = [0x3C, 0x42, 0x99, 0xA1, 0xA1, 0x99, 0x42, 0x3C]

    /// Pre-baked 128-entry ASCII glyph table (MSB 0x80 = leftmost pixel col 0, LSB 0x01 = rightmost pixel col 7)
    private static let asciiTable: [[UInt8]] = {
        var table = Array(repeating: blankGlyph, count: 128)
        func put(_ ch: Character, _ rows: [UInt8]) {
            if let ascii = ch.asciiValue {
                table[Int(ascii)] = rows
            }
        }

        // Digits 0-9 (Authentic bold 2px-stem 1985 Nintendo HUD digits)
        put("0", [0x3C, 0x66, 0x6E, 0x76, 0x66, 0x66, 0x3C, 0x00])
        put("1", [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00])
        put("2", [0x3C, 0x66, 0x06, 0x1C, 0x30, 0x66, 0x7E, 0x00])
        put("3", [0x3C, 0x66, 0x06, 0x1C, 0x06, 0x66, 0x3C, 0x00])
        put("4", [0x0E, 0x1E, 0x36, 0x66, 0x7F, 0x06, 0x06, 0x00])
        put("5", [0x7E, 0x60, 0x7C, 0x06, 0x06, 0x66, 0x3C, 0x00])
        put("6", [0x1C, 0x30, 0x60, 0x7C, 0x66, 0x66, 0x3C, 0x00])
        put("7", [0x7E, 0x66, 0x06, 0x0C, 0x18, 0x18, 0x18, 0x00])
        put("8", [0x3C, 0x66, 0x66, 0x3C, 0x66, 0x66, 0x3C, 0x00])
        put("9", [0x3C, 0x66, 0x66, 0x3E, 0x06, 0x0C, 0x38, 0x00])

        // Uppercase A-Z
        put("A", [0x18, 0x3C, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x00])
        put("B", [0x7C, 0x66, 0x66, 0x7C, 0x66, 0x66, 0x7C, 0x00])
        put("C", [0x3C, 0x66, 0x60, 0x60, 0x60, 0x66, 0x3C, 0x00])
        put("D", [0x78, 0x6C, 0x66, 0x66, 0x66, 0x6C, 0x78, 0x00])
        put("E", [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x7E, 0x00])
        put("F", [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x60, 0x00])
        put("G", [0x3C, 0x66, 0x60, 0x6E, 0x66, 0x66, 0x3E, 0x00])
        put("H", [0x66, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66, 0x00])
        put("I", [0x3C, 0x18, 0x18, 0x18, 0x18, 0x18, 0x3C, 0x00])
        put("J", [0x1E, 0x0C, 0x0C, 0x0C, 0x6C, 0x6C, 0x38, 0x00])
        put("K", [0x66, 0x6C, 0x78, 0x70, 0x78, 0x6C, 0x66, 0x00])
        put("L", [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00])
        put("M", [0x63, 0x77, 0x7F, 0x6B, 0x63, 0x63, 0x63, 0x00])
        put("N", [0x66, 0x76, 0x7E, 0x7E, 0x6E, 0x66, 0x66, 0x00])
        put("O", [0x3C, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00])
        put("P", [0x7C, 0x66, 0x66, 0x7C, 0x60, 0x60, 0x60, 0x00])
        put("Q", [0x3C, 0x66, 0x66, 0x66, 0x6E, 0x3C, 0x0E, 0x00])
        put("R", [0x7C, 0x66, 0x66, 0x7C, 0x78, 0x6C, 0x66, 0x00])
        put("S", [0x3C, 0x66, 0x60, 0x3C, 0x06, 0x66, 0x3C, 0x00])
        put("T", [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00])
        put("U", [0x66, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00])
        put("V", [0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x18, 0x00])
        put("W", [0x63, 0x63, 0x63, 0x6B, 0x7F, 0x77, 0x63, 0x00])
        put("X", [0x66, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x66, 0x00])
        put("Y", [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00])
        put("Z", [0x7E, 0x06, 0x0C, 0x18, 0x30, 0x60, 0x7E, 0x00])

        // Map lowercase a-z to crisp NES uppercase glyphs (with distinct small 'x' for 'x00' HUD usage)
        for code in UInt8(ascii: "A")...UInt8(ascii: "Z") {
            table[Int(code + 32)] = table[Int(code)]
        }
        put("x", crossGlyphRows)

        // Punctuation & menu symbols
        put(" ", blankGlyph)
        put("-", [0x00, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00, 0x00])
        put("_", [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x7E, 0x00])
        put("!", [0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18, 0x00])
        put("?", [0x3C, 0x66, 0x06, 0x1C, 0x18, 0x00, 0x18, 0x00])
        put(".", [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x00])
        put(",", [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x30])
        put(":", [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x00, 0x00])
        put(";", [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x30, 0x00])
        put("/", [0x06, 0x0C, 0x18, 0x30, 0x60, 0x40, 0x00, 0x00])
        put("+", [0x00, 0x18, 0x18, 0x7E, 0x18, 0x18, 0x00, 0x00])
        put("=", [0x00, 0x00, 0x7E, 0x00, 0x7E, 0x00, 0x00, 0x00])
        put("*", [0x00, 0x66, 0x3C, 0xFF, 0x3C, 0x66, 0x00, 0x00])
        put("<", [0x0C, 0x18, 0x30, 0x60, 0x30, 0x18, 0x0C, 0x00])
        put(">", [0x30, 0x18, 0x0C, 0x06, 0x0C, 0x18, 0x30, 0x00])
        put("(", [0x0C, 0x18, 0x30, 0x30, 0x30, 0x18, 0x0C, 0x00])
        put(")", [0x30, 0x18, 0x0C, 0x0C, 0x0C, 0x18, 0x30, 0x00])
        put("[", [0x3C, 0x30, 0x30, 0x30, 0x30, 0x30, 0x3C, 0x00])
        put("]", [0x3C, 0x0C, 0x0C, 0x0C, 0x0C, 0x0C, 0x3C, 0x00])
        put("'", [0x18, 0x18, 0x30, 0x00, 0x00, 0x00, 0x00, 0x00])
        put("\"", [0x66, 0x66, 0x24, 0x00, 0x00, 0x00, 0x00, 0x00])
        put("%", [0x62, 0x64, 0x08, 0x10, 0x26, 0x46, 0x00, 0x00])
        put("#", [0x24, 0x7E, 0x24, 0x24, 0x7E, 0x24, 0x00, 0x00])
        put("@", copyrightGlyphRows)
        return table
    }()

    @inline(__always)
    public static func glyphRows(for char: Character) -> [UInt8] {
        if let ascii = char.asciiValue, ascii < 128 {
            return asciiTable[Int(ascii)]
        }
        switch char {
        case "×", "✕", "✖":
            return crossGlyphRows
        case "©":
            return copyrightGlyphRows
        case "—", "–":
            return asciiTable[Int(UInt8(ascii: "-"))]
        default:
            return blankGlyph
        }
    }

    // Pre-baked 4-phase 8x8 shimmering HUD coin sprites
    private static let hudCoinFrames: [PixelSprite] = {
        let golds: [UInt32] = [
            NESPalette.marioSkin,      // #FCA044
            NESPalette.questionOrange, // #E45C10
            NESPalette.questionBronze, // #AC7C00
            NESPalette.questionOrange  // #E45C10
        ]
        let highlights: [UInt32] = [
            NESPalette.pureWhite,
            NESPalette.marioSkin,
            NESPalette.questionOrange,
            NESPalette.marioSkin
        ]
        return (0..<4).map { i in
            let pal: [Character: UInt32] = [
                ".": NESColor.transparent,
                "G": golds[i],
                "H": highlights[i],
                "Z": NESPalette.questionBronze,
                "K": NESPalette.nightBlack
            ]
            return PixelSprite.fromGrid([
                "..GGGK..",
                ".GHGGGK.",
                ".GHGZGK.",
                ".GHGZGK.",
                ".GHGZGK.",
                ".GHGGGK.",
                "..GGGKK.",
                "...KKK.."
            ], palette: pal)
        }
    }()

    @inline(__always)
    public static func hudCoinIcon(frame: Int) -> PixelSprite {
        let positive = frame >= 0 ? frame : -frame
        return hudCoinFrames[(positive / 8) % 4]
    }

    private static let prebakedCrossGlyph: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite
        ]
        return PixelSprite.fromGrid([
            "........",
            ".WW..WW.",
            "..WWWW..",
            "...WW...",
            "..WWWW..",
            ".WW..WW.",
            "........",
            "........"
        ], palette: pal)
    }()

    @inline(__always)
    public static func hudCrossGlyph() -> PixelSprite {
        prebakedCrossGlyph
    }

    private static let prebakedCursorMushroom: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "R": NESPalette.marioRed,
            "S": NESPalette.marioSkin,
            "W": NESPalette.pureWhite,
            "B": NESPalette.marioBrown
        ]
        return PixelSprite.fromGrid([
            "..RRRR..",
            ".RWWRRR.",
            "RWWWRRWR",
            "RRRRRRWR",
            "RRRRRRRR",
            ".BSSSSB.",
            ".BSBSBS.",
            "..BBBB.."
        ], palette: pal)
    }()

    @inline(__always)
    public static func cursorMushroom() -> PixelSprite {
        prebakedCursorMushroom
    }
}
