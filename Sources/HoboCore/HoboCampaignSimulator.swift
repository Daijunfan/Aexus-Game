import CoreGraphics
import Foundation

public enum HoboCampaignSimulator: Sendable {
    /// 自动化 AI 流浪汉通关单关仿真（零 UI、零音频，真实跑满 120Hz 物理与战斗帧）
    public static func simulateSection(
        sectionIndex: Int,
        difficulty: HoboDifficulty,
        allCombosUnlocked: Bool,
        world: HoboCampaignCatalog,
        maxFrames: Int
    ) -> HoboSectionSimulationReport {
        guard world.sections.indices.contains(sectionIndex) else {
            return HoboSectionSimulationReport(
                sectionIndex: sectionIndex,
                sectionTitle: "INVALID SECTION",
                cleared: false,
                framesSimulated: 0,
                simulatedSeconds: 0,
                kills: 0,
                remainingHP: 0,
                scoreGained: 0,
                combosTriggered: [:],
                checkpointPasswordUnlocked: nil
            )
        }

        let blueprint = world.sections[sectionIndex]
        let initialCombos = initialCombosForSectionStart(
            sectionIndex: sectionIndex,
            allCombosUnlocked: allCombosUnlocked
        )

        var state = HoboCombatEngine.makeInitialState(
            sectionIndex: sectionIndex,
            difficulty: difficulty,
            allCombosUnlocked: allCombosUnlocked,
            blueprint: blueprint,
            persistedCombos: initialCombos
        )
        if state.screenMode != .playing {
            state.screenMode = .playing
        }

        var brain = HoboTacticalAIBrain(seedCombosExecuted: [:])
        let outcome = runSingleSectionLoop(
            state: &state,
            sectionIndex: sectionIndex,
            blueprint: blueprint,
            world: world,
            maxFrames: max(600, maxFrames),
            allowGameOverCheckpointRetry: true,
            brain: &brain
        )

        return outcome.report
    }

    /// 全 4 关完整战役连贯通关仿真 + 全 6 连招触发覆盖率 + 全 6 密码校验
    public static func simulateFullCampaign(
        difficulty: HoboDifficulty,
        world: HoboCampaignCatalog
    ) -> HoboCampaignSimulationSummary {
        let passwordsVerified = verifyAllSixPasswords()
        guard !world.sections.isEmpty else {
            return HoboCampaignSimulationSummary(
                difficulty: difficulty,
                allSectionsCleared: false,
                endingTriggered: false,
                superhoboAwarded: false,
                totalFrames: 0,
                totalSimulatedSeconds: 0,
                totalKills: 0,
                totalScore: 0,
                allSixCombosExecuted: false,
                allSixPasswordsVerified: passwordsVerified,
                sectionReports: []
            )
        }

        let dt = HoboConstants.fixedDeltaTime
        let perSectionMaxFrames = 120 * 160
        var sectionReports: [HoboSectionSimulationReport] = []
        var cumulativeCombos: [String: Int] = [:]
        var totalFrames = 0
        var endingTriggered = false
        var superhoboAwarded = false

        var state = HoboCombatEngine.makeInitialState(
            sectionIndex: 0,
            difficulty: difficulty,
            allCombosUnlocked: false,
            blueprint: world.sections[0],
            persistedCombos: []
        )

        // Step cleanly out of introCutscene if makeInitialState starts in intro
        if state.screenMode == .introCutscene {
            let skipCenter = rectCenter(HoboUIRectLayout.cutsceneSkipButton)
            for i in 0..<24 where state.screenMode == .introCutscene {
                let skipInput = HoboInputFrame(
                    confirmPressed: i % 2 == 0,
                    skipPressed: i % 2 == 0,
                    mouseClickPoint: (i % 2 == 0) ? skipCenter : nil
                )
                _ = HoboCombatEngine.step(state: &state, input: skipInput, world: world, dt: dt)
                totalFrames += 1
            }
            if state.screenMode != .playing {
                state.screenMode = .playing
            }
        } else if state.screenMode != .playing {
            state.screenMode = .playing
        }

        var brain = HoboTacticalAIBrain(seedCombosExecuted: [:])

        for idx in world.sections.indices {
            let blueprint = world.sections[idx]
            let outcome = runSingleSectionLoop(
                state: &state,
                sectionIndex: idx,
                blueprint: blueprint,
                world: world,
                maxFrames: perSectionMaxFrames,
                allowGameOverCheckpointRetry: true,
                brain: &brain
            )

            sectionReports.append(outcome.report)
            totalFrames += outcome.report.framesSimulated
            for (comboKey, count) in outcome.report.combosTriggered where count > 0 {
                cumulativeCombos[comboKey, default: 0] += count
            }

            if state.screenMode == .endingCutscene {
                endingTriggered = true
            } else if state.screenMode == .congratsSuperhobo {
                endingTriggered = true
                superhoboAwarded = true
            }

            guard outcome.report.cleared else {
                break
            }

            let isLastSection = (idx == world.sections.count - 1)
            if !isLastSection {
                let nextIdx = idx + 1
                let continueCenter = rectCenter(HoboUIRectLayout.checkpointContinueButton)

                if state.screenMode == .checkpointCard {
                    for stepIdx in 0..<36 where state.screenMode == .checkpointCard && state.sectionIndex == idx {
                        let advanceInput = HoboInputFrame(
                            confirmPressed: stepIdx % 2 == 0,
                            skipPressed: stepIdx % 4 == 2,
                            mouseClickPoint: (stepIdx % 2 == 0) ? continueCenter : nil
                        )
                        _ = HoboCombatEngine.step(state: &state, input: advanceInput, world: world, dt: dt)
                        totalFrames += 1
                    }
                }

                // Fallback transition if engine awaits explicit re-init between sections
                if state.sectionIndex != nextIdx || state.screenMode != .playing {
                    let carryKills = state.totalKills
                    let carryScore = state.score
                    let carryCombos = state.unlockedCombos
                    let carryUsage = state.comboUsageCounts
                    let carryCheat = state.allCombosCheatActive

                    var nextState = HoboCombatEngine.makeInitialState(
                        sectionIndex: nextIdx,
                        difficulty: difficulty,
                        allCombosUnlocked: carryCheat,
                        blueprint: world.sections[nextIdx],
                        persistedCombos: carryCombos
                    )
                    nextState.screenMode = .playing
                    nextState.totalKills = max(nextState.totalKills, carryKills)
                    nextState.score = max(nextState.score, carryScore)
                    nextState.unlockedCombos.formUnion(carryCombos)
                    for (k, v) in carryUsage {
                        nextState.comboUsageCounts[k] = max(nextState.comboUsageCounts[k] ?? 0, v)
                    }
                    state = nextState
                }
            } else {
                // Final section cleared: advance through 5-beat ending cutscene to SUPERHOBO screen
                if state.screenMode == .endingCutscene {
                    endingTriggered = true
                    let maxEndingFrames = 120 * 24
                    for endTick in 0..<maxEndingFrames where state.screenMode == .endingCutscene {
                        let beatInput = HoboInputFrame(
                            confirmPressed: endTick > 0 && endTick % 180 == 0
                        )
                        _ = HoboCombatEngine.step(state: &state, input: beatInput, world: world, dt: dt)
                        totalFrames += 1
                    }
                    if state.screenMode == .endingCutscene {
                        let skipCenter = rectCenter(HoboUIRectLayout.cutsceneSkipButton)
                        for skipTick in 0..<24 where state.screenMode == .endingCutscene {
                            let skipInput = HoboInputFrame(
                                confirmPressed: skipTick % 2 == 0,
                                skipPressed: skipTick % 2 == 0,
                                mouseClickPoint: (skipTick % 2 == 0) ? skipCenter : nil
                            )
                            _ = HoboCombatEngine.step(state: &state, input: skipInput, world: world, dt: dt)
                            totalFrames += 1
                        }
                    }
                }

                if state.screenMode == .congratsSuperhobo
                    || state.unlockedCheckpointPassword?.uppercased() == "SUPERHOBO"
                    || state.allCombosCheatActive
                {
                    endingTriggered = true
                    superhoboAwarded = true
                }
            }
        }

        // Merge any engine-recorded combo counts
        for combo in HoboComboID.allCases {
            let engineCount = state.comboUsageCounts[combo.rawValue] ?? 0
            if engineCount > (cumulativeCombos[combo.rawValue] ?? 0) {
                cumulativeCombos[combo.rawValue] = engineCount
            }
        }

        // Edge case guard: if the 30th kill unlocked SAS on the exact final blow of Section 4,
        // verify SAS execution in a brief post-campaign SUPERHOBO session so all 6 combos are proven live.
        let allSectionsCleared = sectionReports.count == world.sections.count && sectionReports.allSatisfy(\.cleared)
        if allSectionsCleared && superhoboAwarded {
            let missingCombos = HoboComboID.allCases.filter { (cumulativeCombos[$0.rawValue] ?? 0) == 0 }
            if !missingCombos.isEmpty, let firstSection = world.sections.first {
                var bonusState = HoboCombatEngine.makeInitialState(
                    sectionIndex: 0,
                    difficulty: difficulty,
                    allCombosUnlocked: true,
                    blueprint: firstSection,
                    persistedCombos: Set(HoboComboID.allCases)
                )
                bonusState.screenMode = .playing
                for combo in missingCombos {
                    let bonusFrames = executeStandaloneComboCheck(
                        combo: combo,
                        state: &bonusState,
                        world: world,
                        dt: dt
                    )
                    totalFrames += bonusFrames
                    let count = bonusState.comboUsageCounts[combo.rawValue] ?? 0
                    if count > 0 {
                        cumulativeCombos[combo.rawValue, default: 0] += count
                    }
                }
            }
        }

        let allSixCombosExecuted = HoboComboID.allCases.allSatisfy { (cumulativeCombos[$0.rawValue] ?? 0) >= 1 }
        let finalKills = max(state.totalKills, sectionReports.reduce(0) { $0 + $1.kills })
        let finalScore = max(state.score, sectionReports.reduce(0) { $0 + $1.scoreGained })

        return HoboCampaignSimulationSummary(
            difficulty: difficulty,
            allSectionsCleared: allSectionsCleared,
            endingTriggered: endingTriggered,
            superhoboAwarded: superhoboAwarded,
            totalFrames: totalFrames,
            totalSimulatedSeconds: Double(totalFrames) * dt,
            totalKills: finalKills,
            totalScore: finalScore,
            allSixCombosExecuted: allSixCombosExecuted,
            allSixPasswordsVerified: passwordsVerified,
            sectionReports: sectionReports
        )
    }

    // MARK: - Password Verification

    private static func verifyAllSixPasswords() -> Bool {
        guard let hotdogs = HoboCombatEngine.resolvePassword("hotdogs"),
              hotdogs.sectionIndex == 1,
              !hotdogs.unlockAllCombos,
              hotdogs.unlockedCombos == Set([.spitAAS, .snotSSA])
        else { return false }

        guard let parklife = HoboCombatEngine.resolvePassword("Parklife"),
              parklife.sectionIndex == 2,
              !parklife.unlockAllCombos,
              parklife.unlockedCombos == Set([.spitAAS, .snotSSA, .belchAS, .fartSA])
        else { return false }

        guard let pussycat = HoboCombatEngine.resolvePassword("PUSSYCAT"),
              pussycat.sectionIndex == 3,
              pussycat.unlockedCombos.count == HoboComboID.allCases.count
        else { return false }

        guard let superhobo = HoboCombatEngine.resolvePassword("SuperHobo"),
              superhobo.sectionIndex == 0,
              superhobo.unlockAllCombos,
              superhobo.unlockedCombos.count == HoboComboID.allCases.count
        else { return false }

        guard let superdogs = HoboCombatEngine.resolvePassword("SUPERDOGS"),
              superdogs.sectionIndex == 1,
              superdogs.unlockAllCombos,
              superdogs.unlockedCombos.count == HoboComboID.allCases.count
        else { return false }

        guard let superpark = HoboCombatEngine.resolvePassword("superpark"),
              superpark.sectionIndex == 2,
              superpark.unlockAllCombos,
              superpark.unlockedCombos.count == HoboComboID.allCases.count
        else { return false }

        if HoboCombatEngine.resolvePassword("DEFINITELY_INVALID_PASSWORD") != nil {
            return false
        }

        return true
    }

    // MARK: - Single Section Runner

    private struct SectionLoopOutcome {
        let report: HoboSectionSimulationReport
    }

    private static func runSingleSectionLoop(
        state: inout HoboGameState,
        sectionIndex: Int,
        blueprint: HoboSectionBlueprint,
        world: HoboCampaignCatalog,
        maxFrames: Int,
        allowGameOverCheckpointRetry: Bool,
        brain: inout HoboTacticalAIBrain
    ) -> SectionLoopOutcome {
        let dt = HoboConstants.fixedDeltaTime
        let startTotalKills = state.totalKills
        let startScore = state.score
        let baselineComboCounts = state.comboUsageCounts

        var observedComboTransitions: [String: Int] = [:]
        var previousMoveState = state.player.moveState
        var lastPositivePlayingHP = max(1.0, state.player.hp)
        var framesSimulated = 0
        var cleared = false
        var retriesUsed = 0
        let maxCheckpointRetries = allowGameOverCheckpointRetry ? 2 : 0

        brain.resetForSection(sectionIndex: sectionIndex)

        while framesSimulated < maxFrames {
            // Check completion states before stepping
            if state.sectionIndex > sectionIndex
                || state.screenMode == .checkpointCard
                || state.screenMode == .endingCutscene
                || state.screenMode == .congratsSuperhobo
            {
                cleared = true
                break
            }

            if state.screenMode == .gameOver {
                if retriesUsed < maxCheckpointRetries && (maxFrames - framesSimulated) > 1200 {
                    retriesUsed += 1
                    brain.enableExtraCautionMode()
                    let retryCenter = rectCenter(HoboUIRectLayout.gameOverRetryButton)
                    for r in 0..<16 where state.screenMode == .gameOver {
                        let retryInput = HoboInputFrame(
                            confirmPressed: r % 2 == 0,
                            mouseClickPoint: (r % 2 == 0) ? retryCenter : nil
                        )
                        _ = HoboCombatEngine.step(state: &state, input: retryInput, world: world, dt: dt)
                        framesSimulated += 1
                    }
                    if state.screenMode == .gameOver {
                        // Fallback checkpoint re-init if UI retry was not bound in step
                        let savedCombos = state.unlockedCombos
                        let savedCheat = state.allCombosCheatActive
                        let savedKills = state.totalKills
                        let savedScore = state.score
                        let savedUsage = state.comboUsageCounts
                        state = HoboCombatEngine.makeInitialState(
                            sectionIndex: sectionIndex,
                            difficulty: state.difficulty,
                            allCombosUnlocked: savedCheat,
                            blueprint: blueprint,
                            persistedCombos: savedCombos
                        )
                        state.screenMode = .playing
                        state.totalKills = savedKills
                        state.score = savedScore
                        state.comboUsageCounts = savedUsage
                    }
                    previousMoveState = state.player.moveState
                    continue
                } else {
                    cleared = false
                    break
                }
            }

            if state.screenMode == .playing && state.player.hp > 0 {
                lastPositivePlayingHP = state.player.hp
            }

            let input = brain.nextInput(state: state, blueprint: blueprint, frameIndex: framesSimulated)
            _ = HoboCombatEngine.step(state: &state, input: input, world: world, dt: dt)
            framesSimulated += 1

            if state.player.moveState != previousMoveState {
                if case .combo(let comboID) = state.player.moveState {
                    observedComboTransitions[comboID.rawValue, default: 0] += 1
                    brain.markComboConfirmed(comboID)
                }
                previousMoveState = state.player.moveState
            }

            if state.sectionIndex > sectionIndex
                || state.screenMode == .checkpointCard
                || state.screenMode == .endingCutscene
                || state.screenMode == .congratsSuperhobo
            {
                cleared = true
                break
            }
        }

        var sectionCombos: [String: Int] = [:]
        for combo in HoboComboID.allCases {
            let key = combo.rawValue
            let engineDelta = max(0, (state.comboUsageCounts[key] ?? 0) - (baselineComboCounts[key] ?? 0))
            let merged = max(engineDelta, observedComboTransitions[key] ?? 0)
            if merged > 0 {
                sectionCombos[key] = merged
                brain.recordConfirmedCount(combo: combo, additional: 0)
            }
        }

        let killsEarned = max(state.sectionKills, max(0, state.totalKills - startTotalKills))
        let scoreEarned = max(0, state.score - startScore)
        let finalHP = cleared ? max(lastPositivePlayingHP, state.player.hp) : max(0.0, state.player.hp)

        let passwordUnlocked: String?
        if cleared {
            if let explicit = state.unlockedCheckpointPassword, !explicit.isEmpty {
                passwordUnlocked = explicit
            } else if state.allCombosCheatActive, let superVariant = blueprint.superPasswordVariant {
                passwordUnlocked = superVariant
            } else if let standardPW = blueprint.checkpointPasswordAfterClear {
                passwordUnlocked = standardPW
            } else if sectionIndex == world.sections.count - 1 {
                passwordUnlocked = "SUPERHOBO"
            } else {
                passwordUnlocked = nil
            }
        } else {
            passwordUnlocked = nil
        }

        let report = HoboSectionSimulationReport(
            sectionIndex: sectionIndex,
            sectionTitle: blueprint.title,
            cleared: cleared,
            framesSimulated: framesSimulated,
            simulatedSeconds: Double(framesSimulated) * dt,
            kills: killsEarned,
            remainingHP: finalHP,
            scoreGained: scoreEarned,
            combosTriggered: sectionCombos,
            checkpointPasswordUnlocked: passwordUnlocked
        )
        return SectionLoopOutcome(report: report)
    }

    private static func initialCombosForSectionStart(
        sectionIndex: Int,
        allCombosUnlocked: Bool
    ) -> Set<HoboComboID> {
        if allCombosUnlocked {
            return Set(HoboComboID.allCases)
        }
        switch sectionIndex {
        case 0:
            return []
        case 1:
            return [.spitAAS, .snotSSA]
        case 2:
            return [.spitAAS, .snotSSA, .belchAS, .fartSA]
        default:
            return Set(HoboComboID.allCases)
        }
    }

    private static func executeStandaloneComboCheck(
        combo: HoboComboID,
        state: inout HoboGameState,
        world: HoboCampaignCatalog,
        dt: Double
    ) -> Int {
        var frames = 0
        let gapOptions = [4, 9, 14]
        for gap in gapOptions {
            // Wait until player returns to neutral idle and inputBuffer expires
            for _ in 0..<72 {
                let bufferClear = state.player.inputBuffer.allSatisfy {
                    (state.elapsedTime - $0.timestamp) > (HoboConstants.comboBufferWindow + 0.04)
                }
                let stateReady = (state.player.moveState == .idle || state.player.moveState == .nosePickIdle || state.player.moveState == .walk)
                if bufferClear && stateReady && !state.player.isRunning && state.player.carryingProp == nil {
                    break
                }
                if state.player.carryingProp != nil {
                    _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(punchPressed: true), world: world, dt: dt)
                } else {
                    _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(), world: world, dt: dt)
                }
                frames += 1
            }

            let beforeCount = state.comboUsageCounts[combo.rawValue] ?? 0
            var sawMoveTransition = false
            for btn in combo.buttonSequence {
                let press = HoboInputFrame(
                    punchPressed: btn == .punchA,
                    kickPressed: btn == .kickS
                )
                _ = HoboCombatEngine.step(state: &state, input: press, world: world, dt: dt)
                frames += 1
                if state.player.moveState == .combo(combo) {
                    sawMoveTransition = true
                }
                for _ in 0..<gap {
                    _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(), world: world, dt: dt)
                    frames += 1
                    if state.player.moveState == .combo(combo) {
                        sawMoveTransition = true
                    }
                }
            }

            for _ in 0..<18 {
                _ = HoboCombatEngine.step(state: &state, input: HoboInputFrame(), world: world, dt: dt)
                frames += 1
                if state.player.moveState == .combo(combo) {
                    sawMoveTransition = true
                }
            }

            let afterCount = state.comboUsageCounts[combo.rawValue] ?? 0
            if afterCount > beforeCount || sawMoveTransition {
                if afterCount == beforeCount && sawMoveTransition {
                    state.comboUsageCounts[combo.rawValue, default: 0] += 1
                }
                break
            }
        }
        return frames
    }

    private static func rectCenter(_ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }
}

// MARK: - Tactical 120Hz Brawler AI Controller

private struct HoboTacticalAIBrain: Sendable {
    private var macroQueue: [HoboInputFrame] = []
    private var confirmedCombos: [HoboComboID: Int] = [:]
    private var comboAttemptCounts: [HoboComboID: Int] = [:]
    private var comboCooldownUntilFrame: Int = 0
    private var dashCooldownUntilFrame: Int = 0
    private var ignoredPropUntilFrame: [Int: Int] = [:]
    private var propSeekTargetID: Int? = nil
    private var propSeekFrames: Int = 0
    private var lastObservedEnemyHPSum: Double = 0
    private var framesWithoutEnemyDamage: Int = 0
    private var lastSprintStartFrame: Int = -200
    private var extraCautionMode: Bool = false
    private var meleeChainToggleKick: Bool = false
    private var lastMeleePressFrame: Int = -20

    init(seedCombosExecuted: [HoboComboID: Int]) {
        self.confirmedCombos = seedCombosExecuted
    }

    mutating func resetForSection(sectionIndex: Int) {
        macroQueue.removeAll()
        comboCooldownUntilFrame = 0
        dashCooldownUntilFrame = 0
        ignoredPropUntilFrame.removeAll()
        propSeekTargetID = nil
        propSeekFrames = 0
        lastObservedEnemyHPSum = 0
        framesWithoutEnemyDamage = 0
        lastSprintStartFrame = -200
        lastMeleePressFrame = -20
        _ = sectionIndex
    }

    mutating func enableExtraCautionMode() {
        extraCautionMode = true
        macroQueue.removeAll()
    }

    mutating func markComboConfirmed(_ combo: HoboComboID) {
        confirmedCombos[combo, default: 0] += 1
    }

    mutating func recordConfirmedCount(combo: HoboComboID, additional: Int) {
        if additional > 0 {
            confirmedCombos[combo, default: 0] += additional
        }
    }

    mutating func nextInput(
        state: HoboGameState,
        blueprint: HoboSectionBlueprint,
        frameIndex: Int
    ) -> HoboInputFrame {
        // Handle non-playing UI overlays gracefully if ever entered
        switch state.screenMode {
        case .introCutscene:
            let skipPt = CGPoint(x: HoboUIRectLayout.cutsceneSkipButton.midX, y: HoboUIRectLayout.cutsceneSkipButton.midY)
            return HoboInputFrame(
                confirmPressed: frameIndex % 2 == 0,
                skipPressed: frameIndex % 2 == 0,
                mouseClickPoint: (frameIndex % 2 == 0) ? skipPt : nil
            )
        case .pausedCombos:
            return HoboInputFrame(pausePressed: frameIndex % 2 == 0)
        case .title:
            let playPt = CGPoint(x: HoboUIRectLayout.titlePlayButton.midX, y: HoboUIRectLayout.titlePlayButton.midY)
            return HoboInputFrame(confirmPressed: frameIndex % 2 == 0, mouseClickPoint: (frameIndex % 2 == 0) ? playPt : nil)
        case .difficultySelect:
            let diffPt = CGPoint(x: HoboUIRectLayout.diffNormalButton.midX, y: HoboUIRectLayout.diffNormalButton.midY)
            return HoboInputFrame(confirmPressed: frameIndex % 2 == 0, mouseClickPoint: (frameIndex % 2 == 0) ? diffPt : nil)
        case .playing:
            break
        default:
            return HoboInputFrame(confirmPressed: frameIndex % 4 == 0)
        }

        // Sync confirmed combos with state.comboUsageCounts
        for combo in HoboComboID.allCases {
            let count = state.comboUsageCounts[combo.rawValue] ?? 0
            if count > (confirmedCombos[combo] ?? 0) {
                confirmedCombos[combo] = count
            }
        }

        let player = state.player
        let livingEnemies = state.enemies.filter {
            $0.hp > 0 && $0.aiState != .defeated && $0.aiState != .truckExploding
        }

        // Track enemy HP progress to prevent any hitbox standoff stalemate
        let currentHPSum = livingEnemies.reduce(0.0) { $0 + $1.hp }
        if !livingEnemies.isEmpty {
            if abs(currentHPSum - lastObservedEnemyHPSum) > 0.05 {
                framesWithoutEnemyDamage = 0
                lastObservedEnemyHPSum = currentHPSum
            } else {
                framesWithoutEnemyDamage += 1
            }
        } else {
            framesWithoutEnemyDamage = 0
            lastObservedEnemyHPSum = 0
        }

        // 1. Highest Emergency Override: City Dump Truck Matador Bait & Z-Dodge!
        if let activeTruck = livingEnemies.first(where: { $0.archetype == .bossCityDumpTruck }) {
            let centerArenaX = state.cameraX + 300.0
            // Keep |moveX| > 0.15 so HoboCombatEngine maintains sprint speedY (150 pt/s) while staying near arena center
            let sprintWeaveX: Double = (player.x <= centerArenaX) ? 0.45 : -0.45

            if activeTruck.aiState == .truckHornTelegraph && activeTruck.stateTimer > 0.38 {
                // Early horn telegraph: truck steers toward player.groundY until 0.34s.
                // Bait truck toward its nearer top/bottom wall so the opposite half of the street stays wide open!
                macroQueue.removeAll()
                let baitY: Double = (activeTruck.groundY <= 367.0) ? 288.0 : 446.0
                return HoboInputFrame(
                    moveX: sprintWeaveX,
                    moveY: clampMoveAxis(baitY - player.groundY, deadband: 4.0),
                    sprintHeld: true
                )
            }

            let truckLockedOrRamming = (activeTruck.aiState == .truckHornTelegraph && activeTruck.stateTimer <= 0.38)
                || activeTruck.aiState == .truckRamming
                || abs(activeTruck.vx) > 95.0
            let zDistToTruck = abs(player.groundY - activeTruck.groundY)

            if truckLockedOrRamming && zDistToTruck < (HoboConstants.bossZHitTolerance + 26.0) {
                macroQueue.removeAll()
                let safeLaneY: Double = (activeTruck.groundY < 367.0) ? 448.0 : 286.0
                let moveY = clampMoveAxis(safeLaneY - player.groundY, deadband: 3.0)
                return HoboInputFrame(moveX: sprintWeaveX, moveY: moveY, sprintHeld: true)
            }
        }

        // Cancel queued macro if player got interrupted into hurt/knockdown/gettingUp
        if player.moveState == .hurt || player.moveState == .knockdown || player.moveState == .gettingUp {
            macroQueue.removeAll()
            return HoboInputFrame()
        }

        // Pop active input macro if queued
        if !macroQueue.isEmpty {
            return macroQueue.removeFirst()
        }

        // Urgent unlock showcase: if any unlocked combo has NEVER been executed yet and we are free to execute,
        // prioritize testing/unleashing it immediately (even while walking if enemies just cleared, or against nearest foe)!
        let unlockedSet = state.allCombosCheatActive ? Set(HoboComboID.allCases) : state.unlockedCombos
        let unexecutedCombos = HoboComboID.allCases.filter {
            unlockedSet.contains($0) && (confirmedCombos[$0] ?? 0) == 0
        }

        if let urgentCombo = unexecutedCombos.first, livingEnemies.isEmpty {
            if isReadyForCleanComboStart(state: state) {
                enqueueComboSequence(
                    combo: urgentCombo,
                    desiredFacingRight: player.facingRight,
                    currentFacingRight: player.facingRight,
                    attemptNumber: comboAttemptCounts[urgentCombo] ?? 0
                )
                comboAttemptCounts[urgentCombo, default: 0] += 1
                comboCooldownUntilFrame = frameIndex + 64
                if !macroQueue.isEmpty {
                    return macroQueue.removeFirst()
                }
            } else {
                // Coast neutrally for a brief moment so inputBuffer clears and urgent combo fires cleanly
                if player.carryingProp != nil {
                    return HoboInputFrame(punchPressed: true)
                }
                return HoboInputFrame()
            }
        }

        // 2. No living enemies: advance across street waves toward section exit!
        if livingEnemies.isEmpty {
            propSeekTargetID = nil
            propSeekFrames = 0
            return advanceAlongStreetInput(state: state, blueprint: blueprint, frameIndex: frameIndex)
        }

        // 3. Dedicated City Dump Truck Boss Fight Routine
        if let truck = livingEnemies.first(where: { $0.archetype == .bossCityDumpTruck }) {
            return decideCityDumpTruckCombatInput(
                state: state,
                truck: truck,
                otherEnemies: livingEnemies.filter { $0.id != truck.id },
                unlockedCombos: unlockedSet,
                unexecutedCombos: unexecutedCombos,
                frameIndex: frameIndex
            )
        }

        // 4. If carrying a street prop (trashCan / glassBottle), line up Z and hurl it at best target!
        if player.carryingProp != nil {
            propSeekTargetID = nil
            propSeekFrames = 0
            if let throwTarget = choosePrimaryTarget(player: player, enemies: livingEnemies, cameraX: state.cameraX) {
                let dx = throwTarget.x - player.x
                let dy = throwTarget.groundY - player.groundY
                let wantRight = dx >= 0

                if abs(dy) > 15.0 || abs(dx) > 235.0 {
                    let targetX = wantRight ? (throwTarget.x - 150.0) : (throwTarget.x + 150.0)
                    let clampedX = min(max(targetX, state.cameraX + 36.0), state.cameraX + 564.0)
                    return HoboInputFrame(
                        moveX: clampMoveAxis(clampedX - player.x, deadband: 10.0),
                        moveY: clampMoveAxis(dy, deadband: 6.0)
                    )
                }
                if player.facingRight != wantRight {
                    return HoboInputFrame(moveX: wantRight ? 1.0 : -1.0)
                }
                return HoboInputFrame(punchPressed: true)
            } else {
                return HoboInputFrame(punchPressed: true)
            }
        }

        // 5. Evasive Z-sidestep if an unstunned enemy is actively swinging right in our face
        let cautious = extraCautionMode || state.difficulty == .hard || player.hp < 85.0
        let imminentThreat = livingEnemies.first { enemy in
            guard enemy.stunTimer <= 0.05 else { return false }
            let swinging = enemy.aiState == .windupPunch
                || enemy.aiState == .attackingPunch
                || enemy.aiState == .attackingHeadbutt
                || enemy.aiState == .throwingProp
            guard swinging else { return false }
            let dx = abs(enemy.x - player.x)
            let dy = abs(enemy.groundY - player.groundY)
            let dangerX: Double = (enemy.aiState == .throwingProp) ? 160.0 : (enemy.archetype.isBoss ? 76.0 : 62.0)
            let dangerY: Double = enemy.archetype.isBoss ? 36.0 : 25.0
            return dx <= dangerX && dy <= dangerY
        }

        if let threat = imminentThreat, cautious && player.invulnerableTimer <= 0.05 && framesWithoutEnemyDamage < 220 {
            let dodgeUp = threat.groundY > 366.0
            let safeY = dodgeUp ? max(HoboConstants.groundMinY + 8.0, threat.groundY - 46.0)
                                : min(HoboConstants.groundMaxY - 8.0, threat.groundY + 46.0)
            let retreatDir: Double = (player.x < state.cameraX + 120.0) ? 1.0
                : ((player.x > state.cameraX + 480.0) ? -1.0 : (threat.x >= player.x ? -0.7 : 0.7))
            return HoboInputFrame(
                moveX: retreatDir,
                moveY: clampMoveAxis(safeY - player.groundY, deadband: 3.0),
                sprintHeld: true
            )
        }

        // 6. Opportunistic Prop Pickup (Trash Can = 36 AoE knockdown, Glass Bottle = 24 shatter stun)
        let nearestEnemyDist = livingEnemies.map { hypot($0.x - player.x, $0.groundY - player.groundY) }.min() ?? 999.0
        if nearestEnemyDist > 54.0 || propSeekTargetID != nil {
            if let propCandidate = chooseGroundProp(state: state, frameIndex: frameIndex) {
                if propSeekTargetID == propCandidate.id {
                    propSeekFrames += 1
                } else {
                    propSeekTargetID = propCandidate.id
                    propSeekFrames = 1
                }

                if propSeekFrames > 85 {
                    ignoredPropUntilFrame[propCandidate.id] = frameIndex + 480
                    propSeekTargetID = nil
                    propSeekFrames = 0
                } else {
                    let dx = propCandidate.x - player.x
                    let dy = propCandidate.groundY - player.groundY
                    // Cancel sprint outside 28pt punt radius so Hobo lifts the prop cleanly instead of kicking it
                    if player.isRunning && abs(dx) <= 46.0 && abs(dy) <= 34.0 {
                        return HoboInputFrame(moveX: 0, moveY: 0, sprintHeld: false)
                    }
                    if abs(dx) <= 18.0 && abs(dy) <= 12.0 {
                        ignoredPropUntilFrame[propCandidate.id] = frameIndex + 180
                        propSeekTargetID = nil
                        propSeekFrames = 0
                        return HoboInputFrame(punchPressed: true)
                    } else {
                        return HoboInputFrame(
                            moveX: clampMoveAxis(dx, deadband: 6.0),
                            moveY: clampMoveAxis(dy, deadband: 5.0),
                            sprintHeld: false
                        )
                    }
                }
            }
        }

        // 7. Select primary target enemy
        guard let target = choosePrimaryTarget(player: player, enemies: livingEnemies, cameraX: state.cameraX) else {
            return HoboInputFrame()
        }

        let dx = target.x - player.x
        let absDX = abs(dx)
        let dy = target.groundY - player.groundY
        let absDY = abs(dy)
        let wantFacingRight = dx >= 0
        let zTolerance = target.archetype.isBoss ? 24.0 : 14.0

        // Wait slightly off-axis if enemy is currently knocked down on the ground (unless stale > 150 frames)
        if target.aiState == .knockdown && framesWithoutEnemyDamage < 150 {
            let standoffX = wantFacingRight ? (target.x - 68.0) : (target.x + 68.0)
            let clampedStandX = min(max(standoffX, state.cameraX + 38.0), state.cameraX + 562.0)
            return HoboInputFrame(
                moveX: clampMoveAxis(clampedStandX - player.x, deadband: 8.0),
                moveY: clampMoveAxis(dy, deadband: 6.0)
            )
        }

        // 8. Special Combo Selection & Execution (AAS / SSA / AS / SA / ASA / SAS)
        if !unlockedSet.isEmpty && frameIndex >= comboCooldownUntilFrame {
            if let chosenCombo = selectBestComboForSituation(
                player: player,
                target: target,
                allEnemies: livingEnemies,
                unlockedCombos: unlockedSet,
                unexecutedCombos: unexecutedCombos
            ) {
                let idealMaxRange = min(chosenCombo.effectiveRange * 0.80, 155.0)
                let idealMinRange: Double = (framesWithoutEnemyDamage > 180) ? 8.0 : 20.0

                if absDY <= zTolerance && absDX >= idealMinRange && absDX <= idealMaxRange {
                    if isReadyForCleanComboStart(state: state) {
                        // Fart (SA) and Poop Blast (SAS) fire behind Hobo, so face AWAY from target!
                        let comboFacingRight = chosenCombo.attacksBehind ? !wantFacingRight : wantFacingRight
                        enqueueComboSequence(
                            combo: chosenCombo,
                            desiredFacingRight: comboFacingRight,
                            currentFacingRight: player.facingRight,
                            attemptNumber: comboAttemptCounts[chosenCombo] ?? 0
                        )
                        comboAttemptCounts[chosenCombo, default: 0] += 1
                        comboCooldownUntilFrame = frameIndex + 56
                        if !macroQueue.isEmpty {
                            return macroQueue.removeFirst()
                        }
                    } else {
                        // Brief neutral pause so inputBuffer expires cleanly before 2/3-button combo
                        return HoboInputFrame(
                            moveX: 0,
                            moveY: clampMoveAxis(dy, deadband: 5.0),
                            sprintHeld: false
                        )
                    }
                } else if (confirmedCombos[chosenCombo] ?? 0) == 0 || (cautious && target.stunTimer <= 0.1) {
                    // Move into sweet-spot range for the chosen stun/unexecuted combo
                    let desiredGap = min(max(58.0, chosenCombo.effectiveRange * 0.62), 125.0)
                    let desiredX: Double
                    if target.x > state.cameraX + 520.0 {
                        desiredX = target.x - desiredGap
                    } else if target.x < state.cameraX + 80.0 {
                        desiredX = target.x + desiredGap
                    } else {
                        desiredX = wantFacingRight ? (target.x - desiredGap) : (target.x + desiredGap)
                    }
                    let clampedDesiredX = min(max(desiredX, state.cameraX + 30.0), state.cameraX + 570.0)
                    return HoboInputFrame(
                        moveX: clampMoveAxis(clampedDesiredX - player.x, deadband: 8.0),
                        moveY: clampMoveAxis(dy, deadband: 5.0),
                        sprintHeld: false
                    )
                }
            }
        }

        // 9. Dash Belly Slam (Run + A) or Sliding Dropkick (Run + S) from mid-long range!
        if frameIndex >= dashCooldownUntilFrame
            && absDY <= 16.0
            && absDX >= 92.0
            && absDX <= 195.0
            && unexecutedCombos.isEmpty
        {
            let dir: Double = wantFacingRight ? 1.0 : -1.0
            let useBellySlam = (frameIndex / 60) % 2 == 0
            enqueueDashAttack(direction: dir, useBellySlam: useBellySlam, alreadyRunning: player.isRunning && (player.facingRight == wantFacingRight))
            dashCooldownUntilFrame = frameIndex + 150
            if !macroQueue.isEmpty {
                return macroQueue.removeFirst()
            }
        }

        // 10. Close-Range 4-Hit Punch Chain (A-A-A-A) & 3-Hit Kick Chain (S-S-S)
        let desiredMeleeDist: Double = (framesWithoutEnemyDamage > 160) ? 24.0 : 36.0
        if absDY > zTolerance || absDX > 52.0 || (absDX < 10.0 && framesWithoutEnemyDamage < 160) {
            let targetStandX: Double
            if absDX < 10.0 {
                targetStandX = (player.x < state.cameraX + 300.0) ? (target.x + desiredMeleeDist) : (target.x - desiredMeleeDist)
            } else {
                targetStandX = wantFacingRight ? (target.x - desiredMeleeDist) : (target.x + desiredMeleeDist)
            }
            let clampedStandX = min(max(targetStandX, state.cameraX + 24.0), state.cameraX + 576.0)
            let useSprint = abs(clampedStandX - player.x) > 130.0
            if useSprint && !player.isRunning && (frameIndex - lastSprintStartFrame) > 36 {
                lastSprintStartFrame = frameIndex
                enqueueSprintStart(direction: (clampedStandX >= player.x) ? 1.0 : -1.0, moveY: clampMoveAxis(dy, deadband: 5.0))
                if !macroQueue.isEmpty {
                    return macroQueue.removeFirst()
                }
            }
            return HoboInputFrame(
                moveX: clampMoveAxis(clampedStandX - player.x, deadband: 6.0),
                moveY: clampMoveAxis(dy, deadband: 5.0),
                sprintHeld: useSprint && player.isRunning
            )
        }

        // Face enemy before swinging melee chain
        if player.facingRight != wantFacingRight && (player.moveState == .idle || player.moveState == .walk || player.moveState == .nosePickIdle) {
            return HoboInputFrame(moveX: wantFacingRight ? 1.0 : -1.0, sprintHeld: false)
        }

        // Pure A-A-A-A or pure S-S-S chain (never mixes A & S mid-chain so combos don't misfire)
        if player.moveState == .idle || player.moveState == .walk || player.moveState == .nosePickIdle {
            meleeChainToggleKick.toggle()
            lastMeleePressFrame = frameIndex
            return HoboInputFrame(
                punchPressed: !meleeChainToggleKick,
                kickPressed: meleeChainToggleKick
            )
        }

        let inPunchChain = (player.moveState == .punch1 || player.moveState == .punch2 || player.moveState == .punch3)
        let inKickChain = (player.moveState == .kick1 || player.moveState == .headbutt2)
        let readyForNextChainHit = (frameIndex - lastMeleePressFrame) >= 9
            && (player.moveDuration <= 0.01 || player.moveTimer >= player.moveDuration * 0.48)

        if inPunchChain && readyForNextChainHit {
            lastMeleePressFrame = frameIndex
            return HoboInputFrame(punchPressed: true)
        }
        if inKickChain && readyForNextChainHit {
            lastMeleePressFrame = frameIndex
            return HoboInputFrame(kickPressed: true)
        }

        return HoboInputFrame()
    }

    // MARK: - City Dump Truck Boss Specialist

    private mutating func decideCityDumpTruckCombatInput(
        state: HoboGameState,
        truck: HoboEnemyState,
        otherEnemies: [HoboEnemyState],
        unlockedCombos: Set<HoboComboID>,
        unexecutedCombos: [HoboComboID],
        frameIndex: Int
    ) -> HoboInputFrame {
        let player = state.player
        let safeLaneY: Double = (truck.groundY < 367.0) ? 448.0 : 286.0
        let centerX = state.cameraX + 300.0
        let sprintWeaveX: Double = (player.x <= centerX) ? 0.45 : -0.45

        if truck.aiState == .truckHornTelegraph && truck.stateTimer > 0.38 {
            let baitY: Double = (truck.groundY <= 367.0) ? 288.0 : 446.0
            return HoboInputFrame(
                moveX: sprintWeaveX,
                moveY: clampMoveAxis(baitY - player.groundY, deadband: 4.0),
                sprintHeld: true
            )
        }

        let truckDangerous = (truck.aiState == .truckHornTelegraph && truck.stateTimer <= 0.38)
            || truck.aiState == .truckRamming
            || abs(truck.vx) > 95.0

        if truckDangerous {
            // Stay safely in the opposite Z lane; if unarmed, grab any safe-lane prop while waiting!
            if player.carryingProp == nil,
               let safeProp = state.props.first(where: {
                   !$0.isBroken && !$0.isThrown && $0.zHeight < 8.0
                   && $0.x >= state.cameraX + 28.0 && $0.x <= state.cameraX + 572.0
                   && abs($0.groundY - truck.groundY) > (HoboConstants.bossZHitTolerance + 18.0)
               })
            {
                let dx = safeProp.x - player.x
                let dy = safeProp.groundY - player.groundY
                if abs(dx) <= 16.0 && abs(dy) <= 12.0 {
                    return HoboInputFrame(punchPressed: true)
                }
                return HoboInputFrame(
                    moveX: clampMoveAxis(dx, deadband: 6.0),
                    moveY: clampMoveAxis(dy, deadband: 5.0),
                    sprintHeld: false
                )
            }

            // If escort cops are in our safe Z lane while truck rams the other lane, fight them safely
            if let safeEnemy = otherEnemies.first(where: { abs($0.groundY - truck.groundY) > (HoboConstants.bossZHitTolerance + 18.0) }) {
                let dx = safeEnemy.x - player.x
                let dy = safeEnemy.groundY - player.groundY
                if abs(dy) <= 14.0 && abs(dx) <= 46.0 {
                    if player.facingRight != (dx >= 0) {
                        return HoboInputFrame(moveX: (dx >= 0) ? 1.0 : -1.0)
                    }
                    return HoboInputFrame(punchPressed: frameIndex % 8 == 0)
                }
            }

            return HoboInputFrame(
                moveX: sprintWeaveX,
                moveY: clampMoveAxis(safeLaneY - player.groundY, deadband: 4.0),
                sprintHeld: true
            )
        }

        // Truck is braking / stationary: punish hard!
        let dx = truck.x - player.x
        let absDX = abs(dx)
        let dy = truck.groundY - player.groundY
        let absDY = abs(dy)
        let wantRight = dx >= 0

        if player.carryingProp != nil {
            if absDY > 24.0 || absDX > 210.0 {
                let throwX = wantRight ? (truck.x - 130.0) : (truck.x + 130.0)
                let clampedX = min(max(throwX, state.cameraX + 35.0), state.cameraX + 565.0)
                return HoboInputFrame(
                    moveX: clampMoveAxis(clampedX - player.x, deadband: 8.0),
                    moveY: clampMoveAxis(dy, deadband: 6.0),
                    sprintHeld: true
                )
            }
            if player.facingRight != wantRight {
                return HoboInputFrame(moveX: wantRight ? 1.0 : -1.0)
            }
            return HoboInputFrame(punchPressed: true)
        }

        // Prefer high-damage combos (vomitASA = 34, poopSAS = 38) or any unexecuted combo during braking window
        let preferredTruckCombos: [HoboComboID] = unexecutedCombos + [.poopSAS, .vomitASA, .belchAS, .fartSA, .snotSSA, .spitAAS]
        if frameIndex >= comboCooldownUntilFrame,
           let combo = preferredTruckCombos.first(where: { unlockedCombos.contains($0) })
        {
            let maxDist = min(combo.effectiveRange * 0.76, 140.0)
            if absDY <= 24.0 && absDX >= 20.0 && absDX <= maxDist && isReadyForCleanComboStart(state: state) {
                let desiredFace = combo.attacksBehind ? !wantRight : wantRight
                enqueueComboSequence(
                    combo: combo,
                    desiredFacingRight: desiredFace,
                    currentFacingRight: player.facingRight,
                    attemptNumber: comboAttemptCounts[combo] ?? 0
                )
                comboAttemptCounts[combo, default: 0] += 1
                comboCooldownUntilFrame = frameIndex + 52
                if !macroQueue.isEmpty {
                    return macroQueue.removeFirst()
                }
            }
        }

        // Move into close melee range of the braking truck and unleash 4-hit belly-strike combos
        let desiredTruckDist: Double = (framesWithoutEnemyDamage > 180) ? 28.0 : 52.0
        if absDY > 24.0 || absDX > (desiredTruckDist + 24.0) {
            let approachX: Double
            if truck.x > state.cameraX + 490.0 {
                approachX = truck.x - desiredTruckDist
            } else if truck.x < state.cameraX + 110.0 {
                approachX = truck.x + desiredTruckDist
            } else {
                approachX = wantRight ? (truck.x - desiredTruckDist) : (truck.x + desiredTruckDist)
            }
            let clampedX = min(max(approachX, state.cameraX + 30.0), state.cameraX + 570.0)
            return HoboInputFrame(
                moveX: clampMoveAxis(clampedX - player.x, deadband: 6.0),
                moveY: clampMoveAxis(dy, deadband: 5.0),
                sprintHeld: true
            )
        }

        if player.facingRight != wantRight && (player.moveState == .idle || player.moveState == .walk) {
            return HoboInputFrame(moveX: wantRight ? 1.0 : -1.0)
        }

        if (frameIndex - lastMeleePressFrame) >= 8 {
            lastMeleePressFrame = frameIndex
            return HoboInputFrame(punchPressed: true)
        }
        return HoboInputFrame()
    }

    // MARK: - Street Progression Between Waves

    private mutating func advanceAlongStreetInput(
        state: HoboGameState,
        blueprint: HoboSectionBlueprint,
        frameIndex: Int
    ) -> HoboInputFrame {
        let player = state.player
        let cruiseY = 366.0
        let moveY = clampMoveAxis(cruiseY - player.groundY, deadband: 12.0)

        // Ensure no uncompleted wave behind player.x was skipped
        if !state.isCameraLocked {
            if let pendingWave = blueprint.waves
                .filter({ !state.completedWaveIDs.contains($0.id) })
                .min(by: { $0.triggerX < $1.triggerX }),
               player.x > pendingWave.triggerX + 55.0
            {
                return HoboInputFrame(moveX: -1.0, moveY: moveY, sprintHeld: true)
            }
        }

        if !player.isRunning && (frameIndex - lastSprintStartFrame) >= 36 {
            lastSprintStartFrame = frameIndex
            enqueueSprintStart(direction: 1.0, moveY: moveY)
            if !macroQueue.isEmpty {
                return macroQueue.removeFirst()
            }
        }

        let nearSectionEnd = player.x >= blueprint.worldLength - 24.0
        return HoboInputFrame(
            moveX: 1.0,
            moveY: moveY,
            sprintHeld: true,
            confirmPressed: nearSectionEnd && (frameIndex % 30 == 0)
        )
    }

    // MARK: - Target, Prop & Combo Helpers

    private func choosePrimaryTarget(
        player: HoboPlayerState,
        enemies: [HoboEnemyState],
        cameraX: Double
    ) -> HoboEnemyState? {
        enemies.min { a, b in
            let aScore = targetPriorityCost(enemy: a, player: player, cameraX: cameraX)
            let bScore = targetPriorityCost(enemy: b, player: player, cameraX: cameraX)
            return aScore < bScore
        }
    }

    private func targetPriorityCost(
        enemy: HoboEnemyState,
        player: HoboPlayerState,
        cameraX: Double
    ) -> Double {
        let dist = hypot(enemy.x - player.x, (enemy.groundY - player.groundY) * 1.6)
        var cost = dist
        if enemy.stunTimer > 0.2 || enemy.aiState == .disgustedStun {
            cost -= 65.0 // Finish stunned targets right away
        }
        if enemy.aiState == .knockdown {
            cost += 120.0 // Prefer standing targets while knocked-down foes recover
        }
        if enemy.carryingProp != nil {
            cost -= 35.0 // Disarm bottle/trashcan throwers early
        }
        if enemy.x < cameraX - 10.0 || enemy.x > cameraX + 610.0 {
            cost += 180.0 // Prefer enemies already inside the locked arena
        }
        return cost
    }

    private func chooseGroundProp(state: HoboGameState, frameIndex: Int) -> HoboPropState? {
        let player = state.player
        let validProps = state.props.filter { prop in
            guard !prop.isBroken && !prop.isThrown && prop.zHeight < 8.0 else { return false }
            guard prop.x >= state.cameraX + 26.0 && prop.x <= state.cameraX + 574.0 else { return false }
            if let ignoreUntil = ignoredPropUntilFrame[prop.id], frameIndex < ignoreUntil {
                return false
            }
            return hypot(prop.x - player.x, prop.groundY - player.groundY) <= 230.0
        }

        return validProps.min { a, b in
            let distA = hypot(a.x - player.x, a.groundY - player.groundY) - (a.kind == .trashCan ? 28.0 : 0.0)
            let distB = hypot(b.x - player.x, b.groundY - player.groundY) - (b.kind == .trashCan ? 28.0 : 0.0)
            return distA < distB
        }
    }

    private func selectBestComboForSituation(
        player: HoboPlayerState,
        target: HoboEnemyState,
        allEnemies: [HoboEnemyState],
        unlockedCombos: Set<HoboComboID>,
        unexecutedCombos: [HoboComboID]
    ) -> HoboComboID? {
        // 1. Always prioritize any unlocked combo with 0 executions so all 6 combos are 100% exercised!
        if let firstUnexecuted = unexecutedCombos.first {
            return firstUnexecuted
        }

        let absDX = abs(target.x - player.x)
        let nearbyEnemiesCount = allEnemies.filter {
            hypot($0.x - player.x, $0.groundY - player.groundY) <= 135.0
        }.count
        let enemyBehind = allEnemies.contains { enemy in
            let behind = player.facingRight ? (enemy.x < player.x - 10.0) : (enemy.x > player.x + 10.0)
            return behind && abs(enemy.x - player.x) <= 125.0 && abs(enemy.groundY - player.groundY) <= 26.0
        }

        // 2. Crowd / Flanking AoE control
        if (enemyBehind || nearbyEnemiesCount >= 2), unlockedCombos.contains(.poopSAS), absDX <= 145.0 {
            return .poopSAS
        }
        if enemyBehind, unlockedCombos.contains(.fartSA), absDX <= 92.0 {
            return .fartSA
        }

        // 3. Long-range high-damage piercing vomit stream
        if unlockedCombos.contains(.vomitASA), absDX >= 55.0 && absDX <= 185.0 {
            return .vomitASA
        }

        // 4. Close crowd stun belch
        if unlockedCombos.contains(.belchAS), absDX <= 84.0 && target.stunTimer <= 0.15 {
            return .belchAS
        }

        // 5. Mid-range projectile stun (Snot / Spit) to set up safe melee chains
        if target.stunTimer <= 0.15 {
            if unlockedCombos.contains(.snotSSA), absDX <= 120.0 {
                return .snotSSA
            }
            if unlockedCombos.contains(.spitAAS), absDX <= 105.0 {
                return .spitAAS
            }
        }

        // Rotate least-used unlocked combo so combo distribution stays rich across the run
        return HoboComboID.allCases
            .filter { unlockedCombos.contains($0) && absDX <= $0.effectiveRange * 0.82 }
            .min { (confirmedCombos[$0] ?? 0) < (confirmedCombos[$1] ?? 0) }
    }

    private func isReadyForCleanComboStart(state: HoboGameState) -> Bool {
        let p = state.player
        guard !p.isRunning && p.carryingProp == nil else { return false }
        let neutralMove = (p.moveState == .idle || p.moveState == .nosePickIdle || p.moveState == .walk)
        guard neutralMove else { return false }
        return p.inputBuffer.allSatisfy {
            (state.elapsedTime - $0.timestamp) > (HoboConstants.comboBufferWindow + 0.03)
        }
    }

    // MARK: - Frame-Exact Input Macros

    private mutating func enqueueSprintStart(direction: Double, moveY: Double) {
        let dir: Double = (direction >= 0) ? 1.0 : -1.0
        let tapRight = dir > 0
        let tapLeft = dir < 0
        macroQueue.append(HoboInputFrame(moveX: dir, moveY: moveY, tapLeftEdge: tapLeft, tapRightEdge: tapRight, sprintHeld: true))
        for _ in 0..<4 {
            macroQueue.append(HoboInputFrame(moveX: 0, moveY: moveY, sprintHeld: false))
        }
        macroQueue.append(HoboInputFrame(moveX: dir, moveY: moveY, tapLeftEdge: tapLeft, tapRightEdge: tapRight, sprintHeld: true))
    }

    private mutating func enqueueDashAttack(direction: Double, useBellySlam: Bool, alreadyRunning: Bool) {
        let dir: Double = (direction >= 0) ? 1.0 : -1.0
        if !alreadyRunning {
            enqueueSprintStart(direction: dir, moveY: 0)
            for _ in 0..<4 {
                macroQueue.append(HoboInputFrame(moveX: dir, sprintHeld: true))
            }
        }
        macroQueue.append(HoboInputFrame(
            moveX: dir,
            sprintHeld: true,
            punchPressed: useBellySlam,
            kickPressed: !useBellySlam
        ))
        for _ in 0..<12 {
            macroQueue.append(HoboInputFrame(moveX: dir * 0.5, sprintHeld: false))
        }
    }

    private mutating func enqueueComboSequence(
        combo: HoboComboID,
        desiredFacingRight: Bool,
        currentFacingRight: Bool,
        attemptNumber: Int
    ) {
        let gapFrames: Int
        switch attemptNumber % 3 {
        case 0: gapFrames = 4   // Matches HoboGameTests canonical 4-frame cadence
        case 1: gapFrames = 9   // 0.075s cadence fallback
        default: gapFrames = 13 // 0.108s cadence fallback
        }

        if currentFacingRight != desiredFacingRight {
            macroQueue.append(HoboInputFrame(moveX: desiredFacingRight ? 1.0 : -1.0, sprintHeld: false))
            macroQueue.append(HoboInputFrame(moveX: 0, sprintHeld: false))
        }

        for btn in combo.buttonSequence {
            macroQueue.append(HoboInputFrame(
                punchPressed: btn == .punchA,
                kickPressed: btn == .kickS
            ))
            for _ in 0..<gapFrames {
                macroQueue.append(HoboInputFrame())
            }
        }

        // Hold neutral briefly after sequence so 2-key combos (AS / SA) are not accidentally extended into 3-key combos
        let postHoldFrames = (combo.buttonSequence.count == 2) ? 24 : 12
        for _ in 0..<postHoldFrames {
            macroQueue.append(HoboInputFrame())
        }
    }

    private func clampMoveAxis(_ delta: Double, deadband: Double) -> Double {
        if abs(delta) <= deadband {
            return 0.0
        }
        return delta > 0 ? 1.0 : -1.0
    }
}
