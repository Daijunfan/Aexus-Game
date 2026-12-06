import Foundation

public final class TempleWorld: @unchecked Sendable {
    public let level: TempleLevelSpec
    public var tickCount: Int = 0
    public var elapsedSeconds: Double = 0.0
    public var status: WorldPlayStatus = .playing
    public var statusTimer: Double = 0.0

    public var fireboy: CharacterState
    public var watergirl: CharacterState
    public var levers: [LeverRuntimeState]
    public var buttons: [PushButtonRuntimeState]
    public var platforms: [MovingPlatformRuntimeState]
    public var crates: [PushBoxRuntimeState]
    public var gems: [GemRuntimeState]
    public var particles: [VisualParticle] = []

    public var fireDoorOpenProgress: Double = 0.0
    public var waterDoorOpenProgress: Double = 0.0

    // Audio events emitted during the latest tick(s), drained by App/Audio layer
    public var pendingAudioCues: [TempleAudioCue] = []

    // Replay recording & Ghost twin playback
    public private(set) var recordedSegments: [ReplaySegment] = []
    private var ghostSegments: [ReplaySegment] = []
    private var ghostWorld: TempleWorld?

    public init(level: TempleLevelSpec, ghostReplay: StoredGhostReplay? = nil) {
        self.level = level
        self.fireboy = CharacterState(element: .fireboy, spawn: level.fireSpawn, facingRight: true)
        self.watergirl = CharacterState(element: .watergirl, spawn: level.waterSpawn, facingRight: true)
        self.levers = level.levers.map { LeverRuntimeState(spec: $0) }
        self.buttons = level.buttons.map { PushButtonRuntimeState(spec: $0) }
        self.platforms = level.platforms.map { MovingPlatformRuntimeState(spec: $0) }
        self.crates = level.crates.map { PushBoxRuntimeState(spec: $0) }
        self.gems = level.gems.map { GemRuntimeState(spec: $0) }

        if let ghostReplay, ghostReplay.levelID == level.id, !ghostReplay.segments.isEmpty {
            self.ghostSegments = ghostReplay.segments
            self.ghostWorld = TempleWorld(level: level, ghostReplay: nil)
        }
    }

    public func reset(ghostReplay: StoredGhostReplay? = nil) {
        tickCount = 0
        elapsedSeconds = 0.0
        status = .playing
        statusTimer = 0.0
        fireboy = CharacterState(element: .fireboy, spawn: level.fireSpawn, facingRight: true)
        watergirl = CharacterState(element: .watergirl, spawn: level.waterSpawn, facingRight: true)
        levers = level.levers.map { LeverRuntimeState(spec: $0) }
        buttons = level.buttons.map { PushButtonRuntimeState(spec: $0) }
        platforms = level.platforms.map { MovingPlatformRuntimeState(spec: $0) }
        crates = level.crates.map { PushBoxRuntimeState(spec: $0) }
        gems = level.gems.map { GemRuntimeState(spec: $0) }
        particles.removeAll(keepingCapacity: true)
        fireDoorOpenProgress = 0.0
        waterDoorOpenProgress = 0.0
        pendingAudioCues.removeAll(keepingCapacity: true)
        recordedSegments.removeAll(keepingCapacity: true)

        if let ghostReplay, ghostReplay.levelID == level.id, !ghostReplay.segments.isEmpty {
            self.ghostSegments = ghostReplay.segments
            self.ghostWorld = TempleWorld(level: level, ghostReplay: nil)
        } else if !ghostSegments.isEmpty {
            self.ghostWorld = TempleWorld(level: level, ghostReplay: nil)
        } else {
            self.ghostWorld = nil
        }
    }

    public func emitCue(_ cue: TempleAudioCue) {
        pendingAudioCues.append(cue)
    }

    public func drainAudioCues() -> [TempleAudioCue] {
        guard !pendingAudioCues.isEmpty else { return [] }
        let out = pendingAudioCues
        pendingAudioCues.removeAll(keepingCapacity: true)
        return out
    }

    public var currentGhostFrame: GhostTwinFrame? {
        guard let gw = ghostWorld else { return nil }
        return GhostTwinFrame(
            firePosition: gw.fireboy.position,
            waterPosition: gw.watergirl.position,
            fireFacingRight: gw.fireboy.facingRight,
            waterFacingRight: gw.watergirl.facingRight
        )
    }

    public var collectedFireGems: Int {
        gems.filter { $0.isCollected && $0.spec.kind == .fireRed }.count
    }

    public var collectedWaterGems: Int {
        gems.filter { $0.isCollected && $0.spec.kind == .waterBlue }.count
    }

    public var collectedGreenGems: Int {
        gems.filter { $0.isCollected && $0.spec.kind == .greenEmerald }.count
    }

    public var totalCollectedGems: Int {
        gems.filter(\.isCollected).count
    }

    public var allRequiredGreenGemsCollected: Bool {
        let totalGreen = gems.filter { $0.spec.kind == .greenEmerald }.count
        guard totalGreen > 0 else { return true }
        return collectedGreenGems >= totalGreen
    }

    public var computedRank: LevelGradeRank {
        guard status == .completed else { return .none }
        let allGems = totalCollectedGems >= gems.count
        if allGems && elapsedSeconds <= level.parTimeA {
            return .rankA
        }
        if (allGems && elapsedSeconds <= level.parTimeB)
            || (totalCollectedGems >= max(0, gems.count - 1) && elapsedSeconds <= level.parTimeA) {
            return .rankB
        }
        return .rankC
    }

    /// Fixed 120Hz simulation step
    public func step(input: PlayerInputBits, dt: Double = TempleConstants.fixedDeltaTime) {
        fireboy.previousPosition = fireboy.position
        watergirl.previousPosition = watergirl.position
        for i in platforms.indices {
            platforms[i].previousOrigin = platforms[i].origin
        }
        for i in crates.indices {
            crates[i].previousPosition = crates[i].position
        }

        if status == .playing || status == .doorOpening {
            appendReplayTick(input)
            stepGhostTick()
        }

        switch status {
        case .completed, .failed:
            updateParticlesOnly(dt: dt)
            return

        case .dying:
            statusTimer += dt
            if !fireboy.isAlive { fireboy.deathAnimTimer += dt }
            if !watergirl.isAlive { watergirl.deathAnimTimer += dt }
            updateParticlesOnly(dt: dt)
            if statusTimer >= 0.55 {
                status = .failed
            }
            return

        case .doorOpening, .playing:
            tickCount += 1
            elapsedSeconds = Double(tickCount) * dt

            // 1. Update triggers & moving platforms (Track 2)
            MechanismAndCrateSystem.stepMechanismsAndPlatforms(world: self, dt: dt)

            // 2. Step both characters + slopes + wind + jump buffer/coyote (Track 1)
            CharacterPhysicsEngine.stepCharacters(world: self, input: input, dt: dt)

            // 3. Step rigid-body crates & character-crate pushing (Track 2)
            MechanismAndCrateSystem.stepCratesAndPushing(world: self, input: input, dt: dt)

            // 4. Evaluate gem pickups, hazard pools & exit doors (Track 1)
            CharacterPhysicsEngine.evaluateHazardsGemsAndDoors(world: self, dt: dt)

            // 5. Update ambient & event particles
            updateParticlesOnly(dt: dt)
        }
    }

    private func appendReplayTick(_ input: PlayerInputBits) {
        if let last = recordedSegments.last, last.inputRawValue == input.rawValue {
            recordedSegments[recordedSegments.count - 1].durationTicks += 1
        } else {
            recordedSegments.append(ReplaySegment(input: input, durationTicks: 1))
        }
    }

    private func stepGhostTick() {
        guard let gw = ghostWorld, gw.status == .playing || gw.status == .doorOpening else { return }
        let input = Self.inputAtTick(tickCount, in: ghostSegments)
        gw.step(input: input)
    }

    public static func inputAtTick(_ tick: Int, in segments: [ReplaySegment]) -> PlayerInputBits {
        var cursor = 0
        for seg in segments {
            if tick < cursor + seg.durationTicks {
                return seg.input
            }
            cursor += seg.durationTicks
        }
        return []
    }

    private func updateParticlesOnly(dt: Double) {
        for i in gems.indices where gems[i].isCollected && gems[i].collectAnimProgress < 1.0 {
            gems[i].collectAnimProgress = min(1.0, gems[i].collectAnimProgress + dt * 3.2)
        }
        var writeIdx = 0
        for readIdx in 0..<particles.count {
            var p = particles[readIdx]
            p.age += dt
            if p.age < p.lifetime {
                p.position = p.position + p.velocity * dt
                particles[writeIdx] = p
                writeIdx += 1
            }
        }
        if writeIdx < particles.count {
            particles.removeSubrange(writeIdx..<particles.count)
        }
    }

    public static func runSimulation(
        level: TempleLevelSpec,
        segments: [ReplaySegment],
        maxTicks: Int = 120 * 120
    ) -> SimulationRunResult {
        let world = TempleWorld(level: level)
        let totalScriptTicks = segments.reduce(0) { $0 + max(0, $1.durationTicks) }
        let limit = min(maxTicks, max(totalScriptTicks + 180, 240))
        for t in 0..<limit {
            let input = inputAtTick(t, in: segments)
            world.step(input: input)
            if world.status == .completed || world.status == .failed {
                break
            }
        }
        return SimulationRunResult(
            levelID: level.id,
            title: level.title,
            status: world.status,
            ticksExecuted: world.tickCount,
            elapsedSeconds: world.elapsedSeconds,
            fireGemsCollected: world.collectedFireGems,
            waterGemsCollected: world.collectedWaterGems,
            greenGemsCollected: world.collectedGreenGems,
            totalGems: world.gems.count,
            rank: world.computedRank,
            fireFinalPosition: world.fireboy.position,
            waterFinalPosition: world.watergirl.position,
            deathCause: world.fireboy.deathCause ?? world.watergirl.deathCause
        )
    }
}
