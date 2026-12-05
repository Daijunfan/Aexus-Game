import AppKit
import CoreGraphics
import CoreText
import Foundation
import HoboCore

/// M7 — SeethingSwarm 2008 Flash Vector-Comic Character, Boss, City Dump Truck, Prop, Gross Combo & FX Renderer.
/// Assumes caller (`HoboMasterCompositor` / `HoboUIRenderer`) has configured a top-left `(0, 0) -> (600, 470)` logical coordinate space.
public enum HoboCharacterAndFXRenderer {

    // MARK: - Public Entry Points

    /// 按 2.5D groundY 纵深排序绘制所有街道道具、尸体/倒地角色、流浪汉主角、市民/警察/Boss、垃圾车 Boss、体液弹体与漫画打击特效
    public static func renderWorldEntities(
        in ctx: CGContext,
        state: HoboGameState
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        let camX = state.cameraX
        var queue: [DepthRenderItem] = []
        queue.reserveCapacity(state.enemies.count + state.props.count + state.projectiles.count + 4)

        // 1. Props (intact, thrown, or freshly broken)
        for prop in state.props {
            let sx = prop.x - camX
            if sx < -140 || sx > 740 { continue }
            if prop.isBroken && prop.breakTimer <= 0 && prop.vz == 0 {
                // Broken debris stays slightly behind standing fighters
                queue.append(DepthRenderItem(depthY: prop.groundY - 8.0, orderBias: 0, payload: .prop(prop)))
            } else {
                let bias = prop.isThrown ? 2 : 0
                queue.append(DepthRenderItem(depthY: prop.groundY, orderBias: bias, payload: .prop(prop)))
            }
        }

        // 2. Enemies & Bosses (including fallen/fading corpses and City Dump Truck)
        for enemy in state.enemies {
            let margin = enemy.archetype.isVehicle ? 280.0 : 140.0
            let sx = enemy.x - camX
            if sx < -margin || sx > 600.0 + margin { continue }
            if enemy.aiState == .defeated && enemy.corpseFadeTimer <= 0.01 { continue }

            let isFallen = (enemy.aiState == .defeated || enemy.aiState == .knockdown) && !enemy.archetype.isVehicle
            let depth = isFallen ? (enemy.groundY - 10.0) : enemy.groundY
            let bias = isFallen ? -1 : 1
            queue.append(DepthRenderItem(depthY: depth, orderBias: bias, payload: .enemy(enemy)))
        }

        // 3. Player (Hobo)
        let playerFallen = (state.player.moveState == .knockdown)
        queue.append(
            DepthRenderItem(
                depthY: playerFallen ? (state.player.groundY - 6.0) : state.player.groundY,
                orderBias: 2,
                payload: .player(state.player)
            )
        )

        // 4. Bodily-fluid & Sonic Projectiles
        for proj in state.projectiles {
            let sx = proj.x - camX
            if sx < -240 || sx > 840 { continue }
            queue.append(DepthRenderItem(depthY: proj.groundY + 3.5, orderBias: 3, payload: .projectile(proj)))
        }

        queue.sort { lhs, rhs in
            if abs(lhs.depthY - rhs.depthY) > 0.001 {
                return lhs.depthY < rhs.depthY
            }
            return lhs.orderBias < rhs.orderBias
        }

        // Execute painter's algorithm back-to-front
        for item in queue {
            switch item.payload {
            case .prop(let prop):
                drawStreetProp(in: ctx, prop: prop, cameraX: camX, frameTick: state.frameTick)
            case .enemy(let enemy):
                if enemy.archetype == .bossCityDumpTruck {
                    drawCityDumpTruckBoss(in: ctx, enemy: enemy, cameraX: camX, frameTick: state.frameTick)
                } else {
                    drawHumanoidEnemy(in: ctx, enemy: enemy, cameraX: camX, frameTick: state.frameTick)
                }
            case .player(let player):
                drawHoboPlayer(in: ctx, player: player, cameraX: camX, frameTick: state.frameTick)
            case .projectile(let proj):
                drawGrossProjectile(in: ctx, projectile: proj, cameraX: camX, frameTick: state.frameTick)
            }
        }

        // 5. Foreground Comic FX Particles ("POW!", "SMACK!", "CLANG!", smoke, fireballs, dizzy stars, Zzz)
        for particle in state.particles {
            drawFXParticle(in: ctx, particle: particle, cameraX: camX, frameTick: state.frameTick)
        }
    }

    /// 绘制主角或任意敌种/Boss 的半身头像（用于左上/右上 HUD 74×92 头像框、标题页右侧巨幅立绘、连招卡片演示）
    public static func renderCharacterPortrait(
        in ctx: CGContext,
        rect: CGRect,
        archetype: HoboPortraitSubject,
        expression: HoboExpression,
        facingRight: Bool
    ) {
        guard rect.width > 4, rect.height > 4 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.clip(to: rect)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        switch archetype {
        case .hobo:
            drawHoboPortrait(in: ctx, rect: rect, expression: expression, facingRight: facingRight)
        case .enemy(let enemyArch):
            if enemyArch == .bossCityDumpTruck {
                drawDumpTruckPortrait(in: ctx, rect: rect, expression: expression, facingRight: facingRight)
            } else {
                drawEnemyBustPortrait(
                    in: ctx,
                    rect: rect,
                    archetype: enemyArch,
                    expression: expression,
                    facingRight: facingRight
                )
            }
        }
    }

    // MARK: - Internal Depth Sorting Types

    private enum RenderPayload {
        case prop(HoboPropState)
        case enemy(HoboEnemyState)
        case player(HoboPlayerState)
        case projectile(HoboProjectileState)
    }

    private struct DepthRenderItem {
        let depthY: Double
        let orderBias: Int
        let payload: RenderPayload
    }

    // MARK: - Color & Vector Ink Primitives (Zero Global Mutable State)

    @inline(__always)
    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
    }

    private static var inkBlack: CGColor { rgb(18, 15, 14) }
    private static var pureWhite: CGColor { rgb(255, 255, 255) }
    private static var inkDarkCrimson: CGColor { rgb(122, 12, 0) }
    private static var hoboSkin: CGColor { rgb(255, 206, 156) }
    private static var hoboSkinShade: CGColor { rgb(236, 165, 102) }
    private static var hoboTankWhite: CGColor { rgb(252, 252, 250) }
    private static var hoboTankShade: CGColor { rgb(208, 211, 216) }
    private static var hoboJeansBlue: CGColor { rgb(46, 118, 188) }
    private static var hoboJeansShade: CGColor { rgb(28, 78, 134) }

    private static func fillAndStrokeRect(
        _ ctx: CGContext,
        rect: CGRect,
        cornerRadius: CGFloat = 0,
        fill: CGColor,
        stroke: CGColor = CGColor(srgbRed: 0.07, green: 0.06, blue: 0.05, alpha: 1.0),
        lineWidth: CGFloat = 2.4
    ) {
        guard rect.width > 0, rect.height > 0 else { return }
        let path: CGPath
        if cornerRadius > 0 {
            let r = min(cornerRadius, min(rect.width, rect.height) * 0.5)
            path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        } else {
            path = CGPath(rect: rect, transform: nil)
        }
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        if lineWidth > 0 {
            ctx.addPath(path)
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
    }

    private static func fillAndStrokeEllipse(
        _ ctx: CGContext,
        rect: CGRect,
        fill: CGColor,
        stroke: CGColor = CGColor(srgbRed: 0.07, green: 0.06, blue: 0.05, alpha: 1.0),
        lineWidth: CGFloat = 2.4
    ) {
        guard rect.width > 0, rect.height > 0 else { return }
        ctx.setFillColor(fill)
        ctx.fillEllipse(in: rect)
        if lineWidth > 0 {
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(lineWidth)
            ctx.strokeEllipse(in: rect)
        }
    }

    private static func fillAndStrokePath(
        _ ctx: CGContext,
        path: CGPath,
        fill: CGColor,
        stroke: CGColor = CGColor(srgbRed: 0.07, green: 0.06, blue: 0.05, alpha: 1.0),
        lineWidth: CGFloat = 2.4
    ) {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        if lineWidth > 0 {
            ctx.addPath(path)
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(lineWidth)
            ctx.strokePath()
        }
    }

    private static func strokeLine(
        _ ctx: CGContext,
        from p0: CGPoint,
        to p1: CGPoint,
        color: CGColor,
        width: CGFloat
    ) {
        ctx.beginPath()
        ctx.move(to: p0)
        ctx.addLine(to: p1)
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.strokePath()
    }

    private static func drawGroundShadow(
        _ ctx: CGContext,
        centerX: CGFloat,
        groundY: CGFloat,
        zHeight: CGFloat,
        baseWidth: CGFloat,
        baseHeight: CGFloat = 13.0
    ) {
        let liftScale = max(0.45, 1.0 - min(0.5, zHeight / 140.0))
        let w = baseWidth * liftScale
        let h = baseHeight * liftScale
        let alpha = 0.34 * liftScale
        ctx.saveGState()
        ctx.setFillColor(rgb(0, 0, 0, alpha))
        ctx.fillEllipse(in: CGRect(x: centerX - w * 0.5, y: groundY - h * 0.5, width: w, height: h))
        ctx.restoreGState()
    }

    /// Thread-safe pure CoreText vector glyph renderer that ALWAYS draws upright text in top-left (+Y down) CGContext,
    /// even if parent transform flipped X for left-facing characters/trucks (`counterFlipX: true`).
    private static func drawComicLabel(
        _ ctx: CGContext,
        text: String,
        center: CGPoint,
        fontSize: CGFloat,
        fillTop: CGColor,
        fillBottom: CGColor? = nil,
        strokeColor: CGColor = CGColor(srgbRed: 0.07, green: 0.06, blue: 0.05, alpha: 1.0),
        strokeWidth: CGFloat = 2.6,
        tiltRadians: CGFloat = 0,
        counterFlipX: Bool = false
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, fontSize > 2 else { return }

        let font = CTFontCreateWithName("Impact" as CFString, fontSize, nil)
        let attrKey = NSAttributedString.Key(kCTFontAttributeName as String)
        let nsAttr = NSAttributedString(string: trimmed, attributes: [attrKey: font])
        let line = CTLineCreateWithAttributedString(nsAttr as CFAttributedString)
        guard let runs = CTLineGetGlyphRuns(line) as? [CTRun], !runs.isEmpty else { return }

        let glyphPath = CGMutablePath()
        for run in runs {
            let count = CTRunGetGlyphCount(run)
            guard count > 0 else { continue }
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRangeMake(0, count), &glyphs)
            CTRunGetPositions(run, CFRangeMake(0, count), &positions)
            for i in 0..<count {
                if let gp = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    let transform = CGAffineTransform(translationX: positions[i].x, y: -positions[i].y)
                        .scaledBy(x: 1.0, y: -1.0)
                    glyphPath.addPath(gp, transform: transform)
                }
            }
        }

        guard !glyphPath.isEmpty else { return }
        let bounds = glyphPath.boundingBoxOfPath
        guard !bounds.isNull, !bounds.isInfinite, bounds.width > 0.1, bounds.height > 0.1 else { return }

        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: center.x, y: center.y)
        if counterFlipX {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }
        if abs(tiltRadians) > 0.001 {
            ctx.rotate(by: tiltRadians)
        }
        ctx.translateBy(x: -bounds.midX, y: -bounds.midY)

        if strokeWidth > 0 {
            ctx.saveGState()
            ctx.translateBy(x: strokeWidth * 0.45, y: strokeWidth * 0.55)
            ctx.addPath(glyphPath)
            ctx.setFillColor(rgb(0, 0, 0, 0.35))
            ctx.fillPath()
            ctx.restoreGState()

            ctx.addPath(glyphPath)
            ctx.setStrokeColor(strokeColor)
            ctx.setLineWidth(strokeWidth)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }

        if let bottom = fillBottom,
           let space = CGColorSpace(name: CGColorSpace.sRGB),
           let grad = CGGradient(colorsSpace: space, colors: [fillTop, bottom] as CFArray, locations: [0.0, 1.0]) {
            ctx.saveGState()
            ctx.addPath(glyphPath)
            ctx.clip()
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: bounds.midX, y: bounds.minY),
                end: CGPoint(x: bounds.midX, y: bounds.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
            ctx.restoreGState()
        } else {
            ctx.addPath(glyphPath)
            ctx.setFillColor(fillTop)
            ctx.fillPath()
        }
    }

    // MARK: - 1. Hobo Protagonist Full 21-State Flash Articulated Rig

    private static func drawHoboPlayer(
        in ctx: CGContext,
        player: HoboPlayerState,
        cameraX: Double,
        frameTick: Int
    ) {
        let sx = CGFloat(player.x - cameraX)
        let gy = CGFloat(player.groundY)
        let zh = CGFloat(max(0, player.zHeight))
        let footY = gy - zh

        drawGroundShadow(ctx, centerX: sx, groundY: gy, zHeight: zh, baseWidth: 52.0, baseHeight: 14.0)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        // Subtle hit-flash tint during invulnerability without ever turning invisible
        if player.invulnerableTimer > 0 && (frameTick / 4) % 2 == 1 {
            ctx.setAlpha(0.76)
        }

        let t = CGFloat(frameTick) * 0.14
        let progress: CGFloat = player.moveDuration > 0.001
            ? CGFloat(min(1.0, max(0.0, player.moveTimer / player.moveDuration)))
            : 0.5

        // For fartSA & poopSAS, Hobo turns his back to the target so his butt aims toward facingRight!
        let reverseBodyForButtAttack: Bool
        if case .combo(let cid) = player.moveState, (cid == .fartSA || cid == .poopSAS) {
            reverseBodyForButtAttack = true
        } else {
            reverseBodyForButtAttack = false
        }

        let effectiveFacingRight = reverseBodyForButtAttack ? !player.facingRight : player.facingRight

        ctx.translateBy(x: sx, y: footY)
        if !effectiveFacingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }

        // Handle special full-body horizontal states first
        switch player.moveState {
        case .knockdown:
            drawHoboKnockdownPose(in: ctx, progress: progress)
            return
        case .dashBellySlam:
            drawHoboDashBellySlamPose(in: ctx, progress: progress, tick: t)
            return
        case .dashSlideKick:
            drawHoboDashSlideKickPose(in: ctx, progress: progress, tick: t)
            return
        default:
            break
        }

        // Compute skeletal rig parameters in canonical right-facing local space (feet at y = 0, head around y = -82)
        var bodyBob: CGFloat = sin(t * 0.7) * 1.4
        var torsoLean: CGFloat = 0.04
        var bellyBulge: CGFloat = 0.0
        var buttBulge: CGFloat = 0.0
        var squatY: CGFloat = 0.0

        var leftFoot = CGPoint(x: -11, y: -2)
        var rightFoot = CGPoint(x: 12, y: 0)
        var leftHand = CGPoint(x: -18, y: -38)
        var rightHand = CGPoint(x: 20, y: -36)
        var headOffset = CGPoint(x: 2, y: -74)
        var headTilt: CGFloat = 0
        var expression: HoboExpression = .grumpy
        var punchSmearArc: (center: CGPoint, radius: CGFloat, color: CGColor)? = nil
        var kickSmearPoint: CGPoint? = nil

        switch player.moveState {
        case .idle:
            leftHand = CGPoint(x: -17, y: -36 + bodyBob)
            rightHand = CGPoint(x: 18, y: -35 + bodyBob)

        case .nosePickIdle:
            expression = .smug
            leftHand = CGPoint(x: -15, y: -32) // scratching pot-belly
            rightHand = CGPoint(x: 14, y: -67 + sin(t * 2.2) * 1.8) // finger right in nostril!

        case .walk:
            let stride = sin(t * 1.65)
            bodyBob = abs(cos(t * 1.65)) * -2.6
            leftFoot = CGPoint(x: -14 * stride, y: stride < 0 ? stride * 3.5 : 0)
            rightFoot = CGPoint(x: 14 * stride, y: stride > 0 ? -stride * 3.5 : 0)
            leftHand = CGPoint(x: 15 * stride, y: -38 + bodyBob)
            rightHand = CGPoint(x: -15 * stride, y: -36 + bodyBob)
            torsoLean = 0.08

        case .run:
            let stride = sin(t * 2.8)
            bodyBob = abs(cos(t * 2.8)) * -4.5 - 2.0
            torsoLean = 0.28
            expression = .furious
            leftFoot = CGPoint(x: -22 * stride - 4, y: -4 - max(0, -stride) * 9)
            rightFoot = CGPoint(x: 22 * stride + 2, y: -2 - max(0, stride) * 9)
            leftHand = CGPoint(x: 22 * stride + 4, y: -44 + bodyBob)
            rightHand = CGPoint(x: -22 * stride + 2, y: -40 + bodyBob)
            // Heel dust & speed streaks
            drawRunSpeedLines(in: ctx, tick: t)

        case .punch1:
            let snap = sin(progress * .pi)
            torsoLean = 0.18
            expression = .furious
            leftFoot = CGPoint(x: -14, y: 0)
            rightFoot = CGPoint(x: 16, y: 0)
            rightHand = CGPoint(x: 18 + 28 * snap, y: -48)
            leftHand = CGPoint(x: -14, y: -42)
            if snap > 0.35 {
                punchSmearArc = (CGPoint(x: 24, y: -48), 24, rgb(255, 244, 180, 0.7))
            }

        case .punch2:
            let snap = sin(progress * .pi)
            torsoLean = 0.22
            expression = .furious
            leftFoot = CGPoint(x: -16, y: 0)
            rightFoot = CGPoint(x: 18, y: 0)
            leftHand = CGPoint(x: 20 + 31 * snap, y: -51)
            rightHand = CGPoint(x: -12, y: -40)
            if snap > 0.35 {
                punchSmearArc = (CGPoint(x: 28, y: -50), 26, rgb(255, 230, 130, 0.75))
            }

        case .punch3:
            let snap = sin(progress * .pi)
            torsoLean = 0.26
            expression = .furious
            leftFoot = CGPoint(x: -18, y: 0)
            rightFoot = CGPoint(x: 20, y: 0)
            rightHand = CGPoint(x: 24 + 34 * snap, y: -54 - 4 * snap)
            leftHand = CGPoint(x: -18, y: -38)
            if snap > 0.3 {
                punchSmearArc = (CGPoint(x: 30, y: -52), 30, rgb(255, 200, 90, 0.82))
            }

        case .bellyStrike4:
            // Signature Hobo 4th-hit Belly Strike (exact match to Gameplay.png!)
            let thrust = sin(min(1.0, progress * 1.25) * .pi * 0.75)
            torsoLean = -0.18
            bellyBulge = 14.0 + 8.0 * thrust
            expression = .furious
            leftFoot = CGPoint(x: -16, y: -2)
            rightFoot = CGPoint(x: 12, y: 0)
            leftHand = CGPoint(x: -28, y: -38)
            rightHand = CGPoint(x: -22, y: -34)
            headOffset = CGPoint(x: -2, y: -74)

        case .kick1:
            let snap = sin(progress * .pi)
            torsoLean = -0.14
            expression = .furious
            leftFoot = CGPoint(x: -8, y: 0)
            rightFoot = CGPoint(x: 22 + 26 * snap, y: -24 - 12 * snap)
            leftHand = CGPoint(x: -18, y: -46)
            rightHand = CGPoint(x: 16, y: -48)
            kickSmearPoint = CGPoint(x: 44, y: -32)

        case .headbutt2:
            let snap = sin(progress * .pi)
            torsoLean = 0.42 * snap + 0.12
            expression = .furious
            headOffset = CGPoint(x: 16 + 14 * snap, y: -64 + 6 * snap)
            headTilt = 0.38
            leftHand = CGPoint(x: -20, y: -36)
            rightHand = CGPoint(x: -14, y: -34)
            leftFoot = CGPoint(x: -16, y: 0)
            rightFoot = CGPoint(x: 18, y: 0)

        case .rearKick3:
            let snap = sin(progress * .pi)
            torsoLean = -0.26
            expression = .furious
            leftFoot = CGPoint(x: -10, y: 0)
            rightFoot = CGPoint(x: 28 + 30 * snap, y: -30 - 14 * snap)
            leftHand = CGPoint(x: -22, y: -40)
            rightHand = CGPoint(x: 12, y: -50)
            kickSmearPoint = CGPoint(x: 52, y: -38)

        case .pickup:
            squatY = 14.0
            torsoLean = 0.34
            leftHand = CGPoint(x: 18, y: -12)
            rightHand = CGPoint(x: 24, y: -10)
            headOffset = CGPoint(x: 10, y: -58)

        case .throwProp:
            let snap = sin(progress * .pi)
            torsoLean = 0.24
            expression = .furious
            leftHand = CGPoint(x: 16 + 22 * snap, y: -58 + 14 * snap)
            rightHand = CGPoint(x: 22 + 26 * snap, y: -56 + 16 * snap)

        case .combo(let comboID):
            switch comboID {
            case .spitAAS:
                expression = .grossAttack
                torsoLean = 0.15
                headOffset = CGPoint(x: 9, y: -74)
                leftHand = CGPoint(x: -14, y: -38)
                rightHand = CGPoint(x: 12, y: -42)
            case .snotSSA:
                expression = .grossAttack
                torsoLean = 0.16
                headOffset = CGPoint(x: 10, y: -73)
                rightHand = CGPoint(x: 15, y: -68) // finger pressing side of nose!
                leftHand = CGPoint(x: -16, y: -38)
            case .belchAS:
                expression = .grossAttack
                torsoLean = -0.14
                bellyBulge = 6.0
                headOffset = CGPoint(x: 4, y: -77)
                headTilt = -0.22
                leftHand = CGPoint(x: 8, y: -33) // patting gut
                rightHand = CGPoint(x: 12, y: -31)
            case .fartSA:
                // Body is flipped away so -X is actually pointing toward the enemy!
                expression = .smug
                squatY = 7.0
                torsoLean = 0.32
                buttBulge = 12.0
                headOffset = CGPoint(x: 10, y: -65)
                leftHand = CGPoint(x: 10, y: -28)
                rightHand = CGPoint(x: 14, y: -26)
            case .vomitASA:
                expression = .grossAttack
                torsoLean = 0.22
                squatY = 4.0
                headOffset = CGPoint(x: 12, y: -71)
                leftHand = CGPoint(x: 10, y: -34) // clutching stomach
                rightHand = CGPoint(x: 14, y: -32)
            case .poopSAS:
                expression = .furious
                squatY = 13.0
                torsoLean = 0.38
                buttBulge = 16.0
                headOffset = CGPoint(x: 12, y: -59)
                leftHand = CGPoint(x: 12, y: -24)
                rightHand = CGPoint(x: 16, y: -22)
            }

        case .hurt:
            expression = .hurt
            torsoLean = -0.25
            headOffset = CGPoint(x: -8, y: -73)
            headTilt = -0.24
            leftHand = CGPoint(x: -22, y: -48)
            rightHand = CGPoint(x: 16, y: -52)
            leftFoot = CGPoint(x: -15, y: -2)
            rightFoot = CGPoint(x: 10, y: -4)

        case .gettingUp:
            squatY = 12.0 * (1.0 - progress)
            torsoLean = 0.22 * (1.0 - progress)
            expression = .grumpy
            leftHand = CGPoint(x: 12, y: -22 + squatY)
            rightHand = CGPoint(x: -12, y: -34 + squatY)

        case .surrender:
            expression = .sleeping
            torsoLean = 0.0
            leftHand = CGPoint(x: -18, y: -88)
            rightHand = CGPoint(x: 20, y: -88)

        case .headExplodeGameOver:
            expression = .shocked
            leftHand = CGPoint(x: -24, y: -56)
            rightHand = CGPoint(x: 24, y: -56)

        case .knockdown, .dashBellySlam, .dashSlideKick:
            break
        }

        // Override hand positions when carrying a street prop!
        if let carried = player.carryingProp {
            switch carried {
            case .trashCan:
                leftHand = CGPoint(x: -14, y: -86 + bodyBob)
                rightHand = CGPoint(x: 16, y: -86 + bodyBob)
            case .glassBottle:
                rightHand = CGPoint(x: 22, y: -48 + bodyBob)
            }
        }

        let hipY = -26.0 + squatY + bodyBob

        // Back arm
        drawHoboArm(in: ctx, shoulder: CGPoint(x: -8, y: hipY - 28), hand: leftHand, clenched: true)

        // Back bare leg & foot
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: -7, y: hipY), foot: leftFoot)

        // Ragged denim shorts + optional exposed butt cheeks for fartSA / poopSAS!
        drawHoboPelvisAndShorts(in: ctx, hipY: hipY, buttBulge: buttBulge)

        // Front bare leg & foot
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: 7, y: hipY), foot: rightFoot)

        // Kick impact arc
        if let kp = kickSmearPoint {
            drawKickMotionArc(in: ctx, tip: kp)
        }

        // Torso: white sleeveless tank top + protruding bare round pot-belly!
        ctx.saveGState()
        ctx.translateBy(x: 0, y: hipY)
        ctx.rotate(by: torsoLean)
        drawHoboTorsoAndBelly(in: ctx, bellyBulge: bellyBulge)
        ctx.restoreGState()

        // Belly strike shockwave rings
        if player.moveState == .bellyStrike4 {
            ctx.saveGState()
            ctx.setStrokeColor(rgb(255, 236, 130, 0.85))
            ctx.setLineWidth(2.6)
            ctx.strokeEllipse(in: CGRect(x: 18 + bellyBulge * 0.6, y: hipY - 22, width: 14, height: 28))
            ctx.restoreGState()
        }

        // Head (shaggy black mullet, messy beard, expressive cartoon eyes & mouth)
        if player.moveState == .headExplodeGameOver {
            drawHoboExplodingHead(in: ctx, center: CGPoint(x: headOffset.x, y: headOffset.y + squatY + bodyBob), tick: t)
        } else {
            ctx.saveGState()
            ctx.translateBy(x: headOffset.x, y: headOffset.y + squatY + bodyBob)
            ctx.rotate(by: headTilt)
            drawHoboHead(in: ctx, expression: expression, moveState: player.moveState, scale: 1.0)
            ctx.restoreGState()

            if player.moveState == .headbutt2 {
                drawHeadbuttBurstLines(in: ctx, at: CGPoint(x: headOffset.x + 22, y: headOffset.y + squatY))
            }
        }

        // Immediate close-range mouth/butt combo噴射 flare attached to Hobo's rig
        if case .combo(let cid) = player.moveState {
            drawHoboComboSourceFlare(in: ctx, combo: cid, headPos: CGPoint(x: headOffset.x, y: headOffset.y + squatY + bodyBob), hipY: hipY, tick: t)
        }

        // Carried prop (overhead Trash Can or in-hand Glass Bottle)
        if let carried = player.carryingProp {
            switch carried {
            case .trashCan:
                ctx.saveGState()
                ctx.translateBy(x: 1, y: -106 + bodyBob)
                ctx.rotate(by: -0.06)
                drawTrashCanGraphic(in: ctx, broken: false, scale: 0.96)
                ctx.restoreGState()
            case .glassBottle:
                ctx.saveGState()
                ctx.translateBy(x: rightHand.x + 4, y: rightHand.y - 6)
                ctx.rotate(by: 0.45)
                drawGlassBottleGraphic(in: ctx, broken: false, scale: 1.0)
                ctx.restoreGState()
            }
        }

        // Front arm & punch smear
        if let arc = punchSmearArc {
            ctx.saveGState()
            ctx.setStrokeColor(arc.color)
            ctx.setLineWidth(7.0)
            ctx.addArc(center: arc.center, radius: arc.radius, startAngle: -0.65, endAngle: 0.65, clockwise: false)
            ctx.strokePath()
            ctx.restoreGState()
        }
        let openHand = (player.moveState == .nosePickIdle || player.moveState == .surrender)
        drawHoboArm(in: ctx, shoulder: CGPoint(x: 8, y: hipY - 27), hand: rightHand, clenched: !openHand, pointingFinger: player.moveState == .nosePickIdle)
    }

    private static func drawHoboTorsoAndBelly(in ctx: CGContext, bellyBulge: CGFloat) {
        // Protruding bare pot-belly below the white tank-top (signature Hobo 1 silhouette!)
        let bellyRect = CGRect(x: -14, y: -20, width: 32 + bellyBulge, height: 22)
        fillAndStrokeEllipse(ctx, rect: bellyRect, fill: hoboSkin, stroke: inkBlack, lineWidth: 2.4)

        // Belly bottom shade + belly button navel
        ctx.saveGState()
        ctx.addEllipse(in: bellyRect.insetBy(dx: 2, dy: 2))
        ctx.clip()
        ctx.setFillColor(hoboSkinShade)
        ctx.fillEllipse(in: CGRect(x: bellyRect.minX, y: bellyRect.midY + 2, width: bellyRect.width, height: 14))
        ctx.restoreGState()
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: bellyRect.maxX - 9, y: -10, width: 3.5, height: 4.5),
            fill: hoboSkinShade,
            stroke: inkBlack,
            lineWidth: 1.4
        )

        // Ragged white sleeveless "wife-beater" tank-top above belly
        let tank = CGMutablePath()
        tank.move(to: CGPoint(x: -15, y: -34))
        tank.addLine(to: CGPoint(x: 13, y: -34))
        tank.addQuadCurve(to: CGPoint(x: 17 + bellyBulge * 0.35, y: -13), control: CGPoint(x: 17, y: -23))
        tank.addQuadCurve(to: CGPoint(x: -15, y: -12), control: CGPoint(x: 2, y: -17))
        tank.closeSubpath()
        fillAndStrokePath(ctx, path: tank, fill: hoboTankWhite, stroke: inkBlack, lineWidth: 2.4)

        // Dirty stain & rib crease on tank top
        ctx.setFillColor(hoboTankShade)
        ctx.fillEllipse(in: CGRect(x: -12, y: -26, width: 8, height: 6))
        strokeLine(ctx, from: CGPoint(x: -6, y: -33), to: CGPoint(x: 5, y: -33), color: hoboSkin, width: 4.0)
        ctx.strokeEllipse(in: CGRect(x: -7, y: -36, width: 13, height: 6))
    }

    private static func drawHoboPelvisAndShorts(in ctx: CGContext, hipY: CGFloat, buttBulge: CGFloat) {
        if buttBulge > 1.0 {
            // Pulled-down jeans exposing cartoon bare butt cheeks for fartSA / poopSAS!
            let buttRect = CGRect(x: -20 - buttBulge * 0.65, y: hipY - 8, width: 22 + buttBulge * 0.65, height: 18)
            fillAndStrokeEllipse(ctx, rect: buttRect, fill: hoboSkin, stroke: inkBlack, lineWidth: 2.4)
            strokeLine(
                ctx,
                from: CGPoint(x: buttRect.minX + 6, y: buttRect.minY + 4),
                to: CGPoint(x: buttRect.minX + 10, y: buttRect.maxY - 3),
                color: inkBlack,
                width: 1.8
            )
        }

        let shorts = CGMutablePath()
        shorts.move(to: CGPoint(x: -15, y: hipY - 4))
        shorts.addLine(to: CGPoint(x: 15, y: hipY - 4))
        shorts.addLine(to: CGPoint(x: 17, y: hipY + 12))
        shorts.addLine(to: CGPoint(x: 9, y: hipY + 10))
        shorts.addLine(to: CGPoint(x: 3, y: hipY + 13))
        shorts.addLine(to: CGPoint(x: 0, y: hipY + 7))
        shorts.addLine(to: CGPoint(x: -4, y: hipY + 13))
        shorts.addLine(to: CGPoint(x: -16, y: hipY + 11))
        shorts.closeSubpath()
        fillAndStrokePath(ctx, path: shorts, fill: hoboJeansBlue, stroke: inkBlack, lineWidth: 2.4)

        // Denim seam
        strokeLine(ctx, from: CGPoint(x: -2, y: hipY - 2), to: CGPoint(x: -1, y: hipY + 7), color: hoboJeansShade, width: 2.0)
    }

    private static func drawBareHoboLeg(in ctx: CGContext, hip: CGPoint, foot: CGPoint) {
        let knee = CGPoint(x: (hip.x + foot.x) * 0.5 + 3.0, y: (hip.y + foot.y) * 0.5)
        ctx.beginPath()
        ctx.move(to: hip)
        ctx.addQuadCurve(to: foot, control: knee)
        ctx.setStrokeColor(inkBlack)
        ctx.setLineWidth(11.5)
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: hip)
        ctx.addQuadCurve(to: foot, control: knee)
        ctx.setStrokeColor(hoboSkin)
        ctx.setLineWidth(7.0)
        ctx.strokePath()

        // Bare cartoon foot with big toe
        let footRect = CGRect(x: foot.x - 5, y: foot.y - 5, width: 17, height: 8)
        fillAndStrokeEllipse(ctx, rect: footRect, fill: hoboSkin, stroke: inkBlack, lineWidth: 2.2)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: foot.x + 8, y: foot.y - 4.5, width: 5.5, height: 5.5), fill: hoboSkinShade, stroke: inkBlack, lineWidth: 1.6)
    }

    private static func drawHoboArm(
        in ctx: CGContext,
        shoulder: CGPoint,
        hand: CGPoint,
        clenched: Bool,
        pointingFinger: Bool = false
    ) {
        let elbow = CGPoint(x: (shoulder.x + hand.x) * 0.5 - 3.0, y: (shoulder.y + hand.y) * 0.5 + 4.0)
        ctx.beginPath()
        ctx.move(to: shoulder)
        ctx.addQuadCurve(to: hand, control: elbow)
        ctx.setStrokeColor(inkBlack)
        ctx.setLineWidth(11.0)
        ctx.strokePath()

        ctx.beginPath()
        ctx.move(to: shoulder)
        ctx.addQuadCurve(to: hand, control: elbow)
        ctx.setStrokeColor(hoboSkin)
        ctx.setLineWidth(6.6)
        ctx.strokePath()

        let fistSize: CGFloat = clenched ? 11.5 : 9.5
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: hand.x - fistSize * 0.5, y: hand.y - fistSize * 0.5, width: fistSize, height: fistSize * 0.92),
            fill: hoboSkin,
            stroke: inkBlack,
            lineWidth: 2.2
        )
        if pointingFinger {
            strokeLine(ctx, from: hand, to: CGPoint(x: hand.x - 4, y: hand.y - 6), color: inkBlack, width: 4.2)
            strokeLine(ctx, from: hand, to: CGPoint(x: hand.x - 4, y: hand.y - 6), color: hoboSkin, width: 2.2)
        } else if clenched {
            strokeLine(ctx, from: CGPoint(x: hand.x - 2, y: hand.y - 2), to: CGPoint(x: hand.x + 3, y: hand.y + 2), color: inkBlack, width: 1.4)
        }
    }

    private static func drawHoboHead(
        in ctx: CGContext,
        expression: HoboExpression,
        moveState: HoboMoveState?,
        scale: CGFloat
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.scaleBy(x: scale, y: scale)

        // Back shaggy black mullet mane
        let backHair = CGMutablePath()
        backHair.move(to: CGPoint(x: -16, y: -12))
        backHair.addLine(to: CGPoint(x: -22, y: -4))
        backHair.addLine(to: CGPoint(x: -18, y: 2))
        backHair.addLine(to: CGPoint(x: -23, y: 11))
        backHair.addLine(to: CGPoint(x: -15, y: 15))
        backHair.addLine(to: CGPoint(x: -18, y: 22))
        backHair.addLine(to: CGPoint(x: -6, y: 19))
        backHair.addLine(to: CGPoint(x: 8, y: -14))
        backHair.closeSubpath()
        fillAndStrokePath(ctx, path: backHair, fill: inkBlack, stroke: inkBlack, lineWidth: 1.5)

        // Head cranium / face base
        let faceRect = CGRect(x: -12, y: -14, width: 26, height: 28)
        let puffedCheeks: Bool = {
            if case .combo(.spitAAS)? = moveState { return true }
            return false
        }()
        fillAndStrokeEllipse(ctx, rect: faceRect, fill: hoboSkin, stroke: inkBlack, lineWidth: 2.4)
        if puffedCheeks {
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 4, y: -2, width: 13, height: 11), fill: hoboSkin, stroke: inkBlack, lineWidth: 2.0)
        }

        // Unkempt jagged black jaw beard & scruffy mustache
        let beard = CGMutablePath()
        beard.move(to: CGPoint(x: -12, y: 2))
        beard.addLine(to: CGPoint(x: -15, y: 11))
        beard.addLine(to: CGPoint(x: -10, y: 17))
        beard.addLine(to: CGPoint(x: -4, y: 20))
        beard.addLine(to: CGPoint(x: 4, y: 20))
        beard.addLine(to: CGPoint(x: 11, y: 17))
        beard.addLine(to: CGPoint(x: 15, y: 11))
        beard.addLine(to: CGPoint(x: 13, y: 4))
        beard.addLine(to: CGPoint(x: 5, y: 6))
        beard.addLine(to: CGPoint(x: -4, y: 5))
        beard.closeSubpath()
        fillAndStrokePath(ctx, path: beard, fill: inkBlack, stroke: inkBlack, lineWidth: 1.6)

        // Top spiky shaggy hair & dirty dark headband
        let topHair = CGMutablePath()
        topHair.move(to: CGPoint(x: -14, y: -6))
        topHair.addLine(to: CGPoint(x: -18, y: -14))
        topHair.addLine(to: CGPoint(x: -10, y: -15))
        topHair.addLine(to: CGPoint(x: -8, y: -22))
        topHair.addLine(to: CGPoint(x: -1, y: -17))
        topHair.addLine(to: CGPoint(x: 6, y: -22))
        topHair.addLine(to: CGPoint(x: 9, y: -15))
        topHair.addLine(to: CGPoint(x: 17, y: -16))
        topHair.addLine(to: CGPoint(x: 13, y: -7))
        topHair.closeSubpath()
        fillAndStrokePath(ctx, path: topHair, fill: inkBlack, stroke: inkBlack, lineWidth: 1.6)

        // Dirty olive-grey headband strip across forehead
        fillAndStrokeRect(ctx, rect: CGRect(x: -12, y: -9.5, width: 25, height: 3.6), cornerRadius: 1.5, fill: rgb(92, 88, 78), stroke: inkBlack, lineWidth: 1.4)

        // Bulbous cartoon nose
        fillAndStrokeEllipse(ctx, rect: CGRect(x: 7, y: -3.5, width: 8.5, height: 6.5), fill: hoboSkinShade, stroke: inkBlack, lineWidth: 1.8)

        // Eyes & Eyebrows by expression
        drawCartoonEyesAndMouth(in: ctx, expression: expression, moveState: moveState, isHobo: true)
    }

    private static func drawCartoonEyesAndMouth(
        in ctx: CGContext,
        expression: HoboExpression,
        moveState: HoboMoveState?,
        isHobo: Bool
    ) {
        let eyeL = CGRect(x: -3.5, y: -6.5, width: 6.2, height: 6.5)
        let eyeR = CGRect(x: 3.5, y: -6.5, width: 6.2, height: 6.5)

        switch expression {
        case .sleeping:
            strokeLine(ctx, from: CGPoint(x: -3, y: -3), to: CGPoint(x: 2, y: -3), color: inkBlack, width: 2.0)
            strokeLine(ctx, from: CGPoint(x: 4, y: -3), to: CGPoint(x: 9, y: -3), color: inkBlack, width: 2.0)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 3, y: 5, width: 6, height: 5), fill: rgb(80, 15, 15), stroke: inkBlack, lineWidth: 1.6)

        case .disgusted:
            // Sickly green spiral mosquito-coil eyes!
            fillAndStrokeEllipse(ctx, rect: eyeL, fill: rgb(228, 255, 195), stroke: inkBlack, lineWidth: 1.6)
            fillAndStrokeEllipse(ctx, rect: eyeR, fill: rgb(228, 255, 195), stroke: inkBlack, lineWidth: 1.6)
            drawMiniSpiral(in: ctx, center: CGPoint(x: eyeL.midX, y: eyeL.midY), radius: 2.3)
            drawMiniSpiral(in: ctx, center: CGPoint(x: eyeR.midX, y: eyeR.midY), radius: 2.3)
            // Wavy gagging mouth
            ctx.beginPath()
            ctx.move(to: CGPoint(x: -1, y: 7))
            ctx.addCurve(to: CGPoint(x: 10, y: 7), control1: CGPoint(x: 2, y: 4), control2: CGPoint(x: 6, y: 10))
            ctx.setStrokeColor(inkBlack)
            ctx.setLineWidth(2.0)
            ctx.strokePath()

        case .hurt, .shocked:
            fillAndStrokeEllipse(ctx, rect: eyeL.insetBy(dx: -0.8, dy: -1.0), fill: pureWhite, stroke: inkBlack, lineWidth: 1.7)
            fillAndStrokeEllipse(ctx, rect: eyeR.insetBy(dx: -0.8, dy: -1.0), fill: pureWhite, stroke: inkBlack, lineWidth: 1.7)
            ctx.setFillColor(inkBlack)
            ctx.fillEllipse(in: CGRect(x: eyeL.midX - 1, y: eyeL.midY - 1, width: 2.2, height: 2.2))
            ctx.fillEllipse(in: CGRect(x: eyeR.midX - 1, y: eyeR.midY - 1, width: 2.2, height: 2.2))
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 1, y: 4.5, width: 9, height: 7.5), fill: rgb(110, 16, 16), stroke: inkBlack, lineWidth: 1.8)

        case .grossAttack:
            fillAndStrokeEllipse(ctx, rect: eyeL, fill: pureWhite, stroke: inkBlack, lineWidth: 1.6)
            fillAndStrokeEllipse(ctx, rect: eyeR, fill: pureWhite, stroke: inkBlack, lineWidth: 1.6)
            ctx.setFillColor(inkBlack)
            ctx.fillEllipse(in: CGRect(x: eyeL.midX, y: eyeL.midY - 1, width: 2.5, height: 2.5))
            ctx.fillEllipse(in: CGRect(x: eyeR.midX, y: eyeR.midY - 1, width: 2.5, height: 2.5))

            if case .combo(.vomitASA)? = moveState {
                // Huge stretched cartoon vomit-cannon mouth!
                fillAndStrokeRect(ctx, rect: CGRect(x: 1, y: 2.5, width: 14, height: 11), cornerRadius: 3, fill: rgb(90, 14, 10), stroke: inkBlack, lineWidth: 2.0)
                fillAndStrokeRect(ctx, rect: CGRect(x: 4, y: 4.0, width: 13, height: 8), cornerRadius: 2, fill: rgb(95, 198, 32), stroke: inkBlack, lineWidth: 1.4)
            } else if case .combo(.belchAS)? = moveState {
                fillAndStrokeEllipse(ctx, rect: CGRect(x: 1, y: 2.5, width: 12, height: 10), fill: rgb(120, 18, 18), stroke: inkBlack, lineWidth: 1.9)
                ctx.setFillColor(rgb(235, 105, 110))
                ctx.fillEllipse(in: CGRect(x: 3, y: 7.5, width: 7, height: 4))
            } else {
                // Pursed spitting lips
                fillAndStrokeEllipse(ctx, rect: CGRect(x: 8, y: 4.5, width: 6, height: 5), fill: rgb(220, 130, 110), stroke: inkBlack, lineWidth: 1.7)
            }

        case .grumpy, .furious, .smug:
            fillAndStrokeEllipse(ctx, rect: eyeL, fill: pureWhite, stroke: inkBlack, lineWidth: 1.6)
            fillAndStrokeEllipse(ctx, rect: eyeR, fill: pureWhite, stroke: inkBlack, lineWidth: 1.6)
            ctx.setFillColor(inkBlack)
            ctx.fillEllipse(in: CGRect(x: eyeL.midX + 0.3, y: eyeL.midY - 0.8, width: 2.5, height: 2.5))
            ctx.fillEllipse(in: CGRect(x: eyeR.midX + 0.3, y: eyeR.midY - 0.8, width: 2.5, height: 2.5))

            // Heavy angled angry V-brows
            let browDrop: CGFloat = (expression == .furious) ? 2.4 : 1.2
            strokeLine(ctx, from: CGPoint(x: -5, y: -7.5), to: CGPoint(x: 2.5, y: -5.5 + browDrop * 0.5), color: inkBlack, width: 2.6)
            strokeLine(ctx, from: CGPoint(x: 10.5, y: -7.5), to: CGPoint(x: 3.0, y: -5.5 + browDrop * 0.5), color: inkBlack, width: 2.6)

            if expression == .furious {
                // Bared clenched white teeth snarl
                fillAndStrokeRect(ctx, rect: CGRect(x: 0, y: 5.5, width: 10.5, height: 5.5), cornerRadius: 1.5, fill: pureWhite, stroke: inkBlack, lineWidth: 1.7)
                strokeLine(ctx, from: CGPoint(x: 1, y: 8.2), to: CGPoint(x: 9.5, y: 8.2), color: inkBlack, width: 1.2)
            } else if expression == .smug {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: 0, y: 7.5))
                ctx.addQuadCurve(to: CGPoint(x: 9.5, y: 5.5), control: CGPoint(x: 5.5, y: 9.5))
                ctx.setStrokeColor(inkBlack)
                ctx.setLineWidth(1.9)
                ctx.strokePath()
            } else {
                strokeLine(ctx, from: CGPoint(x: 0, y: 7.5), to: CGPoint(x: 9, y: 6.8), color: inkBlack, width: 2.0)
            }
            _ = isHobo
        }
    }

    private static func drawMiniSpiral(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        ctx.beginPath()
        var first = true
        for step in 0...16 {
            let frac = CGFloat(step) / 16.0
            let ang = frac * .pi * 3.4
            let r = radius * frac
            let p = CGPoint(x: center.x + cos(ang) * r, y: center.y + sin(ang) * r)
            if first {
                ctx.move(to: p)
                first = false
            } else {
                ctx.addLine(to: p)
            }
        }
        ctx.setStrokeColor(inkBlack)
        ctx.setLineWidth(1.1)
        ctx.strokePath()
    }

    private static func drawHoboKnockdownPose(in ctx: CGContext, progress: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 0, y: -9)
        // Lying horizontal on back
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: 10, y: 0), foot: CGPoint(x: 34, y: 2))
        fillAndStrokeRect(ctx, rect: CGRect(x: -6, y: -8, width: 20, height: 15), cornerRadius: 4, fill: hoboJeansBlue, stroke: inkBlack, lineWidth: 2.3)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: -24, y: -12, width: 24, height: 18), fill: hoboTankWhite, stroke: inkBlack, lineWidth: 2.3)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: -14, y: -15, width: 15, height: 13), fill: hoboSkin, stroke: inkBlack, lineWidth: 2.0)
        ctx.saveGState()
        ctx.translateBy(x: -34, y: -6)
        ctx.rotate(by: -1.25)
        drawHoboHead(in: ctx, expression: .hurt, moveState: .knockdown, scale: 0.95)
        ctx.restoreGState()
        _ = progress
    }

    private static func drawHoboDashBellySlamPose(in ctx: CGContext, progress: CGFloat, tick: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        // Horizontal flying belly-torpedo!
        drawRunSpeedLines(in: ctx, tick: tick)
        ctx.translateBy(x: 4, y: -34)
        ctx.rotate(by: 0.34)
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: -14, y: 10), foot: CGPoint(x: -38, y: 16))
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: -10, y: 14), foot: CGPoint(x: -34, y: 22))
        drawHoboPelvisAndShorts(in: ctx, hipY: 8, buttBulge: 0)
        drawHoboTorsoAndBelly(in: ctx, bellyBulge: 18.0)
        drawHoboArm(in: ctx, shoulder: CGPoint(x: -6, y: -22), hand: CGPoint(x: -28, y: -28), clenched: true)
        ctx.saveGState()
        ctx.translateBy(x: 10, y: -36)
        drawHoboHead(in: ctx, expression: .furious, moveState: .dashBellySlam, scale: 1.0)
        ctx.restoreGState()
        _ = progress
    }

    private static func drawHoboDashSlideKickPose(in ctx: CGContext, progress: CGFloat, tick: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        drawRunSpeedLines(in: ctx, tick: tick)
        ctx.translateBy(x: 0, y: -14)
        // Reclined low slide with BOTH bare feet thrust forward!
        fillAndStrokeEllipse(ctx, rect: CGRect(x: -26, y: -14, width: 24, height: 18), fill: hoboTankWhite, stroke: inkBlack, lineWidth: 2.3)
        fillAndStrokeRect(ctx, rect: CGRect(x: -8, y: -10, width: 18, height: 15), cornerRadius: 4, fill: hoboJeansBlue, stroke: inkBlack, lineWidth: 2.3)
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: 6, y: -4), foot: CGPoint(x: 38, y: -8))
        drawBareHoboLeg(in: ctx, hip: CGPoint(x: 6, y: 2), foot: CGPoint(x: 42, y: -1))
        drawKickMotionArc(in: ctx, tip: CGPoint(x: 46, y: -5))
        ctx.saveGState()
        ctx.translateBy(x: -28, y: -22)
        ctx.rotate(by: -0.35)
        drawHoboHead(in: ctx, expression: .furious, moveState: .dashSlideKick, scale: 0.96)
        ctx.restoreGState()
        _ = progress
    }

    private static func drawHoboExplodingHead(in ctx: CGContext, center: CGPoint, tick: CGFloat) {
        // Classic Hobo Game Over gag: top of cranium pops in a cartoon starburst!
        fillAndStrokeEllipse(ctx, rect: CGRect(x: center.x - 12, y: center.y - 6, width: 24, height: 20), fill: hoboSkin, stroke: inkBlack, lineWidth: 2.3)
        drawStarburstPolygon(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 12),
            innerRadius: 12,
            outerRadius: 26 + sin(tick * 3.0) * 3,
            points: 11,
            fill: rgb(255, 82, 24),
            stroke: inkBlack,
            lineWidth: 2.4
        )
        drawStarburstPolygon(
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 12),
            innerRadius: 6,
            outerRadius: 14,
            points: 9,
            fill: rgb(255, 232, 75),
            stroke: inkBlack,
            lineWidth: 1.5
        )
    }

    private static func drawHoboComboSourceFlare(
        in ctx: CGContext,
        combo: HoboComboID,
        headPos: CGPoint,
        hipY: CGFloat,
        tick: CGFloat
    ) {
        switch combo {
        case .spitAAS:
            for i in 0..<3 {
                let d = CGFloat(i) * 8.0
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: headPos.x + 15 + d, y: headPos.y + 3 - CGFloat(i) * 1.5, width: 9 - CGFloat(i) * 1.5, height: 6 - CGFloat(i)),
                    fill: rgb(90, 212, 255),
                    stroke: inkBlack,
                    lineWidth: 1.6
                )
            }
        case .snotSSA:
            strokeLine(ctx, from: CGPoint(x: headPos.x + 14, y: headPos.y - 1), to: CGPoint(x: headPos.x + 36, y: headPos.y + 2), color: rgb(168, 214, 28), width: 5.5)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: headPos.x + 31, y: headPos.y - 2, width: 10, height: 8), fill: rgb(186, 230, 38), stroke: inkBlack, lineWidth: 1.6)
        case .belchAS:
            for ring in 0..<3 {
                let r = CGFloat(10 + ring * 9) + sin(tick * 2.5) * 2
                ctx.setStrokeColor(rgb(154, 198, 42, 0.85 - CGFloat(ring) * 0.2))
                ctx.setLineWidth(2.4)
                ctx.strokeEllipse(in: CGRect(x: headPos.x + 14 + CGFloat(ring) * 8, y: headPos.y - r * 0.5 + 4, width: r * 0.7, height: r))
            }
        case .fartSA:
            // Remember body is reversed so butt points toward -X in local space!
            for i in 0..<3 {
                let r = CGFloat(11 + i * 6)
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: -36 - CGFloat(i) * 10, y: hipY - 8 - CGFloat(i % 2) * 5, width: r, height: r * 0.85),
                    fill: rgb(142, 126, 38, 0.88),
                    stroke: inkBlack,
                    lineWidth: 1.7
                )
            }
        case .vomitASA:
            let stream = CGMutablePath()
            stream.move(to: CGPoint(x: headPos.x + 12, y: headPos.y + 4))
            stream.addLine(to: CGPoint(x: headPos.x + 48, y: headPos.y + 1))
            stream.addLine(to: CGPoint(x: headPos.x + 48, y: headPos.y + 14))
            stream.addLine(to: CGPoint(x: headPos.x + 12, y: headPos.y + 11))
            stream.closeSubpath()
            fillAndStrokePath(ctx, path: stream, fill: rgb(92, 196, 30), stroke: inkBlack, lineWidth: 2.0)
        case .poopSAS:
            for i in 0..<4 {
                let r = CGFloat(13 + i * 7)
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: -42 - CGFloat(i) * 12, y: hipY - 10 + sin(tick + CGFloat(i)) * 4, width: r, height: r * 0.85),
                    fill: (i % 2 == 0) ? rgb(118, 76, 24, 0.92) : rgb(134, 152, 34, 0.88),
                    stroke: inkBlack,
                    lineWidth: 1.9
                )
            }
        }
    }

    private static func drawRunSpeedLines(in ctx: CGContext, tick: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(rgb(255, 255, 255, 0.72))
        ctx.setLineWidth(2.2)
        for i in 0..<3 {
            let y = -18.0 - CGFloat(i) * 18.0
            let phase = CGFloat((Int(tick * 5) + i * 7) % 12)
            strokeLine(ctx, from: CGPoint(x: -22 - phase, y: y), to: CGPoint(x: -44 - phase, y: y), color: rgb(255, 255, 255, 0.7), width: 2.2)
        }
        fillAndStrokeEllipse(ctx, rect: CGRect(x: -30, y: -9, width: 12, height: 8), fill: rgb(225, 220, 208, 0.75), stroke: inkBlack, lineWidth: 1.3)
        ctx.restoreGState()
    }

    private static func drawKickMotionArc(in ctx: CGContext, tip: CGPoint) {
        ctx.saveGState()
        ctx.setStrokeColor(rgb(255, 248, 196, 0.82))
        ctx.setLineWidth(5.5)
        ctx.addArc(center: CGPoint(x: tip.x - 14, y: tip.y + 4), radius: 20, startAngle: -0.8, endAngle: 0.55, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawHeadbuttBurstLines(in ctx: CGContext, at point: CGPoint) {
        for i in -2...2 {
            let ang = CGFloat(i) * 0.35
            let p1 = CGPoint(x: point.x + cos(ang) * 5, y: point.y + sin(ang) * 5)
            let p2 = CGPoint(x: point.x + cos(ang) * 14, y: point.y + sin(ang) * 14)
            strokeLine(ctx, from: p1, to: p2, color: rgb(255, 240, 120), width: 2.4)
        }
    }

    // MARK: - 2. All 14 Humanoid Enemy & Boss Archetypes + AI States

    private struct EnemyVisualStyle {
        let scale: CGFloat
        let skin: CGColor
        let shirt: CGColor
        let shirtAccent: CGColor
        let pants: CGColor
        let shoes: CGColor
        let hair: CGColor
        let hasBaton: Bool
        let isFemale: Bool
    }

    private static func visualStyle(for archetype: HoboEnemyArchetype, seed: Int) -> EnemyVisualStyle {
        let skinVariants = [rgb(252, 205, 162), rgb(236, 182, 134), rgb(186, 128, 82), rgb(245, 214, 182)]
        let skin = skinVariants[abs(seed) % skinVariants.count]

        switch archetype {
        case .bartKid:
            return EnemyVisualStyle(
                scale: 0.92,
                skin: rgb(255, 216, 145),
                shirt: rgb(245, 196, 36),
                shirtAccent: rgb(214, 62, 34),
                pants: rgb(52, 114, 186),
                shoes: rgb(210, 48, 42),
                hair: rgb(252, 214, 38),
                hasBaton: false,
                isFemale: false
            )
        case .smileyHoodieGuy:
            let hoodie = (abs(seed) % 2 == 0) ? rgb(156, 46, 38) : rgb(68, 112, 62)
            return EnemyVisualStyle(
                scale: 0.98,
                skin: skin,
                shirt: hoodie,
                shirtAccent: rgb(250, 216, 52),
                pants: rgb(72, 82, 96),
                shoes: rgb(42, 44, 48),
                hair: rgb(48, 34, 24),
                hasBaton: false,
                isFemale: false
            )
        case .casualCitizen:
            let shirts = [rgb(164, 52, 42), rgb(64, 122, 168), rgb(128, 96, 62)]
            return EnemyVisualStyle(
                scale: 0.98,
                skin: skin,
                shirt: shirts[abs(seed) % shirts.count],
                shirtAccent: rgb(228, 214, 186),
                pants: rgb(92, 78, 66),
                shoes: rgb(52, 40, 32),
                hair: rgb(92, 62, 36),
                hasBaton: false,
                isFemale: false
            )
        case .femaleJogger:
            return EnemyVisualStyle(
                scale: 0.95,
                skin: skin,
                shirt: rgb(232, 74, 138),
                shirtAccent: rgb(250, 250, 252),
                pants: rgb(48, 162, 176),
                shoes: rgb(245, 245, 248),
                hair: rgb(146, 78, 34),
                hasBaton: false,
                isFemale: true
            )
        case .femaleShopper:
            return EnemyVisualStyle(
                scale: 0.95,
                skin: skin,
                shirt: rgb(148, 72, 178),
                shirtAccent: rgb(246, 198, 92),
                pants: rgb(62, 78, 122),
                shoes: rgb(118, 34, 62),
                hair: rgb(56, 36, 28),
                hasBaton: false,
                isFemale: true
            )
        case .grocerWorker:
            return EnemyVisualStyle(
                scale: 1.02,
                skin: skin,
                shirt: rgb(238, 242, 236),
                shirtAccent: rgb(42, 134, 66), // Green ARUS grocery apron!
                pants: rgb(74, 82, 76),
                shoes: rgb(48, 44, 40),
                hair: rgb(76, 52, 34),
                hasBaton: false,
                isFemale: false
            )
        case .clubGoer:
            return EnemyVisualStyle(
                scale: 1.0,
                skin: skin,
                shirt: rgb(112, 44, 196),
                shirtAccent: rgb(56, 224, 242),
                pants: rgb(36, 38, 52),
                shoes: rgb(236, 236, 242),
                hair: rgb(24, 24, 32),
                hasBaton: false,
                isFemale: false
            )
        case .bouncer:
            return EnemyVisualStyle(
                scale: 1.12,
                skin: skin,
                shirt: rgb(32, 34, 42),
                shirtAccent: rgb(188, 194, 204),
                pants: rgb(24, 26, 32),
                shoes: rgb(18, 18, 22),
                hair: rgb(28, 24, 24),
                hasBaton: false,
                isFemale: false
            )
        case .wasteCollector:
            return EnemyVisualStyle(
                scale: 1.02,
                skin: skin,
                shirt: rgb(88, 114, 58),
                shirtAccent: rgb(166, 224, 32), // High-vis lime safety vest!
                pants: rgb(68, 86, 52),
                shoes: rgb(46, 42, 36),
                hair: rgb(68, 48, 32),
                hasBaton: false,
                isFemale: false
            )
        case .beatCop:
            return EnemyVisualStyle(
                scale: 1.02,
                skin: skin,
                shirt: rgb(34, 62, 112),
                shirtAccent: rgb(242, 198, 64), // Gold police badge!
                pants: rgb(24, 44, 84),
                shoes: rgb(20, 22, 26),
                hair: rgb(52, 38, 28),
                hasBaton: true,
                isFemale: false
            )
        case .riotCop:
            return EnemyVisualStyle(
                scale: 1.08,
                skin: skin,
                shirt: rgb(28, 42, 68),
                shirtAccent: rgb(124, 214, 246), // Riot visor cyan!
                pants: rgb(22, 32, 52),
                shoes: rgb(18, 20, 24),
                hair: rgb(20, 20, 24),
                hasBaton: true,
                isFemale: false
            )
        case .bossFootballPlayer:
            return EnemyVisualStyle(
                scale: 1.22,
                skin: rgb(246, 192, 144),
                shirt: rgb(171, 21, 0), // Signature #AB1500 crimson jersey!
                shirtAccent: rgb(252, 248, 238),
                pants: rgb(236, 232, 222),
                shoes: rgb(32, 32, 36),
                hair: rgb(58, 36, 22),
                hasBaton: false,
                isFemale: false
            )
        case .bossBusinessman:
            return EnemyVisualStyle(
                scale: 1.16,
                skin: rgb(250, 206, 168),
                shirt: rgb(43, 43, 48), // Charcoal executive suit!
                shirtAccent: rgb(206, 28, 28), // Crimson tie!
                pants: rgb(34, 34, 40),
                shoes: rgb(20, 18, 18),
                hair: rgb(32, 28, 28),
                hasBaton: false,
                isFemale: false
            )
        case .bossAngryCop, .bossCityDumpTruck:
            return EnemyVisualStyle(
                scale: 1.24,
                skin: rgb(248, 184, 146),
                shirt: rgb(22, 44, 88),
                shirtAccent: rgb(250, 208, 62),
                pants: rgb(16, 32, 66),
                shoes: rgb(16, 16, 20),
                hair: rgb(44, 30, 24),
                hasBaton: true,
                isFemale: false
            )
        }
    }

    private static func drawHumanoidEnemy(
        in ctx: CGContext,
        enemy: HoboEnemyState,
        cameraX: Double,
        frameTick: Int
    ) {
        let style = visualStyle(for: enemy.archetype, seed: enemy.variantSeed)
        let sx = CGFloat(enemy.x - cameraX)
        let gy = CGFloat(enemy.groundY)
        let zh = CGFloat(max(0, enemy.zHeight))
        let footY = gy - zh

        drawGroundShadow(ctx, centerX: sx, groundY: gy, zHeight: zh, baseWidth: 46.0 * style.scale, baseHeight: 13.0)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        if enemy.aiState == .defeated {
            let fade = CGFloat(min(1.0, max(0.0, enemy.corpseFadeTimer / 0.6)))
            ctx.setAlpha(fade)
        }

        ctx.translateBy(x: sx, y: footY)
        if !enemy.facingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }
        ctx.scaleBy(x: style.scale, y: style.scale)

        if enemy.aiState == .knockdown || enemy.aiState == .defeated {
            drawFallenHumanoidEnemy(in: ctx, archetype: enemy.archetype, style: style, facingRight: enemy.facingRight)
            return
        }

        let phase = CGFloat(frameTick + enemy.id * 9) * 0.16
        let moving = abs(enemy.vx) > 4.0 || abs(enemy.vy) > 4.0 || enemy.aiState == .chasing || enemy.aiState == .neutralStroll || enemy.aiState == .seekingProp
        let speedFactor: CGFloat = (enemy.aiState == .chasing || enemy.archetype.isBoss) ? 1.5 : 1.0
        let stride = moving ? sin(phase * speedFactor) : 0.0
        let bob = moving ? abs(cos(phase * speedFactor)) * -2.2 : sin(phase * 0.5) * 0.8

        var lean: CGFloat = enemy.archetype.isBoss ? 0.12 : 0.04
        var leftHand = CGPoint(x: 12 * stride - 12, y: -36 + bob)
        var rightHand = CGPoint(x: -12 * stride + 14, y: -36 + bob)
        var headPos = CGPoint(x: 2, y: -71 + bob)
        var expression: HoboExpression = enemy.isHostile ? .grumpy : .smug
        if enemy.archetype.isBoss { expression = .furious }

        switch enemy.aiState {
        case .neutralStroll:
            expression = .smug
            lean = 0.02
        case .alerted:
            expression = .shocked
            lean = -0.10
            leftHand = CGPoint(x: -18, y: -50)
            rightHand = CGPoint(x: 18, y: -52)
        case .windupPunch:
            expression = .furious
            lean = -0.12
            rightHand = CGPoint(x: -16, y: -46)
            leftHand = CGPoint(x: 14, y: -42)
        case .attackingPunch:
            expression = .furious
            lean = 0.22
            rightHand = CGPoint(x: 38, y: -47)
            leftHand = CGPoint(x: -12, y: -40)
        case .attackingHeadbutt:
            expression = .furious
            lean = 0.36
            headPos = CGPoint(x: 20, y: -62)
            rightHand = CGPoint(x: -14, y: -34)
        case .throwingProp:
            expression = .furious
            lean = 0.20
            rightHand = CGPoint(x: 30, y: -56)
        case .hurt:
            expression = .hurt
            lean = -0.24
            headPos = CGPoint(x: -6, y: -70)
            leftHand = CGPoint(x: -20, y: -46)
            rightHand = CGPoint(x: 14, y: -50)
        case .disgustedStun:
            expression = .disgusted
            lean = 0.14
            // Clutching mouth/face in green nausea!
            leftHand = CGPoint(x: 8, y: -62)
            rightHand = CGPoint(x: 13, y: -60)
            headPos = CGPoint(x: 5 + sin(phase * 2.5) * 2.0, y: -68)
        default:
            break
        }

        if let carried = enemy.carryingProp {
            if carried == .trashCan {
                leftHand = CGPoint(x: -12, y: -84 + bob)
                rightHand = CGPoint(x: 14, y: -84 + bob)
            } else {
                rightHand = CGPoint(x: 20, y: -46 + bob)
            }
        }

        let hipY: CGFloat = -26.0 + bob
        let leftFoot = CGPoint(x: -12 * stride - 6, y: stride < 0 ? stride * 3.0 : 0)
        let rightFoot = CGPoint(x: 12 * stride + 7, y: stride > 0 ? -stride * 3.0 : 0)

        // Back arm
        drawEnemyLimb(in: ctx, from: CGPoint(x: -8, y: hipY - 26), to: leftHand, sleeveColor: style.shirt, skinColor: style.skin, handRadius: 4.8)

        // Legs & shoes
        drawEnemyLeg(in: ctx, hip: CGPoint(x: -6, y: hipY), foot: leftFoot, pants: style.pants, shoe: style.shoes)
        drawEnemyLeg(in: ctx, hip: CGPoint(x: 6, y: hipY), foot: rightFoot, pants: style.pants, shoe: style.shoes)

        // Torso with archetype-specific costume details
        ctx.saveGState()
        ctx.translateBy(x: 0, y: hipY)
        ctx.rotate(by: lean)
        drawEnemyTorso(in: ctx, archetype: enemy.archetype, style: style, facingRight: enemy.facingRight)
        ctx.restoreGState()

        // Head & Hair/Hat/Helmet
        ctx.saveGState()
        ctx.translateBy(x: headPos.x, y: headPos.y)
        drawEnemyHead(in: ctx, archetype: enemy.archetype, style: style, expression: expression, facingRight: enemy.facingRight)
        ctx.restoreGState()

        // Disgusted stun green stink waves & dizzy spirals above head
        if enemy.aiState == .disgustedStun {
            drawNauseaOverheadFX(in: ctx, above: headPos, phase: phase)
        } else if enemy.aiState == .alerted {
            drawComicLabel(
                ctx,
                text: "!",
                center: CGPoint(x: headPos.x, y: headPos.y - 26),
                fontSize: 20,
                fillTop: rgb(255, 238, 68),
                fillBottom: rgb(255, 130, 20),
                strokeWidth: 2.6,
                counterFlipX: !enemy.facingRight
            )
        }

        // Carried prop
        if let carried = enemy.carryingProp {
            if carried == .trashCan {
                ctx.saveGState()
                ctx.translateBy(x: 1, y: -102 + bob)
                drawTrashCanGraphic(in: ctx, broken: false, scale: 0.90)
                ctx.restoreGState()
            } else {
                ctx.saveGState()
                ctx.translateBy(x: rightHand.x + 4, y: rightHand.y - 6)
                ctx.rotate(by: 0.4)
                drawGlassBottleGraphic(in: ctx, broken: false, scale: 0.95)
                ctx.restoreGState()
            }
        }

        // Front arm + Police Baton / Executive Briefcase / Punch Smear
        drawEnemyLimb(in: ctx, from: CGPoint(x: 8, y: hipY - 25), to: rightHand, sleeveColor: style.shirt, skinColor: style.skin, handRadius: 5.0)
        if style.hasBaton {
            ctx.saveGState()
            ctx.translateBy(x: rightHand.x, y: rightHand.y)
            let batonAngle: CGFloat = (enemy.aiState == .attackingPunch) ? 0.35 : -0.75
            ctx.rotate(by: batonAngle)
            fillAndStrokeRect(ctx, rect: CGRect(x: -2, y: -22, width: 5.5, height: 26), cornerRadius: 2.5, fill: rgb(72, 48, 30), stroke: inkBlack, lineWidth: 1.9)
            ctx.restoreGState()
        } else if enemy.archetype == .bossBusinessman && enemy.carryingProp == nil {
            // Executive leather briefcase weapon!
            ctx.saveGState()
            ctx.translateBy(x: rightHand.x + 2, y: rightHand.y + 4)
            fillAndStrokeRect(ctx, rect: CGRect(x: -8, y: 0, width: 18, height: 13), cornerRadius: 2, fill: rgb(96, 54, 28), stroke: inkBlack, lineWidth: 2.0)
            ctx.restoreGState()
        }

        if enemy.aiState == .attackingPunch {
            ctx.setStrokeColor(rgb(255, 232, 128, 0.78))
            ctx.setLineWidth(4.5)
            ctx.addArc(center: CGPoint(x: 24, y: -47), radius: 20, startAngle: -0.6, endAngle: 0.6, clockwise: false)
            ctx.strokePath()
        }
    }

    private static func drawEnemyTorso(
        in ctx: CGContext,
        archetype: HoboEnemyArchetype,
        style: EnemyVisualStyle,
        facingRight: Bool
    ) {
        let wideShoulders: CGFloat = (archetype == .bossFootballPlayer || archetype == .bouncer || archetype == .bossAngryCop) ? 5.0 : 0.0
        let torsoRect = CGRect(x: -14 - wideShoulders * 0.5, y: -33, width: 28 + wideShoulders, height: 32)
        fillAndStrokeRect(ctx, rect: torsoRect, cornerRadius: 6, fill: style.shirt, stroke: inkBlack, lineWidth: 2.3)

        switch archetype {
        case .smileyHoodieGuy:
            // Yellow smiley badge on chest!
            let badge = CGRect(x: -3, y: -23, width: 11, height: 11)
            fillAndStrokeEllipse(ctx, rect: badge, fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.5)
            ctx.setFillColor(inkBlack)
            ctx.fillEllipse(in: CGRect(x: 0, y: -20, width: 1.6, height: 1.8))
            ctx.fillEllipse(in: CGRect(x: 4, y: -20, width: 1.6, height: 1.8))
            strokeLine(ctx, from: CGPoint(x: 0, y: -15.5), to: CGPoint(x: 5, y: -15.5), color: inkBlack, width: 1.2)

        case .wasteCollector:
            // High-vis lime vest with reflective bands
            fillAndStrokeRect(ctx, rect: torsoRect.insetBy(dx: 2, dy: 2), cornerRadius: 4, fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.6)
            fillAndStrokeRect(ctx, rect: CGRect(x: torsoRect.minX + 2, y: -14, width: torsoRect.width - 4, height: 4), fill: rgb(255, 138, 24), stroke: inkBlack, lineWidth: 1.0)

        case .grocerWorker:
            // Green grocer apron
            fillAndStrokeRect(ctx, rect: CGRect(x: -10, y: -25, width: 22, height: 24), cornerRadius: 3, fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.7)

        case .beatCop, .bossAngryCop:
            // Gold shield badge + black duty belt
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 3, y: -26, width: 6.5, height: 7.5), fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.4)
            fillAndStrokeRect(ctx, rect: CGRect(x: torsoRect.minX, y: -6, width: torsoRect.width, height: 5), fill: inkBlack, stroke: inkBlack, lineWidth: 1.2)

        case .riotCop:
            // Tactical chest armor plate + "POLICE" stencil
            fillAndStrokeRect(ctx, rect: torsoRect.insetBy(dx: 1.5, dy: 3), cornerRadius: 4, fill: rgb(42, 56, 82), stroke: inkBlack, lineWidth: 1.8)
            drawComicLabel(
                ctx,
                text: "POLICE",
                center: CGPoint(x: 1, y: -18),
                fontSize: 7.5,
                fillTop: pureWhite,
                strokeWidth: 1.2,
                counterFlipX: !facingRight
            )

        case .bossFootballPlayer:
            // Huge crimson shoulder pads + #88 jersey number!
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -22, y: -36, width: 44, height: 13), fill: style.shirt, stroke: inkBlack, lineWidth: 2.3)
            strokeLine(ctx, from: CGPoint(x: -16, y: -33), to: CGPoint(x: -16, y: -25), color: pureWhite, width: 2.4)
            strokeLine(ctx, from: CGPoint(x: 16, y: -33), to: CGPoint(x: 16, y: -25), color: pureWhite, width: 2.4)
            drawComicLabel(
                ctx,
                text: "88",
                center: CGPoint(x: 1, y: -16),
                fontSize: 13,
                fillTop: pureWhite,
                strokeWidth: 1.8,
                counterFlipX: !facingRight
            )

        case .bossBusinessman:
            // White shirt V-collar + crimson tie
            let shirtV = CGMutablePath()
            shirtV.move(to: CGPoint(x: -5, y: -33))
            shirtV.addLine(to: CGPoint(x: 7, y: -33))
            shirtV.addLine(to: CGPoint(x: 2, y: -14))
            shirtV.closeSubpath()
            fillAndStrokePath(ctx, path: shirtV, fill: pureWhite, stroke: inkBlack, lineWidth: 1.5)
            let tie = CGMutablePath()
            tie.move(to: CGPoint(x: 0, y: -31))
            tie.addLine(to: CGPoint(x: 4, y: -31))
            tie.addLine(to: CGPoint(x: 5, y: -10))
            tie.addLine(to: CGPoint(x: 2, y: -6))
            tie.addLine(to: CGPoint(x: -1, y: -10))
            tie.closeSubpath()
            fillAndStrokePath(ctx, path: tie, fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.4)

        case .femaleShopper:
            // Shoulder purse strap
            strokeLine(ctx, from: CGPoint(x: -8, y: -32), to: CGPoint(x: 11, y: -6), color: style.shirtAccent, width: 2.6)

        default:
            strokeLine(ctx, from: CGPoint(x: -12, y: -14), to: CGPoint(x: 12, y: -14), color: style.shirtAccent, width: 2.2)
        }
    }

    private static func drawEnemyHead(
        in ctx: CGContext,
        archetype: HoboEnemyArchetype,
        style: EnemyVisualStyle,
        expression: HoboExpression,
        facingRight: Bool
    ) {
        let faceColor = (expression == .disgusted) ? rgb(178, 224, 132) : style.skin

        // Female ponytail behind head
        if style.isFemale {
            let tail = CGMutablePath()
            tail.move(to: CGPoint(x: -10, y: -8))
            tail.addQuadCurve(to: CGPoint(x: -21, y: 6), control: CGPoint(x: -20, y: -8))
            tail.addQuadCurve(to: CGPoint(x: -11, y: 2), control: CGPoint(x: -14, y: 8))
            tail.closeSubpath()
            fillAndStrokePath(ctx, path: tail, fill: style.hair, stroke: inkBlack, lineWidth: 1.8)
        }

        fillAndStrokeEllipse(ctx, rect: CGRect(x: -11, y: -13, width: 24, height: 25), fill: faceColor, stroke: inkBlack, lineWidth: 2.2)

        // Nose
        fillAndStrokeEllipse(ctx, rect: CGRect(x: 7, y: -3, width: 6.5, height: 5.0), fill: faceColor, stroke: inkBlack, lineWidth: 1.6)

        // Eyes & mouth
        drawCartoonEyesAndMouth(in: ctx, expression: expression, moveState: nil, isHobo: false)

        // Archetype headgear / hairstyle
        switch archetype {
        case .bartKid:
            let spikes = CGMutablePath()
            spikes.move(to: CGPoint(x: -11, y: -8))
            for i in 0..<5 {
                let x0 = -10.0 + CGFloat(i) * 4.8
                spikes.addLine(to: CGPoint(x: x0 + 2.0, y: -19))
                spikes.addLine(to: CGPoint(x: x0 + 4.5, y: -10))
            }
            spikes.closeSubpath()
            fillAndStrokePath(ctx, path: spikes, fill: style.hair, stroke: inkBlack, lineWidth: 1.8)

        case .beatCop, .bossAngryCop:
            // Peaked police officer cap + gold badge + black visor
            let crown = CGRect(x: -13, y: -21, width: 26, height: 11)
            fillAndStrokeEllipse(ctx, rect: crown, fill: style.shirt, stroke: inkBlack, lineWidth: 2.0)
            fillAndStrokeRect(ctx, rect: CGRect(x: -10, y: -13, width: 22, height: 4.5), fill: inkBlack, stroke: inkBlack, lineWidth: 1.5)
            fillAndStrokeRect(ctx, rect: CGRect(x: 4, y: -11, width: 13, height: 3.5), cornerRadius: 1.5, fill: inkBlack, stroke: inkBlack, lineWidth: 1.4)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 1, y: -19, width: 5, height: 5.5), fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.2)
            if archetype == .bossAngryCop {
                // Bristling chief mustache!
                fillAndStrokeRect(ctx, rect: CGRect(x: 0, y: 2.5, width: 11, height: 3.8), cornerRadius: 1.5, fill: style.hair, stroke: inkBlack, lineWidth: 1.3)
            }

        case .riotCop:
            // Riot helmet + translucent cyan visor!
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -13, y: -18, width: 26, height: 18), fill: rgb(26, 36, 56), stroke: inkBlack, lineWidth: 2.2)
            fillAndStrokeRect(ctx, rect: CGRect(x: -2, y: -9, width: 16, height: 9), cornerRadius: 2.5, fill: rgb(116, 218, 250, 0.78), stroke: inkBlack, lineWidth: 1.7)

        case .wasteCollector, .grocerWorker:
            // Work cap
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -12, y: -17, width: 22, height: 9), fill: style.shirtAccent, stroke: inkBlack, lineWidth: 1.8)
            fillAndStrokeRect(ctx, rect: CGRect(x: 3, y: -11, width: 12, height: 3.2), cornerRadius: 1.5, fill: style.shirt, stroke: inkBlack, lineWidth: 1.5)

        case .bouncer, .clubGoer:
            // Cool dark sunglasses
            fillAndStrokeRect(ctx, rect: CGRect(x: -4, y: -6.5, width: 15, height: 5.2), cornerRadius: 1.5, fill: inkBlack, stroke: inkBlack, lineWidth: 1.2)
            if archetype == .clubGoer {
                let hair = CGMutablePath()
                hair.move(to: CGPoint(x: -11, y: -9))
                hair.addLine(to: CGPoint(x: -6, y: -20))
                hair.addLine(to: CGPoint(x: 2, y: -18))
                hair.addLine(to: CGPoint(x: 11, y: -19))
                hair.addLine(to: CGPoint(x: 10, y: -9))
                hair.closeSubpath()
                fillAndStrokePath(ctx, path: hair, fill: style.hair, stroke: inkBlack, lineWidth: 1.6)
            }

        default:
            // Standard parted hair / sporty headband
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -12, y: -16, width: 23, height: 9), fill: style.hair, stroke: inkBlack, lineWidth: 1.8)
            if archetype == .femaleJogger {
                fillAndStrokeRect(ctx, rect: CGRect(x: -11, y: -10, width: 23, height: 3.2), fill: style.shirt, stroke: inkBlack, lineWidth: 1.2)
            }
        }
        _ = facingRight
    }

    private static func drawEnemyLimb(
        in ctx: CGContext,
        from shoulder: CGPoint,
        to hand: CGPoint,
        sleeveColor: CGColor,
        skinColor: CGColor,
        handRadius: CGFloat
    ) {
        let mid = CGPoint(x: (shoulder.x + hand.x) * 0.5, y: (shoulder.y + hand.y) * 0.5 + 2.0)
        strokeLine(ctx, from: shoulder, to: mid, color: inkBlack, width: 10.0)
        strokeLine(ctx, from: shoulder, to: mid, color: sleeveColor, width: 6.0)
        strokeLine(ctx, from: mid, to: hand, color: inkBlack, width: 9.2)
        strokeLine(ctx, from: mid, to: hand, color: skinColor, width: 5.4)
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: hand.x - handRadius, y: hand.y - handRadius, width: handRadius * 2, height: handRadius * 2),
            fill: skinColor,
            stroke: inkBlack,
            lineWidth: 2.0
        )
    }

    private static func drawEnemyLeg(
        in ctx: CGContext,
        hip: CGPoint,
        foot: CGPoint,
        pants: CGColor,
        shoe: CGColor
    ) {
        strokeLine(ctx, from: hip, to: foot, color: inkBlack, width: 11.0)
        strokeLine(ctx, from: hip, to: foot, color: pants, width: 6.8)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: foot.x - 5, y: foot.y - 5.5, width: 15, height: 7.5), fill: shoe, stroke: inkBlack, lineWidth: 2.0)
    }

    private static func drawFallenHumanoidEnemy(
        in ctx: CGContext,
        archetype: HoboEnemyArchetype,
        style: EnemyVisualStyle,
        facingRight: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: 0, y: -8)
        drawEnemyLeg(in: ctx, hip: CGPoint(x: 8, y: 0), foot: CGPoint(x: 32, y: 2), pants: style.pants, shoe: style.shoes)
        fillAndStrokeRect(ctx, rect: CGRect(x: -22, y: -11, width: 32, height: 16), cornerRadius: 5, fill: style.shirt, stroke: inkBlack, lineWidth: 2.2)
        ctx.saveGState()
        ctx.translateBy(x: -30, y: -5)
        ctx.rotate(by: -1.2)
        drawEnemyHead(in: ctx, archetype: archetype, style: style, expression: .hurt, facingRight: facingRight)
        ctx.restoreGState()
    }

    private static func drawNauseaOverheadFX(in ctx: CGContext, above headPos: CGPoint, phase: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        for i in -1...1 {
            let bx = headPos.x + CGFloat(i) * 9.0
            let by = headPos.y - 20.0
            ctx.beginPath()
            ctx.move(to: CGPoint(x: bx, y: by))
            ctx.addCurve(
                to: CGPoint(x: bx + sin(phase + CGFloat(i)) * 4, y: by - 14),
                control1: CGPoint(x: bx - 4, y: by - 5),
                control2: CGPoint(x: bx + 4, y: by - 10)
            )
            ctx.setStrokeColor(rgb(138, 198, 38, 0.9))
            ctx.setLineWidth(2.2)
            ctx.strokePath()
        }
    }

    // MARK: - 3. Section 4 Vehicle Boss — CITY DUMP TRUCK (`Section_4_4.png` 1:1)

    private static func drawCityDumpTruckBoss(
        in ctx: CGContext,
        enemy: HoboEnemyState,
        cameraX: Double,
        frameTick: Int
    ) {
        let sx = CGFloat(enemy.x - cameraX)
        let gy = CGFloat(enemy.groundY)
        let hpRatio = CGFloat(max(0.0, min(1.0, enemy.maxHP > 0 ? enemy.hp / enemy.maxHP : 0)))
        let damaged = hpRatio < 0.72
        let critical = hpRatio < 0.38

        // Massive road shadow under truck
        drawGroundShadow(ctx, centerX: sx, groundY: gy + 4, zHeight: 0, baseWidth: 226.0, baseHeight: 26.0)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        let engineRumbleY: CGFloat = (enemy.aiState == .truckRamming || enemy.aiState == .truckHornTelegraph)
            ? CGFloat((frameTick % 4 < 2) ? -1.8 : 1.2)
            : sin(CGFloat(frameTick) * 0.25) * 0.8

        ctx.translateBy(x: sx, y: gy + engineRumbleY)
        if !enemy.facingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }

        // Canonical orientation: Facing RIGHT (+X), so rear green dump bed is on LEFT (-118..+18), front cab is on RIGHT (+16..+112)
        // When `enemy.facingRight == false`, horizontal flip places cab on LEFT and green bed on RIGHT (exact match to Section_4_4.png!)

        // Exhaust pipe behind cab
        fillAndStrokeRect(ctx, rect: CGRect(x: 10, y: -136, width: 8, height: 42), cornerRadius: 2, fill: rgb(92, 98, 106), stroke: inkBlack, lineWidth: 2.2)

        // Rear Corrugated Lime-Olive Dump Bed (#77A600)
        let dumpBed = CGMutablePath()
        dumpBed.move(to: CGPoint(x: -118, y: -128))
        dumpBed.addLine(to: CGPoint(x: 18, y: -122))
        dumpBed.addLine(to: CGPoint(x: 18, y: -26))
        dumpBed.addLine(to: CGPoint(x: -112, y: -26))
        dumpBed.closeSubpath()
        fillAndStrokePath(ctx, path: dumpBed, fill: rgb(119, 166, 0), stroke: inkBlack, lineWidth: 3.0)

        // Top lip & structural ribs on dump bed
        fillAndStrokeRect(ctx, rect: CGRect(x: -120, y: -132, width: 140, height: 9), cornerRadius: 2, fill: rgb(148, 198, 22), stroke: inkBlack, lineWidth: 2.4)
        for ribX in stride(from: -94.0, through: -6.0, by: 28.0) {
            fillAndStrokeRect(ctx, rect: CGRect(x: ribX, y: -121, width: 7, height: 92), fill: rgb(88, 128, 0), stroke: inkBlack, lineWidth: 1.6)
        }

        // Bold stenciled "CITY DUMP" / "TRUCK" lettering (always upright & left-to-right!)
        drawComicLabel(
            ctx,
            text: "CITY DUMP",
            center: CGPoint(x: -50, y: -86),
            fontSize: 19,
            fillTop: rgb(252, 236, 98),
            fillBottom: rgb(226, 152, 32),
            strokeColor: inkBlack,
            strokeWidth: 3.0,
            counterFlipX: !enemy.facingRight
        )
        drawComicLabel(
            ctx,
            text: "TRUCK",
            center: CGPoint(x: -50, y: -62),
            fontSize: 16,
            fillTop: rgb(252, 236, 98),
            fillBottom: rgb(226, 152, 32),
            strokeColor: inkBlack,
            strokeWidth: 2.8,
            counterFlipX: !enemy.facingRight
        )

        // Front Metallic Cab (#6F7F8E / olive-slate)
        let cab = CGMutablePath()
        cab.move(to: CGPoint(x: 18, y: -114))
        cab.addLine(to: CGPoint(x: 72, y: -110))
        cab.addLine(to: CGPoint(x: 96, y: -72))
        cab.addLine(to: CGPoint(x: 112, y: -66))
        cab.addLine(to: CGPoint(x: 112, y: -24))
        cab.addLine(to: CGPoint(x: 18, y: -24))
        cab.closeSubpath()
        fillAndStrokePath(ctx, path: cab, fill: rgb(112, 126, 138), stroke: inkBlack, lineWidth: 3.0)

        // Sky-blue Windshield + Furious/Panicked Garbageman Driver inside!
        let windshield = CGMutablePath()
        windshield.move(to: CGPoint(x: 30, y: -102))
        windshield.addLine(to: CGPoint(x: 68, y: -99))
        windshield.addLine(to: CGPoint(x: 88, y: -70))
        windshield.addLine(to: CGPoint(x: 30, y: -70))
        windshield.closeSubpath()
        fillAndStrokePath(ctx, path: windshield, fill: rgb(122, 198, 250), stroke: inkBlack, lineWidth: 2.4)

        // Driver silhouette & angry face inside cab
        ctx.saveGState()
        ctx.addPath(windshield)
        ctx.clip()
        fillAndStrokeEllipse(ctx, rect: CGRect(x: 42, y: -94, width: 20, height: 20), fill: rgb(246, 198, 152), stroke: inkBlack, lineWidth: 1.8)
        fillAndStrokeEllipse(ctx, rect: CGRect(x: 40, y: -98, width: 21, height: 8), fill: rgb(156, 218, 34), stroke: inkBlack, lineWidth: 1.5)
        ctx.setFillColor(inkBlack)
        ctx.fillEllipse(in: CGRect(x: 54, y: -88, width: 3, height: 3))
        strokeLine(ctx, from: CGPoint(x: 52, y: -91), to: CGPoint(x: 60, y: -89), color: inkBlack, width: 2.0)
        // Steering wheel
        strokeLine(ctx, from: CGPoint(x: 66, y: -70), to: CGPoint(x: 76, y: -80), color: inkBlack, width: 3.0)
        if damaged {
            // Cracked windshield spiderweb!
            strokeLine(ctx, from: CGPoint(x: 64, y: -84), to: CGPoint(x: 78, y: -95), color: pureWhite, width: 1.5)
            strokeLine(ctx, from: CGPoint(x: 64, y: -84), to: CGPoint(x: 82, y: -76), color: pureWhite, width: 1.5)
            strokeLine(ctx, from: CGPoint(x: 64, y: -84), to: CGPoint(x: 50, y: -74), color: pureWhite, width: 1.3)
        }
        ctx.restoreGState()

        // Heavy Chrome Grille, Front Bumper & Headlight
        fillAndStrokeRect(ctx, rect: CGRect(x: 98, y: -62, width: 14, height: 28), cornerRadius: 2, fill: rgb(202, 210, 218), stroke: inkBlack, lineWidth: 2.2)
        let bumperTilt: CGFloat = critical ? 0.14 : 0.0
        ctx.saveGState()
        ctx.translateBy(x: 110, y: -26)
        ctx.rotate(by: bumperTilt)
        fillAndStrokeRect(ctx, rect: CGRect(x: -12, y: -6, width: 22, height: 12), cornerRadius: 3, fill: rgb(186, 194, 204), stroke: inkBlack, lineWidth: 2.4)
        ctx.restoreGState()

        // Glowing Headlight + Horn Telegraph Warning Cone
        fillAndStrokeEllipse(ctx, rect: CGRect(x: 103, y: -64, width: 11, height: 11), fill: rgb(255, 238, 92), stroke: inkBlack, lineWidth: 2.0)
        if enemy.aiState == .truckHornTelegraph || enemy.aiState == .truckRamming {
            let beam = CGMutablePath()
            beam.move(to: CGPoint(x: 114, y: -60))
            beam.addLine(to: CGPoint(x: 175, y: -82))
            beam.addLine(to: CGPoint(x: 175, y: -34))
            beam.closeSubpath()
            ctx.addPath(beam)
            ctx.setFillColor(rgb(255, 236, 96, 0.34))
            ctx.fillPath()
            if enemy.aiState == .truckHornTelegraph {
                drawComicLabel(
                    ctx,
                    text: "HONK!!",
                    center: CGPoint(x: 84, y: -132),
                    fontSize: 18,
                    fillTop: rgb(255, 240, 88),
                    fillBottom: rgb(255, 96, 24),
                    strokeWidth: 2.8,
                    tiltRadians: -0.12,
                    counterFlipX: !enemy.facingRight
                )
            }
        }

        // Progressive Damage: dents & engine smoke plumes
        if damaged {
            strokeLine(ctx, from: CGPoint(x: 34, y: -52), to: CGPoint(x: 56, y: -42), color: inkBlack, width: 2.4)
            strokeLine(ctx, from: CGPoint(x: -82, y: -50), to: CGPoint(x: -58, y: -38), color: inkBlack, width: 2.4)
        }
        if critical {
            for p in 0..<3 {
                let rise = CGFloat((frameTick + p * 12) % 36)
                let r = 12.0 + rise * 0.45
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: 78 - rise * 0.4, y: -84 - rise * 1.4, width: r, height: r * 0.82),
                    fill: rgb(58, 58, 64, max(0.2, 0.82 - rise * 0.018)),
                    stroke: inkBlack,
                    lineWidth: 1.6
                )
            }
        }

        // Heavy Rotating Rubber Wheels with Lug-Nut Hubcaps
        let wheelAngle = CGFloat(enemy.x * 0.055)
        drawTruckWheel(in: ctx, center: CGPoint(x: -68, y: -22), radius: 24, angle: wheelAngle)
        drawTruckWheel(in: ctx, center: CGPoint(x: 64, y: -22), radius: 24, angle: wheelAngle)

        // Ramming speed lines / Braking tire smoke
        if enemy.aiState == .truckRamming {
            for i in 0..<4 {
                let ly = -42.0 - CGFloat(i) * 22.0
                strokeLine(ctx, from: CGPoint(x: -124, y: ly), to: CGPoint(x: -172, y: ly), color: rgb(255, 255, 255, 0.78), width: 3.0)
            }
        } else if enemy.aiState == .truckIdleBraking {
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -104, y: -18, width: 26, height: 16), fill: rgb(210, 210, 214, 0.8), stroke: inkBlack, lineWidth: 1.6)
        } else if enemy.aiState == .truckExploding {
            drawStarburstPolygon(in: ctx, center: CGPoint(x: -10, y: -74), innerRadius: 38, outerRadius: 84, points: 14, fill: rgb(255, 78, 18), stroke: inkBlack, lineWidth: 3.0)
            drawStarburstPolygon(in: ctx, center: CGPoint(x: -10, y: -74), innerRadius: 20, outerRadius: 48, points: 10, fill: rgb(255, 232, 64), stroke: inkBlack, lineWidth: 2.0)
            drawComicLabel(
                ctx,
                text: "KABOOM!",
                center: CGPoint(x: -10, y: -76),
                fontSize: 26,
                fillTop: rgb(255, 250, 140),
                fillBottom: rgb(255, 92, 16),
                strokeWidth: 3.4,
                counterFlipX: !enemy.facingRight
            )
        }
    }

    private static func drawTruckWheel(in ctx: CGContext, center: CGPoint, radius: CGFloat, angle: CGFloat) {
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2),
            fill: rgb(36, 38, 42),
            stroke: inkBlack,
            lineWidth: 3.0
        )
        let hubR = radius * 0.52
        fillAndStrokeEllipse(
            ctx,
            rect: CGRect(x: center.x - hubR, y: center.y - hubR, width: hubR * 2, height: hubR * 2),
            fill: rgb(168, 176, 184),
            stroke: inkBlack,
            lineWidth: 2.0
        )
        for k in 0..<4 {
            let a = angle + CGFloat(k) * (.pi * 0.5)
            let p = CGPoint(x: center.x + cos(a) * (hubR * 0.62), y: center.y + sin(a) * (hubR * 0.62))
            ctx.setFillColor(inkBlack)
            ctx.fillEllipse(in: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4))
        }
    }

    // MARK: - 4. Interactive Street Props (Galvanized Trash Can & Emerald Beer Bottle)

    private static func drawStreetProp(
        in ctx: CGContext,
        prop: HoboPropState,
        cameraX: Double,
        frameTick: Int
    ) {
        let sx = CGFloat(prop.x - cameraX)
        let gy = CGFloat(prop.groundY)
        let zh = CGFloat(max(0, prop.zHeight))
        let py = gy - zh

        let shadowW: CGFloat = (prop.kind == .trashCan) ? 34.0 : 16.0
        drawGroundShadow(ctx, centerX: sx, groundY: gy, zHeight: zh, baseWidth: shadowW, baseHeight: 9.0)

        ctx.saveGState()
        defer { ctx.restoreGState() }

        ctx.translateBy(x: sx, y: py - (prop.kind == .trashCan ? 18 : 10))
        if prop.isThrown {
            ctx.rotate(by: CGFloat(prop.rotation))
        }

        switch prop.kind {
        case .trashCan:
            drawTrashCanGraphic(in: ctx, broken: prop.isBroken, scale: 1.0)
        case .glassBottle:
            drawGlassBottleGraphic(in: ctx, broken: prop.isBroken, scale: 1.0)
        }
        _ = frameTick
    }

    private static func drawTrashCanGraphic(in ctx: CGContext, broken: Bool, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.scaleBy(x: scale, y: scale)

        if broken {
            // Dented sideways crushed steel trash can + popped lid
            ctx.saveGState()
            ctx.rotate(by: 1.18)
            fillAndStrokeRect(ctx, rect: CGRect(x: -14, y: -16, width: 28, height: 32), cornerRadius: 4, fill: rgb(146, 156, 166), stroke: inkBlack, lineWidth: 2.3)
            strokeLine(ctx, from: CGPoint(x: -8, y: -12), to: CGPoint(x: 6, y: 10), color: inkBlack, width: 2.0)
            ctx.restoreGState()
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 12, y: 4, width: 22, height: 8), fill: rgb(166, 176, 186), stroke: inkBlack, lineWidth: 2.0)
            return
        }

        // Classic corrugated cylindrical street trash bin
        let bodyRect = CGRect(x: -14, y: -16, width: 28, height: 33)
        fillAndStrokeRect(ctx, rect: bodyRect, cornerRadius: 3.5, fill: rgb(158, 168, 178), stroke: inkBlack, lineWidth: 2.4)

        // Darker metallic right-side shading
        ctx.setFillColor(rgb(122, 132, 142))
        ctx.fill(CGRect(x: 3, y: -14, width: 9, height: 29))

        // Vertical ribs
        for rx in [-7.0, 0.0, 7.0] as [CGFloat] {
            strokeLine(ctx, from: CGPoint(x: rx, y: -12), to: CGPoint(x: rx, y: 13), color: inkBlack, width: 1.5)
        }

        // Side handles
        ctx.setStrokeColor(inkBlack)
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: -18, y: -8, width: 4, height: 9))
        ctx.stroke(CGRect(x: 14, y: -8, width: 4, height: 9))

        // Domed lid + top loop handle
        fillAndStrokeRect(ctx, rect: CGRect(x: -16, y: -21, width: 32, height: 6), cornerRadius: 2.5, fill: rgb(182, 190, 198), stroke: inkBlack, lineWidth: 2.3)
        fillAndStrokeRect(ctx, rect: CGRect(x: -5, y: -25, width: 10, height: 4), cornerRadius: 1.5, fill: rgb(142, 150, 158), stroke: inkBlack, lineWidth: 1.9)
    }

    private static func drawGlassBottleGraphic(in ctx: CGContext, broken: Bool, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.scaleBy(x: scale, y: scale)

        if broken {
            for i in -1...1 {
                let tri = CGMutablePath()
                let ox = CGFloat(i) * 8.0
                tri.move(to: CGPoint(x: ox - 4, y: 8))
                tri.addLine(to: CGPoint(x: ox + 2, y: 1))
                tri.addLine(to: CGPoint(x: ox + 5, y: 9))
                tri.closeSubpath()
                fillAndStrokePath(ctx, path: tri, fill: rgb(46, 152, 68), stroke: inkBlack, lineWidth: 1.6)
            }
            return
        }

        // Emerald green beer bottle + tan paper label + white glass glint
        fillAndStrokeRect(ctx, rect: CGRect(x: -4.5, y: -4, width: 9, height: 15), cornerRadius: 2.5, fill: rgb(42, 142, 62), stroke: inkBlack, lineWidth: 2.0)
        fillAndStrokeRect(ctx, rect: CGRect(x: -2.2, y: -12, width: 4.4, height: 9), cornerRadius: 1.2, fill: rgb(42, 142, 62), stroke: inkBlack, lineWidth: 1.9)
        fillAndStrokeRect(ctx, rect: CGRect(x: -4.0, y: 0, width: 8.0, height: 6.0), fill: rgb(236, 214, 156), stroke: inkBlack, lineWidth: 1.2)
        strokeLine(ctx, from: CGPoint(x: -2.2, y: -3), to: CGPoint(x: -2.2, y: 8), color: rgb(196, 252, 206, 0.8), width: 1.4)
    }

    // MARK: - 5. Gross Bodily-Fluid & Sonic Projectiles (All 6 Combos)

    private static func drawGrossProjectile(
        in ctx: CGContext,
        projectile: HoboProjectileState,
        cameraX: Double,
        frameTick: Int
    ) {
        let sx = CGFloat(projectile.x - cameraX)
        let sy = CGFloat(projectile.groundY - projectile.zHeight)
        let lifeFrac = CGFloat(max(0.15, min(1.0, projectile.remainingTime / max(0.05, projectile.maxLifetime))))
        let r = CGFloat(max(8.0, projectile.radius))
        let dir: CGFloat = projectile.facingRight ? 1.0 : -1.0
        let wobble = sin(CGFloat(frameTick) * 0.35 + CGFloat(projectile.id)) * 3.0

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(min(1.0, lifeFrac * 1.35))

        switch projectile.kind {
        case .spitBlob:
            // Glossy cyan-blue loogie teardrop + droplets (All_Combos AAS!)
            let main = CGRect(x: sx - 11, y: sy - 7 + wobble * 0.4, width: 22, height: 14)
            fillAndStrokeEllipse(ctx, rect: main, fill: rgb(74, 204, 248), stroke: inkBlack, lineWidth: 2.2)
            ctx.setFillColor(rgb(230, 252, 255))
            ctx.fillEllipse(in: CGRect(x: sx - 5, y: sy - 4, width: 8, height: 4))
            fillAndStrokeEllipse(ctx, rect: CGRect(x: sx - dir * 16 - 4, y: sy - 3, width: 8, height: 6), fill: rgb(118, 222, 255), stroke: inkBlack, lineWidth: 1.5)

        case .snotRocket:
            // Twin stretchy yellow-green snot globs (All_Combos SSA!)
            strokeLine(ctx, from: CGPoint(x: sx - dir * 20, y: sy), to: CGPoint(x: sx, y: sy + wobble * 0.4), color: rgb(164, 208, 28), width: 6.0)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: sx - 10, y: sy - 8, width: 20, height: 15), fill: rgb(186, 226, 36), stroke: inkBlack, lineWidth: 2.1)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: sx - dir * 12 - 6, y: sy + 2, width: 12, height: 10), fill: rgb(152, 194, 24), stroke: inkBlack, lineWidth: 1.7)

        case .belchCloud:
            // Billowing olive-green burp cloud + sonic rings (Showcase Scene 2!)
            let puffOffsets: [(CGFloat, CGFloat, CGFloat)] = [(-14, -6, 0.55), (8, -10, 0.62), (16, 6, 0.52), (-4, 10, 0.58), (0, 0, 0.72)]
            for (ox, oy, sc) in puffOffsets {
                let pr = r * sc
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: sx + ox - pr * 0.5, y: sy + oy - pr * 0.45, width: pr, height: pr * 0.9),
                    fill: rgb(146, 188, 38, 0.86),
                    stroke: inkBlack,
                    lineWidth: 2.0
                )
            }
            ctx.setStrokeColor(rgb(208, 238, 86, 0.85))
            ctx.setLineWidth(2.4)
            ctx.strokeEllipse(in: CGRect(x: sx + dir * 12 - 8, y: sy - 18, width: 16, height: 36))

        case .fartCloud:
            // Toxic brown-olive multi-puff fart cloud (All_Combos SA!)
            let puffs: [(CGFloat, CGFloat, CGFloat)] = [(-12, -8, 0.56), (12, -6, 0.54), (-6, 9, 0.58), (10, 8, 0.52), (0, 0, 0.68)]
            for (idx, p) in puffs.enumerated() {
                let pr = r * p.2
                let col = (idx % 2 == 0) ? rgb(142, 118, 34, 0.88) : rgb(124, 148, 38, 0.86)
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: sx + p.0 - pr * 0.5, y: sy + p.1 - pr * 0.45, width: pr, height: pr * 0.9),
                    fill: col,
                    stroke: inkBlack,
                    lineWidth: 2.0
                )
            }

        case .vomitStream:
            // High-pressure cartoon green barf torrent with chunks (Showcase Scene 3!)
            let len = max(68.0, r * 1.45)
            let startX = sx - dir * (len * 0.55)
            let endX = sx + dir * (len * 0.45)
            let beam = CGMutablePath()
            beam.move(to: CGPoint(x: startX, y: sy - 9))
            beam.addCurve(
                to: CGPoint(x: endX, y: sy - 15 + wobble),
                control1: CGPoint(x: (startX + endX) * 0.5, y: sy - 18 - wobble),
                control2: CGPoint(x: endX - dir * 14, y: sy - 16)
            )
            beam.addArc(center: CGPoint(x: endX, y: sy + wobble * 0.5), radius: 15, startAngle: -.pi * 0.5, endAngle: .pi * 0.5, clockwise: !projectile.facingRight)
            beam.addCurve(
                to: CGPoint(x: startX, y: sy + 9),
                control1: CGPoint(x: endX - dir * 16, y: sy + 17),
                control2: CGPoint(x: (startX + endX) * 0.5, y: sy + 18 + wobble)
            )
            beam.closeSubpath()
            fillAndStrokePath(ctx, path: beam, fill: rgb(92, 198, 32), stroke: inkBlack, lineWidth: 2.5)

            // Lighter green highlight core + orange carrot speckles
            strokeLine(ctx, from: CGPoint(x: startX + dir * 8, y: sy - 2), to: CGPoint(x: endX - dir * 8, y: sy + wobble * 0.4), color: rgb(156, 236, 62), width: 6.5)
            for c in 0..<4 {
                let cx = startX + dir * CGFloat(14 + c * 16)
                let cy = sy + CGFloat((c % 2 == 0) ? -4 : 5)
                ctx.setFillColor(rgb(232, 142, 34))
                ctx.fillEllipse(in: CGRect(x: cx - 2.5, y: cy - 2.5, width: 5, height: 5))
            }

        case .poopShockwave:
            // Explosive brown-ochre dung shockwave & green stink rings (All_Combos SAS!)
            ctx.setStrokeColor(rgb(138, 168, 34, 0.85))
            ctx.setLineWidth(3.2)
            ctx.strokeEllipse(in: CGRect(x: sx - r * 0.8, y: sy - r * 0.55, width: r * 1.6, height: r * 1.1))

            let blobs: [(CGFloat, CGFloat, CGFloat)] = [(-18, -6, 26), (14, -8, 24), (-8, 10, 28), (18, 8, 22), (0, 0, 34)]
            for (bx, by, sz) in blobs {
                fillAndStrokeEllipse(
                    ctx,
                    rect: CGRect(x: sx + bx - sz * 0.5, y: sy + by - sz * 0.42, width: sz, height: sz * 0.84),
                    fill: rgb(116, 74, 24, 0.94),
                    stroke: inkBlack,
                    lineWidth: 2.2
                )
            }
        }
    }

    // MARK: - 6. Comic-Book Hit Stars & FX Particles

    private static func drawFXParticle(
        in ctx: CGContext,
        particle: HoboFXParticle,
        cameraX: Double,
        frameTick: Int
    ) {
        let sx: CGFloat
        if cameraX > 620.0 && particle.x >= 0 && particle.x <= 600.0 && (particle.x - cameraX) < -120.0 {
            sx = CGFloat(particle.x)
        } else {
            sx = CGFloat(particle.x - cameraX)
        }
        if sx < -140 || sx > 740 { return }

        let sy = CGFloat(particle.y)
        let progress = CGFloat(min(1.0, max(0.0, particle.lifetime / max(0.05, particle.maxLifetime))))
        let alpha = max(0.15, 1.0 - progress * 0.78)
        let sc = CGFloat(max(0.3, particle.scale)) * (1.0 + progress * 0.18)

        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(alpha)

        switch particle.kind {
        case .hitStarPow, .hitStarSmack:
            let outerColor = (particle.kind == .hitStarPow) ? rgb(255, 92, 22) : rgb(255, 58, 36)
            let innerColor = rgb(255, 238, 72)
            drawStarburstPolygon(
                in: ctx,
                center: CGPoint(x: sx, y: sy),
                innerRadius: 15 * sc,
                outerRadius: 31 * sc,
                points: 11,
                fill: outerColor,
                stroke: inkBlack,
                lineWidth: 2.6
            )
            drawStarburstPolygon(
                in: ctx,
                center: CGPoint(x: sx, y: sy),
                innerRadius: 8 * sc,
                outerRadius: 18 * sc,
                points: 9,
                fill: innerColor,
                stroke: inkBlack,
                lineWidth: 1.4
            )
            let defaultText = (particle.kind == .hitStarPow) ? "POW!" : "SMACK!"
            let text = particle.label ?? defaultText
            drawComicLabel(
                ctx,
                text: text,
                center: CGPoint(x: sx, y: sy),
                fontSize: 15.0 * sc,
                fillTop: rgb(255, 252, 175),
                fillBottom: rgb(255, 176, 32),
                strokeColor: inkBlack,
                strokeWidth: 2.8,
                tiltRadians: (particle.kind == .hitStarPow) ? -0.14 : 0.12
            )

        case .glassShard:
            ctx.translateBy(x: sx, y: sy)
            ctx.rotate(by: progress * 5.0 + CGFloat(particle.id))
            let tri = CGMutablePath()
            tri.move(to: CGPoint(x: -5 * sc, y: 4 * sc))
            tri.addLine(to: CGPoint(x: 0, y: -6 * sc))
            tri.addLine(to: CGPoint(x: 5 * sc, y: 3 * sc))
            tri.closeSubpath()
            fillAndStrokePath(ctx, path: tri, fill: rgb(56, 176, 82), stroke: inkBlack, lineWidth: 1.5)

        case .metalDent:
            for k in 0..<4 {
                let ang = CGFloat(k) * 1.57 + progress * 3.0
                strokeLine(
                    ctx,
                    from: CGPoint(x: sx + cos(ang) * 4, y: sy + sin(ang) * 4),
                    to: CGPoint(x: sx + cos(ang) * 15 * sc, y: sy + sin(ang) * 15 * sc),
                    color: rgb(235, 242, 250),
                    width: 2.4
                )
            }

        case .stinkWave:
            for i in -1...1 {
                let bx = sx + CGFloat(i) * 8.0 * sc
                ctx.beginPath()
                ctx.move(to: CGPoint(x: bx, y: sy + 8))
                ctx.addCurve(
                    to: CGPoint(x: bx, y: sy - 16 * sc),
                    control1: CGPoint(x: bx - 6, y: sy),
                    control2: CGPoint(x: bx + 6, y: sy - 8)
                )
                ctx.setStrokeColor(rgb(142, 188, 36))
                ctx.setLineWidth(2.4)
                ctx.strokePath()
            }

        case .vomitSplash:
            fillAndStrokeEllipse(
                ctx,
                rect: CGRect(x: sx - 8 * sc, y: sy - 5 * sc, width: 16 * sc, height: 10 * sc),
                fill: rgb(96, 202, 34),
                stroke: inkBlack,
                lineWidth: 1.7
            )

        case .truckSmoke:
            let r = 18.0 * sc
            fillAndStrokeEllipse(
                ctx,
                rect: CGRect(x: sx - r, y: sy - r * 0.8, width: r * 2, height: r * 1.6),
                fill: rgb(64, 66, 72, 0.85),
                stroke: inkBlack,
                lineWidth: 2.0
            )
            fillAndStrokeEllipse(
                ctx,
                rect: CGRect(x: sx - r * 0.4, y: sy - r * 1.1, width: r * 1.3, height: r * 1.1),
                fill: rgb(96, 98, 106, 0.78),
                stroke: inkBlack,
                lineWidth: 1.6
            )

        case .explosionFire:
            drawStarburstPolygon(
                in: ctx,
                center: CGPoint(x: sx, y: sy),
                innerRadius: 16 * sc,
                outerRadius: 34 * sc,
                points: 12,
                fill: rgb(255, 76, 18),
                stroke: inkBlack,
                lineWidth: 2.4
            )
            fillAndStrokeEllipse(
                ctx,
                rect: CGRect(x: sx - 12 * sc, y: sy - 12 * sc, width: 24 * sc, height: 24 * sc),
                fill: rgb(255, 228, 68),
                stroke: inkBlack,
                lineWidth: 1.5
            )

        case .dizzyStars:
            for k in 0..<3 {
                let ang = CGFloat(frameTick) * 0.12 + CGFloat(k) * (.pi * 2.0 / 3.0)
                let px = sx + cos(ang) * 16 * sc
                let py = sy + sin(ang) * 6 * sc
                drawStarburstPolygon(in: ctx, center: CGPoint(x: px, y: py), innerRadius: 3, outerRadius: 7 * sc, points: 5, fill: rgb(255, 232, 58), stroke: inkBlack, lineWidth: 1.4)
            }

        case .sleepZzz:
            drawComicLabel(
                ctx,
                text: particle.label ?? "ZZZ",
                center: CGPoint(x: sx, y: sy),
                fontSize: 15 * sc,
                fillTop: pureWhite,
                fillBottom: rgb(198, 226, 255),
                strokeWidth: 2.2,
                tiltRadians: -0.18
            )
        }
    }

    private static func drawStarburstPolygon(
        in ctx: CGContext,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        points: Int,
        fill: CGColor,
        stroke: CGColor,
        lineWidth: CGFloat
    ) {
        let count = max(4, points)
        let path = CGMutablePath()
        for i in 0..<(count * 2) {
            let ang = (CGFloat(i) * .pi) / CGFloat(count) - .pi * 0.5
            let rad = (i % 2 == 0) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + cos(ang) * rad, y: center.y + sin(ang) * rad)
            if i == 0 {
                path.move(to: pt)
            } else {
                path.addLine(to: pt)
            }
        }
        path.closeSubpath()
        fillAndStrokePath(ctx, path: path, fill: fill, stroke: stroke, lineWidth: lineWidth)
    }

    // MARK: - 7. High-Precision Character & Truck Portraits (HUD 74×92, Combo Cards & Giant Title Art)

    private static func drawHoboPortrait(
        in ctx: CGContext,
        rect: CGRect,
        expression: HoboExpression,
        facingRight: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let unit = min(rect.width / 74.0, rect.height / 92.0)
        let isLargeArtwork = min(rect.width, rect.height) > 135.0

        // Special 1:1 All_Combos.png pose for SA (Fart) & SAS (Poop Blast) cards where Hobo bends away!
        if expression == .grossAttack && !facingRight && !isLargeArtwork {
            ctx.translateBy(x: rect.midX, y: rect.minY + rect.height * 0.58)
            ctx.scaleBy(x: unit, y: unit)
            // Bent-over torso facing left + blue denim shorts + cartoon bare butt cheeks on right (+X)!
            fillAndStrokeEllipse(ctx, rect: CGRect(x: -24, y: -8, width: 36, height: 28), fill: hoboTankWhite, stroke: inkBlack, lineWidth: 2.3)
            fillAndStrokeRect(ctx, rect: CGRect(x: -2, y: 6, width: 26, height: 28), cornerRadius: 6, fill: hoboJeansBlue, stroke: inkBlack, lineWidth: 2.3)
            fillAndStrokeEllipse(ctx, rect: CGRect(x: 10, y: 4, width: 22, height: 22), fill: hoboSkin, stroke: inkBlack, lineWidth: 2.3)
            strokeLine(ctx, from: CGPoint(x: 20, y: 8), to: CGPoint(x: 24, y: 20), color: inkBlack, width: 1.8)
            drawHoboArm(in: ctx, shoulder: CGPoint(x: -14, y: 4), hand: CGPoint(x: -8, y: 28), clenched: true)
            ctx.saveGState()
            ctx.translateBy(x: -16, y: -20)
            ctx.scaleBy(x: -1.0, y: 1.0)
            drawHoboHead(in: ctx, expression: .smug, moveState: nil, scale: 1.18)
            ctx.restoreGState()
            return
        }

        ctx.translateBy(x: rect.midX, y: rect.minY + rect.height * (isLargeArtwork ? 0.54 : 0.58))
        if !facingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }
        ctx.scaleBy(x: unit, y: unit)

        // Broad muscular shoulders + white tank-top straps (exact match to HUD & Title_Screen.png!)
        let shoulders = CGMutablePath()
        shoulders.move(to: CGPoint(x: -36, y: 40))
        shoulders.addQuadCurve(to: CGPoint(x: -18, y: 8), control: CGPoint(x: -34, y: 14))
        shoulders.addLine(to: CGPoint(x: 18, y: 8))
        shoulders.addQuadCurve(to: CGPoint(x: 36, y: 40), control: CGPoint(x: 34, y: 14))
        shoulders.closeSubpath()
        fillAndStrokePath(ctx, path: shoulders, fill: hoboSkin, stroke: inkBlack, lineWidth: 2.5)

        let tank = CGMutablePath()
        tank.move(to: CGPoint(x: -20, y: 40))
        tank.addLine(to: CGPoint(x: -15, y: 10))
        tank.addLine(to: CGPoint(x: -8, y: 10))
        tank.addQuadCurve(to: CGPoint(x: 8, y: 10), control: CGPoint(x: 0, y: 22))
        tank.addLine(to: CGPoint(x: 15, y: 10))
        tank.addLine(to: CGPoint(x: 22, y: 40))
        tank.closeSubpath()
        fillAndStrokePath(ctx, path: tank, fill: hoboTankWhite, stroke: inkBlack, lineWidth: 2.4)

        // Detailed Hobo Head scaled up for crisp portrait framing
        ctx.saveGState()
        ctx.translateBy(x: -1, y: -12)
        drawHoboHead(in: ctx, expression: expression, moveState: nil, scale: 1.62)
        ctx.restoreGState()

        // On Title Screen / furious hero bust, raise Hobo's iconic oversized clenched fist in foreground!
        if isLargeArtwork || expression == .furious {
            let fistCenter = isLargeArtwork ? CGPoint(x: 20, y: 20) : CGPoint(x: 22, y: 24)
            let fistR: CGFloat = isLargeArtwork ? 15.0 : 10.5
            fillAndStrokeEllipse(
                ctx,
                rect: CGRect(x: fistCenter.x - fistR, y: fistCenter.y - fistR * 0.9, width: fistR * 2, height: fistR * 1.8),
                fill: hoboSkin,
                stroke: inkBlack,
                lineWidth: 2.6
            )
            // Knuckle lines
            for k in -1...1 {
                let kx = fistCenter.x - 4 + CGFloat(k) * 4.5
                strokeLine(ctx, from: CGPoint(x: kx, y: fistCenter.y - 5), to: CGPoint(x: kx, y: fistCenter.y + 3), color: inkBlack, width: 1.5)
            }
        }
    }

    private static func drawEnemyBustPortrait(
        in ctx: CGContext,
        rect: CGRect,
        archetype: HoboEnemyArchetype,
        expression: HoboExpression,
        facingRight: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let style = visualStyle(for: archetype, seed: 1)
        let unit = min(rect.width / 74.0, rect.height / 92.0)

        ctx.translateBy(x: rect.midX, y: rect.minY + rect.height * 0.60)
        if !facingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }
        ctx.scaleBy(x: unit, y: unit)

        // Shoulders & archetype uniform torso top
        ctx.saveGState()
        ctx.translateBy(x: 0, y: 42)
        ctx.scaleBy(x: 1.35, y: 1.15)
        drawEnemyTorso(in: ctx, archetype: archetype, style: style, facingRight: facingRight)
        ctx.restoreGState()

        // Large expressive enemy head
        ctx.saveGState()
        ctx.translateBy(x: -1, y: -12)
        ctx.scaleBy(x: 1.58, y: 1.58)
        drawEnemyHead(in: ctx, archetype: archetype, style: style, expression: expression, facingRight: facingRight)
        ctx.restoreGState()
    }

    private static func drawDumpTruckPortrait(
        in ctx: CGContext,
        rect: CGRect,
        expression: HoboExpression,
        facingRight: Bool
    ) {
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let unit = min(rect.width / 74.0, rect.height / 92.0)
        ctx.translateBy(x: rect.midX, y: rect.minY + rect.height * 0.68)
        if !facingRight {
            ctx.scaleBy(x: -1.0, y: 1.0)
        }
        ctx.scaleBy(x: unit, y: unit)

        // 3/4 Portrait of City Dump Truck (matching Section_4_4.png top-right HUD!)
        // Rear lime-green dump body (-34..+4) + Front blue-slate cab (+2..+33)
        fillAndStrokeRect(ctx, rect: CGRect(x: -35, y: -42, width: 40, height: 38), cornerRadius: 3, fill: rgb(119, 166, 0), stroke: inkBlack, lineWidth: 2.2)
        drawComicLabel(
            ctx,
            text: "DUMP",
            center: CGPoint(x: -15, y: -23),
            fontSize: 10.5,
            fillTop: rgb(252, 236, 98),
            strokeWidth: 2.0,
            counterFlipX: !facingRight
        )

        let cab = CGMutablePath()
        cab.move(to: CGPoint(x: 2, y: -38))
        cab.addLine(to: CGPoint(x: 22, y: -36))
        cab.addLine(to: CGPoint(x: 33, y: -18))
        cab.addLine(to: CGPoint(x: 33, y: -4))
        cab.addLine(to: CGPoint(x: 2, y: -4))
        cab.closeSubpath()
        fillAndStrokePath(ctx, path: cab, fill: rgb(88, 128, 168), stroke: inkBlack, lineWidth: 2.2)

        fillAndStrokeRect(ctx, rect: CGRect(x: 7, y: -33, width: 17, height: 14), cornerRadius: 2, fill: rgb(138, 208, 252), stroke: inkBlack, lineWidth: 1.8)
        drawTruckWheel(in: ctx, center: CGPoint(x: -18, y: -2), radius: 9.5, angle: 0.4)
        drawTruckWheel(in: ctx, center: CGPoint(x: 18, y: -2), radius: 9.5, angle: 0.4)
        _ = expression
    }
}
