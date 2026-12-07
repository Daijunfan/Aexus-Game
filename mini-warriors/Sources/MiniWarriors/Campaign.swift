import Foundation

enum Mode: String, Codable, CaseIterable {
  case campaign = "王国战役"
  case arena = "离线竞技场"
  case expedition = "无尽远征"
  case sandbox = "沙盒演兵"
}
struct Relic: Codable, Equatable {
  var serial: Int, kind: Int, grade: Int, level: Int, bearer: Int?
  var name: String { ["日纹剑", "龙鳞甲", "蓝晶圣杯", "鹰羽护符", "王冠指环", "狮首徽章"][kind] }
  var gradeName: String { ["锻铁", "精良", "史诗", "传说"][grade] }
  var bonus: Float { Float(4 + 4 * grade + 3 * level) / 100 }
}
struct Chronicle: Codable {
  var version = 2, gold = 900, crystal = 80, frontier = 1, selected = 1, depth = 1, pity = 0,
    arenaWins = 0
  var roster = [0, 1, 2, 3, 4, 5, 8, 10, 11, 12]
  var slots = [-1, 11, -1, 5, 1, 10, -1, 0, -1, 3, -1, 4, -1, -1, 2, 12, -1, 8, -1, -1]
  var inventory = [Relic(serial: 0, kind: 1, grade: 0, level: 0, bearer: 3)]
  var grades = Array(repeating: 0, count: 10)
  var cleared: Set<Int> = []
  var seed: UInt64 = UInt64.random(in: 1...UInt64.max), serial = 1
  var chapter: Int { (selected - 1) / 12 }
  mutating func roll(_ count: Int) -> Int {
    var d = Dice(state: seed)
    let n = d.pick(count)
    seed = d.state
    return n
  }
  func validate() throws {
    guard version == 2, (1...72).contains(frontier), (1...72).contains(selected), slots.count == 20,
      grades.count == 10, grades.allSatisfy({ (0...2).contains($0) }), !roster.isEmpty,
      roster.allSatisfy({ champions.indices.contains($0) }), Set(roster).count == roster.count,
      slots.allSatisfy({ $0 == -1 || champions.indices.contains($0) }),
      Set(slots.filter { $0 >= 0 }).count == slots.filter({ $0 >= 0 }).count,
      gold >= 0, crystal >= 0, depth > 0, (0..<8).contains(pity),
      !inventory.isEmpty,
      inventory.allSatisfy({
        (0..<6).contains($0.kind) && (0..<4).contains($0.grade) && (0...10).contains($0.level)
          && ($0.bearer.map(champions.indices.contains) ?? true)
      })
    else { throw GameError.message("存档字段无效") }
  }
}
enum GameError: Error, CustomStringConvertible {
  case message(String)
  var description: String {
    switch self {
    case .message(let s): return s
    }
  }
}
final class Archive {
  let url: URL
  init(_ url: URL) { self.url = url }
  static func player() -> Archive {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return Archive(base.appendingPathComponent("Mini Warriors/chronicle-v2.json"))
  }
  func read() throws -> Chronicle {
    guard FileManager.default.fileExists(atPath: url.path) else { return Chronicle() }
    let value = try JSONDecoder().decode(Chronicle.self, from: Data(contentsOf: url))
    try value.validate()
    return value
  }
  func write(_ value: Chronicle) throws {
    try value.validate()
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    try encoder.encode(value).write(to: url, options: .atomic)
  }
}
struct Cheats {
  var gold = false, crystal = false, morale = false, heroes = false, immortal = false,
    travel = false
  var speed = 1
}
enum Page: String { case map, formation, battle, tavern, forge, modes, result, codex, cheats }
struct Muster {
  let hero: Int, slot: Int, quantity: Int, grade: Int, gear: Float
}
final class Campaign {
  var book: Chronicle, cheats = Cheats(), page: Page = .map, mode: Mode = .campaign
  var doctrine = 0, opposingDoctrine = 1, sandboxCount = 1080, selectedSlot = 0, selectedHero = 0,
    relicIndex = 0, codexPage = 0
  var sandboxCustom = false, sandboxMirror = false, paused = false, message = "", lastRecruit: Int?,
    reward = "", battle: Battle?
  var encounterMode: Mode = .campaign, encounterStep = 1
  var revision = 0, dirty = false
  let archive: Archive?
  init(_ archive: Archive? = nil) throws {
    self.archive = archive
    book = try archive?.read() ?? Chronicle()
    selectedHero = book.roster[0]
  }
  func change(_ message: String = "") {
    self.message = message
    revision &+= 1
  }
  func save(_ info: String) {
    dirty = true
    do {
      try archive?.write(book)
      dirty = false
      change(info)
    } catch { change("\(info) · 写入失败：\(error.localizedDescription)") }
  }
  var available: [Int] { cheats.heroes ? Array(champions.indices) : book.roster }
  func go(_ target: Page) {
    page = target
    change()
  }
  func select(_ n: Int) {
    guard (1...72).contains(n) else { return }
    guard cheats.travel || n <= book.frontier else {
      change("此地尚未解锁 · 先攻克第 \(book.frontier) 关")
      return
    }
    book.selected = n
    mode = .campaign
    save(Stage(number: n).title)
  }
  func spend(_ price: Int, gem: Bool = false) -> Bool {
    if gem ? cheats.crystal : cheats.gold { return true }
    guard (gem ? book.crystal : book.gold) >= price else {
      change(gem ? "水晶不足" : "金币不足")
      return false
    }
    if gem { book.crystal -= price } else { book.gold -= price }
    return true
  }
  @discardableResult func recruit() -> Int? {
    guard spend(12, gem: true) else { return nil }
    let rare = book.pity >= 7 || book.roll(100) < 19
    let pool = champions.filter { $0.stars == (rare ? 4 : 3) }
    let h = pool[book.roll(pool.count)].id
    let duplicate = book.roster.contains(h)
    if duplicate { book.gold += 120 } else { book.roster.append(h) }
    book.pity = rare ? 0 : book.pity + 1
    lastRecruit = h
    save(duplicate ? "重逢 \(champions[h].name) · 获得 120 金币" : "\(champions[h].name) 加入军团")
    return h
  }
  func deploy(_ hero: Int, to slot: Int) {
    guard book.slots.indices.contains(slot), available.contains(hero) else { return }
    if let old = book.slots.firstIndex(of: hero) {
      book.slots.swapAt(old, slot)
    } else {
      book.slots[slot] = hero
    }
    save("阵位已保存")
  }
  func swap(_ a: Int, _ b: Int) {
    guard book.slots.indices.contains(a), book.slots.indices.contains(b) else { return }
    book.slots.swapAt(a, b)
    save("阵位已交换")
  }
  func equip() {
    guard book.inventory.indices.contains(relicIndex), available.contains(selectedHero) else {
      return
    }
    for i in book.inventory.indices where book.inventory[i].bearer == selectedHero {
      book.inventory[i].bearer = nil
    }
    book.inventory[relicIndex].bearer = selectedHero
    save("已装备给 \(champions[selectedHero].name)")
  }
  var forgePrice: Int {
    book.inventory.indices.contains(relicIndex) ? 100 + book.inventory[relicIndex].level * 60 : 0
  }
  func forge() {
    guard book.inventory.indices.contains(relicIndex), book.inventory[relicIndex].level < 10,
      spend(forgePrice)
    else { return }
    book.inventory[relicIndex].level += 1
    save("锻造成功")
  }
  func promote() {
    let c = champions[selectedHero].corps.rawValue
    let g = book.grades[c]
    guard g < 2, spend((g + 1) * 280) else { return }
    book.grades[c] += 1
    save("兵团已进阶")
  }
  func army(_ idx: Int, count: Int, grade: Int) -> [Muster] {
    let d = doctrines[idx]
    return d.ids.indices.map { i in
      Muster(
        hero: d.ids[i], slot: d.slots[i],
        quantity: count / d.ids.count + (i < count % d.ids.count ? 1 : 0), grade: grade, gear: 0)
    }
  }
  @discardableResult func start(seed: UInt64? = nil) -> Bool {
    let stage = Stage(number: book.selected)
    let deployed = book.slots.enumerated().filter { available.contains($0.element) }
    guard !deployed.isEmpty || mode == .sandbox else {
      change("请先至少部署一位英雄")
      return false
    }
    let left: [Muster]
    let right: [Muster]
    let strength: Float
    if mode == .sandbox {
      let half = sandboxCount / 2
      if sandboxCustom && !deployed.isEmpty {
        left = deployed.enumerated().map { i, pair in
          let id = pair.element
          return Muster(
            hero: id, slot: pair.offset,
            quantity: half / deployed.count + (i < half % deployed.count ? 1 : 0),
            grade: book.grades[champions[id].corps.rawValue],
            gear: book.inventory.first { $0.bearer == id }?.bonus ?? 0)
        }
      } else {
        left = army(doctrine, count: half, grade: 1)
      }
      right = sandboxMirror ? left : army(opposingDoctrine, count: sandboxCount - half, grade: 1)
      strength = 1
    } else {
      left = deployed.map { slot, id in
        let g = book.grades[champions[id].corps.rawValue]
        return Muster(
          hero: id, slot: slot, quantity: 42 + g * 5, grade: g,
          gear: book.inventory.first { $0.bearer == id }?.bonus ?? 0)
      }
      let d: Int
      let count: Int
      switch mode {
      case .campaign:
        d = (book.selected * 7 + stage.chapter) % doctrines.count
        count = 310 + book.selected * 4 + (stage.boss ? 64 : 0)
        strength = stage.threat
      case .expedition:
        d = (book.depth * 5) % doctrines.count
        count = min(1000, 350 + book.depth * 21)
        strength = 1 + Float(book.depth) * 0.035
      default:
        d = doctrine
        count = 432
        strength = 1.04
      }
      right = army(d, count: count, grade: mode == .campaign ? stage.chapter / 3 : 0)
    }
    encounterMode = mode
    encounterStep = mode == .expedition ? book.depth : book.selected
    let randomSeed = seed ?? UInt64.random(in: 1...UInt64.max)
    battle = Battle(
      left: left, right: right, strength: strength, boss: mode == .campaign && stage.boss,
      seed: randomSeed, region: mode == .campaign ? stage.chapter : nil)
    paused = false
    reward = ""
    go(.battle)
    return true
  }
  func tick(_ dt: Float) {
    guard page == .battle, !paused, let b = battle else { return }
    for _ in 0..<cheats.speed {
      b.advance(dt, cheats: cheats)
      if b.winner != nil {
        settle()
        break
      }
    }
  }
  func settle() {
    guard page == .battle, let b = battle, let side = b.winner else { return }
    page = .result
    guard encounterMode != .sandbox else {
      reward = "自由演兵 · 本场无消耗"
      change()
      return
    }
    guard side == 0 else {
      reward = "军团已归营 · 可重新调整阵型"
      change()
      return
    }
    let step = encounterStep
    let coins = 100 + step * 4
    let gems = 4 + step % 5
    book.gold += coins
    book.crystal += gems
    let grade = min(3, (book.roll(100) < 12 ? 2 : book.roll(2)) + (step % 12 == 0 ? 1 : 0))
    let item = Relic(serial: book.serial, kind: book.roll(6), grade: grade, level: 0, bearer: nil)
    book.serial += 1
    book.inventory.append(item)
    switch encounterMode {
    case .campaign:
      book.cleared.insert(step)
      while book.frontier < 72 && book.cleared.contains(book.frontier) { book.frontier += 1 }
    case .expedition: book.depth += 1
    case .arena: book.arenaWins += 1
    case .sandbox: break
    }
    reward = "+\(coins) 金币    +\(gems) 水晶    \(item.gradeName) · \(item.name)"
    save(reward)
  }
  func ability(_ index: Int) {
    guard page == .battle, !paused, let battle else { return }
    let ok = battle.cast(index, free: cheats.morale)
    change(ok ? "" : "士气不足")
  }
}
