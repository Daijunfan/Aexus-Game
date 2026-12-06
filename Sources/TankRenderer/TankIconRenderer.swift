import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum TankRendererError: LocalizedError, Sendable {
    case invalidSize(Int)
    case contextCreationFailed
    case imageExtractionFailed
    case pngWriteFailed(URL)

    public var errorDescription: String? {
        switch self {
        case .invalidSize(let size):
            return "Invalid output size: \(size). Expected a positive pixel dimension."
        case .contextCreationFailed:
            return "Failed to allocate sRGB CoreGraphics bitmap context."
        case .imageExtractionFailed:
            return "Failed to extract CGImage from bitmap context."
        case .pngWriteFailed(let url):
            return "Failed to write PNG image to \(url.path)."
        }
    }
}

/// Renders the flagship macOS Tank Classics application icon at any square resolution (16..2048 px)
/// using pure CoreGraphics without requiring a window server.
public enum TankIconRenderer: Sendable {
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    public static func renderIcon(size: Int) throws -> CGImage {
        guard (16...2048).contains(size) else {
            throw TankRendererError.invalidSize(size)
        }
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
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

        // Normalize all drawing coordinates into a 1024x1024 design space.
        let scale = CGFloat(size) / 1024.0
        ctx.scaleBy(x: scale, y: scale)

        drawSquircleBase(in: ctx)
        ctx.saveGState()
        clipToSquircle(in: ctx)
        drawTacticalGrid(in: ctx)
        drawRadarGlow(in: ctx)
        drawArmorBezel(in: ctx)
        drawMainBattleTank(in: ctx)
        drawTopSheenAndRivets(in: ctx)
        ctx.restoreGState()

        guard let image = ctx.makeImage() else {
            throw TankRendererError.imageExtractionFailed
        }
        return image
    }

    public static func writeIcon(to url: URL, size: Int = 1024) throws {
        let image = try renderIcon(size: size)
        try writePNG(image, to: url)
    }

    public static func writePNG(_ image: CGImage, to url: URL) throws {
        let parent = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw TankRendererError.pngWriteFailed(url)
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw TankRendererError.pngWriteFailed(url)
        }
    }

    // MARK: - Geometry & Color Helpers

    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(colorSpace: colorSpace, components: [r / 255.0, g / 255.0, b / 255.0, a])!
    }

    private static var iconRect: CGRect {
        CGRect(x: 92, y: 92, width: 840, height: 840)
    }

    private static func squirclePath(rect: CGRect, radius: CGFloat) -> CGPath {
        CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    private static func clipToSquircle(in ctx: CGContext) {
        ctx.addPath(squirclePath(rect: iconRect, radius: 188))
        ctx.clip()
    }

    // MARK: - Layers

    private static func drawSquircleBase(in ctx: CGContext) {
        let rect = iconRect
        let path = squirclePath(rect: rect, radius: 188)

        // Soft macOS icon drop shadow
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -22), blur: 42, color: rgba(0, 0, 0, 0.56))
        ctx.addPath(path)
        ctx.setFillColor(rgba(14, 19, 17, 1))
        ctx.fillPath()
        ctx.restoreGState()

        // Deep military olive-titanium gradient backdrop
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()

        let baseGradient = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(41, 56, 46, 1),
                rgba(22, 31, 26, 1),
                rgba(11, 16, 14, 1)
            ] as CFArray,
            locations: [0.0, 0.52, 1.0]
        )!
        ctx.drawLinearGradient(
            baseGradient,
            start: CGPoint(x: 512, y: rect.maxY),
            end: CGPoint(x: 512, y: rect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )

        // Warm gunmetal ambient highlight behind the turret
        let radialGlow = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(72, 114, 82, 0.38),
                rgba(30, 56, 40, 0.14),
                rgba(10, 14, 12, 0.0)
            ] as CFArray,
            locations: [0.0, 0.55, 1.0]
        )!
        ctx.drawRadialGradient(
            radialGlow,
            startCenter: CGPoint(x: 512, y: 540),
            startRadius: 20,
            endCenter: CGPoint(x: 512, y: 512),
            endRadius: 430,
            options: [.drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }

    private static func drawTacticalGrid(in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(rgba(120, 210, 150, 0.065))
        ctx.setLineWidth(2.0)

        let step: CGFloat = 56
        var x = iconRect.minX + 28
        while x < iconRect.maxX {
            ctx.move(to: CGPoint(x: x, y: iconRect.minY))
            ctx.addLine(to: CGPoint(x: x, y: iconRect.maxY))
            x += step
        }
        var y = iconRect.minY + 28
        while y < iconRect.maxY {
            ctx.move(to: CGPoint(x: iconRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: iconRect.maxX, y: y))
            y += step
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawRadarGlow(in ctx: CGContext) {
        let center = CGPoint(x: 512, y: 500)

        // Subtle emerald CRT radar rings
        ctx.saveGState()
        for (radius, alpha) in [(165.0, 0.24), (275.0, 0.18), (375.0, 0.12)] as [(CGFloat, CGFloat)] {
            ctx.setStrokeColor(rgba(96, 238, 152, alpha))
            ctx.setLineWidth(3.0)
            ctx.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }

        // Crosshair ticks
        ctx.setStrokeColor(rgba(248, 196, 74, 0.22))
        ctx.setLineWidth(3.0)
        let tickPairs: [(CGPoint, CGPoint)] = [
            (CGPoint(x: center.x - 395, y: center.y), CGPoint(x: center.x - 310, y: center.y)),
            (CGPoint(x: center.x + 310, y: center.y), CGPoint(x: center.x + 395, y: center.y)),
            (CGPoint(x: center.x, y: center.y - 385), CGPoint(x: center.x, y: center.y - 305)),
            (CGPoint(x: center.x, y: center.y + 305), CGPoint(x: center.x, y: center.y + 385))
        ]
        for (a, b) in tickPairs {
            ctx.move(to: a)
            ctx.addLine(to: b)
        }
        ctx.strokePath()

        // Radar sweep wedge in upper-right quadrant
        let sweep = CGMutablePath()
        sweep.move(to: center)
        sweep.addArc(center: center, radius: 375, startAngle: 0.28, endAngle: 1.02, clockwise: false)
        sweep.closeSubpath()
        ctx.addPath(sweep)
        ctx.clip()

        let sweepGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(86, 244, 154, 0.22), rgba(86, 244, 154, 0.0)] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawRadialGradient(
            sweepGrad,
            startCenter: center,
            startRadius: 30,
            endCenter: center,
            endRadius: 375,
            options: []
        )
        ctx.restoreGState()
    }

    private static func drawArmorBezel(in ctx: CGContext) {
        let inner = iconRect.insetBy(dx: 16, dy: 16)
        let innerPath = squirclePath(rect: inner, radius: 172)

        ctx.saveGState()
        ctx.addPath(innerPath)
        ctx.setStrokeColor(rgba(182, 212, 186, 0.16))
        ctx.setLineWidth(4.0)
        ctx.strokePath()

        let outerStroke = squirclePath(rect: iconRect.insetBy(dx: 3, dy: 3), radius: 185)
        ctx.addPath(outerStroke)
        ctx.setStrokeColor(rgba(255, 255, 255, 0.14))
        ctx.setLineWidth(5.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawMainBattleTank(in ctx: CGContext) {
        // Ground contact shadow beneath the hull and treads
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 34, color: rgba(0, 0, 0, 0.72))
        let shadowHull = CGPath(roundedRect: CGRect(x: 248, y: 218, width: 528, height: 472), cornerWidth: 46, cornerHeight: 46, transform: nil)
        ctx.addPath(shadowHull)
        ctx.setFillColor(rgba(8, 12, 10, 0.85))
        ctx.fillPath()
        ctx.restoreGState()

        // 1. Left & Right Armored Treads
        for trackX in [242.0, 650.0] as [CGFloat] {
            let trackRect = CGRect(x: trackX, y: 214, width: 132, height: 486)
            let trackPath = CGPath(roundedRect: trackRect, cornerWidth: 28, cornerHeight: 28, transform: nil)

            ctx.saveGState()
            ctx.addPath(trackPath)
            ctx.clip()

            let trackGrad = CGGradient(
                colorsSpace: colorSpace,
                colors: [
                    rgba(82, 92, 86, 1),
                    rgba(44, 51, 47, 1),
                    rgba(26, 30, 28, 1)
                ] as CFArray,
                locations: [0.0, 0.45, 1.0]
            )!
            ctx.drawLinearGradient(
                trackGrad,
                start: CGPoint(x: trackRect.minX, y: trackRect.midY),
                end: CGPoint(x: trackRect.maxX, y: trackRect.midY),
                options: []
            )

            // Individual tread grouser plates
            var ty = trackRect.minY + 18
            while ty < trackRect.maxY - 14 {
                let plate = CGRect(x: trackRect.minX + 10, y: ty, width: trackRect.width - 20, height: 22)
                ctx.setFillColor(rgba(20, 24, 22, 0.82))
                ctx.fill(plate)

                let highlight = CGRect(x: trackRect.minX + 12, y: ty + 15, width: trackRect.width - 24, height: 5)
                ctx.setFillColor(rgba(156, 174, 162, 0.34))
                ctx.fill(highlight)
                ty += 38
            }
            ctx.restoreGState()

            ctx.addPath(trackPath)
            ctx.setStrokeColor(rgba(170, 192, 176, 0.32))
            ctx.setLineWidth(4.0)
            ctx.strokePath()
        }

        // 2. Main Sloped Composite Armor Hull
        let hullRect = CGRect(x: 344, y: 244, width: 336, height: 428)
        let hullPath = CGPath(roundedRect: hullRect, cornerWidth: 34, cornerHeight: 34, transform: nil)

        ctx.saveGState()
        ctx.addPath(hullPath)
        ctx.clip()

        let hullGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(132, 162, 118, 1),
                rgba(84, 110, 78, 1),
                rgba(46, 63, 46, 1)
            ] as CFArray,
            locations: [0.0, 0.5, 1.0]
        )!
        ctx.drawLinearGradient(
            hullGrad,
            start: CGPoint(x: hullRect.minX, y: hullRect.maxY),
            end: CGPoint(x: hullRect.maxX, y: hullRect.minY),
            options: []
        )

        // Front glacis armor bevel
        let glacis = CGRect(x: hullRect.minX + 20, y: hullRect.maxY - 92, width: hullRect.width - 40, height: 68)
        ctx.setFillColor(rgba(164, 196, 148, 0.22))
        ctx.addPath(CGPath(roundedRect: glacis, cornerWidth: 14, cornerHeight: 14, transform: nil))
        ctx.fillPath()

        // Rear engine deck vents
        for i in 0..<4 {
            let vent = CGRect(x: hullRect.minX + 46, y: hullRect.minY + 30 + CGFloat(i) * 20, width: hullRect.width - 92, height: 10)
            ctx.setFillColor(rgba(22, 30, 24, 0.72))
            ctx.addPath(CGPath(roundedRect: vent, cornerWidth: 4, cornerHeight: 4, transform: nil))
            ctx.fillPath()
        }
        ctx.restoreGState()

        ctx.addPath(hullPath)
        ctx.setStrokeColor(rgba(208, 232, 196, 0.45))
        ctx.setLineWidth(5.0)
        ctx.strokePath()

        // Dual amber tactical headlights on front hull
        for lx in [378.0, 610.0] as [CGFloat] {
            let lampCenter = CGPoint(x: lx + 18, y: 656)
            let glow = CGGradient(
                colorsSpace: colorSpace,
                colors: [rgba(255, 224, 128, 0.85), rgba(255, 178, 48, 0.0)] as CFArray,
                locations: [0.0, 1.0]
            )!
            ctx.drawRadialGradient(glow, startCenter: lampCenter, startRadius: 4, endCenter: lampCenter, endRadius: 36, options: [])
            ctx.setFillColor(rgba(255, 238, 172, 1))
            ctx.fillEllipse(in: CGRect(x: lampCenter.x - 10, y: lampCenter.y - 10, width: 20, height: 20))
        }

        // 3. Heavy Cannon Barrel + Muzzle Brake (pointing straight up toward 12 o'clock)
        let barrelRect = CGRect(x: 486, y: 556, width: 52, height: 266)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 18, color: rgba(0, 0, 0, 0.55))
        let barrelPath = CGPath(roundedRect: barrelRect, cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.addPath(barrelPath)
        ctx.setFillColor(rgba(78, 96, 76, 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(barrelPath)
        ctx.clip()
        let barrelGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(52, 66, 52, 1),
                rgba(154, 182, 144, 1),
                rgba(198, 222, 186, 1),
                rgba(66, 82, 64, 1)
            ] as CFArray,
            locations: [0.0, 0.36, 0.54, 1.0]
        )!
        ctx.drawLinearGradient(
            barrelGrad,
            start: CGPoint(x: barrelRect.minX, y: barrelRect.midY),
            end: CGPoint(x: barrelRect.maxX, y: barrelRect.midY),
            options: []
        )
        ctx.restoreGState()

        // Muzzle brake collar
        let muzzleRect = CGRect(x: 472, y: 800, width: 80, height: 50)
        let muzzlePath = CGPath(roundedRect: muzzleRect, cornerWidth: 12, cornerHeight: 12, transform: nil)
        ctx.saveGState()
        ctx.addPath(muzzlePath)
        ctx.clip()
        ctx.drawLinearGradient(
            barrelGrad,
            start: CGPoint(x: muzzleRect.minX, y: muzzleRect.midY),
            end: CGPoint(x: muzzleRect.maxX, y: muzzleRect.midY),
            options: []
        )
        ctx.restoreGState()
        ctx.addPath(muzzlePath)
        ctx.setStrokeColor(rgba(220, 238, 212, 0.52))
        ctx.setLineWidth(4.0)
        ctx.strokePath()

        // Subtle golden muzzle energy glint
        let muzzleGlowCenter = CGPoint(x: 512, y: 862)
        let muzzleGlow = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(255, 220, 110, 0.92),
                rgba(255, 146, 36, 0.48),
                rgba(255, 110, 20, 0.0)
            ] as CFArray,
            locations: [0.0, 0.42, 1.0]
        )!
        ctx.drawRadialGradient(
            muzzleGlow,
            startCenter: muzzleGlowCenter,
            startRadius: 6,
            endCenter: muzzleGlowCenter,
            endRadius: 68,
            options: []
        )

        // 4. Cast Armored Turret
        let turretRect = CGRect(x: 386, y: 374, width: 252, height: 236)
        let turretPath = CGPath(roundedRect: turretRect, cornerWidth: 74, cornerHeight: 74, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 24, color: rgba(0, 0, 0, 0.62))
        ctx.addPath(turretPath)
        ctx.setFillColor(rgba(96, 122, 88, 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(turretPath)
        ctx.clip()
        let turretGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(176, 208, 160, 1),
                rgba(110, 140, 100, 1),
                rgba(58, 78, 56, 1)
            ] as CFArray,
            locations: [0.0, 0.48, 1.0]
        )!
        ctx.drawLinearGradient(
            turretGrad,
            start: CGPoint(x: turretRect.minX, y: turretRect.maxY),
            end: CGPoint(x: turretRect.maxX, y: turretRect.minY),
            options: []
        )
        ctx.restoreGState()

        ctx.addPath(turretPath)
        ctx.setStrokeColor(rgba(226, 244, 216, 0.56))
        ctx.setLineWidth(5.5)
        ctx.strokePath()

        // Commander hatch + gold star emblem
        let hatchRect = CGRect(x: 454, y: 432, width: 116, height: 116)
        ctx.setFillColor(rgba(54, 72, 52, 0.92))
        ctx.fillEllipse(in: hatchRect)
        ctx.setStrokeColor(rgba(244, 204, 92, 0.85))
        ctx.setLineWidth(5.0)
        ctx.strokeEllipse(in: hatchRect)

        drawGoldStar(in: ctx, center: CGPoint(x: 512, y: 490), outerRadius: 38, innerRadius: 16)
    }

    private static func drawGoldStar(in ctx: CGContext, center: CGPoint, outerRadius: CGFloat, innerRadius: CGFloat) {
        let path = CGMutablePath()
        for i in 0..<10 {
            let angle = CGFloat(i) * (.pi / 5.0) + (.pi / 2.0)
            let radius = (i % 2 == 0) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let goldGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(255, 240, 164, 1),
                rgba(242, 186, 54, 1),
                rgba(186, 122, 22, 1)
            ] as CFArray,
            locations: [0.0, 0.52, 1.0]
        )!
        ctx.drawLinearGradient(
            goldGrad,
            start: CGPoint(x: center.x, y: center.y + outerRadius),
            end: CGPoint(x: center.x, y: center.y - outerRadius),
            options: []
        )
        ctx.restoreGState()
    }

    private static func drawTopSheenAndRivets(in ctx: CGContext) {
        // Subtle top glass sheen
        let sheen = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(255, 255, 255, 0.14), rgba(255, 255, 255, 0.0)] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(
            sheen,
            start: CGPoint(x: 512, y: iconRect.maxY),
            end: CGPoint(x: 512, y: iconRect.maxY - 220),
            options: []
        )

        // Four corner armor rivets
        let inset: CGFloat = 68
        let corners = [
            CGPoint(x: iconRect.minX + inset, y: iconRect.minY + inset),
            CGPoint(x: iconRect.maxX - inset, y: iconRect.minY + inset),
            CGPoint(x: iconRect.minX + inset, y: iconRect.maxY - inset),
            CGPoint(x: iconRect.maxX - inset, y: iconRect.maxY - inset)
        ]
        for pt in corners {
            ctx.setFillColor(rgba(16, 22, 18, 0.85))
            ctx.fillEllipse(in: CGRect(x: pt.x - 14, y: pt.y - 14, width: 28, height: 28))
            ctx.setFillColor(rgba(162, 184, 166, 0.58))
            ctx.fillEllipse(in: CGRect(x: pt.x - 9, y: pt.y - 8, width: 18, height: 18))
        }
    }
}
