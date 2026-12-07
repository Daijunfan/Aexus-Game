import AppKit
import CoreGraphics
import CoreText
import DoubleEdgedCore
import Foundation

public struct RenderedAssetItem: Codable, Equatable, Sendable {
    public let name: String
    public let path: String
    public let width: Int
    public let height: Int
}

public enum CatalogArtworkRenderer {
    public static func renderAllAssets(to outputDirectory: URL, framesDirectory: URL? = nil) throws -> [RenderedAssetItem] {
        let fm = FileManager.default
        try fm.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let resolvedFrames: URL = try {
            if let explicit = framesDirectory, fm.fileExists(atPath: explicit.path) {
                return explicit
            }
            if let playerRoot = OriginalResources.locatePlayerRoot() {
                let candidate = playerRoot.appendingPathComponent("frames", isDirectory: true)
                if fm.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
            throw NSError(
                domain: "DoubleEdgedArt",
                code: 10,
                userInfo: [NSLocalizedDescriptionKey: "OriginalPlayer/frames directory with genuine @2x SWF captures not found"]
            )
        }()

        let titleImg = try loadPNG(resolvedFrames.appendingPathComponent("title.png"))
        let mapImg = try loadPNG(resolvedFrames.appendingPathComponent("level_select.png"))
        let coopImg = try loadPNG(resolvedFrames.appendingPathComponent("coop_stage1.png"))
        let talosImg = try loadPNG(resolvedFrames.appendingPathComponent("boss_talos.png"))
        let minotaurImg = try loadPNG(resolvedFrames.appendingPathComponent("boss_minotaur.png"))
        let medusaImg = try loadPNG(resolvedFrames.appendingPathComponent("boss_medusa.png"))
        let behemothImg = try loadPNG(resolvedFrames.appendingPathComponent("boss_behemoth.png"))

        var results: [RenderedAssetItem] = []

        // 1. Cover (1200x900) — Authentic SWF Title Screen + 3 Boss Action Medallions
        let coverCG = try renderCover(title: titleImg, talos: talosImg, medusa: medusaImg, behemoth: behemothImg)
        let coverURL = outputDirectory.appendingPathComponent("cover.png")
        try savePNG(coverCG, to: coverURL)
        results.append(RenderedAssetItem(name: "cover.png", path: coverURL.path, width: coverCG.width, height: coverCG.height))

        // 2. Hero Banner (1920x620) — Panoramic Old Games Hub Header
        let heroCG = try renderHero(title: titleImg, coop: coopImg, talos: talosImg, minotaur: minotaurImg, behemoth: behemothImg)
        let heroURL = outputDirectory.appendingPathComponent("hero.png")
        try savePNG(heroCG, to: heroURL)
        results.append(RenderedAssetItem(name: "hero.png", path: heroURL.path, width: heroCG.width, height: heroCG.height))

        // 3. Genuine 2x Gameplay Screenshots (1100x800, crisp nearest-neighbor pixel fidelity)
        let directExports: [(String, CGImage)] = [
            ("shot1.png", coopImg),
            ("shot2.png", talosImg),
            ("shot3.png", medusaImg),
            ("shot4.png", behemothImg),
            ("title.png", titleImg),
            ("level-select.png", mapImg),
            ("boss-minotaur.png", minotaurImg)
        ]
        for (fileName, img) in directExports {
            let dest = outputDirectory.appendingPathComponent(fileName)
            try savePNG(img, to: dest)
            results.append(RenderedAssetItem(name: fileName, path: dest.path, width: img.width, height: img.height))
        }

        return results
    }

    public static func renderSnapshotScene(_ scene: String, scale: Int = 2) throws -> CGImage {
        guard let playerRoot = OriginalResources.locatePlayerRoot() else {
            throw NSError(domain: "DoubleEdgedArt", code: 11, userInfo: [NSLocalizedDescriptionKey: "OriginalPlayer not found"])
        }
        let framesDir = playerRoot.appendingPathComponent("frames", isDirectory: true)
        let fileMap: [String: String] = [
            "title": "title.png",
            "level-select": "level_select.png",
            "coop-1-1": "coop_stage1.png",
            "talos": "boss_talos.png",
            "minotaur": "boss_minotaur.png",
            "medusa": "boss_medusa.png",
            "behemoth": "boss_behemoth.png"
        ]
        guard let fileName = fileMap[scene.lowercased()] else {
            throw NSError(
                domain: "DoubleEdgedArt",
                code: 12,
                userInfo: [NSLocalizedDescriptionKey: "Unknown scene '\(scene)'. Expected one of: \(fileMap.keys.sorted().joined(separator: ", "))"]
            )
        }
        let raw = try loadPNG(framesDir.appendingPathComponent(fileName))
        let targetW = DoubleEdgedMetadata.stageWidth * max(1, min(4, scale))
        let targetH = DoubleEdgedMetadata.stageHeight * max(1, min(4, scale))
        if raw.width == targetW && raw.height == targetH {
            return raw
        }
        let ctx = try makeContext(width: targetW, height: targetH)
        ctx.interpolationQuality = .none
        ctx.draw(raw, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
        guard let scaled = ctx.makeImage() else {
            throw NSError(domain: "DoubleEdgedArt", code: 13, userInfo: [NSLocalizedDescriptionKey: "Failed to scale snapshot"])
        }
        return scaled
    }

    public static func savePNG(_ image: CGImage, to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "DoubleEdgedArt", code: 14, userInfo: [NSLocalizedDescriptionKey: "PNG encoding failed"])
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    private static func loadPNG(_ url: URL) throws -> CGImage {
        guard let dataProvider = CGDataProvider(url: url as CFURL),
              let image = CGImage(pngDataProviderSource: dataProvider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw NSError(domain: "DoubleEdgedArt", code: 15, userInfo: [NSLocalizedDescriptionKey: "Unable to load PNG at \(url.path)"])
        }
        return image
    }

    private static func makeContext(width: Int, height: Int) throws -> CGContext {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "DoubleEdgedArt", code: 16, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext"])
        }
        return ctx
    }

    private static func renderCover(
        title: CGImage,
        talos: CGImage,
        medusa: CGImage,
        behemoth: CGImage
    ) throws -> CGImage {
        let w = 1200
        let h = 900
        let ctx = try makeContext(width: w, height: h)
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        // Deep obsidian-bronze frame
        if let grad = CGGradient(
            colorsSpace: cs,
            colors: [rgba(44, 24, 15), rgba(18, 12, 11)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 600, y: 900), end: CGPoint(x: 600, y: 0), options: [])
        }

        // Main genuine Nitrome Title Screen in upper frame (pixel-sharp)
        let mainRect = CGRect(x: 78, y: 248, width: 1044, height: 612)
        drawFramedScreenshot(in: ctx, image: title, rect: mainRect, cornerRadius: 20, borderAlpha: 0.65)

        // Three Boss battle preview cards across bottom strip
        let cardW: CGFloat = 332
        let cardH: CGFloat = 194
        let gap: CGFloat = 24
        let startX: CGFloat = 78
        let cardY: CGFloat = 28
        let cards: [(CGImage, String)] = [
            (talos, "1-4 · TALOS COLOSSUS"),
            (medusa, "3-2 · MEDUSA SANCTUM"),
            (behemoth, "3-4 · BEHEMOTH FINALE")
        ]
        for (idx, (img, caption)) in cards.enumerated() {
            let r = CGRect(x: startX + CGFloat(idx) * (cardW + gap), y: cardY, width: cardW, height: cardH)
            drawFramedScreenshot(in: ctx, image: img, rect: r, cornerRadius: 14, borderAlpha: 0.55)
            drawPillBadge(
                in: ctx,
                text: caption,
                rect: CGRect(x: r.minX + 12, y: r.minY + 10, width: r.width - 24, height: 26)
            )
        }

        // Outer gold hairline frame
        ctx.setStrokeColor(rgba(244, 198, 98, 0.36))
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: 18, y: 18, width: CGFloat(w - 36), height: CGFloat(h - 36)))
        guard let out = ctx.makeImage() else {
            throw NSError(domain: "DoubleEdgedArt", code: 17, userInfo: [NSLocalizedDescriptionKey: "Failed to make cover image"])
        }
        return out
    }

    private static func renderHero(
        title: CGImage,
        coop: CGImage,
        talos: CGImage,
        minotaur: CGImage,
        behemoth: CGImage
    ) throws -> CGImage {
        let w = 1920
        let h = 620
        let ctx = try makeContext(width: w, height: h)
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        if let bg = CGGradient(
            colorsSpace: cs,
            colors: [rgba(38, 20, 14), rgba(19, 12, 12), rgba(12, 9, 11)] as CFArray,
            locations: [0.0, 0.55, 1.0]
        ) {
            ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: 620), end: CGPoint(x: 1920, y: 0), options: [])
        }

        // Left-center showcase: Authentic Nitrome Title Screen + Co-Op & Boss Triptych on right
        drawFramedScreenshot(in: ctx, image: title, rect: CGRect(x: 48, y: 42, width: 736, height: 536), cornerRadius: 20, borderAlpha: 0.72)

        let rightTopW: CGFloat = 524
        let rightTopH: CGFloat = 258
        drawFramedScreenshot(in: ctx, image: coop, rect: CGRect(x: 812, y: 320, width: rightTopW, height: rightTopH), cornerRadius: 16, borderAlpha: 0.55)
        drawFramedScreenshot(in: ctx, image: talos, rect: CGRect(x: 1356, y: 320, width: 516, height: rightTopH), cornerRadius: 16, borderAlpha: 0.55)
        drawFramedScreenshot(in: ctx, image: minotaur, rect: CGRect(x: 812, y: 42, width: rightTopW, height: rightTopH), cornerRadius: 16, borderAlpha: 0.55)
        drawFramedScreenshot(in: ctx, image: behemoth, rect: CGRect(x: 1356, y: 42, width: 516, height: rightTopH), cornerRadius: 16, borderAlpha: 0.55)

        drawPillBadge(in: ctx, text: "DOUBLE EDGED · 双刃战士 (NITROME, 2009) · 100% ORIGINAL SWF", rect: CGRect(x: 72, y: 58, width: 520, height: 32))

        guard let out = ctx.makeImage() else {
            throw NSError(domain: "DoubleEdgedArt", code: 18, userInfo: [NSLocalizedDescriptionKey: "Failed to make hero image"])
        }
        return out
    }

    private static func drawFramedScreenshot(
        in ctx: CGContext,
        image: CGImage,
        rect: CGRect,
        cornerRadius: CGFloat,
        borderAlpha: CGFloat
    ) {
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 22, color: rgba(0, 0, 0, 0.58))
        ctx.setFillColor(rgba(12, 10, 10))
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.interpolationQuality = .none
        // Aspect-fill cleanly with zero distortion
        let imgAspect = CGFloat(image.width) / CGFloat(max(1, image.height))
        let boxAspect = rect.width / max(1, rect.height)
        let drawRect: CGRect
        if imgAspect > boxAspect {
            let drawW = rect.height * imgAspect
            drawRect = CGRect(x: rect.midX - drawW * 0.5, y: rect.minY, width: drawW, height: rect.height)
        } else {
            let drawH = rect.width / imgAspect
            drawRect = CGRect(x: rect.minX, y: rect.midY - drawH * 0.5, width: rect.width, height: drawH)
        }
        ctx.draw(image, in: drawRect)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(rgba(244, 198, 98, borderAlpha))
        ctx.setLineWidth(2.5)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawPillBadge(in ctx: CGContext, text: String, rect: CGRect) {
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        let pill = CGPath(roundedRect: rect, cornerWidth: rect.height * 0.5, cornerHeight: rect.height * 0.5, transform: nil)
        ctx.saveGState()
        ctx.setFillColor(rgba(16, 11, 10, 0.84))
        ctx.addPath(pill)
        ctx.fillPath()
        ctx.setStrokeColor(rgba(244, 198, 98, 0.65))
        ctx.setLineWidth(1.5)
        ctx.addPath(pill)
        ctx.strokePath()

        let font = CTFontCreateWithName("SFProDisplay-Bold" as CFString, 13.0, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): rgba(252, 228, 158)
        ]
        let attrStr = NSAttributedString(string: text, attributes: attrs)
        let line = CTLineCreateWithAttributedString(attrStr)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let textW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        ctx.textPosition = CGPoint(
            x: rect.midX - textW * 0.5,
            y: rect.midY - (ascent - descent) * 0.5
        )
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
