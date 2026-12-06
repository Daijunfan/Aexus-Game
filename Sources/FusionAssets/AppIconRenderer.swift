import AppKit
import CoreGraphics
import Foundation
import ImageIO

public enum AppIconRenderer {
    public static func renderIconPNG(to url: URL, size: Int = 1024) throws {
        let s = max(64, size)
        guard let ctx = CGContext(
            data: nil,
            width: s,
            height: s,
            bitsPerComponent: 8,
            bytesPerRow: s * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw NSError(domain: "AppIconRenderer", code: 1)
        }
        ctx.interpolationQuality = .high
        let f = CGFloat(s)

        // Apple HIG 824/1024 squircle geometry with transparent outer padding
        let inset = f * (100.0 / 1024.0)
        let rect = CGRect(x: inset, y: inset, width: f - inset * 2, height: f - inset * 2)
        let radius = rect.width * 0.225
        let squircle = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -f * 0.018), blur: f * 0.028, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.48))
        ctx.addPath(squircle)
        ctx.setFillColor(CGColor(red: 0.14, green: 0.36, blue: 0.14, alpha: 1.0))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.clip()

        let colors = [
            CGColor(red: 0.36, green: 0.10, blue: 0.06, alpha: 1.0),
            CGColor(red: 0.16, green: 0.44, blue: 0.16, alpha: 1.0)
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
        }
        if let bg = MediaAtlas.shared.sceneBackground(.day) {
            ctx.saveGState()
            ctx.setAlpha(0.45)
            ctx.draw(bg, in: rect)
            ctx.restoreGState()
        }

        // Golden & Emerald Fusion Halo Rings
        ctx.setFillColor(CGColor(red: 0.20, green: 0.98, blue: 0.48, alpha: 0.32))
        ctx.fillEllipse(in: CGRect(x: f * 0.18, y: f * 0.15, width: f * 0.64, height: f * 0.19))
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 0.95))
        ctx.setLineWidth(f * 0.012)
        ctx.strokeEllipse(in: CGRect(x: f * 0.20, y: f * 0.16, width: f * 0.60, height: f * 0.16))

        if let mainHero = MediaAtlas.shared.plantImage("ultimate_cherry_gatling") ?? MediaAtlas.shared.plantImage("cherry_shooter") {
            ctx.draw(mainHero, in: CGRect(x: f * 0.14, y: f * 0.19, width: f * 0.58, height: f * 0.58))
        }
        if let fireOrb = MediaAtlas.shared.uiImage("proj_cherry.png") ?? MediaAtlas.shared.uiImage("proj_firepea.png") {
            ctx.draw(fireOrb, in: CGRect(x: f * 0.60, y: f * 0.44, width: f * 0.22, height: f * 0.22))
        }
        ctx.restoreGState()

        ctx.addPath(squircle)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.88, blue: 0.42, alpha: 0.82))
        ctx.setLineWidth(f * 0.008)
        ctx.strokePath()

        guard let outImg = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
            throw NSError(domain: "AppIconRenderer", code: 2)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        CGImageDestinationAddImage(dest, outImg, nil)
        if !CGImageDestinationFinalize(dest) {
            throw NSError(domain: "AppIconRenderer", code: 3)
        }
    }
}
