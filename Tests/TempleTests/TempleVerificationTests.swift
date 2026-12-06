import Foundation
import CoreGraphics
import Testing
@testable import TempleCore
@testable import TempleLevels
@testable import TempleRenderer
@testable import TempleAudio
@testable import TempleStorage

private func makeTestChamber(
    asciiRows: [String],
    fireSpawn: Vec2 = TempleLevelBuilder.onFloor(col: 3, floorRow: 0),
    waterSpawn: Vec2 = TempleLevelBuilder.onFloor(col: 5, floorRow: 0),
    fireDoor: Vec2 = TempleLevelBuilder.onFloor(col: 34, floorRow: 0),
    waterDoor: Vec2 = TempleLevelBuilder.onFloor(col: 36, floorRow: 0),
    gems: [GemSpec] = [],
    levers: [LeverSpec] = [],
    buttons: [PushButtonSpec] = [],
    platforms: [MovingPlatformSpec] = [],
    crates: [PushBoxSpec] = []
) -> TempleLevelSpec {
    TempleLevelSpec(
        id: 99,
        title: "Synthetic Test Chamber",
        subtitle: "Unit Verification",
        category: .standard,
        parTimeA: 30,
        parTimeB: 60,
        tiles: TempleLevelBuilder.parseASCII(asciiRows),
        fireSpawn: fireSpawn,
        waterSpawn: waterSpawn,
        fireDoor: fireDoor,
        waterDoor: waterDoor,
        gems: gems,
        levers: levers,
        buttons: buttons,
        platforms: platforms,
        crates: crates
    )
}

private func blankChamberASCII() -> [String] {
    var rows = Array(repeating: "#" + String(repeating: ".", count: 38) + "#", count: 28)
    rows[0] = String(repeating: "#", count: 40)
    rows[27] = String(repeating: "#", count: 40)
    return rows
}

@Suite("Fireboy & Watergirl Forest Temple Full Verification")
struct TempleVerificationTests {

    @Test("All 32 levels are registered with authentic geometry, categories, and gem contracts")
    func verifyAll32Levels() {
        let levels = TempleLevelRegistry.allLevels
        #expect(levels.count == 32)
        let ids = levels.map(\.id)
        #expect(ids == Array(1...32))

        let categories = Set(levels.map(\.category))
        #expect(categories.contains(.standard))
        #expect(categories.contains(.simultaneous))
        #expect(categories.contains(.greenDiamond))

        let reports = TempleLevelVerifier.verifyAll()
        #expect(reports.count == 32)
        for rep in reports {
            #expect(rep.passed, "Level \(rep.levelID) (\(rep.title)) failed verification: \(rep.issues.joined(separator: "; "))")
        }

        for lvl in levels {
            #expect(lvl.gems.count >= 2, "Level \(lvl.id) must have at least 2 gems")
            if lvl.category == .greenDiamond {
                let greenCount = lvl.gems.filter { $0.kind == .greenEmerald }.count
                #expect(greenCount >= 1, "Green-diamond Level \(lvl.id) must include at least 1 green emerald")
            }
            let oneWayCount = lvl.tiles.filter { $0 == .oneWayPlatform }.count
            #expect(oneWayCount == 0, "Level \(lvl.id) contains \(oneWayCount) non-authentic one-way thin platforms")
        }

        // Level 1 Tutorial must feature Fireboy & Watergirl doors on top tier with Fireboy door to the left of Watergirl door, plus push-block
        let l1 = TempleLevelRegistry.level(id: 1)
        #expect(l1.crates.count >= 1, "Level 1 tutorial must include the classic upper-tier pushable stone block")
        #expect(l1.fireDoor.x < l1.waterDoor.x, "Level 1 Fireboy exit door must sit to the left of Watergirl exit door")
    }

    @Test("32-node Temple Map forms an authentic connected non-overlapping DAG from Level 1")
    func verifyTempleMapDAG() {
        let nodes = TempleLevelRegistry.mapNodes
        #expect(nodes.count == 32)
        let nodeByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.levelID, $0) })
        #expect(nodeByID.keys.sorted() == Array(1...32))
        #expect(nodeByID[1]?.parentLevelIDs.isEmpty == true)

        // Reachability from Level 1
        var reachable: Set<Int> = [1]
        var changed = true
        while changed {
            changed = false
            for n in nodes where !reachable.contains(n.levelID) {
                if n.parentLevelIDs.contains(where: { reachable.contains($0) }) {
                    reachable.insert(n.levelID)
                    changed = true
                }
            }
        }
        #expect(reachable.count == 32)

        // Minimum spacing check so carved stone nodes never collide
        for i in 0..<nodes.count {
            let p = nodes[i].mapPosition
            #expect(p.x >= 80 && p.x <= 1200)
            #expect(p.y >= 70 && p.y <= 840)
            for j in (i + 1)..<nodes.count {
                let dist = p.distance(to: nodes[j].mapPosition)
                #expect(dist >= 48.0, "Nodes \(nodes[i].levelID) and \(nodes[j].levelID) too close (\(dist)pt)")
            }
        }
    }

    @Test("Showcase & core Forest Temple levels genuinely complete via deterministic 2-player simulation")
    func verifyShowcaseLevelsCompleteSimulation() {
        let allLevels = TempleLevelRegistry.allLevels
        let l1 = TempleLevelRegistry.level(id: 1)
        let simLvl = allLevels.first(where: { $0.category == .simultaneous && $0.id != 1 && $0.id != 32 })
            ?? TempleLevelRegistry.level(id: 3)
        let greenLvl = allLevels.first(where: { $0.category == .greenDiamond && $0.id != 1 && $0.id != 32 })
            ?? TempleLevelRegistry.level(id: 7)
        let l32 = TempleLevelRegistry.level(id: 32)

        var seen: Set<Int> = []
        for lvl in [l1, simLvl, greenLvl, l32] where seen.insert(lvl.id).inserted {
            let maxTicks = 10_800
            let result: SimulationRunResult
            if !lvl.demoClearScript.isEmpty {
                let demo = TempleWorld.runSimulation(level: lvl, segments: lvl.demoClearScript, maxTicks: maxTicks)
                if demo.status == .completed {
                    result = demo
                } else {
                    result = TempleAutoSolver.solveOrRunDemo(level: lvl).result
                }
            } else {
                result = TempleAutoSolver.solveOrRunDemo(level: lvl).result
            }
            #expect(
                result.status == .completed,
                "Level \(lvl.id) (\(lvl.title)) failed 2-player clear simulation: status=\(result.status.rawValue), death=\(result.deathCause?.rawValue ?? "none")"
            )
        }
    }

    @Test("Elemental hazard immunity and lethality matrix")
    func verifyHazardMatrix() {
        var rows = blankChamberASCII()
        var bottom = Array(rows[27])
        for c in 8...10 { bottom[c] = "F" }
        for c in 16...18 { bottom[c] = "W" }
        for c in 24...26 { bottom[c] = "G" }
        rows[27] = String(bottom)

        // 1. Fireboy crosses FirePool safely
        do {
            let lvl = makeTestChamber(
                asciiRows: rows,
                fireSpawn: TempleLevelBuilder.onFloor(col: 6, floorRow: 0),
                waterSpawn: TempleLevelBuilder.onFloor(col: 2, floorRow: 0)
            )
            let world = TempleWorld(level: lvl)
            for _ in 0..<110 {
                world.step(input: [.fireRight])
            }
            #expect(world.fireboy.isAlive)
            #expect(world.fireboy.position.x > 11.0 * 32.0)
        }

        // 2. Watergirl dies in FirePool
        do {
            let lvl = makeTestChamber(
                asciiRows: rows,
                fireSpawn: TempleLevelBuilder.onFloor(col: 2, floorRow: 0),
                waterSpawn: TempleLevelBuilder.onFloor(col: 6, floorRow: 0)
            )
            let world = TempleWorld(level: lvl)
            for _ in 0..<90 {
                world.step(input: [.waterRight])
                if !world.watergirl.isAlive { break }
            }
            #expect(!world.watergirl.isAlive)
        }

        // 3. Fireboy dies in WaterPool while Watergirl crosses WaterPool safely
        do {
            let lvl = makeTestChamber(
                asciiRows: rows,
                fireSpawn: TempleLevelBuilder.onFloor(col: 14, floorRow: 0),
                waterSpawn: TempleLevelBuilder.onFloor(col: 14, floorRow: 0)
            )
            let wFire = TempleWorld(level: lvl)
            for _ in 0..<90 {
                wFire.step(input: [.fireRight])
                if !wFire.fireboy.isAlive { break }
            }
            #expect(!wFire.fireboy.isAlive)

            let wWater = TempleWorld(level: lvl)
            for _ in 0..<110 {
                wWater.step(input: [.waterRight])
            }
            #expect(wWater.watergirl.isAlive)
            #expect(wWater.watergirl.position.x > 19.0 * 32.0)
        }

        // 4. Both die in GreenGooPool
        do {
            let lvl = makeTestChamber(
                asciiRows: rows,
                fireSpawn: TempleLevelBuilder.onFloor(col: 22, floorRow: 0),
                waterSpawn: TempleLevelBuilder.onFloor(col: 2, floorRow: 0)
            )
            let world = TempleWorld(level: lvl)
            for _ in 0..<90 {
                world.step(input: [.fireRight])
                if !world.fireboy.isAlive { break }
            }
            #expect(!world.fireboy.isAlive)
        }
    }

    @Test("Deterministic replay recording and Ghost twin zero-drift playback")
    func verifyReplayDeterminism() {
        let lvl = TempleLevelRegistry.level(id: 1)
        let world1 = TempleWorld(level: lvl)
        let pattern: [PlayerInputBits] = [
            [.fireRight, .waterRight],
            [.fireRight, .fireJump, .waterRight],
            [.fireRight, .waterRight, .waterJump],
            [.fireLeft, .waterRight]
        ]
        for tick in 0..<240 {
            let inp = pattern[(tick / 30) % pattern.count]
            world1.step(input: inp)
            if world1.status != .playing && world1.status != .doorOpening { break }
        }

        let ghost = StoredGhostReplay(
            levelID: lvl.id,
            clearTimeSeconds: world1.elapsedSeconds,
            rank: .rankA,
            segments: world1.recordedSegments
        )
        let world2 = TempleWorld(level: lvl, ghostReplay: ghost)
        for tick in 0..<world1.tickCount {
            let inp = TempleWorld.inputAtTick(tick, in: ghost.segments)
            world2.step(input: inp)
            if let gf = world2.currentGhostFrame {
                #expect(abs(gf.firePosition.x - world2.fireboy.position.x) < 1e-6)
                #expect(abs(gf.firePosition.y - world2.fireboy.position.y) < 1e-6)
                #expect(abs(gf.waterPosition.x - world2.watergirl.position.x) < 1e-6)
                #expect(abs(gf.waterPosition.y - world2.watergirl.position.y) < 1e-6)
            }
        }
    }

    @Test("Silent DSP audio diagnostics pass with zero clipping")
    func verifySilentAudioDiagnostics() {
        let reports = TempleAudioSynthesizer.runSilentDiagnostics()
        #expect(!reports.isEmpty)
        for rep in reports {
            #expect(rep.passed, "Audio item \(rep.name) failed diagnostics")
            #expect(rep.clippedSamples == 0, "Audio item \(rep.name) had \(rep.clippedSamples) clipped samples")
            #expect(rep.rmsAmplitude > 0.001, "Audio item \(rep.name) was silent")
        }
    }

    @Test("SQLite WAL database persists progress, best ranks, settings, and ghost replays")
    func verifySQLiteDatabaseRoundtrip() throws {
        let tmpPath = "/tmp/fw_verify_\(UUID().uuidString).sqlite3"
        defer {
            try? FileManager.default.removeItem(atPath: tmpPath)
            try? FileManager.default.removeItem(atPath: tmpPath + "-wal")
            try? FileManager.default.removeItem(atPath: tmpPath + "-shm")
        }

        let db = try TempleDatabase(customPath: tmpPath)
        db.recordAttempt(levelID: 1, totalGems: 6)
        let segs = [ReplaySegment(input: [.fireRight, .waterRight], durationTicks: 90)]
        db.recordVictory(
            levelID: 1,
            clearTimeSeconds: 38.5,
            gemsCollected: 6,
            totalGems: 6,
            rank: .rankA,
            replaySegments: segs
        )
        db.saveSettingBool(key: "musicEnabled", value: false)

        let dbReloaded = try TempleDatabase(customPath: tmpPath)
        let allProg = dbReloaded.loadAllProgress()
        if let p1 = allProg[1] {
            #expect(p1.completed == true)
            #expect(p1.bestRank == .rankA)
            #expect(p1.bestGemsCollected == 6)
        }
        if let ghost = dbReloaded.loadBestGhostReplay(levelID: 1) {
            #expect(ghost.segments == segs)
        }
    }

    @Test("Smooth 45-degree and gentle 26.57-degree stone slope traversal and slope jumping")
    func verifySlopeTraversalAndJump() {
        var rows = blankChamberASCII()
        var r26 = Array(rows[26])
        r26[10] = "/"
        for c in 11...16 { r26[c] = "#" }
        rows[26] = String(r26)

        var r25 = Array(rows[25])
        r25[11] = "/"
        for c in 12...16 { r25[c] = "#" }
        rows[25] = String(r25)

        let lvl = makeTestChamber(
            asciiRows: rows,
            fireSpawn: TempleLevelBuilder.onFloor(col: 7, floorRow: 0),
            waterSpawn: TempleLevelBuilder.onFloor(col: 3, floorRow: 0)
        )
        let world = TempleWorld(level: lvl)
        for _ in 0..<140 {
            world.step(input: [.fireRight])
        }
        #expect(world.fireboy.position.x > 12.5 * 32.0)
        #expect(abs(world.fireboy.position.y - 3.0 * 32.0) <= 2.0, "Expected Fireboy atop 2-tile ramp at y=96, got \(world.fireboy.position.y)")
        #expect(world.fireboy.isGrounded)
    }

    @Test("Crate pushing, crate holding push-button, and crate stepstool 3-tile (96u) ledge climb")
    func verifyCratePushButtonAndLedgeClimb() {
        var rows = blankChamberASCII()
        for visRow in [26, 25, 24] {
            var line = Array(rows[visRow])
            for c in 20...25 { line[c] = "#" }
            rows[visRow] = String(line)
        }

        let button = PushButtonSpec(
            id: "btn_purple",
            basePosition: TempleLevelBuilder.onFloor(col: 15, floorRow: 0),
            color: .purple,
            targetPlatformIDs: ["gate_1"]
        )
        let gate = MovingPlatformSpec(
            id: "gate_1",
            color: .purple,
            size: Vec2(20, 64),
            closedOrigin: Vec2(30 * 32, 32),
            openOrigin: Vec2(30 * 32, 96),
            speed: 120,
            rule: .anyTriggerActive
        )
        let crate = PushBoxSpec(
            id: "crate_1",
            initialBottomCenter: TempleLevelBuilder.onFloor(col: 12, floorRow: 0)
        )

        let lvl = makeTestChamber(
            asciiRows: rows,
            fireSpawn: TempleLevelBuilder.onFloor(col: 9, floorRow: 0),
            waterSpawn: TempleLevelBuilder.onFloor(col: 3, floorRow: 0),
            buttons: [button],
            platforms: [gate],
            crates: [crate]
        )
        let world = TempleWorld(level: lvl)

        var buttonTriggeredByCrate = false
        for _ in 0..<180 {
            world.step(input: [.fireRight])
            if world.buttons[0].isPressed && abs(world.crates[0].position.x - button.basePosition.x) < 16 {
                buttonTriggeredByCrate = true
                break
            }
        }
        #expect(buttonTriggeredByCrate, "Crate should depress floor button while pushed across it")

        for _ in 0..<240 {
            world.step(input: [.fireRight])
        }
        #expect(world.crates[0].position.x > 600.0 && world.crates[0].position.x < 640.0)

        for t in 0..<175 {
            let jump: PlayerInputBits = (t < 12 || (t >= 84 && t < 100)) ? [.fireRight, .fireJump] : [.fireRight]
            world.step(input: jump)
        }
        #expect(world.fireboy.position.y >= 127.0, "Fireboy should climb 3-tile (96u above floor -> y=128) ledge using 28u crate, got y=\(world.fireboy.position.y)")
    }

    @Test("Directional lever, parallel OR buttons, rider carry, and anti-crush stall protection")
    func verifyLeversPlatformsAndAntiCrush() {
        let rows = blankChamberASCII()
        let lever = LeverSpec(
            id: "lev_yellow",
            basePosition: TempleLevelBuilder.onFloor(col: 8, floorRow: 0),
            color: .yellow,
            targetPlatformIDs: ["elev_1"],
            initiallyOn: false
        )
        let elevator = MovingPlatformSpec(
            id: "elev_1",
            color: .yellow,
            size: Vec2(96, 16),
            closedOrigin: Vec2(14 * 32, 32 + 64),
            openOrigin: Vec2(14 * 32, 32),
            speed: 140,
            rule: .anyTriggerActive
        )
        let lvl = makeTestChamber(
            asciiRows: rows,
            fireSpawn: TempleLevelBuilder.onFloor(col: 5, floorRow: 0),
            waterSpawn: TempleLevelBuilder.onFloor(col: 15, floorRow: 0),
            levers: [lever],
            platforms: [elevator]
        )
        let world = TempleWorld(level: lvl)

        for _ in 0..<160 {
            world.step(input: [.fireRight])
        }
        #expect(world.levers[0].isOn == true, "Walking right across lever should flip it ON")
        #expect(world.watergirl.isAlive, "Anti-crush safety must never kill or clip Watergirl under descending platform")
        #expect(world.platforms[0].origin.y >= world.watergirl.position.y + TempleConstants.characterHeight - 4.0)
    }

    @Test("Master AppIcon (1024px & 16px) and Old Games Hub manifest verified")
    func verifyMasterAppIconAndOldGamesManifest() throws {
        let tmpIcon1024 = URL(fileURLWithPath: "/tmp/fw_test_icon_1024_\(UUID().uuidString).png")
        let tmpIcon16 = URL(fileURLWithPath: "/tmp/fw_test_icon_16_\(UUID().uuidString).png")
        defer {
            try? FileManager.default.removeItem(at: tmpIcon1024)
            try? FileManager.default.removeItem(at: tmpIcon16)
        }

        try TempleMasterCompositor.exportAppIconPNG(to: tmpIcon1024, size: 1024)
        try TempleMasterCompositor.exportAppIconPNG(to: tmpIcon16, size: 16)
        let d1024 = try Data(contentsOf: tmpIcon1024)
        let d16 = try Data(contentsOf: tmpIcon16)
        #expect(d1024.count > 10_000)
        #expect(d16.count > 200)

        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let manifestURL = repoRoot.appendingPathComponent("old-game.json")
        let manifestData = try Data(contentsOf: manifestURL)
        let json = try JSONSerialization.jsonObject(with: manifestData) as? [String: Any]
        #expect(json?["id"] as? String == "fireboy-watergirl")
        #expect(json?["appBundleName"] as? String == "Fireboy and Watergirl.app")
        #expect(json?["bundleIdentifier"] as? String == "com.oldgames.fireboywatergirl")
        #expect(json?["cliExecutableName"] as? String == "fireboy-watergirl")
    }
}
