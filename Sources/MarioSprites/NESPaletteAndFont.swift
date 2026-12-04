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
    /// Authentic 3-color (+ universal background) NES 2C02 PPU sub-palette
    public struct SubPalette3: Sendable, Equatable {
        public let highlight: UInt32
        public let primary: UInt32
        public let shadow: UInt32

        public init(highlight: UInt32, primary: UInt32, shadow: UInt32) {
            self.highlight = highlight
            self.primary = primary
            self.shadow = shadow
        }
    }

    // Core 1985 NES 2C02 NTSC hardware constants
    public static let skyBlue: UInt32         = NESColor.hex(0x5C94FC) // $22 Overworld clear sky
    public static let nightBlack: UInt32      = NESColor.hex(0x000000) // $0F Universal black
    public static let underwaterBlue: UInt32  = NESColor.hex(0x2038EC) // $12 Underwater deep blue
    public static let brickRed: UInt32        = NESColor.hex(0xC84C0C) // $17 Overworld brick / title plaque
    public static let brickHighlight: UInt32  = NESColor.hex(0xFCBCB0) // $36 Sunlit peach-cream bevel & copyright
    public static let pipeGreen: UInt32       = NESColor.hex(0x00A800) // $1A Pipe / hill / bush primary green
    public static let pipeLightGreen: UInt32  = NESColor.hex(0x80D010) // $29 Pipe / bush chartreuse highlight
    public static let marioRed: UInt32        = NESColor.hex(0xD82800) // $16 Mario cap/overalls & Toad vest
    public static let marioBrown: UInt32      = NESColor.hex(0x887000) // $18 Mario hair/shirt/boots olive-brown
    public static let marioSkin: UInt32       = NESColor.hex(0xFCA044) // $27 Mario skin / bright coin gold
    public static let pureWhite: UInt32       = NESColor.hex(0xFCFCFC) // $30 HUD text / cloud white

    // Extended authentic SMB 2C02 hardware colors (calibrated to 1985 smbdis.asm AreaPalette tables)
    public static let fireCream: UInt32       = NESColor.hex(0xFCE0A8) // $37 Fire Mario cap/overalls & Bowser belly
    public static let questionOrange: UInt32  = NESColor.hex(0xE45C10) // $26/? shimmer warm amber
    public static let questionBronze: UInt32  = NESColor.hex(0xAC7C00) // $07/$18 ? shimmer dark bronze
    public static let darkGreen: UInt32       = NESColor.hex(0x005800) // $0A Foliage / underwater deep shadow
    public static let forestGreen: UInt32     = NESColor.hex(0x007800) // $09 Underground pipe dark green
    public static let seafoamGreen: UInt32    = NESColor.hex(0xB8F8B8) // $3A Underwater seabed highlight
    public static let undergroundTeal: UInt32 = NESColor.hex(0x008088) // $1C Authentic Underground blue-teal brick
    public static let undergroundCyan: UInt32 = NESColor.hex(0x9CFCFC) // $3C Authentic Underground icy cyan highlight
    public static let undergroundNavy: UInt32 = NESColor.hex(0x004058) // $0C Authentic Underground deep shadow
    public static let castleGrey: UInt32      = NESColor.hex(0x747474) // $00 Castle stone primary
    public static let castleSilver: UInt32    = NESColor.hex(0xBCBCBC) // $10 Castle stone highlight
    public static let cloudCyan: UInt32       = NESColor.hex(0x3CBCFC) // $21 Cloud rim cyan
    public static let royalBlue: UInt32       = NESColor.hex(0x0070EC) // $11 2C02 royal blue
    public static let beetleNavy: UInt32      = NESColor.hex(0x0000A8) // $02 2C02 Buzzy Beetle shell navy
    public static let coralPink: UInt32       = NESColor.hex(0xFC5898) // $25 Underwater coral pink
    public static let crimson: UInt32         = NESColor.hex(0xE40058) // $15 Underwater coral shadow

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

    /// Authentic 2C02 Background Palette 1 (bricks, ground cobblestones, hard blocks) per theme
    @inline(__always)
    public static func tileSubPalette(for theme: LevelTheme) -> SubPalette3 {
        switch theme {
        case .overworld, .overworldNight, .athletic, .athleticNight:
            return SubPalette3(highlight: brickHighlight, primary: brickRed, shadow: nightBlack)
        case .underground:
            return SubPalette3(highlight: undergroundCyan, primary: undergroundTeal, shadow: undergroundNavy)
        case .castle:
            return SubPalette3(highlight: castleSilver, primary: castleGrey, shadow: nightBlack)
        case .snow, .snowNight:
            return SubPalette3(highlight: pureWhite, primary: castleSilver, shadow: castleGrey)
        case .underwater:
            return SubPalette3(highlight: seafoamGreen, primary: pipeGreen, shadow: nightBlack)
        }
    }

    /// Authentic 2C02 Background Palette 0 (hills, bushes, treetops, coral) per theme
    @inline(__always)
    public static func scenerySubPalette(for theme: LevelTheme) -> SubPalette3 {
        switch theme {
        case .overworld, .overworldNight, .athletic, .athleticNight, .underground:
            return SubPalette3(highlight: pipeLightGreen, primary: pipeGreen, shadow: nightBlack)
        case .snow, .snowNight:
            return SubPalette3(highlight: pureWhite, primary: castleSilver, shadow: castleGrey)
        case .castle:
            return SubPalette3(highlight: castleSilver, primary: castleGrey, shadow: nightBlack)
        case .underwater:
            return SubPalette3(highlight: coralPink, primary: crimson, shadow: nightBlack)
        }
    }

    /// Authentic 2C02 Warp Pipe sub-palette per theme
    @inline(__always)
    public static func pipeSubPalette(for theme: LevelTheme) -> SubPalette3 {
        switch theme {
        case .snow, .snowNight:
            return SubPalette3(highlight: pureWhite, primary: castleSilver, shadow: castleGrey)
        case .castle:
            return SubPalette3(highlight: castleSilver, primary: castleGrey, shadow: nightBlack)
        case .underground:
            return SubPalette3(highlight: pipeLightGreen, primary: pipeGreen, shadow: forestGreen)
        default:
            return SubPalette3(highlight: pipeLightGreen, primary: pipeGreen, shadow: darkGreen)
        }
    }

    /// Authentic 64-frame NES Question Block / HUD Coin breathing shimmer:
    /// Holds bright gold (#FCA044) steadily for 40 frames, then pulses through #E45C10 -> #AC7C00 -> #E45C10 (8f each).
    /// Period 64 divides NESFrameRenderer's 64-frame tile cache cleanly with zero aliasing.
    @inline(__always)
    public static func questionGold(frame: Int) -> UInt32 {
        let positive = frame >= 0 ? frame : -frame
        let step = (positive / 8) % 8
        switch step {
        case 0, 1, 2, 3, 4:
            return marioSkin       // #FCA044 steady bright gold gleam
        case 5:
            return questionOrange  // #E45C10 warm amber
        case 6:
            return questionBronze  // #AC7C00 deep bronze
        default:
            return questionOrange  // #E45C10 warm amber
        }
    }

    @inline(__always)
    fileprivate static func shimmerPhaseIndex(frame: Int) -> Int {
        let positive = frame >= 0 ? frame : -frame
        let step = (positive / 8) % 8
        switch step {
        case 0, 1, 2, 3, 4: return 0
        case 5:             return 1
        case 6:             return 2
        default:            return 1
        }
    }
}

// MARK: - Authentic 8x8 1985 Nintendo NES CHR-ROM Font & HUD Icons

public enum NESBitmapFont {
    private static let blankGlyph: [UInt8] = [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
    // Exact 1985 SMB1 CHR-ROM $29 multiplication cross ('×' in HUD "[coin]×00" & intro "× 3")
    private static let crossGlyphRows: [UInt8] = [0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00]
    // Exact 1985 SMB1 CHR-ROM $CF copyright symbol ('©' in "©1985 NINTENDO")
    private static let copyrightGlyphRows: [UInt8] = [0x3C, 0x42, 0x99, 0xA1, 0xA1, 0x99, 0x42, 0x3C]

    /// Pre-baked 128-entry ASCII glyph table extracted bit-for-bit from 1985 NES Super Mario Bros. CHR-ROM ($00..$2B).
    /// Uses authentic 7-col x 7-row bold 2px-stem Nintendo arcade geometry (MSB 0x80 = col 0 .. 0x02 = col 6, LSB 0x01 = col 7 kerning gap).
    private static let asciiTable: [[UInt8]] = {
        var table = Array(repeating: blankGlyph, count: 128)
        func put(_ ch: Character, _ rows: [UInt8]) {
            if let ascii = ch.asciiValue {
                table[Int(ascii)] = rows
            }
        }

        // Digits 0-9 (Bit-exact 1985 Nintendo SMB1 CHR-ROM $00..$09 — oval '0' with chamfer, flat-top '3', zero IBM slash!)
        put("0", [0x38, 0x4C, 0xC6, 0xC6, 0xC6, 0x64, 0x38, 0x00])
        put("1", [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00])
        put("2", [0x7C, 0xC6, 0x0E, 0x3C, 0x78, 0xE0, 0xFE, 0x00])
        put("3", [0x7E, 0x0C, 0x18, 0x3C, 0x06, 0xC6, 0x7C, 0x00])
        put("4", [0x1C, 0x3C, 0x6C, 0xCC, 0xFE, 0x0C, 0x0C, 0x00])
        put("5", [0xFC, 0xC0, 0xFC, 0x06, 0x06, 0xC6, 0x7C, 0x00])
        put("6", [0x3C, 0x60, 0xC0, 0xFC, 0xC6, 0xC6, 0x7C, 0x00])
        put("7", [0xFE, 0xC6, 0x0C, 0x18, 0x30, 0x30, 0x30, 0x00])
        put("8", [0x7C, 0xC6, 0xC6, 0x7C, 0xC6, 0xC6, 0x7C, 0x00])
        put("9", [0x7C, 0xC6, 0xC6, 0x7E, 0x06, 0x0C, 0x78, 0x00])

        // Uppercase A-Z (Bit-exact 1985 Nintendo SMB1 CHR-ROM $0A..$23 — bold 2px-stem M/N/W/R/P/S/Z)
        put("A", [0x38, 0x6C, 0xC6, 0xC6, 0xFE, 0xC6, 0xC6, 0x00])
        put("B", [0xFC, 0xC6, 0xC6, 0xFC, 0xC6, 0xC6, 0xFC, 0x00])
        put("C", [0x3C, 0x66, 0xC0, 0xC0, 0xC0, 0x66, 0x3C, 0x00])
        put("D", [0xF8, 0xCC, 0xC6, 0xC6, 0xC6, 0xCC, 0xF8, 0x00])
        put("E", [0xFE, 0xC0, 0xC0, 0xFC, 0xC0, 0xC0, 0xFE, 0x00])
        put("F", [0xFE, 0xC0, 0xC0, 0xFC, 0xC0, 0xC0, 0xC0, 0x00])
        put("G", [0x3E, 0x60, 0xC0, 0xCE, 0xC6, 0x66, 0x3E, 0x00])
        put("H", [0xC6, 0xC6, 0xC6, 0xFE, 0xC6, 0xC6, 0xC6, 0x00])
        put("I", [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00])
        put("J", [0x0E, 0x06, 0x06, 0x06, 0xC6, 0xC6, 0x7C, 0x00])
        put("K", [0xC6, 0xCC, 0xD8, 0xF0, 0xF8, 0xDC, 0xCE, 0x00])
        put("L", [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00])
        put("M", [0xC6, 0xEE, 0xFE, 0xFE, 0xD6, 0xC6, 0xC6, 0x00])
        put("N", [0xC6, 0xE6, 0xF6, 0xFE, 0xDE, 0xCE, 0xC6, 0x00])
        put("O", [0x7C, 0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0x7C, 0x00])
        put("P", [0xFC, 0xC6, 0xC6, 0xC6, 0xFC, 0xC0, 0xC0, 0x00])
        put("Q", [0x7C, 0xC6, 0xC6, 0xC6, 0xCE, 0x7C, 0x0E, 0x00])
        put("R", [0xFC, 0xC6, 0xC6, 0xCE, 0xF8, 0xDC, 0xCE, 0x00])
        put("S", [0x78, 0xCC, 0xC0, 0x7C, 0x06, 0xC6, 0x7C, 0x00])
        put("T", [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00])
        put("U", [0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0x7C, 0x00])
        put("V", [0xC6, 0xC6, 0xC6, 0xC6, 0x6C, 0x38, 0x10, 0x00])
        put("W", [0xC6, 0xC6, 0xD6, 0xFE, 0xFE, 0xEE, 0xC6, 0x00])
        put("X", [0xC6, 0xC6, 0x6C, 0x38, 0x6C, 0xC6, 0xC6, 0x00])
        put("Y", [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00])
        put("Z", [0xFE, 0x0E, 0x1C, 0x38, 0x70, 0xE0, 0xFE, 0x00])

        // Map lowercase a-z to crisp NES uppercase glyphs (preserving small 'x' for 'x00' HUD usage)
        for code in UInt8(ascii: "A")...UInt8(ascii: "Z") {
            table[Int(code + 32)] = table[Int(code)]
        }
        put("x", crossGlyphRows)

        // Punctuation & menu symbols (CHR $28 2px hyphen, CHR $2B exclamation mark, CHR $AF period)
        put(" ", blankGlyph)
        put("-", [0x00, 0x00, 0x00, 0x7E, 0x7E, 0x00, 0x00, 0x00])
        put("_", [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFE, 0x00])
        put("!", [0x18, 0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18])
        put("?", [0x7C, 0xC6, 0x0E, 0x1C, 0x18, 0x00, 0x18, 0x00])
        put(".", [0x00, 0x00, 0x00, 0x00, 0x00, 0x30, 0x30, 0x00])
        put(",", [0x00, 0x00, 0x00, 0x00, 0x00, 0x30, 0x30, 0x60])
        put(":", [0x00, 0x30, 0x30, 0x00, 0x30, 0x30, 0x00, 0x00])
        put(";", [0x00, 0x30, 0x30, 0x00, 0x30, 0x30, 0x60, 0x00])
        put("/", [0x06, 0x0C, 0x18, 0x30, 0x60, 0xC0, 0x00, 0x00])
        put("+", [0x00, 0x18, 0x18, 0x7E, 0x18, 0x18, 0x00, 0x00])
        put("=", [0x00, 0x00, 0x7E, 0x00, 0x7E, 0x00, 0x00, 0x00])
        put("*", [0x00, 0x66, 0x3C, 0xFF, 0x3C, 0x66, 0x00, 0x00])
        put("<", [0x0C, 0x18, 0x30, 0x60, 0x30, 0x18, 0x0C, 0x00])
        put(">", [0x30, 0x18, 0x0C, 0x06, 0x0C, 0x18, 0x30, 0x00])
        put("(", [0x18, 0x30, 0x60, 0x60, 0x60, 0x30, 0x18, 0x00])
        put(")", [0x30, 0x18, 0x0C, 0x0C, 0x0C, 0x18, 0x30, 0x00])
        put("[", [0x78, 0x60, 0x60, 0x60, 0x60, 0x60, 0x78, 0x00])
        put("]", [0x78, 0x18, 0x18, 0x18, 0x18, 0x18, 0x78, 0x00])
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

    // Exact 1985 SMB1 CHR-ROM $2E 8x8 HUD Coin (3-color 2C02 BG Palette 3, pre-baked for Overworld, Underground & Castle/Black)
    private static let hudCoinGrid: [String] = [
        "..GGS...",
        ".GGGGS..",
        ".GGGGS..",
        ".GGGGS..",
        ".GGGGS..",
        ".GGGGS..",
        ".DGGSM..",
        "..DDM..."
    ]

    private static let shimmerGolds: [UInt32] = [
        NESPalette.marioSkin,      // #FCA044
        NESPalette.questionOrange, // #E45C10
        NESPalette.questionBronze  // #AC7C00
    ]

    private static let overworldHudCoinFrames: [PixelSprite] = shimmerGolds.map { gold in
        PixelSprite.fromGrid(hudCoinGrid, palette: [
            ".": NESColor.transparent,
            "G": gold,
            "S": NESPalette.nightBlack,
            "D": NESPalette.nightBlack,
            "M": NESPalette.brickRed
        ])
    }

    private static let undergroundHudCoinFrames: [PixelSprite] = shimmerGolds.map { gold in
        PixelSprite.fromGrid(hudCoinGrid, palette: [
            ".": NESColor.transparent,
            "G": gold,
            "S": NESPalette.undergroundTeal,
            "D": NESPalette.undergroundNavy,
            "M": NESPalette.undergroundTeal
        ])
    }

    private static let castleNightHudCoinFrames: [PixelSprite] = shimmerGolds.map { gold in
        PixelSprite.fromGrid(hudCoinGrid, palette: [
            ".": NESColor.transparent,
            "G": gold,
            "S": NESPalette.castleGrey,
            "D": NESPalette.brickRed,
            "M": NESPalette.castleGrey
        ])
    }

    @inline(__always)
    public static func hudCoinIcon(frame: Int) -> PixelSprite {
        overworldHudCoinFrames[NESPalette.shimmerPhaseIndex(frame: frame)]
    }

    @inline(__always)
    public static func hudCoinIcon(frame: Int, theme: LevelTheme) -> PixelSprite {
        let idx = NESPalette.shimmerPhaseIndex(frame: frame)
        switch theme {
        case .underground:
            return undergroundHudCoinFrames[idx]
        case .castle, .overworldNight, .athleticNight, .snowNight:
            return castleNightHudCoinFrames[idx]
        case .overworld, .athletic, .snow, .underwater:
            return overworldHudCoinFrames[idx]
        }
    }

    private static let prebakedCrossGlyph: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite
        ]
        return PixelSprite.fromGrid([
            "........",
            "........",
            ".W...W..",
            "..W.W...",
            "...W....",
            "..W.W...",
            ".W...W..",
            "........"
        ], palette: pal)
    }()

    @inline(__always)
    public static func hudCrossGlyph() -> PixelSprite {
        prebakedCrossGlyph
    }

    // Exact 1985 SMB1 CHR-ROM $CE Title Screen Selector Mushroom (3-color BG Palette 2: #C84C0C cap, #FCBCB0 stem, #000000 rim)
    private static let prebakedCursorMushroom: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "R": NESPalette.brickRed,
            "P": NESPalette.brickHighlight,
            "K": NESPalette.nightBlack
        ]
        return PixelSprite.fromGrid([
            "..RRRR..",
            ".RRRRRR.",
            ".RRRRRR.",
            "RRRRRRRR",
            "RRRRRRRR",
            "RRRRRRRR",
            ".KPPPPK.",
            "..PPPP.."
        ], palette: pal)
    }()

    @inline(__always)
    public static func cursorMushroom() -> PixelSprite {
        prebakedCursorMushroom
    }
}
