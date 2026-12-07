import AppKit

/// Paints the actual NSPanel content view without ordering a window onto any screen.
@MainActor final class HiddenManual {
  let panel: NSPanel, view: BookView
  init(_ page: Page, _ orders: Orders) {
    let rect = NSRect(x: 0, y: 0, width: 1200, height: 760)
    panel = NSPanel(
      contentRect: rect, styleMask: [.titled, .utilityWindow], backing: .buffered, defer: true)
    view = BookView(page, orders)
    view.frame = rect
    panel.contentView = view
  }
  func capture(_ scale: Int) throws -> CGImage {
    let shot = paperFrame(scale: scale) { _ in view.draw(view.bounds) }.image
    try require(!panel.isVisible && NSApp.modalWindow == nil, "辅助面板意外成为可见或模态窗口")
    return shot
  }
  func click(_ action: String) throws {
    _ = try capture(1)
    guard let b = view.art?.hits.first(where: { $0.1 == action })?.0 else {
      throw GameError.message("找不到控件 " + action)
    }
    let local = NSPoint(x: b.x + b.w / 2, y: 760 - b.y - b.h / 2)
    guard
      let event = NSEvent.mouseEvent(
        with: .leftMouseDown, location: view.convert(local, to: nil), modifierFlags: [],
        timestamp: 0, windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1,
        pressure: 1)
    else { throw GameError.message("无法生成离屏点击") }
    view.mouseDown(with: event)
  }
}
@MainActor func auditPanels() throws -> String {
  NSApplication.shared.setActivationPolicy(.prohibited)
  let g = try Campaign()
  let sc = Scenes(g)
  let o = Orders(g, sc)
  let help = HiddenManual(.codex, o)
  let cheats = HiddenManual(.cheats, o)
  g.mode = .sandbox
  g.sandboxCount = 1000
  _ = g.start(seed: 74)
  let b = g.battle!
  try help.click("codex.1")
  try require(g.codexPage == 1 && g.page == .battle, "非模态翻页")
  try cheats.click("flag.4")
  try cheats.click("speed.3")
  for _ in 0..<60 { g.tick(1 / 60) }
  try require(b.time > 2.99 && g.cheats.immortal && !g.paused && g.battle === b, "面板抢占战斗")
  try cheats.click("flag.4")
  try require(!g.cheats.immortal, "关闭热修改")
  let renderer = try LegionRenderer(sc)
  let field = FieldView(driver: renderer, orders: o)
  field.isPaused = true
  let host = NSWindow(
    contentRect: field.bounds, styleMask: [.titled], backing: .buffered, defer: true)
  host.contentView = field
  let texture = try renderer.target(width: 1200, height: 760)
  func event(_ action: String, _ type: NSEvent.EventType) throws -> NSEvent {
    guard let box = renderer.hits.last(where: { $0.1 == action })?.0 else {
      throw GameError.message("缺少控件 " + action)
    }
    let at = NSPoint(x: box.x + box.w / 2, y: 760 - box.y - box.h / 2)
    guard
      let e = NSEvent.mouseEvent(
        with: type, location: field.convert(at, to: nil), modifierFlags: [], timestamp: 0,
        windowNumber: host.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)
    else { throw GameError.message("主窗口事件") }
    return e
  }
  func click(_ action: String, _ destination: String? = nil) throws {
    try renderer.render(to: texture, wait: true)
    field.mouseDown(with: try event(action, .leftMouseDown))
    field.mouseUp(with: try event(destination ?? action, .leftMouseUp))
  }
  try click("pause")
  try require(g.paused, "暂停控件")
  try click("pause")
  try click("retreat")
  try click("nav.tavern")
  let gems = g.book.crystal
  try click("recruit")
  try require(g.lastRecruit != nil && g.book.crystal == gems - 12, "酒馆鼠标入口")
  try click("nav.forge")
  try click("forge")
  try require(g.book.inventory[0].level == 1, "锻造鼠标入口")
  try click("nav.formation")
  let first = g.book.slots[1]
  try click("slot.1", "slot.0")
  try require(g.book.slots[0] == first && g.book.slots[1] == -1, "拖动阵位")
  try click("fight")
  try click("cast.0")
  try require(g.battle!.spellName == "流星火雨", "开战与施法控件")
  try require(!host.isVisible && !help.panel.isVisible && !cheats.panel.isVisible, "窗口意外可见")
  return
    "PASS hidden main view + two nonmodal panels · native mouse events · formation drag, tavern, forge, pause, spells, live speed and invulnerability · 1000 agents advanced 180 ticks"
}
