import AppKit

let route: [(CGFloat, CGFloat)] = [
  (90, 502), (167, 463), (243, 503), (307, 425), (245, 351), (342, 302), (425, 341), (499, 281),
  (578, 321), (634, 243), (719, 261), (790, 186),
]
final class Scenes {
  let game: Campaign
  var chapter: Int, benchPage = 0, reportPage = 0, reportSide = 0
  init(_ game: Campaign) {
    self.game = game
    chapter = game.book.chapter
  }
  func frame(_ page: Page, scale: Int = 2) -> FrameArt {
    paperFrame(scale: scale) { p in
      if page == .battle {
        battleHUD(p)
        return
      }
      let art =
        page == .tavern
        ? Images.inn
        : (page == .formation || page == .result
          ? Images.field : (page == .map && chapter > 0 ? Images.provinces[chapter] : Images.realm))
      p.image(art, Box(0, 0, 1200, 760), cover: true)
      if page != .map && page != .tavern { p.fill(Box(0, 0, 1200, 760), deep, 0.84) }
      if page == .tavern { p.fill(Box(0, 0, 1200, 760), deep, 0.10) }
      switch page {
      case .map: map(p)
      case .formation: formation(p)
      case .tavern: tavern(p)
      case .forge: forge(p)
      case .modes: modes(p)
      case .result: result(p)
      case .codex: codex(p)
      case .cheats: cheats(p)
      default: break
      }
      header(p, page)
      if [.map, .formation, .tavern, .forge, .modes, .result].contains(page) { nav(p, page) }
    }
  }
  func header(_ p: Paper, _ page: Page) {
    p.fill(Box(0, 0, 1200, 79), deep, 0.97)
    p.line(0, 78, 1200, 78, gold, width: 2)
    p.image(Images.icon, Box(20, 9, 60, 60))
    p.text("MINI WARRIORS", 94, 8, 22, gold, 330, "Baskerville-Bold")
    p.text("阿尔格斯军团志", 95, 39, 18, cream, 330, "Songti SC Bold")
    p.text("皇家军需处", 568, 24, 13, soft, 88)
    p.text("金币  " + (game.cheats.gold ? "∞" : "\(game.book.gold)"), 662, 21, 18, gold, 132)
    p.text(
      "水晶  " + (game.cheats.crystal ? "∞" : "\(game.book.crystal)"), 806, 21, 18, 0x9bd6df, 132)
    if page != .codex && page != .cheats {
      p.button("图鉴  ?", Box(954, 19, 93, 40), "help")
      p.button("秘籍  C", Box(1057, 19, 123, 40), "cheats")
    } else {
      p.text(
        page == .codex ? "FIELD MANUAL" : "QUARTERMASTER", 948, 24, 14, gold, 220,
        "AvenirNext-DemiBold", align: .right)
    }
  }
  func nav(_ p: Paper, _ page: Page) {
    p.fill(Box(0, 695, 1200, 65), deep, 0.98)
    p.line(0, 695, 1200, 695, gold)
    let tabs: [(Page, String)] = [
      (.map, "战役地图"), (.formation, "军团布阵"), (.tavern, "金狮酒馆"), (.forge, "皇家锻坊"), (.modes, "演武大厅"),
    ]
    for (i, t) in tabs.enumerated() {
      p.button(
        t.1, Box(CGFloat(22 + i * 137), 708, 128, 38), "nav." + t.0.rawValue, active: page == t.0)
    }
    p.text(
      game.message.isEmpty ? "阿尔格斯  ·  皇家远征军手记" : game.message, 720, 711, 14, gold, 456,
      align: .right)
  }
  func map(_ p: Paper) {
    p.panel(Box(24, 97, 362, 75))
    p.text(
      "ATLAS OF ALGERS    /    BOOK 0\(chapter+1)", 42, 107, 12, gold, 325, "AvenirNext-DemiBold")
    p.text(realms[chapter], 42, 128, 26, cream, 315, "Songti SC Bold")
    for i in 1..<route.count {
      let a = route[i - 1]
      let b = route[i]
      p.line(a.0, a.1, b.0, b.1, 0x503e2a, width: 6, alpha: 0.75)
      p.c.saveGState()
      p.c.setLineDash(phase: 0, lengths: [5, 5])
      p.line(a.0, a.1, b.0, b.1, gold, width: 3)
      p.c.restoreGState()
    }
    for (i, pos) in route.enumerated() {
      let n = chapter * 12 + i + 1
      let selected = n == game.book.selected
      let cleared = game.book.cleared.contains(n)
      let radius: CGFloat = selected || i == 11 ? 23 : 17
      let b = Box(pos.0 - radius, pos.1 - radius, radius * 2, radius * 2)
      if selected { p.fill(Box(b.x - 5, b.y - 5, b.w + 10, b.h + 10), 0xf9d184, 0.79, radius + 5) }
      p.fill(b, selected ? 0x286373 : cleared ? 0x496849 : i == 11 ? clay : 0x364344, 0.98, radius)
      p.edge(b, gold, 0.95, radius)
      p.text(
        String(format: "%02d", n), b.x, pos.1 - 11, 16, cream, b.w, "AvenirNext-Bold",
        align: .center)
      p.hits.append((b, "stage.\(n)"))
    }
    let s = Stage(number: game.book.selected)
    p.panel(Box(867, 100, 308, 563))
    p.head("CAMPAIGN  /  \(String(format:"%02d",s.number))", "王国战役", 889, 124)
    p.divider(889, 203, 264)
    p.text(realms[s.chapter], 889, 223, 17, gold, 262)
    p.text(s.title, 888, 257, 42, cream, 264, "Songti SC Bold")
    p.note(
      (s.boss ? "首领亲卫" : "当地地形") + " · " + favoredCorps[s.chapter].title + "攻击 +12%", 890, 328, 260)
    p.portrait(doctrines[(s.number * 7 + s.chapter) % 24].ids[0], Box(902, 355, 105, 105))
    p.text("守军战术", 1010, 373, 13, soft, 140)
    p.text(doctrines[(s.number * 7 + s.chapter) % 24].name, 1010, 398, 18, gold, 147)
    p.divider(889, 466, 264)
    p.note("已克复 \(game.book.cleared.count) / 72    ·    六卷战役", 890, 486, 262)
    p.button("整军出征  →", Box(889, 542, 264, 50), "prepare", primary: true)
    p.text("当前前线   第 \(game.book.frontier) 关", 889, 609, 13, soft, 264, align: .center)
    p.panel(Box(24, 604, 310, 59))
    p.button("‹", Box(33, 615, 39, 36), "chapter.-1")
    p.text("卷 \(chapter+1) / 6   ·   十二战役", 75, 620, 15, cream, 205, align: .center)
    p.button("›", Box(282, 615, 40, 36), "chapter.1")
  }
  func formation(_ p: Paper) {
    p.head("ORDER OF BATTLE", "军团布阵", 30, 97)
    p.note("拖动阵位交换英雄，也可点选阵位后从右侧入阵。", 31, 169, 780)
    p.text("后阵     →     接敌前线", 34, 209, 14, gold, 760)
    for slot in game.book.slots.indices {
      let col = slot % 5
      let row = slot / 5
      let id = game.book.slots[slot]
      let b = Box(CGFloat(31 + col * 151), CGFloat(242 + row * 99), 144, 92)
      p.fill(b, slot == game.selectedSlot ? 0x36595a : deep, 0.94, 6)
      p.edge(b, slot == game.selectedSlot ? gold : teal, 0.9, 6)
      if id >= 0 {
        p.portrait(id, Box(b.x + 4, b.y + 14, 60, 60))
        p.text(champions[id].name, b.x + 62, b.y + 19, 15, cream, 80)
        p.text(champions[id].corps.title, b.x + 69, b.y + 47, 12, gold, 67)
      } else {
        p.text("＋", b.x + 7, b.y + 24, 23, teal, b.w - 14, align: .center)
      }
      p.hits.append((b, "slot.\(slot)"))
    }
    p.panel(Box(802, 100, 372, 565))
    p.text("点将名册", 825, 118, 25, cream, 320, "Songti SC Bold")
    let ids = game.available
    let start = min(benchPage, max(0, (ids.count - 1) / 6)) * 6
    for (i, id) in ids.dropFirst(start).prefix(6).enumerated() {
      let b = Box(819, CGFloat(170 + i * 60), 336, 54)
      let h = champions[id]
      p.fill(b, game.selectedHero == id ? teal : deep, 0.82, 4)
      p.portrait(id, Box(b.x + 4, b.y + 1, 52, 52))
      p.text(h.name, b.x + 64, b.y + 3, 16, cream, 142)
      p.text("\(h.corps.title)  ·  \(h.skill)", b.x + 64, b.y + 28, 12, soft, 246)
      p.text(
        String(repeating: "★", count: h.stars), b.x + 211, b.y + 6, 13, gold, 111, align: .right)
      p.hits.append((b, "deploy.\(id)"))
    }
    p.button("‹", Box(820, 541, 43, 32), "bench.-1")
    p.text("第 \(start/6+1) 页", 870, 546, 13, soft, 233, align: .center)
    p.button("›", Box(1113, 541, 42, 32), "bench.1")
    p.button("开战  ·  \(game.mode.rawValue)", Box(820, 592, 335, 48), "fight", primary: true)
  }
  func tavern(_ p: Paper) {
    p.panel(Box(28, 535, 513, 123))
    p.head("THE GOLDEN LION", "金狮酒馆", 50, 554)
    p.note("远征军的下一位同伴，或许就在炉火旁。", 51, 626)
    p.panel(Box(770, 99, 404, 565))
    p.text("酒馆招募", 794, 122, 29, cream, 330, "Songti SC Bold")
    p.text("THE MUSTER ROLL", 795, 168, 12, gold, 322, "AvenirNext-DemiBold")
    let id = game.lastRecruit ?? 1
    let h = champions[id]
    p.fill(Box(795, 201, 354, 206), 0x324849, 1, 6)
    p.portrait(id, Box(795, 201, 354, 206))
    p.fill(Box(878, 374, 190, 30), deep, 0.82, 3)
    p.text(String(repeating: "★", count: h.stars), 804, 376, 18, gold, 336, align: .center)
    p.text(h.name + "  ·  " + h.english, 795, 416, 23, cream, 352, "Songti SC Bold", align: .center)
    p.text(h.corps.title + "     " + h.skill, 795, 461, 15, soft, 352, align: .center)
    p.divider(795, 502, 354)
    p.text("四星保底", 795, 519, 15, gold, 146)
    p.text("至多 \(8-game.book.pity) 次", 949, 519, 15, cream, 198, align: .right)
    p.button("举杯招募    ·    12 水晶", Box(795, 574, 354, 49), "recruit", primary: true)
    p.text("重复英雄折为 120 金币", 795, 635, 12, soft, 354, align: .center)
  }
  func forge(_ p: Paper) {
    p.head("THE ROYAL ARMOURY", "皇家锻坊", 30, 97)
    p.panel(Box(28, 198, 557, 455))
    p.panel(Box(609, 198, 563, 455))
    let item = game.book.inventory[game.relicIndex]
    let h = champions[game.selectedHero]
    p.text("军械库    \(game.relicIndex+1) / \(game.book.inventory.count)", 53, 221, 18, gold, 500)
    p.text(item.name, 53, 283, 46, cream, 500, "Songti SC Bold")
    p.text("\(item.gradeName)   ·   锻造 +\(item.level)", 55, 357, 20, gold, 500)
    p.note(
      "生命与攻击提升 \(Int((item.bonus*100).rounded()))%    ·    持有者：\(item.bearer.map{champions[$0].name} ?? "库存")",
      55, 415, 505)
    p.button("‹ 上一件", Box(52, 477, 120, 40), "item.-1")
    p.button("下一件 ›", Box(183, 477, 120, 40), "item.1")
    p.button(
      item.level < 10 ? "锻造  ·  \(game.forgePrice) 金币" : "已达大师级", Box(52, 554, 507, 54), "forge",
      primary: true)
    p.portrait(h.id, Box(629, 241, 165, 165))
    p.text(h.name, 802, 259, 32, cream, 332, "Songti SC Bold")
    p.text(h.skill, 802, 319, 19, gold, 332)
    p.note("\(h.oath)  ·  \(h.passive) \(Int((h.giftRate*100).rounded()))%", 802, 362, 330)
    let g = game.book.grades[h.corps.rawValue]
    p.text(h.corps.ranks.joined(separator: "  ›  "), 635, 427, 18, gold, 510)
    p.note("当前编制：\(h.corps.ranks[g])", 635, 466)
    p.button("‹", Box(635, 516, 45, 37), "wearer.-1")
    p.button("将此装备授予英雄", Box(692, 516, 380, 37), "equip")
    p.button("›", Box(1085, 516, 45, 37), "wearer.1")
    p.button(
      g < 2 ? "兵种进阶  ·  \((g+1)*280) 金币" : "兵种已满阶", Box(635, 575, 495, 41), "promote", primary: true
    )
  }
  func modes(_ p: Paper) {
    p.head("THE WAR COUNCIL", "演武大厅", 30, 97)
    let options: [Mode] = [.arena, .expedition, .sandbox]
    for (i, m) in options.enumerated() {
      p.button(
        m.rawValue, Box(CGFloat(32 + i * 191), 197, 180, 46), "mode.\(i)", active: game.mode == m)
    }
    let m = game.mode == .campaign ? Mode.arena : game.mode
    p.panel(Box(31, 268, 612, 387))
    p.panel(Box(663, 268, 508, 387))
    p.text(
      m == .expedition ? "远征第 \(game.book.depth) 层" : doctrines[game.doctrine].name, 56, 299, 35,
      cream, 559, "Songti SC Bold")
    p.note(
      m == .expedition ? "每次凯旋进入下一层，军需奖励随深度增长。" : "战术谱系  \(game.doctrine+1) / 24", 57, 360, 547)
    let d = doctrines[m == .expedition ? game.book.depth * 5 % 24 : game.doctrine]
    for (i, id) in d.ids.prefix(4).enumerated() {
      p.portrait(id, Box(CGFloat(45 + i * 138), 393, 130, 128))
    }
    if m != .expedition {
      p.button("‹ 上一阵", Box(58, 549, 151, 43), "doc.-1")
      p.button("下一阵 ›", Box(222, 549, 151, 43), "doc.1")
    }
    p.text(m == .sandbox ? "演兵条件" : "军令", 687, 301, 28, cream, 455, "Songti SC Bold")
    if m == .sandbox {
      p.button(
        game.sandboxCustom ? "我方：自定布阵" : "我方：战术谱系", Box(966, 357, 175, 38), "custom",
        active: game.sandboxCustom)
      p.text("独立单位  \(game.sandboxCount)", 688, 366, 20, gold, 455)
      p.button("− 100", Box(686, 408, 106, 35), "count.-100")
      p.button("+ 100", Box(801, 408, 106, 35), "count.100")
      p.button(
        "敌阵  " + doctrines[game.opposingDoctrine].name + "  ›", Box(686, 458, 306, 38), "enemy")
      p.button(game.sandboxMirror ? "镜像  开" : "镜像  关", Box(1003, 458, 139, 38), "mirror")
    } else {
      p.note(m == .arena ? "以现役军团挑战所选离线守军。" : "使用当前布阵出征。", 688, 380)
      p.text(
        m == .arena ? "竞技场胜场    \(game.book.arenaWins)" : "本层敌军    " + d.name, 688, 443, 19, gold,
        456)
    }
    p.button("出阵  →", Box(686, 548, 457, 53), "modefight", primary: true)
  }
  func result(_ p: Paper) {
    guard let b = game.battle else { return }
    let all = b.records.filter { $0.team == reportSide }.sorted { $0.dealt > $1.dealt }
    p.head("AFTER ACTION REPORT", b.winner == 0 ? "王旗凯旋" : "兵团战报", 31, 95)
    p.note(game.reward, 32, 163, 870)
    p.button(reportSide == 0 ? "我方军团  ⇄" : "敌方军团  ⇄", Box(997, 117, 172, 40), "reportside")
    p.panel(Box(28, 201, 1144, 452))
    let cols = [64, 360, 561, 759, 943, 1056]
    for (i, s) in ["英雄 / 兵团", "造成伤害", "承受伤害", "有效治疗", "击破", "生还"].enumerated() {
      p.text(s, CGFloat(cols[i]), 219, 14, gold, 200)
    }
    let page = min(reportPage, max(0, (all.count - 1) / 8))
    for (i, r) in all.dropFirst(page * 8).prefix(8).enumerated() {
      let y = CGFloat(253 + i * 43)
      p.fill(Box(45, y, 1110, 40), i % 2 == 0 ? 0x294347 : deep, 0.65, 2)
      p.portrait(r.hero, Box(55, y - 4, 48, 48))
      p.text(
        champions[r.hero].name + "  ·  " + champions[r.hero].corps.title, 110, y + 6, 15, cream, 242
      )
      for (j, v) in [Int(r.dealt), Int(r.taken), Int(r.healed), r.kills, r.alive].enumerated() {
        p.text(
          "\(v)", CGFloat(cols[j + 1]), y + 5, 17, j == 2 ? 0xa7d9b4 : cream, 150,
          "AvenirNext-DemiBold")
      }
    }
    p.button("‹", Box(49, 609, 42, 30), "report.-1")
    p.text("\(page+1) / \((all.count+7)/8)     ·     \(Int(b.time)) 秒", 99, 612, 13, soft, 320)
    p.button("›", Box(350, 609, 42, 30), "report.1")
    p.button("返回地图", Box(984, 605, 164, 37), "nav.map", primary: true)
  }
  func battleHUD(_ p: Paper) {
    guard let b = game.battle else { return }
    p.fill(Box(0, 0, 1200, 90), deep, 0.96)
    p.line(0, 89, 1200, 89, gold, width: 2)
    p.text("AZURE LEGION", 23, 8, 13, 0x91d5ef, 260, "AvenirNext-Bold")
    p.text("苍蓝远征军", 23, 30, 21, cream, 310, "Songti SC Bold")
    p.text("CRIMSON HOST", 915, 8, 13, 0xf3a48e, 261, "AvenirNext-Bold", align: .right)
    p.text("猩红守军", 903, 30, 21, cream, 273, "Songti SC Bold", align: .right)
    p.text(game.encounterMode.rawValue, 437, 8, 18, gold, 326, "Songti SC Bold", align: .center)
    p.fill(Box(0, 666, 1200, 94), deep, 0.97)
    p.line(0, 666, 1200, 666, gold, width: 2)
    p.text("军团士气", 21, 680, 14, gold, 110)
    p.button("Q  流星火雨", Box(171, 687, 145, 46), "cast.0", primary: true)
    p.button("W  万箭齐发", Box(325, 687, 145, 46), "cast.1")
    p.button("E  圣光波纹", Box(479, 687, 145, 46), "cast.2")
    p.button(game.paused ? "继续" : "暂停", Box(669, 689, 78, 41), "pause")
    p.button("\(game.cheats.speed)×", Box(756, 689, 58, 41), "speed")
    p.button("图鉴", Box(825, 689, 72, 41), "help")
    p.button("秘籍", Box(908, 689, 72, 41), "cheats")
    p.button("撤军", Box(1062, 689, 110, 41), "retreat")
    if !game.message.isEmpty { p.text(game.message, 640, 649, 13, cream, 356, align: .right) }
    if game.paused {
      p.panel(Box(469, 325, 262, 89))
      p.text("军令暂停", 480, 340, 36, cream, 240, "Songti SC Bold", align: .center)
    }
    if b.spellUntil > b.time && !b.spellName.isEmpty {
      p.panel(Box(508, 111, 184, 43))
      p.text(b.spellName, 514, 116, 21, gold, 172, "Songti SC Bold", align: .center)
    }
  }
  func codex(_ p: Paper) {
    let index = game.codexPage
    p.head("THE FIELD MANUAL", index == 0 ? "兵种克制与军令" : "英雄图鉴", 31, 97)
    p.button("‹", Box(1001, 123, 45, 36), "codex.-1")
    p.text("\(index+1) / 7", 1049, 129, 14, gold, 74, align: .center)
    p.button("›", Box(1125, 123, 45, 36), "codex.1")
    if index == 0 {
      p.panel(Box(31, 190, 740, 536))
      p.panel(Box(792, 190, 378, 536))
      p.text("兵科", 52, 208, 14, gold, 100)
      p.text("优先克制  ·  ×1.55", 169, 208, 14, gold, 210)
      p.text("三阶编制", 390, 208, 14, gold, 360)
      for (i, c) in Corps.allCases.enumerated() {
        let y = CGFloat(248 + i * 44)
        p.image(Images.tiles[i * 4], Box(45, y - 7, 46, 46))
        p.text(c.title, 94, y + 1, 15, cream, 69)
        p.text(c.prey.map(\.title).joined(separator: " / "), 169, y + 1, 15, soft, 212)
        p.text(c.ranks.joined(separator: "  ›  "), 390, y + 1, 15, cream, 357)
        p.divider(51, y + 36, 693)
      }
      p.text("指挥手册", 815, 215, 24, cream, 324, "Songti SC Bold")
      for (i, entry) in [
        ("空格", "暂停 / 继续"), ("1 · 2 · 3", "即时倍速"), ("Q · W · E", "流星 / 箭雨 / 圣光"),
        ("← · →", "翻阅地图或图鉴"), ("拖动", "交换两个阵位"), ("? 或 H", "独立图鉴窗"), ("C", "实时秘籍窗"),
        ("M", "音乐与音效开关"),
      ].enumerated() {
        let y = CGFloat(279 + i * 48)
        p.text(entry.0, 817, y, 15, gold, 106)
        p.text(entry.1, 924, y, 15, cream, 230)
      }
    } else {
      for (i, h) in champions.dropFirst((index - 1) * 8).prefix(8).enumerated() {
        let b = Box(CGFloat(31 + i % 4 * 287), CGFloat(197 + i / 4 * 256), 271, 238)
        p.panel(b)
        p.portrait(h.id, Box(b.x + 83, b.y + 4, 105, 105))
        p.text(
          String(repeating: "★", count: h.stars), b.x + 7, b.y + 109, 14, gold, b.w - 14,
          align: .center)
        p.text(h.name, b.x + 7, b.y + 128, 22, cream, b.w - 14, "Songti SC Bold", align: .center)
        p.text(
          "\(h.corps.title)  ·  \(h.skill)", b.x + 7, b.y + 169, 15, gold, b.w - 14, align: .center)
        p.text("\(h.oath)  ·  \(h.passive)", b.x + 7, b.y + 204, 13, soft, b.w - 14, align: .center)
      }
    }
  }
  func cheats(_ p: Paper) {
    p.head("QUARTERMASTER'S LEDGER", "实时秘籍", 31, 97)
    let flags = [
      game.cheats.gold, game.cheats.crystal, game.cheats.morale, game.cheats.heroes,
      game.cheats.immortal, game.cheats.travel,
    ]
    let names = ["无限金币", "无限水晶", "无限士气", "全英雄解锁", "我方无敌", "任意关卡直达"]
    p.panel(Box(31, 194, 1138, 493))
    for i in names.indices {
      let b = Box(CGFloat(58 + i % 3 * 366), CGFloat(235 + i / 3 * 115), 343, 85)
      p.button(names[i] + (flags[i] ? "   ●  开" : "   ○  关"), b, "flag.\(i)", active: flags[i])
    }
    for n in 1...3 {
      p.button(
        "\(n)× 战斗速度", Box(CGFloat(58 + (n - 1) * 168), 487, 151, 46), "speed.\(n)",
        active: game.cheats.speed == n)
    }
    p.text("目的地  ·  第 \(game.book.selected) 关", 59, 566, 20, gold, 330)
    for (i, n) in [-12, -1, 1, 12].enumerated() {
      p.button(n > 0 ? "+\(n)" : "\(n)", Box(CGFloat(471 + i * 116), 559, 103, 45), "jump.\(n)")
    }
    p.note("开关即时作用于本次游戏。图鉴与秘籍窗口开启时，战斗仍在进行。", 59, 634, 1044)
  }
}
