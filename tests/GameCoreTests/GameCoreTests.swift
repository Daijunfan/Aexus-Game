import Foundation
import SQLite3
import Testing

@testable import GameCore

private func scratch(_ body: (String) throws -> Void) throws {
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
    "thor-test-" + UUID().uuidString)
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  defer { try? FileManager.default.removeItem(at: dir) }
  try body(dir.appendingPathComponent("progress.sqlite3").path)
}
@Test func campaignBoundaries() throws {
  #expect(try Trials.verifyLevels().contains("50"))
  #expect(Stage(105, endless: true).number == 105)
  #expect(Stage(160, endless: true).isBoss)
}
@Test func distinctRosterAndPromotion() {
  let g = GameEngine(path: ":memory:")
  for u in UnitType.all {
    if g.holding >= 27 { g.begin(5) }
    g.cheat("gold", true)
    let count = g.holding
    g.recruit(u.id)
    #expect(g.holding == count + 1)
    #expect(g.battle.allies.last?.art == u.id)
    let before = g.battle.allies.last!.maximum
    g.promote(u.id)
    #expect(g.battle.allies.last!.maximum > before)
    #expect(g.progress.ranks[u.id] == 1)
  }
  #expect(Set(UnitType.all.map(\.name)).count == 42)
}
@Test func hotCheatsPreserveTheCurrentFight() {
  let g = GameEngine(path: ":memory:")
  g.jump(49)
  for _ in 0..<160 { g.tick(0.025) }
  let ids = g.battle.foes.map(\.id)
  let time = g.battle.time
  let gold = g.gold
  g.cheat("gold", true)
  g.recruit(13)
  g.cheat("gold", false)
  #expect(g.gold == gold)
  g.cheat("gem", true)
  g.cheat("hero", true)
  g.cheat("cooldown", true)
  #expect(g.battle.foes.map(\.id) == ids && g.battle.time == time)
  g.cast(4, at: 40)
  let event = g.serial
  g.cast(4, at: 40)
  #expect(g.serial > event)
  g.cheat("cooldown", false)
  let throttled = g.serial
  g.cast(4, at: 40)
  #expect(g.serial == throttled)
  g.cast(1, at: 50)
  #expect(g.battle.foes.isEmpty)
  g.cheat("hero", false)
  g.cheat("gem", false)
  #expect(g.battle.time == time && g.battle.level == 49 && g.battle.gem == g.maxGem)
}
@Test func activeSkillsAffectBattle() {
  for id in 0..<12 {
    let g = GameEngine(path: ":memory:")
    g.jump(45)
    let start = g.battle.heroX
    if id == 7 { g.cast(8, at: g.battle.foes[0].x) }
    let foe = g.battle.foes[0]
    let count = g.holding
    g.cast(id, at: foe.x)
    #expect(g.battle.cooldowns[id] > 0)
    switch id {
    case 2: #expect(g.battle.frenzy > 0)
    case 3: #expect(g.battle.foes[0].stun > 0)
    case 4: #expect(g.battle.shield > 0)
    case 5: #expect(g.battle.foes[0].burn > 0)
    case 6: #expect(g.effects.contains { $0.kind == "heal" })
    case 7: #expect(g.battle.foes[0].x > foe.x)
    case 8: #expect(g.battle.heroX > start)
    case 11: #expect(g.holding == count + 2)
    default: #expect(g.battle.foes.isEmpty || g.battle.foes[0].hp < foe.hp)
    }
  }
}
@Test func allRunesTrainWithCapsAndSpendLimits() {
  let g = GameEngine(path: ":memory:")
  g.cheat("gold", true)
  for i in Rune.all.indices {
    for _ in 0..<7 { g.train(i) }
    #expect(g.progress.runes[i] == 5)
  }
  #expect(g.maxGem == 200)
  #expect(g.unitCost(0) < UnitType.all[0].cost)
  g.cast(1, at: 60)
  #expect(g.battle.cooldowns[1] < Rune.all[1].cooldown)
  g.cheat("gold", false)
  g.purchase(0)
  g.purchase(1)
  let bag = g.progress.bag.count
  let coins = g.gold
  g.purchase(3)
  #expect(g.gold == coins && g.progress.bag.count == bag)
}
@Test func lootShopEquipmentForgeAndSale() {
  let g = GameEngine(path: ":memory:")
  Trials.fight(g)
  #expect(g.battle.result == .clear && !g.progress.bag.isEmpty)
  g.equip(0)
  let s = g.progress.worn[0].slot
  let old = g.gear(s)!
  let cash = g.gold
  g.forge(s)
  #expect(g.gold == cash - old.forgeCost && g.gear(s)!.bonus > old.bonus)
  g.cheat("gold", true)
  g.purchase(s)
  let before = g.gear(s)!
  g.equip(0)
  #expect(g.progress.bag.contains(before))
  g.cheat("gold", false)
  let v = g.progress.bag[0].salvage
  let coins = g.gold
  g.sell(0)
  #expect(g.gold == coins + v)
}
@Test func normalDefeatAndRetry() {
  let g = GameEngine(path: ":memory:")
  g.jump(50)
  for _ in 0..<18000 where g.battle.result == .active { g.tick(0.05) }
  #expect(g.battle.result == .defeat)
  g.advance()
  #expect(g.battle.level == 50 && g.battle.result == .active && g.battle.gem == g.maxGem)
  g.togglePause()
  let t = g.battle.time
  g.tick(0.05)
  #expect(g.battle.time == t)
  g.togglePause()
}
@Test func sqliteWALRoundTripAndLegacyMigration() throws {
  try scratch { path in
    var db: OpaquePointer?
    #expect(sqlite3_open(path, &db) == SQLITE_OK)
    let fixture =
      #"{"wave":23,"gold":999999,"infiniteGold":true,"goldBeforeInfinite":321,"heroLevel":3,"heroXP":14,"soldiers":[{"name":"ARCHER","level":3}]}"#
    #expect(
      sqlite3_exec(
        db,
        "CREATE TABLE save(id INTEGER PRIMARY KEY, payload BLOB NOT NULL); INSERT INTO save VALUES(1,'\(fixture)');",
        nil, nil, nil) == SQLITE_OK)
    sqlite3_close(db)
    do {
      let g = GameEngine(path: path)
      #expect(g.gold == 321 && g.battle.level == 23 && g.progress.ranks[3] == 2)
      g.purchase(0)
      g.equip(0)
      g.forge(0)
      g.cheat("hero", true)
      g.cast(2, at: 20)
      g.tick(0.04)
      g.switchMode(endless: true)
      g.begin(107)
      g.save()
      #expect(g.saveIssue == nil && FileManager.default.fileExists(atPath: path + "-wal"))
    }
    let loaded = GameEngine(path: path)
    #expect(loaded.progress.endless && loaded.battle.level == 107 && !loaded.cheats.hero)
    loaded.switchMode(endless: false)
    #expect(loaded.battle.frenzy > 0 && loaded.battle.time == 0.04 && loaded.battle.level == 23)
    #expect(loaded.gear(0)?.rank == 1 && loaded.heroLevel == 3)
  }
}
