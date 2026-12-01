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

// MARK: - Authentic 1985 NES 2C02 Frame Renderer

public final class NESFrameRenderer: @unchecked Sendable {

    // Per-instance fast tile sprite cache keyed by (theme, shimmerBucket)
    private var cachedTheme: LevelTheme?
    private var cachedShimmerBucket: Int = -1
    private var tileCache: [PixelSprite?] = [PixelSprite?](repeating: nil, count: 64)

    public init() {}

    // MARK: - Master 256x240 Scene Compositor

    public func render(snapshot: GameWorldSnapshot) -> FrameBuffer {
        switch snapshot.sceneMode {
        case .titleScreen:
            return renderTitleScreen(snapshot: snapshot)
        case .levelIntro:
            return renderBlackInterstitial(snapshot: snapshot, mode: .levelIntro)
        case .timeUp:
            return renderBlackInterstitial(snapshot: snapshot, mode: .timeUp)
        case .gameOver:
            return renderBlackInterstitial(snapshot: snapshot, mode: .gameOver)
        case .playing,
             .transformFreeze,
             .pipeTransition,
             .vineClimbing,
             .dying,
             .flagpoleSequence,
             .bowserDefeatSequence,
             .princessEnding,
             .paused:
            var fb = renderWorldGameplay(snapshot: snapshot)
            if snapshot.sceneMode == .paused {
                drawPauseOverlay(into: &fb, snapshot: snapshot)
            }
            return fb
        }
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

    // MARK: - Flagship macOS AppIcon Generator (1024x1024 Crisp Retro Squircle)

    public static func renderAppIcon(size: Int = 1024) -> FrameBuffer {
        let iconSize = max(64, size)
        var out = FrameBuffer(width: iconSize, height: iconSize, fill: NESColor.transparent)

        // Build a razor-sharp 64x64 native NES pixel-art scene inside the icon
        var art = FrameBuffer(width: 64, height: 64, fill: NESPalette.skyBlue)

        // Subtle sunlit top sky band & classic smiling white NES cloud (upper-left)
        fillRect(&art, x: 0, y: 0, w: 64, h: 5, color: NESColor.hex(0x74ACFC))
        blitSprite(&art, sprite: Self.iconCloudSprite, x: 5, y: 7)

        // Classic 1-1 diagonal-spotted green hill on lower-left + cracked ground bricks across bottom
        blitSprite(&art, sprite: Self.iconHillSprite, x: 2, y: 42)
        for gx in stride(from: 0, to: 64, by: 16) {
            blitSprite(&art, sprite: Self.iconGroundBrickSprite, x: gx, y: 54)
        }

        // Iconic 3D bevelled Gold Question Block (upper-right focal anchor) with hard NES drop shadow
        fillRect(&art, x: 37, y: 20, w: 18, h: 18, color: NESPalette.nightBlack)
        blitSprite(&art, sprite: Self.iconQuestionBlockSprite, x: 35, y: 18)

        // Gleaming golden coin + 4-point white/gold sparkles popping above the Question Block
        blitSprite(&art, sprite: Self.iconCoinSprite, x: 40, y: 5)
        blitSprite(&art, sprite: Self.iconSparkleSprite, x: 32, y: 6)
        blitSprite(&art, sprite: Self.iconSparkleSprite, x: 51, y: 9)

        // Classic 16x16 Jumping Small Mario leaping up with raised fist (crisp silhouette drop shadow)
        blitSpriteSilhouette(&art, sprite: Self.iconJumpingMarioSprite, x: 16, y: 27, color: NESColor.pack(r: 0, g: 0, b: 0, a: 150))
        blitSprite(&art, sprite: Self.iconJumpingMarioSprite, x: 15, y: 26)

        // Golden-bronze arcade frame bevel inside squircle rim
        drawBevelFrame(&art)

        // Composite onto `iconSize x iconSize` macOS squircle with 4x4 supersampled anti-aliased edges + soft drop shadow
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
                // True continuous superellipse-blended corner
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
                            // Pure interior: crisp nearest-neighbor lookup into 64x64 pixel art
                            let u = min(63, max(0, Int(((px - margin) / bodySpan) * 64.0)))
                            let v = min(63, max(0, Int(((py - margin) / bodySpan) * 64.0)))
                            dstBase[rowOffset + x] = artBase[v * 64 + u]
                        } else if quickDist < 1.2 {
                            // 4x4 supersampled anti-aliased squircle edge + subtle shadow underneath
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
                            let u = min(63, max(0, Int(((px - margin) / bodySpan) * 64.0)))
                            let v = min(63, max(0, Int(((py - margin) / bodySpan) * 64.0)))
                            let fg = artBase[v * 64 + u]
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
                            // Exterior soft drop shadow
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
        // Premultiplied RGBA8 output (CGImageAlphaInfo.premultipliedLast)
        let (r, g, b, _) = NESColor.unpack(fg)
        let pr = UInt8(min(255, (Int(r) * fa) / 255))
        let pg = UInt8(min(255, (Int(g) * fa) / 255))
        let pb = UInt8(min(255, (Int(b) * fa) / 255))
        return NESColor.pack(r: pr, g: pg, b: pb, a: UInt8(min(255, outA)))
    }

    // MARK: - 1. Title Screen Renderer (1:1 1985 Authentic Canvas)

    private func renderTitleScreen(snapshot: GameWorldSnapshot) -> FrameBuffer {
        var fb = FrameBuffer(
            width: NESConstants.screenWidth,
            height: NESConstants.screenHeight,
            fill: NESPalette.skyBlue
        )
        prepareTileCache(theme: .overworld, frame: snapshot.frameIndex)

        // 1. Live World 1-1 starting backdrop (hills, clouds, bushes, 2-row ground, Small Mario at start)
        if !snapshot.decorations.isEmpty {
            drawDecorations(into: &fb, snapshot: snapshot, camX: 0, themeOverride: .overworld)
        } else {
            let defaultDecorations: [BackgroundDecoration] = [
                BackgroundDecoration(kind: .hillLarge, col: 0, row: 10),
                BackgroundDecoration(kind: .cloudSmall, col: 8, row: 3),
                BackgroundDecoration(kind: .bushLarge, col: 11, row: 12),
                BackgroundDecoration(kind: .hillSmall, col: 16, row: 11)
            ]
            for dec in defaultDecorations {
                let sp = EnemyAndTileSprites.decorationSprite(kind: dec.kind, theme: .overworld)
                let sx = dec.col * 16
                let sy = (dec.kind == .cloudSmall || dec.kind == .cloudMedium || dec.kind == .cloudLarge)
                    ? (dec.row * 16)
                    : (208 - sp.height)
                Self.blitSprite(&fb, sprite: sp, x: sx, y: sy)
            }
        }

        // Ground rows 13..14 (y = 208..239)
        let hasValidGroundTiles = snapshot.widthCols >= 16
            && snapshot.tiles.count >= snapshot.widthCols * 15
            && (0..<16).contains(where: { snapshot.tiles[13 * snapshot.widthCols + $0] != .empty })

        if hasValidGroundTiles {
            drawTiles(into: &fb, snapshot: snapshot, camX: 0, themeOverride: .overworld)
        } else {
            let groundSprite = cachedTileSprite(kind: .ground, theme: .overworld, frame: snapshot.frameIndex)
            for col in 0..<16 {
                Self.blitSprite(&fb, sprite: groundSprite, x: col * 16, y: 208)
                Self.blitSprite(&fb, sprite: groundSprite, x: col * 16, y: 224)
            }
        }

        // Small Mario standing at World 1-1 start (x = 40, y = 192)
        let titleMarioSprite = MarioSpriteAtlas.sprite(form: .small, pose: .idle, starPhase: nil)
        let marioX = (snapshot.mario.visible && snapshot.mario.x >= 16 && snapshot.mario.x <= 200) ? Int(floor(snapshot.mario.x)) : 40
        let marioBottomY = (snapshot.mario.visible && snapshot.mario.y >= 140 && snapshot.mario.y <= 208)
            ? Int(floor(snapshot.mario.y + snapshot.mario.hitboxHeight))
            : 208
        Self.blitSprite(&fb, sprite: titleMarioSprite, x: marioX, y: marioBottomY - titleMarioSprite.height)

        // 2. Giant 176x80 3D Riveted "SUPER MARIO BROS." Plaque (col8 = 5..26 -> x = 40..215, y = 36..115)
        Self.blitSprite(&fb, sprite: Self.titleSignboardSprite, x: 40, y: 36)

        // 3. "©1985 NINTENDO" right-aligned beneath signboard (x = 104..215, y = 120) in peach highlight #FCBCB0
        Self.drawText(&fb, "©1985 NINTENDO", x: 104, y: 120, color: NESPalette.brickHighlight)

        // 4. Player Selection Menu & Red Mushroom Cursor (exact 1985 Nametable coordinates)
        Self.drawText(&fb, "1 PLAYER GAME", x: 88, y: 144, color: NESPalette.pureWhite)
        Self.drawText(&fb, "2 PLAYER GAME", x: 88, y: 160, color: NESPalette.pureWhite)
        let cursorY = (snapshot.selectedTitleOption == 0) ? 144 : 160
        Self.blitSprite(&fb, sprite: NESBitmapFont.cursorMushroom(), x: 72, y: cursorY)

        // 5. Top Score ("TOP- 000000" at x = 88, y = 184)
        let best = min(999_999, max(0, max(snapshot.topScore, snapshot.score)))
        let topStr = "TOP- " + Self.zeroPadded(best, digits: 6)
        Self.drawText(&fb, topStr, x: 88, y: 184, color: NESPalette.pureWhite)

        // 6. Classic 4-Column Top HUD (timer digits blank on Title Screen per 1985 NES ROM)
        drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: false)

        return fb
    }

    // MARK: - 2. Pure Black Interstitial Screens (levelIntro, timeUp, gameOver)

    private func renderBlackInterstitial(snapshot: GameWorldSnapshot, mode: GameSceneMode) -> FrameBuffer {
        var fb = FrameBuffer(
            width: NESConstants.screenWidth,
            height: NESConstants.screenHeight,
            fill: NESPalette.nightBlack
        )

        switch mode {
        case .levelIntro:
            drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: false)
            let worldText = "WORLD \(snapshot.levelID.world)-\(snapshot.levelID.stage)"
            let wx = (NESConstants.screenWidth - worldText.count * 8) / 2
            Self.drawText(&fb, worldText, x: wx, y: 88, color: NESPalette.pureWhite)

            // Small Mario sprite + cross '×' + lives count centered around y = 112
            let smallMario = MarioSpriteAtlas.sprite(form: .small, pose: .idle, starPhase: nil)
            Self.blitSprite(&fb, sprite: smallMario, x: 96, y: 124 - smallMario.height)
            Self.blitSprite(&fb, sprite: NESBitmapFont.hudCrossGlyph(), x: 120, y: 113)
            let livesStr = "\(max(0, snapshot.lives))"
            Self.drawText(&fb, livesStr, x: 136, y: 112, color: NESPalette.pureWhite)

        case .timeUp:
            drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: true)
            Self.drawText(&fb, "TIME UP", x: 100, y: 116, color: NESPalette.pureWhite)

        case .gameOver:
            drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: false)
            Self.drawText(&fb, "GAME OVER", x: 92, y: 116, color: NESPalette.pureWhite)

        default:
            drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: true)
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

        // Underwater surface wave shimmer along row 2 (y = 32..35)
        if snapshot.theme == .underwater {
            drawUnderwaterSurfaceWaves(into: &fb, frame: snapshot.frameIndex, camX: camX)
        }

        // Layer 1: Background Scenery (clouds, hills, bushes, fences, trees, castle/coral accents)
        drawDecorations(into: &fb, snapshot: snapshot, camX: camX, themeOverride: nil)

        // Layer 2: Rising Castle Victory Star Flag (behind castle battlements so it emerges naturally)
        if let castleCol = snapshot.castleCol, snapshot.castleFlagY < 110.5 {
            let flagSprite = EnemyAndTileSprites.castleStarFlagSprite()
            let fx = (castleCol + 2) * 16 - camX
            let fy = Int(floor(snapshot.castleFlagY))
            Self.blitSprite(&fb, sprite: flagSprite, x: fx, y: fy)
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

        // Layer 5: Flagpole Pennant Flag
        if let flagpoleCol = snapshot.flagpoleCol {
            let flagSp = EnemyAndTileSprites.flagpoleFlagSprite()
            let fx = flagpoleCol * 16 - 8 - camX
            let fy = Int(floor(snapshot.flagY))
            Self.blitSprite(&fb, sprite: flagSp, x: fx, y: fy)
        }

        // Layer 6: Moving Platforms (including balance-lift pulley ropes) & Active Non-Emerging Items
        drawMovingPlatforms(into: &fb, snapshot: snapshot, camX: camX)

        for item in snapshot.items where item.alive {
            if item.kind == .vine { continue }
            if !item.emerging || item.kind == .emergingCoin {
                let sp = EnemyAndTileSprites.itemSprite(item: item, frame: snapshot.frameIndex)
                Self.blitSprite(&fb, sprite: sp, x: Int(floor(item.x)) - camX, y: Int(floor(item.y)))
            }
        }

        // Layer 7: Enemies, 6-Ball Rotating Fire-Bars & Bowser (with foreground lava occlusion for sinking Bowser/Podobo)
        drawEnemies(into: &fb, snapshot: snapshot, camX: camX)
        drawForegroundLavaMask(into: &fb, snapshot: snapshot, camX: camX)

        // Layer 8: Speedrun Ghost Shadow (40% translucent alpha blend)
        if let ghost = snapshot.ghostSample, ghost.subAreaID == snapshot.subAreaID {
            let baseGhost = MarioSpriteAtlas.sprite(form: ghost.form, pose: ghost.pose, starPhase: nil)
            let orientedGhost = (ghost.facing == .left && ghost.pose != .dead) ? baseGhost.flippedHorizontally() : baseGhost
            let ghostBottom = Int(floor(ghost.y)) + ((ghost.form == .small || ghost.pose == .crouch) ? 16 : 32)
            Self.blitSpriteAlpha(
                &fb,
                sprite: orientedGhost,
                x: Int(floor(ghost.x)) - camX,
                y: ghostBottom - orientedGhost.height,
                alpha: 102,
                coolTint: true
            )
        }

        // Layer 9: Mario (horizontal flip, invulnerability flicker, power-up/down alternating scale)
        if snapshot.sceneMode != .pipeTransition && snapshot.mario.visible {
            drawMario(into: &fb, snapshot: snapshot, camX: camX)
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

        // Layer 12: In-Level Text Banners (WELCOME TO WARP ZONE!, pipe numbers) & Toad/Princess Ending Dialog
        for banner in snapshot.banners {
            let bx = banner.col * 16 - camX
            let by = banner.row * 16
            if bx + banner.text.count * 8 > 0 && bx < NESConstants.screenWidth {
                Self.drawText(&fb, banner.text, x: bx, y: by, color: NESPalette.pureWhite)
            }
        }

        if !snapshot.dialogLines.isEmpty {
            let multiLineQuest = snapshot.dialogLines.count >= 4
            var dy = multiLineQuest ? 56 : 72
            let lineStep = multiLineQuest ? 14 : 16
            for line in snapshot.dialogLines {
                let lx = max(8, (NESConstants.screenWidth - line.count * 8) / 2)
                Self.drawText(&fb, line, x: lx, y: dy, color: NESPalette.pureWhite)
                dy += lineStep
            }
        }

        // Layer 13: Fixed 4-Column Classic Top HUD
        drawHUD(into: &fb, snapshot: snapshot, showTimeDigits: true)

        return fb
    }

    // MARK: - 4. Classic 4-Column Top HUD

    private func drawHUD(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot, showTimeDigits: Bool) {
        // Row 1 (y = 16): MARIO (col 3) | WORLD (col 18) | TIME (col 25)
        Self.drawText(&fb, "MARIO", x: 24, y: 16, color: NESPalette.pureWhite)
        Self.drawText(&fb, "WORLD", x: 144, y: 16, color: NESPalette.pureWhite)
        Self.drawText(&fb, "TIME", x: 200, y: 16, color: NESPalette.pureWhite)

        // Row 2 (y = 24): 000000 | [coin]×00 | X-X | 400
        let scoreStr = Self.zeroPadded(min(999_999, max(0, snapshot.score)), digits: 6)
        Self.drawText(&fb, scoreStr, x: 24, y: 24, color: NESPalette.pureWhite)

        let coinIcon = NESBitmapFont.hudCoinIcon(frame: snapshot.frameIndex)
        Self.blitSprite(&fb, sprite: coinIcon, x: 88, y: 24)
        Self.blitSprite(&fb, sprite: NESBitmapFont.hudCrossGlyph(), x: 96, y: 24)

        let coinStr = Self.zeroPadded(max(0, snapshot.coins) % 100, digits: 2)
        Self.drawText(&fb, coinStr, x: 104, y: 24, color: NESPalette.pureWhite)

        Self.drawText(&fb, snapshot.levelID.code, x: 152, y: 24, color: NESPalette.pureWhite)

        if showTimeDigits {
            let timeColor = (snapshot.hurryUp && (snapshot.frameIndex / 16) % 2 == 1)
                ? NESPalette.brickHighlight
                : NESPalette.pureWhite
            let timeStr = Self.zeroPadded(min(999, max(0, snapshot.timeRemaining)), digits: 3)
            Self.drawText(&fb, timeStr, x: 208, y: 24, color: timeColor)
        }
    }

    // MARK: - 5. Sub-Layer Helpers (Scenery, Tiles, Platforms, Enemies, Mario, Effects, Pause)

    private func prepareTileCache(theme: LevelTheme, frame: Int) {
        let positive = frame >= 0 ? frame : -frame
        let bucket = (positive / 4) % 16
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
        let phase = ((frame >= 0 ? frame : -frame) / 6 + camX / 2) & 7
        let crest = NESPalette.pureWhite
        let foam = NESColor.hex(0x3CBCFC)
        for x in 0..<NESConstants.screenWidth {
            let m = (x + phase) & 7
            let wy = (m < 4) ? 32 : 33
            fb.setPixel(x: x, y: wy, color: crest)
            fb.setPixel(x: x, y: wy + 1, color: foam)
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
                // Anchor ground-resting scenery flush to ground/platform top so zero mid-air gap occurs
                if dec.row >= 10 && tileInSnapshot(snapshot, col: dec.col, row: 13) != .empty {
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

            // Vertical rope for this platform
            if cx1 >= 0 && cx1 < NESConstants.screenWidth && py1 > topY {
                for ry in topY..<min(NESConstants.screenHeight, py1) {
                    fb.setPixel(x: cx1, y: ry, color: NESPalette.pureWhite)
                    if (ry & 3) == 0 {
                        fb.setPixel(x: cx1 + 1, y: ry, color: NESPalette.brickRed)
                    }
                }
            }

            // Horizontal pulley bridge to partner balance lift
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

        // Draw platform girders / cloud rides
        for plat in snapshot.platforms {
            let sx = Int(floor(plat.x)) - camX
            let sy = Int(floor(plat.y))
            let pw = max(16, Int(plat.width.rounded()))
            if sx + pw <= 0 || sx >= NESConstants.screenWidth { continue }

            if plat.kind == .cloudRide {
                let cloudTile = cachedTileSprite(kind: .cloudPlat, theme: snapshot.theme, frame: snapshot.frameIndex)
                var ox = 0
                while ox < pw {
                    let segW = min(16, pw - ox)
                    Self.blitSpriteClippedWidth(&fb, sprite: cloudTile, x: sx + ox, y: sy, maxWidth: segW)
                    ox += 16
                }
            } else {
                // Classic 8px-tall NES steel lattice girder
                var ox = 0
                while ox < pw {
                    let segW = min(8, pw - ox)
                    Self.blitSpriteClippedWidth(&fb, sprite: Self.girderSegmentSprite, x: sx + ox, y: sy, maxWidth: segW)
                    ox += 8
                }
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

        // Post-hit invulnerability 30Hz blink skip (does not apply to Starman or transformFreeze)
        if mario.invincibleTimer > 0
            && mario.starTimer == 0
            && snapshot.sceneMode == .playing
            && ((snapshot.frameIndex / 2) & 1) == 1 {
            return
        }

        let starPhase: Int? = (mario.starTimer > 0) ? ((snapshot.frameIndex / 2) & 3) : nil
        let sx = Int(floor(mario.x)) - camX
        let feetY = Int(floor(mario.y + mario.hitboxHeight))

        // Classic 1985 power-up / power-down alternating stretch animation during `.transformFreeze`
        if snapshot.sceneMode == .transformFreeze || mario.pose == .transforming {
            let step = (snapshot.frameIndex / 3) % 3
            let sprite: PixelSprite
            switch step {
            case 0:
                sprite = MarioSpriteAtlas.sprite(form: .small, pose: .idle, starPhase: starPhase)
            case 1:
                let superSp = MarioSpriteAtlas.sprite(
                    form: mario.form == .fire ? .fire : .superMario,
                    pose: .idle,
                    starPhase: starPhase
                )
                sprite = Self.verticalScaleNearest(superSp, targetHeight: 24)
            default:
                let targetForm: MarioForm = (mario.form == .small) ? .superMario : mario.form
                let flashStar: Int? = (mario.form == .fire) ? ((snapshot.frameIndex / 2) & 3) : starPhase
                sprite = MarioSpriteAtlas.sprite(form: targetForm, pose: .idle, starPhase: flashStar)
            }
            let oriented = (mario.facing == .left) ? sprite.flippedHorizontally() : sprite
            Self.blitSprite(&fb, sprite: oriented, x: sx, y: feetY - oriented.height)
            return
        }

        let baseSprite = MarioSpriteAtlas.sprite(form: mario.form, pose: mario.pose, starPhase: starPhase)
        let oriented = (mario.facing == .left && mario.pose != .dead)
            ? baseSprite.flippedHorizontally()
            : baseSprite
        Self.blitSprite(&fb, sprite: oriented, x: sx, y: feetY - oriented.height)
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
                Self.drawPopupMicroText(&fb, "1UP", x: sx, y: sy, color: NESPalette.pipeLightGreen)

            case .coinSparkle:
                let phase = ((fx.timer + snapshot.frameIndex) / 2) & 3
                Self.blitSprite(&fb, sprite: Self.coinSpinFrames[phase], x: sx, y: sy)

            case .firework:
                let progress = Double(max(0, fx.timer)) / Double(max(1, fx.maxTimer))
                let stage = min(2, max(0, Int(progress * 3.0)))
                Self.blitSprite(&fb, sprite: Self.fireworkStages[stage], x: sx - 8, y: sy - 8)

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

    // MARK: - 6. Retro Pixel Pause Menu Box (`sceneMode == .paused`)

    private func drawPauseOverlay(into fb: inout FrameBuffer, snapshot: GameWorldSnapshot) {
        // Dim active 256x240 frame by 45% to keep gameplay legible behind classic black-and-gold pixel box
        fb.pixels.withUnsafeMutableBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return }
            for i in 0..<(fb.width * fb.height) {
                base[i] = Self.darkenScanlinePixel(base[i], factor: 140)
            }
        }

        let items: [PauseMenuItem] = snapshot.pauseMenuItems.isEmpty
            ? [
                PauseMenuItem(label: "RESUME GAME"),
                PauseMenuItem(label: "STAGE SELECT", valueText: "<\(snapshot.levelID.code)>"),
                PauseMenuItem(label: "QUICK SAVE"),
                PauseMenuItem(label: "QUICK LOAD"),
                PauseMenuItem(label: "CRT SCANLINES", valueText: snapshot.crtScanlinesEnabled ? "ON" : "OFF"),
                PauseMenuItem(label: "AUDIO", valueText: snapshot.isMuted ? "MUTED" : "ON"),
                PauseMenuItem(label: "RESTART LEVEL"),
                PauseMenuItem(label: "TITLE SCREEN")
            ]
            : snapshot.pauseMenuItems

        let rowPitch = items.count > 8 ? 14 : 15
        let boxW = 236
        let boxH = min(194, max(96, 36 + items.count * rowPitch))
        let boxX = (NESConstants.screenWidth - boxW) / 2
        let boxY = max(36, (NESConstants.screenHeight + 28 - boxH) / 2)

        // Hard drop shadow + opaque black interior + classic double gold/rust border with 4 corner rivets
        Self.fillRect(&fb, x: boxX + 3, y: boxY + 3, w: boxW, h: boxH, color: NESPalette.nightBlack)
        Self.fillRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.nightBlack)
        Self.strokeRect(&fb, x: boxX, y: boxY, w: boxW, h: boxH, color: NESPalette.marioSkin)
        Self.strokeRect(&fb, x: boxX + 2, y: boxY + 2, w: boxW - 4, h: boxH - 4, color: NESPalette.brickRed)

        for (rx, ry) in [
            (boxX + 4, boxY + 4),
            (boxX + boxW - 6, boxY + 4),
            (boxX + 4, boxY + boxH - 6),
            (boxX + boxW - 6, boxY + boxH - 6)
        ] {
            Self.fillRect(&fb, x: rx, y: ry, w: 2, h: 2, color: NESPalette.brickHighlight)
        }

        // Header "PAUSE" + gold pixel divider rule
        let header = "PAUSE"
        let hx = (NESConstants.screenWidth - header.count * 8) / 2
        Self.drawText(&fb, header, x: hx, y: boxY + 8, color: NESPalette.marioSkin)
        Self.fillRect(&fb, x: boxX + 8, y: boxY + 19, w: boxW - 16, h: 1, color: NESPalette.brickRed)

        let selected = min(max(0, snapshot.pauseSelectedIndex), max(0, items.count - 1))
        let cursor = NESBitmapFont.cursorMushroom()
        let startY = boxY + 25

        for (idx, item) in items.enumerated() {
            let iy = startY + idx * rowPitch
            if iy + 8 > boxY + boxH - 4 { break }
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

    private static func blitSpriteSilhouette(_ fb: inout FrameBuffer, sprite: PixelSprite, x: Int, y: Int, color: UInt32) {
        let sa = Int((color >> 24) & 0xFF)
        guard sa > 0, sprite.width > 0, sprite.height > 0 else { return }
        let sx0 = max(0, -x)
        let sy0 = max(0, -y)
        let sx1 = min(sprite.width, fb.width - x)
        let sy1 = min(sprite.height, fb.height - y)
        guard sx0 < sx1, sy0 < sy1 else { return }

        for sy in sy0..<sy1 {
            let srcRow = sy * sprite.width
            let dstRow = (y + sy) * fb.width + x
            for sx in sx0..<sx1 {
                if (sprite.pixels[srcRow + sx] >> 24) > 0 {
                    fb.pixels[dstRow + sx] = blendPixel(dst: fb.pixels[dstRow + sx], src: color, alpha: sa)
                }
            }
        }
    }

    private static func blitSpriteAlpha(
        _ fb: inout FrameBuffer,
        sprite: PixelSprite,
        x: Int,
        y: Int,
        alpha: Int,
        coolTint: Bool
    ) {
        guard alpha > 0, sprite.width > 0, sprite.height > 0 else { return }
        let sx0 = max(0, -x)
        let sy0 = max(0, -y)
        let sx1 = min(sprite.width, fb.width - x)
        let sy1 = min(sprite.height, fb.height - y)
        guard sx0 < sx1, sy0 < sy1 else { return }

        for sy in sy0..<sy1 {
            let srcRow = sy * sprite.width
            let dstRow = (y + sy) * fb.width + x
            for sx in sx0..<sx1 {
                let c = sprite.pixels[srcRow + sx]
                if (c >> 24) > 0 {
                    let srcColor: UInt32
                    if coolTint {
                        let (r, g, b, _) = NESColor.unpack(c)
                        let tr = UInt8(min(255, (Int(r) + 180) / 2))
                        let tg = UInt8(min(255, (Int(g) + 230) / 2))
                        let tb = UInt8(min(255, (Int(b) + 255) / 2))
                        srcColor = NESColor.pack(r: tr, g: tg, b: tb, a: 255)
                    } else {
                        srcColor = c
                    }
                    fb.pixels[dstRow + sx] = blendPixel(dst: fb.pixels[dstRow + sx], src: srcColor, alpha: alpha)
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

    private static func verticalScaleNearest(_ sprite: PixelSprite, targetHeight: Int) -> PixelSprite {
        let th = max(1, targetHeight)
        guard sprite.width > 0, sprite.height > 0 else { return sprite }
        var out = [UInt32](repeating: NESColor.transparent, count: sprite.width * th)
        for y in 0..<th {
            let sy = min(sprite.height - 1, (y * sprite.height) / th)
            let srcBase = sy * sprite.width
            let dstBase = y * sprite.width
            for x in 0..<sprite.width {
                out[dstBase + x] = sprite.pixels[srcBase + x]
            }
        }
        return PixelSprite(width: sprite.width, height: th, pixels: out)
    }

    private static func drawText(_ fb: inout FrameBuffer, _ text: String, x: Int, y: Int, color: UInt32) {
        var cx = x
        for ch in text {
            if cx >= fb.width { break }
            if cx + 8 > 0 && ch != " " {
                var rows = NESBitmapFont.glyphRows(for: ch)
                if rows.count < 8 || !rows.contains(where: { $0 != 0 }) {
                    rows = fallbackGlyphRows(for: ch)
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

    // Compact 4x7 NES floating score popup text ("100", "200", "1000", "1UP") with 1px black shadow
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
        case "4": return [0x2, 0x6, 0xA, 0xA, 0xF, 0x2, 0x2]
        case "5": return [0xF, 0x8, 0xE, 0x1, 0x1, 0x9, 0x6]
        case "8": return [0x6, 0x9, 0x9, 0x6, 0x9, 0x9, 0x6]
        case "U": return [0x9, 0x9, 0x9, 0x9, 0x9, 0x9, 0x6]
        case "P": return [0xE, 0x9, 0x9, 0xE, 0x8, 0x8, 0x8]
        default:  return [0x6, 0x9, 0x9, 0x9, 0x9, 0x9, 0x6]
        }
    }

    private static func fallbackGlyphRows(for char: Character) -> [UInt8] {
        switch char.uppercased().first ?? char {
        case "0": return [0x3C, 0x66, 0x6E, 0x76, 0x66, 0x66, 0x3C, 0x00]
        case "1": return [0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00]
        case "2": return [0x3C, 0x66, 0x06, 0x1C, 0x30, 0x66, 0x7E, 0x00]
        case "3": return [0x3C, 0x66, 0x06, 0x1C, 0x06, 0x66, 0x3C, 0x00]
        case "4": return [0x0E, 0x1E, 0x36, 0x66, 0x7F, 0x06, 0x06, 0x00]
        case "5": return [0x7E, 0x60, 0x7C, 0x06, 0x06, 0x66, 0x3C, 0x00]
        case "6": return [0x1C, 0x30, 0x60, 0x7C, 0x66, 0x66, 0x3C, 0x00]
        case "7": return [0x7E, 0x66, 0x06, 0x0C, 0x18, 0x18, 0x18, 0x00]
        case "8": return [0x3C, 0x66, 0x66, 0x3C, 0x66, 0x66, 0x3C, 0x00]
        case "9": return [0x3C, 0x66, 0x66, 0x3E, 0x06, 0x0C, 0x38, 0x00]
        case "A": return [0x18, 0x3C, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x00]
        case "B": return [0x7C, 0x66, 0x66, 0x7C, 0x66, 0x66, 0x7C, 0x00]
        case "C": return [0x3C, 0x66, 0x60, 0x60, 0x60, 0x66, 0x3C, 0x00]
        case "D": return [0x78, 0x6C, 0x66, 0x66, 0x66, 0x6C, 0x78, 0x00]
        case "E": return [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x7E, 0x00]
        case "F": return [0x7E, 0x60, 0x60, 0x7C, 0x60, 0x60, 0x60, 0x00]
        case "G": return [0x3C, 0x66, 0x60, 0x6E, 0x66, 0x66, 0x3E, 0x00]
        case "H": return [0x66, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66, 0x00]
        case "I": return [0x3C, 0x18, 0x18, 0x18, 0x18, 0x18, 0x3C, 0x00]
        case "J": return [0x1E, 0x0C, 0x0C, 0x0C, 0x6C, 0x6C, 0x38, 0x00]
        case "K": return [0x66, 0x6C, 0x78, 0x70, 0x78, 0x6C, 0x66, 0x00]
        case "L": return [0x60, 0x60, 0x60, 0x60, 0x60, 0x60, 0x7E, 0x00]
        case "M": return [0x63, 0x77, 0x7F, 0x6B, 0x63, 0x63, 0x63, 0x00]
        case "N": return [0x66, 0x76, 0x7E, 0x7E, 0x6E, 0x66, 0x66, 0x00]
        case "O": return [0x3C, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00]
        case "P": return [0x7C, 0x66, 0x66, 0x7C, 0x60, 0x60, 0x60, 0x00]
        case "Q": return [0x3C, 0x66, 0x66, 0x66, 0x6E, 0x3C, 0x0E, 0x00]
        case "R": return [0x7C, 0x66, 0x66, 0x7C, 0x78, 0x6C, 0x66, 0x00]
        case "S": return [0x3C, 0x66, 0x60, 0x3C, 0x06, 0x66, 0x3C, 0x00]
        case "T": return [0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18, 0x00]
        case "U": return [0x66, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x00]
        case "V": return [0x66, 0x66, 0x66, 0x66, 0x66, 0x3C, 0x18, 0x00]
        case "W": return [0x63, 0x63, 0x63, 0x6B, 0x7F, 0x77, 0x63, 0x00]
        case "X": return [0x66, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x66, 0x00]
        case "Y": return [0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18, 0x00]
        case "Z": return [0x7E, 0x06, 0x0C, 0x18, 0x30, 0x60, 0x7E, 0x00]
        case "-": return [0x00, 0x00, 0x00, 0x7E, 0x00, 0x00, 0x00, 0x00]
        case ":": return [0x00, 0x18, 0x18, 0x00, 0x18, 0x18, 0x00, 0x00]
        case "!": return [0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18, 0x00]
        case ".": return [0x00, 0x00, 0x00, 0x00, 0x00, 0x18, 0x18, 0x00]
        case "/": return [0x06, 0x0C, 0x18, 0x30, 0x60, 0x40, 0x00, 0x00]
        case "<": return [0x0C, 0x18, 0x30, 0x60, 0x30, 0x18, 0x0C, 0x00]
        case ">": return [0x30, 0x18, 0x0C, 0x06, 0x0C, 0x18, 0x30, 0x00]
        case "©": return [0x3C, 0x42, 0x99, 0xA1, 0xA1, 0x99, 0x42, 0x3C]
        case "×": return [0x00, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x00, 0x00]
        default:  return [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00]
        }
    }

    // MARK: - Pre-Baked Giant 176x80+3px 1985 "SUPER MARIO BROS." 3D Riveted Signboard

    private static let titleSignboardSprite: PixelSprite = {
        let plaqueW = 176
        let plaqueH = 80
        let totalW = plaqueW + 3
        let totalH = plaqueH + 3
        var buf = [UInt32](repeating: NESColor.transparent, count: totalW * totalH)

        let rust = NESPalette.brickRed          // #C84C0C
        let peach = NESPalette.brickHighlight   // #FCBCB0
        let black = NESPalette.nightBlack       // #000000

        @inline(__always)
        func put(_ x: Int, _ y: Int, _ c: UInt32) {
            guard x >= 0, x < totalW, y >= 0, y < totalH else { return }
            buf[y * totalW + x] = c
        }

        // 1. Hard 3px right & bottom 3D drop shadow
        for y in 3..<totalH {
            for x in 3..<totalW {
                put(x, y, black)
            }
        }

        // 2. Main burnt-orange plaque with sunlit peach top/left bevel and black inner bottom/right rim
        for y in 0..<plaqueH {
            for x in 0..<plaqueW {
                if y == 0 || x == 0 {
                    put(x, y, peach)
                } else if y == 1 && x < plaqueW - 1 {
                    put(x, y, peach)
                } else if x == 1 && y < plaqueH - 1 {
                    put(x, y, peach)
                } else if x == plaqueW - 1 || y == plaqueH - 1 {
                    put(x, y, black)
                } else {
                    put(x, y, rust)
                }
            }
        }

        // 3. Four 3x3 metallic corner rivets
        for (rx, ry) in [(4, 4), (plaqueW - 7, 4), (4, plaqueH - 7), (plaqueW - 7, plaqueH - 7)] {
            for dy in 0..<3 {
                for dx in 0..<3 {
                    put(rx + dx, ry + dy, black)
                }
            }
            put(rx, ry, peach)
            put(rx + 1, ry, peach)
            put(rx, ry + 1, peach)
        }

        // 4. Sculpted 16-row "SUPER" glyphs
        let superGlyphs: [Character: [String]] = [
            "S": [
                "..########..",
                ".##########.",
                "####....####",
                "####....####",
                "####........",
                "#####.......",
                ".########...",
                "..#########.",
                ".....######.",
                "........####",
                "........####",
                "........####",
                "####....####",
                "####....####",
                ".##########.",
                "..########.."
            ],
            "U": [
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                ".##########.",
                "..########.."
            ],
            "P": [
                "##########..",
                "###########.",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "###########.",
                "##########..",
                "####........",
                "####........",
                "####........",
                "####........",
                "####........",
                "####........",
                "####........"
            ],
            "E": [
                "############",
                "############",
                "####........",
                "####........",
                "####........",
                "####........",
                "##########..",
                "##########..",
                "####........",
                "####........",
                "####........",
                "####........",
                "####........",
                "####........",
                "############",
                "############"
            ],
            "R": [
                "##########..",
                "###########.",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "###########.",
                "##########..",
                "####..####..",
                "####...####.",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####",
                "####....####"
            ]
        ]

        // 5. Tall condensed 30-row "MARIO BROS." arcade glyphs
        let marioGlyphs: [Character: [String]] = [
            "M": [
                "####.........####",
                "#####.......#####",
                "######.....######",
                "#######...#######",
                "########.########",
                "#################",
                "#################",
                "####.#######.####",
                "####..#####..####",
                "####...###...####",
                "####....#....####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####",
                "####.........####"
            ],
            "A": [
                "....######....",
                "...########...",
                "..##########..",
                ".####....####.",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "##############",
                "##############",
                "##############",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####"
            ],
            "R": [
                "############..",
                "#############.",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "#############.",
                "############..",
                "###########...",
                "####...#####..",
                "####....#####.",
                "####.....#####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####"
            ],
            "I": [
                "######",
                "######",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                ".####.",
                "######",
                "######"
            ],
            "O": [
                "..##########..",
                ".############.",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                ".############.",
                "..##########.."
            ],
            "B": [
                "############..",
                "#############.",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####.....####.",
                "############..",
                "############..",
                "#############.",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "#############.",
                "############.."
            ],
            "S": [
                "..##########..",
                ".############.",
                "####......####",
                "####......####",
                "####......####",
                "####..........",
                "#####.........",
                ".########.....",
                "..##########..",
                "....##########",
                ".........#####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "..........####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                "####......####",
                ".############.",
                "..##########.."
            ],
            ".": [
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                ".....",
                "#####",
                "#####",
                "#####",
                "#####",
                "#####",
                "#####"
            ]
        ]

        func stampExtrudedWord(
            _ word: String,
            glyphs: [Character: [String]],
            startX: Int,
            startY: Int,
            spacing: Int,
            spaceWidth: Int,
            shadowDepth: Int
        ) {
            // Pass 1: 1px crisp black surround + extruded right-and-down 3D block shadow
            var cx = startX
            for ch in word {
                if ch == " " {
                    cx += spaceWidth
                    continue
                }
                guard let rows = glyphs[ch], let gw = rows.first?.count else { continue }
                for (ry, row) in rows.enumerated() {
                    let py = startY + ry
                    for (rx, c) in row.enumerated() where c == "#" {
                        let px = cx + rx
                        for oy in -1...1 {
                            for ox in -1...1 {
                                put(px + ox, py + oy, black)
                            }
                        }
                        for d in 1...shadowDepth {
                            put(px + d, py + d, black)
                            put(px + d, py, black)
                            put(px, py + d, black)
                        }
                    }
                }
                cx += gw + spacing
            }

            // Pass 2: Bright sculpted peach-cream letter face
            cx = startX
            for ch in word {
                if ch == " " {
                    cx += spaceWidth
                    continue
                }
                guard let rows = glyphs[ch], let gw = rows.first?.count else { continue }
                for (ry, row) in rows.enumerated() {
                    let py = startY + ry
                    for (rx, c) in row.enumerated() where c == "#" {
                        put(cx + rx, py, peach)
                    }
                }
                cx += gw + spacing
            }
        }

        stampExtrudedWord("SUPER", glyphs: superGlyphs, startX: 10, startY: 10, spacing: 3, spaceWidth: 6, shadowDepth: 3)
        stampExtrudedWord("MARIO BROS.", glyphs: marioGlyphs, startX: 10, startY: 36, spacing: 2, spaceWidth: 6, shadowDepth: 3)

        return PixelSprite(width: totalW, height: totalH, pixels: buf)
    }()

    // MARK: - Pre-Baked Platform, Particle, Firework & AppIcon Pixel Sprites

    private static let girderSegmentSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "H": NESPalette.brickHighlight,
            "R": NESPalette.marioRed,
            "G": NESPalette.marioSkin,
            "K": NESPalette.nightBlack
        ]
        return PixelSprite.fromGrid([
            "HHHHHHHH",
            "RRRRRRRR",
            "KRG..GRK",
            "K.RGGR.K",
            "K.GRRG.K",
            "KGR..RGK",
            "RRRRRRRR",
            "KKKKKKKK"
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
    private static let undergroundDebrisFrames = makeDebrisSet(primary: NESColor.hex(0x008888), highlight: NESColor.hex(0xBCFCFC))
    private static let castleDebrisFrames = makeDebrisSet(primary: NESColor.hex(0x747474), highlight: NESColor.hex(0xBCBCBC))

    private static let coinSpinFrames: [PixelSprite] = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "G": NESPalette.marioSkin,
            "W": NESPalette.pureWhite,
            "D": NESColor.hex(0xAC7C00),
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

    private static let fireworkStages: [PixelSprite] = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "G": NESPalette.marioSkin,
            "R": NESPalette.marioRed,
            "P": NESColor.hex(0xF85898)
        ]
        let s0 = PixelSprite.fromGrid([
            "................",
            "................",
            ".......WW.......",
            "......WWWW......",
            ".....WWGGWW.....",
            "....WWGGGGWW....",
            "...WWGGRRGGWW...",
            "..WWWWGRRGWWWW..",
            "..WWWWGRRGWWWW..",
            "...WWGGRRGGWW...",
            "....WWGGGGWW....",
            ".....WWGGWW.....",
            "......WWWW......",
            ".......WW.......",
            "................",
            "................"
        ], palette: pal)
        let s1 = PixelSprite.fromGrid([
            ".......RR.......",
            "...P...GG...P...",
            "....P..WW..P....",
            ".R...G.WW.G...R.",
            "..G...WWWW...G..",
            "...W.WGGGGW.W...",
            "...WWWW..WWWW...",
            "RGGWW......WWGGR",
            "RGGWW......WWGGR",
            "...WWWW..WWWW...",
            "...W.WGGGGW.W...",
            "..G...WWWW...G..",
            ".R...G.WW.G...R.",
            "....P..WW..P....",
            "...P...GG...P...",
            ".......RR......."
        ], palette: pal)
        let s2 = PixelSprite.fromGrid([
            "..R....WW....R..",
            ".......GG.......",
            "P..............P",
            "..G..........G..",
            "....W......W....",
            ".......PP.......",
            "W..............W",
            "G..............G",
            "G..............G",
            "W..............W",
            ".......PP.......",
            "....W......W....",
            "..G..........G..",
            "P..............P",
            ".......GG.......",
            "..R....WW....R.."
        ], palette: pal)
        return [s0, s1, s2]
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

    // Dedicated self-contained pixel assets for `renderAppIcon(size:)`
    private static let iconQuestionBlockSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "H": NESPalette.brickHighlight,
            "G": NESPalette.marioSkin,
            "D": NESPalette.brickRed
        ]
        return PixelSprite.fromGrid([
            ".KKKKKKKKKKKKKKKK.",
            "KHHHHHHHHHHHHHHHHK",
            "KHGGGGGGGGGGGGGGDK",
            "KHGKKGGGGGGGGKKGDK",
            "KHGKKGGGHHHHGKKGDK",
            "KHGGGGGHHKKHHGGGDK",
            "KHGGGGGHHKGGHHGGDK",
            "KHGGGGGGGGGHHDGGDK",
            "KHGGGGGGGGHHDDGGDK",
            "KHGGGGGGGGHHDDGGDK",
            "KHGGGGGGGGDDDDGGDK",
            "KHGGGGGGGGHHGGGGDK",
            "KHGGGGGGGGHHDDGGDK",
            "KHGKKGGGGGDDDDKGDK",
            "KHGKKGGGGGGGGKKGDK",
            "KHGGGGGGGGGGGGGGDK",
            "KDDDDDDDDDDDDDDDDK",
            ".KKKKKKKKKKKKKKKK."
        ], palette: pal)
    }()

    private static let iconJumpingMarioSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "R": NESPalette.marioRed,
            "B": NESPalette.marioBrown,
            "S": NESPalette.marioSkin,
            "K": NESPalette.nightBlack
        ]
        return PixelSprite.fromGrid([
            ".............SSS",
            ".....RRRRR...SSS",
            "....RRRRRRRRRSS.",
            "....BBBSSBSKBBB.",
            "...BSBSSSBSKKBB.",
            "...BSBSSSSBBB...",
            "...BBSSSSBBBB...",
            ".....RRRRBRBB...",
            "..BBBRRRRBRRBBB.",
            ".SSBBBRRRRRRBB..",
            ".SS.BRSRRRRSR...",
            "....BRRRRRRRR...",
            "...BRRRRRRRRRBB.",
            "..BBRRR...RRRBB.",
            ".BBB.........BB.",
            ".BB............."
        ], palette: pal)
    }()

    private static let iconCoinSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "W": NESPalette.pureWhite,
            "G": NESPalette.marioSkin,
            "D": NESColor.hex(0xAC7C00)
        ]
        return PixelSprite.fromGrid([
            "..KKKK..",
            ".KWWWWK.",
            "KWGGGGDK",
            "KWGWKGDK",
            "KWGWKGDK",
            "KWGWKGDK",
            "KWGWKGDK",
            "KWGWKGDK",
            "KWGGGGDK",
            ".KGGGGK.",
            "..KKKK.."
        ], palette: pal)
    }()

    private static let iconSparkleSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "W": NESPalette.pureWhite,
            "G": NESPalette.marioSkin
        ]
        return PixelSprite.fromGrid([
            "..W..",
            "..G..",
            "WGWGW",
            "..G..",
            "..W.."
        ], palette: pal)
    }()

    private static let iconCloudSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "W": NESPalette.pureWhite,
            "C": NESColor.hex(0x3CBCFC)
        ]
        return PixelSprite.fromGrid([
            "......KKKKKK........",
            "....KKWWWWWWKK......",
            "...KWWWWWWWWWWKKK...",
            "..KWWWWKWWWKWWWWWK..",
            ".KWWWWWKWWWKWWWWWWK.",
            "KWWWWWWWWWWWWWWWWWWK",
            "KWCCCCWWWWWWWWCCCCWK",
            ".KKKKKKKKKKKKKKKKKK."
        ], palette: pal)
    }()

    private static let iconHillSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "G": NESPalette.pipeGreen,
            "L": NESPalette.pipeLightGreen
        ]
        return PixelSprite.fromGrid([
            ".........KKKK.........",
            ".......KKGGGGKK.......",
            "......KGGLLLLGGK......",
            ".....KGGGGGGGGGGK.....",
            "....KGGGKKGGKKGGGK....",
            "...KGGGGKKGGKKGGGGK...",
            "..KGGLLGGGGGGGGLLGGK..",
            ".KGGGGGGGGGGGGGGGGGGK.",
            "KGGGGGGGGLLGGGGGGGGGGK",
            "KGGLLGGGGGGGGGGGGLLGGK",
            "KGGGGGGGGGGGGGGGGGGGGK",
            "KKKKKKKKKKKKKKKKKKKKKK"
        ], palette: pal)
    }()

    private static let iconGroundBrickSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            "K": NESPalette.nightBlack,
            "H": NESPalette.brickHighlight,
            "B": NESPalette.brickRed
        ]
        return PixelSprite.fromGrid([
            "KHHHHHHKHHHHHHHH",
            "HBBBBBBKHBBBBBBK",
            "HBBBBBBKHBBBBBBK",
            "HBBBBBBKHBBBBBBK",
            "KBBBBBBKKBBBBBBK",
            "KKKKKKKKKKKKKKKK",
            "HHHHKHHHHHHHHKHH",
            "BBBBKHBBBBBBKHBB",
            "BBBBKHBBBBBBKHBB",
            "BBBBKKBBBBBBKKBB"
        ], palette: pal)
    }()

    private static func drawBevelFrame(_ art: inout FrameBuffer) {
        let gold = NESPalette.marioSkin
        let cream = NESPalette.brickHighlight
        let bronze = NESPalette.brickRed
        strokeRect(&art, x: 0, y: 0, w: 64, h: 64, color: bronze)
        strokeRect(&art, x: 1, y: 1, w: 62, h: 62, color: gold)
        fillRect(&art, x: 1, y: 1, w: 61, h: 1, color: cream)
        fillRect(&art, x: 1, y: 1, w: 1, h: 61, color: cream)
    }
}
