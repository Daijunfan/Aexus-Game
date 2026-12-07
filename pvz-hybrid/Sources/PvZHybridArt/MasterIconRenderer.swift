import Foundation
import CoreGraphics
import AppKit
import ImageIO

public enum MasterIconRenderer {
    public static func renderIconImage(size: Int = 1024) -> CGImage? {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: size, height: size,
            bitsPerComponent: 8, bytesPerRow: size * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.interpolationQuality = .high
        // Top-down coordinate space normalized to 1024x1024
        ctx.translateBy(x: 0, y: CGFloat(size))
        ctx.scaleBy(x: CGFloat(size) / 1024.0, y: -CGFloat(size) / 1024.0)

        let pak = PopCapPakLoader.shared

        // 1. Apple HIG Continuous-Curvature Squircle (824x824 centered inside 1024x1024 -> 100px margin)
        let squircleRect = CGRect(x: 100, y: 100, width: 824, height: 824)
        let cornerRadius: CGFloat = 185.4
        let squirclePath = CGPath(roundedRect: squircleRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

        // Subtle macOS drop shadow under squircle
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 22), blur: 36, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
        ctx.setFillColor(CGColor(red: 0.16, green: 0.09, blue: 0.02, alpha: 1))
        ctx.addPath(squirclePath)
        ctx.fillPath()
        ctx.restoreGState()

        // 2. Clip interior to Squircle for Gold-Card + Lush PopCap Lawn Medallion
        ctx.saveGState()
        ctx.addPath(squirclePath)
        ctx.clip()

        // Rich radial dark-amber to emerald-turf background
        let bgColors = [
            CGColor(red: 0.36, green: 0.64, blue: 0.16, alpha: 1.0),
            CGColor(red: 0.18, green: 0.38, blue: 0.08, alpha: 1.0),
            CGColor(red: 0.12, green: 0.16, blue: 0.05, alpha: 1.0)
        ] as CFArray
        if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.62, 1.0]) {
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: 470, y: 460), startRadius: 40,
                endCenter: CGPoint(x: 512, y: 512), endRadius: 560,
                options: [.drawsAfterEndLocation]
            )
        }

        // Subtle PopCap grass checkerboard turf bands at bottom half
        for col in 0..<5 {
            for row in 0..<3 {
                if (col + row) % 2 == 0 {
                    ctx.setFillColor(CGColor(red: 0.46, green: 0.80, blue: 0.22, alpha: 0.18))
                } else {
                    ctx.setFillColor(CGColor(red: 0.10, green: 0.26, blue: 0.04, alpha: 0.16))
                }
                ctx.fill(CGRect(x: 100 + CGFloat(col) * 165, y: 520 + CGFloat(row) * 135, width: 165, height: 135))
            }
        }

        // Diagonal golden sheen sweep (skip fine noise for 32px Dock clarity)
        if size >= 64 {
            let sheen = CGMutablePath()
            sheen.move(to: CGPoint(x: 80, y: 340))
            sheen.addLine(to: CGPoint(x: 480, y: 80))
            sheen.addLine(to: CGPoint(x: 690, y: 80))
            sheen.addLine(to: CGPoint(x: 80, y: 560))
            sheen.closeSubpath()
            ctx.setFillColor(CGColor(red: 1.0, green: 0.94, blue: 0.65, alpha: 0.12))
            ctx.addPath(sheen)
            ctx.fillPath()
        }

        // Ornate Champagne-Gold Inner Frame (Gold Card Identity)
        let innerBorder = squircleRect.insetBy(dx: 16, dy: 16)
        let innerPath = CGPath(roundedRect: innerBorder, cornerWidth: cornerRadius - 14, cornerHeight: cornerRadius - 14, transform: nil)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.86, blue: 0.28, alpha: 0.95))
        ctx.setLineWidth(24)
        ctx.addPath(innerPath)
        ctx.strokePath()

        ctx.setStrokeColor(CGColor(red: 0.34, green: 0.19, blue: 0.03, alpha: 0.88))
        ctx.setLineWidth(6)
        ctx.addPath(CGPath(roundedRect: innerBorder.insetBy(dx: 13, dy: 13), cornerWidth: cornerRadius - 26, cornerHeight: cornerRadius - 26, transform: nil))
        ctx.strokePath()

        // Warm ambient backlight behind Pea-Sunflower & Torch-nut
        let glowColors = [
            CGColor(red: 1.0, green: 0.82, blue: 0.20, alpha: 0.62),
            CGColor(red: 1.0, green: 0.45, blue: 0.05, alpha: 0.0)
        ] as CFArray
        if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0, 1]) {
            ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 420, y: 430), startRadius: 20, endCenter: CGPoint(x: 420, y: 430), endRadius: 340, options: [])
        }

        // Ground contact shadows
        ctx.setFillColor(CGColor(red: 0.04, green: 0.10, blue: 0.02, alpha: 0.55))
        ctx.fillEllipse(in: CGRect(x: 175, y: 725, width: 410, height: 86))
        ctx.fillEllipse(in: CGRect(x: 465, y: 755, width: 350, height: 82))

        // 3. LEFT-UPPER HERO: Pea-Sunflower (豌豆向日葵 — 68% height focal hero!)
        // Stalk & leaves
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_backleaf.png"), in: CGRect(x: 205, y: 635, width: 290, height: 135))
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_stalk_bottom.png"), in: CGRect(x: 312, y: 540, width: 82, height: 185))
        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_frontleaf.png"), in: CGRect(x: 195, y: 660, width: 310, height: 145))

        // Golden Sunflower Petal Halo (12 bold crisp petals for unmistakable silhouette at 32px!)
        drawBoldSunflowerHalo(ctx, center: CGPoint(x: 365, y: 410), innerRadius: 118, outerRadius: 222)

        // Peashooter Green Head + Smiling Eyes + Iconic Pea Snout
        drawHeroPeaSunflowerHead(ctx, center: CGPoint(x: 372, y: 412), pak: pak)

        // Ambient Occlusion Shadow separating Torch-nut foreground from Pea-Sunflower
        ctx.setFillColor(CGColor(red: 0.08, green: 0.04, blue: 0.01, alpha: 0.52))
        ctx.fillEllipse(in: CGRect(x: 455, y: 465, width: 355, height: 355))

        // 4. RIGHT-LOWER FOREGROUND HERO: Torch-nut (火炬坚果 — 54% height with blazing crown!)
        drawHeroTorchNut(ctx, center: CGPoint(x: 642, y: 622), pak: pak)

        // 5. Blazing FirePea shooting out of Pea-Sunflower across Torch-nut!
        if size >= 64 {
            HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/FirePea_flame1.png"), in: CGRect(x: 695, y: 315, width: 175, height: 120), rotationDeg: -8)
            ctx.setFillColor(CGColor(red: 1.0, green: 0.92, blue: 0.35, alpha: 1))
            ctx.setStrokeColor(CGColor(red: 0.65, green: 0.16, blue: 0.02, alpha: 1))
            ctx.setLineWidth(10)
            let orb = CGRect(x: 785, y: 338, width: 74, height: 74)
            ctx.fillEllipse(in: orb)
            ctx.strokeEllipse(in: orb)
        }

        ctx.restoreGState()

        // Crisp top-left specular rim on Squircle
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.96, blue: 0.76, alpha: 0.65))
        ctx.setLineWidth(6)
        ctx.addPath(squirclePath)
        ctx.strokePath()
        ctx.restoreGState()

        return ctx.makeImage()
    }

    public static func writePNG(size: Int = 1024, to url: URL) throws {
        guard let cg = renderIconImage(size: size) else {
            throw NSError(domain: "MasterIconRenderer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to render icon"])
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "MasterIconRenderer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create PNG destination"])
        }
        CGImageDestinationAddImage(dest, cg, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "MasterIconRenderer", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG"])
        }
    }

    private static func drawBoldSunflowerHalo(_ ctx: CGContext, center: CGPoint, innerRadius: CGFloat, outerRadius: CGFloat) {
        let count = 14
        ctx.saveGState()
        ctx.setLineWidth(16)
        ctx.setStrokeColor(CGColor(red: 0.26, green: 0.13, blue: 0.02, alpha: 1))
        for i in 0..<count {
            let angle = CGFloat(i) * (.pi * 2.0 / CGFloat(count))
            ctx.saveGState()
            ctx.translateBy(x: center.x, y: center.y)
            ctx.rotate(by: angle)
            let petalRect = CGRect(x: innerRadius * 0.68, y: -38, width: outerRadius - innerRadius * 0.55, height: 76)
            let petalPath = CGPath(roundedRect: petalRect, cornerWidth: 36, cornerHeight: 36, transform: nil)
            ctx.setFillColor(i % 2 == 0
                ? CGColor(red: 1.0, green: 0.84, blue: 0.10, alpha: 1)
                : CGColor(red: 1.0, green: 0.72, blue: 0.06, alpha: 1))
            ctx.addPath(petalPath)
            ctx.drawPath(using: .fillStroke)
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func drawHeroPeaSunflowerHead(_ ctx: CGContext, center: CGPoint, pak: PopCapPakLoader) {
        ctx.saveGState()
        let outline = CGColor(red: 0.14, green: 0.24, blue: 0.04, alpha: 1)
        ctx.setStrokeColor(outline)
        ctx.setLineWidth(18)

        // Warm golden-brown Sunflower inner ring around green head
        let ringRect = CGRect(x: center.x - 142, y: center.y - 138, width: 284, height: 276)
        ctx.setFillColor(CGColor(red: 0.68, green: 0.38, blue: 0.08, alpha: 1))
        ctx.fillEllipse(in: ringRect)
        ctx.strokeEllipse(in: ringRect)

        // Vibrant PopCap Peashooter green cranium
        let headRect = CGRect(x: center.x - 116, y: center.y - 114, width: 236, height: 228)
        ctx.setFillColor(CGColor(red: 0.44, green: 0.85, blue: 0.18, alpha: 1))
        ctx.fillEllipse(in: headRect)
        ctx.strokeEllipse(in: headRect)

        // Specular top-left highlight on green head
        ctx.setFillColor(CGColor(red: 0.74, green: 0.98, blue: 0.48, alpha: 0.65))
        ctx.fillEllipse(in: CGRect(x: center.x - 82, y: center.y - 92, width: 105, height: 62))

        // Protruding Peashooter Snout & Flared Muzzle on Right!
        let neckPath = CGMutablePath()
        neckPath.move(to: CGPoint(x: center.x + 76, y: center.y - 46))
        neckPath.addLine(to: CGPoint(x: center.x + 178, y: center.y - 62))
        neckPath.addLine(to: CGPoint(x: center.x + 178, y: center.y + 52))
        neckPath.addLine(to: CGPoint(x: center.x + 76, y: center.y + 42))
        neckPath.closeSubpath()
        ctx.setFillColor(CGColor(red: 0.38, green: 0.78, blue: 0.14, alpha: 1))
        ctx.addPath(neckPath)
        ctx.drawPath(using: .fillStroke)

        let lipRect = CGRect(x: center.x + 148, y: center.y - 74, width: 78, height: 138)
        ctx.setFillColor(CGColor(red: 0.50, green: 0.90, blue: 0.22, alpha: 1))
        ctx.fillEllipse(in: lipRect)
        ctx.strokeEllipse(in: lipRect)

        // Deep dark barrel bore (crucial for 32px Dock readability!)
        ctx.setFillColor(CGColor(red: 0.06, green: 0.12, blue: 0.02, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: center.x + 168, y: center.y - 48, width: 42, height: 86))

        // Crisp expressive eyes with bright white catchlights
        for ex in [center.x - 42, center.x + 24] {
            ctx.setFillColor(CGColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: ex - 20, y: center.y - 44, width: 40, height: 52))
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: ex - 10, y: center.y - 34, width: 16, height: 20))
        }
        ctx.restoreGState()
    }

    private static func drawHeroTorchNut(_ ctx: CGContext, center: CGPoint, pak: PopCapPakLoader) {
        ctx.saveGState()
        // Bold 3-lobe PopCap Blazing Flame Crown above Torch-nut
        let flameOutline = CGColor(red: 0.42, green: 0.08, blue: 0.01, alpha: 1)
        ctx.setStrokeColor(flameOutline)
        ctx.setLineWidth(16)

        let outerFlame = CGMutablePath()
        outerFlame.move(to: CGPoint(x: center.x - 135, y: center.y - 65))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x - 95, y: center.y - 250), control: CGPoint(x: center.x - 165, y: center.y - 180))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x - 30, y: center.y - 175), control: CGPoint(x: center.x - 55, y: center.y - 210))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x + 15, y: center.y - 310), control: CGPoint(x: center.x - 20, y: center.y - 275))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x + 68, y: center.y - 180), control: CGPoint(x: center.x + 55, y: center.y - 250))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x + 128, y: center.y - 235), control: CGPoint(x: center.x + 100, y: center.y - 230))
        outerFlame.addQuadCurve(to: CGPoint(x: center.x + 135, y: center.y - 65), control: CGPoint(x: center.x + 165, y: center.y - 155))
        outerFlame.closeSubpath()
        ctx.setFillColor(CGColor(red: 1.0, green: 0.36, blue: 0.04, alpha: 1))
        ctx.addPath(outerFlame)
        ctx.drawPath(using: .fillStroke)

        // Inner bright golden flame core
        let innerFlame = CGMutablePath()
        innerFlame.move(to: CGPoint(x: center.x - 85, y: center.y - 70))
        innerFlame.addQuadCurve(to: CGPoint(x: center.x + 8, y: center.y - 235), control: CGPoint(x: center.x - 45, y: center.y - 195))
        innerFlame.addQuadCurve(to: CGPoint(x: center.x + 88, y: center.y - 70), control: CGPoint(x: center.x + 65, y: center.y - 185))
        innerFlame.closeSubpath()
        ctx.setFillColor(CGColor(red: 1.0, green: 0.88, blue: 0.18, alpha: 1))
        ctx.addPath(innerFlame)
        ctx.fillPath()

        // Authentic PopCap Wall-nut shell silhouette + crisp bold outline
        let nutRect = CGRect(x: center.x - 142, y: center.y - 108, width: 284, height: 292)
        let nutPath = CGPath(roundedRect: nutRect, cornerWidth: 118, cornerHeight: 128, transform: nil)
        ctx.setFillColor(CGColor(red: 0.74, green: 0.45, blue: 0.18, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.24, green: 0.11, blue: 0.03, alpha: 1))
        ctx.setLineWidth(18)
        ctx.addPath(nutPath)
        ctx.drawPath(using: .fillStroke)

        // Subtle PopCap shell grooves & warm firelight forehead rim (without duplicating Wallnut_body's baked eyes!)
        ctx.saveGState()
        ctx.addPath(nutPath)
        ctx.clip()
        // Lower shell shadow gradient
        ctx.setFillColor(CGColor(red: 0.48, green: 0.25, blue: 0.08, alpha: 0.55))
        ctx.fillEllipse(in: CGRect(x: center.x - 150, y: center.y + 85, width: 300, height: 145))
        // Crisp nut shell vertical ridges
        ctx.setStrokeColor(CGColor(red: 0.44, green: 0.22, blue: 0.06, alpha: 0.45))
        ctx.setLineWidth(10)
        for rx in [-78.0, 78.0] {
            let ridge = CGMutablePath()
            ridge.move(to: CGPoint(x: center.x + CGFloat(rx), y: center.y - 82))
            ridge.addQuadCurve(to: CGPoint(x: center.x + CGFloat(rx) * 0.85, y: center.y + 152), control: CGPoint(x: center.x + CGFloat(rx) * 1.32, y: center.y + 35))
            ctx.addPath(ridge)
            ctx.strokePath()
        }
        // Warm orange firelight rim on top forehead + authentic PopCap Torchwood flame licks
        ctx.setFillColor(CGColor(red: 1.0, green: 0.52, blue: 0.08, alpha: 0.48))
        ctx.fillEllipse(in: CGRect(x: center.x - 135, y: center.y - 122, width: 270, height: 102))
        ctx.restoreGState()

        HybridSpriteSynthesizer.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1a.png"), in: CGRect(x: center.x - 132, y: center.y - 255, width: 264, height: 190), alpha: 0.92)

        // Re-stroke crisp outer shell line
        ctx.setStrokeColor(CGColor(red: 0.24, green: 0.11, blue: 0.03, alpha: 1))
        ctx.setLineWidth(18)
        ctx.addPath(nutPath)
        ctx.strokePath()

        // Determined glowing golden-white Torch-nut eyes (single crisp pair!) + fierce brow + sturdy smile
        for (ex, ew, tilt) in [(center.x - 48, CGFloat(52), CGFloat(12)), (center.x + 42, CGFloat(46), CGFloat(-12))] {
            let eyeRect = CGRect(x: ex - ew * 0.5, y: center.y - 20, width: ew, height: 58)
            ctx.setFillColor(CGColor(red: 1.0, green: 0.96, blue: 0.65, alpha: 1))
            ctx.setStrokeColor(CGColor(red: 0.24, green: 0.10, blue: 0.02, alpha: 1))
            ctx.setLineWidth(10)
            ctx.fillEllipse(in: eyeRect)
            ctx.strokeEllipse(in: eyeRect)
            ctx.setFillColor(CGColor(red: 0.86, green: 0.16, blue: 0.02, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: ex - 11, y: center.y - 2, width: 22, height: 26))
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fillEllipse(in: CGRect(x: ex - 6, y: center.y - 8, width: 10, height: 10))

            // Fierce angled PopCap brow
            ctx.saveGState()
            ctx.translateBy(x: ex, y: center.y - 24)
            ctx.rotate(by: tilt * .pi / 180.0)
            ctx.setFillColor(CGColor(red: 0.34, green: 0.13, blue: 0.02, alpha: 1))
            ctx.fill(CGRect(x: -ew * 0.58, y: -8, width: ew * 1.16, height: 14))
            ctx.restoreGState()
        }

        // Determined grin line
        let mouth = CGMutablePath()
        mouth.move(to: CGPoint(x: center.x - 36, y: center.y + 68))
        mouth.addQuadCurve(to: CGPoint(x: center.x + 34, y: center.y + 64), control: CGPoint(x: center.x, y: center.y + 84))
        ctx.setStrokeColor(CGColor(red: 0.24, green: 0.10, blue: 0.02, alpha: 1))
        ctx.setLineWidth(10)
        ctx.setLineCap(.round)
        ctx.addPath(mouth)
        ctx.strokePath()
        ctx.restoreGState()
    }
}
