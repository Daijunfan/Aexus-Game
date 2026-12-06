import Foundation

// M5 EXCLUSIVE FILE: CharacterPhysics.swift
// Authentic 120Hz dual-character physics engine for Fireboy & Watergirl 1: The Forest Temple.
// Key physics & game-feel guarantees:
// - Zero-lag horizontal acceleration, crisp quick-turn braking (ground & mid-air), zero sticky walls
// - Authentic slope normal velocity projection: natural uphill climb resistance on 45° & 26.57° stone ramps,
//   brisk downhill glide, downhill slope-jump momentum boost, and rock-solid zero-drift idle parking on slopes
// - 80ms Coyote Time + 100ms Jump Buffer + subtle apex hang cushion + ceiling-corner nudge (zero shaft head-bonk frustration)
// - Complete 6-slope seam continuity (multi-tier staircase backing blocks, exposed 16u/32u ramp cliff guards, zero toe snags)
// - Bidirectional 45° ceiling arch bevels (`[` & `]`) with smooth inward vault deflection
// - Exact crate-top (±7.5u -> >=3.5u overlap) & moving-platform (±8.5u) support alignment with MechanismsAndCrates
// - Fair stone-rimmed elemental pools (dry sloped banks never trigger phantom edge deaths; liquid contact is 100% lethal)
// - Aerodynamic upward wind-shaft fall arrest & top-of-column hover cushion, plus magnetic sanctum doorway centering

public enum CharacterPhysicsEngine {

    // MARK: - Tuning Constants (Derived from TempleConstants)

    private static let halfWidth: Double = TempleConstants.characterWidth * 0.5            // 11.0
    private static let headHalfWidth: Double = TempleConstants.characterWidth * 0.5 - 2.0  // 9.0
    private static let footSupportHalfWidth: Double = 7.5                                  // 11.0 - 7.5 = 3.5u exact crate overlap
    private static let platformSupportHalfWidth: Double = 8.5                              // 11.0 - 8.5 = 2.5u platform overlap
    private static let crateSupportHalfWidth: Double = 7.5                                 // Synced 1:1 with MechanismsAndCrates (3.5u)

    private static let slopeSnapDownTolerance: Double = 10.5
    private static let slopeExitFlatSnapTolerance: Double = 8.5
    private static let flatSnapDownTolerance: Double = 3.8
    private static let poolLipStepAllowance: Double = 13.5
    private static let flatLipStepAllowance: Double = 4.5
    private static let poolBedOffset: Double = 19.8
    private static let poolRimBevelWidth: Double = 11.5

    private static let ceilingCornerGraceMax: Double = 4.5
    private static let shortHopVelocityThreshold: Double = 340.0
    private static let shortHopExtraGravityScale: Double = 1.45
    private static let apexHangVelocityBand: Double = 52.0
    private static let apexGravityScale: Double = 0.92
    private static let maxParticlesCap: Int = 220

    // MARK: - Step 2 Entry Point: Dual-Character 120Hz Kinematics & World Collisions

    public static func stepCharacters(world: TempleWorld, input: PlayerInputBits, dt: Double) {
        stepSingleCharacter(
            &world.fireboy,
            axis: input.fireAxis,
            jumpPressed: input.contains(.fireJump),
            world: world,
            dt: dt,
            seedOffset: 11
        )
        stepSingleCharacter(
            &world.watergirl,
            axis: input.waterAxis,
            jumpPressed: input.contains(.waterJump),
            world: world,
            dt: dt,
            seedOffset: 29
        )
    }

    // MARK: - Step 4 Entry Point: Hazards, Elemental Gems & Dual Exit Doors

    public static func evaluateHazardsGemsAndDoors(world: TempleWorld, dt: Double) {
        guard world.status == .playing || world.status == .doorOpening else { return }

        // 1. Evaluate Fire / Water / Green Goo liquid pool hazards & immune wading ripples
        if checkCharacterPoolInteraction(&world.fireboy, world: world, seedOffset: 101) {
            return
        }
        if checkCharacterPoolInteraction(&world.watergirl, world: world, seedOffset: 211) {
            return
        }

        // 2. Evaluate Red / Blue / Giant-Green diamond collection
        evaluateGemPickups(world: world)

        // 3. Evaluate Fire & Water ancient stone exit doors
        evaluateExitDoors(world: world, dt: dt)
    }

    // MARK: - Single Character 120Hz Sub-Step Pipeline

    private static func stepSingleCharacter(
        _ char: inout CharacterState,
        axis: Double,
        jumpPressed: Bool,
        world: TempleWorld,
        dt: Double,
        seedOffset: UInt32
    ) {
        guard char.isAlive else {
            char.velocity = .zero
            char.pushingCrate = false
            return
        }

        let wasGrounded = char.isGrounded
        let wasOnSlope = char.isOnSlope
        let priorSlopeNormal = char.slopeNormal
        let priorRidingPlatformID = char.ridingPlatformID
        char.pushingCrate = false // Updated in Step 3 by MechanismAndCrateSystem when actively pushing

        // 1. Facing, Slope-Projected Horizontal Target Speed & Quick-Turn Response
        if axis > 0.05 {
            char.facingRight = true
        } else if axis < -0.05 {
            char.facingRight = false
        }

        let clampedAxis = min(max(axis, -1.0), 1.0)
        if world.status == .doorOpening && char.atMatchingDoor && wasGrounded {
            // Once BOTH characters trigger `.doorOpening`, smoothly center & hold them inside their sanctum doorways
            let doorTargetX = (char.element == .fireboy) ? world.level.fireDoor.x : world.level.waterDoor.x
            let offsetToDoor = doorTargetX - char.position.x
            if abs(offsetToDoor) < 0.35 {
                char.position.x = doorTargetX
                char.velocity.x = 0.0
            } else {
                char.velocity.x = min(max(offsetToDoor * 7.5, -95.0), 95.0)
            }
        } else if abs(clampedAxis) > 0.01 {
            var slopeSpeedMultiplier = 1.0
            if wasGrounded && wasOnSlope {
                // `priorSlopeNormal.x` is negative on '/' (up-right) and positive on '\' (up-left).
                // `uphillComponent > 0` means climbing uphill; `< 0` means running downhill.
                let uphillComponent = clampedAxis * (-priorSlopeNormal.x)
                if uphillComponent > 0.05 {
                    // 45° uphill (0.707) -> ~0.802x horizontal (~266 u/s true surface speed instead of 332 u/s warp);
                    // 26.57° uphill (0.447) -> ~0.875x horizontal (~230 u/s 1:1 true surface speed).
                    slopeSpeedMultiplier = max(0.76, 1.0 - uphillComponent * 0.28)
                } else if uphillComponent < -0.05 {
                    // Brisk downhill temple sprint (~1.106x on 45°, ~1.067x on 26.57°)
                    slopeSpeedMultiplier = min(1.12, 1.0 + (-uphillComponent) * 0.15)
                }
            }

            let targetVx = clampedAxis * TempleConstants.maxRunSpeed * slopeSpeedMultiplier
            var accel = wasGrounded ? TempleConstants.groundAcceleration : TempleConstants.airAcceleration
            if clampedAxis * char.velocity.x < -1.0 {
                // Crisp quick-turn braking both on mossy ledges and during mid-air precision adjustments
                accel += wasGrounded ? (TempleConstants.groundFriction * 0.80) : (TempleConstants.airDrag * 0.65)
            }

            if char.velocity.x < targetVx {
                char.velocity.x = min(targetVx, char.velocity.x + accel * dt)
            } else if char.velocity.x > targetVx {
                char.velocity.x = max(targetVx, char.velocity.x - accel * dt)
            }
        } else {
            var drag = wasGrounded ? TempleConstants.groundFriction : TempleConstants.airDrag
            if wasGrounded && char.atMatchingDoor {
                drag *= 1.75
            }
            if char.velocity.x > 0.0 {
                char.velocity.x = max(0.0, char.velocity.x - drag * dt)
            } else if char.velocity.x < 0.0 {
                char.velocity.x = min(0.0, char.velocity.x + drag * dt)
            }

            // Gentle doorway threshold centering when one partner is waiting idle inside their matching door
            if wasGrounded && char.atMatchingDoor && world.status == .playing && abs(char.velocity.x) <= 52.0 {
                let doorTargetX = (char.element == .fireboy) ? world.level.fireDoor.x : world.level.waterDoor.x
                let offsetToDoor = doorTargetX - char.position.x
                if abs(offsetToDoor) <= 15.0 {
                    if abs(offsetToDoor) < 0.30 {
                        char.position.x = doorTargetX
                        char.velocity.x = 0.0
                    } else {
                        char.velocity.x = min(max(offsetToDoor * 5.2, -48.0), 48.0)
                    }
                }
            }
        }

        // 2. Coyote Time (80ms) & Jump Buffer (100ms) + Downhill Slope-Jump Assist
        if jumpPressed && !char.jumpHeld {
            char.jumpBufferTimer = TempleConstants.jumpBufferSeconds
        }
        char.jumpHeld = jumpPressed
        char.coyoteTimer = wasGrounded ? TempleConstants.coyoteTimeSeconds : max(0.0, char.coyoteTimer - dt)

        var jumpedThisTick = false
        let bufferedJumpReady = char.jumpBufferTimer > 0.0 && char.coyoteTimer > 0.0
        let heldGroundedJumpReady = jumpPressed && wasGrounded && char.velocity.y <= 1.0

        if world.status != .doorOpening
            && (bufferedJumpReady || heldGroundedJumpReady)
            && hasImmediateJumpClearance(at: char.position, axis: clampedAxis, world: world) {
            var launchVy = TempleConstants.jumpVelocity

            // Smooth platform momentum inheritance: vertical lift prevents heavy feet on rising elevators,
            // and horizontal shuttle carry prevents sliding off moving bridges when hopping straight up!
            if wasGrounded, let pid = priorRidingPlatformID {
                for plat in world.platforms where plat.spec.id == pid {
                    if dt > 1e-6 {
                        if plat.frameDelta.y > 0.0 {
                            let liftVy = plat.frameDelta.y / dt
                            launchVy += min(20.0, liftVy * 0.12)
                        }
                        if abs(plat.frameDelta.x) > 0.01 {
                            let shuttleVx = plat.frameDelta.x / dt
                            if abs(clampedAxis) <= 0.05 {
                                char.velocity.x = min(max(char.velocity.x + shuttleVx * 0.65, -255.0), 255.0)
                            } else if clampedAxis * shuttleVx > 0.0 {
                                char.velocity.x = min(max(char.velocity.x + shuttleVx * 0.30, -264.0), 264.0)
                            }
                        }
                    }
                    break
                }
            }

            // Authentic Forest Temple downhill slope-jump forward boost
            if wasGrounded && wasOnSlope && abs(clampedAxis) > 0.1 {
                let downhillAlign = clampedAxis * priorSlopeNormal.x
                if downhillAlign > 0.15 {
                    let boost = clampedAxis * (22.0 * min(1.0, downhillAlign / 0.707))
                    char.velocity.x = min(max(char.velocity.x + boost, -264.0), 264.0)
                }
            }

            char.velocity.y = launchVy
            char.isGrounded = false
            char.isOnSlope = false
            char.slopeNormal = Vec2(0.0, 1.0)
            char.ridingPlatformID = nil
            char.coyoteTimer = 0.0
            char.jumpBufferTimer = 0.0
            char.squashStretch = Vec2(0.83, 1.19)
            jumpedThisTick = true
            world.emitCue(char.element == .fireboy ? .jumpFireboy : .jumpWatergirl)
        }
        char.jumpBufferTimer = max(0.0, char.jumpBufferTimer - dt)

        // 3. Gravity (with quick-tap variable jump-cut & subtle apex hang cushion) + Active Wind Zones
        let touchingUpwardWind = isTouchingActiveUpwardWind(char, world: world)
        var effectiveGravity = TempleConstants.gravity
        if !wasGrounded && !touchingUpwardWind {
            if !jumpedThisTick && !jumpPressed && char.velocity.y > shortHopVelocityThreshold {
                // Quick-tap (<85ms) variable short-hop cut for low temple corridors, while >=100ms holds
                // (including 12-tick crate tests & 14-tick AutoSolver macros) keep 100% full 84.2u jump arc!
                effectiveGravity *= (1.0 + shortHopExtraGravityScale)
            } else if abs(char.velocity.y) < apexHangVelocityBand {
                effectiveGravity *= apexGravityScale
            }
        }
        char.velocity.y = max(TempleConstants.maxFallSpeed, char.velocity.y + effectiveGravity * dt)

        let inUpwardWind = applyActiveWindZones(&char, world: world, dt: dt)
        if inUpwardWind && char.velocity.y > 16.0 {
            jumpedThisTick = true
            char.isGrounded = false
            char.isOnSlope = false
            char.ridingPlatformID = nil
        }

        // 4. Horizontal Movement & Wall / Slope-Seam / Arch-Bevel / Gate / Crate Side Resolution
        let preMoveX = char.position.x
        let dx = min(max(char.velocity.x * dt, -14.0), 14.0)
        char.position.x += dx
        char.position.x = min(
            max(char.position.x, halfWidth),
            TempleConstants.logicalWidth - halfWidth
        )

        resolveHorizontalTileCollisions(
            &char,
            preMoveX: preMoveX,
            wasGrounded: wasGrounded,
            wasOnSlope: wasOnSlope,
            world: world
        )
        resolveHorizontalPlatformAndCrateContacts(&char, preMoveX: preMoveX, world: world)

        // 5. Vertical Movement, Corner-Forgiving Ceilings, Slopes, Ledges, Platforms & Crate Tops
        let preMoveY = char.position.y
        let dy = min(max(char.velocity.y * dt, -16.0), 16.0)
        char.position.y += dy
        char.position.y = max(0.0, min(char.position.y, TempleConstants.logicalHeight - TempleConstants.characterHeight))

        resolveCeilingCollisions(&char, preMoveY: preMoveY, axis: clampedAxis, world: world)

        if !jumpedThisTick && char.velocity.y <= 0.0 {
            resolveFloorSlopesPlatformsAndCrates(
                &char,
                preMoveY: preMoveY,
                wasGrounded: wasGrounded,
                wasOnSlope: wasOnSlope,
                world: world
            )
        } else if !jumpedThisTick && wasOnSlope && char.velocity.y <= 30.0 {
            // Keep uphill slope contact glued cleanly unless jumping or lifted by wind
            resolveFloorSlopesPlatformsAndCrates(
                &char,
                preMoveY: preMoveY,
                wasGrounded: wasGrounded,
                wasOnSlope: wasOnSlope,
                world: world
            )
        } else {
            char.isGrounded = false
            char.isOnSlope = false
            char.slopeNormal = Vec2(0.0, 1.0)
            char.ridingPlatformID = nil
        }

        // 6. Procedural Hair/Ponytail Wave, Stride Cycle & Elastic Squash-Stretch Recovery
        let speedAbs = abs(char.velocity.x)
        let airWaveBoost = char.isGrounded ? 0.0 : abs(char.velocity.y) * 0.0085
        char.hairWavePhase += dt * (4.9 + speedAbs * 0.027 + airWaveBoost)
        if char.hairWavePhase > 10_000.0 {
            char.hairWavePhase -= 10_000.0
        }

        if char.isGrounded && speedAbs > 8.0 {
            char.runCyclePhase += dt * speedAbs * 0.070
            if char.runCyclePhase > 10_000.0 {
                char.runCyclePhase -= 10_000.0
            }
        } else if !char.isGrounded {
            char.runCyclePhase += dt * 2.3
        }

        char.squashStretch = char.squashStretch.interpolated(
            to: Vec2(1.0, 1.0),
            alpha: min(1.0, dt * 15.0)
        )

        // Subtle ambient ember/droplet trail on high-speed sprint bursts (strictly capped)
        if char.isGrounded && speedAbs > 210.0 && (world.tickCount % 18 == Int(seedOffset % 18)) {
            if world.particles.count < maxParticlesCap {
                let h = deterministicUnit(tick: world.tickCount, salt: seedOffset)
                let trailKind: VisualParticleKind = (char.element == .fireboy) ? .fireEmber : .waterBubble
                let dirSign = char.facingRight ? -1.0 : 1.0
                world.particles.append(
                    VisualParticle(
                        kind: trailKind,
                        position: Vec2(char.position.x + dirSign * 7.0, char.position.y + 4.0 + h * 6.0),
                        velocity: Vec2(dirSign * (18.0 + h * 20.0), 22.0 + h * 26.0),
                        age: 0.0,
                        lifetime: 0.34,
                        size: 3.2 + h * 1.6,
                        colorSeed: seedOffset &+ UInt32(world.tickCount & 0xFF)
                    )
                )
            }
        }
    }

    // MARK: - Active Wind Zones (Aerodynamic Fall Cushion & Top Hover)

    public static func isWindZoneActive(_ zone: WindZoneSpec, in world: TempleWorld) -> Bool {
        if zone.controlledByTriggerIDs.isEmpty {
            return true
        }
        for triggerID in zone.controlledByTriggerIDs {
            if world.levers.contains(where: { $0.spec.id == triggerID && $0.isOn }) {
                return true
            }
            if world.buttons.contains(where: { $0.spec.id == triggerID && $0.isPressed }) {
                return true
            }
        }
        return false
    }

    @inline(__always)
    private static func isTouchingActiveUpwardWind(_ char: CharacterState, world: TempleWorld) -> Bool {
        guard !world.level.windZones.isEmpty else { return false }
        let cRect = char.collisionRect
        for zone in world.level.windZones where zone.acceleration.y > abs(TempleConstants.gravity) * 0.55 {
            if cRect.intersects(zone.rect) && isWindZoneActive(zone, in: world) {
                return true
            }
        }
        return false
    }

    @discardableResult
    private static func applyActiveWindZones(
        _ char: inout CharacterState,
        world: TempleWorld,
        dt: Double
    ) -> Bool {
        var affectedUpward = false
        let cRect = char.collisionRect
        for zone in world.level.windZones {
            guard cRect.intersects(zone.rect), isWindZoneActive(zone, in: world) else { continue }

            let ax = zone.acceleration.x
            var ay = zone.acceleration.y

            if ay > 400.0 {
                // Aerodynamic upward cushion: rapidly arrest high-speed falls entering a fan column
                if char.velocity.y < 0.0 {
                    ay += (-char.velocity.y) * 5.2
                }

                // Smooth buoyant hover zone near top of upward air shaft so characters step cleanly onto upper ledges
                if zone.rect.height > 32.0 {
                    let distFromTop = zone.rect.maxY - char.position.y
                    if distFromTop < 40.0 {
                        let factor = min(max(distFromTop / 40.0, 0.24), 1.0)
                        let phaseSalt = (char.element == .fireboy) ? 0.0 : 1.85
                        let bobWave = sin(Double(world.tickCount) * 0.075 + phaseSalt) * 26.0
                        ay = ay * factor + bobWave
                        if char.velocity.y > 135.0 * factor {
                            char.velocity.y *= 0.91
                        }
                    }
                }
            }

            char.velocity.x = min(max(char.velocity.x + ax * dt, -340.0), 340.0)
            char.velocity.y = min(max(char.velocity.y + ay * dt, TempleConstants.maxFallSpeed), 305.0)

            if zone.acceleration.y > abs(TempleConstants.gravity) * 0.55 {
                affectedUpward = true
            }
        }
        return affectedUpward
    }

    // MARK: - Horizontal Tile, Slope-Seam & Arch-Bevel Collisions

    private static func resolveHorizontalTileCollisions(
        _ char: inout CharacterState,
        preMoveX: Double,
        wasGrounded: Bool,
        wasOnSlope: Bool,
        world: TempleWorld
    ) {
        let ts = TempleConstants.tileSize
        let h = TempleConstants.characterHeight

        let curCol = clampCol(Int(floor(char.position.x / ts)))
        let footRow = clampRow(Int(floor(max(0.0, char.position.y - 1.0) / ts)))
        let bodyRow = clampRow(Int(floor(char.position.y / ts)))
        let inPoolOrSlope = world.level.tile(col: curCol, row: footRow).isPool
            || world.level.tile(col: curCol, row: bodyRow).isPool
            || world.level.tile(col: curCol, row: footRow).isFloorSlope
            || world.level.tile(col: curCol, row: bodyRow).isFloorSlope
            || wasOnSlope

        let stepAllowance = (wasGrounded && inPoolOrSlope) ? poolLipStepAllowance : flatLipStepAllowance

        let cMin = clampCol(Int(floor((char.position.x - halfWidth) / ts)))
        let cMax = clampCol(Int(floor((char.position.x + halfWidth) / ts)))
        let rMin = clampRow(Int(floor(char.position.y / ts)))
        let rMax = clampRow(Int(floor((char.position.y + h - 1.5) / ts)))

        for r in rMin...rMax {
            let tileMinY = Double(r) * ts
            let tileMaxY = Double(r + 1) * ts

            for c in cMin...cMax {
                let t = world.level.tile(col: c, row: r)
                let tileMinX = Double(c) * ts
                let tileMaxX = Double(c + 1) * ts

                switch t {
                case .stone:
                    // 1. Internal seam behind an ascending right slope ('/' or '>' or '<' mid-step)
                    if preMoveX <= tileMinX + 6.5 {
                        let leftNeighbor = world.level.tile(col: c - 1, row: r)
                        if (leftNeighbor == .slopeUpRight || leftNeighbor == .halfSlopeUpRightHigh)
                            && char.position.y >= tileMinY - 5.0 {
                            continue
                        }
                        if leftNeighbor == .halfSlopeUpRightLow && char.position.y >= tileMinY + 11.5 {
                            continue
                        }
                    }

                    // 2. Internal seam behind an ascending left slope ('\' or '(' or ')' mid-step)
                    if preMoveX >= tileMaxX - 6.5 {
                        let rightNeighbor = world.level.tile(col: c + 1, row: r)
                        if (rightNeighbor == .slopeUpLeft || rightNeighbor == .halfSlopeUpLeftHigh)
                            && char.position.y >= tileMinY - 5.0 {
                            continue
                        }
                        if rightNeighbor == .halfSlopeUpLeftLow && char.position.y >= tileMinY + 11.5 {
                            continue
                        }
                    }

                    // 3. Basin-rim / slope-crest / multi-tier staircase backing-block step-up allowance
                    let riseNeeded = tileMaxY - char.position.y
                    if riseNeeded >= 0.0 && riseNeeded <= stepAllowance {
                        let aboveTile = world.level.tile(col: c, row: r + 1)
                        if aboveTile.isFloorSlope {
                            // Backing stone underneath the next step of a multi-tile slope staircase
                            if hasClearHeadroom(atX: char.position.x, footY: tileMaxY, checkHeight: 22.0, world: world) {
                                continue
                            }
                        } else if !isBuriedSurface(col: c, row: r, world: world)
                            && hasClearHeadroom(col: c, footY: tileMaxY, world: world) {
                            continue
                        }
                    }

                    // 4. Solid vertical wall push-out
                    if char.position.y + h - 1.5 > tileMinY && char.position.y < tileMaxY - 0.5 {
                        let tileCenterX = (tileMinX + tileMaxX) * 0.5
                        if preMoveX <= tileCenterX {
                            if char.position.x + halfWidth > tileMinX {
                                char.position.x = tileMinX - halfWidth
                                if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                            }
                        } else {
                            if char.position.x - halfWidth < tileMaxX {
                                char.position.x = tileMaxX + halfWidth
                                if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                            }
                        }
                    }

                case .slopeUpRight:
                    // Exposed 32u vertical cliff on the right side of a freestanding '/' ramp
                    let rightNeighbor = world.level.tile(col: c + 1, row: r)
                    if rightNeighbor == .empty || rightNeighbor.isPool {
                        if preMoveX - halfWidth >= tileMaxX - 1.5
                            && char.position.x - halfWidth < tileMaxX
                            && char.position.y < tileMaxY - 5.5 {
                            char.position.x = tileMaxX + halfWidth
                            if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .halfSlopeUpRightHigh:
                    // Exposed 32u right back-wall OR exposed 16u left step face
                    let rightNeighbor = world.level.tile(col: c + 1, row: r)
                    if rightNeighbor == .empty || rightNeighbor.isPool {
                        if preMoveX - halfWidth >= tileMaxX - 1.5
                            && char.position.x - halfWidth < tileMaxX
                            && char.position.y < tileMaxY - 5.5 {
                            char.position.x = tileMaxX + halfWidth
                            if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                        }
                    }
                    let leftNeighbor = world.level.tile(col: c - 1, row: r)
                    if leftNeighbor == .empty || leftNeighbor.isPool {
                        if preMoveX + halfWidth <= tileMinX + 1.5
                            && char.position.x + halfWidth > tileMinX
                            && char.position.y < tileMinY + 16.0 - 5.0 {
                            char.position.x = tileMinX - halfWidth
                            if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .halfSlopeUpRightLow:
                    // Exposed 16u right back-wall on a freestanding '<' low ramp
                    let rightNeighbor = world.level.tile(col: c + 1, row: r)
                    if rightNeighbor == .empty || rightNeighbor.isPool {
                        if preMoveX - halfWidth >= tileMaxX - 1.5
                            && char.position.x - halfWidth < tileMaxX
                            && char.position.y < tileMinY + 16.0 - 5.0 {
                            char.position.x = tileMaxX + halfWidth
                            if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .slopeUpLeft:
                    // Exposed 32u vertical cliff on the left side of a freestanding '\' ramp
                    let leftNeighbor = world.level.tile(col: c - 1, row: r)
                    if leftNeighbor == .empty || leftNeighbor.isPool {
                        if preMoveX + halfWidth <= tileMinX + 1.5
                            && char.position.x + halfWidth > tileMinX
                            && char.position.y < tileMaxY - 5.5 {
                            char.position.x = tileMinX - halfWidth
                            if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .halfSlopeUpLeftHigh:
                    // Exposed 32u left back-wall OR exposed 16u right step face
                    let leftNeighbor = world.level.tile(col: c - 1, row: r)
                    if leftNeighbor == .empty || leftNeighbor.isPool {
                        if preMoveX + halfWidth <= tileMinX + 1.5
                            && char.position.x + halfWidth > tileMinX
                            && char.position.y < tileMaxY - 5.5 {
                            char.position.x = tileMinX - halfWidth
                            if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                        }
                    }
                    let rightNeighbor = world.level.tile(col: c + 1, row: r)
                    if rightNeighbor == .empty || rightNeighbor.isPool {
                        if preMoveX - halfWidth >= tileMaxX - 1.5
                            && char.position.x - halfWidth < tileMaxX
                            && char.position.y < tileMinY + 16.0 - 5.0 {
                            char.position.x = tileMaxX + halfWidth
                            if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .halfSlopeUpLeftLow:
                    // Exposed 16u left back-wall on a freestanding ')' low ramp
                    let leftNeighbor = world.level.tile(col: c - 1, row: r)
                    if leftNeighbor == .empty || leftNeighbor.isPool {
                        if preMoveX + halfWidth <= tileMinX + 1.5
                            && char.position.x + halfWidth > tileMinX
                            && char.position.y < tileMinY + 16.0 - 5.0 {
                            char.position.x = tileMinX - halfWidth
                            if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .ceilingBevelLeft:
                    // Guard exposed solid left wall face of '[' arch bevel
                    let leftNeighbor = world.level.tile(col: c - 1, row: r)
                    if leftNeighbor == .empty || leftNeighbor.isPool {
                        if preMoveX + halfWidth <= tileMinX + 1.5
                            && char.position.x + halfWidth > tileMinX
                            && char.position.y + h - 1.5 > tileMinY + 2.0 {
                            char.position.x = tileMinX - halfWidth
                            if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                case .ceilingBevelRight:
                    // Guard exposed solid right wall face of ']' arch bevel
                    let rightNeighbor = world.level.tile(col: c + 1, row: r)
                    if rightNeighbor == .empty || rightNeighbor.isPool {
                        if preMoveX - halfWidth >= tileMaxX - 1.5
                            && char.position.x - halfWidth < tileMaxX
                            && char.position.y + h - 1.5 > tileMinY + 2.0 {
                            char.position.x = tileMaxX + halfWidth
                            if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                        }
                    }

                default:
                    break
                }
            }
        }
    }

    private static func resolveHorizontalPlatformAndCrateContacts(
        _ char: inout CharacterState,
        preMoveX: Double,
        world: TempleWorld
    ) {
        let h = TempleConstants.characterHeight

        // 1. Solid moving platforms & vertical stone gates
        for plat in world.platforms {
            let pRect = plat.rect
            guard char.position.y + h - 1.5 > pRect.minY && char.position.y + 4.5 < pRect.maxY else {
                continue
            }
            if char.position.x + halfWidth > pRect.minX && char.position.x - halfWidth < pRect.maxX {
                if preMoveX <= pRect.center.x {
                    char.position.x = pRect.minX - halfWidth
                    if char.velocity.x > 0.0 { char.velocity.x = 0.0 }
                } else {
                    char.position.x = pRect.maxX + halfWidth
                    if char.velocity.x < 0.0 { char.velocity.x = 0.0 }
                }
            }
        }

        // 2. Crates: unified top-mantle clearance (4.2u) with zero side-fall tunneling gap;
        //    preserves up to 2.0u contact overlap into Step 3 so MechanismAndCrateSystem detects pushing seamlessly.
        let maxPrePushOverlap = 2.0
        for crate in world.crates {
            let cRect = crate.rect
            guard char.position.y + h - 1.5 > cRect.minY,
                  char.position.y + 4.2 < cRect.maxY else {
                continue
            }
            if char.position.x + halfWidth > cRect.minX && char.position.x - halfWidth < cRect.maxX {
                if preMoveX <= cRect.center.x {
                    let limitX = (cRect.minX - halfWidth) + maxPrePushOverlap
                    if char.position.x > limitX {
                        char.position.x = limitX
                    }
                } else {
                    let limitX = (cRect.maxX + halfWidth) - maxPrePushOverlap
                    if char.position.x < limitX {
                        char.position.x = limitX
                    }
                }
            }
        }
    }

    // MARK: - Ceiling Corner Nudge & 45° Arch Bevel Deflection

    private static func resolveCeilingCollisions(
        _ char: inout CharacterState,
        preMoveY: Double,
        axis: Double,
        world: TempleWorld
    ) {
        let ts = TempleConstants.tileSize
        let h = TempleConstants.characterHeight

        // 1. Solid stone ceiling undersides (with narrow-shaft outer-corner nudge forgiveness)
        let headY = char.position.y + h
        let cMin = clampCol(Int(floor((char.position.x - headHalfWidth) / ts)))
        let cMax = clampCol(Int(floor((char.position.x + headHalfWidth) / ts)))
        let headRow = clampRow(Int(floor(headY / ts)))
        let ceilY = Double(headRow) * ts

        if char.position.y + h > ceilY && preMoveY + h <= ceilY + 9.0 {
            var hitCount = 0
            var firstHitCol = -1
            var lastHitCol = -1

            for c in cMin...cMax {
                if world.level.tile(col: c, row: headRow) == .stone
                    && world.level.tile(col: c, row: headRow - 1) != .stone {
                    hitCount += 1
                    if firstHitCol == -1 { firstHitCol = c }
                    lastHitCol = c
                }
            }

            if hitCount > 0 {
                var cornerNudged = false
                if char.velocity.y > 35.0 && hitCount == 1 && cMin < cMax {
                    if firstHitCol == cMin && axis >= -0.05 {
                        let overlapLeft = Double(cMin + 1) * ts - (char.position.x - headHalfWidth)
                        if overlapLeft > 0.0 && overlapLeft <= ceilingCornerGraceMax {
                            let candidateX = char.position.x + overlapLeft + 0.15
                            if canNudgeCharacterHorizontally(toX: candidateX, bottomY: char.position.y, world: world) {
                                char.position.x = candidateX
                                cornerNudged = true
                            }
                        }
                    } else if lastHitCol == cMax && axis <= 0.05 {
                        let overlapRight = (char.position.x + headHalfWidth) - Double(cMax) * ts
                        if overlapRight > 0.0 && overlapRight <= ceilingCornerGraceMax {
                            let candidateX = char.position.x - overlapRight - 0.15
                            if canNudgeCharacterHorizontally(toX: candidateX, bottomY: char.position.y, world: world) {
                                char.position.x = candidateX
                                cornerNudged = true
                            }
                        }
                    }
                }

                if !cornerNudged {
                    char.position.y = ceilY - h
                    if char.velocity.y > 0.0 {
                        char.velocity.y = 0.0
                    }
                }
            }
        }

        // 2. 45° stone arch ceiling bevels ('[' and ']') sampled across head span with single-pass inward arch guidance
        let checkRowTop = clampRow(Int(floor((char.position.y + h) / ts)))
        let y0 = Double(checkRowTop) * ts
        let probeSpan = headHalfWidth * 0.65

        var minBevelUndersideY: Double? = nil
        var matchedBevelKind: TileKind = .empty
        for pIdx in 0..<3 {
            let px: Double
            if pIdx == 0 {
                px = char.position.x
            } else if pIdx == 1 {
                px = char.position.x - probeSpan
            } else {
                px = char.position.x + probeSpan
            }
            let pCol = clampCol(Int(floor(px / ts)))
            let bevelTile = world.level.tile(col: pCol, row: checkRowTop)
            guard bevelTile == .ceilingBevelLeft || bevelTile == .ceilingBevelRight else { continue }

            let lx = min(max(px - Double(pCol) * ts, 0.0), ts)
            let undersideY = (bevelTile == .ceilingBevelLeft) ? (y0 + lx) : (y0 + (ts - lx))
            if minBevelUndersideY.map({ undersideY < $0 }) ?? true {
                minBevelUndersideY = undersideY
                matchedBevelKind = bevelTile
            }
        }

        if let undersideY = minBevelUndersideY, char.position.y + h > undersideY && char.position.y < y0 + ts {
            char.position.y = undersideY - h
            if char.velocity.y > 0.0 {
                // Gently guide horizontally toward the open vault side while softening upward speed once per tick
                let guideDir: Double = (matchedBevelKind == .ceilingBevelLeft) ? 1.0 : -1.0
                let candidateX = char.position.x + guideDir * min(1.8, char.velocity.y * 0.004)
                if canNudgeCharacterHorizontally(toX: candidateX, bottomY: char.position.y, world: world) {
                    char.position.x = candidateX
                    char.velocity.y *= 0.55
                } else {
                    char.velocity.y = 0.0
                }
            }
        }

        // 3. Moving platform undersides
        for plat in world.platforms {
            let pRect = plat.rect
            guard char.position.x + headHalfWidth > pRect.minX && char.position.x - headHalfWidth < pRect.maxX else {
                continue
            }
            let prevBottom = max(pRect.minY, plat.previousOrigin.y)
            if char.position.y + h > pRect.minY && preMoveY + h <= prevBottom + 7.5 {
                char.position.y = pRect.minY - h
                if char.velocity.y > 0.0 {
                    char.velocity.y = 0.0
                }
            }
        }
    }

    // MARK: - Ground, Slopes, One-Way Ledges, Platforms & Crate Tops

    private static func resolveFloorSlopesPlatformsAndCrates(
        _ char: inout CharacterState,
        preMoveY: Double,
        wasGrounded: Bool,
        wasOnSlope: Bool,
        world: TempleWorld
    ) {
        let ts = TempleConstants.tileSize
        let cx = char.position.x
        let centerCol = clampCol(Int(floor(cx / ts)))
        let centerLocalX = cx - Double(centerCol) * ts
        let baseRow = Int(floor(char.position.y / ts))

        let maxAllowedFlatY = wasGrounded
            ? (char.position.y + poolLipStepAllowance)
            : (max(preMoveY, char.position.y) + flatLipStepAllowance)
        let maxAllowedSlopeY = wasGrounded
            ? (char.position.y + poolLipStepAllowance)
            : (max(preMoveY, char.position.y) + 8.5)

        // Separate slope/pool snap-down tolerance (glues 45° downhill & 12u pool rims) from flat ledge drops
        // so walking off a 10u flat step falls naturally under gravity instead of single-frame teleporting.
        let minSlopeOrPoolSnapY = wasGrounded
            ? (char.position.y - slopeSnapDownTolerance)
            : (char.position.y - 0.10)
        let minFlatSnapY = wasGrounded
            ? (char.position.y - (wasOnSlope ? slopeExitFlatSnapTolerance : flatSnapDownTolerance))
            : (char.position.y - 0.10)

        var bestY: Double? = nil
        var bestIsSlope = false
        var bestNormal = Vec2(0.0, 1.0)
        var bestPlatformID: String? = nil
        var centerMatchedSlope = false

        // 1. Center-spine tile check (authoritative for all diagonal slopes & pool basins)
        let rLow = max(0, baseRow - 1)
        let rHigh = min(TempleConstants.gridRows - 1, baseRow + 1)
        if rLow <= rHigh {
            for r in rLow...rHigh {
                let t = world.level.tile(col: centerCol, row: r)
                guard t != .empty else { continue }

                if t == .stone {
                    if isBuriedSurface(col: centerCol, row: r, world: world) { continue }
                    if world.level.tile(col: centerCol, row: r + 1).isFloorSlope { continue }
                }

                if t == .oneWayPlatform {
                    let ledgeTop = Double(r + 1) * ts
                    if preMoveY < ledgeTop - 4.5 { continue }
                }

                guard let offset = effectiveSurfaceOffset(col: centerCol, row: r, localX: centerLocalX, level: world.level) else {
                    continue
                }
                let surfY = Double(r) * ts + offset
                let isCurvedOrSloped = t.isFloorSlope || t.isPool
                let lowerBound = isCurvedOrSloped ? minSlopeOrPoolSnapY : minFlatSnapY
                let upperBound = isCurvedOrSloped ? maxAllowedSlopeY : maxAllowedFlatY

                if surfY >= lowerBound && surfY <= upperBound {
                    let reqHeight = t.isFloorSlope ? 22.0 : (TempleConstants.characterHeight - 2.5)
                    if !hasClearHeadroom(atX: cx, footY: surfY, checkHeight: reqHeight, world: world) {
                        continue
                    }
                    if bestY.map({ surfY > $0 }) ?? true {
                        bestY = surfY
                        bestIsSlope = t.isFloorSlope
                        bestNormal = slopeNormal(for: t)
                        bestPlatformID = nil
                        if t.isFloorSlope {
                            centerMatchedSlope = true
                        }
                    }
                }
            }
        }

        // 2. Foot-edge flat ledge support (±7.5u), skipped ONLY when center spine is actively tracking a slope
        // so descending onto a slope never floats on a trailing heel, while stepping off a slope onto a narrow pillar stays supported.
        if !centerMatchedSlope {
            let edgeUpperBound = wasOnSlope
                ? (max(preMoveY, char.position.y) + flatLipStepAllowance)
                : maxAllowedFlatY
            for probeIdx in 0..<2 {
                let dxProbe = (probeIdx == 0) ? -footSupportHalfWidth : footSupportHalfWidth
                let sx = cx + dxProbe
                let sc = clampCol(Int(floor(sx / ts)))
                if rLow <= rHigh {
                    for r in rLow...rHigh {
                        let t = world.level.tile(col: sc, row: r)
                        guard t == .stone || t == .oneWayPlatform else { continue }
                        if t == .stone {
                            if isBuriedSurface(col: sc, row: r, world: world) { continue }
                            if world.level.tile(col: sc, row: r + 1).isFloorSlope { continue }
                        }
                        let surfY = Double(r + 1) * ts
                        if t == .oneWayPlatform && preMoveY < surfY - 4.5 { continue }

                        if surfY >= minFlatSnapY && surfY <= edgeUpperBound {
                            if !hasClearHeadroom(atX: cx, footY: surfY, checkHeight: TempleConstants.characterHeight - 2.5, world: world) {
                                continue
                            }
                            if bestY.map({ surfY > $0 }) ?? true {
                                bestY = surfY
                                bestIsSlope = false
                                bestNormal = Vec2(0.0, 1.0)
                                bestPlatformID = nil
                            }
                        }
                    }
                }
            }
        }

        // 3. Moving platforms (idempotent top-surface snap; MechanismAndCrateSystem handles frameDelta carry in Step 1)
        for plat in world.platforms {
            let pRect = plat.rect
            guard cx + platformSupportHalfWidth > pRect.minX && cx - platformSupportHalfWidth < pRect.maxX else {
                continue
            }

            let platTop = pRect.maxY
            let prevPlatTop = plat.previousOrigin.y + plat.spec.size.y
            let wasRidingThis = (char.ridingPlatformID == plat.spec.id)
            let crossedFromAbove = preMoveY >= min(platTop, prevPlatTop) - 6.5

            if wasRidingThis || crossedFromAbove {
                let platMinSnap = wasRidingThis ? (char.position.y - 12.0) : minFlatSnapY
                let platMaxCatch = max(maxAllowedFlatY, platTop + 2.0)
                if platTop >= platMinSnap && platTop <= platMaxCatch {
                    if hasClearHeadroom(atX: cx, footY: platTop, world: world) {
                        if bestY.map({ platTop >= $0 - 0.5 }) ?? true {
                            bestY = platTop
                            bestIsSlope = false
                            bestNormal = Vec2(0.0, 1.0)
                            bestPlatformID = plat.spec.id
                        }
                    }
                }
            }
        }

        // 4. Rigid-body pushable crates (synced 1:1 at ±7.5u -> >=3.5u overlap with MechanismsAndCrates!)
        for crate in world.crates {
            let cRect = crate.rect
            guard cx + crateSupportHalfWidth > cRect.minX && cx - crateSupportHalfWidth < cRect.maxX else {
                continue
            }

            let crateTop = cRect.maxY
            let prevCrateTop = crate.previousPosition.y + TempleConstants.crateSize
            if preMoveY >= min(crateTop, prevCrateTop) - 5.5 {
                let crateMinSnap = wasGrounded ? (char.position.y - 6.5) : (char.position.y - 0.10)
                let crateMaxCatch = max(maxAllowedFlatY, crateTop + 1.5)
                if crateTop >= crateMinSnap && crateTop <= crateMaxCatch {
                    if hasClearHeadroom(atX: cx, footY: crateTop, world: world) {
                        if bestY.map({ crateTop > $0 }) ?? true {
                            bestY = crateTop
                            bestIsSlope = false
                            bestNormal = Vec2(0.0, 1.0)
                            bestPlatformID = nil
                        }
                    }
                }
            }
        }

        // Commit grounded vs airborne state
        if let resolvedY = bestY {
            if !wasGrounded && char.velocity.y < -140.0 {
                let impact = min(1.0, abs(char.velocity.y) / 500.0)
                char.squashStretch = Vec2(1.0 + 0.17 * impact, 1.0 - 0.15 * impact)
            }
            char.position.y = resolvedY
            char.velocity.y = 0.0
            char.isGrounded = true
            char.isOnSlope = bestIsSlope
            char.slopeNormal = bestNormal
            char.ridingPlatformID = bestPlatformID
            char.coyoteTimer = TempleConstants.coyoteTimeSeconds
        } else {
            char.isGrounded = false
            char.isOnSlope = false
            char.slopeNormal = Vec2(0.0, 1.0)
            char.ridingPlatformID = nil
        }
    }

    // MARK: - Surface, Headroom & Nudge Clearance Helpers

    /// Computes walkable floor offset within a tile, adding smooth 10u curved stone basin rims at pool-to-stone edges
    /// so immune characters wade down into `20u` basins and walk smoothly back up onto `32u` stone floors.
    public static func effectiveSurfaceOffset(
        col: Int,
        row: Int,
        localX: Double,
        level: TempleLevelSpec
    ) -> Double? {
        let t = level.tile(col: col, row: row)
        if t.isPool {
            let ts = TempleConstants.tileSize
            let lx = min(max(localX, 0.0), ts)
            var floorOffset = poolBedOffset
            let leftTile = level.tile(col: col - 1, row: row)
            if leftTile != t && lx < poolRimBevelWidth {
                let leftEdgeH = leftTile.isPool ? ts : (leftTile.surfaceOffset(atLocalX: ts) ?? 0.0)
                if leftEdgeH > poolBedOffset {
                    let ramp = 1.0 - (lx / poolRimBevelWidth)
                    floorOffset = max(floorOffset, poolBedOffset + (leftEdgeH - poolBedOffset) * ramp)
                }
            }
            let rightTile = level.tile(col: col + 1, row: row)
            if rightTile != t && lx > (ts - poolRimBevelWidth) {
                let rightEdgeH = rightTile.isPool ? ts : (rightTile.surfaceOffset(atLocalX: 0.0) ?? 0.0)
                if rightEdgeH > poolBedOffset {
                    let ramp = (lx - (ts - poolRimBevelWidth)) / poolRimBevelWidth
                    floorOffset = max(floorOffset, poolBedOffset + (rightEdgeH - poolBedOffset) * ramp)
                }
            }
            return floorOffset
        }
        return t.surfaceOffset(atLocalX: localX)
    }

    public static func slopeNormal(for tile: TileKind) -> Vec2 {
        switch tile {
        case .slopeUpRight:
            return Vec2(-0.70710678, 0.70710678)
        case .slopeUpLeft:
            return Vec2(0.70710678, 0.70710678)
        case .halfSlopeUpRightLow, .halfSlopeUpRightHigh:
            return Vec2(-0.44721360, 0.89442719)
        case .halfSlopeUpLeftLow, .halfSlopeUpLeftHigh:
            return Vec2(0.44721360, 0.89442719)
        default:
            return Vec2(0.0, 1.0)
        }
    }

    @inline(__always)
    private static func isBuriedSurface(col: Int, row: Int, world: TempleWorld) -> Bool {
        world.level.tile(col: col, row: row + 1) == .stone
    }

    @inline(__always)
    private static func hasClearHeadroom(col: Int, footY: Double, world: TempleWorld) -> Bool {
        let ts = TempleConstants.tileSize
        let checkMinRow = clampRow(Int(floor((footY + 2.0) / ts)))
        let checkMaxRow = clampRow(Int(floor((footY + TempleConstants.characterHeight - 2.0) / ts)))
        guard checkMinRow <= checkMaxRow else { return true }
        for r in checkMinRow...checkMaxRow {
            if world.level.tile(col: col, row: r) == .stone {
                return false
            }
        }
        return true
    }

    @inline(__always)
    private static func hasClearHeadroom(
        atX x: Double,
        footY: Double,
        checkHeight: Double = TempleConstants.characterHeight - 2.5,
        world: TempleWorld
    ) -> Bool {
        let ts = TempleConstants.tileSize
        let cMin = clampCol(Int(floor((x - headHalfWidth + 1.5) / ts)))
        let cMax = clampCol(Int(floor((x + headHalfWidth - 1.5) / ts)))
        let rMin = clampRow(Int(floor((footY + 4.0) / ts)))
        let rMax = clampRow(Int(floor((footY + checkHeight) / ts)))
        guard rMin <= rMax else { return true }
        for r in rMin...rMax {
            for c in cMin...cMax {
                if world.level.tile(col: c, row: r) == .stone {
                    return false
                }
            }
        }
        return true
    }

    private static func canNudgeCharacterHorizontally(toX x: Double, bottomY: Double, world: TempleWorld) -> Bool {
        guard x >= halfWidth && x <= TempleConstants.logicalWidth - halfWidth else { return false }
        let ts = TempleConstants.tileSize
        let h = TempleConstants.characterHeight

        let cMin = clampCol(Int(floor((x - halfWidth + 0.5) / ts)))
        let cMax = clampCol(Int(floor((x + halfWidth - 0.5) / ts)))
        let rMin = clampRow(Int(floor((bottomY + 3.0) / ts)))
        let rMax = clampRow(Int(floor((bottomY + h - 0.5) / ts)))
        if rMin <= rMax {
            for r in rMin...rMax {
                for c in cMin...cMax {
                    let t = world.level.tile(col: c, row: r)
                    if t == .stone || t == .ceilingBevelLeft || t == .ceilingBevelRight {
                        return false
                    }
                }
            }
        }

        let testRect = Rect2D(x: x - halfWidth + 0.5, y: bottomY + 2.0, width: TempleConstants.characterWidth - 1.0, height: h - 2.5)
        for plat in world.platforms where plat.rect.intersects(testRect) {
            return false
        }
        for crate in world.crates where crate.rect.intersects(testRect) {
            return false
        }
        return true
    }

    private static func hasImmediateJumpClearance(at pos: Vec2, axis: Double, world: TempleWorld) -> Bool {
        let ts = TempleConstants.tileSize
        let h = TempleConstants.characterHeight
        let headTop = pos.y + h

        // 1. Check moving platform undersides directly overhead (prevents 120Hz re-jump spam under low gates/lifts)
        for plat in world.platforms {
            let pRect = plat.rect
            if pos.x + headHalfWidth - 1.5 > pRect.minX && pos.x - headHalfWidth + 1.5 < pRect.maxX {
                let gap = pRect.minY - headTop
                if gap >= -1.0 && gap < 2.2 {
                    return false
                }
            }
        }

        // 2. Check solid stone ceilings & arch bevels (allowing jump if only a <=4.5u outer corner can be nudged clear)
        let probeTop = headTop + 2.2
        let r = clampRow(Int(floor(probeTop / ts)))
        let cMin = clampCol(Int(floor((pos.x - headHalfWidth + 1.5) / ts)))
        let cMax = clampCol(Int(floor((pos.x + headHalfWidth - 1.5) / ts)))

        var hitStoneCount = 0
        var singleHitCol = -1
        for c in cMin...cMax {
            let t = world.level.tile(col: c, row: r)
            if t == .stone && world.level.tile(col: c, row: r - 1) != .stone {
                let ceilY = Double(r) * ts
                if ceilY - headTop < 2.0 {
                    hitStoneCount += 1
                    singleHitCol = c
                }
            } else if t == .ceilingBevelLeft || t == .ceilingBevelRight {
                let lx = min(max(pos.x - Double(c) * ts, 0.0), ts)
                let undersideY = Double(r) * ts + ((t == .ceilingBevelLeft) ? lx : (ts - lx))
                if undersideY - headTop < 1.8 {
                    return false
                }
            }
        }

        if hitStoneCount == 0 {
            return true
        }
        if hitStoneCount == 1 && cMin < cMax {
            if singleHitCol == cMin && axis >= -0.05 {
                let overlapLeft = Double(cMin + 1) * ts - (pos.x - headHalfWidth)
                if overlapLeft <= ceilingCornerGraceMax
                    && canNudgeCharacterHorizontally(toX: pos.x + overlapLeft + 0.2, bottomY: pos.y + 2.0, world: world) {
                    return true
                }
            } else if singleHitCol == cMax && axis <= 0.05 {
                let overlapRight = (pos.x + headHalfWidth) - Double(cMax) * ts
                if overlapRight <= ceilingCornerGraceMax
                    && canNudgeCharacterHorizontally(toX: pos.x - overlapRight - 0.2, bottomY: pos.y + 2.0, world: world) {
                    return true
                }
            }
        }
        return false
    }

    // MARK: - Pool Hazards, Gems & Exit Doors Implementation

    /// Returns `true` if a lethal hazard triggered `.dying` on this tick.
    private static func checkCharacterPoolInteraction(
        _ char: inout CharacterState,
        world: TempleWorld,
        seedOffset: UInt32
    ) -> Bool {
        guard char.isAlive else { return false }

        let ts = TempleConstants.tileSize
        // Sample core foot support points aligned with the carved stone basin banks (5.2u dry rim inset)
        // so standing or jumping from dry sloped stone rims never triggers unfair phantom deaths,
        // while stepping into actual liquid triggers 100% crisp evaporation.
        let sampleY = char.position.y + 1.0
        let row = clampRow(Int(floor(max(0.0, char.position.y - 1.0) / ts)))

        for sampleIdx in 0..<3 {
            let sx: Double
            if sampleIdx == 0 {
                sx = char.position.x
            } else if sampleIdx == 1 {
                sx = char.position.x - 3.8
            } else {
                sx = char.position.x + 3.8
            }
            let col = clampCol(Int(floor(sx / ts)))
            let t = world.level.tile(col: col, row: row)
            guard t.isPool else { continue }

            let lx = sx - Double(col) * ts
            let leftSamePool = world.level.tile(col: col - 1, row: row) == t
            let rightSamePool = world.level.tile(col: col + 1, row: row) == t
            // Exact visual shoreline where M1's 45° stone bevel (0,32)->(11.5,19.5) meets liquid surface (y0+26.0): lx = 5.52
            let minLiquidX = leftSamePool ? 0.0 : 5.5
            let maxLiquidX = rightSamePool ? ts : (ts - 5.5)
            let liquidSurfaceY = Double(row) * ts + 25.6

            guard lx >= minLiquidX && lx <= maxLiquidX && sampleY <= liquidSurfaceY else {
                continue
            }

            let lethalCause: CharacterDeathCause?
            switch (t, char.element) {
            case (.waterPool, .fireboy):
                lethalCause = .waterHazard
            case (.firePool, .watergirl):
                lethalCause = .fireHazard
            case (.greenGooPool, _):
                lethalCause = .greenGooHazard
            default:
                lethalCause = nil
            }

            if let cause = lethalCause {
                char.deathCause = cause
                char.deathAnimTimer = 0.0
                char.velocity = .zero
                char.squashStretch = Vec2(1.24, 0.70)
                world.status = .dying
                world.statusTimer = 0.0
                world.emitCue(.hazardSteamDeath)
                spawnHazardDeathParticles(at: char.position, cause: cause, world: world, seedOffset: seedOffset)
                return true
            } else if abs(char.velocity.x) > 32.0 && (world.tickCount % 9 == 0) && world.particles.count < maxParticlesCap {
                // Immune character wading splash droplets/embers
                let h = deterministicUnit(tick: world.tickCount, salt: seedOffset)
                let splashKind: VisualParticleKind = (char.element == .fireboy) ? .fireEmber : .waterBubble
                world.particles.append(
                    VisualParticle(
                        kind: splashKind,
                        position: Vec2(char.position.x + (h - 0.5) * 12.0, Double(row) * ts + 24.2),
                        velocity: Vec2(-char.velocity.x * 0.20 + (h - 0.5) * 24.0, 40.0 + h * 34.0),
                        age: 0.0,
                        lifetime: 0.42,
                        size: 3.8 + h * 2.0,
                        colorSeed: seedOffset &+ UInt32(world.tickCount & 0xFF)
                    )
                )
            }
            break
        }
        return false
    }

    private static func evaluateGemPickups(world: TempleWorld) {
        let fireCenter = world.fireboy.collisionRect.center
        let waterCenter = world.watergirl.collisionRect.center
        let fireRect = world.fireboy.collisionRect.insetBy(dx: -8.0, dy: -6.0)
        let waterRect = world.watergirl.collisionRect.insetBy(dx: -8.0, dy: -6.0)

        for i in world.gems.indices where !world.gems[i].isCollected {
            let g = world.gems[i].spec
            switch g.kind {
            case .fireRed:
                if world.fireboy.isAlive && (fireCenter.distance(to: g.center) <= TempleConstants.gemPickupRadius + 10.0 || fireRect.contains(g.center)) {
                    world.gems[i].isCollected = true
                    world.gems[i].collectAnimProgress = 0.01
                    world.emitCue(.pickupFireGem)
                    spawnGemSparkleBurst(at: g.center, count: 10, colorSeed: 1, world: world, salt: UInt32(i * 13 + 1))
                }

            case .waterBlue:
                if world.watergirl.isAlive && (waterCenter.distance(to: g.center) <= TempleConstants.gemPickupRadius + 10.0 || waterRect.contains(g.center)) {
                    world.gems[i].isCollected = true
                    world.gems[i].collectAnimProgress = 0.01
                    world.emitCue(.pickupWaterGem)
                    spawnGemSparkleBurst(at: g.center, count: 10, colorSeed: 2, world: world, salt: UInt32(i * 13 + 2))
                }

            case .greenEmerald:
                let fireHit = world.fireboy.isAlive && (fireCenter.distance(to: g.center) <= TempleConstants.greenGemPickupRadius + 12.0 || fireRect.contains(g.center))
                let waterHit = world.watergirl.isAlive && (waterCenter.distance(to: g.center) <= TempleConstants.greenGemPickupRadius + 12.0 || waterRect.contains(g.center))
                if fireHit || waterHit {
                    world.gems[i].isCollected = true
                    world.gems[i].collectAnimProgress = 0.01
                    world.emitCue(.pickupGreenDiamond)
                    spawnGemSparkleBurst(at: g.center, count: 14, colorSeed: 3, world: world, salt: UInt32(i * 13 + 3))
                }
            }
        }
    }

    private static func evaluateExitDoors(world: TempleWorld, dt: Double) {
        let fireAtDoor = world.fireboy.isAlive
            && world.fireboy.isGrounded
            && (world.fireboy.position.distance(to: world.level.fireDoor) <= 24.0
                || (abs(world.fireboy.position.x - world.level.fireDoor.x) <= 22.0
                    && abs(world.fireboy.position.y - world.level.fireDoor.y) <= 14.0))

        let waterAtDoor = world.watergirl.isAlive
            && world.watergirl.isGrounded
            && (world.watergirl.position.distance(to: world.level.waterDoor) <= 24.0
                || (abs(world.watergirl.position.x - world.level.waterDoor.x) <= 22.0
                    && abs(world.watergirl.position.y - world.level.waterDoor.y) <= 14.0))

        let greenRequirementMet = world.allRequiredGreenGemsCollected
        world.fireboy.atMatchingDoor = fireAtDoor && greenRequirementMet
        world.watergirl.atMatchingDoor = waterAtDoor && greenRequirementMet

        let targetFireProgress = world.fireboy.atMatchingDoor ? 1.0 : 0.0
        let targetWaterProgress = world.watergirl.atMatchingDoor ? 1.0 : 0.0
        let doorRate = dt * 4.2

        if world.fireDoorOpenProgress < targetFireProgress {
            world.fireDoorOpenProgress = min(targetFireProgress, world.fireDoorOpenProgress + doorRate)
        } else if world.fireDoorOpenProgress > targetFireProgress {
            world.fireDoorOpenProgress = max(targetFireProgress, world.fireDoorOpenProgress - doorRate)
        }

        if world.waterDoorOpenProgress < targetWaterProgress {
            world.waterDoorOpenProgress = min(targetWaterProgress, world.waterDoorOpenProgress + doorRate)
        } else if world.waterDoorOpenProgress > targetWaterProgress {
            world.waterDoorOpenProgress = max(targetWaterProgress, world.waterDoorOpenProgress - doorRate)
        }

        if world.fireboy.atMatchingDoor && world.watergirl.atMatchingDoor && greenRequirementMet {
            if world.status == .playing {
                world.status = .doorOpening
                world.statusTimer = 0.0
                world.emitCue(.doorStoneOpen)
                spawnDoorRuneGlow(at: world.level.fireDoor, colorSeed: 1, world: world, salt: 501)
                spawnDoorRuneGlow(at: world.level.waterDoor, colorSeed: 2, world: world, salt: 601)
            } else if world.status == .doorOpening {
                world.statusTimer += dt
                if world.statusTimer >= 0.42
                    && world.fireDoorOpenProgress >= 0.85
                    && world.waterDoorOpenProgress >= 0.85 {
                    world.fireDoorOpenProgress = 1.0
                    world.waterDoorOpenProgress = 1.0
                    world.status = .completed
                    world.emitCue(.levelVictoryFanfare)
                    spawnVictoryConfetti(at: world.level.fireDoor, world: world, salt: 701)
                    spawnVictoryConfetti(at: world.level.waterDoor, world: world, salt: 801)
                }
            }
        } else if world.status == .doorOpening {
            world.status = .playing
            world.statusTimer = 0.0
        }
    }

    // MARK: - Deterministic Particle Spawners

    private static func spawnHazardDeathParticles(
        at origin: Vec2,
        cause: CharacterDeathCause,
        world: TempleWorld,
        seedOffset: UInt32
    ) {
        let count = 20
        for i in 0..<count {
            let u1 = deterministicUnit(tick: world.tickCount &+ i * 7, salt: seedOffset &+ UInt32(i))
            let u2 = deterministicUnit(tick: world.tickCount &+ i * 13, salt: seedOffset &+ UInt32(i + 37))
            let angle = (0.18 + u1 * 0.64) * .pi // Upward billowing steam plume
            let speed = 36.0 + u2 * 80.0
            let kind: VisualParticleKind = (cause == .greenGooHazard && i % 2 == 0) ? .toxicBubble : .steamPuff
            world.particles.append(
                VisualParticle(
                    kind: kind,
                    position: Vec2(origin.x + (u1 - 0.5) * 16.0, origin.y + 8.0 + u2 * 14.0),
                    velocity: Vec2(cos(angle) * speed * 0.62, sin(angle) * speed),
                    age: 0.0,
                    lifetime: 0.46 + u2 * 0.30,
                    size: 5.5 + u1 * 5.2,
                    colorSeed: UInt32(i) &+ seedOffset
                )
            )
        }
    }

    private static func spawnGemSparkleBurst(
        at center: Vec2,
        count: Int,
        colorSeed: UInt32,
        world: TempleWorld,
        salt: UInt32
    ) {
        guard world.particles.count < maxParticlesCap else { return }
        for i in 0..<count {
            let frac = Double(i) / Double(max(1, count))
            let jitter = deterministicUnit(tick: world.tickCount &+ i * 5, salt: salt &+ UInt32(i))
            let angle = frac * 2.0 * .pi + jitter * 0.35
            let speed = 48.0 + jitter * 64.0
            world.particles.append(
                VisualParticle(
                    kind: .gemSparkle,
                    position: center,
                    velocity: Vec2(cos(angle) * speed, sin(angle) * speed),
                    age: 0.0,
                    lifetime: 0.42 + jitter * 0.22,
                    size: 4.0 + jitter * 2.8,
                    colorSeed: colorSeed
                )
            )
        }
    }

    private static func spawnDoorRuneGlow(
        at doorBottomCenter: Vec2,
        colorSeed: UInt32,
        world: TempleWorld,
        salt: UInt32
    ) {
        guard world.particles.count < maxParticlesCap else { return }
        for i in 0..<6 {
            let u = deterministicUnit(tick: world.tickCount &+ i * 11, salt: salt &+ UInt32(i))
            world.particles.append(
                VisualParticle(
                    kind: .doorRuneGlow,
                    position: Vec2(doorBottomCenter.x + (u - 0.5) * 28.0, doorBottomCenter.y + 10.0 + Double(i) * 8.0),
                    velocity: Vec2((u - 0.5) * 18.0, 26.0 + u * 24.0),
                    age: 0.0,
                    lifetime: 0.52,
                    size: 4.5 + u * 2.5,
                    colorSeed: colorSeed
                )
            )
        }
    }

    private static func spawnVictoryConfetti(
        at doorBottomCenter: Vec2,
        world: TempleWorld,
        salt: UInt32
    ) {
        for i in 0..<14 {
            let u1 = deterministicUnit(tick: world.tickCount &+ i * 9, salt: salt &+ UInt32(i))
            let u2 = deterministicUnit(tick: world.tickCount &+ i * 17, salt: salt &+ UInt32(i + 53))
            let angle = (0.15 + u1 * 0.70) * .pi
            let speed = 65.0 + u2 * 105.0
            world.particles.append(
                VisualParticle(
                    kind: .victoryConfetti,
                    position: Vec2(doorBottomCenter.x + (u1 - 0.5) * 24.0, doorBottomCenter.y + 34.0),
                    velocity: Vec2(cos(angle) * speed, sin(angle) * speed),
                    age: 0.0,
                    lifetime: 0.75 + u2 * 0.35,
                    size: 4.5 + u1 * 3.0,
                    colorSeed: UInt32(i % 6)
                )
            )
        }
    }

    // MARK: - Clamping & Deterministic Hash Utilities

    @inline(__always)
    private static func clampCol(_ col: Int) -> Int {
        min(max(col, 0), TempleConstants.gridCols - 1)
    }

    @inline(__always)
    private static func clampRow(_ row: Int) -> Int {
        min(max(row, 0), TempleConstants.gridRows - 1)
    }

    @inline(__always)
    private static func deterministicUnit(tick: Int, salt: UInt32) -> Double {
        var x = UInt32(truncatingIfNeeded: tick) &* 0x9E37_79B9 &+ salt &* 0x85EB_CA6B
        x ^= x >> 16
        x &*= 0x7FEB_352D
        x ^= x >> 15
        x &*= 0x846C_A68B
        x ^= x >> 16
        return Double(x & 0xFFFF) / 65535.0
    }
}
