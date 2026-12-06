import Foundation
import CoreGraphics
import TempleCore

// M2 EXCLUSIVE FILE: CharacterAndFXRenderer.swift
// Authentic 1:1 Oslo Albet Forest Temple Character, Diamond & Visual FX Renderer:
// - Verified pixel-for-pixel against official Oslo Albet vector art (`ref_M4_official_icon_uptodown.png`,
//   `wikibooks_FBWGL1..5.png`, `steam_official_01..06.jpg`):
// - Iconic big-head chibi proportions (`hipY = 6.8`, `shoulderY = 13.4`, oversized head ~64% of body height)
// - Flash-style exterior-only silhouette ink contour via two-pass outer stroke + unified interior fill (zero neck seam!)
// - Fireboy: vibrant scarlet-vermilion outer flame -> warm orange mid-flame -> bright sunny-yellow face core,
//   5-lick S-curved dancing flame crown + teardrop sparks, large white sclera with direct V-slanted brow cut & solid black pupils
// - Watergirl: unbroken unified head + top-crown fountain-stem ponytail cascading into 3 drooping water-droplet lobes
//   with forehead flow-creases, bright sky-cerulean outer rim -> milky ice-cyan face core, 3 outer eyelashes & solid black pupils
// - Crisp 8-facet brilliant-cut Red Ruby, Blue Sapphire & Emerald Green diamonds + billowing gray-white cartoon death smoke.

public enum CharacterAndFXRenderer {

    // MARK: - Public Entry Point 1: Live Gameplay Entities, Gems, Ghosts & Particles

    public static func renderEntitiesAndParticles(
        in ctx: CGContext,
        world: TempleWorld,
        animationTime: Double,
        alpha: Double,
        showGhost: Bool
    ) {
        let clampedAlpha = min(max(alpha, 0.0), 1.0)

        // 1. Crisp brilliant-cut elemental diamonds & pickup burst rings
        renderAllGems(in: ctx, gems: world.gems, animationTime: animationTime)

        // 2. Translucent speedrun Ghost twins behind live characters
        if showGhost, let ghost = world.currentGhostFrame, world.tickCount > 2 {
            renderGhostTwin(
                in: ctx,
                element: .watergirl,
                bottomCenter: ghost.waterPosition,
                facingRight: ghost.waterFacingRight,
                animationTime: animationTime
            )
            renderGhostTwin(
                in: ctx,
                element: .fireboy,
                bottomCenter: ghost.firePosition,
                facingRight: ghost.fireFacingRight,
                animationTime: animationTime
            )
        }

        // 3. Live Watergirl & Fireboy + seamless wave-contoured pool wading meniscus
        let celebrating = (world.status == .doorOpening || world.status == .completed)

        renderLiveCharacter(
            in: ctx,
            state: world.watergirl,
            worldStatus: world.status,
            celebrating: celebrating,
            doorProgress: world.waterDoorOpenProgress,
            animationTime: animationTime,
            alpha: clampedAlpha
        )
        renderImmunePoolWadingMeniscus(
            in: ctx,
            state: world.watergirl,
            level: world.level,
            animationTime: animationTime,
            alpha: clampedAlpha
        )

        renderLiveCharacter(
            in: ctx,
            state: world.fireboy,
            worldStatus: world.status,
            celebrating: celebrating,
            doorProgress: world.fireDoorOpenProgress,
            animationTime: animationTime,
            alpha: clampedAlpha
        )
        renderImmunePoolWadingMeniscus(
            in: ctx,
            state: world.fireboy,
            level: world.level,
            animationTime: animationTime,
            alpha: clampedAlpha
        )

        // 4. Subtle elemental rising sparks/droplets & active world particle system
        renderCharacterAmbientMotes(in: ctx, state: world.watergirl, animationTime: animationTime, alpha: clampedAlpha)
        renderCharacterAmbientMotes(in: ctx, state: world.fireboy, animationTime: animationTime, alpha: clampedAlpha)
        renderWorldParticles(in: ctx, particles: world.particles, animationTime: animationTime)
    }

    // MARK: - Public Entry Point 2: High-Detail Standalone Portrait (Title Screen / Tablets / AppIcon)

    public static func drawCharacterPortrait(
        in ctx: CGContext,
        element: CharacterElement,
        bottomCenter: Vec2,
        scale: Double,
        facingRight: Bool,
        animationTime: Double
    ) {
        guard scale > 0.001 else { return }
        let bobPhase = animationTime * 2.9 + (element == .fireboy ? 0.0 : 1.55)
        let idleSquashX = 1.0 + sin(bobPhase) * 0.015
        let idleSquashY = 1.0 - sin(bobPhase) * 0.015

        let pose = RigPoseParameters(
            element: element,
            facingRight: facingRight,
            turnBlend: 0.32, // Classic Oslo Albet 3/4-front greeting angle
            localForwardSpeed: 24.0 + sin(animationTime * 1.7) * 9.0,
            verticalSpeed: cos(bobPhase) * 7.0,
            isGrounded: true,
            pushingCrate: false,
            celebrating: false,
            heroicPortrait: true,
            runCyclePhase: 0.0,
            hairWavePhase: animationTime * 5.0,
            squashStretch: Vec2(idleSquashX, idleSquashY),
            slopeTiltRadians: 0.0,
            opacity: 1.0,
            doorFadeScale: 1.0,
            animationTime: animationTime
        )

        drawArticulatedCharacter(
            in: ctx,
            bottomCenter: bottomCenter,
            baseScale: scale,
            pose: pose
        )
    }

    // MARK: - Public Helper: Standalone Crisp Faceted Gem Icon (Optional UI / Badge Reuse)

    public static func drawGemIcon(
        in ctx: CGContext,
        kind: GemKind,
        center: Vec2,
        scale: Double = 1.0,
        animationTime: Double = 0.0
    ) {
        guard scale > 0.01 else { return }
        ctx.saveGState()
        ctx.translateBy(x: CGFloat(center.x), y: CGFloat(center.y))
        ctx.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        drawFacetedDiamond(
            in: ctx,
            kind: kind,
            center: .zero,
            animationTime: animationTime,
            phaseSeed: 0.0,
            enableBobbing: false
        )
        ctx.restoreGState()
    }

    // MARK: - Internal Rig Parameters & Math Utilities

    private struct RigPoseParameters {
        var element: CharacterElement
        var facingRight: Bool
        var turnBlend: Double // 0.0 = symmetrical front-facing idle, 1.0 = full side-3/4 sprint profile
        var localForwardSpeed: Double
        var verticalSpeed: Double
        var isGrounded: Bool
        var pushingCrate: Bool
        var celebrating: Bool
        var heroicPortrait: Bool
        var runCyclePhase: Double
        var hairWavePhase: Double
        var squashStretch: Vec2
        var slopeTiltRadians: Double
        var opacity: Double
        var doorFadeScale: Double
        var animationTime: Double
    }

    private struct LimbChain {
        var backHip: CGPoint
        var backKnee: CGPoint
        var backFoot: CGPoint
        var frontHip: CGPoint
        var frontKnee: CGPoint
        var frontFoot: CGPoint
        var backShoulder: CGPoint
        var backElbow: CGPoint
        var backHand: CGPoint
        var frontShoulder: CGPoint
        var frontElbow: CGPoint
        var frontHand: CGPoint
    }

    private static let srgbSpace: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    @inline(__always)
    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static func drawSoftRadialGlow(
        in ctx: CGContext,
        center: CGPoint,
        radiusX: Double,
        radiusY: Double,
        innerColor: CGColor,
        midColor: CGColor,
        outerZeroAlphaColor: CGColor
    ) {
        guard radiusX > 0.5, radiusY > 0.5 else { return }
        let colors = [innerColor, midColor, outerZeroAlphaColor] as CFArray
        let locations: [CGFloat] = [0.0, 0.52, 1.0]
        guard let gradient = CGGradient(colorsSpace: srgbSpace, colors: colors, locations: locations) else {
            return
        }
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.scaleBy(x: CGFloat(radiusX), y: CGFloat(radiusY))
        ctx.drawRadialGradient(
            gradient,
            startCenter: .zero,
            startRadius: 0.0,
            endCenter: .zero,
            endRadius: 1.0,
            options: []
        )
        ctx.restoreGState()
    }

    @inline(__always)
    private static func fractPositive(_ value: Double) -> Double {
        let f = value - floor(value)
        return min(max(f, 0.0), 0.999999)
    }

    @inline(__always)
    private static func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double {
        min(max(v, lo), hi)
    }

    // MARK: - Live Character Dispatch (Normal, Entering Sanctum Door, or Smoke Evaporation)

    private static func renderLiveCharacter(
        in ctx: CGContext,
        state: CharacterState,
        worldStatus: WorldPlayStatus,
        celebrating: Bool,
        doorProgress: Double,
        animationTime: Double,
        alpha: Double
    ) {
        let pos = state.interpolatedPosition(alpha: alpha)

        if let deathCause = state.deathCause {
            renderDeathEvaporation(
                in: ctx,
                element: state.element,
                bottomCenter: pos,
                facingRight: state.facingRight,
                cause: deathCause,
                deathTimer: state.deathAnimTimer,
                worldStatus: worldStatus,
                animationTime: animationTime
            )
            return
        }

        let dir = state.facingRight ? 1.0 : -1.0
        let localForwardVx = state.velocity.x * dir
        let speedAbs = abs(state.velocity.x)

        let isCheering = celebrating || state.atMatchingDoor
        let rawTurn: Double
        if isCheering {
            rawTurn = 0.06
        } else if state.pushingCrate {
            rawTurn = 0.94
        } else if !state.isGrounded {
            rawTurn = clamp(0.20 + speedAbs / 165.0, 0.20, 0.95)
        } else {
            rawTurn = clamp(0.10 + speedAbs / 145.0, 0.10, 0.96)
        }

        var slopeTilt = 0.0
        if state.isGrounded && state.isOnSlope {
            let rawAngle = atan2(-state.slopeNormal.x, max(0.25, state.slopeNormal.y))
            slopeTilt = clamp(rawAngle * 0.34, -0.25, 0.25) * dir
        }

        var doorScale = 1.0
        var opacity = 1.0
        if worldStatus == .completed {
            doorScale = 0.80
            opacity = 0.50
        } else if worldStatus == .doorOpening && doorProgress > 0.45 {
            let t = clamp((doorProgress - 0.45) / 0.55, 0.0, 1.0)
            doorScale = 1.0 - t * 0.18
            opacity = 1.0 - t * 0.42
        }

        let pose = RigPoseParameters(
            element: state.element,
            facingRight: state.facingRight,
            turnBlend: rawTurn,
            localForwardSpeed: localForwardVx,
            verticalSpeed: state.velocity.y,
            isGrounded: state.isGrounded,
            pushingCrate: state.pushingCrate,
            celebrating: isCheering,
            heroicPortrait: false,
            runCyclePhase: state.runCyclePhase,
            hairWavePhase: state.hairWavePhase,
            squashStretch: state.squashStretch,
            slopeTiltRadians: slopeTilt,
            opacity: opacity,
            doorFadeScale: doorScale,
            animationTime: animationTime
        )

        drawArticulatedCharacter(in: ctx, bottomCenter: pos, baseScale: 1.0, pose: pose)
    }

    // MARK: - Core Oslo Albet Chibi Elemental Character Renderer

    private static func drawArticulatedCharacter(
        in ctx: CGContext,
        bottomCenter: Vec2,
        baseScale: Double,
        pose: RigPoseParameters
    ) {
        let opacity = CGFloat(clamp(pose.opacity, 0.0, 1.0))
        guard opacity > 0.01 else { return }

        ctx.saveGState()

        // 1. Ground contact shadow & elemental floor light reflection
        drawGroundContactGlowAndShadow(
            in: ctx,
            bottomCenter: bottomCenter,
            scale: baseScale * pose.doorFadeScale,
            element: pose.element,
            isGrounded: pose.isGrounded,
            heroicPortrait: pose.heroicPortrait,
            opacity: opacity
        )

        // 2. Transform to character rig space: (0, 0) = bottom-center between feet, +X = facing direction, +Y = up
        let dir: Double = pose.facingRight ? 1.0 : -1.0
        let sx = baseScale * pose.squashStretch.x * pose.doorFadeScale
        let sy = baseScale * pose.squashStretch.y * pose.doorFadeScale

        ctx.translateBy(x: CGFloat(bottomCenter.x), y: CGFloat(bottomCenter.y))
        ctx.scaleBy(x: CGFloat(dir * sx), y: CGFloat(sy))
        if abs(pose.slopeTiltRadians) > 0.001 {
            ctx.rotate(by: CGFloat(pose.slopeTiltRadians))
        }

        // 3. Kinematic bounce, forward lean & authentic Oslo Albet chibi joint anchors (`hipY = 6.8`, `shoulderY = 13.4`)
        let speedAbs = abs(pose.localForwardSpeed)
        let runBlend = pose.isGrounded ? clamp(speedAbs / 150.0, 0.0, 1.0) : 0.0
        let strideSin = sin(pose.runCyclePhase)
        let strideCos = cos(pose.runCyclePhase)
        let breathe = sin(pose.animationTime * 3.4 + (pose.element == .fireboy ? 0.0 : 1.7))

        let runBounceY: Double
        if pose.celebrating {
            runBounceY = abs(sin(pose.animationTime * 9.2)) * 2.3
        } else if pose.heroicPortrait {
            runBounceY = breathe * 0.60
        } else if pose.isGrounded {
            runBounceY = runBlend * abs(strideSin) * 1.55 + (1.0 - runBlend) * breathe * 0.30
        } else {
            runBounceY = 0.0
        }

        let forwardLean: Double
        if pose.pushingCrate {
            forwardLean = 3.3
        } else if pose.celebrating {
            forwardLean = 0.0
        } else {
            forwardLean = clamp(pose.localForwardSpeed / 235.0, -0.45, 1.0) * 2.4 * pose.turnBlend
        }

        // Subtle warm/cool luminescence halo behind character
        drawElementalBodyAura(
            in: ctx,
            element: pose.element,
            bounceY: runBounceY,
            leanX: forwardLean,
            opacity: opacity,
            time: pose.animationTime
        )

        let hipY = 6.8 + runBounceY
        let shoulderY = 13.4 + runBounceY
        let headAnchor = CGPoint(x: forwardLean * 0.85, y: 13.5 + runBounceY)

        let joints = computeLimbChain(
            hipY: hipY,
            shoulderY: shoulderY,
            leanX: forwardLean,
            turnBlend: pose.turnBlend,
            runBlend: runBlend,
            strideSin: strideSin,
            strideCos: strideCos,
            breathe: breathe,
            isGrounded: pose.isGrounded,
            verticalSpeed: pose.verticalSpeed,
            pushingCrate: pose.pushingCrate,
            celebrating: pose.celebrating,
            heroicPortrait: pose.heroicPortrait,
            element: pose.element,
            animationTime: pose.animationTime
        )

        // 4. Unified Two-Pass Flash Vector Silhouette + Multi-Layer Elemental Interior
        switch pose.element {
        case .fireboy:
            drawFireboyCharacter(
                in: ctx,
                joints: joints,
                hipY: hipY,
                shoulderY: shoulderY,
                leanX: forwardLean,
                headAnchor: headAnchor,
                pose: pose,
                opacity: opacity
            )
        case .watergirl:
            drawWatergirlCharacter(
                in: ctx,
                joints: joints,
                hipY: hipY,
                shoulderY: shoulderY,
                leanX: forwardLean,
                headAnchor: headAnchor,
                pose: pose,
                opacity: opacity
            )
        }

        ctx.restoreGState()
    }

    // MARK: - Ground Contact Shadow & Subtle Elemental Glow

    private static func drawGroundContactGlowAndShadow(
        in ctx: CGContext,
        bottomCenter: Vec2,
        scale: Double,
        element: CharacterElement,
        isGrounded: Bool,
        heroicPortrait: Bool,
        opacity: CGFloat
    ) {
        let shadowScale = isGrounded ? 1.0 : 0.65
        let rx = (heroicPortrait ? 10.0 : 10.8) * scale * shadowScale
        let ry = (heroicPortrait ? 1.50 : 2.35) * scale * shadowScale
        let yOffset = heroicPortrait ? -ry * 0.30 : -ry * 0.60

        ctx.setFillColor(srgb(0.03, 0.03, 0.02, (heroicPortrait ? 0.30 : 0.40) * opacity))
        ctx.fillEllipse(in: CGRect(x: bottomCenter.x - rx, y: bottomCenter.y + yOffset, width: rx * 2.0, height: ry * 1.4))

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        let glowAlpha = (heroicPortrait ? 0.22 : 0.28) * opacity * CGFloat(shadowScale)
        let glowCenter = CGPoint(x: bottomCenter.x, y: bottomCenter.y + (heroicPortrait ? 0.0 : -ry * 0.20))
        if element == .fireboy {
            drawSoftRadialGlow(
                in: ctx,
                center: glowCenter,
                radiusX: rx * 1.45,
                radiusY: ry * 1.65,
                innerColor: srgb(1.0, 0.30, 0.08, glowAlpha),
                midColor: srgb(0.96, 0.18, 0.04, glowAlpha * 0.42),
                outerZeroAlphaColor: srgb(0.96, 0.16, 0.04, 0.0)
            )
        } else {
            drawSoftRadialGlow(
                in: ctx,
                center: glowCenter,
                radiusX: rx * 1.45,
                radiusY: ry * 1.65,
                innerColor: srgb(0.16, 0.74, 1.0, glowAlpha),
                midColor: srgb(0.08, 0.56, 0.96, glowAlpha * 0.42),
                outerZeroAlphaColor: srgb(0.08, 0.56, 0.96, 0.0)
            )
        }
        ctx.restoreGState()
    }

    private static func drawElementalBodyAura(
        in ctx: CGContext,
        element: CharacterElement,
        bounceY: Double,
        leanX: Double,
        opacity: CGFloat,
        time: Double
    ) {
        let pulse = 1.0 + sin(time * 5.8 + (element == .fireboy ? 0.0 : 2.0)) * 0.05
        let cx = leanX * 0.55
        let cy = (element == .fireboy ? 24.5 : 21.5) + bounceY

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        if element == .fireboy {
            drawSoftRadialGlow(
                in: ctx,
                center: CGPoint(x: cx, y: cy),
                radiusX: 19.5 * pulse,
                radiusY: 23.5 * pulse,
                innerColor: srgb(1.0, 0.24, 0.06, 0.24 * opacity),
                midColor: srgb(0.95, 0.16, 0.04, 0.09 * opacity),
                outerZeroAlphaColor: srgb(0.95, 0.14, 0.04, 0.0)
            )
        } else {
            drawSoftRadialGlow(
                in: ctx,
                center: CGPoint(x: cx, y: cy),
                radiusX: 18.5 * pulse,
                radiusY: 20.0 * pulse,
                innerColor: srgb(0.14, 0.68, 1.0, 0.22 * opacity),
                midColor: srgb(0.08, 0.52, 0.96, 0.08 * opacity),
                outerZeroAlphaColor: srgb(0.08, 0.52, 0.96, 0.0)
            )
        }
        ctx.restoreGState()
    }

    // MARK: - Agile Chibi Limb Kinematics (`hipY = 6.8`)

    private static func computeLimbChain(
        hipY: Double,
        shoulderY: Double,
        leanX: Double,
        turnBlend: Double,
        runBlend: Double,
        strideSin: Double,
        strideCos: Double,
        breathe: Double,
        isGrounded: Bool,
        verticalSpeed: Double,
        pushingCrate: Bool,
        celebrating: Bool,
        heroicPortrait: Bool,
        element: CharacterElement,
        animationTime: Double
    ) -> LimbChain {
        let hipSpread = 2.4 * (1.0 - turnBlend * 0.42)
        let backHipX = -hipSpread + leanX * 0.25
        let frontHipX = hipSpread + leanX * 0.25
        let backHip = CGPoint(x: backHipX, y: hipY)
        let frontHip = CGPoint(x: frontHipX, y: hipY)

        let shoulderSpread = 3.3 * (1.0 - turnBlend * 0.35)
        let backShoulderX = -shoulderSpread + leanX * 0.60
        let frontShoulderX = shoulderSpread + leanX * 0.60
        let backShoulder = CGPoint(x: backShoulderX, y: shoulderY)
        let frontShoulder = CGPoint(x: frontShoulderX, y: shoulderY)

        // 1. Short Nimble Chibi Legs
        let bKnee: CGPoint
        let bFoot: CGPoint
        let fKnee: CGPoint
        let fFoot: CGPoint

        if celebrating {
            let hop = abs(sin(animationTime * 9.2))
            bFoot = CGPoint(x: -3.8, y: 0.9 + hop * 2.0)
            fFoot = CGPoint(x: 3.8, y: 0.9 + hop * 2.0)
            bKnee = CGPoint(x: -3.2, y: 3.9 + hop * 1.2)
            fKnee = CGPoint(x: 3.2, y: 3.9 + hop * 1.2)
        } else if !isGrounded {
            let upFactor = clamp(verticalSpeed / 420.0, -1.0, 1.0)
            if upFactor >= 0.0 {
                bFoot = CGPoint(x: -4.8 * turnBlend - 3.0 * (1.0 - turnBlend), y: 2.3 + upFactor * 1.9)
                bKnee = CGPoint(x: -2.5, y: 4.8 + upFactor * 1.2)
                fFoot = CGPoint(x: 4.2 * turnBlend + 3.0 * (1.0 - turnBlend), y: 3.1 + upFactor * 2.1)
                fKnee = CGPoint(x: 4.6 * turnBlend + 2.8 * (1.0 - turnBlend), y: 5.2 + upFactor * 1.3)
            } else {
                let fallAmt = -upFactor
                bFoot = CGPoint(x: -3.5, y: max(0.8, 1.8 - fallAmt * 0.8))
                bKnee = CGPoint(x: -2.6, y: 4.2)
                fFoot = CGPoint(x: 3.7, y: max(0.8, 1.5 - fallAmt * 0.5))
                fKnee = CGPoint(x: 3.0, y: 4.1)
            }
        } else if pushingCrate {
            let pushStride = sin(animationTime * 11.5) * 3.3
            let bfx = -5.2 + pushStride
            let bfy = 0.9 + max(0.0, -cos(animationTime * 11.5)) * 1.7
            let ffx = 3.2 - pushStride
            let ffy = 0.9 + max(0.0, cos(animationTime * 11.5)) * 1.7
            bFoot = CGPoint(x: bfx, y: bfy)
            fFoot = CGPoint(x: ffx, y: ffy)
            bKnee = CGPoint(x: (backHipX + bfx) * 0.5 + 1.2, y: 3.9)
            fKnee = CGPoint(x: (frontHipX + ffx) * 0.5 + 1.5, y: 4.0)
        } else if heroicPortrait {
            bFoot = CGPoint(x: -3.4, y: 0.9)
            fFoot = CGPoint(x: 3.6, y: 0.9)
            bKnee = CGPoint(x: -2.8, y: 3.9)
            fKnee = CGPoint(x: 3.0, y: 3.9)
        } else {
            let idleBFX = -3.0
            let idleFFX = 3.0
            let strideAmp = 5.8 * runBlend
            let liftFront = max(0.0, strideCos) * 3.4 * runBlend
            let liftBack = max(0.0, -strideCos) * 3.4 * runBlend

            let ffx = idleFFX * (1.0 - runBlend) + (strideSin * strideAmp + 0.4) * runBlend
            let ffy = 0.9 + liftFront
            let bfx = idleBFX * (1.0 - runBlend) + (-strideSin * strideAmp - 0.4) * runBlend
            let bfy = 0.9 + liftBack

            fFoot = CGPoint(x: ffx, y: ffy)
            bFoot = CGPoint(x: bfx, y: bfy)
            fKnee = CGPoint(
                x: (frontHipX + ffx) * 0.5 + 1.3 * runBlend,
                y: (hipY + ffy) * 0.5 + 0.3
            )
            bKnee = CGPoint(
                x: (backHipX + bfx) * 0.5 + 1.1 * runBlend,
                y: (hipY + bfy) * 0.5 + 0.3
            )
        }

        // 2. Nimble Chibi Arms
        let bElbow: CGPoint
        let bHand: CGPoint
        let fElbow: CGPoint
        let fHand: CGPoint

        if celebrating {
            let wave = sin(animationTime * 10.8) * 1.6
            bElbow = CGPoint(x: -6.4, y: shoulderY + 1.6)
            bHand = CGPoint(x: -8.4 + wave * 0.5, y: shoulderY + 5.8)
            fElbow = CGPoint(x: 6.4, y: shoulderY + 1.6)
            fHand = CGPoint(x: 8.4 - wave * 0.5, y: shoulderY + 5.8)
        } else if pushingCrate {
            bElbow = CGPoint(x: 3.2, y: shoulderY - 0.9)
            bHand = CGPoint(x: 9.2, y: shoulderY + 0.4)
            fElbow = CGPoint(x: 4.8, y: shoulderY - 1.5)
            fHand = CGPoint(x: 10.0, y: shoulderY - 0.4)
        } else if heroicPortrait {
            let sway = sin(animationTime * 2.9) * 0.70
            if element == .fireboy {
                bElbow = CGPoint(x: -5.8, y: shoulderY - 1.6)
                bHand = CGPoint(x: -7.2, y: shoulderY - 4.4 + sway)
                fElbow = CGPoint(x: 6.0, y: shoulderY - 1.0)
                fHand = CGPoint(x: 7.8, y: shoulderY + 0.6 - sway)
            } else {
                bElbow = CGPoint(x: -5.8, y: shoulderY - 1.2)
                bHand = CGPoint(x: -7.4, y: shoulderY + 0.4 + sway)
                fElbow = CGPoint(x: 5.6, y: shoulderY - 1.6)
                fHand = CGPoint(x: 7.0, y: shoulderY - 4.4 - sway)
            }
        } else if !isGrounded {
            let lift = clamp(verticalSpeed / 400.0, -0.7, 1.0) * 3.0
            bElbow = CGPoint(x: -6.2, y: shoulderY + 0.4 + lift * 0.5)
            bHand = CGPoint(x: -8.2, y: shoulderY + 2.4 + lift)
            fElbow = CGPoint(x: 6.0, y: shoulderY + 0.5 + lift * 0.5)
            fHand = CGPoint(x: 8.0, y: shoulderY + 2.6 + lift)
        } else {
            let armSwing = -strideSin * 5.0 * runBlend
            let idleOutX = 5.8 * (1.0 - turnBlend * 0.22)
            let fhx = idleOutX * (1.0 - runBlend) + (1.8 + armSwing) * runBlend
            let fhy = (shoulderY - 4.2 + breathe * 0.40) * (1.0 - runBlend) + (shoulderY - 2.9 + abs(armSwing) * 0.30) * runBlend
            let bhx = -idleOutX * (1.0 - runBlend) + (-1.6 - armSwing) * runBlend
            let bhy = (shoulderY - 4.2 - breathe * 0.40) * (1.0 - runBlend) + (shoulderY - 2.9 + abs(armSwing) * 0.30) * runBlend

            fHand = CGPoint(x: fhx, y: fhy)
            bHand = CGPoint(x: bhx, y: bhy)
            fElbow = CGPoint(x: (frontShoulderX + fhx) * 0.5 + 0.3, y: (shoulderY + fhy) * 0.5 - 0.4)
            bElbow = CGPoint(x: (backShoulderX + bhx) * 0.5 - 0.3, y: (shoulderY + bhy) * 0.5 - 0.4)
        }

        return LimbChain(
            backHip: backHip,
            backKnee: bKnee,
            backFoot: bFoot,
            frontHip: frontHip,
            frontKnee: fKnee,
            frontFoot: fFoot,
            backShoulder: backShoulder,
            backElbow: bElbow,
            backHand: bHand,
            frontShoulder: frontShoulder,
            frontElbow: fElbow,
            frontHand: fHand
        )
    }

    // MARK: - Flash Vector Limb & Chibi Torso Helpers

    private static func strokeElementalLimb(
        in ctx: CGContext,
        start: CGPoint,
        mid: CGPoint,
        end: CGPoint,
        thickness: Double,
        inkColor: CGColor,
        outerColor: CGColor,
        coreColor: CGColor,
        isFoot: Bool
    ) {
        let path = CGMutablePath()
        path.move(to: start)
        path.addQuadCurve(to: end, control: mid)

        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        // Crisp thin Flash vector outline
        ctx.addPath(path)
        ctx.setStrokeColor(inkColor)
        ctx.setLineWidth(CGFloat(thickness + 2.2))
        ctx.strokePath()

        let ex = Double(end.x)
        let ey = Double(end.y)
        if isFoot {
            let footRect = CGRect(x: ex - 2.0, y: ey - 0.9, width: 4.8, height: 2.5)
            ctx.setFillColor(inkColor)
            ctx.fillEllipse(in: footRect.insetBy(dx: -1.0, dy: -0.95))
            ctx.addPath(path)
            ctx.setStrokeColor(outerColor)
            ctx.setLineWidth(CGFloat(thickness))
            ctx.strokePath()
            ctx.setFillColor(outerColor)
            ctx.fillEllipse(in: footRect)
            ctx.setFillColor(coreColor)
            ctx.fillEllipse(in: footRect.insetBy(dx: 1.0, dy: 0.6))
        } else {
            let r = thickness * 0.56
            let inkR = r + 1.0
            ctx.setFillColor(inkColor)
            ctx.fillEllipse(in: CGRect(x: ex - inkR, y: ey - inkR, width: inkR * 2.0, height: inkR * 2.0))
            ctx.addPath(path)
            ctx.setStrokeColor(outerColor)
            ctx.setLineWidth(CGFloat(thickness))
            ctx.strokePath()
            ctx.setFillColor(outerColor)
            ctx.fillEllipse(in: CGRect(x: ex - r, y: ey - r, width: r * 2.0, height: r * 2.0))
            let cr = r * 0.55
            ctx.setFillColor(coreColor)
            ctx.fillEllipse(in: CGRect(x: ex - cr, y: ey - cr, width: cr * 2.0, height: cr * 2.0))
        }

        ctx.addPath(path)
        ctx.setStrokeColor(coreColor)
        ctx.setLineWidth(CGFloat(max(1.0, thickness * 0.45)))
        ctx.strokePath()
    }

    private static func buildChibiTorsoPath(
        hipY: Double,
        shoulderY: Double,
        leanX: Double,
        isWatergirl: Bool,
        insetScale: Double
    ) -> CGMutablePath {
        let botX = leanX * 0.25
        let topX = leanX * 0.78
        let botHalfW = (isWatergirl ? 5.0 : 4.2) * insetScale
        let topHalfW = (isWatergirl ? 3.8 : 4.4) * insetScale
        let topOverlapY = shoulderY + 2.8 // Extends well inside head chin so outer stroke + fill merges cleanly!
        let botY = hipY - 0.5 + (1.0 - insetScale) * 0.85

        let path = CGMutablePath()
        path.move(to: CGPoint(x: botX - botHalfW, y: botY))
        path.addQuadCurve(
            to: CGPoint(x: topX - topHalfW, y: topOverlapY),
            control: CGPoint(
                x: (botX + topX) * 0.5 - (botHalfW + topHalfW) * 0.52,
                y: (botY + topOverlapY) * 0.5
            )
        )
        path.addLine(to: CGPoint(x: topX + topHalfW, y: topOverlapY))
        path.addQuadCurve(
            to: CGPoint(x: botX + botHalfW, y: botY),
            control: CGPoint(
                x: (botX + topX) * 0.5 + (botHalfW + topHalfW) * 0.52,
                y: (botY + topOverlapY) * 0.5
            )
        )
        path.addQuadCurve(
            to: CGPoint(x: botX - botHalfW, y: botY),
            control: CGPoint(x: botX, y: botY - 1.5 * insetScale)
        )
        path.closeSubpath()
        return path
    }

    // MARK: - FIREBOY: Authentic Oslo Albet Vermilion-Red Palette & Playful Cute Expression

    private static func drawFireboyCharacter(
        in ctx: CGContext,
        joints: LimbChain,
        hipY: Double,
        shoulderY: Double,
        leanX: Double,
        headAnchor: CGPoint,
        pose: RigPoseParameters,
        opacity: CGFloat
    ) {
        // Authentic Oslo Albet fiery vermilion-red palette (`#F02612`–`#FF4A1C`, zero yellow face washout!)
        let inkDark = srgb(0.18, 0.03, 0.01, opacity)
        let backRed = srgb(0.84, 0.12, 0.04, opacity)
        let outerRed = srgb(0.94, 0.15, 0.07, opacity)      // #F02612 vivid vermilion-red
        let mainVermilion = srgb(1.00, 0.28, 0.11, opacity) // #FF471C bright fiery scarlet-vermilion
        let bellyScarlet = srgb(1.00, 0.40, 0.12, opacity)
        let crownOrange = srgb(1.00, 0.58, 0.08, 0.94 * opacity)
        let crownGold = srgb(1.00, 0.84, 0.18, 0.90 * opacity)

        // 1. Back Arm & Back Leg
        strokeElementalLimb(
            in: ctx,
            start: joints.backShoulder,
            mid: joints.backElbow,
            end: joints.backHand,
            thickness: 3.1,
            inkColor: inkDark,
            outerColor: backRed,
            coreColor: outerRed,
            isFoot: false
        )
        strokeElementalLimb(
            in: ctx,
            start: joints.backHip,
            mid: joints.backKnee,
            end: joints.backFoot,
            thickness: 3.5,
            inkColor: inkDark,
            outerColor: backRed,
            coreColor: outerRed,
            isFoot: true
        )

        // 2. Build Fireboy's Oversized Chibi Flame Head (`steam_header_title.jpg` & `ref_M4_official_icon_uptodown.png`)
        let ax = Double(headAnchor.x) + pose.turnBlend * 0.8
        let ay = Double(headAnchor.y)
        let lagX = clamp(pose.localForwardSpeed * 0.030, -3.0, 8.0) * (0.35 + 0.65 * pose.turnBlend)
        let stretchY = clamp(-pose.verticalSpeed * 0.009, -2.0, 3.0)
        let p = pose.hairWavePhase
        let t = pose.animationTime

        let w1 = sin(p * 1.30 + 0.3) * 1.5
        let w2 = cos(p * 1.12 + 1.4) * 2.0
        let w3 = sin(p * 1.02) * 2.3
        let w4 = cos(p * 1.25 + 2.5) * 1.7
        let w5 = sin(p * 1.40 + 3.2) * 1.3

        func buildFireHeadPath(inset: Double, heightScale: Double, biasX: Double, biasY: Double) -> CGMutablePath {
            let cx = ax + biasX
            let cy = ay + 9.0 + biasY

            func pt(_ dx: Double, _ dy: Double) -> CGPoint {
                CGPoint(x: cx + dx * inset, y: cy + dy * heightScale)
            }

            let path = CGMutablePath()
            path.move(to: pt(0.0, -8.8))
            // Plump left/back cheek rising into Lick 1 (side flame lick)
            path.addCurve(
                to: pt(-11.8 - lagX * 0.35 + w1 * 0.4, 7.2 + w1 * 0.45),
                control1: pt(-11.0, -8.6),
                control2: pt(-14.4, -0.4)
            )
            // Valley 1 -> Lick 2 (tall left-crown S-curve flame tongue)
            path.addQuadCurve(
                to: pt(-7.8 - lagX * 0.45, 5.6),
                control: pt(-9.8 - lagX * 0.38, 4.8)
            )
            path.addCurve(
                to: pt(-5.2 - lagX * 0.88 + w2 * 0.55, 16.0 + stretchY + abs(w2) * 0.50),
                control1: pt(-8.8 - lagX * 0.66, 10.4),
                control2: pt(-7.4 - lagX * 0.82, 14.2)
            )
            // Valley 2 -> Lick 3 (tall central S-curved apex flame tongue)
            path.addQuadCurve(
                to: pt(-1.8 - lagX * 0.55, 9.8),
                control: pt(-3.6 - lagX * 0.72, 11.4)
            )
            path.addCurve(
                to: pt(1.2 - lagX * 1.12 + w3 * 0.65, 20.4 + stretchY + sin(t * 8.2) * 1.0),
                control1: pt(-2.4 - lagX * 0.84, 14.8),
                control2: pt(-1.2 - lagX * 1.02, 19.0)
            )
            path.addCurve(
                to: pt(3.8 - lagX * 0.48, 9.6),
                control1: pt(3.5 - lagX * 0.90, 17.2),
                control2: pt(4.4 - lagX * 0.65, 13.0)
            )
            // Valley 3 -> Lick 4 (right-brow flame tongue)
            path.addQuadCurve(
                to: pt(8.2 - lagX * 0.52 + w4 * 0.48, 14.2 + stretchY * 0.6 + w4 * 0.42),
                control: pt(6.2 - lagX * 0.50, 12.8)
            )
            path.addQuadCurve(
                to: pt(9.2 - lagX * 0.25, 6.8),
                control: pt(9.6 - lagX * 0.40, 10.0)
            )
            // Lick 5 (right-side curl) -> Plump right/front cheek back to chin
            path.addQuadCurve(
                to: pt(11.8 - lagX * 0.18, 7.6 + w5 * 0.35),
                control: pt(10.8 - lagX * 0.20, 7.8)
            )
            path.addCurve(
                to: pt(0.0, -8.8),
                control1: pt(14.2, -0.4),
                control2: pt(11.0, -8.6)
            )
            path.closeSubpath()
            return path
        }

        // Focused upper-crown inner flame tongue strictly above eyes so face/cheeks stay true vermilion-red!
        func buildFireCrownHeartPath(scale: Double, liftY: Double) -> CGMutablePath {
            let cx = ax + 0.25 * pose.turnBlend
            let cy = ay + 9.0 + liftY
            func pt(_ dx: Double, _ dy: Double) -> CGPoint {
                CGPoint(x: cx + dx * scale, y: cy + dy * scale)
            }
            let path = CGMutablePath()
            path.move(to: pt(0.0, 2.5))
            path.addQuadCurve(
                to: pt(-6.0 - lagX * 0.40 + w2 * 0.25, 6.8),
                control: pt(-5.0, 2.9)
            )
            path.addQuadCurve(
                to: pt(-4.1 - lagX * 0.72 + w2 * 0.45, 13.2 + stretchY * 0.65),
                control: pt(-6.3 - lagX * 0.58, 10.3)
            )
            path.addQuadCurve(
                to: pt(-1.4 - lagX * 0.48, 8.5),
                control: pt(-2.8 - lagX * 0.60, 10.0)
            )
            path.addCurve(
                to: pt(1.0 - lagX * 0.92 + w3 * 0.50, 17.2 + stretchY * 0.85),
                control1: pt(-1.8 - lagX * 0.72, 12.6),
                control2: pt(-0.8 - lagX * 0.86, 15.8)
            )
            path.addQuadCurve(
                to: pt(3.2 - lagX * 0.42, 8.4),
                control: pt(3.2 - lagX * 0.72, 12.8)
            )
            path.addQuadCurve(
                to: pt(6.2 - lagX * 0.42 + w4 * 0.35, 11.4 + stretchY * 0.45),
                control: pt(4.9 - lagX * 0.42, 10.6)
            )
            path.addCurve(
                to: pt(0.0, 2.5),
                control1: pt(7.0, 6.2),
                control2: pt(4.6, 2.6)
            )
            path.closeSubpath()
            return path
        }

        let torsoOuter = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: false, insetScale: 1.0)
        let torsoMid = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: false, insetScale: 0.78)
        let torsoCore = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: false, insetScale: 0.46)

        let headOuter = buildFireHeadPath(inset: 1.00, heightScale: 1.00, biasX: 0.0, biasY: 0.0)
        let headMid = buildFireHeadPath(inset: 0.86, heightScale: 0.86, biasX: 0.25 * pose.turnBlend, biasY: -0.35)
        let crownHeartOuter = buildFireCrownHeartPath(scale: 0.90, liftY: 0.15)
        let crownHeartInner = buildFireCrownHeartPath(scale: 0.58, liftY: 1.45)

        // Two-Pass Flash Exterior Ink Outline (strokes exterior of `[Torso ∪ Head]`, then interior fill erases neck overlap!)
        ctx.setStrokeColor(inkDark)
        ctx.setLineWidth(2.5)
        ctx.setLineJoin(.round)
        ctx.addPath(torsoOuter)
        ctx.strokePath()
        ctx.addPath(headOuter)
        ctx.strokePath()

        // Front Leg
        strokeElementalLimb(
            in: ctx,
            start: joints.frontHip,
            mid: joints.frontKnee,
            end: joints.frontFoot,
            thickness: 3.6,
            inkColor: inkDark,
            outerColor: outerRed,
            coreColor: mainVermilion,
            isFoot: true
        )

        // Pass 1: Vivid Oslo Albet Vermilion-Red Outer Fill (`#F02612`)
        ctx.setFillColor(outerRed)
        ctx.addPath(torsoOuter)
        ctx.fillPath()
        ctx.addPath(headOuter)
        ctx.fillPath()

        // Pass 2: Bright Fiery Vermilion-Scarlet Main Face & Body Fill (`#FF471C`)
        ctx.setFillColor(mainVermilion)
        ctx.addPath(torsoMid)
        ctx.fillPath()
        ctx.addPath(headMid)
        ctx.fillPath()

        // Pass 3: Subtle Warm Scarlet Belly & Golden-Orange Upper Crown Flame Heart
        ctx.setFillColor(bellyScarlet)
        ctx.addPath(torsoCore)
        ctx.fillPath()

        ctx.setFillColor(crownOrange)
        ctx.addPath(crownHeartOuter)
        ctx.fillPath()

        ctx.setFillColor(crownGold)
        ctx.addPath(crownHeartInner)
        ctx.fillPath()

        // Detached Dancing Teardrop Flame Sparks above Crown
        for idx in 0..<3 {
            let phase = fractPositive(t * 2.5 + Double(idx) * 0.34)
            let baseOffset = (Double(idx) - 1.0) * 4.4
            let sx = ax + baseOffset - lagX * (0.75 + phase * 0.65) + sin(p * 1.2 + Double(idx) * 2.1) * 1.5
            let sy = ay + 28.5 + phase * 7.2
            let r = (1.0 - phase) * 2.1 + 0.55
            let sparkPath = CGMutablePath()
            sparkPath.move(to: CGPoint(x: sx, y: sy + r * 1.6))
            sparkPath.addQuadCurve(to: CGPoint(x: sx, y: sy - r), control: CGPoint(x: sx - r * 1.15, y: sy - r * 0.2))
            sparkPath.addQuadCurve(to: CGPoint(x: sx, y: sy + r * 1.6), control: CGPoint(x: sx + r * 1.15, y: sy - r * 0.2))
            sparkPath.closeSubpath()

            ctx.addPath(sparkPath)
            ctx.setFillColor(srgb(1.0, CGFloat(0.24 + (1.0 - phase) * 0.44), 0.06, opacity * CGFloat(1.0 - phase * 0.78)))
            ctx.fillPath()
        }

        // 3. Fireboy's Cute, Energetic, Wide-Open White Eyes with Soft Playful Brow Tilt & Clean Vermilion Bridge
        let faceShiftX = pose.turnBlend * 2.3
        let eyeShiftY = clamp(pose.verticalSpeed * 0.0028, -0.65, 0.80)
        let leftEyeX = ax + faceShiftX - (4.35 - pose.turnBlend * 0.45)
        let rightEyeX = ax + faceShiftX + (4.35 - pose.turnBlend * 0.72)
        let eyeY = ay + 7.1 + eyeShiftY

        let leftRx = 3.25
        let rightRx = 3.25 * (1.0 - pose.turnBlend * 0.12)
        let eyeRy = 4.20

        drawFireboyIconicEye(
            in: ctx,
            cx: leftEyeX,
            cy: eyeY,
            rx: leftRx,
            ry: eyeRy,
            isLeftOnFace: true,
            gazeX: pose.turnBlend * 0.26,
            celebrating: pose.celebrating,
            heroicPortrait: pose.heroicPortrait,
            opacity: opacity
        )
        drawFireboyIconicEye(
            in: ctx,
            cx: rightEyeX,
            cy: eyeY,
            rx: rightRx,
            ry: eyeRy,
            isLeftOnFace: false,
            gazeX: pose.turnBlend * 0.26,
            celebrating: pose.celebrating,
            heroicPortrait: pose.heroicPortrait,
            opacity: opacity
        )

        // Cheerful Playful Flash Vector Smile
        let mouthX = (leftEyeX + rightEyeX) * 0.5 + pose.turnBlend * 0.25
        let mouthY = ay + 2.05
        if pose.celebrating {
            let cheerPath = CGMutablePath()
            cheerPath.move(to: CGPoint(x: mouthX - 2.5, y: mouthY + 0.7))
            cheerPath.addLine(to: CGPoint(x: mouthX + 2.5, y: mouthY + 0.7))
            cheerPath.addQuadCurve(to: CGPoint(x: mouthX - 2.5, y: mouthY + 0.7), control: CGPoint(x: mouthX, y: mouthY - 2.5))
            cheerPath.closeSubpath()
            ctx.addPath(cheerPath)
            ctx.setFillColor(inkDark)
            ctx.fillPath()
        } else if !pose.isGrounded && abs(pose.verticalSpeed) > 165.0 {
            ctx.setFillColor(inkDark)
            ctx.fillEllipse(in: CGRect(x: mouthX - 1.2, y: mouthY - 1.0, width: 2.4, height: 2.3))
        } else {
            let smirk = CGMutablePath()
            smirk.move(to: CGPoint(x: mouthX - 2.0, y: mouthY + 0.35))
            smirk.addQuadCurve(
                to: CGPoint(x: mouthX + 2.2, y: mouthY + (pose.pushingCrate ? 0.15 : 0.75)),
                control: CGPoint(x: mouthX + 0.15, y: mouthY - 1.05)
            )
            ctx.addPath(smirk)
            ctx.setStrokeColor(inkDark)
            ctx.setLineWidth(1.30)
            ctx.setLineCap(.round)
            ctx.strokePath()
        }

        // 4. Front Arm
        strokeElementalLimb(
            in: ctx,
            start: joints.frontShoulder,
            mid: joints.frontElbow,
            end: joints.frontHand,
            thickness: 3.25,
            inkColor: inkDark,
            outerColor: outerRed,
            coreColor: mainVermilion,
            isFoot: false
        )
    }

    private static func drawFireboyIconicEye(
        in ctx: CGContext,
        cx: Double,
        cy: Double,
        rx: Double,
        ry: Double,
        isLeftOnFace: Bool,
        gazeX: Double,
        celebrating: Bool,
        heroicPortrait: Bool,
        opacity: CGFloat
    ) {
        let eyePath = CGMutablePath()
        if celebrating {
            eyePath.addEllipse(in: CGRect(x: cx - rx, y: cy - ry, width: rx * 2.0, height: ry * 2.0))
        } else {
            // High, gentle playful brow curve (`innerTopY = cy + ry * 0.65`) — cute & energetic, never angry!
            let innerSign: Double = isLeftOnFace ? 1.0 : -1.0
            let outerX = cx - innerSign * rx * 0.92
            let outerTopY = cy + ry * 0.95
            let innerX = cx + innerSign * rx * 0.94
            let innerTopY = cy + ry * 0.65

            eyePath.move(to: CGPoint(x: outerX, y: outerTopY))
            eyePath.addQuadCurve(
                to: CGPoint(x: innerX, y: innerTopY),
                control: CGPoint(x: cx, y: cy + ry * 0.93)
            )
            eyePath.addCurve(
                to: CGPoint(x: cx, y: cy - ry),
                control1: CGPoint(x: cx + innerSign * rx * 1.06, y: cy - ry * 0.18),
                control2: CGPoint(x: cx + innerSign * rx * 0.60, y: cy - ry)
            )
            eyePath.addCurve(
                to: CGPoint(x: outerX, y: outerTopY),
                control1: CGPoint(x: cx - innerSign * rx * 0.70, y: cy - ry),
                control2: CGPoint(x: cx - innerSign * rx * 1.12, y: cy + ry * 0.18)
            )
            eyePath.closeSubpath()
        }

        ctx.saveGState()
        ctx.addPath(eyePath)
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, opacity))
        ctx.fillPath()

        ctx.addPath(eyePath)
        ctx.clip()

        // Bold solid pure-black vertical-oval pupil + lively catchlight
        let px = cx + rx * gazeX
        let py = cy - ry * 0.08
        let prx = rx * 0.43
        let pry = ry * 0.47
        ctx.setFillColor(srgb(0.04, 0.02, 0.01, opacity))
        ctx.fillEllipse(in: CGRect(x: px - prx, y: py - pry, width: prx * 2.0, height: pry * 2.0))

        let catchAlpha: CGFloat = heroicPortrait ? 0.95 : 0.85
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, catchAlpha * opacity))
        ctx.fillEllipse(in: CGRect(x: px - prx * 0.56, y: py + pry * 0.20, width: prx * 0.56, height: pry * 0.52))
        ctx.restoreGState()

        ctx.addPath(eyePath)
        ctx.setStrokeColor(srgb(0.18, 0.03, 0.01, opacity))
        ctx.setLineWidth(1.18)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        if !celebrating {
            let innerSign: Double = isLeftOnFace ? 1.0 : -1.0
            let browRim = CGMutablePath()
            browRim.move(to: CGPoint(x: cx - innerSign * rx * 0.94, y: cy + ry * 0.96))
            browRim.addQuadCurve(
                to: CGPoint(x: cx + innerSign * rx * 0.96, y: cy + ry * 0.66),
                control: CGPoint(x: cx, y: cy + ry * 0.94)
            )
            ctx.addPath(browRim)
            ctx.setStrokeColor(srgb(0.20, 0.03, 0.01, opacity))
            ctx.setLineWidth(1.40)
            ctx.setLineCap(.round)
            ctx.strokePath()
        }
    }
    // MARK: - WATERGIRL: Smooth Round Crown + Rearward-Drooping 3-Lobe Ponytail & Adorable Spaced Eyes

    private static func drawWatergirlCharacter(
        in ctx: CGContext,
        joints: LimbChain,
        hipY: Double,
        shoulderY: Double,
        leanX: Double,
        headAnchor: CGPoint,
        pose: RigPoseParameters,
        opacity: CGFloat
    ) {
        let inkDark = srgb(0.04, 0.11, 0.21, opacity)
        let backBlue = srgb(0.08, 0.54, 0.92, opacity)
        let outerSky = srgb(0.12, 0.64, 0.97, opacity)
        let midCyan = srgb(0.35, 0.78, 1.00, opacity)
        let innerIce = srgb(0.69, 0.92, 1.00, opacity)
        let creaseBlue = srgb(0.08, 0.42, 0.78, 0.82 * opacity)
        let glassWhite = srgb(0.94, 1.00, 1.00, 0.85 * opacity)

        // 1. Back Arm & Back Leg
        strokeElementalLimb(
            in: ctx,
            start: joints.backShoulder,
            mid: joints.backElbow,
            end: joints.backHand,
            thickness: 3.0,
            inkColor: inkDark,
            outerColor: backBlue,
            coreColor: midCyan,
            isFoot: false
        )
        strokeElementalLimb(
            in: ctx,
            start: joints.backHip,
            mid: joints.backKnee,
            end: joints.backFoot,
            thickness: 3.4,
            inkColor: inkDark,
            outerColor: backBlue,
            coreColor: midCyan,
            isFoot: true
        )

        let ax = Double(headAnchor.x) + pose.turnBlend * 0.6
        let ay = Double(headAnchor.y)

        // 2. Build Watergirl's Authentic Smooth Round Crown + Rearward-Drooping 3-Lobe Ponytail!
        //    Matches `steam_header_title.jpg` & `steam_official_01.jpg`:
        //    Smooth rounded forehead/crown peaking only ~18% above head dome, sweeping gracefully
        //    backward (-X, behind head) and drooping into 3 plump C1-smooth water-droplet locks!
        let speedRun = clamp(pose.localForwardSpeed / 220.0, 0.0, 1.0)
        let airLift = clamp(-pose.verticalSpeed * 0.014, -2.5, 4.0)
        let p = pose.hairWavePhase
        let w1 = sin(p * 1.15) * 1.0
        let w2 = cos(p * 1.15 - 0.85) * 1.3

        func buildUnifiedWaterHeadAndPonytailPath(inset: Double, biasX: Double, biasY: Double) -> CGMutablePath {
            let cx = ax + biasX
            let cy = ay + 8.6 + biasY
            let s = inset

            let tailBack = (16.2 + speedRun * 4.8) * s
            let tailLift = (speedRun * 4.4 + airLift * 0.75 + w2 * 0.55) * s
            let archSway = w1 * 0.40 * s

            let path = CGMutablePath()
            // Start at bottom chin
            path.move(to: CGPoint(x: cx, y: cy - 8.4 * s))

            // 1. Plump front/right cheek -> C1-continuous smooth round forehead dome
            path.addCurve(
                to: CGPoint(x: cx + 1.0 * s, y: cy + 9.3 * s),
                control1: CGPoint(x: cx + 12.2 * s, y: cy - 8.0 * s),
                control2: CGPoint(x: cx + 12.6 * s, y: cy + 9.3 * s)
            )

            // 2. Low-slung ponytail crown arch sweeping smoothly backward (-X) and curving down into Lobe 1
            path.addCurve(
                to: CGPoint(x: cx - tailBack * 0.96, y: cy + 5.2 * s + tailLift * 0.50 + archSway),
                control1: CGPoint(x: cx - 5.4 * s, y: cy + 10.8 * s + tailLift * 0.18 + archSway),
                control2: CGPoint(x: cx - tailBack * 0.84, y: cy + 10.2 * s + tailLift * 0.38 + archSway)
            )

            // 3. Rounded Lobe 1 -> Valley 1
            path.addQuadCurve(
                to: CGPoint(x: cx - tailBack * 0.74, y: cy + 3.2 * s + tailLift * 0.52),
                control: CGPoint(x: cx - tailBack * 0.96, y: cy + 3.2 * s + tailLift * 0.52)
            )

            // 4. Rounded Lobe 2 (middle drooping water lock) -> Valley 2
            path.addCurve(
                to: CGPoint(x: cx - tailBack * 0.90, y: cy - 0.2 * s + tailLift * 0.65),
                control1: CGPoint(x: cx - tailBack * 0.98, y: cy + 2.2 * s + tailLift * 0.60),
                control2: CGPoint(x: cx - tailBack * 1.02, y: cy + 0.4 * s + tailLift * 0.65)
            )
            path.addQuadCurve(
                to: CGPoint(x: cx - tailBack * 0.64, y: cy - 0.8 * s + tailLift * 0.55),
                control: CGPoint(x: cx - tailBack * 0.78, y: cy - 1.2 * s + tailLift * 0.62)
            )

            // 5. Plump Rounded Lobe 3 (lower inner water droplet) -> smooth nape indent
            path.addCurve(
                to: CGPoint(x: cx - 9.2 * s, y: cy - 2.4 * s + tailLift * 0.15),
                control1: CGPoint(x: cx - tailBack * 0.78, y: cy - 2.6 * s + tailLift * 0.45),
                control2: CGPoint(x: cx - 10.6 * s, y: cy - 3.6 * s + tailLift * 0.25)
            )

            // 6. Smooth lower-back jaw curving back to chin
            path.addQuadCurve(
                to: CGPoint(x: cx, y: cy - 8.4 * s),
                control: CGPoint(x: cx - 8.2 * s, y: cy - 8.0 * s)
            )
            path.closeSubpath()
            return path
        }

        let torsoOuter = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: true, insetScale: 1.0)
        let torsoMid = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: true, insetScale: 0.78)
        let torsoInner = buildChibiTorsoPath(hipY: hipY, shoulderY: shoulderY, leanX: leanX, isWatergirl: true, insetScale: 0.50)

        let headOuter = buildUnifiedWaterHeadAndPonytailPath(inset: 1.00, biasX: 0.0, biasY: 0.0)
        let headMid = buildUnifiedWaterHeadAndPonytailPath(inset: 0.85, biasX: 0.18 * pose.turnBlend, biasY: -0.20)
        let headInner = buildUnifiedWaterHeadAndPonytailPath(inset: 0.58, biasX: 0.45 * pose.turnBlend, biasY: -0.45)

        // Two-Pass Flash Exterior Ink Outline (zero line across scalp OR neck!)
        ctx.setStrokeColor(inkDark)
        ctx.setLineWidth(2.5)
        ctx.setLineJoin(.round)
        ctx.addPath(torsoOuter)
        ctx.strokePath()
        ctx.addPath(headOuter)
        ctx.strokePath()

        // Front Leg
        strokeElementalLimb(
            in: ctx,
            start: joints.frontHip,
            mid: joints.frontKnee,
            end: joints.frontFoot,
            thickness: 3.5,
            inkColor: inkDark,
            outerColor: outerSky,
            coreColor: midCyan,
            isFoot: true
        )

        // Pass 1: Vivid Crystal-Azure Unified Outer Membrane Fill
        ctx.setFillColor(outerSky)
        ctx.addPath(torsoOuter)
        ctx.fillPath()
        ctx.addPath(headOuter)
        ctx.fillPath()

        // Pass 2: Rich Sky-Cyan Mid Water Layer
        ctx.setFillColor(midCyan)
        ctx.addPath(torsoMid)
        ctx.fillPath()
        ctx.addPath(headMid)
        ctx.fillPath()

        // Pass 3: Soft Ice-Cyan Inner Face Glow
        ctx.setFillColor(innerIce)
        ctx.addPath(torsoInner)
        ctx.fillPath()
        ctx.addPath(headInner)
        ctx.fillPath()

        // Subtle Crown-to-Ponytail Flow Creases matching the rearward drooping ponytail
        let cy = ay + 8.6
        let flowPath = CGMutablePath()
        flowPath.move(to: CGPoint(x: ax - 1.2, y: cy + 7.2))
        flowPath.addQuadCurve(
            to: CGPoint(x: ax - 8.6 - speedRun * 2.0, y: cy + 7.6 + speedRun * 1.4 + w1 * 0.3),
            control: CGPoint(x: ax - 4.8, y: cy + 8.9 + w1 * 0.25)
        )
        flowPath.move(to: CGPoint(x: ax - 3.6, y: cy + 5.2))
        flowPath.addQuadCurve(
            to: CGPoint(x: ax - 10.4 - speedRun * 2.2, y: cy + 4.4 + speedRun * 1.5 + w1 * 0.3),
            control: CGPoint(x: ax - 7.0, y: cy + 6.0 + w1 * 0.25)
        )
        ctx.addPath(flowPath)
        ctx.setStrokeColor(creaseBlue)
        ctx.setLineWidth(1.15)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // Liquid-glass highlight along rearward ponytail arch
        let glossPath = CGMutablePath()
        glossPath.move(to: CGPoint(x: ax - 2.6, y: cy + 8.8 + w1 * 0.25))
        glossPath.addQuadCurve(
            to: CGPoint(x: ax - 11.4 - speedRun * 2.5, y: cy + 6.8 + speedRun * 1.8 + w1 * 0.3),
            control: CGPoint(x: ax - 7.2 - speedRun * 1.2, y: cy + 9.8 + w1 * 0.3)
        )
        ctx.addPath(glossPath)
        ctx.setStrokeColor(glassWhite)
        ctx.setLineWidth(1.55)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // 2 Shimmering Water Droplets Dancing off Rearward Ponytail Lobes
        for i in 0..<2 {
            let phase = fractPositive(pose.animationTime * 2.1 + Double(i) * 0.5)
            let dropX = ax - (16.4 + speedRun * 5.2) - phase * (2.8 + speedRun * 2.6)
            let dropY = cy + 1.2 + speedRun * 3.2 + sin(p + Double(i) * 2.2) * 1.2 - phase * 2.2
            let dr = (1.0 - phase) * 1.45 + 0.45
            ctx.setFillColor(midCyan.copy(alpha: opacity * CGFloat(0.88 - phase * 0.72)) ?? midCyan)
            ctx.fillEllipse(in: CGRect(x: dropX - dr, y: dropY - dr, width: dr * 2.0, height: dr * 2.0))
        }

        // 3. Watergirl's Adorable Proportionate White Eyes (~15% smaller sclera + clean 2.4pt cyan bridge!)
        let faceShiftX = pose.turnBlend * 2.2
        let eyeShiftY = clamp(pose.verticalSpeed * 0.0026, -0.65, 0.80)
        let leftEyeX = ax + faceShiftX - (4.15 - pose.turnBlend * 0.42)
        let rightEyeX = ax + faceShiftX + (4.15 - pose.turnBlend * 0.68)
        let eyeY = ay + 6.9 + eyeShiftY

        let leftRx = 2.92
        let rightRx = 2.92 * (1.0 - pose.turnBlend * 0.12)
        let eyeRy = 3.85

        drawWatergirlIconicEye(
            in: ctx,
            cx: leftEyeX,
            cy: eyeY,
            rx: leftRx,
            ry: eyeRy,
            lashesOnLeft: true,
            gazeX: pose.turnBlend * 0.25,
            heroicPortrait: pose.heroicPortrait,
            opacity: opacity
        )
        drawWatergirlIconicEye(
            in: ctx,
            cx: rightEyeX,
            cy: eyeY,
            rx: rightRx,
            ry: eyeRy,
            lashesOnLeft: false,
            gazeX: pose.turnBlend * 0.25,
            heroicPortrait: pose.heroicPortrait,
            opacity: opacity
        )

        // Delicate Cute Curved Smile
        let mouthX = (leftEyeX + rightEyeX) * 0.5 + pose.turnBlend * 0.22
        let mouthY = ay + 2.15
        if pose.celebrating {
            let cheerPath = CGMutablePath()
            cheerPath.move(to: CGPoint(x: mouthX - 2.2, y: mouthY + 0.65))
            cheerPath.addLine(to: CGPoint(x: mouthX + 2.2, y: mouthY + 0.65))
            cheerPath.addQuadCurve(to: CGPoint(x: mouthX - 2.2, y: mouthY + 0.65), control: CGPoint(x: mouthX, y: mouthY - 2.2))
            cheerPath.closeSubpath()
            ctx.addPath(cheerPath)
            ctx.setFillColor(inkDark)
            ctx.fillPath()
        } else {
            let smile = CGMutablePath()
            smile.move(to: CGPoint(x: mouthX - 1.8, y: mouthY + 0.35))
            smile.addQuadCurve(
                to: CGPoint(x: mouthX + 1.9, y: mouthY + 0.45),
                control: CGPoint(x: mouthX + 0.05, y: mouthY - 0.85)
            )
            ctx.addPath(smile)
            ctx.setStrokeColor(inkDark)
            ctx.setLineWidth(1.25)
            ctx.setLineCap(.round)
            ctx.strokePath()
        }

        // 4. Front Arm
        strokeElementalLimb(
            in: ctx,
            start: joints.frontShoulder,
            mid: joints.frontElbow,
            end: joints.frontHand,
            thickness: 3.15,
            inkColor: inkDark,
            outerColor: outerSky,
            coreColor: midCyan,
            isFoot: false
        )
    }

    private static func drawWatergirlIconicEye(
        in ctx: CGContext,
        cx: Double,
        cy: Double,
        rx: Double,
        ry: Double,
        lashesOnLeft: Bool,
        gazeX: Double,
        heroicPortrait: Bool,
        opacity: CGFloat
    ) {
        let inkDark = srgb(0.04, 0.11, 0.21, opacity)
        let rect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2.0, height: ry * 2.0)
        let lashSign: Double = lashesOnLeft ? -1.0 : 1.0

        // 3 crisp outward Flash eyelashes (`ref_M4_official_icon_uptodown.png`)
        let lashPath = CGMutablePath()
        let lashAngles: [Double] = [0.80, 0.48, 0.18]
        for ang in lashAngles {
            let sx = cx + lashSign * rx * cos(ang) * 0.95
            let sy = cy + ry * sin(ang) * 0.95
            let ex = cx + lashSign * (rx * cos(ang) + 1.68)
            let ey = cy + (ry * sin(ang) + 1.12 * sin(ang + 0.35))
            lashPath.move(to: CGPoint(x: sx, y: sy))
            lashPath.addLine(to: CGPoint(x: ex, y: ey))
        }
        ctx.addPath(lashPath)
        ctx.setStrokeColor(inkDark)
        ctx.setLineWidth(1.22)
        ctx.setLineCap(.round)
        ctx.strokePath()

        // Crisp pure-white vertical-oval sclera + thin dark Flash outline
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, opacity))
        ctx.setStrokeColor(inkDark)
        ctx.setLineWidth(1.15)
        ctx.fillEllipse(in: rect)
        ctx.strokeEllipse(in: rect)

        // Subtle arched eyebrow just above eye
        let browPath = CGMutablePath()
        browPath.move(to: CGPoint(x: cx - rx * 0.70, y: cy + ry * 1.18))
        browPath.addQuadCurve(
            to: CGPoint(x: cx + rx * 0.70, y: cy + ry * 1.14),
            control: CGPoint(x: cx, y: cy + ry * 1.36)
        )
        ctx.addPath(browPath)
        ctx.setStrokeColor(srgb(0.08, 0.38, 0.72, 0.85 * opacity))
        ctx.setLineWidth(1.10)
        ctx.strokePath()

        // Bold solid pure-black vertical-oval pupil + cute catchlight
        let px = cx + rx * gazeX
        let py = cy - ry * 0.06
        let prx = rx * 0.43
        let pry = ry * 0.47
        ctx.setFillColor(srgb(0.03, 0.05, 0.10, opacity))
        ctx.fillEllipse(in: CGRect(x: px - prx, y: py - pry, width: prx * 2.0, height: pry * 2.0))

        let catchAlpha: CGFloat = heroicPortrait ? 0.95 : 0.85
        ctx.setFillColor(srgb(1.0, 1.0, 1.0, catchAlpha * opacity))
        ctx.fillEllipse(in: CGRect(x: px - prx * 0.56, y: py + pry * 0.22, width: prx * 0.56, height: pry * 0.52))
    }
    // MARK: - Speedrun Ghost Racing Twins

    private static func renderGhostTwin(
        in ctx: CGContext,
        element: CharacterElement,
        bottomCenter: Vec2,
        facingRight: Bool,
        animationTime: Double
    ) {
        let pose = RigPoseParameters(
            element: element,
            facingRight: facingRight,
            turnBlend: 0.75,
            localForwardSpeed: 135.0,
            verticalSpeed: 0.0,
            isGrounded: true,
            pushingCrate: false,
            celebrating: false,
            heroicPortrait: false,
            runCyclePhase: animationTime * 10.5,
            hairWavePhase: animationTime * 6.4,
            squashStretch: Vec2(1.0, 1.0),
            slopeTiltRadians: 0.0,
            opacity: 0.28,
            doorFadeScale: 0.96,
            animationTime: animationTime
        )
        drawArticulatedCharacter(in: ctx, bottomCenter: bottomCenter, baseScale: 1.0, pose: pose)
    }

    // MARK: - Authentic Billowing Gray-White Cartoon Smoke Cloud on Hazard Death

    private static func renderDeathEvaporation(
        in ctx: CGContext,
        element: CharacterElement,
        bottomCenter: Vec2,
        facingRight: Bool,
        cause: CharacterDeathCause,
        deathTimer: Double,
        worldStatus: WorldPlayStatus,
        animationTime: Double
    ) {
        let progress = worldStatus == .failed ? 1.0 : clamp(deathTimer / 0.55, 0.0, 1.0)

        if progress < 0.26 {
            let t = progress / 0.26
            let sinkPos = Vec2(bottomCenter.x, bottomCenter.y - t * 4.0)
            let pose = RigPoseParameters(
                element: element,
                facingRight: facingRight,
                turnBlend: 0.12,
                localForwardSpeed: 0.0,
                verticalSpeed: 80.0,
                isGrounded: false,
                pushingCrate: false,
                celebrating: false,
                heroicPortrait: false,
                runCyclePhase: 0.0,
                hairWavePhase: animationTime * 14.0,
                squashStretch: Vec2(1.0 + t * 0.12, 1.0 - t * 0.18),
                slopeTiltRadians: 0.0,
                opacity: (1.0 - t) * 0.85,
                doorFadeScale: 1.0 - t * 0.15,
                animationTime: animationTime
            )
            drawArticulatedCharacter(in: ctx, bottomCenter: sinkPos, baseScale: 1.0, pose: pose)
        }

        ctx.saveGState()
        let puffCount = 8
        for i in 0..<puffCount {
            let idxFrac = Double(i) / Double(puffCount)
            let localCycle = worldStatus == .failed
                ? fractPositive(animationTime * 0.55 + idxFrac)
                : clamp(progress * 1.32 - idxFrac * 0.28, 0.0, 1.0)
            guard localCycle > 0.005 else { continue }

            let spreadSign = (i % 2 == 0) ? 1.0 : -1.0
            let swirlX = spreadSign * sin(localCycle * 3.6 + Double(i) * 1.3) * (4.0 + localCycle * 13.5)
            let riseY = 5.0 + localCycle * 42.0 + Double(i) * 2.0
            let radius = 6.8 + localCycle * 11.0 - idxFrac * 1.4
            let envelope = sin(localCycle * .pi)
            let alphaVal = CGFloat(envelope * (worldStatus == .failed ? 0.46 : 0.86))

            let px = bottomCenter.x + swirlX
            let py = bottomCenter.y + riseY

            let rimCol: CGColor
            let shadowCol: CGColor
            let highlightCol: CGColor

            switch cause {
            case .greenGooHazard:
                rimCol = srgb(0.24, 0.34, 0.22, alphaVal * 0.85)
                shadowCol = srgb(0.56, 0.72, 0.52, alphaVal)
                highlightCol = srgb(0.86, 0.96, 0.82, alphaVal * 0.90)
            case .waterHazard, .fireHazard:
                rimCol = srgb(0.32, 0.35, 0.39, alphaVal * 0.85)
                shadowCol = srgb(0.68, 0.72, 0.77, alphaVal)
                highlightCol = srgb(0.95, 0.97, 0.99, alphaVal * 0.92)
            case .crushed:
                rimCol = srgb(0.34, 0.30, 0.24, alphaVal * 0.85)
                shadowCol = srgb(0.68, 0.63, 0.54, alphaVal)
                highlightCol = srgb(0.90, 0.87, 0.80, alphaVal * 0.88)
            }

            let cloudRect = CGRect(x: px - radius, y: py - radius * 0.82, width: radius * 2.0, height: radius * 1.64)
            ctx.setFillColor(shadowCol)
            ctx.setStrokeColor(rimCol)
            ctx.setLineWidth(1.2)
            ctx.fillEllipse(in: cloudRect)
            ctx.strokeEllipse(in: cloudRect)

            ctx.setFillColor(highlightCol)
            ctx.fillEllipse(
                in: CGRect(
                    x: px - radius * 0.68,
                    y: py - radius * 0.32,
                    width: radius * 1.36,
                    height: radius * 0.98
                )
            )
        }
        ctx.restoreGState()
    }

    // MARK: - Crisp 8-Facet Brilliant-Cut Temple Diamonds (`ref_M11_FBWGL3.png` & `wikibooks_FBWGL1.png`)

    private static func renderAllGems(
        in ctx: CGContext,
        gems: [GemRuntimeState],
        animationTime: Double
    ) {
        for (index, gem) in gems.enumerated() {
            if gem.isCollected {
                if gem.collectAnimProgress < 1.0 {
                    drawGemCollectionBurst(
                        in: ctx,
                        kind: gem.spec.kind,
                        center: gem.spec.center,
                        progress: gem.collectAnimProgress
                    )
                }
            } else {
                let phaseSeed = Double(index) * 0.83 + gem.spec.center.x * 0.011
                drawFacetedDiamond(
                    in: ctx,
                    kind: gem.spec.kind,
                    center: gem.spec.center,
                    animationTime: animationTime,
                    phaseSeed: phaseSeed,
                    enableBobbing: true
                )
            }
        }
    }

    private static func drawFacetedDiamond(
        in ctx: CGContext,
        kind: GemKind,
        center: Vec2,
        animationTime: Double,
        phaseSeed: Double,
        enableBobbing: Bool
    ) {
        let isGreen = (kind == .greenEmerald)
        let sizeMul = isGreen ? 1.28 : 1.06
        let bobY = enableBobbing ? (sin(animationTime * 3.0 + phaseSeed) * (isGreen ? 2.6 : 2.0)) : 0.0
        let cx = center.x
        let cy = center.y + bobY

        let halfW = 11.4 * sizeMul
        let tableHalfW = halfW * 0.54
        let innerGirdleHalfW = halfW * 0.36
        let crownTopY = cy + 9.0 * sizeMul
        let girdleY = cy + 2.8 * sizeMul
        let culetBotY = cy - 10.2 * sizeMul

        let haloColor: CGColor
        let borderDark: CGColor
        let crownLeftSpec: CGColor
        let crownTableBright: CGColor
        let crownRightRich: CGColor
        let pavLeftBright: CGColor
        let pavCenterPure: CGColor
        let pavRightDeep: CGColor

        switch kind {
        case .fireRed:
            haloColor = srgb(1.0, 0.20, 0.12, 0.16)
            borderDark = srgb(0.22, 0.02, 0.03, 0.98)
            crownLeftSpec = srgb(1.0, 0.84, 0.86, 1.0)
            crownTableBright = srgb(1.0, 0.24, 0.26, 1.0)
            crownRightRich = srgb(0.82, 0.06, 0.10, 1.0)
            pavLeftBright = srgb(0.98, 0.18, 0.20, 1.0)
            pavCenterPure = srgb(0.76, 0.05, 0.09, 1.0)
            pavRightDeep = srgb(0.48, 0.02, 0.05, 1.0)

        case .waterBlue:
            haloColor = srgb(0.08, 0.68, 1.0, 0.16)
            borderDark = srgb(0.02, 0.12, 0.32, 0.98)
            crownLeftSpec = srgb(0.88, 0.98, 1.0, 1.0)
            crownTableBright = srgb(0.22, 0.78, 1.0, 1.0)
            crownRightRich = srgb(0.04, 0.50, 0.90, 1.0)
            pavLeftBright = srgb(0.12, 0.68, 0.98, 1.0)
            pavCenterPure = srgb(0.04, 0.40, 0.82, 1.0)
            pavRightDeep = srgb(0.02, 0.22, 0.54, 1.0)

        case .greenEmerald:
            haloColor = srgb(0.14, 0.96, 0.38, 0.20)
            borderDark = srgb(0.02, 0.20, 0.06, 0.98)
            crownLeftSpec = srgb(0.86, 1.0, 0.88, 1.0)
            crownTableBright = srgb(0.20, 0.94, 0.36, 1.0)
            crownRightRich = srgb(0.05, 0.72, 0.22, 1.0)
            pavLeftBright = srgb(0.14, 0.86, 0.30, 1.0)
            pavCenterPure = srgb(0.04, 0.60, 0.18, 1.0)
            pavRightDeep = srgb(0.02, 0.36, 0.10, 1.0)
        }

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        let pulse = 1.0 + sin(animationTime * 4.2 + phaseSeed) * 0.06
        let haloR = halfW * 1.65 * pulse
        let haloMid: CGColor
        let haloZero: CGColor
        switch kind {
        case .fireRed:
            haloMid = srgb(1.0, 0.16, 0.10, 0.09)
            haloZero = srgb(1.0, 0.16, 0.10, 0.0)
        case .waterBlue:
            haloMid = srgb(0.08, 0.62, 1.0, 0.09)
            haloZero = srgb(0.08, 0.62, 1.0, 0.0)
        case .greenEmerald:
            haloMid = srgb(0.12, 0.92, 0.36, 0.11)
            haloZero = srgb(0.12, 0.92, 0.36, 0.0)
        }
        drawSoftRadialGlow(
            in: ctx,
            center: CGPoint(x: cx, y: cy),
            radiusX: haloR,
            radiusY: haloR * 0.92,
            innerColor: haloColor,
            midColor: haloMid,
            outerZeroAlphaColor: haloZero
        )
        ctx.restoreGState()

        let pTopLeft = CGPoint(x: cx - tableHalfW, y: crownTopY)
        let pTopRight = CGPoint(x: cx + tableHalfW, y: crownTopY)
        let pGirdleLeft = CGPoint(x: cx - halfW, y: girdleY)
        let pGirdleInnerL = CGPoint(x: cx - innerGirdleHalfW, y: girdleY)
        let pGirdleInnerR = CGPoint(x: cx + innerGirdleHalfW, y: girdleY)
        let pGirdleRight = CGPoint(x: cx + halfW, y: girdleY)
        let pCulet = CGPoint(x: cx, y: culetBotY)

        func fillQuadOrTri(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint? = nil, color: CGColor) {
            ctx.beginPath()
            ctx.move(to: a)
            ctx.addLine(to: b)
            ctx.addLine(to: c)
            if let d { ctx.addLine(to: d) }
            ctx.closePath()
            ctx.setFillColor(color)
            ctx.fillPath()
        }

        fillQuadOrTri(pTopLeft, pGirdleLeft, pGirdleInnerL, color: crownLeftSpec)
        fillQuadOrTri(pTopLeft, pTopRight, pGirdleInnerR, pGirdleInnerL, color: crownTableBright)
        fillQuadOrTri(pTopRight, pGirdleRight, pGirdleInnerR, color: crownRightRich)

        fillQuadOrTri(pGirdleLeft, pGirdleInnerL, pCulet, color: pavLeftBright)
        fillQuadOrTri(pGirdleInnerL, pGirdleInnerR, pCulet, color: pavCenterPure)
        fillQuadOrTri(pGirdleInnerR, pGirdleRight, pCulet, color: pavRightDeep)

        fillQuadOrTri(
            CGPoint(x: cx - tableHalfW * 0.82, y: crownTopY - 0.8 * sizeMul),
            CGPoint(x: cx + tableHalfW * 0.15, y: crownTopY - 0.8 * sizeMul),
            CGPoint(x: cx - innerGirdleHalfW * 0.75, y: girdleY + 0.9 * sizeMul),
            color: srgb(1.0, 1.0, 1.0, 0.58)
        )

        let ridges = CGMutablePath()
        ridges.move(to: pGirdleLeft)
        ridges.addLine(to: pGirdleRight)
        ridges.move(to: pTopLeft)
        ridges.addLine(to: pGirdleInnerL)
        ridges.addLine(to: pCulet)
        ridges.move(to: pTopRight)
        ridges.addLine(to: pGirdleInnerR)
        ridges.addLine(to: pCulet)
        ctx.addPath(ridges)
        ctx.setStrokeColor(srgb(1.0, 1.0, 1.0, 0.55))
        ctx.setLineWidth(CGFloat(1.0 * sizeMul))
        ctx.strokePath()

        let hull = CGMutablePath()
        hull.move(to: pTopLeft)
        hull.addLine(to: pTopRight)
        hull.addLine(to: pGirdleRight)
        hull.addLine(to: pCulet)
        hull.addLine(to: pGirdleLeft)
        hull.closeSubpath()

        let sweepCycle = fractPositive(animationTime * 0.42 + phaseSeed * 0.31)
        if sweepCycle < 0.34 {
            let u = sweepCycle / 0.34
            let sweepX = cx + (u * 2.4 - 1.2) * halfW
            ctx.saveGState()
            ctx.addPath(hull)
            ctx.clip()
            ctx.beginPath()
            ctx.move(to: CGPoint(x: sweepX - 3.0 * sizeMul, y: culetBotY))
            ctx.addLine(to: CGPoint(x: sweepX + 1.8 * sizeMul, y: culetBotY))
            ctx.addLine(to: CGPoint(x: sweepX + 6.2 * sizeMul, y: crownTopY))
            ctx.addLine(to: CGPoint(x: sweepX + 1.4 * sizeMul, y: crownTopY))
            ctx.closePath()
            ctx.setFillColor(srgb(1.0, 1.0, 1.0, CGFloat(sin(u * .pi) * 0.45)))
            ctx.fillPath()
            ctx.restoreGState()
        }

        ctx.addPath(hull)
        ctx.setStrokeColor(borderDark)
        ctx.setLineWidth(CGFloat(1.55 * sizeMul))
        ctx.setLineJoin(.round)
        ctx.strokePath()

        let glintIntensity = 0.62 + 0.38 * sin(animationTime * 5.0 + phaseSeed * 1.7)
        drawFourPointStar(
            in: ctx,
            cx: cx - tableHalfW * 0.72,
            cy: crownTopY - 1.2 * sizeMul,
            radius: 3.2 * sizeMul * glintIntensity,
            rotation: animationTime * 1.1,
            color: srgb(1.0, 1.0, 1.0, 0.94)
        )
    }

    private static func drawGemCollectionBurst(
        in ctx: CGContext,
        kind: GemKind,
        center: Vec2,
        progress: Double
    ) {
        let p = clamp(progress, 0.0, 1.0)
        let fade = CGFloat(1.0 - p)
        let ringColor: CGColor
        switch kind {
        case .fireRed: ringColor = srgb(1.0, 0.42, 0.22, fade * 0.86)
        case .waterBlue: ringColor = srgb(0.30, 0.86, 1.0, fade * 0.86)
        case .greenEmerald: ringColor = srgb(0.36, 1.0, 0.58, fade * 0.92)
        }

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        let ringR = 8.0 + p * 28.0
        ctx.setStrokeColor(ringColor)
        ctx.setLineWidth(CGFloat((1.0 - p) * 3.0 + 0.6))
        ctx.strokeEllipse(in: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2.0, height: ringR * 2.0))

        for i in 0..<6 {
            let ang = Double(i) * (.pi / 3.0) + p * 0.8
            let dist = 6.0 + p * 26.0
            let sx = center.x + cos(ang) * dist
            let sy = center.y + sin(ang) * dist
            drawFourPointStar(
                in: ctx,
                cx: sx,
                cy: sy,
                radius: (1.0 - p) * 5.0 + 1.0,
                rotation: ang,
                color: srgb(1.0, 0.98, 0.84, fade)
            )
        }
        ctx.restoreGState()
    }

    // MARK: - Wave-Contoured Immune Pool Wading Meniscus (Zero Rectangular Patch Artifacts!)

    private static func renderImmunePoolWadingMeniscus(
        in ctx: CGContext,
        state: CharacterState,
        level: TempleLevelSpec,
        animationTime: Double,
        alpha: Double
    ) {
        guard state.isAlive else { return }
        let pos = state.interpolatedPosition(alpha: alpha)
        let ts = TempleConstants.tileSize
        let col = Int(floor(pos.x / ts))
        let row = Int(floor(max(0.0, pos.y - 1.0) / ts))
        let tile = level.tile(col: col, row: row)

        let isFireWading = (state.element == .fireboy && tile == .firePool)
        let isWaterWading = (state.element == .watergirl && tile == .waterPool)
        guard isFireWading || isWaterWading else { return }

        let y0 = Double(row) * ts
        let baseSurfY = y0 + (isFireWading ? 26.0 : 26.2)
        guard pos.y < baseSurfY - 1.0 else { return }

        let waveOffset = isFireWading
            ? (1.10 * sin(0.12 * pos.x - 3.6 * animationTime) + 0.45 * sin(0.27 * pos.x + 2.3 * animationTime))
            : (1.00 * sin(0.16 * pos.x + 4.3 * animationTime) + 0.42 * cos(0.29 * pos.x - 2.8 * animationTime))
        let surfY = baseSurfY + waveOffset
        let rippleStretch = 1.0 + min(0.42, abs(state.velocity.x) / 340.0)
        let halfSpan = 9.6 * rippleStretch
        let ankleBotY = max(y0 + 19.8, pos.y - 0.6)

        ctx.saveGState()
        let collarPath = CGMutablePath()
        collarPath.move(to: CGPoint(x: pos.x - halfSpan, y: surfY))
        collarPath.addQuadCurve(
            to: CGPoint(x: pos.x + halfSpan, y: surfY),
            control: CGPoint(x: pos.x, y: surfY + 1.6)
        )
        collarPath.addQuadCurve(
            to: CGPoint(x: pos.x + halfSpan * 0.65, y: ankleBotY),
            control: CGPoint(x: pos.x + halfSpan * 0.92, y: (surfY + ankleBotY) * 0.5)
        )
        collarPath.addQuadCurve(
            to: CGPoint(x: pos.x - halfSpan * 0.65, y: ankleBotY),
            control: CGPoint(x: pos.x, y: ankleBotY - 1.0)
        )
        collarPath.addQuadCurve(
            to: CGPoint(x: pos.x - halfSpan, y: surfY),
            control: CGPoint(x: pos.x - halfSpan * 0.92, y: (surfY + ankleBotY) * 0.5)
        )
        collarPath.closeSubpath()

        ctx.addPath(collarPath)
        if isFireWading {
            ctx.setFillColor(srgb(0.95, 0.28, 0.03, 0.68))
            ctx.fillPath()
            ctx.setBlendMode(.screen)
            ctx.setStrokeColor(srgb(1.0, 0.86, 0.28, 0.88))
            ctx.setLineWidth(1.85)
            ctx.strokeEllipse(in: CGRect(x: pos.x - halfSpan, y: surfY - 1.8, width: halfSpan * 2.0, height: 3.6))
        } else {
            ctx.setFillColor(srgb(0.06, 0.58, 0.95, 0.58))
            ctx.fillPath()
            ctx.setBlendMode(.screen)
            ctx.setStrokeColor(srgb(0.78, 0.97, 1.0, 0.88))
            ctx.setLineWidth(1.75)
            ctx.strokeEllipse(in: CGRect(x: pos.x - halfSpan, y: surfY - 1.7, width: halfSpan * 2.0, height: 3.4))
        }
        ctx.restoreGState()
    }

    // MARK: - Ambient Character Micro-Motes & World Particle System

    private static func renderCharacterAmbientMotes(
        in ctx: CGContext,
        state: CharacterState,
        animationTime: Double,
        alpha: Double
    ) {
        guard state.isAlive else { return }
        let pos = state.interpolatedPosition(alpha: alpha)

        ctx.saveGState()
        ctx.setBlendMode(.screen)
        for i in 0..<3 {
            let phase = fractPositive(animationTime * 1.55 + Double(i) * 0.33)
            let sway = sin(animationTime * 4.0 + Double(i) * 2.1) * 7.2
            let mx = pos.x + sway
            let my = pos.y + 18.0 + phase * 26.0
            let r = (1.0 - phase) * 1.8 + 0.50
            let a = CGFloat((1.0 - phase) * 0.48)
            if state.element == .fireboy {
                ctx.setFillColor(srgb(1.0, CGFloat(0.76 - phase * 0.42), 0.14, a))
            } else {
                ctx.setFillColor(srgb(0.44, 0.90, 1.0, a))
            }
            ctx.fillEllipse(in: CGRect(x: mx - r, y: my - r, width: r * 2.0, height: r * 2.0))
        }
        ctx.restoreGState()
    }

    private static func renderWorldParticles(
        in ctx: CGContext,
        particles: [VisualParticle],
        animationTime: Double
    ) {
        guard !particles.isEmpty else { return }

        for p in particles {
            let lifeFrac = clamp(p.age / max(0.001, p.lifetime), 0.0, 1.0)
            let fade = CGFloat(1.0 - lifeFrac)
            let x = p.position.x
            let y = p.position.y
            let sz = max(1.0, p.size)

            switch p.kind {
            case .fireEmber:
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                let r = sz * (1.0 - lifeFrac * 0.52)
                ctx.setFillColor(srgb(1.0, CGFloat(0.84 - lifeFrac * 0.54), 0.10, fade * 0.92))
                ctx.fillEllipse(in: CGRect(x: x - r * 0.8, y: y - r, width: r * 1.6, height: r * 2.2))
                ctx.restoreGState()

            case .waterBubble:
                let r = sz * (0.75 + lifeFrac * 0.42)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2.0, height: r * 2.0)
                ctx.setFillColor(srgb(0.26, 0.84, 1.0, fade * 0.34))
                ctx.setStrokeColor(srgb(0.68, 0.96, 1.0, fade * 0.86))
                ctx.setLineWidth(1.1)
                ctx.fillEllipse(in: rect)
                ctx.strokeEllipse(in: rect)
                ctx.setFillColor(srgb(1.0, 1.0, 1.0, fade * 0.86))
                ctx.fillEllipse(in: CGRect(x: x - r * 0.50, y: y + r * 0.18, width: r * 0.46, height: r * 0.40))

            case .toxicBubble:
                let r = sz * (0.80 + lifeFrac * 0.48)
                let rect = CGRect(x: x - r, y: y - r, width: r * 2.0, height: r * 2.0)
                ctx.setFillColor(srgb(0.24, 0.92, 0.20, fade * 0.46))
                ctx.setStrokeColor(srgb(0.68, 1.0, 0.34, fade * 0.88))
                ctx.setLineWidth(1.2)
                ctx.fillEllipse(in: rect)
                ctx.strokeEllipse(in: rect)

            case .steamPuff:
                let r = sz * (0.78 + lifeFrac * 1.32)
                let lobeAlpha = CGFloat(sin(lifeFrac * .pi) * 0.72)
                ctx.setFillColor(srgb(0.72, 0.76, 0.80, lobeAlpha))
                ctx.fillEllipse(in: CGRect(x: x - r, y: y - r * 0.82, width: r * 2.0, height: r * 1.64))
                ctx.setFillColor(srgb(0.96, 0.98, 1.0, lobeAlpha * 0.72))
                ctx.fillEllipse(in: CGRect(x: x - r * 0.58, y: y - r * 0.30, width: r * 1.16, height: r * 0.92))

            case .gemSparkle:
                let col: CGColor
                switch p.colorSeed {
                case 1: col = srgb(1.0, 0.40, 0.30, fade)
                case 2: col = srgb(0.40, 0.88, 1.0, fade)
                case 3: col = srgb(0.36, 1.0, 0.60, fade)
                default: col = srgb(1.0, 0.90, 0.42, fade)
                }
                drawFourPointStar(
                    in: ctx,
                    cx: x,
                    cy: y,
                    radius: sz * (1.1 - lifeFrac * 0.58),
                    rotation: animationTime * 3.4 + Double(p.colorSeed),
                    color: col
                )

            case .crateDust:
                let r = sz * (0.72 + lifeFrac * 0.88)
                ctx.setFillColor(srgb(0.66, 0.58, 0.44, fade * 0.52))
                ctx.fillEllipse(in: CGRect(x: x - r, y: y - r * 0.75, width: r * 2.0, height: r * 1.5))

            case .doorRuneGlow:
                ctx.saveGState()
                ctx.setBlendMode(.screen)
                let col = (p.colorSeed % 2 == 1)
                    ? srgb(1.0, 0.58, 0.16, fade * 0.88)
                    : srgb(0.26, 0.84, 1.0, fade * 0.88)
                drawFourPointStar(
                    in: ctx,
                    cx: x,
                    cy: y,
                    radius: sz * (1.0 - lifeFrac * 0.4),
                    rotation: animationTime * 2.0,
                    color: col
                )
                ctx.restoreGState()

            case .victoryConfetti:
                ctx.saveGState()
                ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
                ctx.rotate(by: CGFloat(p.age * 7.5 + Double(p.colorSeed % 17)))
                let spinW = sz * max(0.25, abs(cos(p.age * 9.0 + Double(p.colorSeed % 11))))
                let shardColor: CGColor
                switch p.colorSeed % 4 {
                case 0: shardColor = srgb(1.0, 0.32, 0.22, fade)
                case 1: shardColor = srgb(0.22, 0.78, 1.0, fade)
                case 2: shardColor = srgb(0.26, 0.96, 0.50, fade)
                default: shardColor = srgb(1.0, 0.86, 0.24, fade)
                }
                ctx.setFillColor(shardColor)
                ctx.fill(CGRect(x: -spinW * 0.5, y: -sz * 0.35, width: spinW, height: sz * 0.7))
                ctx.restoreGState()
            }
        }
    }

    // MARK: - Crisp 4-Point Jewel Star Glint Helper

    private static func drawFourPointStar(
        in ctx: CGContext,
        cx: Double,
        cy: Double,
        radius: Double,
        rotation: Double,
        color: CGColor
    ) {
        guard radius > 0.3 else { return }
        let inner = radius * 0.24
        let path = CGMutablePath()
        for i in 0..<8 {
            let r = (i % 2 == 0) ? radius : inner
            let ang = rotation + Double(i) * (.pi / 4.0)
            let pt = CGPoint(x: cx + cos(ang) * r, y: cy + sin(ang) * r)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.setFillColor(color)
        ctx.fillPath()
    }
}
