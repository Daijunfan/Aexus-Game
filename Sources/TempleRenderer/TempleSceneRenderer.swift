import Foundation
import CoreGraphics
import CoreText
import os
import TempleCore

// MARK: - M1 Exclusive Module: TempleSceneRenderer.swift
// Authentic Oslo Albet "Fireboy & Watergirl 1: The Forest Temple" Chamber Art & Mechanisms Renderer.
// Renders:
//   1. Deep dark-olive staggered ancient temple ashlar back-wall + frameless Roman golden wall inscriptions
//   2. Non-overlapping flickering bronze wall sconces & floating golden sanctuary dust motes
//   3. Stepped khaki-limestone exit portals with sliding stone door slabs & glowing red ♂ / cyan ♀ glyphs
//   4. Seamless warm golden-khaki foreground limestone labyrinth, 45°/26.57° ramps, exterior dark-ink contours,
//      45° bevelled pool troughs, and hand-crafted dark-outlined jungle flora (grass tufts, corner leaves, gnarly roots)
//   5. Dynamic dual-sine vermilion lava, crystal cyan water, and bubbling chartreuse-emerald mud pools
//   6. Silver-stone & enamel-core moving gates/bridges, golden-collar push buttons, boat-pedestal levers,
//      curved brass-and-iron floor turbine fans with airy wind ribbons, and 4-gold-clasp carved stone push blocks.
// Note: `world.gems` is rendered exclusively by `CharacterAndFXRenderer` to guarantee zero double-draw ghosting.

public enum TempleSceneRenderer {

    // MARK: - Thread-Safe 2x Retina Static Layer Cache

    private struct PoolRun: Sendable {
        let kind: TileKind
        let row: Int
        let startCol: Int
        let endCol: Int
        let hasLeftBevel: Bool
        let hasRightBevel: Bool
    }

    private struct OneWayRun: Sendable {
        let row: Int
        let startCol: Int
        let endCol: Int
    }

    private struct CachedChamberLayers: @unchecked Sendable {
        let levelID: Int
        let signature: UInt64
        let backWallImage: CGImage
        let foregroundStoneImage: CGImage
        let poolRuns: [PoolRun]
        let filteredTorches: [TorchSpec]
    }

    private static let cacheLock = OSAllocatedUnfairLock<CachedChamberLayers?>(initialState: nil)
    private static let srgbSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    private static let bakeScale: Int = 2

    public static func clearCache() {
        cacheLock.withLock { $0 = nil }
    }

    // MARK: - Public Chamber Entry Point

    public static func renderChamber(
        in ctx: CGContext,
        world: TempleWorld,
        animationTime: Double,
        alpha: Double
    ) {
        let level = world.level
        let cached = resolveCachedLayers(for: level)
        let fullRect = CGRect(
            x: 0.0,
            y: 0.0,
            width: TempleConstants.logicalWidth,
            height: TempleConstants.logicalHeight
        )

        // 1. Deep Dark-Olive Staggered Temple Brick Back-Wall + Frameless Golden Inscriptions
        ctx.draw(cached.backWallImage, in: fullRect)

        // 2. Subtle Floating Sanctuary Golden Dust Motes in Open Chambers
        renderAmbientTempleMotes(in: ctx, level: level, animationTime: animationTime)

        // 3. Flickering Ancient Bronze Wall Sconces (Filtered Away from Hints, Doors & Mechanisms)
        renderWallTorches(in: ctx, torches: cached.filteredTorches, animationTime: animationTime)

        // 4. Stepped Khaki-Limestone Exit Doors (Sliding Slab + Glowing Red ♂ / Cyan ♀ Glyphs)
        renderExitDoor(
            in: ctx,
            element: .fireboy,
            bottomCenter: level.fireDoor,
            openProgress: world.fireDoorOpenProgress,
            heroReadyAtDoor: world.fireboy.isAlive && world.fireboy.atMatchingDoor,
            vaultCategory: level.category,
            greenVaultUnlocked: world.allRequiredGreenGemsCollected,
            animationTime: animationTime
        )
        renderExitDoor(
            in: ctx,
            element: .watergirl,
            bottomCenter: level.waterDoor,
            openProgress: world.waterDoorOpenProgress,
            heroReadyAtDoor: world.watergirl.isAlive && world.watergirl.atMatchingDoor,
            vaultCategory: level.category,
            greenVaultUnlocked: world.allRequiredGreenGemsCollected,
            animationTime: animationTime
        )

        // 5. Airy Swirling Wind Ribbons & Breeze Motes in Active Wind Shafts
        renderWindZoneStreams(in: ctx, world: world, animationTime: animationTime)

        // 6. Dynamic Elemental Liquid Bodies & Wavy Meniscus Crests (Clipped Naturally by 45° Stone Bevels!)
        renderLiquidPools(
            in: ctx,
            poolRuns: cached.poolRuns,
            animationTime: animationTime
        )

        // 7. Baked 2x Retina Warm Golden-Khaki Foreground Limestone, Exterior Ink Contours & Jungle Flora
        ctx.draw(cached.foregroundStoneImage, in: fullRect)

        // 8. Post-Stone Pool Rim Glow, Sparks & Popping Toxic Mud Blisters
        renderLiquidPoolSurfaceFX(
            in: ctx,
            poolRuns: cached.poolRuns,
            animationTime: animationTime
        )

        // 9. Moving Bridges & Sliding Stone Gates (Visible in Wall Slots Matching steam_official_04 & FBWGL1!)
        renderMovingPlatforms(
            in: ctx,
            platforms: world.platforms,
            animationTime: animationTime,
            alpha: alpha
        )

        // 10. Interactive Floor Mechanisms (Golden-Collar Push Buttons, Boat-Pedestal Levers, Floor Turbines)
        renderPushButtons(in: ctx, buttons: world.buttons, animationTime: animationTime)
        renderLevers(in: ctx, levers: world.levers, animationTime: animationTime)
        renderWindZoneTurbines(in: ctx, world: world, animationTime: animationTime)

        // 11. Carved Silver-Gray Temple Stone Push Blocks with 4 Golden Corner Clasps
        renderPushCrates(in: ctx, crates: world.crates, alpha: alpha)
    }

    // MARK: - Palette & Deterministic Hash Helpers

    private struct MechanismPalette {
        let mainR: CGFloat, mainG: CGFloat, mainB: CGFloat
        let lightR: CGFloat, lightG: CGFloat, lightB: CGFloat
        let darkR: CGFloat, darkG: CGFloat, darkB: CGFloat
    }

    private static func palette(for color: MechanismColor) -> MechanismPalette {
        switch color {
        case .yellow:
            return MechanismPalette(
                mainR: 0.90, mainG: 0.76, mainB: 0.14,
                lightR: 1.00, lightG: 0.93, lightB: 0.48,
                darkR: 0.56, darkG: 0.44, darkB: 0.05
            )
        case .purple:
            return MechanismPalette(
                mainR: 0.70, mainG: 0.20, mainB: 0.84,
                lightR: 0.90, lightG: 0.54, lightB: 0.98,
                darkR: 0.38, darkG: 0.08, darkB: 0.48
            )
        case .red:
            return MechanismPalette(
                mainR: 0.88, mainG: 0.20, mainB: 0.16,
                lightR: 1.00, lightG: 0.54, lightB: 0.46,
                darkR: 0.48, darkG: 0.08, darkB: 0.06
            )
        case .blue:
            return MechanismPalette(
                mainR: 0.18, mainG: 0.56, mainB: 0.92,
                lightR: 0.56, lightG: 0.84, lightB: 1.00,
                darkR: 0.07, darkG: 0.28, darkB: 0.54
            )
        case .green:
            return MechanismPalette(
                mainR: 0.18, mainG: 0.78, mainB: 0.24,
                lightR: 0.56, lightG: 0.96, lightB: 0.54,
                darkR: 0.07, darkG: 0.42, darkB: 0.10
            )
        case .orange:
            return MechanismPalette(
                mainR: 0.94, mainG: 0.50, mainB: 0.12,
                lightR: 1.00, lightG: 0.78, lightB: 0.42,
                darkR: 0.54, darkG: 0.24, darkB: 0.04
            )
        case .cyan:
            return MechanismPalette(
                mainR: 0.16, mainG: 0.80, mainB: 0.86,
                lightR: 0.64, lightG: 0.98, lightB: 1.00,
                darkR: 0.06, darkG: 0.42, darkB: 0.48
            )
        case .white:
            return MechanismPalette(
                mainR: 0.88, mainG: 0.90, mainB: 0.86,
                lightR: 1.00, lightG: 1.00, lightB: 0.98,
                darkR: 0.52, darkG: 0.54, darkB: 0.50
            )
        }
    }

    @inline(__always)
    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(
            colorSpace: srgbSpace,
            components: [
                min(max(r, 0.0), 1.0),
                min(max(g, 0.0), 1.0),
                min(max(b, 0.0), 1.0),
                min(max(a, 0.0), 1.0)
            ]
        ) ?? CGColor(red: r, green: g, blue: b, alpha: a)
    }

    @inline(__always)
    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
        min(max(v, lo), hi)
    }

    @inline(__always)
    private static func fractPositive(_ x: Double) -> Double {
        let f = x - floor(x)
        return f < 0.0 ? f + 1.0 : f
    }

    @inline(__always)
    private static func hash2D(_ x: Int, _ y: Int, seed: UInt64 = 0x9E3779B97F4A7C15) -> UInt64 {
        var h = seed
        h ^= UInt64(bitPattern: Int64(x)) &* 0xBF58476D1CE4E5B9
        h = (h ^ (h >> 27)) &* 0x94D049BB133111EB
        h ^= UInt64(bitPattern: Int64(y)) &* 0xD6E8FEB86659FD93
        h = (h ^ (h >> 31)) &* 0x94D049BB133111EB
        return h ^ (h >> 32)
    }

    @inline(__always)
    private static func unitRand(_ x: Int, _ y: Int, seed: UInt64 = 0x517CC1B727220A95) -> Double {
        Double(hash2D(x, y, seed: seed) & 0xFFFF) / 65535.0
    }

    private static func computeSignature(for level: TempleLevelSpec) -> UInt64 {
        var h: UInt64 = 1469598103934665603 ^ UInt64(bitPattern: Int64(level.id))
        for t in level.tiles {
            h = (h ^ UInt64(t.rawValue)) &* 1099511628211
        }
        h ^= UInt64(bitPattern: Int64(Int(level.fireDoor.x * 10) ^ Int(level.waterDoor.x * 13)))
        h ^= UInt64(bitPattern: Int64(level.hints.count &* 977))
        for hint in level.hints {
            h = (h ^ UInt64(bitPattern: Int64(Int(hint.position.x) &* 31 &+ Int(hint.position.y)))) &* 1099511628211
            for b in hint.text.utf8 {
                h = (h ^ UInt64(b)) &* 1099511628211
            }
        }
        return h
    }

    // MARK: - Baking & Caching Pipeline

    private static func resolveCachedLayers(for level: TempleLevelSpec) -> CachedChamberLayers {
        let sig = computeSignature(for: level)
        if let existing = cacheLock.withLock({ $0 }),
           existing.levelID == level.id,
           existing.signature == sig {
            return existing
        }

        let pools = extractPoolRuns(for: level)
        let oneWays = extractOneWayRuns(for: level)
        let filteredTorches = resolveNonOverlappingTorches(for: level)
        let backImg = bakeBackWallImage(for: level)
        let fgImg = bakeForegroundStoneImage(for: level, oneWayRuns: oneWays)

        let built = CachedChamberLayers(
            levelID: level.id,
            signature: sig,
            backWallImage: backImg,
            foregroundStoneImage: fgImg,
            poolRuns: pools,
            filteredTorches: filteredTorches
        )
        cacheLock.withLock { $0 = built }
        return built
    }

    private static func makeBakeContext() -> CGContext? {
        let pw = Int(TempleConstants.logicalWidth) * bakeScale
        let ph = Int(TempleConstants.logicalHeight) * bakeScale
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let ctx = CGContext(
            data: nil,
            width: pw,
            height: ph,
            bitsPerComponent: 8,
            bytesPerRow: pw * 4,
            space: srgbSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }
        ctx.scaleBy(x: CGFloat(bakeScale), y: CGFloat(bakeScale))
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        return ctx
    }

    private static func fallbackBlankImage() -> CGImage {
        let ctx = CGContext(
            data: nil,
            width: 2,
            height: 2,
            bitsPerComponent: 8,
            bytesPerRow: 8,
            space: srgbSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return ctx.makeImage()!
    }

    private static func extractPoolRuns(for level: TempleLevelSpec) -> [PoolRun] {
        var runs: [PoolRun] = []
        for r in 0..<TempleConstants.gridRows {
            var c = 0
            while c < TempleConstants.gridCols {
                let kind = level.tile(col: c, row: r)
                guard kind.isPool else {
                    c += 1
                    continue
                }
                let startC = c
                while c + 1 < TempleConstants.gridCols && level.tile(col: c + 1, row: r) == kind {
                    c += 1
                }
                let endC = c
                let leftTile = level.tile(col: startC - 1, row: r)
                let rightTile = level.tile(col: endC + 1, row: r)
                let hasLeft = !leftTile.isPool && leftTile != .empty
                let hasRight = !rightTile.isPool && rightTile != .empty
                runs.append(
                    PoolRun(
                        kind: kind,
                        row: r,
                        startCol: startC,
                        endCol: endC,
                        hasLeftBevel: hasLeft,
                        hasRightBevel: hasRight
                    )
                )
                c += 1
            }
        }
        return runs
    }

    private static func extractOneWayRuns(for level: TempleLevelSpec) -> [OneWayRun] {
        var runs: [OneWayRun] = []
        for r in 0..<TempleConstants.gridRows {
            var c = 0
            while c < TempleConstants.gridCols {
                guard level.tile(col: c, row: r) == .oneWayPlatform else {
                    c += 1
                    continue
                }
                let startC = c
                while c + 1 < TempleConstants.gridCols && level.tile(col: c + 1, row: r) == .oneWayPlatform {
                    c += 1
                }
                runs.append(OneWayRun(row: r, startCol: startC, endCol: c))
                c += 1
            }
        }
        return runs
    }

    private static func resolveNonOverlappingTorches(for level: TempleLevelSpec) -> [TorchSpec] {
        let ts = TempleConstants.tileSize
        var result: [TorchSpec] = []

        func isClearWallSpot(_ pt: Vec2) -> Bool {
            guard pt.x > 56.0, pt.x < TempleConstants.logicalWidth - 56.0,
                  pt.y > 56.0, pt.y < TempleConstants.playfieldHeight - 56.0 else {
                return false
            }
            let col = Int(floor(pt.x / ts))
            let row = Int(floor(pt.y / ts))
            for dr in -1...1 {
                for dc in -1...1 {
                    let t = level.tile(col: col + dc, row: row + dr)
                    if t != .empty {
                        if dr == -1 && (t == .stone || t.isFloorSlope) {
                            continue
                        }
                        return false
                    }
                }
            }
            if abs(pt.x - level.fireDoor.x) < 58.0 && abs(pt.y - (level.fireDoor.y + 32.0)) < 62.0 {
                return false
            }
            if abs(pt.x - level.waterDoor.x) < 58.0 && abs(pt.y - (level.waterDoor.y + 32.0)) < 62.0 {
                return false
            }
            for hint in level.hints {
                if abs(pt.x - hint.position.x) < 128.0 && abs(pt.y - hint.position.y) < 42.0 {
                    return false
                }
            }
            for wz in level.windZones {
                if wz.rect.insetBy(dx: -18.0, dy: -18.0).contains(pt) {
                    return false
                }
            }
            for gem in level.gems {
                if pt.distance(to: gem.center) < 34.0 {
                    return false
                }
            }
            return true
        }

        for torch in level.torches where isClearWallSpot(torch.center) {
            result.append(torch)
        }
        return result
    }

    // MARK: - Layer 1: Baked Deep Dark-Olive Temple Back-Wall & Frameless Roman Inscriptions

    private static func bakeBackWallImage(for level: TempleLevelSpec) -> CGImage {
        guard let ctx = makeBakeContext() else { return fallbackBlankImage() }
        let w = TempleConstants.logicalWidth
        let h = TempleConstants.logicalHeight
        let seed = UInt64(bitPattern: Int64(level.id &* 1315423911))

        // Base deep olive-umbrage mortar bed (rich high-contrast shadow matching FBWGL1 & steam_official_01)
        ctx.setFillColor(srgb(0.082, 0.094, 0.034))
        ctx.fill(CGRect(x: 0.0, y: 0.0, width: w, height: h))

        // Staggered horizontal ancient stone ashlar courses (matching wikibooks_FBWGL1 & steam_official_01..04)
        let rowHeight = 32.0
        let totalRows = 29 // covers 0..928 (full 900 logical height)
        let mortarGap = 1.9

        for row in 0..<totalRows {
            let y0 = Double(row) * rowHeight
            let stagger = (row % 2 == 1) ? -32.0 : 0.0
            var xCursor = stagger
            var brickIdx = 0

            while xCursor < w {
                let jitter = (unitRand(brickIdx, row, seed: seed) - 0.5) * 10.0
                let nominalW = 64.0 + jitter
                let bx = max(0.0, xCursor + mortarGap * 0.5)
                let bw = min(w, xCursor + nominalW - mortarGap * 0.5) - bx
                let by = y0 + mortarGap * 0.5
                let bh = rowHeight - mortarGap

                if bw > 4.0 {
                    let tone = unitRand(brickIdx &+ 19, row &+ 7, seed: seed ^ 0xA5A5A5A5)
                    let warmShift = (unitRand(brickIdx &+ 53, row &+ 31, seed: seed) - 0.5) * 0.015
                    // Deep forest-olive temple back-wall brick (#2A2F14 .. #373D1B)
                    let rCol = CGFloat(0.165 + tone * 0.048 + warmShift)
                    let gCol = CGFloat(0.184 + tone * 0.052 + warmShift * 0.8)
                    let bCol = CGFloat(0.076 + tone * 0.028)

                    let brickRect = CGRect(x: bx, y: by, width: bw, height: bh)
                    ctx.setFillColor(srgb(rCol, gCol, bCol))
                    ctx.fill(brickRect)

                    // Subtle top & left carved bevel catchlight
                    ctx.setFillColor(srgb(rCol + 0.044, gCol + 0.048, bCol + 0.022, 0.40))
                    ctx.fill(CGRect(x: bx, y: by + bh - 1.3, width: bw, height: 1.3))
                    ctx.fill(CGRect(x: bx, y: by, width: 1.2, height: bh))

                    // Subtle bottom & right recessed shadow
                    ctx.setFillColor(srgb(max(0, rCol - 0.062), max(0, gCol - 0.068), max(0, bCol - 0.032), 0.58))
                    ctx.fill(CGRect(x: bx, y: by, width: bw, height: 1.4))
                    ctx.fill(CGRect(x: bx + bw - 1.3, y: by, width: 1.3, height: bh))

                    // Occasional weathered stone fracture line
                    if unitRand(brickIdx &+ 101, row &+ 43, seed: seed) < 0.14 && bw > 26.0 {
                        let cx = bx + bw * (0.28 + 0.44 * unitRand(brickIdx, row &+ 99, seed: seed))
                        let crack = CGMutablePath()
                        crack.move(to: CGPoint(x: cx, y: by + bh))
                        crack.addLine(to: CGPoint(x: cx + 3.2, y: by + bh * 0.56))
                        crack.addLine(to: CGPoint(x: cx - 1.6, y: by + bh * 0.24))
                        ctx.addPath(crack)
                        ctx.setStrokeColor(srgb(0.07, 0.08, 0.03, 0.56))
                        ctx.setLineWidth(0.95)
                        ctx.strokePath()
                    }
                }

                xCursor += nominalW
                brickIdx += 1
            }
        }

        // Seamless radial sanctuary depth glow in center + gentle corner vignette (startRadius: 0 = zero center ring!)
        ctx.saveGState()
        let glowColors = [
            srgb(0.52, 0.48, 0.22, 0.055),
            srgb(0.30, 0.30, 0.12, 0.020),
            srgb(0.04, 0.05, 0.01, 0.20)
        ] as CFArray
        if let radial = CGGradient(colorsSpace: srgbSpace, colors: glowColors, locations: [0.0, 0.56, 1.0]) {
            let center = CGPoint(x: w * 0.5, y: h * 0.5)
            ctx.drawRadialGradient(
                radial,
                startCenter: center,
                startRadius: 0.0,
                endCenter: center,
                endRadius: 790.0,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        // Authentic Frameless Roman Golden-Parchment Wall Inscriptions (`level.hints`)
        bakeWallInscriptions(in: ctx, level: level)

        return ctx.makeImage() ?? fallbackBlankImage()
    }

    private static func bakeWallInscriptions(in ctx: CGContext, level: TempleLevelSpec) {
        let hints = level.hints
        guard !hints.isEmpty else { return }
        let ts = TempleConstants.tileSize

        let fontPrimary = CTFontCreateWithName("Palatino-Bold" as CFString, 16.0, nil)
        let shadowColor = srgb(0.04, 0.05, 0.01, 0.97)
        let goldColor = srgb(0.902, 0.831, 0.510, 0.98) // #E6D482 warm parchment gold
        let glintColor = srgb(1.00, 0.96, 0.72, 0.46)

        for hint in hints {
            // Compute contiguous horizontal & vertical open back-wall clearance so ceilings/walls never clip letters
            let anchorCol = min(max(Int(floor(hint.position.x / ts)), 1), TempleConstants.gridCols - 2)
            let anchorRow = min(max(Int(floor(hint.position.y / ts)), 1), TempleConstants.gridRows - 2)
            var leftOpenCol = anchorCol
            while leftOpenCol > 1 && level.tile(col: leftOpenCol - 1, row: anchorRow) == .empty {
                leftOpenCol -= 1
            }
            var rightOpenCol = anchorCol
            while rightOpenCol < TempleConstants.gridCols - 2 && level.tile(col: rightOpenCol + 1, row: anchorRow) == .empty {
                rightOpenCol += 1
            }
            var botOpenRow = anchorRow
            while botOpenRow > 1 && level.tile(col: anchorCol, row: botOpenRow - 1) == .empty {
                botOpenRow -= 1
            }
            var topOpenRow = anchorRow
            while topOpenRow < TempleConstants.gridRows - 2 && level.tile(col: anchorCol, row: topOpenRow + 1) == .empty {
                topOpenRow += 1
            }
            let openMinY = Double(botOpenRow) * ts
            let openMaxY = Double(topOpenRow + 1) * ts
            let openVertH = openMaxY - openMinY

            let maxSingleLine = (openVertH < 46.0) ? 28 : 25
            let lines = wrapWallInscription(hint.text, maxSingleLineChars: maxSingleLine)
            let lineSpacing = 19.2
            let totalH = Double(lines.count - 1) * lineSpacing
            let halfBlockH = totalH * 0.5 + 8.5
            let safeCenterY: Double
            if openVertH >= halfBlockH * 2.0 + 4.0 {
                safeCenterY = clamp(hint.position.y, openMinY + halfBlockH + 2.0, openMaxY - halfBlockH - 2.0)
            } else {
                safeCenterY = (openMinY + openMaxY) * 0.5
            }

            let spanMinX = max(38.0, Double(leftOpenCol) * ts + 8.0)
            let spanMaxX = min(TempleConstants.logicalWidth - 38.0, Double(rightOpenCol + 1) * ts - 8.0)

            for (idx, rawLine) in lines.enumerated() {
                let displayText = rawLine.uppercased()
                let yBaseline = safeCenterY + totalH * 0.5 - Double(idx) * lineSpacing - 4.5

                let shadowAttrs: [NSAttributedString.Key: Any] = [
                    NSAttributedString.Key(kCTFontAttributeName as String): fontPrimary,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): shadowColor,
                    NSAttributedString.Key(kCTKernAttributeName as String): NSNumber(value: 0.85)
                ]
                let goldAttrs: [NSAttributedString.Key: Any] = [
                    NSAttributedString.Key(kCTFontAttributeName as String): fontPrimary,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): goldColor,
                    NSAttributedString.Key(kCTKernAttributeName as String): NSNumber(value: 0.85)
                ]
                let glintAttrs: [NSAttributedString.Key: Any] = [
                    NSAttributedString.Key(kCTFontAttributeName as String): fontPrimary,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): glintColor,
                    NSAttributedString.Key(kCTKernAttributeName as String): NSNumber(value: 0.85)
                ]

                let ctLineGold = CTLineCreateWithAttributedString(NSAttributedString(string: displayText, attributes: goldAttrs))
                let bounds = CTLineGetBoundsWithOptions(ctLineGold, .useOpticalBounds)
                let lineW = Double(bounds.width)
                let loX = (spanMaxX - spanMinX >= lineW) ? spanMinX : 38.0
                let hiX = (spanMaxX - spanMinX >= lineW) ? (spanMaxX - lineW) : (TempleConstants.logicalWidth - lineW - 38.0)
                let xOrigin = clamp(hint.position.x - lineW * 0.5, loX, max(loX, hiX))

                let ctLineShadow = CTLineCreateWithAttributedString(NSAttributedString(string: displayText, attributes: shadowAttrs))
                let ctLineGlint = CTLineCreateWithAttributedString(NSAttributedString(string: displayText, attributes: glintAttrs))

                ctx.saveGState()
                ctx.textMatrix = .identity

                // Crisp 4-way dark stone chiseled halo + deep drop-shadow for instant readability
                for (ox, oy) in [(-1.05, 0.0), (1.05, 0.0), (0.0, -1.05), (0.0, 1.05), (1.65, -1.75)] {
                    ctx.textPosition = CGPoint(x: xOrigin + ox, y: yBaseline + oy)
                    CTLineDraw(ctLineShadow, ctx)
                }

                // Subtle upper-left bevel catchlight
                ctx.textPosition = CGPoint(x: xOrigin - 0.65, y: yBaseline + 0.65)
                CTLineDraw(ctLineGlint, ctx)

                // Primary warm antique gold inscription
                ctx.textPosition = CGPoint(x: xOrigin, y: yBaseline)
                CTLineDraw(ctLineGold, ctx)

                ctx.restoreGState()
            }
        }
    }

    private static func wrapWallInscription(_ text: String, maxSingleLineChars: Int = 25) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains("\n") {
            return trimmed.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        if let dashRange = trimmed.range(of: " — ") {
            let left = String(trimmed[..<dashRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            let right = String(trimmed[dashRange.upperBound...]).trimmingCharacters(in: .whitespaces)
            if !left.isEmpty && !right.isEmpty {
                return [left, right]
            }
        }
        if trimmed.count <= maxSingleLineChars {
            return [trimmed]
        }
        let words = trimmed.split(separator: " ")
        guard words.count >= 4 else { return [trimmed] }
        let targetHalf = trimmed.count / 2
        var bestSplit = words.count / 2
        var running = 0
        var bestDist = Int.max
        for i in 1..<words.count {
            running += words[i - 1].count + (i > 1 ? 1 : 0)
            let dist = abs(running - targetHalf)
            if dist < bestDist {
                bestDist = dist
                bestSplit = i
            }
        }
        let line1 = words[..<bestSplit].joined(separator: " ")
        let line2 = words[bestSplit...].joined(separator: " ")
        return [line1, line2]
    }

    // MARK: - Layer 5: Baked Seamless Golden-Khaki Foreground Limestone & Jungle Flora

    private struct TileFootprint {
        var leftSpans: [(Double, Double)] = []
        var rightSpans: [(Double, Double)] = []
        var bottomSpans: [(Double, Double)] = []
        var topSpans: [(Double, Double)] = []
        var interiorContour: [(CGPoint, CGPoint)] = []
        var isSunlitSlopeOrFloor: Bool = false
    }

    private static let poolBedLocalY: Double = 13.5
    private static let poolBevelWidth: Double = 14.5

    private static func tileFootprint(
        level: TempleLevelSpec,
        col: Int,
        row: Int
    ) -> TileFootprint {
        guard col >= 0, col < TempleConstants.gridCols, row >= 0, row < TempleConstants.gridRows else {
            return TileFootprint(
                leftSpans: [(0, 32)],
                rightSpans: [(0, 32)],
                bottomSpans: [(0, 32)],
                topSpans: [(0, 32)]
            )
        }
        let kind = level.tile(col: col, row: row)
        let ts = TempleConstants.tileSize

        switch kind {
        case .empty, .oneWayPlatform:
            return TileFootprint()

        case .stone:
            return TileFootprint(
                leftSpans: [(0, ts)],
                rightSpans: [(0, ts)],
                bottomSpans: [(0, ts)],
                topSpans: [(0, ts)],
                interiorContour: [],
                isSunlitSlopeOrFloor: level.tile(col: col, row: row + 1) == .empty
            )

        case .slopeUpRight:
            return TileFootprint(
                leftSpans: [],
                rightSpans: [(0, ts)],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: 0), CGPoint(x: ts, y: ts))],
                isSunlitSlopeOrFloor: true
            )

        case .slopeUpLeft:
            return TileFootprint(
                leftSpans: [(0, ts)],
                rightSpans: [],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: ts), CGPoint(x: ts, y: 0))],
                isSunlitSlopeOrFloor: true
            )

        case .halfSlopeUpRightLow:
            return TileFootprint(
                leftSpans: [],
                rightSpans: [(0, 16.0)],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: 0), CGPoint(x: ts, y: 16.0))],
                isSunlitSlopeOrFloor: true
            )

        case .halfSlopeUpRightHigh:
            return TileFootprint(
                leftSpans: [(0, 16.0)],
                rightSpans: [(0, ts)],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: 16.0), CGPoint(x: ts, y: ts))],
                isSunlitSlopeOrFloor: true
            )

        case .halfSlopeUpLeftLow:
            return TileFootprint(
                leftSpans: [(0, 16.0)],
                rightSpans: [],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: 16.0), CGPoint(x: ts, y: 0))],
                isSunlitSlopeOrFloor: true
            )

        case .halfSlopeUpLeftHigh:
            return TileFootprint(
                leftSpans: [(0, ts)],
                rightSpans: [(0, 16.0)],
                bottomSpans: [(0, ts)],
                topSpans: [],
                interiorContour: [(CGPoint(x: 0, y: ts), CGPoint(x: ts, y: 16.0))],
                isSunlitSlopeOrFloor: true
            )

        case .ceilingBevelLeft:
            return TileFootprint(
                leftSpans: [(0, ts)],
                rightSpans: [],
                bottomSpans: [],
                topSpans: [(0, ts)],
                interiorContour: [(CGPoint(x: 0, y: 0), CGPoint(x: ts, y: ts))],
                isSunlitSlopeOrFloor: false
            )

        case .ceilingBevelRight:
            return TileFootprint(
                leftSpans: [],
                rightSpans: [(0, ts)],
                bottomSpans: [],
                topSpans: [(0, ts)],
                interiorContour: [(CGPoint(x: 0, y: ts), CGPoint(x: ts, y: 0))],
                isSunlitSlopeOrFloor: false
            )

        case .firePool, .waterPool, .greenGooPool:
            let leftNeighbor = level.tile(col: col - 1, row: row)
            let rightNeighbor = level.tile(col: col + 1, row: row)
            let hasLeftBevel = (leftNeighbor != kind) && (leftNeighbor != .empty)
            let hasRightBevel = (rightNeighbor != kind) && (rightNeighbor != .empty)

            var contours: [(CGPoint, CGPoint)] = []
            let bedStartX = hasLeftBevel ? poolBevelWidth : 0.0
            let bedEndX = hasRightBevel ? (ts - poolBevelWidth) : ts
            if hasLeftBevel {
                contours.append((CGPoint(x: 0.0, y: ts), CGPoint(x: poolBevelWidth, y: poolBedLocalY)))
            }
            contours.append((CGPoint(x: bedStartX, y: poolBedLocalY), CGPoint(x: bedEndX, y: poolBedLocalY)))
            if hasRightBevel {
                contours.append((CGPoint(x: ts - poolBevelWidth, y: poolBedLocalY), CGPoint(x: ts, y: ts)))
            }

            return TileFootprint(
                leftSpans: [(0.0, hasLeftBevel ? ts : poolBedLocalY)],
                rightSpans: [(0.0, hasRightBevel ? ts : poolBedLocalY)],
                bottomSpans: [(0.0, ts)],
                topSpans: [],
                interiorContour: contours,
                isSunlitSlopeOrFloor: false
            )
        }
    }

    private static func addTilePolygon(
        to path: CGMutablePath,
        level: TempleLevelSpec,
        col: Int,
        row: Int
    ) {
        let kind = level.tile(col: col, row: row)
        let ts = TempleConstants.tileSize
        let x0 = Double(col) * ts
        let y0 = Double(row) * ts
        let topCrownExtra = (row == TempleConstants.gridRows - 1) ? 4.5 : 0.0

        switch kind {
        case .empty, .oneWayPlatform:
            return

        case .stone:
            path.addRect(CGRect(x: x0, y: y0, width: ts, height: ts + topCrownExtra))

        case .slopeUpRight:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + ts))
            path.closeSubpath()

        case .slopeUpLeft:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0, y: y0 + ts))
            path.closeSubpath()

        case .halfSlopeUpRightLow:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + 16.0))
            path.closeSubpath()

        case .halfSlopeUpRightHigh:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + ts))
            path.addLine(to: CGPoint(x: x0, y: y0 + 16.0))
            path.closeSubpath()

        case .halfSlopeUpLeftLow:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0, y: y0 + 16.0))
            path.closeSubpath()

        case .halfSlopeUpLeftHigh:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + 16.0))
            path.addLine(to: CGPoint(x: x0, y: y0 + ts))
            path.closeSubpath()

        case .ceilingBevelLeft:
            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0, y: y0 + ts + topCrownExtra))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + ts + topCrownExtra))
            path.closeSubpath()

        case .ceilingBevelRight:
            path.move(to: CGPoint(x: x0, y: y0 + ts + topCrownExtra))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0 + ts + topCrownExtra))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            path.closeSubpath()

        case .firePool, .waterPool, .greenGooPool:
            let leftNeighbor = level.tile(col: col - 1, row: row)
            let rightNeighbor = level.tile(col: col + 1, row: row)
            let hasLeftBevel = (leftNeighbor != kind) && (leftNeighbor != .empty)
            let hasRightBevel = (rightNeighbor != kind) && (rightNeighbor != .empty)

            path.move(to: CGPoint(x: x0, y: y0))
            path.addLine(to: CGPoint(x: x0 + ts, y: y0))
            if hasRightBevel {
                path.addLine(to: CGPoint(x: x0 + ts, y: y0 + ts))
                path.addLine(to: CGPoint(x: x0 + ts - poolBevelWidth, y: y0 + poolBedLocalY))
            } else {
                path.addLine(to: CGPoint(x: x0 + ts, y: y0 + poolBedLocalY))
            }
            if hasLeftBevel {
                path.addLine(to: CGPoint(x: x0 + poolBevelWidth, y: y0 + poolBedLocalY))
                path.addLine(to: CGPoint(x: x0, y: y0 + ts))
            } else {
                path.addLine(to: CGPoint(x: x0, y: y0 + poolBedLocalY))
            }
            path.closeSubpath()
        }
    }

    private static func subtractSpans(
        _ source: [(Double, Double)],
        minus cover: [(Double, Double)]
    ) -> [(Double, Double)] {
        var current = source
        for (cLo, cHi) in cover where cHi > cLo {
            var next: [(Double, Double)] = []
            for (sLo, sHi) in current where sHi > sLo {
                if cHi <= sLo + 0.01 || cLo >= sHi - 0.01 {
                    next.append((sLo, sHi))
                } else {
                    if cLo > sLo + 0.05 {
                        next.append((sLo, cLo))
                    }
                    if cHi < sHi - 0.05 {
                        next.append((cHi, sHi))
                    }
                }
            }
            current = next
        }
        return current
    }

    private static func bakeForegroundStoneImage(
        for level: TempleLevelSpec,
        oneWayRuns: [OneWayRun]
    ) -> CGImage {
        guard let ctx = makeBakeContext() else { return fallbackBlankImage() }
        let ts = TempleConstants.tileSize
        let w = TempleConstants.logicalWidth
        let h = TempleConstants.logicalHeight
        let seed = UInt64(bitPattern: Int64(level.id &* 2654435761))

        // 1. Build unified monolithic stone silhouette path
        let stoneUnionPath = CGMutablePath()
        for r in 0..<TempleConstants.gridRows {
            for c in 0..<TempleConstants.gridCols {
                addTilePolygon(to: stoneUnionPath, level: level, col: c, row: r)
            }
        }

        // 2. Build exact exterior contour & inner chamfer paths
        let exteriorInkPath = CGMutablePath()
        let sunlitRimPath = CGMutablePath()
        let undersideShadowPath = CGMutablePath()

        for r in 0..<TempleConstants.gridRows {
            for c in 0..<TempleConstants.gridCols {
                let fp = tileFootprint(level: level, col: c, row: r)
                let x0 = Double(c) * ts
                let y0 = Double(r) * ts

                let leftNeighbor = tileFootprint(level: level, col: c - 1, row: r)
                let rightNeighbor = tileFootprint(level: level, col: c + 1, row: r)
                let bottomNeighbor = tileFootprint(level: level, col: c, row: r - 1)
                let topNeighbor = tileFootprint(level: level, col: c, row: r + 1)

                for (lo, hi) in subtractSpans(fp.leftSpans, minus: leftNeighbor.rightSpans) {
                    exteriorInkPath.move(to: CGPoint(x: x0, y: y0 + lo))
                    exteriorInkPath.addLine(to: CGPoint(x: x0, y: y0 + hi))
                    sunlitRimPath.move(to: CGPoint(x: x0 + 1.4, y: y0 + lo))
                    sunlitRimPath.addLine(to: CGPoint(x: x0 + 1.4, y: y0 + hi))
                }
                for (lo, hi) in subtractSpans(fp.rightSpans, minus: rightNeighbor.leftSpans) {
                    exteriorInkPath.move(to: CGPoint(x: x0 + ts, y: y0 + lo))
                    exteriorInkPath.addLine(to: CGPoint(x: x0 + ts, y: y0 + hi))
                    undersideShadowPath.move(to: CGPoint(x: x0 + ts - 1.5, y: y0 + lo))
                    undersideShadowPath.addLine(to: CGPoint(x: x0 + ts - 1.5, y: y0 + hi))
                }
                for (lo, hi) in subtractSpans(fp.bottomSpans, minus: bottomNeighbor.topSpans) {
                    exteriorInkPath.move(to: CGPoint(x: x0 + lo, y: y0))
                    exteriorInkPath.addLine(to: CGPoint(x: x0 + hi, y: y0))
                    undersideShadowPath.move(to: CGPoint(x: x0 + lo, y: y0 + 1.8))
                    undersideShadowPath.addLine(to: CGPoint(x: x0 + hi, y: y0 + 1.8))
                }
                if r < TempleConstants.gridRows - 1 {
                    for (lo, hi) in subtractSpans(fp.topSpans, minus: topNeighbor.bottomSpans) {
                        exteriorInkPath.move(to: CGPoint(x: x0 + lo, y: y0 + ts))
                        exteriorInkPath.addLine(to: CGPoint(x: x0 + hi, y: y0 + ts))
                        sunlitRimPath.move(to: CGPoint(x: x0 + lo, y: y0 + ts - 1.7))
                        sunlitRimPath.addLine(to: CGPoint(x: x0 + hi, y: y0 + ts - 1.7))
                    }
                }
                for (pA, pB) in fp.interiorContour {
                    let gA = CGPoint(x: x0 + pA.x, y: y0 + pA.y)
                    let gB = CGPoint(x: x0 + pB.x, y: y0 + pB.y)
                    exteriorInkPath.move(to: gA)
                    exteriorInkPath.addLine(to: gB)
                    if fp.isSunlitSlopeOrFloor {
                        sunlitRimPath.move(to: CGPoint(x: gA.x, y: gA.y - 1.7))
                        sunlitRimPath.addLine(to: CGPoint(x: gB.x, y: gB.y - 1.7))
                    } else {
                        undersideShadowPath.move(to: CGPoint(x: gA.x, y: gA.y + 1.5))
                        undersideShadowPath.addLine(to: CGPoint(x: gB.x, y: gB.y + 1.5))
                    }
                }
            }
        }

        // 3. Paint clipped monolithic warm golden-khaki ancient temple limestone (#837B4C)
        ctx.saveGState()
        ctx.addPath(stoneUnionPath)
        ctx.clip()

        // Base warm sandy-olive limestone fill
        ctx.setFillColor(srgb(0.518, 0.484, 0.298))
        ctx.fill(CGRect(x: 0.0, y: 0.0, width: w, height: h))

        // Crisp staggered 22x48pt ancient carved temple ashlar stone blocks (matching FBWGL1 & steam_official_01!)
        let blockH = 22.0
        for row in 0..<42 {
            let y0 = Double(row) * blockH
            let stagger = (row % 2 == 1) ? -24.0 : 0.0
            var xCursor = stagger
            var bIdx = 0

            while xCursor < w {
                let jitter = (unitRand(bIdx &+ 7, row &+ 3, seed: seed) - 0.5) * 10.0
                let bw = 48.0 + jitter
                let bx = xCursor
                let tone = (unitRand(bIdx &+ 41, row &+ 19, seed: seed ^ 0x55AA55AA) - 0.5) * 0.052
                let rC = CGFloat(0.516 + tone)
                let gC = CGFloat(0.482 + tone * 0.94)
                let bC = CGFloat(0.294 + tone * 0.68)

                ctx.setFillColor(srgb(rC, gC, bC))
                ctx.fill(CGRect(x: bx, y: y0, width: bw, height: blockH))

                // Carved top-left limestone catchlight & subtle bottom-right bevel
                ctx.setFillColor(srgb(0.635, 0.596, 0.386, 0.40))
                ctx.fill(CGRect(x: bx + 1.0, y: y0 + blockH - 1.25, width: max(0, bw - 2.0), height: 1.25))
                ctx.fill(CGRect(x: bx + 0.8, y: y0 + 1.0, width: 1.1, height: max(0, blockH - 2.0)))

                ctx.setFillColor(srgb(0.380, 0.352, 0.204, 0.36))
                ctx.fill(CGRect(x: bx + 1.0, y: y0 + 0.8, width: max(0, bw - 2.0), height: 1.15))

                // Authentic dark olive-umber mortar joint line
                ctx.setStrokeColor(srgb(0.295, 0.272, 0.148, 0.72))
                ctx.setLineWidth(1.25)
                ctx.stroke(CGRect(x: bx, y: y0, width: bw, height: blockH))

                // Occasional fine carved temple stone crack
                if unitRand(bIdx &+ 211, row &+ 73, seed: seed) < 0.075 && bw > 28.0 {
                    let cx = bx + bw * 0.45
                    let crack = CGMutablePath()
                    crack.move(to: CGPoint(x: cx, y: y0 + blockH))
                    crack.addLine(to: CGPoint(x: cx + 2.4, y: y0 + blockH * 0.54))
                    crack.addLine(to: CGPoint(x: cx - 1.3, y: y0 + blockH * 0.20))
                    ctx.addPath(crack)
                    ctx.setStrokeColor(srgb(0.26, 0.24, 0.12, 0.56))
                    ctx.setLineWidth(0.95)
                    ctx.strokePath()
                }

                xCursor += bw
                bIdx += 1
            }
        }

        // Inner bevel catchlights & underside depth chamfers (strictly clipped inside stone!)
        ctx.addPath(sunlitRimPath)
        ctx.setStrokeColor(srgb(0.64, 0.60, 0.39, 0.58))
        ctx.setLineWidth(2.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(undersideShadowPath)
        ctx.setStrokeColor(srgb(0.33, 0.31, 0.17, 0.58))
        ctx.setLineWidth(2.8)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.restoreGState()

        // 4. Crisp Bold Dark-Umber Exterior Silhouette Contour (Only on Exposed Stone Boundaries!)
        ctx.saveGState()
        ctx.addPath(exteriorInkPath)
        ctx.setStrokeColor(srgb(0.075, 0.070, 0.025, 0.96))
        ctx.setLineWidth(2.25)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Outer sanctuary frame border
        ctx.setStrokeColor(srgb(0.06, 0.06, 0.02, 0.98))
        ctx.setLineWidth(3.0)
        ctx.stroke(CGRect(x: 1.5, y: 1.5, width: w - 3.0, height: h - 3.0))
        ctx.restoreGState()

        // 5. Sculpted Cantilever Stone Slabs for Any Remaining `.oneWayPlatform` Runs
        bakeOneWayStoneCantilevers(in: ctx, runs: oneWayRuns)

        // 6. Authentic Sparse Hand-Crafted Temple Flora (Grass Tufts, Corner Leaves, Gnarly Shrubs, Corner Vines)
        bakeAuthenticTempleFlora(in: ctx, level: level, seed: seed)

        return ctx.makeImage() ?? fallbackBlankImage()
    }

    private static func bakeOneWayStoneCantilevers(in ctx: CGContext, runs: [OneWayRun]) {
        guard !runs.isEmpty else { return }
        let ts = TempleConstants.tileSize
        for run in runs {
            let x0 = Double(run.startCol) * ts
            let width = Double(run.endCol - run.startCol + 1) * ts
            let topY = Double(run.row + 1) * ts
            let slabH = 8.5
            let rect = CGRect(x: x0, y: topY - slabH, width: width, height: slabH)

            ctx.saveGState()
            ctx.setFillColor(srgb(0.55, 0.51, 0.32))
            ctx.fill(rect)
            ctx.setFillColor(srgb(0.65, 0.61, 0.40, 0.72))
            ctx.fill(CGRect(x: x0 + 1.0, y: topY - 2.2, width: width - 2.0, height: 2.0))
            ctx.setFillColor(srgb(0.36, 0.33, 0.19, 0.80))
            ctx.fill(CGRect(x: x0 + 1.0, y: topY - slabH, width: width - 2.0, height: 2.2))

            ctx.setStrokeColor(srgb(0.08, 0.07, 0.03, 0.95))
            ctx.setLineWidth(1.9)
            ctx.stroke(rect)
            ctx.restoreGState()
        }
    }

    // MARK: - Authentic Dark-Outlined Botanical Details (Matching wikibooks_FBWGL1 & steam_official_01..04)

    private static func bakeAuthenticTempleFlora(
        in ctx: CGContext,
        level: TempleLevelSpec,
        seed: UInt64
    ) {
        let ts = TempleConstants.tileSize
        let doorSafeX1 = level.fireDoor.x
        let doorSafeY1 = level.fireDoor.y
        let doorSafeX2 = level.waterDoor.x
        let doorSafeY2 = level.waterDoor.y

        func nearInteractiveSpot(_ x: Double, _ y: Double) -> Bool {
            if abs(x - doorSafeX1) < 34.0 && abs(y - doorSafeY1) < 36.0 { return true }
            if abs(x - doorSafeX2) < 34.0 && abs(y - doorSafeY2) < 36.0 { return true }
            for btn in level.buttons where abs(x - btn.basePosition.x) < 26.0 && abs(y - btn.basePosition.y) < 20.0 {
                return true
            }
            for lev in level.levers where abs(x - lev.basePosition.x) < 26.0 && abs(y - lev.basePosition.y) < 20.0 {
                return true
            }
            for wz in level.windZones where abs(y - wz.rect.minY) < 16.0 && x >= wz.rect.minX - 10.0 && x <= wz.rect.maxX + 10.0 {
                return true
            }
            return false
        }

        for r in 0..<(TempleConstants.gridRows - 1) {
            for c in 1..<(TempleConstants.gridCols - 1) {
                let here = level.tile(col: c, row: r)
                let above = level.tile(col: c, row: r + 1)
                let x0 = Double(c) * ts
                let yTop = Double(r + 1) * ts

                // A. Floor-top botanical accents on exposed `.stone` ledges
                if here == .stone && above == .empty {
                    let leftAbove = level.tile(col: c - 1, row: r + 1)
                    let rightAbove = level.tile(col: c + 1, row: r + 1)
                    let leftHere = level.tile(col: c - 1, row: r)
                    let rightHere = level.tile(col: c + 1, row: r)

                    let isWallCornerLeft = (leftAbove == .stone)
                    let isWallCornerRight = (rightAbove == .stone)
                    let isPoolRim = leftHere.isPool || rightHere.isPool
                    let isLedgeDrop = (leftHere == .empty || rightHere == .empty)
                    let roll = unitRand(c, r, seed: seed ^ 0x13579BDF)

                    if (isWallCornerLeft || isWallCornerRight) && roll < 0.68 {
                        let gx = isWallCornerLeft ? (x0 + 5.0) : (x0 + ts - 5.0)
                        if !nearInteractiveSpot(gx, yTop) {
                            drawLeafCluster(
                                in: ctx,
                                x: gx,
                                y: yTop - 0.8,
                                flipX: isWallCornerRight,
                                scale: 1.08 + 0.26 * unitRand(c &+ 3, r, seed: seed)
                            )
                        }
                    } else if (isPoolRim || isLedgeDrop) && roll < 0.56 {
                        let gx = leftHere.isPool || leftHere == .empty ? (x0 + 7.5) : (x0 + ts - 7.5)
                        if !nearInteractiveSpot(gx, yTop) {
                            drawGrassTuft(
                                in: ctx,
                                x: gx,
                                y: yTop - 0.6,
                                leanSign: (leftHere.isPool || leftHere == .empty) ? -1.0 : 1.0,
                                scale: 1.05 + 0.26 * unitRand(c &+ 11, r, seed: seed)
                            )
                        }
                    } else if roll < 0.145 {
                        let gx = x0 + 16.0
                        if !nearInteractiveSpot(gx, yTop) {
                            let motifPick = unitRand(c &+ 29, r &+ 5, seed: seed)
                            if motifPick < 0.38 {
                                drawGnarledTwigShrub(in: ctx, x: gx, y: yTop - 0.5, scale: 1.06 + 0.18 * unitRand(c, r &+ 9, seed: seed))
                            } else if motifPick < 0.72 {
                                drawDrapedLedgeLeaves(in: ctx, x: gx, y: yTop - 0.5, scale: 1.04 + 0.20 * unitRand(c &+ 7, r, seed: seed))
                            } else {
                                drawGrassTuft(in: ctx, x: gx, y: yTop - 0.6, leanSign: 0.25, scale: 1.02)
                            }
                        }
                    }
                }

                // B. Ceiling-corner hanging sage-green root/vine clusters (sparse & authentic like steam_official_04)
                if r >= 3 && here == .stone && level.tile(col: c, row: r - 1) == .empty {
                    let leftBelow = level.tile(col: c - 1, row: r - 1)
                    let rightBelow = level.tile(col: c + 1, row: r - 1)
                    let isCeilingCorner = (leftBelow == .stone || rightBelow == .stone)
                    let rollCeil = unitRand(c &+ 61, r &+ 17, seed: seed ^ 0x2468ACE0)

                    if (isCeilingCorner && rollCeil < 0.34) || (!isCeilingCorner && rollCeil < 0.035) {
                        let vx = x0 + (leftBelow == .stone ? 8.0 : (rightBelow == .stone ? ts - 8.0 : 16.0))
                        let vy = Double(r) * ts
                        // Ensure at least 2 tiles of open air beneath
                        if level.tile(col: c, row: max(0, r - 2)) == .empty {
                            drawCeilingRootStrands(
                                in: ctx,
                                x: vx,
                                y: vy + 0.5,
                                seedVal: unitRand(c &+ 97, r, seed: seed)
                            )
                        }
                    }
                }
            }
        }
    }

    private static func drawGrassTuft(
        in ctx: CGContext,
        x: Double,
        y: Double,
        leanSign: Double,
        scale: Double
    ) {
        let ink = srgb(0.04, 0.09, 0.02, 0.97)
        let blades: [(dx: Double, tipX: Double, h: Double, bright: Bool)] = [
            (-3.4, -8.8 + leanSign * 2.4, 12.2, false),
            (0.0, leanSign * 3.4, 16.0, true),
            (3.2, 8.4 + leanSign * 2.4, 11.4, false)
        ]

        ctx.saveGState()
        for b in blades {
            let sx = x + b.dx * scale
            let tx = x + b.tipX * scale
            let ty = y + b.h * scale
            let p = CGMutablePath()
            p.move(to: CGPoint(x: sx - 2.5 * scale, y: y))
            p.addQuadCurve(
                to: CGPoint(x: tx, y: ty),
                control: CGPoint(x: (sx + tx) * 0.5 - 1.9 * scale, y: y + b.h * 0.62 * scale)
            )
            p.addQuadCurve(
                to: CGPoint(x: sx + 2.5 * scale, y: y),
                control: CGPoint(x: (sx + tx) * 0.5 + 1.9 * scale, y: y + b.h * 0.50 * scale)
            )
            p.closeSubpath()

            ctx.addPath(p)
            ctx.setFillColor(b.bright ? srgb(0.18, 0.78, 0.14) : srgb(0.08, 0.56, 0.09))
            ctx.fillPath()
            ctx.addPath(p)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.50)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawLeafCluster(
        in ctx: CGContext,
        x: Double,
        y: Double,
        flipX: Bool,
        scale: Double
    ) {
        let ink = srgb(0.04, 0.09, 0.02, 0.97)
        let dir = flipX ? -1.0 : 1.0
        let leaves: [(ang: Double, len: Double, wid: Double, bright: Bool)] = [
            (0.26, 13.0, 4.8, false),
            (0.84, 14.8, 5.5, true),
            (1.36, 11.6, 4.5, false)
        ]

        ctx.saveGState()
        for lf in leaves {
            let dx = cos(lf.ang) * lf.len * scale * dir
            let dy = sin(lf.ang) * lf.len * scale
            let nx = -sin(lf.ang) * lf.wid * scale * dir
            let ny = cos(lf.ang) * lf.wid * scale

            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: y))
            p.addQuadCurve(
                to: CGPoint(x: x + dx, y: y + dy),
                control: CGPoint(x: x + dx * 0.52 + nx, y: y + dy * 0.52 + ny)
            )
            p.addQuadCurve(
                to: CGPoint(x: x, y: y),
                control: CGPoint(x: x + dx * 0.52 - nx, y: y + dy * 0.52 - ny)
            )
            p.closeSubpath()

            ctx.addPath(p)
            ctx.setFillColor(lf.bright ? srgb(0.20, 0.79, 0.15) : srgb(0.09, 0.56, 0.10))
            ctx.fillPath()
            ctx.addPath(p)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.50)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawDrapedLedgeLeaves(
        in ctx: CGContext,
        x: Double,
        y: Double,
        scale: Double
    ) {
        let ink = srgb(0.04, 0.09, 0.02, 0.97)
        // Overhanging emerald leaf cluster hugging and drooping slightly below stone rim (authentic FBWGL1 motif!)
        let lobes: [(dx: Double, dy: Double, wid: Double, bright: Bool)] = [
            (-9.5, -5.2, 4.2, false),
            (8.8, -4.6, 4.0, false),
            (-1.2, -8.2, 4.8, true),
            (3.6, 4.8, 3.6, true)
        ]
        ctx.saveGState()
        for lb in lobes {
            let dx = lb.dx * scale
            let dy = lb.dy * scale
            let len = max(1.0, hypot(dx, dy))
            let nx = (-dy / len) * lb.wid * scale
            let ny = (dx / len) * lb.wid * scale

            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: y + 0.8))
            p.addQuadCurve(
                to: CGPoint(x: x + dx, y: y + dy),
                control: CGPoint(x: x + dx * 0.52 + nx, y: y + dy * 0.52 + ny)
            )
            p.addQuadCurve(
                to: CGPoint(x: x, y: y + 0.8),
                control: CGPoint(x: x + dx * 0.52 - nx, y: y + dy * 0.52 - ny)
            )
            p.closeSubpath()

            ctx.addPath(p)
            ctx.setFillColor(lb.bright ? srgb(0.20, 0.79, 0.15) : srgb(0.09, 0.55, 0.10))
            ctx.fillPath()
            ctx.addPath(p)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.45)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private static func drawGnarledTwigShrub(
        in ctx: CGContext,
        x: Double,
        y: Double,
        scale: Double
    ) {
        ctx.saveGState()
        let p = CGMutablePath()
        // Trunk & 4 gnarled woody branches (matching iconic dark root shrubs in wikibooks_FBWGL1 & steam_official_01)
        p.move(to: CGPoint(x: x, y: y))
        p.addQuadCurve(
            to: CGPoint(x: x + 3.8 * scale, y: y + 18.2 * scale),
            control: CGPoint(x: x - 2.0 * scale, y: y + 9.2 * scale)
        )
        p.move(to: CGPoint(x: x + 0.2 * scale, y: y + 5.6 * scale))
        p.addQuadCurve(
            to: CGPoint(x: x - 9.2 * scale, y: y + 13.8 * scale),
            control: CGPoint(x: x - 4.8 * scale, y: y + 7.6 * scale)
        )
        p.move(to: CGPoint(x: x + 1.4 * scale, y: y + 9.5 * scale))
        p.addQuadCurve(
            to: CGPoint(x: x + 9.8 * scale, y: y + 15.2 * scale),
            control: CGPoint(x: x + 6.2 * scale, y: y + 10.4 * scale)
        )
        p.move(to: CGPoint(x: x - 3.6 * scale, y: y + 9.4 * scale))
        p.addLine(to: CGPoint(x: x - 4.8 * scale, y: y + 15.0 * scale))

        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.07, 0.06, 0.02, 0.97))
        ctx.setLineWidth(4.0)
        ctx.setLineCap(.round)
        ctx.strokePath()

        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.34, 0.28, 0.14, 0.96))
        ctx.setLineWidth(1.9)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawCeilingRootStrands(
        in ctx: CGContext,
        x: Double,
        y: Double,
        seedVal: Double
    ) {
        ctx.saveGState()
        let ink = srgb(0.08, 0.12, 0.05, 0.92)
        let sageFill = srgb(0.42, 0.56, 0.36, 0.94)
        let strands: [(dx: Double, len: Double, sway: Double)] = [
            (-4.2, 18.0 + seedVal * 8.0, -2.5),
            (-0.6, 27.0 + seedVal * 11.0, 2.2),
            (3.4, 15.0 + seedVal * 6.0, 2.8)
        ]

        for s in strands {
            let sx = x + s.dx
            let p = CGMutablePath()
            p.move(to: CGPoint(x: sx - 1.6, y: y))
            p.addQuadCurve(
                to: CGPoint(x: sx + s.sway, y: y - s.len),
                control: CGPoint(x: sx + s.sway * 0.4 - 1.4, y: y - s.len * 0.55)
            )
            p.addQuadCurve(
                to: CGPoint(x: sx + 1.6, y: y),
                control: CGPoint(x: sx + s.sway * 0.4 + 1.4, y: y - s.len * 0.48)
            )
            p.closeSubpath()

            ctx.addPath(p)
            ctx.setFillColor(sageFill)
            ctx.fillPath()
            ctx.addPath(p)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.15)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    // MARK: - Layer 2: Ambient Temple Dust Motes & Bronze Wall Sconces

    private static func renderAmbientTempleMotes(
        in ctx: CGContext,
        level: TempleLevelSpec,
        animationTime: Double
    ) {
        let seed = UInt64(bitPattern: Int64(level.id &* 73856093))
        let ts = TempleConstants.tileSize

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        for i in 0..<18 {
            let rx = unitRand(i &+ 5, level.id, seed: seed)
            let ry = unitRand(i &+ 37, level.id &+ 11, seed: seed)
            let baseX = 76.0 + rx * (TempleConstants.logicalWidth - 152.0)
            let baseY = 64.0 + ry * (TempleConstants.playfieldHeight - 128.0)

            let driftX = baseX + sin(animationTime * 0.62 + Double(i) * 1.7) * 15.0
            let driftY = baseY + cos(animationTime * 0.48 + Double(i) * 2.3) * 12.0
            let col = Int(floor(driftX / ts))
            let row = Int(floor(driftY / ts))
            guard level.tile(col: col, row: row) == .empty else { continue }

            let twinkle = 0.38 + 0.62 * (0.5 + 0.5 * sin(animationTime * 2.3 + Double(i) * 1.9))
            let rHalo = 5.6 * twinkle
            let rCore = 1.65 * twinkle

            ctx.setFillColor(srgb(0.96, 0.90, 0.56, CGFloat(0.16 * twinkle)))
            ctx.fillEllipse(in: CGRect(x: driftX - rHalo, y: driftY - rHalo, width: rHalo * 2.0, height: rHalo * 2.0))
            ctx.setFillColor(srgb(1.0, 0.99, 0.86, CGFloat(0.68 * twinkle)))
            ctx.fillEllipse(in: CGRect(x: driftX - rCore, y: driftY - rCore, width: rCore * 2.0, height: rCore * 2.0))
        }
        ctx.restoreGState()
    }

    private static func renderWallTorches(
        in ctx: CGContext,
        torches: [TorchSpec],
        animationTime: Double
    ) {
        guard !torches.isEmpty else { return }

        for (idx, torch) in torches.enumerated() {
            let cx = torch.center.x
            let cy = torch.center.y
            let phase = animationTime * 6.8 + Double(idx) * 1.93
            let flicker = 1.0 + 0.08 * sin(phase) + 0.05 * cos(phase * 1.7)
            let sway = sin(phase * 0.85) * 1.6
            let intensity = clamp(torch.intensity, 0.5, 1.4)

            // Soft warm amber wall radial light
            ctx.saveGState()
            ctx.setBlendMode(.screen)
            let haloR = 58.0 * intensity * flicker
            let glowColors = [
                srgb(1.0, 0.68, 0.22, CGFloat(0.17 * intensity)),
                srgb(0.92, 0.44, 0.08, CGFloat(0.06 * intensity)),
                srgb(0.0, 0.0, 0.0, 0.0)
            ] as CFArray
            if let grad = CGGradient(colorsSpace: srgbSpace, colors: glowColors, locations: [0.0, 0.45, 1.0]) {
                let flameCenter = CGPoint(x: cx + sway * 0.4, y: cy + 7.0)
                ctx.drawRadialGradient(
                    grad,
                    startCenter: flameCenter,
                    startRadius: 2.0,
                    endCenter: flameCenter,
                    endRadius: CGFloat(haloR),
                    options: []
                )
            }
            ctx.restoreGState()

            // Grounded carved stone & wrought-iron wall backplate + sconce bracket
            ctx.saveGState()
            let plateRect = CGRect(x: cx - 3.6, y: cy - 13.5, width: 7.2, height: 17.5)
            ctx.setFillColor(srgb(0.20, 0.19, 0.10))
            ctx.fill(plateRect)
            ctx.setStrokeColor(srgb(0.06, 0.06, 0.02, 0.92))
            ctx.setLineWidth(1.25)
            ctx.stroke(plateRect)
            ctx.setFillColor(srgb(0.56, 0.46, 0.20))
            ctx.fillEllipse(in: CGRect(x: cx - 1.1, y: cy - 11.5, width: 2.2, height: 2.2))

            let cup = CGMutablePath()
            cup.move(to: CGPoint(x: cx - 5.2, y: cy + 2.0))
            cup.addLine(to: CGPoint(x: cx + 5.2, y: cy + 2.0))
            cup.addLine(to: CGPoint(x: cx + 2.4, y: cy - 8.5))
            cup.addLine(to: CGPoint(x: cx - 2.4, y: cy - 8.5))
            cup.closeSubpath()

            ctx.addPath(cup)
            ctx.setFillColor(srgb(0.28, 0.24, 0.14))
            ctx.fillPath()
            ctx.addPath(cup)
            ctx.setStrokeColor(srgb(0.07, 0.07, 0.03, 0.94))
            ctx.setLineWidth(1.5)
            ctx.strokePath()

            // Brass collar rim
            ctx.setFillColor(srgb(0.72, 0.58, 0.22))
            ctx.fill(CGRect(x: cx - 5.8, y: cy + 0.8, width: 11.6, height: 2.2))

            // 3-layer warm golden-amber flame (warm gold rather than ruby-red so it never competes with fire gems)
            let flameH = 10.8 * flicker
            let outerFlame = CGMutablePath()
            outerFlame.move(to: CGPoint(x: cx - 3.6, y: cy + 2.8))
            outerFlame.addQuadCurve(
                to: CGPoint(x: cx + sway * 0.85, y: cy + 2.8 + flameH),
                control: CGPoint(x: cx - 4.5 + sway * 0.35, y: cy + 2.8 + flameH * 0.56)
            )
            outerFlame.addQuadCurve(
                to: CGPoint(x: cx + 3.6, y: cy + 2.8),
                control: CGPoint(x: cx + 4.5 + sway * 0.35, y: cy + 2.8 + flameH * 0.56)
            )
            outerFlame.closeSubpath()

            ctx.addPath(outerFlame)
            ctx.setFillColor(srgb(0.96, 0.54, 0.12, 0.90))
            ctx.fillPath()

            let innerFlame = CGMutablePath()
            innerFlame.move(to: CGPoint(x: cx - 2.1, y: cy + 3.0))
            innerFlame.addQuadCurve(
                to: CGPoint(x: cx + sway * 0.6, y: cy + 3.0 + flameH * 0.70),
                control: CGPoint(x: cx - 2.5 + sway * 0.25, y: cy + 3.0 + flameH * 0.42)
            )
            innerFlame.addQuadCurve(
                to: CGPoint(x: cx + 2.1, y: cy + 3.0),
                control: CGPoint(x: cx + 2.5 + sway * 0.25, y: cy + 3.0 + flameH * 0.42)
            )
            innerFlame.closeSubpath()

            ctx.addPath(innerFlame)
            ctx.setFillColor(srgb(1.0, 0.88, 0.38, 0.95))
            ctx.fillPath()

            ctx.setFillColor(srgb(1.0, 0.99, 0.88, 0.92))
            ctx.fillEllipse(in: CGRect(x: cx - 1.1, y: cy + 3.3, width: 2.2, height: 3.8))
            ctx.restoreGState()
        }
    }

    // MARK: - Layer 3: Ancient Carved Exit Doors (Fireboy ♂ & Watergirl ♀ Portals)

    private static func renderExitDoor(
        in ctx: CGContext,
        element: CharacterElement,
        bottomCenter: Vec2,
        openProgress: Double,
        heroReadyAtDoor: Bool,
        vaultCategory: TempleLevelCategory,
        greenVaultUnlocked: Bool,
        animationTime: Double
    ) {
        let dw = TempleConstants.doorWidth + 8.0 // 52.0 monumental stone portal architrave around 44pt trigger
        let dh = TempleConstants.doorHeight + 3.0 // 67.0
        let x0 = bottomCenter.x - dw * 0.5
        let y0 = bottomCenter.y
        let prog = clamp(openProgress, 0.0, 1.0)
        let ink = srgb(0.071, 0.063, 0.027, 0.99) // #121007 crisp dark outer ink contour

        let jambW = 7.8
        let lintelH = 9.0
        let cavityRect = CGRect(
            x: x0 + jambW,
            y: y0,
            width: dw - jambW * 2.0,
            height: dh - lintelH
        )

        ctx.saveGState()

        // 1. Deep inner sanctum cavity (glows warmly as stone slab rises)
        ctx.setFillColor(srgb(0.08, 0.09, 0.04))
        ctx.fill(cavityRect)

        if prog > 0.01 || heroReadyAtDoor {
            ctx.saveGState()
            ctx.addRect(cavityRect)
            ctx.clip()
            ctx.setBlendMode(.screen)
            let glowStrength = CGFloat(0.22 + prog * 0.58 + (heroReadyAtDoor ? 0.15 : 0.0))
            let innerGlow: [CGColor] = (element == .fireboy)
                ? [srgb(1.0, 0.45, 0.12, glowStrength), srgb(0.55, 0.14, 0.02, 0.0)]
                : [srgb(0.20, 0.78, 1.0, glowStrength), srgb(0.04, 0.25, 0.55, 0.0)]
            if let grad = CGGradient(colorsSpace: srgbSpace, colors: innerGlow as CFArray, locations: [0.0, 1.0]) {
                let cPt = CGPoint(x: bottomCenter.x, y: y0 + cavityRect.height * 0.42)
                ctx.drawRadialGradient(grad, startCenter: cPt, startRadius: 2.0, endCenter: cPt, endRadius: 34.0, options: [])
            }
            ctx.restoreGState()
        }

        // 2. Upward-sliding carved stone door leaf (clipped strictly inside cavityRect)
        ctx.saveGState()
        ctx.addRect(cavityRect)
        ctx.clip()

        let slideOffset = prog * (Double(cavityRect.height) - 3.0)
        let leafRect = CGRect(
            x: cavityRect.minX,
            y: cavityRect.minY + slideOffset,
            width: cavityRect.width,
            height: cavityRect.height
        )

        // Warm carved olive-sandstone door slab (#756C44 standing out cleanly from dark brick wall)
        ctx.setFillColor(srgb(0.460, 0.424, 0.267))
        ctx.fill(leafRect)

        // Recessed inner rectangular stone panel
        let innerPanel = leafRect.insetBy(dx: 3.4, dy: 4.2)
        ctx.setFillColor(srgb(0.404, 0.373, 0.232))
        ctx.fill(innerPanel)
        ctx.setStrokeColor(srgb(0.22, 0.20, 0.11, 0.85))
        ctx.setLineWidth(1.3)
        ctx.stroke(innerPanel)

        // Subtle top-left bevel catchlight on inner panel
        ctx.setStrokeColor(srgb(0.50, 0.47, 0.30, 0.55))
        ctx.setLineWidth(1.0)
        ctx.move(to: CGPoint(x: innerPanel.minX, y: innerPanel.minY))
        ctx.addLine(to: CGPoint(x: innerPanel.minX, y: innerPanel.maxY))
        ctx.addLine(to: CGPoint(x: innerPanel.maxX, y: innerPanel.maxY))
        ctx.strokePath()

        // Bottom edge of sliding stone slab (visible as it rises!)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: leafRect.minX, y: leafRect.minY))
        ctx.addLine(to: CGPoint(x: leafRect.maxX, y: leafRect.minY))
        ctx.strokePath()

        // 3. Iconic Inlaid Elemental Glyph (Fireboy Red ♂ / Watergirl Cyan ♀)
        let glyphPulse = 0.88 + 0.12 * sin(animationTime * 3.8 + (element == .fireboy ? 0.0 : 1.6))
        let boost = (heroReadyAtDoor || prog > 0.02) ? 1.15 : 1.0
        let gCenterX = Double(leafRect.midX)
        let gCenterY = Double(leafRect.midY) - 1.0

        drawElementalDoorGlyph(
            in: ctx,
            element: element,
            cx: gCenterX,
            cy: gCenterY,
            glowFactor: min(1.25, glyphPulse * boost)
        )

        ctx.restoreGState() // End cavity clip

        // 4. Warm Brightened Stepped Carved Stone Architrave Frame (#A89C66 - #B8AB75 matching steam_official_01!)
        let frameStone = srgb(0.662, 0.614, 0.402)   // #A99D67
        let frameLight = srgb(0.752, 0.702, 0.482)   // #C0B37B sunlit top-left bevel
        let frameShadow = srgb(0.486, 0.448, 0.282)  // #7C7248 carved inner bevel

        let leftPillar = CGRect(x: x0, y: y0, width: jambW, height: dh - lintelH)
        let rightPillar = CGRect(x: x0 + dw - jambW, y: y0, width: jambW, height: dh - lintelH)
        let lintelOverhang = 2.2
        let lintelCap = CGRect(x: x0 - lintelOverhang, y: y0 + dh - lintelH, width: dw + lintelOverhang * 2.0, height: lintelH)
        let bodyRect = CGRect(x: x0, y: y0, width: dw, height: dh - lintelH)

        for part in [leftPillar, rightPillar, lintelCap] {
            ctx.setFillColor(frameStone)
            ctx.fill(part)
            // Top & left highlight
            ctx.setFillColor(frameLight)
            ctx.fill(CGRect(x: part.minX, y: part.maxY - 1.8, width: part.width, height: 1.8))
            ctx.fill(CGRect(x: part.minX, y: part.minY, width: 1.6, height: part.height))
            // Right & bottom bevel shadow
            ctx.setFillColor(frameShadow)
            ctx.fill(CGRect(x: part.maxX - 1.6, y: part.minY, width: 1.6, height: part.height))
            ctx.fill(CGRect(x: part.minX, y: part.minY, width: part.width, height: 1.5))
        }

        // Carved ashlar block joint ticks on pillars
        ctx.setStrokeColor(srgb(0.36, 0.33, 0.19, 0.68))
        ctx.setLineWidth(1.1)
        for jy in [y0 + 19.0, y0 + 38.0] {
            ctx.move(to: CGPoint(x: x0 + 1.0, y: jy))
            ctx.addLine(to: CGPoint(x: x0 + jambW - 1.0, y: jy))
            ctx.move(to: CGPoint(x: x0 + dw - jambW + 1.0, y: jy))
            ctx.addLine(to: CGPoint(x: x0 + dw - 1.0, y: jy))
        }
        ctx.strokePath()

        // Crisp dark-ink outlines (#121007) around stepped portal, lintel cornice & inner doorway opening
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(2.35)
        ctx.setLineJoin(.miter)
        ctx.stroke(bodyRect)
        ctx.stroke(lintelCap)
        ctx.stroke(cavityRect)

        // Optional Emerald Vault Keystone Jewel on `.greenDiamond` Chambers
        if vaultCategory == .greenDiamond {
            let kx = bottomCenter.x
            let ky = y0 + dh - lintelH * 0.5
            let diamond = CGMutablePath()
            diamond.move(to: CGPoint(x: kx, y: ky + 3.4))
            diamond.addLine(to: CGPoint(x: kx + 3.6, y: ky))
            diamond.addLine(to: CGPoint(x: kx, y: ky - 3.4))
            diamond.addLine(to: CGPoint(x: kx - 3.6, y: ky))
            diamond.closeSubpath()

            ctx.addPath(diamond)
            if greenVaultUnlocked {
                ctx.setFillColor(srgb(0.18, 0.96, 0.36))
            } else {
                ctx.setFillColor(srgb(0.24, 0.28, 0.18))
            }
            ctx.fillPath()
            ctx.addPath(diamond)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.2)
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    private static func drawElementalDoorGlyph(
        in ctx: CGContext,
        element: CharacterElement,
        cx: Double,
        cy: Double,
        glowFactor: Double
    ) {
        ctx.saveGState()

        let path = CGMutablePath()
        if element == .fireboy {
            // Iconic Fireboy Red Mars / Flame-Arrow Emblem (`♂` +24% bolder matching steam_official_01!)
            let r = 7.5
            let ringCX = cx - 2.6
            let ringCY = cy - 3.0
            path.addEllipse(in: CGRect(x: ringCX - r, y: ringCY - r, width: r * 2.0, height: r * 2.0))
            let startX = ringCX + r * 0.707
            let startY = ringCY + r * 0.707
            let tipX = cx + 8.8
            let tipY = cy + 8.6
            path.move(to: CGPoint(x: startX, y: startY))
            path.addLine(to: CGPoint(x: tipX, y: tipY))
            path.move(to: CGPoint(x: tipX - 6.6, y: tipY))
            path.addLine(to: CGPoint(x: tipX, y: tipY))
            path.addLine(to: CGPoint(x: tipX, y: tipY - 6.6))
        } else {
            // Iconic Watergirl Cyan Venus / Water-Cross Emblem (`♀` +24% bolder matching steam_official_01!)
            let r = 7.3
            let ringCX = cx
            let ringCY = cy + 4.8
            path.addEllipse(in: CGRect(x: ringCX - r, y: ringCY - r, width: r * 2.0, height: r * 2.0))
            path.move(to: CGPoint(x: ringCX, y: ringCY - r))
            path.addLine(to: CGPoint(x: ringCX, y: cy - 11.2))
            path.move(to: CGPoint(x: ringCX - 5.8, y: cy - 6.4))
            path.addLine(to: CGPoint(x: ringCX + 5.8, y: cy - 6.4))
        }

        // Luminous elemental halo
        ctx.saveGState()
        ctx.setBlendMode(.screen)
        ctx.addPath(path)
        ctx.setStrokeColor(
            element == .fireboy
                ? srgb(1.0, 0.34, 0.08, CGFloat(0.58 * glowFactor))
                : srgb(0.20, 0.84, 1.0, CGFloat(0.58 * glowFactor))
        )
        ctx.setLineWidth(7.6)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        // Recessed dark stone groove outline
        ctx.addPath(path)
        ctx.setStrokeColor(srgb(0.12, 0.09, 0.04, 0.94))
        ctx.setLineWidth(4.8)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Vivid inlaid elemental pigment (fiery red-gold vs luminous ice-cyan)
        ctx.addPath(path)
        ctx.setStrokeColor(
            element == .fireboy
                ? srgb(1.00, 0.24, 0.08, CGFloat(min(1.0, 0.98 * glowFactor)))
                : srgb(0.24, 0.86, 1.00, CGFloat(min(1.0, 0.98 * glowFactor)))
        )
        ctx.setLineWidth(3.15)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Bright inner highlight filament
        ctx.addPath(path)
        ctx.setStrokeColor(
            element == .fireboy
                ? srgb(1.0, 0.84, 0.38, 0.86)
                : srgb(0.88, 0.99, 1.0, 0.90)
        )
        ctx.setLineWidth(1.25)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.restoreGState()
    }

    // MARK: - Layer 7 & 9: Dynamic Elemental Liquid Pools (Fire Lava, Crystal Water, Toxic Green Mud)

    @inline(__always)
    private static func poolSurfaceY(
        kind: TileKind,
        worldX: Double,
        y0: Double,
        animationTime: Double
    ) -> Double {
        // Harmonized with CharacterAndFXRenderer.renderImmunePoolWadingMeniscus so ankle ripples lock 1:1!
        switch kind {
        case .firePool:
            return y0 + 27.6
                + 1.15 * sin(0.12 * worldX - 3.6 * animationTime)
                + 0.48 * sin(0.27 * worldX + 2.3 * animationTime)
        case .waterPool:
            return y0 + 27.8
                + 1.05 * sin(0.16 * worldX + 4.3 * animationTime)
                + 0.44 * cos(0.29 * worldX - 2.8 * animationTime)
        default:
            return y0 + 27.5
                + 0.95 * sin(0.14 * worldX - 2.6 * animationTime)
                + 0.58 * sin(0.31 * worldX + 3.4 * animationTime)
        }
    }

    private static func renderLiquidPools(
        in ctx: CGContext,
        poolRuns: [PoolRun],
        animationTime: Double
    ) {
        guard !poolRuns.isEmpty else { return }
        let ts = TempleConstants.tileSize

        for run in poolRuns {
            let y0 = Double(run.row) * ts
            let xLeft = Double(run.startCol) * ts - (run.hasLeftBevel ? 1.5 : 0.0)
            let xRight = Double(run.endCol + 1) * ts + (run.hasRightBevel ? 1.5 : 0.0)
            let bottomFillY = y0 + poolBedLocalY - 3.5

            let step = 4.0
            let liquidPath = CGMutablePath()
            let crestPath = CGMutablePath()

            var x = xLeft
            var first = true
            while true {
                let clampedX = min(x, xRight)
                let sy = poolSurfaceY(kind: run.kind, worldX: clampedX, y0: y0, animationTime: animationTime)
                if first {
                    liquidPath.move(to: CGPoint(x: clampedX, y: bottomFillY))
                    liquidPath.addLine(to: CGPoint(x: clampedX, y: sy))
                    crestPath.move(to: CGPoint(x: clampedX, y: sy))
                    first = false
                } else {
                    liquidPath.addLine(to: CGPoint(x: clampedX, y: sy))
                    crestPath.addLine(to: CGPoint(x: clampedX, y: sy))
                }
                if clampedX >= xRight { break }
                x += step
            }
            liquidPath.addLine(to: CGPoint(x: xRight, y: bottomFillY))
            liquidPath.closeSubpath()

            ctx.saveGState()
            ctx.addPath(liquidPath)
            ctx.clip()

            let gradTopY = CGFloat(y0 + 29.5)
            let gradBotY = CGFloat(bottomFillY)

            switch run.kind {
            case .firePool:
                // Blazing vermilion-red lava body (#E81603 .. #FF2A05 matching FBWGL1 & steam_official_01!)
                let colors = [
                    srgb(0.76, 0.04, 0.01, 1.0),
                    srgb(0.95, 0.12, 0.02, 1.0),
                    srgb(1.00, 0.24, 0.03, 1.0)
                ] as CFArray
                if let g = CGGradient(colorsSpace: srgbSpace, colors: colors, locations: [0.0, 0.56, 1.0]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: xLeft, y: gradBotY), end: CGPoint(x: xLeft, y: gradTopY), options: [])
                }
                // Glowing molten scarlet-orange magma veins
                let veinCount = max(2, (run.endCol - run.startCol + 1) * 2)
                for v in 0..<veinCount {
                    let vx = xLeft + 12.0 + Double(v) * ((xRight - xLeft - 24.0) / Double(max(1, veinCount - 1)))
                        + sin(animationTime * 2.2 + Double(v) * 1.7) * 5.0
                    let vy = y0 + 21.4 + sin(animationTime * 3.1 + Double(v)) * 1.4
                    ctx.setFillColor(srgb(1.0, 0.54, 0.06, 0.52))
                    ctx.fillEllipse(in: CGRect(x: vx - 8.5, y: vy - 1.6, width: 17.0, height: 3.2))
                }

            case .waterPool:
                let colors = [
                    srgb(0.08, 0.40, 0.68, 0.97),
                    srgb(0.17, 0.62, 0.88, 0.98),
                    srgb(0.32, 0.80, 0.98, 0.99)
                ] as CFArray
                if let g = CGGradient(colorsSpace: srgbSpace, colors: colors, locations: [0.0, 0.58, 1.0]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: xLeft, y: gradBotY), end: CGPoint(x: xLeft, y: gradTopY), options: [])
                }
                // Subsurface crystal caustics
                let waveCount = max(2, (run.endCol - run.startCol + 1) * 2)
                for v in 0..<waveCount {
                    let vx = xLeft + 14.0 + Double(v) * ((xRight - xLeft - 28.0) / Double(max(1, waveCount - 1)))
                        + cos(animationTime * 2.6 + Double(v) * 1.4) * 5.5
                    let vy = y0 + 21.8 + cos(animationTime * 3.4 + Double(v)) * 1.2
                    ctx.setFillColor(srgb(0.72, 0.96, 1.0, 0.44))
                    ctx.fillEllipse(in: CGRect(x: vx - 7.5, y: vy - 1.3, width: 15.0, height: 2.6))
                }

            default:
                let colors = [
                    srgb(0.05, 0.58, 0.05, 0.99),
                    srgb(0.16, 0.88, 0.10, 1.00),
                    srgb(0.42, 1.00, 0.16, 1.00)
                ] as CFArray
                if let g = CGGradient(colorsSpace: srgbSpace, colors: colors, locations: [0.0, 0.55, 1.0]) {
                    ctx.drawLinearGradient(g, start: CGPoint(x: xLeft, y: gradBotY), end: CGPoint(x: xLeft, y: gradTopY), options: [])
                }
                // Radioactive slime swirls
                let swirlCount = max(2, (run.endCol - run.startCol + 1) * 2)
                for v in 0..<swirlCount {
                    let vx = xLeft + 14.0 + Double(v) * ((xRight - xLeft - 28.0) / Double(max(1, swirlCount - 1)))
                        + sin(animationTime * 1.9 + Double(v) * 2.1) * 4.5
                    let vy = y0 + 21.6 + sin(animationTime * 2.8 + Double(v)) * 1.3
                    ctx.setFillColor(srgb(0.72, 1.0, 0.28, 0.50))
                    ctx.fillEllipse(in: CGRect(x: vx - 7.5, y: vy - 1.5, width: 15.0, height: 3.0))
                }
            }

            ctx.restoreGState()

            // Crisp authentic dark surface lip + glowing wave meniscus crest
            ctx.saveGState()
            let inkLipColor: CGColor
            let subCrestColor: CGColor
            let brightCrestColor: CGColor
            switch run.kind {
            case .firePool:
                inkLipColor = srgb(0.20, 0.04, 0.01, 0.85)
                subCrestColor = srgb(1.0, 0.44, 0.06, 0.96)
                brightCrestColor = srgb(1.0, 0.86, 0.24, 0.94)
            case .waterPool:
                inkLipColor = srgb(0.04, 0.14, 0.22, 0.82)
                subCrestColor = srgb(0.38, 0.88, 1.0, 0.95)
                brightCrestColor = srgb(0.86, 0.98, 1.0, 0.96)
            default:
                inkLipColor = srgb(0.03, 0.18, 0.02, 0.85)
                subCrestColor = srgb(0.42, 0.98, 0.20, 0.95)
                brightCrestColor = srgb(0.84, 1.0, 0.42, 0.96)
            }

            ctx.saveGState()
            ctx.translateBy(x: 0.0, y: 0.9)
            ctx.addPath(crestPath)
            ctx.setStrokeColor(inkLipColor)
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.restoreGState()

            ctx.addPath(crestPath)
            ctx.setStrokeColor(subCrestColor)
            ctx.setLineWidth(2.2)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.addPath(crestPath)
            ctx.setStrokeColor(brightCrestColor)
            ctx.setLineWidth(1.05)
            ctx.setLineCap(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static func renderLiquidPoolSurfaceFX(
        in ctx: CGContext,
        poolRuns: [PoolRun],
        animationTime: Double
    ) {
        guard !poolRuns.isEmpty else { return }
        let ts = TempleConstants.tileSize

        for (rIdx, run) in poolRuns.enumerated() {
            let y0 = Double(run.row) * ts
            let innerLeft = Double(run.startCol) * ts + (run.hasLeftBevel ? 8.0 : 3.0)
            let innerRight = Double(run.endCol + 1) * ts - (run.hasRightBevel ? 8.0 : 3.0)
            let span = max(8.0, innerRight - innerLeft)

            // Rich upward cavern radiance above elemental pool surface
            ctx.saveGState()
            ctx.setBlendMode(.screen)
            let glowCol: CGColor
            switch run.kind {
            case .firePool: glowCol = srgb(1.0, 0.30, 0.05, 0.24)
            case .waterPool: glowCol = srgb(0.20, 0.78, 1.0, 0.21)
            default: glowCol = srgb(0.26, 0.98, 0.20, 0.22)
            }
            ctx.setFillColor(glowCol)
            ctx.fillEllipse(in: CGRect(x: innerLeft - 8.0, y: y0 + 18.0, width: span + 16.0, height: 22.0))

            // Animated rising embers / bubbles / popping mud blisters
            let count = max(2, (run.endCol - run.startCol + 1) * 2)
            for i in 0..<count {
                let seedFrac = Double((rIdx &* 13 &+ i &* 7) % 29) / 29.0
                let cycle = fractPositive(animationTime * 0.78 + seedFrac + Double(i) * 0.27)
                let bx = innerLeft + (Double(i) + 0.5) * (span / Double(count))
                    + sin(animationTime * 2.4 + Double(i) * 1.9) * 3.5
                let surfY = poolSurfaceY(kind: run.kind, worldX: bx, y0: y0, animationTime: animationTime)

                switch run.kind {
                case .firePool:
                    let ey = surfY + cycle * 11.0
                    let r = (1.0 - cycle) * 1.7 + 0.5
                    ctx.setFillColor(srgb(1.0, CGFloat(0.88 - cycle * 0.45), 0.18, CGFloat((1.0 - cycle) * 0.78)))
                    ctx.fillEllipse(in: CGRect(x: bx - r, y: ey - r, width: r * 2.0, height: r * 2.0))

                case .waterPool:
                    let wy = surfY - 3.5 + cycle * 4.5
                    let r = 1.1 + cycle * 0.9
                    ctx.setStrokeColor(srgb(0.84, 0.98, 1.0, CGFloat(sin(cycle * .pi) * 0.68)))
                    ctx.setLineWidth(0.95)
                    ctx.strokeEllipse(in: CGRect(x: bx - r, y: wy - r, width: r * 2.0, height: r * 2.0))

                default:
                    // Bubbling toxic green mud blister at surface
                    let r = 1.4 + sin(cycle * .pi) * 2.1
                    let alpha = CGFloat(sin(cycle * .pi) * 0.82)
                    ctx.setFillColor(srgb(0.48, 1.0, 0.28, alpha * 0.55))
                    ctx.setStrokeColor(srgb(0.86, 1.0, 0.52, alpha))
                    ctx.setLineWidth(1.05)
                    let bRect = CGRect(x: bx - r, y: surfY - r * 0.4, width: r * 2.0, height: r * 1.5)
                    ctx.fillEllipse(in: bRect)
                    ctx.strokeEllipse(in: bRect)
                }
            }
            ctx.restoreGState()
        }
    }

    // MARK: - Layer 6: Silver-Stone & Enamel-Core Moving Platforms / Gates

    private static func renderMovingPlatforms(
        in ctx: CGContext,
        platforms: [MovingPlatformRuntimeState],
        animationTime: Double,
        alpha: Double
    ) {
        guard !platforms.isEmpty else { return }
        let ink = srgb(0.07, 0.07, 0.04, 0.98)

        for plat in platforms {
            let orig = plat.previousOrigin.interpolated(to: plat.origin, alpha: alpha)
            let w = plat.spec.size.x
            let h = plat.spec.size.y
            let rect = CGRect(x: orig.x, y: orig.y, width: w, height: h)
            let pal = palette(for: plat.spec.color)
            let isHorizontal = w >= h

            ctx.saveGState()

            // 1. Thick bevelled silver-gray temple stone/iron outer slab (#BCBEB8 matching FBWGL1 & steam_official_04)
            ctx.setFillColor(srgb(0.735, 0.745, 0.720))
            ctx.fill(rect)

            // Top & left bright silver bevel
            ctx.setFillColor(srgb(0.875, 0.885, 0.865))
            ctx.fill(CGRect(x: rect.minX + 1.0, y: rect.maxY - 2.4, width: max(0, w - 2.0), height: 2.4))
            ctx.fill(CGRect(x: rect.minX, y: rect.minY + 1.0, width: 2.2, height: max(0, h - 2.0)))

            // Bottom & right shadow bevel
            ctx.setFillColor(srgb(0.515, 0.525, 0.500))
            ctx.fill(CGRect(x: rect.minX + 1.0, y: rect.minY, width: max(0, w - 2.0), height: 2.4))
            ctx.fill(CGRect(x: rect.maxX - 2.2, y: rect.minY + 1.0, width: 2.2, height: max(0, h - 2.0)))

            // 2. Central recessed longitudinal slot filled with vivid MechanismColor bar (scales cleanly for 14pt bridges & 32pt blocks!)
            let insetLong: Double = isHorizontal ? min(7.0, w * 0.11) : max(3.6, min(8.4, w * 0.28))
            let insetShort: Double = isHorizontal ? max(3.6, min(9.2, h * 0.28)) : min(7.0, h * 0.11)
            let coreRect = rect.insetBy(dx: insetLong, dy: insetShort)

            if coreRect.width > 2.0 && coreRect.height > 2.0 {
                let pulse = plat.isActivated ? CGFloat(0.08 + 0.05 * sin(animationTime * 6.0)) : 0.0
                ctx.setFillColor(srgb(pal.mainR + pulse, pal.mainG + pulse, pal.mainB + pulse))
                ctx.fill(coreRect)

                // Glossy inner highlight strip inside colored bar
                if isHorizontal {
                    ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.75))
                    ctx.fill(CGRect(x: coreRect.minX + 1.0, y: coreRect.maxY - max(1.4, coreRect.height * 0.34), width: max(0, coreRect.width - 2.0), height: max(1.4, coreRect.height * 0.34)))
                } else {
                    ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.75))
                    ctx.fill(CGRect(x: coreRect.minX + 0.8, y: coreRect.minY + 1.0, width: max(1.4, coreRect.width * 0.34), height: max(0, coreRect.height - 2.0)))
                }

                ctx.setStrokeColor(srgb(pal.darkR * 0.65, pal.darkG * 0.65, pal.darkB * 0.65, 0.92))
                ctx.setLineWidth(1.25)
                ctx.stroke(coreRect)

                if plat.isActivated {
                    ctx.saveGState()
                    ctx.setBlendMode(.screen)
                    ctx.setStrokeColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.42))
                    ctx.setLineWidth(2.6)
                    ctx.stroke(coreRect)
                    ctx.restoreGState()
                }
            }

            // 3. Bold outer dark-ink silhouette outline
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.05)
            ctx.setLineJoin(.round)
            ctx.stroke(rect)

            ctx.restoreGState()
        }
    }

    // MARK: - Layer 10A: Golden-Collar Floor Push Buttons

    private static func renderPushButtons(
        in ctx: CGContext,
        buttons: [PushButtonRuntimeState],
        animationTime: Double
    ) {
        guard !buttons.isEmpty else { return }
        let ink = srgb(0.07, 0.06, 0.02, 0.97)

        for btn in buttons {
            let bx = btn.spec.basePosition.x
            let by = btn.spec.basePosition.y
            let dep = clamp(btn.depressAmount, 0.0, 1.0)
            let pal = palette(for: btn.spec.color)

            ctx.saveGState()

            // 1. Plunger dome/trapezoid cap (slides down into golden collar when pressed)
            let capH = (1.0 - dep * 0.82) * 6.4 + 1.0
            let collarH = 6.2
            let capBotW = 21.0
            let capTopW = 15.0
            let capBaseY = by + collarH - 1.2

            if capH > 1.0 {
                let capPath = CGMutablePath()
                capPath.move(to: CGPoint(x: bx - capBotW * 0.5, y: capBaseY))
                capPath.addLine(to: CGPoint(x: bx - capTopW * 0.5, y: capBaseY + capH))
                capPath.addLine(to: CGPoint(x: bx + capTopW * 0.5, y: capBaseY + capH))
                capPath.addLine(to: CGPoint(x: bx + capBotW * 0.5, y: capBaseY))
                capPath.closeSubpath()

                ctx.addPath(capPath)
                ctx.setFillColor(srgb(pal.mainR, pal.mainG, pal.mainB))
                ctx.fillPath()

                // Specular top highlight
                ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.82))
                ctx.fill(CGRect(x: bx - capTopW * 0.42, y: capBaseY + capH - 1.6, width: capTopW * 0.84, height: 1.4))

                ctx.addPath(capPath)
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(1.65)
                ctx.setLineJoin(.round)
                ctx.strokePath()
            }

            // 2. Signature wide golden-amber bevelled trapezoid floor collar (matching FBWGL1 & steam_official_04)
            let colBotW = 34.5
            let colTopW = 26.5
            let collarPath = CGMutablePath()
            collarPath.move(to: CGPoint(x: bx - colBotW * 0.5, y: by))
            collarPath.addLine(to: CGPoint(x: bx - colTopW * 0.5, y: by + collarH))
            collarPath.addLine(to: CGPoint(x: bx + colTopW * 0.5, y: by + collarH))
            collarPath.addLine(to: CGPoint(x: bx + colBotW * 0.5, y: by))
            collarPath.closeSubpath()

            ctx.addPath(collarPath)
            ctx.setFillColor(srgb(0.89, 0.67, 0.12)) // Warm temple gold-amber
            ctx.fillPath()

            // Collar highlight & shadow bevel
            ctx.setFillColor(srgb(1.0, 0.88, 0.38, 0.78))
            ctx.fill(CGRect(x: bx - colTopW * 0.46, y: by + collarH - 1.5, width: colTopW * 0.92, height: 1.3))

            ctx.addPath(collarPath)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.8)
            ctx.setLineJoin(.round)
            ctx.strokePath()

            if btn.isPressed {
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                let pulse = CGFloat(0.28 + 0.10 * sin(animationTime * 7.0))
                ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, pulse))
                ctx.fillEllipse(in: CGRect(x: bx - 14.0, y: by + 1.0, width: 28.0, height: 9.0))
                ctx.restoreGState()
            }

            ctx.restoreGState()
        }
    }

    // MARK: - Layer 10B: Boat-Pedestal Mechanical Levers

    private static func renderLevers(
        in ctx: CGContext,
        levers: [LeverRuntimeState],
        animationTime: Double
    ) {
        guard !levers.isEmpty else { return }
        let ink = srgb(0.07, 0.06, 0.02, 0.97)

        for lever in levers {
            let bx = lever.spec.basePosition.x
            let by = lever.spec.basePosition.y
            let pal = palette(for: lever.spec.color)

            let pivotX = bx
            let pivotY = by + 6.5
            let armLen = 20.5
            // handleAngle: -0.62 (left OFF) ... +0.62 (right ON) measured from vertical +Y
            let tipX = pivotX + sin(lever.handleAngle) * armLen
            let tipY = pivotY + cos(lever.handleAngle) * armLen

            ctx.saveGState()

            // 1. Pivoting lever shaft (dark outline + colored metallic core)
            ctx.move(to: CGPoint(x: pivotX, y: pivotY))
            ctx.addLine(to: CGPoint(x: tipX, y: tipY))
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(6.2)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.move(to: CGPoint(x: pivotX, y: pivotY))
            ctx.addLine(to: CGPoint(x: tipX, y: tipY))
            ctx.setStrokeColor(srgb(pal.mainR, pal.mainG, pal.mainB))
            ctx.setLineWidth(3.4)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.move(to: CGPoint(x: pivotX - 0.5, y: pivotY + 0.5))
            ctx.addLine(to: CGPoint(x: tipX - 0.5, y: tipY + 0.5))
            ctx.setStrokeColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.78))
            ctx.setLineWidth(1.1)
            ctx.strokePath()

            // 2. Iconic hollow-eye ring handle knob (matching FBWGL1 & steam_official_01!)
            let knobR = 5.0
            let knobRect = CGRect(x: tipX - knobR, y: tipY - knobR, width: knobR * 2.0, height: knobR * 2.0)
            ctx.setFillColor(srgb(pal.mainR, pal.mainG, pal.mainB))
            ctx.fillEllipse(in: knobRect)
            ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.88))
            ctx.fillEllipse(in: CGRect(x: tipX - knobR * 0.58, y: tipY + knobR * 0.10, width: knobR * 0.72, height: knobR * 0.56))
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.85)
            ctx.strokeEllipse(in: knobRect)
            // Dark central ring eyelet
            ctx.setFillColor(srgb(0.10, 0.10, 0.04, 0.95))
            ctx.fillEllipse(in: CGRect(x: tipX - 1.7, y: tipY - 1.7, width: 3.4, height: 3.4))

            if lever.isOn {
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                let glow = CGFloat(0.28 + 0.10 * sin(animationTime * 5.5))
                ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, glow))
                ctx.fillEllipse(in: CGRect(x: tipX - 8.5, y: tipY - 8.5, width: 17.0, height: 17.0))
                ctx.restoreGState()
            }

            // 3. Flared boat-trapezoid pedestal base (wider at top slot rim, matching FBWGL1..4)
            let botW = 22.0
            let topW = 30.0
            let baseH = 8.4
            let basePath = CGMutablePath()
            basePath.move(to: CGPoint(x: bx - botW * 0.5, y: by))
            basePath.addLine(to: CGPoint(x: bx - topW * 0.5, y: by + baseH))
            basePath.addLine(to: CGPoint(x: bx + topW * 0.5, y: by + baseH))
            basePath.addLine(to: CGPoint(x: bx + botW * 0.5, y: by))
            basePath.closeSubpath()

            ctx.addPath(basePath)
            ctx.setFillColor(srgb(pal.mainR * 0.92, pal.mainG * 0.92, pal.mainB * 0.92))
            ctx.fillPath()

            // Top bevel highlight & dark central lever slot
            ctx.setFillColor(srgb(pal.lightR, pal.lightG, pal.lightB, 0.72))
            ctx.fill(CGRect(x: bx - topW * 0.45, y: by + baseH - 1.8, width: topW * 0.90, height: 1.5))
            ctx.setFillColor(srgb(0.10, 0.10, 0.05, 0.95))
            ctx.fill(CGRect(x: bx - 7.5, y: by + baseH - 2.6, width: 15.0, height: 2.4))

            ctx.addPath(basePath)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.9)
            ctx.setLineJoin(.round)
            ctx.strokePath()

            ctx.restoreGState()
        }
    }

    // MARK: - Layer 5 & 10C: Curved Brass-and-Iron Floor Turbine Fans & Swirling Air Streams

    private static func isWindActive(_ zone: WindZoneSpec, in world: TempleWorld) -> Bool {
        if zone.controlledByTriggerIDs.isEmpty {
            return true
        }
        for tid in zone.controlledByTriggerIDs {
            if world.levers.contains(where: { $0.spec.id == tid && $0.isOn }) {
                return true
            }
            if world.buttons.contains(where: { $0.spec.id == tid && $0.isPressed }) {
                return true
            }
        }
        return false
    }

    private static func renderWindZoneStreams(
        in ctx: CGContext,
        world: TempleWorld,
        animationTime: Double
    ) {
        let zones = world.level.windZones
        guard !zones.isEmpty else { return }

        for (zIdx, zone) in zones.enumerated() {
            guard isWindActive(zone, in: world) else { continue }
            let r = zone.rect
            let pal = palette(for: zone.color)
            let isUpward = abs(zone.acceleration.y) >= abs(zone.acceleration.x)

            ctx.saveGState()
            ctx.addRect(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height))
            ctx.clip()

            if isUpward {
                // Very subtle warm-tinted column breath near the fan mouth only (zero ugly opaque wall!)
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                let mouthColors = [
                    srgb(pal.lightR, pal.lightG, pal.lightB, 0.14),
                    srgb(pal.lightR, pal.lightG, pal.lightB, 0.03),
                    srgb(0, 0, 0, 0)
                ] as CFArray
                if let grad = CGGradient(colorsSpace: srgbSpace, colors: mouthColors, locations: [0.0, 0.32, 1.0]) {
                    ctx.drawLinearGradient(
                        grad,
                        start: CGPoint(x: r.center.x, y: r.minY),
                        end: CGPoint(x: r.center.x, y: r.minY + min(r.height, 150.0)),
                        options: []
                    )
                }
                ctx.restoreGState()

                // Delicate swirling white/pale-gold wind ribbons & rising dust motes (matching FBWGL3 & steam_official_03)
                let streamCols = max(2, Int(round(r.width / 26.0)))
                for s in 0..<(streamCols * 2) {
                    let seed = Double(zIdx * 17 + s * 11)
                    let cycle = fractPositive(animationTime * 0.92 + Double(s) / Double(streamCols * 2) + seed * 0.07)
                    let laneFrac = (Double(s % streamCols) + 0.5) / Double(streamCols)
                    let baseX = r.minX + 10.0 + laneFrac * max(8.0, r.width - 20.0)
                    let yStart = r.minY + 10.0 + cycle * max(20.0, r.height - 28.0)
                    let segLen = min(46.0, r.height * 0.26)
                    let fade = sin(cycle * .pi)

                    let ribbon = CGMutablePath()
                    let steps = 6
                    for k in 0...steps {
                        let u = Double(k) / Double(steps)
                        let py = yStart + u * segLen
                        let px = baseX + sin(py * 0.065 - animationTime * 6.5 + seed) * 5.2
                        if k == 0 {
                            ribbon.move(to: CGPoint(x: px, y: py))
                        } else {
                            ribbon.addLine(to: CGPoint(x: px, y: py))
                        }
                    }

                    ctx.addPath(ribbon)
                    ctx.setStrokeColor(srgb(0.96, 0.96, 0.88, CGFloat(0.36 * fade)))
                    ctx.setLineWidth(1.65)
                    ctx.setLineCap(.round)
                    ctx.strokePath()

                    // Floating upward breeze speck
                    let mx = baseX + cos(animationTime * 4.5 + seed) * 6.5
                    let my = r.minY + 12.0 + fractPositive(cycle + 0.37) * max(20.0, r.height - 20.0)
                    ctx.setFillColor(srgb(1.0, 0.98, 0.84, CGFloat(0.50 * fade)))
                    ctx.fillEllipse(in: CGRect(x: mx - 1.4, y: my - 1.4, width: 2.8, height: 2.8))
                }
            } else {
                // Horizontal air stream support
                let sign = zone.acceleration.x >= 0 ? 1.0 : -1.0
                for s in 0..<6 {
                    let cycle = fractPositive(animationTime * 0.95 + Double(s) * 0.17)
                    let progressX = sign > 0 ? cycle : (1.0 - cycle)
                    let xStart = r.minX + progressX * max(16.0, r.width - 36.0)
                    let baseY = r.minY + (Double(s % 3) + 0.5) * (r.height / 3.0)
                    let fade = sin(cycle * .pi)

                    let ribbon = CGMutablePath()
                    for k in 0...5 {
                        let px = xStart + Double(k) * 7.0 * sign
                        let py = baseY + sin(px * 0.07 - animationTime * 6.0 + Double(s)) * 4.0
                        if k == 0 { ribbon.move(to: CGPoint(x: px, y: py)) }
                        else { ribbon.addLine(to: CGPoint(x: px, y: py)) }
                    }
                    ctx.addPath(ribbon)
                    ctx.setStrokeColor(srgb(0.96, 0.96, 0.88, CGFloat(0.36 * fade)))
                    ctx.setLineWidth(1.6)
                    ctx.setLineCap(.round)
                    ctx.strokePath()
                }
            }

            ctx.restoreGState()
        }
    }

    private static func renderWindZoneTurbines(
        in ctx: CGContext,
        world: TempleWorld,
        animationTime: Double
    ) {
        let zones = world.level.windZones
        guard !zones.isEmpty else { return }
        let ink = srgb(0.06, 0.06, 0.02, 0.98)

        for zone in zones {
            let active = isWindActive(zone, in: world)
            let pal = palette(for: zone.color)
            let r = zone.rect
            let bx = r.center.x
            let by = r.minY
            let baseW = min(max(r.width - 2.0, 42.0), 96.0)
            let baseH = 11.5
            let x0 = bx - baseW * 0.5

            ctx.saveGState()

            // 1. Curved dark-iron dome grille housing (matching steam_official_03 & wikibooks_FBWGL3)
            let domePath = CGMutablePath()
            domePath.move(to: CGPoint(x: x0, y: by))
            domePath.addLine(to: CGPoint(x: x0, y: by + 5.0))
            domePath.addQuadCurve(
                to: CGPoint(x: x0 + baseW, y: by + 5.0),
                control: CGPoint(x: bx, y: by + baseH + 3.2)
            )
            domePath.addLine(to: CGPoint(x: x0 + baseW, y: by))
            domePath.closeSubpath()

            ctx.addPath(domePath)
            ctx.setFillColor(srgb(0.16, 0.17, 0.11))
            ctx.fillPath()

            // Animated spinning rotor blades inside turbine grille
            ctx.saveGState()
            ctx.addPath(domePath)
            ctx.clip()

            let spinPhase = active ? animationTime * 15.0 : 0.4
            let bladeSpan = baseW * 0.38
            for b in 0..<3 {
                let ang = spinPhase + Double(b) * (.pi * 2.0 / 3.0)
                let b1 = bx + sin(ang) * bladeSpan
                let b2 = bx + sin(ang + 0.72) * bladeSpan
                let leftB = min(b1, b2)
                let widthB = max(3.0, abs(b2 - b1))
                ctx.setFillColor(srgb(0.68, 0.70, 0.64, active ? 0.75 : 0.42))
                ctx.fill(CGRect(x: leftB, y: by + 2.5, width: widthB, height: 4.8))
            }

            // Vertical dark iron grille bars
            ctx.setStrokeColor(srgb(0.08, 0.09, 0.05, 0.90))
            ctx.setLineWidth(1.3)
            let barCount = max(4, Int(baseW / 9.0))
            for k in 1..<barCount {
                let gx = x0 + Double(k) * (baseW / Double(barCount))
                ctx.move(to: CGPoint(x: gx, y: by))
                ctx.addLine(to: CGPoint(x: gx, y: by + baseH + 2.0))
            }
            ctx.strokePath()
            ctx.restoreGState()

            // 2. Golden-brass side shoulder caps & bottom trim bar
            ctx.setFillColor(srgb(0.88, 0.72, 0.14))
            ctx.fill(CGRect(x: x0, y: by, width: baseW, height: 3.4))
            let capW = 7.5
            ctx.fill(CGRect(x: x0, y: by, width: capW, height: 6.4))
            ctx.fill(CGRect(x: x0 + baseW - capW, y: by, width: capW, height: 6.4))

            ctx.setFillColor(srgb(1.0, 0.90, 0.42, 0.80))
            ctx.fill(CGRect(x: x0 + 1.0, y: by + 2.0, width: baseW - 2.0, height: 1.2))

            ctx.addPath(domePath)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.0)
            ctx.setLineJoin(.round)
            ctx.strokePath()

            // 3. Central glowing diamond jewel indicator (matches `zone.color` like green gem in steam_official_03!)
            let jy = by + 4.8
            let jPath = CGMutablePath()
            jPath.move(to: CGPoint(x: bx, y: jy + 4.4))
            jPath.addLine(to: CGPoint(x: bx + 5.2, y: jy))
            jPath.addLine(to: CGPoint(x: bx, y: jy - 4.0))
            jPath.addLine(to: CGPoint(x: bx - 5.2, y: jy))
            jPath.closeSubpath()

            ctx.addPath(jPath)
            if active {
                ctx.setFillColor(srgb(pal.mainR, pal.mainG, pal.mainB))
            } else {
                ctx.setFillColor(srgb(pal.darkR * 0.55, pal.darkG * 0.55, pal.darkB * 0.55))
            }
            ctx.fillPath()

            if active {
                ctx.setFillColor(srgb(1.0, 1.0, 0.95, 0.85))
                ctx.fillEllipse(in: CGRect(x: bx - 2.0, y: jy - 1.2, width: 4.0, height: 2.8))
            }

            ctx.addPath(jPath)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(1.4)
            ctx.strokePath()

            ctx.restoreGState()
        }
    }

    // MARK: - Layer 11: Carved Silver-Gray Temple Stone Push Blocks (4 Golden Corner Clasps!)

    private static func renderPushCrates(
        in ctx: CGContext,
        crates: [PushBoxRuntimeState],
        alpha: Double
    ) {
        guard !crates.isEmpty else { return }
        let s = TempleConstants.crateSize // 28.0
        let ink = srgb(0.07, 0.07, 0.04, 0.98)

        for crate in crates {
            let pos = crate.previousPosition.interpolated(to: crate.position, alpha: alpha)
            let x0 = pos.x - s * 0.5
            let y0 = pos.y
            let rect = CGRect(x: x0, y: y0, width: s, height: s)

            ctx.saveGState()

            // Subtle ground contact shadow so crate sits solidly on golden-khaki floor
            ctx.setFillColor(srgb(0.04, 0.04, 0.01, 0.28))
            ctx.fillEllipse(in: CGRect(x: x0 - 2.0, y: y0 - 2.2, width: s + 4.0, height: 4.4))

            // 1. Bevelled light silver-gray carved temple stone cube (#BCBFB8 matching FBWGL1, steam_official_01..04)
            ctx.setFillColor(srgb(0.742, 0.752, 0.728))
            ctx.fill(rect)

            // Top & left bright stone chamfer (+15% stronger bevel contrast)
            let bev = 3.2
            ctx.setFillColor(srgb(0.885, 0.895, 0.872))
            ctx.fill(CGRect(x: x0, y: y0 + s - bev, width: s, height: bev))
            ctx.fill(CGRect(x: x0, y: y0, width: bev, height: s))

            // Bottom & right shadow stone chamfer
            ctx.setFillColor(srgb(0.485, 0.495, 0.470))
            ctx.fill(CGRect(x: x0, y: y0, width: s, height: bev))
            ctx.fill(CGRect(x: x0 + s - bev, y: y0, width: bev, height: s))

            // Inner stone face
            let innerRect = rect.insetBy(dx: bev, dy: bev)
            ctx.setFillColor(srgb(0.720, 0.730, 0.706))
            ctx.fill(innerRect)

            // 2. Crisp carved ancient spiral & circular totem relief in center of stone block
            let cx = pos.x
            let cy = pos.y + s * 0.5
            ctx.setStrokeColor(srgb(0.42, 0.43, 0.40, 0.86))
            ctx.setLineWidth(1.45)
            ctx.strokeEllipse(in: CGRect(x: cx - 8.6, y: cy - 8.6, width: 17.2, height: 17.2))

            let spiral = CGMutablePath()
            let turns = 22
            for k in 0...turns {
                let t = Double(k) / Double(turns)
                let ang = t * .pi * 3.2 + 0.4
                let rad = 1.2 + t * 6.4
                let pt = CGPoint(x: cx + cos(ang) * rad, y: cy + sin(ang) * rad)
                if k == 0 { spiral.move(to: pt) }
                else { spiral.addLine(to: pt) }
            }
            ctx.addPath(spiral)
            ctx.setStrokeColor(srgb(0.39, 0.40, 0.37, 0.86))
            ctx.setLineWidth(1.65)
            ctx.setLineCap(.round)
            ctx.strokePath()

            ctx.saveGState()
            ctx.translateBy(x: -0.7, y: 0.7)
            ctx.addPath(spiral)
            ctx.setStrokeColor(srgb(0.93, 0.94, 0.91, 0.72))
            ctx.setLineWidth(1.10)
            ctx.strokePath()
            ctx.restoreGState()

            // Crisp dark-umber outer stone outline (+20% sharper contrast against khaki floor)
            ctx.setStrokeColor(srgb(0.05, 0.05, 0.02, 0.99))
            ctx.setLineWidth(2.45)
            ctx.setLineJoin(.round)
            ctx.stroke(rect)

            // 3. Four Iconic Bright Golden-Yellow Corner L-Clasps (#F5CA16 matching FBWGL1 & steam_official_01..04!)
            let arm: Double = 8.6
            let thick: Double = 4.5
            let corners: [(ox: Double, oy: Double, sx: Double, sy: Double)] = [
                (x0, y0, 1.0, 1.0),                 // Bottom-Left
                (x0 + s, y0, -1.0, 1.0),            // Bottom-Right
                (x0, y0 + s, 1.0, -1.0),            // Top-Left
                (x0 + s, y0 + s, -1.0, -1.0)        // Top-Right
            ]

            for c in corners {
                let clasp = CGMutablePath()
                clasp.move(to: CGPoint(x: c.ox, y: c.oy))
                clasp.addLine(to: CGPoint(x: c.ox + c.sx * arm, y: c.oy))
                clasp.addLine(to: CGPoint(x: c.ox + c.sx * arm, y: c.oy + c.sy * thick))
                clasp.addLine(to: CGPoint(x: c.ox + c.sx * thick, y: c.oy + c.sy * thick))
                clasp.addLine(to: CGPoint(x: c.ox + c.sx * thick, y: c.oy + c.sy * arm))
                clasp.addLine(to: CGPoint(x: c.ox, y: c.oy + c.sy * arm))
                clasp.closeSubpath()

                ctx.addPath(clasp)
                ctx.setFillColor(srgb(0.93, 0.78, 0.14))
                ctx.fillPath()

                // Bright gold glint dot on corner
                ctx.setFillColor(srgb(1.0, 0.95, 0.55, 0.90))
                let gx = min(c.ox, c.ox + c.sx * 2.6) + 0.6
                let gy = min(c.oy, c.oy + c.sy * 2.6) + 0.6
                ctx.fill(CGRect(x: gx, y: gy, width: 1.8, height: 1.8))

                ctx.addPath(clasp)
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(1.45)
                ctx.setLineJoin(.round)
                ctx.strokePath()
            }

            ctx.restoreGState()
        }
    }
}
