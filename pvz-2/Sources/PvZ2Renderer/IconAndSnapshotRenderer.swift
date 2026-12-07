import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import PvZ2Core

public enum IconAndSnapshotRenderer {
    /// Renders an offscreen @2x (or custom scale) PNG snapshot of `engine` with zero GUI windows.
    @discardableResult
    public static func saveSnapshotPNG(
        engine: GameEngine,
        to url: URL,
        scale: Int = 2,
        showTrainerCardPreview: Bool = false
    ) throws -> (width: Int, height: Int) {
        let s = max(1, min(3, scale))
        let w = Int(PvZ2Constants.logicalWidth) * s
        let h = Int(PvZ2Constants.logicalHeight) * s
        let rowBytes = ((w * 4) + 63) & ~63
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: rowBytes,
            space: ArtPalette.srgb,
            bitmapInfo: bitmapInfo
        ) else {
            throw NSError(domain: "PvZ2Snapshot", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate CGContext"])
        }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        WorldAndBattleRenderer.render(
            ctx: ctx,
            engine: engine,
            pixelWidth: w,
            pixelHeight: h,
            showTrainerCardPreview: showTrainerCardPreview
        )

        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "PvZ2Snapshot", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to make CGImage"])
        }

        try writePNG(cgImage: cgImage, to: url)
        return (w, h)
    }

    /// Renders the bespoke macOS squircle AppIcon (16px...1024px):
    /// Spacetime portal vortex + Glowing Neon Plant Food Leaf Aura + Time-Travel Goggles Sunflower & Peashooter + Metallic Gold "2" Crest!
    public static func renderAppIconPNG(size: Int, to url: URL) throws {
        let dim = max(16, min(2048, size))
        let rowBytes = ((dim * 4) + 63) & ~63
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

        guard let ctx = CGContext(
            data: nil,
            width: dim,
            height: dim,
            bitsPerComponent: 8,
            bytesPerRow: rowBytes,
            space: ArtPalette.srgb,
            bitmapInfo: bitmapInfo
        ) else {
            throw NSError(domain: "PvZ2Icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to allocate icon CGContext"])
        }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        // Flip to 1024x1024 top-left Y-down design space
        let k = CGFloat(dim) / 1024.0
        ctx.translateBy(x: 0, y: CGFloat(dim))
        ctx.scaleBy(x: k, y: -k)

        let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsCtx

        // Clear outer transparent margin for authentic macOS Big Sur / Sequoia / Tahoe squircle
        ctx.clear(CGRect(x: 0, y: 0, width: 1024, height: 1024))

        let squircleRect = CGRect(x: 68, y: 68, width: 888, height: 888)
        let squirclePath = CGPath(roundedRect: squircleRect, cornerWidth: 204, cornerHeight: 204, transform: nil)

        ctx.saveGState()
        ctx.addPath(squirclePath)
        ctx.clip()

        // 1. Deep Spacetime Portal Gradient Background
        if let bgGrad = CGGradient(
            colorsSpace: ArtPalette.srgb,
            colors: [
                ArtPalette.color(0x00B4D8),
                ArtPalette.color(0x3A0CA3),
                ArtPalette.color(0x10002B)
            ] as CFArray,
            locations: [0.0, 0.55, 1.0]
        ) {
            ctx.drawRadialGradient(
                bgGrad,
                startCenter: CGPoint(x: 512, y: 420),
                startRadius: 40,
                endCenter: CGPoint(x: 512, y: 512),
                endRadius: 620,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Swirling Spacetime Rings
        for r in [180.0, 275.0, 370.0] {
            ctx.setStrokeColor(ArtPalette.color(0x90E0EF, alpha: 0.28))
            ctx.setLineWidth(14)
            ctx.strokeEllipse(in: CGRect(x: 512 - r, y: 460 - r * 0.85, width: r * 2, height: r * 1.7))
        }

        // Egyptian & Future Lawn Terrace at bottom of icon
        ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: 68, y: 690, width: 888, height: 270), radius: 0, topHex: 0x38B000, bottomHex: 0x1B4332)

        // 2. Giant Glowing Plant Food Leaf Aura at Top-Left
        ArtPalette.drawGlowingPlantFoodLeaf(ctx, center: CGPoint(x: 256, y: 262), radius: 86)

        // 3. Hero Time-Travel Sunflower (Center-Left) & Peashooter (Center-Right)
        PlantAndZombieSprites.drawPlant(ctx, kind: .sunflower, center: CGPoint(x: 376, y: 530), scale: 6.4, tier: 5, plantFoodActive: true)
        PlantAndZombieSprites.drawPlant(ctx, kind: .peashooter, center: CGPoint(x: 668, y: 548), scale: 6.1, tier: 5, plantFoodActive: false)

        // Brass Time-Travel Goggles with leather strap on Sunflower's brow!
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 274, y: 408, width: 204, height: 22), radius: 10, fillHex: 0x582F0E, strokeHex: 0x1E140C, lineWidth: 6)
        for gx in [340.0, 414.0] {
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: gx, y: 418), radius: 33, lightHex: 0x90E0EF, darkHex: 0x0077B6, strokeHex: 0xFFB703, lineWidth: 11)
        }

        // 4. Iconic Metallic Gold "2" Emblem at Bottom-Right!
        if dim >= 32 {
            let badgeRect = CGRect(x: 668, y: 642, width: 236, height: 256)
            ArtPalette.fillVerticalGradientRect(ctx, rect: badgeRect, radius: 58, topHex: 0xFFF3B0, bottomHex: 0xF48C06, strokeHex: 0x3D2314, lineWidth: 14)
            ArtPalette.drawText("2", in: CGRect(x: 668, y: 652, width: 236, height: 240), size: 192, weight: .black, hex: 0x9B2226, align: .center)
        }

        ctx.restoreGState()

        // Crisp Outer Bevel Border
        ctx.addPath(squirclePath)
        ctx.setStrokeColor(ArtPalette.color(0xFFD60A, alpha: 0.88))
        ctx.setLineWidth(max(8.0, 14.0))
        ctx.strokePath()

        NSGraphicsContext.restoreGraphicsState()

        guard let cgImage = ctx.makeImage() else {
            throw NSError(domain: "PvZ2Icon", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create icon CGImage"])
        }
        try writePNG(cgImage: cgImage, to: url)
    }

    private static func writePNG(cgImage: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "PvZ2ImageIO", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "PvZ2ImageIO", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG"])
        }
    }
}
