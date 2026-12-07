import AppKit
import GameCore

extension Canvas {
  func sigil(_ x: Double, _ y: Double, _ s: Double, _ id: Int, _ c: Int) {
    let shapes: [[(Int, Int)]] = [
      [(2, 14), (12, 4), (15, 7), (12, 10), (7, 5), (10, 2), (13, 5)],
      [(11, 1), (4, 9), (9, 9), (5, 16), (14, 6), (9, 7), (11, 1)],
      [(2, 7), (8, 12), (14, 7), (14, 3), (11, 7), (8, 9), (5, 7), (2, 3), (2, 7)],
      [(8, 1), (8, 15), (8, 8), (2, 4), (14, 12), (8, 8), (14, 4), (2, 12)],
      [(2, 3), (8, 1), (14, 3), (13, 10), (8, 15), (3, 10), (2, 3)],
      [
        (8, 1), (12, 6), (11, 9), (15, 6), (15, 11), (11, 15), (5, 15), (2, 11), (4, 5), (6, 9),
        (8, 1),
      ],
      [
        (6, 2), (10, 2), (10, 6), (14, 6), (14, 10), (10, 10), (10, 14), (6, 14), (6, 10), (2, 10),
        (2, 6), (6, 6), (6, 2),
      ],
      [(1, 11), (5, 10), (6, 5), (9, 14), (11, 7), (15, 7)],
      [(2, 4), (8, 8), (2, 12), (7, 12), (14, 8), (7, 4), (2, 4)],
      [(2, 14), (13, 3), (9, 3), (14, 2), (13, 7)],
      [(3, 15), (13, 3), (10, 2), (6, 3), (3, 7), (7, 5), (11, 5)],
      [(3, 6), (6, 7), (11, 5), (14, 2), (14, 10), (10, 9), (6, 10), (4, 13), (2, 12), (3, 6)],
    ]
    let scale = s / 16
    line(
      shapes[id % 12].map { pt(x + Double($0.0) * scale, y + Double($0.1) * scale) }, c,
      max(1, 1.35 * scale))
  }
  func crystal(_ x: Double, _ foot: Double, _ size: Double, _ ward: Bool) {
    let s = size / 64
    let y = foot
    func pts(_ v: [(Int, Int)]) -> [CGPoint] {
      v.map { pt(x + Double($0.0) * s, y + Double($0.1) * s) }
    }
    oval(x - 30 * s, y - 7 * s, 60 * s, 11 * s, 0x152d32, 0.46)
    poly(
      pts([(-26, 0), (-22, -8), (-15, -10), (-11, -17), (12, -17), (16, -10), (23, -9), (28, 0)]),
      0x4a555a)
    rect(x - 18 * s, y - 8 * s, 37 * s, 3 * s, 0xa7a899)
    let bob = sin(ui.time * 2) * 1.6 * s
    cg.saveGState()
    cg.translateBy(x: 0, y: bob)
    poly(pts([(-15, -38), (0, -62), (15, -38), (1, -14)]), 0x316c75)
    poly(pts([(-15, -38), (0, -62), (-3, -36), (1, -14)]), 0x80ece4)
    poly(pts([(0, -62), (15, -38), (-3, -36)]), 0xc9fff4)
    poly(pts([(-3, -36), (15, -38), (1, -14)]), 0x45b8c2)
    cg.restoreGState()
    if ward { oval(x - 36 * s, y - 76 * s, 72 * s, 78 * s, teal, 0.22) }
  }
  func menu() {
    img(art.worlds[0], 0, 0, 1152, 510)
    for (id, x, y, size) in [
      (3, 597, 442, 108), (8, 1040, 438, 154), (1, 617, 469, 136), (2, 1045, 480, 123),
    ] {
      sprite(id, Int(ui.time * 3) % 4, Double(x), Double(y), Double(size))
    }
    oval(678, 445, 223, 32, 0x24222a, 0.40)
    img(art.chieftain, 658, 157 + sin(ui.time * 1.7) * 1.3, 313, 313)
    gradient(
      CGRect(x: 0, y: 0, width: 815, height: 510), color(bg).withAlphaComponent(0.98),
      color(bg).withAlphaComponent(0))
    gradient(
      CGRect(x: 0, y: 360, width: 1152, height: 150), color(bg).withAlphaComponent(0), color(bg),
      true)
    sigil(40, 31, 25, 1, gold)
    words("北境战记", 78, 29, 18, light, "bold")
    words("N O R T H E R N   S A G A", 180, 34, 11, gold, "mono")
    button(988, 25, 126, 38, "操作与图鉴", .guide)
    words("野蛮人大战僵尸", 45, 107, 24, 0xf5ce92, "serif")
    words("Hammer", 39, 133, 94, light, "title")
    words("of Thor", 41, 221, 88, light, "title")
    rect(47, 329, 46, 3, gold)
    words("守住魔法宝石，率领军团迎击亡者。", 46, 349, 20, light)
    button(46, 407, 198, 50, "进入战役   ›", .campaign, true)
    button(255, 407, 145, 50, "无尽生存", .survival)
    button(411, 407, 130, 50, "军需工坊", .store)
    words("六境征途", 40, 510, 29, light, "serif")
    words("C A M P A I G N   A T L A S", 200, 523, 11, gold, "mono")
    words(
      String(format: "战役进度   %02d / 50", ui.game.progress.highest), 858, 518, 15, muted, "mono",
      254, .right)
    for (i, realm) in Realm.all.enumerated() {
      let x = 40 + Double(i) * 180
      let w = 171.0
      img(art.worlds[i], x, 563, w, 77)
      gradient(
        CGRect(x: x, y: 598, width: w, height: 42), .clear, color(bg).withAlphaComponent(0.82), true
      )
      words(String(format: "%02d – %02d", realm.start, realm.end), x + 9, 611, 12, light, "mono")
      words(realm.name, x + 3, 648, 18, i == 0 ? gold : light, "bold")
      if ui.game.progress.highest >= realm.start { hit(x, 563, w, 116, .jump(realm.start)) }
      rect(x, 684, w, 2, ui.game.progress.highest >= realm.start ? gold : edge)
    }
  }
  func weather(_ realm: Int, _ time: Double) {
    let colors = [0xf0c275, 0xb1c7d6, 0xffb665, 0xf1fffb, 0xdbf6a7, 0xf38e83]
    cg.saveGState()
    cg.clip(to: CGRect(x: 0, y: 86, width: 1152, height: 435))
    for i in 0..<44 {
      let seed = Double(i)
      let speed = [14.0, 175, 36, 40, 7, 29][realm]
      let sign = realm == 2 || realm == 4 ? -1.0 : 1.0
      let x = (seed * 197 + sin(time * 0.8 + seed) * 9 + time * (realm == 1 ? -28 : 5))
        .truncatingRemainder(dividingBy: 1155)
      let y = 86 + (seed * 71 + 435 + sign * time * speed).truncatingRemainder(dividingBy: 435)
      if realm == 1 {
        line([pt(x, y), pt(x - 2, y + 9)], colors[realm], 1, 0.57)
      } else {
        rect(
          x, y, realm == 0 ? 5 : 3, realm == 3 ? 3 : 2, colors[realm],
          0.5 + 0.4 * abs(sin(time + seed)))
      }
    }
    cg.restoreGState()
  }
  func battle() {
    let g = ui.game
    let b = g.battle
    let s = g.stage
    let r = Realm.all[s.realm]
    rect(0, 0, 1152, 85, bg)
    words(r.english, 28, 12, 12, gold, "mono")
    words(r.name, 26, 30, 29, light, "serif")
    words(g.progress.endless ? "生存波次" : "战役关卡", 251, 13, 12, muted)
    words(
      String(format: g.progress.endless ? "%03d" : "%02d / 50", b.level), 250, 33, 23, light, "mono"
    )
    words("宝石", 415, 16, 13, teal)
    words("\(Int(b.gem))", 470, 12, 17, light, "mono")
    bar(415, 48, 132, b.gem / g.maxGem, teal, 7)
    words("英雄  Lv.\(g.heroLevel)", 589, 14, 13, muted)
    bar(590, 48, 120, b.heroHP / g.maxHero, 0xdd9269, 7)
    words("金币", 752, 14, 13, muted)
    words(g.cheats.gold ? "∞" : "\(g.gold)", 751, 34, 20, gold, "mono")
    button(853, 23, 82, 39, "工坊", .store)
    button(944, 23, 82, 39, b.result == .active && g.paused ? "继续" : "暂停", .pause)
    button(1035, 23, 89, 39, "营地", .menu)
    cg.saveGState()
    cg.clip(to: CGRect(x: 0, y: 84, width: 1152, height: 436))
    if let blast = g.effects.last(where: { ["storm", "quake", "boss", "swing"].contains($0.kind) }),
      blast.life > 0.42
    {
      cg.translateBy(x: sin(ui.time * 83) * 2.5, y: cos(ui.time * 77) * 1.6)
    }
    img(art.landscape(s.realm, b.heroX), -3, 82, 1158, 440)
    weather(s.realm, ui.time)
    func xx(_ v: Double) -> Double { 34 + 10.68 * v }
    func foot(_ lane: Int) -> Double { 388 + Double(lane) * 21 }
    crystal(xx(6), 445, 91, b.shield > 0 || g.cheats.gem)
    let troops = (b.allies + b.foes).sorted { ($0.lane, $0.id) < ($1.lane, $1.id) }
    for lane in 0..<5 {
      for a in troops where a.lane == lane {
        let boss = a.art >= 51
        let size = boss ? 157.0 : (a.art < 42 && [8, 9, 12, 13].contains(a.art % 14) ? 88 : 77)
        let x = xx(a.x)
        let y = foot(lane)
        oval(x - size * 0.29, y - size * 0.13, size * 0.57, size * 0.14, 0x24232a, 0.30)
        let frame = a.action > 0 ? 4 : Int(b.time * (a.stun > 0 ? 0 : 4) + Double(a.id)) % 4
        sprite(a.art, frame, x, y, size)
        if a.hp < a.maximum || boss {
          bar(x - 19, y - size + 4, 38, a.hp / a.maximum, a.art >= 43 ? 0xf08676 : teal, 3)
        }
        if a.slow > 0 || a.stun > 0 { sigil(x - 8, y - size + 8, 14, 3, 0xafe4ff) }
        if a.flash > 0 {
          line(
            [pt(x - 10, y - size * 0.64), pt(x + 14, y - size * 0.43)], light, 3, a.flash / 0.13)
        }
      }
      if lane == 2 && b.down <= 0 {
        oval(xx(b.heroX) - 45, foot(2) - 14, 90, 17, 0x28232c, 0.38)
        sprite(
          42, b.swingPose > 0 ? 4 : Int(b.time * (abs(g.movement) > 0.1 ? 7 : 1.7)) % 4,
          xx(b.heroX), foot(2) + 7, 132)
        let hx = xx(b.heroX)
        poly([pt(hx - 4, foot(2) - 132), pt(hx + 4, foot(2) - 132), pt(hx, foot(2) - 127)], gold)
      }
    }
    for e in g.effects {
      let x = xx(e.to)
      let start = xx(e.from)
      let y = foot(e.lane) - 40
      switch e.kind {
      case "growl": break
      case "hit":
        if e.life > 0.14 {
          words(
            "\(e.amount)", x + Double(e.id % 3) * 5, y - 30 - (0.62 - e.life) * 33, 14, 0x28232a,
            "mono")
          words(
            "\(e.amount)", x - 1 + Double(e.id % 3) * 5, y - 32 - (0.62 - e.life) * 33, 14,
            0xffe7ab, "mono")
        }
      case "storm", "ice":
        let targets = e.kind == "storm" ? Array(b.foes.prefix(7).map { xx($0.x) }) : [x]
        for (j, target) in (targets.isEmpty ? [x] : targets).enumerated() {
          let xx = e.kind == "storm" ? target - 30 : start
          let yy = e.kind == "storm" ? 78.0 : y - 5
          var bolts = [CGPoint]()
          for k in 0...8 {
            let t = Double(k) / 8
            let off =
              k == 0 || k == 8 ? 0.0 : sin(Double(e.id + j + k) * 47 + floor(e.life * 12)) * 15
            bolts.append(pt(xx + (target - xx) * t + off, yy + (y - yy) * t))
          }
          line(bolts, 0x75b8ff, 8, 0.50)
          line(bolts, 0xe1ffff, 2.5)
        }
      case "throw", "arrow", "shot", "shell", "flame", "toxin", "volley", "dash":
        let t = min(
          1, max(0, 1 - e.life / (["throw", "volley", "dash"].contains(e.kind) ? 0.8 : 0.25)))
        let px = start + (x - start) * t
        let py = y - sin(t * Double.pi) * 22
        let c =
          e.kind == "flame" || e.kind == "shell" ? 0xffa45f : (e.kind == "toxin" ? 0x9ed691 : gold)
        line([pt(px - 17, py + 3), pt(px, py)], c, 3)
        if e.kind == "throw" { sigil(px - 12, py - 13, 25, 0, light) }
      case "slash", "swing":
        line(
          [
            pt(start + 6, y - 22), pt(start + 23, y - 28), pt(start + 41, y - 13),
            pt(start + 46, y + 5),
          ], 0xffdc99, 3, 0.85)
      default:
        let c = ["fire", "boss", "rage"].contains(e.kind) ? 0xffa472 : teal
        for j in 0..<13 {
          let a = Double(j) * 2 * Double.pi / 13
          let r = (1 - e.life) * 54
          rect(x + cos(a) * r, y + sin(a) * r, 4, 4, c)
        }
      }
    }
    if ui.aiming || ui.drag != nil {
      let x = xx(ui.aim)
      let y = ui.drag?.y ?? 449
      line([pt(x - 15, y - 4), pt(x - 15, y + 4), pt(x - 7, y + 4)], teal, 2)
      line([pt(x + 7, y + 4), pt(x + 15, y + 4), pt(x + 15, y - 4)], teal, 2)
    }
    cg.restoreGState()
    rect(18, 99, 222, 48, 0x17232b, 0.82)
    rect(18, 99, 3, 48, gold)
    words(r.landmark, 30, 102, 16, light, "bold")
    words("来袭  \(b.sent)/\(s.count)     击败  \(b.kills)", 30, 127, 11, 0xd4dad1, "mono")
    if let boss = b.foes.first(where: { $0.art >= 51 }) {
      rect(399, 99, 354, 44, bg, 0.88)
      words(r.boss, 399, 101, 17, gold, "serif", 354, .center)
      bar(414, 132, 324, boss.hp / boss.maximum, 0xe27a71)
    }
    rect(0, 520, 1152, 200, bg)
    rect(0, 520, 1152, 2, 0x776745)
    words("军团招募", 24, 532, 20, light, "serif")
    words("编队 \(ui.squad+1)/7", 155, 539, 12, muted)
    button(548, 531, 48, 31, "‹  [", .pageUnits(-1))
    button(602, 531, 48, 31, "]  ›", .pageUnits(1))
    for slot in 0..<6 {
      let id = ui.squad * 6 + slot
      let u = UnitType.all[id]
      let x = 24 + Double(slot) * 105
      rect(x, 573, 98, 104, plate)
      border(x, 573, 98, 104, edge)
      words("\(slot+1)", x + 5, 576, 11, muted, "mono")
      sprite(id, 0, x + 50, 635, 58)
      words(u.name, x, 633, 14, light, "bold", 98, .center)
      words("◈ \(g.unitCost(id))", x, 654, 12, gold, "mono", 98, .center)
      hit(x, 573, 98, 104, .recruit(id))
    }
    rect(677, 535, 1, 143, edge)
    words("雷神符文", 700, 532, 20, light, "serif")
    button(1016, 531, 46, 31, "‹", .pageRunes(-1))
    button(1068, 531, 57, 31, "Tab ›", .pageRunes(1))
    for slot in 0..<3 {
      let id = ui.spells * 3 + slot
      let x = 700 + Double(slot) * 142
      rect(x, 573, 134, 104, plate)
      border(x, 573, 134, 104, id == ui.armed ? gold : edge)
      words(["Q", "E", "R"][slot], x + 7, 578, 12, muted, "mono")
      sigil(x + 50, 584, 32, id, [gold, teal, 0xeaa384][slot])
      words(Rune.all[id].name, x, 627, 16, light, "bold", 134, .center)
      let cd = b.cooldowns[id]
      words(
        cd > 0 && !g.cheats.cooldown ? String(format: "%.1f s", cd) : "就绪", x, 653, 12,
        cd > 0 && !g.cheats.cooldown ? muted : teal, "ui", 134, .center)
      hit(x, 573, 134, 104, .cast(id))
    }
    words("A / D  移动      J  挥锤      Shift  冲锋      鼠标点按或拖动  释放已选符文", 25, 693, 13, muted)
    words("G  战地手册", 936, 693, 13, teal, "ui", 187, .right)
    if g.paused || b.result != .active {
      rect(0, 84, 1152, 436, 0x101a20, 0.61)
      rect(352, 184, 448, 220, bg)
      border(352, 184, 448, 220, gold)
      let title =
        b.result == .clear
        ? (b.level == 50 && !g.progress.endless ? "六境凯旋" : "战线已守住")
        : (b.result == .defeat ? "宝石失守" : "战斗暂停")
      words(title, 352, 218, 35, light, "serif", 448, .center)
      words(
        b.result == .clear ? "战利品已收入行囊" : "\(r.name)  ·  第 \(b.level) 关", 352, 280, 16, muted, "ui",
        448, .center)
      ui.hits = []
      button(388, 335, 172, 42, "返回营地", .menu)
      button(
        575, 335, 189, 42,
        b.result == .clear
          ? (b.level == 50 && !g.progress.endless ? "返回营地" : "下一波")
          : (b.result == .defeat ? "重整军团" : "继续战斗"), b.result == .active ? .pause : .next, true)
    }
  }
}
