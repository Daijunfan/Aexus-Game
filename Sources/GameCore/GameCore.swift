import Foundation

public struct Fighter: Codable, Identifiable {
  public var id, art, lane: Int
  public var x, hp, maximum, clock: Double
  public var slow = 0.0, burn = 0.0, stun = 0.0, flash = 0.0, action = 0.0, special = 5.0
  public var hits = 0
}
public enum BattleResult: String, Codable { case active, clear, defeat }
public struct Battle: Codable {
  public var level = 1, sent = 0, kills = 0, nextID = 0
  public var time = 0.0, spawnClock = 0.0, heroX = 24.0, heroHP = 180.0, gem = 100.0
  public var swing = 0.0, swingPose = 0.0, down = 0.0, frenzy = 0.0, shield = 0.0
  public var cooldowns = Array(repeating: 0.0, count: 12)
  public var allies: [Fighter] = [], foes: [Fighter] = []
  public var result = BattleResult.active
  public init() {}
}
public struct Progress: Codable {
  public var version = 2, gold = 240, xp = 0, highest = 1, bestEndless = 0
  public var ranks = Array(repeating: 0, count: 42), runes = Array(repeating: 0, count: 24)
  public var bag: [Gear] = [], worn: [Gear] = []
  public var campaign = Battle(), survival = Battle(), endless = false
  public init() {}
}
public struct Switches { public var gold = false, gem = false, cooldown = false, hero = false }
public struct Effect: Identifiable {
  public let id: Int, kind: String, amount: Int
  public let from, to: Double, lane: Int
  public var life: Double
}
public final class GameEngine {
  public private(set) var progress: Progress
  public private(set) var battle: Battle
  public private(set) var cheats = Switches(), effects: [Effect] = []
  public private(set) var paused = false, notice = "", noticeTime = 0.0
  public var movement = 0.0
  public private(set) var serial = 0
  public let dbPath: String
  private let archive: Archive
  private var checkpoint = 0.0
  public var stage: Stage { Stage(battle.level, endless: progress.endless) }
  public var heroLevel: Int { 1 + progress.xp / 180 }
  public var maxHero: Double { 180 + Double(heroLevel - 1) * 8 }
  public var maxGem: Double { 100 + Double(progress.runes[22]) * 20 }
  public var gold: Int { progress.gold }
  public var holding: Int { battle.allies.count }
  public var saveIssue: String? { archive.issue }
  public init(path: String? = nil) {
    dbPath =
      path
      ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("HammerOfThor/progress.sqlite3").path
    archive = Archive(path: dbPath)
    var p = Progress()
    if let data = archive.load() {
      if let saved = try? JSONDecoder().decode(Progress.self, from: data), saved.ranks.count == 42,
        saved.runes.count == 24
      {
        p = saved
      } else if let legacy = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let wave = legacy["wave"] as? Int
      {
        p.highest = min(50, max(1, wave))
        p.campaign.level = p.highest
        let field = legacy["infiniteGold"] as? Bool == true ? "goldBeforeInfinite" : "gold"
        p.gold = max(0, legacy[field] as? Int ?? 240)
        p.xp =
          max(0, (legacy["heroLevel"] as? Int ?? 1) - 1) * 180 + (legacy["heroXP"] as? Int ?? 0)
        if let old = legacy["soldiers"] as? [[String: Any]] {
          for s in old {
            let id = ["VANGUARD": 0, "ARCHER": 3, "MAGE": 6][s["name"] as? String ?? ""] ?? 0
            p.ranks[id] = min(5, max(p.ranks[id], (s["level"] as? Int ?? 1) - 1))
          }
        }
      }
    }
    progress = p
    battle = p.endless ? p.survival : p.campaign
    if battle.nextID == 0 { begin(battle.level, write: false) }
  }
  public func save() {
    if progress.endless { progress.survival = battle } else { progress.campaign = battle }
    if let data = try? JSONEncoder().encode(progress) { archive.save(data) }
    checkpoint = 0
  }
  public func switchMode(endless: Bool) {
    if progress.endless != endless {
      save()
      progress.endless = endless
      battle = endless ? progress.survival : progress.campaign
    }
    if battle.nextID == 0 { begin(battle.level, write: false) }
    paused = false
    movement = 0
    effects = []
    save()
  }
  public func jump(_ n: Int) {
    if progress.endless { switchMode(endless: false) }
    begin(min(50, max(1, n)))
  }
  public func advance() {
    if battle.result == .defeat {
      begin(battle.level)
    } else if battle.result == .clear && (progress.endless || battle.level < 50) {
      begin(battle.level + 1)
    }
  }
  public func begin(_ level: Int, write: Bool = true) {
    battle = Battle()
    battle.level = progress.endless ? max(1, level) : min(50, max(1, level))
    battle.heroHP = maxHero
    battle.gem = maxGem
    effects = []
    movement = 0
    paused = false
    noticeTime = 0
    for (i, id) in [0, 1, 3].enumerated() { addAlly(id, at: 14 + Double(i) * 3) }
    spawn()
    if write { save() }
  }
  public func togglePause() {
    paused.toggle()
    movement = 0
  }
  public func tell(_ message: String) {
    notice = message
    noticeTime = 2.2
  }
  public func cheat(_ key: String, _ on: Bool) {
    switch key {
    case "gold": cheats.gold = on
    case "gem", "health":
      cheats.gem = on
      if on { battle.gem = maxGem }
    case "cooldown": cheats.cooldown = on
    case "hero":
      cheats.hero = on
      if on {
        battle.down = 0
        battle.heroHP = maxHero
      }
    default: return
    }
  }
  public func unitCost(_ id: Int) -> Int {
    Int(Double(UnitType.all[id].cost) * (1 - 0.06 * Double(progress.runes[20])))
  }
  public func recruit(_ id: Int) {
    guard UnitType.all.indices.contains(id), battle.result == .active, !paused else { return }
    guard holding < 28 else {
      tell("军团已满 · 28 人")
      return
    }
    guard spend(unitCost(id)) else { return }
    addAlly(id, at: 12)
    tell(UnitType.all[id].name + " 已入阵")
    save()
  }
  func addAlly(_ id: Int, at x: Double) {
    let u = UnitType.all[id]
    battle.nextID += 1
    let hp = u.health * (1 + Double(progress.ranks[id]) * 0.18)
    battle.allies.append(
      Fighter(
        id: battle.nextID, art: id, lane: (battle.nextID * 7) % 5, x: x, hp: hp, maximum: hp,
        clock: 0))
  }
  func spawn() {
    let plan = stage
    let art = plan.enemy(battle.sent)
    let k = art - 43
    let hp =
      (art >= 51 ? 330.0 + Double(plan.realm) * 60 : [39.0, 28, 80, 44, 102, 54, 61, 70][k])
      * plan.scale
    battle.nextID += 1
    battle.foes.append(
      Fighter(
        id: battle.nextID, art: art, lane: (battle.sent * 3 + 1) % 5,
        x: 96 + Double(battle.sent % 3) * 1.8, hp: hp, maximum: hp, clock: 0.7))
    battle.sent += 1
    if battle.sent % 5 == 0 { fx("growl", 93, 93, 2, 0, 0.25) }
  }
  @discardableResult func spend(_ n: Int) -> Bool {
    if cheats.gold { return true }
    guard progress.gold >= n else {
      tell("金币不足 · 需要 \(n)")
      return false
    }
    progress.gold -= n
    return true
  }
  public func rankCost(_ id: Int) -> Int { 60 + progress.ranks[id] * 55 }
  public func promote(_ id: Int) {
    guard UnitType.all.indices.contains(id), progress.ranks[id] < 5, spend(rankCost(id)) else {
      return
    }
    progress.ranks[id] += 1
    for i in battle.allies.indices where battle.allies[i].art == id {
      let bonus = UnitType.all[id].health * 0.18
      battle.allies[i].maximum += bonus
      battle.allies[i].hp += bonus
    }
    tell("晋升 · " + UnitType.all[id].name)
    save()
  }
  public func runeCost(_ id: Int) -> Int { 80 + progress.runes[id] * 65 }
  public func train(_ id: Int) {
    guard Rune.all.indices.contains(id), progress.runes[id] < 5, spend(runeCost(id)) else { return }
    progress.runes[id] += 1
    if id == 22 { battle.gem = min(maxGem, battle.gem + 20) }
    tell("已研习 · " + Rune.all[id].name)
    save()
  }
  public func gear(_ slot: Int) -> Gear? { progress.worn.first { $0.slot == slot } }
  public func shopItem(_ slot: Int) -> Gear {
    Gear(slot: slot, rarity: min(3, (progress.highest - 1) / 12), rank: 0)
  }
  public func price(_ slot: Int) -> Int { 95 + shopItem(slot).rarity * 65 + slot * 8 }
  public func purchase(_ slot: Int) {
    guard (0..<4).contains(slot) else { return }
    guard progress.bag.count < 40 else {
      tell("行囊已满，出售装备后再购买")
      return
    }
    guard spend(price(slot)) else { return }
    loot(shopItem(slot))
    save()
  }
  private func loot(_ g: Gear) {
    if progress.bag.count >= 40 {
      progress.gold += g.salvage
      tell("行囊已满 · 回收 \(g.salvage) 金币")
    } else {
      progress.bag.append(g)
      tell("获得 " + g.name)
    }
  }
  public func equip(_ index: Int) {
    guard progress.bag.indices.contains(index) else { return }
    let g = progress.bag.remove(at: index)
    if let j = progress.worn.firstIndex(where: { $0.slot == g.slot }) {
      progress.bag.append(progress.worn.remove(at: j))
    }
    progress.worn.append(g)
    tell("已装备 " + g.name)
    save()
  }
  public func sell(_ index: Int) {
    guard progress.bag.indices.contains(index) else { return }
    progress.gold += progress.bag.remove(at: index).salvage
    save()
  }
  public func forge(_ slot: Int) {
    guard let i = progress.worn.firstIndex(where: { $0.slot == slot }) else {
      tell("先从行囊装备该部位")
      return
    }
    let g = progress.worn[i]
    guard g.rank < 9, spend(g.forgeCost) else { return }
    progress.worn[i].rank += 1
    tell("锻造成功 · +\(g.rank+1)")
    save()
  }
  func bonus(_ slot: Int) -> Double { gear(slot)?.bonus ?? 0 }
  func fx(
    _ kind: String, _ from: Double, _ to: Double, _ lane: Int = 2, _ amount: Int = 0,
    _ duration: Double = 0.48
  ) {
    serial += 1
    effects.append(
      Effect(id: serial, kind: kind, amount: amount, from: from, to: to, lane: lane, life: duration)
    )
    if effects.count > 128 { effects.removeFirst(effects.count - 128) }
  }
  public func melee() {
    guard battle.result == .active, !paused, battle.down <= 0, battle.swing <= 0 else { return }
    battle.swing = 0.64 / (1 + 0.10 * Double(progress.runes[19]))
    battle.swingPose = 0.29
    fx("swing", battle.heroX, battle.heroX + 7)
    for i in battle.foes.indices where abs(battle.foes[i].x - battle.heroX) < 10 {
      strike(
        i, (30 + Double(heroLevel) * 2) * (1 + bonus(0) + 0.12 * Double(progress.runes[12])),
        hero: true)
    }
    reap()
  }
  func strike(_ i: Int, _ power: Double, hero: Bool = false) {
    guard battle.foes[i].hp > 0 else { return }
    let damage = hero && cheats.hero ? max(battle.foes[i].hp, power) : power
    battle.foes[i].hp -= damage
    battle.foes[i].flash = 0.13
    fx("hit", battle.foes[i].x, battle.foes[i].x, battle.foes[i].lane, Int(damage), 0.62)
  }
  public func cast(_ id: Int, at x: Double) {
    guard (0..<12).contains(id), !paused, battle.result == .active, battle.down <= 0 else { return }
    guard cheats.cooldown || battle.cooldowns[id] <= 0 else {
      tell("符文冷却中")
      return
    }
    let target = min(98, max(8, x))
    let strength = (1 + Double(progress.runes[id]) * 0.23) * (1 + bonus(2))
    let origin = battle.heroX
    battle.cooldowns[id] = Rune.all[id].cooldown / (1 + 0.08 * Double(progress.runes[21]))
    fx(
      [
        "throw", "storm", "rage", "frost", "ward", "fire", "heal", "quake", "dash", "volley",
        "reap", "horn",
      ][id], origin, target, 2, 0, 0.8)
    switch id {
    case 2: battle.frenzy = 8 * strength
    case 4: battle.shield = 7 * strength
    case 6:
      battle.heroHP = min(maxHero, battle.heroHP + 65 * strength)
      for i in battle.allies.indices {
        battle.allies[i].hp = min(battle.allies[i].maximum, battle.allies[i].hp + 50 * strength)
      }
    case 8: battle.heroX = target
    case 11: for u in [1, 2] where holding < 28 { addAlly(u, at: origin) }
    default: break
    }
    for i in battle.foes.indices {
      let dx = abs(battle.foes[i].x - target)
      var damage = 0.0
      switch id {
      case 0 where dx < 13:
        damage = 51
        battle.foes[i].x += 3
      case 1: damage = 72
      case 3 where dx < 23:
        damage = 16
        battle.foes[i].stun = 4 * strength
      case 5 where dx < 17:
        damage = 45
        battle.foes[i].burn = 5 * strength
      case 7 where abs(battle.foes[i].x - origin) < 17:
        damage = 44
        battle.foes[i].stun = 2
        battle.foes[i].x += 4
      case 8
      where battle.foes[i].x >= min(origin, target) - 4
        && battle.foes[i].x <= max(origin, target) + 4:
        damage = 38
      case 9 where dx < 26: damage = 58
      case 10 where dx < 22:
        damage = battle.foes[i].hp / battle.foes[i].maximum < 0.32 ? battle.foes[i].hp : 27
      default: break
      }
      if damage > 0 { strike(i, damage * strength, hero: true) }
    }
    reap()
  }
  func reap() {
    var fallen = 0
    battle.foes.removeAll { foe in
      if foe.hp <= 0 {
        fallen += 1
        return true
      }
      return false
    }
    if fallen > 0 {
      battle.kills += fallen
      progress.xp += fallen * 2
      progress.gold += fallen * (7 + 2 * progress.runes[14])
      if battle.kills / 9 != (battle.kills - fallen) / 9 {
        loot(
          Gear(
            slot: (battle.level + battle.kills / 9) % 4, rarity: min(3, battle.level / 17), rank: 0)
        )
      }
    }
    if battle.sent == stage.count && battle.foes.isEmpty && battle.result == .active {
      battle.result = .clear
      progress.gold += 44 + battle.level * 2
      progress.xp += 35
      if progress.endless {
        progress.bestEndless = max(progress.bestEndless, battle.level)
      } else {
        progress.highest = max(progress.highest, min(50, battle.level + 1))
      }
      loot(
        Gear(
          slot: (battle.level - 1) % 4, rarity: min(3, battle.level / 18 + (stage.isBoss ? 1 : 0)),
          rank: 0))
      fx("level", battle.heroX, battle.heroX)
      save()
    }
  }
  public func ageNotice(_ seconds: Double) { noticeTime = max(0, noticeTime - seconds) }
  public func tick(_ seconds: Double) {
    guard seconds > 0 else { return }
    let dt = min(0.05, seconds)
    noticeTime = max(0, noticeTime - dt)
    guard !paused, battle.result == .active else { return }
    battle.time += dt
    checkpoint += dt
    for i in effects.indices { effects[i].life -= dt }
    effects.removeAll { $0.life <= 0 }
    for i in battle.cooldowns.indices { battle.cooldowns[i] = max(0, battle.cooldowns[i] - dt) }
    battle.frenzy = max(0, battle.frenzy - dt)
    battle.shield = max(0, battle.shield - dt)
    battle.swing = max(0, battle.swing - dt)
    battle.swingPose = max(0, battle.swingPose - dt)
    if battle.down > 0 {
      battle.down -= dt
      if battle.down <= 0 {
        battle.heroHP = maxHero
        battle.heroX = 12
      }
    } else {
      battle.heroX = min(
        96, max(8, battle.heroX + movement * dt * (17 + Double(progress.runes[23]) * 2)))
      battle.heroHP = min(maxHero, battle.heroHP + dt * Double(progress.runes[15]) * 1.2)
    }
    battle.spawnClock -= dt
    if battle.sent < stage.count && battle.spawnClock <= 0 {
      spawn()
      battle.spawnClock = stage.cadence
    }
    alliesAct(dt)
    enemiesAct(dt)
    battle.allies.removeAll { $0.hp <= 0 }
    if battle.gem <= 0 {
      battle.result = .defeat
      save()
      return
    }
    reap()
    if checkpoint >= 4 { save() }
  }
  private func alliesAct(_ dt: Double) {
    let force = 1 + bonus(3)
    for i in battle.allies.indices {
      var a = battle.allies[i]
      let u = UnitType.all[a.art]
      let power = u.power * (1 + Double(progress.ranks[a.art]) * 0.20) * force
      a.clock -= dt * (battle.frenzy > 0 ? 1.65 : 1)
      a.action = max(0, a.action - dt)
      if u.role == 7 && a.clock <= 0,
        let j = battle.allies.indices.filter({
          battle.allies[$0].hp > 0 && battle.allies[$0].hp < battle.allies[$0].maximum - 2
            && abs(battle.allies[$0].x - a.x) < u.reach
        }).min(by: { battle.allies[$0].hp < battle.allies[$1].hp })
      {
        fx("mend", a.x, battle.allies[j].x, battle.allies[j].lane)
        if j == i {
          a.hp = min(a.maximum, a.hp + power * 1.6)
        } else {
          battle.allies[j].hp = min(battle.allies[j].maximum, battle.allies[j].hp + power * 1.6)
        }
        a.clock = u.interval
        a.action = 0.25
      } else if let j = battle.foes.indices.filter({ battle.foes[$0].hp > 0 }).min(by: {
        abs(battle.foes[$0].x - a.x) < abs(battle.foes[$1].x - a.x)
      }) {
        let x = battle.foes[j].x
        let dist = abs(x - a.x)
        let reach = u.reach + Double(progress.runes[16]) * 1.7
        if dist > reach {
          a.x += min(u.speed * dt, dist - reach) * (x > a.x ? 1 : -1)
        } else if a.clock <= 0 {
          a.clock = u.interval
          a.hits += 1
          a.action = 0.30
          var hit = power
          switch u.role {
          case 0: hit *= 1 + 0.65 * (1 - a.hp / a.maximum)
          case 4: if battle.foes[j].art == 45 || battle.foes[j].art >= 51 { hit *= 1.6 }
          case 5: battle.foes[j].slow = 2 + Double(progress.runes[17]) * 0.6
          case 6, 10: battle.foes[j].burn = u.role == 6 ? 3 : 5
          case 8: battle.foes[j].x += 2.6
          case 11: if a.hits % 3 == 0 { hit *= 2.5 }
          case 12: if a.hits % 3 == 1 { battle.foes[j].stun = 0.9 }
          default: break
          }
          // Veteran formations learn a second maneuver; champions trigger it more often.
          if u.tier > 0 && a.hits % (u.tier == 1 ? 4 : 3) == 0 {
            switch u.role {
            case 0, 8, 12:
              battle.foes[j].stun = max(battle.foes[j].stun, 0.6 + Double(u.tier) * 0.3)
            case 1, 7: a.hp = min(a.maximum, a.hp + power * 0.9)
            case 2, 4, 9: hit += min(power * 1.1, battle.foes[j].maximum * 0.09)
            case 3, 11:
              if let other = battle.foes.indices.first(where: {
                $0 != j && abs(battle.foes[$0].x - x) < 15
              }) {
                strike(other, power * 0.8)
              } else {
                a.clock *= 0.5
              }
            case 5: battle.foes[j].stun = 1.1
            case 6, 13: battle.foes[j].burn = max(battle.foes[j].burn, 5)
            default:
              a.hp = min(a.maximum, a.hp + power * 0.5)
              battle.foes[j].slow = 2
            }
          }
          if [2, 6, 9, 13].contains(u.role) {
            let radius = [2: 4.0, 6: 7, 9: 11, 13: 14][u.role]!
            for k in battle.foes.indices where k != j && abs(battle.foes[k].x - x) < radius {
              strike(k, hit * 0.6)
            }
          }
          strike(j, hit)
          fx(
            [
              "slash", "slash", "slash", "arrow", "shot", "ice", "flame", "mend", "slash", "arrow",
              "toxin", "arrow", "slash", "shell",
            ][u.role], a.x, x, battle.foes[j].lane, 0, 0.25)
        }
      }
      battle.allies[i] = a
    }
  }
  private func enemiesAct(_ dt: Double) {
    let armor = 1 / (1 + bonus(1) + 0.10 * Double(progress.runes[13]))
    for i in battle.foes.indices {
      var f = battle.foes[i]
      guard f.hp > 0 else { continue }
      f.flash = max(0, f.flash - dt)
      f.action = max(0, f.action - dt)
      if f.burn > 0 {
        f.burn -= dt
        f.hp -= dt * (6 + Double(progress.runes[18]) * 2)
      }
      f.slow = max(0, f.slow - dt)
      if f.stun > 0 {
        f.stun -= dt
        battle.foes[i] = f
        continue
      }
      let boss = f.art >= 51
      let k = f.art - 43
      let speed = boss ? 4.3 : [5.5, 9.4, 3.9, 6.3, 4.2, 5.0, 7.2, 5.2][k]
      let reach = boss ? 7.0 : ([3, 5, 7].contains(k) ? 18 : 4.5)
      let power = (boss ? 20.0 : 6.5 + Double(k) * 0.8) * stage.scale
      f.clock -= dt
      f.special -= dt
      if boss && f.special <= 0 {
        f.special = 6
        f.action = 0.45
        fx("boss", f.x, f.x, 2, 0, 0.7)
        switch f.art {
        case 53:
          for j in battle.allies.indices where abs(battle.allies[j].x - f.x) < 24 {
            battle.allies[j].hp -= power * armor * 1.25
            fx("fire", f.x, battle.allies[j].x, battle.allies[j].lane)
          }
        case 51:
          for j in battle.allies.indices where abs(battle.allies[j].x - f.x) < 18 {
            battle.allies[j].hp -= power * armor
            battle.allies[j].x = max(8, battle.allies[j].x - 2)
          }
        case 52: f.hp = min(f.maximum, f.hp + f.maximum * 0.045)
        case 54:
          for j in battle.allies.indices where abs(battle.allies[j].x - f.x) < 28 {
            battle.allies[j].clock += 1.3
          }
        case 55: f.x = max(12, f.x - 5)
        default: if !cheats.gem && battle.shield <= 0 { battle.gem = max(0, battle.gem - 4) }
        }
      }
      let victim = battle.allies.indices.filter {
        battle.allies[$0].hp > 0 && abs(battle.allies[$0].x - f.x) <= reach
      }.min { abs(battle.allies[$0].x - f.x) < abs(battle.allies[$1].x - f.x) }
      if let j = victim {
        if f.clock <= 0 {
          battle.allies[j].hp -=
            power * armor * (UnitType.all[battle.allies[j].art].role == 1 ? 0.48 : 1)
          f.clock = 1.35
          f.action = 0.28
        }
      } else if battle.down <= 0 && abs(battle.heroX - f.x) <= reach {
        if f.clock <= 0 {
          if !cheats.hero { battle.heroHP -= power * armor }
          f.clock = 1.3
          f.action = 0.3
          if battle.heroHP <= 0 {
            battle.heroHP = 0
            battle.down = 5
          }
        }
      } else if f.x <= 9 {
        if f.clock <= 0 {
          if !cheats.gem && battle.shield <= 0 { battle.gem = max(0, battle.gem - power * 0.65) }
          f.clock = 1.5
          fx("gemhit", 8, 8)
        }
      } else {
        f.x -= speed * dt * (f.slow > 0 ? 0.40 : 1)
      }
      battle.foes[i] = f
    }
  }
}
