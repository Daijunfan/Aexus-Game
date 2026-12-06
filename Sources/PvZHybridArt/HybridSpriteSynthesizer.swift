import Foundation
import CoreGraphics
import AppKit
import PvZHybridCore

public final class HybridSpriteSynthesizer: @unchecked Sendable {
    public static let shared = HybridSpriteSynthesizer()

    private let pak = PopCapPakLoader.shared
    private let lock = NSLock()
    private var plantFramesCache: [HybridPlantID: [CGImage]] = [:]
    private var zombieFramesCache: [String: [CGImage]] = [:]
    private var seedCardCache: [HybridPlantID: CGImage] = [:]
    private var textSpriteCache: [String: CGImage] = [:]

    public static let frameCount = 6

    private init() {}

    private static func makeTopDownContext(width: Int, height: Int) -> CGContext? {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        // Flip to top-down coordinates: (0,0) at top-left, +Y down
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        return ctx
    }

    public static func drawPartUpright(
        _ ctx: CGContext,
        _ img: CGImage?,
        in rect: CGRect,
        alpha: CGFloat = 1.0,
        rotationDeg: CGFloat = 0,
        tint: CGColor? = nil,
        tintStrength: CGFloat = 0
    ) {
        guard let img else { return }
        ctx.saveGState()
        ctx.setAlpha(alpha)
        let cx = rect.midX
        let cy = rect.midY
        ctx.translateBy(x: cx, y: cy)
        if rotationDeg != 0 {
            ctx.rotate(by: rotationDeg * .pi / 180.0)
        }
        ctx.scaleBy(x: 1, y: -1)
        let localRect = CGRect(x: -rect.width * 0.5, y: -rect.height * 0.5, width: rect.width, height: rect.height)
        ctx.draw(img, in: localRect)
        if let tint, tintStrength > 0.01 {
            ctx.clip(to: localRect, mask: img)
            ctx.setBlendMode(.sourceAtop)
            ctx.setFillColor(tint.copy(alpha: tintStrength) ?? tint)
            ctx.fill(localRect)
        }
        ctx.restoreGState()
    }

    // MARK: - 40 Hybrid Plants Multi-Frame PopCap Skeletal Synthesis

    public func plantAnimationFrames(for plantID: HybridPlantID) -> [CGImage] {
        lock.lock()
        if let cached = plantFramesCache[plantID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        var frames: [CGImage] = []
        frames.reserveCapacity(Self.frameCount)
        for i in 0..<Self.frameCount {
            let t = Double(i) / Double(Self.frameCount)
            if let cg = renderPlantFrame(plantID, animT: t) {
                frames.append(cg)
            }
        }

        lock.lock()
        plantFramesCache[plantID] = frames
        lock.unlock()
        return frames
    }

    public func plantFrame(for plantID: HybridPlantID, phase: Double) -> CGImage? {
        let frames = plantAnimationFrames(for: plantID)
        guard !frames.isEmpty else { return nil }
        let idx = abs(Int(floor(phase * 2.2))) % frames.count
        return frames[idx]
    }

    private func renderPlantFrame(_ id: HybridPlantID, animT: Double) -> CGImage? {
        let w = 160
        let h = 160
        guard let ctx = Self.makeTopDownContext(width: w, height: h) else { return nil }

        let bob = CGFloat(sin(animT * .pi * 2.0)) * 2.5
        let cyanTint = CGColor(red: 0.25, green: 0.85, blue: 1.0, alpha: 1.0)
        let goldTint = CGColor(red: 1.0, green: 0.84, blue: 0.12, alpha: 1.0)
        let fireTint = CGColor(red: 1.0, green: 0.30, blue: 0.05, alpha: 1.0)
        let hypnoTint = CGColor(red: 0.92, green: 0.22, blue: 0.88, alpha: 1.0)
        let crimsonTint = CGColor(red: 0.88, green: 0.12, blue: 0.15, alpha: 1.0)

        let ox: CGFloat = 40
        let oy: CGFloat = 42 + bob * 0.4

        switch id {
        case .peaSunflower:
            // Sunflower stalk + golden petals cleanly framing crisp Peashooter head & snout!
            pak.drawReanim(in: ctx, reanimName: "SunFlower", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy, scaleX: 1.08, scaleY: 1.08, hiddenPrefixes: ["anim_waterline", "anim_blink", "idle_mouth"])
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Head.png"), in: CGRect(x: 56, y: 47 + bob, width: 46, height: 42))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Lips.png"), in: CGRect(x: 92, y: 54 + bob, width: 26, height: 24))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_eyebrow.png"), in: CGRect(x: 68, y: 51 + bob, width: 24, height: 11))

        case .sunBean:
            // Floating glowing golden CoffeeBean with solar halo!
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 46 + bob * 1.4), radius: 34, color: CGColor(red: 1.0, green: 0.88, blue: 0.2, alpha: 0.65))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Sun3.png"), in: CGRect(x: 52, y: 18 + bob * 1.4, width: 56, height: 56), alpha: 0.75, rotationDeg: CGFloat(animT * 60))
            pak.drawReanim(in: ctx, reanimName: "Coffeebean", layerName: "anim_idle", animProgress: animT, posX: 46, posY: 8 + bob * 1.4, scaleX: 0.92, scaleY: 0.92, tintColor: goldTint, tintStrength: 0.55)

        case .torchNut:
            // Wall-nut sturdy body + blazing Torchwood fire crown (clean single-pair PopCap eyes + fiery brow)!
            let fireImg = animT < 0.33 ? "reanim/Torchwood_fire1a.png" : (animT < 0.66 ? "reanim/Torchwood_fire1b.png" : "reanim/Torchwood_fire1c.png")
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 66), radius: 56, color: CGColor(red: 1.0, green: 0.45, blue: 0.05, alpha: 0.45))
            Self.drawPartUpright(ctx, pak.image(at: fireImg), in: CGRect(x: 40, y: 4 - abs(bob), width: 80, height: 70))
            pak.drawReanim(in: ctx, reanimName: "Wallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 6, scaleX: 1.05, scaleY: 1.02, hiddenPrefixes: ["anim_waterline", "Wallnut_blink", "Wallnut_twitch"], tintColor: fireTint, tintStrength: 0.22)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Squash_eyebrows.png"), in: CGRect(x: 56, y: 65 + bob * 0.4, width: 48, height: 18), tint: fireTint, tintStrength: 0.55)

        case .sunPotatoMine:
            // Golden Sun-infused Potato Mine with glowing sun-petal collar & yellow beacon!
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunFlower_bottompetals.png"), in: CGRect(x: 44, y: 88, width: 72, height: 34))
            pak.drawReanim(in: ctx, reanimName: "PotatoMine", layerName: "anim_armed", animProgress: animT, posX: ox + 4, posY: oy + 10, scaleX: 1.05, scaleY: 1.05, tintColor: goldTint, tintStrength: 0.42)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Sun1.png"), in: CGRect(x: 67, y: 42 + bob, width: 26, height: 26))

        case .iceCattail:
            // Glacial Ice Cattail on frost lilypad with SnowPea ice crystals!
            pak.drawReanim(in: ctx, reanimName: "Cattail", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.08, scaleY: 1.08, tintColor: cyanTint, tintStrength: 0.46)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SnowPea_crystals1.png"), in: CGRect(x: 46, y: 40 + bob, width: 32, height: 28))
            Self.drawPartUpright(ctx, pak.image(at: "images/ProjectileSnowPea.png"), in: CGRect(x: 106, y: 46 - bob, width: 24, height: 24))

        case .hypnoDoomShroom:
            // Doom-shroom menacing silhouette + Hypno-shroom psychedelic cap!
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 78), radius: 54, color: CGColor(red: 0.95, green: 0.2, blue: 0.9, alpha: 0.42))
            pak.drawReanim(in: ctx, reanimName: "DoomShroom", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 2, scaleX: 1.08, scaleY: 1.08, tintColor: hypnoTint, tintStrength: 0.48)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/HypnoShroom_head.png"), in: CGRect(x: 42, y: 34 + bob, width: 76, height: 52), alpha: 0.55)

        case .garlicChomper:
            // White Garlic bulb base + ferocious Chomper purple jaws!
            pak.drawReanim(in: ctx, reanimName: "Garlic", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 14, scaleX: 1.05, scaleY: 1.0)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Chomper_underjaw.png"), in: CGRect(x: 58, y: 54 + bob, width: 58, height: 38))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Chomper_topjaw.png"), in: CGRect(x: 54, y: 28 - bob * 0.8, width: 60, height: 42), rotationDeg: -8 + bob * 2)

        case .dualCactus:
            // Spiky Cactus + Repeater fierce brow & dual-barrel crown!
            pak.drawReanim(in: ctx, reanimName: "Cactus", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 2, scaleX: 1.06, scaleY: 1.06)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_eyebrow.png"), in: CGRect(x: 68, y: 52 + bob, width: 30, height: 14))
            Self.drawPartUpright(ctx, pak.image(at: "images/ProjectileCactus.png"), in: CGRect(x: 112, y: 58 + bob, width: 26, height: 14))
            Self.drawPartUpright(ctx, pak.image(at: "images/ProjectileCactus.png"), in: CGRect(x: 112, y: 74 + bob, width: 26, height: 14))

        case .winterMelonFume:
            // Frost-blue Fume-shroom + WinterMelon icy melon cap & nozzle!
            pak.drawReanim(in: ctx, reanimName: "FumeShroom", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.08, scaleY: 1.08, tintColor: cyanTint, tintStrength: 0.45)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/WinterMelon_melon.png"), in: CGRect(x: 42, y: 34 + bob, width: 64, height: 52), alpha: 0.88)

        case .burgerShooter:
            // Iconic Burger King Shooter: PopCap leaf base + bottom bun + patty + cheese + lettuce + tomato + sesame crown bun + Sunflower smile + green muzzle!
            Self.drawPartUpright(ctx, pak.image(at: "reanim/LilyPad_body.png"), in: CGRect(x: 30, y: 102, width: 100, height: 38))
            drawBurgerShooterBody(ctx, bob: bob)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunFlower_head.png"), in: CGRect(x: 54, y: 44 + bob, width: 46, height: 38), alpha: 0.85)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Lips.png"), in: CGRect(x: 104, y: 62 + bob, width: 30, height: 28))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/GoldMagnet_head1.png"), in: CGRect(x: 60, y: 16 + bob, width: 38, height: 26), tint: goldTint, tintStrength: 0.35)

        case .squashNut:
            // Wall-nut + Squash angry green upper ridges & glaring eyebrows!
            pak.drawReanim(in: ctx, reanimName: "Wallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 6, scaleX: 1.04, scaleY: 1.04)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Squash_body.png"), in: CGRect(x: 44, y: 28 + bob, width: 72, height: 76), alpha: 0.62)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Squash_eyebrows.png"), in: CGRect(x: 54, y: 54 + bob, width: 54, height: 22))

        case .frostTallNut:
            // Glacial Tall-Ice-nut: Towering cyan Tall-nut + Ice-shroom frost crown + SnowPea muzzle!
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 76), radius: 56, color: CGColor(red: 0.30, green: 0.82, blue: 1.0, alpha: 0.36))
            pak.drawReanim(in: ctx, reanimName: "Tallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy - 12, scaleX: 1.06, scaleY: 1.06, tintColor: cyanTint, tintStrength: 0.48)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SnowPea_crystals1.png"), in: CGRect(x: 46, y: 18 + bob, width: 42, height: 32))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SnowPea_mouth.png"), in: CGRect(x: 98, y: 68 + bob, width: 26, height: 24))

        case .goldMagnetNut:
            // Wall-nut + GoldMagnet gleaming horseshoe magnet crown!
            pak.drawReanim(in: ctx, reanimName: "Wallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 8, scaleX: 1.04, scaleY: 1.04)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/GoldMagnet_head1.png"), in: CGRect(x: 50, y: 16 + bob, width: 60, height: 48))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Magnetshroom_idle_electric1.png"), in: CGRect(x: 54, y: 8 - bob, width: 52, height: 28), alpha: 0.85)

        case .goldenMelonPult:
            // 24K Gold Melon-pult with sparkling golden melons!
            drawRadialGlow(ctx, center: CGPoint(x: 78, y: 82), radius: 52, color: CGColor(red: 1.0, green: 0.84, blue: 0.15, alpha: 0.38))
            pak.drawReanim(in: ctx, reanimName: "Melonpult", layerName: "anim_idle", animProgress: animT, posX: ox - 8, posY: oy + 4, scaleX: 1.02, scaleY: 1.02, tintColor: goldTint, tintStrength: 0.58)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CoinGlow.png"), in: CGRect(x: 42, y: 30 + bob, width: 44, height: 44), alpha: 0.65)

        case .hologramProjector:
            // Sci-fi Holo-Seed Projector: Metallic emitter base + cyan holographic cone + floating SeedPacket!
            drawHologramProjector(ctx, animT: animT, bob: bob)

        case .caishenMarigold:
            // Caishen God-of-Wealth Marigold: Crimson pot/robe + golden petals + Caishen winged official hat + Diamond jewel!
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 78), radius: 52, color: CGColor(red: 1.0, green: 0.80, blue: 0.15, alpha: 0.42))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Pot_top.png"), in: CGRect(x: 44, y: 98, width: 72, height: 38), tint: crimsonTint, tintStrength: 0.65)
            pak.drawReanim(in: ctx, reanimName: "Marigold", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy, scaleX: 1.08, scaleY: 1.08, tintColor: goldTint, tintStrength: 0.52)
            drawCaishenHat(ctx, centerX: 80, topY: 18 + bob)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: 68, y: 24 + bob, width: 24, height: 20))

        case .doomCobCannon:
            // Compact Heavy Doom Cob Cannon: Darkened CobCannon carriage + crimson-purple DoomShroom warhead + burning fuse!
            drawRadialGlow(ctx, center: CGPoint(x: 82, y: 80), radius: 58, color: CGColor(red: 0.85, green: 0.12, blue: 0.25, alpha: 0.36))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CobCannon_log.png"), in: CGRect(x: 18, y: 84, width: 118, height: 42), tint: crimsonTint, tintStrength: 0.35)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/DoomShroom_head1.png"), in: CGRect(x: 42, y: 34 + bob, width: 88, height: 64), rotationDeg: 18)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CobCannon_wheel.png"), in: CGRect(x: 34, y: 96, width: 42, height: 42), rotationDeg: CGFloat(animT * 60))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CobCannon_wheel.png"), in: CGRect(x: 82, y: 96, width: 42, height: 42), rotationDeg: CGFloat(animT * 60))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1a.png"), in: CGRect(x: 18, y: 46 - abs(bob), width: 34, height: 34))

        case .mysteryGiftBox:
            // Classic Red & Green PopCap Mystery Gift Box with bouncing "?" emblem!
            let sq = CGFloat(sin(animT * .pi * 2.0)) * 0.05
            Self.drawPartUpright(ctx, pak.image(at: "images/Present.png"), in: CGRect(x: 34 - sq * 40, y: 40 + sq * 36 + bob, width: 92 + sq * 80, height: 88 - sq * 72))
            drawBadgeLabel(ctx, text: "?", center: CGPoint(x: 80, y: 86 + bob), color: NSColor.systemYellow, size: 30)

        case .goldenMysteryBox:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 82), radius: 56, color: CGColor(red: 1.0, green: 0.85, blue: 0.15, alpha: 0.55))
            let sq = CGFloat(sin(animT * .pi * 2.0)) * 0.05
            Self.drawPartUpright(ctx, pak.image(at: "images/Present.png"), in: CGRect(x: 32 - sq * 40, y: 38 + sq * 36 + bob, width: 96 + sq * 80, height: 92 - sq * 72), tint: goldTint, tintStrength: 0.65)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: 66, y: 24 + bob, width: 28, height: 22))
            drawBadgeLabel(ctx, text: "★", center: CGPoint(x: 80, y: 86 + bob), color: NSColor.white, size: 28)

        case .sunScaredyShroom:
            pak.drawReanim(in: ctx, reanimName: "ScaredyShroom", layerName: "anim_idle", animProgress: animT, posX: ox + 2, posY: oy + 2, scaleX: 1.05, scaleY: 1.05, tintColor: goldTint, tintStrength: 0.45)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunShroom_head.png"), in: CGRect(x: 48, y: 24 + bob, width: 62, height: 44), alpha: 0.85)

        case .potPuffShroom:
            pak.drawReanim(in: ctx, reanimName: "Pot", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 14, scaleX: 1.05, scaleY: 1.05)
            pak.drawReanim(in: ctx, reanimName: "PuffShroom", layerName: "anim_idle", animProgress: animT, posX: ox + 6, posY: oy - 8, scaleX: 0.92, scaleY: 0.92)

        case .peaLilyPad:
            pak.drawReanim(in: ctx, reanimName: "LilyPad", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 18, scaleX: 1.12, scaleY: 1.12)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Head.png"), in: CGRect(x: 58, y: 66 + bob, width: 38, height: 34))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Lips.png"), in: CGRect(x: 88, y: 70 + bob, width: 24, height: 22))

        case .sunPumpkinCactus:
            pak.drawReanim(in: ctx, reanimName: "Pumpkin", layerName: "anim_idle", animProgress: animT, posX: ox - 2, posY: oy + 12, scaleX: 1.08, scaleY: 1.08, tintColor: goldTint, tintStrength: 0.25)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunFlower_head.png"), in: CGRect(x: 34, y: 68 + bob, width: 32, height: 28))
            Self.drawPartUpright(ctx, pak.image(at: "images/ProjectileCactus.png"), in: CGRect(x: 112, y: 84 + bob, width: 26, height: 14))

        case .solarTwinSunflower:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 68), radius: 48, color: CGColor(red: 1.0, green: 0.88, blue: 0.2, alpha: 0.42))
            pak.drawReanim(in: ctx, reanimName: "TwinSunflower", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy, scaleX: 1.06, scaleY: 1.06)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunShroom_head.png"), in: CGRect(x: 54, y: 18 + bob, width: 52, height: 36), alpha: 0.72)

        case .redEyeShroom:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 78), radius: 46, color: CGColor(red: 1.0, green: 0.1, blue: 0.15, alpha: 0.45))
            pak.drawReanim(in: ctx, reanimName: "HypnoShroom", layerName: "anim_idle", animProgress: animT, posX: ox + 2, posY: oy + 4, scaleX: 1.08, scaleY: 1.08, tintColor: crimsonTint, tintStrength: 0.58)
            drawGlowingEyes(ctx, left: CGPoint(x: 68, y: 76 + bob), right: CGPoint(x: 90, y: 76 + bob), color: CGColor(red: 1, green: 0.1, blue: 0.1, alpha: 1))

        case .butterGloomShroom:
            pak.drawReanim(in: ctx, reanimName: "GloomShroom", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: goldTint, tintStrength: 0.52)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Cornpult_butter.png"), in: CGRect(x: 58, y: 26 + bob, width: 44, height: 34))

        case .graveMineBuster:
            pak.drawReanim(in: ctx, reanimName: "Gravebuster", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy, scaleX: 1.02, scaleY: 1.02, tintColor: goldTint, tintStrength: 0.28)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PotatoMine_light2.png"), in: CGRect(x: 68, y: 18 + bob, width: 24, height: 24))

        case .frostBlover:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 72), radius: 50, color: CGColor(red: 0.3, green: 0.88, blue: 1.0, alpha: 0.45))
            pak.drawReanim(in: ctx, reanimName: "Blover", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy, scaleX: 1.08, scaleY: 1.08, tintColor: cyanTint, tintStrength: 0.52)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SnowPea_crystals2.png"), in: CGRect(x: 56, y: 22 + bob, width: 48, height: 32))

        case .solarPlantern:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 70), radius: 56, color: CGColor(red: 1.0, green: 0.9, blue: 0.25, alpha: 0.55))
            pak.drawReanim(in: ctx, reanimName: "Plantern", layerName: "anim_idle", animProgress: animT, posX: ox + 2, posY: oy + 2, scaleX: 1.06, scaleY: 1.06, tintColor: goldTint, tintStrength: 0.35)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SunFlower_toppetals.png"), in: CGRect(x: 48, y: 24 + bob, width: 64, height: 32))

        case .spikerockStarfruit:
            pak.drawReanim(in: ctx, reanimName: "SpikeRock", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 16, scaleX: 1.12, scaleY: 1.08)
            pak.drawReanim(in: ctx, reanimName: "Starfruit", layerName: "anim_idle", animProgress: animT, posX: ox + 4, posY: oy + 2, scaleX: 0.92, scaleY: 0.92)

        case .torchJalapenoBean:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 76), radius: 54, color: CGColor(red: 1.0, green: 0.32, blue: 0.05, alpha: 0.52))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1b.png"), in: CGRect(x: 42, y: 12 - abs(bob), width: 76, height: 68))
            pak.drawReanim(in: ctx, reanimName: "Jalapeno", layerName: "anim_idle", animProgress: animT, posX: ox + 4, posY: oy + 4, scaleX: 1.06, scaleY: 1.06)

        case .tacoPult:
            pak.drawReanim(in: ctx, reanimName: "Cornpult", layerName: "anim_idle", animProgress: animT, posX: ox - 2, posY: oy + 4, scaleX: 1.05, scaleY: 1.05)
            Self.drawPartUpright(ctx, pak.image(at: "images/Taco.png"), in: CGRect(x: 44, y: 22 + bob, width: 58, height: 42), rotationDeg: -12)

        case .gatlingTorchPea:
            drawRadialGlow(ctx, center: CGPoint(x: 84, y: 66), radius: 50, color: CGColor(red: 0.95, green: 0.22, blue: 0.55, alpha: 0.42))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1a.png"), in: CGRect(x: 48, y: 8 - abs(bob), width: 62, height: 52), tint: hypnoTint, tintStrength: 0.35)
            pak.drawReanim(in: ctx, reanimName: "GatlingPea", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06)
            pak.drawReanim(in: ctx, reanimName: "GatlingPea", layerName: "anim_head_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: fireTint, tintStrength: 0.28)

        case .seaNutTorpedo:
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Tanglekelp_body.png") ?? pak.image(at: "reanim/LilyPad_body.png"), in: CGRect(x: 34, y: 98, width: 92, height: 38))
            pak.drawReanim(in: ctx, reanimName: "Tallnut", layerName: "anim_idle", animProgress: animT, posX: ox + 2, posY: oy - 6, scaleX: 0.96, scaleY: 0.96, tintColor: CGColor(red: 0.12, green: 0.72, blue: 0.55, alpha: 1), tintStrength: 0.42)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/SeaShroom_spout.png") ?? pak.image(at: "reanim/PuffShroom_tip.png"), in: CGRect(x: 98, y: 78 + bob, width: 24, height: 20))

        case .cryoSpikerock:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 108), radius: 44, color: CGColor(red: 0.25, green: 0.85, blue: 1.0, alpha: 0.38))
            pak.drawReanim(in: ctx, reanimName: "SpikeRock", layerName: "anim_idle", animProgress: animT, posX: ox - 2, posY: oy + 14, scaleX: 1.15, scaleY: 1.15, tintColor: cyanTint, tintStrength: 0.55)

        case .cherryRepeater:
            pak.drawReanim(in: ctx, reanimName: "PeaShooter", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: crimsonTint, tintStrength: 0.45)
            pak.drawReanim(in: ctx, reanimName: "PeaShooter", layerName: "anim_head_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: crimsonTint, tintStrength: 0.52)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CherryBomb_left1.png"), in: CGRect(x: 38, y: 78 + bob, width: 36, height: 34))

        case .hypnoPeashooter:
            pak.drawReanim(in: ctx, reanimName: "PeaShooterSingle", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: hypnoTint, tintStrength: 0.45)
            pak.drawReanim(in: ctx, reanimName: "PeaShooterSingle", layerName: "anim_head_idle", animProgress: animT, posX: ox, posY: oy + 4, scaleX: 1.06, scaleY: 1.06, tintColor: hypnoTint, tintStrength: 0.52)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/HypnoShroom_head.png"), in: CGRect(x: 48, y: 30 + bob, width: 48, height: 34), alpha: 0.8)

        case .jalapenoNut:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 82), radius: 50, color: CGColor(red: 1.0, green: 0.25, blue: 0.08, alpha: 0.4))
            pak.drawReanim(in: ctx, reanimName: "Wallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 6, scaleX: 1.06, scaleY: 1.06, tintColor: crimsonTint, tintStrength: 0.58)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Jalapeno_stem.png") ?? pak.image(at: "reanim/PotatoMine_stem.png"), in: CGRect(x: 68, y: 24 + bob, width: 28, height: 26))

        case .supremeVipNut:
            // Supreme VIP Nut: Metallic gold Wallnut/Tallnut + royal crown + cool dark sunglasses + diamond!
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 78), radius: 56, color: CGColor(red: 1.0, green: 0.85, blue: 0.15, alpha: 0.48))
            pak.drawReanim(in: ctx, reanimName: "Tallnut", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy - 8, scaleX: 1.04, scaleY: 1.02, tintColor: goldTint, tintStrength: 0.56)
            drawRoyalCrownAndShades(ctx, centerX: 80, crownY: 18 + bob, shadesY: 66 + bob * 0.4)

        case .diamondSunflower:
            drawRadialGlow(ctx, center: CGPoint(x: 80, y: 72), radius: 54, color: CGColor(red: 0.25, green: 0.82, blue: 1.0, alpha: 0.48))
            pak.drawReanim(in: ctx, reanimName: "TwinSunflower", layerName: "anim_idle", animProgress: animT, posX: ox, posY: oy + 2, scaleX: 1.06, scaleY: 1.06, tintColor: cyanTint, tintStrength: 0.52)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: 62, y: 26 + bob, width: 36, height: 30))
        }

        return ctx.makeImage()
    }

    // MARK: - 22 Hybrid Zombies Multi-Frame PopCap Skeletal Synthesis

    public func zombieFrame(
        for zombieID: HybridZombieID,
        phase: Double,
        hasHelmet: Bool,
        hasShield: Bool,
        isChilled: Bool,
        isHypnotized: Bool
    ) -> CGImage? {
        let idx = abs(Int(floor(phase * 2.4))) % Self.frameCount
        let key = "\(zombieID.rawValue)|\(idx)|\(hasHelmet ? 1 : 0)|\(hasShield ? 1 : 0)|\(isChilled ? 1 : 0)|\(isHypnotized ? 1 : 0)"

        lock.lock()
        if let arr = zombieFramesCache[key], let first = arr.first {
            lock.unlock()
            return first
        }
        lock.unlock()

        let animT = Double(idx) / Double(Self.frameCount)
        guard let cg = renderZombieFrame(
            zombieID, animT: animT,
            hasHelmet: hasHelmet, hasShield: hasShield,
            isChilled: isChilled, isHypnotized: isHypnotized
        ) else { return nil }

        lock.lock()
        zombieFramesCache[key] = [cg]
        lock.unlock()
        return cg
    }

    private func renderZombieFrame(
        _ id: HybridZombieID,
        animT: Double,
        hasHelmet: Bool,
        hasShield: Bool,
        isChilled: Bool,
        isHypnotized: Bool
    ) -> CGImage? {
        let isZomboss = (id == .hybridZombossMech)
        let isGiant = (id == .armoredGargantuar || id == .zomboniGargantuar || id == .redEyeGargantuar || isZomboss)
        let w = isZomboss ? 340 : (isGiant ? 260 : 200)
        let h = isZomboss ? 320 : (isGiant ? 260 : 210)
        guard let ctx = Self.makeTopDownContext(width: w, height: h) else { return nil }

        let bob = CGFloat(sin(animT * .pi * 2.0)) * 2.5
        let baseZombieHidden = [
            "anim_cone", "anim_bucket", "anim_screendoor", "Zombie_flaghand",
            "Zombie_duckytube", "anim_tongue", "Zombie_mustache",
            "Zombie_outerarm_screendoor", "Zombie_innerarm_screendoor",
            "Zombie_innerarm_screendoor_hand"
        ]

        let statusTint: CGColor? = isHypnotized
            ? CGColor(red: 0.96, green: 0.28, blue: 0.90, alpha: 1)
            : (isChilled ? CGColor(red: 0.28, green: 0.78, blue: 1.0, alpha: 1) : nil)
        let statusStrength: CGFloat = (isHypnotized || isChilled) ? 0.42 : 0.0

        switch id {
        case .hybridBrowncoat:
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 44, hiddenPrefixes: baseZombieHidden, tintColor: statusTint, tintStrength: statusStrength)

        case .coneheadPeaZombie:
            let hidden = baseZombieHidden + ["anim_head1", "anim_head2", "anim_hair"]
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 44, hiddenPrefixes: hidden, tintColor: statusTint, tintStrength: statusStrength)
            // Peashooter head facing LEFT toward player's plants!
            ctx.saveGState()
            ctx.translateBy(x: 118, y: 42 + bob)
            ctx.scaleBy(x: -1, y: 1)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Head.png"), in: CGRect(x: 0, y: 8, width: 46, height: 42))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/PeaShooter_Lips.png"), in: CGRect(x: 34, y: 14, width: 26, height: 24))
            ctx.restoreGState()
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_cone1.png"), in: CGRect(x: 74, y: 14 + bob, width: 46, height: 52))
            }

        case .bucketScreenDoorZombie:
            var hidden = baseZombieHidden
            if hasHelmet {
                hidden.removeAll { $0 == "anim_bucket" }
                hidden.append("anim_hair")
            }
            if hasShield {
                hidden.removeAll { $0 == "anim_screendoor" || $0 == "Zombie_outerarm_screendoor" || $0 == "Zombie_innerarm_screendoor" }
            }
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 44, hiddenPrefixes: hidden, tintColor: statusTint, tintStrength: statusStrength)
            if hasShield {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_screendoor1.png"), in: CGRect(x: 42, y: 58 + bob * 0.5, width: 54, height: 96))
            }

        case .flagFrenzyZombie:
            var hidden = baseZombieHidden
            hidden.removeAll { $0 == "Zombie_flaghand" }
            pak.drawReanim(in: ctx, reanimName: "Zombie_FlagPole", layerName: "Zombie_flag", animProgress: animT, posX: 44, posY: 36)
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 44, hiddenPrefixes: hidden, tintColor: statusTint, tintStrength: statusStrength)

        case .poleVaultingNutZombie:
            pak.drawReanim(in: ctx, reanimName: "Zombie_polevaulter", layerName: "anim_walk", animProgress: animT, posX: 46, posY: 44, tintColor: statusTint, tintStrength: statusStrength)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Wallnut_body.png"), in: CGRect(x: 68, y: 28 + bob, width: 48, height: 48))
            }

        case .newspaperGatlingZombie:
            let hidden = hasShield ? [] : ["Zombie_paper_paper"]
            let rageTint = (!hasShield && !isHypnotized) ? CGColor(red: 1.0, green: 0.22, blue: 0.18, alpha: 1) : statusTint
            let rageStr: CGFloat = (!hasShield && !isHypnotized) ? 0.35 : statusStrength
            pak.drawReanim(in: ctx, reanimName: "Zombie_paper", layerName: "anim_walk", animProgress: animT, posX: 48, posY: 44, hiddenPrefixes: hidden, tintColor: rageTint, tintStrength: rageStr)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/GatlingPea_helmet.png"), in: CGRect(x: 66, y: 26 + bob, width: 50, height: 38))

        case .frostFootballZombie:
            let frostColor = isHypnotized ? statusTint : CGColor(red: 0.25, green: 0.85, blue: 1.0, alpha: 1.0)
            let hidden = hasHelmet ? [] : ["zombie_football_helmet"]
            pak.drawReanim(in: ctx, reanimName: "Zombie_football", layerName: "anim_walk", animProgress: animT, posX: 42, posY: 42, hiddenPrefixes: hidden, tintColor: frostColor, tintStrength: 0.45)

        case .flameDiscoZombie:
            drawRadialGlow(ctx, center: CGPoint(x: 98, y: 68), radius: 52, color: CGColor(red: 1.0, green: 0.38, blue: 0.08, alpha: 0.42))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1a.png"), in: CGRect(x: 62, y: 10 - abs(bob), width: 68, height: 54))
            pak.drawReanim(in: ctx, reanimName: "Zombie_disco", layerName: "anim_walk", animProgress: animT, posX: 46, posY: 44, tintColor: statusTint ?? CGColor(red: 1, green: 0.3, blue: 0.1, alpha: 1), tintStrength: statusTint != nil ? statusStrength : 0.22)

        case .flameBackupDancer:
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Torchwood_fire1b.png"), in: CGRect(x: 66, y: 18 - abs(bob), width: 54, height: 44))
            pak.drawReanim(in: ctx, reanimName: "Zombie_backup", layerName: "anim_walk", animProgress: animT, posX: 48, posY: 46, tintColor: statusTint ?? CGColor(red: 1, green: 0.35, blue: 0.08, alpha: 1), tintStrength: statusTint != nil ? statusStrength : 0.28)

        case .duckyBucketDiver:
            var hidden = baseZombieHidden
            hidden.removeAll { $0 == "Zombie_duckytube" }
            if hasHelmet {
                hidden.removeAll { $0 == "anim_bucket" }
                hidden.append("anim_hair")
            }
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 48, hiddenPrefixes: hidden, tintColor: statusTint, tintStrength: statusStrength)

        case .armoredDolphinRider:
            pak.drawReanim(in: ctx, reanimName: "Zombie_dolphinrider", layerName: "anim_walk", animProgress: animT, posX: 38, posY: 42, tintColor: statusTint, tintStrength: statusStrength)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_bucket1.png"), in: CGRect(x: 74, y: 24 + bob, width: 46, height: 48))
            }

        case .peaZomboni:
            pak.drawReanim(in: ctx, reanimName: "Zombie_zamboni", layerName: "anim_drive", animProgress: animT, posX: 16, posY: 36, scaleX: 0.92, scaleY: 0.92, tintColor: statusTint, tintStrength: statusStrength)
            // Mounted Pea Turret facing LEFT!
            ctx.saveGState()
            ctx.translateBy(x: 112, y: 22 + bob * 0.5)
            ctx.scaleBy(x: -1, y: 1)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/GatlingPea_head.png") ?? pak.image(at: "reanim/PeaShooter_Head.png"), in: CGRect(x: 0, y: 0, width: 42, height: 38))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/GatlingPea_barrel.png") ?? pak.image(at: "reanim/PeaShooter_Lips.png"), in: CGRect(x: 30, y: 8, width: 28, height: 22))
            ctx.restoreGState()

        case .frostBobsledSquad:
            let frostTint = isHypnotized ? statusTint : CGColor(red: 0.35, green: 0.88, blue: 1.0, alpha: 1)
            if hasShield {
                pak.drawReanim(in: ctx, reanimName: "Zombie_bobsled", layerName: "anim_ride", animProgress: animT, posX: 20, posY: 48, scaleX: 0.90, scaleY: 0.90, tintColor: frostTint, tintStrength: 0.32)
            } else {
                // Dismounted Frost Trooper on foot!
                var hidden = baseZombieHidden
                if hasHelmet { hidden.removeAll { $0 == "anim_cone" } }
                pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 46, hiddenPrefixes: hidden, tintColor: frostTint, tintStrength: 0.38)
            }

        case .blindBoxZombie:
            // Walking Zombie lower body + oversized PopCap Mystery Present helmet!
            let hidden = baseZombieHidden + ["anim_head1", "anim_head2", "anim_hair"]
            pak.drawReanim(in: ctx, reanimName: "Zombie", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 46, hiddenPrefixes: hidden, tintColor: statusTint, tintStrength: statusStrength)
            Self.drawPartUpright(ctx, pak.image(at: "images/Present.png"), in: CGRect(x: 56, y: 20 + bob, width: 68, height: 64), rotationDeg: bob * 2)
            drawBadgeLabel(ctx, text: "?", center: CGPoint(x: 90, y: 54 + bob), color: .systemYellow, size: 24)

        case .balloonBomberZombie:
            pak.drawReanim(in: ctx, reanimName: "Zombie_balloon", layerName: "anim_idle", animProgress: animT, posX: 46, posY: 26 + bob * 1.6, tintColor: statusTint, tintStrength: statusStrength)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/CherryBomb_left1.png"), in: CGRect(x: 68, y: 118 + bob, width: 28, height: 28))

        case .armoredDiggerZombie:
            pak.drawReanim(in: ctx, reanimName: "Zombie_digger", layerName: "anim_walk", animProgress: animT, posX: 46, posY: 48, tintColor: statusTint, tintStrength: statusStrength)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_bucket1.png"), in: CGRect(x: 68, y: 28 + bob, width: 46, height: 48))
            }

        case .pogoShieldZombie:
            pak.drawReanim(in: ctx, reanimName: "Zombie_pogo", layerName: "anim_pogo", animProgress: animT, posX: 48, posY: 36, tintColor: statusTint, tintStrength: statusStrength)
            if hasShield {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_screendoor1.png"), in: CGRect(x: 42, y: 54 + bob, width: 48, height: 86))
            }

        case .cryoCatapultZombie:
            let frostTint = isHypnotized ? statusTint : CGColor(red: 0.30, green: 0.85, blue: 1.0, alpha: 1)
            pak.drawReanim(in: ctx, reanimName: "Zombie_catapult", layerName: "anim_walk", animProgress: animT, posX: 16, posY: 42, scaleX: 0.90, scaleY: 0.90, tintColor: frostTint, tintStrength: 0.35)
            Self.drawPartUpright(ctx, pak.image(at: "reanim/WinterMelon_melon.png"), in: CGRect(x: 30, y: 46 + bob, width: 38, height: 34))

        case .armoredGargantuar:
            pak.drawReanim(in: ctx, reanimName: "Zombie_gargantuar", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 48, scaleX: 0.95, scaleY: 0.95, tintColor: statusTint, tintStrength: statusStrength)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_bucket1.png"), in: CGRect(x: 92, y: 26 + bob, width: 64, height: 66))
            }

        case .zomboniGargantuar:
            // Gigantic Gargantuar pushing/driving an armored frost Zomboni!
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_zamboni_1.png"), in: CGRect(x: 18, y: 122 + bob * 0.4, width: 146, height: 96), tint: CGColor(red: 0.3, green: 0.85, blue: 1, alpha: 1), tintStrength: 0.25)
            pak.drawReanim(in: ctx, reanimName: "Zombie_gargantuar", layerName: "anim_walk", animProgress: animT, posX: 66, posY: 28, scaleX: 0.92, scaleY: 0.92, tintColor: statusTint ?? CGColor(red: 0.35, green: 0.85, blue: 1, alpha: 1), tintStrength: statusTint != nil ? statusStrength : 0.25)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_football_helmet.png"), in: CGRect(x: 102, y: 22 + bob, width: 64, height: 58), tint: CGColor(red: 0.2, green: 0.85, blue: 1, alpha: 1), tintStrength: 0.5)
            }

        case .redEyeGargantuar:
            let redAura = isHypnotized ? CGColor(red: 1.0, green: 0.2, blue: 0.9, alpha: 0.48) : CGColor(red: 1.0, green: 0.12, blue: 0.12, alpha: 0.48)
            drawRadialGlow(ctx, center: CGPoint(x: 128, y: 116), radius: 92, color: redAura)
            pak.drawReanim(in: ctx, reanimName: "Zombie_gargantuar", layerName: "anim_walk", animProgress: animT, posX: 52, posY: 46, scaleX: 0.98, scaleY: 0.98, tintColor: statusTint ?? CGColor(red: 0.95, green: 0.15, blue: 0.18, alpha: 1), tintStrength: statusTint != nil ? statusStrength : 0.25)
            if hasHelmet {
                Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_football_helmet.png"), in: CGRect(x: 92, y: 26 + bob, width: 68, height: 60), tint: CGColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 1), tintStrength: 0.55)
            }
            drawGlowingEyes(ctx, left: CGPoint(x: 112, y: 66 + bob), right: CGPoint(x: 130, y: 68 + bob), color: CGColor(red: 1, green: 0.08, blue: 0.08, alpha: 1))

        case .hybridZombossMech:
            drawRadialGlow(ctx, center: CGPoint(x: 168, y: 158), radius: 138, color: CGColor(red: 0.85, green: 0.22, blue: 0.95, alpha: 0.42))
            pak.drawReanim(in: ctx, reanimName: "Zombie_boss", layerName: "anim_idle", animProgress: animT, posX: -246, posY: -12, scaleX: 0.56, scaleY: 0.56)
            pak.drawReanim(in: ctx, reanimName: "Zombie_boss", layerName: "anim_head_idle", animProgress: animT, posX: -246, posY: -12, scaleX: 0.56, scaleY: 0.56)
            pak.drawReanim(in: ctx, reanimName: "Zombie_Boss_driver", layerName: "anim_idle", animProgress: animT, posX: 60, posY: 22, scaleX: 0.58, scaleY: 0.58)
            Self.drawPartUpright(ctx, pak.image(at: "images/Present.png"), in: CGRect(x: 226, y: 66 + bob, width: 48, height: 46))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_boss_fireball.png"), in: CGRect(x: 34, y: 186 - abs(bob), width: 46, height: 46))
            Self.drawPartUpright(ctx, pak.image(at: "reanim/Zombie_boss_iceball.png"), in: CGRect(x: 204, y: 188 + bob, width: 46, height: 46))
        }

        return ctx.makeImage()
    }

    // MARK: - SeedPacket Card Synthesizer (White / Gold / Diamond Frames)

    public func seedCardBaseImage(for plantID: HybridPlantID) -> CGImage? {
        lock.lock()
        if let cached = seedCardCache[plantID] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let w = 110
        let h = 154
        guard let ctx = Self.makeTopDownContext(width: w, height: h) else { return nil }
        let spec = HybridCatalog.plant(plantID)
        let cardRect = CGRect(x: 2, y: 2, width: w - 4, height: h - 4)

        // Draw authentic PopCap SeedPacket_Larger base
        if let basePacket = pak.image(at: "images/SeedPacket_Larger.png") {
            Self.drawPartUpright(ctx, basePacket, in: cardRect)
        } else {
            ctx.setFillColor(CGColor(red: 0.78, green: 0.88, blue: 0.68, alpha: 1))
            ctx.fill(cardRect)
        }

        // Tier-specific ornate frame tint & border (White vs Gold Challenge vs Prismatic Diamond!)
        let borderPath = CGPath(roundedRect: cardRect.insetBy(dx: 2, dy: 2), cornerWidth: 8, cornerHeight: 8, transform: nil)
        switch spec.tier {
        case .white:
            ctx.setStrokeColor(CGColor(red: 0.32, green: 0.46, blue: 0.22, alpha: 0.9))
            ctx.setLineWidth(2.5)
            ctx.addPath(borderPath)
            ctx.strokePath()
        case .gold:
            ctx.setFillColor(CGColor(red: 1.0, green: 0.78, blue: 0.12, alpha: 0.24))
            ctx.addPath(borderPath)
            ctx.fillPath()
            ctx.setStrokeColor(CGColor(red: 1.0, green: 0.84, blue: 0.18, alpha: 1.0))
            ctx.setLineWidth(4.5)
            ctx.addPath(borderPath)
            ctx.strokePath()
        case .diamond:
            ctx.setFillColor(CGColor(red: 0.18, green: 0.85, blue: 1.0, alpha: 0.26))
            ctx.addPath(borderPath)
            ctx.fillPath()
            ctx.setStrokeColor(CGColor(red: 0.30, green: 0.92, blue: 1.0, alpha: 1.0))
            ctx.setLineWidth(4.5)
            ctx.addPath(borderPath)
            ctx.strokePath()
        }

        // Plant miniature sprite centered cleanly in upper 72%
        if let sprite = plantFrame(for: plantID, phase: 0.2) {
            Self.drawPartUpright(ctx, sprite, in: CGRect(x: 9, y: 18, width: 92, height: 92))
        }

        // Crisp Chinese short name banner above sun cost bar
        let nameRect = CGRect(x: 5, y: 98, width: w - 10, height: 22)
        ctx.setFillColor(CGColor(red: 0.10, green: 0.14, blue: 0.08, alpha: 0.76))
        ctx.fill(nameRect)
        drawTextTopDown(
            ctx, text: spec.nameZh, rect: nameRect,
            font: NSFont.systemFont(ofSize: 12.5, weight: .heavy),
            color: spec.tier == .gold ? NSColor(calibratedRed: 1, green: 0.9, blue: 0.35, alpha: 1) :
                   (spec.tier == .diamond ? NSColor(calibratedRed: 0.55, green: 0.96, blue: 1, alpha: 1) : .white),
            align: .center
        )

        guard let out = ctx.makeImage() else { return nil }
        lock.lock()
        seedCardCache[plantID] = out
        lock.unlock()
        return out
    }

    // MARK: - Bespoke PopCap-Style Vector Helpers

    private func drawRadialGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: CGColor) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let clear = color.copy(alpha: 0.0) ?? CGColor(red: 0, green: 0, blue: 0, alpha: 0)
        guard let grad = CGGradient(colorsSpace: cs, colors: [color, clear] as CFArray, locations: [0.0, 1.0]) else { return }
        ctx.saveGState()
        ctx.drawRadialGradient(grad, startCenter: center, startRadius: 2, endCenter: center, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    private func drawBurgerShooterBody(_ ctx: CGContext, bob: CGFloat) {
        let outline = CGColor(red: 0.22, green: 0.11, blue: 0.03, alpha: 1)
        ctx.saveGState()
        ctx.setLineWidth(3.0)
        ctx.setStrokeColor(outline)

        // Bottom toasted bun
        let bottomBun = CGPath(roundedRect: CGRect(x: 40, y: 94 + bob, width: 78, height: 22), cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.setFillColor(CGColor(red: 0.88, green: 0.56, blue: 0.20, alpha: 1))
        ctx.addPath(bottomBun); ctx.drawPath(using: .fillStroke)

        // Juicy grilled beef patty
        let patty = CGPath(roundedRect: CGRect(x: 36, y: 80 + bob, width: 86, height: 18), cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.setFillColor(CGColor(red: 0.46, green: 0.22, blue: 0.10, alpha: 1))
        ctx.addPath(patty); ctx.drawPath(using: .fillStroke)

        // Melted cheddar cheese slice
        let cheese = CGMutablePath()
        cheese.move(to: CGPoint(x: 38, y: 78 + bob))
        cheese.addLine(to: CGPoint(x: 120, y: 78 + bob))
        cheese.addLine(to: CGPoint(x: 112, y: 88 + bob))
        cheese.addLine(to: CGPoint(x: 82, y: 92 + bob))
        cheese.addLine(to: CGPoint(x: 48, y: 85 + bob))
        cheese.closeSubpath()
        ctx.setFillColor(CGColor(red: 1.0, green: 0.80, blue: 0.12, alpha: 1))
        ctx.addPath(cheese); ctx.drawPath(using: .fillStroke)

        // Crisp lettuce + tomato
        let lettuce = CGPath(roundedRect: CGRect(x: 35, y: 68 + bob, width: 88, height: 13), cornerWidth: 6, cornerHeight: 6, transform: nil)
        ctx.setFillColor(CGColor(red: 0.34, green: 0.82, blue: 0.22, alpha: 1))
        ctx.addPath(lettuce); ctx.drawPath(using: .fillStroke)

        // Top golden sesame dome bun
        let topBun = CGPath(roundedRect: CGRect(x: 40, y: 36 + bob, width: 78, height: 36), cornerWidth: 18, cornerHeight: 18, transform: nil)
        ctx.setFillColor(CGColor(red: 0.95, green: 0.65, blue: 0.22, alpha: 1))
        ctx.addPath(topBun); ctx.drawPath(using: .fillStroke)

        // Sesame seeds
        ctx.setFillColor(CGColor(red: 1.0, green: 0.95, blue: 0.78, alpha: 1))
        for (sx, sy) in [(54.0, 44.0), (68.0, 40.0), (86.0, 42.0), (100.0, 46.0)] {
            ctx.fillEllipse(in: CGRect(x: sx, y: sy + Double(bob), width: 6, height: 3.5))
        }
        ctx.restoreGState()
    }

    private func drawCaishenHat(_ ctx: CGContext, centerX: CGFloat, topY: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(red: 0.25, green: 0.05, blue: 0.02, alpha: 1))
        ctx.setLineWidth(2.6)
        // Side golden-red wings
        ctx.setFillColor(CGColor(red: 0.86, green: 0.14, blue: 0.14, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: centerX - 48, y: topY + 10, width: 32, height: 12))
        ctx.strokeEllipse(in: CGRect(x: centerX - 48, y: topY + 10, width: 32, height: 12))
        ctx.fillEllipse(in: CGRect(x: centerX + 16, y: topY + 10, width: 32, height: 12))
        ctx.strokeEllipse(in: CGRect(x: centerX + 16, y: topY + 10, width: 32, height: 12))
        // Center official crown
        let crown = CGPath(roundedRect: CGRect(x: centerX - 24, y: topY, width: 48, height: 26), cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.setFillColor(CGColor(red: 0.92, green: 0.16, blue: 0.16, alpha: 1))
        ctx.addPath(crown); ctx.drawPath(using: .fillStroke)
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.84, blue: 0.18, alpha: 1))
        ctx.stroke(CGRect(x: centerX - 20, y: topY + 4, width: 40, height: 18))
        ctx.restoreGState()
    }

    private func drawHologramProjector(_ ctx: CGContext, animT: Double, bob: CGFloat) {
        ctx.saveGState()
        // Emitter disc base
        ctx.setFillColor(CGColor(red: 0.18, green: 0.26, blue: 0.34, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.05, green: 0.10, blue: 0.16, alpha: 1))
        ctx.setLineWidth(3.0)
        ctx.fillEllipse(in: CGRect(x: 40, y: 108, width: 80, height: 26))
        ctx.strokeEllipse(in: CGRect(x: 40, y: 108, width: 80, height: 26))
        ctx.setFillColor(CGColor(red: 0.0, green: 0.94, blue: 1.0, alpha: 0.9))
        ctx.fillEllipse(in: CGRect(x: 54, y: 113, width: 52, height: 14))

        // Cyan hologram light cone
        let cone = CGMutablePath()
        cone.move(to: CGPoint(x: 56, y: 118))
        cone.addLine(to: CGPoint(x: 104, y: 118))
        cone.addLine(to: CGPoint(x: 120, y: 34))
        cone.addLine(to: CGPoint(x: 40, y: 34))
        cone.closeSubpath()
        ctx.setFillColor(CGColor(red: 0.0, green: 0.92, blue: 1.0, alpha: 0.24))
        ctx.addPath(cone); ctx.fillPath()

        // Floating miniature hologram seed card
        let floatRect = CGRect(x: 54, y: 26 + bob * 1.3, width: 52, height: 70)
        Self.drawPartUpright(
            ctx, pak.image(at: "images/SeedPacket_Larger.png"), in: floatRect,
            alpha: 0.82, tint: CGColor(red: 0.0, green: 0.95, blue: 1.0, alpha: 1), tintStrength: 0.55
        )
        ctx.setStrokeColor(CGColor(red: 0.35, green: 0.98, blue: 1.0, alpha: 0.95))
        ctx.setLineWidth(2.0)
        ctx.stroke(floatRect)

        // Integer-spaced crisp scanlines (every 6px)
        ctx.setStrokeColor(CGColor(red: 0.75, green: 1.0, blue: 1.0, alpha: 0.45))
        ctx.setLineWidth(1.2)
        for sy in stride(from: Int(floatRect.minY) + 4, to: Int(floatRect.maxY), by: 6) {
            ctx.move(to: CGPoint(x: floatRect.minX + 2, y: CGFloat(sy)))
            ctx.addLine(to: CGPoint(x: floatRect.maxX - 2, y: CGFloat(sy)))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawRoyalCrownAndShades(_ ctx: CGContext, centerX: CGFloat, crownY: CGFloat, shadesY: CGFloat) {
        ctx.saveGState()
        // Golden Crown
        let crown = CGMutablePath()
        crown.move(to: CGPoint(x: centerX - 28, y: crownY + 26))
        crown.addLine(to: CGPoint(x: centerX - 32, y: crownY + 4))
        crown.addLine(to: CGPoint(x: centerX - 14, y: crownY + 15))
        crown.addLine(to: CGPoint(x: centerX, y: crownY))
        crown.addLine(to: CGPoint(x: centerX + 14, y: crownY + 15))
        crown.addLine(to: CGPoint(x: centerX + 32, y: crownY + 4))
        crown.addLine(to: CGPoint(x: centerX + 28, y: crownY + 26))
        crown.closeSubpath()
        ctx.setFillColor(CGColor(red: 1.0, green: 0.84, blue: 0.12, alpha: 1))
        ctx.setStrokeColor(CGColor(red: 0.35, green: 0.20, blue: 0.02, alpha: 1))
        ctx.setLineWidth(2.8)
        ctx.addPath(crown); ctx.drawPath(using: .fillStroke)
        Self.drawPartUpright(ctx, pak.image(at: "reanim/Diamond.png"), in: CGRect(x: centerX - 10, y: crownY + 8, width: 20, height: 16))

        // Cool VIP Sunglasses
        ctx.setFillColor(CGColor(red: 0.08, green: 0.08, blue: 0.12, alpha: 0.95))
        ctx.fill(CGRect(x: centerX - 28, y: shadesY, width: 24, height: 14))
        ctx.fill(CGRect(x: centerX + 4, y: shadesY, width: 24, height: 14))
        ctx.fill(CGRect(x: centerX - 4, y: shadesY + 3, width: 8, height: 4))
        ctx.setStrokeColor(CGColor(red: 1.0, green: 0.86, blue: 0.25, alpha: 1))
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: centerX - 28, y: shadesY, width: 24, height: 14))
        ctx.stroke(CGRect(x: centerX + 4, y: shadesY, width: 24, height: 14))
        ctx.restoreGState()
    }

    private func drawGlowingEyes(_ ctx: CGContext, left: CGPoint, right: CGPoint, color: CGColor) {
        ctx.saveGState()
        ctx.setFillColor(color)
        ctx.fillEllipse(in: CGRect(x: left.x - 5, y: left.y - 5, width: 10, height: 10))
        ctx.fillEllipse(in: CGRect(x: right.x - 5, y: right.y - 5, width: 10, height: 10))
        ctx.setFillColor(CGColor(red: 1, green: 0.9, blue: 0.85, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: left.x - 2, y: left.y - 2, width: 4, height: 4))
        ctx.fillEllipse(in: CGRect(x: right.x - 2, y: right.y - 2, width: 4, height: 4))
        ctx.restoreGState()
    }

    private func drawBadgeLabel(_ ctx: CGContext, text: String, center: CGPoint, color: NSColor, size: CGFloat) {
        let rect = CGRect(x: center.x - 24, y: center.y - size * 0.65, width: 48, height: size * 1.3)
        drawTextTopDown(ctx, text: text, rect: rect, font: .systemFont(ofSize: size, weight: .black), color: color, align: .center)
    }

    public func drawTextTopDown(
        _ ctx: CGContext,
        text: String,
        rect: CGRect,
        font: NSFont,
        color: NSColor,
        align: NSTextAlignment = .left
    ) {
        guard !text.isEmpty, rect.width >= 2, rect.height >= 2 else { return }
        let pw = Int(ceil(rect.width * 2.0))
        let ph = Int(ceil(rect.height * 2.0))
        var rComp: CGFloat = 1, gComp: CGFloat = 1, bComp: CGFloat = 1, aComp: CGFloat = 1
        (color.usingColorSpace(.deviceRGB) ?? color).getRed(&rComp, green: &gComp, blue: &bComp, alpha: &aComp)
        let colorCode = Int(rComp * 255) << 24 | Int(gComp * 255) << 16 | Int(bComp * 255) << 8 | Int(aComp * 255)
        let cacheKey = "\(text)|\(pw)x\(ph)|\(font.fontName)|\(Int(font.pointSize * 10))|\(colorCode)|\(align.rawValue)"

        lock.lock()
        let cached = textSpriteCache[cacheKey]
        lock.unlock()

        if let cached {
            Self.drawPartUpright(ctx, cached, in: rect)
            return
        }

        guard let tCtx = Self.makeTopDownContext(width: pw, height: ph) else { return }
        tCtx.scaleBy(x: 2.0, y: 2.0)
        let prev = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: tCtx, flipped: true)

        let style = NSMutableParagraphStyle()
        style.alignment = align
        style.lineBreakMode = (text.contains("\n") || rect.height >= font.pointSize * 2.15) ? .byWordWrapping : .byTruncatingTail
        let localRect = CGRect(x: 0, y: 0, width: rect.width, height: rect.height)
        let nsStr = text as NSString
        if color != .black {
            nsStr.draw(in: localRect.offsetBy(dx: 1.0, dy: 1.1), withAttributes: [
                .font: font,
                .foregroundColor: NSColor.black.withAlphaComponent(0.85),
                .paragraphStyle: style
            ])
        }
        nsStr.draw(in: localRect, withAttributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ])
        NSGraphicsContext.current = prev

        if let made = tCtx.makeImage() {
            lock.lock()
            if textSpriteCache.count > 1024 { textSpriteCache.removeAll(keepingCapacity: true) }
            textSpriteCache[cacheKey] = made
            lock.unlock()
            Self.drawPartUpright(ctx, made, in: rect)
        }
    }
}
