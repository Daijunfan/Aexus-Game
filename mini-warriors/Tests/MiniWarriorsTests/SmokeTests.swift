import XCTest

@testable import MiniWarriors

final class LegionTests: XCTestCase {
  func testEveryHeroHasUniqueActiveAndAllTroopsHaveCounters() throws {
    XCTAssertEqual(Set(champions.map(\.skill)).count, 48)
    XCTAssertEqual(Set(champions.map(\.corps)).count, 10)
    XCTAssertEqual(Set(champions.map(\.rite)).count, 8)
    for c in Corps.allCases {
      XCTAssertEqual(c.ranks.count, 3)
      for prey in c.prey { XCTAssertEqual(c.counter(prey), 1.55) }
    }
    XCTAssertEqual(Set(doctrines.map { $0.ids.map(String.init).joined(separator: ",") }).count, 24)
    XCTAssertEqual(Stage.all.filter(\.boss).map(\.number), [12, 24, 36, 48, 60, 72])
  }
  func testShopPityExpenseAndAtomicArchive() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: dir) }
    let a = Archive(dir.appendingPathComponent("slot"))
    let g = try Campaign(a)
    g.book.crystal = 12
    g.book.pity = 7
    let id = try XCTUnwrap(g.recruit())
    XCTAssertEqual(champions[id].stars, 4)
    XCTAssertEqual(g.book.crystal, 0)
    XCTAssertNil(g.recruit())
    XCTAssertEqual(try a.read().seed, g.book.seed)
    XCTAssertEqual(try a.read().pity, 0)
    g.selectedHero = 0
    g.equip()
    g.forge()
    g.promote()
    let restored = try Campaign(a)
    XCTAssertEqual(restored.book.inventory, g.book.inventory)
    XCTAssertEqual(restored.book.grades[8], 1)
  }
  func testFixedStepDeterminismAndHotInput() throws {
    let g = try Campaign()
    let h = try Campaign()
    for v in [g, h] {
      v.mode = .sandbox
      v.sandboxCount = 120
      _ = v.start(seed: 79)
      for _ in 0..<360 { v.tick(1 / 60) }
    }
    let b = try XCTUnwrap(g.battle)
    XCTAssertEqual(b.fighters.map(\.pos), h.battle!.fighters.map(\.pos))
    let o = Orders(g, Scenes(g))
    o.run("flag.2")
    o.run("flag.4")
    o.run("speed.3")
    let hp = b.fighters.map(\.hp)
    let taken = b.records.filter { $0.team == 0 }.map(\.taken)
    let t = b.time
    for _ in 0..<40 { g.tick(1 / 60) }
    for _ in 0..<5 { o.run("cast.0") }
    XCTAssertTrue(g.battle === b)
    XCTAssertEqual(b.time - t, 2, accuracy: 0.005)
    XCTAssertEqual(b.morale, 100)
    for i in b.fighters.indices where b.fighters[i].team == 0 {
      XCTAssertGreaterThanOrEqual(b.fighters[i].hp, hp[i])
    }
    XCTAssertEqual(b.records.filter { $0.team == 0 }.map(\.taken), taken)
    o.run("flag.2")
    b.morale = 0
    XCTAssertFalse(b.cast(1, free: false))
  }
  func testVictoryPaysOnceAndExpeditionAdvances() throws {
    let g = try Campaign()
    for mode in [Mode.campaign, .arena, .expedition, .sandbox] {
      g.mode = mode
      _ = g.start(seed: 9)
      let coins = g.book.gold
      let items = g.book.inventory.count
      g.battle!.winner = 0
      g.settle()
      g.settle()
      XCTAssertEqual(g.book.inventory.count, items + (mode == .sandbox ? 0 : 1))
      XCTAssertEqual(g.book.gold == coins, mode == .sandbox)
    }
    XCTAssertEqual(g.book.frontier, 2)
    XCTAssertEqual(g.book.arenaWins, 1)
    XCTAssertEqual(g.book.depth, 2)
  }
  func testTravelDuringCombatKeepsEncounterRewardAndTemporaryRoster() throws {
    let g = try Campaign()
    g.mode = .sandbox
    _ = g.start(seed: 42)
    let items = g.book.inventory.count
    g.cheats.travel = true
    g.select(72)
    g.battle!.winner = 0
    g.settle()
    XCTAssertEqual(g.book.inventory.count, items)
    XCTAssertFalse(g.book.cleared.contains(72))
  }
  func testSaveValidationAndSlotSwap() throws {
    let g = try Campaign()
    let before = g.book.slots
    g.swap(0, 1)
    g.swap(1, 0)
    XCTAssertEqual(g.book.slots, before)
    g.deploy(before[1], to: 0)
    XCTAssertEqual(g.book.slots[1], -1)
    XCTAssertNoThrow(try g.book.validate())
    g.book.slots[1] = g.book.slots[0]
    XCTAssertThrowsError(try g.book.validate())
  }
  func testHealingUsesActualRestoredHPAndDamageConservation() throws {
    let g = try Campaign()
    g.mode = .sandbox
    g.sandboxCount = 120
    _ = g.start(seed: 4)
    let b = g.battle!
    let i = 0
    let j = b.fighters.firstIndex { $0.team == 1 }!
    b.wound(j, by: i, raw: 15, cheats: g.cheats)
    let before = b.fighters[j].hp
    b.heal(j, by: j, amount: 9000)
    let healed = b.fighters[j].hp - before
    XCTAssertEqual(b.records[b.fighters[j].squad].healed, healed, accuracy: 0.001)
    XCTAssertEqual(
      b.records.reduce(0) { $0 + $1.dealt }, b.records.reduce(0) { $0 + $1.taken }, accuracy: 0.001)
  }
}
