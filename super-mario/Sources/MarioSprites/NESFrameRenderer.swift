import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import MarioCore

// MARK: - 256x240 RGBA8 Pixel FrameBuffer

public struct FrameBuffer: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public var pixels: [UInt32]

    public init(width: Int, height: Int, fill: UInt32 = NESColor.pack(r: 0, g: 0, b: 0)) {
        let w = max(1, width)
        let h = max(1, height)
        self.width = w
        self.height = h
        self.pixels = [UInt32](repeating: fill, count: w * h)
    }

    @inline(__always)
    public mutating func setPixel(x: Int, y: Int, color: UInt32) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        pixels[y * width + x] = color
    }

    @inline(__always)
    public func pixel(x: Int, y: Int) -> UInt32 {
        guard x >= 0, x < width, y >= 0, y < height else { return NESColor.transparent }
        return pixels[y * width + x]
    }
}

// MARK: - Authentic 1985 NES 2C02 Frame Renderer (32x30 Nametable & OAM Compositor)

public final class NESFrameRenderer: @unchecked Sendable {

    // Per-instance fast tile sprite cache keyed by (theme, shimmerBucket)
    private var cachedTheme: LevelTheme?
    private var cachedShimmerBucket: Int = -1
    private var tileCache: [PixelSprite?] = [PixelSprite?](repeating: nil, count: 64)

    public init() {}

    // MARK: - Master 256x240 Scene Compositor

    public func render(snapshot: GameWorldSnapshot) -> FrameBuffer {
        var fb: FrameBuffer
        switch snapshot.sceneMode {
        case .titleScreen:
            fb = renderTitleScreen(snapshot: snapshot)
        case .levelIntro:
            fb = renderBlackInterstitial(snapshot: snapshot, mode: .levelIntro)
        case .timeUp:
            fb = renderBlackInterstitial(snapshot: snapshot, mode: .timeUp)
        case .gameOver:
            fb = renderBlackInterstitial(snapshot: snapshot, mode: .gameOver)
        case .playing,
             .transformFreeze,
             .pipeTransition,
             .vineClimbing,
             .dying,
             .flagpoleSequence,
             .bowserDefeatSequence,
             .princessEnding,
             .paused:
            fb = renderWorldGameplay(snapshot: snapshot)
        }

        // Compact retro cheat status badges & toast (zero extra pixels when all cheats are OFF and toast is empty)
        if snapshot.overlayMode == .none && (snapshot.trainerConfig.hasAnyActive || !snapshot.trainerToastText.isEmpty) {
            drawTrainerStatusOverlay(into: &fb, snapshot: snapshot)
        }

        // Modal overlays (Trainer Panel / 32-Stage Select Panel / Pause Menu)
        switch snapshot.overlayMode {
        case .trainerPanel:
            drawTrainerPanelOverlay(into: &fb, snapshot: snapshot)
        case .stageSelectPanel:
            drawStageSelectOverlay(into: &fb, snapshot: snapshot)
        case .pauseMenu:
            drawPauseOverlay(into: &fb, snapshot: snapshot)
        case .none:
            if snapshot.sceneMode == .paused {
                drawPauseOverlay(into: &fb, snapshot: snapshot)
            }
        }

        return fb
    }

    // MARK: - Integer Nearest-Neighbor Upscaler & CRT Phosphor Scanlines

    public func upscale(_ source: FrameBuffer, scale: Int, crtScanlines: Bool = false) -> FrameBuffer {
        let s = max(1, scale)
        if s == 1 && !crtScanlines {
            return source
        }
        let srcW = source.width
        let srcH = source.height
        let outW = srcW * s
        let outH = srcH * s
        var out = FrameBuffer(width: outW, height: outH, fill: NESPalette.nightBlack)

        source.pixels.withUnsafeBufferPointer { srcPtr in
            out.pixels.withUnsafeMutableBufferPointer { dstPtr in
                guard let srcBase = srcPtr.baseAddress, let dstBase = dstPtr.baseAddress else { return }
                for sy in 0..<srcH {
                    let srcRow = srcBase + sy * srcW
                    let firstDstY = sy * s
                    let firstDstRow = dstBase + firstDstY * outW

                    // Expand one horizontal row by integer factor `s`
                    var dx = 0
                    for sx in 0..<srcW {
                        let px = srcRow[sx]
                        for _ in 0..<s {
                            firstDstRow[dx] = px
                            dx += 1
                        }
                    }

                    // Replicate across `s` vertical scanlines (applying authentic CRT scanline attenuation on bottom line)
                    if s > 1 {
                        for subY in 1..<s {
                            let targetRow = dstBase + (firstDstY + subY) * outW
                            if crtScanlines && subY == s - 1 {
                                for x in 0..<outW {
                                    targetRow[x] = Self.darkenScanlinePixel(firstDstRow[x], factor: 176)
                                }
                            } else if crtScanlines && s >= 4 && subY == s - 2 {
                                for x in 0..<outW {
                                    targetRow[x] = Self.darkenScanlinePixel(firstDstRow[x], factor: 224)
                                }
                            } else {
                                targetRow.update(from: firstDstRow, count: outW)
                            }
                        }
                    } else if crtScanlines && (sy & 1) == 1 {
                        for x in 0..<outW {
                            firstDstRow[x] = Self.darkenScanlinePixel(firstDstRow[x], factor: 190)
                        }
                    }
                }
            }
        }
        return out
    }

    @inline(__always)
    private static func darkenScanlinePixel(_ pixel: UInt32, factor: UInt32) -> UInt32 {
        let r = ((pixel & 0xFF) * factor) >> 8
        let g = (((pixel >> 8) & 0xFF) * factor) >> 8
        let b = (((pixel >> 16) & 0xFF) * factor) >> 8
        let a = (pixel >> 24) & 0xFF
        return r | (g << 8) | (b << 16) | (a << 24)
    }

    // MARK: - Lossless sRGB PNG Export

    public static func writePNG(_ buffer: FrameBuffer, to path: String) throws {
        var raw = buffer.pixels
        let byteCount = raw.count * 4
        let data = Data(bytes: &raw, count: byteCount) as CFData
        guard let provider = CGDataProvider(data: data),
              let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let img = CGImage(
                  width: buffer.width,
                  height: buffer.height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: buffer.width * 4,
                  space: cs,
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent
              ) else {
            throw NSError(domain: "NESFrameRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGImage from FrameBuffer"])
        }
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "NESFrameRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG image destination at \(path)"])
        }
        CGImageDestinationAddImage(dest, img, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "NESFrameRenderer", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG write at \(path)"])
        }
    }

    // MARK: - Flagship macOS AppIcon Generator (1024x1024 Pure 2C02 World 1-1 Squircle)

    public static func renderAppIcon(size: Int = 1024) -> FrameBuffer {
        let iconSize = max(64, size)
        var out = FrameBuffer(width: iconSize, height: iconSize, fill: NESColor.transparent)

        // Build a razor-sharp 96x96 (6x6 native 16x16 metatiles) pure NES 2C02 World 1-1 scene from genuine 1985 CHR-ROM sprites
        let artSpan = 96
        let artSpanD = Double(artSpan)
        var art = FrameBuffer(width: artSpan, height: artSpan, fill: NESPalette.skyBlue)

        // 1. Genuine 1985 CHR-ROM World 1-1 cloud (upper-left) & rounded-apex spotted hill (lower-left)
        let cloudSprite = EnemyAndTileSprites.decorationSprite(kind: .cloudSmall, theme: .overworld)
        let hillSprite = EnemyAndTileSprites.decorationSprite(kind: .hillSmall, theme: .overworld)
        blitSprite(&art, sprite: cloudSprite, x: 6, y: 6)
        blitSprite(&art, sprite: hillSprite, x: -4, y: 48)

        // 2. Genuine 1985 CHR-ROM full 32x32 2-tile emerald warp pipe (checkerboard dither + 2px lip shadow) on lower-right
        let pipeTL = EnemyAndTileSprites.tileSprite(kind: .pipeTopLeft, theme: .overworld, frame: 0)
        let pipeTR = EnemyAndTileSprites.tileSprite(kind: .pipeTopRight, theme: .overworld, frame: 0)
        let pipeBL = EnemyAndTileSprites.tileSprite(kind: .pipeBodyLeft, theme: .overworld, frame: 0)
        let pipeBR = EnemyAndTileSprites.tileSprite(kind: .pipeBodyRight, theme: .overworld, frame: 0)
        blitSprite(&art, sprite: pipeTL, x: 56, y: 48)
        blitSprite(&art, sprite: pipeTR, x: 72, y: 48)
        blitSprite(&art, sprite: pipeBL, x: 56, y: 64)
        blitSprite(&art, sprite: pipeBR, x: 72, y: 64)

        // 3. Genuine 1985 CHR-ROM full 16px-tall cracked cobblestone ground row across bottom (y = 80..95)
        let groundTile = EnemyAndTileSprites.tileSprite(kind: .ground, theme: .overworld, frame: 0)
        for gx in stride(from: 0, to: artSpan, by: 16) {
            blitSprite(&art, sprite: groundTile, x: gx, y: 80)
        }

        // 4. Genuine 1985 CHR-ROM 16x16 4-rivet Gold Question Block & gleaming emerging coin above
        let questionTile = EnemyAndTileSprites.tileSprite(kind: .questionCoin, theme: .overworld, frame: 0)
        blitSprite(&art, sprite: questionTile, x: 38, y: 20)
        let coinItem = ItemEntity(id: 0, kind: .emergingCoin, x: 0, y: 0)
        let coinSprite = EnemyAndTileSprites.itemSprite(item: coinItem, frame: 3)
        blitSprite(&art, sprite: coinSprite, x: 38, y: 4)

        // 5. Genuine 1985 CHR-ROM 3-color Small Jumping Mario leaping up to bump the Question Block
        let jumpingMario = MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)
        blitSprite(&art, sprite: jumpingMario, x: 20, y: 40)

        // 6. Crisp 1985 riveted plaque border rim inside the squircle
        drawBevelFrame(&art)

        // Composite onto `iconSize x iconSize` macOS superellipse squircle with 4x4 supersampled AA + soft drop shadow
        let margin = Double(iconSize) * 0.082
        let bodySpan = Double(iconSize) - margin * 2.0
        let halfSpan = bodySpan * 0.5
        let center = Double(iconSize) * 0.5
        let cornerRadius = bodySpan * 0.224
        let innerHalf = halfSpan - cornerRadius

        @inline(__always)
        func signedSquircleDist(px: Double, py: Double, cx: Double, cy: Double) -> Double {
            let dx = abs(px - cx) - innerHalf
            let dy = abs(py - cy) - innerHalf
            if dx <= 0 && dy <= 0 {
                return max(dx, dy) - cornerRadius
            } else if dx > 0 && dy > 0 {
                let p = 4.3
                let rNorm = pow(pow(dx / cornerRadius, p) + pow(dy / cornerRadius, p), 1.0 / p)
                return (rNorm - 1.0) * cornerRadius
            } else {
                return max(dx, dy) - cornerRadius
            }
        }

        let shadowOffsetY = Double(iconSize) * 0.018
        let shadowBlur = Double(iconSize) * 0.028

        art.pixels.withUnsafeBufferPointer { artPtr in
            out.pixels.withUnsafeMutableBufferPointer { dstPtr in
                guard let artBase = artPtr.baseAddress, let dstBase = dstPtr.baseAddress else { return }
                for y in 0..<iconSize {
                    let py = Double(y) + 0.5
                    let rowOffset = y * iconSize
                    for x in 0..<iconSize {
                        let px = Double(x) + 0.5
                        let quickDist = signedSquircleDist(px: px, py: py, cx: center, cy: center)

                        if quickDist <= -1.2 {
                            let u = min(artSpan - 1, max(0, Int(((px - margin) / bodySpan) * artSpanD)))
                            let v = min(artSpan - 1, max(0, Int(((py - margin) / bodySpan) * artSpanD)))
                            dstBase[rowOffset + x] = artBase[v * artSpan + u]
                        } else if quickDist < 1.2 {
                            var cov = 0
                            for sy in 0..<4 {
                                let subY = Double(y) + (Double(sy) + 0.5) * 0.25
                                for sx in 0..<4 {
                                    let subX = Double(x) + (Double(sx) + 0.5) * 0.25
                                    if signedSquircleDist(px: subX, py: subY, cx: center, cy: center) <= 0 {
                                        cov += 1
                                    }
                                }
                            }
                            let u = min(artSpan - 1, max(0, Int(((px - margin) / bodySpan) * artSpanD)))
                            let v = min(artSpan - 1, max(0, Int(((py - margin) / bodySpan) * artSpanD)))
                            let fg = artBase[v * artSpan + u]
                            let fgA = (cov * 255) / 16

                            let sDist = signedSquircleDist(px: px, py: py - shadowOffsetY, cx: center, cy: center)
                            let shAlpha: Int
                            if sDist < shadowBlur {
                                let t = max(0.0, min(1.0, 1.0 - max(0.0, sDist) / shadowBlur))
                                shAlpha = Int(t * t * 96.0)
                            } else {
                                shAlpha = 0
                            }
                            dstBase[rowOffset + x] = Self.compositeOverShadow(fg: fg, fgAlpha: fgA, shadowAlpha: shAlpha)
                        } else {
                            let sDist = signedSquircleDist(px: px, py: py - shadowOffsetY, cx: center, cy: center)
                            if sDist < shadowBlur {
                                let t = max(0.0, min(1.0, 1.0 - max(0.0, sDist) / shadowBlur))
                                let shA = UInt8(min(255, Int(t * t * 96.0)))
                                if shA > 0 {
                                    dstBase[rowOffset + x] = NESColor.pack(r: 0, g: 0, b: 0, a: shA)
                                }
                            }
                        }
                    }
                }
            }
        }

        return out
    }

    @inline(__always)
    private static func compositeOverShadow(fg: UInt32, fgAlpha: Int, shadowAlpha: Int) -> UInt32 {
        let fa = max(0, min(255, fgAlpha))
        if fa == 255 { return fg }
        let sa = max(0, min(255, shadowAlpha))
        let outA = fa + ((sa * (255 - fa)) / 255)
        guard outA > 0 else { return NESColor.transparent }
        let (r, g, b, _) = NESColor.unpack(fg)
        let pr = UInt8(min(255, (Int(r) * fa) / 255))
        let pg = UInt8(min(255, (Int(g) * fa) / 255))
        let pb = UInt8(min(255, (Int(b) * fa) / 255))
        return NESColor.pack(r: pr, g: pg, b: pb, a: UInt8(min(255, outA)))
    }

    // MARK: - 1. Title Screen Renderer (1:1 1985 mw_SMB_Title_Screen.png Nametable)

    private func renderTitleScreen(snapshot: GameWorldSnapshot) -> FrameBuffer {
        var fb = FrameBuffer(
            width: NESConstants.screenWidth,
            height: NESConstants.screenHeight,
            fill: NESPalette.skyBlue
        )
        prepareTileCache(theme: .overworld, frame: snapshot.frameIndex)

        // 1. Exact 1985 Title Screen scenery: left-bottom 5x2.5 large hill (x=0, y=168) & right-bottom 3-lobed bush (x=184, y=192)
        //    (Strictly NO cloud drawn behind the title signboard per 1985 ROM Nametable!)
        Self.blitSprite(&fb, sprite: Self.titleBackdropHillSprite, x: 0, y: 168)
        Self.blitSprite(&fb, sprite: Self.titleBackdropBushSprite, x: 184, y: 192)

        // 2. Ground rows 13..14 (y = 208..239) across all 16 visible columns
        let groundSprite = cachedTileSprite(kind: .ground, theme: .overworld, frame: snapshot.frameIndex)
        for col in 0..<16 {
            Self.blitSprite(&fb, sprite: groundSprite, x: col * 16, y: 208)
            Self.blitSprite(&fb, sprite: groundSprite, x: col * 16, y: 224)
        }

        // 3. Small Mario standing at World 1-1 start (x = 40, y = 192) in front of the green hill
        let marioPose = (snapshot.mario.pose == .dead || snapshot.mario.pose == .transforming) ? .idle : snapshot.mario.pose
        let baseMario = MarioSpriteAtlas.sprite(form: .small, pose: marioPose, starPhase: nil)
        let titleMarioSprite = (snapshot.mario.facing == .left) ? baseMario.flippedHorizontally() : baseMario
        let marioX = (snapshot.mario.visible && snapshot.mario.x >= 0 && snapshot.mario.x <= 240)
            ? Int(floor(snapshot.mario.x))
            : 40
        let marioBottomY = (snapshot.mario.visible && snapshot.mario.y >= 120 && snapshot.mario.y <= 208)
            ? Int(floor(snapshot.mario.y + snapshot.mario.hitboxHeight))
            : 208
        Self.blitSprite(&fb, sprite: titleMarioSprite, x: marioX, y: marioBottomY - titleMarioSprite.height)

        // 4. Giant 176x88 3D Riveted "SUPER MARIO BROS." Plaque at exact Nametable (col 5, row 4) -> (x: 40, y: 32)
        Self.blitSprite(&fb, sprite: SMBTitleAndEndingArt.titleLogoBanner(), x: 40, y: 32)

        // 5. "©1985 NINTENDO" right-aligned beneath signboard (Row 15, Col 13 -> x = 104, y = 120) in #FCBCB0
        Self.drawText(&fb, "©1985 NINTENDO", x: 104, y: 120, color: NESPalette.brickHighlight)

        // 6. Player Selection Menu & Red Mushroom Cursor (Row 18 y=144, Row 20 y=160, Cursor Col 9 x=72, Text Col 11 x=88)
        Self.drawText(&fb, "1 PLAYER GAME", x: 88, y: 144, color: NESPalette.pureWhite)
        Self.drawText(&fb, "2 PLAYER GAME", x: 88, y: 160, color: NESPalette.pureWhite)
        let cursorY = (snapshot.selectedTitleOption == 0) ? 144 : 160
        Self.blitSprite(&fb, sprite: NESBitmapFont.cursorMushroom(), x: 72, y: cursorY)

        // 7. Top Score ("TOP- 000000" at exact Nametable Row 23, Col 12 -> x = 96, y = 184)
        let best = min(999_999, max(0, max(snapshot.topScore, snapshot.score)))
        let topStr = "TOP- " + Self.zeroPadded(best, digits: 6)
        Self.drawText(&fb, topStr, x: 96, y: 184, color: NESPalette.pureWhite)

        // 8. Classic 4-Column Top HUD (timer digits blank on Title Screen per 1985 NES ROM)
        drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: false, hudTheme: .overworld)

        return fb
    }

    // MARK: - 2. Pure Black Interstitial Screens (levelIntro, timeUp, gameOver — Exact 8x8 Tile Alignment)

    private func renderBlackInterstitial(snapshot: GameWorldSnapshot, mode: GameSceneMode) -> FrameBuffer {
        var fb = FrameBuffer(
            width: NESConstants.screenWidth,
            height: NESConstants.screenHeight,
            fill: NESPalette.nightBlack
        )

        // 1985 NES ROM blanks the 3 timer digits on all black interstitial screens; use .castle sub-palette so coin 3D rim gleams on black
        drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: false, hudTheme: .castle)

        switch mode {
        case .levelIntro:
            // "WORLD  X-Y" (10 chars with double space) at Row 10, Col 11 -> (x: 88, y: 80)
            let worldText = "WORLD  \(snapshot.levelID.world)-\(snapshot.levelID.stage)"
            Self.drawText(&fb, worldText, x: 88, y: 80, color: NESPalette.pureWhite)

            // Small Mario (x: 96, y: 104) + crisp 1px '×' (x: 120, y: 112) + lives count (x: 136, y: 112)
            let smallMario = MarioSpriteAtlas.sprite(form: .small, pose: .idle, starPhase: nil)
            Self.blitSprite(&fb, sprite: smallMario, x: 96, y: 120 - smallMario.height)
            Self.blitSprite(&fb, sprite: NESBitmapFont.hudCrossGlyph(), x: 120, y: 112)
            let livesStr = "\(max(0, snapshot.lives))"
            Self.drawText(&fb, livesStr, x: 136, y: 112, color: NESPalette.pureWhite)

        case .timeUp:
            // "TIME UP" (7 chars) at Row 15, Col 12 -> (x: 96, y: 120)
            Self.drawText(&fb, "TIME UP", x: 96, y: 120, color: NESPalette.pureWhite)

        case .gameOver:
            // "GAME OVER" (9 chars) at Row 15, Col 11 -> (x: 88, y: 120)
            Self.drawText(&fb, "GAME OVER", x: 88, y: 120, color: NESPalette.pureWhite)

        default:
            break
        }

        return fb
    }

    // MARK: - 3. Full Gameplay & Cutscene Layer Compositor

    private func renderWorldGameplay(snapshot: GameWorldSnapshot) -> FrameBuffer {
        let bg = NESPalette.backgroundColor(for: snapshot.theme)
        var fb = FrameBuffer(
            width: NESConstants.screenWidth,
            height: NESConstants.screenHeight,
            fill: bg
        )
        let camX = Int(floor(snapshot.cameraX))
        prepareTileCache(theme: snapshot.theme, frame: snapshot.frameIndex)

        // Authentic 1985 World 2-2 / 7-2 / 8-4 Underwater split sky band (y=0..31 skyBlue) & white wave crest (y=32..39)
        if snapshot.theme == .underwater {
            drawUnderwaterSurfaceWaves(into: &fb, frame: snapshot.frameIndex, camX: camX)
        }

        // Layer 1: Background Scenery (clouds, hills, bushes, fences, trees, castle/coral accents)
        drawDecorations(into: &fb, snapshot: snapshot, camX: camX, themeOverride: nil)

        // Layer 2: Rising Castle Victory Star Flag (aligned 1:1 with T01 castleFlagY 128->96 on 5x5 castle & 96->80 on legacy 5x7 castle)
        if let castleCol = snapshot.castleCol {
            var topCastleRow = 8
            let maxCheckRow = min(12, max(4, snapshot.heightRows - 1))
            if maxCheckRow >= 4 {
                for r in 4...maxCheckRow {
                    let k = tileInSnapshot(snapshot, col: castleCol + 2, row: r)
                    if k == .castleBattlement || k == .castleBrick || k == .castleWindowLeft || k == .castleWindowRight {
                        topCastleRow = r
                        break
                    }
                }
            }
            let roofY = topCastleRow * 16
            if snapshot.castleFlagY < Double(roofY) - 0.5 {
                let flagSprite = EnemyAndTileSprites.castleStarFlagSprite()
                let fx = (castleCol + 2) * 16 - camX
                let fy = Int(floor(snapshot.castleFlagY))
                Self.blitSprite(&fb, sprite: flagSprite, x: fx, y: fy)
                // Extend 2px mast into solid turret masonry so zero sky gap shows above or through battlement crenels
                let mastTop = fy + flagSprite.height
                let mastBottom = roofY + 16
                if mastTop < mastBottom {
                    Self.fillRect(&fb, x: fx + 1, y: mastTop, w: 2, h: mastBottom - mastTop, color: NESPalette.pureWhite)
                }
            }
        }

        // Layer 3: Emerging Power-Ups, Growing Vines, Piranha Plants & Pipe-Transitioning Mario (behind tiles!)
        for item in snapshot.items where item.alive {
            if item.kind == .vine {
                drawGrowingVine(into: &fb, item: item, camX: camX, frame: snapshot.frameIndex)
            } else if item.emerging && item.kind != .emergingCoin {
                let sp = EnemyAndTileSprites.itemSprite(item: item, frame: snapshot.frameIndex)
                Self.blitSprite(&fb, sprite: sp, x: Int(floor(item.x)) - camX, y: Int(floor(item.y)))
            }
        }

        for enemy in snapshot.enemies where enemy.alive && enemy.kind == .piranhaPlant && enemy.phase != .hiddenInPipe {
            let sp = EnemyAndTileSprites.enemySprite(enemy: enemy, theme: snapshot.theme, frame: snapshot.frameIndex)
            Self.blitSprite(&fb, sprite: sp, x: Int(floor(enemy.x)) - camX, y: Int(floor(enemy.y)))
        }

        if snapshot.sceneMode == .pipeTransition && snapshot.mario.visible {
            drawMario(into: &fb, snapshot: snapshot, camX: camX)
        }

        // Layer 4: Foreground Tilemap (with upward bumpedTiles arc offset; hidden blocks invisible until bumped)
        drawTiles(into: &fb, snapshot: snapshot, camX: camX, themeOverride: nil)

        // Layer 5: Flagpole Pennant Flag (placed at -9px so right vertical edge sits flush beside shaft col +7)
        if let flagpoleCol = snapshot.flagpoleCol {
            let flagSp = EnemyAndTileSprites.flagpoleFlagSprite()
            let fx = flagpoleCol * 16 - 9 - camX
            let fy = Int(floor(snapshot.flagY))
            Self.blitSprite(&fb, sprite: flagSp, x: fx, y: fy)
        }

        // Layer 6: Moving Platforms (1:1 mw_SMBPlatform & mw_SMB_Coin_Heaven_Lift + balance pulley ropes) & Active Items
        drawMovingPlatforms(into: &fb, snapshot: snapshot, camX: camX)

        for item in snapshot.items where item.alive {
            if item.kind == .vine { continue }
            if !item.emerging || item.kind == .emergingCoin {
                let sp = EnemyAndTileSprites.itemSprite(item: item, frame: snapshot.frameIndex)
                Self.blitSprite(&fb, sprite: sp, x: Int(floor(item.x)) - camX, y: Int(floor(item.y)))
            }
        }

        // Layer 7: Enemies, 6-Ball Rotating Fire-Bars & Bowser (with foreground lava occlusion for sinking Bowser/Podoboo)
        drawEnemies(into: &fb, snapshot: snapshot, camX: camX)
        drawForegroundLavaMask(into: &fb, snapshot: snapshot, camX: camX)

        // Layer 8: Optional Speedrun Ghost Shadow (pure 2C02 1-bit checkerboard stipple — zero non-NES alpha tint!)
        if let ghost = snapshot.ghostSample,
           ghost.subAreaID == snapshot.subAreaID,
           (abs(ghost.x - snapshot.mario.x) > 4.0 || abs(ghost.y - snapshot.mario.y) > 4.0) {
            let baseGhost = MarioSpriteAtlas.sprite(form: ghost.form, pose: ghost.pose, starPhase: nil)
            let orientedGhost = (ghost.facing == .left && ghost.pose != .dead) ? baseGhost.flippedHorizontally() : baseGhost
            let ghostBottom = Int(floor(ghost.y)) + ((ghost.form == .small || ghost.pose == .crouch) ? 16 : 32)
            Self.blitSpriteDithered(
                &fb,
                sprite: orientedGhost,
                x: Int(floor(ghost.x)) - camX,
                y: ghostBottom - orientedGhost.height,
                parity: snapshot.frameIndex & 1
            )
        }

        // Layer 9: Mario (horizontal flip, invulnerability flicker, authentic 16x24 grow/shrink & 4-palette fire flash)
        if snapshot.sceneMode != .pipeTransition && snapshot.mario.visible {
            drawMario(into: &fb, snapshot: snapshot, camX: camX)
            // Authentic 1985 PPU OAM background-priority occlusion as Mario steps inside the goal castle doorway
            if snapshot.sceneMode == .flagpoleSequence {
                drawCastleDoorRightWallMask(into: &fb, snapshot: snapshot, camX: camX)
            }
        }

        // Layer 10: Projectiles (Mario fireballs, Hammer Bro hammers, Bowser flames)
        for proj in snapshot.projectiles where proj.alive {
            var sp = EnemyAndTileSprites.projectileSprite(projectile: proj, frame: snapshot.frameIndex)
            if proj.kind == .bowserFlame && proj.vx > 0 {
                sp = sp.flippedHorizontally()
            }
            Self.blitSprite(&fb, sprite: sp, x: Int(floor(proj.x)) - camX, y: Int(floor(proj.y)))
        }

        // Layer 11: Visual Effects (4-piece brick debris, fireworks, score/1UP popups, coin sparkles, fireball pops)
        drawEffects(into: &fb, snapshot: snapshot, camX: camX)

        // Layer 12: In-Level Text Banners (WELCOME TO WARP ZONE!, centered 8x8 warp-pipe digits) & Toad/Princess Ending Dialog
        for banner in snapshot.banners {
            let trimmed = banner.text.trimmingCharacters(in: .whitespaces)
            let isWarpDigit = (banner.row == 8 && trimmed.count == 1 && trimmed.first?.isNumber == true)
            let bx = banner.col * 16 + ((isWarpDigit && banner.text.count == 1) ? 8 : 0) - camX
            let by = banner.row * 16 + (isWarpDigit ? 8 : 0)
            if bx + banner.text.count * 8 > 0 && bx < NESConstants.screenWidth {
                Self.drawText(&fb, banner.text, x: bx, y: by, color: NESPalette.pureWhite)
            }
        }

        if !snapshot.dialogLines.isEmpty {
            drawCastleEndingDialog(into: &fb, lines: snapshot.dialogLines, marioTopY: Int(floor(snapshot.mario.y)))
        }

        // Layer 13: Fixed 4-Column Classic Top HUD
        drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: true, hudTheme: snapshot.theme)

        return fb
    }

    // MARK: - 4. Classic 4-Column Top HUD (1:1 Nametable Col/Row Alignment)

    private func drawHUD(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, showTimeDigits: Bool, hudTheme: LevelTheme) {
        // Row 2 (y = 16): MARIO (col 3, x=24) | WORLD (col 18, x=144) | TIME (col 25, x=200)
        Self.drawText(&fb, "MARIO", x: 24, y: 16, color: NESPalette.pureWhite)
        Self.drawText(&fb, "WORLD", x: 144, y: 16, color: NESPalette.pureWhite)
        Self.drawText(&fb, "TIME", x: 200, y: 16, color: NESPalette.pureWhite)

        // Row 3 (y = 24): 000000 (col 3, x=24) | [coin]×00 (cols 11..14, x=88..119) | X-X (cols 19..21, x=152) | 400 (cols 26..28, x=208)
        let scoreStr = Self.zeroPadded(min(999_999, max(0, snapshot.score)), digits: 6)
        Self.drawText(&fb, scoreStr, x: 24, y: 24, color: NESPalette.pureWhite)

        let coinIcon = NESBitmapFont.hudCoinIcon(frame: snapshot.frameIndex, theme: hudTheme)
        Self.blitSprite(&fb, sprite: coinIcon, x: 88, y: 24)
        Self.blitSprite(&fb, sprite: NESBitmapFont.hudCrossGlyph(), x: 96, y: 24)

        let coinStr = Self.zeroPadded(max(0, snapshot.coins) % 100, digits: 2)
        Self.drawText(&fb, coinStr, x: 104, y: 24, color: NESPalette.pureWhite)

        Self.drawText(&fb, snapshot.levelID.code, x: 152, y: 24, color: NESPalette.pureWhite)

        if showTimeDigits {
            let timeStr = Self.zeroPadded(min(999, max(0, snapshot.timeRemaining)), digits: 3)
            Self.drawText(&fb, timeStr, x: 208, y: 24, color: NESPalette.pureWhite)
        }
    }

    private func drawCastleEndingDialog(into fb: inout FrameBuffer, lines: [String], marioTopY: Int) {
        // Authentic 1985 Toad Retainer layout (mw_Mushroom_Retainer_SMB1_W1-4_rescued.png):
        //   Row 10 (y=80),  Col 8 (x=64): "THANK YOU MARIO!"
        //   Row 14 (y=112), Col 5 (x=40): "BUT OUR PRINCESS IS IN"
        //   Row 16 (y=128), Col 5 (x=40): "ANOTHER CASTLE!" (left-aligned with row 14!)
        if lines.count == 3 && lines[1].uppercased().hasPrefix("BUT OUR") {
            Self.drawText(&fb, lines[0], x: 64, y: 80, color: NESPalette.pureWhite)
            Self.drawText(&fb, lines[1], x: 40, y: 112, color: NESPalette.pureWhite)
            Self.drawText(&fb, lines[2], x: 40, y: 128, color: NESPalette.pureWhite)
            return
        }

        // Authentic 1985 World 8-4 Princess Peach 5-line ending quest text:
        // - Standard y=208 floor (marioTopY >= 168): Rows 10, 13, 15, 17, 19 (y = 80, 104, 120, 136, 152) matching smbdis.asm!
        // - Elevated y=176 floor (marioTopY < 168): Rows 8, 11, 13, 15, 17 (y = 64, 88, 104, 120, 136) so text never overlaps Mario!
        // - Column uses `(32 - line.count + 1) / 2` so 27-char "WE PRESENT YOU A NEW QUEST." starts at Col 3 (x=24), clear of Col 0..1 archway!
        let baseY = (lines.count >= 5 && marioTopY < 168) ? 64 : 80
        for (idx, line) in lines.enumerated() {
            let col = max(2, (32 - line.count + 1) / 2)
            let lx = col * 8
            let dy: Int
            if lines.count >= 5 {
                switch idx {
                case 0:  dy = baseY
                case 1:  dy = baseY + 24
                case 2:  dy = baseY + 40
                case 3:  dy = baseY + 56
                default: dy = baseY + 72 + (idx - 4) * 16
                }
            } else {
                switch idx {
                case 0:  dy = 80
                case 1:  dy = 112
                default: dy = 128 + (idx - 2) * 16
                }
            }
            Self.drawText(&fb, line, x: lx, y: dy, color: NESPalette.pureWhite)
        }
    }

    // MARK: - 5. Sub-Layer Helpers (Scenery, Tiles, Platforms, Enemies, Mario, Effects, Pause)

    private func prepareTileCache(theme: LevelTheme, frame: Int) {
        let positive = frame >= 0 ? frame : -frame
        let bucket = (positive / 8) % 8
        if cachedTheme != theme || cachedShimmerBucket != bucket {
            cachedTheme = theme
            cachedShimmerBucket = bucket
            for i in 0..<tileCache.count {
                tileCache[i] = nil
            }
        }
    }

    @inline(__always)
    private func cachedTileSprite(kind: TileKind, theme: LevelTheme, frame: Int) -> PixelSprite {
        let idx = Int(kind.rawValue)
        if idx < tileCache.count, let hit = tileCache[idx] {
            return hit
        }
        let sp = EnemyAndTileSprites.tileSprite(kind: kind, theme: theme, frame: frame)
        if idx < tileCache.count {
            tileCache[idx] = sp
        }
        return sp
    }

    private func drawUnderwaterSurfaceWaves(into fb: inout FrameBuffer, frame: Int, camX: Int) {
        // Top 4 tile rows (y = 0..31) above the water line are skyBlue (#5C94FC) per mw_SMB_NES_World_2-2_Screenshot.png
        Self.fillRect(&fb, x: 0, y: 0, w: NESConstants.screenWidth, h: 32, color: NESPalette.skyBlue)

        // Tile Row 4 (y = 32..39): Exact 8x8 CHR wave tile from mw_SMB_NES_World_2-2_Screenshot.png (0, 32)
        // with curling white crest hook & subsurface foam, horizontally tiled with world scroll `(x + camX) & 7`
        let shift = ((camX % 8) + 8) % 8
        var tx = -shift
        while tx < NESConstants.screenWidth {
            Self.blitSprite(&fb, sprite: Self.underwaterWaveTileSprite, x: tx, y: 32)
            tx += 8
        }
    }

    private func drawDecorations(
        into fb: inout FrameBuffer,
        snapshot: GameWorldSnapshot,
        camX: Int,
        themeOverride: LevelTheme?
    ) {
        let theme = themeOverride ?? snapshot.theme
        for dec in snapshot.decorations {
            let sp = EnemyAndTileSprites.decorationSprite(kind: dec.kind, theme: theme)
            let sx = dec.col * 16 - camX
            if sx + sp.width <= 0 || sx >= NESConstants.screenWidth {
                continue
            }
            let sy: Int
            switch dec.kind {
            case .cloudSmall, .cloudMedium, .cloudLarge:
                sy = dec.row * 16
            case .hillSmall, .hillLarge, .bushSmall, .bushMedium, .bushLarge, .fence, .treeSmall, .treeLarge:
                if dec.row >= 10 {
                    let spanCols = max(1, (sp.width + 15) / 16)
                    // Keep goal castle perimeter free of overlapping hills/bushes
                    if let castleCol = snapshot.castleCol {
                        let decEnd = dec.col + spanCols - 1
                        if decEnd >= castleCol && dec.col <= castleCol + 5 {
                            continue
                        }
                    }
                    // Defense-in-depth: prevent ground scenery from floating half-unsupported over bottomless pits
                    var supported = true
                    for c in dec.col..<(dec.col + spanCols) {
                        if tileInSnapshot(snapshot, col: c, row: 13) == .empty {
                            supported = false
                            break
                        }
                    }
                    if !supported { continue }
                    sy = 208 - sp.height
                } else if tileInSnapshot(snapshot, col: dec.col, row: dec.row + 1) != .empty {
                    sy = (dec.row + 1) * 16 - sp.height
                } else {
                    sy = dec.row * 16
                }
            }
            Self.blitSprite(&fb, sprite: sp, x: sx, y: sy)
        }
    }

    @inline(__always)
    private func tileInSnapshot(_ snapshot: GameWorldSnapshot, col: Int, row: Int) -> TileKind {
        guard col >= 0, col < snapshot.widthCols, row >= 0, row < snapshot.heightRows else { return .empty }
        let idx = row * snapshot.widthCols + col
        guard idx >= 0, idx < snapshot.tiles.count else { return .empty }
        return snapshot.tiles[idx]
    }

    private func drawTiles(
        into fb: inout FrameBuffer,
        snapshot: GameWorldSnapshot,
        camX: Int,
        themeOverride: LevelTheme?
    ) {
        let theme = themeOverride ?? snapshot.theme
        guard snapshot.widthCols > 0, snapshot.heightRows > 0, !snapshot.tiles.isEmpty else { return }

        let minCol = max(0, (camX / 16) - 1)
        let maxCol = min(snapshot.widthCols - 1, ((camX + NESConstants.screenWidth) / 16) + 1)
        guard minCol <= maxCol else { return }
        let maxRow = min(snapshot.heightRows, NESConstants.visibleRows)
        let hasBumps = !snapshot.bumpedTiles.isEmpty

        for row in 0..<maxRow {
            let rowBase = row * snapshot.widthCols
            let baseY = row * 16
            for col in minCol...maxCol {
                let idx = rowBase + col
                guard idx < snapshot.tiles.count else { continue }
                let rawKind = snapshot.tiles[idx]
                if rawKind == .empty { continue }

                var dy = 0
                if hasBumps, let bumpVal = snapshot.bumpedTiles[GridPoint(col: col, row: row)] {
                    dy = -Int(abs(bumpVal).rounded())
                }

                // Hidden blocks remain invisible until bumped into usedBlock (unless actively bumping)
                if rawKind == .hiddenCoin || rawKind == .hiddenOneUp {
                    if dy == 0 {
                        continue
                    } else {
                        let sp = cachedTileSprite(kind: .usedBlock, theme: theme, frame: snapshot.frameIndex)
                        Self.blitSprite(&fb, sprite: sp, x: col * 16 - camX, y: baseY + dy)
                        continue
                    }
                }

                let sp = cachedTileSprite(kind: rawKind, theme: theme, frame: snapshot.frameIndex)
                Self.blitSprite(&fb, sprite: sp, x: col * 16 - camX, y: baseY + dy)
            }
        }
    }

    private func drawCastleDoorRightWallMask(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        guard let castleCol = snapshot.castleCol else { return }
        let doorX = Double((castleCol + 2) * 16)
        guard snapshot.mario.x + 12.0 > doorX else { return }

        let minCol = max(0, castleCol + 3)
        let maxCol = min(snapshot.widthCols - 1, castleCol + 4)
        guard minCol <= maxCol else { return }
        let maxRow = min(snapshot.heightRows - 1, 12)
        guard maxRow >= 8 else { return }

        for row in 8...maxRow {
            for col in minCol...maxCol {
                let kind = tileInSnapshot(snapshot, col: col, row: row)
                if kind == .castleBrick || kind == .castleBattlement {
                    let sp = cachedTileSprite(kind: kind, theme: snapshot.theme, frame: snapshot.frameIndex)
                    Self.blitSprite(&fb, sprite: sp, x: col * 16 - camX, y: row * 16)
                }
            }
        }
    }

    private func drawGrowingVine(into fb: inout FrameBuffer, item: ItemEntity, camX: Int, frame: Int) {
        let sp = EnemyAndTileSprites.itemSprite(item: item, frame: frame)
        let sx = Int(floor(item.x)) - camX
        let topY = Int(floor(item.y))
        let originY = (item.spawnOriginY > item.y + 4) ? Int(floor(item.spawnOriginY)) : (topY + sp.height)
        guard sx + sp.width > 0, sx < NESConstants.screenWidth else { return }

        var cy = topY
        let stepH = max(8, sp.height)
        while cy < originY {
            let maxDrawH = min(sp.height, originY - cy)
            Self.blitSpriteClipped(&fb, sprite: sp, x: sx, y: cy, maxHeight: maxDrawH)
            cy += stepH
        }
    }

    private func drawMovingPlatforms(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        guard !snapshot.platforms.isEmpty else { return }

        // First draw balance-lift pulley ropes & top crossbar for linked platform pairs
        var drawnPairs = Set<Int>()
        for plat in snapshot.platforms where plat.kind == .balanceLift {
            let cx1 = Int(floor(plat.x + plat.width * 0.5)) - camX
            let topY = 36
            let py1 = Int(floor(plat.y))

            if cx1 >= 0 && cx1 < NESConstants.screenWidth && py1 > topY {
                for ry in topY..<min(NESConstants.screenHeight, py1) {
                    fb.setPixel(x: cx1, y: ry, color: NESPalette.pureWhite)
                    fb.setPixel(x: cx1 + 1, y: ry, color: ((ry & 3) < 2) ? NESPalette.brickRed : NESPalette.marioSkin)
                }
            }

            if let partnerID = plat.linkedID,
               !drawnPairs.contains(plat.id),
               let partner = snapshot.platforms.first(where: { $0.id == partnerID }) {
                drawnPairs.insert(plat.id)
                drawnPairs.insert(partner.id)
                let cx2 = Int(floor(partner.x + partner.width * 0.5)) - camX
                let leftX = min(cx1, cx2)
                let rightX = max(cx1, cx2)
                let clampedL = max(0, leftX)
                let clampedR = min(NESConstants.screenWidth - 1, rightX)
                if clampedL <= clampedR {
                    for hx in clampedL...clampedR {
                        fb.setPixel(x: hx, y: topY, color: NESPalette.pureWhite)
                        fb.setPixel(x: hx, y: topY + 1, color: NESPalette.brickRed)
                    }
                }
                Self.blitSprite(&fb, sprite: Self.pulleyWheelSprite, x: leftX - 3, y: topY - 2)
                Self.blitSprite(&fb, sprite: Self.pulleyWheelSprite, x: rightX - 3, y: topY - 2)
            }
        }

        // Draw 8px-tall platform girders (mw_SMBPlatform.png) & sky bonus cloud lifts (mw_SMB_Coin_Heaven_Lift.png)
        for plat in snapshot.platforms {
            let sx = Int(floor(plat.x)) - camX
            let sy = Int(floor(plat.y))
            let pw = max(16, Int(plat.width.rounded()))
            if sx + pw <= 0 || sx >= NESConstants.screenWidth { continue }

            let segmentSprite = (plat.kind == .cloudRide) ? Self.cloudLiftSegmentSprite : Self.girderSegmentSprite
            var ox = 0
            while ox < pw {
                let segW = min(8, pw - ox)
                Self.blitSpriteClippedWidth(&fb, sprite: segmentSprite, x: sx + ox, y: sy, maxWidth: segW)
                ox += 8
            }
        }
    }

    private func drawEnemies(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        for enemy in snapshot.enemies where enemy.alive {
            if enemy.kind == .piranhaPlant { continue }

            if enemy.kind == .fireBarClockwise || enemy.kind == .fireBarCounterClockwise {
                let count = enemy.param > 0 ? min(16, enemy.param) : 6
                let rawAX = (enemy.anchorX == 0 && enemy.anchorY == 0) ? enemy.x : enemy.anchorX
                let rawAY = (enemy.anchorX == 0 && enemy.anchorY == 0) ? enemy.y : enemy.anchorY
                let pivotX = (Int(rawAX.rounded()) % 16 == 0) ? (rawAX + 8.0) : rawAX
                let pivotY = (Int(rawAY.rounded()) % 16 == 0) ? (rawAY + 8.0) : rawAY
                let cosA = cos(enemy.angle)
                let sinA = sin(enemy.angle)

                for idx in 0..<count {
                    let radius = Double(idx) * 8.0
                    let fx = Int(floor(pivotX + cosA * radius - 4.0)) - camX
                    let fy = Int(floor(pivotY + sinA * radius - 4.0))
                    if fx + 8 <= 0 || fx >= NESConstants.screenWidth || fy + 8 <= 0 || fy >= NESConstants.screenHeight {
                        continue
                    }
                    let dummy = ProjectileEntity(
                        id: idx,
                        kind: .marioFireball,
                        x: 0,
                        y: 0,
                        vx: 0,
                        vy: 0,
                        animFrame: (snapshot.frameIndex / 3 + idx) & 3
                    )
                    let fbSprite = EnemyAndTileSprites.projectileSprite(projectile: dummy, frame: snapshot.frameIndex + idx * 3)
                    Self.blitSprite(&fb, sprite: fbSprite, x: fx, y: fy)
                }
                continue
            }

            let sx = Int(floor(enemy.x)) - camX
            let sy = Int(floor(enemy.y))
            let sp = EnemyAndTileSprites.enemySprite(enemy: enemy, theme: snapshot.theme, frame: snapshot.frameIndex)
            if sx + sp.width <= 0 || sx >= NESConstants.screenWidth || sy + sp.height <= 0 || sy >= NESConstants.screenHeight {
                continue
            }
            Self.blitSprite(&fb, sprite: sp, x: sx, y: sy)
        }
    }

    private func drawForegroundLavaMask(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        guard snapshot.theme == .castle, snapshot.widthCols > 0, snapshot.heightRows >= 14 else { return }
        let minCol = max(0, (camX / 16) - 1)
        let maxCol = min(snapshot.widthCols - 1, ((camX + NESConstants.screenWidth) / 16) + 1)
        guard minCol <= maxCol else { return }
        let maxRow = min(snapshot.heightRows, NESConstants.visibleRows)
        for row in 12..<maxRow {
            let rowBase = row * snapshot.widthCols
            let baseY = row * 16
            for col in minCol...maxCol {
                let idx = rowBase + col
                guard idx < snapshot.tiles.count else { continue }
                let kind = snapshot.tiles[idx]
                if kind == .lavaTop || kind == .lavaBody {
                    let sp = cachedTileSprite(kind: kind, theme: snapshot.theme, frame: snapshot.frameIndex)
                    Self.blitSprite(&fb, sprite: sp, x: col * 16 - camX, y: baseY)
                }
            }
        }
    }

    private func drawMario(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        let mario = snapshot.mario
        let isStarmanActive = snapshot.trainerConfig.starmanInvincible || mario.starTimer > 0

        // Post-hit invulnerability 30Hz blink skip (does not apply to Starman or transformFreeze)
        if mario.invincibleTimer > 0
            && !isStarmanActive
            && snapshot.sceneMode == .playing
            && ((snapshot.frameIndex / 2) & 1) == 1 {
            return
        }

        let starPhase: Int? = isStarmanActive ? ((abs(snapshot.frameIndex) / 2) & 3) : nil
        let sx = Int(floor(mario.x)) - camX
        let feetY = Int(floor(mario.y + mario.hitboxHeight))

        // Authentic 1985 power-up / power-down animation during `.transformFreeze`:
        // - Fire Flower pickup (target form == .fire): full 16x32 height cycling 4 hardware palettes!
        // - Super Mushroom grow / damage shrink: 16x16 <-> exact 16x24 CHR-ROM Medium Mario <-> 16x32!
        if snapshot.sceneMode == .transformFreeze || mario.pose == .transforming {
            let sprite: PixelSprite
            if mario.form == .fire {
                let flashPhase = (abs(snapshot.frameIndex) / 2) & 3
                sprite = MarioSpriteAtlas.sprite(form: .fire, pose: .idle, starPhase: flashPhase)
            } else {
                let cycle: [Int] = (mario.form == .small)
                    ? [2, 1, 2, 1, 0, 1, 0]
                    : [0, 1, 0, 1, 2, 1, 2]
                let stage = cycle[(abs(snapshot.frameIndex) / 4) % cycle.count]
                switch stage {
                case 0:
                    sprite = MarioSpriteAtlas.sprite(form: .small, pose: .idle, starPhase: starPhase)
                case 1:
                    sprite = Self.mediumGrowingMarioSprite(starPhase: starPhase)
                default:
                    sprite = MarioSpriteAtlas.sprite(form: .superMario, pose: .idle, starPhase: starPhase)
                }
            }
            let oriented = (mario.facing == .left) ? sprite.flippedHorizontally() : sprite
            Self.blitSprite(&fb, sprite: oriented, x: sx, y: feetY - oriented.height)
            if isStarmanActive {
                drawStarmanSparkles(into: &fb, marioX: sx, feetY: feetY, spriteHeight: oriented.height, frame: snapshot.frameIndex)
            }
            return
        }

        let baseSprite = MarioSpriteAtlas.sprite(form: mario.form, pose: mario.pose, starPhase: starPhase)
        let oriented = (mario.facing == .left && mario.pose != .dead)
            ? baseSprite.flippedHorizontally()
            : baseSprite
        Self.blitSprite(&fb, sprite: oriented, x: sx, y: feetY - oriented.height)

        if isStarmanActive && mario.pose != .dead {
            drawStarmanSparkles(into: &fb, marioX: sx, feetY: feetY, spriteHeight: oriented.height, frame: snapshot.frameIndex)
        }
    }

    private func drawEffects(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, camX: Int) {
        for fx in snapshot.effects {
            let sx = Int(floor(fx.x)) - camX
            let sy = Int(floor(fx.y))
            if sx < -32 || sx >= NESConstants.screenWidth + 32 || sy < -32 || sy >= NESConstants.screenHeight + 32 {
                continue
            }

            switch fx.kind {
            case .brickDebris:
                let phase = ((fx.timer + snapshot.frameIndex) / 3) & 3
                let chunk = Self.debrisSprite(for: snapshot.theme, phase: phase)
                Self.blitSprite(&fb, sprite: chunk, x: sx, y: sy)

            case .scorePopup:
                let label = "\(max(0, fx.value))"
                Self.drawPopupMicroText(&fb, label, x: sx, y: sy, color: NESPalette.pureWhite)

            case .oneUpPopup:
                Self.drawPopupMicroText(&fb, "1UP", x: sx, y: sy, color: NESPalette.pureWhite)

            case .coinSparkle:
                let phase = ((fx.timer + snapshot.frameIndex) / 2) & 3
                Self.blitSprite(&fb, sprite: Self.coinSpinFrames[phase], x: sx, y: sy)

            case .firework:
                let progress = Double(max(0, fx.timer)) / Double(max(1, fx.maxTimer))
                let stage = min(2, max(0, Int(progress * 3.0)))
                let fwSprite = SMBTitleAndEndingArt.fireworkSprite(stage: stage)
                Self.blitSprite(&fb, sprite: fwSprite, x: sx - 8, y: sy - 8)

            case .fireballPop:
                let progress = Double(max(0, fx.timer)) / Double(max(1, fx.maxTimer))
                let stage = min(2, max(0, Int(progress * 3.0)))
                Self.blitSprite(&fb, sprite: Self.fireballPopStages[stage], x: sx - 8, y: sy - 8)

            case .bumpedTile:
                let kind = fx.tileKind ?? .usedBlock
                let sp = cachedTileSprite(kind: kind, theme: snapshot.theme, frame: snapshot.frameIndex)
                Self.blitSprite(&fb, sprite: sp, x: sx, y: sy)
            }
        }
    }

    // MARK: - 6. Two-Tier Pause Experience (`sceneMode == .paused`)
    // - `pauseMenuItems.isEmpty` -> 100% pure 1985 Famicom/NES unobstructed freeze-frame!
    // - `!pauseMenuItems.isEmpty` -> Compact, pure-2C02, 8x8-tile-aligned NES Nametable Options Window (zero screen-dimming mud!)

    private func drawPauseOverlay(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot) {
        let items = snapshot.pauseMenuItems
        guard !items.isEmpty else {
            // Pure 1985 NES Start-button pause: crisp unobstructed gameplay freeze!
            return
        }

        let maxVisibleRows = 7
        let total = items.count
        let selected = min(max(0, snapshot.pauseSelectedIndex), total - 1)
        let visibleCount = min(maxVisibleRows, total)

        let windowStart: Int
        if total <= maxVisibleRows {
            windowStart = 0
        } else {
            windowStart = min(max(0, selected - maxVisibleRows / 2), total - maxVisibleRows)
        }

        let rowPitch = 12
        let boxW = 208 // 26 tiles (x = 24..231), strictly aligned with HUD margins!
        let boxH = ((28 + visibleCount * rowPitch + 7) / 8) * 8
        let boxX = 24
        let boxY = max(48, ((NESConstants.screenHeight + 24 - boxH) / 16) * 8)

        // Crisp 2px hard black drop shadow + opaque black Nametable interior + classic 1985 plaque border (zero alpha mud)
        Self.fillRect(&fb, x: boxX + 2, y: boxY + 2, w: boxW, h: boxH, color: NESPalette.nightBlack)
        Self.fillRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.nightBlack)
        Self.strokeRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.brickHighlight)
        Self.strokeRect(&fb, x: boxX + 1, y: boxY + 1, w: boxW - 2, h: boxH - 2, color: NESPalette.brickRed)

        // Four 2x2 corner rivets matching the 1985 signboard
        for (rx, ry) in [
            (boxX + 3, boxY + 3),
            (boxX + boxW - 5, boxY + 3),
            (boxX + 3, boxY + boxH - 5),
            (boxX + boxW - 5, boxY + boxH - 5)
        ] {
            Self.fillRect(&fb, x: rx, y: ry, w: 2, h: 2, color: NESPalette.brickHighlight)
        }

        // Header "PAUSE" centered at top of window
        Self.drawText(&fb, "PAUSE", x: 108, y: boxY + 6, color: NESPalette.brickHighlight)
        Self.fillRect(&fb, x: boxX + 8, y: boxY + 16, w: boxW - 16, h: 1, color: NESPalette.brickRed)

        let cursor = NESBitmapFont.cursorMushroom()
        let startY = boxY + 20

        for rowOffset in 0..<visibleCount {
            let idx = windowStart + rowOffset
            let item = items[idx]
            let iy = startY + rowOffset * rowPitch
            let isSel = (idx == selected)
            if isSel {
                Self.blitSprite(&fb, sprite: cursor, x: boxX + 8, y: iy)
            }
            let labelColor = isSel ? NESPalette.marioSkin : NESPalette.pureWhite
            let labelX = boxX + 20

            if item.valueText.isEmpty {
                let maxChars = (boxW - 28) / 8
                let clipped = item.label.count > maxChars ? String(item.label.prefix(maxChars)) : item.label
                Self.drawText(&fb, clipped, x: labelX, y: iy, color: labelColor)
            } else {
                let valStr = item.valueText
                let valX = boxX + boxW - 8 - valStr.count * 8
                let maxLabelChars = max(4, (valX - labelX - 8) / 8)
                let clippedLabel = item.label.count > maxLabelChars ? String(item.label.prefix(maxLabelChars)) : item.label
                Self.drawText(&fb, clippedLabel, x: labelX, y: iy, color: labelColor)
                let valColor = isSel ? NESPalette.brickHighlight : NESPalette.marioSkin
                Self.drawText(&fb, valStr, x: valX, y: iy, color: valColor)
            }
        }
    }

    // MARK: - 7. Starman 2C02 Sparkle Particles, Compact Trainer HUD Badges, Trainer Panel & 32-Stage Select

    private func drawStarmanSparkles(
        into fb: inout FrameBuffer,
        marioX: Int,
        feetY: Int,
        spriteHeight: Int,
        frame: Int
    ) {
        let positive = abs(frame)
        let cx = Double(marioX) + 8.0
        let cy = Double(feetY) - Double(spriteHeight) * 0.5
        let rx = 11.5
        let ry = Double(spriteHeight) * 0.54 + 3.0
        let palettes = MarioSpriteAtlas.starmanPaletteTable

        for i in 0..<4 {
            let phaseAngle = Double(positive) * 0.16 + Double(i) * (.pi * 0.5)
            let radialPulse = 1.0 + 0.12 * sin(Double(positive) * 0.28 + Double(i) * 1.3)
            let px = Int((cx + cos(phaseAngle) * rx * radialPulse).rounded())
            let py = Int((cy + sin(phaseAngle) * ry * radialPulse).rounded())

            // Skip off-screen sparkles
            if px < -3 || px >= NESConstants.screenWidth + 3 || py < -3 || py >= NESConstants.screenHeight + 3 {
                continue
            }

            let palIdx = ((positive / 2) + i) % max(1, palettes.count)
            let coreColor = palettes.isEmpty ? NESPalette.pureWhite : palettes[palIdx].highlight
            let armColor = palettes.isEmpty ? NESPalette.marioSkin : palettes[palIdx].primary
            let isLarge = (((positive / 3) + i) & 1) == 0

            if isLarge {
                // 5x5 retro 2C02 four-point pixel star
                fb.setPixel(x: px, y: py, color: coreColor)
                fb.setPixel(x: px - 1, y: py, color: armColor)
                fb.setPixel(x: px + 1, y: py, color: armColor)
                fb.setPixel(x: px, y: py - 1, color: armColor)
                fb.setPixel(x: px, y: py + 1, color: armColor)
                fb.setPixel(x: px - 2, y: py, color: coreColor)
                fb.setPixel(x: px + 2, y: py, color: coreColor)
                fb.setPixel(x: px, y: py - 2, color: coreColor)
                fb.setPixel(x: px, y: py + 2, color: coreColor)
            } else {
                // 3x3 compact twinkling cross
                fb.setPixel(x: px, y: py, color: coreColor)
                fb.setPixel(x: px - 1, y: py, color: armColor)
                fb.setPixel(x: px + 1, y: py, color: armColor)
                fb.setPixel(x: px, y: py - 1, color: armColor)
                fb.setPixel(x: px, y: py + 1, color: armColor)
            }
        }
    }

    private func drawTrainerStatusOverlay(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot) {
        let cfg = snapshot.trainerConfig

        // 1. Compact bottom-left retro pixel badges (ONLY active cheats are shown)
        if cfg.hasAnyActive {
            let positive = abs(snapshot.frameIndex)
            let palettes = MarioSpriteAtlas.starmanPaletteTable
            let starBorder = palettes.isEmpty
                ? NESPalette.marioSkin
                : palettes[(positive / 3) % palettes.count].primary

            var badges: [(label: String, border: UInt32, text: UInt32)] = []
            if cfg.infiniteLives {
                badges.append(("INF", NESPalette.pipeLightGreen, NESPalette.pipeLightGreen))
            }
            if cfg.keepBestPowerUp {
                badges.append(("FIRE", NESPalette.marioRed, NESPalette.fireCream))
            }
            if cfg.starmanInvincible {
                badges.append(("STAR", starBorder, NESPalette.pureWhite))
            }
            if cfg.continuousJump {
                badges.append(("JUMP", NESPalette.cloudCyan, NESPalette.pureWhite))
            }
            if cfg.freezeTimer {
                badges.append(("TIME", NESPalette.marioSkin, NESPalette.pureWhite))
            }
            if cfg.highJump {
                badges.append(("HIJ", NESPalette.questionGold(frame: snapshot.frameIndex), NESPalette.pureWhite))
            }
            if cfg.superSpeed {
                badges.append(("SPD", NESPalette.brickHighlight, NESPalette.pureWhite))
            }

            var bx = 6
            let by = 227
            let bh = 10
            for badge in badges {
                let bw = badge.label.count * 5 + 5
                if bx + bw > NESConstants.screenWidth - 4 { break }
                Self.fillRect(&fb, x: bx + 1, y: by + 1, w: bw, h: bh, color: NESPalette.nightBlack)
                Self.fillRect(&fb, x: bx, y: by, w: bw, h: bh, color: NESPalette.nightBlack)
                Self.strokeRect(&fb, x: bx, y: by, w: bw, h: bh, color: badge.border)
                Self.drawMicroText(&fb, badge.label, x: bx + 3, y: by + 3, color: badge.text)
                bx += bw + 3
            }
        }

        // 2. Lightweight centered retro toast banner right below the top HUD (y = 35)
        let toast = snapshot.trainerToastText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !toast.isEmpty {
            let upper = toast.uppercased()
            if upper.count <= 26 {
                let textW = upper.count * 8
                let boxW = min(240, textW + 12)
                let boxH = 14
                let boxX = (NESConstants.screenWidth - boxW) / 2
                let boxY = 35
                Self.fillRect(&fb, x: boxX + 1, y: boxY + 1, w: boxW, h: boxH, color: NESPalette.nightBlack)
                Self.fillRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.nightBlack)
                Self.strokeRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.brickHighlight)
                Self.drawText(&fb, upper, x: boxX + (boxW - textW) / 2, y: boxY + 3, color: NESPalette.marioSkin)
            } else {
                let clipped = String(upper.prefix(44))
                let textW = clipped.count * 5
                let boxW = min(240, textW + 10)
                let boxH = 11
                let boxX = (NESConstants.screenWidth - boxW) / 2
                let boxY = 36
                Self.fillRect(&fb, x: boxX + 1, y: boxY + 1, w: boxW, h: boxH, color: NESPalette.nightBlack)
                Self.fillRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.nightBlack)
                Self.strokeRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.brickHighlight)
                Self.drawMicroText(&fb, clipped, x: boxX + (boxW - textW) / 2, y: boxY + 3, color: NESPalette.marioSkin)
            }
        }
    }

    private func drawTrainerPanelOverlay(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot) {
        let cfg = snapshot.trainerConfig
        let boxX = 10
        let boxY = 34
        let boxW = 236
        let boxH = 184

        Self.drawPlaqueWindow(&fb, x: boxX, y: boxY, w: boxW, h: boxH)

        // Header: "LIVE TRAINER" + active count "X/7"
        Self.drawText(&fb, "LIVE TRAINER", x: 70, y: boxY + 6, color: NESPalette.marioSkin)
        let countStr = "\(cfg.activeCount)/7"
        let countColor = cfg.hasAnyActive ? NESPalette.pipeLightGreen : NESPalette.castleSilver
        Self.drawMicroText(&fb, countStr, x: boxX + boxW - 24, y: boxY + 8, color: countColor)
        Self.fillRect(&fb, x: boxX + 8, y: boxY + 17, w: boxW - 16, h: 1, color: NESPalette.brickRed)

        struct TrainerRowSpec {
            let hotkey: String
            let title: String
            let isOn: Bool
            let actionTag: String?
            let accent: UInt32
        }

        let positive = abs(snapshot.frameIndex)
        let palettes = MarioSpriteAtlas.starmanPaletteTable
        let starAccent = palettes.isEmpty
            ? NESPalette.marioSkin
            : palettes[(positive / 3) % palettes.count].primary

        let rows: [TrainerRowSpec] = [
            TrainerRowSpec(hotkey: "F1", title: "INF LIVES", isOn: cfg.infiniteLives, actionTag: nil, accent: NESPalette.pipeLightGreen),
            TrainerRowSpec(hotkey: "F2", title: "FIRE LOCK", isOn: cfg.keepBestPowerUp, actionTag: nil, accent: NESPalette.marioRed),
            TrainerRowSpec(hotkey: "F3", title: "STARMAN", isOn: cfg.starmanInvincible, actionTag: nil, accent: starAccent),
            TrainerRowSpec(hotkey: "F4", title: "AIR JUMP", isOn: cfg.continuousJump, actionTag: nil, accent: NESPalette.cloudCyan),
            TrainerRowSpec(hotkey: "F5", title: "FREEZE TIME", isOn: cfg.freezeTimer, actionTag: nil, accent: NESPalette.marioSkin),
            TrainerRowSpec(hotkey: "O6", title: "HIGH JUMP", isOn: cfg.highJump, actionTag: nil, accent: NESPalette.questionGold(frame: snapshot.frameIndex)),
            TrainerRowSpec(hotkey: "O7", title: "SUPER SPEED", isOn: cfg.superSpeed, actionTag: nil, accent: NESPalette.brickHighlight),
            TrainerRowSpec(hotkey: "O8", title: "MAX COINS 99", isOn: false, actionTag: "GIVE", accent: NESPalette.questionGold(frame: 0)),
            TrainerRowSpec(hotkey: "O9", title: "SPAWN STAR", isOn: false, actionTag: "DROP", accent: starAccent),
            TrainerRowSpec(hotkey: "O0", title: "SPAWN FLOWER", isOn: false, actionTag: "DROP", accent: NESPalette.marioRed),
            TrainerRowSpec(hotkey: "C0", title: "DISABLE ALL", isOn: false, actionTag: "RESET", accent: NESPalette.brickHighlight)
        ]

        let selected = min(max(0, snapshot.trainerSelectedIndex), rows.count - 1)
        let maxVisible = 7
        let windowStart = min(max(0, selected - maxVisible / 2), max(0, rows.count - maxVisible))
        let visibleCount = min(maxVisible, rows.count)

        let cursor = NESBitmapFont.cursorMushroom()
        let startY = boxY + 22
        let rowPitch = 18

        for offset in 0..<visibleCount {
            let idx = windowStart + offset
            let row = rows[idx]
            let ry = startY + offset * rowPitch
            let isSel = (idx == selected)

            if isSel {
                Self.fillRect(&fb, x: boxX + 4, y: ry - 3, w: boxW - 8, h: 14, color: NESPalette.undergroundNavy)
                Self.fillRect(&fb, x: boxX + 4, y: ry - 3, w: 2, h: 14, color: NESPalette.marioSkin)
                Self.blitSprite(&fb, sprite: cursor, x: boxX + 8, y: ry)
            }

            let keyX = boxX + 19
            let keyY = ry
            Self.fillRect(&fb, x: keyX, y: keyY, w: 15, h: 9, color: NESPalette.nightBlack)
            Self.strokeRect(&fb, x: keyX, y: keyY, w: 15, h: 9, color: isSel ? NESPalette.marioSkin : NESPalette.castleGrey)
            Self.drawMicroText(&fb, row.hotkey, x: keyX + 3, y: keyY + 2, color: isSel ? NESPalette.marioSkin : NESPalette.castleSilver)

            let labelColor: UInt32
            if row.actionTag != nil {
                labelColor = isSel ? NESPalette.pureWhite : NESPalette.brickHighlight
            } else {
                labelColor = isSel ? NESPalette.pureWhite : (row.isOn ? NESPalette.fireCream : NESPalette.castleSilver)
            }
            Self.drawText(&fb, row.title, x: boxX + 38, y: ry, color: labelColor)

            if let tag = row.actionTag {
                let tagW = max(32, tag.count * 5 + 10)
                let tagX = boxX + boxW - tagW - 8
                Self.fillRect(&fb, x: tagX, y: ry - 1, w: tagW, h: 10, color: NESPalette.nightBlack)
                Self.strokeRect(&fb, x: tagX, y: ry - 1, w: tagW, h: 10, color: isSel ? NESPalette.pureWhite : row.accent)
                Self.drawMicroText(&fb, tag, x: tagX + (tagW - tag.count * 5) / 2, y: ry + 2, color: isSel ? NESPalette.pureWhite : row.accent)
            } else {
                let ledX = boxX + boxW - 44
                let ledY = ry + 1
                let ledOuter = row.isOn ? row.accent : NESPalette.castleGrey
                let ledInner = row.isOn ? NESPalette.pureWhite : NESPalette.nightBlack
                Self.fillRect(&fb, x: ledX, y: ledY, w: 5, h: 5, color: ledOuter)
                Self.fillRect(&fb, x: ledX + 1, y: ledY + 1, w: 3, h: 3, color: ledInner)

                let stateStr = row.isOn ? "ON" : "OFF"
                let stateColor = row.isOn ? NESPalette.pipeLightGreen : NESPalette.castleGrey
                Self.drawText(&fb, stateStr, x: ledX + 9, y: ry, color: stateColor)
            }
        }

        Self.fillRect(&fb, x: boxX + 8, y: boxY + 154, w: boxW - 16, h: 1, color: NESPalette.brickRed)
        let hint1 = "UP/DN:SELECT  ENTER:RUN/TOGGLE"
        let hint2 = "CMD+K:FLOAT PANEL  CMD+0:OFF  ESC:BACK"
        Self.drawMicroText(&fb, hint1, x: boxX + (boxW - hint1.count * 5) / 2, y: boxY + 160, color: NESPalette.castleSilver)
        Self.drawMicroText(&fb, hint2, x: boxX + (boxW - hint2.count * 5) / 2, y: boxY + 169, color: NESPalette.castleSilver)
    }

    private func drawStageSelectOverlay(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot) {
        let boxX = 8
        let boxY = 34
        let boxW = 240
        let boxH = 182

        Self.drawPlaqueWindow(&fb, x: boxX, y: boxY, w: boxW, h: boxH)

        let selectedLevel = snapshot.stageSelectSelectedLevel

        // Build O(1) lookup table from snapshot.stageSelectEntries
        var entryByID: [LevelID: StageCatalogEntry] = [:]
        entryByID.reserveCapacity(snapshot.stageSelectEntries.count)
        for entry in snapshot.stageSelectEntries {
            entryByID[entry.levelID] = entry
        }

        // Header: "STAGE SELECT 32" + selected code
        Self.drawText(&fb, "STAGE SELECT 32", x: 52, y: boxY + 6, color: NESPalette.marioSkin)
        Self.drawText(&fb, selectedLevel.code, x: boxX + boxW - 32, y: boxY + 6, color: NESPalette.pureWhite)
        Self.fillRect(&fb, x: boxX + 8, y: boxY + 17, w: boxW - 16, h: 1, color: NESPalette.brickRed)

        // 8 Worlds (rows) x 4 Stages (cols) grid
        let gridStartX = boxX + 24
        let gridStartY = boxY + 20
        let cellW = 48
        let cellH = 12
        let gapX = 4
        let rowPitch = 14
        let pulseWhite = ((abs(snapshot.frameIndex) / 10) & 1) == 0

        for world in 1...8 {
            let rowY = gridStartY + (world - 1) * rowPitch
            let isSelectedWorld = (world == selectedLevel.world)
            Self.drawMicroText(
                &fb,
                "W\(world)",
                x: boxX + 8,
                y: rowY + 3,
                color: isSelectedWorld ? NESPalette.marioSkin : NESPalette.castleSilver
            )

            for stage in 1...4 {
                let cellID = LevelID(world: world, stage: stage)
                let cellX = gridStartX + (stage - 1) * (cellW + gapX)
                let isSel = (cellID == selectedLevel)
                let isCur = (cellID == snapshot.levelID)

                let themeCategory: String
                if let entry = entryByID[cellID] {
                    themeCategory = entry.themeCategory
                } else {
                    themeCategory = Self.fallbackStageTheme(for: cellID).category
                }
                let swatch = Self.stageThemeSwatchColor(category: themeCategory)

                let bgColor = isSel ? NESPalette.undergroundNavy : NESPalette.nightBlack
                let borderColor: UInt32
                if isSel {
                    borderColor = pulseWhite ? NESPalette.marioSkin : NESPalette.pureWhite
                } else if isCur {
                    borderColor = NESPalette.pipeLightGreen
                } else {
                    borderColor = NESPalette.castleGrey
                }

                Self.fillRect(&fb, x: cellX, y: rowY, w: cellW, h: cellH, color: bgColor)
                Self.strokeRect(&fb, x: cellX, y: rowY, w: cellW, h: cellH, color: borderColor)

                // Left 4px theme color bar
                Self.fillRect(&fb, x: cellX + 1, y: rowY + 1, w: 4, h: cellH - 2, color: swatch)

                // Stage code "X-Y"
                let textColor: UInt32 = isSel
                    ? NESPalette.pureWhite
                    : (isCur ? NESPalette.fireCream : NESPalette.castleSilver)
                Self.drawText(&fb, cellID.code, x: cellX + 12, y: rowY + 2, color: textColor)

                // Active-level indicator dot
                if isCur {
                    Self.fillRect(&fb, x: cellX + cellW - 5, y: rowY + 2, w: 3, h: 3, color: NESPalette.pipeLightGreen)
                }
            }
        }

        // Bottom info strip: selected stage title + theme pill + control hints
        Self.fillRect(&fb, x: boxX + 8, y: boxY + 135, w: boxW - 16, h: 1, color: NESPalette.brickRed)

        let selEntry = entryByID[selectedLevel]
        let fallbackInfo = Self.fallbackStageTheme(for: selectedLevel)
        let selCategory = selEntry?.themeCategory ?? fallbackInfo.category
        let selThemeLabel = (selEntry?.themeLabelEN ?? fallbackInfo.labelEN).uppercased()
        let rawTitle = (selEntry?.title ?? "WORLD \(selectedLevel.code)").uppercased()
        let fullTitle = rawTitle.hasPrefix(selectedLevel.code) ? rawTitle : "\(selectedLevel.code) \(rawTitle)"

        if fullTitle.count <= 26 {
            Self.drawText(&fb, fullTitle, x: boxX + 10, y: boxY + 140, color: NESPalette.pureWhite)
        } else {
            let clipped = String(fullTitle.prefix(42))
            Self.drawMicroText(&fb, clipped, x: boxX + 10, y: boxY + 142, color: NESPalette.pureWhite)
        }

        // Theme color swatch badge
        let badgeColor = Self.stageThemeSwatchColor(category: selCategory)
        let pillW = selThemeLabel.count * 5 + 8
        let pillX = boxX + 10
        let pillY = boxY + 152
        Self.fillRect(&fb, x: pillX, y: pillY, w: pillW, h: 10, color: badgeColor)
        Self.strokeRect(&fb, x: pillX, y: pillY, w: pillW, h: 10, color: NESPalette.pureWhite)
        Self.drawMicroText(&fb, selThemeLabel, x: pillX + 4, y: pillY + 3, color: NESPalette.pureWhite)

        // World/Stage indicator beside theme pill
        let wsLabel = "WORLD \(selectedLevel.world) STAGE \(selectedLevel.stage)"
        Self.drawMicroText(&fb, wsLabel, x: pillX + pillW + 8, y: pillY + 3, color: NESPalette.marioSkin)

        // Controls footer
        let hint = "ARROWS:MOVE  ENTER:WARP  ESC:CLOSE"
        Self.drawMicroText(&fb, hint, x: boxX + (boxW - hint.count * 5) / 2, y: boxY + 168, color: NESPalette.castleSilver)
    }

    private static func drawPlaqueWindow(_ fb: inout FrameBuffer, x: Int, y: Int, w: Int, h: Int) {
        Self.fillRect(&fb, x: x + 2, y: y + 2, w: w, h: h, color: NESPalette.nightBlack)
        Self.fillRect(&fb, x: x, y: y, w: w, h: h, color: NESPalette.nightBlack)
        Self.strokeRect(&fb, x: x, y: y, w: w, h: h, color: NESPalette.brickHighlight)
        Self.strokeRect(&fb, x: x + 1, y: y + 1, w: w - 2, h: h - 2, color: NESPalette.brickRed)
        for (rx, ry) in [
            (x + 3, y + 3),
            (x + w - 5, y + 3),
            (x + 3, y + h - 5),
            (x + w - 5, y + h - 5)
        ] {
            Self.fillRect(&fb, x: rx, y: ry, w: 2, h: 2, color: NESPalette.brickHighlight)
        }
    }

    private static func stageThemeSwatchColor(category: String) -> UInt32 {
        switch category.lowercased() {
        case "underground":
            return NESPalette.undergroundTeal
        case "underwater":
            return NESPalette.underwaterBlue
        case "castle":
            return NESPalette.marioRed
        default:
            return NESPalette.pipeGreen
        }
    }

    private static func fallbackStageTheme(for id: LevelID) -> (category: String, labelEN: String) {
        if id.stage == 4 {
            return ("castle", "CASTLE")
        }
        if (id.world == 2 && id.stage == 2) || (id.world == 7 && id.stage == 2) {
            return ("underwater", "UNDERWATER")
        }
        if (id.world == 1 && id.stage == 2) || (id.world == 4 && id.stage == 2) {
            return ("underground", "UNDERGROUND")
        }
        return ("overworld", "OVERWORLD")
    }

    /// Crisp 4x5 uppercase pixel micro-font (5px horizontal pitch) for compact badges, hotkey tags & overlay footers.
    private static func drawMicroText(_ fb: inout FrameBuffer, _ text: String, x: Int, y: Int, color: UInt32) {
        var cx = x
        for ch in text {
            if cx >= fb.width { break }
            let rows = uiMicroGlyph(for: ch)
            for gy in 0..<rows.count {
                let py = y + gy
                if py < 0 || py >= fb.height { continue }
                let bits = rows[gy]
                if bits == 0 { continue }
                for gx in 0..<4 {
                    if (bits & (0x08 >> gx)) != 0 {
                        let px = cx + gx
                        if px >= 0 && px < fb.width {
                            fb.pixels[py * fb.width + px] = color
                        }
                    }
                }
            }
            cx += 5
        }
    }

    private static func uiMicroGlyph(for ch: Character) -> [UInt8] {
        switch ch.uppercased().first ?? ch {
        case "A": return [0x6, 0x9, 0xF, 0x9, 0x9]
        case "B": return [0xE, 0x9, 0xE, 0x9, 0xE]
        case "C": return [0x7, 0x8, 0x8, 0x8, 0x7]
        case "D": return [0xE, 0x9, 0x9, 0x9, 0xE]
        case "E": return [0xF, 0x8, 0xE, 0x8, 0xF]
        case "F": return [0xF, 0x8, 0xE, 0x8, 0x8]
        case "G": return [0x7, 0x8, 0xB, 0x9, 0x7]
        case "H": return [0x9, 0x9, 0xF, 0x9, 0x9]
        case "I": return [0xE, 0x4, 0x4, 0x4, 0xE]
        case "J": return [0x1, 0x1, 0x1, 0x9, 0x6]
        case "K": return [0x9, 0xA, 0xC, 0xA, 0x9]
        case "L": return [0x8, 0x8, 0x8, 0x8, 0xF]
        case "M": return [0x9, 0xF, 0xF, 0x9, 0x9]
        case "N": return [0x9, 0xD, 0xF, 0xB, 0x9]
        case "O": return [0x6, 0x9, 0x9, 0x9, 0x6]
        case "P": return [0xE, 0x9, 0xE, 0x8, 0x8]
        case "Q": return [0x6, 0x9, 0x9, 0xA, 0x5]
        case "R": return [0xE, 0x9, 0xE, 0xA, 0x9]
        case "S": return [0x7, 0x8, 0x6, 0x1, 0xE]
        case "T": return [0xE, 0x4, 0x4, 0x4, 0x4]
        case "U": return [0x9, 0x9, 0x9, 0x9, 0x6]
        case "V": return [0x9, 0x9, 0x9, 0x6, 0x6]
        case "W": return [0x9, 0x9, 0xF, 0xF, 0x9]
        case "X": return [0x9, 0x9, 0x6, 0x9, 0x9]
        case "Y": return [0x9, 0x9, 0x6, 0x4, 0x4]
        case "Z": return [0xF, 0x2, 0x4, 0x8, 0xF]
        case "0": return [0x6, 0x9, 0x9, 0x9, 0x6]
        case "1": return [0x4, 0xC, 0x4, 0x4, 0xE]
        case "2": return [0xE, 0x1, 0x6, 0x8, 0xF]
        case "3": return [0xE, 0x1, 0x6, 0x1, 0xE]
        case "4": return [0x9, 0x9, 0xF, 0x1, 0x1]
        case "5": return [0xF, 0x8, 0xE, 0x1, 0xE]
        case "6": return [0x7, 0x8, 0xE, 0x9, 0x6]
        case "7": return [0xF, 0x1, 0x2, 0x4, 0x4]
        case "8": return [0x6, 0x9, 0x6, 0x9, 0x6]
        case "9": return [0x6, 0x9, 0x7, 0x1, 0xE]
        case "-": return [0x0, 0x0, 0xE, 0x0, 0x0]
        case "+": return [0x0, 0x4, 0xE, 0x4, 0x0]
        case ":": return [0x0, 0x4, 0x0, 0x4, 0x0]
        case "/": return [0x1, 0x2, 0x4, 0x8, 0x0]
        case "!": return [0x4, 0x4, 0x4, 0x0, 0x4]
        case ".": return [0x0, 0x0, 0x0, 0x0, 0x4]
        case "(": return [0x2, 0x4, 0x4, 0x4, 0x2]
        case ")": return [0x4, 0x2, 0x2, 0x2, 0x4]
        case "[": return [0x6, 0x4, 0x4, 0x4, 0x6]
        case "]": return [0x6, 0x2, 0x2, 0x2, 0x6]
        default:  return [0x0, 0x0, 0x0, 0x0, 0x0]
        }
    }

    // MARK: - Low-Level Blitting & Text Primitives (Zero-Allocation Fast Paths)

    @inline(__always)
    private static func zeroPadded(_ value: Int, digits: Int) -> String {
        let s = String(max(0, value))
        if s.count >= digits { return String(s.suffix(digits)) }
        return String(repeating: "0", count: digits - s.count) + s
    }

    private static func fillRect(_ fb: inout FrameBuffer, x: Int, y: Int, w: Int, h: Int, color: UInt32) {
        let x0 = max(0, x)
        let y0 = max(0, y)
        let x1 = min(fb.width, x + w)
        let y1 = min(fb.height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        let span = x1 - x0
        fb.pixels.withUnsafeMutableBufferPointer { dstPtr in
            guard let dstBase = dstPtr.baseAddress else { return }
            for py in y0..<y1 {
                let row = dstBase + py * fb.width + x0
                row.update(repeating: color, count: span)
            }
        }
    }

    private static func strokeRect(_ fb: inout FrameBuffer, x: Int, y: Int, w: Int, h: Int, color: UInt32) {
        guard w >= 2, h >= 2 else { return }
        fillRect(&fb, x: x, y: y, w: w, h: 1, color: color)
        fillRect(&fb, x: x, y: y + h - 1, w: w, h: 1, color: color)
        fillRect(&fb, x: x, y: y, w: 1, h: h, color: color)
        fillRect(&fb, x: x + w - 1, y: y, w: 1, h: h, color: color)
    }

    private static func blitSprite(_ fb: inout FrameBuffer, sprite: PixelSprite, x: Int, y: Int) {
        blitSpriteRegion(&fb, sprite: sprite, x: x, y: y, maxW: sprite.width, maxH: sprite.height)
    }

    private static func blitSpriteClipped(_ fb: inout FrameBuffer, sprite: PixelSprite, x: Int, y: Int, maxHeight: Int) {
        blitSpriteRegion(&fb, sprite: sprite, x: x, y: y, maxW: sprite.width, maxH: min(sprite.height, maxHeight))
    }

    private static func blitSpriteClippedWidth(_ fb: inout FrameBuffer, sprite: PixelSprite, x: Int, y: Int, maxWidth: Int) {
        blitSpriteRegion(&fb, sprite: sprite, x: x, y: y, maxW: min(sprite.width, maxWidth), maxH: sprite.height)
    }

    private static func blitSpriteRegion(
        _ fb: inout FrameBuffer,
        sprite: PixelSprite,
        x: Int,
        y: Int,
        maxW: Int,
        maxH: Int
    ) {
        guard maxW > 0, maxH > 0, sprite.width > 0, sprite.height > 0 else { return }
        let sx0 = max(0, -x)
        let sy0 = max(0, -y)
        let sx1 = min(maxW, fb.width - x)
        let sy1 = min(maxH, fb.height - y)
        guard sx0 < sx1, sy0 < sy1 else { return }

        sprite.pixels.withUnsafeBufferPointer { srcPtr in
            fb.pixels.withUnsafeMutableBufferPointer { dstPtr in
                guard let srcBase = srcPtr.baseAddress, let dstBase = dstPtr.baseAddress else { return }
                for sy in sy0..<sy1 {
                    let srcRow = srcBase + sy * sprite.width
                    let dstRow = dstBase + (y + sy) * fb.width + x
                    for sx in sx0..<sx1 {
                        let c = srcRow[sx]
                        let a = (c >> 24) & 0xFF
                        if a == 255 {
                            dstRow[sx] = c
                        } else if a > 0 {
                            dstRow[sx] = blendPixel(dst: dstRow[sx], src: c, alpha: Int(a))
                        }
                    }
                }
            }
        }
    }

    private static func blitSpriteDithered(
        _ fb: inout FrameBuffer,
        sprite: PixelSprite,
        x: Int,
        y: Int,
        parity: Int
    ) {
        guard sprite.width > 0, sprite.height > 0 else { return }
        let sx0 = max(0, -x)
        let sy0 = max(0, -y)
        let sx1 = min(sprite.width, fb.width - x)
        let sy1 = min(sprite.height, fb.height - y)
        guard sx0 < sx1, sy0 < sy1 else { return }

        for sy in sy0..<sy1 {
            let py = y + sy
            let srcRow = sy * sprite.width
            let dstRow = py * fb.width + x
            for sx in sx0..<sx1 {
                let px = x + sx
                if ((px + py + parity) & 1) == 0 {
                    let c = sprite.pixels[srcRow + sx]
                    if (c >> 24) == 255 {
                        fb.pixels[dstRow + sx] = c
                    }
                }
            }
        }
    }

    @inline(__always)
    private static func blendPixel(dst: UInt32, src: UInt32, alpha: Int) -> UInt32 {
        let a = max(0, min(255, alpha))
        let inv = 255 - a
        let dr = Int(dst & 0xFF)
        let dg = Int((dst >> 8) & 0xFF)
        let db = Int((dst >> 16) & 0xFF)
        let sr = Int(src & 0xFF)
        let sg = Int((src >> 8) & 0xFF)
        let sb = Int((src >> 16) & 0xFF)
        let r = UInt8((sr * a + dr * inv) / 255)
        let g = UInt8((sg * a + dg * inv) / 255)
        let b = UInt8((sb * a + db * inv) / 255)
        return NESColor.pack(r: r, g: g, b: b, a: 255)
    }

    private static func drawText(_ fb: inout FrameBuffer, _ text: String, x: Int, y: Int, color: UInt32) {
        var cx = x
        for ch in text {
            if cx >= fb.width { break }
            if cx + 8 > 0 && ch != " " {
                // Delegate to NESBitmapFont's bit-exact 1985 Nintendo CHR-ROM table (with local fallback safety)
                var rows = NESBitmapFont.glyphRows(for: ch)
                if rows.isEmpty {
                    rows = authenticCHRGlyphRows(for: ch)
                }
                for gy in 0..<min(8, rows.count) {
                    let py = y + gy
                    if py < 0 || py >= fb.height { continue }
                    let bits = rows[gy]
                    if bits == 0 { continue }
                    let rowBase = py * fb.width
                    for gx in 0..<8 {
                        if (bits & (0x80 >> gx)) != 0 {
                            let px = cx + gx
                            if px >= 0 && px < fb.width {
                                fb.pixels[rowBase + px] = color
                            }
                        }
                    }
                }
            }
            cx += 8
        }
    }

    // Complete 1985 NES floating score popup text ("100", "200", "400", "500", "800", "1000", "2000", "4000", "5000", "8000", "1UP")
    private static func drawPopupMicroText(_ fb: inout FrameBuffer, _ text: String, x: Int, y: Int, color: UInt32) {
        var cx = x
        for ch in text {
            let rows = microGlyph(for: ch)
            let gw = 4
            for gy in 0..<rows.count {
                let bits = rows[gy]
                if bits == 0 { continue }
                for gx in 0..<gw {
                    if (bits & (0x08 >> gx)) != 0 {
                        fb.setPixel(x: cx + gx + 1, y: y + gy + 1, color: NESPalette.nightBlack)
                        fb.setPixel(x: cx + gx, y: y + gy, color: color)
                    }
                }
            }
            cx += 5
        }
    }

    private static func microGlyph(for ch: Character) -> [UInt8] {
        switch ch {
        case "0": return [0x6, 0x9, 0x9, 0x9, 0x9, 0x9, 0x6]
        case "1": return [0x2, 0x6, 0x2, 0x2, 0x2, 0x2, 0x7]
        case "2": return [0x6, 0x9, 0x1, 0x2, 0x4, 0x8, 0xF]
        case "3": return [0xE, 0x1, 0x1, 0x6, 0x1, 0x1, 0xE]
        case "4": return [0x2, 0x6, 0xA, 0xA, 0xF, 0x2, 0x2]
        case "5": return [0xF, 0x8, 0xE, 0x1, 0x1, 0x9, 0x6]
        case "6": return [0x6, 0x8, 0x8, 0xE, 0x9, 0x9, 0x6]
        case "7": return [0xF, 0x1, 0x2, 0x4, 0x4, 0x4, 0x4]
        case "8": return [0x6, 0x9, 0x9, 0x6, 0x9, 0x9, 0x6]
        case "9": return [0x6, 0x9, 0x9, 0x7, 0x1, 0x1, 0x6]
        case "U": return [0x9, 0x9, 0x9, 0x9, 0x9, 0x9, 0x6]
        case "P": return [0xE, 0x9, 0x9, 0xE, 0x8, 0x8, 0x8]
        default:  return [0x6, 0x9, 0x9, 0x9, 0x9, 0x9, 0x6]
        }
    }

    // Exact 7px-wide 1985 Nintendo SMB1 CHR-ROM 8x8 glyphs extracted byte-for-byte from lossless NES output
    private static func authenticCHRGlyphRows(for char: Character) -> [UInt8] {
        switch char.uppercased().first ?? char {
        case "0": return [0x38, 0x4C, 0xC6, 0xC6, 0xC6, 0x64, 0x38, 0x00]
        case "1": return [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00]
        case "2": return [0x7C, 0xC6, 0x0E, 0x3C, 0x78, 0xE0, 0xFE, 0x00]
        case "3": return [0x7E, 0x0C, 0x18, 0x3C, 0x06, 0xC6, 0x7C, 0x00]
        case "4": return [0x1C, 0x3C, 0x6C, 0xCC, 0xFE, 0x0C, 0x0C, 0x00]
        case "5": return [0xFC, 0xC0, 0xFC, 0x06, 0x06, 0xC6, 0x7C, 0x00]
        case "6": return [0x3C, 0x60, 0xC0, 0xFC, 0xC6, 0xC6, 0x7C, 0x00]
        case "7": return [0xFE, 0xC6, 0x0C, 0x18, 0x30, 0x30, 0x30, 0x00]
        case "8": return [0x7C, 0xC6, 0xC6, 0x7C, 0xC6, 0xC6, 0x7C, 0x00]
        case "9": return [0x7C, 0xC6, 0xC6, 0x7E, 0x06, 0x0C, 0x78, 0x00]
        case "A": return [0x38, 0x6C, 0xC6, 0xC6, 0xFE, 0xC6, 0xC6, 0x00]
        case "B": return [0xFC, 0xC6, 0xC6, 0xFC, 0xC6, 0xC6, 0xFC, 0x00]
        case "C": return [0x3C, 0x66, 0xC0, 0xC0, 0xC0, 0x66, 0x3C, 0x00]
        case "D": return [0xF8, 0xCC, 0xC6, 0xC6, 0xC6, 0xCC, 0xF8, 0x00]
        case "E": return [0xFE, 0xC0, 0xC0, 0xFC, 0xC0, 0xC0, 0xFE, 0x00]
        case "F": return [0xFE, 0xC0, 0xC0, 0xFC, 0xC0, 0xC0, 0xC0, 0x00]
        case "G": return [0x3E, 0x60, 0xC0, 0xCE, 0xC6, 0x66, 0x3E, 0x00]
        case "H": return [0xC6, 0xC6, 0xC6, 0xFE, 0xC6, 0xC6, 0xC6, 0x00]
        case "I": return [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00]
        case "J": return [0x0E, 0x06, 0x06, 0x06, 0xC6, 0xC6, 0x7C, 0x00]
        case "K": return [0xC6, 0xCC, 0xD8, 0xF0, 0xF8, 0xDC, 0xCE, 0x00]
        case "L": return [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00]
        case "M": return [0xC6, 0xEE, 0xFE, 0xFE, 0xD6, 0xC6, 0xC6, 0x00]
        case "N": return [0xC6, 0xE6, 0xF6, 0xFE, 0xDE, 0xCE, 0xC6, 0x00]
        case "O": return [0x7C, 0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0x7C, 0x00]
        case "P": return [0xFC, 0xC6, 0xC6, 0xC6, 0xFC, 0xC0, 0xC0, 0x00]
        case "Q": return [0x7C, 0xC6, 0xC6, 0xC6, 0xCE, 0x7C, 0x0E, 0x00]
        case "R": return [0xFC, 0xC6, 0xC6, 0xCE, 0xF8, 0xDC, 0xCE, 0x00]
        case "S": return [0x78, 0xCC, 0xC0, 0x7C, 0x06, 0xC6, 0x7C, 0x00]
        case "T": return [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00]
        case "U": return [0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0x7C, 0x00]
        case "V": return [0xC6, 0xC6, 0xC6, 0xC6, 0x6C, 0x38, 0x10, 0x00]
        case "W": return [0xC6, 0xC6, 0xD6, 0xFE, 0xFE, 0xEE, 0xC6, 0x00]
        case "X": return [0xC6, 0xC6, 0x6C, 0x38, 0x6C, 0xC6, 0xC6, 0x00]
        case "Y": return [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00]
        case "Z": return [0xFE, 0x0E, 0x1C, 0x38, 0x70, 0xE0, 0xFE, 0x00]
        case "-": return [0x00, 0x00, 0x00, 0x7E, 0x7E, 0x00, 0x00, 0x00]
        case "!": return [0x18, 0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18]
        case ".": return [0x00, 0x00, 0x00, 0x00, 0x00, 0x30, 0x30, 0x00]
        case "©": return [0x3C, 0x42, 0x99, 0xA1, 0xA1, 0x99, 0x42, 0x3C]
        case "×": return [0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00]
        default:  return []
        }
    }

    // MARK: - Authentic 1985 Title Backdrop Scenery, 16x24 Growing Mario & Platforms

    // Bit-exact 80x40 Title Screen left hill extracted 1:1 from mw_SMB_Title_Screen.png (origin=(0,168))
    private static let titleBackdropHillSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "G": NESPalette.pipeGreen
        ]
        return PixelSprite.fromGrid([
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
            "...............KGGGGGGGGGGGGGKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...............",
            "..............KGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..............",
            ".............KGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.............",
            "............KGGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK............",
            "...........KGGGGGGGGGGGGGKKGKKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...........",
            "..........KGGGGGGGGGGGGGGKKGGKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..........",
            ".........KGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.........",
            "........KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK........",
            ".......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......",
            "......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......",
            ".....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....",
            "....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....",
            "...KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...",
            "..KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..",
            ".KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.",
            "KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK"
        ], palette: pal)
    }()

    // Exact 64x16 Title Screen right 3-lobed bush extracted from 00_EXACT_NES_PIXEL_TRUTH.md (origin=(184,192))
    private static let titleBackdropBushSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "L": NESPalette.pipeLightGreen,
            "G": NESPalette.pipeGreen
        ]
        return PixelSprite.fromGrid([
            "..............KKKK............KKKK............KKKK..............",
            ".............KLLLLK..........KLLLLK..........KLLLLK.............",
            "...........KKLLLLLLK.......KKLLLLLLK.......KKLLLLLLK............",
            "..........KLLLLLLLLK.K....KLLLLLLLLK.K....KLLLLLLLLK.K..........",
            "..........KLLLLLLLLLKLK...KLLLLLLLLLKLK...KLLLLLLLLLKLK.........",
            "..........KLLLLLLGLLLLLK..KLLLLLLGLLLLLK..KLLLLLLGLLLLLK........",
            ".........KLLLGGLLLGLLLLK.KLLLGGLLLGLLLLK.KLLLGGLLLGLLLLK........",
            "........KLLLGLLLLLLLLLLKKLLLGLLLLLLLLLLKKLLLGLLLLLLLLLLK........",
            ".....KKKLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK..K....",
            "....KLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK.KLK...",
            "...KLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLKLLK...",
            "...LLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK.K.",
            ".KKLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLKLK",
            "KLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK",
            "KLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK",
            ".KLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLLK."
        ], palette: pal)
    }()

    // Exact 16x24 Intermediate Growing/Shrinking Mario extracted from mw_SMBMarioGrowing.png
    private static let mediumMarioNormalSprite: PixelSprite = makeMediumMarioSprite(palette: [
        ".": NESColor.transparent,
        "R": NESPalette.marioRed,
        "B": NESPalette.marioBrown,
        "S": NESPalette.marioSkin
    ])

    private static let mediumMarioStarSprites: [PixelSprite] = [
        makeMediumMarioSprite(palette: [".": NESColor.transparent, "R": NESPalette.marioSkin, "B": NESPalette.marioRed, "S": NESPalette.pureWhite]),
        makeMediumMarioSprite(palette: [".": NESColor.transparent, "R": NESPalette.pipeGreen, "B": NESPalette.pureWhite, "S": NESPalette.marioSkin]),
        makeMediumMarioSprite(palette: [".": NESColor.transparent, "R": NESPalette.marioRed, "B": NESPalette.questionOrange, "S": NESPalette.pureWhite]),
        makeMediumMarioSprite(palette: [".": NESColor.transparent, "R": NESPalette.undergroundTeal, "B": NESPalette.cloudCyan, "S": NESPalette.brickHighlight])
    ]

    private static func makeMediumMarioSprite(palette: [Character: UInt32]) -> PixelSprite {
        PixelSprite.fromGrid([
            "......RRRRR.....",
            "....RRRRRRS.....",
            "...RRRRRRSS.....",
            "...RRRRRRRRRRR..",
            "...BBBSSBSB.....",
            "..BSBSSSBSBSSS..",
            "..BSBBSSSSSSSSS.",
            ".BBSBBSSSBSSSSS.",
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
        ], palette: palette)
    }

    @inline(__always)
    private static func mediumGrowingMarioSprite(starPhase: Int?) -> PixelSprite {
        if let sp = starPhase {
            return mediumMarioStarSprites[sp & 3]
        }
        return mediumMarioNormalSprite
    }

    // Exact 8x8 Moving Platform Girder segment extracted 1:1 from mw_SMBPlatform.png (pure 3-color + transparent cutouts!)
    private static let girderSegmentSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "R": NESPalette.marioRed,
            "S": NESPalette.marioSkin
        ]
        return PixelSprite.fromGrid([
            "WWWWWWWW",
            "RRRRRRRR",
            "SS....SS",
            "S.....RS",
            "S.....RS",
            "SSRRRRSS",
            "SSSSSSSS",
            "RRRRRRRR"
        ], palette: pal)
    }()

    // Exact 8x8 Sky Bonus Cloud Lift segment extracted 1:1 from mw_SMB_Coin_Heaven_Lift.png
    private static let cloudLiftSegmentSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "S": NESPalette.marioSkin
        ]
        return PixelSprite.fromGrid([
            "..WWWW..",
            ".WWWWWS.",
            "SWWWWWWS",
            "SWWWWWWS",
            "SSWWWWSS",
            "WWSSWWSS",
            ".WWWWSS.",
            "..SSSS.."
        ], palette: pal)
    }()

    private static let pulleyWheelSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "R": NESPalette.brickRed,
            "K": NESPalette.nightBlack
        ]
        return PixelSprite.fromGrid([
            "..WWW..",
            ".WRRRW.",
            "WRKKKRW",
            "WRKWKRW",
            "WRKKKRW",
            ".WRRRW.",
            "..KKK.."
        ], palette: pal)
    }()

    private static func debrisSprite(for theme: LevelTheme, phase: Int) -> PixelSprite {
        let base: [PixelSprite]
        switch theme {
        case .underground:
            base = undergroundDebrisFrames
        case .castle:
            base = castleDebrisFrames
        default:
            base = overworldDebrisFrames
        }
        return base[phase & 3]
    }

    private static func makeDebrisSet(primary: UInt32, highlight: UInt32) -> [PixelSprite] {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "H": highlight,
            "B": primary,
            "K": NESPalette.nightBlack
        ]
        let f0 = PixelSprite.fromGrid([
            ".HHHHH..",
            "HBBBBBK.",
            "HBBBBBK.",
            "HBBKBBK.",
            ".KKKKKK.",
            "..BBBBK.",
            "..BBBBK.",
            "...KKKK."
        ], palette: pal)
        let f1 = f0.flippedHorizontally()
        let f2 = f1.flippedVertically()
        let f3 = f0.flippedVertically()
        return [f0, f1, f2, f3]
    }

    private static let overworldDebrisFrames = makeDebrisSet(primary: NESPalette.brickRed, highlight: NESPalette.brickHighlight)
    private static let undergroundDebrisFrames = makeDebrisSet(primary: NESPalette.undergroundTeal, highlight: NESPalette.undergroundCyan)
    private static let castleDebrisFrames = makeDebrisSet(primary: NESPalette.castleGrey, highlight: NESPalette.castleSilver)

    private static let coinSpinFrames: [PixelSprite] = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "G": NESPalette.marioSkin,
            "W": NESPalette.pureWhite,
            "D": NESPalette.questionBronze,
            "K": NESPalette.nightBlack
        ]
        let wide = PixelSprite.fromGrid([
            "..GGGG..",
            ".GWGGDK.",
            "GWGGGDK.",
            "GWGGGDK.",
            "GWGGGDK.",
            "GWGGGDK.",
            ".GGGGDK.",
            "..KKKK.."
        ], palette: pal)
        let mid = PixelSprite.fromGrid([
            "...GG...",
            "..GWGK..",
            "..GWGK..",
            "..GWGK..",
            "..GWGK..",
            "..GWGK..",
            "..GGDK..",
            "...KK..."
        ], palette: pal)
        let thin = PixelSprite.fromGrid([
            "...WW...",
            "...GK...",
            "...GK...",
            "...GK...",
            "...GK...",
            "...GK...",
            "...GK...",
            "...KK..."
        ], palette: pal)
        return [wide, mid, thin, mid]
    }()

    private static let fireballPopStages: [PixelSprite] = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "G": NESPalette.marioSkin,
            "R": NESPalette.marioRed
        ]
        let s0 = PixelSprite.fromGrid([
            "................",
            "................",
            "................",
            "......RRRR......",
            "....RRGGGGRR....",
            "...RGGWWWWGGR...",
            "...RGWWWWWWGR...",
            "...RGWWWWWWGR...",
            "...RGWWWWWWGR...",
            "...RGGWWWWGGR...",
            "....RRGGGGRR....",
            "......RRRR......",
            "................",
            "................",
            "................",
            "................"
        ], palette: pal)
        let s1 = PixelSprite.fromGrid([
            "................",
            "....RR....RR....",
            "...RGG....GGR...",
            "..RGW......WGR..",
            ".RGW........WGR.",
            "..G....WW....G..",
            "......WWWW......",
            "......WWWW......",
            "......WWWW......",
            "..G....WW....G..",
            ".RGW........WGR.",
            "..RGW......WGR..",
            "...RGG....GGR...",
            "....RR....RR....",
            "................",
            "................"
        ], palette: pal)
        let s2 = PixelSprite.fromGrid([
            "..R..........R..",
            "...G........G...",
            "................",
            ".....R....R.....",
            "................",
            ".R............R.",
            "................",
            ".......WW.......",
            ".......WW.......",
            "................",
            ".R............R.",
            "................",
            ".....R....R.....",
            "................",
            "...G........G...",
            "..R..........R.."
        ], palette: pal)
        return [s0, s1, s2]
    }()

    // MARK: - Authentic 1985 Underwater Surface Wave CHR Tile & AppIcon Bevel Frame

    // Exact 8x8 CHR wave tile extracted 1:1 from mw_SMB_NES_World_2-2_Screenshot.png (0, 32)
    private static let underwaterWaveTileSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            "K": NESPalette.skyBlue,        // #5C94FC
            "W": NESPalette.pureWhite,      // #FCFCFC
            "G": NESPalette.underwaterBlue  // #2038EC
        ]
        return PixelSprite.fromGrid([
            "WKKKKKKK",
            "GWKKKKKW",
            "GWKKKKWG",
            "GWKKWWGG",
            "GGWWGGGG",
            "GGGGGWGG",
            "GGGWWGWG",
            "GWWGGGWG"
        ], palette: pal)
    }()

    private static func drawBevelFrame(_ art: inout FrameBuffer) {
        let w = art.width
        let h = art.height
        let peach = NESPalette.brickHighlight
        let brick = NESPalette.brickRed
        let black = NESPalette.nightBlack
        strokeRect(&art, x: 0, y: 0, w: w, h: h, color: black)
        strokeRect(&art, x: 1, y: 1, w: w - 2, h: h - 2, color: brick)
        fillRect(&art, x: 1, y: 1, w: w - 3, h: 1, color: peach)
        fillRect(&art, x: 1, y: 1, w: 1, h: h - 3, color: peach)
    }
}
