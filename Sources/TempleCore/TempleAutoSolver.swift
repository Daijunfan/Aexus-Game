import Foundation

// M9 EXCLUSIVE FILE: Sources/TempleCore/TempleAutoSolver.swift
// Multi-Field Geodesic-BFS + Crate-Subgoal + Cooperative Relay Beam Solver for deterministic
// 120Hz solvability verification and `[ReplaySegment]` clear-script synthesis.

public struct TempleWorldSnapshot: Sendable {
    public var tickCount: Int
    public var elapsedSeconds: Double
    public var status: WorldPlayStatus
    public var statusTimer: Double
    public var fireboy: CharacterState
    public var watergirl: CharacterState
    public var levers: [LeverRuntimeState]
    public var buttons: [PushButtonRuntimeState]
    public var platforms: [MovingPlatformRuntimeState]
    public var crates: [PushBoxRuntimeState]
    public var gems: [GemRuntimeState]
    public var fireDoorOpenProgress: Double
    public var waterDoorOpenProgress: Double
}

extension TempleWorld {
    public func captureSnapshot() -> TempleWorldSnapshot {
        TempleWorldSnapshot(
            tickCount: tickCount,
            elapsedSeconds: elapsedSeconds,
            status: status,
            statusTimer: statusTimer,
            fireboy: fireboy,
            watergirl: watergirl,
            levers: levers,
            buttons: buttons,
            platforms: platforms,
            crates: crates,
            gems: gems,
            fireDoorOpenProgress: fireDoorOpenProgress,
            waterDoorOpenProgress: waterDoorOpenProgress
        )
    }

    public func restoreSnapshot(_ snap: TempleWorldSnapshot) {
        tickCount = snap.tickCount
        elapsedSeconds = snap.elapsedSeconds
        status = snap.status
        statusTimer = snap.statusTimer
        fireboy = snap.fireboy
        watergirl = snap.watergirl
        levers = snap.levers
        buttons = snap.buttons
        platforms = snap.platforms
        crates = snap.crates
        gems = snap.gems
        fireDoorOpenProgress = snap.fireDoorOpenProgress
        waterDoorOpenProgress = snap.waterDoorOpenProgress
        particles.removeAll(keepingCapacity: true)
        pendingAudioCues.removeAll(keepingCapacity: true)
    }

    public func cloneWorld() -> TempleWorld {
        let copy = TempleWorld(level: level)
        copy.restoreSnapshot(captureSnapshot())
        return copy
    }
}

/// Precomputed 40x28 chamber geodesic distance fields across both closed-gate and unlocked-gate topologies,
/// plus element-aware geodesic fields to every lever, floor button, green emerald, and 3-tile crate climb ledge.
private struct ChamberGeodesicField: Sendable {
    static let unreachableCost: Double = 9999.0

    let fireOpenDoorDist: [Double]
    let waterOpenDoorDist: [Double]
    let fireClosedDoorDist: [Double]
    let waterClosedDoorDist: [Double]
    let greenGemDists: [[Double]]
    let leverFireDists: [[Double]]
    let leverWaterDists: [[Double]]
    let buttonFireDists: [[Double]]
    let buttonWaterDists: [[Double]]
    let crateStepTargets: [Vec2]

    init(level: TempleLevelSpec) {
        self.fireOpenDoorDist = Self.computeBFSField(
            level: level,
            target: level.fireDoor,
            element: .fireboy,
            assumeMechanismsUnlocked: true
        )
        self.waterOpenDoorDist = Self.computeBFSField(
            level: level,
            target: level.waterDoor,
            element: .watergirl,
            assumeMechanismsUnlocked: true
        )
        self.fireClosedDoorDist = Self.computeBFSField(
            level: level,
            target: level.fireDoor,
            element: .fireboy,
            assumeMechanismsUnlocked: false
        )
        self.waterClosedDoorDist = Self.computeBFSField(
            level: level,
            target: level.waterDoor,
            element: .watergirl,
            assumeMechanismsUnlocked: false
        )

        let greens = level.gems.filter { $0.kind == .greenEmerald }
        self.greenGemDists = greens.map { g in
            Self.computeBFSField(level: level, target: g.center, element: nil, assumeMechanismsUnlocked: true)
        }

        self.leverFireDists = level.levers.map { lv in
            Self.computeBFSField(level: level, target: lv.basePosition, element: .fireboy, assumeMechanismsUnlocked: true)
        }
        self.leverWaterDists = level.levers.map { lv in
            Self.computeBFSField(level: level, target: lv.basePosition, element: .watergirl, assumeMechanismsUnlocked: true)
        }

        self.buttonFireDists = level.buttons.map { btn in
            Self.computeBFSField(level: level, target: btn.basePosition, element: .fireboy, assumeMechanismsUnlocked: true)
        }
        self.buttonWaterDists = level.buttons.map { btn in
            Self.computeBFSField(level: level, target: btn.basePosition, element: .watergirl, assumeMechanismsUnlocked: true)
        }

        self.crateStepTargets = Self.detectThreeTileStepLedges(in: level)
    }

    func fireDoorDistance(at pos: Vec2, mechanismsUnlockedRatio: Double) -> Double {
        let openD = sample(field: fireOpenDoorDist, pos: pos)
        if mechanismsUnlockedRatio >= 0.999 { return openD }
        let closedD = sample(field: fireClosedDoorDist, pos: pos)
        if closedD >= Self.unreachableCost * 28.0 {
            return openD * 1.35 + (1.0 - mechanismsUnlockedRatio) * 640.0
        }
        return closedD * (1.0 - mechanismsUnlockedRatio) + openD * mechanismsUnlockedRatio
    }

    func waterDoorDistance(at pos: Vec2, mechanismsUnlockedRatio: Double) -> Double {
        let openD = sample(field: waterOpenDoorDist, pos: pos)
        if mechanismsUnlockedRatio >= 0.999 { return openD }
        let closedD = sample(field: waterClosedDoorDist, pos: pos)
        if closedD >= Self.unreachableCost * 28.0 {
            return openD * 1.35 + (1.0 - mechanismsUnlockedRatio) * 640.0
        }
        return closedD * (1.0 - mechanismsUnlockedRatio) + openD * mechanismsUnlockedRatio
    }

    func greenDistance(index: Int, at pos: Vec2) -> Double {
        guard index >= 0 && index < greenGemDists.count else { return 0 }
        return sample(field: greenGemDists[index], pos: pos)
    }

    func leverDistance(index: Int, firePos: Vec2, waterPos: Vec2) -> Double {
        guard index >= 0 && index < leverFireDists.count else { return 0 }
        let df = sample(field: leverFireDists[index], pos: firePos)
        let dw = sample(field: leverWaterDists[index], pos: waterPos)
        return min(df, dw)
    }

    func buttonDistance(index: Int, firePos: Vec2, waterPos: Vec2) -> Double {
        guard index >= 0 && index < buttonFireDists.count else { return 0 }
        let df = sample(field: buttonFireDists[index], pos: firePos)
        let dw = sample(field: buttonWaterDists[index], pos: waterPos)
        return min(df, dw)
    }

    private func sample(field: [Double], pos: Vec2) -> Double {
        let col = min(TempleConstants.gridCols - 1, max(0, Int(pos.x / TempleConstants.tileSize)))
        let row = min(TempleConstants.gridRows - 1, max(0, Int(pos.y / TempleConstants.tileSize)))
        let cellCenter = Vec2(
            (Double(col) + 0.5) * TempleConstants.tileSize,
            (Double(row) + 0.5) * TempleConstants.tileSize
        )
        let base = field[row * TempleConstants.gridCols + col]
        return base * TempleConstants.tileSize + pos.distance(to: cellCenter) * 0.25
    }

    private static func detectThreeTileStepLedges(in level: TempleLevelSpec) -> [Vec2] {
        guard !level.crates.isEmpty else { return [] }
        let cols = TempleConstants.gridCols
        let rows = TempleConstants.gridRows
        let ts = TempleConstants.tileSize
        var targets: [Vec2] = []

        for r in 0..<(rows - 5) {
            for c in 2..<(cols - 2) {
                guard level.tile(col: c, row: r) == .stone,
                      level.tile(col: c, row: r + 1) == .empty,
                      level.tile(col: c, row: r + 2) == .empty,
                      level.tile(col: c, row: r + 3) == .empty else {
                    continue
                }
                let floorY = Double(r + 1) * ts
                if level.tile(col: c - 1, row: r + 1) == .stone
                    && level.tile(col: c - 1, row: r + 2) == .stone
                    && level.tile(col: c - 1, row: r + 3) == .stone
                    && level.tile(col: c - 1, row: r + 4) == .empty {
                    targets.append(Vec2(Double(c) * ts + TempleConstants.crateSize * 0.5 + 2.0, floorY))
                }
                if level.tile(col: c + 1, row: r + 1) == .stone
                    && level.tile(col: c + 1, row: r + 2) == .stone
                    && level.tile(col: c + 1, row: r + 3) == .stone
                    && level.tile(col: c + 1, row: r + 4) == .empty {
                    targets.append(Vec2(Double(c + 1) * ts - TempleConstants.crateSize * 0.5 - 2.0, floorY))
                }
            }
        }
        return targets
    }

    private static func computeBFSField(
        level: TempleLevelSpec,
        target: Vec2,
        element: CharacterElement?,
        assumeMechanismsUnlocked: Bool
    ) -> [Double] {
        let cols = TempleConstants.gridCols
        let rows = TempleConstants.gridRows
        let inf = Self.unreachableCost
        var dist = Array(repeating: inf, count: cols * rows)

        var platformBridge = Array(repeating: false, count: cols * rows)
        var closedGateBlocker = Array(repeating: false, count: cols * rows)
        var windLift = Array(repeating: false, count: cols * rows)

        for plat in level.platforms {
            let isAlwaysMoving = (plat.rule == .oscillateAlways)
            if assumeMechanismsUnlocked || isAlwaysMoving {
                let minX = min(plat.closedOrigin.x, plat.openOrigin.x)
                let maxX = max(plat.closedOrigin.x, plat.openOrigin.x) + plat.size.x
                let minY = min(plat.closedOrigin.y, plat.openOrigin.y)
                let maxY = max(plat.closedOrigin.y, plat.openOrigin.y) + plat.size.y + 48.0
                let c0 = max(0, Int(minX / 32.0))
                let c1 = min(cols - 1, Int(maxX / 32.0))
                let r0 = max(0, Int(minY / 32.0))
                let r1 = min(rows - 1, Int(maxY / 32.0))
                if c0 <= c1 && r0 <= r1 {
                    for r in r0...r1 {
                        for c in c0...c1 {
                            platformBridge[r * cols + c] = true
                        }
                    }
                }
            } else if plat.size.y >= 40.0 {
                let c0 = max(0, Int(plat.closedOrigin.x / 32.0))
                let c1 = min(cols - 1, Int((plat.closedOrigin.x + max(1.0, plat.size.x - 1.0)) / 32.0))
                let r0 = max(0, Int(plat.closedOrigin.y / 32.0))
                let r1 = min(rows - 1, Int((plat.closedOrigin.y + max(1.0, plat.size.y - 2.0)) / 32.0))
                if c0 <= c1 && r0 <= r1 {
                    for r in r0...r1 {
                        for c in c0...c1 {
                            closedGateBlocker[r * cols + c] = true
                        }
                    }
                }
            } else {
                let c0 = max(0, Int(plat.closedOrigin.x / 32.0))
                let c1 = min(cols - 1, Int((plat.closedOrigin.x + plat.size.x) / 32.0))
                let r0 = max(0, Int((plat.closedOrigin.y + plat.size.y) / 32.0))
                if c0 <= c1 && r0 < rows {
                    for c in c0...c1 {
                        platformBridge[r0 * cols + c] = true
                    }
                }
            }
        }

        for wz in level.windZones where wz.acceleration.y > 400.0 {
            if assumeMechanismsUnlocked || wz.controlledByTriggerIDs.isEmpty {
                let c0 = max(0, Int(wz.rect.minX / 32.0))
                let c1 = min(cols - 1, Int(wz.rect.maxX / 32.0))
                let r0 = max(0, Int(wz.rect.minY / 32.0))
                let r1 = min(rows - 1, Int((wz.rect.maxY + 48.0) / 32.0))
                if c0 <= c1 && r0 <= r1 {
                    for r in r0...r1 {
                        for c in c0...c1 {
                            windLift[r * cols + c] = true
                        }
                    }
                }
            }
        }

        let maxJumpTiles = level.crates.isEmpty ? 2 : 3

        func isStandableTile(_ t: TileKind) -> Bool {
            switch t {
            case .stone, .oneWayPlatform,
                 .slopeUpRight, .slopeUpLeft,
                 .halfSlopeUpRightLow, .halfSlopeUpRightHigh,
                 .halfSlopeUpLeftLow, .halfSlopeUpLeftHigh:
                return true
            case .firePool:
                return element == .fireboy
            case .waterPool:
                return element == .watergirl
            default:
                return false
            }
        }

        func hasSupportForAscending(atCol c: Int, row r: Int) -> Bool {
            if windLift[r * cols + c] || platformBridge[r * cols + c] { return true }
            if isStandableTile(level.tile(col: c, row: r)) { return true }
            for k in 1...maxJumpTiles {
                let sr = r - k
                if sr < 0 { break }
                if platformBridge[sr * cols + c] || windLift[sr * cols + c] { return true }
                if isStandableTile(level.tile(col: c, row: sr)) { return true }
                if c > 0 && isStandableTile(level.tile(col: c - 1, row: sr)) { return true }
                if c + 1 < cols && isStandableTile(level.tile(col: c + 1, row: sr)) { return true }
            }
            return false
        }

        func isPassable(col: Int, row: Int) -> Bool {
            guard col >= 0, col < cols, row >= 0, row < rows else { return false }
            let idx = row * cols + col
            if closedGateBlocker[idx] { return false }
            let t = level.tile(col: col, row: row)
            if t == .stone || t == .ceilingBevelLeft || t == .ceilingBevelRight {
                return platformBridge[idx]
            }
            if t == .greenGooPool { return platformBridge[idx] }
            if element == .fireboy && t == .waterPool { return platformBridge[idx] }
            if element == .watergirl && t == .firePool { return platformBridge[idx] }
            return true
        }

        let startCol = min(cols - 1, max(0, Int(target.x / 32.0)))
        let startRow = min(rows - 1, max(0, Int(target.y / 32.0)))
        var queue: [(Int, Int)] = [(startCol, startRow)]
        dist[startRow * cols + startCol] = 0.0
        var head = 0

        let dirs = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)]
        while head < queue.count {
            let (c, r) = queue[head]
            head += 1
            let d = dist[r * cols + c]
            for (dc, dr) in dirs {
                let nc = c + dc
                let nr = r + dr
                guard isPassable(col: nc, row: nr) else { continue }
                if r > nr && !hasSupportForAscending(atCol: nc, row: nr) {
                    continue
                }
                if r == nr && dc != 0 && !hasSupportForAscending(atCol: nc, row: nr) && nr > 1 {
                    let below1 = level.tile(col: nc, row: nr - 1)
                    let below2 = level.tile(col: nc, row: max(0, nr - 2))
                    if below1 == .empty && below2 == .empty
                        && !platformBridge[(nr - 1) * cols + nc]
                        && !windLift[nr * cols + nc] {
                        let ndAir = d + 2.6
                        if ndAir < dist[nr * cols + nc] {
                            dist[nr * cols + nc] = ndAir
                            queue.append((nc, nr))
                        }
                        continue
                    }
                }
                let stepCost = (dc != 0 && dr != 0) ? 1.42 : 1.0
                let nd = d + stepCost
                if nd < dist[nr * cols + nc] {
                    dist[nr * cols + nc] = nd
                    queue.append((nc, nr))
                }
            }
        }
        return dist
    }
}

public enum TempleAutoSolver {
    /// Zero-copy parent-linked action step stored in a contiguous arena during beam search.
    private struct ActionArenaNode {
        let parentIndex: Int
        let input: PlayerInputBits
        let macroTicks: Int
    }

    private struct BeamCandidate {
        var snapshot: TempleWorldSnapshot
        var actionNodeIndex: Int
        var score: Double
        var bucketHash: UInt64
        var nicheHash: UInt64
    }

    /// Runs built-in `demoClearScript` first if it completes cleanly; otherwise runs the Multi-Pass Geodesic
    /// Cooperative Beam Solver directly on the 120Hz physics engine to synthesize a verified clear script.
    public static func solveOrRunDemo(
        level: TempleLevelSpec,
        beamWidth: Int = 88,
        maxSearchDepth: Int = 260,
        macroTicks: Int = 16
    ) -> (result: SimulationRunResult, segments: [ReplaySegment]) {
        if !level.demoClearScript.isEmpty {
            let demoRes = TempleWorld.runSimulation(level: level, segments: level.demoClearScript)
            if demoRes.status == .completed {
                return (demoRes, level.demoClearScript)
            }
        }

        // Pass 1: Agile cooperative macro stride (>=14 ticks preserves full 84.2u jump arc; 10.0s Debug-safe budget)
        let primaryMacro = max(14, macroTicks)
        if let solvedSegments = searchCooperativeClear(
            level: level,
            beamWidth: max(beamWidth, 88),
            maxSearchDepth: max(maxSearchDepth, 260),
            macroTicks: primaryMacro,
            maxWallSeconds: 10.0
        ) {
            let res = TempleWorld.runSimulation(level: level, segments: solvedSegments)
            if res.status == .completed {
                return (res, solvedSegments)
            }
        }

        // Pass 2: Extended stride (26 ticks) for wide elemental basins, shuttle rides & crate pushes (12.0s budget)
        if let solvedWide = searchCooperativeClear(
            level: level,
            beamWidth: max(beamWidth + 28, 112),
            maxSearchDepth: max(maxSearchDepth, 280),
            macroTicks: 26,
            maxWallSeconds: 12.0
        ) {
            let res = TempleWorld.runSimulation(level: level, segments: solvedWide)
            if res.status == .completed {
                return (res, solvedWide)
            }
        }

        let fallback = TempleWorld.runSimulation(level: level, segments: level.demoClearScript)
        return (fallback, level.demoClearScript)
    }

    public static func searchCooperativeClear(
        level: TempleLevelSpec,
        beamWidth: Int = 88,
        maxSearchDepth: Int = 260,
        macroTicks: Int = 16,
        maxWallSeconds: Double = 10.0
    ) -> [ReplaySegment]? {
        let safeMacroTicks = max(14, macroTicks)
        let wallDeadline = CFAbsoluteTimeGetCurrent() + maxWallSeconds
        let scratchWorld = TempleWorld(level: level)
        let field = ChamberGeodesicField(level: level)
        let startSnap = scratchWorld.captureSnapshot()

        let fullPalette: [PlayerInputBits] = [
            [.fireRight],
            [.fireLeft],
            [.fireRight, .fireJump],
            [.fireLeft, .fireJump],
            [.fireJump],
            [.waterRight],
            [.waterLeft],
            [.waterRight, .waterJump],
            [.waterLeft, .waterJump],
            [.waterJump],
            [.fireRight, .waterRight],
            [.fireLeft, .waterLeft],
            [.fireRight, .waterLeft],
            [.fireLeft, .waterRight],
            [.fireRight, .fireJump, .waterRight, .waterJump],
            [.fireLeft, .fireJump, .waterLeft, .waterJump],
            [.fireRight, .fireJump, .waterRight],
            [.fireRight, .waterRight, .waterJump],
            [.fireLeft, .fireJump, .waterLeft],
            [.fireLeft, .waterLeft, .waterJump],
            [.fireRight, .fireJump, .waterLeft],
            [.fireLeft, .waterRight, .waterJump],
            []
        ]
        let waterOnlyFocusPalette: [PlayerInputBits] = [
            [.waterRight], [.waterLeft], [.waterRight, .waterJump], [.waterLeft, .waterJump],
            [.waterJump], [], [.fireLeft], [.fireRight]
        ]
        let fireOnlyFocusPalette: [PlayerInputBits] = [
            [.fireRight], [.fireLeft], [.fireRight, .fireJump], [.fireLeft, .fireJump],
            [.fireJump], [], [.waterLeft], [.waterRight]
        ]

        var actionArena: [ActionArenaNode] = []
        actionArena.reserveCapacity(min(maxSearchDepth * beamWidth * 4, 120_000))

        var beam: [BeamCandidate] = [
            BeamCandidate(
                snapshot: startSnap,
                actionNodeIndex: -1,
                score: evaluateHeuristic(world: scratchWorld, field: field),
                bucketHash: quantizeState(world: scratchWorld),
                nicheHash: computeNicheKey(world: scratchWorld)
            )
        ]
        var globalBestVisited: [UInt64: Double] = [beam[0].bucketHash: beam[0].score]
        var bestOverallCandidate = beam[0]
        var stagnantSteps = 0

        for _ in 0..<maxSearchDepth {
            if CFAbsoluteTimeGetCurrent() >= wallDeadline { break }
            // Reset scratchWorld once per depth layer to flush private(set) `recordedSegments` in O(1)
            scratchWorld.reset()

            var nextPool: [BeamCandidate] = []
            nextPool.reserveCapacity(beam.count * fullPalette.count)

            for cand in beam {
                let palette: [PlayerInputBits]
                if cand.snapshot.fireboy.atMatchingDoor && !cand.snapshot.watergirl.atMatchingDoor {
                    palette = waterOnlyFocusPalette
                } else if cand.snapshot.watergirl.atMatchingDoor && !cand.snapshot.fireboy.atMatchingDoor {
                    palette = fireOnlyFocusPalette
                } else {
                    palette = fullPalette
                }

                for input in palette {
                    scratchWorld.restoreSnapshot(cand.snapshot)
                    var died = false
                    var ticksUsed = 0

                    for t in 0..<safeMacroTicks {
                        var stepInput = input
                        if t >= safeMacroTicks - 2 {
                            stepInput.remove([.fireJump, .waterJump])
                        }
                        scratchWorld.step(input: stepInput)
                        ticksUsed += 1
                        if scratchWorld.status == .dying
                            || scratchWorld.status == .failed
                            || !scratchWorld.fireboy.isAlive
                            || !scratchWorld.watergirl.isAlive {
                            died = true
                            break
                        }
                        if scratchWorld.status == .completed {
                            return materializeClearSegments(
                                arena: actionArena,
                                parentIndex: cand.actionNodeIndex,
                                lastInput: input,
                                lastMacroTicks: ticksUsed,
                                trailingIdleTicks: 0
                            )
                        }
                        if scratchWorld.status == .doorOpening {
                            break
                        }
                    }

                    if died { continue }

                    if scratchWorld.status == .doorOpening {
                        var holdTicks = 0
                        while scratchWorld.status == .doorOpening && holdTicks < 96 {
                            scratchWorld.step(input: [])
                            holdTicks += 1
                        }
                        if scratchWorld.status == .completed {
                            return materializeClearSegments(
                                arena: actionArena,
                                parentIndex: cand.actionNodeIndex,
                                lastInput: input,
                                lastMacroTicks: ticksUsed,
                                trailingIdleTicks: holdTicks + 12
                            )
                        }
                    }

                    let score = evaluateHeuristic(world: scratchWorld, field: field)
                    let hash = quantizeState(world: scratchWorld)
                    if let prevBest = globalBestVisited[hash], prevBest >= score + 0.5 {
                        continue
                    }
                    globalBestVisited[hash] = score

                    let newNodeIdx = actionArena.count
                    actionArena.append(
                        ActionArenaNode(
                            parentIndex: cand.actionNodeIndex,
                            input: input,
                            macroTicks: ticksUsed
                        )
                    )
                    nextPool.append(
                        BeamCandidate(
                            snapshot: scratchWorld.captureSnapshot(),
                            actionNodeIndex: newNodeIdx,
                            score: score,
                            bucketHash: hash,
                            nicheHash: computeNicheKey(world: scratchWorld)
                        )
                    )
                }
            }

            if nextPool.isEmpty { break }
            nextPool.sort { $0.score > $1.score }

            var nextBeam: [BeamCandidate] = []
            nextBeam.reserveCapacity(beamWidth)
            var seenFineInLayer = Set<UInt64>()
            var nicheCounts: [UInt64: Int] = [:]
            var overflowCandidates: [BeamCandidate] = []

            for item in nextPool {
                guard seenFineInLayer.insert(item.bucketHash).inserted else { continue }
                let count = nicheCounts[item.nicheHash, default: 0]
                if count < 4 {
                    nicheCounts[item.nicheHash] = count + 1
                    nextBeam.append(item)
                    if nextBeam.count >= beamWidth { break }
                } else {
                    overflowCandidates.append(item)
                }
            }
            if nextBeam.count < beamWidth {
                for item in overflowCandidates {
                    nextBeam.append(item)
                    if nextBeam.count >= beamWidth { break }
                }
            }

            if let top = nextBeam.first {
                if top.score > bestOverallCandidate.score + 5.0 {
                    bestOverallCandidate = top
                    stagnantSteps = 0
                } else {
                    stagnantSteps += 1
                }
            }
            if stagnantSteps >= 28 {
                beam = [bestOverallCandidate]
                globalBestVisited.removeAll(keepingCapacity: true)
                stagnantSteps = 0
            } else {
                beam = nextBeam
            }
        }

        return nil
    }

    private static func materializeClearSegments(
        arena: [ActionArenaNode],
        parentIndex: Int,
        lastInput: PlayerInputBits,
        lastMacroTicks: Int,
        trailingIdleTicks: Int
    ) -> [ReplaySegment] {
        var chain: [(PlayerInputBits, Int)] = []
        var cursor = parentIndex
        while cursor >= 0 && cursor < arena.count {
            let node = arena[cursor]
            chain.append((node.input, node.macroTicks))
            cursor = node.parentIndex
        }
        chain.reverse()
        chain.append((lastInput, lastMacroTicks))

        var segments: [ReplaySegment] = []
        segments.reserveCapacity(chain.count * 2 + 1)
        for (inp, ticks) in chain {
            appendMacro(&segments, input: inp, macroTicks: ticks)
        }
        if trailingIdleTicks > 0 {
            segments.append(ReplaySegment(input: [], durationTicks: trailingIdleTicks))
        }
        return coalesceSegments(segments)
    }

    private static func coalesceSegments(_ raw: [ReplaySegment]) -> [ReplaySegment] {
        var out: [ReplaySegment] = []
        out.reserveCapacity(raw.count)
        for seg in raw where seg.durationTicks > 0 {
            if let last = out.last, last.inputRawValue == seg.inputRawValue {
                out[out.count - 1].durationTicks += seg.durationTicks
            } else {
                out.append(seg)
            }
        }
        return out
    }

    private static func appendMacro(_ segments: inout [ReplaySegment], input: PlayerInputBits, macroTicks: Int) {
        guard macroTicks > 0 else { return }
        if !input.contains(.fireJump) && !input.contains(.waterJump) {
            segments.append(ReplaySegment(input: input, durationTicks: macroTicks))
            return
        }
        let holdTicks = max(1, macroTicks - 2)
        let releaseTicks = macroTicks - holdTicks
        segments.append(ReplaySegment(input: input, durationTicks: holdTicks))
        if releaseTicks > 0 {
            var released = input
            released.remove([.fireJump, .waterJump])
            segments.append(ReplaySegment(input: released, durationTicks: releaseTicks))
        }
    }

    private static func computeNicheKey(world: TempleWorld) -> UInt64 {
        var h: UInt64 = 1469598103934665603
        func mix(_ v: UInt64) {
            h ^= v
            h &*= 1099511628211
        }
        mix(UInt64(max(0, Int(world.fireboy.position.y / 96.0))))
        mix(UInt64(max(0, Int(world.watergirl.position.y / 96.0))))
        for lv in world.levers { mix(lv.isOn ? 1 : 0) }
        for bt in world.buttons { mix(bt.isPressed ? 1 : 0) }
        mix(world.fireboy.ridingPlatformID != nil ? 1 : 0)
        mix(world.watergirl.ridingPlatformID != nil ? 1 : 0)
        for cr in world.crates {
            mix(UInt64(max(0, Int(cr.position.x / 16.0))))
            mix(UInt64(max(0, Int(cr.position.y / 32.0))))
        }
        for gm in world.gems where gm.spec.kind == .greenEmerald {
            mix(gm.isCollected ? 1 : 0)
        }
        return h
    }

    private static func quantizeState(world: TempleWorld) -> UInt64 {
        var h: UInt64 = 1469598103934665603
        func mix(_ v: UInt64) {
            h ^= v
            h &*= 1099511628211
        }
        let fCell = world.fireboy.isGrounded ? 10.0 : 14.0
        let wCell = world.watergirl.isGrounded ? 10.0 : 14.0
        mix(UInt64(max(0, Int(world.fireboy.position.x / fCell))))
        mix(UInt64(max(0, Int(world.fireboy.position.y / fCell))))
        mix(UInt64(max(0, Int(world.watergirl.position.x / wCell))))
        mix(UInt64(max(0, Int(world.watergirl.position.y / wCell))))
        for lv in world.levers {
            mix(lv.isOn ? 1 : 0)
        }
        for bt in world.buttons {
            mix(bt.isPressed ? 1 : 0)
        }
        for pl in world.platforms {
            mix(UInt64(max(0, Int(pl.origin.x / 10.0))))
            mix(UInt64(max(0, Int(pl.origin.y / 10.0))))
            let movingSign: UInt64 = (abs(pl.frameDelta.x) + abs(pl.frameDelta.y) < 0.01)
                ? 0
                : ((pl.frameDelta.x + pl.frameDelta.y > 0) ? 1 : 2)
            mix(movingSign)
        }
        for cr in world.crates {
            mix(UInt64(max(0, Int(cr.position.x / 4.0))))
            mix(UInt64(max(0, Int(cr.position.y / 10.0))))
        }
        for gm in world.gems where gm.spec.kind == .greenEmerald {
            mix(gm.isCollected ? 1 : 0)
        }
        return h
    }

    private static func evaluateHeuristic(world: TempleWorld, field: ChamberGeodesicField) -> Double {
        var score: Double = 0.0
        score += Double(world.collectedGreenGems) * 5200.0
        score += Double(world.collectedFireGems + world.collectedWaterGems) * 300.0

        var totalControlled = 0
        var activeControlled = 0
        for pl in world.platforms where pl.spec.rule != .oscillateAlways {
            totalControlled += 1
            if pl.isActivated { activeControlled += 1 }
        }
        for wz in world.level.windZones where !wz.controlledByTriggerIDs.isEmpty {
            totalControlled += 1
            if CharacterPhysicsEngine.isWindZoneActive(wz, in: world) { activeControlled += 1 }
        }
        let unlockedRatio = totalControlled == 0 ? 1.0 : (Double(activeControlled) / Double(totalControlled))

        if !world.allRequiredGreenGemsCollected {
            var greenIdx = 0
            for g in world.gems where g.spec.kind == .greenEmerald {
                if !g.isCollected {
                    let df = field.greenDistance(index: greenIdx, at: world.fireboy.position)
                    let dw = field.greenDistance(index: greenIdx, at: world.watergirl.position)
                    score -= min(df, dw) * 2.4
                }
                greenIdx += 1
            }
        }

        let dfDoor = field.fireDoorDistance(at: world.fireboy.position, mechanismsUnlockedRatio: unlockedRatio)
        let dwDoor = field.waterDoorDistance(at: world.watergirl.position, mechanismsUnlockedRatio: unlockedRatio)
        score -= (dfDoor + dwDoor) * 1.85

        for (idx, lv) in world.levers.enumerated() {
            if lv.isOn != lv.spec.initiallyOn {
                score += 1950.0
            } else {
                let dGeodesic = field.leverDistance(
                    index: idx,
                    firePos: world.fireboy.position,
                    waterPos: world.watergirl.position
                )
                score -= min(dGeodesic, 2400.0) * 1.40
            }
        }

        if !world.crates.isEmpty {
            for crate in world.crates {
                var matchedButtonOnTier = false
                for btn in world.buttons where abs(btn.spec.basePosition.y - crate.position.y) <= 36.0 {
                    matchedButtonOnTier = true
                    let dx = abs(crate.position.x - btn.spec.basePosition.x)
                    if dx <= 16.0 {
                        score += 2250.0
                    } else {
                        score -= dx * 3.2
                        let dChar = min(
                            world.fireboy.position.distance(to: crate.position),
                            world.watergirl.position.distance(to: crate.position)
                        )
                        score -= min(dChar, 480.0) * 0.75
                    }
                }
                if !matchedButtonOnTier && !field.crateStepTargets.isEmpty {
                    var bestLedgeDx = Double.greatestFiniteMagnitude
                    for target in field.crateStepTargets where abs(target.y - crate.position.y) <= 36.0 {
                        bestLedgeDx = min(bestLedgeDx, abs(crate.position.x - target.x))
                    }
                    if bestLedgeDx < 900.0 {
                        if bestLedgeDx <= 12.0 {
                            score += 1450.0
                        } else {
                            score -= bestLedgeDx * 2.4
                        }
                    }
                }
            }
        }

        var heldButtonCount = 0
        for (idx, btn) in world.buttons.enumerated() {
            if btn.isPressed {
                heldButtonCount += 1
            } else if unlockedRatio < 1.0 && world.levers.isEmpty {
                let dBtn = field.buttonDistance(
                    index: idx,
                    firePos: world.fireboy.position,
                    waterPos: world.watergirl.position
                )
                score -= min(dBtn, 1600.0) * 0.45
            }
        }
        if heldButtonCount > 0 {
            score += 280.0
            if world.fireboy.ridingPlatformID != nil || world.watergirl.ridingPlatformID != nil {
                score += 620.0
            }
            let tierDiff = abs(world.fireboy.position.y - world.watergirl.position.y)
            if tierDiff >= 96.0 {
                score += min(420.0, tierDiff * 1.2)
            }
        }

        if world.fireboy.atMatchingDoor && world.allRequiredGreenGemsCollected {
            score += 1750.0
        }
        if world.watergirl.atMatchingDoor && world.allRequiredGreenGemsCollected {
            score += 1750.0
        }
        score -= Double(world.tickCount) * 0.03
        return score
    }
}
