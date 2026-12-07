import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import TankCore

/// Composes Old Games Hub store artwork (`cover.png`, `hero.png`, `shot1..4.png`)
/// and single-game snapshots directly from real captured frames under `OriginalPlayer/editions/`.
public enum TankArtworkRenderer: Sendable {
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    public static func renderAllAssets(
        catalog: TankCatalog,
        resourcesRoot: URL,
        outputDirectory: URL
    ) throws -> [URL] {
        try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let representatives = pickRepresentatives(from: catalog, resourcesRoot: resourcesRoot)
        var outputs: [URL] = []

        let coverURL = outputDirectory.appendingPathComponent("cover.png")
        let coverImage = try renderCover(representatives: representatives, totalCount: catalog.games.count, resourcesRoot: resourcesRoot)
        try TankIconRenderer.writePNG(coverImage, to: coverURL)
        outputs.append(coverURL)

        let heroURL = outputDirectory.appendingPathComponent("hero.png")
        let heroImage = try renderHero(representatives: representatives, totalCount: catalog.games.count, resourcesRoot: resourcesRoot)
        try TankIconRenderer.writePNG(heroImage, to: heroURL)
        outputs.append(heroURL)

        for idx in 0..<4 {
            let shotURL = outputDirectory.appendingPathComponent("shot\(idx + 1).png")
            let game = idx < representatives.count ? representatives[idx] : catalog.games.first
            let shotImage = try renderShowcaseShot(game: game, resourcesRoot: resourcesRoot)
            try TankIconRenderer.writePNG(shotImage, to: shotURL)
            outputs.append(shotURL)
        }

        return outputs
    }

    public static func renderSnapshot(
        game: TankGame,
        scene: String,
        resourcesRoot: URL,
        outputURL: URL,
        scale: Int = 2
    ) throws {
        let clampedScale = max(1, min(3, scale))
        let width = 600 * clampedScale
        let height = 450 * clampedScale

        let primaryName = (scene == "cover" || scene == "title") ? "cover" : "gameplay"
        let fallbackName = primaryName == "cover" ? "gameplay" : "cover"
        let source = loadImage(named: primaryName, for: game, in: resourcesRoot)
            ?? loadImage(named: fallbackName, for: game, in: resourcesRoot)

        let image = try drawContext(width: width, height: height) { ctx in
            ctx.setFillColor(rgba(12, 16, 14, 1))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

            if let source {
                drawAspectFill(source, in: CGRect(x: 0, y: 0, width: width, height: height), ctx: ctx)
            } else {
                drawFallbackCard(game: game, in: CGRect(x: 0, y: 0, width: width, height: height), ctx: ctx)
            }
        }
        try TankIconRenderer.writePNG(image, to: outputURL)
    }

    // MARK: - Selection

    private static func pickRepresentatives(from catalog: TankCatalog, resourcesRoot: URL) -> [TankGame] {
        var picked: [TankGame] = []
        var usedIDs = Set<String>()

        // One flagship entry per category first, preferring entries with real captured frames.
        for category in TankCategory.allCases {
            let candidates = catalog.games(in: category)
            if let withFrames = candidates.first(where: { hasAnyFrame(for: $0, in: resourcesRoot) }) {
                picked.append(withFrames)
                usedIDs.insert(withFrames.id)
            } else if let first = candidates.first {
                picked.append(first)
                usedIDs.insert(first.id)
            }
        }

        for game in catalog.games where !usedIDs.contains(game.id) {
            if hasAnyFrame(for: game, in: resourcesRoot) {
                picked.append(game)
                usedIDs.insert(game.id)
            }
            if picked.count >= 6 { break }
        }
        return picked
    }

    private static func hasAnyFrame(for game: TankGame, in resourcesRoot: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: game.imageURL("cover", in: resourcesRoot).path)
            || fm.fileExists(atPath: game.imageURL("gameplay", in: resourcesRoot).path)
    }

    private static func loadImage(named name: String, for game: TankGame, in resourcesRoot: URL) -> CGImage? {
        let url = game.imageURL(name, in: resourcesRoot)
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    // MARK: - Artwork Compositors

    private static func renderCover(
        representatives: [TankGame],
        totalCount: Int,
        resourcesRoot: URL
    ) throws -> CGImage {
        let width = 1200
        let height = 900
        return try drawContext(width: width, height: height) { ctx in
            let full = CGRect(x: 0, y: 0, width: width, height: height)
            ctx.setFillColor(rgba(14, 18, 16, 1))
            ctx.fill(full)

            // 2x2 real-frame mosaic across the four tank genres
            let tileW: CGFloat = 588
            let tileH: CGFloat = 438
            let positions = [
                CGRect(x: 8, y: 454, width: tileW, height: tileH),
                CGRect(x: 604, y: 454, width: tileW, height: tileH),
                CGRect(x: 8, y: 8, width: tileW, height: tileH),
                CGRect(x: 604, y: 8, width: tileW, height: tileH)
            ]

            for (idx, tile) in positions.enumerated() {
                let game = idx < representatives.count ? representatives[idx] : representatives.first
                ctx.saveGState()
                let clipPath = CGPath(roundedRect: tile, cornerWidth: 18, cornerHeight: 18, transform: nil)
                ctx.addPath(clipPath)
                ctx.clip()

                if let game, let img = loadImage(named: "cover", for: game, in: resourcesRoot)
                    ?? loadImage(named: "gameplay", for: game, in: resourcesRoot) {
                    drawAspectFill(img, in: tile, ctx: ctx)
                } else if let game {
                    drawFallbackCard(game: game, in: tile, ctx: ctx)
                }
                ctx.restoreGState()

                ctx.addPath(clipPath)
                ctx.setStrokeColor(rgba(255, 255, 255, 0.16))
                ctx.setLineWidth(2.0)
                ctx.strokePath()
            }

            // Vignette & bottom title band
            let band = CGGradient(
                colorsSpace: colorSpace,
                colors: [rgba(8, 12, 10, 0.94), rgba(8, 12, 10, 0.72), rgba(8, 12, 10, 0.0)] as CFArray,
                locations: [0.0, 0.55, 1.0]
            )!
            ctx.drawLinearGradient(
                band,
                start: CGPoint(x: 600, y: 0),
                end: CGPoint(x: 600, y: 340),
                options: []
            )

            // Gold tactical rule
            ctx.setFillColor(rgba(242, 186, 54, 0.92))
            ctx.fill(CGRect(x: 56, y: 176, width: 78, height: 6))

            drawText(
                "TANK CLASSICS",
                at: CGPoint(x: 56, y: 112),
                size: 58,
                weight: .heavy,
                color: NSColor(calibratedRed: 0.97, green: 0.96, blue: 0.92, alpha: 1.0),
                in: ctx
            )
            let subtitle = "经典坦克大战终极典藏合集  ·  \(max(1, totalCount)) 款原版与无敌版离线收录"
            drawText(
                subtitle,
                at: CGPoint(x: 56, y: 58),
                size: 24,
                weight: .medium,
                color: NSColor(calibratedRed: 0.82, green: 0.86, blue: 0.80, alpha: 0.95),
                in: ctx
            )
        }
    }

    private static func renderHero(
        representatives: [TankGame],
        totalCount: Int,
        resourcesRoot: URL
    ) throws -> CGImage {
        let width = 1600
        let height = 900
        return try drawContext(width: width, height: height) { ctx in
            let bgGrad = CGGradient(
                colorsSpace: colorSpace,
                colors: [rgba(24, 34, 28, 1), rgba(10, 14, 12, 1)] as CFArray,
                locations: [0.0, 1.0]
            )!
            ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: 900), end: CGPoint(x: 1600, y: 0), options: [])

            // Right-side 2x2 showcase of authentic gameplay frames
            let tileW: CGFloat = 468
            let tileH: CGFloat = 392
            let tiles = [
                CGRect(x: 620, y: 472, width: tileW, height: tileH),
                CGRect(x: 1104, y: 472, width: tileW, height: tileH),
                CGRect(x: 620, y: 64, width: tileW, height: tileH),
                CGRect(x: 1104, y: 64, width: tileW, height: tileH)
            ]

            for (idx, tile) in tiles.enumerated() {
                let game = idx < representatives.count ? representatives[idx] : representatives.first
                let path = CGPath(roundedRect: tile, cornerWidth: 20, cornerHeight: 20, transform: nil)
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                if let game, let img = loadImage(named: "gameplay", for: game, in: resourcesRoot)
                    ?? loadImage(named: "cover", for: game, in: resourcesRoot) {
                    drawAspectFill(img, in: tile, ctx: ctx)
                } else if let game {
                    drawFallbackCard(game: game, in: tile, ctx: ctx)
                }
                ctx.restoreGState()

                ctx.addPath(path)
                ctx.setStrokeColor(rgba(220, 236, 214, 0.22))
                ctx.setLineWidth(2.5)
                ctx.strokePath()
            }

            // Left editorial vignette
            let leftShade = CGGradient(
                colorsSpace: colorSpace,
                colors: [rgba(10, 14, 12, 0.98), rgba(10, 14, 12, 0.88), rgba(10, 14, 12, 0.0)] as CFArray,
                locations: [0.0, 0.62, 1.0]
            )!
            ctx.drawLinearGradient(
                leftShade,
                start: CGPoint(x: 0, y: 450),
                end: CGPoint(x: 780, y: 450),
                options: []
            )

            // Emblem icon on upper left
            if let icon = try? TankIconRenderer.renderIcon(size: 256) {
                ctx.draw(icon, in: CGRect(x: 64, y: 610, width: 168, height: 168))
            }

            drawText(
                "TANK CLASSICS",
                at: CGPoint(x: 72, y: 500),
                size: 56,
                weight: .heavy,
                color: NSColor(calibratedRed: 0.97, green: 0.96, blue: 0.92, alpha: 1.0),
                in: ctx
            )
            drawText(
                "经典坦克大战终极典藏合集",
                at: CGPoint(x: 72, y: 432),
                size: 32,
                weight: .bold,
                color: NSColor(calibratedRed: 0.95, green: 0.76, blue: 0.28, alpha: 1.0),
                in: ctx
            )
            drawText(
                "FC 红白机 · 闯关升级 · 双人迷宫 · 弹道爆破",
                at: CGPoint(x: 72, y: 372),
                size: 21,
                weight: .medium,
                color: NSColor(calibratedRed: 0.80, green: 0.85, blue: 0.79, alpha: 0.92),
                in: ctx
            )
            drawText(
                "\(max(1, totalCount)) 款真原版 ROM / SWF  ·  原版 / 无敌版一键切换  ·  全离线双引擎",
                at: CGPoint(x: 72, y: 324),
                size: 18,
                weight: .regular,
                color: NSColor(calibratedRed: 0.68, green: 0.74, blue: 0.68, alpha: 0.9),
                in: ctx
            )
        }
    }

    private static func renderShowcaseShot(game: TankGame?, resourcesRoot: URL) throws -> CGImage {
        let width = 1200
        let height = 900
        return try drawContext(width: width, height: height) { ctx in
            let full = CGRect(x: 0, y: 0, width: width, height: height)
            ctx.setFillColor(rgba(10, 14, 12, 1))
            ctx.fill(full)

            if let game, let img = loadImage(named: "gameplay", for: game, in: resourcesRoot)
                ?? loadImage(named: "cover", for: game, in: resourcesRoot) {
                drawAspectFill(img, in: full, ctx: ctx)
            } else if let game {
                drawFallbackCard(game: game, in: full, ctx: ctx)
            }

            if let game {
                // Minimal lower-left frosted pill caption
                let pillRect = CGRect(x: 34, y: 30, width: 520, height: 68)
                let pillPath = CGPath(roundedRect: pillRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
                ctx.addPath(pillPath)
                ctx.setFillColor(rgba(10, 14, 12, 0.78))
                ctx.fillPath()
                ctx.addPath(pillPath)
                ctx.setStrokeColor(rgba(255, 255, 255, 0.18))
                ctx.setLineWidth(1.5)
                ctx.strokePath()

                drawText(
                    game.fullName,
                    at: CGPoint(x: 54, y: 58),
                    size: 21,
                    weight: .bold,
                    color: NSColor(calibratedRed: 0.97, green: 0.96, blue: 0.92, alpha: 1.0),
                    in: ctx
                )
                drawText(
                    "\(game.category.displayName)  ·  \(game.runtime.displayName)  ·  \(game.playersBadge)",
                    at: CGPoint(x: 54, y: 38),
                    size: 13,
                    weight: .medium,
                    color: NSColor(calibratedRed: 0.80, green: 0.86, blue: 0.80, alpha: 0.9),
                    in: ctx
                )
            }
        }
    }

    // MARK: - Drawing Primitives

    private static func drawContext(width: Int, height: Int, body: (CGContext) -> Void) throws -> CGImage {
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw TankRendererError.contextCreationFailed
        }
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        body(ctx)
        guard let image = ctx.makeImage() else {
            throw TankRendererError.imageExtractionFailed
        }
        return image
    }

    private static func drawAspectFill(_ image: CGImage, in rect: CGRect, ctx: CGContext) {
        let imgW = CGFloat(image.width)
        let imgH = CGFloat(image.height)
        guard imgW > 0, imgH > 0 else { return }
        let scale = max(rect.width / imgW, rect.height / imgH)
        let drawW = imgW * scale
        let drawH = imgH * scale
        let drawRect = CGRect(
            x: rect.midX - drawW / 2.0,
            y: rect.midY - drawH / 2.0,
            width: drawW,
            height: drawH
        )
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.draw(image, in: drawRect)
        ctx.restoreGState()
    }

    private static func drawFallbackCard(game: TankGame, in rect: CGRect, ctx: CGContext) {
        let grad = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(32, 46, 38, 1), rgba(14, 20, 16, 1)] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
        drawText(
            game.title,
            at: CGPoint(x: rect.minX + 28, y: rect.midY + 6),
            size: 28,
            weight: .bold,
            color: NSColor(calibratedRed: 0.95, green: 0.94, blue: 0.89, alpha: 1.0),
            in: ctx
        )
        drawText(
            "\(game.englishTitle) · \(game.year)",
            at: CGPoint(x: rect.minX + 28, y: rect.midY - 24),
            size: 16,
            weight: .medium,
            color: NSColor(calibratedRed: 0.72, green: 0.78, blue: 0.72, alpha: 0.9),
            in: ctx
        )
    }

    private static func drawText(
        _ string: String,
        at point: CGPoint,
        size: CGFloat,
        weight: NSFont.Weight,
        color: NSColor,
        in ctx: CGContext
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color
        ]
        let attr = NSAttributedString(string: string, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attr)
        ctx.saveGState()
        ctx.textPosition = point
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(colorSpace: colorSpace, components: [r / 255.0, g / 255.0, b / 255.0, a])!
    }
}
