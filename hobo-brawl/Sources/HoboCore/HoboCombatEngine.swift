import CoreGraphics
import Foundation

public struct HoboCombatEngine: Sendable {
    public init() {}

    // MARK: - Initial State Factory

    /// 创建一局新游戏或从密码切入指定关卡
    public static func makeInitialState(
        sectionIndex: Int,
        difficulty: HoboDifficulty,
        allCombosUnlocked: Bool,
        blueprint: HoboSectionBlueprint,
        persistedCombos: Set<HoboComboID> = []
    ) -> HoboGameState {
        let clampedSection = max(0, sectionIndex)
        var state = HoboGameState(
            screenMode: .playing,
            difficulty: difficulty,
            sectionIndex: clampedSection
        )

        var startingCombos = baselineCombos(forSectionIndex: clampedSection)
        startingCombos.formUnion(persistedCombos)
        if allCombosUnlocked {
            startingCombos = Set(HoboComboID.allCases)
            state.allCombosCheatActive = true
        }
        state.unlockedCombos = startingCombos
        state.totalKills = baselineKills(forSectionIndex: clampedSection)

        var player = HoboPlayerState(
            x: 95.0,
            groundY: 368.0,
            zHeight: 0.0,
            facingRight: true,
            hp: HoboConstants.playerMaxHP,
            maxHP: HoboConstants.playerMaxHP
        )
        player.invulnerableTimer = 0.85
        state.player = player

        state.nextEntityID = 1
        for placement in blueprint.initialProps {
            let gy = clamp(
                placement.groundY,
                min: HoboConstants.groundMinY,
                max: HoboConstants.groundMaxY
            )
            let prop = HoboPropState(
                id: state.nextEntityID,
                kind: placement.kind,
                x: placement.x,
                groundY: gy
            )
            state.nextEntityID += 1
            state.props.append(prop)
        }

        var dummyEvents: [HoboAudioEvent] = []
        activateWaveIfTriggered(state: &state, section: blueprint, events: &dummyEvents)
        return state
    }

    // MARK: - Classic 2008 Checkpoint & Superhobo Passwords

    /// 解析原版跳关密码（大小写不敏感：HOTDOGS / PARKLIFE / PUSSYCAT / SUPERHOBO / SUPERDOGS / SUPERPARK）
    public static func resolvePassword(_ raw: String) -> HoboPasswordResolution? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else { return nil }

        switch normalized {
        case "HOTDOGS":
            return HoboPasswordResolution(
                canonicalPassword: "HOTDOGS",
                sectionIndex: 1,
                unlockAllCombos: false,
                unlockedCombos: [.spitAAS, .snotSSA]
            )
        case "PARKLIFE":
            return HoboPasswordResolution(
                canonicalPassword: "PARKLIFE",
                sectionIndex: 2,
                unlockAllCombos: false,
                unlockedCombos: [.spitAAS, .snotSSA, .belchAS, .fartSA]
            )
        case "PUSSYCAT":
            return HoboPasswordResolution(
                canonicalPassword: "PUSSYCAT",
                sectionIndex: 3,
                unlockAllCombos: false,
                unlockedCombos: Set(HoboComboID.allCases)
            )
        case "SUPERHOBO":
            return HoboPasswordResolution(
                canonicalPassword: "SUPERHOBO",
                sectionIndex: 0,
                unlockAllCombos: true,
                unlockedCombos: Set(HoboComboID.allCases)
            )
        case "SUPERDOGS":
            return HoboPasswordResolution(
                canonicalPassword: "SUPERDOGS",
                sectionIndex: 1,
                unlockAllCombos: true,
                unlockedCombos: Set(HoboComboID.allCases)
            )
        case "SUPERPARK":
            return HoboPasswordResolution(
                canonicalPassword: "SUPERPARK",
                sectionIndex: 2,
                unlockAllCombos: true,
                unlockedCombos: Set(HoboComboID.allCases)
            )
        default:
            return nil
        }
    }

    // MARK: - Master 120Hz Simulation Step

    /// 推进单步 120Hz 固定时间步长（dt 默认 1.0 / 120.0）
    public static func step(
        state: inout HoboGameState,
        input: HoboInputFrame,
        world: HoboCampaignCatalog,
        dt: Double = HoboConstants.fixedDeltaTime
    ) -> [HoboAudioEvent] {
        let stepDt = dt > 0.0 ? min(dt, 0.1) : HoboConstants.fixedDeltaTime
        var events: [HoboAudioEvent] = []

        state.frameTick &+= 1
        state.elapsedTime += stepDt

        if state.passwordErrorFlashTimer > 0.0 {
            state.passwordErrorFlashTimer = max(0.0, state.passwordErrorFlashTimer - stepDt)
        }
        if state.comboBannerTimer > 0.0 {
            state.comboBannerTimer = max(0.0, state.comboBannerTimer - stepDt)
            if state.comboBannerTimer <= 0.0 {
                state.newlyUnlockedComboBanner = nil
            }
        }

        // Hover tracking across menus & HUD
        state.hoveredRect = resolveHoveredRect(screenMode: state.screenMode, hoverPoint: input.mouseHoverPoint)

        // Global quality & mute toggles
        if input.qualityPressed {
            state.highQualityVector.toggle()
            events.append(.uiClick)
        }

        var effectiveClick = input.mouseClickPoint
        let clickedMuteButton = effectiveClick.map { HoboUIRectLayout.hudMuteButton.contains($0) } ?? false
        if input.mutePressed || clickedMuteButton {
            state.isMuted.toggle()
            events.append(.uiClick)
            if clickedMuteButton {
                effectiveClick = nil
            }
        }

        switch state.screenMode {
        case .title:
            stepTitleScreen(state: &state, input: input, click: effectiveClick, events: &events)

        case .credits:
            stepCreditsScreen(state: &state, input: input, click: effectiveClick, events: &events)

        case .difficultySelect:
            stepDifficultyScreen(state: &state, input: input, click: effectiveClick, world: world, events: &events)

        case .introCutscene:
            stepIntroCutscene(state: &state, input: input, click: effectiveClick, world: world, dt: stepDt, events: &events)

        case .pausedCombos:
            stepPausedCombos(state: &state, input: input, click: effectiveClick, events: &events)

        case .checkpointCard:
            stepCheckpointCard(state: &state, input: input, click: effectiveClick, world: world, dt: stepDt, events: &events)

        case .endingCutscene:
            stepEndingCutscene(state: &state, input: input, click: effectiveClick, world: world, dt: stepDt, events: &events)

        case .congratsSuperhobo:
            stepCongratsSuperhobo(state: &state, input: input, click: effectiveClick, dt: stepDt, events: &events)

        case .gameOver:
            stepGameOverScreen(state: &state, input: input, click: effectiveClick, world: world, events: &events)

        case .playing:
            stepPlaying(state: &state, input: input, world: world, dt: stepDt, events: &events)
        }

        return events
    }

    // MARK: - Non-Playing Screen Controllers

    private static func stepTitleScreen(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        events: inout [HoboAudioEvent]
    ) {
        if let pt = click, HoboUIRectLayout.titleCreditsButton.contains(pt) {
            state.screenMode = .credits
            events.append(.uiClick)
            return
        }

        let playClicked = click.map { HoboUIRectLayout.titlePlayButton.contains($0) } ?? false
        if playClicked || input.confirmPressed {
            state.screenMode = .difficultySelect
            state.passwordBuffer = ""
            state.passwordErrorFlashTimer = 0.0
            events.append(.uiConfirm)
        }
    }

    private static func stepCreditsScreen(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        events: inout [HoboAudioEvent]
    ) {
        let backClicked = click.map { HoboUIRectLayout.creditsBackButton.contains($0) } ?? false
        if backClicked || input.confirmPressed || input.pausePressed || input.skipPressed {
            state.screenMode = .title
            events.append(.uiClick)
        }
    }

    private static func stepDifficultyScreen(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        world: HoboCampaignCatalog,
        events: inout [HoboAudioEvent]
    ) {
        // Handle keyboard entry into password field
        for ch in input.typedCharacters {
            if ch.isLetter && state.passwordBuffer.count < 14 {
                state.passwordBuffer.append(String(ch).uppercased())
                events.append(.uiClick)
            }
        }
        if input.backspacePressed && !state.passwordBuffer.isEmpty {
            state.passwordBuffer.removeLast()
            events.append(.uiClick)
        }

        let backClicked = click.map { HoboUIRectLayout.diffBackButton.contains($0) } ?? false
        if backClicked || input.pausePressed {
            state.screenMode = .title
            events.append(.uiClick)
            return
        }

        let goClicked = click.map { HoboUIRectLayout.passwordGoButton.contains($0) } ?? false
        if goClicked || (input.confirmPressed && !state.passwordBuffer.isEmpty) {
            if let resolution = resolvePassword(state.passwordBuffer) {
                launchCampaignFromMenu(
                    state: &state,
                    difficulty: state.difficulty,
                    passwordResolution: resolution,
                    world: world,
                    playIntroIfSectionZero: false
                )
                events.append(.uiConfirm)
            } else {
                state.passwordErrorFlashTimer = 1.15
                events.append(.passwordError)
            }
            return
        }

        var chosenDifficulty: HoboDifficulty?
        if let pt = click {
            if HoboUIRectLayout.diffEasyButton.contains(pt) {
                chosenDifficulty = .easy
            } else if HoboUIRectLayout.diffNormalButton.contains(pt) {
                chosenDifficulty = .normal
            } else if HoboUIRectLayout.diffHardButton.contains(pt) {
                chosenDifficulty = .hard
            }
        } else if input.confirmPressed && state.passwordBuffer.isEmpty {
            chosenDifficulty = state.difficulty
        }

        if let diff = chosenDifficulty {
            let optionalPassword = resolvePassword(state.passwordBuffer)
            launchCampaignFromMenu(
                state: &state,
                difficulty: diff,
                passwordResolution: optionalPassword,
                world: world,
                playIntroIfSectionZero: optionalPassword == nil
            )
            events.append(.uiConfirm)
        }
    }

    private static func launchCampaignFromMenu(
        state: inout HoboGameState,
        difficulty: HoboDifficulty,
        passwordResolution: HoboPasswordResolution?,
        world: HoboCampaignCatalog,
        playIntroIfSectionZero: Bool
    ) {
        guard !world.sections.isEmpty else { return }
        let preservedMute = state.isMuted
        let preservedHQ = state.highQualityVector
        let carriedCheat = state.allCombosCheatActive || (passwordResolution?.unlockAllCombos ?? false)
        let targetSection = clampIndex(passwordResolution?.sectionIndex ?? 0, count: world.sections.count)
        let persisted = state.unlockedCombos.union(passwordResolution?.unlockedCombos ?? [])

        var fresh = makeInitialState(
            sectionIndex: targetSection,
            difficulty: difficulty,
            allCombosUnlocked: carriedCheat,
            blueprint: world.sections[targetSection],
            persistedCombos: persisted
        )
        fresh.isMuted = preservedMute
        fresh.highQualityVector = preservedHQ

        if playIntroIfSectionZero && targetSection == 0 && !world.introBeats.isEmpty {
            fresh.screenMode = .introCutscene
            fresh.cutsceneBeatIndex = 0
            fresh.cutsceneBeatTimer = 0.0
        } else {
            fresh.screenMode = .playing
        }
        state = fresh
    }

    private static func stepIntroCutscene(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        world: HoboCampaignCatalog,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        let skipClicked = click.map { HoboUIRectLayout.cutsceneSkipButton.contains($0) } ?? false
        if input.skipPressed || skipClicked || world.introBeats.isEmpty {
            state.screenMode = .playing
            state.cutsceneBeatIndex = 0
            state.cutsceneBeatTimer = 0.0
            events.append(.uiConfirm)
            return
        }

        if input.confirmPressed || input.punchPressed || click != nil {
            state.cutsceneBeatIndex += 1
            state.cutsceneBeatTimer = 0.0
            events.append(.uiClick)
            if state.cutsceneBeatIndex >= world.introBeats.count {
                state.screenMode = .playing
                state.cutsceneBeatIndex = 0
            }
            return
        }

        state.cutsceneBeatTimer += dt
        let beatDuration = world.introBeats.indices.contains(state.cutsceneBeatIndex)
            ? max(0.5, world.introBeats[state.cutsceneBeatIndex].duration)
            : 2.2
        if state.cutsceneBeatTimer >= beatDuration {
            state.cutsceneBeatTimer = 0.0
            state.cutsceneBeatIndex += 1
            if state.cutsceneBeatIndex >= world.introBeats.count {
                state.screenMode = .playing
                state.cutsceneBeatIndex = 0
            }
        }
    }

    private static func stepPausedCombos(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        events: inout [HoboAudioEvent]
    ) {
        let resumeClicked = click.map { HoboUIRectLayout.pauseResumeButton.contains($0) } ?? false
        if input.pausePressed || input.confirmPressed || resumeClicked {
            state.screenMode = .playing
            events.append(.uiClick)
            return
        }

        let menuClicked = click.map { HoboUIRectLayout.pauseMenuButton.contains($0) } ?? false
        if menuClicked {
            state.screenMode = .title
            events.append(.uiClick)
        }
    }

    private static func stepCheckpointCard(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        world: HoboCampaignCatalog,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        state.cutsceneBeatTimer += dt
        let continueClicked = click.map { HoboUIRectLayout.checkpointContinueButton.contains($0) } ?? false
        let punchAdvanceReady = input.punchPressed && state.cutsceneBeatTimer >= 0.65

        if continueClicked || input.confirmPressed || input.skipPressed || punchAdvanceReady {
            let nextSection = state.sectionIndex + 1
            if nextSection < world.sections.count {
                transitionToNextSection(state: &state, nextIndex: nextSection, world: world)
                events.append(.uiConfirm)
            } else {
                state.unlockedCheckpointPassword = "SUPERHOBO"
                state.screenMode = .endingCutscene
                state.cutsceneBeatIndex = 0
                state.cutsceneBeatTimer = 0.0
                events.append(.checkpointFanfare)
            }
        }
    }

    private static func transitionToNextSection(
        state: inout HoboGameState,
        nextIndex: Int,
        world: HoboCampaignCatalog
    ) {
        guard world.sections.indices.contains(nextIndex) else { return }
        let savedDifficulty = state.difficulty
        let savedCheat = state.allCombosCheatActive
        let savedCombos = state.unlockedCombos
        let savedKills = state.totalKills
        let savedScore = state.score
        let savedComboUsage = state.comboUsageCounts
        let savedMute = state.isMuted
        let savedHQ = state.highQualityVector
        let savedElapsed = state.elapsedTime
        let savedTick = state.frameTick

        var nextState = makeInitialState(
            sectionIndex: nextIndex,
            difficulty: savedDifficulty,
            allCombosUnlocked: savedCheat,
            blueprint: world.sections[nextIndex],
            persistedCombos: savedCombos
        )
        nextState.screenMode = .playing
        nextState.totalKills = max(nextState.totalKills, savedKills)
        nextState.score = savedScore
        nextState.comboUsageCounts = savedComboUsage
        nextState.isMuted = savedMute
        nextState.highQualityVector = savedHQ
        nextState.elapsedTime = savedElapsed
        nextState.frameTick = savedTick
        nextState.player.hp = nextState.player.maxHP
        state = nextState
    }

    private static func stepEndingCutscene(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        world: HoboCampaignCatalog,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        state.unlockedCheckpointPassword = "SUPERHOBO"
        let skipClicked = click.map { HoboUIRectLayout.cutsceneSkipButton.contains($0) } ?? false
        if input.skipPressed || skipClicked || world.endingBeats.isEmpty {
            state.screenMode = .congratsSuperhobo
            state.cutsceneBeatIndex = 0
            state.cutsceneBeatTimer = 0.0
            state.allCombosCheatActive = true
            state.unlockedCombos = Set(HoboComboID.allCases)
            events.append(.checkpointFanfare)
            return
        }

        if input.confirmPressed || (input.punchPressed && state.cutsceneBeatTimer >= 0.45) || click != nil {
            state.cutsceneBeatIndex += 1
            state.cutsceneBeatTimer = 0.0
            events.append(.uiClick)
            if state.cutsceneBeatIndex >= world.endingBeats.count {
                state.screenMode = .congratsSuperhobo
                state.cutsceneBeatIndex = 0
                state.allCombosCheatActive = true
                state.unlockedCombos = Set(HoboComboID.allCases)
                events.append(.checkpointFanfare)
            }
            return
        }

        state.cutsceneBeatTimer += dt
        let beatDuration = world.endingBeats.indices.contains(state.cutsceneBeatIndex)
            ? max(0.5, world.endingBeats[state.cutsceneBeatIndex].duration)
            : 2.6
        if state.cutsceneBeatTimer >= beatDuration {
            state.cutsceneBeatTimer = 0.0
            state.cutsceneBeatIndex += 1
            if state.cutsceneBeatIndex >= world.endingBeats.count {
                state.screenMode = .congratsSuperhobo
                state.cutsceneBeatIndex = 0
                state.allCombosCheatActive = true
                state.unlockedCombos = Set(HoboComboID.allCases)
                events.append(.checkpointFanfare)
            }
        }
    }

    private static func stepCongratsSuperhobo(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        state.unlockedCheckpointPassword = "SUPERHOBO"
        state.allCombosCheatActive = true
        state.unlockedCombos = Set(HoboComboID.allCases)
        state.cutsceneBeatTimer += dt

        if input.confirmPressed || input.skipPressed || (click != nil && state.cutsceneBeatTimer >= 0.30) {
            state.screenMode = .title
            state.passwordBuffer = "SUPERHOBO"
            events.append(.uiConfirm)
        }
    }

    private static func stepGameOverScreen(
        state: inout HoboGameState,
        input: HoboInputFrame,
        click: CGPoint?,
        world: HoboCampaignCatalog,
        events: inout [HoboAudioEvent]
    ) {
        let menuClicked = click.map { HoboUIRectLayout.gameOverMenuButton.contains($0) } ?? false
        if menuClicked || input.pausePressed {
            state.screenMode = .title
            events.append(.uiClick)
            return
        }

        let retryClicked = click.map { HoboUIRectLayout.gameOverRetryButton.contains($0) } ?? false
        if retryClicked || input.confirmPressed {
            guard !world.sections.isEmpty else { return }
            let secIdx = clampIndex(state.sectionIndex, count: world.sections.count)
            let savedCombos = state.unlockedCombos
            let savedCheat = state.allCombosCheatActive
            let savedKills = state.totalKills
            let savedScore = state.score
            let savedUsage = state.comboUsageCounts
            let savedMute = state.isMuted
            let savedHQ = state.highQualityVector
            let savedDiff = state.difficulty

            var restarted = makeInitialState(
                sectionIndex: secIdx,
                difficulty: savedDiff,
                allCombosUnlocked: savedCheat,
                blueprint: world.sections[secIdx],
                persistedCombos: savedCombos
            )
            restarted.screenMode = .playing
            restarted.totalKills = max(restarted.totalKills, savedKills)
            restarted.score = savedScore
            restarted.comboUsageCounts = savedUsage
            restarted.isMuted = savedMute
            restarted.highQualityVector = savedHQ
            state = restarted
            events.append(.uiConfirm)
        }
    }

    // MARK: - Active 120Hz 2.5D Street Brawl Gameplay

    private static func stepPlaying(
        state: inout HoboGameState,
        input: HoboInputFrame,
        world: HoboCampaignCatalog,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        if input.pausePressed {
            state.screenMode = .pausedCombos
            events.append(.uiClick)
            return
        }

        guard !world.sections.isEmpty else { return }
        let secIdx = clampIndex(state.sectionIndex, count: world.sections.count)
        let section = world.sections[secIdx]

        // 1. Tick player invulnerability, particles, and HUD target decay
        if state.player.invulnerableTimer > 0.0 {
            state.player.invulnerableTimer = max(0.0, state.player.invulnerableTimer - dt)
        }
        updateParticles(state: &state, dt: dt)
        updateTargetHUD(state: &state, dt: dt)

        // 2. Check death -> comic head-explode animation -> Game Over
        if state.player.hp <= 0.0 {
            handlePlayerDeathSequence(state: &state, dt: dt, events: &events)
            return
        }

        // 3. Check voluntary surrender sequence at the end of Section 4
        if state.player.moveState == .surrender {
            state.player.invulnerableTimer = 1.0
            state.player.vx = 0.0
            state.player.vy = 0.0
            state.player.moveTimer += dt
            if state.player.moveTimer >= max(0.55, state.player.moveDuration) {
                state.unlockedCheckpointPassword = "SUPERHOBO"
                state.allCombosCheatActive = true
                state.unlockedCombos = Set(HoboComboID.allCases)
                state.screenMode = .endingCutscene
                state.cutsceneBeatIndex = 0
                state.cutsceneBeatTimer = 0.0
                events.append(.checkpointFanfare)
            }
            return
        }

        // 4. Prune expired combo buffer inputs (> comboBufferWindow)
        pruneInputBuffer(player: &state.player, now: state.elapsedTime)

        // 5. Process player inputs (double-tap sprint, prop pickup/throw, dash attacks, 6 gross combos, A-A-A-A / S-S-S chains)
        processPlayerActionsAndMovement(
            state: &state,
            input: input,
            section: section,
            dt: dt,
            events: &events
        )

        // 6. Advance player state machine, active melee hitboxes & Gross-Out projectile spawning
        advancePlayerStateAndDispatches(
            state: &state,
            input: input,
            section: section,
            dt: dt,
            events: &events
        )

        // 7. Update enemies, bosses (including City Dump Truck), props, gross projectiles & kill/combo-unlock bookkeeping
        let aiEvents = HoboEnemyAndPropAI.updateEnemiesPropsAndProjectiles(
            state: &state,
            section: section,
            dt: dt
        )
        events.append(contentsOf: aiEvents)

        // Re-check immediate death trigger if enemy attack dropped player HP to 0 on this frame
        if state.player.hp <= 0.0 {
            handlePlayerDeathSequence(state: &state, dt: 0.0, events: &events)
            return
        }

        // 8. Wave triggers, camera lock/scroll, GO! arrow & section checkpoint/surrender transitions
        updateWavesCameraAndObjectives(
            state: &state,
            section: section,
            world: world,
            dt: dt,
            events: &events
        )
    }

    // MARK: - Player Input, Double-Tap Run, Combos & Attack Chains

    private static func processPlayerActionsAndMovement(
        state: inout HoboGameState,
        input: HoboInputFrame,
        section: HoboSectionBlueprint,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        // Vertical Z physics (e.g. dashBellySlam hop or knockdown arc)
        if state.player.zHeight > 0.0 || state.player.vz != 0.0 {
            state.player.zHeight += state.player.vz * dt
            state.player.vz -= HoboConstants.gravityZ * dt
            if state.player.zHeight <= 0.0 {
                state.player.zHeight = 0.0
                state.player.vz = 0.0
            }
        }

        // Uninterruptible recovery states: hurt, knockdown, gettingUp
        switch state.player.moveState {
        case .hurt:
            state.player.isRunning = false
            state.player.vx *= max(0.0, 1.0 - 8.5 * dt)
            state.player.x += state.player.vx * dt
            clampPlayerBounds(state: &state, section: section)
            state.player.moveTimer -= dt
            if state.player.moveTimer <= 0.0 {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
                state.player.vx = 0.0
            }
            return

        case .knockdown:
            state.player.isRunning = false
            if state.player.zHeight <= 0.0 {
                state.player.vx *= max(0.0, 1.0 - 9.0 * dt)
            }
            state.player.x += state.player.vx * dt
            clampPlayerBounds(state: &state, section: section)
            state.player.moveTimer -= dt
            if state.player.zHeight <= 0.0 && state.player.moveTimer <= 0.0 {
                state.player.moveState = .gettingUp
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.20
                state.player.vx = 0.0
                state.player.invulnerableTimer = max(state.player.invulnerableTimer, 0.45)
            }
            return

        case .gettingUp:
            state.player.vx = 0.0
            state.player.vy = 0.0
            state.player.moveTimer += dt
            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
            }
            return

        default:
            break
        }

        // Double-tap horizontal sprint detection (260ms window)
        updateSprintState(player: &state.player, input: input, now: state.elapsedTime)

        // Attack & Special Combo button handling (A = Punch / Pickup / Throw, S = Kick)
        let pressedButtons = orderedButtonsPressed(in: input)
        if !pressedButtons.isEmpty {
            state.player.idleTimer = 0.0

            for btn in pressedButtons {
                if handleSingleAttackButtonPress(
                    button: btn,
                    state: &state,
                    input: input,
                    section: section,
                    events: &events
                ) {
                    // Action consumed cleanly
                    continue
                }
            }
        }

        // Free 2.5D movement when in locomotion/idle states
        switch state.player.moveState {
        case .idle, .nosePickIdle, .walk, .run:
            let moveX = clamp(input.moveX, min: -1.0, max: 1.0)
            let moveY = clamp(input.moveY, min: -1.0, max: 1.0)
            let hasInput = abs(moveX) > 0.08 || abs(moveY) > 0.08

            if abs(moveX) > 0.08 {
                let newFacingRight = moveX > 0.0
                if newFacingRight != state.player.facingRight && !input.sprintHeld {
                    // Reversing direction cancels run unless re-double-tapped
                    if (newFacingRight && state.player.lastHorizontalTapDir != 1)
                        || (!newFacingRight && state.player.lastHorizontalTapDir != -1) {
                        state.player.isRunning = false
                    }
                }
                state.player.facingRight = newFacingRight
            } else {
                state.player.isRunning = false
            }

            if hasInput {
                state.player.idleTimer = 0.0
                let speedX = state.player.isRunning ? HoboConstants.playerRunSpeedX : HoboConstants.playerWalkSpeedX
                let speedY = state.player.isRunning ? HoboConstants.playerRunSpeedY : HoboConstants.playerWalkSpeedY
                state.player.vx = moveX * speedX
                state.player.vy = moveY * speedY
                state.player.x += state.player.vx * dt
                state.player.groundY += state.player.vy * dt
                state.player.moveState = state.player.isRunning ? .run : .walk
                clampPlayerBounds(state: &state, section: section)
            } else {
                state.player.vx = 0.0
                state.player.vy = 0.0
                state.player.isRunning = false
                state.player.idleTimer += dt
                if state.player.carryingProp == nil && state.player.idleTimer >= 2.6 {
                    state.player.moveState = .nosePickIdle
                } else {
                    state.player.moveState = .idle
                }
            }

        default:
            break
        }
    }

    private static func updateSprintState(
        player: inout HoboPlayerState,
        input: HoboInputFrame,
        now: Double
    ) {
        if input.sprintHeld && abs(input.moveX) > 0.1 {
            player.isRunning = true
            player.facingRight = input.moveX >= 0.0
            return
        }

        var detectedTapDir = 0
        if input.tapLeftEdge {
            detectedTapDir = -1
        } else if input.tapRightEdge {
            detectedTapDir = 1
        } else {
            let wasStill = (player.moveState == .idle || player.moveState == .nosePickIdle) && abs(player.vx) < 5.0
            if wasStill && abs(input.moveX) > 0.5 {
                detectedTapDir = input.moveX > 0.0 ? 1 : -1
            }
        }

        if detectedTapDir != 0 {
            if player.lastHorizontalTapDir == detectedTapDir
                && (now - player.lastHorizontalTapTime) <= HoboConstants.doubleTapWindow {
                player.isRunning = true
                player.facingRight = detectedTapDir > 0
            } else {
                player.isRunning = false
            }
            player.lastHorizontalTapDir = detectedTapDir
            player.lastHorizontalTapTime = now
        }
    }

    private static func orderedButtonsPressed(in input: HoboInputFrame) -> [HoboAttackButton] {
        var list: [HoboAttackButton] = []
        if input.punchPressed {
            list.append(.punchA)
        }
        if input.kickPressed {
            list.append(.kickS)
        }
        return list
    }

    @discardableResult
    private static func handleSingleAttackButtonPress(
        button: HoboAttackButton,
        state: inout HoboGameState,
        input: HoboInputFrame,
        section: HoboSectionBlueprint,
        events: inout [HoboAudioEvent]
    ) -> Bool {
        // Update facing if directional input accompanies attack start from neutral
        if (state.player.moveState == .idle || state.player.moveState == .walk || state.player.moveState == .run),
           abs(input.moveX) > 0.2 {
            state.player.facingRight = input.moveX > 0.0
        }

        // 1. Carrying a prop + A -> hurl prop (unless part of an active rapid combo buffer with S)
        if button == .punchA,
           state.player.carryingProp != nil,
           state.player.inputBuffer.isEmpty,
           canStartLocomotionAction(state.player.moveState) {
            state.player.isRunning = false
            state.player.moveState = .throwProp
            state.player.moveTimer = 0.0
            state.player.moveDuration = 0.26
            state.player.activeHitDispatched = false
            state.player.vx = 0.0
            state.player.vy = 0.0
            return true
        }

        // 2. Running Dash Attacks: Run + A -> Belly Slam, Run + S -> Sliding Dropkick
        if state.player.isRunning,
           state.player.carryingProp == nil,
           (state.player.moveState == .run || state.player.moveState == .walk) {
            let dir = state.player.facingRight ? 1.0 : -1.0
            state.player.isRunning = false
            state.player.inputBuffer.removeAll()
            state.player.comboChainStep = 0
            state.player.activeHitDispatched = false

            if button == .punchA {
                state.player.moveState = .dashBellySlam
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.42
                state.player.vx = dir * 355.0
                state.player.vy = clamp(input.moveY, min: -1.0, max: 1.0) * 55.0
                state.player.vz = 155.0
                state.player.zHeight = max(state.player.zHeight, 3.0)
                events.append(.bellySlam)
            } else {
                state.player.moveState = .dashSlideKick
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.40
                state.player.vx = dir * 375.0
                state.player.vy = clamp(input.moveY, min: -1.0, max: 1.0) * 45.0
                state.player.vz = 0.0
                events.append(.slideKickWhoosh)
            }
            return true
        }

        // 3. Standing/walking near a ground prop + A (with empty combo buffer) -> Pick up prop
        if button == .punchA,
           state.player.carryingProp == nil,
           state.player.inputBuffer.isEmpty,
           (state.player.moveState == .idle || state.player.moveState == .nosePickIdle || state.player.moveState == .walk),
           let propIdx = findPickupableGroundPropIndex(state: state) {
            let kind = state.props[propIdx].kind
            state.props.remove(at: propIdx)
            state.player.carryingProp = kind
            state.player.isRunning = false
            state.player.moveState = .pickup
            state.player.moveTimer = 0.0
            state.player.moveDuration = 0.18
            state.player.activeHitDispatched = true
            state.player.vx = 0.0
            state.player.vy = 0.0
            // Record A in buffer just in case player immediately chains S for AS/ASA/AAS
            appendInputToBuffer(button: .punchA, player: &state.player, now: state.elapsedTime)
            events.append(.propPickup)
            return true
        }

        // Check if current move allows buffering/chaining into special combos or normal melee chains
        guard canChainOrCancelIntoAttack(state.player.moveState) else {
            return false
        }

        // Flush any undispatched melee hit from the previous chain link before cancelling into next link/combo
        flushPendingMeleeHitIfAny(state: &state, section: section, events: &events)

        appendInputToBuffer(button: button, player: &state.player, now: state.elapsedTime)
        let activeUnlocked = state.allCombosCheatActive ? Set(HoboComboID.allCases) : state.unlockedCombos

        // 4. Priority 1: Check 3-button unlocked special combos (AAS, SSA, ASA, SAS)
        if let matched3 = matchUnlockedCombo(length: 3, buffer: state.player.inputBuffer, unlocked: activeUnlocked) {
            dropCarriedPropCleanlyIfNeeded(state: &state)
            startSpecialCombo(matched3, state: &state, clearBuffer: true, events: &events)
            return true
        }

        // 5. Priority 2: Check 2-button unlocked special combos (AS Belch, SA Fart)
        // Keep buffer intact so a follow-up 3rd button within 440ms smoothly upgrades AS->ASA or SA->SAS!
        if let matched2 = matchUnlockedCombo(length: 2, buffer: state.player.inputBuffer, unlocked: activeUnlocked) {
            dropCarriedPropCleanlyIfNeeded(state: &state)
            startSpecialCombo(matched2, state: &state, clearBuffer: false, events: &events)
            return true
        }

        // 6. Normal Melee Chains: A-A-A-A (4-hit Belly Strike finisher) & S-S-S (Kick -> Headbutt -> Rear Kick)
        if state.player.carryingProp != nil && button == .punchA {
            state.player.moveState = .throwProp
            state.player.moveTimer = 0.0
            state.player.moveDuration = 0.26
            state.player.activeHitDispatched = false
            state.player.inputBuffer.removeAll()
            return true
        }

        startNextNormalMeleeStep(button: button, state: &state, events: &events)
        return true
    }

    private static func startSpecialCombo(
        _ combo: HoboComboID,
        state: inout HoboGameState,
        clearBuffer: Bool,
        events: inout [HoboAudioEvent]
    ) {
        state.player.isRunning = false
        state.player.moveState = .combo(combo)
        state.player.moveTimer = 0.0
        state.player.activeHitDispatched = false
        state.player.comboChainStep = 0
        state.player.vx = 0.0
        state.player.vy = 0.0

        switch combo {
        case .spitAAS:
            state.player.moveDuration = 0.36
            events.append(.comboSpit)
        case .snotSSA:
            state.player.moveDuration = 0.38
            events.append(.comboSnot)
        case .belchAS:
            state.player.moveDuration = 0.42
            events.append(.comboBelch)
        case .fartSA:
            state.player.moveDuration = 0.42
            events.append(.comboFart)
        case .vomitASA:
            state.player.moveDuration = 0.56
            events.append(.comboVomit)
        case .poopSAS:
            state.player.moveDuration = 0.58
            events.append(.comboPoopBlast)
        }

        state.comboUsageCounts[combo.rawValue, default: 0] += 1
        if clearBuffer {
            state.player.inputBuffer.removeAll()
        }
    }

    private static func startNextNormalMeleeStep(
        button: HoboAttackButton,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        state.player.isRunning = false
        state.player.moveTimer = 0.0
        state.player.activeHitDispatched = false
        state.player.vy = 0.0
        let dir = state.player.facingRight ? 1.0 : -1.0

        switch button {
        case .punchA:
            let nextStep: Int
            switch state.player.moveState {
            case .punch1: nextStep = 2
            case .punch2: nextStep = 3
            case .punch3: nextStep = 4
            default:
                let trailingAs = trailingSameButtonCount(.punchA, in: state.player.inputBuffer)
                nextStep = min(4, max(1, trailingAs))
            }

            state.player.comboChainStep = nextStep
            switch nextStep {
            case 1:
                state.player.moveState = .punch1
                state.player.moveDuration = 0.23
                state.player.vx = dir * 24.0
                events.append(.punchLight)
            case 2:
                state.player.moveState = .punch2
                state.player.moveDuration = 0.24
                state.player.vx = dir * 28.0
                events.append(.punchLight)
            case 3:
                state.player.moveState = .punch3
                state.player.moveDuration = 0.26
                state.player.vx = dir * 36.0
                events.append(.punchHeavy)
            default:
                state.player.moveState = .bellyStrike4
                state.player.moveDuration = 0.36
                state.player.vx = dir * 115.0
                state.player.comboChainStep = 0
                state.player.inputBuffer.removeAll()
                events.append(.bellySlam)
            }

        case .kickS:
            let nextStep: Int
            switch state.player.moveState {
            case .kick1: nextStep = 2
            case .headbutt2: nextStep = 3
            default:
                let trailingSs = trailingSameButtonCount(.kickS, in: state.player.inputBuffer)
                nextStep = min(3, max(1, trailingSs))
            }

            state.player.comboChainStep = nextStep
            switch nextStep {
            case 1:
                state.player.moveState = .kick1
                state.player.moveDuration = 0.25
                state.player.vx = dir * 28.0
                events.append(.kickLight)
            case 2:
                state.player.moveState = .headbutt2
                state.player.moveDuration = 0.27
                state.player.vx = dir * 48.0
                events.append(.headbuttCrack)
            default:
                state.player.moveState = .rearKick3
                state.player.moveDuration = 0.38
                state.player.vx = dir * 88.0
                state.player.comboChainStep = 0
                state.player.inputBuffer.removeAll()
                events.append(.muleKickLaunch)
            }
        }
    }

    // MARK: - Active Attack Frame Advancement, Melee Hitboxes & Projectile Spawning

    private static func advancePlayerStateAndDispatches(
        state: inout HoboGameState,
        input: HoboInputFrame,
        section: HoboSectionBlueprint,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        switch state.player.moveState {
        case .idle, .nosePickIdle, .walk, .run, .hurt, .knockdown, .gettingUp, .surrender, .headExplodeGameOver:
            return

        case .pickup:
            state.player.moveTimer += dt
            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
            }

        case .throwProp:
            state.player.moveTimer += dt
            if !state.player.activeHitDispatched && state.player.moveTimer >= 0.07 {
                state.player.activeHitDispatched = true
                if let kind = state.player.carryingProp {
                    state.player.carryingProp = nil
                    let dir = state.player.facingRight ? 1.0 : -1.0
                    let propID = allocateID(state: &state)
                    let speedX = kind == .glassBottle ? 465.0 : 350.0
                    let vz = kind == .glassBottle ? 62.0 : 155.0
                    let zStart = kind == .glassBottle ? 42.0 : 54.0
                    let vy = clamp(input.moveY, min: -1.0, max: 1.0) * 48.0
                    let thrown = HoboPropState(
                        id: propID,
                        kind: kind,
                        x: state.player.x + dir * 24.0,
                        groundY: state.player.groundY,
                        zHeight: zStart,
                        vx: dir * speedX,
                        vy: vy,
                        vz: vz,
                        rotation: 0.0,
                        isThrown: true,
                        thrownByPlayer: true
                    )
                    state.props.append(thrown)
                    events.append(.punchLight)
                }
            }
            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
            }

        case .punch1, .punch2, .punch3, .bellyStrike4, .kick1, .headbutt2, .rearKick3:
            state.player.moveTimer += dt
            state.player.vx *= max(0.0, 1.0 - 7.5 * dt)
            state.player.x += state.player.vx * dt
            clampPlayerBounds(state: &state, section: section)

            if let spec = meleeSpec(for: state.player.moveState),
               !state.player.activeHitDispatched,
               state.player.moveTimer >= spec.hitTime {
                state.player.activeHitDispatched = true
                executePlayerMeleeStrike(spec: spec, state: &state, events: &events)
            }

            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
                state.player.vx = 0.0
            }

        case .dashBellySlam, .dashSlideKick:
            let isBelly = (state.player.moveState == .dashBellySlam)
            state.player.moveTimer += dt
            state.player.vx *= max(0.0, 1.0 - 2.6 * dt)
            state.player.x += state.player.vx * dt
            state.player.groundY += state.player.vy * dt
            clampPlayerBounds(state: &state, section: section)

            // Dash attacks sweep through enemies along Hobo's path during active window (0.03s .. 0.34s)
            if state.player.moveTimer >= 0.03 && state.player.moveTimer <= 0.34 {
                let dashSpec = MeleeStrikeSpec(
                    hitTime: 0.03,
                    reach: isBelly ? 56.0 : 62.0,
                    damage: isBelly ? 24.0 : 20.0,
                    hitstun: 0.55,
                    knockbackSpeed: isBelly ? 185.0 : 150.0,
                    causesKnockdown: true,
                    hitLabel: isBelly ? "SLAM!" : "TRIP!",
                    isSweepDash: true
                )
                executePlayerMeleeStrike(spec: dashSpec, state: &state, events: &events)
            }

            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
                state.player.vx = 0.0
                state.player.vy = 0.0
            }

        case .combo(let comboID):
            state.player.moveTimer += dt
            if !state.player.activeHitDispatched && state.player.moveTimer >= 0.055 {
                state.player.activeHitDispatched = true
                spawnGrossComboProjectile(combo: comboID, state: &state)
            }
            if state.player.moveTimer >= state.player.moveDuration {
                state.player.moveState = .idle
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.0
            }
        }
    }

    private struct MeleeStrikeSpec {
        let hitTime: Double
        let reach: Double
        let damage: Double
        let hitstun: Double
        let knockbackSpeed: Double
        let causesKnockdown: Bool
        let hitLabel: String
        let isSweepDash: Bool
    }

    private static func meleeSpec(for move: HoboMoveState) -> MeleeStrikeSpec? {
        switch move {
        case .punch1:
            return MeleeStrikeSpec(
                hitTime: 0.05,
                reach: 62.0,
                damage: 8.0,
                hitstun: 0.28,
                knockbackSpeed: 38.0,
                causesKnockdown: false,
                hitLabel: "POW!",
                isSweepDash: false
            )
        case .punch2:
            return MeleeStrikeSpec(
                hitTime: 0.05,
                reach: 65.0,
                damage: 9.0,
                hitstun: 0.30,
                knockbackSpeed: 42.0,
                causesKnockdown: false,
                hitLabel: "POW!",
                isSweepDash: false
            )
        case .punch3:
            return MeleeStrikeSpec(
                hitTime: 0.06,
                reach: 68.0,
                damage: 11.0,
                hitstun: 0.34,
                knockbackSpeed: 54.0,
                causesKnockdown: false,
                hitLabel: "SMACK!",
                isSweepDash: false
            )
        case .bellyStrike4:
            return MeleeStrikeSpec(
                hitTime: 0.08,
                reach: 78.0,
                damage: 18.0,
                hitstun: 0.50,
                knockbackSpeed: 165.0,
                causesKnockdown: true,
                hitLabel: "WHAM!",
                isSweepDash: false
            )
        case .kick1:
            return MeleeStrikeSpec(
                hitTime: 0.06,
                reach: 70.0,
                damage: 10.0,
                hitstun: 0.30,
                knockbackSpeed: 48.0,
                causesKnockdown: false,
                hitLabel: "SMACK!",
                isSweepDash: false
            )
        case .headbutt2:
            return MeleeStrikeSpec(
                hitTime: 0.07,
                reach: 64.0,
                damage: 13.0,
                hitstun: 0.36,
                knockbackSpeed: 62.0,
                causesKnockdown: false,
                hitLabel: "CRACK!",
                isSweepDash: false
            )
        case .rearKick3:
            return MeleeStrikeSpec(
                hitTime: 0.09,
                reach: 84.0,
                damage: 20.0,
                hitstun: 0.55,
                knockbackSpeed: 185.0,
                causesKnockdown: true,
                hitLabel: "BOOT!",
                isSweepDash: false
            )
        default:
            return nil
        }
    }

    private static func flushPendingMeleeHitIfAny(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        events: inout [HoboAudioEvent]
    ) {
        _ = section
        guard !state.player.activeHitDispatched,
              let spec = meleeSpec(for: state.player.moveState),
              state.player.moveTimer >= 0.02 else {
            return
        }
        state.player.activeHitDispatched = true
        executePlayerMeleeStrike(spec: spec, state: &state, events: &events)
    }

    private static func executePlayerMeleeStrike(
        spec: MeleeStrikeSpec,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        let dir = state.player.facingRight ? 1.0 : -1.0
        var hitAny = false

        for idx in state.enemies.indices {
            var enemy = state.enemies[idx]
            guard enemy.hp > 0.0,
                  enemy.aiState != .defeated,
                  enemy.aiState != .truckExploding else {
                continue
            }

            // Avoid repeatedly hitting an enemy already sent flying by a dash sweep
            if spec.isSweepDash && (enemy.aiState == .knockdown || (enemy.aiState == .hurt && enemy.stateTimer > 0.30)) {
                continue
            }

            // Grounded knockdown enemies have brief wakeup grace against light jabs
            if enemy.aiState == .knockdown && enemy.zHeight <= 2.0 && !spec.causesKnockdown {
                continue
            }

            let zTol = (enemy.archetype.isBoss || enemy.archetype.isVehicle)
                ? HoboConstants.bossZHitTolerance
                : HoboConstants.zHitTolerance
            guard abs(enemy.groundY - state.player.groundY) <= zTol else {
                continue
            }

            let bodyHalfW = enemyHalfWidth(for: enemy.archetype)
            let minX = state.player.facingRight
                ? (state.player.x - 16.0)
                : (state.player.x - spec.reach - bodyHalfW)
            let maxX = state.player.facingRight
                ? (state.player.x + spec.reach + bodyHalfW)
                : (state.player.x + 16.0)

            guard enemy.x >= minX && enemy.x <= maxX else {
                continue
            }

            // For City Dump Truck during dash sweep, apply once per pass and prevent repeat per-frame drain
            if spec.isSweepDash && enemy.archetype.isVehicle {
                if state.player.activeHitDispatched {
                    continue
                }
                state.player.activeHitDispatched = true
            }

            hitAny = true
            enemy.hp = max(0.0, enemy.hp - spec.damage)
            enemy.isHostile = true

            let sparkX = (state.player.x + enemy.x) * 0.5
            let sparkY = enemy.groundY - enemy.zHeight - (enemy.archetype.isVehicle ? 64.0 : 52.0)
            let particleKind: HoboFXParticleKind = enemy.archetype.isVehicle
                ? .metalDent
                : (spec.causesKnockdown ? .hitStarSmack : .hitStarPow)
            spawnFXParticle(
                state: &state,
                kind: particleKind,
                x: sparkX,
                y: sparkY,
                vx: dir * 24.0,
                vy: -20.0,
                scale: spec.causesKnockdown ? 1.18 : 0.96,
                maxLifetime: 0.42,
                label: enemy.archetype.isVehicle ? "CLANG!" : spec.hitLabel
            )

            if enemy.hp <= 0.0 {
                // Leave aiState non-defeated so M2's finalizeZeroHPEnemiesIfNeeded performs unified kill/score/combo-unlock!
                state.enemies[idx] = enemy
                continue
            }

            if enemy.archetype.isVehicle {
                if enemy.aiState == .truckIdleBraking {
                    enemy.stateTimer = min(2.3, enemy.stateTimer + 0.08)
                }
                state.enemies[idx] = enemy
                state.targetHUD = HoboTargetHUDInfo(
                    archetype: enemy.archetype,
                    hp: enemy.hp,
                    maxHP: enemy.maxHP,
                    expression: .shocked,
                    displayTimer: 4.5
                )
                continue
            }

            enemy.facingRight = !state.player.facingRight
            enemy.activeHitDispatched = false

            if spec.causesKnockdown {
                if let dropped = enemy.carryingProp {
                    enemy.carryingProp = nil
                    let propID = allocateID(state: &state)
                    state.props.append(HoboPropState(
                        id: propID,
                        kind: dropped,
                        x: enemy.x,
                        groundY: enemy.groundY,
                        zHeight: 18.0,
                        vx: -dir * 36.0,
                        vy: 0.0,
                        vz: 80.0
                    ))
                }
                enemy.aiState = .knockdown
                enemy.stateTimer = 0.82
                enemy.vx = dir * spec.knockbackSpeed
                enemy.vz = 175.0
                enemy.zHeight = max(enemy.zHeight, 4.0)
            } else {
                // Preserve long gross-out stun if enemy was already paralyzed by puke/belch/fart
                if enemy.aiState == .disgustedStun && enemy.stunTimer > spec.hitstun {
                    enemy.vx = dir * (spec.knockbackSpeed * 0.45)
                } else {
                    enemy.aiState = .hurt
                    enemy.stateTimer = enemy.archetype.isBoss ? (spec.hitstun * 0.75) : spec.hitstun
                    enemy.vx = dir * spec.knockbackSpeed
                }
            }

            state.enemies[idx] = enemy
            state.targetHUD = HoboTargetHUDInfo(
                archetype: enemy.archetype,
                hp: enemy.hp,
                maxHP: enemy.maxHP,
                expression: enemy.aiState == .disgustedStun ? .disgusted : .hurt,
                displayTimer: 4.2
            )
        }

        if hitAny && spec.causesKnockdown {
            events.append(.punchHeavy)
        }
    }

    private static func spawnGrossComboProjectile(
        combo: HoboComboID,
        state: inout HoboGameState
    ) {
        let forwardDir = state.player.facingRight ? 1.0 : -1.0
        let rearDir = -forwardDir
        let projID = allocateID(state: &state)

        switch combo {
        case .spitAAS:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .spitBlob,
                x: state.player.x + forwardDir * 28.0,
                groundY: state.player.groundY,
                zHeight: 52.0,
                vx: forwardDir * 330.0,
                radius: 22.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.42,
                facingRight: state.player.facingRight
            ))

        case .snotSSA:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .snotRocket,
                x: state.player.x + forwardDir * 28.0,
                groundY: state.player.groundY,
                zHeight: 54.0,
                vx: forwardDir * 355.0,
                radius: 24.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.44,
                facingRight: state.player.facingRight
            ))

        case .belchAS:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .belchCloud,
                x: state.player.x + forwardDir * 42.0,
                groundY: state.player.groundY,
                zHeight: 48.0,
                vx: forwardDir * 115.0,
                radius: 48.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.42,
                facingRight: state.player.facingRight
            ))
            spawnFXParticle(
                state: &state,
                kind: .stinkWave,
                x: state.player.x + forwardDir * 46.0,
                y: state.player.groundY - 52.0,
                vx: forwardDir * 35.0,
                vy: -18.0,
                scale: 1.05,
                maxLifetime: 0.44
            )

        case .fartSA:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .fartCloud,
                x: state.player.x + rearDir * 34.0,
                groundY: state.player.groundY,
                zHeight: 34.0,
                vx: rearDir * 125.0,
                radius: 54.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.44,
                facingRight: !state.player.facingRight
            ))
            spawnFXParticle(
                state: &state,
                kind: .stinkWave,
                x: state.player.x + rearDir * 38.0,
                y: state.player.groundY - 36.0,
                vx: rearDir * 38.0,
                vy: -16.0,
                scale: 1.08,
                maxLifetime: 0.46
            )

        case .vomitASA:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .vomitStream,
                x: state.player.x + forwardDir * 48.0,
                groundY: state.player.groundY,
                zHeight: 46.0,
                vx: forwardDir * 310.0,
                radius: 52.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.50,
                facingRight: state.player.facingRight
            ))
            spawnFXParticle(
                state: &state,
                kind: .vomitSplash,
                x: state.player.x + forwardDir * 54.0,
                y: state.player.groundY - 48.0,
                vx: forwardDir * 60.0,
                vy: -12.0,
                scale: 1.25,
                maxLifetime: 0.50
            )

        case .poopSAS:
            state.projectiles.append(HoboProjectileState(
                id: projID,
                kind: .poopShockwave,
                x: state.player.x + rearDir * 28.0,
                groundY: state.player.groundY,
                zHeight: 30.0,
                vx: rearDir * 195.0,
                radius: 72.0,
                damage: combo.baseDamage,
                stunDuration: combo.stunDuration,
                remainingTime: 0.50,
                facingRight: !state.player.facingRight
            ))
            spawnFXParticle(
                state: &state,
                kind: .stinkWave,
                x: state.player.x + rearDir * 42.0,
                y: state.player.groundY - 34.0,
                vx: rearDir * 52.0,
                vy: -22.0,
                scale: 1.38,
                maxLifetime: 0.54
            )
        }
    }

    // MARK: - Wave Triggers, Camera Scrolling, GO! Arrow & Section Progression

    private static func updateWavesCameraAndObjectives(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        world: HoboCampaignCatalog,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        let maxCamX = max(0.0, section.worldLength - HoboConstants.logicalWidth)

        // Check active wave completion
        if let activeIdx = state.activeWaveIndex {
            let anyRemaining = state.enemies.contains { $0.aiState != .defeated }
            if !anyRemaining {
                let completedWave = section.waves.indices.contains(activeIdx) ? section.waves[activeIdx] : nil
                if let completedWave {
                    state.completedWaveIDs.insert(completedWave.id)
                }
                state.activeWaveIndex = nil
                state.isCameraLocked = false

                let isFinalSection = state.sectionIndex >= (world.sections.count - 1)
                let allWavesCleared = section.waves.allSatisfy { state.completedWaveIDs.contains($0.id) }

                if (completedWave?.isFinalSurrenderWave == true) || (isFinalSection && allWavesCleared) {
                    state.showGoArrow = false
                    state.player.isRunning = false
                    state.player.vx = 0.0
                    state.player.vy = 0.0
                    state.player.moveState = .surrender
                    state.player.moveTimer = 0.0
                    state.player.moveDuration = 0.80
                    state.player.invulnerableTimer = 2.0
                    state.unlockedCheckpointPassword = "SUPERHOBO"
                    return
                } else {
                    state.showGoArrow = true
                }
            }
        }

        // Trigger next wave zone if reached
        if state.activeWaveIndex == nil {
            activateWaveIfTriggered(state: &state, section: section, events: &events)
        }

        // Smooth forward street scrolling when unlocked
        if !state.isCameraLocked {
            let desiredCamX = clamp(
                max(state.cameraX, state.player.x - 235.0),
                min: 0.0,
                max: maxCamX
            )
            state.cameraX += (desiredCamX - state.cameraX) * min(1.0, dt * 10.0)
            clampPlayerBounds(state: &state, section: section)
        } else {
            clampPlayerBounds(state: &state, section: section)
        }

        // Check section exit after all waves in Sections 1..3 are cleared
        let allWavesCleared = section.waves.allSatisfy { state.completedWaveIDs.contains($0.id) }
        let noLivingEnemies = !state.enemies.contains { $0.aiState != .defeated }
        if allWavesCleared && noLivingEnemies {
            let isFinalSection = state.sectionIndex >= (world.sections.count - 1)
            if isFinalSection {
                state.showGoArrow = false
                state.player.moveState = .surrender
                state.player.moveTimer = 0.0
                state.player.moveDuration = 0.80
                state.player.invulnerableTimer = 2.0
                state.unlockedCheckpointPassword = "SUPERHOBO"
            } else {
                state.showGoArrow = true
                if state.player.x >= section.worldLength - 68.0 {
                    let awardedPassword = (state.allCombosCheatActive ? section.superPasswordVariant : nil)
                        ?? section.checkpointPasswordAfterClear
                    state.unlockedCheckpointPassword = awardedPassword
                    state.player.hp = state.player.maxHP
                    state.player.vx = 0.0
                    state.player.vy = 0.0
                    state.player.isRunning = false
                    state.player.moveState = .idle
                    state.showGoArrow = false
                    state.screenMode = .checkpointCard
                    state.cutsceneBeatTimer = 0.0
                    events.append(.checkpointFanfare)
                }
            }
        }
    }

    private static func activateWaveIfTriggered(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        events: inout [HoboAudioEvent]
    ) {
        guard state.activeWaveIndex == nil else { return }
        let maxCamX = max(0.0, section.worldLength - HoboConstants.logicalWidth)

        for (idx, wave) in section.waves.enumerated() {
            if state.completedWaveIDs.contains(wave.id) {
                continue
            }
            if state.player.x >= wave.triggerX || state.cameraX >= wave.triggerX {
                state.activeWaveIndex = idx
                state.isCameraLocked = true
                state.showGoArrow = false

                let lockX = clamp(wave.lockCameraX, min: 0.0, max: maxCamX)
                state.cameraX = max(state.cameraX, lockX)
                clampPlayerBounds(state: &state, section: section)

                var spawnedBoss: HoboEnemyState?
                for spawnSpec in wave.spawns {
                    let eid = allocateID(state: &state)
                    var enemy = HoboEnemyAndPropAI.makeEnemyInstance(
                        spawn: spawnSpec,
                        difficulty: state.difficulty,
                        nextID: eid
                    )
                    // Support both world-space offsetX and viewport-relative offsetX seamlessly
                    if lockX > 100.0 && abs(enemy.x) <= 720.0 && enemy.x < lockX - 150.0 {
                        enemy.x += lockX
                    }
                    enemy.groundY = clamp(
                        enemy.groundY,
                        min: HoboConstants.groundMinY,
                        max: HoboConstants.groundMaxY
                    )
                    if enemy.archetype.isBoss {
                        spawnedBoss = enemy
                    }
                    if enemy.archetype == .bossCityDumpTruck {
                        events.append(.truckHorn)
                    }
                    state.enemies.append(enemy)
                }

                if wave.isFinalSurrenderWave {
                    events.append(.policeSiren)
                }
                if let boss = spawnedBoss {
                    state.targetHUD = HoboTargetHUDInfo(
                        archetype: boss.archetype,
                        hp: boss.hp,
                        maxHP: boss.maxHP,
                        expression: .furious,
                        displayTimer: 8.0
                    )
                }
                break
            }
        }
    }

    // MARK: - Death, Particles, HUD & Buffer Utilities

    private static func handlePlayerDeathSequence(
        state: inout HoboGameState,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        state.player.hp = 0.0
        if state.player.moveState != .headExplodeGameOver {
            state.player.moveState = .headExplodeGameOver
            state.player.moveTimer = 0.0
            state.player.moveDuration = 0.95
            state.player.vx = 0.0
            state.player.vy = 0.0
            state.player.vz = 0.0
            state.player.isRunning = false
            state.player.carryingProp = nil
            events.append(.gameOverPop)

            for k in -1...1 {
                spawnFXParticle(
                    state: &state,
                    kind: k == 0 ? .hitStarPow : .explosionFire,
                    x: state.player.x + Double(k) * 18.0,
                    y: state.player.groundY - 72.0,
                    vx: Double(k) * 42.0,
                    vy: -48.0,
                    scale: 1.25,
                    maxLifetime: 0.65,
                    label: k == 0 ? "POP!" : nil
                )
            }
            return
        }

        state.player.moveTimer += dt
        if state.player.moveTimer >= state.player.moveDuration {
            state.screenMode = .gameOver
        }
    }

    private static func updateParticles(state: inout HoboGameState, dt: Double) {
        guard !state.particles.isEmpty else { return }
        var kept: [HoboFXParticle] = []
        kept.reserveCapacity(state.particles.count)
        for var p in state.particles {
            p.x += p.vx * dt
            p.y += p.vy * dt
            p.lifetime += dt
            if p.lifetime < p.maxLifetime {
                kept.append(p)
            }
        }
        state.particles = kept
    }

    private static func updateTargetHUD(state: inout HoboGameState, dt: Double) {
        if let activeBoss = state.enemies.first(where: { $0.archetype.isBoss && $0.hp > 0.0 && $0.aiState != .defeated }) {
            let expr: HoboExpression = {
                switch activeBoss.aiState {
                case .disgustedStun: return .disgusted
                case .hurt, .knockdown: return .hurt
                case .truckHornTelegraph, .truckRamming: return .furious
                default: return .grumpy
                }
            }()
            if var currentHUD = state.targetHUD {
                currentHUD.displayTimer -= dt
                if currentHUD.archetype == activeBoss.archetype || currentHUD.displayTimer <= 0.0 {
                    state.targetHUD = HoboTargetHUDInfo(
                        archetype: activeBoss.archetype,
                        hp: activeBoss.hp,
                        maxHP: activeBoss.maxHP,
                        expression: expr,
                        displayTimer: 4.0
                    )
                } else {
                    state.targetHUD = currentHUD
                }
            } else {
                state.targetHUD = HoboTargetHUDInfo(
                    archetype: activeBoss.archetype,
                    hp: activeBoss.hp,
                    maxHP: activeBoss.maxHP,
                    expression: expr,
                    displayTimer: 4.0
                )
            }
        } else if var currentHUD = state.targetHUD {
            currentHUD.displayTimer -= dt
            state.targetHUD = currentHUD.displayTimer > 0.0 ? currentHUD : nil
        }
    }

    private static func pruneInputBuffer(player: inout HoboPlayerState, now: Double) {
        guard !player.inputBuffer.isEmpty else { return }
        if let newest = player.inputBuffer.last,
           (now - newest.timestamp) > HoboConstants.comboBufferWindow {
            player.inputBuffer.removeAll()
            return
        }
        // Keep up to the most recent 4 buffered inputs where consecutive presses are within comboBufferWindow
        var filtered: [HoboBufferedInput] = []
        for entry in player.inputBuffer.reversed() {
            if let next = filtered.first {
                if (next.timestamp - entry.timestamp) > HoboConstants.comboBufferWindow {
                    break
                }
            }
            filtered.insert(entry, at: 0)
            if filtered.count >= 4 {
                break
            }
        }
        player.inputBuffer = filtered
    }

    private static func appendInputToBuffer(
        button: HoboAttackButton,
        player: inout HoboPlayerState,
        now: Double
    ) {
        if let prev = player.inputBuffer.last,
           (now - prev.timestamp) > HoboConstants.comboBufferWindow {
            player.inputBuffer.removeAll()
        }
        player.inputBuffer.append(HoboBufferedInput(button: button, timestamp: now))
        if player.inputBuffer.count > 4 {
            player.inputBuffer.removeFirst(player.inputBuffer.count - 4)
        }
    }

    private static func matchUnlockedCombo(
        length: Int,
        buffer: [HoboBufferedInput],
        unlocked: Set<HoboComboID>
    ) -> HoboComboID? {
        guard buffer.count >= length else { return nil }
        let suffix = buffer.suffix(length).map(\.button)
        for combo in HoboComboID.allCases where combo.buttonSequence.count == length && unlocked.contains(combo) {
            if combo.buttonSequence == suffix {
                return combo
            }
        }
        return nil
    }

    private static func trailingSameButtonCount(
        _ button: HoboAttackButton,
        in buffer: [HoboBufferedInput]
    ) -> Int {
        var count = 0
        for item in buffer.reversed() {
            if item.button == button {
                count += 1
            } else {
                break
            }
        }
        return count
    }

    private static func canStartLocomotionAction(_ move: HoboMoveState) -> Bool {
        switch move {
        case .idle, .nosePickIdle, .walk, .run:
            return true
        default:
            return false
        }
    }

    private static func canChainOrCancelIntoAttack(_ move: HoboMoveState) -> Bool {
        switch move {
        case .idle, .nosePickIdle, .walk, .run,
             .pickup,
             .punch1, .punch2, .punch3,
             .kick1, .headbutt2:
            return true
        case .combo(let activeCombo):
            // 2-button Belch (AS) and Fart (SA) seamlessly extend into 3-button Vomit (ASA) and Poop Blast (SAS)!
            return activeCombo == .belchAS || activeCombo == .fartSA
        default:
            return false
        }
    }

    private static func findPickupableGroundPropIndex(state: HoboGameState) -> Int? {
        var bestIdx: Int?
        var bestDist = 30.0
        for idx in state.props.indices {
            let p = state.props[idx]
            guard !p.isBroken, !p.isThrown, p.zHeight <= 8.0 else { continue }
            let dx = abs(p.x - state.player.x)
            let dy = abs(p.groundY - state.player.groundY)
            guard dx <= 28.0, dy <= 20.0 else { continue }
            let dist = hypot(dx, dy)
            if dist < bestDist {
                bestDist = dist
                bestIdx = idx
            }
        }
        return bestIdx
    }

    private static func dropCarriedPropCleanlyIfNeeded(state: inout HoboGameState) {
        guard let kind = state.player.carryingProp else { return }
        state.player.carryingProp = nil
        let propID = allocateID(state: &state)
        state.props.append(HoboPropState(
            id: propID,
            kind: kind,
            x: state.player.x,
            groundY: state.player.groundY,
            zHeight: 0.0
        ))
    }

    private static func clampPlayerBounds(
        state: inout HoboGameState,
        section: HoboSectionBlueprint
    ) {
        let minX = max(20.0, state.cameraX + 20.0)
        let maxX = min(
            max(minX + 10.0, section.worldLength - 20.0),
            state.cameraX + HoboConstants.logicalWidth - 20.0
        )
        state.player.x = clamp(state.player.x, min: minX, max: maxX)
        state.player.groundY = clamp(
            state.player.groundY,
            min: HoboConstants.groundMinY,
            max: HoboConstants.groundMaxY
        )
    }

    private static func enemyHalfWidth(for archetype: HoboEnemyArchetype) -> Double {
        if archetype.isVehicle {
            return 84.0
        } else if archetype.isBoss {
            return 24.0
        } else {
            return 17.0
        }
    }

    private static func spawnFXParticle(
        state: inout HoboGameState,
        kind: HoboFXParticleKind,
        x: Double,
        y: Double,
        vx: Double = 0.0,
        vy: Double = 0.0,
        scale: Double = 1.0,
        maxLifetime: Double = 0.45,
        label: String? = nil
    ) {
        let pid = allocateID(state: &state)
        state.particles.append(HoboFXParticle(
            id: pid,
            kind: kind,
            x: x,
            y: y,
            vx: vx,
            vy: vy,
            scale: scale,
            maxLifetime: maxLifetime,
            label: label
        ))
    }

    private static func allocateID(state: inout HoboGameState) -> Int {
        let current = state.nextEntityID
        state.nextEntityID &+= 1
        return current
    }

    private static func baselineCombos(forSectionIndex index: Int) -> Set<HoboComboID> {
        switch index {
        case ..<1:
            return []
        case 1:
            return [.spitAAS, .snotSSA]
        case 2:
            return [.spitAAS, .snotSSA, .belchAS, .fartSA]
        default:
            return Set(HoboComboID.allCases)
        }
    }

    private static func baselineKills(forSectionIndex index: Int) -> Int {
        switch index {
        case ..<1:
            return 0
        case 1:
            return 7
        case 2:
            return 18
        default:
            return 30
        }
    }

    private static func resolveHoveredRect(
        screenMode: HoboScreenMode,
        hoverPoint: CGPoint?
    ) -> CGRect? {
        guard let pt = hoverPoint else { return nil }
        if HoboUIRectLayout.hudMuteButton.contains(pt) {
            return HoboUIRectLayout.hudMuteButton
        }

        let candidates: [CGRect]
        switch screenMode {
        case .title:
            candidates = [HoboUIRectLayout.titlePlayButton, HoboUIRectLayout.titleCreditsButton]
        case .credits:
            candidates = [HoboUIRectLayout.creditsBackButton]
        case .difficultySelect:
            candidates = [
                HoboUIRectLayout.diffEasyButton,
                HoboUIRectLayout.diffNormalButton,
                HoboUIRectLayout.diffHardButton,
                HoboUIRectLayout.passwordInputBox,
                HoboUIRectLayout.passwordGoButton,
                HoboUIRectLayout.diffBackButton
            ]
        case .introCutscene, .endingCutscene:
            candidates = [HoboUIRectLayout.cutsceneSkipButton]
        case .pausedCombos:
            candidates = [HoboUIRectLayout.pauseResumeButton, HoboUIRectLayout.pauseMenuButton]
        case .checkpointCard:
            candidates = [HoboUIRectLayout.checkpointContinueButton]
        case .congratsSuperhobo:
            candidates = [HoboUIRectLayout.checkpointContinueButton, HoboUIRectLayout.creditsBackButton]
        case .gameOver:
            candidates = [HoboUIRectLayout.gameOverRetryButton, HoboUIRectLayout.gameOverMenuButton]
        case .playing:
            candidates = []
        }

        return candidates.first { $0.contains(pt) }
    }

    private static func clampIndex(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(0, index), count - 1)
    }

    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        if value < lower { return lower }
        if value > upper { return upper }
        return value
    }
}
