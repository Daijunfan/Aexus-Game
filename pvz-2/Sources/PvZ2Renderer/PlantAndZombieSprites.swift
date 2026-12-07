import AppKit
import CoreGraphics
import Foundation
import PvZ2Core

private struct PlantIconStampKey: Hashable {
    let kind: PlantID
    let tier: Int
}

public enum PlantAndZombieSprites {
    nonisolated(unsafe) private static var staticIconCache: [PlantIconStampKey: CGImage] = [:]

    public static func drawStaticPlantIcon(
        _ ctx: CGContext,
        kind: PlantID,
        center: CGPoint,
        scale: CGFloat,
        tier: Int
    ) {
        let key = PlantIconStampKey(kind: kind, tier: tier)
        let logicalBox: CGFloat = 128.0
        let img: CGImage?
        if let cached = staticIconCache[key] {
            img = cached
        } else {
            let px = 256
            let bmp = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
            if let sub = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: px * 4, space: ArtPalette.srgb, bitmapInfo: bmp) {
                sub.interpolationQuality = .high
                sub.setAllowsAntialiasing(true)
                sub.setShouldAntialias(true)
                sub.translateBy(x: 0, y: CGFloat(px))
                sub.scaleBy(x: 2.0, y: -2.0)
                drawPlant(sub, kind: kind, center: CGPoint(x: logicalBox * 0.5, y: logicalBox * 0.5), scale: 1.0, tier: tier)
                let built = sub.makeImage()
                if let built, staticIconCache.count < 256 {
                    staticIconCache[key] = built
                }
                img = built
            } else {
                img = nil
            }
        }
        guard let img else {
            drawPlant(ctx, kind: kind, center: center, scale: scale, tier: tier)
            return
        }
        let drawSize = logicalBox * scale
        let dst = CGRect(x: center.x - drawSize * 0.5, y: center.y - drawSize * 0.5, width: drawSize, height: drawSize)
        ctx.saveGState()
        ctx.translateBy(x: dst.minX, y: dst.minY + dst.height)
        ctx.scaleBy(x: 1.0, y: -1.0)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: dst.width, height: dst.height))
        ctx.restoreGState()
    }

    // MARK: - HD Vector Cartoon Plant Illustrator (All 42 PvZ 2 Plants)
    public static func drawPlant(
        _ ctx: CGContext,
        kind: PlantID,
        center: CGPoint,
        scale: CGFloat = 1.0,
        tier: Int = 1,
        isSheep: Bool = false,
        armorHP: Double = 0,
        plantFoodActive: Bool = false,
        isHologramDown: Bool = false,
        bluePlasmaTorch: Bool = false,
        isReadyManual: Bool = true,
        phase: Double = 0
    ) {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)

        // Ground shadow
        ctx.setFillColor(ArtPalette.color(0x000000, alpha: 0.24))
        ctx.fillEllipse(in: CGRect(x: -32, y: 24, width: 64, height: 18))

        if plantFoodActive {
            ctx.setFillColor(ArtPalette.color(0x39FF14, alpha: 0.34))
            ctx.fillEllipse(in: CGRect(x: -46, y: -46, width: 92, height: 92))
        }
        if tier >= 5 {
            ctx.setStrokeColor(ArtPalette.color(0x00F5D4, alpha: 0.65))
            ctx.setLineWidth(2.4)
            ctx.strokeEllipse(in: CGRect(x: -34, y: 22, width: 68, height: 20))
        }

        // Wizard Sheep Curse Override!
        if isSheep {
            for dx in [-14, 0, 14] {
                for dy in [-10, 4] {
                    ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: dx, y: dy), radius: 14, lightHex: 0xFFFFFF, darkHex: 0xDCE2EE, lineWidth: 1.8)
                }
            }
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 16, y: -4), radius: 11, lightHex: 0x4A4E69, darkHex: 0x22223B, lineWidth: 1.8)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 18, y: -6), spacing: 7, radius: 3.4)
            ctx.restoreGState()
            return
        }

        if isHologramDown {
            // Infi-nut base projector rebuilding hologram
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -24, y: 18, width: 48, height: 14), radius: 6, fillHex: 0x2B3A55, strokeHex: 0x00F5FF, lineWidth: 2)
            ctx.setFillColor(ArtPalette.color(0x00F5FF, alpha: 0.28))
            ctx.fillEllipse(in: CGRect(x: -18, y: -12, width: 36, height: 34))
            ctx.restoreGState()
            return
        }

        let sway = CGFloat(sin(phase * 3.2)) * 2.2

        switch kind {
        case .sunflower:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ctx.setStrokeColor(ArtPalette.color(0x2D6A4F))
            ctx.setLineWidth(6)
            ctx.move(to: CGPoint(x: 0, y: 26))
            ctx.addLine(to: CGPoint(x: sway, y: -4))
            ctx.strokePath()
            drawFlowerPetals(ctx, center: CGPoint(x: sway, y: -6), count: 14, outerR: 31, innerR: 19, hex: tier >= 5 ? 0xFFE600 : 0xFFB703)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: sway, y: -6), radius: 19, lightHex: 0x8D5524, darkHex: 0x4E2A0E)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: sway, y: -9), spacing: 11, radius: 4.8)
            drawSmile(ctx, center: CGPoint(x: sway, y: -1))

        case .twinSunflower:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26), width: 38)
            for (dx, dy) in [(-15.0, -8.0), (15.0, -4.0)] {
                let hc = CGPoint(x: CGFloat(dx) + sway, y: CGFloat(dy))
                ctx.setStrokeColor(ArtPalette.color(0x2D6A4F))
                ctx.setLineWidth(5)
                ctx.move(to: CGPoint(x: 0, y: 26))
                ctx.addLine(to: hc)
                ctx.strokePath()
                drawFlowerPetals(ctx, center: hc, count: 12, outerR: 23, innerR: 14, hex: 0xFFC300)
                ArtPalette.fillGlossyCircle(ctx, center: hc, radius: 14, lightHex: 0x8D5524, darkHex: 0x4E2A0E)
                ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: hc.x, y: hc.y - 2), spacing: 8, radius: 3.6)
            }

        case .peashooter, .repeater, .snowPea, .splitPea, .threepeater:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            let lightHex: UInt32
            let darkHex: UInt32
            switch kind {
            case .snowPea: lightHex = 0x80FFDB; darkHex = 0x0096C7
            case .repeater: lightHex = 0x80ED99; darkHex = 0x228B22
            default: lightHex = 0x9EF01A; darkHex = 0x38B000
            }
            if kind == .threepeater {
                for (dx, dy) in [(-14.0, -14.0), (14.0, -12.0), (0.0, 2.0)] {
                    drawPeaHead(ctx, center: CGPoint(x: CGFloat(dx) + sway, y: CGFloat(dy)), radius: 15, lightHex: lightHex, darkHex: darkHex, angry: false, backHead: false)
                }
            } else {
                ctx.setStrokeColor(ArtPalette.color(darkHex))
                ctx.setLineWidth(7)
                ctx.move(to: CGPoint(x: 0, y: 26))
                ctx.addLine(to: CGPoint(x: sway, y: -4))
                ctx.strokePath()
                drawPeaHead(
                    ctx,
                    center: CGPoint(x: sway - 2, y: -8),
                    radius: 21,
                    lightHex: lightHex,
                    darkHex: darkHex,
                    angry: kind == .repeater,
                    backHead: kind == .splitPea
                )
                if kind == .snowPea {
                    // Ice crystals on back of head
                    ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: sway - 30, y: -18, width: 12, height: 8), radius: 3, fillHex: 0xCAF0F8, strokeHex: 0x0077B6, lineWidth: 1.5)
                }
            }

        case .wallNut, .tallNut, .infiNut:
            let h: CGFloat = kind == .tallNut ? 76 : 56
            let yTop: CGFloat = kind == .tallNut ? -44 : -26
            let topHex: UInt32 = kind == .infiNut ? 0x72EFDD : 0xD4A373
            let botHex: UInt32 = kind == .infiNut ? 0x0096C7 : 0x8B5A2B
            ArtPalette.fillVerticalGradientRect(
                ctx, rect: CGRect(x: -24, y: yTop, width: 48, height: h), radius: 22,
                topHex: topHex, bottomHex: botHex, strokeHex: kind == .infiNut ? 0x00F5FF : 0x3D2314, lineWidth: 2.6
            )
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 4, y: yTop + h * 0.36), spacing: 13, radius: 5.8)
            drawSmile(ctx, center: CGPoint(x: 4, y: yTop + h * 0.58))
            if armorHP > 0 {
                // Plant Food Iron / Titanium Helmet!
                ArtPalette.fillVerticalGradientRect(
                    ctx, rect: CGRect(x: -27, y: yTop - 6, width: 54, height: h * 0.52), radius: 16,
                    topHex: 0xE5E9F0, bottomHex: 0x6C757D, strokeHex: 0x212529, lineWidth: 2.5
                )
            }

        case .potatoMine:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 12), radius: 22, lightHex: 0xE6B88A, darkHex: 0x9C6644)
            ctx.setStrokeColor(ArtPalette.inkOutline)
            ctx.setLineWidth(3)
            ctx.move(to: CGPoint(x: 0, y: -10))
            ctx.addLine(to: CGPoint(x: 0, y: -26))
            ctx.strokePath()
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: -28), radius: 7, lightHex: 0xFF4D6D, darkHex: 0xC9184A)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 3, y: 10), spacing: 11, radius: 4.8)

        case .cabbagePult, .kernelPult, .melonPult, .winterMelon:
            let (lHex, dHex, ammoHex): (UInt32, UInt32, UInt32) = {
                switch kind {
                case .cabbagePult: return (0x95D5B2, 0x40916C, 0x74C69D)
                case .kernelPult: return (0xFFE169, 0xDDA15E, 0xFFD60A)
                case .melonPult: return (0x52B788, 0x1B4332, 0x40916C)
                default: return (0x48CAE4, 0x023E8A, 0x90E0EF)
                }
            }()
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -2, y: 6), radius: 22, lightHex: lHex, darkHex: dHex)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 4, y: 3), spacing: 11, radius: 5.0, angry: kind == .winterMelon)
            // Catapult arm + basket
            ctx.setStrokeColor(ArtPalette.color(0x5C3A21))
            ctx.setLineWidth(4.5)
            ctx.move(to: CGPoint(x: -6, y: -10))
            ctx.addQuadCurve(to: CGPoint(x: -18, y: -32), control: CGPoint(x: -22, y: -16))
            ctx.strokePath()
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -18, y: -34), radius: 10, lightHex: ammoHex, darkHex: dHex)

        case .bloomerang:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            // Boomerang petal crown
            for a in stride(from: 0.0, to: Double.pi * 2, by: Double.pi / 3) {
                ctx.saveGState()
                ctx.translateBy(x: sway, y: -6)
                ctx.rotate(by: CGFloat(a))
                ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 8, y: -5, width: 22, height: 10), radius: 4, fillHex: tier >= 5 ? 0x00F5FF : 0xFFD166, strokeHex: 0x1E140C, lineWidth: 1.6)
                ctx.restoreGState()
            }
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: sway, y: -6), radius: 18, lightHex: 0x70E000, darkHex: 0x2B9348)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: sway + 3, y: -7), spacing: 10, radius: 4.8)

        case .icebergLettuce:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 8), radius: 21, lightHex: 0xCAF0F8, darkHex: 0x48CAE4, strokeHex: 0x03045E)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 7), spacing: 12, radius: 6.2)

        case .graveBuster:
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -24, y: -28, width: 48, height: 58), radius: 18, topHex: 0x6A994E, bottomHex: 0x283618, strokeHex: 0x1B2610, lineWidth: 2.5)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 0, y: -8), spacing: 14, radius: 5.2, angry: true)

        case .bonkChoy:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 2), radius: 22, lightHex: 0xB5E48C, darkHex: 0x52B788)
            // Muscular leaf fists!
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 25 + sway, y: 4), radius: 12, lightHex: 0x52B788, darkHex: 0x1B4332)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -22, y: 8), radius: 11, lightHex: 0x52B788, darkHex: 0x1B4332)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 4, y: -3), spacing: 11, radius: 5.0, angry: true)

        case .snapdragon:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            // Dragon wings & horns
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -28, y: -22, width: 18, height: 24), radius: 6, fillHex: 0xFB8500, strokeHex: 0x1E140C, lineWidth: 1.8)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 4, y: -4), radius: 22, lightHex: tier >= 5 ? 0x9D4EDD : 0x70E000, darkHex: tier >= 5 ? 0x3C096C : 0x2B9348)
            // Dragon snout & horns
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -10, y: -32, width: 8, height: 14), radius: 3, fillHex: 0xFFB703, strokeHex: 0x1E140C, lineWidth: 1.6)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 2, y: -32, width: 8, height: 14), radius: 3, fillHex: 0xFFB703, strokeHex: 0x1E140C, lineWidth: 1.6)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 8, y: -8), spacing: 10, radius: 4.8, angry: true)

        case .spikeweed, .spikerock:
            let spikeHex: UInt32 = kind == .spikerock ? 0xADB5BD : 0x8AC926
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -36, y: 16, width: 72, height: 16), radius: 6, fillHex: kind == .spikerock ? 0x495057 : 0x4A5729, strokeHex: 0x1E140C, lineWidth: 2)
            for sx in stride(from: -26.0, through: 26.0, by: 13.0) {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: sx - 6, y: 20))
                ctx.addLine(to: CGPoint(x: sx, y: 2))
                ctx.addLine(to: CGPoint(x: sx + 6, y: 20))
                ctx.closePath()
                ctx.setFillColor(ArtPalette.color(spikeHex))
                ctx.fillPath()
                ctx.setStrokeColor(ArtPalette.inkOutline)
                ctx.setLineWidth(1.5)
                ctx.strokePath()
            }

        case .springBean:
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -16, y: -18, width: 32, height: 46), radius: 15, topHex: 0x9EF01A, bottomHex: 0x2B9348, strokeHex: 0x1E140C)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 3, y: -4), spacing: 9, radius: 4.5)

        case .coconutCannon:
            // Wooden carriage wheels + hairy coconut barrel
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -16, y: 22), radius: 11, lightHex: 0xBC6C25, darkHex: 0x603808)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 16, y: 22), radius: 11, lightHex: 0xBC6C25, darkHex: 0x603808)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -30, y: -18, width: 64, height: 38), radius: 18, fillHex: isReadyManual ? 0x7F4F24 : 0x4A3525, strokeHex: isReadyManual ? 0xFFD60A : 0x1E140C, lineWidth: 2.6)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 30, y: 1), radius: 12, lightHex: 0x2B2D42, darkHex: 0x0B090A)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: -4, y: -4), spacing: 10, radius: 4.8, angry: true)

        case .cherryBomb:
            for (dx, dy) in [(-15.0, 6.0), (15.0, 8.0)] {
                ctx.setStrokeColor(ArtPalette.color(0x38B000))
                ctx.setLineWidth(4)
                ctx.move(to: CGPoint(x: 0, y: -24))
                ctx.addLine(to: CGPoint(x: dx, y: dy - 14))
                ctx.strokePath()
                ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: dx, y: dy), radius: 17, lightHex: 0xFF4D6D, darkHex: 0xA4133C)
                ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: dx + 2, y: dy), spacing: 8, radius: 3.8, angry: true)
            }

        case .chiliBean:
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -15, y: -14, width: 30, height: 42), radius: 14, topHex: 0xFF9F1C, bottomHex: 0xD62828, strokeHex: 0x1E140C)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 2), spacing: 9, radius: 4.4, angry: true)

        case .lightningReed:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            for dx in [-10.0, 0.0, 10.0] {
                ctx.setStrokeColor(ArtPalette.color(0x00B4D8))
                ctx.setLineWidth(4.5)
                ctx.move(to: CGPoint(x: dx * 0.4, y: 26))
                ctx.addLine(to: CGPoint(x: dx + Double(sway), y: -22))
                ctx.strokePath()
                ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: CGFloat(dx) + sway - 5, y: -32, width: 10, height: 18), radius: 5, topHex: 0xFFFFFF, bottomHex: 0x00F5FF, strokeHex: 0x03045E, lineWidth: 1.6)
            }
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: sway, y: 4), spacing: 9, radius: 4.2)

        case .jalapeno:
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -16, y: -26, width: 32, height: 56), radius: 15, topHex: 0xFF4D4D, bottomHex: 0x9E0000, strokeHex: 0x1E140C)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: -2), spacing: 10, radius: 5.0, angry: true)

        case .torchwood:
            // 3-tier Flame crown: 1=Orange (2x), 2=Plant Food Blue (3x), 3=Tier-5 Purple Plasma (3.5x)!
            let fLight: UInt32 = tier >= 5 ? 0xE0AAFF : (bluePlasmaTorch ? 0x90E0EF : 0xFFD60A)
            let fDark: UInt32 = tier >= 5 ? 0x7209B7 : (bluePlasmaTorch ? 0x0077B6 : 0xFF4500)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: -22), radius: 24, lightHex: fLight, darkHex: fDark, strokeHex: fDark, lineWidth: 1.5)
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -22, y: -8, width: 44, height: 38), radius: 10, topHex: 0x9C6644, bottomHex: 0x582F0E, strokeHex: 0x1E140C)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 6), spacing: 12, radius: 4.8, angry: true)

        case .resistantRadish:
            // White martial radish with red kung-fu headband!
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: -28), width: 28)
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -22, y: -24, width: 44, height: 54), radius: 20, topHex: 0xFFFFFF, bottomHex: 0xDDE5B6, strokeHex: 0x1E140C)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -23, y: -16, width: 46, height: 9), radius: 4, fillHex: 0xE63946, strokeHex: 0x1E140C, lineWidth: 1.6)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 3, y: -2), spacing: 11, radius: 4.8, angry: true)

        case .fireGourd:
            // Two-bulb crimson-gold Chinese Fire Gourd!
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 12), radius: 21, lightHex: isReadyManual ? 0xFF9F1C : 0xBC6C25, darkHex: 0xAE2012)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 2, y: -14), radius: 14, lightHex: 0xFFD166, darkHex: 0xCA6702)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 5, y: 8), spacing: 10, radius: 4.6, angry: true)

        case .heavenlyPeach:
            ctx.setFillColor(ArtPalette.color(0xFFD166, alpha: 0.25))
            ctx.fillEllipse(in: CGRect(x: -34, y: -34, width: 68, height: 68))
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 24))
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 0), radius: 22, lightHex: 0xFFCAD4, darkHex: 0xF72585)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 0), spacing: 10, radius: 4.8)
            drawSmile(ctx, center: CGPoint(x: 2, y: 9))

        case .bambooShoot:
            for dx in [-12.0, 2.0, 14.0] {
                ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: dx - 7, y: -8, width: 14, height: 34), radius: 6, topHex: 0xB5E48C, bottomHex: 0x386641, strokeHex: 0x1E140C, lineWidth: 1.8)
            }
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 6), spacing: 8, radius: 3.8, angry: true)

        case .laserBean:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -17, y: -32, width: 34, height: 60), radius: 16, topHex: 0x7400B8, bottomHex: 0x3A0CA3, strokeHex: 0x00F5FF, lineWidth: 2.4)
            // Sci-fi glowing cyan laser visor!
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -8, y: -16, width: 26, height: 11), radius: 5, fillHex: 0x00F5FF, strokeHex: 0xFFFFFF, lineWidth: 1.6)

        case .citron:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 2), radius: 24, lightHex: 0xFFB703, darkHex: 0xFB5607, strokeHex: 0x1E140C)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 16, y: 0), radius: 10, lightHex: 0x90E0EF, darkHex: 0x0077B6)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 0, y: -8), spacing: 10, radius: 4.4, angry: true)

        case .emPeach:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 4), radius: 20, lightHex: 0xFFD166, darkHex: 0xF77F00, strokeHex: 0x00F5FF, lineWidth: 2.4)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 4), spacing: 9, radius: 4.2)

        case .powerLily:
            drawFlowerPetals(ctx, center: CGPoint(x: 0, y: 0), count: 8, outerR: 28, innerR: 12, hex: 0xFF70A6)
            ArtPalette.drawGlowingPlantFoodLeaf(ctx, center: CGPoint(x: 0, y: 0), radius: 12)

        case .tileTurnip:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 6), radius: 19, lightHex: 0xE0AAFF, darkHex: 0x7B2CBF, strokeHex: 0x39FF14, lineWidth: 2.2)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 5), spacing: 9, radius: 4.2)

        case .magnifyingGrass:
            ArtPalette.drawLeafBase(ctx, center: CGPoint(x: 0, y: 26))
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: -4), radius: 23, lightHex: 0xFFFFFF, darkHex: 0x90E0EF, strokeHex: 0x38B000, lineWidth: 4.5)
            // Rainbow prism core
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 2, y: -4), radius: 11, lightHex: 0xFF70A6, darkHex: 0x7209B7, lineWidth: 0)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: -4), spacing: 9, radius: 4.0)

        case .sunBean:
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -15, y: -14, width: 30, height: 42), radius: 14, topHex: 0xFFF3B0, bottomHex: 0xF48C06, strokeHex: 0x8C4A00)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 2), spacing: 9, radius: 4.4)

        case .puffShroom:
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -11, y: 6, width: 22, height: 22), radius: 8, fillHex: 0xFFF1E6, strokeHex: 0x1E140C, lineWidth: 1.8)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 0), radius: 18, lightHex: 0xC77DFF, darkHex: 0x5A189A)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 3, y: 14), spacing: 8, radius: 3.6)

        case .lavaGuava:
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 4), radius: 22, lightHex: 0x52B788, darkHex: 0x1B4332, strokeHex: 0xFF4500, lineWidth: 2.6)
            // Glowing magma fissures on crown
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: -14), radius: 10, lightHex: 0xFFD60A, darkHex: 0xFF2A00, lineWidth: 1.2)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 2, y: 6), spacing: 10, radius: 4.8, angry: true)
        }

        ctx.restoreGState()
    }

    private static func drawPeaHead(
        _ ctx: CGContext,
        center: CGPoint,
        radius: CGFloat,
        lightHex: UInt32,
        darkHex: UInt32,
        angry: Bool,
        backHead: Bool
    ) {
        // Snout right
        ArtPalette.fillRoundedRect(
            ctx,
            rect: CGRect(x: center.x + radius * 0.45, y: center.y - radius * 0.45, width: radius * 0.95, height: radius * 0.9),
            radius: radius * 0.35,
            fillHex: darkHex,
            strokeHex: 0x1E140C,
            lineWidth: 2.0
        )
        ctx.setFillColor(ArtPalette.color(0x0F1F0A))
        ctx.fillEllipse(in: CGRect(x: center.x + radius * 1.15, y: center.y - radius * 0.32, width: radius * 0.25, height: radius * 0.64))

        if backHead {
            ArtPalette.fillRoundedRect(
                ctx,
                rect: CGRect(x: center.x - radius * 1.4, y: center.y - radius * 0.4, width: radius * 0.9, height: radius * 0.8),
                radius: radius * 0.32,
                fillHex: darkHex,
                strokeHex: 0x1E140C,
                lineWidth: 2.0
            )
        }

        ArtPalette.fillGlossyCircle(ctx, center: center, radius: radius, lightHex: lightHex, darkHex: darkHex)
        ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: center.x + 3, y: center.y - 3), spacing: radius * 0.48, radius: radius * 0.24, angry: angry)
    }

    private static func drawFlowerPetals(_ ctx: CGContext, center: CGPoint, count: Int, outerR: CGFloat, innerR: CGFloat, hex: UInt32) {
        ctx.saveGState()
        for i in 0..<count {
            let a = Double(i) * 2.0 * .pi / Double(count)
            ctx.saveGState()
            ctx.translateBy(x: center.x + CGFloat(cos(a)) * (innerR + 4), y: center.y + CGFloat(sin(a)) * (innerR + 4))
            ctx.rotate(by: CGFloat(a))
            let rect = CGRect(x: -4, y: -6.5, width: outerR - innerR + 6, height: 13)
            ctx.setFillColor(ArtPalette.color(hex))
            ctx.fillEllipse(in: rect)
            ctx.setStrokeColor(ArtPalette.color(0x7F4F24))
            ctx.setLineWidth(1.4)
            ctx.strokeEllipse(in: rect)
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func drawSmile(_ ctx: CGContext, center: CGPoint) {
        ctx.saveGState()
        ctx.setStrokeColor(ArtPalette.inkOutline)
        ctx.setLineWidth(2.0)
        ctx.beginPath()
        ctx.addArc(center: center, radius: 7, startAngle: 0.2, endAngle: .pi - 0.2, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - HD Vector Cartoon Zombie & Giant Zombot Boss Illustrator
    public static func drawZombie(_ ctx: CGContext, zombie z: ZombieInstance, phase: Double) {
        if z.kind.isBoss {
            drawBoss(ctx, boss: z, phase: phase)
            return
        }

        ctx.saveGState()
        ctx.translateBy(x: z.pos.x, y: z.pos.y)
        if z.walkingRightward {
            ctx.scaleBy(x: -1, y: 1)
        }

        // Plant Food Neon Green Aura!
        if z.carriesPlantFood {
            ctx.setFillColor(ArtPalette.color(0x39FF14, alpha: 0.34))
            ctx.fillEllipse(in: CGRect(x: -42, y: -56, width: 84, height: 102))
            ctx.setStrokeColor(ArtPalette.color(0x9EFF5A, alpha: 0.85))
            ctx.setLineWidth(2.4)
            ctx.strokeEllipse(in: CGRect(x: -40, y: -54, width: 80, height: 98))
        }

        // Ground shadow
        ctx.setFillColor(ArtPalette.color(0x000000, alpha: 0.28))
        ctx.fillEllipse(in: CGRect(x: -24, y: 34, width: 48, height: 14))

        // Pirate Swashbuckler Rope!
        if z.isSwinging {
            ctx.setStrokeColor(ArtPalette.color(0xD4A373))
            ctx.setLineWidth(3.5)
            ctx.move(to: CGPoint(x: 0, y: -32))
            ctx.addLine(to: CGPoint(x: 30, y: -220))
            ctx.strokePath()
        }

        // Far Future 3-row Electromagnetic Shield Barrier!
        if z.kind == .shieldZombie && z.shieldFieldHP > 0 && z.stunTimer <= 0 {
            let shieldH = CGFloat(PvZ2Constants.cellHeight * 2.85)
            ArtPalette.fillVerticalGradientRect(
                ctx,
                rect: CGRect(x: -44, y: -shieldH * 0.5, width: 16, height: shieldH),
                radius: 8,
                topHex: 0x00F5FF,
                bottomHex: 0x0077B6,
                strokeHex: 0xFFFFFF,
                lineWidth: 2.0
            )
        }

        if z.kind == .zombieChicken {
            // Fast sprinting Zombie Chicken!
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 14), radius: 14, lightHex: 0xE9ECEF, darkHex: 0xADB5BD)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -6, y: -6, width: 10, height: 8), radius: 3, fillHex: 0xE63946, strokeHex: 0x1E140C, lineWidth: 1.2)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: -6, y: 10), spacing: 5, radius: 3.0)
            ctx.restoreGState()
            return
        }

        let isGarg = z.kind == .mummyGargantuar || z.kind == .bronzeGargantuar || z.kind == .gargantuarPrime || z.kind == .darkGargantuar
        let bodyScale: CGFloat = isGarg ? 1.42 : (z.kind == .pirateImp || z.kind == .darkImp ? 0.72 : 1.0)
        ctx.scaleBy(x: bodyScale, y: bodyScale)

        let bob = z.freezeTimer > 0 ? 0 : CGFloat(sin(phase * 6.0 + Double(z.id))) * 2.5
        let skinLight: UInt32 = z.chillTimer > 0 ? 0x90E0EF : (z.kind == .bronzeGargantuar ? 0xDDA15E : 0xA3B18A)
        let skinDark: UInt32 = z.chillTimer > 0 ? 0x0077B6 : (z.kind == .bronzeGargantuar ? 0x8C5300 : 0x588157)

        let coatHex: UInt32 = {
            switch ZombieCatalog.spec(for: z.kind).era {
            case .ancientEgypt: return 0xE6CCB2
            case .pirateSeas: return 0x9B2226
            case .wildWest: return 0x7F5539
            case .kongfuWorld: return 0x3A5A40
            case .farFuture: return 0x3F37C9
            case .darkAges: return 0x4A4E69
            }
        }()

        // Special vehicle / prop bodies (Pharaoh Sarcophagus, Imp Cannon, Pianist Piano, Disco-tron, Robo-Cone)
        if z.kind == .impCannon {
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -34, y: -12, width: 68, height: 42), radius: 14, fillHex: 0x343A40, strokeHex: 0xFFD166, lineWidth: 2.5)
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: 30), radius: 12, lightHex: 0x9C6644, darkHex: 0x582F0E)
            ctx.restoreGState()
            return
        }

        if z.kind == .pharaohZombie && z.armorHP > 0 {
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -24, y: -44, width: 48, height: 82), radius: 16, topHex: 0xFFD60A, bottomHex: 0x1D3557, strokeHex: 0x1E140C, lineWidth: 2.6)
            ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: -4, y: -22), spacing: 10, radius: 4.5, pupilOffset: CGPoint(x: -1.5, y: 0), angry: true)
            ctx.restoreGState()
            return
        }

        // Torso & Legs
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -14, y: 12, width: 11, height: 24), radius: 4, fillHex: 0x2B2D42, strokeHex: 0x1E140C, lineWidth: 1.8)
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: 3, y: 12, width: 11, height: 24), radius: 4, fillHex: 0x2B2D42, strokeHex: 0x1E140C, lineWidth: 1.8)
        ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -18, y: -16 + bob, width: 36, height: 32), radius: 9, topHex: coatHex, bottomHex: 0x212529, strokeHex: 0x1E140C, lineWidth: 2.0)

        // Arms reaching forward
        ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -34, y: -10 + bob, width: 22, height: 9), radius: 4, fillHex: skinLight, strokeHex: 0x1E140C, lineWidth: 1.8)

        // Head
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -2, y: -28 + bob), radius: 18, lightHex: skinLight, darkHex: skinDark)
        ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: -7, y: -30 + bob), spacing: 9, radius: 4.4, pupilOffset: CGPoint(x: -1.5, y: 0))

        // Headgear / Armor / Signature Props
        if z.armorHP > 0 {
            let isCone = z.kind == .mummyCone || z.kind == .pirateCone || z.kind == .cowboyCone || z.kind == .monkCone || z.kind == .peasantCone || z.kind == .roboCone
            if isCone {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: -20, y: -40 + bob))
                ctx.addLine(to: CGPoint(x: -2, y: -70 + bob))
                ctx.addLine(to: CGPoint(x: 16, y: -40 + bob))
                ctx.closePath()
                ctx.setFillColor(ArtPalette.color(0xFB8500))
                ctx.fillPath()
                ctx.setStrokeColor(ArtPalette.inkOutline)
                ctx.setLineWidth(2.0)
                ctx.strokePath()
            } else {
                // Bucket / Knight Helm / Iron Armor
                let helmHex: UInt32 = z.kind == .knightZombie ? 0x6C757D : 0xADB5BD
                ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -20, y: -62 + bob, width: 38, height: 26), radius: 6, topHex: 0xE9ECEF, bottomHex: helmHex, strokeHex: 0x1E140C, lineWidth: 2.0)
            }
        } else if z.kind == .jesterZombie {
            // Colorful spinning Jester hat!
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -22, y: -56 + bob, width: 20, height: 14), radius: 6, fillHex: 0xFF006E, strokeHex: 0x1E140C, lineWidth: 1.8)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -2, y: -56 + bob, width: 20, height: 14), radius: 6, fillHex: 0xFFBE0B, strokeHex: 0x1E140C, lineWidth: 1.8)
        } else if z.kind == .wizardZombie {
            // Purple Wizard hat + glowing Sheep Staff!
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -22, y: -42 + bob))
            ctx.addLine(to: CGPoint(x: -2, y: -76 + bob))
            ctx.addLine(to: CGPoint(x: 18, y: -42 + bob))
            ctx.closePath()
            ctx.setFillColor(ArtPalette.color(0x7209B7))
            ctx.fillPath()
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -36, y: -22 + bob), radius: 8, lightHex: 0xE0AAFF, darkHex: 0x9D4EDD)
        } else if z.kind == .raZombie {
            // Golden Sun Staff!
            ArtPalette.drawSunIcon(ctx, center: CGPoint(x: -36, y: -26 + bob), radius: 10, isGold: true)
        }

        // Lit Fire Torch / Dynamite / Rolling Barrel / Saloon Piano!
        if z.hasTorchLit || z.hasDynamiteLit {
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: -38, y: -20 + bob), radius: 11, lightHex: 0xFFF3B0, darkHex: 0xFF2A00, strokeHex: 0xFF6B00, lineWidth: 1.5)
        }
        if z.kind == .barrelRoller {
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -54, y: -12, width: 34, height: 46), radius: 12, topHex: 0xBC6C25, bottomHex: 0x582F0E, strokeHex: 0x1E140C, lineWidth: 2.2)
        } else if z.kind == .pianistZombie {
            ArtPalette.fillVerticalGradientRect(ctx, rect: CGRect(x: -60, y: -26, width: 42, height: 58), radius: 8, topHex: 0x7F4F24, bottomHex: 0x3D2314, strokeHex: 0xFFD166, lineWidth: 2.2)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -62, y: -2, width: 12, height: 24), radius: 2, fillHex: 0xFFFFFF, strokeHex: 0x1E140C, lineWidth: 1.2)
        } else if z.kind == .seagullZombie {
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 0, y: -56 + bob), radius: 14, lightHex: 0xFFFFFF, darkHex: 0xCED4DA)
        } else if z.kind == .jetpackZombie {
            ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 18, y: 8 + bob), radius: 10, lightHex: 0x00F5FF, darkHex: 0x0077B6)
        }

        // Frozen Ice Block Overlay
        if z.freezeTimer > 0 {
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -28, y: -48, width: 56, height: 84), radius: 10, fillHex: 0x90E0EF, fillAlpha: 0.52, strokeHex: 0xFFFFFF, lineWidth: 2.0)
        } else if z.stunTimer > 0 {
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -16, y: -56, width: 32, height: 14), radius: 5, fillHex: 0xFFD60A, strokeHex: 0x9E5800, lineWidth: 1.6)
        }

        // Compact HP Bar when damaged
        let totalHP = z.hp + z.armorHP
        let totalMax = z.maxHP + z.maxArmorHP
        if totalHP < totalMax * 0.99 {
            let ratio = max(0, min(1, totalHP / max(1, totalMax)))
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -22, y: -68, width: 44, height: 6), radius: 3, fillHex: 0x1B1B1E, fillAlpha: 0.8)
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -21, y: -67, width: CGFloat(42.0 * ratio), height: 4), radius: 2, fillHex: z.armorHP > 0 ? 0xFFA200 : 0x39FF14)
        }

        ctx.restoreGState()
    }

    // MARK: - 6 Giant Era Zombot Bosses
    private static func drawBoss(_ ctx: CGContext, boss z: ZombieInstance, phase: Double) {
        ctx.saveGState()
        ctx.translateBy(x: z.pos.x, y: z.pos.y)

        let hover = CGFloat(sin(phase * 3.0)) * 5.0
        let (hullTop, hullBot, trimHex): (UInt32, UInt32, UInt32) = {
            switch z.kind {
            case .bossSphinxinator: return (0xFFD166, 0xB07D2B, 0x0077B6)
            case .bossPlankWalker: return (0x9C6644, 0x4A2C11, 0xE63946)
            case .bossWarWagon: return (0x6C757D, 0x2B2D42, 0xFF9F1C)
            case .bossGrandmasterMech: return (0xE63946, 0x6A040F, 0xFFD60A)
            case .bossTomorrowTron: return (0xADB5BD, 0x3A0CA3, 0x00F5FF)
            default: return (0x3C096C, 0x10002B, 0xFF4D00)
            }
        }()

        // Telegraph Danger Lane Glow!
        if z.bossTelegraphTimer > 0 {
            ctx.setFillColor(ArtPalette.color(0xFF2A55, alpha: 0.25))
            ctx.fill(CGRect(x: -980, y: -115, width: 1020, height: 230))
        }

        // Mech Legs
        for dy in [-68.0, 48.0] {
            ArtPalette.fillRoundedRect(ctx, rect: CGRect(x: -56, y: CGFloat(dy) + hover, width: 112, height: 26), radius: 10, fillHex: hullBot, strokeHex: trimHex, lineWidth: 3)
        }

        // Main Colossal Chassis
        let chassisRect = CGRect(x: -82, y: -96 + hover, width: 158, height: 186)
        ArtPalette.fillVerticalGradientRect(ctx, rect: chassisRect, radius: 34, topHex: hullTop, bottomHex: hullBot, strokeHex: trimHex, lineWidth: 4.0)

        // Glowing Red/Cyan Zombot Eyes
        for ey in [-38.0, 22.0] {
            ArtPalette.fillGlossyCircle(
                ctx,
                center: CGPoint(x: -54, y: CGFloat(ey) + hover),
                radius: 18,
                lightHex: z.bossTelegraphTimer > 0 ? 0xFFFFFF : 0xFF4D6D,
                darkHex: z.kind == .bossTomorrowTron ? 0x00B4D8 : 0xD90429,
                strokeHex: 0x1E140C,
                lineWidth: 2.5
            )
        }

        // Dr. Zomboss cerebral dome cockpit!
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 18, y: -42 + hover), radius: 34, lightHex: 0xCAF0F8, darkHex: 0x0077B6, strokeHex: trimHex, lineWidth: 2.5)
        ArtPalette.fillGlossyCircle(ctx, center: CGPoint(x: 18, y: -40 + hover), radius: 22, lightHex: 0xB7E4C7, darkHex: 0x52B788)
        ArtPalette.drawCartoonEyes(ctx, center: CGPoint(x: 10, y: -42 + hover), spacing: 10, radius: 4.5, pupilOffset: CGPoint(x: -2, y: 0), angry: true)

        if z.stunTimer > 0 {
            ArtPalette.drawText("⚡ 眩晕瘫痪!", in: CGRect(x: -80, y: -126, width: 160, height: 26), size: 16, weight: .heavy, hex: 0xFFD60A, align: .center)
        }

        ctx.restoreGState()
    }
}
