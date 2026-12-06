import AppKit
import GameController
import GameCore
import QuartzCore

@MainActor final class ArenaView: NSView {
  let ui: Interface, art: Artwork
  var clock: CADisplayLink?, last = 0.0, held = Set<UInt16>(), downAction: Action?
  var sound: Sound?, audioEnabled = true, played = 0, previousKeys = Set<String>(), padSlot = 0
  var panel = false, testing = false
  var hotArea: NSTrackingArea?
  init(_ ui: Interface, _ art: Artwork, panel: Bool = false) {
    self.ui = ui
    self.art = art
    self.panel = panel
    super.init(frame: CGRect(x: 0, y: 0, width: 1152, height: 720))
    wantsLayer = true
    layerContentsRedrawPolicy = .onSetNeedsDisplay
  }
  required init?(coder: NSCoder) { fatalError() }
  override var isFlipped: Bool { true }
  override var acceptsFirstResponder: Bool { true }
  var scale: Double { min(bounds.width / Canvas.W, bounds.height / Canvas.H) }
  var origin: CGPoint {
    pt((bounds.width - Canvas.W * scale) / 2, (bounds.height - Canvas.H * scale) / 2)
  }
  override func draw(_ dirtyRect: NSRect) {
    guard let cg = NSGraphicsContext.current?.cgContext else { return }
    NSColor.black.setFill()
    bounds.fill()
    cg.saveGState()
    cg.translateBy(x: origin.x, y: origin.y)
    cg.scaleBy(x: scale, y: scale)
    Canvas(cg, art, ui).draw()
    cg.restoreGState()
  }
  func startClock() {
    guard clock == nil, !panel else { return }
    let link = displayLink(target: self, selector: #selector(frame(_:)))
    link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
    link.add(to: .main, forMode: .common)
    clock = link
  }
  func stopClock() {
    clock?.invalidate()
    clock = nil
  }
  @objc func frame(_ link: CADisplayLink) {
    let delta = last == 0 ? 1 / 60.0 : min(0.12, max(0, link.timestamp - last))
    last = link.timestamp
    ui.time += delta
    if ui.page != .battle { ui.game.ageNotice(delta) }
    let controls = window?.isKeyWindow == true
    if !controls, let manual = NSApp.keyWindow?.contentView as? ArenaView, manual.panel,
      let pad = (GCController.current ?? GCController.controllers().first)?.extendedGamepad
    {
      manual.poll(pad, dt: delta)
    }
    let controller = controls ? GCController.current ?? GCController.controllers().first : nil
    if let pad = controller?.extendedGamepad { poll(pad, dt: delta) } else { previousKeys = [] }
    if ui.page == .battle {
      let g = ui.game
      let left = held.contains(0) || held.contains(123)
      let right = held.contains(2) || held.contains(124)
      let axis = Double(controller?.extendedGamepad?.leftThumbstick.xAxis.value ?? 0)
      g.movement =
        controls ? (abs(axis) > 0.15 ? axis : Double((right ? 1 : 0) - (left ? 1 : 0))) : 0
      if controls
        && (held.contains(38)
          || (controller?.extendedGamepad?.buttonA.isPressed == true && ui.focus == nil))
      {
        g.melee()
      }
      var remain = delta
      while remain > 0.00001 {
        let step = min(remain, 1.0 / 120)
        g.tick(step)
        remain -= step
      }
      if !testing && audioEnabled {
        if sound == nil {
          do {
            let s = Sound()
            try s.play()
            sound = s
          } catch {
            audioEnabled = false
            g.tell("音频设备不可用")
          }
        }
        sound?.theme(g.stage.realm)
        for e in g.effects where e.id > played {
          switch e.kind {
          case "swing", "throw", "quake", "slash": sound?.cue(.hammer)
          case "storm": sound?.cue(.thunder)
          case "ice", "frost": sound?.cue(.frost)
          case "arrow", "volley": sound?.cue(.arrow)
          case "shell", "shot": sound?.cue(.shot)
          case "level": sound?.cue(.level)
          case "boss", "gemhit", "growl": sound?.cue(.undead)
          case "fire", "flame": sound?.cue(.fire)
          case "horn", "rage": sound?.cue(.horn)
          case "heal", "mend", "ward": sound?.cue(.heal)
          default: break
          }
        }
      }
      played = g.serial
    }
    needsDisplay = true
  }
  private func poll(_ pad: GCExtendedGamepad, dt: Double) {
    let pairs = [
      ("a", pad.buttonA), ("b", pad.buttonB), ("x", pad.buttonX), ("y", pad.buttonY),
      ("lb", pad.leftShoulder), ("rb", pad.rightShoulder), ("left", pad.dpad.left),
      ("right", pad.dpad.right), ("up", pad.dpad.up), ("down", pad.dpad.down),
      ("menu", pad.buttonMenu),
    ]
    let pressed = Set(pairs.filter { $0.1.isPressed }.map(\.0))
    let fresh = pressed.subtracting(previousKeys)
    previousKeys = pressed
    if abs(pad.rightThumbstick.xAxis.value) > 0.1 {
      ui.aiming = true
      ui.aim = max(8, min(96, ui.aim + Double(pad.rightThumbstick.xAxis.value) * dt * 65))
    }
    for key in ["menu", "b", "up", "down", "left", "right", "lb", "rb", "x", "y", "a"]
    where fresh.contains(key) { padKey(key) }
  }
  func padKey(_ key: String) {
    let combat =
      ui.page == .battle && !ui.game.paused && ui.game.battle.result == .active && ui.focus == nil
    if key == "menu" && ui.page == .battle {
      ui.perform(.pause)
      return
    }
    if combat {
      switch key {
      case "left":
        padSlot = (padSlot + 5) % 6
        ui.game.tell(UnitType.all[ui.squad * 6 + padSlot].name)
      case "right":
        padSlot = (padSlot + 1) % 6
        ui.game.tell(UnitType.all[ui.squad * 6 + padSlot].name)
      case "x": ui.perform(.recruit(ui.squad * 6 + padSlot))
      case "y": ui.perform(.cast(ui.armed))
      case "b": ui.game.cast(8, at: ui.aim)
      case "lb": ui.perform(.pageUnits(1))
      case "rb":
        ui.armed = (ui.armed + 1) % 12
        ui.spells = ui.armed / 3
      case "a": ui.game.melee()
      case "up", "down": ui.focus = 0
      default: break
      }
    } else {
      switch key {
      case "left": ui.focusMove(-1, 0)
      case "right": ui.focusMove(1, 0)
      case "up": ui.focusMove(0, -1)
      case "down": ui.focusMove(0, 1)
      case "a": ui.activate()
      case "b": if ui.focus != nil && ui.page == .battle { ui.focus = nil } else { back() }
      default: break
      }
    }
    needsDisplay = true
  }
  func back() {
    switch ui.page {
    case .store: ui.perform(.resume)
    case .battle: if ui.game.paused { ui.perform(.pause) } else { ui.perform(.menu) }
    case .guide: window?.orderOut(nil)
    case .menu: break
    }
  }
  func logical(_ e: NSEvent) -> CGPoint {
    let p = convert(e.locationInWindow, from: nil)
    return pt((p.x - origin.x) / scale, (p.y - origin.y) / scale)
  }
  func aim(_ p: CGPoint) {
    ui.aiming = true
    ui.aim = min(98, max(8, (p.x - 34) / 10.68))
  }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let hotArea { removeTrackingArea(hotArea) }
    let a = NSTrackingArea(
      rect: .zero,
      options: [.inVisibleRect, .activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited],
      owner: self, userInfo: nil)
    addTrackingArea(a)
    hotArea = a
  }
  override func mouseMoved(with e: NSEvent) {
    let p = logical(e)
    ui.hover = p
    if ui.page == .battle && (84...520).contains(p.y) { aim(p) }
    needsDisplay = true
  }
  override func mouseExited(with e: NSEvent) {
    ui.hover = nil
    needsDisplay = true
  }
  override func mouseDown(with e: NSEvent) {
    window?.makeFirstResponder(self)
    let p = logical(e)
    downAction = ui.hits.last { $0.rect.contains(p) }?.action
    if downAction == nil && ui.page == .battle && (84...520).contains(p.y) {
      ui.drag = p
      aim(p)
    }
  }
  override func mouseDragged(with e: NSEvent) {
    let p = logical(e)
    if ui.page == .battle, (84...520).contains(p.y) {
      if case .cast(let id) = downAction {
        ui.armed = id
        downAction = nil
        ui.drag = p
      }
      if ui.drag != nil {
        ui.drag = p
        aim(p)
      }
    }
  }
  override func mouseUp(with e: NSEvent) {
    let p = logical(e)
    if ui.drag != nil && (84...520).contains(p.y) {
      aim(p)
      ui.perform(.cast(ui.armed))
    } else if let act = downAction, ui.hits.last(where: { $0.rect.contains(p) })?.action == act {
      ui.perform(act)
    }
    ui.drag = nil
    downAction = nil
    needsDisplay = true
  }
  override func rightMouseDown(with event: NSEvent) { if ui.page == .battle { ui.game.melee() } }
  override func flagsChanged(with event: NSEvent) {
    if event.modifierFlags.contains(.shift), ui.page == .battle { ui.game.cast(8, at: ui.aim) }
  }
  override func keyUp(with e: NSEvent) { held.remove(e.keyCode) }
  override func keyDown(with e: NSEvent) {
    if e.modifierFlags.contains(.command) {
      super.keyDown(with: e)
      return
    }
    held.insert(e.keyCode)
    defer { needsDisplay = true }
    if e.keyCode == 53 {
      back()
      return
    }
    if ui.page != .battle || ui.game.paused || ui.game.battle.result != .active {
      switch e.keyCode {
      case 123:
        ui.focusMove(-1, 0)
        return
      case 124:
        ui.focusMove(1, 0)
        return
      case 125:
        ui.focusMove(0, 1)
        return
      case 126:
        ui.focusMove(0, -1)
        return
      case 36:
        if ui.page == .battle && ui.focus == nil && ui.game.battle.result != .active {
          ui.perform(.next)
        } else {
          ui.activate()
        }
        return
      default: break
      }
    }
    if e.isARepeat { return }
    let ch = e.charactersIgnoringModifiers?.lowercased() ?? ""
    if ch == "g" && !panel {
      ui.openGuide?()
      return
    }
    guard ui.page == .battle else { return }
    if let n = Int(ch), (1...6).contains(n) {
      ui.perform(.recruit(ui.squad * 6 + n - 1))
      return
    }
    switch ch {
    case " ": ui.perform(.pause)
    case "j": ui.game.melee()
    case "q", "e", "r": ui.perform(.cast(ui.spells * 3 + ["q", "e", "r"].firstIndex(of: ch)!))
    case "[": ui.perform(.pageUnits(-1))
    case "]": ui.perform(.pageUnits(1))
    case "\t": ui.perform(.pageRunes(1))
    case "b": ui.perform(.store)
    default: break
    }
  }
}
@MainActor
final class GameApplication: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
  var main: NSWindow!, arena: ArenaView!, book: NSPanel?, cheats = NSMenu()
  let game = GameEngine()
  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      let ui = Interface(game)
      arena = ArenaView(ui, try Artwork())
      ui.openGuide = { [weak self] in self?.showGuide() }
      ui.onSound = { [weak self] cue in self?.arena.sound?.cue(cue) }
      main = NSWindow(
        contentRect: arena.bounds, styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
      main.title = "Hammer of Thor · 野蛮人大战僵尸"
      main.contentView = arena
      main.contentMinSize = NSSize(width: 820, height: 512.5)
      main.contentAspectRatio = NSSize(width: 16, height: 10)
      main.delegate = self
      main.center()
      main.acceptsMouseMovedEvents = true
      makeMenus()
      main.makeKeyAndOrderFront(nil)
      main.makeFirstResponder(arena)
      NSApp.activate(ignoringOtherApps: true)
      arena.startClock()
    } catch {
      NSLog("Hammer of Thor: %@", String(describing: error))
      NSApp.terminate(nil)
    }
  }
  func applicationWillTerminate(_ n: Notification) {
    arena?.stopClock()
    arena?.sound?.stop()
    game.save()
  }
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func windowWillClose(_ n: Notification) {
    if n.object as? NSWindow === main { NSApp.terminate(nil) }
  }
  func windowDidResignKey(_ n: Notification) {
    arena?.held = []
    game.movement = 0
  }
  @objc func showGuide() {
    if book == nil {
      let p = Self.makeGuide(game: game, art: arena.art)
      book = p
    }
    book?.makeKeyAndOrderFront(nil)
  }
  static func makeGuide(game: GameEngine, art: Artwork) -> NSPanel {
    let ui = Interface(game)
    ui.page = .guide
    let v = ArenaView(ui, art, panel: true)
    let p = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 960, height: 600),
      styleMask: [.titled, .utilityWindow, .closable, .resizable], backing: .buffered, defer: true)
    p.title = "战地手册 · 操作与兵种图鉴"
    p.isReleasedWhenClosed = false
    p.isFloatingPanel = true
    p.contentView = v
    p.contentAspectRatio = NSSize(width: 16, height: 10)
    p.contentMinSize = NSSize(width: 760, height: 475)
    p.center()
    p.makeFirstResponder(v)
    return p
  }
  private func makeMenus() {
    let bar = NSMenu()
    NSApp.mainMenu = bar
    func submenu(_ name: String) -> NSMenu {
      let m = NSMenu(title: name)
      let item = NSMenuItem()
      item.submenu = m
      bar.addItem(item)
      return m
    }
    func item(
      _ menu: NSMenu, _ title: String, _ selector: Selector, _ key: String = "", _ tag: Int = 0
    ) {
      let i = menu.addItem(withTitle: title, action: selector, keyEquivalent: key)
      i.target = self
      i.tag = tag
    }
    let app = submenu("Hammer of Thor")
    app.addItem(
      withTitle: "退出 Hammer of Thor", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    let session = submenu("游戏")
    item(session, "战地手册", #selector(showGuide), "g")
    item(session, "军需工坊", #selector(openStore), "b")
    item(session, "暂停 / 继续", #selector(pauseGame))
    item(session, "音乐与音效", #selector(toggleAudio), "m")
    session.delegate = self
    cheats = submenu("即时作弊")
    cheats.delegate = self
    for (j, s) in ["无限金币", "宝石满血无敌", "技能无冷却", "英雄无敌与一击必杀"].enumerated() {
      item(cheats, s, #selector(toggleCheat(_:)), "", j)
    }
    let map = submenu("前往关卡")
    for realm in Realm.all {
      let group = NSMenuItem(title: realm.name, action: nil, keyEquivalent: "")
      let m = NSMenu(title: realm.name)
      group.submenu = m
      map.addItem(group)
      for n in realm.start...realm.end {
        item(m, "\(realm.name) · 第 \(n) 关", #selector(jump(_:)), "", n)
      }
    }
  }
  func menuNeedsUpdate(_ menu: NSMenu) {
    if menu === cheats {
      for (i, v) in [game.cheats.gold, game.cheats.gem, game.cheats.cooldown, game.cheats.hero]
        .enumerated()
      { menu.item(at: i)?.state = v ? .on : .off }
    } else {
      menu.item(withTitle: "音乐与音效")?.state = arena.audioEnabled ? .on : .off
    }
  }
  @objc func openStore() { if arena.ui.page != .store { arena.ui.perform(.store) } }
  @objc func pauseGame() { if arena.ui.page == .battle { game.togglePause() } }
  @objc func toggleAudio() {
    arena.audioEnabled.toggle()
    if !arena.audioEnabled {
      arena.sound?.stop()
      arena.sound = nil
    }
  }
  @objc func toggleCheat(_ item: NSMenuItem) {
    game.cheat(["gold", "gem", "cooldown", "hero"][item.tag], item.state != .on)
    menuNeedsUpdate(cheats)
  }
  @objc func jump(_ item: NSMenuItem) { arena.ui.perform(.jump(item.tag)) }
}
