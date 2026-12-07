import AppKit
import CoreGraphics
import Foundation

public enum MasterIconRenderer {
    public static func renderIconCGImage(size: Int = 1024) throws -> CGImage {
        let s = max(16, size)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: s,
            height: s,
            bitsPerComponent: 8,
            bytesPerRow: s * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "DoubleEdgedArt", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create CGContext for icon"])
        }

        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.interpolationQuality = .high

        // Normalize coordinate system to 0...1024 (origin bottom-left)
        let scale = CGFloat(s) / 1024.0
        ctx.scaleBy(x: scale, y: scale)

        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        // 1. macOS squircle silhouette with subtle outer ambient shadow
        let iconRect = CGRect(x: 92, y: 92, width: 840, height: 840)
        let squirclePath = continuousSquirclePath(in: iconRect, cornerRadius: 192)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: rgba(0, 0, 0, 0.52))
        ctx.setFillColor(rgba(18, 12, 10))
        ctx.addPath(squirclePath)
        ctx.fillPath()
        ctx.restoreGState()

        // Clip inside squircle for interior artwork
        ctx.saveGState()
        ctx.addPath(squirclePath)
        ctx.clip()

        // 2. Deep Aegean bronze-obsidian radial backdrop
        if let bgGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [
                rgba(66, 33, 18),
                rgba(31, 17, 13),
                rgba(14, 10, 12)
            ] as CFArray,
            locations: [0.0, 0.58, 1.0]
        ) {
            ctx.drawRadialGradient(
                bgGrad,
                startCenter: CGPoint(x: 512, y: 600),
                startRadius: 30,
                endCenter: CGPoint(x: 512, y: 512),
                endRadius: 620,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Subtle warmforge upper glow
        if let forgeGlow = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(245, 174, 66, 0.24), rgba(245, 174, 66, 0.0)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawRadialGradient(
                forgeGlow,
                startCenter: CGPoint(x: 512, y: 760),
                startRadius: 10,
                endCenter: CGPoint(x: 512, y: 720),
                endRadius: 390,
                options: [.drawsAfterEndLocation]
            )
        }

        // 3. Embossed Spartan Hoplon Shield Medallion in center
        let center = CGPoint(x: 512, y: 500)
        let outerShieldR: CGFloat = 316
        let innerShieldR: CGFloat = 266

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 26, color: rgba(0, 0, 0, 0.65))
        ctx.addEllipse(in: CGRect(x: center.x - outerShieldR, y: center.y - outerShieldR, width: outerShieldR * 2, height: outerShieldR * 2))
        ctx.setFillColor(rgba(168, 114, 42))
        ctx.fillPath()
        ctx.restoreGState()

        // Burnished bronze rim gradient on Hoplon shield
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: center.x - outerShieldR, y: center.y - outerShieldR, width: outerShieldR * 2, height: outerShieldR * 2))
        ctx.clip()
        if let rimGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(252, 224, 142), rgba(196, 134, 45), rgba(104, 61, 18), rgba(226, 172, 78)] as CFArray,
            locations: [0.0, 0.42, 0.82, 1.0]
        ) {
            ctx.drawLinearGradient(
                rimGrad,
                start: CGPoint(x: 240, y: 820),
                end: CGPoint(x: 784, y: 180),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        // Greek meander / geometric notches around the bronze shield border
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        let tickCount = 36
        for i in 0..<tickCount {
            let angle = CGFloat(i) * (2.0 * .pi / CGFloat(tickCount))
            ctx.saveGState()
            ctx.rotate(by: angle)
            let notch = CGRect(x: -7, y: innerShieldR + 14, width: 14, height: 22)
            ctx.setFillColor(i.isMultiple(of: 2) ? rgba(78, 43, 14, 0.72) : rgba(255, 236, 176, 0.45))
            ctx.fill(notch)
            ctx.restoreGState()
        }
        ctx.restoreGState()

        // Crimson Spartan shield core
        ctx.saveGState()
        let innerRect = CGRect(x: center.x - innerShieldR, y: center.y - innerShieldR, width: innerShieldR * 2, height: innerShieldR * 2)
        ctx.addEllipse(in: innerRect)
        ctx.clip()
        if let crimsonGrad = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(156, 38, 29), rgba(92, 19, 17), rgba(44, 10, 12)] as CFArray,
            locations: [0.0, 0.65, 1.0]
        ) {
            ctx.drawRadialGradient(
                crimsonGrad,
                startCenter: CGPoint(x: center.x, y: center.y + 70),
                startRadius: 20,
                endCenter: center,
                endRadius: innerShieldR,
                options: [.drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        ctx.setStrokeColor(rgba(255, 222, 138, 0.65))
        ctx.setLineWidth(5)
        ctx.strokeEllipse(in: innerRect)

        // 4. Crossed Twin Greek Xiphos Leaf-Blades ("Double Edged" centerpiece!)
        drawGreekXiphos(in: ctx, colorSpace: colorSpace, pivot: CGPoint(x: 512, y: 492), angleDegrees: -38, mirrored: false)
        drawGreekXiphos(in: ctx, colorSpace: colorSpace, pivot: CGPoint(x: 512, y: 492), angleDegrees: 38, mirrored: true)

        // 5. Central Spartan Corinthian Crest & Plume locking the crossed blades together
        drawCorinthianCrest(in: ctx, colorSpace: colorSpace, center: CGPoint(x: 512, y: 486))

        // 6. Outer squircle rim highlight & inner border
        ctx.addPath(continuousSquirclePath(in: iconRect.insetBy(dx: 4, dy: 4), cornerRadius: 188))
        ctx.setStrokeColor(rgba(250, 211, 122, 0.48))
        ctx.setLineWidth(8)
        ctx.strokePath()

        ctx.addPath(continuousSquirclePath(in: iconRect.insetBy(dx: 16, dy: 16), cornerRadius: 176))
        ctx.setStrokeColor(rgba(255, 240, 196, 0.14))
        ctx.setLineWidth(3)
        ctx.strokePath()

        ctx.restoreGState()

        guard let out = ctx.makeImage() else {
            throw NSError(domain: "DoubleEdgedArt", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize icon CGImage"])
        }
        return out
    }

    public static func writePNG(to outputURL: URL, size: Int = 1024) throws {
        let cgImage = try renderIconCGImage(size: size)
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let pngData = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "DoubleEdgedArt", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
        }
        try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try pngData.write(to: outputURL, options: .atomic)
    }

    private static func continuousSquirclePath(in rect: CGRect, cornerRadius: CGFloat) -> CGPath {
        let bezier = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)
        let path = CGMutablePath()
        var points = [NSPoint](repeating: .zero, count: 3)
        for i in 0..<bezier.elementCount {
            switch bezier.element(at: i, associatedPoints: &points) {
            case .moveTo:
                path.move(to: points[0])
            case .lineTo:
                path.addLine(to: points[0])
            case .curveTo, .cubicCurveTo:
                path.addCurve(to: points[2], control1: points[0], control2: points[1])
            case .quadraticCurveTo:
                path.addQuadCurve(to: points[1], control: points[0])
            case .closePath:
                path.closeSubpath()
            @unknown default:
                break
            }
        }
        return path
    }

    private static func drawGreekXiphos(
        in ctx: CGContext,
        colorSpace: CGColorSpace,
        pivot: CGPoint,
        angleDegrees: CGFloat,
        mirrored: Bool
    ) {
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        ctx.saveGState()
        ctx.translateBy(x: pivot.x, y: pivot.y)
        ctx.rotate(by: angleDegrees * .pi / 180.0)
        if mirrored {
            ctx.scaleBy(x: -1, y: 1)
        }

        // Shadow under entire sword
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 20, color: rgba(0, 0, 0, 0.62))

        // Classic Greek leaf-shaped double-edged Xiphos blade (y: -90 .. +335)
        let leftHalf = CGMutablePath()
        leftHalf.move(to: CGPoint(x: 0, y: 344)) // Needle point
        leftHalf.addCurve(
            to: CGPoint(x: -44, y: 175),
            control1: CGPoint(x: -24, y: 292),
            control2: CGPoint(x: -46, y: 232)
        )
        leftHalf.addCurve(
            to: CGPoint(x: -28, y: 18),
            control1: CGPoint(x: -42, y: 118),
            control2: CGPoint(x: -26, y: 68)
        )
        leftHalf.addLine(to: CGPoint(x: -36, y: -62))
        leftHalf.addLine(to: CGPoint(x: 0, y: -62))
        leftHalf.closeSubpath()

        let rightHalf = CGMutablePath()
        rightHalf.move(to: CGPoint(x: 0, y: 344))
        rightHalf.addCurve(
            to: CGPoint(x: 44, y: 175),
            control1: CGPoint(x: 24, y: 292),
            control2: CGPoint(x: 46, y: 232)
        )
        rightHalf.addCurve(
            to: CGPoint(x: 28, y: 18),
            control1: CGPoint(x: 42, y: 118),
            control2: CGPoint(x: 26, y: 68)
        )
        rightHalf.addLine(to: CGPoint(x: 36, y: -62))
        rightHalf.addLine(to: CGPoint(x: 0, y: -62))
        rightHalf.closeSubpath()

        let fullBlade = CGMutablePath()
        fullBlade.addPath(leftHalf)
        fullBlade.addPath(rightHalf)
        ctx.setFillColor(rgba(232, 238, 245))
        ctx.addPath(fullBlade)
        ctx.fillPath()
        ctx.restoreGState()

        // Sunlit steel-gold left bevel
        ctx.saveGState()
        ctx.addPath(leftHalf)
        ctx.clip()
        if let lg = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(255, 250, 228), rgba(226, 234, 244), rgba(168, 184, 204)] as CFArray,
            locations: [0.0, 0.55, 1.0]
        ) {
            ctx.drawLinearGradient(lg, start: CGPoint(x: -44, y: 340), end: CGPoint(x: 0, y: -62), options: [])
        }
        ctx.restoreGState()

        // Shadowed tempered steel right bevel
        ctx.saveGState()
        ctx.addPath(rightHalf)
        ctx.clip()
        if let rg = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(196, 208, 224), rgba(118, 134, 156), rgba(78, 92, 112)] as CFArray,
            locations: [0.0, 0.6, 1.0]
        ) {
            ctx.drawLinearGradient(rg, start: CGPoint(x: 0, y: 340), end: CGPoint(x: 44, y: -62), options: [])
        }
        ctx.restoreGState()

        // Golden engraved central fuller blood-groove
        let fuller = CGMutablePath()
        fuller.move(to: CGPoint(x: 0, y: 262))
        fuller.addLine(to: CGPoint(x: -8, y: 145))
        fuller.addLine(to: CGPoint(x: -7, y: -55))
        fuller.addLine(to: CGPoint(x: 7, y: -55))
        fuller.addLine(to: CGPoint(x: 8, y: 145))
        fuller.closeSubpath()
        ctx.setFillColor(rgba(218, 158, 52, 0.88))
        ctx.addPath(fuller)
        ctx.fillPath()

        // Crisp central ridge highlight
        ctx.setStrokeColor(rgba(255, 252, 236, 0.92))
        ctx.setLineWidth(3.0)
        ctx.move(to: CGPoint(x: 0, y: -58))
        ctx.addLine(to: CGPoint(x: 0, y: 338))
        ctx.strokePath()

        // Sculpted Bronze Crossguard (-62 .. -98)
        let guardPath = CGMutablePath()
        guardPath.addRoundedRect(in: CGRect(x: -86, y: -98, width: 172, height: 38), cornerWidth: 16, cornerHeight: 16)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 10, color: rgba(0, 0, 0, 0.5))
        ctx.setFillColor(rgba(214, 154, 54))
        ctx.addPath(guardPath)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(guardPath)
        ctx.clip()
        if let gg = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(255, 230, 148), rgba(202, 138, 42), rgba(118, 70, 18)] as CFArray,
            locations: [0.0, 0.52, 1.0]
        ) {
            ctx.drawLinearGradient(gg, start: CGPoint(x: -86, y: -60), end: CGPoint(x: 86, y: -98), options: [])
        }
        ctx.restoreGState()

        // Wrapped Leather Grip (-98 .. -228)
        let gripRect = CGRect(x: -20, y: -228, width: 40, height: 130)
        ctx.setFillColor(rgba(74, 30, 18))
        ctx.fill(gripRect)
        ctx.setStrokeColor(rgba(238, 184, 84, 0.78))
        ctx.setLineWidth(4)
        for rib in stride(from: -212, through: -112, by: 24) {
            ctx.move(to: CGPoint(x: -20, y: CGFloat(rib)))
            ctx.addLine(to: CGPoint(x: 20, y: CGFloat(rib + 8)))
            ctx.strokePath()
        }

        // Bronze Pommel Disc & Crimson Ruby (-228 .. -282)
        let pommelRect = CGRect(x: -36, y: -278, width: 72, height: 56)
        ctx.setFillColor(rgba(226, 170, 68))
        ctx.fillEllipse(in: pommelRect)
        ctx.setStrokeColor(rgba(112, 66, 16))
        ctx.setLineWidth(4)
        ctx.strokeEllipse(in: pommelRect)
        ctx.setFillColor(rgba(196, 36, 32))
        ctx.fillEllipse(in: pommelRect.insetBy(dx: 18, dy: 14))

        ctx.restoreGState()
    }

    private static func drawCorinthianCrest(
        in ctx: CGContext,
        colorSpace: CGColorSpace,
        center: CGPoint
    ) {
        func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
            CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
        }

        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)

        // Sweeping Crimson Spartan Horsehair Plume Crown
        let plume = CGMutablePath()
        plume.move(to: CGPoint(x: -96, y: 66))
        plume.addCurve(
            to: CGPoint(x: 0, y: 196),
            control1: CGPoint(x: -114, y: 148),
            control2: CGPoint(x: -56, y: 196)
        )
        plume.addCurve(
            to: CGPoint(x: 96, y: 66),
            control1: CGPoint(x: 56, y: 196),
            control2: CGPoint(x: 114, y: 148)
        )
        plume.addCurve(
            to: CGPoint(x: -96, y: 66),
            control1: CGPoint(x: 52, y: 108),
            control2: CGPoint(x: -52, y: 108)
        )
        plume.closeSubpath()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 18, color: rgba(0, 0, 0, 0.58))
        ctx.setFillColor(rgba(208, 38, 32))
        ctx.addPath(plume)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(plume)
        ctx.clip()
        if let pg = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(255, 92, 68), rgba(198, 30, 26), rgba(114, 14, 16)] as CFArray,
            locations: [0.0, 0.58, 1.0]
        ) {
            ctx.drawLinearGradient(pg, start: CGPoint(x: 0, y: 196), end: CGPoint(x: 0, y: 66), options: [])
        }
        // Subtle radial plume comb lines
        ctx.setStrokeColor(rgba(255, 206, 176, 0.28))
        ctx.setLineWidth(3)
        for deg in stride(from: -54, through: 54, by: 18) {
            let rad = CGFloat(deg) * .pi / 180.0
            ctx.move(to: CGPoint(x: sin(rad) * 58, y: 62 + cos(rad) * 42))
            ctx.addLine(to: CGPoint(x: sin(rad) * 102, y: 62 + cos(rad) * 124))
            ctx.strokePath()
        }
        ctx.restoreGState()

        // Bronze plume comb holder
        let comb = CGMutablePath()
        comb.addRoundedRect(in: CGRect(x: -58, y: 64, width: 116, height: 24), cornerWidth: 10, cornerHeight: 10)
        ctx.setFillColor(rgba(236, 182, 74))
        ctx.addPath(comb)
        ctx.fillPath()

        // Corinthian Bronze Helmet Dome & Sharp Cheekguards
        let helm = CGMutablePath()
        helm.move(to: CGPoint(x: 0, y: 82))
        helm.addCurve(to: CGPoint(x: -92, y: -4), control1: CGPoint(x: -66, y: 82), control2: CGPoint(x: -94, y: 42))
        helm.addLine(to: CGPoint(x: -82, y: -112))
        helm.addLine(to: CGPoint(x: -18, y: -146))
        helm.addLine(to: CGPoint(x: -14, y: -46))
        helm.addLine(to: CGPoint(x: 14, y: -46))
        helm.addLine(to: CGPoint(x: 18, y: -146))
        helm.addLine(to: CGPoint(x: 82, y: -112))
        helm.addLine(to: CGPoint(x: 92, y: -4))
        helm.addCurve(to: CGPoint(x: 0, y: 82), control1: CGPoint(x: 94, y: 42), control2: CGPoint(x: 66, y: 82))
        helm.closeSubpath()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 24, color: rgba(0, 0, 0, 0.72))
        ctx.setFillColor(rgba(222, 166, 62))
        ctx.addPath(helm)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(helm)
        ctx.clip()
        if let hg = CGGradient(
            colorsSpace: colorSpace,
            colors: [rgba(255, 236, 162), rgba(218, 158, 54), rgba(128, 78, 22), rgba(238, 188, 86)] as CFArray,
            locations: [0.0, 0.42, 0.78, 1.0]
        ) {
            ctx.drawLinearGradient(hg, start: CGPoint(x: -92, y: 82), end: CGPoint(x: 92, y: -146), options: [])
        }
        ctx.restoreGState()

        ctx.setStrokeColor(rgba(255, 242, 192, 0.85))
        ctx.setLineWidth(4.5)
        ctx.addPath(helm)
        ctx.strokePath()

        // Fierce Corinthian T-Slit Eye Visor & Noseguard Shadow
        let visorLeft = CGMutablePath()
        visorLeft.move(to: CGPoint(x: -10, y: 4))
        visorLeft.addLine(to: CGPoint(x: -66, y: 18))
        visorLeft.addLine(to: CGPoint(x: -56, y: -12))
        visorLeft.addLine(to: CGPoint(x: -10, y: -14))
        visorLeft.closeSubpath()

        let visorRight = CGMutablePath()
        visorRight.move(to: CGPoint(x: 10, y: 4))
        visorRight.addLine(to: CGPoint(x: 66, y: 18))
        visorRight.addLine(to: CGPoint(x: 56, y: -12))
        visorRight.addLine(to: CGPoint(x: 10, y: -14))
        visorRight.closeSubpath()

        ctx.setFillColor(rgba(16, 10, 12, 0.96))
        ctx.addPath(visorLeft)
        ctx.addPath(visorRight)
        ctx.fillPath()

        // Subtle glowing amber eyes inside visor slits
        ctx.setFillColor(rgba(255, 196, 76, 0.85))
        ctx.fillEllipse(in: CGRect(x: -48, y: -4, width: 18, height: 8))
        ctx.fillEllipse(in: CGRect(x: 30, y: -4, width: 18, height: 8))

        ctx.restoreGState()
    }
}
