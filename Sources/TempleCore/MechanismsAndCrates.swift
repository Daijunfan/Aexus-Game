import Foundation

// TRACK 2 EXCLUSIVE FILE: MechanismsAndCrates.swift
// Full 120Hz deterministic implementation of:
// 1. Directional temple levers (`world.levers`) with smooth ±0.62 rad handle interpolation & 0.28s cooldown.
// 2. Parallel floor push buttons (`world.buttons`) triggered by Fireboy, Watergirl, or any rigid-body crate.
// 3. Moving platforms & sliding stone gates (`world.platforms`) supporting OR/AND/oscillating rules,
//    anti-crush stall safety against tiles/crates/other platforms, and zero-slip `frameDelta` rider carry.
// 4. Rigid-body 28x28 crates (`world.crates`) with gravity, smooth 45° & 26.57° slope traversal & downhill slide,
//    recessed pool bridge settling, crate-to-crate stacking/pushing, single (108 u/s) & dual (158 u/s) character pushing,
//    scrape SFX & dust particles, and stable top support so characters can clear 3-tile (96u) ledges.

public enum MechanismAndCrateSystem {

    // MARK: - Constants

    private static let leverHalfTriggerWidth: Double = 19.0
    private static let leverTriggerHeight: Double = 38.0
    private static let leverOnAngle: Double = 0.62
    private static let leverOffAngle: Double = -0.62
    private static let leverAngularSpeed: Double = 14.0
    private static let leverCooldownDuration: Double = 0.28
    private static let leverMinTriggerSpeed: Double = 15.0

    private static let buttonCharHalfWidth: Double = 18.0
    private static let buttonCrateHalfWidth: Double = 20.0
    private static let buttonMinYOffset: Double = -4.0
    private static let buttonMaxYOffset: Double = 14.0
    private static let buttonDepressSpeed: Double = 10.0

    private static let riderVerticalSnapTolerance: Double = 4.5
    private static let riderMinHorizontalOverlap: Double = 4.0

    private static let crateFlatFriction: Double = 2400.0
    private static let crateAirDrag: Double = 260.0
    private static let crateSteepSlopeAccel: Double = 520.0
    private static let crateMaxSlopeSlideSpeed: Double = 165.0
    private static let crateSlopeStepUpTolerance: Double = 7.0

    // Stack-allocated inline buffers for <= 8 crates (zero heap allocation in 120Hz loop & AutoSolver)
    private struct InlineInt8 {
        var e0: Int = 0, e1: Int = 0, e2: Int = 0, e3: Int = 0
        var e4: Int = 0, e5: Int = 0, e6: Int = 0, e7: Int = 0
        var overflow: [Int]? = nil

        init(count: Int, repeating value: Int = 0) {
            if count > 8 {
                overflow = Array(repeating: value, count: count)
            } else if value != 0 {
                e0 = value; e1 = value; e2 = value; e3 = value
                e4 = value; e5 = value; e6 = value; e7 = value
            }
        }

        subscript(_ index: Int) -> Int {
            @inline(__always) get {
                if let ov = overflow { return ov[index] }
                switch index {
                case 0: return e0
                case 1: return e1
                case 2: return e2
                case 3: return e3
                case 4: return e4
                case 5: return e5
                case 6: return e6
                default: return e7
                }
            }
            @inline(__always) set {
                if overflow != nil { overflow?[index] = newValue; return }
                switch index {
                case 0: e0 = newValue
                case 1: e1 = newValue
                case 2: e2 = newValue
                case 3: e3 = newValue
                case 4: e4 = newValue
                case 5: e5 = newValue
                case 6: e6 = newValue
                default: e7 = newValue
                }
            }
        }
    }

    private struct InlineVec8 {
        var e0: Vec2 = .zero, e1: Vec2 = .zero, e2: Vec2 = .zero, e3: Vec2 = .zero
        var e4: Vec2 = .zero, e5: Vec2 = .zero, e6: Vec2 = .zero, e7: Vec2 = .zero
        var overflow: [Vec2]? = nil

        init(count: Int) {
            if count > 8 {
                overflow = Array(repeating: .zero, count: count)
            }
        }

        subscript(_ index: Int) -> Vec2 {
            @inline(__always) get {
                if let ov = overflow { return ov[index] }
                switch index {
                case 0: return e0
                case 1: return e1
                case 2: return e2
                case 3: return e3
                case 4: return e4
                case 5: return e5
                case 6: return e6
                default: return e7
                }
            }
            @inline(__always) set {
                if overflow != nil { overflow?[index] = newValue; return }
                switch index {
                case 0: e0 = newValue
                case 1: e1 = newValue
                case 2: e2 = newValue
                case 3: e3 = newValue
                case 4: e4 = newValue
                case 5: e5 = newValue
                case 6: e6 = newValue
                default: e7 = newValue
                }
            }
        }
    }

    // MARK: - Public Step 1: Levers, Buttons & Moving Platforms

    public static func stepMechanismsAndPlatforms(world: TempleWorld, dt: Double) {
        updateLevers(world: world, dt: dt)
        updatePushButtons(world: world, dt: dt)
        updateMovingPlatforms(world: world, dt: dt)
    }

    // MARK: - Public Step 3: Rigid-Body Crates & Character Pushing

    public static func stepCratesAndPushing(world: TempleWorld, input: PlayerInputBits, dt: Double) {
        world.fireboy.pushingCrate = false
        world.watergirl.pushingCrate = false

        guard !world.crates.isEmpty else { return }

        let crateCount = world.crates.count
        let halfCrate = TempleConstants.crateSize * 0.5
        let charHalfW = TempleConstants.characterWidth * 0.5

        // Track which character is standing on top of each crate BEFORE crates move so we can carry them cleanly.
        var fireRidingCrateIndex: Int? = nil
        var waterRidingCrateIndex: Int? = nil

        for idx in 0..<crateCount {
            let cRect = world.crates[idx].rect
            if world.fireboy.isAlive && isCharacterStandingOnRect(world.fireboy, supportRect: cRect) {
                fireRidingCrateIndex = idx
            }
            if world.watergirl.isAlive && isCharacterStandingOnRect(world.watergirl, supportRect: cRect) {
                waterRidingCrateIndex = idx
            }
        }

        // Evaluate intentional horizontal pushers for each crate (zero heap allocation for <= 8 crates).
        var rightPushers = InlineInt8(count: crateCount)
        var leftPushers = InlineInt8(count: crateCount)
        var firePushingCrate: (index: Int, dir: Double)? = nil
        var waterPushingCrate: (index: Int, dir: Double)? = nil

        if world.fireboy.isAlive {
            if let push = detectCharacterPushOnCrate(
                char: world.fireboy,
                axis: input.fireAxis,
                crates: world.crates,
                excludingTopCrate: fireRidingCrateIndex
            ) {
                if push.dir > 0 {
                    rightPushers[push.index] += 1
                } else {
                    leftPushers[push.index] += 1
                }
                firePushingCrate = push
                world.fireboy.pushingCrate = true
            }
        }

        if world.watergirl.isAlive {
            if let push = detectCharacterPushOnCrate(
                char: world.watergirl,
                axis: input.waterAxis,
                crates: world.crates,
                excludingTopCrate: waterRidingCrateIndex
            ) {
                if push.dir > 0 {
                    rightPushers[push.index] += 1
                } else {
                    leftPushers[push.index] += 1
                }
                waterPushingCrate = push
                world.watergirl.pushingCrate = true
            }
        }

        // Propagate horizontal push impulse across adjacent touching crates (up to 2-crate chain).
        if crateCount > 1 {
            for _ in 0..<2 {
                for i in 0..<crateCount {
                    let netI = rightPushers[i] - leftPushers[i]
                    guard netI != 0 else { continue }
                    let rectI = world.crates[i].rect
                    for j in 0..<crateCount where j != i {
                        let rectJ = world.crates[j].rect
                        let verticalOverlap = min(rectI.maxY, rectJ.maxY) - max(rectI.minY, rectJ.minY)
                        guard verticalOverlap > 6.0 else { continue }
                        if netI > 0 && rectJ.minX >= rectI.maxX - 2.0 && rectJ.minX <= rectI.maxX + 2.5 {
                            rightPushers[j] = max(rightPushers[j], rightPushers[i])
                        } else if netI < 0 && rectJ.maxX <= rectI.minX + 2.0 && rectJ.maxX >= rectI.minX - 2.5 {
                            leftPushers[j] = max(leftPushers[j], leftPushers[i])
                        }
                    }
                }
            }
        }

        // Save pre-step positions on stack to compute exact crate displacement for top-riders and effects.
        var preStepPositions = InlineVec8(count: crateCount)
        var indices = InlineInt8(count: crateCount)
        for i in 0..<crateCount {
            preStepPositions[i] = world.crates[i].position
            indices[i] = i
        }

        // Insertion-sort crate indices on stack so leading crates in push direction move first.
        if crateCount > 1 {
            for i in 1..<crateCount {
                let key = indices[i]
                var j = i - 1
                while j >= 0 {
                    let a = indices[j]
                    let b = key
                    let netA = rightPushers[a] - leftPushers[a]
                    let netB = rightPushers[b] - leftPushers[b]
                    let aBeforeB: Bool
                    if netA > 0 || netB > 0 {
                        aBeforeB = world.crates[a].position.x >= world.crates[b].position.x
                    } else if netA < 0 || netB < 0 {
                        aBeforeB = world.crates[a].position.x <= world.crates[b].position.x
                    } else {
                        aBeforeB = world.crates[a].position.y <= world.crates[b].position.y
                    }
                    if aBeforeB { break }
                    indices[j + 1] = a
                    j -= 1
                }
                indices[j + 1] = key
            }
        }

        for orderPos in 0..<crateCount {
            let idx = indices[orderPos]
            stepSingleCrate(
                index: idx,
                rightPusherCount: rightPushers[idx],
                leftPusherCount: leftPushers[idx],
                fireRidingIndex: fireRidingCrateIndex,
                waterRidingIndex: waterRidingCrateIndex,
                world: world,
                dt: dt
            )

            let movedDx = world.crates[idx].position.x - preStepPositions[idx].x
            let isActivelyPushed = (rightPushers[idx] != leftPushers[idx]) && (rightPushers[idx] > 0 || leftPushers[idx] > 0)
            if isActivelyPushed && world.crates[idx].isGrounded && abs(movedDx) > 0.08 {
                let pushDir: Double = movedDx >= 0 ? 1.0 : -1.0
                if (world.tickCount + idx * 7) % 22 == 0 {
                    world.emitCue(.crateScrape)
                }
                if (world.tickCount + idx * 5) % 10 == 0 && world.particles.count < 220 {
                    let dustPos = Vec2(
                        world.crates[idx].position.x - pushDir * (halfCrate - 2.0),
                        world.crates[idx].position.y + 2.0
                    )
                    let seed = UInt32((world.tickCount * 31 + idx * 17) & 0xFFFF)
                    world.particles.append(
                        VisualParticle(
                            kind: .crateDust,
                            position: dustPos,
                            velocity: Vec2(-pushDir * 24.0, 18.0),
                            age: 0.0,
                            lifetime: 0.42,
                            size: 4.5,
                            colorSeed: seed
                        )
                    )
                }
            }
        }

        // Carry characters standing on top of crates by the crate's actual displacement.
        if let fIdx = fireRidingCrateIndex, world.fireboy.isAlive {
            let delta = world.crates[fIdx].position - preStepPositions[fIdx]
            applySupportDeltaToCharacter(&world.fireboy, delta: delta, world: world)
            let newTop = world.crates[fIdx].rect.maxY
            if abs(world.fireboy.position.y - newTop) <= 4.0 &&
                horizontalOverlap(world.fireboy.collisionRect, world.crates[fIdx].rect) >= 3.0 &&
                world.fireboy.velocity.y <= 5.0 {
                world.fireboy.position.y = newTop
                world.fireboy.velocity.y = max(0.0, world.fireboy.velocity.y)
                world.fireboy.isGrounded = true
                world.fireboy.coyoteTimer = TempleConstants.coyoteTimeSeconds
            }
        }

        if let wIdx = waterRidingCrateIndex, world.watergirl.isAlive {
            let delta = world.crates[wIdx].position - preStepPositions[wIdx]
            applySupportDeltaToCharacter(&world.watergirl, delta: delta, world: world)
            let newTop = world.crates[wIdx].rect.maxY
            if abs(world.watergirl.position.y - newTop) <= 4.0 &&
                horizontalOverlap(world.watergirl.collisionRect, world.crates[wIdx].rect) >= 3.0 &&
                world.watergirl.velocity.y <= 5.0 {
                world.watergirl.position.y = newTop
                world.watergirl.velocity.y = max(0.0, world.watergirl.velocity.y)
                world.watergirl.isGrounded = true
                world.watergirl.coyoteTimer = TempleConstants.coyoteTimeSeconds
            }
        }

        // Advance actively pushing characters smoothly alongside the crate & resolve any remaining character-crate overlap.
        if let fPush = firePushingCrate, world.fireboy.isAlive {
            let movedDx = world.crates[fPush.index].position.x - preStepPositions[fPush.index].x
            if fPush.dir > 0 && movedDx > 0.001 {
                let desiredX = world.crates[fPush.index].rect.minX - charHalfW
                if desiredX > world.fireboy.position.x {
                    moveCharacterHorizontallySafely(&world.fireboy, targetX: desiredX, world: world)
                }
            } else if fPush.dir < 0 && movedDx < -0.001 {
                let desiredX = world.crates[fPush.index].rect.maxX + charHalfW
                if desiredX < world.fireboy.position.x {
                    moveCharacterHorizontallySafely(&world.fireboy, targetX: desiredX, world: world)
                }
            }
        }

        if let wPush = waterPushingCrate, world.watergirl.isAlive {
            let movedDx = world.crates[wPush.index].position.x - preStepPositions[wPush.index].x
            if wPush.dir > 0 && movedDx > 0.001 {
                let desiredX = world.crates[wPush.index].rect.minX - charHalfW
                if desiredX > world.watergirl.position.x {
                    moveCharacterHorizontallySafely(&world.watergirl, targetX: desiredX, world: world)
                }
            } else if wPush.dir < 0 && movedDx < -0.001 {
                let desiredX = world.crates[wPush.index].rect.maxX + charHalfW
                if desiredX < world.watergirl.position.x {
                    moveCharacterHorizontallySafely(&world.watergirl, targetX: desiredX, world: world)
                }
            }
        }

        resolveCharacterCrateContacts(&world.fireboy, preCratePositions: preStepPositions, world: world)
        resolveCharacterCrateContacts(&world.watergirl, preCratePositions: preStepPositions, world: world)
    }

    // MARK: - Public Trigger Query Helper

    public static func isTriggerActive(id: String, in world: TempleWorld) -> Bool {
        for lever in world.levers where lever.spec.id == id {
            return lever.isOn
        }
        for button in world.buttons where button.spec.id == id {
            return button.isPressed
        }
        return false
    }

    // MARK: - 1. Directional Levers

    private static func updateLevers(world: TempleWorld, dt: Double) {
        for i in world.levers.indices {
            world.levers[i].toggleCooldown = max(0.0, world.levers[i].toggleCooldown - dt)

            if world.levers[i].toggleCooldown <= 0.0 {
                let base = world.levers[i].spec.basePosition
                var shouldFlip = false

                if world.fireboy.isAlive && characterTriggersLeverFlip(
                    char: world.fireboy,
                    base: base,
                    currentlyOn: world.levers[i].isOn
                ) {
                    shouldFlip = true
                }

                if !shouldFlip && world.watergirl.isAlive && characterTriggersLeverFlip(
                    char: world.watergirl,
                    base: base,
                    currentlyOn: world.levers[i].isOn
                ) {
                    shouldFlip = true
                }

                if !shouldFlip {
                    for crate in world.crates {
                        if crateTriggersLeverFlip(
                            crate: crate,
                            base: base,
                            currentlyOn: world.levers[i].isOn
                        ) {
                            shouldFlip = true
                            break
                        }
                    }
                }

                if shouldFlip {
                    world.levers[i].isOn.toggle()
                    world.levers[i].toggleCooldown = leverCooldownDuration
                    world.emitCue(.leverToggle)
                }
            }

            let targetAngle = world.levers[i].isOn ? leverOnAngle : leverOffAngle
            let maxDelta = leverAngularSpeed * dt
            let diff = targetAngle - world.levers[i].handleAngle
            if abs(diff) <= maxDelta {
                world.levers[i].handleAngle = targetAngle
            } else {
                world.levers[i].handleAngle += (diff > 0 ? maxDelta : -maxDelta)
            }
        }
    }

    private static func characterTriggersLeverFlip(
        char: CharacterState,
        base: Vec2,
        currentlyOn: Bool
    ) -> Bool {
        guard abs(char.position.x - base.x) <= leverHalfTriggerWidth else { return false }
        guard char.position.y <= base.y + leverTriggerHeight &&
              (char.position.y + TempleConstants.characterHeight) >= base.y - 4.0 else {
            return false
        }

        let frameDx = char.position.x - char.previousPosition.x
        if !currentlyOn {
            // Lever handle is tilted LEFT (-0.62 rad): push left -> right to turn ON
            if char.velocity.x > leverMinTriggerSpeed {
                return true
            }
            if char.previousPosition.x < base.x - 1.5 && char.position.x >= base.x - 1.5 {
                return true
            }
            if frameDx > 0.04 && char.previousPosition.x <= base.x + 8.0 {
                return true
            }
        } else {
            // Lever handle is tilted RIGHT (+0.62 rad): push right -> left to turn OFF
            if char.velocity.x < -leverMinTriggerSpeed {
                return true
            }
            if char.previousPosition.x > base.x + 1.5 && char.position.x <= base.x + 1.5 {
                return true
            }
            if frameDx < -0.04 && char.previousPosition.x >= base.x - 8.0 {
                return true
            }
        }
        return false
    }

    private static func crateTriggersLeverFlip(
        crate: PushBoxRuntimeState,
        base: Vec2,
        currentlyOn: Bool
    ) -> Bool {
        guard abs(crate.position.x - base.x) <= leverHalfTriggerWidth + 2.0 else { return false }
        guard crate.position.y <= base.y + 32.0 &&
              (crate.position.y + TempleConstants.crateSize) >= base.y - 4.0 else {
            return false
        }
        if !currentlyOn {
            return crate.velocity.x > 20.0
        } else {
            return crate.velocity.x < -20.0
        }
    }

    // MARK: - 2. Parallel Push Buttons

    private static func updatePushButtons(world: TempleWorld, dt: Double) {
        for i in world.buttons.indices {
            let base = world.buttons[i].spec.basePosition
            let wasPressed = world.buttons[i].isPressed
            var nowPressed = false

            if world.fireboy.isAlive && isPointPressingButton(
                bottomCenter: world.fireboy.position,
                base: base,
                halfWidth: buttonCharHalfWidth
            ) {
                nowPressed = true
            }

            if !nowPressed && world.watergirl.isAlive && isPointPressingButton(
                bottomCenter: world.watergirl.position,
                base: base,
                halfWidth: buttonCharHalfWidth
            ) {
                nowPressed = true
            }

            if !nowPressed {
                for crate in world.crates {
                    if isPointPressingButton(
                        bottomCenter: crate.position,
                        base: base,
                        halfWidth: buttonCrateHalfWidth
                    ) {
                        nowPressed = true
                        break
                    }
                }
            }

            world.buttons[i].isPressed = nowPressed
            if nowPressed && !wasPressed {
                world.emitCue(.buttonPress)
            } else if !nowPressed && wasPressed {
                world.emitCue(.buttonRelease)
            }

            let targetDepress = nowPressed ? 1.0 : 0.0
            let maxStep = buttonDepressSpeed * dt
            if world.buttons[i].depressAmount < targetDepress {
                world.buttons[i].depressAmount = min(targetDepress, world.buttons[i].depressAmount + maxStep)
            } else if world.buttons[i].depressAmount > targetDepress {
                world.buttons[i].depressAmount = max(targetDepress, world.buttons[i].depressAmount - maxStep)
            }
        }
    }

    @inline(__always)
    private static func isPointPressingButton(bottomCenter: Vec2, base: Vec2, halfWidth: Double) -> Bool {
        abs(bottomCenter.x - base.x) <= halfWidth &&
        bottomCenter.y >= base.y + buttonMinYOffset &&
        bottomCenter.y <= base.y + buttonMaxYOffset
    }

    // MARK: - 3. Moving Platforms, Anti-Crush & Zero-Slip Rider Carry

    private static func updateMovingPlatforms(world: TempleWorld, dt: Double) {
        var anyPlatformMoved = false

        for i in world.platforms.indices {
            let spec = world.platforms[i].spec
            let platID = spec.id

            var totalTriggers = 0
            var activeTriggers = 0

            for lever in world.levers where lever.spec.targetPlatformIDs.contains(platID) {
                totalTriggers += 1
                if lever.isOn { activeTriggers += 1 }
            }
            for button in world.buttons where button.spec.targetPlatformIDs.contains(platID) {
                totalTriggers += 1
                if button.isPressed { activeTriggers += 1 }
            }

            let targetOrigin: Vec2
            switch spec.rule {
            case .anyTriggerActive:
                let active = activeTriggers > 0
                world.platforms[i].isActivated = active
                targetOrigin = active ? spec.openOrigin : spec.closedOrigin

            case .allTriggersActive:
                let active = (totalTriggers > 0) && (activeTriggers == totalTriggers)
                world.platforms[i].isActivated = active
                targetOrigin = active ? spec.openOrigin : spec.closedOrigin

            case .oscillateAlways:
                world.platforms[i].isActivated = true
                targetOrigin = nextOscillationTarget(platform: &world.platforms[i])

            case .oscillateWhenActive:
                let active = (totalTriggers == 0) ? true : (activeTriggers > 0)
                world.platforms[i].isActivated = active
                if active {
                    targetOrigin = nextOscillationTarget(platform: &world.platforms[i])
                } else {
                    targetOrigin = spec.closedOrigin
                    if world.platforms[i].origin.distance(to: spec.closedOrigin) <= 0.5 {
                        world.platforms[i].oscillationForward = true
                    }
                }
            }

            let oldOrigin = world.platforms[i].origin
            let toTarget = targetOrigin - oldOrigin
            let dist = toTarget.length
            let maxMove = max(0.0, spec.speed) * dt

            guard dist > 1e-5 && maxMove > 1e-6 else {
                world.platforms[i].frameDelta = .zero
                continue
            }

            let proposedDelta: Vec2
            if dist <= maxMove {
                proposedDelta = toTarget
            } else {
                proposedDelta = toTarget * (maxMove / dist)
            }

            let oldRect = Rect2D(x: oldOrigin.x, y: oldOrigin.y, width: spec.size.x, height: spec.size.y)
            let newOrigin = oldOrigin + proposedDelta
            let newRect = Rect2D(x: newOrigin.x, y: newOrigin.y, width: spec.size.x, height: spec.size.y)

            // Identify direct top riders (characters and crates) resting on `oldRect` prior to movement.
            let fireIsRider = world.fireboy.isAlive && isCharacterRidingPlatform(world.fireboy, platID: platID, platRect: oldRect)
            let waterIsRider = world.watergirl.isAlive && isCharacterRidingPlatform(world.watergirl, platID: platID, platRect: oldRect)

            var ridingCrateMask: UInt64 = 0
            for cIdx in world.crates.indices where cIdx < 64 {
                if isCrateRidingPlatform(world.crates[cIdx], platID: platID, platRect: oldRect) {
                    ridingCrateMask |= (UInt64(1) << UInt64(cIdx))
                }
            }

            // Anti-Crush pre-flight check before committing `proposedDelta`.
            if wouldPlatformMoveCauseCrush(
                platformIndex: i,
                oldRect: oldRect,
                newRect: newRect,
                delta: proposedDelta,
                fireIsRider: fireIsRider,
                waterIsRider: waterIsRider,
                ridingCrateMask: ridingCrateMask,
                world: world
            ) {
                world.platforms[i].frameDelta = .zero
                continue
            }

            // Commit platform motion.
            world.platforms[i].origin = newOrigin
            world.platforms[i].frameDelta = proposedDelta
            anyPlatformMoved = true

            // Flip oscillation direction immediately if endpoint reached cleanly.
            if (spec.rule == .oscillateAlways || (spec.rule == .oscillateWhenActive && world.platforms[i].isActivated)) &&
                newOrigin.distance(to: targetOrigin) <= 1e-4 &&
                spec.closedOrigin.distance(to: spec.openOrigin) > 0.5 {
                world.platforms[i].oscillationForward.toggle()
            }

            // Carry crates standing on this platform (plus any character standing on top of a carried crate).
            if ridingCrateMask != 0 {
                for cIdx in world.crates.indices where cIdx < 64 && (ridingCrateMask & (UInt64(1) << UInt64(cIdx))) != 0 {
                    let crateBefore = world.crates[cIdx].position
                    let fireOnThisCrate = !fireIsRider && world.fireboy.isAlive &&
                        isCharacterStandingOnRect(world.fireboy, supportRect: world.crates[cIdx].rect)
                    let waterOnThisCrate = !waterIsRider && world.watergirl.isAlive &&
                        isCharacterStandingOnRect(world.watergirl, supportRect: world.crates[cIdx].rect)

                    carryCrateWithPlatform(
                        crateIndex: cIdx,
                        platformID: platID,
                        newPlatTop: newRect.maxY,
                        delta: proposedDelta,
                        world: world
                    )

                    let crateDelta = world.crates[cIdx].position - crateBefore
                    if fireOnThisCrate {
                        applySupportDeltaToCharacter(&world.fireboy, delta: crateDelta, world: world)
                    }
                    if waterOnThisCrate {
                        applySupportDeltaToCharacter(&world.watergirl, delta: crateDelta, world: world)
                    }
                }
            }

            // Carry direct character riders cleanly with wall-stop safety.
            if fireIsRider {
                carryCharacterWithPlatform(&world.fireboy, platformID: platID, newPlatTop: newRect.maxY, delta: proposedDelta, world: world)
            }
            if waterIsRider {
                carryCharacterWithPlatform(&world.watergirl, platformID: platID, newPlatTop: newRect.maxY, delta: proposedDelta, world: world)
            }

            // Nudge any non-rider in open air/space gently out of `newRect` (we already verified zero crush above).
            if !fireIsRider && world.fireboy.isAlive {
                nudgeNonRiderCharacterOutOfPlatform(&world.fireboy, oldRect: oldRect, newRect: newRect, delta: proposedDelta, world: world)
            }
            if !waterIsRider && world.watergirl.isAlive {
                nudgeNonRiderCharacterOutOfPlatform(&world.watergirl, oldRect: oldRect, newRect: newRect, delta: proposedDelta, world: world)
            }
            for cIdx in world.crates.indices {
                let isRiderCrate = cIdx < 64 && (ridingCrateMask & (UInt64(1) << UInt64(cIdx))) != 0
                if !isRiderCrate {
                    nudgeNonRiderCrateOutOfPlatform(crateIndex: cIdx, oldRect: oldRect, newRect: newRect, delta: proposedDelta, world: world)
                }
            }
        }

        if anyPlatformMoved && (world.tickCount % 24 == 0) {
            world.emitCue(.platformSlideTick)
        }
    }

    private static func nextOscillationTarget(platform: inout MovingPlatformRuntimeState) -> Vec2 {
        let spec = platform.spec
        guard spec.closedOrigin.distance(to: spec.openOrigin) > 0.5 else {
            return spec.closedOrigin
        }
        var target = platform.oscillationForward ? spec.openOrigin : spec.closedOrigin
        if platform.origin.distance(to: target) <= 0.05 {
            platform.oscillationForward.toggle()
            target = platform.oscillationForward ? spec.openOrigin : spec.closedOrigin
        }
        return target
    }

    private static func isCharacterRidingPlatform(
        _ char: CharacterState,
        platID: String,
        platRect: Rect2D
    ) -> Bool {
        let overlapX = horizontalOverlap(char.collisionRect, platRect)
        if char.ridingPlatformID == platID && abs(char.position.y - platRect.maxY) <= 6.8 && overlapX >= 2.0 && char.velocity.y <= 25.0 {
            return true
        }
        return char.velocity.y <= 20.0 &&
            abs(char.position.y - platRect.maxY) <= max(riderVerticalSnapTolerance, 6.5) &&
            overlapX >= riderMinHorizontalOverlap
    }

    private static func isCrateRidingPlatform(
        _ crate: PushBoxRuntimeState,
        platID: String,
        platRect: Rect2D
    ) -> Bool {
        let overlapX = horizontalOverlap(crate.rect, platRect)
        if crate.ridingPlatformID == platID && abs(crate.position.y - platRect.maxY) <= 6.8 && overlapX >= 2.0 && crate.velocity.y <= 25.0 {
            return true
        }
        return crate.velocity.y <= 20.0 &&
            abs(crate.position.y - platRect.maxY) <= max(riderVerticalSnapTolerance, 6.5) &&
            overlapX >= riderMinHorizontalOverlap
    }

    private static func isCharacterStandingOnRect(_ char: CharacterState, supportRect: Rect2D) -> Bool {
        char.velocity.y <= 20.0 &&
        abs(char.position.y - supportRect.maxY) <= riderVerticalSnapTolerance &&
        horizontalOverlap(char.collisionRect, supportRect) >= 3.5
    }

    private static func wouldPlatformMoveCauseCrush(
        platformIndex: Int,
        oldRect: Rect2D,
        newRect: Rect2D,
        delta: Vec2,
        fireIsRider: Bool,
        waterIsRider: Bool,
        ridingCrateMask: UInt64,
        world: TempleWorld
    ) -> Bool {
        // 1. Check rising platform crushing top riders (characters, crates, or characters stacked on crates) into ceiling/obstacles.
        if delta.y > 0.0 {
            if fireIsRider {
                let liftedPos = Vec2(world.fireboy.position.x, newRect.maxY)
                let testRect = Rect2D.fromBottomCenter(liftedPos, width: TempleConstants.characterWidth - 2.0, height: TempleConstants.characterHeight - 1.0)
                if rectHitsSolidCeilingOrPlatform(testRect, ignoringPlatformIndex: platformIndex, world: world) {
                    return true
                }
            }
            if waterIsRider {
                let liftedPos = Vec2(world.watergirl.position.x, newRect.maxY)
                let testRect = Rect2D.fromBottomCenter(liftedPos, width: TempleConstants.characterWidth - 2.0, height: TempleConstants.characterHeight - 1.0)
                if rectHitsSolidCeilingOrPlatform(testRect, ignoringPlatformIndex: platformIndex, world: world) {
                    return true
                }
            }
            if ridingCrateMask != 0 {
                for cIdx in world.crates.indices where cIdx < 64 && (ridingCrateMask & (UInt64(1) << UInt64(cIdx))) != 0 {
                    let liftedCratePos = Vec2(world.crates[cIdx].position.x, newRect.maxY)
                    let testCrateRect = Rect2D.fromBottomCenter(liftedCratePos, width: TempleConstants.crateSize - 2.0, height: TempleConstants.crateSize - 1.0)
                    if rectHitsSolidCeilingOrPlatform(testCrateRect, ignoringPlatformIndex: platformIndex, world: world) {
                        return true
                    }
                    let crateTopAfter = newRect.maxY + TempleConstants.crateSize
                    if !fireIsRider && world.fireboy.isAlive && isCharacterStandingOnRect(world.fireboy, supportRect: world.crates[cIdx].rect) {
                        let stackedFireRect = Rect2D.fromBottomCenter(
                            Vec2(world.fireboy.position.x, crateTopAfter),
                            width: TempleConstants.characterWidth - 2.0,
                            height: TempleConstants.characterHeight - 1.0
                        )
                        if rectHitsSolidCeilingOrPlatform(stackedFireRect, ignoringPlatformIndex: platformIndex, world: world) {
                            return true
                        }
                    }
                    if !waterIsRider && world.watergirl.isAlive && isCharacterStandingOnRect(world.watergirl, supportRect: world.crates[cIdx].rect) {
                        let stackedWaterRect = Rect2D.fromBottomCenter(
                            Vec2(world.watergirl.position.x, crateTopAfter),
                            width: TempleConstants.characterWidth - 2.0,
                            height: TempleConstants.characterHeight - 1.0
                        )
                        if rectHitsSolidCeilingOrPlatform(stackedWaterRect, ignoringPlatformIndex: platformIndex, world: world) {
                            return true
                        }
                    }
                }
            }
        }

        // 2. Check non-rider characters swept by descending or horizontally sliding platform.
        if !fireIsRider && world.fireboy.isAlive {
            if wouldSweptPlatformCrushEntity(
                entityBottomCenter: world.fireboy.position,
                entityWidth: TempleConstants.characterWidth,
                entityHeight: TempleConstants.characterHeight,
                entityGrounded: world.fireboy.isGrounded,
                oldPlatRect: oldRect,
                newPlatRect: newRect,
                delta: delta,
                ignoringPlatformIndex: platformIndex,
                ignoringCrateIndex: nil,
                world: world
            ) {
                return true
            }
        }

        if !waterIsRider && world.watergirl.isAlive {
            if wouldSweptPlatformCrushEntity(
                entityBottomCenter: world.watergirl.position,
                entityWidth: TempleConstants.characterWidth,
                entityHeight: TempleConstants.characterHeight,
                entityGrounded: world.watergirl.isGrounded,
                oldPlatRect: oldRect,
                newPlatRect: newRect,
                delta: delta,
                ignoringPlatformIndex: platformIndex,
                ignoringCrateIndex: nil,
                world: world
            ) {
                return true
            }
        }

        // 3. Check non-rider crates swept by descending or horizontally sliding platform.
        for cIdx in world.crates.indices {
            let isRiderCrate = cIdx < 64 && (ridingCrateMask & (UInt64(1) << UInt64(cIdx))) != 0
            if isRiderCrate { continue }
            if wouldSweptPlatformCrushEntity(
                entityBottomCenter: world.crates[cIdx].position,
                entityWidth: TempleConstants.crateSize,
                entityHeight: TempleConstants.crateSize,
                entityGrounded: world.crates[cIdx].isGrounded,
                oldPlatRect: oldRect,
                newPlatRect: newRect,
                delta: delta,
                ignoringPlatformIndex: platformIndex,
                ignoringCrateIndex: cIdx,
                world: world
            ) {
                return true
            }
        }

        return false
    }

    private static func wouldSweptPlatformCrushEntity(
        entityBottomCenter: Vec2,
        entityWidth: Double,
        entityHeight: Double,
        entityGrounded: Bool,
        oldPlatRect: Rect2D,
        newPlatRect: Rect2D,
        delta: Vec2,
        ignoringPlatformIndex: Int,
        ignoringCrateIndex: Int?,
        world: TempleWorld
    ) -> Bool {
        let entityRect = Rect2D.fromBottomCenter(entityBottomCenter, width: entityWidth, height: entityHeight)
        let shrunkEntity = entityRect.insetBy(dx: 1.0, dy: 0.75)
        guard newPlatRect.intersects(shrunkEntity) else { return false }

        // If entity is mostly above platform top (landing from above onto a rising platform), lifting it is safe unless ceiling blocks it.
        if entityBottomCenter.y >= oldPlatRect.maxY - 5.0 && delta.y >= 0.0 {
            let liftedRect = Rect2D.fromBottomCenter(
                Vec2(entityBottomCenter.x, newPlatRect.maxY),
                width: entityWidth - 2.0,
                height: entityHeight - 1.0
            )
            return rectHitsSolidCeilingOrPlatform(liftedRect, ignoringPlatformIndex: ignoringPlatformIndex, world: world)
        }

        // Primarily vertical downward squeeze (elevator/gate descending onto entity below).
        let overlapLeft = entityRect.maxX - oldPlatRect.minX
        let overlapRight = oldPlatRect.maxX - entityRect.minX
        let wasHorizontallyInside = overlapLeft > 3.0 && overlapRight > 3.0

        if delta.y < -1e-5 && wasHorizontallyInside && entityRect.minY < oldPlatRect.minY + 2.0 {
            if entityGrounded {
                return true
            }
            let pushedBottomY = newPlatRect.minY - entityHeight
            if pushedBottomY < 0.0 {
                return true
            }
            let pushedRect = Rect2D.fromBottomCenter(
                Vec2(entityBottomCenter.x, pushedBottomY),
                width: entityWidth - 2.0,
                height: entityHeight - 1.0
            )
            if rectIntersectsAnyObstacle(
                pushedRect,
                entityBottomY: pushedBottomY,
                ignoringPlatformIndex: ignoringPlatformIndex,
                ignoringCrateIndex: ignoringCrateIndex,
                world: world
            ) {
                return true
            }
            return false
        }

        // Horizontal push by sliding gate/platform side.
        if abs(delta.x) > 1e-5 {
            let halfW = entityWidth * 0.5
            let pushedCenterX = delta.x > 0 ? (newPlatRect.maxX + halfW + 0.1) : (newPlatRect.minX - halfW - 0.1)
            let pushedRect = Rect2D.fromBottomCenter(
                Vec2(pushedCenterX, entityBottomCenter.y + 1.0),
                width: entityWidth - 1.5,
                height: entityHeight - 2.0
            )
            if rectIntersectsAnyObstacle(
                pushedRect,
                entityBottomY: entityBottomCenter.y,
                ignoringPlatformIndex: ignoringPlatformIndex,
                ignoringCrateIndex: ignoringCrateIndex,
                world: world
            ) {
                return true
            }
            return false
        }

        return true
    }

    private static func carryCharacterWithPlatform(
        _ char: inout CharacterState,
        platformID: String,
        newPlatTop: Double,
        delta: Vec2,
        world: TempleWorld
    ) {
        char.position.y = newPlatTop
        if char.velocity.y < 0.0 {
            char.velocity.y = 0.0
        }
        char.isGrounded = true
        char.coyoteTimer = TempleConstants.coyoteTimeSeconds
        char.ridingPlatformID = platformID

        if abs(delta.x) > 1e-6 {
            moveCharacterHorizontallySafely(&char, targetX: char.position.x + delta.x, world: world)
        }
    }

    private static func carryCrateWithPlatform(
        crateIndex: Int,
        platformID: String,
        newPlatTop: Double,
        delta: Vec2,
        world: TempleWorld
    ) {
        world.crates[crateIndex].position.y = newPlatTop
        if world.crates[crateIndex].velocity.y < 0.0 {
            world.crates[crateIndex].velocity.y = 0.0
        }
        world.crates[crateIndex].isGrounded = true
        world.crates[crateIndex].ridingPlatformID = platformID

        if abs(delta.x) > 1e-6 {
            let desiredX = world.crates[crateIndex].position.x + delta.x
            world.crates[crateIndex].position.x = clampCrateHorizontalMove(
                crateIndex: crateIndex,
                fromX: world.crates[crateIndex].position.x,
                toX: desiredX,
                atY: world.crates[crateIndex].position.y,
                world: world
            )
        }
    }

    private static func applySupportDeltaToCharacter(
        _ char: inout CharacterState,
        delta: Vec2,
        world: TempleWorld
    ) {
        if abs(delta.y) > 1e-6 {
            let candidateY = char.position.y + delta.y
            let testRect = Rect2D.fromBottomCenter(
                Vec2(char.position.x, candidateY),
                width: TempleConstants.characterWidth - 2.0,
                height: TempleConstants.characterHeight - 1.0
            )
            if delta.y < 0 || !rectHitsSolidCeilingOrPlatform(testRect, ignoringPlatformIndex: nil, world: world) {
                char.position.y = candidateY
            }
        }
        if abs(delta.x) > 1e-6 {
            moveCharacterHorizontallySafely(&char, targetX: char.position.x + delta.x, world: world)
        }
    }

    private static func nudgeNonRiderCharacterOutOfPlatform(
        _ char: inout CharacterState,
        oldRect: Rect2D,
        newRect: Rect2D,
        delta: Vec2,
        world: TempleWorld
    ) {
        let cRect = char.collisionRect
        guard newRect.intersects(cRect.insetBy(dx: 0.5, dy: 0.5)) else { return }

        let halfW = TempleConstants.characterWidth * 0.5
        if char.position.y >= oldRect.maxY - 5.0 && delta.y >= 0.0 {
            char.position.y = newRect.maxY
            char.velocity.y = max(0.0, char.velocity.y)
            char.isGrounded = true
            return
        }

        let overlapLeft = cRect.maxX - oldRect.minX
        let overlapRight = oldRect.maxX - cRect.minX
        if delta.y < 0.0 && overlapLeft > 3.0 && overlapRight > 3.0 && cRect.minY < oldRect.minY + 2.0 {
            char.position.y = newRect.minY - TempleConstants.characterHeight
            char.velocity.y = min(char.velocity.y, 0.0)
        } else if delta.x > 0.0 {
            moveCharacterHorizontallySafely(&char, targetX: newRect.maxX + halfW + 0.05, world: world)
        } else if delta.x < 0.0 {
            moveCharacterHorizontallySafely(&char, targetX: newRect.minX - halfW - 0.05, world: world)
        }
    }

    private static func nudgeNonRiderCrateOutOfPlatform(
        crateIndex: Int,
        oldRect: Rect2D,
        newRect: Rect2D,
        delta: Vec2,
        world: TempleWorld
    ) {
        let cRect = world.crates[crateIndex].rect
        guard newRect.intersects(cRect.insetBy(dx: 0.5, dy: 0.5)) else { return }

        let halfW = TempleConstants.crateSize * 0.5
        if world.crates[crateIndex].position.y >= oldRect.maxY - 5.0 && delta.y >= 0.0 {
            world.crates[crateIndex].position.y = newRect.maxY
            world.crates[crateIndex].velocity.y = max(0.0, world.crates[crateIndex].velocity.y)
            world.crates[crateIndex].isGrounded = true
            return
        }

        let overlapLeft = cRect.maxX - oldRect.minX
        let overlapRight = oldRect.maxX - cRect.minX
        if delta.y < 0.0 && overlapLeft > 3.0 && overlapRight > 3.0 && cRect.minY < oldRect.minY + 2.0 {
            world.crates[crateIndex].position.y = newRect.minY - TempleConstants.crateSize
            world.crates[crateIndex].velocity.y = min(world.crates[crateIndex].velocity.y, 0.0)
        } else if delta.x > 0.0 {
            world.crates[crateIndex].position.x = clampCrateHorizontalMove(
                crateIndex: crateIndex,
                fromX: world.crates[crateIndex].position.x,
                toX: newRect.maxX + halfW + 0.05,
                atY: world.crates[crateIndex].position.y,
                world: world
            )
        } else if delta.x < 0.0 {
            world.crates[crateIndex].position.x = clampCrateHorizontalMove(
                crateIndex: crateIndex,
                fromX: world.crates[crateIndex].position.x,
                toX: newRect.minX - halfW - 0.05,
                atY: world.crates[crateIndex].position.y,
                world: world
            )
        }
    }

    // MARK: - 4. Rigid-Body Crate Integration & Slope / Tile / Entity Collisions

    private static func detectCharacterPushOnCrate(
        char: CharacterState,
        axis: Double,
        crates: [PushBoxRuntimeState],
        excludingTopCrate: Int?
    ) -> (index: Int, dir: Double)? {
        let cRect = char.collisionRect
        var bestMatch: (index: Int, dir: Double, dist: Double)? = nil

        for idx in crates.indices {
            if excludingTopCrate == idx { continue }
            let boxRect = crates[idx].rect

            // Must align with the side of the crate (not standing on top, not completely below).
            guard char.position.y < boxRect.maxY - 6.0 && cRect.maxY > boxRect.minY + 1.5 else {
                continue
            }

            if char.position.x < crates[idx].position.x {
                let gap = boxRect.minX - cRect.maxX
                let pushingRight = (axis > 0.1) || (char.velocity.x > 20.0 && gap <= 0.5)
                if pushingRight && gap <= 2.5 && gap >= -TempleConstants.characterWidth {
                    let d = abs(gap)
                    if bestMatch.map({ d < $0.dist }) ?? true {
                        bestMatch = (idx, 1.0, d)
                    }
                }
            } else if char.position.x > crates[idx].position.x {
                let gap = cRect.minX - boxRect.maxX
                let pushingLeft = (axis < -0.1) || (char.velocity.x < -20.0 && gap <= 0.5)
                if pushingLeft && gap <= 2.5 && gap >= -TempleConstants.characterWidth {
                    let d = abs(gap)
                    if bestMatch.map({ d < $0.dist }) ?? true {
                        bestMatch = (idx, -1.0, d)
                    }
                }
            }
        }

        if let m = bestMatch {
            return (m.index, m.dir)
        }
        return nil
    }

    private static func stepSingleCrate(
        index: Int,
        rightPusherCount: Int,
        leftPusherCount: Int,
        fireRidingIndex: Int?,
        waterRidingIndex: Int?,
        world: TempleWorld,
        dt: Double
    ) {
        var crate = world.crates[index]
        let surfaceBefore = sampleCrateSupportSurface(
            centerX: crate.position.x,
            bottomY: crate.position.y,
            previousBottomY: crate.previousPosition.y,
            velocityY: crate.velocity.y,
            crateIndex: index,
            world: world
        )

        let onSteepSlopeDir = surfaceBefore.steepSlopeDownhillDir // -1 down-left, +1 down-right, 0 flat/gentle
        let activelyPushedRight = rightPusherCount > 0 && leftPusherCount == 0
        let activelyPushedLeft = leftPusherCount > 0 && rightPusherCount == 0
        let opposingStalemate = rightPusherCount > 0 && leftPusherCount > 0

        if opposingStalemate {
            crate.velocity.x = 0.0
        } else if activelyPushedRight {
            let baseSpeed = (rightPusherCount >= 2) ? TempleConstants.dualPushSpeed : TempleConstants.singlePushSpeed
            let uphillFactor = (onSteepSlopeDir < 0) ? 0.78 : 1.0
            crate.velocity.x = baseSpeed * uphillFactor
        } else if activelyPushedLeft {
            let baseSpeed = (leftPusherCount >= 2) ? TempleConstants.dualPushSpeed : TempleConstants.singlePushSpeed
            let uphillFactor = (onSteepSlopeDir > 0) ? 0.78 : 1.0
            crate.velocity.x = -baseSpeed * uphillFactor
        } else if crate.isGrounded {
            if onSteepSlopeDir != 0 {
                // Smooth downhill slide on 45° stone ramps
                let targetSlide = Double(onSteepSlopeDir) * crateMaxSlopeSlideSpeed
                let stepV = crateSteepSlopeAccel * dt
                if crate.velocity.x < targetSlide {
                    crate.velocity.x = min(targetSlide, crate.velocity.x + stepV)
                } else {
                    crate.velocity.x = max(targetSlide, crate.velocity.x - stepV)
                }
            } else {
                // Crisp wooden friction on flat stone / platforms / gentle ramps so button placement never overshoots
                let decel = crateFlatFriction * dt
                if crate.velocity.x > 0 {
                    crate.velocity.x = max(0.0, crate.velocity.x - decel)
                } else if crate.velocity.x < 0 {
                    crate.velocity.x = min(0.0, crate.velocity.x + decel)
                }
            }
        } else {
            let decel = crateAirDrag * dt
            if crate.velocity.x > 0 {
                crate.velocity.x = max(0.0, crate.velocity.x - decel)
            } else if crate.velocity.x < 0 {
                crate.velocity.x = min(0.0, crate.velocity.x + decel)
            }
        }

        // Horizontal displacement with wall, platform, crate-to-crate, and anti-pin-character clamping.
        let desiredX = crate.position.x + crate.velocity.x * dt
        let clampedX = clampCrateHorizontalMove(
            crateIndex: index,
            fromX: crate.position.x,
            toX: desiredX,
            atY: crate.position.y,
            preventPinningCharacters: !(activelyPushedRight || activelyPushedLeft),
            fireRidingIndex: fireRidingIndex,
            waterRidingIndex: waterRidingIndex,
            world: world
        )
        if abs(clampedX - desiredX) > 1e-4 {
            crate.velocity.x = 0.0
        }
        crate.position.x = clampedX

        // Vertical integration & seamless slope/surface snap.
        let wasGrounded = crate.isGrounded
        crate.velocity.y = max(TempleConstants.maxFallSpeed, crate.velocity.y + TempleConstants.gravity * dt)
        var proposedY = crate.position.y + crate.velocity.y * dt

        // Ceiling clamp if moving upward.
        if crate.velocity.y > 0.0 {
            let testTopRect = Rect2D.fromBottomCenter(
                Vec2(crate.position.x, proposedY),
                width: TempleConstants.crateSize - 2.0,
                height: TempleConstants.crateSize
            )
            if let ceilingBottomY = lowestCeilingAboveCrate(rect: testTopRect, world: world),
               proposedY + TempleConstants.crateSize > ceilingBottomY {
                proposedY = ceilingBottomY - TempleConstants.crateSize
                crate.velocity.y = 0.0
            }
        }

        let support = sampleCrateSupportSurface(
            centerX: crate.position.x,
            bottomY: proposedY,
            previousBottomY: crate.position.y,
            velocityY: crate.velocity.y,
            crateIndex: index,
            world: world
        )

        // Downhill / uphill slope stickiness when already grounded so crates never micro-hop on 45° ramps.
        let snapDownAllowance: Double = (wasGrounded && crate.velocity.y <= 0.0) ? 10.0 : 1.5
        if let floorY = support.height,
           proposedY <= floorY + snapDownAllowance &&
           proposedY >= floorY - 18.0 &&
           crate.velocity.y <= 5.0 {
            crate.position.y = floorY
            crate.velocity.y = 0.0
            crate.isGrounded = true
            crate.ridingPlatformID = support.platformID
        } else if let floorY = support.height, proposedY < floorY && crate.velocity.y <= 0.0 {
            crate.position.y = floorY
            crate.velocity.y = 0.0
            crate.isGrounded = true
            crate.ridingPlatformID = support.platformID
        } else {
            crate.position.y = max(0.0, proposedY)
            crate.isGrounded = false
            crate.ridingPlatformID = nil
        }

        world.crates[index] = crate
    }

    private struct CrateSurfaceSample {
        let height: Double?
        let platformID: String?
        let steepSlopeDownhillDir: Int // -1 = slides left, +1 = slides right, 0 = flat/gentle
    }

    private static func sampleCrateSupportSurface(
        centerX: Double,
        bottomY: Double,
        previousBottomY: Double,
        velocityY: Double,
        crateIndex: Int,
        world: TempleWorld
    ) -> CrateSurfaceSample {
        let halfSpan = TempleConstants.crateSize * 0.5 - 1.0 // 13.0u
        let footSupportHalfSpan = 9.5

        var bestY: Double? = nil
        var bestPlatformID: String? = nil
        var bestSlopeDir: Int = 0
        var centerMatchedSlope = false

        @inline(__always)
        func isBuriedStone(col: Int, row: Int) -> Bool {
            guard row + 1 < TempleConstants.gridRows else { return true }
            let above = world.level.tile(col: col, row: row + 1)
            return above == .stone || above.isFloorSlope
        }

        @inline(__always)
        func considerTileColumn(sampleX: Double, flatOnly: Bool) {
            let col = Int(floor(sampleX / TempleConstants.tileSize))
            guard col >= 0 && col < TempleConstants.gridCols else { return }
            let localX = sampleX - Double(col) * TempleConstants.tileSize

            let minRow = max(0, Int(floor((bottomY - 16.0) / TempleConstants.tileSize)))
            let maxRow = min(TempleConstants.gridRows - 1, Int(floor((max(bottomY, previousBottomY) + 16.0) / TempleConstants.tileSize)))
            guard minRow <= maxRow else { return }

            for row in minRow...maxRow {
                let kind = world.level.tile(col: col, row: row)
                if flatOnly && kind != .stone && kind != .oneWayPlatform {
                    continue
                }
                if kind == .stone && isBuriedStone(col: col, row: row) {
                    continue
                }
                guard let surfOffset = kind.surfaceOffset(atLocalX: localX) else { continue }
                let surfaceY = Double(row) * TempleConstants.tileSize + surfOffset

                if kind == .oneWayPlatform {
                    // Passable from below; only supports when descending from at or above ledge top.
                    guard velocityY <= 5.0 && previousBottomY >= surfaceY - 4.0 else { continue }
                } else if kind == .stone {
                    // Ignore internal roof blocks whose top is far above the crate's feet unless stepping up a slope seam.
                    guard surfaceY <= max(bottomY, previousBottomY) + crateSlopeStepUpTolerance else { continue }
                } else {
                    guard surfaceY <= max(bottomY, previousBottomY) + 18.0 else { continue }
                }

                if bestY.map({ surfaceY > $0 }) ?? true {
                    bestY = surfaceY
                    bestPlatformID = nil
                    switch kind {
                    case .slopeUpRight:
                        bestSlopeDir = -1
                    case .slopeUpLeft:
                        bestSlopeDir = 1
                    default:
                        bestSlopeDir = 0
                    }
                    if kind.isFloorSlope && !flatOnly {
                        centerMatchedSlope = true
                    }
                }
            }
        }

        // 1. Center spine is authoritative for diagonal slopes & recessed pool basins (prevents trailing-heel hang at top of ramps).
        considerTileColumn(sampleX: centerX, flatOnly: false)

        // 2. Foot-edge flat ledge support (±9.5u) when center is not actively tracking a slope.
        if !centerMatchedSlope {
            considerTileColumn(sampleX: centerX - footSupportHalfSpan, flatOnly: true)
            considerTileColumn(sampleX: centerX + footSupportHalfSpan, flatOnly: true)
        }

        let testCrateRect = Rect2D(
            x: centerX - halfSpan,
            y: bottomY,
            width: halfSpan * 2.0,
            height: TempleConstants.crateSize
        )

        // Check moving platforms as walkable support.
        for plat in world.platforms {
            let pRect = plat.rect
            guard horizontalOverlap(testCrateRect, pRect) >= 3.0 else { continue }
            let pTop = pRect.maxY
            if pTop <= max(bottomY, previousBottomY) + 6.0 {
                if bestY.map({ pTop >= $0 - 0.01 }) ?? true {
                    bestY = pTop
                    bestPlatformID = plat.spec.id
                    bestSlopeDir = 0
                }
            }
        }

        // Check other crates below as stackable support.
        for otherIdx in world.crates.indices where otherIdx != crateIndex {
            let oRect = world.crates[otherIdx].rect
            guard horizontalOverlap(testCrateRect, oRect) >= 3.0 else { continue }
            let oTop = oRect.maxY
            if oTop <= max(bottomY, previousBottomY) + 6.0 {
                if bestY.map({ oTop > $0 }) ?? true {
                    bestY = oTop
                    bestPlatformID = nil
                    bestSlopeDir = 0
                }
            }
        }

        return CrateSurfaceSample(height: bestY, platformID: bestPlatformID, steepSlopeDownhillDir: bestSlopeDir)
    }

    private static func clampCrateHorizontalMove(
        crateIndex: Int,
        fromX: Double,
        toX: Double,
        atY: Double,
        preventPinningCharacters: Bool = false,
        fireRidingIndex: Int? = nil,
        waterRidingIndex: Int? = nil,
        world: TempleWorld
    ) -> Double {
        let halfW = TempleConstants.crateSize * 0.5
        let minWorldX = halfW + 0.5
        let maxWorldX = TempleConstants.logicalWidth - halfW - 0.5
        var clampedX = min(max(toX, minWorldX), maxWorldX)
        let dx = clampedX - fromX
        guard abs(dx) > 1e-7 else { return fromX }

        // If crate is climbing an adjacent slope, allow smooth vertical step-up clearance for the lower body.
        let lowerClearance = crateSlopeStepUpTolerance
        let bodyBottom = atY + lowerClearance
        let bodyTop = atY + TempleConstants.crateSize - 1.0

        let minRow = max(0, Int(floor(bodyBottom / TempleConstants.tileSize)))
        let maxRow = min(TempleConstants.gridRows - 1, Int(floor(bodyTop / TempleConstants.tileSize)))

        if dx > 0 {
            let startCol = max(0, Int(floor((fromX + halfW - 1.0) / TempleConstants.tileSize)))
            let endCol = min(TempleConstants.gridCols - 1, Int(floor((clampedX + halfW) / TempleConstants.tileSize)))
            if startCol <= endCol && minRow <= maxRow {
                for col in startCol...endCol {
                    let wallLeft = Double(col) * TempleConstants.tileSize
                    guard wallLeft >= fromX + halfW - 1.5 else { continue }
                    for row in minRow...maxRow {
                        let kind = world.level.tile(col: col, row: row)
                        if isTileBlockingCrateHorizontally(kind: kind, movingRight: true, col: col, row: row, crateBottomY: atY, world: world) {
                            clampedX = min(clampedX, wallLeft - halfW)
                        }
                    }
                }
            }

            for plat in world.platforms {
                let pRect = plat.rect
                if pRect.maxY > atY + 4.0 && pRect.minY < bodyTop && pRect.minX >= fromX + halfW - 2.0 {
                    clampedX = min(clampedX, pRect.minX - halfW)
                }
            }

            for otherIdx in world.crates.indices where otherIdx != crateIndex {
                let oRect = world.crates[otherIdx].rect
                if oRect.maxY > atY + 4.0 && oRect.minY < bodyTop && oRect.minX >= fromX + halfW - 2.0 {
                    clampedX = min(clampedX, oRect.minX - halfW)
                }
            }

            if preventPinningCharacters {
                if fireRidingIndex != crateIndex && world.fireboy.isAlive {
                    clampedX = preventCratePinningCharacterRight(crateY: atY, fromX: fromX, proposedX: clampedX, char: world.fireboy, world: world)
                }
                if waterRidingIndex != crateIndex && world.watergirl.isAlive {
                    clampedX = preventCratePinningCharacterRight(crateY: atY, fromX: fromX, proposedX: clampedX, char: world.watergirl, world: world)
                }
            }
        } else {
            let startCol = max(0, Int(floor((clampedX - halfW) / TempleConstants.tileSize)))
            let endCol = min(TempleConstants.gridCols - 1, Int(floor((fromX - halfW + 1.0) / TempleConstants.tileSize)))
            if startCol <= endCol && minRow <= maxRow {
                for col in (startCol...endCol).reversed() {
                    let wallRight = Double(col + 1) * TempleConstants.tileSize
                    guard wallRight <= fromX - halfW + 1.5 else { continue }
                    for row in minRow...maxRow {
                        let kind = world.level.tile(col: col, row: row)
                        if isTileBlockingCrateHorizontally(kind: kind, movingRight: false, col: col, row: row, crateBottomY: atY, world: world) {
                            clampedX = max(clampedX, wallRight + halfW)
                        }
                    }
                }
            }

            for plat in world.platforms {
                let pRect = plat.rect
                if pRect.maxY > atY + 4.0 && pRect.minY < bodyTop && pRect.maxX <= fromX - halfW + 2.0 {
                    clampedX = max(clampedX, pRect.maxX + halfW)
                }
            }

            for otherIdx in world.crates.indices where otherIdx != crateIndex {
                let oRect = world.crates[otherIdx].rect
                if oRect.maxY > atY + 4.0 && oRect.minY < bodyTop && oRect.maxX <= fromX - halfW + 2.0 {
                    clampedX = max(clampedX, oRect.maxX + halfW)
                }
            }

            if preventPinningCharacters {
                if fireRidingIndex != crateIndex && world.fireboy.isAlive {
                    clampedX = preventCratePinningCharacterLeft(crateY: atY, fromX: fromX, proposedX: clampedX, char: world.fireboy, world: world)
                }
                if waterRidingIndex != crateIndex && world.watergirl.isAlive {
                    clampedX = preventCratePinningCharacterLeft(crateY: atY, fromX: fromX, proposedX: clampedX, char: world.watergirl, world: world)
                }
            }
        }

        return clampedX
    }

    private static func isTileBlockingCrateHorizontally(
        kind: TileKind,
        movingRight: Bool,
        col: Int,
        row: Int,
        crateBottomY: Double,
        world: TempleWorld
    ) -> Bool {
        let tileBottom = Double(row) * TempleConstants.tileSize
        let tileTop = tileBottom + TempleConstants.tileSize
        switch kind {
        case .stone:
            if movingRight {
                let leftNeighbor = world.level.tile(col: col - 1, row: row)
                if (leftNeighbor == .slopeUpRight || leftNeighbor == .halfSlopeUpRightHigh) && crateBottomY >= tileBottom - 4.0 {
                    return false
                }
            } else {
                let rightNeighbor = world.level.tile(col: col + 1, row: row)
                if (rightNeighbor == .slopeUpLeft || rightNeighbor == .halfSlopeUpLeftHigh) && crateBottomY >= tileBottom - 4.0 {
                    return false
                }
            }
            return tileTop > crateBottomY + crateSlopeStepUpTolerance
        case .ceilingBevelLeft, .ceilingBevelRight:
            return tileTop > crateBottomY + 8.0
        case .slopeUpLeft, .halfSlopeUpLeftHigh:
            // Exposed high vertical cliff face on the LEFT side of a freestanding `\` slope tile.
            let leftNeighbor = world.level.tile(col: col - 1, row: row)
            if movingRight && (leftNeighbor == .empty || leftNeighbor.isPool) && crateBottomY + crateSlopeStepUpTolerance < tileTop {
                return true
            }
            return false
        case .slopeUpRight, .halfSlopeUpRightHigh:
            // Exposed high vertical cliff face on the RIGHT side of a freestanding `/` slope tile.
            let rightNeighbor = world.level.tile(col: col + 1, row: row)
            if !movingRight && (rightNeighbor == .empty || rightNeighbor.isPool) && crateBottomY + crateSlopeStepUpTolerance < tileTop {
                return true
            }
            return false
        default:
            return false
        }
    }

    private static func preventCratePinningCharacterRight(
        crateY: Double,
        fromX: Double,
        proposedX: Double,
        char: CharacterState,
        world: TempleWorld
    ) -> Double {
        let halfCrate = TempleConstants.crateSize * 0.5
        let cRect = char.collisionRect
        guard char.position.y < crateY + TempleConstants.crateSize - 6.0 && cRect.maxY > crateY + 2.0 else {
            return proposedX
        }
        guard cRect.minX >= fromX + halfCrate - 3.0 && proposedX + halfCrate > cRect.minX else {
            return proposedX
        }
        let pushedCharX = (proposedX + halfCrate) + TempleConstants.characterWidth * 0.5 + 0.2
        let testCharRect = Rect2D.fromBottomCenter(
            Vec2(pushedCharX, char.position.y + 4.0),
            width: TempleConstants.characterWidth - 1.5,
            height: TempleConstants.characterHeight - 6.0
        )
        if rectIntersectsAnyObstacle(testCharRect, entityBottomY: char.position.y, ignoringPlatformIndex: nil, ignoringCrateIndex: nil, world: world) {
            return min(proposedX, cRect.minX - halfCrate)
        }
        return proposedX
    }

    private static func preventCratePinningCharacterLeft(
        crateY: Double,
        fromX: Double,
        proposedX: Double,
        char: CharacterState,
        world: TempleWorld
    ) -> Double {
        let halfCrate = TempleConstants.crateSize * 0.5
        let cRect = char.collisionRect
        guard char.position.y < crateY + TempleConstants.crateSize - 6.0 && cRect.maxY > crateY + 2.0 else {
            return proposedX
        }
        guard cRect.maxX <= fromX - halfCrate + 3.0 && proposedX - halfCrate < cRect.maxX else {
            return proposedX
        }
        let pushedCharX = (proposedX - halfCrate) - TempleConstants.characterWidth * 0.5 - 0.2
        let testCharRect = Rect2D.fromBottomCenter(
            Vec2(pushedCharX, char.position.y + 4.0),
            width: TempleConstants.characterWidth - 1.5,
            height: TempleConstants.characterHeight - 6.0
        )
        if rectIntersectsAnyObstacle(testCharRect, entityBottomY: char.position.y, ignoringPlatformIndex: nil, ignoringCrateIndex: nil, world: world) {
            return max(proposedX, cRect.maxX + halfCrate)
        }
        return proposedX
    }

    private static func resolveCharacterCrateContacts(
        _ char: inout CharacterState,
        preCratePositions: InlineVec8,
        world: TempleWorld
    ) {
        guard char.isAlive else { return }
        let charHalfW = TempleConstants.characterWidth * 0.5

        for idx in world.crates.indices {
            let boxRect = world.crates[idx].rect
            let oldBoxTop = preCratePositions[idx].y + TempleConstants.crateSize
            let cRect = char.collisionRect

            // 1. Landing / standing cleanly on top of crate (enables 3-tile 96u jumps reliably).
            let overlapX = horizontalOverlap(cRect, boxRect)
            if overlapX >= 3.0 &&
                char.velocity.y <= 0.0 &&
                char.previousPosition.y >= oldBoxTop - 4.5 &&
                char.position.y <= boxRect.maxY + 1.5 &&
                char.position.y >= boxRect.maxY - 10.0 {
                char.position.y = boxRect.maxY
                char.velocity.y = 0.0
                char.isGrounded = true
                char.coyoteTimer = TempleConstants.coyoteTimeSeconds
                continue
            }

            // 2. Side separation if character overlaps crate body horizontally.
            let updatedCRect = char.collisionRect
            guard updatedCRect.intersects(boxRect) else { continue }
            guard char.position.y < boxRect.maxY - 5.0 && updatedCRect.maxY > boxRect.minY + 2.0 else { continue }

            if char.position.x <= world.crates[idx].position.x {
                let targetX = boxRect.minX - charHalfW
                moveCharacterHorizontallySafely(&char, targetX: targetX, world: world)
                if char.velocity.x > 0 { char.velocity.x = 0 }
            } else {
                let targetX = boxRect.maxX + charHalfW
                moveCharacterHorizontallySafely(&char, targetX: targetX, world: world)
                if char.velocity.x < 0 { char.velocity.x = 0 }
            }
        }
    }

    private static func moveCharacterHorizontallySafely(
        _ char: inout CharacterState,
        targetX: Double,
        world: TempleWorld
    ) {
        let halfW = TempleConstants.characterWidth * 0.5
        let clampedTarget = min(max(targetX, halfW + 0.5), TempleConstants.logicalWidth - halfW - 0.5)
        let dx = clampedTarget - char.position.x
        guard abs(dx) > 1e-6 else { return }

        var allowedX = clampedTarget
        let curCol = max(0, min(TempleConstants.gridCols - 1, Int(floor(char.position.x / TempleConstants.tileSize))))
        let curRow = max(0, min(TempleConstants.gridRows - 1, Int(floor(max(0.0, char.position.y) / TempleConstants.tileSize))))
        let curTile = world.level.tile(col: curCol, row: curRow)
        let onSlopeOrPool = char.isOnSlope || curTile.isFloorSlope || curTile.isPool
        let footClearance = onSlopeOrPool ? 13.0 : 6.0
        let bottomY = char.position.y + footClearance
        let topY = char.position.y + TempleConstants.characterHeight - 1.5
        let minRow = max(0, Int(floor(bottomY / TempleConstants.tileSize)))
        let maxRow = min(TempleConstants.gridRows - 1, Int(floor(topY / TempleConstants.tileSize)))

        if dx > 0 {
            let startCol = max(0, Int(floor((char.position.x + halfW - 1.0) / TempleConstants.tileSize)))
            let endCol = min(TempleConstants.gridCols - 1, Int(floor((allowedX + halfW) / TempleConstants.tileSize)))
            if startCol <= endCol && minRow <= maxRow {
                for col in startCol...endCol {
                    let wallLeft = Double(col) * TempleConstants.tileSize
                    guard wallLeft >= char.position.x + halfW - 1.5 else { continue }
                    for row in minRow...maxRow {
                        let kind = world.level.tile(col: col, row: row)
                        if kind == .stone {
                            let leftNeighbor = world.level.tile(col: col - 1, row: row)
                            if (leftNeighbor == .slopeUpRight || leftNeighbor == .halfSlopeUpRightHigh) &&
                                char.position.y >= Double(row) * TempleConstants.tileSize - 4.0 {
                                continue
                            }
                            allowedX = min(allowedX, wallLeft - halfW)
                        } else if kind == .ceilingBevelLeft || kind == .ceilingBevelRight {
                            allowedX = min(allowedX, wallLeft - halfW)
                        }
                    }
                }
            }
            for plat in world.platforms {
                let pRect = plat.rect
                if pRect.maxY > char.position.y + 6.0 && pRect.minY < topY && pRect.minX >= char.position.x + halfW - 2.0 {
                    allowedX = min(allowedX, pRect.minX - halfW)
                }
            }
        } else {
            let startCol = max(0, Int(floor((allowedX - halfW) / TempleConstants.tileSize)))
            let endCol = min(TempleConstants.gridCols - 1, Int(floor((char.position.x - halfW + 1.0) / TempleConstants.tileSize)))
            if startCol <= endCol && minRow <= maxRow {
                for col in (startCol...endCol).reversed() {
                    let wallRight = Double(col + 1) * TempleConstants.tileSize
                    guard wallRight <= char.position.x - halfW + 1.5 else { continue }
                    for row in minRow...maxRow {
                        let kind = world.level.tile(col: col, row: row)
                        if kind == .stone {
                            let rightNeighbor = world.level.tile(col: col + 1, row: row)
                            if (rightNeighbor == .slopeUpLeft || rightNeighbor == .halfSlopeUpLeftHigh) &&
                                char.position.y >= Double(row) * TempleConstants.tileSize - 4.0 {
                                continue
                            }
                            allowedX = max(allowedX, wallRight + halfW)
                        } else if kind == .ceilingBevelLeft || kind == .ceilingBevelRight {
                            allowedX = max(allowedX, wallRight + halfW)
                        }
                    }
                }
            }
            for plat in world.platforms {
                let pRect = plat.rect
                if pRect.maxY > char.position.y + 6.0 && pRect.minY < topY && pRect.maxX <= char.position.x - halfW + 2.0 {
                    allowedX = max(allowedX, pRect.maxX + halfW)
                }
            }
        }

        char.position.x = allowedX

        // Keep grounded character smoothly riding any slope surface entered during horizontal push follow.
        if char.isGrounded {
            let newCol = max(0, min(TempleConstants.gridCols - 1, Int(floor(allowedX / TempleConstants.tileSize))))
            let newRow = max(0, min(TempleConstants.gridRows - 1, Int(floor(max(0.0, char.position.y) / TempleConstants.tileSize))))
            let newTile = world.level.tile(col: newCol, row: newRow)
            if newTile.isFloorSlope,
               let offset = newTile.surfaceOffset(atLocalX: allowedX - Double(newCol) * TempleConstants.tileSize) {
                let surfY = Double(newRow) * TempleConstants.tileSize + offset
                if surfY > char.position.y && surfY <= char.position.y + 13.0 {
                    char.position.y = surfY
                }
            }
        }
    }

    // MARK: - Low-Level Solid / Ceiling / Obstacle Queries

    @inline(__always)
    private static func horizontalOverlap(_ a: Rect2D, _ b: Rect2D) -> Double {
        min(a.maxX, b.maxX) - max(a.minX, b.minX)
    }

    private static func lowestCeilingAboveCrate(rect: Rect2D, world: TempleWorld) -> Double? {
        var lowestY: Double? = nil
        let minCol = max(0, Int(floor(rect.minX / TempleConstants.tileSize)))
        let maxCol = min(TempleConstants.gridCols - 1, Int(floor(rect.maxX / TempleConstants.tileSize)))
        let topRow = min(TempleConstants.gridRows - 1, Int(floor(rect.maxY / TempleConstants.tileSize)))
        let baseRow = max(0, Int(floor((rect.minY + 4.0) / TempleConstants.tileSize)))

        if minCol <= maxCol && baseRow <= topRow {
            for col in minCol...maxCol {
                for row in baseRow...topRow {
                    let kind = world.level.tile(col: col, row: row)
                    if kind == .stone || kind == .ceilingBevelLeft || kind == .ceilingBevelRight {
                        let tileBottom = Double(row) * TempleConstants.tileSize
                        if lowestY.map({ tileBottom < $0 }) ?? true {
                            lowestY = tileBottom
                        }
                    }
                }
            }
        }

        for plat in world.platforms {
            let pRect = plat.rect
            if horizontalOverlap(rect, pRect) > 1.0 && pRect.minY >= rect.minY + 2.0 && pRect.minY < rect.maxY {
                if lowestY.map({ pRect.minY < $0 }) ?? true {
                    lowestY = pRect.minY
                }
            }
        }
        return lowestY
    }

    private static func rectHitsSolidCeilingOrPlatform(
        _ rect: Rect2D,
        ignoringPlatformIndex: Int?,
        world: TempleWorld
    ) -> Bool {
        if rect.maxY > TempleConstants.playfieldHeight {
            return true
        }
        let checkMinY = rect.minY + 8.0
        let checkMaxY = rect.maxY
        guard checkMinY < checkMaxY else { return false }

        let minCol = max(0, Int(floor(rect.minX / TempleConstants.tileSize)))
        let maxCol = min(TempleConstants.gridCols - 1, Int(floor(rect.maxX / TempleConstants.tileSize)))
        let minRow = max(0, Int(floor(checkMinY / TempleConstants.tileSize)))
        let maxRow = min(TempleConstants.gridRows - 1, Int(floor(checkMaxY / TempleConstants.tileSize)))

        if minCol <= maxCol && minRow <= maxRow {
            for col in minCol...maxCol {
                for row in minRow...maxRow {
                    let kind = world.level.tile(col: col, row: row)
                    if kind == .stone || kind == .ceilingBevelLeft || kind == .ceilingBevelRight {
                        return true
                    }
                }
            }
        }

        for idx in world.platforms.indices where idx != ignoringPlatformIndex {
            if rect.intersects(world.platforms[idx].rect) {
                return true
            }
        }
        return false
    }

    private static func rectIntersectsAnyObstacle(
        _ rect: Rect2D,
        entityBottomY: Double,
        ignoringPlatformIndex: Int?,
        ignoringCrateIndex: Int?,
        world: TempleWorld
    ) -> Bool {
        if rect.minX < 0.0 || rect.maxX > TempleConstants.logicalWidth || rect.minY < 0.0 || rect.maxY > TempleConstants.playfieldHeight {
            return true
        }

        let minCol = max(0, Int(floor(rect.minX / TempleConstants.tileSize)))
        let maxCol = min(TempleConstants.gridCols - 1, Int(floor(rect.maxX / TempleConstants.tileSize)))
        let minRow = max(0, Int(floor(rect.minY / TempleConstants.tileSize)))
        let maxRow = min(TempleConstants.gridRows - 1, Int(floor(rect.maxY / TempleConstants.tileSize)))

        if minCol <= maxCol && minRow <= maxRow {
            for col in minCol...maxCol {
                for row in minRow...maxRow {
                    let kind = world.level.tile(col: col, row: row)
                    switch kind {
                    case .empty, .oneWayPlatform:
                        continue
                    case .stone, .ceilingBevelLeft, .ceilingBevelRight:
                        let tileTop = Double(row + 1) * TempleConstants.tileSize
                        if tileTop > entityBottomY + 6.0 {
                            return true
                        }
                    case .slopeUpRight, .slopeUpLeft,
                         .halfSlopeUpRightLow, .halfSlopeUpRightHigh,
                         .halfSlopeUpLeftLow, .halfSlopeUpLeftHigh,
                         .firePool, .waterPool, .greenGooPool:
                        let sampleX = min(max(rect.center.x - Double(col) * TempleConstants.tileSize, 0.0), TempleConstants.tileSize)
                        if let surf = kind.surfaceOffset(atLocalX: sampleX) {
                            let floorY = Double(row) * TempleConstants.tileSize + surf
                            if rect.minY < floorY - 1.5 {
                                return true
                            }
                        }
                    }
                }
            }
        }

        for idx in world.platforms.indices where idx != ignoringPlatformIndex {
            if rect.intersects(world.platforms[idx].rect) {
                return true
            }
        }

        for idx in world.crates.indices where idx != ignoringCrateIndex {
            if rect.intersects(world.crates[idx].rect) {
                return true
            }
        }

        return false
    }
}
