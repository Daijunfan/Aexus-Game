import AppKit
import CoreGraphics
import Foundation
import HoboCore

public enum HoboMasterArtwork: Sendable {

    // MARK: - Public Entry Points

    /// Native macOS Apple HIG Squircle AppIcon (supports 16px..1024px with adaptive stroke & LOD).
    public static func renderAppIcon(in ctx: CGContext, size: CGFloat) {
        guard size > 0 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        // Flip raw CoreGraphics context (bottom-left) into top-left (0,0) -> (1024,1024) logical canvas
        let logical: CGFloat = 1024.0
        let scale = size / logical
        ctx.translateBy(x: 0, y: size)
        ctx.scaleBy(x: scale, y: -scale)

        let isTiny = size <= 32.0
        let isSmall = size <= 64.0
        let strokeBoost: CGFloat = isTiny ? 2.15 : (isSmall ? 1.45 : 1.0)

        // Apple HIG macOS icon grid: 824x824 squircle centered in 1024x1024 (slightly fuller at <=32px for pixel legibility)
        let inset: CGFloat = isTiny ? 64.0 : 100.0
        let iconRect = CGRect(x: inset, y: inset, width: logical - inset * 2.0, height: logical - inset * 2.0)
        let squircle = makeSquirclePath(in: iconRect, exponent: 4.8)

        // 1. Subtle Apple HIG ambient drop shadow outside squircle
        if !isTiny {
            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: -14.0 * scale),
                blur: 26.0 * scale,
                color: srgb(0, 0, 0, 0.42)
            )
            ctx.addPath(squircle)
            ctx.setFillColor(srgb(68, 6, 0, 1.0))
            ctx.fillPath()
            ctx.restoreGState()
        }

        // 2. Clip interior artwork strictly inside Apple HIG Squircle
        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.clip()

        // Blazing crimson-to-molten-gold radial explosion backdrop
        let burstCenter = CGPoint(x: 520, y: 500)
        drawRadialGradient(
            in: ctx,
            colors: [
                srgb(255, 240, 148),
                srgb(236, 152, 42),
                srgb(179, 24, 0),
                srgb(116, 11, 0),
                srgb(52, 5, 2)
            ],
            locations: [0.0, 0.24, 0.56, 0.82, 1.0],
            startCenter: burstCenter,
            startRadius: 24,
            endCenter: CGPoint(x: 512, y: 512),
            endRadius: 640
        )

        // Dynamic comic starburst rays
        let rayCount = isTiny ? 10 : 18
        drawStarburstRays(
            in: ctx,
            center: burstCenter,
            innerRadius: 90,
            outerRadius: 760,
            rayCount: rayCount,
            primaryColor: srgb(218, 44, 6, 0.46),
            secondaryColor: srgb(250, 214, 96, 0.26)
        )

        // Gritty 2008 Title_Screen maroon graffiti drips & alley brick hints at >=64px
        if !isSmall {
            drawGraffitiDrips(in: ctx, bounds: iconRect, color: srgb(62, 5, 0, 0.55))
            drawBrickWallHints(in: ctx, origin: CGPoint(x: 126, y: 600), rows: 4, cols: 3, brickSize: CGSize(width: 68, height: 30), alpha: 0.22)
            drawBrickWallHints(in: ctx, origin: CGPoint(x: 720, y: 170), rows: 3, cols: 3, brickSize: CGSize(width: 68, height: 30), alpha: 0.20)
        }

        // 3. Airborne galvanized trash can & comic lightning bolts framing Hobo
        if !isTiny {
            drawTrashCan(
                in: ctx,
                center: CGPoint(x: 246, y: 274),
                scale: isSmall ? 1.18 : 1.32,
                rotation: -0.48,
                detachedLid: !isSmall,
                strokeBoost: strokeBoost
            )
        }

        // Golden comic lightning bolts & jagged impact stars
        drawLightningBolt(
            in: ctx,
            origin: CGPoint(x: 778, y: 150),
            scale: isTiny ? 1.35 : 1.18,
            angle: 0.22,
            strokeBoost: strokeBoost
        )
        if !isTiny {
            drawLightningBolt(
                in: ctx,
                origin: CGPoint(x: 158, y: 500),
                scale: 0.92,
                angle: -0.35,
                strokeBoost: strokeBoost
            )
        }

        drawComicExplosionStar(
            in: ctx,
            center: CGPoint(x: 345, y: 635),
            outerRadius: isTiny ? 235 : 210,
            innerRadius: isTiny ? 120 : 108,
            points: isTiny ? 9 : 12,
            fillTop: srgb(255, 248, 176),
            fillBottom: srgb(238, 132, 24),
            strokeWidth: 9.0 * strokeBoost
        )

        // 4. Heroic furious bearded Hobo lunging forward with foreshortened haymaker fist
        drawIconHoboHero(
            in: ctx,
            isTiny: isTiny,
            isSmall: isSmall,
            strokeBoost: strokeBoost
        )

        // 5. Crisp inner squircle rim lighting & dark comic border
        let topHighlight = makeSquirclePath(in: iconRect.insetBy(dx: 4, dy: 4), exponent: 4.8)
        ctx.saveGState()
        ctx.addPath(topHighlight)
        ctx.setStrokeColor(srgb(255, 232, 168, 0.34))
        ctx.setLineWidth(isTiny ? 10.0 : 6.0)
        ctx.strokePath()
        ctx.restoreGState()

        ctx.restoreGState() // end squircle clip

        // Outer crisp ink/crimson bezel around squircle
        ctx.saveGState()
        ctx.addPath(squircle)
        ctx.setStrokeColor(srgb(24, 6, 4, 0.92))
        ctx.setLineWidth((isTiny ? 16.0 : 8.5))
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// Old Games vertical arcade poster cover art (logical 600x800, scaled to any target size e.g. 900x1200).
    public static func renderCoverArt(in ctx: CGContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let logicalW: CGFloat = 600.0
        let logicalH: CGFloat = 800.0
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: size.width / logicalW, y: -size.height / logicalH)

        let fullRect = CGRect(x: 0, y: 0, width: logicalW, height: logicalH)
        ctx.addRect(fullRect)
        ctx.clip()

        // 1. Sky & explosive crimson-gold poster backdrop (y = 0..530)
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: logicalW, height: 545),
            colors: [
                srgb(96, 8, 0),
                srgb(171, 21, 0),
                srgb(142, 16, 0),
                srgb(58, 16, 12)
            ],
            locations: [0.0, 0.28, 0.68, 1.0],
            start: CGPoint(x: 300, y: 0),
            end: CGPoint(x: 300, y: 545)
        )

        drawStarburstRays(
            in: ctx,
            center: CGPoint(x: 280, y: 430),
            innerRadius: 40,
            outerRadius: 560,
            rayCount: 20,
            primaryColor: srgb(214, 52, 8, 0.30),
            secondaryColor: srgb(246, 216, 108, 0.16)
        )

        // Authentic Title_Screen vertical maroon drips behind logo
        drawPosterLogoDrips(in: ctx)

        // 2. Midground 2008 street skyline, brick alley wall, CITY DUMP sign & barreling City Dump Truck
        drawCoverStreetEnvironment(in: ctx)

        // Menacing Section 4 City Dump Truck in right mid-ground
        drawCityDumpTruck(
            in: ctx,
            origin: CGPoint(x: 352, y: 342),
            scale: 0.72,
            facingLeft: true
        )

        // Spiky-haired yellow-tee street punk knocked airborne in upper-right mid-ground
        drawAirbornePunk(
            in: ctx,
            center: CGPoint(x: 470, y: 278),
            scale: 0.76,
            rotation: 0.42
        )

        // 3. Flying trash can, green bottle & comic explosion star
        drawTrashCan(
            in: ctx,
            center: CGPoint(x: 102, y: 318),
            scale: 0.88,
            rotation: -0.55,
            detachedLid: true,
            strokeBoost: 1.0
        )
        drawGlassBottle(
            in: ctx,
            center: CGPoint(x: 382, y: 256),
            scale: 0.95,
            rotation: 0.85,
            shattering: true
        )

        // 4. Recoiling Police Officer on right foreground + comic impact burst
        drawRecoilingCop(
            in: ctx,
            footPos: CGPoint(x: 472, y: 716),
            scale: 1.02
        )

        drawComicExplosionStar(
            in: ctx,
            center: CGPoint(x: 368, y: 518),
            outerRadius: 92,
            innerRadius: 46,
            points: 11,
            fillTop: srgb(255, 249, 178),
            fillBottom: srgb(242, 118, 18),
            strokeWidth: 4.2
        )
        drawPowVectorCallout(in: ctx, center: CGPoint(x: 368, y: 518), scale: 0.78)

        // 5. Dominant full-body furious Hobo charging & throwing mega punch in left-center foreground
        drawFullBodyBrawlHobo(
            in: ctx,
            footCenter: CGPoint(x: 206, y: 734),
            scale: 1.18
        )

        // 6. Iconic SeethingSwarm molten-gold comic block "HOBO" logo + "BRAWL" plaque at top
        drawHoboComicLogo(
            in: ctx,
            origin: CGPoint(x: 56, y: 34),
            width: 488,
            height: 132
        )
        drawBrawlSubBanner(
            in: ctx,
            center: CGPoint(x: 300, y: 194),
            width: 248,
            height: 34
        )

        // 7. Bold comic book poster border frame
        ctx.saveGState()
        ctx.setStrokeColor(srgb(122, 12, 0, 0.95))
        ctx.stroke(fullRect.insetBy(dx: 7, dy: 7), width: 3.0)
        ctx.setStrokeColor(srgb(243, 232, 145, 0.55))
        ctx.stroke(fullRect.insetBy(dx: 10, dy: 10), width: 2.0)
        ctx.setStrokeColor(srgb(12, 8, 8, 1.0))
        ctx.stroke(fullRect.insetBy(dx: 3, dy: 3), width: 6.0)
        ctx.restoreGState()
    }

    /// Old Games widescreen text-free hero banner (1600x680, pure visual panorama with zero text).
    public static func renderHeroBanner(in ctx: CGContext, size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let logicalW: CGFloat = 1600.0
        let logicalH: CGFloat = 680.0
        ctx.translateBy(x: 0, y: size.height)
        ctx.scaleBy(x: size.width / logicalW, y: -size.height / logicalH)

        let fullRect = CGRect(x: 0, y: 0, width: logicalW, height: logicalH)
        ctx.addRect(fullRect)
        ctx.clip()

        // 1. Widescreen dusk-crimson to amber sky & panoramic 4-section street stage (strictly text-free)
        drawHeroPanoramicBackdrop(in: ctx, width: logicalW, height: logicalH)

        // 2. Far-right Boss menace: giant green & silver City Dump Truck skidding into battle
        drawCityDumpTruck(
            in: ctx,
            origin: CGPoint(x: 1125, y: 214),
            scale: 1.18,
            facingLeft: true
        )

        // 3. Airborne street chaos across center-right
        drawAirbornePunk(
            in: ctx,
            center: CGPoint(x: 1035, y: 215),
            scale: 0.94,
            rotation: 0.52
        )
        drawTrashCan(
            in: ctx,
            center: CGPoint(x: 885, y: 205),
            scale: 1.06,
            rotation: -0.62,
            detachedLid: true,
            strokeBoost: 1.0
        )
        drawGlassBottle(
            in: ctx,
            center: CGPoint(x: 965, y: 318),
            scale: 1.15,
            rotation: 0.95,
            shattering: true
        )
        drawGlassBottle(
            in: ctx,
            center: CGPoint(x: 472, y: 565),
            scale: 0.92,
            rotation: 1.48,
            shattering: false
        )
        drawTrashCan(
            in: ctx,
            center: CGPoint(x: 342, y: 478),
            scale: 0.92,
            rotation: 0.08,
            detachedLid: false,
            strokeBoost: 1.0
        )

        // 4. Recoiling Riot Enforcer & Beat Cop blasted backward
        drawRecoilingRiotOfficer(
            in: ctx,
            footPos: CGPoint(x: 1095, y: 586),
            scale: 1.04
        )
        drawRecoilingCop(
            in: ctx,
            footPos: CGPoint(x: 938, y: 560),
            scale: 1.08
        )

        // Pure geometric comic shockwave rings & impact starburst (zero text!)
        drawImpactShockwaveArcs(in: ctx, center: CGPoint(x: 812, y: 392), radius: 138)
        drawComicExplosionStar(
            in: ctx,
            center: CGPoint(x: 822, y: 392),
            outerRadius: 108,
            innerRadius: 50,
            points: 12,
            fillTop: srgb(255, 250, 184),
            fillBottom: srgb(240, 114, 16),
            strokeWidth: 4.5
        )
        drawComicExplosionStar(
            in: ctx,
            center: CGPoint(x: 822, y: 392),
            outerRadius: 56,
            innerRadius: 24,
            points: 8,
            fillTop: srgb(255, 255, 245),
            fillBottom: srgb(255, 212, 74),
            strokeWidth: 2.8
        )

        // 5. Center-left focal hero: furious Hobo charging right with devastating punch
        drawFullBodyBrawlHobo(
            in: ctx,
            footCenter: CGPoint(x: 642, y: 590),
            scale: 1.24
        )

        // 6. Subtle left-side & bottom atmospheric vignette so Hub title overlay has rich contrast
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: 460, height: logicalH),
            colors: [
                srgb(28, 10, 8, 0.68),
                srgb(43, 18, 12, 0.34),
                srgb(43, 18, 12, 0.0)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: 0, y: 340),
            end: CGPoint(x: 460, y: 340)
        )
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 540, width: logicalW, height: 140),
            colors: [
                srgb(20, 10, 10, 0.0),
                srgb(18, 8, 8, 0.52)
            ],
            locations: [0.0, 1.0],
            start: CGPoint(x: 800, y: 540),
            end: CGPoint(x: 800, y: 680)
        )
    }

    // MARK: - AppIcon Foreground Hero (1024x1024 Logical)

    private static func drawIconHoboHero(
        in ctx: CGContext,
        isTiny: Bool,
        isSmall: Bool,
        strokeBoost: CGFloat
    ) {
        let ink = srgb(10, 10, 12)
        let skinBase = srgb(255, 208, 159)
        let skinMid = srgb(254, 180, 99)
        let skinDeep = srgb(218, 132, 64)
        let hairBlack = srgb(16, 16, 20)
        let hairCharcoal = srgb(48, 48, 56)
        let tankWhite = srgb(248, 248, 248)
        let tankShade = srgb(202, 204, 210)

        let outerW: CGFloat = 11.0 * strokeBoost
        let innerW: CGFloat = 5.5 * strokeBoost

        // 1. Broad muscular shoulders & dirty white tank top torso (lower-right / center)
        let torsoPath = CGMutablePath()
        torsoPath.move(to: CGPoint(x: 310, y: 940))
        torsoPath.addQuadCurve(to: CGPoint(x: 345, y: 590), control: CGPoint(x: 292, y: 740))
        torsoPath.addQuadCurve(to: CGPoint(x: 560, y: 520), control: CGPoint(x: 430, y: 525))
        torsoPath.addQuadCurve(to: CGPoint(x: 878, y: 628), control: CGPoint(x: 758, y: 520))
        torsoPath.addQuadCurve(to: CGPoint(x: 930, y: 940), control: CGPoint(x: 928, y: 770))
        torsoPath.closeSubpath()
        fillAndStroke(in: ctx, path: torsoPath, fill: skinBase, stroke: ink, lineWidth: outerW)

        // Cel-shaded right deltoid/arm shadow
        let shoulderShade = CGMutablePath()
        shoulderShade.move(to: CGPoint(x: 695, y: 552))
        shoulderShade.addQuadCurve(to: CGPoint(x: 878, y: 632), control: CGPoint(x: 802, y: 562))
        shoulderShade.addQuadCurve(to: CGPoint(x: 922, y: 940), control: CGPoint(x: 920, y: 780))
        shoulderShade.addLine(to: CGPoint(x: 765, y: 940))
        shoulderShade.addQuadCurve(to: CGPoint(x: 695, y: 552), control: CGPoint(x: 775, y: 720))
        shoulderShade.closeSubpath()
        ctx.saveGState()
        ctx.addPath(torsoPath)
        ctx.clip()
        ctx.addPath(shoulderShade)
        ctx.setFillColor(skinMid)
        ctx.fillPath()
        ctx.restoreGState()

        // Dirty white sleeveless ribbed tank top ("wife-beater")
        let tankPath = CGMutablePath()
        tankPath.move(to: CGPoint(x: 425, y: 568))
        tankPath.addQuadCurve(to: CGPoint(x: 482, y: 696), control: CGPoint(x: 448, y: 648))
        tankPath.addQuadCurve(to: CGPoint(x: 684, y: 682), control: CGPoint(x: 586, y: 734))
        tankPath.addQuadCurve(to: CGPoint(x: 742, y: 562), control: CGPoint(x: 718, y: 636))
        tankPath.addLine(to: CGPoint(x: 804, y: 586))
        tankPath.addQuadCurve(to: CGPoint(x: 774, y: 762), control: CGPoint(x: 762, y: 678))
        tankPath.addLine(to: CGPoint(x: 812, y: 940))
        tankPath.addLine(to: CGPoint(x: 396, y: 940))
        tankPath.addQuadCurve(to: CGPoint(x: 392, y: 690), control: CGPoint(x: 382, y: 810))
        tankPath.addLine(to: CGPoint(x: 425, y: 568))
        tankPath.closeSubpath()
        fillAndStroke(in: ctx, path: tankPath, fill: tankWhite, stroke: ink, lineWidth: outerW * 0.85)

        // Tank top shadow fold & ragged grime patch
        if !isTiny {
            let tankFold = CGMutablePath()
            tankFold.move(to: CGPoint(x: 620, y: 698))
            tankFold.addQuadCurve(to: CGPoint(x: 808, y: 940), control: CGPoint(x: 740, y: 780))
            tankFold.addLine(to: CGPoint(x: 636, y: 940))
            tankFold.closeSubpath()
            ctx.saveGState()
            ctx.addPath(tankPath)
            ctx.clip()
            ctx.addPath(tankFold)
            ctx.setFillColor(tankShade)
            ctx.fillPath()

            // Grime smudge & torn hole on tank top
            ctx.fillEllipse(in: CGRect(x: 642, y: 772, width: 58, height: 34))
            if !isSmall {
                let tear = CGMutablePath()
                tear.addEllipse(in: CGRect(x: 572, y: 808, width: 42, height: 24))
                fillAndStroke(in: ctx, path: tear, fill: skinMid, stroke: ink, lineWidth: 3.5)
            }
            ctx.restoreGState()
        }

        // 2. Wild spiky black/charcoal back hair crown (SeethingSwarm signature silhouette)
        let hairBack = CGMutablePath()
        let hairSpikes: [CGPoint] = [
            CGPoint(x: 430, y: 315),
            CGPoint(x: 392, y: 248),
            CGPoint(x: 454, y: 232),
            CGPoint(x: 446, y: 156),
            CGPoint(x: 522, y: 194),
            CGPoint(x: 554, y: 126),
            CGPoint(x: 616, y: 184),
            CGPoint(x: 682, y: 132),
            CGPoint(x: 712, y: 202),
            CGPoint(x: 786, y: 168),
            CGPoint(x: 770, y: 246),
            CGPoint(x: 842, y: 244),
            CGPoint(x: 798, y: 318),
            CGPoint(x: 856, y: 356),
            CGPoint(x: 796, y: 416),
            CGPoint(x: 834, y: 478),
            CGPoint(x: 758, y: 512),
            CGPoint(x: 468, y: 468)
        ]
        hairBack.move(to: hairSpikes[0])
        for pt in hairSpikes.dropFirst() {
            hairBack.addLine(to: pt)
        }
        hairBack.closeSubpath()
        fillAndStroke(in: ctx, path: hairBack, fill: hairBlack, stroke: ink, lineWidth: outerW)

        // Charcoal inner hair tufts
        if !isTiny {
            let innerTuft = CGMutablePath()
            innerTuft.move(to: CGPoint(x: 484, y: 274))
            innerTuft.addLine(to: CGPoint(x: 476, y: 198))
            innerTuft.addLine(to: CGPoint(x: 540, y: 230))
            innerTuft.addLine(to: CGPoint(x: 572, y: 166))
            innerTuft.addLine(to: CGPoint(x: 626, y: 222))
            innerTuft.addLine(to: CGPoint(x: 678, y: 174))
            innerTuft.addLine(to: CGPoint(x: 698, y: 244))
            innerTuft.addLine(to: CGPoint(x: 754, y: 224))
            innerTuft.addLine(to: CGPoint(x: 734, y: 302))
            innerTuft.closeSubpath()
            ctx.addPath(innerTuft)
            ctx.setFillColor(hairCharcoal)
            ctx.fillPath()
        }

        // 3. Head cranium, ear & scruffy bearded jaw
        let headPath = CGMutablePath()
        headPath.move(to: CGPoint(x: 454, y: 294))
        headPath.addQuadCurve(to: CGPoint(x: 734, y: 292), control: CGPoint(x: 590, y: 248))
        headPath.addQuadCurve(to: CGPoint(x: 764, y: 478), control: CGPoint(x: 774, y: 382))
        headPath.addQuadCurve(to: CGPoint(x: 582, y: 632), control: CGPoint(x: 722, y: 618))
        headPath.addQuadCurve(to: CGPoint(x: 432, y: 474), control: CGPoint(x: 452, y: 604))
        headPath.addQuadCurve(to: CGPoint(x: 454, y: 294), control: CGPoint(x: 422, y: 376))
        headPath.closeSubpath()
        fillAndStroke(in: ctx, path: headPath, fill: skinBase, stroke: ink, lineWidth: outerW)

        // Right cheek & temple cel-shadow
        let faceShade = CGMutablePath()
        faceShade.move(to: CGPoint(x: 658, y: 278))
        faceShade.addQuadCurve(to: CGPoint(x: 760, y: 478), control: CGPoint(x: 766, y: 376))
        faceShade.addLine(to: CGPoint(x: 668, y: 552))
        faceShade.addQuadCurve(to: CGPoint(x: 658, y: 278), control: CGPoint(x: 706, y: 416))
        faceShade.closeSubpath()
        ctx.saveGState()
        ctx.addPath(headPath)
        ctx.clip()
        ctx.addPath(faceShade)
        ctx.setFillColor(skinMid)
        ctx.fillPath()
        ctx.restoreGState()

        //Chunky right ear
        let earPath = CGMutablePath()
        earPath.addEllipse(in: CGRect(x: 732, y: 376, width: 52, height: 78))
        fillAndStroke(in: ctx, path: earPath, fill: skinMid, stroke: ink, lineWidth: outerW * 0.8)

        // 4. Thick scruffy black/charcoal full beard & jaw spikes
        let beardPath = CGMutablePath()
        beardPath.move(to: CGPoint(x: 432, y: 446))
        beardPath.addQuadCurve(to: CGPoint(x: 558, y: 454), control: CGPoint(x: 492, y: 424))
        beardPath.addQuadCurve(to: CGPoint(x: 748, y: 438), control: CGPoint(x: 660, y: 422))
        beardPath.addLine(to: CGPoint(x: 776, y: 492))
        beardPath.addLine(to: CGPoint(x: 742, y: 516))
        beardPath.addLine(to: CGPoint(x: 758, y: 564))
        beardPath.addLine(to: CGPoint(x: 706, y: 578))
        beardPath.addLine(to: CGPoint(x: 702, y: 626))
        beardPath.addLine(to: CGPoint(x: 638, y: 616))
        beardPath.addLine(to: CGPoint(x: 598, y: 662))
        beardPath.addLine(to: CGPoint(x: 548, y: 626))
        beardPath.addLine(to: CGPoint(x: 496, y: 646))
        beardPath.addLine(to: CGPoint(x: 472, y: 596))
        beardPath.addLine(to: CGPoint(x: 422, y: 586))
        beardPath.addLine(to: CGPoint(x: 442, y: 534))
        beardPath.addLine(to: CGPoint(x: 406, y: 504))
        beardPath.closeSubpath()
        fillAndStroke(in: ctx, path: beardPath, fill: hairCharcoal, stroke: ink, lineWidth: outerW * 0.95)

        // Darker lower-beard depth layer
        if !isTiny {
            let beardShadow = CGMutablePath()
            beardShadow.move(to: CGPoint(x: 442, y: 540))
            beardShadow.addQuadCurve(to: CGPoint(x: 738, y: 528), control: CGPoint(x: 592, y: 585))
            beardShadow.addLine(to: CGPoint(x: 700, y: 622))
            beardShadow.addLine(to: CGPoint(x: 598, y: 658))
            beardShadow.addLine(to: CGPoint(x: 494, y: 640))
            beardShadow.closeSubpath()
            ctx.saveGState()
            ctx.addPath(beardPath)
            ctx.clip()
            ctx.addPath(beardShadow)
            ctx.setFillColor(hairBlack)
            ctx.fillPath()
            ctx.restoreGState()
        }

        // 5. Snarling wide comic mouth with clenched white teeth
        let mouthPath = CGMutablePath()
        mouthPath.move(to: CGPoint(x: 478, y: 496))
        mouthPath.addQuadCurve(to: CGPoint(x: 668, y: 492), control: CGPoint(x: 572, y: 462))
        mouthPath.addQuadCurve(to: CGPoint(x: 656, y: 566), control: CGPoint(x: 678, y: 532))
        mouthPath.addQuadCurve(to: CGPoint(x: 486, y: 560), control: CGPoint(x: 570, y: 586))
        mouthPath.closeSubpath()
        fillAndStroke(in: ctx, path: mouthPath, fill: srgb(255, 255, 255), stroke: ink, lineWidth: innerW * 1.35)

        // Clenched teeth grid lines
        ctx.saveGState()
        ctx.addPath(mouthPath)
        ctx.clip()
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(innerW * 0.95)
        let midToothLine = CGMutablePath()
        midToothLine.move(to: CGPoint(x: 474, y: 528))
        midToothLine.addQuadCurve(to: CGPoint(x: 672, y: 526), control: CGPoint(x: 572, y: 516))
        ctx.addPath(midToothLine)
        ctx.strokePath()

        if !isTiny {
            for tx in stride(from: CGFloat(512), through: CGFloat(638), by: CGFloat(31)) {
                ctx.move(to: CGPoint(x: tx, y: 472))
                ctx.addLine(to: CGPoint(x: tx - 4, y: 578))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()

        // 6. Glaring comic eyes, heavy V-scowl eyebrows & bulbous brawler nose
        let leftEye = CGMutablePath()
        leftEye.addEllipse(in: CGRect(x: 462, y: 348, width: 78, height: 64))
        fillAndStroke(in: ctx, path: leftEye, fill: srgb(255, 255, 255), stroke: ink, lineWidth: innerW * 1.2)

        let rightEye = CGMutablePath()
        rightEye.addEllipse(in: CGRect(x: 578, y: 346, width: 84, height: 66))
        fillAndStroke(in: ctx, path: rightEye, fill: srgb(255, 255, 255), stroke: ink, lineWidth: innerW * 1.2)

        // Fierce pinpoint pupils
        ctx.setFillColor(ink)
        let pupilR: CGFloat = isTiny ? 13.0 : 9.5
        ctx.fillEllipse(in: CGRect(x: 496 - pupilR, y: 382 - pupilR, width: pupilR * 2, height: pupilR * 2))
        ctx.fillEllipse(in: CGRect(x: 610 - pupilR, y: 380 - pupilR, width: pupilR * 2, height: pupilR * 2))

        // Bulbous nose overlapping between eyes & moustache
        let nosePath = CGMutablePath()
        nosePath.move(to: CGPoint(x: 538, y: 382))
        nosePath.addQuadCurve(to: CGPoint(x: 494, y: 442), control: CGPoint(x: 486, y: 406))
        nosePath.addQuadCurve(to: CGPoint(x: 584, y: 448), control: CGPoint(x: 538, y: 472))
        nosePath.addQuadCurve(to: CGPoint(x: 568, y: 388), control: CGPoint(x: 602, y: 420))
        fillAndStroke(in: ctx, path: nosePath, fill: skinMid, stroke: ink, lineWidth: innerW * 1.25)

        // Heavy crashing V-furrowed black eyebrows
        let browPath = CGMutablePath()
        browPath.move(to: CGPoint(x: 438, y: 326))
        browPath.addLine(to: CGPoint(x: 552, y: 374))
        browPath.addLine(to: CGPoint(x: 686, y: 318))
        browPath.addLine(to: CGPoint(x: 676, y: 292))
        browPath.addLine(to: CGPoint(x: 552, y: 344))
        browPath.addLine(to: CGPoint(x: 448, y: 298))
        browPath.closeSubpath()
        fillAndStroke(in: ctx, path: browPath, fill: hairBlack, stroke: ink, lineWidth: innerW)

        // Forehead scowl creases & messy front hair bangs
        if !isTiny {
            ctx.saveGState()
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(innerW * 0.85)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 522, y: 306))
            ctx.addQuadCurve(to: CGPoint(x: 590, y: 304), control: CGPoint(x: 556, y: 322))
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 7. Massive foreshortened punching fist breaking into the foreground (lower-left)
        // Forearm bridge
        let armPath = CGMutablePath()
        armPath.move(to: CGPoint(x: 365, y: 635))
        armPath.addQuadCurve(to: CGPoint(x: 486, y: 760), control: CGPoint(x: 445, y: 690))
        armPath.addLine(to: CGPoint(x: 342, y: 862))
        armPath.addQuadCurve(to: CGPoint(x: 248, y: 710), control: CGPoint(x: 274, y: 790))
        armPath.closeSubpath()
        fillAndStroke(in: ctx, path: armPath, fill: skinMid, stroke: ink, lineWidth: outerW)

        // Giant 4-knuckle comic fist
        let fistRect = CGRect(x: 158, y: 548, width: 296, height: 244)
        let fistPath = CGMutablePath()
        fistPath.move(to: CGPoint(x: fistRect.minX + 34, y: fistRect.midY - 54))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.midX - 42, y: fistRect.minY), control: CGPoint(x: fistRect.minX + 52, y: fistRect.minY + 4))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.midX + 46, y: fistRect.minY + 4), control: CGPoint(x: fistRect.midX + 4, y: fistRect.minY - 14))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.maxX - 18, y: fistRect.minY + 52), control: CGPoint(x: fistRect.maxX - 42, y: fistRect.minY + 2))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.maxX - 6, y: fistRect.maxY - 58), control: CGPoint(x: fistRect.maxX + 14, y: fistRect.midY))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.minX + 68, y: fistRect.maxY), control: CGPoint(x: fistRect.midX + 40, y: fistRect.maxY + 12))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.minX + 8, y: fistRect.maxY - 64), control: CGPoint(x: fistRect.minX + 14, y: fistRect.maxY - 12))
        fistPath.addQuadCurve(to: CGPoint(x: fistRect.minX + 34, y: fistRect.midY - 54), control: CGPoint(x: fistRect.minX - 8, y: fistRect.midY))
        fistPath.closeSubpath()
        fillAndStroke(in: ctx, path: fistPath, fill: skinBase, stroke: ink, lineWidth: outerW * 1.1)

        // Fist underside cel-shadow & curled finger dividers
        ctx.saveGState()
        ctx.addPath(fistPath)
        ctx.clip()
        let fistShade = CGMutablePath()
        fistShade.move(to: CGPoint(x: 150, y: 690))
        fistShade.addQuadCurve(to: CGPoint(x: 462, y: 668), control: CGPoint(x: 312, y: 726))
        fistShade.addLine(to: CGPoint(x: 462, y: 810))
        fistShade.addLine(to: CGPoint(x: 150, y: 810))
        fistShade.closeSubpath()
        ctx.addPath(fistShade)
        ctx.setFillColor(skinDeep)
        ctx.fillPath()
        ctx.restoreGState()

        // Tucked thumb & finger curl ink lines
        let thumbPath = CGMutablePath()
        thumbPath.move(to: CGPoint(x: 238, y: 718))
        thumbPath.addQuadCurve(to: CGPoint(x: 414, y: 698), control: CGPoint(x: 332, y: 676))
        thumbPath.addQuadCurve(to: CGPoint(x: 392, y: 768), control: CGPoint(x: 438, y: 738))
        thumbPath.addQuadCurve(to: CGPoint(x: 242, y: 768), control: CGPoint(x: 318, y: 786))
        thumbPath.closeSubpath()
        fillAndStroke(in: ctx, path: thumbPath, fill: skinMid, stroke: ink, lineWidth: innerW * 1.25)

        ctx.saveGState()
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(innerW * 1.15)
        ctx.setLineCap(.round)
        for kx in [CGFloat(236), CGFloat(304), CGFloat(370)] {
            ctx.move(to: CGPoint(x: kx, y: 562))
            ctx.addQuadCurve(to: CGPoint(x: kx - 8, y: 698), control: CGPoint(x: kx + 10, y: 632))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Kinetic white-gold knuckle shockwave crescent
        if !isTiny {
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: 132, y: 660))
            arc.addQuadCurve(to: CGPoint(x: 292, y: 498), control: CGPoint(x: 154, y: 534))
            arc.addQuadCurve(to: CGPoint(x: 162, y: 674), control: CGPoint(x: 186, y: 566))
            arc.closeSubpath()
            ctx.addPath(arc)
            ctx.setFillColor(srgb(255, 250, 198, 0.88))
            ctx.fillPath()
        }
    }

    // MARK: - Full-Body Brawl Hobo (CoverArt & HeroBanner)

    private static func drawFullBodyBrawlHobo(
        in ctx: CGContext,
        footCenter: CGPoint,
        scale: CGFloat
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: footCenter.x, y: footCenter.y)
        ctx.scaleBy(x: scale, y: scale)

        let ink = srgb(12, 12, 14)
        let skinBase = srgb(255, 208, 159)
        let skinShade = srgb(250, 174, 94)
        let jeansBlue = srgb(28, 118, 214)
        let jeansShade = srgb(18, 78, 152)
        let jeansLight = srgb(88, 160, 236)
        let tankWhite = srgb(248, 248, 248)
        let tankGrey = srgb(200, 204, 210)
        let hairBlack = srgb(16, 16, 20)
        let beardDark = srgb(44, 44, 50)

        // Ground contact shadow
        ctx.setFillColor(srgb(0, 0, 0, 0.36))
        ctx.fillEllipse(in: CGRect(x: -102, y: -18, width: 208, height: 34))

        // Bare back foot (left) & front planted foot (right)
        let leftFoot = CGMutablePath()
        leftFoot.addRoundedRect(in: CGRect(x: -98, y: -24, width: 54, height: 24), cornerWidth: 10, cornerHeight: 10)
        fillAndStroke(in: ctx, path: leftFoot, fill: skinShade, stroke: ink, lineWidth: 3.4)

        let rightFoot = CGMutablePath()
        rightFoot.addRoundedRect(in: CGRect(x: 36, y: -18, width: 60, height: 24), cornerWidth: 10, cornerHeight: 10)
        fillAndStroke(in: ctx, path: rightFoot, fill: skinBase, stroke: ink, lineWidth: 3.4)

        // Ripped blue jeans legs in wide brawler lunge
        let jeansPath = CGMutablePath()
        jeansPath.move(to: CGPoint(x: -44, y: -118))
        jeansPath.addLine(to: CGPoint(x: -92, y: -22))
        jeansPath.addLine(to: CGPoint(x: -44, y: -18))
        jeansPath.addLine(to: CGPoint(x: -4, y: -82))
        jeansPath.addLine(to: CGPoint(x: 38, y: -14))
        jeansPath.addLine(to: CGPoint(x: 86, y: -18))
        jeansPath.addLine(to: CGPoint(x: 48, y: -120))
        jeansPath.closeSubpath()
        fillAndStroke(in: ctx, path: jeansPath, fill: jeansBlue, stroke: ink, lineWidth: 3.8)

        // Jeans knee highlight & inner shadow
        ctx.saveGState()
        ctx.addPath(jeansPath)
        ctx.clip()
        ctx.setFillColor(jeansShade)
        ctx.fill(CGRect(x: -95, y: -120, width: 82, height: 108))
        ctx.setFillColor(jeansLight)
        ctx.fillEllipse(in: CGRect(x: 34, y: -86, width: 26, height: 42))
        ctx.restoreGState()

        // Back cocked left arm
        let backArm = CGMutablePath()
        backArm.move(to: CGPoint(x: -46, y: -224))
        backArm.addQuadCurve(to: CGPoint(x: -112, y: -168), control: CGPoint(x: -94, y: -214))
        backArm.addQuadCurve(to: CGPoint(x: -82, y: -132), control: CGPoint(x: -118, y: -142))
        backArm.addLine(to: CGPoint(x: -34, y: -182))
        backArm.closeSubpath()
        fillAndStroke(in: ctx, path: backArm, fill: skinShade, stroke: ink, lineWidth: 3.6)

        let backFist = CGMutablePath()
        backFist.addEllipse(in: CGRect(x: -108, y: -158, width: 40, height: 36))
        fillAndStroke(in: ctx, path: backFist, fill: skinBase, stroke: ink, lineWidth: 3.4)

        // Muscular round-belly brawler torso + dirty white tank top
        let torso = CGMutablePath()
        torso.move(to: CGPoint(x: -48, y: -232))
        torso.addQuadCurve(to: CGPoint(x: 46, y: -232), control: CGPoint(x: 0, y: -248))
        torso.addQuadCurve(to: CGPoint(x: 62, y: -114), control: CGPoint(x: 74, y: -172))
        torso.addQuadCurve(to: CGPoint(x: -48, y: -114), control: CGPoint(x: 6, y: -98))
        torso.addQuadCurve(to: CGPoint(x: -48, y: -232), control: CGPoint(x: -66, y: -174))
        torso.closeSubpath()
        fillAndStroke(in: ctx, path: torso, fill: tankWhite, stroke: ink, lineWidth: 3.8)

        // Tank shadow, grime stain & protruding lower belly peek
        ctx.saveGState()
        ctx.addPath(torso)
        ctx.clip()
        ctx.setFillColor(tankGrey)
        ctx.fill(CGRect(x: -66, y: -238, width: 46, height: 132))
        ctx.fillEllipse(in: CGRect(x: 10, y: -176, width: 28, height: 18))
        ctx.setFillColor(skinBase)
        ctx.fillEllipse(in: CGRect(x: -12, y: -128, width: 68, height: 26))
        ctx.restoreGState()

        // Wild spiky black hair + bearded head leaning into punch
        let spikes = CGMutablePath()
        let pts: [CGPoint] = [
            CGPoint(x: -46, y: -272), CGPoint(x: -68, y: -304), CGPoint(x: -36, y: -306),
            CGPoint(x: -42, y: -342), CGPoint(x: -8, y: -322), CGPoint(x: 6, y: -356),
            CGPoint(x: 28, y: -324), CGPoint(x: 56, y: -344), CGPoint(x: 54, y: -308),
            CGPoint(x: 78, y: -306), CGPoint(x: 52, y: -276), CGPoint(x: -38, y: -246)
        ]
        spikes.move(to: pts[0])
        for p in pts.dropFirst() { spikes.addLine(to: p) }
        spikes.closeSubpath()
        fillAndStroke(in: ctx, path: spikes, fill: hairBlack, stroke: ink, lineWidth: 3.6)

        let head = CGMutablePath()
        head.addEllipse(in: CGRect(x: -34, y: -316, width: 88, height: 92))
        fillAndStroke(in: ctx, path: head, fill: skinBase, stroke: ink, lineWidth: 3.6)

        // Scruffy beard & snarling teeth facing right
        let beard = CGMutablePath()
        beard.move(to: CGPoint(x: -30, y: -266))
        beard.addQuadCurve(to: CGPoint(x: 54, y: -268), control: CGPoint(x: 16, y: -280))
        beard.addLine(to: CGPoint(x: 62, y: -236))
        beard.addLine(to: CGPoint(x: 34, y: -214))
        beard.addLine(to: CGPoint(x: -4, y: -216))
        beard.addLine(to: CGPoint(x: -34, y: -238))
        beard.closeSubpath()
        fillAndStroke(in: ctx, path: beard, fill: beardDark, stroke: ink, lineWidth: 3.4)

        // Snarling white teeth
        let teeth = CGMutablePath()
        teeth.addRoundedRect(in: CGRect(x: 4, y: -256, width: 42, height: 20), cornerWidth: 5, cornerHeight: 5)
        fillAndStroke(in: ctx, path: teeth, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.4)

        // Furious eyes, bulbous nose & V-brow
        let eye1 = CGMutablePath()
        eye1.addEllipse(in: CGRect(x: 0, y: -294, width: 22, height: 18))
        fillAndStroke(in: ctx, path: eye1, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.4)
        let eye2 = CGMutablePath()
        eye2.addEllipse(in: CGRect(x: 24, y: -294, width: 22, height: 18))
        fillAndStroke(in: ctx, path: eye2, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.4)
        ctx.setFillColor(ink)
        ctx.fillEllipse(in: CGRect(x: 12, y: -288, width: 6, height: 6))
        ctx.fillEllipse(in: CGRect(x: 35, y: -288, width: 6, height: 6))

        let nose = CGMutablePath()
        nose.addEllipse(in: CGRect(x: 26, y: -280, width: 26, height: 18))
        fillAndStroke(in: ctx, path: nose, fill: skinShade, stroke: ink, lineWidth: 2.4)

        ctx.saveGState()
        ctx.setStrokeColor(hairBlack)
        ctx.setLineWidth(5.2)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -6, y: -302))
        ctx.addLine(to: CGPoint(x: 24, y: -290))
        ctx.addLine(to: CGPoint(x: 48, y: -302))
        ctx.strokePath()
        ctx.restoreGState()

        // Extended lunging right arm + giant haymaker fist
        let frontArm = CGMutablePath()
        frontArm.move(to: CGPoint(x: 18, y: -214))
        frontArm.addLine(to: CGPoint(x: 108, y: -206))
        frontArm.addLine(to: CGPoint(x: 108, y: -168))
        frontArm.addLine(to: CGPoint(x: 16, y: -174))
        frontArm.closeSubpath()
        fillAndStroke(in: ctx, path: frontArm, fill: skinBase, stroke: ink, lineWidth: 3.6)

        let frontFist = CGMutablePath()
        frontFist.addRoundedRect(in: CGRect(x: 96, y: -222, width: 62, height: 64), cornerWidth: 18, cornerHeight: 18)
        fillAndStroke(in: ctx, path: frontFist, fill: skinBase, stroke: ink, lineWidth: 4.0)

        // Knuckle detail lines + comic speed lines
        ctx.saveGState()
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(2.4)
        for ky in [CGFloat(-204), CGFloat(-188), CGFloat(-172)] {
            ctx.move(to: CGPoint(x: 136, y: ky))
            ctx.addLine(to: CGPoint(x: 154, y: ky))
        }
        ctx.strokePath()

        ctx.setStrokeColor(srgb(255, 244, 178, 0.85))
        ctx.setLineWidth(3.2)
        ctx.move(to: CGPoint(x: 34, y: -226))
        ctx.addLine(to: CGPoint(x: 122, y: -232))
        ctx.move(to: CGPoint(x: 42, y: -154))
        ctx.addLine(to: CGPoint(x: 128, y: -148))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // MARK: - Supporting 2008 Hobo Enemies, Boss Dump Truck & Street Props

    private static func drawRecoilingCop(in ctx: CGContext, footPos: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: footPos.x, y: footPos.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: 0.24) // knocked backward!

        let ink = srgb(12, 12, 16)
        let uniform = srgb(37, 59, 110)
        let uniformDark = srgb(22, 36, 72)
        let skin = srgb(252, 202, 156)

        // Ground shadow
        ctx.setFillColor(srgb(0, 0, 0, 0.30))
        ctx.fillEllipse(in: CGRect(x: -54, y: -10, width: 108, height: 22))

        // Legs kicked off balance
        let legs = CGMutablePath()
        legs.move(to: CGPoint(x: -24, y: -96))
        legs.addLine(to: CGPoint(x: -56, y: -14))
        legs.addLine(to: CGPoint(x: -28, y: -8))
        legs.addLine(to: CGPoint(x: 0, y: -68))
        legs.addLine(to: CGPoint(x: 24, y: -12))
        legs.addLine(to: CGPoint(x: 52, y: -18))
        legs.addLine(to: CGPoint(x: 26, y: -96))
        legs.closeSubpath()
        fillAndStroke(in: ctx, path: legs, fill: uniformDark, stroke: ink, lineWidth: 3.4)

        // Police torso & utility belt
        let torso = CGMutablePath()
        torso.addRoundedRect(in: CGRect(x: -34, y: -188, width: 68, height: 96), cornerWidth: 16, cornerHeight: 16)
        fillAndStroke(in: ctx, path: torso, fill: uniform, stroke: ink, lineWidth: 3.6)

        ctx.setFillColor(srgb(24, 24, 28))
        ctx.fill(CGRect(x: -34, y: -110, width: 68, height: 14))
        ctx.setFillColor(srgb(242, 206, 92))
        ctx.fill(CGRect(x: -8, y: -110, width: 16, height: 14))
        ctx.fillEllipse(in: CGRect(x: -20, y: -170, width: 14, height: 18)) // badge

        // Flailing arms
        let armL = CGMutablePath()
        armL.addRoundedRect(in: CGRect(x: -74, y: -194, width: 46, height: 22), cornerWidth: 10, cornerHeight: 10)
        fillAndStroke(in: ctx, path: armL, fill: uniform, stroke: ink, lineWidth: 3.2)
        let armR = CGMutablePath()
        armR.addRoundedRect(in: CGRect(x: 28, y: -198, width: 48, height: 22), cornerWidth: 10, cornerHeight: 10)
        fillAndStroke(in: ctx, path: armR, fill: uniform, stroke: ink, lineWidth: 3.2)

        // Shocked cop head & flying peaked police cap
        let head = CGMutablePath()
        head.addEllipse(in: CGRect(x: -28, y: -252, width: 56, height: 64))
        fillAndStroke(in: ctx, path: head, fill: skin, stroke: ink, lineWidth: 3.4)

        // Bulging shocked eyes & open yelling mouth
        let e1 = CGMutablePath()
        e1.addEllipse(in: CGRect(x: -22, y: -232, width: 18, height: 18))
        fillAndStroke(in: ctx, path: e1, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.2)
        let e2 = CGMutablePath()
        e2.addEllipse(in: CGRect(x: -2, y: -232, width: 18, height: 18))
        fillAndStroke(in: ctx, path: e2, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.2)
        ctx.setFillColor(ink)
        ctx.fillEllipse(in: CGRect(x: -15, y: -225, width: 5, height: 5))
        ctx.fillEllipse(in: CGRect(x: 5, y: -225, width: 5, height: 5))
        ctx.fillEllipse(in: CGRect(x: -14, y: -208, width: 22, height: 16))

        // Knocked-loose police peaked cap above head
        let cap = CGMutablePath()
        cap.move(to: CGPoint(x: -32, y: -264))
        cap.addLine(to: CGPoint(x: -22, y: -292))
        cap.addLine(to: CGPoint(x: 34, y: -286))
        cap.addLine(to: CGPoint(x: 28, y: -258))
        cap.closeSubpath()
        fillAndStroke(in: ctx, path: cap, fill: uniformDark, stroke: ink, lineWidth: 3.0)
        ctx.setFillColor(srgb(243, 212, 98))
        ctx.fillEllipse(in: CGRect(x: -2, y: -282, width: 12, height: 14))

        // Flying nightstick baton
        ctx.saveGState()
        ctx.translateBy(x: -64, y: -244)
        ctx.rotate(by: -0.65)
        let baton = CGMutablePath()
        baton.addRoundedRect(in: CGRect(x: -6, y: -32, width: 12, height: 64), cornerWidth: 5, cornerHeight: 5)
        fillAndStroke(in: ctx, path: baton, fill: srgb(32, 32, 38), stroke: ink, lineWidth: 2.8)
        ctx.restoreGState()
    }

    private static func drawRecoilingRiotOfficer(in ctx: CGContext, footPos: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: footPos.x, y: footPos.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: 0.16)

        let ink = srgb(12, 12, 16)
        let armor = srgb(38, 44, 58)
        let visor = srgb(132, 206, 242, 0.88)

        ctx.setFillColor(srgb(0, 0, 0, 0.28))
        ctx.fillEllipse(in: CGRect(x: -50, y: -10, width: 100, height: 20))

        let body = CGMutablePath()
        body.addRoundedRect(in: CGRect(x: -36, y: -182, width: 72, height: 170), cornerWidth: 18, cornerHeight: 18)
        fillAndStroke(in: ctx, path: body, fill: armor, stroke: ink, lineWidth: 3.6)

        let helmet = CGMutablePath()
        helmet.addEllipse(in: CGRect(x: -32, y: -246, width: 64, height: 66))
        fillAndStroke(in: ctx, path: helmet, fill: srgb(26, 30, 42), stroke: ink, lineWidth: 3.6)

        let visorPath = CGMutablePath()
        visorPath.addRoundedRect(in: CGRect(x: -28, y: -228, width: 42, height: 26), cornerWidth: 8, cornerHeight: 8)
        fillAndStroke(in: ctx, path: visorPath, fill: visor, stroke: ink, lineWidth: 2.6)
    }

    private static func drawAirbornePunk(in ctx: CGContext, center: CGPoint, scale: CGFloat, rotation: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: rotation)

        let ink = srgb(12, 12, 16)
        let yellowShirt = srgb(244, 202, 48)
        let skin = srgb(255, 210, 158)
        let shorts = srgb(58, 96, 158)

        let shortsPath = CGMutablePath()
        shortsPath.addRoundedRect(in: CGRect(x: -24, y: 18, width: 48, height: 38), cornerWidth: 8, cornerHeight: 8)
        fillAndStroke(in: ctx, path: shortsPath, fill: shorts, stroke: ink, lineWidth: 3.2)

        let shirt = CGMutablePath()
        shirt.addRoundedRect(in: CGRect(x: -28, y: -38, width: 56, height: 62), cornerWidth: 12, cornerHeight: 12)
        fillAndStroke(in: ctx, path: shirt, fill: yellowShirt, stroke: ink, lineWidth: 3.2)

        // Spiky Bart-style punk head
        let head = CGMutablePath()
        head.move(to: CGPoint(x: -22, y: -36))
        head.addLine(to: CGPoint(x: -26, y: -86))
        for sx in stride(from: CGFloat(-22), through: CGFloat(22), by: CGFloat(11)) {
            head.addLine(to: CGPoint(x: sx + 5, y: -98))
            head.addLine(to: CGPoint(x: sx + 11, y: -86))
        }
        head.addLine(to: CGPoint(x: 22, y: -36))
        head.closeSubpath()
        fillAndStroke(in: ctx, path: head, fill: skin, stroke: ink, lineWidth: 3.2)

        let eye = CGMutablePath()
        eye.addEllipse(in: CGRect(x: -16, y: -72, width: 16, height: 16))
        fillAndStroke(in: ctx, path: eye, fill: srgb(255, 255, 255), stroke: ink, lineWidth: 2.0)
        ctx.setFillColor(ink)
        ctx.fillEllipse(in: CGRect(x: -10, y: -66, width: 4, height: 4))
    }

    private static func drawCityDumpTruck(
        in ctx: CGContext,
        origin: CGPoint,
        scale: CGFloat,
        facingLeft: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: facingLeft ? scale : -scale, y: scale)

        let ink = srgb(14, 14, 18)
        let hopperGreen = srgb(119, 166, 0)
        let hopperDark = srgb(84, 120, 0)
        let cabSilver = srgb(172, 178, 186)
        let cabShade = srgb(122, 128, 138)
        let glass = srgb(138, 204, 236)

        // Ground shadow
        ctx.setFillColor(srgb(0, 0, 0, 0.38))
        ctx.fillEllipse(in: CGRect(x: -12, y: 206, width: 396, height: 34))

        // Billowing dark comic exhaust & engine damage smoke puffs
        for (sx, sy, sr) in [(CGFloat(132), CGFloat(-18), CGFloat(32)), (CGFloat(172), CGFloat(-38), CGFloat(42)), (CGFloat(222), CGFloat(-52), CGFloat(36))] {
            let puff = CGMutablePath()
            puff.addEllipse(in: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 1.6))
            fillAndStroke(in: ctx, path: puff, fill: srgb(58, 60, 68, 0.86), stroke: ink, lineWidth: 2.8)
        }

        // Giant lime-olive ribbed garbage hopper bed (#77A600)
        let hopper = CGMutablePath()
        hopper.move(to: CGPoint(x: 118, y: 26))
        hopper.addLine(to: CGPoint(x: 368, y: 8))
        hopper.addLine(to: CGPoint(x: 382, y: 176))
        hopper.addLine(to: CGPoint(x: 118, y: 176))
        hopper.closeSubpath()
        fillAndStroke(in: ctx, path: hopper, fill: hopperGreen, stroke: ink, lineWidth: 4.2)

        // Hopper ribs & lower bevel shadow
        ctx.saveGState()
        ctx.addPath(hopper)
        ctx.clip()
        ctx.setFillColor(hopperDark)
        ctx.fill(CGRect(x: 118, y: 132, width: 268, height: 48))
        for rx in stride(from: CGFloat(158), through: CGFloat(338), by: CGFloat(44)) {
            let rib = CGRect(x: rx, y: 18, width: 14, height: 154)
            ctx.fill(rib)
            ctx.setStrokeColor(ink)
            ctx.setLineWidth(2.4)
            ctx.stroke(rib)
        }
        ctx.restoreGState()

        // Metallic silver cab (#A9A9A9)
        let cab = CGMutablePath()
        cab.move(to: CGPoint(x: 8, y: 112))
        cab.addLine(to: CGPoint(x: 34, y: 44))
        cab.addLine(to: CGPoint(x: 124, y: 44))
        cab.addLine(to: CGPoint(x: 124, y: 180))
        cab.addLine(to: CGPoint(x: 4, y: 180))
        cab.closeSubpath()
        fillAndStroke(in: ctx, path: cab, fill: cabSilver, stroke: ink, lineWidth: 4.2)

        ctx.saveGState()
        ctx.addPath(cab)
        ctx.clip()
        ctx.setFillColor(cabShade)
        ctx.fill(CGRect(x: 4, y: 142, width: 124, height: 40))
        ctx.restoreGState()

        // Windshield + panicked garbageman driver silhouette + crack lines
        let win = CGMutablePath()
        win.move(to: CGPoint(x: 24, y: 108))
        win.addLine(to: CGPoint(x: 44, y: 56))
        win.addLine(to: CGPoint(x: 108, y: 56))
        win.addLine(to: CGPoint(x: 108, y: 108))
        win.closeSubpath()
        fillAndStroke(in: ctx, path: win, fill: glass, stroke: ink, lineWidth: 3.0)

        // Panicked driver inside cab
        ctx.setFillColor(srgb(238, 128, 32)) // orange safety vest
        ctx.fillEllipse(in: CGRect(x: 56, y: 88, width: 34, height: 22))
        ctx.setFillColor(srgb(252, 204, 156))
        ctx.fillEllipse(in: CGRect(x: 60, y: 64, width: 26, height: 28))
        ctx.setFillColor(srgb(255, 255, 255))
        ctx.fillEllipse(in: CGRect(x: 62, y: 70, width: 10, height: 10))
        ctx.setFillColor(ink)
        ctx.fillEllipse(in: CGRect(x: 65, y: 73, width: 4, height: 4))

        // Blazing yellow headlight & heavy chrome bumper
        let bumper = CGMutablePath()
        bumper.addRoundedRect(in: CGRect(x: -10, y: 156, width: 48, height: 28), cornerWidth: 6, cornerHeight: 6)
        fillAndStroke(in: ctx, path: bumper, fill: srgb(76, 82, 92), stroke: ink, lineWidth: 3.2)

        let lamp = CGMutablePath()
        lamp.addEllipse(in: CGRect(x: 2, y: 124, width: 22, height: 26))
        fillAndStroke(in: ctx, path: lamp, fill: srgb(255, 242, 118), stroke: ink, lineWidth: 2.8)

        // Heavy rolling black tires
        for wx in [CGFloat(66), CGFloat(254), CGFloat(332)] {
            let tire = CGMutablePath()
            tire.addEllipse(in: CGRect(x: wx - 38, y: 148, width: 76, height: 76))
            fillAndStroke(in: ctx, path: tire, fill: srgb(26, 28, 34), stroke: ink, lineWidth: 4.0)
            let rim = CGMutablePath()
            rim.addEllipse(in: CGRect(x: wx - 18, y: 168, width: 36, height: 36))
            fillAndStroke(in: ctx, path: rim, fill: cabSilver, stroke: ink, lineWidth: 2.6)
        }
    }

    private static func drawTrashCan(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat,
        rotation: CGFloat,
        detachedLid: Bool,
        strokeBoost: CGFloat
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: rotation)

        let ink = srgb(12, 12, 16)
        let steel = srgb(144, 152, 164)
        let steelLight = srgb(192, 200, 212)
        let steelDark = srgb(94, 102, 114)
        let lw = 4.6 * strokeBoost

        // Side handles
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw * 0.9)
        ctx.strokeEllipse(in: CGRect(x: -58, y: -26, width: 18, height: 28))
        ctx.strokeEllipse(in: CGRect(x: 40, y: -26, width: 18, height: 28))

        // Tapered galvanized cylinder body
        let can = CGMutablePath()
        can.move(to: CGPoint(x: -46, y: -48))
        can.addLine(to: CGPoint(x: 46, y: -48))
        can.addLine(to: CGPoint(x: 38, y: 56))
        can.addQuadCurve(to: CGPoint(x: -38, y: 56), control: CGPoint(x: 0, y: 68))
        can.closeSubpath()
        fillAndStroke(in: ctx, path: can, fill: steel, stroke: ink, lineWidth: lw)

        ctx.saveGState()
        ctx.addPath(can)
        ctx.clip()
        ctx.setFillColor(steelLight)
        ctx.fill(CGRect(x: -34, y: -50, width: 22, height: 118))
        ctx.setFillColor(steelDark)
        ctx.fill(CGRect(x: 16, y: -50, width: 32, height: 118))
        ctx.restoreGState()

        // Vertical corrugated ribs
        ctx.saveGState()
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(lw * 0.55)
        ctx.setLineCap(.round)
        for rx in [CGFloat(-24), CGFloat(0), CGFloat(24)] {
            ctx.move(to: CGPoint(x: rx, y: -34))
            ctx.addLine(to: CGPoint(x: rx * 0.86, y: 46))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // Trash can rim / flying lid
        let lidOffset = detachedLid ? CGPoint(x: -18, y: -74) : CGPoint(x: 0, y: -54)
        ctx.saveGState()
        ctx.translateBy(x: lidOffset.x, y: lidOffset.y)
        if detachedLid { ctx.rotate(by: -0.36) }
        let lid = CGMutablePath()
        lid.addRoundedRect(in: CGRect(x: -52, y: -10, width: 104, height: 20), cornerWidth: 8, cornerHeight: 8)
        fillAndStroke(in: ctx, path: lid, fill: steelLight, stroke: ink, lineWidth: lw * 0.9)
        let handle = CGMutablePath()
        handle.addRoundedRect(in: CGRect(x: -14, y: -20, width: 28, height: 12), cornerWidth: 4, cornerHeight: 4)
        fillAndStroke(in: ctx, path: handle, fill: steelDark, stroke: ink, lineWidth: lw * 0.75)
        ctx.restoreGState()
    }

    private static func drawGlassBottle(
        in ctx: CGContext,
        center: CGPoint,
        scale: CGFloat,
        rotation: CGFloat,
        shattering: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: rotation)

        let ink = srgb(12, 14, 12)
        let bottleGreen = srgb(38, 142, 68)
        let glassHighlight = srgb(138, 226, 158)

        let bottle = CGMutablePath()
        bottle.move(to: CGPoint(x: -6, y: -36))
        bottle.addLine(to: CGPoint(x: 6, y: -36))
        bottle.addLine(to: CGPoint(x: 8, y: -14))
        bottle.addQuadCurve(to: CGPoint(x: 16, y: 2), control: CGPoint(x: 16, y: -6))
        bottle.addLine(to: CGPoint(x: 16, y: 34))
        bottle.addLine(to: CGPoint(x: -16, y: 34))
        bottle.addLine(to: CGPoint(x: -16, y: 2))
        bottle.addQuadCurve(to: CGPoint(x: -8, y: -14), control: CGPoint(x: -16, y: -6))
        bottle.closeSubpath()
        fillAndStroke(in: ctx, path: bottle, fill: bottleGreen, stroke: ink, lineWidth: 3.0)

        // Tan paper label & specular glint
        ctx.setFillColor(srgb(236, 206, 138))
        ctx.fill(CGRect(x: -14, y: 6, width: 28, height: 16))
        ctx.setFillColor(glassHighlight)
        ctx.fill(CGRect(x: -11, y: -8, width: 4, height: 36))

        if shattering {
            for (sx, sy) in [(CGFloat(26), CGFloat(-18)), (CGFloat(-28), CGFloat(14)), (CGFloat(24), CGFloat(24))] {
                let shard = CGMutablePath()
                shard.move(to: CGPoint(x: sx, y: sy))
                shard.addLine(to: CGPoint(x: sx + 10, y: sy - 6))
                shard.addLine(to: CGPoint(x: sx + 4, y: sy + 8))
                shard.closeSubpath()
                fillAndStroke(in: ctx, path: shard, fill: glassHighlight, stroke: ink, lineWidth: 2.0)
            }
        }
    }

    // MARK: - Backdrop Environments (CoverArt & HeroBanner)

    private static func drawCoverStreetEnvironment(in ctx: CGContext) {
        let ink = srgb(16, 14, 18)

        // Distant silhouette skyline buildings
        ctx.setFillColor(srgb(42, 18, 18))
        for (bx, by, bw, bh) in [
            (CGFloat(0), CGFloat(330), CGFloat(110), CGFloat(210)),
            (CGFloat(98), CGFloat(296), CGFloat(126), CGFloat(244)),
            (CGFloat(214), CGFloat(344), CGFloat(118), CGFloat(196)),
            (CGFloat(456), CGFloat(308), CGFloat(144), CGFloat(232))
        ] {
            ctx.fill(CGRect(x: bx, y: by, width: bw, height: bh))
        }

        // Brick alley wall band (y = 392..516)
        let wallRect = CGRect(x: 0, y: 396, width: 600, height: 122)
        ctx.setFillColor(srgb(112, 68, 56))
        ctx.fill(wallRect)
        drawBrickWallHints(in: ctx, origin: CGPoint(x: 12, y: 408), rows: 3, cols: 9, brickSize: CGSize(width: 62, height: 26), alpha: 0.34)

        ctx.setStrokeColor(ink)
        ctx.setLineWidth(4.0)
        ctx.move(to: CGPoint(x: 0, y: 396))
        ctx.addLine(to: CGPoint(x: 600, y: 396))
        ctx.move(to: CGPoint(x: 0, y: 518))
        ctx.addLine(to: CGPoint(x: 600, y: 518))
        ctx.strokePath()

        // Tilted green wooden "CITY DUMP" style sign post on left
        ctx.saveGState()
        ctx.translateBy(x: 78, y: 428)
        ctx.rotate(by: -0.08)
        ctx.setFillColor(srgb(112, 74, 38))
        ctx.fill(CGRect(x: -6, y: 0, width: 12, height: 92))
        let sign = CGMutablePath()
        sign.addRoundedRect(in: CGRect(x: -54, y: -32, width: 108, height: 48), cornerWidth: 6, cornerHeight: 6)
        fillAndStroke(in: ctx, path: sign, fill: srgb(42, 126, 66), stroke: ink, lineWidth: 3.2)
        ctx.setFillColor(srgb(242, 236, 212))
        ctx.fill(CGRect(x: -38, y: -18, width: 76, height: 7))
        ctx.fill(CGRect(x: -30, y: -4, width: 60, height: 7))
        ctx.restoreGState()

        // 2.5D Sidewalk curb + cracked slate-grey street (y = 518..800)
        ctx.setFillColor(srgb(138, 144, 156))
        ctx.fill(CGRect(x: 0, y: 518, width: 600, height: 32))
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 550, width: 600, height: 250),
            colors: [
                srgb(96, 102, 118),
                srgb(70, 76, 90),
                srgb(48, 52, 64)
            ],
            locations: [0.0, 0.55, 1.0],
            start: CGPoint(x: 300, y: 550),
            end: CGPoint(x: 300, y: 800)
        )

        ctx.setStrokeColor(ink)
        ctx.setLineWidth(3.5)
        ctx.move(to: CGPoint(x: 0, y: 550))
        ctx.addLine(to: CGPoint(x: 600, y: 550))
        ctx.strokePath()

        // Yellow dashed street divider
        ctx.setFillColor(srgb(232, 188, 62, 0.72))
        for dx in stride(from: CGFloat(24), through: CGFloat(560), by: CGFloat(96)) {
            ctx.fill(CGRect(x: dx, y: 668, width: 54, height: 9))
        }
    }

    private static func drawHeroPanoramicBackdrop(in ctx: CGContext, width: CGFloat, height: CGFloat) {
        let ink = srgb(16, 14, 18)

        // Dusk crimson-to-golden-amber sky (0..380)
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: width, height: 390),
            colors: [
                srgb(43, 18, 12),
                srgb(122, 12, 0),
                srgb(171, 21, 0),
                srgb(224, 138, 52)
            ],
            locations: [0.0, 0.34, 0.68, 1.0],
            start: CGPoint(x: width * 0.5, y: 0),
            end: CGPoint(x: width * 0.5, y: 390)
        )

        // Dynamic radial action rays centered behind Hobo's punch
        drawStarburstRays(
            in: ctx,
            center: CGPoint(x: 780, y: 370),
            innerRadius: 60,
            outerRadius: 960,
            rayCount: 22,
            primaryColor: srgb(242, 152, 46, 0.22),
            secondaryColor: srgb(255, 232, 132, 0.14)
        )

        // Distant city silhouette skyline across 1600px
        ctx.setFillColor(srgb(52, 22, 22))
        let buildings: [(CGFloat, CGFloat, CGFloat)] = [
            (0, 175, 160), (150, 135, 140), (280, 195, 130), (400, 148, 170),
            (560, 182, 150), (700, 160, 160), (850, 128, 180), (1020, 172, 150),
            (1160, 145, 190), (1340, 168, 140), (1470, 138, 150)
        ]
        for (bx, by, bw) in buildings {
            ctx.fill(CGRect(x: bx, y: by, width: bw, height: 390 - by))
            // Warm lit apartment windows (pure geometric squares, zero text)
            ctx.setFillColor(srgb(236, 186, 86, 0.34))
            for wy in stride(from: by + 24, through: 320, by: 36) {
                for wx in stride(from: bx + 22, through: bx + bw - 34, by: 34) {
                    ctx.fill(CGRect(x: wx, y: wy, width: 14, height: 18))
                }
            }
            ctx.setFillColor(srgb(52, 22, 22))
        }

        // Left landfill mound & cardboard sleeping boxes (Section 1 nod, zero text)
        let mound = CGMutablePath()
        mound.move(to: CGPoint(x: -20, y: 396))
        mound.addQuadCurve(to: CGPoint(x: 340, y: 396), control: CGPoint(x: 130, y: 274))
        mound.closeSubpath()
        fillAndStroke(in: ctx, path: mound, fill: srgb(122, 104, 66), stroke: ink, lineWidth: 3.6)

        for (cx, cy, cw, ch, rot) in [
            (CGFloat(84), CGFloat(366), CGFloat(78), CGFloat(46), CGFloat(-0.08)),
            (CGFloat(158), CGFloat(374), CGFloat(66), CGFloat(40), CGFloat(0.10))
        ] {
            ctx.saveGState()
            ctx.translateBy(x: cx, y: cy)
            ctx.rotate(by: rot)
            let box = CGMutablePath()
            box.addRect(CGRect(x: -cw / 2, y: -ch / 2, width: cw, height: ch))
            fillAndStroke(in: ctx, path: box, fill: srgb(168, 124, 68), stroke: ink, lineWidth: 3.0)
            ctx.restoreGState()
        }

        // Center brick alley wall + park greenery trees + right truck-yard chain-link fence
        let brickRect = CGRect(x: 310, y: 256, width: 520, height: 140)
        fillAndStroke(
            in: ctx,
            path: CGPath(rect: brickRect, transform: nil),
            fill: srgb(126, 72, 58),
            stroke: ink,
            lineWidth: 3.8
        )
        drawBrickWallHints(in: ctx, origin: CGPoint(x: 332, y: 272), rows: 4, cols: 7, brickSize: CGSize(width: 66, height: 26), alpha: 0.32)

        // Park trees cluster (Section 2 Stoner Park nod)
        for tx in [CGFloat(865), CGFloat(955), CGFloat(1045)] {
            ctx.setFillColor(srgb(92, 58, 34))
            ctx.fill(CGRect(x: tx - 10, y: 308, width: 20, height: 88))
            let canopy = CGMutablePath()
            canopy.addEllipse(in: CGRect(x: tx - 56, y: 222, width: 112, height: 98))
            fillAndStroke(in: ctx, path: canopy, fill: srgb(44, 132, 68), stroke: ink, lineWidth: 3.4)
        }

        // Right industrial chain-link fence (Section 4 Truck Yard)
        let fenceRect = CGRect(x: 1100, y: 248, width: 500, height: 148)
        ctx.saveGState()
        ctx.setFillColor(srgb(74, 80, 94, 0.55))
        ctx.fill(fenceRect)
        ctx.setStrokeColor(srgb(168, 176, 188, 0.42))
        ctx.setLineWidth(1.6)
        for fx in stride(from: CGFloat(1100), through: CGFloat(1620), by: CGFloat(28)) {
            ctx.move(to: CGPoint(x: fx, y: 248))
            ctx.addLine(to: CGPoint(x: fx - 44, y: 396))
            ctx.move(to: CGPoint(x: fx - 44, y: 248))
            ctx.addLine(to: CGPoint(x: fx, y: 396))
        }
        ctx.strokePath()
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(4.0)
        ctx.stroke(fenceRect)
        ctx.restoreGState()

        // Sidewalk & wide 2.5D cracked asphalt street (y = 396..680)
        ctx.setFillColor(srgb(144, 150, 164))
        ctx.fill(CGRect(x: 0, y: 396, width: width, height: 34))
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 430, width: width, height: 250),
            colors: [
                srgb(106, 114, 133),
                srgb(78, 84, 100),
                srgb(52, 56, 68)
            ],
            locations: [0.0, 0.58, 1.0],
            start: CGPoint(x: width * 0.5, y: 430),
            end: CGPoint(x: width * 0.5, y: 680)
        )

        ctx.setStrokeColor(ink)
        ctx.setLineWidth(3.8)
        ctx.move(to: CGPoint(x: 0, y: 396))
        ctx.addLine(to: CGPoint(x: width, y: 396))
        ctx.move(to: CGPoint(x: 0, y: 430))
        ctx.addLine(to: CGPoint(x: width, y: 430))
        ctx.strokePath()

        // Street center dashes
        ctx.setFillColor(srgb(236, 192, 68, 0.72))
        for dx in stride(from: CGFloat(40), through: width - 60, by: CGFloat(128)) {
            ctx.fill(CGRect(x: dx, y: 548, width: 72, height: 10))
        }
    }

    // MARK: - Hand-Crafted Vector Comic Typography (CoverArt Only — Zero Font/Thread Risk)

    private static func drawHoboComicLogo(
        in ctx: CGContext,
        origin: CGPoint,
        width: CGFloat,
        height: CGFloat
    ) {
        let logoPath = CGMutablePath()
        let letterW = width * 0.225
        let gap = (width - letterW * 4.0) / 3.0
        let shear: CGFloat = -0.10

        func tx(_ lx: CGFloat, _ ly: CGFloat, boxX: CGFloat) -> CGPoint {
            let px = boxX + lx * letterW + (1.0 - ly) * height * (-shear) * 0.45
            let py = origin.y + ly * height
            return CGPoint(x: px, y: py)
        }

        // 'H'
        let x0 = origin.x
        let hPoly: [(CGFloat, CGFloat)] = [
            (0.02, 0.04), (0.34, 0.02), (0.34, 0.38), (0.66, 0.38),
            (0.66, 0.02), (0.98, 0.04), (0.96, 0.98), (0.64, 0.98),
            (0.64, 0.62), (0.34, 0.62), (0.34, 0.98), (0.02, 0.96)
        ]
        logoPath.move(to: tx(hPoly[0].0, hPoly[0].1, boxX: x0))
        for p in hPoly.dropFirst() { logoPath.addLine(to: tx(p.0, p.1, boxX: x0)) }
        logoPath.closeSubpath()

        // First 'O' (outer + inner hole via even-odd fill)
        func appendComicO(boxX: CGFloat) {
            let outer = CGMutablePath()
            outer.addRoundedRect(
                in: CGRect(x: boxX + 2, y: origin.y + 3, width: letterW - 4, height: height - 6),
                cornerWidth: letterW * 0.34,
                cornerHeight: height * 0.30
            )
            let hole = CGMutablePath()
            hole.addRoundedRect(
                in: CGRect(
                    x: boxX + letterW * 0.33,
                    y: origin.y + height * 0.28,
                    width: letterW * 0.34,
                    height: height * 0.44
                ),
                cornerWidth: letterW * 0.12,
                cornerHeight: height * 0.14
            )
            let m = CGAffineTransform(a: 1, b: 0, c: shear, d: 1, tx: -shear * (origin.y + height * 0.5), ty: 0)
            logoPath.addPath(outer, transform: m)
            logoPath.addPath(hole, transform: m)
        }

        appendComicO(boxX: origin.x + (letterW + gap) * 1.0)

        // 'B'
        let x2 = origin.x + (letterW + gap) * 2.0
        let mB = CGAffineTransform(a: 1, b: 0, c: shear, d: 1, tx: -shear * (origin.y + height * 0.5), ty: 0)
        let bOuter = CGMutablePath()
        bOuter.move(to: CGPoint(x: x2 + 4, y: origin.y + 4))
        bOuter.addLine(to: CGPoint(x: x2 + letterW * 0.72, y: origin.y + 4))
        bOuter.addQuadCurve(
            to: CGPoint(x: x2 + letterW * 0.76, y: origin.y + height * 0.48),
            control: CGPoint(x: x2 + letterW * 1.02, y: origin.y + height * 0.22)
        )
        bOuter.addQuadCurve(
            to: CGPoint(x: x2 + letterW * 0.74, y: origin.y + height - 4),
            control: CGPoint(x: x2 + letterW * 1.05, y: origin.y + height * 0.76)
        )
        bOuter.addLine(to: CGPoint(x: x2 + 4, y: origin.y + height - 4))
        bOuter.closeSubpath()
        logoPath.addPath(bOuter, transform: mB)

        let bHoleTop = CGMutablePath()
        bHoleTop.addRoundedRect(
            in: CGRect(x: x2 + letterW * 0.34, y: origin.y + height * 0.21, width: letterW * 0.30, height: height * 0.19),
            cornerWidth: 8,
            cornerHeight: 8
        )
        let bHoleBot = CGMutablePath()
        bHoleBot.addRoundedRect(
            in: CGRect(x: x2 + letterW * 0.34, y: origin.y + height * 0.58, width: letterW * 0.32, height: height * 0.21),
            cornerWidth: 8,
            cornerHeight: 8
        )
        logoPath.addPath(bHoleTop, transform: mB)
        logoPath.addPath(bHoleBot, transform: mB)

        // Second 'O'
        appendComicO(boxX: origin.x + (letterW + gap) * 3.0)

        // 1. 3D block shadow extrusion
        ctx.saveGState()
        ctx.translateBy(x: 7, y: 9)
        ctx.addPath(logoPath)
        ctx.setFillColor(srgb(36, 4, 0, 0.92))
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()

        // 2. Heavy maroon + black comic outline
        ctx.saveGState()
        ctx.addPath(logoPath)
        ctx.setStrokeColor(srgb(12, 6, 6))
        ctx.setLineWidth(12.0)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.addPath(logoPath)
        ctx.setStrokeColor(srgb(122, 12, 0))
        ctx.setLineWidth(6.5)
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Authentic Title_Screen amber-to-pale-gold vertical gradient fill
        ctx.saveGState()
        ctx.addPath(logoPath)
        ctx.clip(using: .evenOdd)
        drawLinearGradient(
            in: ctx,
            rect: CGRect(x: origin.x - 20, y: origin.y, width: width + 40, height: height),
            colors: [
                srgb(208, 120, 40),
                srgb(234, 178, 88),
                srgb(248, 236, 148),
                srgb(219, 135, 49)
            ],
            locations: [0.0, 0.42, 0.78, 1.0],
            start: CGPoint(x: origin.x + width * 0.5, y: origin.y),
            end: CGPoint(x: origin.x + width * 0.5, y: origin.y + height)
        )
        ctx.restoreGState()
    }

    private static func drawBrawlSubBanner(in ctx: CGContext, center: CGPoint, width: CGFloat, height: CGFloat) {
        let rect = CGRect(x: center.x - width * 0.5, y: center.y - height * 0.5, width: width, height: height)
        let pill = CGMutablePath()
        pill.addRoundedRect(in: rect, cornerWidth: 10, cornerHeight: 10)
        fillAndStroke(in: ctx, path: pill, fill: srgb(34, 8, 6, 0.92), stroke: srgb(243, 232, 145), lineWidth: 2.6)

        // Crisp vector block letters "BRAWL" centered inside plaque
        ctx.saveGState()
        ctx.setStrokeColor(srgb(243, 232, 145))
        ctx.setLineWidth(3.4)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let totalW: CGFloat = 132
        let sx = center.x - totalW * 0.5
        let top = center.y - 8
        let mid = center.y
        let bot = center.y + 8

        // B
        ctx.move(to: CGPoint(x: sx, y: top)); ctx.addLine(to: CGPoint(x: sx, y: bot))
        ctx.move(to: CGPoint(x: sx, y: top)); ctx.addLine(to: CGPoint(x: sx + 14, y: top)); ctx.addLine(to: CGPoint(x: sx + 16, y: mid - 2)); ctx.addLine(to: CGPoint(x: sx, y: mid))
        ctx.addLine(to: CGPoint(x: sx + 17, y: mid + 2)); ctx.addLine(to: CGPoint(x: sx + 15, y: bot)); ctx.addLine(to: CGPoint(x: sx, y: bot))

        // R
        let rx = sx + 28
        ctx.move(to: CGPoint(x: rx, y: bot)); ctx.addLine(to: CGPoint(x: rx, y: top)); ctx.addLine(to: CGPoint(x: rx + 15, y: top)); ctx.addLine(to: CGPoint(x: rx + 15, y: mid)); ctx.addLine(to: CGPoint(x: rx, y: mid))
        ctx.move(to: CGPoint(x: rx + 8, y: mid)); ctx.addLine(to: CGPoint(x: rx + 16, y: bot))

        // A
        let ax = sx + 56
        ctx.move(to: CGPoint(x: ax, y: bot)); ctx.addLine(to: CGPoint(x: ax + 9, y: top)); ctx.addLine(to: CGPoint(x: ax + 18, y: bot))
        ctx.move(to: CGPoint(x: ax + 3, y: mid + 2)); ctx.addLine(to: CGPoint(x: ax + 15, y: mid + 2))

        // W
        let wx = sx + 84
        ctx.move(to: CGPoint(x: wx, y: top)); ctx.addLine(to: CGPoint(x: wx + 5, y: bot)); ctx.addLine(to: CGPoint(x: wx + 11, y: mid)); ctx.addLine(to: CGPoint(x: wx + 17, y: bot)); ctx.addLine(to: CGPoint(x: wx + 22, y: top))

        // L
        let lx = sx + 116
        ctx.move(to: CGPoint(x: lx, y: top)); ctx.addLine(to: CGPoint(x: lx, y: bot)); ctx.addLine(to: CGPoint(x: lx + 15, y: bot))

        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawPowVectorCallout(in ctx: CGContext, center: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: -0.14)

        for pass in 0..<2 {
            ctx.setStrokeColor(pass == 0 ? srgb(16, 8, 6) : srgb(186, 22, 0))
            ctx.setLineWidth(pass == 0 ? 8.5 : 4.2)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            // P
            ctx.move(to: CGPoint(x: -42, y: 14)); ctx.addLine(to: CGPoint(x: -42, y: -14)); ctx.addLine(to: CGPoint(x: -26, y: -14)); ctx.addLine(to: CGPoint(x: -26, y: 0)); ctx.addLine(to: CGPoint(x: -42, y: 0))
            // O
            ctx.addEllipse(in: CGRect(x: -16, y: -14, width: 22, height: 28))
            // W
            ctx.move(to: CGPoint(x: 14, y: -14)); ctx.addLine(to: CGPoint(x: 19, y: 14)); ctx.addLine(to: CGPoint(x: 26, y: -2)); ctx.addLine(to: CGPoint(x: 33, y: 14)); ctx.addLine(to: CGPoint(x: 38, y: -14))
            // !
            ctx.move(to: CGPoint(x: 48, y: -14)); ctx.addLine(to: CGPoint(x: 48, y: 4))
            ctx.move(to: CGPoint(x: 48, y: 13)); ctx.addLine(to: CGPoint(x: 48, y: 14))
            ctx.strokePath()
        }
    }

    // MARK: - Comic FX, Starbursts, Squircle & Primitives

    private static func makeSquirclePath(in rect: CGRect, exponent: Double) -> CGPath {
        let path = CGMutablePath()
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5
        let steps = 160
        let power = 2.0 / exponent

        for i in 0..<steps {
            let theta = (Double(i) / Double(steps)) * Double.pi * 2.0
            let ct = cos(theta)
            let st = sin(theta)
            let sx: Double = ct >= 0 ? 1.0 : -1.0
            let sy: Double = st >= 0 ? 1.0 : -1.0
            let px = cx + rx * CGFloat(sx * pow(abs(ct), power))
            let py = cy + ry * CGFloat(sy * pow(abs(st), power))
            if i == 0 {
                path.move(to: CGPoint(x: px, y: py))
            } else {
                path.addLine(to: CGPoint(x: px, y: py))
            }
        }
        path.closeSubpath()
        return path
    }

    private static func drawStarburstRays(
        in ctx: CGContext,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        rayCount: Int,
        primaryColor: CGColor,
        secondaryColor: CGColor
    ) {
        guard rayCount > 0 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let step = (Double.pi * 2.0) / Double(rayCount)
        for i in 0..<rayCount {
            let a0 = Double(i) * step
            let a1 = a0 + step * 0.46
            let ray = CGMutablePath()
            ray.move(to: CGPoint(
                x: center.x + innerRadius * CGFloat(cos(a0)),
                y: center.y + innerRadius * CGFloat(sin(a0))
            ))
            ray.addLine(to: CGPoint(
                x: center.x + outerRadius * CGFloat(cos(a0)),
                y: center.y + outerRadius * CGFloat(sin(a0))
            ))
            ray.addLine(to: CGPoint(
                x: center.x + outerRadius * CGFloat(cos(a1)),
                y: center.y + outerRadius * CGFloat(sin(a1))
            ))
            ray.addLine(to: CGPoint(
                x: center.x + innerRadius * CGFloat(cos(a1)),
                y: center.y + innerRadius * CGFloat(sin(a1))
            ))
            ray.closeSubpath()
            ctx.addPath(ray)
            ctx.setFillColor((i % 2 == 0) ? primaryColor : secondaryColor)
            ctx.fillPath()
        }
    }

    private static func drawComicExplosionStar(
        in ctx: CGContext,
        center: CGPoint,
        outerRadius: CGFloat,
        innerRadius: CGFloat,
        points: Int,
        fillTop: CGColor,
        fillBottom: CGColor,
        strokeWidth: CGFloat
    ) {
        guard points >= 4 else { return }
        let path = CGMutablePath()
        let totalVerts = points * 2
        for i in 0..<totalVerts {
            let angle = (Double(i) / Double(totalVerts)) * Double.pi * 2.0 - Double.pi * 0.5
            let rad: CGFloat
            if i % 2 == 0 {
                let mod: CGFloat = (i % 4 == 0) ? 1.08 : 0.92
                rad = outerRadius * mod
            } else {
                rad = innerRadius
            }
            let pt = CGPoint(
                x: center.x + rad * CGFloat(cos(angle)),
                y: center.y + rad * CGFloat(sin(angle))
            )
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
        drawLinearGradient(
            in: ctx,
            rect: CGRect(
                x: center.x - outerRadius * 1.15,
                y: center.y - outerRadius * 1.15,
                width: outerRadius * 2.3,
                height: outerRadius * 2.3
            ),
            colors: [fillTop, fillBottom],
            locations: [0.0, 1.0],
            start: CGPoint(x: center.x, y: center.y - outerRadius),
            end: CGPoint(x: center.x, y: center.y + outerRadius)
        )
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(srgb(12, 10, 10))
        ctx.setLineWidth(strokeWidth)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawLightningBolt(
        in ctx: CGContext,
        origin: CGPoint,
        scale: CGFloat,
        angle: CGFloat,
        strokeBoost: CGFloat
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.rotate(by: angle)

        let bolt = CGMutablePath()
        bolt.move(to: CGPoint(x: 18, y: 0))
        bolt.addLine(to: CGPoint(x: -36, y: 92))
        bolt.addLine(to: CGPoint(x: 6, y: 92))
        bolt.addLine(to: CGPoint(x: -28, y: 188))
        bolt.addLine(to: CGPoint(x: 62, y: 74))
        bolt.addLine(to: CGPoint(x: 16, y: 74))
        bolt.addLine(to: CGPoint(x: 52, y: 0))
        bolt.closeSubpath()

        fillAndStroke(
            in: ctx,
            path: bolt,
            fill: srgb(255, 236, 112),
            stroke: srgb(12, 10, 10),
            lineWidth: 6.2 * strokeBoost
        )
    }

    private static func drawImpactShockwaveArcs(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.setStrokeColor(srgb(255, 240, 168, 0.72))
        ctx.setLineCap(.round)
        for (rMul, lw) in [(CGFloat(0.85), CGFloat(5.0)), (CGFloat(1.12), CGFloat(3.4))] {
            let r = radius * rMul
            ctx.setLineWidth(lw)
            ctx.move(to: CGPoint(x: center.x + r * 0.76, y: center.y - r * 0.64))
            ctx.addQuadCurve(
                to: CGPoint(x: center.x + r * 0.76, y: center.y + r * 0.64),
                control: CGPoint(x: center.x + r * 1.16, y: center.y)
            )
            ctx.strokePath()
        }
    }

    private static func drawGraffitiDrips(in ctx: CGContext, bounds: CGRect, color: CGColor) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setFillColor(color)

        let drips: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (154, bounds.minY, 16, 138),
            (196, bounds.minY, 11, 92),
            (812, bounds.minY, 18, 152),
            (858, bounds.minY, 12, 104),
            (888, bounds.minY, 14, 178)
        ]
        for (dx, dy, dw, dh) in drips {
            let p = CGMutablePath()
            p.addRoundedRect(in: CGRect(x: dx, y: dy, width: dw, height: dh), cornerWidth: dw * 0.5, cornerHeight: dw * 0.5)
            ctx.addPath(p)
            ctx.fillPath()
        }
    }

    private static func drawPosterLogoDrips(in ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setFillColor(srgb(78, 8, 0, 0.74))
        for (dx, dy, dw, dh) in [
            (CGFloat(82), CGFloat(146), CGFloat(11), CGFloat(78)),
            (CGFloat(106), CGFloat(146), CGFloat(8), CGFloat(52)),
            (CGFloat(224), CGFloat(148), CGFloat(10), CGFloat(68)),
            (CGFloat(366), CGFloat(148), CGFloat(12), CGFloat(84)),
            (CGFloat(498), CGFloat(146), CGFloat(10), CGFloat(64))
        ] {
            let drip = CGMutablePath()
            drip.addRoundedRect(in: CGRect(x: dx, y: dy, width: dw, height: dh), cornerWidth: dw * 0.5, cornerHeight: dw * 0.5)
            ctx.addPath(drip)
            ctx.fillPath()
        }
    }

    private static func drawBrickWallHints(
        in ctx: CGContext,
        origin: CGPoint,
        rows: Int,
        cols: Int,
        brickSize: CGSize,
        alpha: CGFloat
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.setStrokeColor(srgb(24, 10, 8, alpha))
        ctx.setLineWidth(2.4)
        for r in 0..<rows {
            let stagger: CGFloat = (r % 2 == 1) ? brickSize.width * 0.5 : 0
            for c in 0..<cols {
                let rect = CGRect(
                    x: origin.x + CGFloat(c) * (brickSize.width + 6) + stagger,
                    y: origin.y + CGFloat(r) * (brickSize.height + 6),
                    width: brickSize.width,
                    height: brickSize.height
                )
                ctx.stroke(rect)
            }
        }
    }

    // MARK: - Low-Level Safe CoreGraphics Helpers

    private static func srgb(_ r: Int, _ g: Int, _ b: Int, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(
            srgbRed: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: a
        )
    }

    private static func fillAndStroke(
        in ctx: CGContext,
        path: CGPath,
        fill: CGColor,
        stroke: CGColor,
        lineWidth: CGFloat
    ) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(lineWidth)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawLinearGradient(
        in ctx: CGContext,
        rect: CGRect,
        colors: [CGColor],
        locations: [CGFloat],
        start: CGPoint,
        end: CGPoint
    ) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let grad = CGGradient(
            colorsSpace: cs,
            colors: colors as CFArray,
            locations: locations
        ) else { return }

        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(grad, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    private static func drawRadialGradient(
        in ctx: CGContext,
        colors: [CGColor],
        locations: [CGFloat],
        startCenter: CGPoint,
        startRadius: CGFloat,
        endCenter: CGPoint,
        endRadius: CGFloat
    ) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let grad = CGGradient(
            colorsSpace: cs,
            colors: colors as CFArray,
            locations: locations
        ) else { return }

        ctx.saveGState()
        ctx.drawRadialGradient(
            grad,
            startCenter: startCenter,
            startRadius: startRadius,
            endCenter: endCenter,
            endRadius: endRadius,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
        ctx.restoreGState()
    }
}
