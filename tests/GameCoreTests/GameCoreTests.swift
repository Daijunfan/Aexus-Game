import Foundation

import Testing
@testable import GameCore
@Test func fiftyStagesAreAddressable() { let e=GameEngine(path:"/tmp/hammer-test-levels-\(UUID().uuidString).sqlite3"); #expect(e.verifyLevels()); for n in 1...50 { e.jump(n); #expect(e.state.wave == n); #expect(!e.state.enemies.isEmpty) } }
@Test func recruitmentAndCheats() { let e=GameEngine(path:"/tmp/hammer-test-recruit-\(UUID().uuidString).sqlite3"); e.cheat("gold",true); e.recruit("ARCHER"); #expect(e.state.soldiers.count == 4); e.cheat("gold",false); #expect(e.state.gold == 240); e.cheat("health",true); #expect(e.state.gems == 3); e.cheat("health",false); #expect(e.state.gems == 3) }
@Test func simulation() { let e=GameEngine(path:"/tmp/hammer-test-sim-\(UUID().uuidString).sqlite3"); #expect(e.simulate()) }
