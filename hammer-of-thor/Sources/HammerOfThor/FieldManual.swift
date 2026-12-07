import AppKit
import GameCore

extension Canvas {
  func deskHeader(_ title: String, _ english: String, _ subtitle: String) {
    rect(0, 0, 1152, 112, 0x182730)
    rect(0, 111, 1152, 1, edge)
    sigil(37, 35, 37, ui.page == .store ? 0 : 4, gold)
    words(english, 91, 20, 12, gold, "mono")
    words(title, 87, 43, 36, light, "serif")
    words(subtitle, 356, 58, 16, muted)
  }
  func navigation(_ labels: [String]) {
    for (i, label) in labels.enumerated() {
      let x = 36 + Double(i) * 143
      if i == ui.tab {
        rect(x, 135, 129, 37, 0x37403a)
        rect(x, 170, 129, 2, gold)
      }
      words(label, x, 140, 17, i == ui.tab ? gold : muted, "bold", 129, .center)
      hit(x, 135, 129, 37, .tab(i))
    }
  }
  func pagination(_ total: Int, _ pageSize: Int) {
    let pages = max(1, (total + pageSize - 1) / pageSize)
    if ui.offset > 0 { button(36, 654, 115, 38, "‹ 上一页", .page(-1)) }
    words("\(ui.offset+1) / \(pages)", 169, 662, 14, muted, "mono", 78, .center)
    if ui.offset + 1 < pages { button(264, 654, 115, 38, "下一页 ›", .page(1)) }
  }
  func entry(
    _ index: Int, _ title: String, _ sub: String, _ kind: Int, _ value: String,
    _ glyph: Bool = false
  ) {
    let row = index % ui.pageSize
    let x = 36.0
    let y = 198 + Double(row) * 72
    rect(x, y, 628, 63, ui.selection == index ? 0x293c41 : plate)
    if ui.selection == index { rect(x, y, 3, 63, gold) }
    if glyph {
      sigil(x + 16, y + 15, 32, kind, ui.selection == index ? gold : teal)
    } else {
      sprite(kind, 0, x + 43, y + 58, 56)
    }
    words(title, x + 85, y + 6, 18, light, "bold")
    words(sub, x + 85, y + 34, 13, muted)
    words(value, x + 423, y + 21, 14, gold, "mono", 183, .right)
    hit(x, y, 628, 63, .select(index))
  }
  func store() {
    let g = ui.game
    deskHeader("军需工坊", "QUARTERMASTER", "为下一场守城战整备军团")
    words("◈  " + (g.cheats.gold ? "∞" : "\(g.gold)"), 823, 48, 24, gold, "mono", 120, .right)
    button(980, 43, 134, 40, "返回  Esc", .resume)
    navigation(["商店与锻造", "战利品行囊", "兵种进阶", "符文研习"])
    let total = [4, g.progress.bag.count, 42, 24][ui.tab]
    let i = ui.selection
    let start = ui.offset * 6
    if start < total {
      for j in start..<min(total, start + 6) {
        switch ui.tab {
        case 0:
          let item = g.shopItem(j)
          let current = g.gear(j)
          entry(
            j, item.name, current.map { "穿戴中 · \($0.name) +\($0.rank)" } ?? "此部位尚未穿戴",
            [0, 4, 1, 11][j], "◈ \(g.price(j))", true)
        case 1:
          let item = g.progress.bag[j]
          entry(
            j, item.name, Gear.effects[item.slot] + "  +\(Int(item.bonus*100))%",
            [0, 4, 1, 11][item.slot], "+\(item.rank)", true)
        case 2:
          let u = UnitType.all[j]
          entry(j, u.name, u.trait, j, "阶 \(g.progress.ranks[j])/5")
        default:
          let r = Rune.all[j]
          entry(j, r.name, r.detail, j, "\(r.passive ? "被动":"主动") \(g.progress.runes[j])/5", true)
        }
      }
    }
    pagination(total, 6)
    rect(692, 198, 422, 439, plate)
    border(692, 198, 422, 439, edge)
    if total == 0 {
      words("行囊尚空", 722, 261, 30, light, "serif")
      words("击败敌军、守住关卡或在商店购入装备。", 722, 333, 16, muted)
      button(723, 534, 357, 45, "前往军需商店", .tab(0), true)
      return
    }
    guard i < total else { return }
    let title: String
    let desc: String
    let stat: String
    switch ui.tab {
    case 0, 1:
      let item = ui.tab == 0 ? g.shopItem(i) : g.progress.bag[i]
      title = item.name
      desc = Gear.effects[item.slot]
      stat = "+\(Int((item.bonus*100).rounded()))%"
      img(art.relics[item.rarity][item.slot], 726, 241, 126, 126)
      words(Gear.qualities[item.rarity], 866, 286, 18, gold, "serif")
    case 2:
      let u = UnitType.all[i]
      title = u.name
      desc = u.trait
      stat = "\(Int(u.health)) 生命  /  \(Int(u.power)) 攻击"
      sprite(i, 0, 790, 360, 137)
      words(["基础兵种", "精锐兵种", "传奇兵种"][u.tier], 865, 286, 18, gold, "serif")
    default:
      let r = Rune.all[i]
      title = r.name
      desc = r.detail
      stat = r.passive ? "常驻军团加成" : "基础冷却 \(r.cooldown) 秒"
      sigil(744, 264, 68, i, teal)
      words(r.passive ? "被动铭文" : "主动符文", 865, 286, 18, gold, "serif")
    }
    words("装 备 与 传 承", 723, 218, 12, muted)
    words(title, 721, 362, 33, light, "serif")
    words(desc, 723, 419, 16, muted)
    words(stat, 723, 455, 19, teal, "bold")
    switch ui.tab {
    case 0:
      button(723, 521, 359, 44, "购买   ◈ \(g.price(i))", .buy(i), true)
      if let item = g.gear(i), item.rank < 9 {
        button(723, 576, 359, 39, "强化已穿戴装备   ◈ \(item.forgeCost)", .forge(i))
      } else {
        words(g.gear(i) == nil ? "购入后在行囊中穿戴，再进行强化。" : "装备已达到最高强化等级。", 724, 586, 14, muted)
      }
    case 1:
      button(723, 521, 359, 44, "穿戴装备", .equip(i), true)
      button(723, 576, 359, 39, "出售   +\(g.progress.bag[i].salvage) 金币", .sell(i))
    case 2:
      if g.progress.ranks[i] < 5 {
        button(723, 534, 359, 47, "晋升   ◈ \(g.rankCost(i))", .promote(i), true)
      } else {
        words("已达最高阶", 723, 543, 20, gold)
      }
    default:
      if g.progress.runes[i] < 5 {
        button(723, 534, 359, 47, "研习   ◈ \(g.runeCost(i))", .train(i), true)
      } else {
        words("研习已完成", 723, 543, 20, gold)
      }
    }
  }
  func guide() {
    deskHeader("战地手册", "FIELD MANUAL", "操作、兵种与符文图鉴")
    navigation(["操作指南", "军团名录", "符文典籍"])
    if ui.tab == 0 {
      words("指令", 52, 202, 13, gold)
      words("键盘与鼠标", 364, 202, 13, gold)
      words("扩展手柄", 756, 202, 13, gold)
      let rows = [
        ("英雄移动", "A / D   或   ← / →", "左摇杆"), ("挥锤 / 逐风冲锋", "J / Shift", "A / B"),
        ("招募士兵", "1 – 6  ·  [ / ] 切换编队", "十字键左右选兵 · X 招募 · LB 换编队"),
        ("施放符文", "Q / E / R  ·  Tab 换页", "Y 施放 · RB 切换符文"), ("瞄准落点", "鼠标指向  ·  点按或拖放", "右摇杆水平瞄准"),
        ("暂停 / 继续", "空格", "菜单键"), ("工坊 / 手册 / 营地", "B / G / Esc", "十字键上下进入界面导航"),
        ("界面导航", "方向键选择 · 回车确认", "十字键选择 · A 确认 · B 返回"),
      ]
      for (i, row) in rows.enumerated() {
        let y = 234 + Double(i) * 52
        rect(36, y, 1078, 47, i % 2 == 0 ? plate : 0x15222a)
        words(row.0, 53, y + 10, 17, light, "bold")
        words(row.1, 364, y + 11, 16, muted)
        words(row.2, 756, y + 11, 16, muted)
      }
      words("军需工坊内可晋升全兵种、研习被动、穿戴与强化战利品。", 40, 674, 15, teal)
      return
    }
    let units = ui.tab == 1
    let count = units ? 42 : 24
    // Seven compact rows leave permanent space for navigation.
    for i in ui.offset * 7..<min(count, ui.offset * 7 + 7) {
      let y = 197 + Double(i % 7) * 62
      rect(36, y, 600, 53, ui.selection == i ? 0x304347 : plate)
      if units { sprite(i, 0, 78, y + 52, 52) } else { sigil(60, y + 10, 30, i, teal) }
      words(units ? UnitType.all[i].name : Rune.all[i].name, 121, y + 10, 18, light, "bold")
      words(units ? UnitType.all[i].trait : Rune.all[i].detail, 300, y + 15, 13, muted)
      hit(36, y, 600, 53, .select(i))
    }
    pagination(count, 7)
    let i = ui.selection
    rect(666, 197, 448, 425, plate)
    border(666, 197, 448, 425, edge)
    if units {
      let u = UnitType.all[i]
      sprite(i, 0, 890, 414, 182)
      words(u.name, 669, 422, 31, light, "serif", 442, .center)
      words(u.trait, 669, 478, 17, muted, "ui", 442, .center)
      words(
        "生命 \(Int(u.health))    攻击 \(Int(u.power))    射程 \(Int(u.reach))", 669, 542, 15, teal,
        "mono", 442, .center)
    } else {
      let r = Rune.all[i]
      sigil(844, 270, 90, i, teal)
      words(r.name, 669, 422, 31, light, "serif", 442, .center)
      words(r.detail, 669, 478, 17, muted, "ui", 442, .center)
      words(r.passive ? "研习后持续生效" : "冷却 \(r.cooldown) 秒", 669, 542, 15, gold, "mono", 442, .center)
    }
  }
}
