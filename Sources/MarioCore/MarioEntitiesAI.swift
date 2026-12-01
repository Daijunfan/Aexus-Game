import Foundation

// MARK: - Authentic 1985 NES Super Mario Bros. Entity AI, Physics & Collision System (Lane L2)

public enum MarioEntitySystem {

    // MARK: - Classic 1985 NES Constants (60.0988Hz Subpixel-Matched)

    private static let comboScoreTable: [Int] = [
        100, 200, 400, 500, 800, 1000, 2000, 4000, 8000
    ]

    private static let falseBowserMinions: [EnemyKind] = [
        .goomba,        // World 1-4
        .koopaGreen,    // World 2-4
        .buzzyBeetle,   // World 3-4
        .spiny,         // World 4-4
        .lakitu,        // World 5-4
        .blooper,       // World 6-4
        .hammerBro      // World 7-4
    ]

    private static let standardGravity: Double = 0.24
    private static let maxFallSpeed: Double = 4.0
    private static let walkSpeed: Double = 0.5
    private static let revivedWalkSpeed: Double = 0.75
    private static let shellSpinSpeed: Double = 3.0
    private static let stompBounceVy: Double = -4.2

    // MARK: - Public Factory API

    public static func makeEnemy(from spawn: EnemySpawn, id: Int) -> EnemyEntity {
        let rawX = spawn.col * Double(NESConstants.tileSize)
        let rawY = spawn.row * Double(NESConstants.tileSize)

        switch spawn.kind {
        case .goomba:
            return EnemyEntity(
                id: id, kind: .goomba, phase: .walking,
                x: rawX, y: rawY, vx: -walkSpeed, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .koopaGreen:
            return EnemyEntity(
                id: id, kind: .koopaGreen, phase: .walking,
                x: rawX, y: rawY, vx: -walkSpeed, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .koopaRed:
            return EnemyEntity(
                id: id, kind: .koopaRed, phase: .walking,
                x: rawX, y: rawY, vx: -walkSpeed, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .paratroopaGreen:
            let initialPhase: EnemyPhase = (spawn.param == 2) ? .flyingHorizontal : .hopping
            return EnemyEntity(
                id: id, kind: .paratroopaGreen, phase: initialPhase,
                x: rawX, y: rawY, vx: (initialPhase == .hopping) ? -0.65 : 0, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .paratroopaRed:
            let initialPhase: EnemyPhase = (spawn.param == 1) ? .flyingHorizontal : .flyingVertical
            return EnemyEntity(
                id: id, kind: .paratroopaRed, phase: initialPhase,
                x: rawX, y: rawY, vx: 0, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .buzzyBeetle:
            return EnemyEntity(
                id: id, kind: .buzzyBeetle, phase: .walking,
                x: rawX, y: rawY, vx: -walkSpeed, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .piranhaPlant:
            // Keep hidden safely below screen while .hiddenInPipe so tile layer never gets occluded
            let isHalfRow = abs(spawn.row - spawn.row.rounded()) > 0.2
            let pipeLipY = (isHalfRow ? (spawn.row + 0.5).rounded() : spawn.row.rounded()) * Double(NESConstants.tileSize)
            return EnemyEntity(
                id: id, kind: .piranhaPlant, phase: .hiddenInPipe,
                x: rawX, y: pipeLipY + 256.0, vx: 0, vy: 0,
                facing: .left, timer: 36, hp: 1,
                anchorX: rawX, anchorY: pipeLipY, param: spawn.param
            )

        case .hammerBro:
            return EnemyEntity(
                id: id, kind: .hammerBro, phase: .walking,
                x: rawX, y: rawY, vx: -0.45, vy: 0,
                facing: .left, timer: 42, hp: 1,
                anchorX: rawX, anchorY: rawY, param: 0
            )

        case .lakitu:
            let hoverY = min(rawY, 48.0)
            return EnemyEntity(
                id: id, kind: .lakitu, phase: .flyingHorizontal,
                x: rawX, y: hoverY, vx: 0, vy: 0,
                facing: .left, timer: 72, hp: 1,
                anchorX: rawX, anchorY: hoverY, param: spawn.param
            )

        case .spiny:
            return EnemyEntity(
                id: id, kind: .spiny, phase: .walking,
                x: rawX, y: rawY, vx: -0.55, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .spinyEgg:
            return EnemyEntity(
                id: id, kind: .spinyEgg, phase: .hopping,
                x: rawX, y: rawY, vx: -0.4, vy: -2.0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .bulletBill:
            return EnemyEntity(
                id: id, kind: .bulletBill, phase: .walking,
                x: rawX, y: rawY, vx: -2.2, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .blooper:
            return EnemyEntity(
                id: id, kind: .blooper, phase: .idle,
                x: rawX, y: rawY, vx: 0, vy: 0.5,
                facing: .left, timer: 18, hp: 1,
                anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .cheepRed:
            return EnemyEntity(
                id: id, kind: .cheepRed, phase: .walking,
                x: rawX, y: rawY, vx: -0.85, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .cheepGrey:
            return EnemyEntity(
                id: id, kind: .cheepGrey, phase: .walking,
                x: rawX, y: rawY, vx: -0.45, vy: 0,
                facing: .left, hp: 1, anchorX: rawX, anchorY: rawY, param: spawn.param
            )

        case .podobo:
            let apexY: Double
            if spawn.param >= 2 && spawn.param <= 11 {
                apexY = Double(spawn.param * NESConstants.tileSize)
            } else {
                apexY = (rawY >= 176.0) ? 88.0 : max(40.0, rawY)
            }
            let stagger = abs(Int(spawn.col * 11.0)) % 48
            return EnemyEntity(
                id: id, kind: .podobo, phase: .hopping,
                x: rawX, y: 228.0, vx: 0, vy: 0,
                facing: .left, timer: stagger + 12, hp: 1,
                anchorX: rawX, anchorY: apexY, param: spawn.param
            )

        case .fireBarClockwise, .fireBarCounterClockwise:
            let count = spawn.param > 0 ? spawn.param : 6
            return EnemyEntity(
                id: id, kind: spawn.kind, phase: .idle,
                x: rawX, y: rawY, vx: 0, vy: 0,
                facing: .left, hp: 999,
                anchorX: rawX, anchorY: rawY, angle: 0,
                param: count, activated: true
            )

        case .bowser:
            let worldParam = spawn.param > 0 ? spawn.param : 1
            return EnemyEntity(
                id: id, kind: .bowser, phase: .walking,
                x: rawX, y: rawY, vx: -0.45, vy: 0,
                facing: .left, timer: 54, hp: 5,
                anchorX: rawX, anchorY: rawY, param: worldParam
            )

        case .toad, .princess:
            return EnemyEntity(
                id: id, kind: spawn.kind, phase: .idle,
                x: rawX, y: rawY, vx: 0, vy: 0,
                facing: .left, hp: 999,
                anchorX: rawX, anchorY: rawY, param: spawn.param
            )
        }
    }

    // MARK: - Power-Up & Item Spawning

    public static func spawnPowerUp(
        in context: inout EntityStepContext,
        kind: ItemKind,
        col: Int,
        row: Int
    ) {
        let originX = Double(col * NESConstants.tileSize)
        let originY = Double(row * NESConstants.tileSize)
        let id = context.allocateID()

        switch kind {
        case .superMushroom, .fireFlower, .oneUpMushroom, .starman:
            context.items.append(
                ItemEntity(
                    id: id,
                    kind: kind,
                    x: originX,
                    y: originY,
                    vx: 0,
                    vy: -0.5,
                    spawnOriginY: originY,
                    emerging: true,
                    animFrame: 0,
                    timer: 0,
                    alive: true
                )
            )

        case .vine:
            context.items.append(
                ItemEntity(
                    id: id,
                    kind: .vine,
                    x: originX,
                    y: originY,
                    vx: 0,
                    vy: -1.0,
                    spawnOriginY: originY,
                    emerging: true,
                    animFrame: 0,
                    timer: 0,
                    alive: true
                )
            )

        case .emergingCoin:
            appendUniqueSFX(.coin, to: &context)
            context.items.append(
                ItemEntity(
                    id: id,
                    kind: .emergingCoin,
                    x: originX,
                    y: originY - 16.0,
                    vx: 0,
                    vy: -4.2,
                    spawnOriginY: originY - 16.0,
                    emerging: false,
                    animFrame: 0,
                    timer: 0,
                    alive: true
                )
            )

        case .staticCoin:
            context.items.append(
                ItemEntity(
                    id: id,
                    kind: .staticCoin,
                    x: originX,
                    y: originY,
                    vx: 0,
                    vy: 0,
                    spawnOriginY: originY,
                    emerging: false,
                    animFrame: 0,
                    timer: 0,
                    alive: true
                )
            )
        }
    }

    // MARK: - Main Per-Frame Entity Update Pipeline

    public static func stepAll(context: inout EntityStepContext) {
        // 1. Reset stomp combo when Mario is grounded without Starman
        if context.mario.onGround && context.mario.starTimer <= 0 {
            context.mario.stompChain = 0
        }

        // 2. Handle blocks bumped by Mario from underneath this frame (hits enemies & redirects items)
        if !context.bumpedCellsThisTick.isEmpty {
            processBumpedBlocks(context: &context)
        }

        // 3. Periodically fire Bullet Bills from visible .cannonTop tiles when Mario isn't hugging the cannon
        stepBulletBillCannons(context: &context)

        // 4. Wake, step, and resolve world collisions for all enemies
        stepEnemies(context: &context)

        // 5. Enemy-to-enemy interactions (walking turnarounds & spinning shell massacre)
        resolveEnemyVsEnemyCollisions(context: &context)

        // 6. Step items & Mario-item collection
        stepItemsAndCollectibles(context: &context)

        // 7. Step projectiles (Mario fireballs, Hammer Bro hammers, Bowser flames) & resolve hits
        stepProjectilesAndCollisions(context: &context)

        // 8. Resolve Mario vs Enemy collisions (stomps, shell kicks, Starman kills, firebars, damage, axe)
        resolveMarioVsEnemies(context: &context)

        // 9. Prune dead entities in-place
        context.enemies.removeAll(where: { !$0.alive })
        context.items.removeAll(where: { !$0.alive })
        context.projectiles.removeAll(where: { !$0.alive })
    }

    // MARK: - 1. Bumped Block Reactions

    private static func processBumpedBlocks(context: inout EntityStepContext) {
        for cell in context.bumpedCellsThisTick {
            let blockLeft = Double(cell.col * 16) - 6.0
            let blockRight = Double((cell.col + 1) * 16) + 6.0
            let blockTop = Double(cell.row * 16)
            let blockCenterX = Double(cell.col * 16) + 8.0

            // Flip or shell enemies standing right above the bumped tile
            for i in context.enemies.indices {
                guard context.enemies[i].alive, context.enemies[i].activated else { continue }
                let e = context.enemies[i]
                guard e.phase != .squished, e.phase != .flippedDead, e.phase != .hiddenInPipe else { continue }
                switch e.kind {
                case .fireBarClockwise, .fireBarCounterClockwise, .piranhaPlant, .podobo,
                     .bulletBill, .lakitu, .bowser, .toad, .princess:
                    continue
                default:
                    break
                }

                let eBottom = e.y + e.height
                let overlapsX = (e.x + e.width > blockLeft) && (e.x < blockRight)
                let restsAboveBlock = (eBottom >= blockTop - 8.0) && (eBottom <= blockTop + 12.0)
                guard overlapsX && restsAboveBlock else { continue }

                let knockDir: Double = (e.x + e.width * 0.5 >= blockCenterX) ? 1.0 : -1.0
                switch e.kind {
                case .koopaGreen, .koopaRed, .buzzyBeetle:
                    if e.phase == .walking && e.kind != .buzzyBeetle {
                        context.enemies[i].y += 8.0
                    }
                    context.enemies[i].phase = .shellIdle
                    context.enemies[i].vx = knockDir * 0.8
                    context.enemies[i].vy = -3.0
                    context.enemies[i].timer = 300
                    context.addPopupScore(100, x: e.x, y: e.y - 8.0)
                    appendUniqueSFX(.kick, to: &context)

                case .paratroopaGreen:
                    context.enemies[i].kind = .koopaGreen
                    context.enemies[i].y += 8.0
                    context.enemies[i].phase = .shellIdle
                    context.enemies[i].vx = knockDir * 0.8
                    context.enemies[i].vy = -3.0
                    context.enemies[i].timer = 300
                    context.addPopupScore(100, x: e.x, y: e.y - 8.0)
                    appendUniqueSFX(.kick, to: &context)

                default:
                    context.enemies[i].phase = .flippedDead
                    context.enemies[i].vx = knockDir
                    context.enemies[i].vy = -3.8
                    context.addPopupScore(100, x: e.x, y: e.y - 8.0)
                    appendUniqueSFX(.kick, to: &context)
                }
            }

            // Bounce & redirect mushrooms/stars sliding across the bumped tile
            for i in context.items.indices {
                guard context.items[i].alive, !context.items[i].emerging else { continue }
                let item = context.items[i]
                guard item.kind == .superMushroom || item.kind == .oneUpMushroom || item.kind == .starman else {
                    continue
                }
                let itemBottom = item.y + 16.0
                let overlapsX = (item.x + 16.0 > blockLeft) && (item.x < blockRight)
                let restsAboveBlock = (itemBottom >= blockTop - 8.0) && (itemBottom <= blockTop + 12.0)
                if overlapsX && restsAboveBlock {
                    context.items[i].vy = -3.4
                    let speedMag = max(1.0, abs(item.vx))
                    let itemCenterX = item.x + 8.0
                    context.items[i].vx = (itemCenterX >= blockCenterX) ? speedMag : -speedMag
                }
            }
        }
    }

    // MARK: - 2. Bullet Bill Cannon Spawner

    private static func stepBulletBillCannons(context: inout EntityStepContext) {
        let minCol = max(0, Int(context.cameraX / 16.0) - 1)
        let maxCol = min(context.widthCols - 1, Int((context.cameraX + Double(NESConstants.screenWidth)) / 16.0) + 1)
        guard minCol <= maxCol else { return }

        var activeBills = 0
        for e in context.enemies where e.alive && e.kind == .bulletBill {
            activeBills += 1
        }
        guard activeBills < 4 else { return }

        let marioCenterX = context.mario.x + 8.0
        for col in minCol...maxCol {
            guard (context.frameIndex + col * 37 + 19) % 132 == 0 else { continue }
            for row in 2..<(context.heightRows - 1) {
                guard context.tileAt(col: col, row: row) == .cannonTop else { continue }
                let cannonX = Double(col * 16)
                let cannonCenterX = cannonX + 8.0
                // Original 1985 rule: cannons do not fire when Mario stands on or presses right against them
                if abs(marioCenterX - cannonCenterX) <= 28.0 {
                    continue
                }
                let dir: FacingDirection = (marioCenterX < cannonCenterX) ? .left : .right
                let bill = EnemyEntity(
                    id: context.allocateID(),
                    kind: .bulletBill,
                    phase: .walking,
                    x: cannonX + (dir == .left ? -10.0 : 10.0),
                    y: Double(row * 16),
                    vx: (dir == .left) ? -2.2 : 2.2,
                    vy: 0,
                    facing: dir,
                    hp: 1,
                    anchorX: cannonX,
                    anchorY: Double(row * 16),
                    activated: true,
                    alive: true
                )
                context.enemies.append(bill)
                appendUniqueSFX(.firework, to: &context)
                activeBills += 1
                if activeBills >= 4 { return }
            }
        }
    }

    // MARK: - 3. Enemy AI & World Physics

    private static func stepEnemies(context: inout EntityStepContext) {
        let wakeLeft = context.cameraX - 48.0
        let wakeRight = context.cameraX + Double(NESConstants.screenWidth) + 64.0
        let despawnLeft = context.cameraX - 112.0
        let despawnRight = context.cameraX + Double(NESConstants.screenWidth) + 128.0
        let pitBottom = Double(context.heightRows * 16) + 48.0

        for i in context.enemies.indices {
            guard context.enemies[i].alive else { continue }

            // Wake check within 4 tiles ahead of camera right edge
            if !context.enemies[i].activated {
                let refX: Double
                switch context.enemies[i].kind {
                case .piranhaPlant, .fireBarClockwise, .fireBarCounterClockwise, .podobo:
                    refX = context.enemies[i].anchorX
                default:
                    refX = context.enemies[i].x
                }
                if refX >= wakeLeft && refX <= wakeRight {
                    context.enemies[i].activated = true
                    alignEnemyOnActivation(index: i, context: &context)
                } else {
                    continue
                }
            }

            // Handle squished corpse countdown
            if context.enemies[i].phase == .squished {
                context.enemies[i].timer -= 1
                if context.enemies[i].timer <= 0 {
                    context.enemies[i].alive = false
                }
                continue
            }

            // Handle flippedDead tumbling arc (passes through tiles)
            if context.enemies[i].phase == .flippedDead {
                context.enemies[i].x += context.enemies[i].vx
                context.enemies[i].y += context.enemies[i].vy
                context.enemies[i].vy = min(5.0, context.enemies[i].vy + 0.24)
                if context.enemies[i].y > pitBottom {
                    context.enemies[i].alive = false
                }
                continue
            }

            // Dispatch specialized AI per EnemyKind
            let kind = context.enemies[i].kind
            switch kind {
            case .goomba:
                stepStandardWalker(index: i, ledgeTurn: false, context: &context)

            case .koopaGreen:
                stepKoopaOrBuzzy(index: i, ledgeTurn: false, isTallWalker: true, context: &context)

            case .koopaRed:
                stepKoopaOrBuzzy(index: i, ledgeTurn: true, isTallWalker: true, context: &context)

            case .buzzyBeetle:
                stepKoopaOrBuzzy(index: i, ledgeTurn: false, isTallWalker: false, context: &context)

            case .spiny:
                stepStandardWalker(index: i, ledgeTurn: false, context: &context)

            case .spinyEgg:
                stepSpinyEgg(index: i, context: &context)

            case .paratroopaGreen:
                stepGreenParatroopa(index: i, context: &context)

            case .paratroopaRed:
                stepRedParatroopa(index: i, context: &context)

            case .piranhaPlant:
                stepPiranhaPlant(index: i, context: &context)

            case .hammerBro:
                stepHammerBro(index: i, context: &context)

            case .lakitu:
                stepLakitu(index: i, context: &context)

            case .bulletBill:
                stepBulletBill(index: i, despawnLeft: despawnLeft, despawnRight: despawnRight, context: &context)

            case .blooper:
                stepBlooper(index: i, context: &context)

            case .cheepRed, .cheepGrey:
                stepCheepCheep(index: i, despawnLeft: despawnLeft, context: &context)

            case .podobo:
                stepPodobo(index: i, context: &context)

            case .fireBarClockwise:
                context.enemies[i].angle += 0.045
                if context.enemies[i].angle > .pi * 2.0 {
                    context.enemies[i].angle -= .pi * 2.0
                }
                context.enemies[i].animFrame = (context.frameIndex / 4) % 4

            case .fireBarCounterClockwise:
                context.enemies[i].angle -= 0.045
                if context.enemies[i].angle < 0 {
                    context.enemies[i].angle += .pi * 2.0
                }
                context.enemies[i].animFrame = (context.frameIndex / 4) % 4

            case .bowser:
                stepBowser(index: i, context: &context)

            case .toad, .princess:
                context.enemies[i].facing = (context.mario.x < context.enemies[i].x) ? .left : .right
                context.enemies[i].animFrame = (context.frameIndex / 24) % 2
            }

            // Despawn check for normal enemies that fell down pits or scrolled far behind camera
            if context.enemies[i].alive {
                let updated = context.enemies[i]
                switch updated.kind {
                case .piranhaPlant, .podobo, .fireBarClockwise, .fireBarCounterClockwise,
                     .lakitu, .bowser, .toad, .princess, .cheepRed, .cheepGrey:
                    if updated.anchorX < despawnLeft - 64.0 && updated.x < despawnLeft - 64.0 {
                        context.enemies[i].alive = false
                    }
                default:
                    if updated.y > pitBottom || updated.x + updated.width < despawnLeft {
                        context.enemies[i].alive = false
                    } else if updated.phase == .shellSpinning && updated.x > despawnRight {
                        context.enemies[i].alive = false
                    }
                }
            }
        }
    }

    private static func alignEnemyOnActivation(index i: Int, context: inout EntityStepContext) {
        let kind = context.enemies[i].kind
        switch kind {
        case .piranhaPlant:
            let approxCol = Int((context.enemies[i].anchorX + 8.0) / 16.0)
            let approxRow = Int((context.enemies[i].anchorY) / 16.0)
            var foundPipeTopRow: Int? = nil
            var foundLeftCol: Int? = nil
            let rMin = max(1, approxRow - 2)
            let rMax = min(context.heightRows - 2, approxRow + 2)
            let cMin = max(0, approxCol - 2)
            let cMax = min(context.widthCols - 1, approxCol + 1)
            if rMin <= rMax && cMin <= cMax {
                for r in rMin...rMax {
                    for c in cMin...cMax {
                        let t = context.tileAt(col: c, row: r)
                        if t == .pipeTopLeft {
                            foundPipeTopRow = r
                            foundLeftCol = c
                            break
                        } else if t == .pipeTopRight {
                            foundPipeTopRow = r
                            foundLeftCol = c - 1
                            break
                        }
                    }
                    if foundPipeTopRow != nil { break }
                }
            }
            if let pRow = foundPipeTopRow, let pCol = foundLeftCol {
                context.enemies[i].anchorX = Double(pCol * 16) + 8.0
                context.enemies[i].x = context.enemies[i].anchorX
                context.enemies[i].anchorY = Double(pRow * 16)
            }
            context.enemies[i].y = context.enemies[i].anchorY + 256.0

        case .cheepRed, .cheepGrey:
            if context.theme != .underwater {
                let waveDelay = max(0, context.enemies[i].param - 1) * 16
                if waveDelay > 0 {
                    context.enemies[i].timer = waveDelay
                    context.enemies[i].y = 264.0
                    context.enemies[i].vx = 0
                    context.enemies[i].vy = 0
                } else {
                    context.enemies[i].y = 236.0
                    context.enemies[i].vy = -6.35 - Double(abs(context.enemies[i].id) % 3) * 0.2
                    context.enemies[i].vx = 1.35
                    context.enemies[i].facing = .right
                }
            }

        case .goomba, .koopaGreen, .koopaRed, .buzzyBeetle, .spiny, .hammerBro, .bowser, .toad, .princess:
            let h = context.enemies[i].height
            let bottom = context.enemies[i].y + h
            let footRow = Int((bottom - 0.01) / 16.0)
            let midCol = Int((context.enemies[i].x + context.enemies[i].width * 0.5) / 16.0)
            if footRow >= 1 && footRow < context.heightRows && context.isSolid(col: midCol, row: footRow) {
                let floorTop = Double(footRow * 16)
                let overlap = bottom - floorTop
                if overlap > 0 && overlap <= 16.0 && !context.isSolid(col: midCol, row: footRow - 1) {
                    context.enemies[i].y = floorTop - h
                    context.enemies[i].anchorY = context.enemies[i].y
                }
            }

        default:
            break
        }
    }

    // MARK: - Individual Enemy Step Routines

    private static func stepStandardWalker(index i: Int, ledgeTurn: Bool, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        context.enemies[i].animFrame = (context.enemies[i].timer / 8) % 2
        let onGround = moveWithGravityAndTiles(index: i, gravity: standardGravity, bounceWalls: true, context: &context)
        if ledgeTurn && onGround {
            turnAtLedgeIfNeeded(index: i, context: &context)
        }
        if context.enemies[i].vx < 0 {
            context.enemies[i].facing = .left
        } else if context.enemies[i].vx > 0 {
            context.enemies[i].facing = .right
        }
    }

    private static func stepKoopaOrBuzzy(
        index i: Int,
        ledgeTurn: Bool,
        isTallWalker: Bool,
        context: inout EntityStepContext
    ) {
        switch context.enemies[i].phase {
        case .walking:
            stepStandardWalker(index: i, ledgeTurn: ledgeTurn, context: &context)

        case .shellIdle, .shellReviving:
            context.enemies[i].vx *= 0.90
            if abs(context.enemies[i].vx) < 0.05 { context.enemies[i].vx = 0 }
            _ = moveWithGravityAndTiles(index: i, gravity: standardGravity, bounceWalls: true, context: &context)

            context.enemies[i].timer -= 1
            if context.enemies[i].timer <= 90 && context.enemies[i].timer > 0 {
                context.enemies[i].phase = .shellReviving
                context.enemies[i].animFrame = (context.enemies[i].timer / 6) % 2
            } else {
                context.enemies[i].animFrame = 0
            }

            if context.enemies[i].timer <= 0 {
                if isTallWalker {
                    context.enemies[i].y -= 8.0
                }
                context.enemies[i].phase = .walking
                let dir: Double = (context.mario.x < context.enemies[i].x) ? -1.0 : 1.0
                context.enemies[i].vx = dir * revivedWalkSpeed
                context.enemies[i].facing = (dir < 0) ? .left : .right
                context.enemies[i].animFrame = 0
            }

        case .shellSpinning:
            if context.enemies[i].timer > 0 {
                context.enemies[i].timer -= 1
            }
            context.enemies[i].animFrame = (context.frameIndex / 2) % 4
            moveSpinningShell(index: i, context: &context)

        default:
            stepStandardWalker(index: i, ledgeTurn: ledgeTurn, context: &context)
        }
    }

    private static func moveSpinningShell(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].vy = min(maxFallSpeed, context.enemies[i].vy + standardGravity)
        context.enemies[i].y += context.enemies[i].vy
        let h = context.enemies[i].height
        let w = context.enemies[i].width
        let leftCol = Int(floor((context.enemies[i].x + 2.0) / 16.0))
        let rightCol = Int(floor((context.enemies[i].x + w - 2.01) / 16.0))
        if context.enemies[i].vy >= 0 {
            let footRow = Int(floor((context.enemies[i].y + h) / 16.0))
            if context.isSolid(col: leftCol, row: footRow) || context.isSolid(col: rightCol, row: footRow) {
                context.enemies[i].y = Double(footRow * 16) - h
                context.enemies[i].vy = 0
            }
        }

        let subSteps = 2
        let dx = context.enemies[i].vx / Double(subSteps)
        for _ in 0..<subSteps {
            context.enemies[i].x += dx
            let checkX = (dx > 0) ? (context.enemies[i].x + w - 1.0) : (context.enemies[i].x + 1.0)
            let wallCol = Int(floor(checkX / 16.0))
            let topRow = Int(floor((context.enemies[i].y + 2.0) / 16.0))
            let botRow = Int(floor((context.enemies[i].y + h - 2.01) / 16.0))

            var hitWall = false
            for r in topRow...max(topRow, botRow) {
                if context.isSolid(col: wallCol, row: r) {
                    hitWall = true
                    triggerShellBlockSideHit(col: wallCol, row: r, context: &context)
                    break
                }
            }
            if hitWall {
                if dx > 0 {
                    context.enemies[i].x = Double(wallCol * 16) - w
                } else {
                    context.enemies[i].x = Double((wallCol + 1) * 16)
                }
                context.enemies[i].vx = -context.enemies[i].vx
                context.enemies[i].facing = (context.enemies[i].vx >= 0) ? .right : .left
                if context.enemies[i].x >= context.cameraX - 16.0 &&
                   context.enemies[i].x <= context.cameraX + Double(NESConstants.screenWidth) + 16.0 {
                    appendUniqueSFX(.bump, to: &context)
                }
                break
            }
        }
    }

    private static func triggerShellBlockSideHit(col: Int, row: Int, context: inout EntityStepContext) {
        guard col >= 0, col < context.widthCols, row >= 0, row < context.heightRows else { return }
        let tile = context.tileAt(col: col, row: row)
        let px = Double(col * 16)
        let py = Double(row * 16)

        switch tile {
        case .brick:
            context.setTile(.empty, col: col, row: row)
            context.scoreDelta += 50
            appendUniqueSFX(.breakBlock, to: &context)
            spawnBrickDebris(x: px, y: py, context: &context)

        case .questionCoin, .brickMultiCoin:
            context.setTile(.usedBlock, col: col, row: row)
            context.coinsDelta += 1
            context.addPopupScore(200, x: px, y: py - 16.0)
            spawnPowerUp(in: &context, kind: .emergingCoin, col: col, row: row)

        case .questionPowerUp, .brickPowerUp:
            context.setTile(.usedBlock, col: col, row: row)
            let reward: ItemKind = (context.mario.form == .small) ? .superMushroom : .fireFlower
            appendUniqueSFX(.powerUpAppear, to: &context)
            spawnPowerUp(in: &context, kind: reward, col: col, row: row)

        case .questionStar, .brickStar:
            context.setTile(.usedBlock, col: col, row: row)
            appendUniqueSFX(.powerUpAppear, to: &context)
            spawnPowerUp(in: &context, kind: .starman, col: col, row: row)

        case .questionOneUp, .brickOneUp:
            context.setTile(.usedBlock, col: col, row: row)
            appendUniqueSFX(.powerUpAppear, to: &context)
            spawnPowerUp(in: &context, kind: .oneUpMushroom, col: col, row: row)

        case .brickVine:
            context.setTile(.usedBlock, col: col, row: row)
            appendUniqueSFX(.vine, to: &context)
            spawnPowerUp(in: &context, kind: .vine, col: col, row: row)

        default:
            break
        }
    }

    private static func stepSpinyEgg(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].animFrame = (context.frameIndex / 4) % 2
        let landed = moveWithGravityAndTiles(index: i, gravity: 0.22, bounceWalls: true, context: &context)
        if landed {
            context.enemies[i].kind = .spiny
            context.enemies[i].phase = .walking
            let goLeft = context.mario.x < context.enemies[i].x
            context.enemies[i].facing = goLeft ? .left : .right
            context.enemies[i].vx = goLeft ? -0.55 : 0.55
            context.enemies[i].vy = 0
            context.enemies[i].animFrame = 0
        }
    }

    private static func stepGreenParatroopa(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        context.enemies[i].animFrame = (context.enemies[i].timer / 6) % 2

        if context.enemies[i].phase == .flyingHorizontal {
            context.enemies[i].angle += 0.04
            context.enemies[i].x = context.enemies[i].anchorX + sin(context.enemies[i].angle) * 44.0
            let dx = cos(context.enemies[i].angle)
            context.enemies[i].facing = (dx < 0) ? .left : .right
            return
        }

        let landed = moveWithGravityAndTiles(index: i, gravity: 0.14, bounceWalls: true, context: &context)
        if landed {
            context.enemies[i].vy = -3.75
        }
        context.enemies[i].facing = (context.enemies[i].vx < 0) ? .left : .right
    }

    private static func stepRedParatroopa(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        context.enemies[i].animFrame = (context.enemies[i].timer / 6) % 2
        context.enemies[i].angle += 0.035

        if context.enemies[i].phase == .flyingHorizontal {
            let prevX = context.enemies[i].x
            context.enemies[i].x = context.enemies[i].anchorX + sin(context.enemies[i].angle) * 44.0
            context.enemies[i].facing = (context.enemies[i].x <= prevX) ? .left : .right
        } else {
            context.enemies[i].y = context.enemies[i].anchorY + sin(context.enemies[i].angle) * 40.0
            context.enemies[i].facing = (context.mario.x < context.enemies[i].x) ? .left : .right
        }
    }

    private static func stepPiranhaPlant(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].animFrame = (context.frameIndex / 8) % 2
        let pipeLipY = context.enemies[i].anchorY
        let fullUpY = pipeLipY - 24.0

        switch context.enemies[i].phase {
        case .hiddenInPipe:
            context.enemies[i].y = pipeLipY + 256.0
            context.enemies[i].timer -= 1
            if context.enemies[i].timer <= 0 {
                // Authentic 1985 safety rule: NEVER emerge if Mario is on or within ±24px of the pipe!
                let pipeLeft = context.enemies[i].anchorX - 8.0
                let pipeRight = pipeLeft + 32.0
                let mBox = context.mario.hitbox
                let marioNearPipe = (mBox.x + mBox.width >= pipeLeft - 24.0) && (mBox.x <= pipeRight + 24.0)
                if marioNearPipe {
                    context.enemies[i].timer = 12
                } else {
                    context.enemies[i].phase = .emerging
                    context.enemies[i].y = pipeLipY
                    context.enemies[i].timer = 24
                }
            }

        case .emerging:
            context.enemies[i].y -= 1.0
            if context.enemies[i].y <= fullUpY {
                context.enemies[i].y = fullUpY
                context.enemies[i].phase = .idle
                context.enemies[i].timer = 52
            }

        case .idle:
            context.enemies[i].y = fullUpY
            context.enemies[i].timer -= 1
            if context.enemies[i].timer <= 0 {
                context.enemies[i].phase = .retracting
                context.enemies[i].timer = 24
            }

        case .retracting:
            context.enemies[i].y += 1.0
            if context.enemies[i].y >= pipeLipY {
                context.enemies[i].y = pipeLipY + 256.0
                context.enemies[i].phase = .hiddenInPipe
                context.enemies[i].timer = 60
            }

        default:
            context.enemies[i].phase = .hiddenInPipe
            context.enemies[i].timer = 45
        }
    }

    private static func stepHammerBro(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        let t = context.enemies[i].timer
        context.enemies[i].facing = (context.mario.x < context.enemies[i].x) ? .left : .right

        let offset = context.enemies[i].x - context.enemies[i].anchorX
        if offset <= -18.0 {
            context.enemies[i].vx = 0.45
        } else if offset >= 18.0 {
            context.enemies[i].vx = -0.45
        } else if abs(context.enemies[i].vx) < 0.1 {
            context.enemies[i].vx = -0.45
        }

        let ignoreMidTiers = context.enemies[i].param > 0
        if context.enemies[i].param > 0 {
            context.enemies[i].param -= 1
        }

        context.enemies[i].x += context.enemies[i].vx
        context.enemies[i].vy = min(maxFallSpeed, context.enemies[i].vy + 0.20)
        context.enemies[i].y += context.enemies[i].vy

        var onGround = false
        if context.enemies[i].vy >= 0 {
            let h = context.enemies[i].height
            let footRow = Int(floor((context.enemies[i].y + h) / 16.0))
            let midCol = Int(floor((context.enemies[i].x + 8.0) / 16.0))
            let canLandOnRow = !ignoreMidTiers || footRow >= 13
            if canLandOnRow && context.isSolid(col: midCol, row: footRow) {
                context.enemies[i].y = Double(footRow * 16) - h
                context.enemies[i].vy = 0
                onGround = true
            }
        }

        if onGround && t % 156 == 0 {
            if context.enemies[i].y < 140.0 {
                context.enemies[i].vy = -2.4
                context.enemies[i].param = 18
            } else {
                context.enemies[i].vy = -5.3
            }
        }

        let throwCycle = t % 52
        if throwCycle >= 40 {
            context.enemies[i].phase = .throwing
            context.enemies[i].animFrame = 1
        } else {
            context.enemies[i].phase = .walking
            context.enemies[i].animFrame = (t / 8) % 2
        }

        if throwCycle == 51 {
            let dir: Double = (context.enemies[i].facing == .left) ? -1.0 : 1.0
            let hammer = ProjectileEntity(
                id: context.allocateID(),
                kind: .hammer,
                x: context.enemies[i].x + (dir < 0 ? -2.0 : 10.0),
                y: context.enemies[i].y - 4.0,
                vx: dir * 1.45,
                vy: -4.4,
                animFrame: 0,
                timer: 0,
                alive: true
            )
            context.projectiles.append(hammer)
        }
    }

    private static func stepLakitu(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer -= 1
        let levelEndGuardX = Double(max(32, context.widthCols - 22) * 16)

        if context.mario.x >= levelEndGuardX {
            context.enemies[i].vx = -2.2
            context.enemies[i].x += context.enemies[i].vx
            context.enemies[i].facing = .left
            return
        }

        let desiredX = context.mario.x + (context.mario.vx >= 0.4 ? 52.0 : -24.0)
        let clampedTargetX = max(context.cameraX + 20.0, min(context.cameraX + 224.0, desiredX))
        let deltaX = clampedTargetX - context.enemies[i].x
        let accel = max(-0.18, min(0.18, deltaX * 0.02))
        context.enemies[i].vx = max(-2.6, min(2.6, context.enemies[i].vx * 0.96 + accel))
        context.enemies[i].x += context.enemies[i].vx
        context.enemies[i].y = context.enemies[i].anchorY + sin(Double(context.frameIndex) * 0.06) * 3.0
        context.enemies[i].facing = (context.mario.x < context.enemies[i].x) ? .left : .right
        context.enemies[i].animFrame = (context.enemies[i].timer <= 16) ? 1 : 0

        if context.enemies[i].timer <= 0 {
            context.enemies[i].timer = 135
            var activeSpinies = 0
            for e in context.enemies where e.alive && (e.kind == .spiny || e.kind == .spinyEgg) {
                activeSpinies += 1
            }
            if activeSpinies < 4 {
                let throwVx = max(-1.1, min(1.1, (context.mario.x - context.enemies[i].x) * 0.018))
                let egg = EnemyEntity(
                    id: context.allocateID(),
                    kind: .spinyEgg,
                    phase: .hopping,
                    x: context.enemies[i].x,
                    y: context.enemies[i].y + 4.0,
                    vx: throwVx,
                    vy: -2.8,
                    facing: (throwVx < 0) ? .left : .right,
                    hp: 1,
                    anchorX: context.enemies[i].x,
                    anchorY: context.enemies[i].y,
                    activated: true,
                    alive: true
                )
                context.enemies.append(egg)
            }
        }
    }

    private static func stepBulletBill(
        index i: Int,
        despawnLeft: Double,
        despawnRight: Double,
        context: inout EntityStepContext
    ) {
        context.enemies[i].x += context.enemies[i].vx
        context.enemies[i].facing = (context.enemies[i].vx < 0) ? .left : .right
        context.enemies[i].animFrame = (context.frameIndex / 4) % 2
        if context.enemies[i].x < despawnLeft || context.enemies[i].x > despawnRight {
            context.enemies[i].alive = false
        }
    }

    private static func stepBlooper(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        let cycle = context.enemies[i].timer % 68

        if cycle < 28 {
            if cycle == 0 {
                let goLeft = context.mario.x < context.enemies[i].x
                context.enemies[i].vx = goLeft ? -1.25 : 1.25
                context.enemies[i].vy = -1.35
                context.enemies[i].facing = goLeft ? .left : .right
            }
            context.enemies[i].animFrame = 0
            context.enemies[i].x += context.enemies[i].vx
            context.enemies[i].y = max(36.0, context.enemies[i].y + context.enemies[i].vy)
        } else {
            context.enemies[i].animFrame = 1
            context.enemies[i].vx *= 0.92
            context.enemies[i].x += context.enemies[i].vx
            if context.enemies[i].y < 168.0 {
                context.enemies[i].y += 0.65
            }
        }
    }

    private static func stepCheepCheep(index i: Int, despawnLeft: Double, context: inout EntityStepContext) {
        context.enemies[i].animFrame = (context.frameIndex / 8) % 2

        if context.theme == .underwater {
            context.enemies[i].angle += 0.05
            context.enemies[i].x += context.enemies[i].vx
            context.enemies[i].y = context.enemies[i].anchorY + sin(context.enemies[i].angle) * 6.0
            context.enemies[i].facing = (context.enemies[i].vx < 0) ? .left : .right
            if context.enemies[i].x + 16.0 < despawnLeft {
                context.enemies[i].alive = false
            }
        } else {
            if context.enemies[i].timer > 0 {
                context.enemies[i].timer -= 1
                if context.enemies[i].timer == 0 {
                    context.enemies[i].x = max(
                        context.cameraX + 24.0,
                        context.mario.x - 48.0 + Double((context.frameIndex % 5) * 28)
                    )
                    context.enemies[i].y = 236.0
                    context.enemies[i].vx = 1.35
                    context.enemies[i].vy = -6.4
                    context.enemies[i].facing = .right
                }
                return
            }

            context.enemies[i].x += context.enemies[i].vx
            context.enemies[i].y += context.enemies[i].vy
            context.enemies[i].vy = min(4.8, context.enemies[i].vy + 0.125)
            context.enemies[i].facing = (context.enemies[i].vx < 0) ? .left : .right

            if context.enemies[i].y > 252.0 {
                let goalGuardX = Double(max(32, context.widthCols - 24) * 16)
                if context.mario.x < goalGuardX {
                    context.enemies[i].timer = 45
                    context.enemies[i].y = 264.0
                    context.enemies[i].vy = 0
                } else {
                    context.enemies[i].alive = false
                }
            }
        }
    }

    private static func stepPodobo(index i: Int, context: inout EntityStepContext) {
        if context.enemies[i].timer > 0 {
            context.enemies[i].y = 252.0
            context.enemies[i].timer -= 1
            if context.enemies[i].timer == 0 {
                let lavaStartY = 224.0
                let riseDistance = max(64.0, lavaStartY - context.enemies[i].anchorY)
                let launchVy = -sqrt(2.0 * 0.16 * riseDistance)
                context.enemies[i].y = lavaStartY
                context.enemies[i].vy = launchVy
                context.enemies[i].animFrame = 0
            }
            return
        }

        context.enemies[i].y += context.enemies[i].vy
        context.enemies[i].vy = min(5.2, context.enemies[i].vy + 0.16)
        context.enemies[i].animFrame = (context.enemies[i].vy > 0) ? 1 : 0

        if context.enemies[i].y >= 232.0 && context.enemies[i].vy > 0 {
            context.enemies[i].y = 252.0
            context.enemies[i].vy = 0
            context.enemies[i].timer = 54
        }
    }

    private static func stepBowser(index i: Int, context: inout EntityStepContext) {
        context.enemies[i].timer += 1
        let t = context.enemies[i].timer
        context.enemies[i].facing = (context.mario.x < context.enemies[i].x + 8.0) ? .left : .right

        let minBridgeX = context.enemies[i].anchorX - 40.0
        let maxBridgeX = context.enemies[i].anchorX + 24.0
        if context.enemies[i].x <= minBridgeX {
            context.enemies[i].vx = 0.45
        } else if context.enemies[i].x >= maxBridgeX {
            context.enemies[i].vx = -0.45
        } else if abs(context.enemies[i].vx) < 0.1 {
            context.enemies[i].vx = -0.45
        }
        context.enemies[i].x += context.enemies[i].vx

        context.enemies[i].vy = min(4.5, context.enemies[i].vy + 0.11)
        context.enemies[i].y += context.enemies[i].vy

        let h = context.enemies[i].height
        let leftCol = Int(floor((context.enemies[i].x + 6.0) / 16.0))
        let rightCol = Int(floor((context.enemies[i].x + 26.0) / 16.0))
        var onBridge = false
        if context.enemies[i].vy >= 0 {
            let footRow = Int(floor((context.enemies[i].y + h) / 16.0))
            if context.isSolid(col: leftCol, row: footRow) || context.isSolid(col: rightCol, row: footRow) {
                context.enemies[i].y = Double(footRow * 16) - h
                context.enemies[i].vy = 0
                onBridge = true
            }
        }

        if context.enemies[i].y > Double(context.heightRows * 16) + 32.0 {
            context.enemies[i].alive = false
            return
        }

        if onBridge && t % 96 == 0 && context.mario.x < context.enemies[i].x + 24.0 {
            context.enemies[i].vy = -3.65
        }

        let flameCycle = t % 108
        if flameCycle >= 88 {
            context.enemies[i].animFrame = 1
        } else {
            context.enemies[i].animFrame = (t / 12) % 2
        }

        if flameCycle == 107 && context.enemies[i].facing == .left {
            let candidateRows: [Double] = [128.0, 144.0, 152.0]
            let chosenTargetY = candidateRows[(t / 108) % candidateRows.count]
            let flame = ProjectileEntity(
                id: context.allocateID(),
                kind: .bowserFlame,
                x: context.enemies[i].x - 12.0,
                y: context.enemies[i].y + 10.0,
                vx: -1.85,
                vy: 0,
                targetY: chosenTargetY,
                animFrame: 0,
                timer: 0,
                alive: true
            )
            context.projectiles.append(flame)
            appendUniqueSFX(.bowserFire, to: &context)
        }

        let worldNum = max(context.levelID.world, context.enemies[i].param)
        if worldNum >= 6 && context.enemies[i].facing == .left {
            let hammerPhase = t % 84
            if hammerPhase == 20 || hammerPhase == 28 || hammerPhase == 36 {
                let spread = Double((hammerPhase - 20) / 8) * 0.25
                let hammer = ProjectileEntity(
                    id: context.allocateID(),
                    kind: .hammer,
                    x: context.enemies[i].x + 4.0,
                    y: context.enemies[i].y - 4.0,
                    vx: -1.65 - spread,
                    vy: -4.5,
                    animFrame: 0,
                    timer: 0,
                    alive: true
                )
                context.projectiles.append(hammer)
            }
        }
    }

    // MARK: - Shared Tile Movement & Ledge Detection Helpers

    @discardableResult
    private static func moveWithGravityAndTiles(
        index i: Int,
        gravity: Double,
        bounceWalls: Bool,
        context: inout EntityStepContext
    ) -> Bool {
        let w = context.enemies[i].width
        let h = context.enemies[i].height

        context.enemies[i].vy = min(maxFallSpeed, context.enemies[i].vy + gravity)
        context.enemies[i].y += context.enemies[i].vy

        var onGround = false
        let vLeftCol = Int(floor((context.enemies[i].x + 3.0) / 16.0))
        let vRightCol = Int(floor((context.enemies[i].x + w - 3.01) / 16.0))

        if context.enemies[i].vy >= 0 {
            let footRow = Int(floor((context.enemies[i].y + h) / 16.0))
            if context.isSolid(col: vLeftCol, row: footRow) || context.isSolid(col: vRightCol, row: footRow) {
                context.enemies[i].y = Double(footRow * 16) - h
                context.enemies[i].vy = 0
                onGround = true
            }
        } else {
            let headRow = Int(floor(context.enemies[i].y / 16.0))
            if context.isSolid(col: vLeftCol, row: headRow) || context.isSolid(col: vRightCol, row: headRow) {
                context.enemies[i].y = Double((headRow + 1) * 16)
                context.enemies[i].vy = 0
            }
        }

        let vx = context.enemies[i].vx
        if abs(vx) > 0.0001 {
            context.enemies[i].x += vx
            let topRow = Int(floor((context.enemies[i].y + 2.0) / 16.0))
            let botRow = Int(floor((context.enemies[i].y + h - 2.01) / 16.0))
            let probeX = (vx > 0) ? (context.enemies[i].x + w - 1.0) : (context.enemies[i].x + 1.0)
            let wallCol = Int(floor(probeX / 16.0))

            var hitWall = false
            if topRow <= botRow {
                for r in topRow...botRow {
                    if context.isSolid(col: wallCol, row: r) {
                        hitWall = true
                        break
                    }
                }
            }
            if hitWall {
                if vx > 0 {
                    context.enemies[i].x = Double(wallCol * 16) - w
                } else {
                    context.enemies[i].x = Double((wallCol + 1) * 16)
                }
                if bounceWalls {
                    context.enemies[i].vx = -vx
                } else {
                    context.enemies[i].vx = 0
                }
            }
        }

        return onGround
    }

    private static func turnAtLedgeIfNeeded(index i: Int, context: inout EntityStepContext) {
        let e = context.enemies[i]
        guard abs(e.vx) > 0.001 else { return }
        let probeX = (e.vx < 0) ? (e.x + 1.0) : (e.x + e.width - 1.0)
        let probeCol = Int(floor(probeX / 16.0))
        let belowRow = Int(floor((e.y + e.height + 1.0) / 16.0))
        if !context.isSolid(col: probeCol, row: belowRow) {
            context.enemies[i].vx = -e.vx
            context.enemies[i].facing = (context.enemies[i].vx < 0) ? .left : .right
        }
    }

    // MARK: - 4. Enemy-to-Enemy Collisions (Spinning Shells & Walker Turnarounds)

    private static func resolveEnemyVsEnemyCollisions(context: inout EntityStepContext) {
        let count = context.enemies.count
        guard count >= 2 else { return }

        for i in 0..<(count - 1) {
            guard context.enemies[i].alive, context.enemies[i].activated else { continue }
            for j in (i + 1)..<count {
                guard context.enemies[j].alive, context.enemies[j].activated else { continue }

                let a = context.enemies[i]
                let b = context.enemies[j]
                if !isCollidableEnemyBody(a) || !isCollidableEnemyBody(b) { continue }

                let boxA = enemyBodyAABB(a)
                let boxB = enemyBodyAABB(b)
                guard boxA.intersects(boxB) else { continue }

                let aSpinning = (a.phase == .shellSpinning)
                let bSpinning = (b.phase == .shellSpinning)

                if aSpinning && bSpinning {
                    killEnemyFlipped(index: i, vxDir: -1.0, context: &context)
                    killEnemyFlipped(index: j, vxDir: 1.0, context: &context)
                    context.addPopupScore(500, x: a.x, y: a.y)
                    appendUniqueSFX(.kick, to: &context)
                    break
                } else if aSpinning {
                    handleSpinningShellStrike(shellIndex: i, victimIndex: j, context: &context)
                } else if bSpinning {
                    handleSpinningShellStrike(shellIndex: j, victimIndex: i, context: &context)
                    if !context.enemies[i].alive || context.enemies[i].phase == .flippedDead {
                        break
                    }
                } else if a.phase == .walking && b.phase == .walking &&
                          isGroundBumpingWalker(a.kind) && isGroundBumpingWalker(b.kind) {
                    if a.x <= b.x {
                        context.enemies[i].vx = -abs(a.vx == 0 ? walkSpeed : a.vx)
                        context.enemies[i].facing = .left
                        context.enemies[j].vx = abs(b.vx == 0 ? walkSpeed : b.vx)
                        context.enemies[j].facing = .right
                    } else {
                        context.enemies[i].vx = abs(a.vx == 0 ? walkSpeed : a.vx)
                        context.enemies[i].facing = .right
                        context.enemies[j].vx = -abs(b.vx == 0 ? walkSpeed : b.vx)
                        context.enemies[j].facing = .left
                    }
                }
            }
        }
    }

    private static func handleSpinningShellStrike(
        shellIndex: Int,
        victimIndex: Int,
        context: inout EntityStepContext
    ) {
        let victim = context.enemies[victimIndex]
        switch victim.kind {
        case .fireBarClockwise, .fireBarCounterClockwise, .podobo, .toad, .princess:
            return
        case .bowser:
            context.enemies[victimIndex].hp -= 2
            if context.enemies[victimIndex].hp <= 0 {
                defeatBowserWithProjectiles(index: victimIndex, context: &context)
            }
            return
        default:
            break
        }

        let shellVx = context.enemies[shellIndex].vx
        killEnemyFlipped(index: victimIndex, vxDir: (shellVx >= 0) ? 1.2 : -1.2, context: &context)
        let chainIdx = max(0, context.enemies[shellIndex].hp - 1)
        context.enemies[shellIndex].hp += 1
        awardChainReward(chainIndex: chainIdx, x: victim.x, y: victim.y - 8.0, context: &context)
        appendUniqueSFX(.kick, to: &context)
    }

    // MARK: - 5. Items & Collectibles

    private static func stepItemsAndCollectibles(context: inout EntityStepContext) {
        let mBox = context.mario.hitbox
        let despawnLeft = context.cameraX - 96.0
        let pitBottom = Double(context.heightRows * 16) + 32.0

        for i in context.items.indices {
            guard context.items[i].alive else { continue }
            context.items[i].timer += 1

            switch context.items[i].kind {
            case .emergingCoin:
                context.items[i].animFrame = (context.frameIndex / 2) % 4
                context.items[i].y += context.items[i].vy
                context.items[i].vy += 0.32
                if context.items[i].timer >= 24 || context.items[i].vy >= 3.2 {
                    let fxID = context.allocateID()
                    context.effects.append(
                        VisualEffect(
                            id: fxID,
                            kind: .coinSparkle,
                            x: context.items[i].x,
                            y: context.items[i].y,
                            vy: -0.4,
                            maxTimer: 16
                        )
                    )
                    context.items[i].alive = false
                }
                continue

            case .vine:
                context.items[i].animFrame = (context.frameIndex / 8) % 2
                if context.items[i].emerging {
                    context.items[i].y -= 1.0
                    if context.items[i].y <= 0.0 {
                        context.items[i].y = 0.0
                        context.items[i].emerging = false
                        context.items[i].vy = 0
                    }
                }
                continue

            case .staticCoin:
                context.items[i].animFrame = (context.frameIndex / 8) % 4

            case .fireFlower:
                context.items[i].animFrame = (context.frameIndex / 4) % 4
                if context.items[i].emerging {
                    context.items[i].y -= 0.5
                    if context.items[i].y <= context.items[i].spawnOriginY - 16.0 {
                        context.items[i].y = context.items[i].spawnOriginY - 16.0
                        context.items[i].emerging = false
                        context.items[i].vy = 0
                    }
                }

            case .superMushroom, .oneUpMushroom:
                if context.items[i].emerging {
                    context.items[i].y -= 0.5
                    if context.items[i].y <= context.items[i].spawnOriginY - 16.0 {
                        context.items[i].y = context.items[i].spawnOriginY - 16.0
                        context.items[i].emerging = false
                        context.items[i].vx = 1.0
                        context.items[i].vy = 0
                    }
                } else {
                    moveItemWithTiles(index: i, gravity: 0.22, bounceFloorVy: nil, context: &context)
                }

            case .starman:
                context.items[i].animFrame = (context.frameIndex / 3) % 4
                if context.items[i].emerging {
                    context.items[i].y -= 0.5
                    if context.items[i].y <= context.items[i].spawnOriginY - 16.0 {
                        context.items[i].y = context.items[i].spawnOriginY - 16.0
                        context.items[i].emerging = false
                        context.items[i].vx = 1.25
                        context.items[i].vy = -3.8
                    }
                } else {
                    moveItemWithTiles(index: i, gravity: 0.18, bounceFloorVy: -4.1, context: &context)
                }
            }

            if context.items[i].y > pitBottom || context.items[i].x + 16.0 < despawnLeft {
                context.items[i].alive = false
                continue
            }

            let canCollect = !context.items[i].emerging ||
                             (context.items[i].spawnOriginY - context.items[i].y >= 10.0)
            guard canCollect else { continue }

            let itemBox = AABB(x: context.items[i].x + 1.0, y: context.items[i].y + 1.0, width: 14.0, height: 14.0)
            guard mBox.intersects(itemBox) else { continue }

            collectItem(index: i, context: &context)
        }
    }

    private static func moveItemWithTiles(
        index i: Int,
        gravity: Double,
        bounceFloorVy: Double?,
        context: inout EntityStepContext
    ) {
        context.items[i].vy = min(maxFallSpeed, context.items[i].vy + gravity)
        context.items[i].y += context.items[i].vy

        let leftCol = Int(floor((context.items[i].x + 2.0) / 16.0))
        let rightCol = Int(floor((context.items[i].x + 13.99) / 16.0))

        if context.items[i].vy >= 0 {
            let footRow = Int(floor((context.items[i].y + 16.0) / 16.0))
            if context.isSolid(col: leftCol, row: footRow) || context.isSolid(col: rightCol, row: footRow) {
                context.items[i].y = Double(footRow * 16) - 16.0
                context.items[i].vy = bounceFloorVy ?? 0
            }
        } else {
            let headRow = Int(floor(context.items[i].y / 16.0))
            if context.isSolid(col: leftCol, row: headRow) || context.isSolid(col: rightCol, row: headRow) {
                context.items[i].y = Double((headRow + 1) * 16)
                context.items[i].vy = 0
            }
        }

        let vx = context.items[i].vx
        if abs(vx) > 0.001 {
            context.items[i].x += vx
            let probeX = (vx > 0) ? (context.items[i].x + 15.0) : (context.items[i].x + 1.0)
            let wallCol = Int(floor(probeX / 16.0))
            let midRow = Int(floor((context.items[i].y + 8.0) / 16.0))
            if context.isSolid(col: wallCol, row: midRow) {
                if vx > 0 {
                    context.items[i].x = Double(wallCol * 16) - 16.0
                } else {
                    context.items[i].x = Double((wallCol + 1) * 16)
                }
                context.items[i].vx = -vx
            }
        }
    }

    private static func collectItem(index i: Int, context: inout EntityStepContext) {
        let item = context.items[i]
        switch item.kind {
        case .superMushroom:
            context.items[i].alive = false
            context.addPopupScore(1000, x: item.x, y: item.y)
            appendUniqueSFX(.powerUpCollect, to: &context)
            if context.mario.form == .small {
                context.triggeredTransform = .superMario
            }

        case .fireFlower:
            context.items[i].alive = false
            context.addPopupScore(1000, x: item.x, y: item.y)
            appendUniqueSFX(.powerUpCollect, to: &context)
            if context.mario.form != .fire {
                context.triggeredTransform = .fire
            }

        case .oneUpMushroom:
            context.items[i].alive = false
            context.addOneUp(x: item.x, y: item.y)

        case .starman:
            context.items[i].alive = false
            context.addPopupScore(1000, x: item.x, y: item.y)
            appendUniqueSFX(.powerUpCollect, to: &context)
            context.mario.starTimer = 720

        case .staticCoin:
            context.items[i].alive = false
            context.coinsDelta += 1
            context.scoreDelta += 200
            appendUniqueSFX(.coin, to: &context)

        case .emergingCoin, .vine:
            break
        }
    }

    // MARK: - 6. Projectiles (Mario Fireballs, Hammers, Bowser Flames)

    private static func stepProjectilesAndCollisions(context: inout EntityStepContext) {
        let mBox = context.mario.hitbox
        let leftBound = context.cameraX - 48.0
        let rightBound = context.cameraX + Double(NESConstants.screenWidth) + 64.0
        let bottomBound = Double(context.heightRows * 16) + 32.0

        for i in context.projectiles.indices {
            guard context.projectiles[i].alive else { continue }
            context.projectiles[i].timer += 1

            switch context.projectiles[i].kind {
            case .marioFireball:
                context.projectiles[i].animFrame = (context.frameIndex / 3) % 4
                context.projectiles[i].vy = min(4.2, context.projectiles[i].vy + 0.34)
                context.projectiles[i].y += context.projectiles[i].vy

                let midCol = Int(floor((context.projectiles[i].x + 4.0) / 16.0))
                if context.projectiles[i].vy >= 0 {
                    let footRow = Int(floor((context.projectiles[i].y + 8.0) / 16.0))
                    if context.isSolid(col: midCol, row: footRow) {
                        context.projectiles[i].y = Double(footRow * 16) - 8.0
                        context.projectiles[i].vy = -3.35
                    }
                }

                context.projectiles[i].x += context.projectiles[i].vx
                let leadX = (context.projectiles[i].vx >= 0) ? (context.projectiles[i].x + 7.0) : (context.projectiles[i].x + 1.0)
                let wallCol = Int(floor(leadX / 16.0))
                let wallRow = Int(floor((context.projectiles[i].y + 4.0) / 16.0))
                if context.isSolid(col: wallCol, row: wallRow) {
                    popFireball(index: i, playBump: true, context: &context)
                    continue
                }

                if context.projectiles[i].x < leftBound ||
                   context.projectiles[i].x > rightBound ||
                   context.projectiles[i].y > bottomBound {
                    context.projectiles[i].alive = false
                    continue
                }

                let fBox = AABB(x: context.projectiles[i].x, y: context.projectiles[i].y, width: 8.0, height: 8.0)
                for eIdx in context.enemies.indices {
                    let enemy = context.enemies[eIdx]
                    guard enemy.alive, enemy.activated else { continue }
                    guard isCollidableEnemyBody(enemy) else { continue }
                    guard fBox.intersects(enemyBodyAABB(enemy)) else { continue }

                    if resolveFireballHitOnEnemy(fireballIndex: i, enemyIndex: eIdx, context: &context) {
                        break
                    }
                }

            case .hammer:
                context.projectiles[i].animFrame = (context.frameIndex / 3) % 4
                context.projectiles[i].x += context.projectiles[i].vx
                context.projectiles[i].y += context.projectiles[i].vy
                context.projectiles[i].vy = min(5.2, context.projectiles[i].vy + 0.18)

                if context.projectiles[i].y > bottomBound ||
                   context.projectiles[i].x < leftBound ||
                   context.projectiles[i].x > rightBound {
                    context.projectiles[i].alive = false
                    continue
                }

                let hBox = AABB(x: context.projectiles[i].x + 2.0, y: context.projectiles[i].y + 2.0, width: 8.0, height: 8.0)
                if mBox.intersects(hBox) {
                    hurtMarioIfVulnerable(context: &context)
                }

            case .bowserFlame:
                context.projectiles[i].animFrame = (context.frameIndex / 3) % 2
                context.projectiles[i].x += context.projectiles[i].vx
                if context.projectiles[i].targetY > 0 {
                    let dy = context.projectiles[i].targetY - context.projectiles[i].y
                    if abs(dy) > 0.7 {
                        context.projectiles[i].y += (dy > 0) ? 0.65 : -0.65
                    }
                }

                if context.projectiles[i].x + 24.0 < leftBound || context.projectiles[i].x > rightBound {
                    context.projectiles[i].alive = false
                    continue
                }

                let flameBox = AABB(
                    x: context.projectiles[i].x + 2.0,
                    y: context.projectiles[i].y + 2.0,
                    width: 20.0,
                    height: 6.0
                )
                if mBox.intersects(flameBox) {
                    hurtMarioIfVulnerable(context: &context)
                }
            }
        }
    }

    private static func popFireball(index i: Int, playBump: Bool, context: inout EntityStepContext) {
        let fb = context.projectiles[i]
        context.projectiles[i].alive = false
        let fxID = context.allocateID()
        context.effects.append(
            VisualEffect(
                id: fxID,
                kind: .fireballPop,
                x: fb.x - 4.0,
                y: fb.y - 4.0,
                maxTimer: 12
            )
        )
        if playBump {
            appendUniqueSFX(.bump, to: &context)
        }
    }

    private static func resolveFireballHitOnEnemy(
        fireballIndex: Int,
        enemyIndex: Int,
        context: inout EntityStepContext
    ) -> Bool {
        let enemy = context.enemies[enemyIndex]
        switch enemy.kind {
        case .fireBarClockwise, .fireBarCounterClockwise, .toad, .princess:
            return false

        case .buzzyBeetle, .bulletBill, .podobo:
            popFireball(index: fireballIndex, playBump: true, context: &context)
            return true

        case .bowser:
            popFireball(index: fireballIndex, playBump: false, context: &context)
            context.enemies[enemyIndex].hp -= 1
            if context.enemies[enemyIndex].hp <= 0 {
                defeatBowserWithProjectiles(index: enemyIndex, context: &context)
            } else {
                appendUniqueSFX(.bump, to: &context)
            }
            return true

        case .hammerBro:
            popFireball(index: fireballIndex, playBump: false, context: &context)
            killEnemyFlipped(index: enemyIndex, vxDir: (context.projectiles[fireballIndex].vx >= 0) ? 1.0 : -1.0, context: &context)
            context.addPopupScore(1000, x: enemy.x, y: enemy.y - 8.0)
            appendUniqueSFX(.kick, to: &context)
            return true

        case .lakitu:
            popFireball(index: fireballIndex, playBump: false, context: &context)
            killEnemyFlipped(index: enemyIndex, vxDir: 0.8, context: &context)
            context.addPopupScore(800, x: enemy.x, y: enemy.y)
            appendUniqueSFX(.kick, to: &context)
            return true

        case .goomba:
            popFireball(index: fireballIndex, playBump: false, context: &context)
            killEnemyFlipped(index: enemyIndex, vxDir: (context.projectiles[fireballIndex].vx >= 0) ? 1.0 : -1.0, context: &context)
            context.addPopupScore(100, x: enemy.x, y: enemy.y - 8.0)
            appendUniqueSFX(.kick, to: &context)
            return true

        default:
            popFireball(index: fireballIndex, playBump: false, context: &context)
            killEnemyFlipped(index: enemyIndex, vxDir: (context.projectiles[fireballIndex].vx >= 0) ? 1.0 : -1.0, context: &context)
            context.addPopupScore(200, x: enemy.x, y: enemy.y - 8.0)
            appendUniqueSFX(.kick, to: &context)
            return true
        }
    }

    private static func defeatBowserWithProjectiles(index i: Int, context: inout EntityStepContext) {
        let bowser = context.enemies[i]
        let world = context.levelID.world
        if world >= 1 && world <= 7 {
            context.enemies[i].kind = falseBowserMinions[world - 1]
        }
        context.enemies[i].phase = .flippedDead
        context.enemies[i].vx = 0
        context.enemies[i].vy = -3.2
        context.addPopupScore(5000, x: bowser.x + 8.0, y: bowser.y - 8.0)
        appendUniqueSFX(.bowserFall, to: &context)
    }

    // MARK: - 7. Mario vs Enemy Collisions (Stomps, Shell Kicks, Starman, Firebars, Axe)

    private static func resolveMarioVsEnemies(context: inout EntityStepContext) {
        guard !context.triggeredMarioDeath else { return }

        let mBox = context.mario.hitbox
        let incomingVy = context.mario.vy
        let incomingOnGround = context.mario.onGround
        let incomingBottom = mBox.y + mBox.height
        let prevMarioBottom = incomingBottom - max(0.0, incomingVy)

        // Cooperative Axe tile check
        if context.triggeredAxeCol == nil {
            let minC = max(0, Int(floor(mBox.x / 16.0)))
            let maxC = min(context.widthCols - 1, Int(floor((mBox.x + mBox.width) / 16.0)))
            let minR = max(0, Int(floor(mBox.y / 16.0)))
            let maxR = min(context.heightRows - 1, Int(floor((mBox.y + mBox.height) / 16.0)))
            if minC <= maxC && minR <= maxR {
                for r in minR...maxR {
                    for c in minC...maxC where context.tileAt(col: c, row: r) == .axe {
                        context.triggeredAxeCol = c
                        break
                    }
                }
            }
        }

        for i in context.enemies.indices {
            let enemy = context.enemies[i]
            guard enemy.alive, enemy.activated else { continue }

            if enemy.kind == .toad || enemy.kind == .princess {
                continue
            }

            // Rotating Firebar radial collision check (aligned 1:1 with NESFrameRenderer pivot rule)
            if enemy.kind == .fireBarClockwise || enemy.kind == .fireBarCounterClockwise {
                let count = enemy.param > 0 ? min(16, enemy.param) : 6
                let pivotX = (Int(enemy.anchorX.rounded()) % 16 == 0) ? (enemy.anchorX + 8.0) : enemy.anchorX
                let pivotY = (Int(enemy.anchorY.rounded()) % 16 == 0) ? (enemy.anchorY + 8.0) : enemy.anchorY
                let cosA = cos(enemy.angle)
                let sinA = sin(enemy.angle)
                for seg in 0..<count {
                    let radius = Double(seg * 8)
                    let bx = pivotX + cosA * radius - 3.5
                    let by = pivotY + sinA * radius - 3.5
                    let ballBox = AABB(x: bx, y: by, width: 7.0, height: 7.0)
                    if mBox.intersects(ballBox) {
                        hurtMarioIfVulnerable(context: &context)
                        break
                    }
                }
                continue
            }

            guard isCollidableEnemyBody(enemy) else { continue }
            let eBox = enemyBodyAABB(enemy)
            guard mBox.intersects(eBox) else { continue }

            // 1. Starman Invincibility Instant Kill
            if context.mario.starTimer > 0 {
                if enemy.kind == .bowser {
                    defeatBowserWithProjectiles(index: i, context: &context)
                } else if enemy.kind != .podobo {
                    killEnemyFlipped(
                        index: i,
                        vxDir: (context.mario.facing == .right) ? 1.2 : -1.2,
                        context: &context
                    )
                    let chain = context.mario.stompChain
                    context.mario.stompChain += 1
                    awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
                    appendUniqueSFX(.kick, to: &context)
                }
                continue
            }

            // 2. Stationary / Reviving Shell -> Immediate Kick!
            if enemy.phase == .shellIdle || enemy.phase == .shellReviving {
                let marioCenterX = mBox.x + mBox.width * 0.5
                let shellCenterX = eBox.x + eBox.width * 0.5
                let kickRight = marioCenterX <= shellCenterX
                context.enemies[i].phase = .shellSpinning
                context.enemies[i].vx = kickRight ? shellSpinSpeed : -shellSpinSpeed
                context.enemies[i].facing = kickRight ? .right : .left
                context.enemies[i].timer = 8
                context.enemies[i].hp = 1
                context.addPopupScore(400, x: enemy.x, y: enemy.y - 8.0)
                appendUniqueSFX(.kick, to: &context)
                if incomingVy > 0 && prevMarioBottom <= eBox.y + 10.0 {
                    context.mario.vy = stompBounceVy
                    context.mario.onGround = false
                }
                continue
            }

            // 3. Spinning Shell within Post-Kick Grace Window -> Ignore
            if enemy.phase == .shellSpinning && enemy.timer > 0 {
                continue
            }

            // 4. Stomp Check vs Side/Bottom Damage
            let stompable = isEnemyStompable(enemy, theme: context.theme)
            let landedFromAbove = (incomingVy > 0 && prevMarioBottom <= eBox.y + eBox.height * 0.65) ||
                                  (!incomingOnGround && incomingVy >= -0.2 && incomingBottom <= eBox.y + 8.0)

            if stompable && landedFromAbove {
                applyMarioStomp(enemyIndex: i, context: &context)
            } else {
                hurtMarioIfVulnerable(context: &context)
            }
        }
    }

    private static func isEnemyStompable(_ enemy: EnemyEntity, theme: LevelTheme) -> Bool {
        switch enemy.kind {
        case .goomba, .koopaGreen, .koopaRed, .paratroopaGreen, .paratroopaRed,
             .buzzyBeetle, .hammerBro, .lakitu, .bulletBill:
            return true
        case .cheepRed, .cheepGrey:
            return theme != .underwater
        case .blooper:
            return theme != .underwater
        case .piranhaPlant, .spiny, .spinyEgg, .podobo,
             .fireBarClockwise, .fireBarCounterClockwise, .bowser, .toad, .princess:
            return false
        }
    }

    private static func applyMarioStomp(enemyIndex i: Int, context: inout EntityStepContext) {
        let enemy = context.enemies[i]
        let chain = context.mario.stompChain
        context.mario.stompChain += 1

        context.mario.vy = stompBounceVy
        context.mario.onGround = false
        if context.mario.y + context.mario.hitboxHeight > enemy.y + 2.0 {
            context.mario.y = enemy.y - context.mario.hitboxHeight
        }

        switch enemy.kind {
        case .goomba:
            context.enemies[i].phase = .squished
            context.enemies[i].vx = 0
            context.enemies[i].vy = 0
            context.enemies[i].timer = 30
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .paratroopaGreen:
            context.enemies[i].kind = .koopaGreen
            context.enemies[i].phase = .walking
            context.enemies[i].vx = (enemy.facing == .left) ? -walkSpeed : walkSpeed
            context.enemies[i].vy = 0
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .paratroopaRed:
            context.enemies[i].kind = .koopaRed
            context.enemies[i].phase = .walking
            context.enemies[i].vx = -walkSpeed
            context.enemies[i].facing = .left
            context.enemies[i].vy = 0
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .koopaGreen, .koopaRed:
            if enemy.phase == .walking {
                context.enemies[i].y += 8.0
            }
            context.enemies[i].phase = .shellIdle
            context.enemies[i].vx = 0
            context.enemies[i].vy = 0
            context.enemies[i].timer = 300
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .buzzyBeetle:
            context.enemies[i].phase = .shellIdle
            context.enemies[i].vx = 0
            context.enemies[i].vy = 0
            context.enemies[i].timer = 300
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .bulletBill:
            context.enemies[i].phase = .flippedDead
            context.enemies[i].vx = 0
            context.enemies[i].vy = 1.6
            awardChainReward(chainIndex: max(1, chain), x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)

        case .hammerBro:
            killEnemyFlipped(index: i, vxDir: 0, context: &context)
            if chain == 0 {
                context.addPopupScore(1000, x: enemy.x, y: enemy.y - 8.0)
            } else {
                awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            }
            appendUniqueSFX(.stomp, to: &context)

        case .lakitu:
            killEnemyFlipped(index: i, vxDir: 0, context: &context)
            if chain == 0 {
                context.addPopupScore(800, x: enemy.x, y: enemy.y)
            } else {
                awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y, context: &context)
            }
            appendUniqueSFX(.stomp, to: &context)

        default:
            killEnemyFlipped(index: i, vxDir: 0, context: &context)
            awardChainReward(chainIndex: chain, x: enemy.x, y: enemy.y - 8.0, context: &context)
            appendUniqueSFX(.stomp, to: &context)
        }
    }

    // MARK: - Shared Damage, Reward & Hitbox Utilities

    private static func hurtMarioIfVulnerable(context: inout EntityStepContext) {
        guard context.mario.starTimer <= 0,
              context.mario.invincibleTimer <= 0,
              !context.triggeredMarioDeath,
              context.triggeredTransform != .small else {
            return
        }

        if context.mario.form == .superMario || context.mario.form == .fire {
            context.triggeredTransform = .small
            context.mario.invincibleTimer = 120
            appendUniqueSFX(.pipeAndShrink, to: &context)
        } else {
            context.triggeredMarioDeath = true
        }
    }

    private static func awardChainReward(
        chainIndex: Int,
        x: Double,
        y: Double,
        context: inout EntityStepContext
    ) {
        if chainIndex >= 0 && chainIndex < comboScoreTable.count {
            context.addPopupScore(comboScoreTable[chainIndex], x: x, y: y)
        } else {
            context.addOneUp(x: x, y: y)
        }
    }

    private static func killEnemyFlipped(index i: Int, vxDir: Double, context: inout EntityStepContext) {
        context.enemies[i].phase = .flippedDead
        context.enemies[i].vx = vxDir
        context.enemies[i].vy = -3.6
    }

    private static func spawnBrickDebris(x: Double, y: Double, context: inout EntityStepContext) {
        let offsets: [(dx: Double, dy: Double, vx: Double, vy: Double)] = [
            (0, 0, -1.6, -4.4),
            (8, 0,  1.6, -4.4),
            (0, 8, -1.2, -2.8),
            (8, 8,  1.2, -2.8)
        ]
        for piece in offsets {
            let id = context.allocateID()
            context.effects.append(
                VisualEffect(
                    id: id,
                    kind: .brickDebris,
                    x: x + piece.dx,
                    y: y + piece.dy,
                    vx: piece.vx,
                    vy: piece.vy,
                    maxTimer: 48
                )
            )
        }
    }

    @inline(__always)
    private static func isCollidableEnemyBody(_ enemy: EnemyEntity) -> Bool {
        if !enemy.alive || !enemy.activated { return false }
        switch enemy.phase {
        case .squished, .flippedDead, .hiddenInPipe:
            return false
        default:
            break
        }
        if enemy.kind == .podobo && enemy.timer > 0 {
            return false
        }
        if (enemy.kind == .cheepRed || enemy.kind == .cheepGrey) && enemy.timer > 0 {
            return false
        }
        return true
    }

    @inline(__always)
    private static func enemyBodyAABB(_ enemy: EnemyEntity) -> AABB {
        switch enemy.kind {
        case .bowser:
            return AABB(x: enemy.x + 3.0, y: enemy.y + 2.0, width: 26.0, height: 28.0)
        case .piranhaPlant:
            return AABB(x: enemy.x + 3.0, y: enemy.y + 4.0, width: 10.0, height: 20.0)
        default:
            return AABB(
                x: enemy.x + 2.0,
                y: enemy.y + 2.0,
                width: max(8.0, enemy.width - 4.0),
                height: max(10.0, enemy.height - 2.0)
            )
        }
    }

    @inline(__always)
    private static func isGroundBumpingWalker(_ kind: EnemyKind) -> Bool {
        switch kind {
        case .goomba, .koopaGreen, .koopaRed, .buzzyBeetle, .spiny:
            return true
        default:
            return false
        }
    }

    @inline(__always)
    private static func appendUniqueSFX(_ sfx: SoundEffect, to context: inout EntityStepContext) {
        if !context.soundEffects.contains(sfx) {
            context.soundEffects.append(sfx)
        }
    }
}
