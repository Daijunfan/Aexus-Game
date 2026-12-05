import Foundation

public enum HoboEnemyAndPropAI {
    // MARK: - Enemy Factory

    /// 生成单个敌人的标准属性与初始状态（按难度缩放 HP 与攻击性）
    public static func makeEnemyInstance(
        spawn: HoboEnemySpawnSpec,
        difficulty: HoboDifficulty,
        nextID: Int
    ) -> HoboEnemyState {
        let clampedGroundY = clamp(
            spawn.groundY,
            min: HoboConstants.groundMinY,
            max: HoboConstants.groundMaxY
        )
        let scaledMaxHP = max(12.0, (spawn.archetype.baseHP * difficulty.enemyHPMultiplier).rounded())
        let defaultFacingRight: Bool
        if spawn.archetype.isVehicle {
            defaultFacingRight = false
        } else if !spawn.startsHostile {
            defaultFacingRight = (abs(spawn.variantSeed + nextID) % 2) == 0
        } else {
            defaultFacingRight = false
        }

        var enemy = HoboEnemyState(
            id: nextID,
            archetype: spawn.archetype,
            x: spawn.offsetX,
            groundY: clampedGroundY,
            facingRight: defaultFacingRight,
            hp: scaledMaxHP,
            maxHP: scaledMaxHP,
            carryingProp: spawn.initialProp,
            variantSeed: spawn.variantSeed,
            isHostile: spawn.startsHostile
        )

        let aggro = max(0.5, difficulty.enemyAggressionMultiplier)
        let stagger = Double(abs(nextID &+ spawn.variantSeed * 3) % 5) * 0.11
        enemy.attackCooldown = (0.36 + stagger) / aggro

        if spawn.archetype == .bossCityDumpTruck {
            enemy.aiState = .truckHornTelegraph
            enemy.stateTimer = 0.78
            enemy.isHostile = true
            enemy.carryingProp = nil
        } else if spawn.startsHostile {
            enemy.aiState = .chasing
            enemy.stateTimer = 0.0
        } else {
            enemy.aiState = .neutralStroll
            enemy.stateTimer = 1.1 + Double(abs(spawn.variantSeed + nextID) % 4) * 0.45
        }

        return enemy
    }

    // MARK: - Master 120Hz Step for Enemies, Props & Gross-Out Projectiles

    /// 更新局内所有存活/倒地敌人与 Boss（含橄榄球壮汉、西装男、暴怒警长及第 4 关独特横冲直撞的 City Dump Truck 垃圾车 Boss），
    /// 以及地面/空中可交互道具（铁皮垃圾桶、玻璃酒瓶）与体液弹体（口水、鼻涕、呕吐洪流、毒气波）的飞行与碰撞。
    public static func updateEnemiesPropsAndProjectiles(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        dt: Double
    ) -> [HoboAudioEvent] {
        guard dt > 0 else { return [] }
        var events: [HoboAudioEvent] = []

        // 1. Update player gross-out projectiles & AoE clouds against enemies
        updateProjectiles(state: &state, dt: dt, events: &events)

        // 2. Update street props (running kicks, parabolic throws, collisions & shattering)
        updateProps(state: &state, section: section, dt: dt, events: &events)

        // 3. Finalize any enemy whose HP reached <= 0 outside projectile/prop hits (e.g. melee if not yet marked)
        finalizeZeroHPEnemiesIfNeeded(state: &state, events: &events)

        // 4. Update all enemy & boss AI state machines (including City Dump Truck & Angry Cop backup)
        updateEnemiesAndBosses(state: &state, section: section, dt: dt, events: &events)

        // 5. Remove fully faded corpses & cap particle array safely
        state.enemies.removeAll { $0.aiState == .defeated && $0.corpseFadeTimer <= 0 }
        if state.particles.count > 160 {
            state.particles.removeFirst(state.particles.count - 160)
        }

        return events
    }

    // MARK: - 1. Gross-Out Projectiles & Clouds

    private static func updateProjectiles(
        state: inout HoboGameState,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        guard !state.projectiles.isEmpty else { return }

        var survivingProjectiles: [HoboProjectileState] = []
        survivingProjectiles.reserveCapacity(state.projectiles.count)

        for var proj in state.projectiles {
            proj.x += proj.vx * dt
            proj.remainingTime -= dt

            switch proj.kind {
            case .belchCloud, .fartCloud:
                proj.radius += 26.0 * dt
            case .poopShockwave:
                proj.radius += 54.0 * dt
            case .vomitStream:
                proj.radius += 34.0 * dt
            case .spitBlob, .snotRocket:
                break
            }

            if proj.remainingTime <= 0 {
                continue
            }

            let isSingleTarget = (proj.kind == .spitBlob || proj.kind == .snotRocket)
            var consumedSingleTarget = false

            for idx in state.enemies.indices {
                if consumedSingleTarget { break }
                let enemy = state.enemies[idx]
                guard enemy.hp > 0,
                      enemy.aiState != .defeated,
                      enemy.aiState != .truckExploding,
                      !proj.hitEnemyIDs.contains(enemy.id) else {
                    continue
                }

                // Skip hitting fully knocked-down airborne humanoids only if high in the air
                if enemy.zHeight > 56.0 && !enemy.archetype.isVehicle {
                    continue
                }

                let enemyHalfW = horizontalBodyHalfWidth(for: enemy.archetype)
                let baseZTol = enemy.archetype.isBoss ? HoboConstants.bossZHitTolerance : HoboConstants.zHitTolerance
                let zAllowance: Double
                switch proj.kind {
                case .belchCloud, .fartCloud, .poopShockwave:
                    zAllowance = baseZTol + 16.0
                case .vomitStream:
                    zAllowance = baseZTol + 10.0
                case .spitBlob, .snotRocket:
                    zAllowance = baseZTol + 4.0
                }

                guard abs(enemy.groundY - proj.groundY) <= zAllowance else {
                    continue
                }

                let hitHorizontally: Bool
                switch proj.kind {
                case .vomitStream:
                    let minX = proj.facingRight ? (proj.x - proj.radius * 0.45) : (proj.x - proj.radius * 1.15)
                    let maxX = proj.facingRight ? (proj.x + proj.radius * 1.15) : (proj.x + proj.radius * 0.45)
                    hitHorizontally = (enemy.x + enemyHalfW >= minX) && (enemy.x - enemyHalfW <= maxX)
                default:
                    hitHorizontally = abs(enemy.x - proj.x) <= (proj.radius + enemyHalfW)
                }

                guard hitHorizontally else { continue }

                proj.hitEnemyIDs.insert(enemy.id)
                let pushRight = (proj.kind == .fartCloud || proj.kind == .poopShockwave)
                    ? (enemy.x >= state.player.x)
                    : proj.facingRight

                applyGrossProjectileHit(
                    enemyIndex: idx,
                    projectile: proj,
                    pushRight: pushRight,
                    state: &state,
                    events: &events
                )

                if isSingleTarget {
                    consumedSingleTarget = true
                    proj.remainingTime = 0
                }
            }

            if proj.remainingTime > 0 && !consumedSingleTarget {
                survivingProjectiles.append(proj)
            }
        }

        state.projectiles = survivingProjectiles
    }

    private static func applyGrossProjectileHit(
        enemyIndex: Int,
        projectile: HoboProjectileState,
        pushRight: Bool,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        var enemy = state.enemies[enemyIndex]
        enemy.hp = max(0.0, enemy.hp - projectile.damage)
        enemy.isHostile = true

        let pushSign = pushRight ? 1.0 : -1.0
        let fxY = enemy.groundY - enemy.zHeight - (enemy.archetype.isVehicle ? 68.0 : 54.0)

        switch projectile.kind {
        case .vomitStream, .spitBlob, .snotRocket:
            spawnParticle(
                state: &state,
                kind: .vomitSplash,
                x: enemy.x,
                y: fxY,
                vx: pushSign * 42.0,
                vy: -24.0,
                scale: projectile.kind == .vomitStream ? 1.25 : 0.92,
                maxLifetime: 0.46
            )
        case .belchCloud, .fartCloud, .poopShockwave:
            spawnParticle(
                state: &state,
                kind: .stinkWave,
                x: enemy.x,
                y: fxY,
                vx: pushSign * 30.0,
                vy: -32.0,
                scale: projectile.kind == .poopShockwave ? 1.35 : 1.0,
                maxLifetime: 0.52
            )
        }

        if enemy.hp <= 0 {
            state.enemies[enemyIndex] = enemy
            handleEnemyDefeat(enemyIndex: enemyIndex, pushRight: pushRight, state: &state, events: &events)
            return
        }

        if enemy.archetype.isVehicle {
            // Vehicle takes full corrosion/blast damage and dents/smokes without entering humanoid stun pose
            spawnParticle(
                state: &state,
                kind: .metalDent,
                x: enemy.x - pushSign * 18.0,
                y: fxY,
                vx: -pushSign * 35.0,
                vy: -40.0,
                scale: 1.1,
                maxLifetime: 0.40
            )
            if enemy.aiState == .truckIdleBraking {
                enemy.stateTimer = min(2.4, enemy.stateTimer + 0.18)
            }
            state.enemies[enemyIndex] = enemy
            state.targetHUD = HoboTargetHUDInfo(
                archetype: enemy.archetype,
                hp: enemy.hp,
                maxHP: enemy.maxHP,
                expression: .shocked,
                displayTimer: 4.5
            )
        } else {
            dropEnemyCarriedPropIfNeeded(enemy: &enemy, state: &state)
            let stun = enemy.archetype.isBoss ? (projectile.stunDuration * 0.72) : projectile.stunDuration
            enemy.aiState = .disgustedStun
            enemy.stunTimer = max(enemy.stunTimer, stun)
            enemy.stateTimer = enemy.stunTimer
            enemy.activeHitDispatched = false
            enemy.vx = pushSign * (projectile.kind == .poopShockwave ? 105.0 : 52.0)
            enemy.vy = 0
            enemy.facingRight = !pushRight

            spawnParticle(
                state: &state,
                kind: .dizzyStars,
                x: enemy.x,
                y: enemy.groundY - 76.0,
                vx: 0,
                vy: -12.0,
                scale: 1.0,
                maxLifetime: min(1.1, stun)
            )

            state.enemies[enemyIndex] = enemy
            state.targetHUD = HoboTargetHUDInfo(
                archetype: enemy.archetype,
                hp: enemy.hp,
                maxHP: enemy.maxHP,
                expression: .disgusted,
                displayTimer: 4.0
            )
        }

        // Nearby neutral bystanders get shocked into alertness when gross combos hit next to them
        alertNearbyCitizens(aroundX: enemy.x, groundY: enemy.groundY, radiusX: 140.0, state: &state)
    }

    // MARK: - 2. Street Props (Trash Cans & Glass Bottles)

    private static func updateProps(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        guard !state.props.isEmpty else { return }

        let playerSprinting = state.player.isRunning
            || state.player.moveState == .run
            || state.player.moveState == .dashBellySlam
            || state.player.moveState == .dashSlideKick

        for i in state.props.indices {
            if state.props[i].isBroken {
                state.props[i].breakTimer -= dt
                state.props[i].x += state.props[i].vx * dt * 0.25
                continue
            }

            // Double-tap sprint kicks/punts ground props flying!
            if !state.props[i].isThrown,
               state.props[i].zHeight < 8.0,
               playerSprinting,
               state.player.hp > 0,
               abs(state.player.x - state.props[i].x) <= 28.0,
               abs(state.player.groundY - state.props[i].groundY) <= 22.0 {
                let dir = state.player.facingRight ? 1.0 : -1.0
                state.props[i].vx = dir * (state.props[i].kind == .glassBottle ? 335.0 : 285.0)
                state.props[i].vy = clamp((state.props[i].groundY - state.player.groundY) * 1.8, min: -65.0, max: 65.0)
                state.props[i].vz = state.props[i].kind == .glassBottle ? 175.0 : 215.0
                state.props[i].zHeight = max(state.props[i].zHeight, 8.0)
                state.props[i].isThrown = true
                state.props[i].thrownByPlayer = true
                events.append(state.props[i].kind == .trashCan ? .trashCanClang : .kickLight)
            }

            let isMoving = state.props[i].isThrown
                || state.props[i].zHeight > 0.01
                || abs(state.props[i].vx) > 1.0
                || abs(state.props[i].vy) > 1.0

            guard isMoving else { continue }

            state.props[i].x += state.props[i].vx * dt
            state.props[i].groundY = clamp(
                state.props[i].groundY + state.props[i].vy * dt,
                min: HoboConstants.groundMinY,
                max: HoboConstants.groundMaxY
            )

            if state.props[i].isThrown || state.props[i].zHeight > 0.0 {
                state.props[i].zHeight += state.props[i].vz * dt
                state.props[i].vz -= HoboConstants.gravityZ * dt
                let spinDir = state.props[i].vx >= 0 ? 1.0 : -1.0
                let spinSpeed = state.props[i].kind == .glassBottle ? 12.0 : 6.8
                state.props[i].rotation += spinDir * spinSpeed * dt
            } else {
                state.props[i].vx *= max(0.0, 1.0 - 7.5 * dt)
                state.props[i].vy *= max(0.0, 1.0 - 7.5 * dt)
            }

            // Check airborne / sliding thrown prop collisions
            if state.props[i].isThrown && !state.props[i].isBroken {
                if state.props[i].thrownByPlayer {
                    if checkPlayerPropHitEnemies(propIndex: i, state: &state, events: &events) {
                        continue
                    }
                } else {
                    if checkEnemyPropHitPlayer(propIndex: i, state: &state, events: &events) {
                        continue
                    }
                }
            }

            // Ground impact or world boundary break (single-throw breakable props per 2008 original spec)
            let outOfBounds = state.props[i].x < -40.0
                || state.props[i].x > section.worldLength + 60.0
                || abs(state.props[i].x - (state.cameraX + 300.0)) > 520.0

            if state.props[i].isThrown && (state.props[i].zHeight <= 0.0 && state.props[i].vz <= 0.0 || outOfBounds) {
                state.props[i].zHeight = 0.0
                shatterOrDentProp(propIndex: i, state: &state, events: &events)
            } else if state.props[i].zHeight < 0.0 {
                state.props[i].zHeight = 0.0
                state.props[i].vz = 0.0
            }
        }

        state.props.removeAll { $0.isBroken && $0.breakTimer <= 0 }
    }

    private static func checkPlayerPropHitEnemies(
        propIndex: Int,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) -> Bool {
        let prop = state.props[propIndex]
        var primaryHitIdx: Int?

        for idx in state.enemies.indices {
            let enemy = state.enemies[idx]
            guard enemy.hp > 0,
                  enemy.aiState != .defeated,
                  enemy.aiState != .truckExploding else {
                continue
            }
            let zTol = enemy.archetype.isBoss ? HoboConstants.bossZHitTolerance : HoboConstants.zHitTolerance
            let halfW = horizontalBodyHalfWidth(for: enemy.archetype)
            let maxHitZ = enemy.archetype.isVehicle ? 105.0 : 82.0
            if prop.zHeight <= maxHitZ,
               abs(prop.groundY - enemy.groundY) <= zTol,
               abs(prop.x - enemy.x) <= (prop.kind.hitRadius + halfW) {
                primaryHitIdx = idx
                break
            }
        }

        guard let hitIdx = primaryHitIdx else { return false }
        let pushRight = prop.vx >= 0

        switch prop.kind {
        case .glassBottle:
            damageEnemyFromProp(
                enemyIndex: hitIdx,
                damage: prop.kind.throwDamage,
                knockdown: false,
                stunDuration: 1.10,
                pushRight: pushRight,
                label: "CRASH!",
                state: &state,
                events: &events
            )
        case .trashCan:
            // Primary target + nearby AoE splash knockdown!
            let impactX = state.enemies[hitIdx].x
            let impactY = state.enemies[hitIdx].groundY
            damageEnemyFromProp(
                enemyIndex: hitIdx,
                damage: prop.kind.throwDamage,
                knockdown: true,
                stunDuration: 0.95,
                pushRight: pushRight,
                label: "CLANG!",
                state: &state,
                events: &events
            )

            for idx in state.enemies.indices where idx != hitIdx {
                let other = state.enemies[idx]
                guard other.hp > 0,
                      other.aiState != .defeated,
                      other.aiState != .truckExploding else {
                    continue
                }
                let zTol = other.archetype.isBoss ? HoboConstants.bossZHitTolerance : HoboConstants.zHitTolerance
                if abs(other.groundY - impactY) <= zTol + 8.0,
                   abs(other.x - impactX) <= 56.0 + horizontalBodyHalfWidth(for: other.archetype) {
                    damageEnemyFromProp(
                        enemyIndex: idx,
                        damage: prop.kind.throwDamage * 0.72,
                        knockdown: true,
                        stunDuration: 0.75,
                        pushRight: other.x >= impactX ? true : pushRight,
                        label: nil,
                        state: &state,
                        events: &events
                    )
                }
            }
        }

        shatterOrDentProp(propIndex: propIndex, state: &state, events: &events)
        return true
    }

    private static func damageEnemyFromProp(
        enemyIndex: Int,
        damage: Double,
        knockdown: Bool,
        stunDuration: Double,
        pushRight: Bool,
        label: String?,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        var enemy = state.enemies[enemyIndex]
        enemy.hp = max(0.0, enemy.hp - damage)
        enemy.isHostile = true
        let pushSign = pushRight ? 1.0 : -1.0

        if let label {
            spawnParticle(
                state: &state,
                kind: knockdown ? .hitStarPow : .hitStarSmack,
                x: enemy.x,
                y: enemy.groundY - enemy.zHeight - 58.0,
                vx: pushSign * 20.0,
                vy: -18.0,
                scale: 1.15,
                maxLifetime: 0.45,
                label: label
            )
        }

        if enemy.hp <= 0 {
            state.enemies[enemyIndex] = enemy
            handleEnemyDefeat(enemyIndex: enemyIndex, pushRight: pushRight, state: &state, events: &events)
            return
        }

        if enemy.archetype.isVehicle {
            if enemy.aiState == .truckIdleBraking {
                enemy.stateTimer = min(2.4, enemy.stateTimer + 0.15)
            }
            state.enemies[enemyIndex] = enemy
            state.targetHUD = HoboTargetHUDInfo(
                archetype: enemy.archetype,
                hp: enemy.hp,
                maxHP: enemy.maxHP,
                expression: .hurt,
                displayTimer: 4.5
            )
            return
        }

        dropEnemyCarriedPropIfNeeded(enemy: &enemy, state: &state)
        enemy.facingRight = !pushRight
        enemy.activeHitDispatched = false

        if knockdown {
            enemy.aiState = .knockdown
            enemy.stateTimer = 0.88
            enemy.vx = pushSign * 155.0
            enemy.vz = 205.0
            enemy.zHeight = max(enemy.zHeight, 4.0)
        } else {
            enemy.aiState = .hurt
            enemy.stunTimer = max(enemy.stunTimer, enemy.archetype.isBoss ? stunDuration * 0.55 : stunDuration)
            enemy.stateTimer = max(0.45, enemy.stunTimer)
            enemy.vx = pushSign * 85.0
        }

        state.enemies[enemyIndex] = enemy
        state.targetHUD = HoboTargetHUDInfo(
            archetype: enemy.archetype,
            hp: enemy.hp,
            maxHP: enemy.maxHP,
            expression: .hurt,
            displayTimer: 4.0
        )
        alertNearbyCitizens(aroundX: enemy.x, groundY: enemy.groundY, radiusX: 130.0, state: &state)
    }

    private static func checkEnemyPropHitPlayer(
        propIndex: Int,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) -> Bool {
        let prop = state.props[propIndex]
        guard canDamagePlayer(state.player),
              prop.zHeight <= 72.0,
              abs(prop.groundY - state.player.groundY) <= HoboConstants.zHitTolerance,
              abs(prop.x - state.player.x) <= (prop.kind.hitRadius + 16.0) else {
            return false
        }

        let baseDmg = prop.kind == .trashCan ? 15.0 : 10.5
        let pushRight = prop.vx >= 0
        inflictDamageOnPlayer(
            rawDamage: baseDmg,
            knockdown: prop.kind == .trashCan,
            pushRight: pushRight,
            hitLabel: prop.kind == .trashCan ? "CLANG!" : "SMACK!",
            state: &state,
            events: &events
        )
        shatterOrDentProp(propIndex: propIndex, state: &state, events: &events)
        return true
    }

    private static func shatterOrDentProp(
        propIndex: Int,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        let prop = state.props[propIndex]
        state.props[propIndex].isThrown = false
        state.props[propIndex].isBroken = true
        state.props[propIndex].vx *= 0.2
        state.props[propIndex].vy = 0
        state.props[propIndex].vz = 0
        state.props[propIndex].breakTimer = prop.kind == .glassBottle ? 0.42 : 0.56

        let baseY = prop.groundY - prop.zHeight - 12.0
        switch prop.kind {
        case .glassBottle:
            events.append(.bottleShatter)
            for k in 0..<4 {
                let angle = Double(k) * 1.57 + 0.4
                spawnParticle(
                    state: &state,
                    kind: .glassShard,
                    x: prop.x,
                    y: baseY,
                    vx: cos(angle) * 75.0,
                    vy: sin(angle) * 45.0 - 35.0,
                    scale: 0.9,
                    maxLifetime: 0.42
                )
            }
        case .trashCan:
            events.append(.trashCanClang)
            for k in 0..<2 {
                let sign = k == 0 ? -1.0 : 1.0
                spawnParticle(
                    state: &state,
                    kind: .metalDent,
                    x: prop.x + sign * 10.0,
                    y: baseY - 8.0,
                    vx: sign * 52.0,
                    vy: -42.0,
                    scale: 1.05,
                    maxLifetime: 0.48
                )
            }
        }
    }

    // MARK: - 3. Citizens, Police, Humanoid Bosses & City Dump Truck AI

    private static func updateEnemiesAndBosses(
        state: inout HoboGameState,
        section: HoboSectionBlueprint,
        dt: Double,
        events: inout [HoboAudioEvent]
    ) {
        guard !state.enemies.isEmpty else { return }

        // Count currently active melee windups/swings so crowd combat stays readable and fair (max 2 simultaneous melee swings)
        var activeMeleeSwings = state.enemies.reduce(into: 0) { count, e in
            if e.hp > 0 && (e.aiState == .windupPunch || e.aiState == .attackingPunch || e.aiState == .attackingHeadbutt) {
                count += 1
            }
        }

        let aliveHostileCount = state.enemies.reduce(into: 0) { count, e in
            if e.hp > 0 && e.aiState != .defeated && e.aiState != .truckExploding {
                count += 1
            }
        }

        var newlySummonedBackups: [HoboEnemyState] = []

        for idx in state.enemies.indices {
            // Tick common vertical Z physics for airborne/knocked enemies
            if state.enemies[idx].zHeight > 0.0 || state.enemies[idx].vz != 0.0 {
                state.enemies[idx].zHeight += state.enemies[idx].vz * dt
                state.enemies[idx].vz -= HoboConstants.gravityZ * dt
                if state.enemies[idx].zHeight <= 0.0 {
                    state.enemies[idx].zHeight = 0.0
                    state.enemies[idx].vz = 0.0
                }
            }

            if state.enemies[idx].attackCooldown > 0.0 {
                state.enemies[idx].attackCooldown = max(0.0, state.enemies[idx].attackCooldown - dt)
            }

            let aiState = state.enemies[idx].aiState
            if aiState == .defeated {
                state.enemies[idx].vx *= max(0.0, 1.0 - 8.0 * dt)
                state.enemies[idx].x += state.enemies[idx].vx * dt
                state.enemies[idx].corpseFadeTimer -= dt
                continue
            }

            if state.enemies[idx].archetype == .bossCityDumpTruck {
                updateCityDumpTruckBoss(
                    enemyIndex: idx,
                    section: section,
                    dt: dt,
                    state: &state,
                    events: &events
                )
                continue
            }

            // Angry Cop Boss backup whistle at 66% and 33% HP (strictly capped at 2 backups total)
            if state.enemies[idx].archetype == .bossAngryCop,
               state.enemies[idx].hp > 0,
               state.enemies[idx].maxHP > 0 {
                let hpRatio = state.enemies[idx].hp / state.enemies[idx].maxHP
                let summonedSoFar = state.enemies[idx].truckPassesCompleted
                if (summonedSoFar == 0 && hpRatio <= 0.66) || (summonedSoFar == 1 && hpRatio <= 0.33) {
                    state.enemies[idx].truckPassesCompleted = summonedSoFar + 1
                    let spawnLeft = (summonedSoFar % 2 == 0)
                    let spawnX = clamp(
                        spawnLeft ? (state.cameraX + 36.0) : (state.cameraX + HoboConstants.logicalWidth - 36.0),
                        min: 36.0,
                        max: max(80.0, section.worldLength - 36.0)
                    )
                    let spawnY = clamp(
                        state.enemies[idx].groundY + (spawnLeft ? -28.0 : 28.0),
                        min: HoboConstants.groundMinY + 8.0,
                        max: HoboConstants.groundMaxY - 8.0
                    )
                    let nextID = allocateEntityID(state: &state)
                    let backupSpec = HoboEnemySpawnSpec(
                        archetype: .beatCop,
                        offsetX: spawnX,
                        groundY: spawnY,
                        startsHostile: true,
                        variantSeed: nextID
                    )
                    var cop = makeEnemyInstance(spawn: backupSpec, difficulty: state.difficulty, nextID: nextID)
                    cop.facingRight = spawnX < state.player.x
                    newlySummonedBackups.append(cop)
                    events.append(.policeSiren)
                }
            }

            updateHumanoidEnemy(
                enemyIndex: idx,
                section: section,
                aliveCount: aliveHostileCount,
                activeMeleeSwings: &activeMeleeSwings,
                dt: dt,
                state: &state,
                events: &events
            )
        }

        if !newlySummonedBackups.isEmpty {
            state.enemies.append(contentsOf: newlySummonedBackups)
        }
    }

    private static func updateHumanoidEnemy(
        enemyIndex: Int,
        section: HoboSectionBlueprint,
        aliveCount: Int,
        activeMeleeSwings: inout Int,
        dt: Double,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        var enemy = state.enemies[enemyIndex]
        let aggro = state.difficulty.enemyAggressionMultiplier
        let speedScale = state.difficulty == .hard ? 1.12 : (state.difficulty == .easy ? 0.90 : 1.0)
        let moveSpeed = enemy.archetype.moveSpeed * speedScale
        let zTol = enemy.archetype.isBoss ? HoboConstants.bossZHitTolerance : HoboConstants.zHitTolerance

        switch enemy.aiState {
        case .neutralStroll:
            enemy.stateTimer -= dt
            let dir = enemy.facingRight ? 1.0 : -1.0
            let strollPhase = abs(enemy.variantSeed + enemy.id) % 3
            enemy.vx = (strollPhase == 0 && enemy.stateTimer < 0.45) ? 0.0 : (dir * 42.0)
            enemy.vy = 0.0
            enemy.x += enemy.vx * dt

            if state.isCameraLocked {
                let minLockX = state.cameraX + 42.0
                let maxLockX = state.cameraX + HoboConstants.logicalWidth - 42.0
                if enemy.x < minLockX {
                    enemy.facingRight = true
                    enemy.x += 95.0 * dt
                } else if enemy.x > maxLockX {
                    enemy.facingRight = false
                    enemy.x -= 95.0 * dt
                }
            } else if enemy.x < 48.0 {
                enemy.x = 48.0
                enemy.facingRight = true
            } else if enemy.x > section.worldLength - 48.0 {
                enemy.x = section.worldLength - 48.0
                enemy.facingRight = false
            }

            if enemy.stateTimer <= 0.0 {
                enemy.facingRight.toggle()
                enemy.stateTimer = 1.6 + Double(abs(enemy.id + enemy.variantSeed) % 4) * 0.55
            }

            // Provocation check: Hobo fights/runs/gross-attacks nearby, invades personal space, or wave cleanup
            let dx = state.player.x - enemy.x
            let dy = state.player.groundY - enemy.groundY
            let playerAggressiveMove: Bool = {
                switch state.player.moveState {
                case .punch1, .punch2, .punch3, .bellyStrike4,
                     .kick1, .headbutt2, .rearKick3,
                     .dashBellySlam, .dashSlideKick,
                     .throwProp, .combo:
                    return true
                default:
                    return state.player.isRunning
                }
            }()

            let provokedByAction = playerAggressiveMove && abs(dx) <= 135.0 && abs(dy) <= 68.0
            let provokedByProximity = abs(dx) <= 44.0 && abs(dy) <= 28.0
            let provokedByWaveLock = state.isCameraLocked && (aliveCount <= 2 || abs(dx) <= 165.0)

            if provokedByAction || provokedByProximity || provokedByWaveLock {
                enemy.isHostile = true
                enemy.facingRight = dx >= 0
                enemy.aiState = .alerted
                enemy.stateTimer = 0.26
                enemy.vx = 0
            }

        case .alerted:
            enemy.vx = 0
            enemy.vy = 0
            enemy.facingRight = state.player.x >= enemy.x
            enemy.stateTimer -= dt
            if enemy.stateTimer <= 0.0 {
                enemy.aiState = .chasing
                enemy.attackCooldown = max(enemy.attackCooldown, 0.20 / aggro)
            }

        case .hurt:
            enemy.stateTimer -= dt
            if enemy.stunTimer > 0 {
                enemy.stunTimer = max(0.0, enemy.stunTimer - dt)
            }
            enemy.vx *= max(0.0, 1.0 - 7.5 * dt)
            enemy.x += enemy.vx * dt
            if enemy.stateTimer <= 0.0 && enemy.stunTimer <= 0.0 {
                enemy.aiState = .chasing
                enemy.vx = 0
                enemy.attackCooldown = max(enemy.attackCooldown, 0.24 / aggro)
            }

        case .disgustedStun:
            enemy.stunTimer -= dt
            enemy.stateTimer = enemy.stunTimer
            enemy.vx *= max(0.0, 1.0 - 6.5 * dt)
            enemy.x += enemy.vx * dt
            if enemy.stunTimer <= 0.0 {
                enemy.stunTimer = 0.0
                enemy.aiState = .chasing
                enemy.vx = 0
                enemy.attackCooldown = max(enemy.attackCooldown, 0.28 / aggro)
            }

        case .knockdown:
            enemy.stateTimer -= dt
            if enemy.zHeight <= 0.0 {
                enemy.vx *= max(0.0, 1.0 - 8.5 * dt)
            }
            enemy.x += enemy.vx * dt
            if enemy.zHeight <= 0.0 && enemy.stateTimer <= 0.0 {
                enemy.aiState = .chasing
                enemy.vx = 0
                enemy.attackCooldown = max(enemy.attackCooldown, 0.35 / aggro)
            }

        case .seekingProp:
            if enemy.carryingProp != nil {
                enemy.aiState = .chasing
                break
            }
            guard let targetPropIdx = nearestPickupablePropIndex(for: enemy, state: state) else {
                enemy.aiState = .chasing
                break
            }
            let targetProp = state.props[targetPropIdx]
            let dx = targetProp.x - enemy.x
            let dy = targetProp.groundY - enemy.groundY
            let dist = hypot(dx, dy)
            enemy.facingRight = dx >= 0

            if dist <= 24.0 {
                enemy.carryingProp = targetProp.kind
                state.props.remove(at: targetPropIdx)
                enemy.aiState = .chasing
                enemy.attackCooldown = 0.28 / aggro
                enemy.vx = 0
                enemy.vy = 0
                events.append(.propPickup)
            } else {
                enemy.vx = (dx / max(1.0, dist)) * moveSpeed * 1.05
                enemy.vy = (dy / max(1.0, dist)) * moveSpeed * 0.80
                enemy.x += enemy.vx * dt
                enemy.groundY += enemy.vy * dt
            }

        case .throwingProp:
            enemy.stateTimer -= dt
            enemy.vx = 0
            enemy.vy = 0
            enemy.facingRight = state.player.x >= enemy.x

            if !enemy.activeHitDispatched && enemy.stateTimer <= 0.17 {
                enemy.activeHitDispatched = true
                if let kind = enemy.carryingProp {
                    enemy.carryingProp = nil
                    let dir = enemy.facingRight ? 1.0 : -1.0
                    let propID = allocateEntityID(state: &state)
                    let dyToPlayer = state.player.groundY - enemy.groundY
                    let speedX = (kind == .glassBottle ? 290.0 : 235.0) * (state.difficulty == .hard ? 1.12 : 1.0)
                    let vy = clamp(dyToPlayer * 1.35, min: -58.0, max: 58.0)
                    let vz = kind == .trashCan ? 150.0 : 88.0
                    let thrown = HoboPropState(
                        id: propID,
                        kind: kind,
                        x: enemy.x + dir * 22.0,
                        groundY: enemy.groundY,
                        zHeight: kind == .trashCan ? 40.0 : 32.0,
                        vx: dir * speedX,
                        vy: vy,
                        vz: vz,
                        rotation: 0,
                        isThrown: true,
                        thrownByPlayer: false
                    )
                    state.props.append(thrown)
                }
            }

            if enemy.stateTimer <= 0.0 {
                enemy.aiState = .chasing
                enemy.activeHitDispatched = false
                enemy.attackCooldown = (0.68 / aggro)
            }

        case .windupPunch:
            enemy.stateTimer -= dt
            enemy.vx *= max(0.0, 1.0 - 10.0 * dt)
            enemy.vy = 0
            enemy.x += enemy.vx * dt
            enemy.facingRight = state.player.x >= enemy.x

            if enemy.stateTimer <= 0.0 {
                let useHeadbutt = shouldUseHeadbutt(enemy: enemy, frameTick: state.frameTick)
                enemy.activeHitDispatched = false
                if useHeadbutt {
                    enemy.aiState = .attackingHeadbutt
                    enemy.stateTimer = 0.28
                    enemy.vx = (enemy.facingRight ? 1.0 : -1.0) * (enemy.archetype.isBoss ? 125.0 : 82.0)
                } else {
                    enemy.aiState = .attackingPunch
                    enemy.stateTimer = 0.23
                    enemy.vx = (enemy.facingRight ? 1.0 : -1.0) * (enemy.archetype.isBoss ? 80.0 : 42.0)
                }
            }

        case .attackingPunch, .attackingHeadbutt:
            let isHeadbutt = (enemy.aiState == .attackingHeadbutt)
            enemy.stateTimer -= dt
            enemy.vx *= max(0.0, 1.0 - 6.5 * dt)
            enemy.x += enemy.vx * dt

            let strikeThreshold = isHeadbutt ? 0.19 : 0.15
            if !enemy.activeHitDispatched && enemy.stateTimer <= strikeThreshold {
                enemy.activeHitDispatched = true
                let reachX: Double = enemy.archetype.isBoss ? 56.0 : (isHeadbutt ? 48.0 : 44.0)
                let dx = state.player.x - enemy.x
                let inFront = enemy.facingRight ? (dx >= -12.0 && dx <= reachX) : (dx <= 12.0 && dx >= -reachX)
                let inLane = abs(state.player.groundY - enemy.groundY) <= zTol

                if inFront && inLane && canDamagePlayer(state.player) {
                    let dmgMult = isHeadbutt ? 1.28 : 1.0
                    let knockdownHit = isHeadbutt && (enemy.archetype.isBoss || enemy.archetype == .riotCop || enemy.archetype == .bouncer)
                    inflictDamageOnPlayer(
                        rawDamage: enemy.archetype.baseDamage * dmgMult,
                        knockdown: knockdownHit,
                        pushRight: enemy.facingRight,
                        hitLabel: isHeadbutt ? "CRACK!" : (enemy.archetype.isBoss ? "POW!" : "SMACK!"),
                        isHeadbutt: isHeadbutt,
                        isHeavyBoss: enemy.archetype.isBoss,
                        state: &state,
                        events: &events
                    )
                }
            }

            if enemy.stateTimer <= 0.0 {
                enemy.aiState = .chasing
                enemy.activeHitDispatched = false
                enemy.vx = 0
                let baseCD: Double
                switch enemy.archetype {
                case .bossBusinessman: baseCD = 0.36
                case .bossFootballPlayer, .bossAngryCop: baseCD = 0.44
                case .beatCop, .riotCop, .bouncer: baseCD = 0.62
                default: baseCD = 0.78
                }
                enemy.attackCooldown = baseCD / aggro
            }

        case .chasing, .truckIdleBraking, .truckHornTelegraph, .truckRamming, .truckExploding, .defeated:
            let dxToPlayer = state.player.x - enemy.x
            let dyToPlayer = state.player.groundY - enemy.groundY
            enemy.facingRight = dxToPlayer >= 0

            // Opportunistically seek nearby ground prop for street punks / workers
            if enemy.carryingProp == nil,
               !enemy.archetype.isBoss,
               canOpportunisticallySeekProp(archetype: enemy.archetype),
               abs(dxToPlayer) > 82.0,
               nearestPickupablePropIndex(for: enemy, state: state) != nil,
               ((enemy.id + state.frameTick / 90) % 4 == 0) {
                enemy.aiState = .seekingProp
                break
            }

            // If holding a bottle or trash can, line up Z lane at medium range and hurl it!
            if enemy.carryingProp != nil {
                let absDX = abs(dxToPlayer)
                if absDX >= 85.0 && absDX <= 255.0 && abs(dyToPlayer) <= 20.0 && enemy.attackCooldown <= 0.0 {
                    enemy.aiState = .throwingProp
                    enemy.stateTimer = 0.34
                    enemy.activeHitDispatched = false
                    enemy.vx = 0
                    enemy.vy = 0
                    break
                } else {
                    // Position to throw range (~155pt) and align groundY
                    let desiredDist = 155.0
                    let targetX = state.player.x + (dxToPlayer >= 0 ? -desiredDist : desiredDist)
                    let moveDX = targetX - enemy.x
                    enemy.vx = abs(moveDX) > 8.0 ? (moveDX >= 0 ? moveSpeed : -moveSpeed) : 0.0
                    enemy.vy = abs(dyToPlayer) > 5.0 ? clamp(dyToPlayer * 3.0, min: -moveSpeed * 0.82, max: moveSpeed * 0.82) : 0.0
                    enemy.x += enemy.vx * dt
                    enemy.groundY += enemy.vy * dt
                    break
                }
            }

            // Flanking slot target around Hobo
            let preferRightSide = ((enemy.id + abs(enemy.variantSeed)) % 2 == 0)
            let rawSlotSign: Double = {
                if abs(dxToPlayer) > 130.0 {
                    return dxToPlayer >= 0 ? -1.0 : 1.0
                }
                return preferRightSide ? 1.0 : -1.0
            }()

            let meleeRange: Double = enemy.archetype.isBoss ? 46.0 : 38.0
            var desiredX = state.player.x + rawSlotSign * meleeRange
            if state.isCameraLocked {
                let minArenaX = state.cameraX + 34.0
                let maxArenaX = state.cameraX + HoboConstants.logicalWidth - 34.0
                if desiredX < minArenaX || desiredX > maxArenaX {
                    desiredX = state.player.x - rawSlotSign * meleeRange
                }
            }

            let laneOffset = Double(((enemy.id % 3) - 1)) * 7.0
            let desiredY = clamp(
                state.player.groundY + laneOffset,
                min: HoboConstants.groundMinY + 4.0,
                max: HoboConstants.groundMaxY - 4.0
            )

            // Football Player Tackle Rush boost at mid-long range!
            var effectiveSpeedX = moveSpeed
            if enemy.archetype == .bossFootballPlayer && abs(dxToPlayer) > 95.0 && abs(dyToPlayer) < 34.0 {
                effectiveSpeedX = moveSpeed * 1.36
            } else if enemy.archetype == .bossBusinessman && abs(dxToPlayer) > 70.0 {
                effectiveSpeedX = moveSpeed * 1.18
            }

            // Gentle separation from fellow enemies so sprites don't stack on 1 pixel
            var sepX = 0.0
            var sepY = 0.0
            for j in state.enemies.indices where j != enemyIndex {
                let peer = state.enemies[j]
                guard peer.hp > 0, peer.aiState != .defeated, !peer.archetype.isVehicle else { continue }
                let ox = enemy.x - peer.x
                let oy = enemy.groundY - peer.groundY
                if abs(ox) < 26.0 && abs(oy) < 16.0 {
                    sepX += (ox >= 0 ? 1.0 : -1.0) * 32.0
                    sepY += (oy >= 0 ? 1.0 : -1.0) * 18.0
                }
            }

            let stepDX = desiredX - enemy.x
            let stepDY = desiredY - enemy.groundY
            enemy.vx = (abs(stepDX) > 5.0 ? (stepDX >= 0 ? effectiveSpeedX : -effectiveSpeedX) : 0.0) + sepX
            enemy.vy = (abs(stepDY) > 3.5 ? clamp(stepDY * 3.4, min: -moveSpeed * 0.78, max: moveSpeed * 0.78) : 0.0) + sepY

            enemy.x += enemy.vx * dt
            enemy.groundY += enemy.vy * dt

            // Initiate melee windup when in striking envelope & attacker token available
            let strikeReach = enemy.archetype.isBoss ? 52.0 : 42.0
            let canTakeSwingToken = enemy.archetype.isBoss || activeMeleeSwings < 2
            if abs(state.player.x - enemy.x) <= strikeReach,
               abs(state.player.groundY - enemy.groundY) <= zTol,
               enemy.attackCooldown <= 0.0,
               canTakeSwingToken,
               state.player.hp > 0,
               state.player.moveState != .knockdown {
                activeMeleeSwings += 1
                enemy.facingRight = state.player.x >= enemy.x
                enemy.aiState = .windupPunch
                let baseWindup: Double = enemy.archetype.isBoss ? 0.13 : (enemy.archetype == .beatCop || enemy.archetype == .riotCop ? 0.18 : 0.22)
                enemy.stateTimer = baseWindup / aggro
                enemy.activeHitDispatched = false
                enemy.vx = 0
                enemy.vy = 0
            }
        }

        // Clamp groundY and keep locked-wave enemies inside visible camera arena once spawned
        enemy.groundY = clamp(
            enemy.groundY,
            min: HoboConstants.groundMinY,
            max: HoboConstants.groundMaxY
        )

        if state.isCameraLocked {
            let arenaMinX = max(24.0, state.cameraX + 24.0)
            let arenaMaxX = min(section.worldLength - 24.0, state.cameraX + HoboConstants.logicalWidth - 24.0)
            if arenaMaxX > arenaMinX {
                if enemy.x < arenaMinX - 8.0 {
                    enemy.x = min(arenaMinX, enemy.x + 210.0 * dt)
                } else if enemy.x > arenaMaxX + 8.0 {
                    enemy.x = max(arenaMaxX, enemy.x - 210.0 * dt)
                } else {
                    enemy.x = clamp(enemy.x, min: arenaMinX, max: arenaMaxX)
                }
            }
        } else {
            enemy.x = clamp(enemy.x, min: 24.0, max: max(60.0, section.worldLength - 24.0))
        }

        state.enemies[enemyIndex] = enemy
    }

    // MARK: - 4. Section 4 Vehicle Boss: CITY DUMP TRUCK

    private static func updateCityDumpTruckBoss(
        enemyIndex: Int,
        section: HoboSectionBlueprint,
        dt: Double,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        var truck = state.enemies[enemyIndex]
        let hpRatio = truck.maxHP > 0 ? (truck.hp / truck.maxHP) : 0.0

        // Arena horizontal bounds strictly within visible street so the truck never drives offscreen and stalls
        var leftBound = max(78.0, state.cameraX + 86.0)
        var rightBound = min(section.worldLength - 78.0, state.cameraX + HoboConstants.logicalWidth - 86.0)
        if rightBound - leftBound < 260.0 {
            rightBound = max(360.0, section.worldLength - 86.0)
            leftBound = max(86.0, rightBound - 420.0)
        }

        // Progressive damage smoke (Phase 2 < 68% HP, Phase 3 < 35% HP)
        if truck.hp > 0 && truck.aiState != .truckExploding {
            let smokeInterval = hpRatio < 0.35 ? 10 : (hpRatio < 0.68 ? 20 : 38)
            if state.frameTick % smokeInterval == 0 {
                let cabOffset = truck.facingRight ? 36.0 : -36.0
                spawnParticle(
                    state: &state,
                    kind: .truckSmoke,
                    x: truck.x + cabOffset,
                    y: truck.groundY - 88.0,
                    vx: (truck.facingRight ? -24.0 : 24.0),
                    vy: -46.0,
                    scale: hpRatio < 0.35 ? 1.45 : 1.12,
                    maxLifetime: 0.72
                )
            }
        }

        switch truck.aiState {
        case .truckHornTelegraph:
            if truck.stateTimer <= 0.0 {
                truck.stateTimer = hpRatio < 0.35 ? 0.58 : (hpRatio < 0.68 ? 0.68 : 0.80)
                events.append(.truckHorn)
            }

            // Always aim toward the open half of the arena so every charge traverses the screen
            if truck.x <= leftBound + 95.0 {
                truck.facingRight = true
            } else if truck.x >= rightBound - 95.0 {
                truck.facingRight = false
            } else {
                truck.facingRight = state.player.x >= truck.x
            }

            truck.vx = 0
            // Steer toward Hobo's Z-lane early in telegraph, then lock lane for last 0.34s to allow fair 2.5D Z-dodge!
            if truck.stateTimer > 0.34 {
                let dy = state.player.groundY - truck.groundY
                let steerSpeed = 120.0
                truck.vy = clamp(dy * 3.0, min: -steerSpeed, max: steerSpeed)
                truck.groundY = clamp(
                    truck.groundY + truck.vy * dt,
                    min: HoboConstants.groundMinY + 14.0,
                    max: HoboConstants.groundMaxY - 10.0
                )
            } else {
                truck.vy = 0
            }

            truck.stateTimer -= dt
            if truck.stateTimer <= 0.0 {
                truck.aiState = .truckRamming
                truck.stateTimer = 1.65
                truck.activeHitDispatched = false
                truck.vy = 0
            }

        case .truckRamming:
            if truck.stateTimer <= 0.0 && abs(truck.vx) < 10.0 {
                truck.stateTimer = 1.65
            }
            let diffSpeedScale = state.difficulty == .hard ? 1.10 : (state.difficulty == .easy ? 0.88 : 1.0)
            let phaseBoost = hpRatio < 0.35 ? 1.24 : (hpRatio < 0.68 ? 1.12 : 1.0)
            let ramSpeed = truck.archetype.moveSpeed * phaseBoost * diffSpeedScale
            let dir = truck.facingRight ? 1.0 : -1.0

            truck.vx = dir * ramSpeed
            truck.vy = 0
            truck.x += truck.vx * dt
            truck.stateTimer -= dt

            // Crush ground props in the truck's path
            for pIdx in state.props.indices where !state.props[pIdx].isBroken && !state.props[pIdx].isThrown {
                if abs(state.props[pIdx].x - truck.x) <= 74.0 && abs(state.props[pIdx].groundY - truck.groundY) <= 36.0 {
                    shatterOrDentProp(propIndex: pIdx, state: &state, events: &events)
                }
            }

            // High-damage vehicle crush check against Hobo (dodged by stepping > 44pt away on groundY!)
            if !truck.activeHitDispatched,
               canDamagePlayer(state.player),
               state.player.zHeight < 52.0,
               abs(state.player.groundY - truck.groundY) <= HoboConstants.bossZHitTolerance,
               abs(state.player.x - truck.x) <= 74.0 {
                truck.activeHitDispatched = true
                inflictDamageOnPlayer(
                    rawDamage: truck.archetype.baseDamage,
                    knockdown: true,
                    pushRight: truck.facingRight,
                    hitLabel: "SMASH!",
                    isHeavyBoss: true,
                    state: &state,
                    events: &events
                )
                // Push player slightly out of tire track on groundY so they aren't trapped under bumper
                let dodgeNudge = state.player.groundY >= truck.groundY ? 28.0 : -28.0
                state.player.groundY = clamp(
                    state.player.groundY + dodgeNudge,
                    min: HoboConstants.groundMinY,
                    max: HoboConstants.groundMaxY
                )
            }

            let hitLeftEdge = !truck.facingRight && truck.x <= leftBound
            let hitRightEdge = truck.facingRight && truck.x >= rightBound

            if hitLeftEdge || hitRightEdge || truck.stateTimer <= 0.0 {
                truck.x = clamp(truck.x, min: leftBound, max: rightBound)
                truck.truckPassesCompleted += 1
                truck.activeHitDispatched = false

                // In desperate Phase 3 (<30% HP), occasionally chains a quick back-to-back charge before braking!
                if hpRatio < 0.30 && (truck.truckPassesCompleted % 2 == 1) {
                    truck.vx = 0
                    truck.facingRight.toggle()
                    truck.aiState = .truckHornTelegraph
                    truck.stateTimer = 0.58
                    events.append(.truckHorn)
                } else {
                    truck.vx *= 0.18
                    truck.aiState = .truckIdleBraking
                    let restBase: Double = state.difficulty == .easy ? 2.50 : (state.difficulty == .hard ? 1.85 : 2.25)
                    truck.stateTimer = restBase
                    truck.facingRight = (truck.x < (leftBound + rightBound) * 0.5)
                }
            }

        case .truckIdleBraking:
            truck.vx *= max(0.0, 1.0 - 9.0 * dt)
            truck.vy = 0
            truck.x = clamp(truck.x + truck.vx * dt, min: leftBound, max: rightBound)
            truck.stateTimer -= dt

            if truck.stateTimer <= 0.0 {
                truck.aiState = .truckHornTelegraph
                truck.stateTimer = hpRatio < 0.35 ? 0.58 : (hpRatio < 0.68 ? 0.68 : 0.78)
                events.append(.truckHorn)
            }

        case .truckExploding:
            truck.vx = 0
            truck.vy = 0
            truck.stateTimer -= dt

            if state.frameTick % 8 == 0 {
                let jitterX = Double((state.frameTick * 17) % 110) - 55.0
                let jitterY = Double((state.frameTick * 13) % 60) + 25.0
                spawnParticle(
                    state: &state,
                    kind: .explosionFire,
                    x: truck.x + jitterX,
                    y: truck.groundY - jitterY,
                    vx: jitterX * 0.8,
                    vy: -45.0,
                    scale: 1.45,
                    maxLifetime: 0.50,
                    label: state.frameTick % 24 == 0 ? "BOOM!" : nil
                )
                spawnParticle(
                    state: &state,
                    kind: .truckSmoke,
                    x: truck.x - jitterX * 0.6,
                    y: truck.groundY - jitterY - 18.0,
                    vx: 0,
                    vy: -60.0,
                    scale: 1.5,
                    maxLifetime: 0.75
                )
            }

            if truck.stateTimer <= 0.0 {
                truck.aiState = .defeated
                truck.corpseFadeTimer = 0.65
            }

        default:
            // Safeguard against external code setting a humanoid AI state on the vehicle boss
            if truck.hp <= 0 {
                truck.aiState = .truckExploding
                truck.stateTimer = 0.90
            } else {
                truck.aiState = .truckIdleBraking
                truck.stateTimer = 1.40
            }
        }

        truck.groundY = clamp(
            truck.groundY,
            min: HoboConstants.groundMinY + 10.0,
            max: HoboConstants.groundMaxY - 8.0
        )
        state.enemies[enemyIndex] = truck
    }

    // MARK: - Shared Combat Helpers, Death Bookkeeping & Player Hit Resolution

    private static func finalizeZeroHPEnemiesIfNeeded(
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        for idx in state.enemies.indices {
            let e = state.enemies[idx]
            if e.hp <= 0 && e.aiState != .defeated && e.aiState != .truckExploding {
                let pushRight = e.x >= state.player.x
                handleEnemyDefeat(enemyIndex: idx, pushRight: pushRight, state: &state, events: &events)
            }
        }
    }

    private static func handleEnemyDefeat(
        enemyIndex: Int,
        pushRight: Bool,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        var enemy = state.enemies[enemyIndex]
        guard enemy.aiState != .defeated && enemy.aiState != .truckExploding else { return }

        enemy.hp = 0.0
        enemy.activeHitDispatched = false
        dropEnemyCarriedPropIfNeeded(enemy: &enemy, state: &state)

        state.totalKills += 1
        state.sectionKills += 1
        let points = Int((Double(enemy.archetype.scoreValue) * state.difficulty.scoreMultiplier).rounded())
        state.score += max(10, points)

        // Check progressive gross-out combo unlock milestones (3 / 7 / 12 / 18 / 24 / 30 kills)
        for combo in HoboComboID.allCases {
            if !state.unlockedCombos.contains(combo) && state.totalKills >= combo.unlockKillThreshold {
                state.unlockedCombos.insert(combo)
                state.newlyUnlockedComboBanner = combo
                state.comboBannerTimer = 3.2
                events.append(.comboUnlockedJingle)
            }
        }

        if enemy.archetype == .bossCityDumpTruck {
            enemy.aiState = .truckExploding
            enemy.stateTimer = 0.90
            enemy.vx = 0
            enemy.vy = 0
            events.append(.truckExplosion)
            for k in -2...2 {
                spawnParticle(
                    state: &state,
                    kind: .explosionFire,
                    x: enemy.x + Double(k) * 28.0,
                    y: enemy.groundY - 52.0 - Double(abs(k)) * 10.0,
                    vx: Double(k) * 45.0,
                    vy: -55.0,
                    scale: 1.5,
                    maxLifetime: 0.60,
                    label: k == 0 ? "KABOOM!" : nil
                )
            }
        } else {
            enemy.aiState = .defeated
            enemy.corpseFadeTimer = 1.25
            enemy.vx = (pushRight ? 1.0 : -1.0) * 145.0
            enemy.vz = 175.0
            enemy.zHeight = max(enemy.zHeight, 4.0)
        }

        state.enemies[enemyIndex] = enemy
        state.targetHUD = HoboTargetHUDInfo(
            archetype: enemy.archetype,
            hp: 0.0,
            maxHP: enemy.maxHP,
            expression: .hurt,
            displayTimer: 2.5
        )
    }

    private static func canDamagePlayer(_ player: HoboPlayerState) -> Bool {
        guard player.hp > 0.0, player.invulnerableTimer <= 0.0 else { return false }
        switch player.moveState {
        case .knockdown, .gettingUp, .surrender, .headExplodeGameOver:
            return false
        default:
            return true
        }
    }

    private static func inflictDamageOnPlayer(
        rawDamage: Double,
        knockdown: Bool,
        pushRight: Bool,
        hitLabel: String,
        isHeadbutt: Bool = false,
        isHeavyBoss: Bool = false,
        state: inout HoboGameState,
        events: inout [HoboAudioEvent]
    ) {
        let inSpecialCombo: Bool = {
            if case .combo = state.player.moveState { return true }
            return state.player.moveState == .dashBellySlam
        }()

        let armorFactor = (inSpecialCombo && !isHeavyBoss) ? 0.55 : 1.0
        let actualDamage = max(1.0, rawDamage * state.difficulty.enemyDamageMultiplier * armorFactor)
        state.player.hp = max(0.0, state.player.hp - actualDamage)

        let pushSign = pushRight ? 1.0 : -1.0
        spawnParticle(
            state: &state,
            kind: (knockdown || isHeadbutt) ? .hitStarSmack : .hitStarPow,
            x: state.player.x,
            y: state.player.groundY - state.player.zHeight - 54.0,
            vx: pushSign * 22.0,
            vy: -18.0,
            scale: knockdown ? 1.2 : 0.95,
            maxLifetime: 0.42,
            label: hitLabel
        )

        if isHeadbutt {
            events.append(.headbuttCrack)
        } else if isHeavyBoss {
            events.append(knockdown ? .bellySlam : .punchHeavy)
        } else {
            events.append(.punchLight)
        }
        events.append(.playerHurt)

        if state.player.hp <= 0.0 {
            state.player.hp = 0.0
            state.player.carryingProp = nil
            state.player.isRunning = false
            state.player.vx = 0
            state.player.vy = 0
            return
        }

        // Preserve Hobo's active gross-out combo pose against light hits (classic unstoppable gross-out armor)
        if inSpecialCombo && !knockdown {
            state.player.invulnerableTimer = max(state.player.invulnerableTimer, 0.46)
            return
        }

        if let droppedKind = state.player.carryingProp {
            state.player.carryingProp = nil
            let propID = allocateEntityID(state: &state)
            state.props.append(HoboPropState(
                id: propID,
                kind: droppedKind,
                x: state.player.x,
                groundY: state.player.groundY,
                zHeight: 18.0,
                vx: -pushSign * 45.0,
                vy: 0,
                vz: 70.0,
                isThrown: false,
                thrownByPlayer: true
            ))
        }

        state.player.isRunning = false
        state.player.activeHitDispatched = false

        if knockdown {
            state.player.moveState = .knockdown
            state.player.moveTimer = 0.56
            state.player.moveDuration = 0.56
            state.player.vx = pushSign * 175.0
            state.player.vz = 215.0
            state.player.zHeight = max(state.player.zHeight, 4.0)
            state.player.invulnerableTimer = max(state.player.invulnerableTimer, 0.95)
        } else {
            state.player.moveState = .hurt
            state.player.moveTimer = 0.22
            state.player.moveDuration = 0.22
            state.player.vx = pushSign * 70.0
            state.player.invulnerableTimer = max(state.player.invulnerableTimer, 0.50)
        }
    }

    private static func dropEnemyCarriedPropIfNeeded(
        enemy: inout HoboEnemyState,
        state: inout HoboGameState
    ) {
        guard let kind = enemy.carryingProp else { return }
        enemy.carryingProp = nil
        let propID = allocateEntityID(state: &state)
        state.props.append(HoboPropState(
            id: propID,
            kind: kind,
            x: enemy.x,
            groundY: clamp(enemy.groundY + 4.0, min: HoboConstants.groundMinY, max: HoboConstants.groundMaxY),
            zHeight: 20.0,
            vx: enemy.facingRight ? -38.0 : 38.0,
            vy: 0,
            vz: 85.0,
            isThrown: false,
            thrownByPlayer: false
        ))
    }

    private static func alertNearbyCitizens(
        aroundX x: Double,
        groundY y: Double,
        radiusX: Double,
        state: inout HoboGameState
    ) {
        for idx in state.enemies.indices {
            if !state.enemies[idx].isHostile,
               state.enemies[idx].hp > 0,
               state.enemies[idx].aiState == .neutralStroll,
               abs(state.enemies[idx].x - x) <= radiusX,
               abs(state.enemies[idx].groundY - y) <= 75.0 {
                state.enemies[idx].isHostile = true
                state.enemies[idx].facingRight = state.player.x >= state.enemies[idx].x
                state.enemies[idx].aiState = .alerted
                state.enemies[idx].stateTimer = 0.25
                state.enemies[idx].vx = 0
            }
        }
    }

    private static func nearestPickupablePropIndex(
        for enemy: HoboEnemyState,
        state: HoboGameState
    ) -> Int? {
        var bestIdx: Int?
        var bestDist = 148.0
        for idx in state.props.indices {
            let p = state.props[idx]
            guard !p.isBroken, !p.isThrown, p.zHeight < 6.0 else { continue }
            // Don't contest a prop Hobo is standing right on top of
            if abs(p.x - state.player.x) < 32.0 && abs(p.groundY - state.player.groundY) < 24.0 {
                continue
            }
            let d = hypot(p.x - enemy.x, p.groundY - enemy.groundY)
            if d < bestDist {
                bestDist = d
                bestIdx = idx
            }
        }
        return bestIdx
    }

    private static func canOpportunisticallySeekProp(archetype: HoboEnemyArchetype) -> Bool {
        switch archetype {
        case .bartKid, .smileyHoodieGuy, .wasteCollector, .grocerWorker, .bouncer:
            return true
        default:
            return false
        }
    }

    private static func shouldUseHeadbutt(enemy: HoboEnemyState, frameTick: Int) -> Bool {
        let roll = abs(enemy.id &* 7 &+ enemy.variantSeed &* 13 &+ frameTick / 15) % 10
        switch enemy.archetype {
        case .bossFootballPlayer, .bossBusinessman, .bossAngryCop:
            return roll < 5
        case .beatCop, .riotCop, .bouncer, .wasteCollector:
            return roll < 4
        default:
            return roll < 2
        }
    }

    private static func horizontalBodyHalfWidth(for archetype: HoboEnemyArchetype) -> Double {
        if archetype.isVehicle {
            return 66.0
        } else if archetype.isBoss {
            return 25.0
        } else {
            return 19.0
        }
    }

    private static func allocateEntityID(state: inout HoboGameState) -> Int {
        let id = state.nextEntityID
        state.nextEntityID += 1
        return id
    }

    private static func spawnParticle(
        state: inout HoboGameState,
        kind: HoboFXParticleKind,
        x: Double,
        y: Double,
        vx: Double = 0,
        vy: Double = 0,
        scale: Double = 1.0,
        maxLifetime: Double = 0.45,
        label: String? = nil
    ) {
        let id = allocateEntityID(state: &state)
        state.particles.append(HoboFXParticle(
            id: id,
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

    @inline(__always)
    private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
        if value < lower { return lower }
        if value > upper { return upper }
        return value
    }
}
