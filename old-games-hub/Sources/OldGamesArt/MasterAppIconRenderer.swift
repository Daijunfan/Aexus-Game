import Foundation
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Darwin
import OldGamesCore

public enum MasterAppIconError: Error, LocalizedError, Sendable {
    case contextAllocationFailed(size: Int)
    case pngDestinationCreationFailed(path: String)
    case pngFinalizeFailed(path: String)
    case icnsWriteFailed(path: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case let .contextAllocationFailed(size):
            return "Failed to allocate CoreGraphics bitmap context for size \(size)x\(size)."
        case let .pngDestinationCreationFailed(path):
            return "Failed to create PNG image destination at '\(path)'."
        case let .pngFinalizeFailed(path):
            return "Failed to finalize PNG output at '\(path)'."
        case let .icnsWriteFailed(path, reason):
            return "Failed to compile ICNS at '\(path)': \(reason)"
        }
    }
}

public enum MasterAppIconRenderer {

    // MARK: - Public Contract API

    /// Renders the unified Aexus-family pure black-and-white 'G' icon.
    /// - When `fullBleedForICNS` is true (used by `compileICNS`), outputs full-bleed opaque #000000 + #FFFFFF (1024x1024)
    ///   matching Aexus-Note / Reader / Aexus Lab so macOS Tahoe clips the squircle natively without adding silver 3D bevels.
    /// - Otherwise masks cleanly into a macOS squircle with transparent outer corners for in-app UI (sidebar, About, snapshots).
    public static func renderIconCGImage(size: Int = 1024, fullBleedForICNS: Bool = false) -> CGImage {
        let targetSize = max(16, min(2048, size))

        if let master = EmbeddedGIconData.fullBleedMasterCGImage {
            if fullBleedForICNS {
                if master.width == targetSize && master.height == targetSize {
                    return master
                }
                if let scaled = downsampleCGImage(master, to: targetSize) {
                    return scaled
                }
                return master
            }
            if let masked = renderSquircleMasked(master, size: targetSize) {
                return masked
            }
            return master
        }

        // Supersample small Dock/Finder list sizes at 2x for crisp optical anti-aliasing
        let renderSize = targetSize <= 64 ? targetSize * 2 : targetSize
        let detailLevel = DetailLevel(targetPixelSize: targetSize)

        if let rendered = renderMasterCanvas(pixelSize: renderSize, detail: detailLevel) {
            if renderSize == targetSize {
                return rendered
            }
            if let downsampled = downsampleCGImage(rendered, to: targetSize) {
                return downsampled
            }
            return rendered
        }

        if let fallback = allocateFallbackCGImage(size: max(16, targetSize)) {
            return fallback
        }

        // Unreachable unless kernel virtual memory is completely exhausted
        Darwin.abort()
    }

    private static func renderSquircleMasked(_ fullBleed: CGImage, size: Int) -> CGImage? {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        let margin = CGFloat(size) * 0.0625
        let rect = CGRect(x: margin, y: margin, width: CGFloat(size) - margin * 2.0, height: CGFloat(size) - margin * 2.0)
        let path = makeContinuousSquirclePath(in: rect, cornerSpanRatio: 0.30)
        ctx.addPath(path)
        ctx.clip()
        ctx.draw(fullBleed, in: rect)
        return ctx.makeImage()
    }

    public static func renderIconNSImage(size: Int = 1024) -> NSImage {
        let clamped = max(16, min(2048, size))
        let cgImage = renderIconCGImage(size: clamped)
        return NSImage(cgImage: cgImage, size: NSSize(width: clamped, height: clamped))
    }

    public static func writeIconPNG(to outputURL: URL, size: Int = 1024, fullBleedForICNS: Bool = false) throws {
        let clamped = max(16, min(2048, size))
        let cgImage = renderIconCGImage(size: clamped, fullBleedForICNS: fullBleedForICNS)
        let parentDir = outputURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw MasterAppIconError.pngDestinationCreationFailed(path: outputURL.path)
        }

        CGImageDestinationAddImage(destination, cgImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw MasterAppIconError.pngFinalizeFailed(path: outputURL.path)
        }
    }

    /// Generates all 10 standard iconset sizes (16..512@2x) and compiles a native macOS .icns file via /usr/bin/iconutil
    /// with a pure-Swift binary ICNS container fallback if needed.
    public static func compileICNS(to outputICNSURL: URL, masterPNGOutURL: URL? = nil) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: outputICNSURL.deletingLastPathComponent(), withIntermediateDirectories: true)

        let tempRoot = fm.temporaryDirectory.appendingPathComponent("OldGamesHubIcon-\(UUID().uuidString)", isDirectory: true)
        let iconsetDir = tempRoot.appendingPathComponent("AppIcon.iconset", isDirectory: true)
        try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
        defer {
            try? fm.removeItem(at: tempRoot)
        }

        let specs: [(filename: String, icnsTag: String, pixels: Int)] = [
            ("icon_16x16.png", "icp4", 16),
            ("icon_16x16@2x.png", "ic11", 32),
            ("icon_32x32.png", "icp5", 32),
            ("icon_32x32@2x.png", "ic12", 64),
            ("icon_128x128.png", "ic07", 128),
            ("icon_128x128@2x.png", "ic13", 256),
            ("icon_256x256.png", "ic08", 256),
            ("icon_256x256@2x.png", "ic14", 512),
            ("icon_512x512.png", "ic09", 512),
            ("icon_512x512@2x.png", "ic10", 1024)
        ]

        var pngByFilename: [String: Data] = [:]
        var pngCacheBySize: [Int: Data] = [:]

        for spec in specs {
            let data: Data
            if let cached = pngCacheBySize[spec.pixels] {
                data = cached
            } else {
                let fileURL = iconsetDir.appendingPathComponent(spec.filename)
                try writeIconPNG(to: fileURL, size: spec.pixels, fullBleedForICNS: true)
                let encoded = try Data(contentsOf: fileURL)
                pngCacheBySize[spec.pixels] = encoded
                data = encoded
            }
            let targetFile = iconsetDir.appendingPathComponent(spec.filename)
            if !fm.fileExists(atPath: targetFile.path) {
                try data.write(to: targetFile, options: .atomic)
            }
            pngByFilename[spec.filename] = data
        }

        if let masterPNGOutURL {
            try fm.createDirectory(at: masterPNGOutURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let masterData = pngCacheBySize[1024] {
                try masterData.write(to: masterPNGOutURL, options: .atomic)
            } else {
                try writeIconPNG(to: masterPNGOutURL, size: 1024)
            }
        }

        let iconutilURL = URL(fileURLWithPath: "/usr/bin/iconutil")
        var compiledWithIconutil = false

        if fm.isExecutableFile(atPath: iconutilURL.path) {
            let proc = Process()
            proc.executableURL = iconutilURL
            proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputICNSURL.path]
            let errPipe = Pipe()
            proc.standardError = errPipe
            do {
                try proc.run()
                proc.waitUntilExit()
                if proc.terminationStatus == 0,
                   let attrs = try? fm.attributesOfItem(atPath: outputICNSURL.path),
                   let byteCount = (attrs[.size] as? NSNumber)?.intValue,
                   byteCount > 256 {
                    compiledWithIconutil = true
                }
            } catch {
                compiledWithIconutil = false
            }
        }

        if !compiledWithIconutil {
            let chunks: [(tag: String, data: Data)] = specs.compactMap { spec in
                guard let png = pngByFilename[spec.filename] else { return nil }
                return (spec.icnsTag, png)
            }
            try writePureICNSContainer(chunks: chunks, to: outputICNSURL)
        }
    }

    // MARK: - Optical Detail Scaling

    private struct DetailLevel {
        let targetPixelSize: Int

        var showMicroTexture: Bool { targetPixelSize >= 128 }
        var showScanlines: Bool { targetPixelSize >= 64 }
        var showPerspectiveGrid: Bool { targetPixelSize >= 64 }
        var showMicroHardware: Bool { targetPixelSize >= 64 }
        var showSparkles: Bool { targetPixelSize >= 48 }
        var strokeBoost: CGFloat {
            if targetPixelSize <= 16 { return 2.6 }
            if targetPixelSize <= 32 { return 1.8 }
            if targetPixelSize <= 64 { return 1.25 }
            return 1.0
        }
    }

    // MARK: - Core 1024x1024 Y-Up Sculpture Compositor

    private static func renderMasterCanvas(pixelSize: Int, detail: DetailLevel) -> CGImage? {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: pixelSize,
            height: pixelSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        ctx.clear(CGRect(x: 0, y: 0, width: pixelSize, height: pixelSize))

        let designSize: CGFloat = 1024.0
        let scale = CGFloat(pixelSize) / designSize
        ctx.scaleBy(x: scale, y: scale)

        // Exact Apple HIG ~80.5% squircle bounds (824x824 centered inside 1024x1024)
        let squircleRect = CGRect(x: 100, y: 100, width: 824, height: 824)
        let squirclePath = makeContinuousSquirclePath(in: squircleRect, cornerSpanRatio: 0.30)

        // 1. Dual-pass ambient & contact drop shadows on transparent canvas
        drawDropShadows(in: ctx, squirclePath: squirclePath, scale: scale)

        // 2. Sculpted Deep Obsidian-Indigo Anodized Titanium Chassis
        ctx.saveGState()
        ctx.addPath(squirclePath)
        ctx.clip()

        drawTitaniumChassis(in: ctx, rect: squircleRect, detail: detail)

        // Inner faceplate well (inset 36pt inside titanium wall -> 752x752 at 136..888)
        let faceplateRect = squircleRect.insetBy(dx: 36, dy: 36)
        let faceplatePath = makeContinuousSquirclePath(in: faceplateRect, cornerSpanRatio: 0.285)

        // Deep CNC machined step shadow around faceplate cavity
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -4 * scale),
            blur: max(1.0, 10 * scale),
            color: srgb(0.01, 0.02, 0.05, 0.85)
        )
        ctx.addPath(faceplatePath)
        ctx.setFillColor(srgb(0.06, 0.08, 0.16, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // 3. Recessed Two-Zone Handheld Collectible Faceplate
        ctx.saveGState()
        ctx.addPath(faceplatePath)
        ctx.clip()

        drawWarmCeramicControlDeck(in: ctx, faceplateRect: faceplateRect, scale: scale, detail: detail)
        drawRecessedCRTVisor(in: ctx, faceplateRect: faceplateRect, scale: scale, detail: detail)

        // Inner cavity ambient rim around entire faceplate
        ctx.saveGState()
        ctx.addPath(faceplatePath)
        ctx.setStrokeColor(srgb(0.03, 0.04, 0.09, 0.55))
        ctx.setLineWidth(4.5 * detail.strokeBoost)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.restoreGState() // End faceplate clip

        // Crisp anodized specular lip tracing faceplate edge
        drawBeveledPathStroke(
            in: ctx,
            path: faceplatePath,
            bounds: faceplateRect,
            lineWidth: 2.8 * detail.strokeBoost,
            topColor: srgb(0.55, 0.68, 0.98, 0.34),
            midColor: srgb(0.18, 0.24, 0.42, 0.22),
            bottomColor: srgb(1.0, 0.96, 0.90, 0.42)
        )

        // 4. Outer Titanium Specular Bevel & Corner Hardware
        if detail.showMicroHardware {
            drawTitaniumCornerScrews(in: ctx)
        }

        let outerRimRect = squircleRect.insetBy(dx: 2.0 * detail.strokeBoost, dy: 2.0 * detail.strokeBoost)
        let outerRimPath = makeContinuousSquirclePath(in: outerRimRect, cornerSpanRatio: 0.30)
        drawBeveledPathStroke(
            in: ctx,
            path: outerRimPath,
            bounds: outerRimRect,
            lineWidth: 4.0 * detail.strokeBoost,
            topColor: srgb(0.82, 0.89, 1.0, 0.62),
            midColor: srgb(0.30, 0.38, 0.66, 0.28),
            bottomColor: srgb(0.42, 0.50, 0.80, 0.30)
        )

        ctx.restoreGState() // End outer squircle clip

        return ctx.makeImage()
    }

    // MARK: - Layer 1: Drop Shadows & Anodized Titanium Shell

    private static func drawDropShadows(in ctx: CGContext, squirclePath: CGPath, scale: CGFloat) {
        // Soft deep ambient shadow
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -18.0 * scale),
            blur: max(1.5, 32.0 * scale),
            color: srgb(0.02, 0.03, 0.09, 0.36)
        )
        ctx.addPath(squirclePath)
        ctx.setFillColor(srgb(0.08, 0.10, 0.20, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // Tighter contact shadow for crisp Dock grounding
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -5.5 * scale),
            blur: max(0.8, 10.0 * scale),
            color: srgb(0.0, 0.0, 0.02, 0.24)
        )
        ctx.addPath(squirclePath)
        ctx.setFillColor(srgb(0.08, 0.10, 0.20, 1.0))
        ctx.fillPath()
        ctx.restoreGState()
    }

    private static func drawTitaniumChassis(in ctx: CGContext, rect: CGRect, detail: DetailLevel) {
        // Rich obsidian-indigo anodized titanium vertical gradient (top-lit)
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.22, 0.27, 0.47, 1.0), // Top titanium indigo crown (#384578)
                srgb(0.13, 0.16, 0.30, 1.0), // Upper anodized slate (#21294D)
                srgb(0.08, 0.10, 0.20, 1.0), // Deep obsidian-indigo (#141933)
                srgb(0.05, 0.06, 0.12, 1.0)  // Forged obsidian base (#0D0F1F)
            ],
            locations: [0.0, 0.28, 0.72, 1.0],
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY)
        )

        // Subtle sapphire key-light sheen at top-left shoulder
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 240, y: 830),
            innerRadius: 10,
            outerRadius: 430,
            innerColor: srgb(0.38, 0.56, 1.0, 0.26),
            outerColor: srgb(0.38, 0.56, 1.0, 0.0)
        )

        // Subtle crimson-violet rim reflection at bottom-right shoulder
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 790, y: 190),
            innerRadius: 10,
            outerRadius: 360,
            innerColor: srgb(0.68, 0.24, 0.56, 0.16),
            outerColor: srgb(0.68, 0.24, 0.56, 0.0)
        )

        // Brushed titanium subtle sheen bands if high-res
        if detail.showMicroTexture {
            ctx.saveGState()
            ctx.setStrokeColor(srgb(0.75, 0.84, 1.0, 0.035))
            ctx.setLineWidth(1.5)
            var y = rect.minY + 14
            while y < rect.maxY - 14 {
                ctx.move(to: CGPoint(x: rect.minX, y: y))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: y))
                y += 6.0
            }
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static func drawTitaniumCornerScrews(in ctx: CGContext) {
        let centers = [
            CGPoint(x: 150, y: 874),
            CGPoint(x: 874, y: 874),
            CGPoint(x: 150, y: 150),
            CGPoint(x: 874, y: 150)
        ]
        for c in centers {
            let well = CGRect(x: c.x - 7.5, y: c.y - 7.5, width: 15, height: 15)
            ctx.saveGState()
            ctx.setFillColor(srgb(0.04, 0.05, 0.10, 0.85))
            ctx.fillEllipse(in: well)
            ctx.setStrokeColor(srgb(0.55, 0.65, 0.92, 0.32))
            ctx.setLineWidth(1.3)
            ctx.strokeEllipse(in: well)

            let cap = well.insetBy(dx: 2.5, dy: 2.5)
            ctx.setFillColor(srgb(0.20, 0.25, 0.42, 0.95))
            ctx.fillEllipse(in: cap)

            // Precision hex/slot notch
            ctx.setStrokeColor(srgb(0.05, 0.06, 0.12, 0.9))
            ctx.setLineWidth(1.8)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: c.x - 2.6, y: c.y - 2.6))
            ctx.addLine(to: CGPoint(x: c.x + 2.6, y: c.y + 2.6))
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    // MARK: - Layer 2: Warm Brushed-Ceramic Arcade Control Deck & Sculpted Controls

    private static func drawWarmCeramicControlDeck(
        in ctx: CGContext,
        faceplateRect: CGRect,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        let seamY: CGFloat = 472.0
        let deckRect = CGRect(
            x: faceplateRect.minX,
            y: faceplateRect.minY,
            width: faceplateRect.width,
            height: seamY - faceplateRect.minY
        )

        ctx.saveGState()
        ctx.clip(to: deckRect)

        // Warm tactile ceramic-ivory to champagne-stone gradient (Apple/Famicom industrial luxury)
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.965, 0.953, 0.925, 1.0), // #F6F3EC warm ivory crown below visor
                srgb(0.914, 0.894, 0.855, 1.0), // #E9E4DA brushed warm ceramic
                srgb(0.835, 0.812, 0.765, 1.0), // #D5CFC3 sculpted lower deck
                srgb(0.755, 0.728, 0.678, 1.0)  // #C1BAA8 bottom bevel shadow
            ],
            locations: [0.0, 0.35, 0.84, 1.0],
            start: CGPoint(x: deckRect.midX, y: deckRect.maxY),
            end: CGPoint(x: deckRect.midX, y: deckRect.minY)
        )

        // Subtle warm center key-light bloom across ceramic surface
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: 512, y: 410),
            innerRadius: 20,
            outerRadius: 360,
            innerColor: srgb(1.0, 0.99, 0.96, 0.50),
            outerColor: srgb(1.0, 0.99, 0.96, 0.0)
        )

        // Fine horizontal brushed-anodized micro-grain at 128px+
        if detail.showMicroTexture {
            ctx.saveGState()
            ctx.setStrokeColor(srgb(0.32, 0.29, 0.25, 0.032))
            ctx.setLineWidth(1.2)
            var y = deckRect.minY + 8
            while y < deckRect.maxY - 6 {
                ctx.move(to: CGPoint(x: deckRect.minX, y: y))
                ctx.addLine(to: CGPoint(x: deckRect.maxX, y: y))
                y += 4.0
            }
            ctx.strokePath()
            ctx.restoreGState()
        }

        // Top specular ridge right below the dark visor seam
        drawLinearGradient(
            in: ctx,
            colors: [srgb(1.0, 1.0, 1.0, 0.92), srgb(1.0, 1.0, 1.0, 0.0)],
            locations: [0.0, 1.0],
            start: CGPoint(x: deckRect.midX, y: seamY - 3),
            end: CGPoint(x: deckRect.midX, y: seamY - 18)
        )

        // Center micro-speaker grille & angled SELECT / START titanium pills
        if detail.showMicroHardware {
            drawCenterDeckHardware(in: ctx, scale: scale)
        }

        // Left Control: 3D Tactile Matte-Crimson D-Pad
        drawSculptedCrimsonDPad(
            in: ctx,
            center: CGPoint(x: 314, y: 300),
            scale: scale,
            detail: detail
        )

        // Right Control: Ergonomic Angled Dual Jewel-Lit Glass Arcade Buttons (Sapphire B & Emerald A)
        drawDualJewelArcadeButtons(
            in: ctx,
            buttonBCenter: CGPoint(x: 648, y: 264),
            buttonACenter: CGPoint(x: 758, y: 338),
            scale: scale,
            detail: detail
        )

        ctx.restoreGState()
    }

    private static func drawCenterDeckHardware(in ctx: CGContext, scale: CGFloat) {
        // Precision laser-drilled 3x2 speaker grille dots
        let dotRows: [CGFloat] = [368, 348]
        let dotCols: [CGFloat] = [492, 512, 532]
        for ry in dotRows {
            for cx in dotCols {
                let hole = CGRect(x: cx - 4.2, y: ry - 4.2, width: 8.4, height: 8.4)
                // Bottom white ceramic rim
                ctx.setFillColor(srgb(1.0, 0.99, 0.97, 0.85))
                ctx.fillEllipse(in: hole.offsetBy(dx: 0, dy: -1.3))
                // Recessed acoustic cavity
                ctx.setFillColor(srgb(0.16, 0.15, 0.18, 0.82))
                ctx.fillEllipse(in: hole)
            }
        }

        // Twin angled anodized titanium SELECT / START micro-pills
        let pillCenters = [CGPoint(x: 482, y: 204), CGPoint(x: 542, y: 204)]
        for pc in pillCenters {
            ctx.saveGState()
            ctx.translateBy(x: pc.x, y: pc.y)
            ctx.rotate(by: 0.44) // ~25 deg classic arcade angle

            let recess = CGRect(x: -23, y: -9.5, width: 46, height: 19)
            let recessPath = CGPath(roundedRect: recess, cornerWidth: 9.5, cornerHeight: 9.5, transform: nil)
            ctx.addPath(recessPath)
            ctx.setFillColor(srgb(0.72, 0.69, 0.63, 0.95))
            ctx.fillPath()

            let pill = CGRect(x: -19, y: -6.5, width: 38, height: 13)
            let pillPath = CGPath(roundedRect: pill, cornerWidth: 6.5, cornerHeight: 6.5, transform: nil)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -2.0 * scale), blur: max(1.0, 3.0 * scale), color: srgb(0, 0, 0, 0.30))
            ctx.addPath(pillPath)
            ctx.setFillColor(srgb(0.20, 0.23, 0.36, 1.0))
            ctx.fillPath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(pillPath)
            ctx.clip()
            drawLinearGradient(
                in: ctx,
                colors: [srgb(0.36, 0.41, 0.58, 1.0), srgb(0.16, 0.19, 0.30, 1.0)],
                locations: [0.0, 1.0],
                start: CGPoint(x: 0, y: 7),
                end: CGPoint(x: 0, y: -7)
            )
            ctx.restoreGState()

            ctx.restoreGState()
        }
    }

    private static func drawSculptedCrimsonDPad(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        // 1. Recessed circular dish carved into the ceramic deck
        let dishRadius: CGFloat = 118.0
        let dishRect = CGRect(
            x: center.x - dishRadius,
            y: center.y - dishRadius,
            width: dishRadius * 2,
            height: dishRadius * 2
        )

        // Dish bottom white ceramic catchlight rim
        ctx.saveGState()
        ctx.setFillColor(srgb(1.0, 0.99, 0.97, 0.78))
        ctx.fillEllipse(in: dishRect.offsetBy(dx: 0, dy: -3.0))
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addEllipse(in: dishRect)
        ctx.clip()
        // Inverted gradient (darker at top, lighter at bottom = concave recess!)
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.76, 0.73, 0.67, 1.0),
                srgb(0.84, 0.82, 0.77, 1.0),
                srgb(0.91, 0.89, 0.85, 1.0)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: center.x, y: dishRect.maxY),
            end: CGPoint(x: center.x, y: dishRect.minY)
        )
        // Subtle warm crimson bounce glow inside dish
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 6),
            innerRadius: 20,
            outerRadius: dishRadius,
            innerColor: srgb(0.92, 0.14, 0.26, 0.18),
            outerColor: srgb(0.92, 0.14, 0.26, 0.0)
        )
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.58, 0.55, 0.49, 0.42))
        ctx.setLineWidth(2.2 * detail.strokeBoost)
        ctx.strokeEllipse(in: dishRect)
        ctx.restoreGState()

        // 2. Build unified smooth D-Pad cross geometry
        let halfSpan: CGFloat = 94.0     // Total width/height = 188pt
        let halfArm: CGFloat = 33.5      // Arm thickness = 67pt
        let outerCorner: CGFloat = 15.0
        let innerFillet: CGFloat = 8.0

        let topCapPath = makeCrossPath(
            center: CGPoint(x: center.x, y: center.y + 4.0),
            halfSpan: halfSpan,
            halfArm: halfArm,
            outerRadius: outerCorner,
            innerFillet: innerFillet
        )
        let extrudedBasePath = makeCrossPath(
            center: CGPoint(x: center.x, y: center.y - 6.5),
            halfSpan: halfSpan,
            halfArm: halfArm,
            outerRadius: outerCorner,
            innerFillet: innerFillet
        )

        // 3. Soft physical drop shadow beneath 3D D-Pad
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -9.0 * scale),
            blur: max(1.2, 15.0 * scale),
            color: srgb(0.18, 0.03, 0.06, 0.42)
        )
        ctx.addPath(extrudedBasePath)
        ctx.setFillColor(srgb(0.38, 0.04, 0.10, 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        // 4. 3D Extruded Burgundy-Crimson Side Wall
        ctx.saveGState()
        ctx.addPath(extrudedBasePath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.56, 0.06, 0.14, 1.0),
                srgb(0.34, 0.03, 0.08, 1.0)
            ],
            locations: [0.0, 1.0],
            start: CGPoint(x: center.x, y: center.y + halfSpan),
            end: CGPoint(x: center.x, y: center.y - halfSpan - 8)
        )
        ctx.restoreGState()

        // 5. Tactile Matte-Crimson Top Keycap Surface
        ctx.saveGState()
        ctx.addPath(topCapPath)
        ctx.clip()

        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.98, 0.25, 0.35, 1.0), // Top bright arcade crimson (#FA4059)
                srgb(0.88, 0.12, 0.23, 1.0), // Rich matte crimson (#E01F3B)
                srgb(0.72, 0.07, 0.17, 1.0)  // Sculpted lower crimson (#B8122B)
            ],
            locations: [0.0, 0.48, 1.0],
            start: CGPoint(x: center.x, y: center.y + halfSpan + 4),
            end: CGPoint(x: center.x, y: center.y - halfSpan + 4)
        )

        // Concave center thumb pivot dimple
        let pivotCenter = CGPoint(x: center.x, y: center.y + 4.0)
        let pivotRadius: CGFloat = 21.0
        let pivotRect = CGRect(
            x: pivotCenter.x - pivotRadius,
            y: pivotCenter.y - pivotRadius,
            width: pivotRadius * 2,
            height: pivotRadius * 2
        )
        ctx.saveGState()
        ctx.addEllipse(in: pivotRect)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.56, 0.05, 0.13, 0.95),
                srgb(0.84, 0.14, 0.25, 0.95),
                srgb(0.99, 0.36, 0.45, 0.95)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: pivotCenter.x, y: pivotRect.maxY),
            end: CGPoint(x: pivotCenter.x, y: pivotRect.minY)
        )
        ctx.restoreGState()

        // Directional engraved chevrons at 64px+
        if detail.showMicroHardware {
            drawDPadChevrons(in: ctx, center: pivotCenter)
        }

        ctx.restoreGState() // End topCapPath clip

        // Crisp top specular highlight along D-Pad cap rim
        let capBounds = CGRect(
            x: center.x - halfSpan,
            y: center.y + 4.0 - halfSpan,
            width: halfSpan * 2,
            height: halfSpan * 2
        )
        drawBeveledPathStroke(
            in: ctx,
            path: topCapPath,
            bounds: capBounds,
            lineWidth: 2.6 * detail.strokeBoost,
            topColor: srgb(1.0, 0.68, 0.73, 0.82),
            midColor: srgb(0.95, 0.26, 0.36, 0.25),
            bottomColor: srgb(0.45, 0.03, 0.09, 0.55)
        )
    }

    private static func drawDPadChevrons(in ctx: CGContext, center: CGPoint) {
        let offset: CGFloat = 62.0
        let triHalfW: CGFloat = 10.5
        let triLen: CGFloat = 12.0

        let directions: [(tip: CGPoint, baseA: CGPoint, baseB: CGPoint)] = [
            // Up
            (
                CGPoint(x: center.x, y: center.y + offset + triLen * 0.5),
                CGPoint(x: center.x - triHalfW, y: center.y + offset - triLen * 0.5),
                CGPoint(x: center.x + triHalfW, y: center.y + offset - triLen * 0.5)
            ),
            // Down
            (
                CGPoint(x: center.x, y: center.y - offset - triLen * 0.5),
                CGPoint(x: center.x - triHalfW, y: center.y - offset + triLen * 0.5),
                CGPoint(x: center.x + triHalfW, y: center.y - offset + triLen * 0.5)
            ),
            // Left
            (
                CGPoint(x: center.x - offset - triLen * 0.5, y: center.y),
                CGPoint(x: center.x - offset + triLen * 0.5, y: center.y + triHalfW),
                CGPoint(x: center.x - offset + triLen * 0.5, y: center.y - triHalfW)
            ),
            // Right
            (
                CGPoint(x: center.x + offset + triLen * 0.5, y: center.y),
                CGPoint(x: center.x + offset - triLen * 0.5, y: center.y + triHalfW),
                CGPoint(x: center.x + offset - triLen * 0.5, y: center.y - triHalfW)
            )
        ]

        for dir in directions {
            let tri = CGMutablePath()
            tri.move(to: dir.tip)
            tri.addLine(to: dir.baseA)
            tri.addLine(to: dir.baseB)
            tri.closeSubpath()

            // Bottom highlight for debossed look
            ctx.saveGState()
            ctx.translateBy(x: 0, y: -1.5)
            ctx.addPath(tri)
            ctx.setFillColor(srgb(1.0, 0.55, 0.62, 0.50))
            ctx.fillPath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(tri)
            ctx.setFillColor(srgb(0.48, 0.04, 0.11, 0.78))
            ctx.fillPath()
            ctx.restoreGState()
        }
    }

    private static func drawDualJewelArcadeButtons(
        in ctx: CGContext,
        buttonBCenter: CGPoint,
        buttonACenter: CGPoint,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        // 1. Sculpted ergonomic angled stadium pill recess connecting B and A
        let midX = (buttonBCenter.x + buttonACenter.x) * 0.5
        let midY = (buttonBCenter.y + buttonACenter.y) * 0.5
        let dx = buttonACenter.x - buttonBCenter.x
        let dy = buttonACenter.y - buttonBCenter.y
        let angle = atan2(dy, dx)
        let centerDist = hypot(dx, dy)
        let pillOuterRadius: CGFloat = 66.0
        let pillRect = CGRect(
            x: -(centerDist * 0.5 + pillOuterRadius),
            y: -pillOuterRadius,
            width: centerDist + pillOuterRadius * 2.0,
            height: pillOuterRadius * 2.0
        )

        ctx.saveGState()
        ctx.translateBy(x: midX, y: midY)
        ctx.rotate(by: angle)

        let pillPath = CGPath(roundedRect: pillRect, cornerWidth: pillOuterRadius, cornerHeight: pillOuterRadius, transform: nil)

        // Bottom ceramic highlight under stadium recess
        ctx.saveGState()
        ctx.translateBy(x: 0, y: -2.8)
        ctx.addPath(pillPath)
        ctx.setFillColor(srgb(1.0, 0.99, 0.96, 0.78))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(pillPath)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.75, 0.72, 0.66, 1.0),
                srgb(0.84, 0.81, 0.76, 1.0),
                srgb(0.90, 0.88, 0.84, 1.0)
            ],
            locations: [0.0, 0.5, 1.0],
            start: CGPoint(x: 0, y: pillOuterRadius),
            end: CGPoint(x: 0, y: -pillOuterRadius)
        )
        ctx.restoreGState()

        ctx.setStrokeColor(srgb(0.58, 0.55, 0.49, 0.40))
        ctx.setLineWidth(2.0 * detail.strokeBoost)
        ctx.addPath(pillPath)
        ctx.strokePath()
        ctx.restoreGState()

        // 2. Button B (Lower-Left): Electric Sapphire-Cyan Glass Jewel
        drawSingleJewelGlassButton(
            in: ctx,
            center: buttonBCenter,
            radius: 47.0,
            scale: scale,
            detail: detail,
            palette: JewelPalette(
                ambientGlow: srgb(0.04, 0.58, 1.0, 0.30),
                socketColor: srgb(0.08, 0.12, 0.24, 0.95),
                extrusionBase: srgb(0.02, 0.22, 0.56, 1.0),
                topRimDark: srgb(0.02, 0.32, 0.82, 1.0),
                midBody: srgb(0.06, 0.56, 1.0, 1.0),
                causticCore: srgb(0.46, 0.92, 1.0, 0.95),
                rimHighlight: srgb(0.68, 0.94, 1.0, 0.85)
            )
        )

        // 3. Button A (Upper-Right): Luminous Emerald-Jade Glass Jewel
        drawSingleJewelGlassButton(
            in: ctx,
            center: buttonACenter,
            radius: 47.0,
            scale: scale,
            detail: detail,
            palette: JewelPalette(
                ambientGlow: srgb(0.04, 0.82, 0.52, 0.28),
                socketColor: srgb(0.06, 0.16, 0.14, 0.95),
                extrusionBase: srgb(0.02, 0.36, 0.24, 1.0),
                topRimDark: srgb(0.02, 0.54, 0.36, 1.0),
                midBody: srgb(0.06, 0.78, 0.50, 1.0),
                causticCore: srgb(0.54, 1.0, 0.80, 0.95),
                rimHighlight: srgb(0.74, 1.0, 0.88, 0.85)
            )
        )
    }

    private struct JewelPalette {
        let ambientGlow: CGColor
        let socketColor: CGColor
        let extrusionBase: CGColor
        let topRimDark: CGColor
        let midBody: CGColor
        let causticCore: CGColor
        let rimHighlight: CGColor
    }

    private static func drawSingleJewelGlassButton(
        in ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        scale: CGFloat,
        detail: DetailLevel,
        palette: JewelPalette
    ) {
        // Colored subsurface bounce light onto ceramic well
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 8),
            innerRadius: radius * 0.3,
            outerRadius: radius * 1.45,
            innerColor: palette.ambientGlow,
            outerColor: srgb(0, 0, 0, 0)
        )

        // Dark anodized titanium collar socket
        let socketRect = CGRect(
            x: center.x - (radius + 5.5),
            y: center.y - (radius + 5.5),
            width: (radius + 5.5) * 2,
            height: (radius + 5.5) * 2
        )
        ctx.saveGState()
        ctx.setFillColor(palette.socketColor)
        ctx.fillEllipse(in: socketRect)
        ctx.restoreGState()

        // 3D cylinder base extrusion
        let baseRect = CGRect(
            x: center.x - radius,
            y: center.y - radius - 5.0,
            width: radius * 2,
            height: radius * 2
        )
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -6.5 * scale),
            blur: max(1.0, 11.0 * scale),
            color: srgb(0.02, 0.04, 0.10, 0.42)
        )
        ctx.setFillColor(palette.extrusionBase)
        ctx.fillEllipse(in: baseRect)
        ctx.restoreGState()

        // Domed jewel glass cap
        let capCenter = CGPoint(x: center.x, y: center.y + 3.0)
        let capRect = CGRect(
            x: capCenter.x - radius,
            y: capCenter.y - radius,
            width: radius * 2,
            height: radius * 2
        )

        ctx.saveGState()
        ctx.addEllipse(in: capRect)
        ctx.clip()

        // Deep rich jewel body gradient
        drawLinearGradient(
            in: ctx,
            colors: [palette.topRimDark, palette.midBody, palette.extrusionBase],
            locations: [0.0, 0.58, 1.0],
            start: CGPoint(x: capCenter.x, y: capRect.maxY),
            end: CGPoint(x: capCenter.x, y: capRect.minY)
        )

        // Internal jewel caustic glow focused toward bottom-right (classic translucent refractive lens effect!)
        drawRadialGlow(
            in: ctx,
            center: CGPoint(x: capCenter.x + radius * 0.14, y: capCenter.y - radius * 0.28),
            innerRadius: 2.0,
            outerRadius: radius * 0.82,
            innerColor: palette.causticCore,
            outerColor: srgb(1, 1, 1, 0.0)
        )

        // Upper-left curved glass specular reflection dome
        let glossRect = CGRect(
            x: capCenter.x - radius * 0.68,
            y: capCenter.y + radius * 0.08,
            width: radius * 1.36,
            height: radius * 0.78
        )
        ctx.saveGState()
        ctx.addEllipse(in: glossRect)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 1.0, 1.0, 0.82),
                srgb(1.0, 1.0, 1.0, 0.18),
                srgb(1.0, 1.0, 1.0, 0.0)
            ],
            locations: [0.0, 0.58, 1.0],
            start: CGPoint(x: capCenter.x, y: glossRect.maxY),
            end: CGPoint(x: capCenter.x, y: glossRect.minY)
        )
        ctx.restoreGState()

        ctx.restoreGState() // End capRect clip

        // Crisp jewel rim highlight
        let rimPath = CGPath(ellipseIn: capRect.insetBy(dx: 1.4, dy: 1.4), transform: nil)
        drawBeveledPathStroke(
            in: ctx,
            path: rimPath,
            bounds: capRect,
            lineWidth: 2.4 * detail.strokeBoost,
            topColor: srgb(1.0, 1.0, 1.0, 0.78),
            midColor: palette.rimHighlight,
            bottomColor: palette.causticCore
        )
    }

    // MARK: - Layer 3: Glowing Recessed CRT Pixel-Star Visor

    private static func drawRecessedCRTVisor(
        in ctx: CGContext,
        faceplateRect: CGRect,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        let seamY: CGFloat = 472.0
        let bezelRect = CGRect(
            x: faceplateRect.minX,
            y: seamY,
            width: faceplateRect.width,
            height: faceplateRect.maxY - seamY
        )

        // 1. Smoked obsidian-sapphire glass CRT housing bezel
        ctx.saveGState()
        ctx.clip(to: bezelRect)

        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.06, 0.08, 0.16, 1.0),
                srgb(0.03, 0.04, 0.09, 1.0),
                srgb(0.05, 0.07, 0.14, 1.0)
            ],
            locations: [0.0, 0.65, 1.0],
            start: CGPoint(x: bezelRect.midX, y: bezelRect.maxY),
            end: CGPoint(x: bezelRect.midX, y: bezelRect.minY)
        )

        // Crisp machined divider groove at y = seamY
        ctx.setFillColor(srgb(0.01, 0.01, 0.04, 0.95))
        ctx.fill(CGRect(x: bezelRect.minX, y: seamY, width: bezelRect.width, height: 5.0))

        // 2. Recessed Phosphor CRT Display Window
        let crtRect = CGRect(
            x: bezelRect.minX + 34.0,
            y: seamY + 34.0,
            width: bezelRect.width - 68.0,   // 684pt wide (170..854)
            height: bezelRect.height - 66.0  // 350pt tall (506..856)
        )
        let crtPath = makeAsymmetricVisorPath(in: crtRect, topRadius: 112.0, bottomRadius: 38.0)

        // Deep recessed socket rim around CRT glass
        ctx.saveGState()
        ctx.addPath(crtPath)
        ctx.setStrokeColor(srgb(0.28, 0.42, 0.78, 0.35))
        ctx.setLineWidth(5.5 * detail.strokeBoost)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(crtPath)
        ctx.clip()

        // Deep cosmos phosphor backdrop
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.04, 0.08, 0.22, 1.0), // Deep arcade midnight (#0A1438)
                srgb(0.09, 0.16, 0.40, 1.0), // Luminous indigo nebula (#172966)
                srgb(0.14, 0.10, 0.34, 1.0), // Arcade synth violet (#241A57)
                srgb(0.04, 0.06, 0.16, 1.0)  // Lower CRT phosphor horizon
            ],
            locations: [0.0, 0.45, 0.78, 1.0],
            start: CGPoint(x: crtRect.midX, y: crtRect.maxY),
            end: CGPoint(x: crtRect.midX, y: crtRect.minY)
        )

        // Electric cyan + warm gold phosphor dual bloom behind star
        let starCenter = CGPoint(x: crtRect.midX, y: crtRect.midY + 8.0) // (512, 689)
        drawRadialGlow(
            in: ctx,
            center: starCenter,
            innerRadius: 12,
            outerRadius: 250,
            innerColor: srgb(0.10, 0.78, 1.0, 0.36),
            outerColor: srgb(0.10, 0.78, 1.0, 0.0)
        )
        drawRadialGlow(
            in: ctx,
            center: starCenter,
            innerRadius: 8,
            outerRadius: 155,
            innerColor: srgb(1.0, 0.74, 0.14, 0.52),
            outerColor: srgb(1.0, 0.42, 0.10, 0.0)
        )

        // Synth-horizon perspective arcade floor grid in lower CRT third
        if detail.showPerspectiveGrid {
            drawCRTPerspectiveGrid(in: ctx, crtRect: crtRect)
        }

        // Flanking miniature pixel-art sparkles & arcade gems
        if detail.showSparkles {
            drawCRTPixelSparkles(in: ctx, starCenter: starCenter)
        }

        // Hero Iconic 3D Beveled Pixel-Star Emblem
        drawHeroPixelStar(in: ctx, center: starCenter, scale: scale, detail: detail)

        // Subtle phosphor CRT scanline refraction
        if detail.showScanlines {
            drawCRTScanlines(in: ctx, crtRect: crtRect)
        }

        // Curved glass diagonal specular reflection ribbon across upper-left visor
        drawCRTGlassSpecularSweep(in: ctx, crtRect: crtRect)

        // Inner CRT dark vignette shadow around curved edges
        ctx.saveGState()
        ctx.addPath(crtPath)
        ctx.setStrokeColor(srgb(0.01, 0.02, 0.06, 0.72))
        ctx.setLineWidth(8.0)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.restoreGState() // End crtPath clip

        // Crisp luminous cyan-sapphire glass rim tracing CRT boundary
        drawBeveledPathStroke(
            in: ctx,
            path: crtPath,
            bounds: crtRect,
            lineWidth: 2.6 * detail.strokeBoost,
            topColor: srgb(0.56, 0.88, 1.0, 0.65),
            midColor: srgb(0.24, 0.48, 0.92, 0.36),
            bottomColor: srgb(0.75, 0.92, 1.0, 0.48)
        )

        // Glowing emerald power indicator LED on visor chin
        if detail.showMicroHardware {
            let ledCenter = CGPoint(x: crtRect.maxX - 38.0, y: seamY + 17.0)
            drawRadialGlow(
                in: ctx,
                center: ledCenter,
                innerRadius: 1.0,
                outerRadius: 15.0,
                innerColor: srgb(0.20, 0.95, 0.52, 0.65),
                outerColor: srgb(0.20, 0.95, 0.52, 0.0)
            )
            ctx.setFillColor(srgb(0.35, 1.0, 0.64, 1.0))
            ctx.fillEllipse(in: CGRect(x: ledCenter.x - 4.2, y: ledCenter.y - 4.2, width: 8.4, height: 8.4))

            // Center subtle metallic visor badge bar
            let badgeRect = CGRect(x: bezelRect.midX - 36, y: seamY + 13.5, width: 72, height: 6.5)
            let badgePath = CGPath(roundedRect: badgeRect, cornerWidth: 3.25, cornerHeight: 3.25, transform: nil)
            ctx.addPath(badgePath)
            ctx.setFillColor(srgb(0.36, 0.44, 0.68, 0.48))
            ctx.fillPath()
        }

        ctx.restoreGState() // End bezelRect clip
    }

    private static func drawCRTPerspectiveGrid(in ctx: CGContext, crtRect: CGRect) {
        let horizonY = crtRect.minY + 96.0
        ctx.saveGState()
        ctx.clip(to: CGRect(x: crtRect.minX, y: crtRect.minY, width: crtRect.width, height: 98.0))

        // Horizon neon glow bar
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(0.18, 0.90, 1.0, 0.34),
                srgb(0.45, 0.25, 0.95, 0.14),
                srgb(0.05, 0.08, 0.22, 0.0)
            ],
            locations: [0.0, 0.35, 1.0],
            start: CGPoint(x: crtRect.midX, y: horizonY),
            end: CGPoint(x: crtRect.midX, y: crtRect.minY)
        )

        ctx.setStrokeColor(srgb(0.22, 0.88, 1.0, 0.24))
        ctx.setLineWidth(1.8)

        // Horizontal perspective depth lines
        let yOffsets: [CGFloat] = [0, 14, 31, 52, 78]
        for dy in yOffsets {
            let y = horizonY - dy
            ctx.move(to: CGPoint(x: crtRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: crtRect.maxX, y: y))
        }

        // Converging perspective rays toward vanishing point above horizon
        let vanish = CGPoint(x: crtRect.midX, y: horizonY + 110.0)
        for i in -6...6 {
            let bottomX = crtRect.midX + CGFloat(i) * 72.0
            let t = (horizonY - vanish.y) / (crtRect.minY - vanish.y)
            let startX = vanish.x + (bottomX - vanish.x) * t
            ctx.move(to: CGPoint(x: startX, y: horizonY))
            ctx.addLine(to: CGPoint(x: bottomX, y: crtRect.minY))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawHeroPixelStar(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat,
        detail: DetailLevel
    ) {
        // 13x13 iconic arcade pixel-star sprite matrix:
        // '.' = transparent
        // 'O' = deep warm espresso-amber border (#3B1B06)
        // 'H' = bright lemon-gold top-left highlight (#FFF59E)
        // 'G' = rich molten arcade gold body (#FFD026)
        // 'S' = warm burnt-amber bottom-right bevel (#F07C12)
        // 'E' = crisp arcade star eye (#1A1228)
        // 'W' = eye pixel catchlight (#FFFFFF)
        let rows: [String] = [
            "......O......",
            ".....OHO.....",
            "....OHGSO....",
            "OOOOOHGSOOOOO",
            "OHHHHGGGSSSSO",
            ".OHHGGGGGSSO.",
            "..OHEGGGESO..",
            "..OGEGGGESO..",
            ".OHGGGGGGGSO.",
            ".OHGGSOSGGSO.",
            "OHGGSO.OSGGSO",
            "OHGSO...OSGSO",
            "OSSO.....OSSO"
        ]

        let gridCount = rows.count // 13
        let cell: CGFloat = detail.targetPixelSize <= 32 ? 16.5 : 15.0
        let totalSpan = CGFloat(gridCount) * cell
        let originX = center.x - totalSpan * 0.5
        let originY = center.y - totalSpan * 0.5

        // Soft glowing drop shadow behind pixel star
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -6.0 * scale),
            blur: max(1.5, 16.0 * scale),
            color: srgb(1.0, 0.52, 0.06, 0.55)
        )
        for (rowIdx, rowStr) in rows.enumerated() {
            let y = originY + CGFloat(gridCount - 1 - rowIdx) * cell
            for (colIdx, ch) in rowStr.enumerated() where ch != "." {
                let x = originX + CGFloat(colIdx) * cell
                ctx.setFillColor(srgb(1.0, 0.76, 0.14, 1.0))
                ctx.fill(CGRect(x: x, y: y, width: cell + 0.4, height: cell + 0.4))
            }
        }
        ctx.restoreGState()

        // Crisp individual pixel tiles with subtle bevel highlight
        for (rowIdx, rowStr) in rows.enumerated() {
            let y = originY + CGFloat(gridCount - 1 - rowIdx) * cell
            for (colIdx, ch) in rowStr.enumerated() where ch != "." {
                let x = originX + CGFloat(colIdx) * cell
                let tileRect = CGRect(x: x, y: y, width: cell + 0.35, height: cell + 0.35)

                let fill: CGColor
                switch ch {
                case "O":
                    fill = detail.targetPixelSize <= 32
                        ? srgb(0.28, 0.12, 0.03, 0.96)
                        : srgb(0.24, 0.10, 0.04, 0.95)
                case "H":
                    fill = srgb(1.0, 0.97, 0.66, 1.0)
                case "G":
                    fill = srgb(1.0, 0.82, 0.15, 1.0)
                case "S":
                    fill = srgb(0.95, 0.49, 0.08, 1.0)
                case "E":
                    fill = srgb(0.11, 0.08, 0.18, 1.0)
                default:
                    fill = srgb(1.0, 1.0, 1.0, 1.0)
                }

                ctx.setFillColor(fill)
                ctx.fill(tileRect)

                // Add a crisp white eye gleam at the top of each 'E' column on row 6
                if ch == "E" && rowIdx == 6 && detail.targetPixelSize >= 48 {
                    let gleam = CGRect(x: x + cell * 0.22, y: y + cell * 0.46, width: cell * 0.42, height: cell * 0.42)
                    ctx.setFillColor(srgb(1.0, 1.0, 1.0, 0.95))
                    ctx.fill(gleam)
                }
            }
        }
    }

    private static func drawCRTPixelSparkles(in ctx: CGContext, starCenter: CGPoint) {
        let sparkles: [(center: CGPoint, unit: CGFloat, color: CGColor)] = [
            (CGPoint(x: starCenter.x - 168, y: starCenter.y + 46), 8.5, srgb(0.32, 0.95, 1.0, 0.95)),  // Cyan pixel cross
            (CGPoint(x: starCenter.x + 172, y: starCenter.y + 38), 8.5, srgb(1.0, 0.38, 0.56, 0.95)),  // Coral-magenta pixel cross
            (CGPoint(x: starCenter.x - 136, y: starCenter.y - 54), 6.5, srgb(1.0, 0.88, 0.34, 0.90)),  // Gold pixel mote
            (CGPoint(x: starCenter.x + 142, y: starCenter.y - 48), 6.5, srgb(0.45, 1.0, 0.76, 0.90))   // Mint-emerald pixel mote
        ]

        for sp in sparkles {
            drawRadialGlow(
                in: ctx,
                center: sp.center,
                innerRadius: 1.0,
                outerRadius: sp.unit * 3.8,
                innerColor: sp.color.copy(alpha: 0.42) ?? sp.color,
                outerColor: srgb(0, 0, 0, 0)
            )
            let u = sp.unit
            ctx.setFillColor(sp.color)
            // 5-pixel arcade plus sparkle
            ctx.fill(CGRect(x: sp.center.x - u * 0.5, y: sp.center.y - u * 1.5, width: u, height: u * 3.0))
            ctx.fill(CGRect(x: sp.center.x - u * 1.5, y: sp.center.y - u * 0.5, width: u * 3.0, height: u))
            ctx.setFillColor(srgb(1, 1, 1, 0.92))
            ctx.fill(CGRect(x: sp.center.x - u * 0.5, y: sp.center.y - u * 0.5, width: u, height: u))
        }
    }

    private static func drawCRTScanlines(in ctx: CGContext, crtRect: CGRect) {
        ctx.saveGState()
        let pitch: CGFloat = 7.0
        var y = crtRect.minY + 3.0
        ctx.setFillColor(srgb(0.01, 0.02, 0.07, 0.17))
        while y < crtRect.maxY {
            ctx.fill(CGRect(x: crtRect.minX, y: y, width: crtRect.width, height: 2.4))
            y += pitch
        }
        ctx.restoreGState()
    }

    private static func drawCRTGlassSpecularSweep(in ctx: CGContext, crtRect: CGRect) {
        let gloss = CGMutablePath()
        gloss.move(to: CGPoint(x: crtRect.minX, y: crtRect.maxY))
        gloss.addLine(to: CGPoint(x: crtRect.maxX - 80, y: crtRect.maxY))
        gloss.addQuadCurve(
            to: CGPoint(x: crtRect.minX, y: crtRect.minY + 75),
            control: CGPoint(x: crtRect.midX - 50, y: crtRect.midY + 35)
        )
        gloss.closeSubpath()

        ctx.saveGState()
        ctx.addPath(gloss)
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [
                srgb(1.0, 1.0, 1.0, 0.22),
                srgb(0.75, 0.90, 1.0, 0.06),
                srgb(1.0, 1.0, 1.0, 0.0)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: crtRect.minX + 60, y: crtRect.maxY),
            end: CGPoint(x: crtRect.midX, y: crtRect.minY + 80)
        )
        ctx.restoreGState()
    }

    // MARK: - Precision Geometric Path Builders (G2 Continuous Squircle & D-Pad Cross)

    /// Builds a true G2-continuous Apple-style rounded superellipse:
    /// flat straight middle edges seamlessly joined to Lamé (`p = 2.75`) superellipse corners where curvature `κ -> 0` at the join.
    private static func makeContinuousSquirclePath(in rect: CGRect, cornerSpanRatio: CGFloat) -> CGPath {
        let r = min(rect.width, rect.height) * min(0.48, max(0.12, cornerSpanRatio))
        let exponent: CGFloat = 2.75
        let invExp: CGFloat = 1.0 / exponent
        let cornerSteps = 48

        let path = CGMutablePath()

        func appendCorner(center: CGPoint, signX: CGFloat, signY: CGFloat, flipSweep: Bool) {
            for i in 0...cornerSteps {
                let t = CGFloat(i) / CGFloat(cornerSteps) * (.pi * 0.5)
                let angle = flipSweep ? (.pi * 0.5 - t) : t
                let cu = pow(max(0.0, cos(angle)), 2.0 * invExp)
                let sv = pow(max(0.0, sin(angle)), 2.0 * invExp)
                let pt = CGPoint(x: center.x + signX * r * cu, y: center.y + signY * r * sv)
                if path.isEmpty {
                    path.move(to: pt)
                } else {
                    path.addLine(to: pt)
                }
            }
        }

        // Counter-clockwise around rect:
        // 1. Top-Right corner (from right straight edge up to top straight edge)
        appendCorner(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), signX: 1, signY: 1, flipSweep: false)
        // 2. Top-Left corner
        appendCorner(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), signX: -1, signY: 1, flipSweep: true)
        // 3. Bottom-Left corner
        appendCorner(center: CGPoint(x: rect.minX + r, y: rect.minY + r), signX: -1, signY: -1, flipSweep: false)
        // 4. Bottom-Right corner
        appendCorner(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), signX: 1, signY: -1, flipSweep: true)

        path.closeSubpath()
        return path
    }

    private static func makeAsymmetricVisorPath(in rect: CGRect, topRadius: CGFloat, bottomRadius: CGFloat) -> CGPath {
        let tr = min(topRadius, min(rect.width, rect.height) * 0.48)
        let br = min(bottomRadius, min(rect.width, rect.height) * 0.45)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.midY), radius: br)
        p.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.midX, y: rect.maxY), radius: tr)
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.midY), radius: tr)
        p.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.midX, y: rect.minY), radius: br)
        p.closeSubpath()
        return p
    }

    private static func makeCrossPath(
        center: CGPoint,
        halfSpan: CGFloat,
        halfArm: CGFloat,
        outerRadius: CGFloat,
        innerFillet: CGFloat
    ) -> CGPath {
        let cx = center.x
        let cy = center.y
        let s = halfSpan
        let a = halfArm
        let r = outerRadius
        let f = innerFillet

        let p = CGMutablePath()
        p.move(to: CGPoint(x: cx, y: cy + s))
        // Top-right outer corner of top arm
        p.addArc(tangent1End: CGPoint(x: cx + a, y: cy + s), tangent2End: CGPoint(x: cx + a, y: cy + a), radius: r)
        // Top-right inner armpit fillet
        p.addArc(tangent1End: CGPoint(x: cx + a, y: cy + a), tangent2End: CGPoint(x: cx + s, y: cy + a), radius: f)
        // Right arm top-right outer corner
        p.addArc(tangent1End: CGPoint(x: cx + s, y: cy + a), tangent2End: CGPoint(x: cx + s, y: cy - a), radius: r)
        // Right arm bottom-right outer corner
        p.addArc(tangent1End: CGPoint(x: cx + s, y: cy - a), tangent2End: CGPoint(x: cx + a, y: cy - a), radius: r)
        // Bottom-right inner armpit fillet
        p.addArc(tangent1End: CGPoint(x: cx + a, y: cy - a), tangent2End: CGPoint(x: cx + a, y: cy - s), radius: f)
        // Bottom arm bottom-right outer corner
        p.addArc(tangent1End: CGPoint(x: cx + a, y: cy - s), tangent2End: CGPoint(x: cx - a, y: cy - s), radius: r)
        // Bottom arm bottom-left outer corner
        p.addArc(tangent1End: CGPoint(x: cx - a, y: cy - s), tangent2End: CGPoint(x: cx - a, y: cy - a), radius: r)
        // Bottom-left inner armpit fillet
        p.addArc(tangent1End: CGPoint(x: cx - a, y: cy - a), tangent2End: CGPoint(x: cx - s, y: cy - a), radius: f)
        // Left arm bottom-left outer corner
        p.addArc(tangent1End: CGPoint(x: cx - s, y: cy - a), tangent2End: CGPoint(x: cx - s, y: cy + a), radius: r)
        // Left arm top-left outer corner
        p.addArc(tangent1End: CGPoint(x: cx - s, y: cy + a), tangent2End: CGPoint(x: cx - a, y: cy + a), radius: r)
        // Top-left inner armpit fillet
        p.addArc(tangent1End: CGPoint(x: cx - a, y: cy + a), tangent2End: CGPoint(x: cx - a, y: cy + s), radius: f)
        // Top arm top-left outer corner
        p.addArc(tangent1End: CGPoint(x: cx - a, y: cy + s), tangent2End: CGPoint(x: cx, y: cy + s), radius: r)
        p.closeSubpath()
        return p
    }

    // MARK: - Low-Level CoreGraphics Shading & ICNS Container Helpers

    @inline(__always)
    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static func drawLinearGradient(
        in ctx: CGContext,
        colors: [CGColor],
        locations: [CGFloat],
        start: CGPoint,
        end: CGPoint
    ) {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations) else {
            return
        }
        ctx.drawLinearGradient(
            gradient,
            start: start,
            end: end,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    private static func drawRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        innerColor: CGColor,
        outerColor: CGColor
    ) {
        guard outerRadius > innerRadius else { return }
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let locs: [CGFloat] = [0.0, 1.0]
        guard let gradient = CGGradient(
            colorsSpace: space,
            colors: [innerColor, outerColor] as CFArray,
            locations: locs
        ) else {
            return
        }
        ctx.saveGState()
        ctx.drawRadialGradient(
            gradient,
            startCenter: center,
            startRadius: innerRadius,
            endCenter: center,
            endRadius: outerRadius,
            options: [.drawsBeforeStartLocation]
        )
        ctx.restoreGState()
    }

    private static func drawBeveledPathStroke(
        in ctx: CGContext,
        path: CGPath,
        bounds: CGRect,
        lineWidth: CGFloat,
        topColor: CGColor,
        midColor: CGColor,
        bottomColor: CGColor
    ) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setLineWidth(lineWidth)
        ctx.setLineJoin(.round)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        drawLinearGradient(
            in: ctx,
            colors: [topColor, midColor, bottomColor],
            locations: [0.0, 0.52, 1.0],
            start: CGPoint(x: bounds.midX, y: bounds.maxY),
            end: CGPoint(x: bounds.midX, y: bounds.minY)
        )
        ctx.restoreGState()
    }

    private static func downsampleCGImage(_ source: CGImage, to targetSize: Int) -> CGImage? {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: targetSize,
            height: targetSize,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high
        ctx.clear(CGRect(x: 0, y: 0, width: targetSize, height: targetSize))
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: targetSize, height: targetSize))
        return ctx.makeImage()
    }

    private static func allocateFallbackCGImage(size: Int) -> CGImage? {
        let space = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        ctx.setFillColor(srgb(0.10, 0.13, 0.26, 1.0))
        ctx.fillEllipse(in: CGRect(x: 2, y: 2, width: size - 4, height: size - 4))
        return ctx.makeImage()
    }

    private static func writePureICNSContainer(chunks: [(tag: String, data: Data)], to outputURL: URL) throws {
        guard !chunks.isEmpty else {
            throw MasterAppIconError.icnsWriteFailed(path: outputURL.path, reason: "No PNG icon chunks generated")
        }

        var totalBytes: UInt32 = 8
        for chunk in chunks {
            totalBytes &+= UInt32(8 + chunk.data.count)
        }

        var container = Data(capacity: Int(totalBytes))
        container.append(contentsOf: [0x69, 0x63, 0x6E, 0x73]) // "icns"
        var bigTotal = totalBytes.bigEndian
        withUnsafeBytes(of: &bigTotal) { container.append(contentsOf: $0) }

        for chunk in chunks {
            let tagBytes = Array(chunk.tag.utf8.prefix(4))
            guard tagBytes.count == 4 else { continue }
            container.append(contentsOf: tagBytes)
            var chunkLen = UInt32(8 + chunk.data.count).bigEndian
            withUnsafeBytes(of: &chunkLen) { container.append(contentsOf: $0) }
            container.append(chunk.data)
        }

        do {
            try container.write(to: outputURL, options: .atomic)
        } catch {
            throw MasterAppIconError.icnsWriteFailed(path: outputURL.path, reason: error.localizedDescription)
        }
    }
}
