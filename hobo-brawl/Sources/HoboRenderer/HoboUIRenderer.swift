import AppKit
import CoreGraphics
import CoreText
import Foundation
import HoboCore
import HoboWorld

public enum HoboUIRenderer {
    private static let cachedCatalog: HoboCampaignCatalog = HoboCampaignBuilder.buildCatalog()

    // MARK: - Public API (02_MODULE_INTERFACES.md)

    /// Renders in-game HUD in 600x470 top-left logical coordinates:
    /// - Top-left Hobo portrait (12,20,74,92) + health bar (12,114,74,11)
    /// - Top-right Target/Boss symmetric portrait (514,20,74,92) + health bar (514,114,74,11)
    /// - Flashing gold comic "GO! ->" arrow on wave clear
    /// - Top-center "NEW COMBO!" unlock burst + bottom "PRESS P TO VIEW COMBOS" prompt
    /// - Bottom-right mute speaker circular toggle
    public static func renderGameplayHUD(
        in ctx: CGContext,
        state: HoboGameState
    ) {
        ctx.saveGState()

        // 1. Left Hobo Portrait + Health Bar
        let hoboExpr = resolveHoboHUDExpression(state: state)
        drawHUDPortraitUnit(
            in: ctx,
            portraitRect: HoboUIRectLayout.hoboPortraitFrame,
            barRect: HoboUIRectLayout.hoboHealthBarFrame,
            subject: .hobo,
            expression: hoboExpr,
            facingRight: true,
            hp: state.player.hp,
            maxHP: max(1.0, state.player.maxHP),
            isBoss: false,
            caption: nil
        )

        // 2. Right Target / Boss Symmetric Portrait + Health Bar
        let resolvedTarget = resolveActiveTargetHUD(state: state)
        if let target = resolvedTarget {
            let bossLabel: String? = target.archetype.isBoss ? target.archetype.displayName : nil
            drawHUDPortraitUnit(
                in: ctx,
                portraitRect: HoboUIRectLayout.targetPortraitFrame,
                barRect: HoboUIRectLayout.targetHealthBarFrame,
                subject: .enemy(target.archetype),
                expression: target.expression,
                facingRight: false,
                hp: target.hp,
                maxHP: max(1.0, target.maxHP),
                isBoss: target.archetype.isBoss,
                caption: bossLabel
            )
        }

        // 3. Flashing "GO! ->" Wave Clear Prompt (auto-shifts left if Target HUD is visible so zero overlap)
        if state.showGoArrow {
            let pulse = 0.5 + 0.5 * sin(Double(state.frameTick) * 0.16)
            let bobX = CGFloat(sin(Double(state.frameTick) * 0.18) * 4.5)
            let arrowBaseX: CGFloat = (resolvedTarget != nil) ? 358.0 : 434.0
            let goRect = CGRect(x: arrowBaseX + bobX, y: 38.0, width: 142.0, height: 62.0)
            drawGoAdvanceArrow(in: ctx, rect: goRect, pulse: CGFloat(pulse))
        }

        // 4. "NEW COMBO!" Milestone Unlock Banner + Bottom P-Hint
        if let combo = state.newlyUnlockedComboBanner, state.comboBannerTimer > 0 {
            drawNewComboBanner(in: ctx, combo: combo, frameTick: state.frameTick, timer: state.comboBannerTimer)
        }

        // 5. Bottom-Right Circular Speaker / Mute Button
        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )

        ctx.restoreGState()
    }

    /// Renders full-screen UI menus, overlays, and comic cutscenes in 600x470 top-left coordinates.
    public static func renderScreenOverlay(
        in ctx: CGContext,
        state: HoboGameState,
        highScores: [HoboHighScoreEntry]
    ) {
        ctx.saveGState()

        switch state.screenMode {
        case .title:
            renderTitleScreen(in: ctx, state: state)
        case .credits:
            renderCreditsAndScoresScreen(in: ctx, state: state, highScores: highScores)
        case .difficultySelect:
            renderDifficultyAndPasswordScreen(in: ctx, state: state)
        case .introCutscene:
            renderIntroCutsceneScreen(in: ctx, state: state)
        case .pausedCombos:
            renderPausedCombosScreen(in: ctx, state: state)
        case .checkpointCard:
            renderCheckpointPasswordScreen(in: ctx, state: state)
        case .endingCutscene:
            renderEndingCutsceneScreen(in: ctx, state: state)
        case .congratsSuperhobo:
            renderCongratsSuperhoboScreen(in: ctx, state: state)
        case .gameOver:
            renderGameOverScreen(in: ctx, state: state)
        case .playing:
            renderGameplayHUD(in: ctx, state: state)
        }

        ctx.restoreGState()
    }

    // MARK: - 1. Title Screen (Title_Screen.png — Crimson #AB1500 + Left Gold Typography + Right Giant Furious Hobo)

    private static func renderTitleScreen(in ctx: CGContext, state: HoboGameState) {
        drawCrimsonMenuBackdrop(in: ctx, frameTick: state.frameTick, includeCinemaBars: true)

        // Right-half giant SeethingSwarm Hobo half-body comic illustration (x = 300..598, y = 54..466)
        drawTitleHeroHoboIllustration(in: ctx, frameTick: state.frameTick)

        // Top-left giant slanted comic "HOBO" logo (12, 22, 302x102)
        drawGoldComicText(
            in: ctx,
            text: "HOBO",
            rect: CGRect(x: 12, y: 20, width: 304, height: 104),
            fontSize: 94,
            alignment: .left,
            italicSkew: 0.14,
            strokeWidth: 7.5,
            shadowOffset: CGSize(width: 5.0, height: 5.5),
            brightGold: false
        )

        // Subtitle & original copyright line
        drawSolidComicText(
            in: ctx,
            text: "Copyright ArmorGames 2008 • SeethingSwarm",
            rect: CGRect(x: 16, y: 126, width: 296, height: 20),
            fontSize: 13.5,
            fillColor: srgb(0.96, 0.86, 0.58),
            strokeColor: srgb(0.32, 0.03, 0.0),
            strokeWidth: 2.6,
            alignment: .left,
            italicSkew: 0.05
        )

        drawSolidComicText(
            in: ctx,
            text: "THE ORIGINAL STREET BRAWLER",
            rect: CGRect(x: 16, y: 148, width: 276, height: 18),
            fontSize: 12.5,
            fillColor: srgb(1.0, 0.95, 0.80),
            strokeColor: srgb(0.24, 0.02, 0.0),
            strokeWidth: 2.4,
            alignment: .left,
            italicSkew: 0.08
        )

        // Primary "PLAY!" button (HoboUIRectLayout.titlePlayButton = (12, 200, 190, 66))
        let playHovered = isRectHovered(HoboUIRectLayout.titlePlayButton, in: state)
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.titlePlayButton,
            label: "PLAY!",
            fontSize: 50,
            isHovered: playHovered,
            isSelected: false,
            alignment: .left,
            showPlate: playHovered
        )

        // Secondary "COMBOS & CREDITS" button (HoboUIRectLayout.titleCreditsButton = (12, 280, 280, 38))
        let creditsHovered = isRectHovered(HoboUIRectLayout.titleCreditsButton, in: state)
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.titleCreditsButton,
            label: "COMBOS & CREDITS",
            fontSize: 25,
            isHovered: creditsHovered,
            isSelected: false,
            alignment: .left,
            showPlate: creditsHovered
        )

        // Compact control cheat-sheet badge on lower-left
        drawTitleControlsHintCard(in: ctx, rect: CGRect(x: 14, y: 338, width: 268, height: 74))

        // Classic 2008 ArmorGames & SeethingSwarm lower-left emblem
        drawArmorGamesEmblem(in: ctx, origin: CGPoint(x: 16, y: 424))

        // Bottom-right mute speaker button
        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 2. Difficulty & Password Screen (Difficulty_Select.png)

    private static func renderDifficultyAndPasswordScreen(in ctx: CGContext, state: HoboGameState) {
        drawCrimsonMenuBackdrop(in: ctx, frameTick: state.frameTick, includeCinemaBars: true)

        // Top header: CHOOSE DIFFICULTY
        drawGoldComicText(
            in: ctx,
            text: "CHOOSE DIFFICULTY",
            rect: CGRect(x: 56, y: 20, width: 488, height: 54),
            fontSize: 44,
            alignment: .center,
            italicSkew: 0.12,
            strokeWidth: 6.0,
            shadowOffset: CGSize(width: 4.0, height: 4.5),
            brightGold: false
        )

        // Three centered difficulty buttons (EASY / NORMAL / HARD)
        let diffs: [(HoboDifficulty, CGRect)] = [
            (.easy, HoboUIRectLayout.diffEasyButton),
            (.normal, HoboUIRectLayout.diffNormalButton),
            (.hard, HoboUIRectLayout.diffHardButton)
        ]
        for (diff, rect) in diffs {
            let hovered = isRectHovered(rect, in: state)
            let selected = (state.difficulty == diff)
            drawComicMenuButton(
                in: ctx,
                rect: rect,
                label: diff.displayName,
                fontSize: 34,
                isHovered: hovered,
                isSelected: selected,
                alignment: .center,
                showPlate: true
            )
        }

        // Divider groove above Password section
        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.45, 0.04, 0.0, 0.85))
        ctx.setLineWidth(2.0)
        ctx.move(to: CGPoint(x: 115, y: 286))
        ctx.addLine(to: CGPoint(x: 485, y: 286))
        ctx.strokePath()
        ctx.restoreGState()

        // PASSWORD heading + instruction
        drawGoldComicText(
            in: ctx,
            text: "PASSWORD",
            rect: CGRect(x: 180, y: 294, width: 240, height: 36),
            fontSize: 30,
            alignment: .center,
            italicSkew: 0.11,
            strokeWidth: 5.0,
            shadowOffset: CGSize(width: 3.0, height: 3.5),
            brightGold: false
        )

        let errorActive = state.passwordErrorFlashTimer > 0
        let subText = errorActive
            ? "INVALID PASSWORD! TRY HOTDOGS / PARKLIFE / PUSSYCAT"
            : "If you want to start at a certain checkpoint."
        drawSolidComicText(
            in: ctx,
            text: subText,
            rect: CGRect(x: 92, y: 333, width: 416, height: 22),
            fontSize: 14.5,
            fillColor: errorActive ? srgb(1.0, 0.86, 0.28) : srgb(1.0, 0.96, 0.90),
            strokeColor: srgb(0.22, 0.02, 0.0),
            strokeWidth: 2.6,
            alignment: .center,
            italicSkew: 0.03
        )

        // White Password Input Box (170, 368, 155, 36)
        let boxRect = HoboUIRectLayout.passwordInputBox
        ctx.saveGState()
        let shadowRect = boxRect.offsetBy(dx: 3, dy: 3)
        ctx.setFillColor(srgb(0.26, 0.02, 0.0, 0.85))
        ctx.fill(shadowRect)

        ctx.setFillColor(errorActive ? srgb(1.0, 0.88, 0.88) : srgb(0.99, 0.99, 0.99))
        ctx.fill(boxRect)

        // Inner top shadow bevel
        ctx.setFillColor(srgb(0.82, 0.82, 0.85))
        ctx.fill(CGRect(x: boxRect.minX + 2, y: boxRect.minY + 2, width: boxRect.width - 4, height: 3))

        ctx.setStrokeColor(errorActive ? srgb(1.0, 0.22, 0.15) : srgb(0.06, 0.06, 0.06))
        ctx.setLineWidth(3.0)
        ctx.stroke(boxRect)
        ctx.restoreGState()

        let caretVisible = ((state.frameTick / 24) % 2 == 0)
        let rawPass = state.passwordBuffer.uppercased()
        let displayPass = rawPass.isEmpty ? (caretVisible ? "|" : "") : (caretVisible ? "\(rawPass)|" : rawPass)
        if !displayPass.isEmpty {
            drawSolidComicText(
                in: ctx,
                text: displayPass,
                rect: boxRect.insetBy(dx: 8, dy: 4),
                fontSize: 21,
                fillColor: srgb(0.08, 0.08, 0.10),
                strokeColor: srgb(1.0, 1.0, 1.0, 0.0),
                strokeWidth: 0.0,
                alignment: .center,
                italicSkew: 0.04
            )
        }

        // Password "GO!" button (334, 364, 92, 42)
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.passwordGoButton,
            label: "GO!",
            fontSize: 30,
            isHovered: isRectHovered(HoboUIRectLayout.passwordGoButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        // Bottom-left BACK button (16, 420, 96, 34)
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.diffBackButton,
            label: "< BACK",
            fontSize: 20,
            isHovered: isRectHovered(HoboUIRectLayout.diffBackButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        // Bottom-right Mute Speaker button
        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 3. Combos & Credits Screen (.credits)

    private static func renderCreditsAndScoresScreen(
        in ctx: CGContext,
        state: HoboGameState,
        highScores: [HoboHighScoreEntry]
    ) {
        drawCrimsonMenuBackdrop(in: ctx, frameTick: state.frameTick, includeCinemaBars: true)

        drawGoldComicText(
            in: ctx,
            text: "CREDITS & HALL OF BRAWL",
            rect: CGRect(x: 40, y: 18, width: 520, height: 46),
            fontSize: 36,
            alignment: .center,
            italicSkew: 0.12,
            strokeWidth: 5.5,
            shadowOffset: CGSize(width: 3.5, height: 4.0),
            brightGold: false
        )

        // Left Panel: Original 2008 SeethingSwarm / Armor Games Credits
        let leftPanel = CGRect(x: 24, y: 76, width: 268, height: 312)
        drawFramedDarkMaroonCard(in: ctx, rect: leftPanel)

        drawGoldComicText(
            in: ctx,
            text: "2008 ORIGINAL",
            rect: CGRect(x: leftPanel.minX + 12, y: leftPanel.minY + 10, width: leftPanel.width - 24, height: 28),
            fontSize: 21,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 3.8,
            shadowOffset: CGSize(width: 2, height: 2),
            brightGold: false
        )

        let creditLines: [(String, String)] = [
            ("CREATED & ILLUSTRATED BY", "SeethingSwarm"),
            ("PRODUCED BY", "Armor Games (Oct 27, 2008)"),
            ("MUSIC COMPOSERS", "Gporev • Electronika"),
            ("ADDITIONAL MUSIC", "Snazzypadgett • Jordan Reed"),
            ("SOUND EFFECTS", "SoundSnap • Realtime DSP"),
            ("MACOS REMAKE", "Swift 6 • 120Hz Metal Vector")
        ]
        for (idx, item) in creditLines.enumerated() {
            let baseY = leftPanel.minY + 46 + CGFloat(idx) * 43
            drawSolidComicText(
                in: ctx,
                text: item.0,
                rect: CGRect(x: leftPanel.minX + 14, y: baseY, width: leftPanel.width - 28, height: 15),
                fontSize: 11.5,
                fillColor: srgb(0.95, 0.76, 0.38),
                strokeColor: srgb(0.18, 0.01, 0.0),
                strokeWidth: 2.0,
                alignment: .left,
                italicSkew: 0.05
            )
            drawSolidComicText(
                in: ctx,
                text: item.1,
                rect: CGRect(x: leftPanel.minX + 14, y: baseY + 16, width: leftPanel.width - 28, height: 19),
                fontSize: 14.5,
                fillColor: srgb(1.0, 0.98, 0.92),
                strokeColor: srgb(0.15, 0.01, 0.0),
                strokeWidth: 2.4,
                alignment: .left,
                italicSkew: 0.02
            )
        }

        // Right Panel: High Scores & Combo Reference
        let rightPanel = CGRect(x: 308, y: 76, width: 268, height: 312)
        drawFramedDarkMaroonCard(in: ctx, rect: rightPanel)

        drawGoldComicText(
            in: ctx,
            text: "TOP BRAWLERS",
            rect: CGRect(x: rightPanel.minX + 12, y: rightPanel.minY + 10, width: rightPanel.width - 24, height: 28),
            fontSize: 21,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 3.8,
            shadowOffset: CGSize(width: 2, height: 2),
            brightGold: false
        )

        if highScores.isEmpty {
            drawSolidComicText(
                in: ctx,
                text: "NO SCORES RECORDED YET — GO BRAWL!",
                rect: CGRect(x: rightPanel.minX + 14, y: rightPanel.minY + 52, width: rightPanel.width - 28, height: 22),
                fontSize: 13.0,
                fillColor: srgb(0.98, 0.88, 0.68),
                strokeColor: srgb(0.20, 0.02, 0.0),
                strokeWidth: 2.2,
                alignment: .center,
                italicSkew: 0.04
            )
        } else {
            for (i, entry) in highScores.prefix(4).enumerated() {
                let rowY = rightPanel.minY + 46 + CGFloat(i) * 26
                let line = "#\(i + 1)  \(entry.score) PTS  •  \(entry.difficulty.displayName)  (\(entry.kills) KILLS)"
                drawSolidComicText(
                    in: ctx,
                    text: line,
                    rect: CGRect(x: rightPanel.minX + 14, y: rowY, width: rightPanel.width - 28, height: 20),
                    fontSize: 13.0,
                    fillColor: i == 0 ? srgb(1.0, 0.92, 0.45) : srgb(0.98, 0.95, 0.90),
                    strokeColor: srgb(0.18, 0.01, 0.0),
                    strokeWidth: 2.2,
                    alignment: .left,
                    italicSkew: 0.03
                )
            }
        }

        // 6 Classic Combos quick reference list in lower half of right panel
        drawGoldComicText(
            in: ctx,
            text: "6 HOBO 1 COMBOS",
            rect: CGRect(x: rightPanel.minX + 12, y: rightPanel.minY + 154, width: rightPanel.width - 24, height: 24),
            fontSize: 17.5,
            alignment: .center,
            italicSkew: 0.08,
            strokeWidth: 3.2,
            shadowOffset: CGSize(width: 2, height: 2),
            brightGold: false
        )

        for (idx, combo) in HoboComboID.allCases.enumerated() {
            let rY = rightPanel.minY + 182 + CGFloat(idx) * 20
            let seq = combo.keyLabels.joined(separator: "+")
            let txt = "\(seq) : \(combo.englishName) (\(combo.unlockKillThreshold) KILLS)"
            drawSolidComicText(
                in: ctx,
                text: txt,
                rect: CGRect(x: rightPanel.minX + 14, y: rY, width: rightPanel.width - 28, height: 18),
                fontSize: 12.0,
                fillColor: srgb(0.96, 0.92, 0.80),
                strokeColor: srgb(0.18, 0.01, 0.0),
                strokeWidth: 2.0,
                alignment: .left,
                italicSkew: 0.03
            )
        }

        // Back button (HoboUIRectLayout.creditsBackButton = (200, 405, 200, 42))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.creditsBackButton,
            label: "BACK TO TITLE",
            fontSize: 24,
            isHovered: isRectHovered(HoboUIRectLayout.creditsBackButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 4. Intro 11-Beat Comic & Tutorial Theatre (Intro_1..11.png)

    private static func renderIntroCutsceneScreen(in ctx: CGContext, state: HoboGameState) {
        let beats = cachedCatalog.introBeats
        let beatIndex = min(max(0, state.cutsceneBeatIndex), max(0, beats.count - 1))

        if beatIndex < 5 {
            // Beats 0..4: Full-screen City Dump comic panels (Intro_1..5.png)
            renderIntroLandfillStoryPanel(in: ctx, beatIndex: beatIndex, frameTick: state.frameTick)
        } else {
            // Beats 5..10: Pitch-black tutorial cards with framed comic demonstrations (Intro_6..11.png)
            renderIntroBlackTutorialCard(in: ctx, beatIndex: beatIndex, frameTick: state.frameTick)
        }

        // Subtle beat indicator dots at top-left clear margin (zero overlap with bottom caption strip)
        drawCutsceneProgressDots(
            in: ctx,
            current: beatIndex,
            total: max(11, beats.count),
            origin: CGPoint(x: 56, y: 14)
        )

        // SKIP button (HoboUIRectLayout.cutsceneSkipButton = (476, 416, 102, 34))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.cutsceneSkipButton,
            label: "SKIP >",
            fontSize: 23,
            isHovered: isRectHovered(HoboUIRectLayout.cutsceneSkipButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )
    }

    // MARK: - 5. Paused 2x3 Combo Gallery Screen (All_Combos.png)

    private static func renderPausedCombosScreen(in ctx: CGContext, state: HoboGameState) {
        // Semi-transparent slate dim over street backdrop so top/bottom street rim matches All_Combos.png
        ctx.saveGState()
        ctx.setFillColor(srgb(0.08, 0.10, 0.16, 0.48))
        ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 470))
        ctx.restoreGState()

        // Main Crimson Pause Board (14, 10, 572, 450)
        let boardRect = CGRect(x: 14, y: 10, width: 572, height: 450)
        drawCrimsonBoardPanel(in: ctx, rect: boardRect)

        // Top Header: PAUSED + Score/Kills pills on left & right
        drawGoldComicText(
            in: ctx,
            text: "PAUSED",
            rect: CGRect(x: 185, y: 16, width: 230, height: 46),
            fontSize: 42,
            alignment: .center,
            italicSkew: 0.13,
            strokeWidth: 6.0,
            shadowOffset: CGSize(width: 3.5, height: 4.0),
            brightGold: false
        )

        drawSolidComicText(
            in: ctx,
            text: "SCORE: \(state.score)",
            rect: CGRect(x: 28, y: 28, width: 145, height: 22),
            fontSize: 14.5,
            fillColor: srgb(0.98, 0.89, 0.58),
            strokeColor: srgb(0.24, 0.02, 0.0),
            strokeWidth: 2.5,
            alignment: .left,
            italicSkew: 0.05
        )

        drawSolidComicText(
            in: ctx,
            text: "KILLS: \(state.totalKills)",
            rect: CGRect(x: 426, y: 28, width: 145, height: 22),
            fontSize: 14.5,
            fillColor: srgb(0.98, 0.89, 0.58),
            strokeColor: srgb(0.24, 0.02, 0.0),
            strokeWidth: 2.5,
            alignment: .right,
            italicSkew: 0.05
        )

        // 2 Rows x 3 Columns of 6 Hobo 1 Gross-Out Combos (y = 68..412, zero overlap with buttons at y = 422)
        let combos = HoboComboID.allCases
        let colXs: [CGFloat] = [28, 214, 400]
        let rowYs: [CGFloat] = [68, 244]
        let cardW: CGFloat = 172
        let cardH: CGFloat = 166

        for (index, combo) in combos.enumerated() {
            let col = index % 3
            let row = index / 3
            guard row < 2 else { continue }
            let cardRect = CGRect(x: colXs[col], y: rowYs[row], width: cardW, height: cardH)
            let isUnlocked = state.allCombosCheatActive || state.unlockedCombos.contains(combo)
            drawComboGalleryCard(
                in: ctx,
                rect: cardRect,
                combo: combo,
                isUnlocked: isUnlocked,
                frameTick: state.frameTick
            )
        }

        // Bottom Buttons: RESUME (P) (150, 422, 140, 34) & MAIN MENU (310, 422, 140, 34)
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.pauseResumeButton,
            label: "RESUME (P)",
            fontSize: 20,
            isHovered: isRectHovered(HoboUIRectLayout.pauseResumeButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.pauseMenuButton,
            label: "MAIN MENU",
            fontSize: 20,
            isHovered: isRectHovered(HoboUIRectLayout.pauseMenuButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 6. Checkpoint Password Card Screen (Section_1_11.png)

    private static func renderCheckpointPasswordScreen(in ctx: CGContext, state: HoboGameState) {
        drawCrimsonMenuBackdrop(in: ctx, frameTick: state.frameTick, includeCinemaBars: true)

        let clearedSectionNumber = min(4, max(1, state.sectionIndex + 1))
        drawGoldComicText(
            in: ctx,
            text: "CHECKPOINT REACHED!",
            rect: CGRect(x: 50, y: 24, width: 500, height: 54),
            fontSize: 44,
            alignment: .center,
            italicSkew: 0.13,
            strokeWidth: 6.0,
            shadowOffset: CGSize(width: 4.0, height: 4.5),
            brightGold: false
        )

        drawSolidComicText(
            in: ctx,
            text: "SECTION \(clearedSectionNumber) CLEARED • HEALTH 100% RESTORED!",
            rect: CGRect(x: 70, y: 82, width: 460, height: 24),
            fontSize: 16,
            fillColor: srgb(0.98, 0.92, 0.72),
            strokeColor: srgb(0.24, 0.02, 0.0),
            strokeWidth: 2.8,
            alignment: .center,
            italicSkew: 0.05
        )

        // Left side victorious Hobo comic figure (matching Section_1_11.png left-side Hobo!)
        let hoboCardRect = CGRect(x: 24, y: 122, width: 196, height: 224)
        drawFramedDarkMaroonCard(in: ctx, rect: hoboCardRect)
        ctx.saveGState()
        let innerPortrait = hoboCardRect.insetBy(dx: 8, dy: 8)
        ctx.clip(to: innerPortrait)
        ctx.setFillColor(srgb(0.42, 0.49, 0.60))
        ctx.fill(innerPortrait)
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: innerPortrait,
            archetype: .hobo,
            expression: .smug,
            facingRight: true
        )
        ctx.restoreGState()

        // Right-side Checkpoint Password Plaque
        let pwCard = CGRect(x: 238, y: 126, width: 334, height: 214)
        drawFramedDarkMaroonCard(in: ctx, rect: pwCard)

        drawGoldComicText(
            in: ctx,
            text: "SECTION PASSWORD:",
            rect: CGRect(x: pwCard.minX + 16, y: pwCard.minY + 18, width: pwCard.width - 32, height: 34),
            fontSize: 25,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 4.5,
            shadowOffset: CGSize(width: 2.5, height: 3.0),
            brightGold: false
        )

        let password = resolveCheckpointDisplayPassword(state: state)
        let plaqueRect = CGRect(x: pwCard.minX + 22, y: pwCard.minY + 68, width: pwCard.width - 44, height: 74)
        ctx.saveGState()
        ctx.setFillColor(srgb(0.18, 0.01, 0.0))
        ctx.fill(plaqueRect)
        ctx.setStrokeColor(srgb(0.95, 0.78, 0.35))
        ctx.setLineWidth(3.0)
        ctx.stroke(plaqueRect)
        ctx.restoreGState()

        drawGoldComicText(
            in: ctx,
            text: password,
            rect: plaqueRect.insetBy(dx: 10, dy: 8),
            fontSize: 42,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 5.5,
            shadowOffset: CGSize(width: 3.0, height: 3.5),
            brightGold: true
        )

        drawSolidComicText(
            in: ctx,
            text: "Enter on Difficulty Screen to resume here!",
            rect: CGRect(x: pwCard.minX + 14, y: pwCard.minY + 158, width: pwCard.width - 28, height: 22),
            fontSize: 13.5,
            fillColor: srgb(1.0, 0.95, 0.85),
            strokeColor: srgb(0.20, 0.02, 0.0),
            strokeWidth: 2.4,
            alignment: .center,
            italicSkew: 0.03
        )

        // CONTINUE button (HoboUIRectLayout.checkpointContinueButton = (190, 360, 220, 48))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.checkpointContinueButton,
            label: "CONTINUE >",
            fontSize: 30,
            isHovered: isRectHovered(HoboUIRectLayout.checkpointContinueButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 7. Ending 5-Beat Surrender & Prison Cell Nap Theatre (Ending_1..5.png)

    private static func renderEndingCutsceneScreen(in ctx: CGContext, state: HoboGameState) {
        let beatIndex = min(max(0, state.cutsceneBeatIndex), 4)

        switch beatIndex {
        case 0:
            // Ending_1: Hobo stretches & calmly raises both hands to surrender in Truck Yard
            renderEndingSurrenderPanel(in: ctx, frameTick: state.frameTick)
        case 1:
            // Ending_2: Police squad stares in jaw-dropping disbelief with giant "?!" bursts
            renderEndingShockedPolicePanel(in: ctx, frameTick: state.frameTick)
        case 2:
            // Ending_3: Prison cell backdrop ("HOME SWEET HOME" / "MIKKO IS MY MONKEY!") + Hobo snoring on bunk
            renderEndingPrisonSleepPanel(in: ctx, frameTick: state.frameTick, showCreditsPlaque: false)
        case 3:
            // Ending_4: Prison cell sleeping Hobo + Original SeethingSwarm / ArmorGames Credits roll
            renderEndingPrisonSleepPanel(in: ctx, frameTick: state.frameTick, showCreditsPlaque: true)
        default:
            // Ending_5: Transition into CONGRATS! SUPERHOBO screen
            renderCongratsSuperhoboScreen(in: ctx, state: state)
            return
        }

        drawCutsceneProgressDots(
            in: ctx,
            current: beatIndex,
            total: 5,
            origin: CGPoint(x: 56, y: 14)
        )

        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.cutsceneSkipButton,
            label: "SKIP >",
            fontSize: 23,
            isHovered: isRectHovered(HoboUIRectLayout.cutsceneSkipButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )
    }

    // MARK: - 8. Congrats SUPERHOBO Screen (Ending_5.png)

    private static func renderCongratsSuperhoboScreen(in ctx: CGContext, state: HoboGameState) {
        // Pure pitch-black #000000 celebratory screen matching Ending_5.png pixel bands
        ctx.saveGState()
        ctx.setFillColor(srgb(0.0, 0.0, 0.0))
        ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 470))

        // Subtle celebratory golden comic sparkles in background
        for i in 0..<10 {
            let angle = Double(i) * 0.628 + Double(state.frameTick) * 0.02
            let sx = 300.0 + cos(angle) * 235.0
            let sy = 210.0 + sin(angle * 1.3) * 155.0
            drawMiniComicStar(
                in: ctx,
                center: CGPoint(x: sx, y: sy),
                outerR: 9.0,
                innerR: 3.8,
                points: 4,
                fill: srgb(0.96, 0.82, 0.32, 0.55),
                stroke: srgb(0.45, 0.25, 0.0, 0.6)
            )
        }
        ctx.restoreGState()

        // Band 1: CONGRATS!
        drawGoldComicText(
            in: ctx,
            text: "CONGRATS!",
            rect: CGRect(x: 140, y: 38, width: 320, height: 56),
            fontSize: 50,
            alignment: .center,
            italicSkew: 0.13,
            strokeWidth: 6.5,
            shadowOffset: CGSize(width: 4.0, height: 4.5),
            brightGold: true
        )

        drawSolidComicText(
            in: ctx,
            text: "FINAL SCORE: \(state.score)  •  ALL 4 SECTIONS CONQUERED!",
            rect: CGRect(x: 90, y: 98, width: 420, height: 22),
            fontSize: 14.5,
            fillColor: srgb(0.95, 0.86, 0.56),
            strokeColor: srgb(0.28, 0.04, 0.0),
            strokeWidth: 2.2,
            alignment: .center,
            italicSkew: 0.04
        )

        // Band 2 & 3: USE THIS PASSWORD TO START / THE GAME WITH ALL COMBOS:
        drawGoldComicText(
            in: ctx,
            text: "USE THIS PASSWORD TO START",
            rect: CGRect(x: 84, y: 132, width: 432, height: 34),
            fontSize: 27,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 4.5,
            shadowOffset: CGSize(width: 3.0, height: 3.0),
            brightGold: false
        )

        drawGoldComicText(
            in: ctx,
            text: "THE GAME WITH ALL COMBOS:",
            rect: CGRect(x: 84, y: 172, width: 432, height: 34),
            fontSize: 27,
            alignment: .center,
            italicSkew: 0.10,
            strokeWidth: 4.5,
            shadowOffset: CGSize(width: 3.0, height: 3.0),
            brightGold: false
        )

        // Band 4: Glowing Champion Plaque "SUPERHOBO"
        let superPlaque = CGRect(x: 136, y: 222, width: 328, height: 74)
        ctx.saveGState()
        ctx.setFillColor(srgb(0.55, 0.06, 0.0))
        ctx.fill(superPlaque.offsetBy(dx: 4, dy: 4))
        ctx.setFillColor(srgb(0.68, 0.08, 0.0))
        ctx.fill(superPlaque)
        ctx.setStrokeColor(srgb(0.98, 0.86, 0.42))
        ctx.setLineWidth(4.0)
        ctx.stroke(superPlaque)
        ctx.restoreGState()

        drawGoldComicText(
            in: ctx,
            text: "SUPERHOBO",
            rect: superPlaque.insetBy(dx: 14, dy: 8),
            fontSize: 48,
            alignment: .center,
            italicSkew: 0.11,
            strokeWidth: 6.0,
            shadowOffset: CGSize(width: 3.5, height: 4.0),
            brightGold: true
        )

        drawSolidComicText(
            in: ctx,
            text: "Bonus Checkpoint Codes Unlocked: SUPERDOGS & SUPERPARK",
            rect: CGRect(x: 80, y: 312, width: 440, height: 22),
            fontSize: 13.5,
            fillColor: srgb(0.92, 0.90, 0.84),
            strokeColor: srgb(0.15, 0.15, 0.15),
            strokeWidth: 2.0,
            alignment: .center,
            italicSkew: 0.03
        )

        // Action button to return to Title (uses checkpointContinueButton rect (190, 360, 220, 48))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.checkpointContinueButton,
            label: "MAIN MENU",
            fontSize: 28,
            isHovered: isRectHovered(HoboUIRectLayout.checkpointContinueButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - 9. Game Over Screen (.gameOver — Classic Dark-Humor "Blown Top" Gag + Checkpoint Retry)

    private static func renderGameOverScreen(in ctx: CGContext, state: HoboGameState) {
        // Dark crimson atmospheric dim over the street
        ctx.saveGState()
        ctx.setFillColor(srgb(0.16, 0.01, 0.0, 0.74))
        ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 470))
        ctx.restoreGState()

        let cardRect = CGRect(x: 68, y: 26, width: 464, height: 410)
        drawCrimsonBoardPanel(in: ctx, rect: cardRect)

        drawGoldComicText(
            in: ctx,
            text: "GAME OVER",
            rect: CGRect(x: 120, y: 36, width: 360, height: 60),
            fontSize: 52,
            alignment: .center,
            italicSkew: 0.14,
            strokeWidth: 6.5,
            shadowOffset: CGSize(width: 4.5, height: 5.0),
            brightGold: false
        )

        // Comic dark-humor vignette: Hobo steaming / popped-fuse rage cartoon
        let gagBox = CGRect(x: 185, y: 104, width: 230, height: 158)
        drawGameOverBlownFuseGag(in: ctx, rect: gagBox, frameTick: state.frameTick)

        let secNum = min(4, max(1, state.sectionIndex + 1))
        drawSolidComicText(
            in: ctx,
            text: "KNOCKED OUT IN SECTION \(secNum)  •  SCORE: \(state.score)",
            rect: CGRect(x: 96, y: 272, width: 408, height: 24),
            fontSize: 15.0,
            fillColor: srgb(1.0, 0.93, 0.76),
            strokeColor: srgb(0.24, 0.02, 0.0),
            strokeWidth: 2.6,
            alignment: .center,
            italicSkew: 0.04
        )

        // Retry from checkpoint (HoboUIRectLayout.gameOverRetryButton = (155, 310, 290, 46))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.gameOverRetryButton,
            label: "CONTINUE FROM CHECKPOINT",
            fontSize: 21,
            isHovered: isRectHovered(HoboUIRectLayout.gameOverRetryButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        // Main menu (HoboUIRectLayout.gameOverMenuButton = (195, 370, 210, 40))
        drawComicMenuButton(
            in: ctx,
            rect: HoboUIRectLayout.gameOverMenuButton,
            label: "MAIN MENU",
            fontSize: 22,
            isHovered: isRectHovered(HoboUIRectLayout.gameOverMenuButton, in: state),
            isSelected: false,
            alignment: .center,
            showPlate: true
        )

        drawMuteSpeakerButton(
            in: ctx,
            rect: HoboUIRectLayout.hudMuteButton,
            isMuted: state.isMuted,
            isHovered: isRectHovered(HoboUIRectLayout.hudMuteButton, in: state)
        )
    }

    // MARK: - HUD Components (Portrait Frames, Health Bars, GO! Arrow, NEW COMBO Banner, Mute Icon)

    private static func resolveHoboHUDExpression(state: HoboGameState) -> HoboExpression {
        if state.player.hp <= 0 || state.player.moveState == .headExplodeGameOver {
            return .shocked
        }
        switch state.player.moveState {
        case .hurt, .knockdown:
            return .hurt
        case .combo:
            return .grossAttack
        case .bellyStrike4, .dashBellySlam, .headbutt2, .rearKick3:
            return .furious
        case .surrender:
            return .sleeping
        default:
            return (state.player.hp < state.player.maxHP * 0.32) ? .furious : .grumpy
        }
    }

    private static func resolveActiveTargetHUD(state: HoboGameState) -> HoboTargetHUDInfo? {
        if let hud = state.targetHUD, hud.displayTimer > 0 {
            return hud
        }
        // Fallback: if a Boss is currently alive in the wave, keep its HUD locked on top-right!
        if let liveBoss = state.enemies.first(where: { $0.archetype.isBoss && $0.hp > 0 && $0.aiState != .defeated }) {
            let expr: HoboExpression
            switch liveBoss.aiState {
            case .disgustedStun: expr = .disgusted
            case .hurt, .knockdown: expr = .hurt
            case .truckExploding: expr = .shocked
            default: expr = .furious
            }
            return HoboTargetHUDInfo(
                archetype: liveBoss.archetype,
                hp: liveBoss.hp,
                maxHP: liveBoss.maxHP,
                expression: expr,
                displayTimer: 1.0
            )
        }
        return nil
    }

    private static func drawHUDPortraitUnit(
        in ctx: CGContext,
        portraitRect: CGRect,
        barRect: CGRect,
        subject: HoboPortraitSubject,
        expression: HoboExpression,
        facingRight: Bool,
        hp: Double,
        maxHP: Double,
        isBoss: Bool,
        caption: String?
    ) {
        ctx.saveGState()

        // Drop shadow behind portrait + bar
        ctx.setFillColor(srgb(0.0, 0.0, 0.0, 0.36))
        ctx.fill(portraitRect.offsetBy(dx: 2.5, dy: 2.5))
        ctx.fill(barRect.offsetBy(dx: 2.5, dy: 2.5))

        // Outer warm-brown border #996E60 (or crimson-gold rim for Bosses)
        let frameFill = isBoss ? srgb(0.76, 0.48, 0.28) : srgb(0.60, 0.43, 0.38) // #996E60
        ctx.setFillColor(frameFill)
        ctx.fill(portraitRect)
        ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
        ctx.setLineWidth(2.2)
        ctx.stroke(portraitRect)

        // Inner portrait viewport
        let innerRect = portraitRect.insetBy(dx: 3.5, dy: 3.5)
        ctx.saveGState()
        ctx.clip(to: innerRect)

        // Portrait background gradient
        let bgTop = isBoss ? srgb(0.56, 0.12, 0.08) : srgb(0.54, 0.62, 0.72)
        let bgBot = isBoss ? srgb(0.28, 0.04, 0.04) : srgb(0.36, 0.42, 0.51)
        drawVerticalGradient(in: ctx, rect: innerRect, top: bgTop, bottom: bgBot)

        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: innerRect,
            archetype: subject,
            expression: expression,
            facingRight: facingRight
        )
        ctx.restoreGState()

        // Crisp black inner border
        ctx.setStrokeColor(srgb(0.0, 0.0, 0.0))
        ctx.setLineWidth(1.8)
        ctx.stroke(innerRect)

        // Health bar trough (#3D0500) + active crimson fill (#AB1500 -> #D82408) + #7A0C00 border
        ctx.setFillColor(srgb(0.24, 0.02, 0.0))
        ctx.fill(barRect)

        let ratio = CGFloat(min(1.0, max(0.0, hp / max(1.0, maxHP))))
        if ratio > 0.005 {
            let fillW = max(2.0, (barRect.width - 3.0) * ratio)
            let fillRect = CGRect(
                x: facingRight ? (barRect.minX + 1.5) : (barRect.maxX - 1.5 - fillW),
                y: barRect.minY + 1.5,
                width: fillW,
                height: barRect.height - 3.0
            )
            drawVerticalGradient(
                in: ctx,
                rect: fillRect,
                top: srgb(0.86, 0.18, 0.05),
                bottom: srgb(0.67, 0.08, 0.0) // #AB1500
            )
            // Specular highlight strip on top of HP bar
            ctx.setFillColor(srgb(1.0, 0.56, 0.44, 0.45))
            ctx.fill(CGRect(x: fillRect.minX, y: fillRect.minY, width: fillRect.width, height: 2.0))
        }

        ctx.setStrokeColor(srgb(0.48, 0.05, 0.0)) // #7A0C00
        ctx.setLineWidth(2.0)
        ctx.stroke(barRect)
        ctx.setStrokeColor(srgb(0.05, 0.01, 0.0))
        ctx.setLineWidth(1.0)
        ctx.stroke(barRect.insetBy(dx: -0.5, dy: -0.5))

        // Optional compact Boss nameplate below health bar (e.g. CITY DUMP TRUCK)
        if let caption, !caption.isEmpty {
            let tagRect = CGRect(x: portraitRect.maxX - 126, y: barRect.maxY + 3, width: 126, height: 15)
            ctx.setFillColor(srgb(0.12, 0.02, 0.0, 0.82))
            ctx.fill(tagRect)
            ctx.setStrokeColor(srgb(0.88, 0.68, 0.25))
            ctx.setLineWidth(1.2)
            ctx.stroke(tagRect)
            drawSolidComicText(
                in: ctx,
                text: caption,
                rect: tagRect.insetBy(dx: 4, dy: 1),
                fontSize: 10.5,
                fillColor: srgb(0.98, 0.88, 0.48),
                strokeColor: srgb(0.0, 0.0, 0.0),
                strokeWidth: 1.6,
                alignment: .center,
                italicSkew: 0.06
            )
        }

        ctx.restoreGState()
    }

    private static func drawGoAdvanceArrow(in ctx: CGContext, rect: CGRect, pulse: CGFloat) {
        ctx.saveGState()

        // Chunky Flash comic right-pointing arrow shape behind/beside "GO!"
        let arrowPath = CGMutablePath()
        let shaftTop = rect.midY - 13
        let shaftBot = rect.midY + 13
        let headBaseX = rect.maxX - 40
        arrowPath.move(to: CGPoint(x: rect.minX + 68, y: shaftTop))
        arrowPath.addLine(to: CGPoint(x: headBaseX, y: shaftTop))
        arrowPath.addLine(to: CGPoint(x: headBaseX, y: rect.minY + 4))
        arrowPath.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.midY))
        arrowPath.addLine(to: CGPoint(x: headBaseX, y: rect.maxY - 4))
        arrowPath.addLine(to: CGPoint(x: headBaseX, y: shaftBot))
        arrowPath.addLine(to: CGPoint(x: rect.minX + 68, y: shaftBot))
        arrowPath.closeSubpath()

        // Drop shadow
        ctx.saveGState()
        ctx.translateBy(x: 3.5, y: 4.0)
        ctx.addPath(arrowPath)
        ctx.setFillColor(srgb(0.24, 0.02, 0.0, 0.85))
        ctx.fillPath()
        ctx.restoreGState()

        // Gold gradient fill inside arrow
        ctx.saveGState()
        ctx.addPath(arrowPath)
        ctx.clip()
        drawVerticalGradient(
            in: ctx,
            rect: rect,
            top: srgb(1.0, 0.96, 0.62 + 0.15 * pulse),
            bottom: srgb(0.88, 0.53, 0.16)
        )
        ctx.restoreGState()

        ctx.addPath(arrowPath)
        ctx.setStrokeColor(srgb(0.42, 0.04, 0.0))
        ctx.setLineWidth(4.2)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        ctx.addPath(arrowPath)
        ctx.setStrokeColor(srgb(0.05, 0.02, 0.0))
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        // "GO!" text on left side of arrow
        drawGoldComicText(
            in: ctx,
            text: "GO!",
            rect: CGRect(x: rect.minX, y: rect.minY + 6, width: 92, height: rect.height - 12),
            fontSize: 40,
            alignment: .left,
            italicSkew: 0.14,
            strokeWidth: 5.5,
            shadowOffset: CGSize(width: 3.0, height: 3.5),
            brightGold: pulse > 0.5
        )

        ctx.restoreGState()
    }

    private static func drawNewComboBanner(
        in ctx: CGContext,
        combo: HoboComboID,
        frameTick: Int,
        timer: Double
    ) {
        ctx.saveGState()

        // Centered between x = 136..464 so it never touches left (12..86) or right (514..588) HUD!
        let bannerRect = CGRect(x: 136, y: 16, width: 328, height: 84)
        let flash = ((frameTick / 8) % 2 == 0)

        // Crimson-gold comic plaque with jagged star accents
        let bgPath = CGPath(roundedRect: bannerRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.setFillColor(srgb(0.0, 0.0, 0.0, 0.42))
        ctx.addPath(CGPath(roundedRect: bannerRect.offsetBy(dx: 3, dy: 3), cornerWidth: 8, cornerHeight: 8, transform: nil))
        ctx.fillPath()

        ctx.addPath(bgPath)
        ctx.setFillColor(srgb(0.64, 0.07, 0.0, 0.94))
        ctx.fillPath()

        ctx.addPath(bgPath)
        ctx.setStrokeColor(flash ? srgb(1.0, 0.94, 0.55) : srgb(0.90, 0.68, 0.24))
        ctx.setLineWidth(3.2)
        ctx.strokePath()

        drawGoldComicText(
            in: ctx,
            text: "NEW COMBO!",
            rect: CGRect(x: bannerRect.minX + 12, y: bannerRect.minY + 4, width: bannerRect.width - 24, height: 32),
            fontSize: 27,
            alignment: .center,
            italicSkew: 0.13,
            strokeWidth: 4.5,
            shadowOffset: CGSize(width: 2.5, height: 3.0),
            brightGold: flash
        )

        // Combo English title + Keycap badges row
        drawSolidComicText(
            in: ctx,
            text: combo.englishName,
            rect: CGRect(x: bannerRect.minX + 14, y: bannerRect.minY + 38, width: 156, height: 22),
            fontSize: 15.5,
            fillColor: srgb(1.0, 0.96, 0.84),
            strokeColor: srgb(0.18, 0.01, 0.0),
            strokeWidth: 2.4,
            alignment: .right,
            italicSkew: 0.06
        )

        drawKeyBadgeSequence(
            in: ctx,
            keys: combo.keyLabels,
            center: CGPoint(x: bannerRect.minX + 238, y: bannerRect.minY + 50),
            badgeSize: 24
        )

        // Bottom prompt: PRESS P TO VIEW COMBOS (y = 428, safely left of mute button at x = 564)
        if timer > 0.1 {
            drawGoldComicText(
                in: ctx,
                text: "PRESS P TO VIEW COMBOS",
                rect: CGRect(x: 150, y: 424, width: 300, height: 26),
                fontSize: 19,
                alignment: .center,
                italicSkew: 0.09,
                strokeWidth: 3.8,
                shadowOffset: CGSize(width: 2.0, height: 2.5),
                brightGold: flash
            )
        }

        ctx.restoreGState()
    }

    private static func drawMuteSpeakerButton(
        in ctx: CGContext,
        rect: CGRect,
        isMuted: Bool,
        isHovered: Bool
    ) {
        ctx.saveGState()

        let circleRect = rect.insetBy(dx: 2, dy: 2)
        ctx.setFillColor(srgb(0.0, 0.0, 0.0, 0.88))
        ctx.fillEllipse(in: circleRect)

        ctx.setStrokeColor(isHovered ? srgb(0.98, 0.88, 0.45) : srgb(1.0, 1.0, 1.0, 0.85))
        ctx.setLineWidth(isHovered ? 2.4 : 1.8)
        ctx.strokeEllipse(in: circleRect)

        let cx = circleRect.midX
        let cy = circleRect.midY

        // White speaker cone
        let cone = CGMutablePath()
        cone.move(to: CGPoint(x: cx - 6.5, y: cy - 3.0))
        cone.addLine(to: CGPoint(x: cx - 3.0, y: cy - 3.0))
        cone.addLine(to: CGPoint(x: cx + 2.0, y: cy - 7.0))
        cone.addLine(to: CGPoint(x: cx + 2.0, y: cy + 7.0))
        cone.addLine(to: CGPoint(x: cx - 3.0, y: cy + 3.0))
        cone.addLine(to: CGPoint(x: cx - 6.5, y: cy + 3.0))
        cone.closeSubpath()
        ctx.addPath(cone)
        ctx.setFillColor(srgb(1.0, 1.0, 1.0))
        ctx.fillPath()

        if !isMuted {
            ctx.setStrokeColor(srgb(1.0, 1.0, 1.0))
            ctx.setLineWidth(1.6)
            ctx.setLineCap(.round)
            ctx.addArc(center: CGPoint(x: cx + 2.5, y: cy), radius: 4.0, startAngle: -0.65, endAngle: 0.65, clockwise: false)
            ctx.strokePath()
            ctx.addArc(center: CGPoint(x: cx + 2.5, y: cy), radius: 6.8, startAngle: -0.75, endAngle: 0.75, clockwise: false)
            ctx.strokePath()
        } else {
            // Red/white mute slash
            ctx.setStrokeColor(srgb(1.0, 0.25, 0.18))
            ctx.setLineWidth(2.6)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: cx - 7.0, y: cy - 7.0))
            ctx.addLine(to: CGPoint(x: cx + 7.0, y: cy + 7.0))
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    // MARK: - Pause 2x3 Combo Card Artwork (6 Distinct Gross-Out Illustrations!)

    private static func drawComboGalleryCard(
        in ctx: CGContext,
        rect: CGRect,
        combo: HoboComboID,
        isUnlocked: Bool,
        frameTick: Int
    ) {
        ctx.saveGState()

        // Outer maroon card shell
        ctx.setFillColor(srgb(0.28, 0.02, 0.0, 0.85))
        ctx.fill(rect.offsetBy(dx: 2.5, dy: 2.5))

        ctx.setFillColor(isUnlocked ? srgb(0.56, 0.06, 0.0) : srgb(0.35, 0.03, 0.0))
        ctx.fill(rect)
        ctx.setStrokeColor(srgb(0.08, 0.01, 0.0))
        ctx.setLineWidth(2.4)
        ctx.stroke(rect)

        let artRect = CGRect(x: rect.minX + 6, y: rect.minY + 6, width: rect.width - 12, height: 102)

        if isUnlocked {
            ctx.saveGState()
            ctx.clip(to: artRect)
            // Mini street dusk backdrop
            drawVerticalGradient(in: ctx, rect: artRect, top: srgb(0.38, 0.44, 0.54), bottom: srgb(0.52, 0.56, 0.63))
            ctx.setFillColor(srgb(0.42, 0.45, 0.50))
            ctx.fill(CGRect(x: artRect.minX, y: artRect.maxY - 28, width: artRect.width, height: 28))

            // Draw mini Hobo + disgusting bodily-fluid combo illustration
            drawComboMiniIllustration(in: ctx, rect: artRect, combo: combo, frameTick: frameTick)
            ctx.restoreGState()

            ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
            ctx.setLineWidth(2.2)
            ctx.stroke(artRect)

            // Combo English name
            drawSolidComicText(
                in: ctx,
                text: combo.englishName,
                rect: CGRect(x: rect.minX + 6, y: artRect.maxY + 4, width: rect.width - 12, height: 18),
                fontSize: 13.5,
                fillColor: srgb(1.0, 0.94, 0.76),
                strokeColor: srgb(0.18, 0.01, 0.0),
                strokeWidth: 2.2,
                alignment: .center,
                italicSkew: 0.06
            )

            // Keycap sequence badges (e.g. [A] [A] [S])
            drawKeyBadgeSequence(
                in: ctx,
                keys: combo.keyLabels,
                center: CGPoint(x: rect.midX, y: rect.maxY - 18),
                badgeSize: 23
            )
        } else {
            // Locked mystery panel
            ctx.saveGState()
            ctx.setFillColor(srgb(0.20, 0.02, 0.0))
            ctx.fill(artRect)

            // Dark silhouette circle + giant gold '?'
            ctx.setFillColor(srgb(0.10, 0.01, 0.0))
            ctx.fillEllipse(in: CGRect(x: artRect.midX - 28, y: artRect.minY + 14, width: 56, height: 56))
            ctx.restoreGState()

            drawGoldComicText(
                in: ctx,
                text: "?",
                rect: CGRect(x: artRect.midX - 24, y: artRect.minY + 14, width: 48, height: 52),
                fontSize: 40,
                alignment: .center,
                italicSkew: 0.08,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2, height: 2),
                brightGold: false
            )

            drawSolidComicText(
                in: ctx,
                text: "LOCKED",
                rect: CGRect(x: artRect.minX + 6, y: artRect.maxY - 24, width: artRect.width - 12, height: 18),
                fontSize: 13.5,
                fillColor: srgb(0.92, 0.65, 0.35),
                strokeColor: srgb(0.08, 0.0, 0.0),
                strokeWidth: 2.0,
                alignment: .center,
                italicSkew: 0.06
            )

            ctx.setStrokeColor(srgb(0.08, 0.01, 0.0))
            ctx.setLineWidth(2.0)
            ctx.stroke(artRect)

            drawSolidComicText(
                in: ctx,
                text: "UNLOCK AT \(combo.unlockKillThreshold) KILLS",
                rect: CGRect(x: rect.minX + 8, y: artRect.maxY + 16, width: rect.width - 16, height: 24),
                fontSize: 13.0,
                fillColor: srgb(0.86, 0.72, 0.56),
                strokeColor: srgb(0.14, 0.01, 0.0),
                strokeWidth: 2.0,
                alignment: .center,
                italicSkew: 0.04
            )
        }

        ctx.restoreGState()
    }

    private static func drawComboMiniIllustration(
        in ctx: CGContext,
        rect: CGRect,
        combo: HoboComboID,
        frameTick: Int
    ) {
        let leftRect = CGRect(x: rect.minX + 4, y: rect.minY + 12, width: 58, height: 86)
        let rightVictimX = rect.maxX - 32
        let victimHeadCenter = CGPoint(x: rightVictimX, y: rect.minY + 42)

        // Draw stunned green-faced victim on right side
        ctx.saveGState()
        // Victim shirt
        ctx.setFillColor(srgb(0.24, 0.44, 0.72))
        ctx.fill(CGRect(x: rightVictimX - 15, y: rect.minY + 56, width: 30, height: 42))
        ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
        ctx.setLineWidth(2.0)
        ctx.stroke(CGRect(x: rightVictimX - 15, y: rect.minY + 56, width: 30, height: 42))
        // Victim queasy green-tinged head
        let headRect = CGRect(x: victimHeadCenter.x - 14, y: victimHeadCenter.y - 14, width: 28, height: 28)
        ctx.setFillColor(srgb(0.76, 0.88, 0.62))
        ctx.fillEllipse(in: headRect)
        ctx.strokeEllipse(in: headRect)
        // Victim X-eyes
        ctx.setLineWidth(1.8)
        ctx.move(to: CGPoint(x: victimHeadCenter.x - 8, y: victimHeadCenter.y - 4))
        ctx.addLine(to: CGPoint(x: victimHeadCenter.x - 3, y: victimHeadCenter.y + 1))
        ctx.move(to: CGPoint(x: victimHeadCenter.x - 3, y: victimHeadCenter.y - 4))
        ctx.addLine(to: CGPoint(x: victimHeadCenter.x - 8, y: victimHeadCenter.y + 1))
        ctx.strokePath()
        ctx.restoreGState()

        // Draw Hobo portrait on left (facing away for fart/poop, facing right for oral/nasal attacks)
        let facesRight = !combo.attacksBehind
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: leftRect,
            archetype: .hobo,
            expression: .grossAttack,
            facingRight: facesRight
        )

        // Draw signature bodily fluid effect between Hobo and victim
        ctx.saveGState()
        let startX = leftRect.maxX - 4
        let midY = rect.minY + 46
        let wobble = CGFloat(sin(Double(frameTick) * 0.15) * 2.0)

        switch combo {
        case .spitAAS:
            // Crystal-white saliva glob + motion lines + splash on victim
            ctx.setStrokeColor(srgb(0.85, 0.96, 1.0))
            ctx.setLineWidth(2.2)
            ctx.move(to: CGPoint(x: startX, y: midY))
            ctx.addLine(to: CGPoint(x: startX + 34, y: midY + wobble))
            ctx.strokePath()
            let blob = CGRect(x: startX + 32, y: midY - 6 + wobble, width: 18, height: 12)
            ctx.setFillColor(srgb(0.92, 0.98, 1.0))
            ctx.fillEllipse(in: blob)
            ctx.setStrokeColor(srgb(0.10, 0.25, 0.35))
            ctx.setLineWidth(1.8)
            ctx.strokeEllipse(in: blob)

        case .snotSSA:
            // Twin lime-green snot rockets
            for dy in [-6.0, 5.0] {
                let sRect = CGRect(x: startX + 20, y: midY + CGFloat(dy) + wobble, width: 24, height: 9)
                ctx.setFillColor(srgb(0.52, 0.88, 0.14))
                ctx.fillEllipse(in: sRect)
                ctx.setStrokeColor(srgb(0.12, 0.32, 0.02))
                ctx.setLineWidth(1.6)
                ctx.strokeEllipse(in: sRect)
            }

        case .belchAS:
            // Expanding yellow-green sonic belch rings
            for rIdx in 0..<3 {
                let rad = CGFloat(14 + rIdx * 12)
                ctx.setStrokeColor(srgb(0.72, 0.92, 0.18, 0.90 - Double(rIdx) * 0.2))
                ctx.setLineWidth(3.0)
                ctx.addArc(center: CGPoint(x: startX + 6, y: midY), radius: rad, startAngle: -0.65, endAngle: 0.65, clockwise: false)
                ctx.strokePath()
            }

        case .fartSA:
            // Billowing olive-brown toxic fart cloud puffs
            let puffs: [(CGFloat, CGFloat, CGFloat)] = [(12, 8, 13), (26, 4, 17), (42, 9, 15)]
            for (dx, dy, r) in puffs {
                let pr = CGRect(x: startX + dx - r, y: midY + dy - r + wobble, width: r * 2, height: r * 2)
                ctx.setFillColor(srgb(0.56, 0.72, 0.18, 0.88))
                ctx.fillEllipse(in: pr)
                ctx.setStrokeColor(srgb(0.20, 0.28, 0.04))
                ctx.setLineWidth(1.8)
                ctx.strokeEllipse(in: pr)
            }

        case .vomitASA:
            // Massive chartreuse-amber vomit stream across the entire panel
            let stream = CGMutablePath()
            stream.move(to: CGPoint(x: startX, y: midY - 4))
            stream.addLine(to: CGPoint(x: rightVictimX - 4, y: midY - 13 + wobble))
            stream.addLine(to: CGPoint(x: rightVictimX - 4, y: midY + 14 + wobble))
            stream.addLine(to: CGPoint(x: startX, y: midY + 5))
            stream.closeSubpath()
            ctx.addPath(stream)
            ctx.setFillColor(srgb(0.68, 0.88, 0.14))
            ctx.fillPath()
            ctx.addPath(stream)
            ctx.setStrokeColor(srgb(0.18, 0.32, 0.02))
            ctx.setLineWidth(2.0)
            ctx.strokePath()

        case .poopSAS:
            // Explosive brown-olive shockwave cloud + stink lines
            let blast = CGRect(x: startX + 6, y: midY - 14 + wobble, width: 52, height: 34)
            ctx.setFillColor(srgb(0.48, 0.31, 0.11, 0.92))
            ctx.fillEllipse(in: blast)
            ctx.setStrokeColor(srgb(0.18, 0.10, 0.02))
            ctx.setLineWidth(2.2)
            ctx.strokeEllipse(in: blast)
            ctx.setStrokeColor(srgb(0.68, 0.86, 0.20))
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: blast.insetBy(dx: -5, dy: -4))
        }
        ctx.restoreGState()
    }

    // MARK: - Intro 11-Beat Cutscene Illustrations (Beats 0..4 Story + Beats 5..10 Black Tutorial Cards)

    private static func renderIntroLandfillStoryPanel(in ctx: CGContext, beatIndex: Int, frameTick: Int) {
        // Sky & Landfill Ground matching Intro_1..5.png
        if beatIndex == 4 {
            // Beat 4 (Intro_5): Fiery crimson rage speed-line backdrop!
            drawCrimsonMenuBackdrop(in: ctx, frameTick: frameTick, includeCinemaBars: true)
            let heroRect = CGRect(x: 150, y: 42, width: 300, height: 320)
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: heroRect,
                archetype: .hobo,
                expression: .furious,
                facingRight: true
            )
            drawComicImpactBurst(
                in: ctx,
                center: CGPoint(x: 455, y: 118),
                outerRadius: 58,
                innerRadius: 32,
                points: 11,
                fill: srgb(1.0, 0.88, 0.22),
                label: "GRRR!!"
            )
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "NOBODY RUINS HOBO'S NAP!",
                subtitle: "Furious and wide awake, Hobo clenches his fists to brawl the entire city!"
            )
            return
        }

        // Beats 0..3: City Dump sky + olive trash hills + cardboard bed + CITY DUMP sign
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: 600, height: 280),
            top: srgb(0.62, 0.72, 0.82),
            bottom: srgb(0.82, 0.86, 0.90)
        )

        // Olive-brown landfill mounds
        ctx.saveGState()
        let mound = CGMutablePath()
        mound.move(to: CGPoint(x: 0, y: 285))
        mound.addQuadCurve(to: CGPoint(x: 240, y: 255), control: CGPoint(x: 115, y: 205))
        mound.addQuadCurve(to: CGPoint(x: 600, y: 278), control: CGPoint(x: 420, y: 215))
        mound.addLine(to: CGPoint(x: 600, y: 470))
        mound.addLine(to: CGPoint(x: 0, y: 470))
        mound.closeSubpath()
        ctx.addPath(mound)
        ctx.setFillColor(srgb(0.45, 0.47, 0.28))
        ctx.fillPath()
        ctx.addPath(mound)
        ctx.setStrokeColor(srgb(0.10, 0.10, 0.08))
        ctx.setLineWidth(2.8)
        ctx.strokePath()

        // Flattened cardboard box bed on left (x = 70..255, y = 295..365)
        let box1 = CGRect(x: 68, y: 312, width: 176, height: 42)
        ctx.setFillColor(srgb(0.74, 0.54, 0.30))
        ctx.fill(box1)
        ctx.setStrokeColor(srgb(0.12, 0.08, 0.04))
        ctx.setLineWidth(2.5)
        ctx.stroke(box1)

        // Green wooden "CITY DUMP / KEEP OUT!" sign on right (x = 392, y = 132)
        ctx.setFillColor(srgb(0.42, 0.28, 0.15))
        ctx.fill(CGRect(x: 468, y: 210, width: 14, height: 110))
        ctx.stroke(CGRect(x: 468, y: 210, width: 14, height: 110))

        let signBoard = CGRect(x: 386, y: 132, width: 178, height: 84)
        ctx.setFillColor(srgb(0.20, 0.48, 0.22))
        ctx.fill(signBoard)
        ctx.setStrokeColor(srgb(0.06, 0.12, 0.06))
        ctx.setLineWidth(3.0)
        ctx.stroke(signBoard)
        ctx.restoreGState()

        drawSolidComicText(
            in: ctx,
            text: "CITY DUMP",
            rect: CGRect(x: 394, y: 144, width: 162, height: 30),
            fontSize: 23,
            fillColor: srgb(0.95, 0.96, 0.88),
            strokeColor: srgb(0.05, 0.12, 0.05),
            strokeWidth: 2.6,
            alignment: .center,
            italicSkew: 0.03
        )
        drawSolidComicText(
            in: ctx,
            text: "KEEP OUT!",
            rect: CGRect(x: 394, y: 176, width: 162, height: 28),
            fontSize: 21,
            fillColor: srgb(1.0, 0.86, 0.32),
            strokeColor: srgb(0.05, 0.12, 0.05),
            strokeWidth: 2.6,
            alignment: .center,
            italicSkew: 0.05
        )

        // Actors per beat (0..3)
        let hoboBox = CGRect(x: 92, y: 206, width: 138, height: 146)
        let copBox = CGRect(x: (beatIndex == 1) ? 310 : 244, y: 184, width: 132, height: 164)

        switch beatIndex {
        case 0:
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: hoboBox,
                archetype: .hobo,
                expression: .sleeping,
                facingRight: true
            )
            let floatY = CGFloat(sin(Double(frameTick) * 0.10) * 5.0)
            drawGoldComicText(
                in: ctx,
                text: "Zzz... Zzz...",
                rect: CGRect(x: 175, y: 152 + floatY, width: 140, height: 38),
                fontSize: 28,
                alignment: .left,
                italicSkew: 0.12,
                strokeWidth: 4.0,
                shadowOffset: CGSize(width: 2, height: 2),
                brightGold: true
            )
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "PEACEFUL LANDFILL NAP",
                subtitle: "Hobo snores happily on a pile of cardboard boxes in the City Dump..."
            )

        case 1:
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: hoboBox,
                archetype: .hobo,
                expression: .sleeping,
                facingRight: true
            )
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: copBox,
                archetype: .enemy(.beatCop),
                expression: .furious,
                facingRight: false
            )
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "UNINVITED PATROLMAN",
                subtitle: "An angry police officer marches up brandishing his nightstick..."
            )

        case 2:
            // Beat 2 (Intro_3 — default "intro" CLI snapshot!): Cop whacks Hobo with baton + giant SMACK! star!
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: hoboBox,
                archetype: .hobo,
                expression: .hurt,
                facingRight: true
            )
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: copBox,
                archetype: .enemy(.beatCop),
                expression: .furious,
                facingRight: false
            )
            // Nightstick swing arc + big comic impact star
            ctx.saveGState()
            ctx.setStrokeColor(srgb(0.08, 0.08, 0.10))
            ctx.setLineWidth(9.0)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 262, y: 242))
            ctx.addLine(to: CGPoint(x: 196, y: 258))
            ctx.strokePath()
            ctx.restoreGState()

            drawComicImpactBurst(
                in: ctx,
                center: CGPoint(x: 214, y: 212),
                outerRadius: 62,
                innerRadius: 34,
                points: 12,
                fill: srgb(1.0, 0.84, 0.16),
                label: "SMACK!"
            )
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "WHACK! BATON WAKE-UP CALL!",
                subtitle: "The officer violently smacks Hobo in the face to kick him out of the dump!"
            )

        default:
            // Beat 3 (Intro_4): Cop points angrily at CITY DUMP / KEEP OUT! sign
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: hoboBox,
                archetype: .hobo,
                expression: .grumpy,
                facingRight: true
            )
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: copBox,
                archetype: .enemy(.beatCop),
                expression: .furious,
                facingRight: true
            )
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "CITY DUMP — KEEP OUT!",
                subtitle: "\"CAN'T YOU READ THE SIGN, BUM?! SCRAM BEFORE I LOCK YOU UP!\""
            )
        }
    }

    private static func renderIntroBlackTutorialCard(in ctx: CGContext, beatIndex: Int, frameTick: Int) {
        // Pure pitch-black #000000 backdrop matching Intro_6..11.png
        ctx.saveGState()
        ctx.setFillColor(srgb(0.0, 0.0, 0.0))
        ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 470))
        ctx.restoreGState()

        // Twin or wide illustrated comic demonstration panels at top (y = 36..276)
        let leftDemo = CGRect(x: 34, y: 36, width: 256, height: 236)
        let rightDemo = CGRect(x: 310, y: 36, width: 256, height: 236)

        switch beatIndex {
        case 5:
            // Intro_6: [A] TO PUNCH
            drawTutorialActionVignette(in: ctx, rect: leftDemo, hoboExpr: .furious, enemy: .beatCop, burstText: "JAB!", prop: nil)
            drawTutorialActionVignette(in: ctx, rect: rightDemo, hoboExpr: .furious, enemy: .beatCop, burstText: "BELLY!", prop: nil)
            drawKeyBadgeSequence(in: ctx, keys: ["A"], center: CGPoint(x: 162, y: 322), badgeSize: 36)
            drawGoldComicText(
                in: ctx,
                text: "TO PUNCH (A-A-A-A)",
                rect: CGRect(x: 196, y: 300, width: 310, height: 42),
                fontSize: 30,
                alignment: .left,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawTutorialSubHint(in: ctx, text: "3 heavy punches followed by a launching Belly Strike!")

        case 6:
            // Intro_7: [S] TO KICK AND STUFF
            drawTutorialActionVignette(in: ctx, rect: leftDemo, hoboExpr: .furious, enemy: .bartKid, burstText: "KICK!", prop: nil)
            drawTutorialActionVignette(in: ctx, rect: rightDemo, hoboExpr: .furious, enemy: .smileyHoodieGuy, burstText: "CRACK!", prop: nil)
            drawKeyBadgeSequence(in: ctx, keys: ["S"], center: CGPoint(x: 146, y: 322), badgeSize: 36)
            drawGoldComicText(
                in: ctx,
                text: "TO KICK AND STUFF",
                rect: CGRect(x: 180, y: 300, width: 336, height: 42),
                fontSize: 30,
                alignment: .left,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawTutorialSubHint(in: ctx, text: "Press S-S-S for Front Kick, Headbutt & Rear Mule Kick!")

        case 7:
            // Intro_8: FIGHT TO UNLOCK COMBOS LIKE THESE
            let p1 = CGRect(x: 26, y: 44, width: 172, height: 112)
            let p2 = CGRect(x: 214, y: 44, width: 172, height: 112)
            let p3 = CGRect(x: 402, y: 44, width: 172, height: 112)
            for (r, c) in [(p1, HoboComboID.spitAAS), (p2, HoboComboID.belchAS), (p3, HoboComboID.vomitASA)] {
                ctx.saveGState()
                ctx.clip(to: r)
                drawVerticalGradient(in: ctx, rect: r, top: srgb(0.36, 0.43, 0.54), bottom: srgb(0.52, 0.56, 0.63))
                drawComboMiniIllustration(in: ctx, rect: r, combo: c, frameTick: frameTick)
                ctx.restoreGState()
                ctx.setStrokeColor(srgb(0.95, 0.95, 0.95))
                ctx.setLineWidth(2.4)
                ctx.stroke(r)
                drawKeyBadgeSequence(in: ctx, keys: c.keyLabels, center: CGPoint(x: r.midX, y: r.maxY + 24), badgeSize: 24)
            }
            drawGoldComicText(
                in: ctx,
                text: "FIGHT TO UNLOCK COMBOS",
                rect: CGRect(x: 90, y: 294, width: 420, height: 38),
                fontSize: 30,
                alignment: .center,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawGoldComicText(
                in: ctx,
                text: "LIKE THESE!",
                rect: CGRect(x: 140, y: 334, width: 320, height: 36),
                fontSize: 28,
                alignment: .center,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: true
            )

        case 8:
            // Intro_9: [A] TO PICK UP AND THROW OBJECTS
            drawTutorialActionVignette(in: ctx, rect: leftDemo, hoboExpr: .grumpy, enemy: .wasteCollector, burstText: "LIFT!", prop: .trashCan)
            drawTutorialActionVignette(in: ctx, rect: rightDemo, hoboExpr: .furious, enemy: .wasteCollector, burstText: "CLANG!", prop: .glassBottle)
            drawKeyBadgeSequence(in: ctx, keys: ["A"], center: CGPoint(x: 118, y: 320), badgeSize: 36)
            drawGoldComicText(
                in: ctx,
                text: "PICK UP & THROW OBJECTS",
                rect: CGRect(x: 152, y: 298, width: 388, height: 42),
                fontSize: 28,
                alignment: .left,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawTutorialSubHint(in: ctx, text: "Hurl metal Trash Cans (36 DMG) & smash Glass Bottles (24 DMG)!")

        case 9:
            // Intro_10: ARROW KEYS TO MOVE, DOUBLE-TAP TO RUN, Q QUALITY
            let wideDemo = CGRect(x: 56, y: 36, width: 488, height: 224)
            drawTutorialActionVignette(in: ctx, rect: wideDemo, hoboExpr: .furious, enemy: .bossFootballPlayer, burstText: "SLAM!", prop: nil)
            drawGoldComicText(
                in: ctx,
                text: "ARROWS TO MOVE • DOUBLE-TAP TO RUN",
                rect: CGRect(x: 48, y: 284, width: 504, height: 36),
                fontSize: 25,
                alignment: .center,
                italicSkew: 0.10,
                strokeWidth: 4.2,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawGoldComicText(
                in: ctx,
                text: "RUN + A / S DASH ATTACK  •  [Q] QUALITY",
                rect: CGRect(x: 56, y: 326, width: 488, height: 32),
                fontSize: 22,
                alignment: .center,
                italicSkew: 0.09,
                strokeWidth: 4.0,
                shadowOffset: CGSize(width: 2.0, height: 2.5),
                brightGold: false
            )

        default:
            // Intro_11: [P] TO PAUSE AND TO SEE LIST OF COMBOS
            let previewBoard = CGRect(x: 110, y: 36, width: 380, height: 228)
            drawCrimsonBoardPanel(in: ctx, rect: previewBoard)
            drawGoldComicText(
                in: ctx,
                text: "PAUSED — 6 COMBOS",
                rect: CGRect(x: previewBoard.minX + 20, y: previewBoard.minY + 12, width: previewBoard.width - 40, height: 32),
                fontSize: 24,
                alignment: .center,
                italicSkew: 0.11,
                strokeWidth: 4.0,
                shadowOffset: CGSize(width: 2, height: 2),
                brightGold: false
            )
            for idx in 0..<6 {
                let cx = previewBoard.minX + 22 + CGFloat(idx % 3) * 116
                let cy = previewBoard.minY + 54 + CGFloat(idx / 3) * 80
                let mini = CGRect(x: cx, y: cy, width: 104, height: 68)
                ctx.setFillColor(srgb(0.42, 0.04, 0.0))
                ctx.fill(mini)
                ctx.setStrokeColor(srgb(0.95, 0.80, 0.36))
                ctx.setLineWidth(1.8)
                ctx.stroke(mini)
                let combo = HoboComboID.allCases[idx]
                drawKeyBadgeSequence(in: ctx, keys: combo.keyLabels, center: CGPoint(x: mini.midX, y: mini.midY), badgeSize: 20)
            }

            drawKeyBadgeSequence(in: ctx, keys: ["P"], center: CGPoint(x: 196, y: 306), badgeSize: 36)
            drawGoldComicText(
                in: ctx,
                text: "TO PAUSE",
                rect: CGRect(x: 230, y: 286, width: 200, height: 38),
                fontSize: 30,
                alignment: .left,
                italicSkew: 0.11,
                strokeWidth: 4.5,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
            drawGoldComicText(
                in: ctx,
                text: "AND TO SEE LIST OF COMBOS",
                rect: CGRect(x: 64, y: 334, width: 472, height: 34),
                fontSize: 25,
                alignment: .center,
                italicSkew: 0.10,
                strokeWidth: 4.2,
                shadowOffset: CGSize(width: 2.5, height: 3.0),
                brightGold: false
            )
        }
    }

    // MARK: - Ending Cutscene Panels (Ending_1..4.png)

    private static func renderEndingSurrenderPanel(in ctx: CGContext, frameTick: Int) {
        // Truck yard evening sky + asphalt matching Ending_1.png
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: 600, height: 272),
            top: srgb(0.74, 0.78, 0.84),
            bottom: srgb(0.90, 0.90, 0.92)
        )
        ctx.saveGState()
        ctx.setFillColor(srgb(0.39, 0.44, 0.52))
        ctx.fill(CGRect(x: 0, y: 272, width: 600, height: 198))
        ctx.setStrokeColor(srgb(0.10, 0.10, 0.12))
        ctx.setLineWidth(3.0)
        ctx.move(to: CGPoint(x: 0, y: 272))
        ctx.addLine(to: CGPoint(x: 600, y: 272))
        ctx.strokePath()
        ctx.restoreGState()

        // Police officers approaching cautiously from left
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: CGRect(x: 62, y: 176, width: 130, height: 158),
            archetype: .enemy(.beatCop),
            expression: .shocked,
            facingRight: true
        )
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: CGRect(x: 168, y: 192, width: 132, height: 158),
            archetype: .enemy(.riotCop),
            expression: .shocked,
            facingRight: true
        )

        // Sleepy Hobo on right calmly raising both hands in surrender!
        let hoboRect = CGRect(x: 372, y: 156, width: 156, height: 186)
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: hoboRect,
            archetype: .hobo,
            expression: .sleeping,
            facingRight: false
        )

        // Raised open surrender hands on both sides of Hobo
        ctx.saveGState()
        for hx in [hoboRect.minX - 10, hoboRect.maxX - 16] {
            let armRect = CGRect(x: hx, y: hoboRect.minY + 18, width: 26, height: 64)
            ctx.setFillColor(srgb(1.0, 0.82, 0.62))
            let path = CGPath(roundedRect: armRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.addPath(path)
            ctx.fillPath()
            ctx.addPath(path)
            ctx.setStrokeColor(srgb(0.06, 0.06, 0.06))
            ctx.setLineWidth(2.8)
            ctx.strokePath()
        }
        ctx.restoreGState()

        let bob = CGFloat(sin(Double(frameTick) * 0.08) * 3.0)
        drawSolidComicText(
            in: ctx,
            text: "*YAWN*... LOCK ME UP, I NEED A NAP.",
            rect: CGRect(x: 292, y: 112 + bob, width: 290, height: 28),
            fontSize: 17,
            fillColor: srgb(1.0, 0.96, 0.78),
            strokeColor: srgb(0.08, 0.04, 0.0),
            strokeWidth: 3.0,
            alignment: .center,
            italicSkew: 0.06
        )

        drawCutsceneCaptionStrip(
            in: ctx,
            title: "VOLUNTARY SURRENDER",
            subtitle: "After wrecking the Dump Truck and flooring the police squad, Hobo calmly gives himself up."
        )
    }

    private static func renderEndingShockedPolicePanel(in ctx: CGContext, frameTick: Int) {
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: 0, y: 0, width: 600, height: 470),
            top: srgb(0.26, 0.34, 0.48),
            bottom: srgb(0.14, 0.18, 0.28)
        )

        // Three jaw-dropped police officers with huge "?!" comic shock bursts (Ending_2.png)
        let positions: [(CGFloat, HoboEnemyArchetype)] = [
            (54, .beatCop),
            (228, .bossAngryCop),
            (404, .riotCop)
        ]
        for (px, arch) in positions {
            let pRect = CGRect(x: px, y: 142, width: 142, height: 186)
            HoboCharacterAndFXRenderer.renderCharacterPortrait(
                in: ctx,
                rect: pRect,
                archetype: .enemy(arch),
                expression: .shocked,
                facingRight: true
            )
            let bounce = CGFloat(sin(Double(frameTick) * 0.16 + Double(px) * 0.02) * 4.0)
            drawComicImpactBurst(
                in: ctx,
                center: CGPoint(x: pRect.midX, y: 92 + bounce),
                outerRadius: 48,
                innerRadius: 26,
                points: 10,
                fill: srgb(1.0, 0.90, 0.24),
                label: "?!"
            )
        }

        drawCutsceneCaptionStrip(
            in: ctx,
            title: "?! UTTERLY BAFFLED COPS",
            subtitle: "The officers stare in stunned silence as the unstoppable Hobo asks for a quiet jail cell!"
        )
    }

    private static func renderEndingPrisonSleepPanel(
        in ctx: CGContext,
        frameTick: Int,
        showCreditsPlaque: Bool
    ) {
        // Render authentic gray prison cell backdrop ("HOME SWEET HOME" & "MIKKO IS MY MONKEY!") via M6
        ctx.saveGState()
        HoboStreetBackdropRenderer.renderPrisonCellBackdrop(in: ctx, frameTick: frameTick)
        ctx.restoreGState()

        // Draw Hobo peacefully stretched out asleep right on top of M6's steel prison bunk & pillow (x=70..374, y=263..298)
        drawSleepingHoboOnPrisonCot(
            in: ctx,
            cotOrigin: CGPoint(x: 96, y: 244),
            frameTick: frameTick
        )

        if showCreditsPlaque {
            // Ending_4.png: Original SeethingSwarm / Armor Games Credits Plaque placed cleanly on lower cell floor (x=58..464, y=316..454)
            // so "HOME SWEET HOME", tally marks, barred window, "MIKKO IS MY MONKEY!" & sleeping Hobo are 100% visible!
            let creditsRect = CGRect(x: 58, y: 316, width: 406, height: 138)
            ctx.saveGState()
            let rounded = CGPath(roundedRect: creditsRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
            ctx.addPath(rounded)
            ctx.setFillColor(srgb(0.08, 0.08, 0.10, 0.86))
            ctx.fillPath()
            ctx.addPath(rounded)
            ctx.setStrokeColor(srgb(0.92, 0.76, 0.34, 0.92))
            ctx.setLineWidth(2.5)
            ctx.strokePath()
            ctx.restoreGState()

            drawGoldComicText(
                in: ctx,
                text: "HOBO — CREDITS",
                rect: CGRect(x: creditsRect.minX + 14, y: creditsRect.minY + 6, width: creditsRect.width - 28, height: 26),
                fontSize: 22,
                alignment: .left,
                italicSkew: 0.11,
                strokeWidth: 3.8,
                shadowOffset: CGSize(width: 2, height: 2),
                brightGold: false
            )

            let lines = [
                "Created, Art & Code: SeethingSwarm  •  Armor Games (2008)",
                "Music: Gporev • Electronika • Snazzypadgett • Jordan Reed",
                "Sound FX: SoundSnap  •  macOS Remake: Native Swift 6 (120Hz)",
                "Beat the game to unlock password: SUPERHOBO!"
            ]
            for (idx, line) in lines.enumerated() {
                drawSolidComicText(
                    in: ctx,
                    text: line,
                    rect: CGRect(
                        x: creditsRect.minX + 14,
                        y: creditsRect.minY + 36 + CGFloat(idx) * 24,
                        width: creditsRect.width - 28,
                        height: 20
                    ),
                    fontSize: 13.0,
                    fillColor: idx == 3 ? srgb(1.0, 0.90, 0.46) : srgb(0.98, 0.95, 0.86),
                    strokeColor: srgb(0.0, 0.0, 0.0),
                    strokeWidth: 2.2,
                    alignment: .left,
                    italicSkew: 0.03
                )
            }
        } else {
            drawCutsceneCaptionStrip(
                in: ctx,
                title: "HOME SWEET HOME",
                subtitle: "Behind bars at last, Hobo resumes his uninterrupted afternoon nap... TO BE CONTINUED!"
            )
        }
    }

    // MARK: - Bespoke SeethingSwarm Comic Vector Illustrations

    private static func drawTitleHeroHoboIllustration(in ctx: CGContext, frameTick: Int) {
        ctx.saveGState()
        let breathe = CGFloat(sin(Double(frameTick) * 0.08) * 2.5)

        // Subtle dark maroon comic aura silhouette behind Hobo on right half
        ctx.setFillColor(srgb(0.42, 0.03, 0.0, 0.55))
        ctx.fillEllipse(in: CGRect(x: 304, y: 74, width: 292, height: 390))

        // Brawny shoulders & torso in stained ripped white tank top (x = 315..592, y = 248..468)
        let shoulderPath = CGMutablePath()
        shoulderPath.move(to: CGPoint(x: 308, y: 468))
        shoulderPath.addQuadCurve(to: CGPoint(x: 344, y: 274 + breathe), control: CGPoint(x: 304, y: 346))
        shoulderPath.addQuadCurve(to: CGPoint(x: 468, y: 256 + breathe), control: CGPoint(x: 405, y: 246))
        shoulderPath.addQuadCurve(to: CGPoint(x: 590, y: 310 + breathe), control: CGPoint(x: 548, y: 262))
        shoulderPath.addLine(to: CGPoint(x: 596, y: 468))
        shoulderPath.closeSubpath()

        ctx.addPath(shoulderPath)
        ctx.setFillColor(srgb(1.0, 0.81, 0.62)) // #FFD09F skin
        ctx.fillPath()
        ctx.addPath(shoulderPath)
        ctx.setStrokeColor(srgb(0.04, 0.04, 0.04))
        ctx.setLineWidth(3.4)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // Dirty white ribbed tank-top undershirt (#F8F8F6 with #D0CFCB grime)
        let tankPath = CGMutablePath()
        tankPath.move(to: CGPoint(x: 356, y: 468))
        tankPath.addLine(to: CGPoint(x: 374, y: 280 + breathe))
        tankPath.addLine(to: CGPoint(x: 402, y: 280 + breathe))
        tankPath.addQuadCurve(to: CGPoint(x: 504, y: 286 + breathe), control: CGPoint(x: 452, y: 348 + breathe))
        tankPath.addLine(to: CGPoint(x: 534, y: 288 + breathe))
        tankPath.addLine(to: CGPoint(x: 558, y: 468))
        tankPath.closeSubpath()

        ctx.addPath(tankPath)
        ctx.setFillColor(srgb(0.97, 0.97, 0.96))
        ctx.fillPath()

        // Grime patches on tank top
        ctx.setFillColor(srgb(0.80, 0.79, 0.76))
        ctx.fillEllipse(in: CGRect(x: 392, y: 368 + breathe, width: 46, height: 26))
        ctx.fillEllipse(in: CGRect(x: 486, y: 394 + breathe, width: 52, height: 30))

        ctx.addPath(tankPath)
        ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
        ctx.setLineWidth(3.2)
        ctx.strokePath()

        // Head & scruffy black-bearded furious face (x = 368..548, y = 78..288)
        let headRect = CGRect(x: 376, y: 84 + breathe, width: 162, height: 192)

        // Wild messy black side-hair tufts (bald dome on top!)
        ctx.setFillColor(srgb(0.05, 0.05, 0.06))
        for tuft in [
            CGRect(x: 352, y: 136 + breathe, width: 44, height: 52),
            CGRect(x: 344, y: 168 + breathe, width: 42, height: 42),
            CGRect(x: 516, y: 140 + breathe, width: 46, height: 54),
            CGRect(x: 524, y: 174 + breathe, width: 42, height: 42)
        ] {
            ctx.fillEllipse(in: tuft)
        }

        // Cranium & face skin (#FFD09F + #FEB463 shading)
        ctx.setFillColor(srgb(1.0, 0.82, 0.62))
        ctx.fillEllipse(in: headRect)
        ctx.setFillColor(srgb(0.96, 0.68, 0.39, 0.45))
        ctx.fillEllipse(in: CGRect(x: headRect.minX + 18, y: headRect.minY + 8, width: headRect.width - 24, height: 56))
        ctx.setStrokeColor(srgb(0.04, 0.04, 0.04))
        ctx.setLineWidth(3.4)
        ctx.strokeEllipse(in: headRect)

        // Thick scraggly black-charcoal beard & muzzle covering lower half of face
        let beardRect = CGRect(x: 374, y: 184 + breathe, width: 166, height: 102)
        ctx.setFillColor(srgb(0.08, 0.07, 0.07))
        ctx.fillEllipse(in: beardRect)
        ctx.setStrokeColor(srgb(0.02, 0.02, 0.02))
        ctx.setLineWidth(3.2)
        ctx.strokeEllipse(in: beardRect)

        // Glaring white angry eyes + heavy V-shaped unibrow
        let leftEye = CGRect(x: 396, y: 142 + breathe, width: 44, height: 34)
        let rightEye = CGRect(x: 454, y: 142 + breathe, width: 46, height: 34)
        ctx.setFillColor(srgb(1.0, 1.0, 1.0))
        ctx.fillEllipse(in: leftEye)
        ctx.fillEllipse(in: rightEye)
        ctx.setStrokeColor(srgb(0.04, 0.04, 0.04))
        ctx.setLineWidth(2.8)
        ctx.strokeEllipse(in: leftEye)
        ctx.strokeEllipse(in: rightEye)

        // Pinpoint furious pupils looking toward viewer/left
        ctx.setFillColor(srgb(0.04, 0.04, 0.04))
        ctx.fillEllipse(in: CGRect(x: 410, y: 155 + breathe, width: 8, height: 8))
        ctx.fillEllipse(in: CGRect(x: 466, y: 155 + breathe, width: 8, height: 8))

        // Heavy furrowed unibrow slashing down across top of eyes
        let brow = CGMutablePath()
        brow.move(to: CGPoint(x: 386, y: 132 + breathe))
        brow.addLine(to: CGPoint(x: 444, y: 154 + breathe))
        brow.addLine(to: CGPoint(x: 508, y: 130 + breathe))
        brow.addLine(to: CGPoint(x: 504, y: 118 + breathe))
        brow.addLine(to: CGPoint(x: 444, y: 140 + breathe))
        brow.addLine(to: CGPoint(x: 390, y: 120 + breathe))
        brow.closeSubpath()
        ctx.addPath(brow)
        ctx.setFillColor(srgb(0.05, 0.05, 0.05))
        ctx.fillPath()

        // Bulbous ruddy nose (#F29D5C)
        let noseRect = CGRect(x: 416, y: 166 + breathe, width: 42, height: 32)
        ctx.setFillColor(srgb(0.95, 0.62, 0.36))
        ctx.fillEllipse(in: noseRect)
        ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
        ctx.setLineWidth(2.6)
        ctx.strokeEllipse(in: noseRect)

        // Snarling clenched white teeth grin inside beard
        let mouthRect = CGRect(x: 404, y: 214 + breathe, width: 78, height: 32)
        let mouthPath = CGPath(roundedRect: mouthRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.addPath(mouthPath)
        ctx.setFillColor(srgb(0.99, 0.99, 0.98))
        ctx.fillPath()
        ctx.addPath(mouthPath)
        ctx.setStrokeColor(srgb(0.04, 0.04, 0.04))
        ctx.setLineWidth(2.6)
        ctx.strokePath()

        // Teeth grid lines
        ctx.setLineWidth(1.8)
        ctx.move(to: CGPoint(x: mouthRect.minX + 4, y: mouthRect.midY))
        ctx.addLine(to: CGPoint(x: mouthRect.maxX - 4, y: mouthRect.midY))
        for tx in stride(from: mouthRect.minX + 16, through: mouthRect.maxX - 14, by: 15) {
            ctx.move(to: CGPoint(x: tx, y: mouthRect.minY + 3))
            ctx.addLine(to: CGPoint(x: tx, y: mouthRect.maxY - 3))
        }
        ctx.strokePath()

        // Foreground foreshortened clenched Hobo fist raised in defiance! (x = 308..416, y = 302..412)
        let fistRect = CGRect(x: 312, y: 308 + breathe * 1.4, width: 98, height: 92)
        let fistPath = CGPath(roundedRect: fistRect, cornerWidth: 24, cornerHeight: 24, transform: nil)
        ctx.setFillColor(srgb(0.28, 0.02, 0.0, 0.55))
        ctx.addPath(CGPath(roundedRect: fistRect.offsetBy(dx: 5, dy: 6), cornerWidth: 24, cornerHeight: 24, transform: nil))
        ctx.fillPath()

        ctx.addPath(fistPath)
        ctx.setFillColor(srgb(1.0, 0.80, 0.58))
        ctx.fillPath()
        ctx.addPath(fistPath)
        ctx.setStrokeColor(srgb(0.04, 0.04, 0.04))
        ctx.setLineWidth(3.6)
        ctx.strokePath()

        // Knuckle creases & thumb lock
        ctx.setLineWidth(2.4)
        for kx in [336.0, 360.0, 384.0] {
            ctx.move(to: CGPoint(x: kx, y: fistRect.minY + 12))
            ctx.addLine(to: CGPoint(x: kx, y: fistRect.minY + 48))
        }
        ctx.strokePath()
        let thumbRect = CGRect(x: fistRect.minX + 14, y: fistRect.minY + 44, width: 58, height: 26)
        let thumbPath = CGPath(roundedRect: thumbRect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.addPath(thumbPath)
        ctx.setFillColor(srgb(0.96, 0.72, 0.48))
        ctx.fillPath()
        ctx.addPath(thumbPath)
        ctx.strokePath()

        ctx.restoreGState()
    }

    private static func drawSleepingHoboOnPrisonCot(
        in ctx: CGContext,
        cotOrigin: CGPoint,
        frameTick: Int
    ) {
        ctx.saveGState()
        let breathe = CGFloat(sin(Double(frameTick) * 0.07) * 2.2)

        // Ripped blue jeans legs stretched horizontally on prison bench
        let jeansRect = CGRect(x: cotOrigin.x + 112, y: cotOrigin.y + 8, width: 96, height: 34)
        let jeansPath = CGPath(roundedRect: jeansRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.addPath(jeansPath)
        ctx.setFillColor(srgb(0.20, 0.38, 0.66))
        ctx.fillPath()
        ctx.addPath(jeansPath)
        ctx.setStrokeColor(srgb(0.05, 0.05, 0.06))
        ctx.setLineWidth(2.6)
        ctx.strokePath()

        // Bare feet sticking out at right end
        let footRect = CGRect(x: jeansRect.maxX - 4, y: cotOrigin.y - 2, width: 22, height: 42)
        ctx.setFillColor(srgb(0.98, 0.78, 0.56))
        ctx.fillEllipse(in: footRect)
        ctx.strokeEllipse(in: footRect)

        // Rounded potbelly in white tank top rising & falling with snores
        let bellyRect = CGRect(x: cotOrigin.x + 36, y: cotOrigin.y - 8 - breathe, width: 92, height: 52 + breathe)
        ctx.setFillColor(srgb(0.95, 0.95, 0.93))
        ctx.fillEllipse(in: bellyRect)
        ctx.strokeEllipse(in: bellyRect)

        // Bearded head resting peacefully on pillow at left end of cot
        let headRect = CGRect(x: cotOrigin.x - 10, y: cotOrigin.y - 16, width: 56, height: 52)
        ctx.setFillColor(srgb(1.0, 0.82, 0.62))
        ctx.fillEllipse(in: headRect)
        ctx.strokeEllipse(in: headRect)
        ctx.setFillColor(srgb(0.08, 0.07, 0.07))
        ctx.fillEllipse(in: CGRect(x: headRect.minX + 12, y: headRect.minY + 22, width: 42, height: 28))

        // Floating Zzz bubbles
        let floatOffset = CGFloat((frameTick % 90)) * 0.35
        drawGoldComicText(
            in: ctx,
            text: "Zzz...",
            rect: CGRect(x: cotOrigin.x + 8, y: cotOrigin.y - 68 - floatOffset * 0.4, width: 110, height: 34),
            fontSize: 26,
            alignment: .left,
            italicSkew: 0.12,
            strokeWidth: 3.8,
            shadowOffset: CGSize(width: 2, height: 2),
            brightGold: true
        )

        ctx.restoreGState()
    }

    private static func drawGameOverBlownFuseGag(in ctx: CGContext, rect: CGRect, frameTick: Int) {
        ctx.saveGState()
        drawFramedDarkMaroonCard(in: ctx, rect: rect)

        let inner = rect.insetBy(dx: 6, dy: 6)
        ctx.clip(to: inner)
        drawVerticalGradient(in: ctx, rect: inner, top: srgb(0.28, 0.06, 0.06), bottom: srgb(0.12, 0.02, 0.02))

        // Hobo portrait shocked at bottom-center
        let pRect = CGRect(x: inner.midX - 56, y: inner.minY + 34, width: 112, height: 116)
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: pRect,
            archetype: .hobo,
            expression: .shocked,
            facingRight: true
        )

        // Classic cartoon "blown top" steam puff & dizzy stars above Hobo's head
        let puffScale = 1.0 + CGFloat(sin(Double(frameTick) * 0.14) * 0.08)
        for dx in [-24.0, 0.0, 24.0] {
            let r = CGRect(
                x: inner.midX + CGFloat(dx) - 18 * puffScale,
                y: inner.minY + 6,
                width: 36 * puffScale,
                height: 28 * puffScale
            )
            ctx.setFillColor(srgb(0.94, 0.90, 0.84, 0.90))
            ctx.fillEllipse(in: r)
            ctx.setStrokeColor(srgb(0.15, 0.05, 0.02))
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: r)
        }

        drawComicImpactBurst(
            in: ctx,
            center: CGPoint(x: inner.maxX - 38, y: inner.minY + 38),
            outerRadius: 30,
            innerRadius: 16,
            points: 9,
            fill: srgb(1.0, 0.82, 0.18),
            label: "POP!"
        )

        ctx.restoreGState()
    }

    private static func drawTutorialActionVignette(
        in ctx: CGContext,
        rect: CGRect,
        hoboExpr: HoboExpression,
        enemy: HoboEnemyArchetype,
        burstText: String,
        prop: HoboPropKind?
    ) {
        ctx.saveGState()
        ctx.clip(to: rect)

        // Street sky + olive-slate sidewalk matching Intro_6.png panels
        drawVerticalGradient(
            in: ctx,
            rect: CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.56),
            top: srgb(0.92, 0.94, 0.96),
            bottom: srgb(0.76, 0.80, 0.86)
        )
        ctx.setFillColor(srgb(0.42, 0.48, 0.30))
        ctx.fill(CGRect(x: rect.minX, y: rect.minY + rect.height * 0.56, width: rect.width, height: rect.height * 0.44))

        let hoboBox = CGRect(x: rect.minX + 16, y: rect.maxY - 148, width: 96, height: 132)
        let enemyBox = CGRect(x: rect.maxX - 112, y: rect.maxY - 148, width: 96, height: 132)

        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: hoboBox,
            archetype: .hobo,
            expression: hoboExpr,
            facingRight: true
        )
        HoboCharacterAndFXRenderer.renderCharacterPortrait(
            in: ctx,
            rect: enemyBox,
            archetype: .enemy(enemy),
            expression: .hurt,
            facingRight: false
        )

        if let prop {
            let propCenter = CGPoint(x: rect.midX, y: rect.minY + 62)
            if prop == .trashCan {
                let canRect = CGRect(x: propCenter.x - 16, y: propCenter.y - 20, width: 32, height: 38)
                ctx.setFillColor(srgb(0.70, 0.74, 0.78))
                ctx.fill(canRect)
                ctx.setStrokeColor(srgb(0.08, 0.08, 0.08))
                ctx.setLineWidth(2.2)
                ctx.stroke(canRect)
            } else {
                let bottleRect = CGRect(x: propCenter.x - 7, y: propCenter.y - 16, width: 14, height: 32)
                ctx.setFillColor(srgb(0.22, 0.62, 0.28))
                ctx.fill(bottleRect)
                ctx.setStrokeColor(srgb(0.06, 0.14, 0.06))
                ctx.setLineWidth(2.0)
                ctx.stroke(bottleRect)
            }
        }

        drawComicImpactBurst(
            in: ctx,
            center: CGPoint(x: rect.midX + 10, y: rect.midY + 8),
            outerRadius: 42,
            innerRadius: 23,
            points: 10,
            fill: srgb(1.0, 0.86, 0.20),
            label: burstText
        )

        ctx.restoreGState()

        ctx.saveGState()
        ctx.setStrokeColor(srgb(0.92, 0.92, 0.92))
        ctx.setLineWidth(2.8)
        ctx.stroke(rect)
        ctx.restoreGState()
    }

    // MARK: - Shared Backdrops, Buttons, Keycap Badges & Starbursts

    private static func drawCrimsonMenuBackdrop(in ctx: CGContext, frameTick: Int, includeCinemaBars: Bool) {
        ctx.saveGState()
        let full = CGRect(x: 0, y: 0, width: 600, height: 470)

        // Base radial/vertical rich SeethingSwarm crimson (#AB1500 -> #7A0C00)
        drawVerticalGradient(
            in: ctx,
            rect: full,
            top: srgb(0.69, 0.09, 0.0),   // #B01700
            bottom: srgb(0.50, 0.04, 0.0) // #800A00
        )

        // Subtle comic sunburst rays from center-left
        let origin = CGPoint(x: 190, y: 215)
        ctx.setFillColor(srgb(0.76, 0.12, 0.02, 0.18))
        for i in 0..<12 {
            let a0 = Double(i) * (.pi / 6.0) + Double(frameTick) * 0.0015
            let a1 = a0 + (.pi / 14.0)
            let ray = CGMutablePath()
            ray.move(to: origin)
            ray.addLine(to: CGPoint(x: origin.x + CGFloat(cos(a0) * 680), y: origin.y + CGFloat(sin(a0) * 680)))
            ray.addLine(to: CGPoint(x: origin.x + CGFloat(cos(a1) * 680), y: origin.y + CGFloat(sin(a1) * 680)))
            ray.closeSubpath()
            ctx.addPath(ray)
            ctx.fillPath()
        }

        // Dark maroon inner border vignette
        ctx.setStrokeColor(srgb(0.35, 0.03, 0.0))
        ctx.setLineWidth(6.0)
        ctx.stroke(full.insetBy(dx: 3, dy: 3))

        if includeCinemaBars {
            ctx.setFillColor(srgb(0.02, 0.01, 0.01))
            ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 5))
            ctx.fill(CGRect(x: 0, y: 465, width: 600, height: 5))
        }

        ctx.restoreGState()
    }

    private static func drawCrimsonBoardPanel(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        let shadow = CGPath(roundedRect: rect.offsetBy(dx: 4, dy: 5), cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.addPath(shadow)
        ctx.setFillColor(srgb(0.0, 0.0, 0.0, 0.55))
        ctx.fillPath()

        let path = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        drawVerticalGradient(in: ctx, rect: rect, top: srgb(0.68, 0.09, 0.0), bottom: srgb(0.50, 0.04, 0.0))
        ctx.restoreGState()

        ctx.addPath(path)
        ctx.setStrokeColor(srgb(0.30, 0.02, 0.0))
        ctx.setLineWidth(5.0)
        ctx.strokePath()

        ctx.addPath(path)
        ctx.setStrokeColor(srgb(0.05, 0.02, 0.0))
        ctx.setLineWidth(2.4)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawFramedDarkMaroonCard(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        let p = CGPath(roundedRect: rect, cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(srgb(0.40, 0.04, 0.0, 0.92))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.18, 0.01, 0.0))
        ctx.setLineWidth(3.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private static func drawComicMenuButton(
        in ctx: CGContext,
        rect: CGRect,
        label: String,
        fontSize: CGFloat,
        isHovered: Bool,
        isSelected: Bool,
        alignment: TextAlignMode,
        showPlate: Bool
    ) {
        ctx.saveGState()

        if showPlate {
            let platePath = CGPath(roundedRect: rect, cornerWidth: 8, cornerHeight: 8, transform: nil)
            ctx.addPath(CGPath(roundedRect: rect.offsetBy(dx: 2.5, dy: 3.0), cornerWidth: 8, cornerHeight: 8, transform: nil))
            ctx.setFillColor(srgb(0.20, 0.01, 0.0, 0.75))
            ctx.fillPath()

            ctx.addPath(platePath)
            let fill = isHovered
                ? srgb(0.82, 0.15, 0.02, 0.95)
                : (isSelected ? srgb(0.72, 0.11, 0.01, 0.92) : srgb(0.48, 0.05, 0.0, 0.82))
            ctx.setFillColor(fill)
            ctx.fillPath()

            ctx.addPath(platePath)
            ctx.setStrokeColor((isHovered || isSelected) ? srgb(1.0, 0.90, 0.45) : srgb(0.86, 0.64, 0.24, 0.72))
            ctx.setLineWidth((isHovered || isSelected) ? 2.8 : 2.2)
            ctx.strokePath()
        }

        drawGoldComicText(
            in: ctx,
            text: label,
            rect: rect.insetBy(dx: 6, dy: 3),
            fontSize: fontSize,
            alignment: alignment,
            italicSkew: 0.11,
            strokeWidth: max(3.6, fontSize * 0.13),
            shadowOffset: CGSize(width: 2.5, height: 3.0),
            brightGold: isHovered || isSelected
        )

        ctx.restoreGState()
    }

    private static func drawKeyBadgeSequence(
        in ctx: CGContext,
        keys: [String],
        center: CGPoint,
        badgeSize: CGFloat
    ) {
        guard !keys.isEmpty else { return }
        let spacing: CGFloat = 6.0
        let widths: [CGFloat] = keys.map { $0.count > 1 ? badgeSize * 1.85 : badgeSize }
        let totalW = widths.reduce(0, +) + CGFloat(max(0, keys.count - 1)) * spacing
        var curX = center.x - totalW * 0.5

        for (idx, key) in keys.enumerated() {
            let w = widths[idx]
            let r = CGRect(x: curX, y: center.y - badgeSize * 0.5, width: w, height: badgeSize)
            drawSingleKeyBadge(in: ctx, rect: r, label: key)
            curX += w + spacing
        }
    }

    private static func drawSingleKeyBadge(in ctx: CGContext, rect: CGRect, label: String) {
        ctx.saveGState()
        let p = CGPath(roundedRect: rect, cornerWidth: 5, cornerHeight: 5, transform: nil)
        ctx.addPath(CGPath(roundedRect: rect.offsetBy(dx: 1.5, dy: 2.0), cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.setFillColor(srgb(0.08, 0.02, 0.0, 0.85))
        ctx.fillPath()

        let isPunchA = (label == "A")
        let isKickS = (label == "S")
        let topCol = isPunchA
            ? srgb(1.0, 0.92, 0.54)
            : (isKickS ? srgb(0.98, 0.78, 0.36) : srgb(0.94, 0.94, 0.96))
        let botCol = isPunchA
            ? srgb(0.88, 0.56, 0.16)
            : (isKickS ? srgb(0.80, 0.40, 0.10) : srgb(0.72, 0.74, 0.78))

        ctx.saveGState()
        ctx.addPath(p)
        ctx.clip()
        drawVerticalGradient(in: ctx, rect: rect, top: topCol, bottom: botCol)
        ctx.restoreGState()

        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.06, 0.04, 0.04))
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        drawSolidComicText(
            in: ctx,
            text: label,
            rect: rect.insetBy(dx: 3, dy: 2),
            fontSize: rect.height * 0.66,
            fillColor: srgb(0.12, 0.04, 0.0),
            strokeColor: srgb(1.0, 0.96, 0.85, 0.5),
            strokeWidth: 0.8,
            alignment: .center,
            italicSkew: 0.04
        )
        ctx.restoreGState()
    }

    private static func drawComicImpactBurst(
        in ctx: CGContext,
        center: CGPoint,
        outerRadius: CGFloat,
        innerRadius: CGFloat,
        points: Int,
        fill: CGColor,
        label: String
    ) {
        ctx.saveGState()
        let path = CGMutablePath()
        let totalVerts = max(6, points * 2)
        for i in 0..<totalVerts {
            let angle = Double(i) * (.pi / Double(points)) - .pi / 2.0
            let r = (i % 2 == 0) ? outerRadius : innerRadius
            let pt = CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()

        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(srgb(0.72, 0.08, 0.0))
        ctx.setLineWidth(3.5)
        ctx.strokePath()
        ctx.addPath(path)
        ctx.setStrokeColor(srgb(0.05, 0.02, 0.0))
        ctx.setLineWidth(1.8)
        ctx.strokePath()

        let textBox = CGRect(
            x: center.x - innerRadius * 1.15,
            y: center.y - innerRadius * 0.55,
            width: innerRadius * 2.3,
            height: innerRadius * 1.1
        )
        drawSolidComicText(
            in: ctx,
            text: label,
            rect: textBox,
            fontSize: max(14, innerRadius * 0.72),
            fillColor: srgb(0.78, 0.06, 0.0),
            strokeColor: srgb(0.05, 0.02, 0.0),
            strokeWidth: 2.6,
            alignment: .center,
            italicSkew: 0.12
        )
        ctx.restoreGState()
    }

    private static func drawMiniComicStar(
        in ctx: CGContext,
        center: CGPoint,
        outerR: CGFloat,
        innerR: CGFloat,
        points: Int,
        fill: CGColor,
        stroke: CGColor
    ) {
        let p = CGMutablePath()
        for i in 0..<(points * 2) {
            let a = Double(i) * (.pi / Double(points))
            let r = (i % 2 == 0) ? outerR : innerR
            let pt = CGPoint(x: center.x + CGFloat(cos(a)) * r, y: center.y + CGFloat(sin(a)) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.addPath(p)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(stroke)
        ctx.setLineWidth(1.2)
        ctx.strokePath()
    }

    private static func drawCutsceneCaptionStrip(in ctx: CGContext, title: String, subtitle: String) {
        ctx.saveGState()
        let bar = CGRect(x: 56, y: 356, width: 408, height: 96)
        let rounded = CGPath(roundedRect: bar, cornerWidth: 8, cornerHeight: 8, transform: nil)
        ctx.addPath(rounded)
        ctx.setFillColor(srgb(0.06, 0.04, 0.04, 0.84))
        ctx.fillPath()
        ctx.addPath(rounded)
        ctx.setStrokeColor(srgb(0.92, 0.74, 0.30, 0.90))
        ctx.setLineWidth(2.4)
        ctx.strokePath()

        drawGoldComicText(
            in: ctx,
            text: title,
            rect: CGRect(x: bar.minX + 12, y: bar.minY + 8, width: bar.width - 24, height: 30),
            fontSize: 22,
            alignment: .left,
            italicSkew: 0.10,
            strokeWidth: 3.8,
            shadowOffset: CGSize(width: 2, height: 2),
            brightGold: false
        )

        // Split subtitle cleanly into up to 2 lines if long
        let lines = wrapTwoLines(subtitle, maxCharsPerLine: 52)
        for (idx, line) in lines.enumerated() {
            drawSolidComicText(
                in: ctx,
                text: line,
                rect: CGRect(x: bar.minX + 12, y: bar.minY + 42 + CGFloat(idx) * 22, width: bar.width - 24, height: 20),
                fontSize: 13.5,
                fillColor: srgb(0.98, 0.95, 0.88),
                strokeColor: srgb(0.0, 0.0, 0.0),
                strokeWidth: 2.0,
                alignment: .left,
                italicSkew: 0.02
            )
        }
        ctx.restoreGState()
    }

    private static func drawTutorialSubHint(in ctx: CGContext, text: String) {
        drawSolidComicText(
            in: ctx,
            text: text,
            rect: CGRect(x: 56, y: 360, width: 488, height: 26),
            fontSize: 16.0,
            fillColor: srgb(0.94, 0.90, 0.78),
            strokeColor: srgb(0.18, 0.04, 0.0),
            strokeWidth: 2.2,
            alignment: .center,
            italicSkew: 0.03
        )
    }

    private static func drawCutsceneProgressDots(
        in ctx: CGContext,
        current: Int,
        total: Int,
        origin: CGPoint
    ) {
        ctx.saveGState()
        for i in 0..<total {
            let dotRect = CGRect(x: origin.x + CGFloat(i) * 14, y: origin.y, width: 8, height: 8)
            ctx.setFillColor(i == current ? srgb(0.98, 0.86, 0.36) : srgb(0.45, 0.45, 0.50, 0.70))
            ctx.fillEllipse(in: dotRect)
            ctx.setStrokeColor(srgb(0.05, 0.05, 0.05))
            ctx.setLineWidth(1.2)
            ctx.strokeEllipse(in: dotRect)
        }
        ctx.restoreGState()
    }

    private static func drawTitleControlsHintCard(in ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        let p = CGPath(roundedRect: rect, cornerWidth: 7, cornerHeight: 7, transform: nil)
        ctx.addPath(p)
        ctx.setFillColor(srgb(0.36, 0.03, 0.0, 0.78))
        ctx.fillPath()
        ctx.addPath(p)
        ctx.setStrokeColor(srgb(0.86, 0.64, 0.24, 0.65))
        ctx.setLineWidth(1.8)
        ctx.strokePath()

        let hints = [
            "ARROWS / WASD : Move & Double-Tap Run",
            "[A] Punch / Grab    [S] Kick    [P] Combos"
        ]
        for (idx, h) in hints.enumerated() {
            drawSolidComicText(
                in: ctx,
                text: h,
                rect: CGRect(x: rect.minX + 10, y: rect.minY + 12 + CGFloat(idx) * 26, width: rect.width - 20, height: 22),
                fontSize: 13.0,
                fillColor: srgb(0.99, 0.93, 0.78),
                strokeColor: srgb(0.20, 0.01, 0.0),
                strokeWidth: 2.2,
                alignment: .left,
                italicSkew: 0.03
            )
        }
        ctx.restoreGState()
    }

    private static func drawArmorGamesEmblem(in ctx: CGContext, origin: CGPoint) {
        ctx.saveGState()
        // Shield icon
        let shield = CGMutablePath()
        shield.move(to: CGPoint(x: origin.x, y: origin.y))
        shield.addLine(to: CGPoint(x: origin.x + 22, y: origin.y))
        shield.addLine(to: CGPoint(x: origin.x + 22, y: origin.y + 16))
        shield.addLine(to: CGPoint(x: origin.x + 11, y: origin.y + 26))
        shield.addLine(to: CGPoint(x: origin.x, y: origin.y + 16))
        shield.closeSubpath()

        ctx.addPath(shield)
        ctx.setFillColor(srgb(0.18, 0.42, 0.76))
        ctx.fillPath()
        ctx.addPath(shield)
        ctx.setStrokeColor(srgb(0.96, 0.96, 0.98))
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        drawSolidComicText(
            in: ctx,
            text: "ARMOR GAMES • SEETHINGSWARM",
            rect: CGRect(x: origin.x + 30, y: origin.y + 3, width: 235, height: 20),
            fontSize: 13.0,
            fillColor: srgb(0.96, 0.92, 0.84),
            strokeColor: srgb(0.22, 0.02, 0.0),
            strokeWidth: 2.2,
            alignment: .left,
            italicSkew: 0.04
        )
        ctx.restoreGState()
    }

    // MARK: - CoreText Upright Glyph-Path Comic Typography Engine (Zero Upside-Down, Zero Clipping, Thread-Safe)

    private enum TextAlignMode {
        case left
        case center
        case right
    }

    private static func drawGoldComicText(
        in ctx: CGContext,
        text: String,
        rect: CGRect,
        fontSize: CGFloat,
        alignment: TextAlignMode,
        italicSkew: CGFloat,
        strokeWidth: CGFloat,
        shadowOffset: CGSize,
        brightGold: Bool
    ) {
        guard let textPath = buildFittedTextPath(
            text: text,
            rect: rect,
            fontSize: fontSize,
            alignment: alignment,
            italicSkew: italicSkew,
            padX: 2.0
        ) else { return }

        let pathBounds = textPath.boundingBoxOfPath
        guard !pathBounds.isNull, !pathBounds.isEmpty else { return }

        ctx.saveGState()

        // 1. Hard comic 3D extrusion / drop shadow (#3D0500 / #140200)
        ctx.saveGState()
        ctx.translateBy(x: shadowOffset.width, y: shadowOffset.height)
        ctx.addPath(textPath)
        ctx.setStrokeColor(srgb(0.16, 0.01, 0.0, 0.92))
        ctx.setLineWidth(strokeWidth)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.addPath(textPath)
        ctx.setFillColor(srgb(0.16, 0.01, 0.0, 0.92))
        ctx.fillPath()
        ctx.restoreGState()

        // 2. Thick outer dark-maroon & black comic outline (#7A0C00 + #0F0200)
        ctx.saveGState()
        ctx.addPath(textPath)
        ctx.setStrokeColor(srgb(0.08, 0.01, 0.0))
        ctx.setLineWidth(strokeWidth + 1.6)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        ctx.strokePath()

        ctx.addPath(textPath)
        ctx.setStrokeColor(srgb(0.48, 0.05, 0.0)) // #7A0C00
        ctx.setLineWidth(max(1.2, strokeWidth * 0.68))
        ctx.strokePath()
        ctx.restoreGState()

        // 3. Authentic 2008 Flash 4-stop vertical Gold Gradient (#FFF6B5 -> #F3E891 -> #E6B35E -> #DB8731)
        ctx.saveGState()
        ctx.addPath(textPath)
        ctx.clip()

        let cSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let stops: [CGColor] = brightGold
            ? [
                srgb(1.00, 0.99, 0.82),
                srgb(0.99, 0.95, 0.64),
                srgb(0.95, 0.78, 0.40),
                srgb(0.90, 0.58, 0.22)
            ]
            : [
                srgb(1.00, 0.96, 0.68),
                srgb(0.95, 0.91, 0.57), // #F3E891
                srgb(0.90, 0.70, 0.37), // #E6B35E
                srgb(0.86, 0.53, 0.19)  // #DB8731
            ]
        let locs: [CGFloat] = [0.0, 0.34, 0.70, 1.0]
        if let grad = CGGradient(colorsSpace: cSpace, colors: stops as CFArray, locations: locs) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: pathBounds.midX, y: pathBounds.minY),
                end: CGPoint(x: pathBounds.midX, y: pathBounds.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        } else {
            ctx.setFillColor(srgb(0.95, 0.85, 0.45))
            ctx.fill(pathBounds)
        }
        ctx.restoreGState()

        ctx.restoreGState()
    }

    private static func drawSolidComicText(
        in ctx: CGContext,
        text: String,
        rect: CGRect,
        fontSize: CGFloat,
        fillColor: CGColor,
        strokeColor: CGColor,
        strokeWidth: CGFloat,
        alignment: TextAlignMode,
        italicSkew: CGFloat
    ) {
        guard let textPath = buildFittedTextPath(
            text: text,
            rect: rect,
            fontSize: fontSize,
            alignment: alignment,
            italicSkew: italicSkew,
            padX: 1.0
        ) else { return }

        ctx.saveGState()
        if strokeWidth > 0.05 {
            ctx.addPath(textPath)
            ctx.setStrokeColor(strokeColor)
            ctx.setLineWidth(strokeWidth)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            ctx.strokePath()
        }
        ctx.addPath(textPath)
        ctx.setFillColor(fillColor)
        ctx.fillPath()
        ctx.restoreGState()
    }

    private final class TextPathCache: @unchecked Sendable {
        static let shared = TextPathCache()
        private let lock = NSLock()
        private var storage: [String: CGPath] = [:]

        func value(for key: String) -> CGPath? {
            lock.lock()
            defer { lock.unlock() }
            return storage[key]
        }

        func insert(_ path: CGPath, for key: String) {
            lock.lock()
            defer { lock.unlock() }
            if storage.count >= 256 {
                storage.removeAll(keepingCapacity: true)
            }
            storage[key] = path
        }
    }

    private static func buildFittedTextPath(
        text: String,
        rect: CGRect,
        fontSize: CGFloat,
        alignment: TextAlignMode,
        italicSkew: CGFloat,
        padX: CGFloat
    ) -> CGPath? {
        guard !text.isEmpty, rect.width > 2, rect.height > 2 else { return nil }

        let alignTag: Int = (alignment == .left) ? 0 : ((alignment == .center) ? 1 : 2)
        let cacheKey = "\(text)|\(Int(rect.minX * 2))|\(Int(rect.minY * 2))|\(Int(rect.width * 2))|\(Int(rect.height * 2))|\(Int(fontSize * 10))|\(alignTag)|\(Int(italicSkew * 100))|\(Int(padX * 2))"
        if let cached = TextPathCache.shared.value(for: cacheKey) {
            return cached
        }

        let baseFont = CTFontCreateWithName("Arial-Black" as CFString, max(6.0, fontSize), nil)
        let attrs: [CFString: Any] = [
            kCTFontAttributeName: baseFont
        ]
        guard let attrStr = CFAttributedStringCreate(
            kCFAllocatorDefault,
            text as CFString,
            attrs as CFDictionary
        ) else { return nil }

        let line = CTLineCreateWithAttributedString(attrStr)
        let runs = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
        let rawPath = CGMutablePath()

        for run in runs {
            let glyphCount = CTRunGetGlyphCount(run)
            guard glyphCount > 0 else { continue }

            let rawAttrs = CTRunGetAttributes(run)
            let fontKey = Unmanaged.passUnretained(kCTFontAttributeName).toOpaque()
            let runFont: CTFont
            if let ptr = CFDictionaryGetValue(rawAttrs, fontKey) {
                runFont = Unmanaged<CTFont>.fromOpaque(ptr).takeUnretainedValue()
            } else {
                runFont = baseFont
            }

            var glyphs = [CGGlyph](repeating: 0, count: glyphCount)
            var positions = [CGPoint](repeating: .zero, count: glyphCount)
            CTRunGetGlyphs(run, CFRangeMake(0, glyphCount), &glyphs)
            CTRunGetPositions(run, CFRangeMake(0, glyphCount), &positions)

            for i in 0..<glyphCount {
                if let gp = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                    // Font space (+Y up) -> Top-left logical canvas (+Y down), leaning top right by italicSkew
                    let transform = CGAffineTransform(
                        a: 1.0,
                        b: 0.0,
                        c: italicSkew,
                        d: -1.0,
                        tx: positions[i].x,
                        ty: -positions[i].y
                    )
                    rawPath.addPath(gp, transform: transform)
                }
            }
        }

        guard !rawPath.isEmpty else { return nil }
        let bbox = rawPath.boundingBoxOfPath
        guard !bbox.isNull, !bbox.isEmpty, bbox.width > 0.01, bbox.height > 0.01 else { return nil }

        let availW = max(4.0, rect.width - padX * 2.0)
        let availH = max(4.0, rect.height * 0.94)
        let fitScale = min(1.0, min(availW / bbox.width, availH / bbox.height))

        let tx: CGFloat
        switch alignment {
        case .left:
            tx = rect.minX + padX - bbox.minX * fitScale
        case .center:
            tx = rect.midX - bbox.midX * fitScale
        case .right:
            tx = rect.maxX - padX - bbox.maxX * fitScale
        }
        let ty = rect.midY - bbox.midY * fitScale

        var fitTransform = CGAffineTransform(translationX: tx, y: ty).scaledBy(x: fitScale, y: fitScale)
        if let fitted = rawPath.copy(using: &fitTransform) {
            TextPathCache.shared.insert(fitted, for: cacheKey)
            return fitted
        }
        return nil
    }

    // MARK: - Low-Level Helpers

    private static func drawVerticalGradient(in ctx: CGContext, rect: CGRect, top: CGColor, bottom: CGColor) {
        ctx.saveGState()
        ctx.clip(to: rect)
        let cSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        if let grad = CGGradient(
            colorsSpace: cSpace,
            colors: [top, bottom] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        } else {
            ctx.setFillColor(top)
            ctx.fill(rect)
        }
        ctx.restoreGState()
    }

    private static func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static func isRectHovered(_ target: CGRect, in state: HoboGameState) -> Bool {
        guard let hovered = state.hoveredRect else { return false }
        return abs(hovered.minX - target.minX) < 1.5
            && abs(hovered.minY - target.minY) < 1.5
            && abs(hovered.width - target.width) < 1.5
            && abs(hovered.height - target.height) < 1.5
    }

    private static func resolveCheckpointDisplayPassword(state: HoboGameState) -> String {
        if let explicit = state.unlockedCheckpointPassword, !explicit.isEmpty {
            return explicit.uppercased()
        }
        let sections = cachedCatalog.sections
        let idx = min(max(0, state.sectionIndex), max(0, sections.count - 1))
        if idx < sections.count {
            if state.allCombosCheatActive, let superPW = sections[idx].superPasswordVariant {
                return superPW.uppercased()
            }
            if let pw = sections[idx].checkpointPasswordAfterClear {
                return pw.uppercased()
            }
        }
        switch state.sectionIndex {
        case 0: return state.allCombosCheatActive ? "SUPERDOGS" : "HOTDOGS"
        case 1: return state.allCombosCheatActive ? "SUPERPARK" : "PARKLIFE"
        case 2: return "PUSSYCAT"
        default: return "SUPERHOBO"
        }
    }

    private static func wrapTwoLines(_ text: String, maxCharsPerLine: Int) -> [String] {
        guard text.count > maxCharsPerLine else { return [text] }
        let words = text.split(separator: " ")
        var line1 = ""
        var line2 = ""
        var onSecond = false
        for w in words {
            if !onSecond && (line1.count + w.count + 1 <= maxCharsPerLine || line1.isEmpty) {
                line1 = line1.isEmpty ? String(w) : "\(line1) \(w)"
            } else {
                onSecond = true
                line2 = line2.isEmpty ? String(w) : "\(line2) \(w)"
            }
        }
        return line2.isEmpty ? [line1] : [line1, line2]
    }
}
