import AppKit
import QuartzCore

func require(_ test: @autoclosure () -> Bool, _ label: String) throws {
  if !test() { throw GameError.message(label) }
}
@discardableResult func checks() throws -> String {
  let temp = FileManager.default.temporaryDirectory.appendingPathComponent(
    "mw-self-\(UUID().uuidString)")
  defer { try? FileManager.default.removeItem(at: temp) }
  let a = Archive(temp.appendingPathComponent("chronicle.json"))
  let g = try Campaign(a)
  let sc = Scenes(g)
  let o = Orders(g, sc)
  try require(
    champions.count == 48 && Set(champions.map(\.name)).count == 48
      && Set(champions.map(\.skill)).count == 48, "英雄名册")
  try require(
    Stage.all.count == 72 && Stage.all.filter(\.boss).count == 6 && doctrines.count == 24, "战役内容")
  try require(
    Corps.allCases.allSatisfy {
      $0.ranks.count == 3 && $0.prey.count == 2 && $0.counter($0.prey[0]) > 1.5
    }, "兵种克制")
  for _ in 0..<8 { _ = g.recruit() }
  try require(g.book.crystal == 8, "招募余额")
  o.run("flag.1")
  g.book.pity = 7
  o.run("recruit")
  try require(
    champions[g.lastRecruit!].stars == 4 && g.book.pity == 0 && g.book.crystal == 8, "保底/无限水晶")
  o.run("flag.0")
  let coins = g.book.gold
  o.run("forge")
  o.run("promote")
  try require(g.book.inventory[0].level == 1 && g.book.gold == coins, "锻造/无限金币")
  g.selectedHero = 0
  o.run("equip")
  try require(g.book.inventory[0].bearer == 0, "穿戴")
  let reserve = g.available
  o.run("flag.3")
  try require(g.available.count == 48, "图鉴解锁")
  g.deploy(47, to: 0)
  o.run("flag.3")
  try require(g.available == reserve, "临时名册")
  g.select(72)
  try require(g.book.selected == 1, "锁关")
  o.run("flag.5")
  g.select(72)
  try require(g.book.selected == 72, "选关")
  let saved = try a.read()
  try require(
    saved.selected == 72 && saved.inventory == g.book.inventory && saved.slots == g.book.slots,
    "存档恢复")
  g.mode = .sandbox
  g.sandboxCount = 1080
  g.doctrine = 4
  g.opposingDoctrine = 16
  try require(g.start(seed: 17), "无法开战")
  let b = g.battle!
  try require(b.fighters.count == 1080 && b.records.count == 16, "独立兵团")
  o.run("flag.2")
  o.run("flag.4")
  o.run("speed.3")
  let start = b.fighters.map(\.hp)
  let pos = b.fighters.map(\.pos)
  for _ in 0..<200 { g.tick(1 / 60) }
  for _ in 0..<5 { o.run("cast.0") }
  o.run("cast.1")
  o.run("cast.2")
  try require(
    g.battle === b && b.time > 9.9 && b.morale >= 99
      && zip(b.fighters, start).allSatisfy { $0.0.team == 1 || $0.0.hp == $0.1 }, "实时无敌/士气/倍速")
  try require(
    zip(b.fighters, pos).contains { $0.0.pos != $0.1 } && b.records.contains { $0.dealt > 0 },
    "战斗未产生接战")
  let old = b.time
  o.run("pause")
  g.tick(1 / 60)
  try require(b.time == old, "暂停")
  o.run("pause")
  o.run("flag.4")
  o.run("flag.2")
  let before = g.book.inventory.count
  for _ in 0..<3200 where g.page == .battle { g.tick(1 / 60) }
  try require(g.page == .result && g.book.inventory.count == before, "沙盒结算/超时")
  let damage = b.records.reduce(Float(0)) { $0 + $1.dealt }
  let tank = b.records.reduce(Float(0)) { $0 + $1.taken }
  try require(abs(damage - tank) < max(1, damage * 0.0002), "战报守恒")
  return
    "PASS 48 heroes · 10 branches · 72 stages · 24 doctrines · pity / forge / archive / hot cheats / 1080 agents / battle report"
}
@MainActor func demo(_ scene: String, _ scale: Int, _ url: URL) throws {
  let g = try Campaign()
  let sc = Scenes(g)
  g.book.seed = 0x16ee32
  switch scene {
  case "icon":
    try Images.export(Images.icon, url)
    return
  case "map": g.go(.map)
  case "formation": g.go(.formation)
  case "tavern":
    g.book.pity = 7
    _ = g.recruit()
    g.go(.tavern)
  case "heroes":
    g.codexPage = 1
    g.go(.codex)
  case "codex", "help": g.go(.codex)
  case "cheats": g.go(.cheats)
  case "forge": g.go(.forge)
  case "modes":
    g.mode = .sandbox
    g.go(.modes)
  case "battle", "meteor", "result", "stats":
    g.mode = .sandbox
    g.sandboxCount = 1800
    g.sandboxCustom = true
    g.doctrine = 23
    g.opposingDoctrine = 16
    _ = g.start(seed: 175)
    let b = g.battle!
    if scene == "result" || scene == "stats" {
      while g.page == .battle { g.tick(1 / 60) }
    } else {
      for _ in 0..<465 { g.tick(1 / 60) }
      if scene == "meteor" {
        g.cheats.morale = true
        g.ability(1)
        g.ability(0)
        for _ in 0..<14 { g.tick(1 / 60) }
      }
      print(
        "live snapshot: \(b.living.reduce(0,+)) survivors / \(b.fighters.count) deployed · \(String(format:"%.2f",b.time))s"
      )
    }
  default: throw GameError.message("未知场景：\(scene)")
  }
  if g.page == .codex || g.page == .cheats {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let panel = HiddenManual(g.page, Orders(g, sc))
    try Images.export(panel.capture(scale), url)
    return
  }
  let r = try LegionRenderer(sc)
  try Images.export(r.capture(scale: scale), url)
}
func benchmark(_ units: Int, _ frames: Int, _ scale: Int, _ hz: Int) throws {
  let g = try Campaign()
  let sc = Scenes(g)
  g.mode = .sandbox
  g.sandboxCount = units
  g.doctrine = 5
  g.opposingDoctrine = 4
  _ = g.start(seed: 175)
  let b = g.battle!
  let r = try LegionRenderer(sc)
  let tex = try r.target(width: 1200 * scale, height: 760 * scale)
  for _ in 0..<240 { g.tick(1 / 60) }
  g.cheats.morale = true
  g.ability(0)
  let high = b.living.reduce(0, +)
  for _ in 0..<8 { try r.render(to: tex, wait: true) }
  var wall = [Double]()
  var core = [Double]()
  var gpu = [Double]()
  var acc = 0.0
  for i in 0..<frames {
    let a = CACurrentMediaTime()
    // The same 60 Hz fixed-step accumulator and synchronous completed GPU frames.
    acc += 1 / Double(hz)
    while acc >= 1.0 / 60 {
      g.tick(1 / 60)
      acc -= 1.0 / 60
    }
    if i % 91 == 70 { g.ability((i / 91) % 3) }
    let m = CACurrentMediaTime()
    let cmd = try r.render(to: tex, wait: true)
    let z = CACurrentMediaTime()
    wall.append((z - a) * 1000)
    core.append((m - a) * 1000)
    gpu.append(max(0, cmd.gpuEndTime - cmd.gpuStartTime) * 1000)
  }
  func report(_ list: [Double]) -> String {
    let s = list.sorted()
    return String(
      format: "median %.2f p95 %.2f p99 %.2f max %.2f", s[s.count / 2],
      s[Int(Double(s.count - 1) * 0.95)], s[Int(Double(s.count - 1) * 0.99)], s.last!)
  }
  print(
    "GPU \(r.device.name) | \(tex.width)×\(tex.height) | \(frames) frames | \(hz) Hz timeline | alive \(high)→\(b.living.reduce(0,+)) / \(units)"
  )
  print("simulation ms \(report(core))\nGPU ms \(report(gpu))\nend-to-end ms \(report(wall))")
  print(
    "within 8.33 ms \(wall.filter{$0<=1000/120}.count)/\(frames) | within 16.67 ms \(wall.filter{$0<=1000/60}.count)/\(frames)"
  )
}

func auditCampaign() throws -> String {
  let g = try Campaign()
  g.cheats.travel = true
  for stage in Stage.all {
    g.select(stage.number)
    _ = g.start(seed: UInt64(stage.number))
    let b = g.battle!
    try require(
      b.region == stage.chapter && b.living[1] == 310 + stage.number * 4 + (stage.boss ? 64 : 0),
      "关卡部署 \(stage.number)")
  }
  for d in doctrines.indices {
    g.mode = .arena
    g.doctrine = d
    _ = g.start(seed: UInt64(d + 1))
    try require(
      g.battle!.records.filter { $0.team == 1 }.map(\.hero) == doctrines[d].ids, "竞技场阵型 \(d)")
  }
  g.cheats = Cheats()
  g.select(1)
  _ = g.start(seed: 891)
  let first = g.battle!
  let before = g.book.gold
  while g.page == .battle {
    if first.tick % 75 == 0 && first.time > 5 && first.morale >= 30 {
      g.ability(first.tick % 150 == 0 ? 0 : 1)
    }
    g.tick(1 / 60)
  }
  try require(
    first.winner == 0 && g.book.frontier == 2 && g.book.inventory.count == 2
      && g.book.gold > before, "初始军团未能完成第一关")
  let item = g.book.inventory.count - 1
  g.relicIndex = item
  g.selectedHero = 2
  g.equip()
  g.forge()
  try require(g.book.inventory[item].bearer == 2 && g.book.inventory[item].level == 1, "战利品回流")
  var outcomes = [String]()
  for mode in [Mode.arena, .expedition] {
    g.mode = mode
    g.doctrine = 0
    _ = g.start(seed: 82)
    while g.page == .battle {
      if let b = g.battle, b.tick % 60 == 0 && b.time > 5 && b.morale >= 30 { g.ability(0) }
      g.tick(1 / 60)
    }
    outcomes.append("\(mode.rawValue) \(g.battle!.winner==0 ? "胜":"负")")
  }
  return
    "PASS 72 playable deployments, six boss guards, 24 AI armies; stage 1 won in \(Int(first.time))s; awarded, equipped and forged drop; "
    + outcomes.joined(separator: " / ")
}
