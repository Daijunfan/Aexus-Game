import Foundation

public struct TrialError: Error, CustomStringConvertible {
  public let description: String
  public init(_ message: String) { description = message }
}
public enum Trials {
  private static func require(_ value: Bool, _ message: String) throws {
    if !value { throw TrialError(message) }
  }
  // The pilot uses the same input methods, prices, drops and rank limits as the native view.
  public static func fight(_ g: GameEngine, step: Double = 1.0 / 30.0, limit: Double = 200) {
    var t = 0.0
    var shopping = 0.0
    while g.battle.result == .active && t < limit {
      let foes = g.battle.foes.sorted { $0.x < $1.x }
      if let lead = foes.first {
        g.movement = min(1, max(-1, (lead.x - g.battle.heroX) / 2))
        g.melee()
        if foes.count >= 3 || g.battle.sent == g.stage.count {
          for id in [1, 0, 9, 5, 3, 10] where g.battle.cooldowns[id] <= 0 { g.cast(id, at: lead.x) }
        } else if abs(lead.x - g.battle.heroX) < 13 && g.battle.cooldowns[0] <= 0 {
          g.cast(0, at: lead.x)
        }
        if g.battle.heroHP < g.maxHero * 0.5 && g.battle.cooldowns[6] <= 0 { g.cast(6, at: lead.x) }
        if g.battle.gem < g.maxGem * 0.65 && g.battle.cooldowns[4] <= 0 { g.cast(4, at: lead.x) }
        if foes.count >= 5 && g.battle.cooldowns[2] <= 0 { g.cast(2, at: lead.x) }
      }
      shopping -= step
      if shopping <= 0 {
        let picks = g.battle.level > 10 ? [41, 35, 38, 33, 31, 29] : [3, 6, 7, 2, 9]
        let pick = picks[g.holding % picks.count]
        if g.gold >= g.unitCost(pick), g.holding < 10 { g.recruit(pick) }
        shopping = 2
      }
      g.tick(step)
      t += step
    }
    g.movement = 0
  }
  public static func verifyLevels() throws -> String {
    let g = GameEngine(path: ":memory:")
    var bosses = [Int]()
    var stages = Set<String>()
    for n in 1...50 {
      g.jump(n)
      let plan = g.stage
      try require(
        plan.number == n && Realm.all[plan.realm].start <= n && n <= Realm.all[plan.realm].end,
        "realm \(n)")
      let deck = (0..<plan.count).map(plan.enemy)
      try require(deck.allSatisfy { (43...56).contains($0) }, "enemy roster \(n)")
      if plan.isBoss { bosses.append(deck.last!) }
      stages.insert("\(plan.realm)/\(deck)/\(plan.cadence)")
    }
    try require(stages.count == 50 && bosses == Array(51...56), "stage or boss variety")
    try require(UnitType.all.count == 42 && Rune.all.count == 24, "roster")
    return "50 unique campaign plans · six realm boundaries · six boss spawns · 42 units · 24 runes"
  }
  public static func simulate() throws -> String {
    let g = GameEngine(path: ":memory:")
    for n in 1...50 {
      try require(g.battle.level == n, "campaign order")
      fight(g)
      try require(
        g.battle.result == .clear,
        "unassisted campaign lost at \(n) · gem \(g.battle.gem) · gold \(g.gold)")
      if let best = g.progress.bag.indices.max(by: {
        g.progress.bag[$0].bonus < g.progress.bag[$1].bonus
      }) {
        let gear = g.progress.bag[best]
        if gear.bonus > (g.gear(gear.slot)?.bonus ?? 0) { g.equip(best) } else { g.sell(best) }
      }
      if g.gold > 320 {
        let slot = n % 4
        if g.gear(slot) != nil { g.forge(slot) }
      }
      if g.gold > 450 { g.train([1, 5, 9, 13, 14, 20, 21][n % 7]) }
      if n < 50 { g.advance() }
    }
    let keep = g.battle.level
    g.switchMode(endless: true)
    // Survival endurance exercises the uncapped wave transition. Enable the requested
    // hot switches for a deterministic stress fixture after the unassisted campaign.
    g.cheat("hero", true)
    g.cheat("cooldown", true)
    g.cheat("gem", true)
    for wave in 1...105 {
      try require(g.battle.level == wave, "endless order")
      while g.battle.result == .active && g.battle.time < 150 {
        if !g.battle.foes.isEmpty { g.cast(1, at: 70) }
        g.tick(0.05)
      }
      try require(g.battle.result == .clear, "endless \(wave)")
      g.advance()
    }
    try require(g.progress.bestEndless == 105 && g.battle.level == 106, "survival record")
    g.switchMode(endless: false)
    try require(g.battle.level == keep && g.battle.result == .clear, "campaign resume")
    return
      "50/50 campaign victories without cheats · 105 consecutive survival clears with hot cheats · independent campaigns resumed"
  }
}
