import AppKit
import MetalKit
import QuartzCore

final class Orders {
  let game: Campaign, scenes: Scenes
  var showPanel: ((Page) -> Void)?, mute: (() -> Void)?
  init(_ game: Campaign, _ scenes: Scenes) {
    self.game = game
    self.scenes = scenes
  }
  func run(_ key: String) {
    let parts = key.split(separator: ".").map(String.init)
    let n = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
    switch parts.first {
    case "help": showPanel?(.codex)
    case "cheats": showPanel?(.cheats)
    case "nav":
      if let p = Page(rawValue: parts[1]) {
        if p == .map { scenes.chapter = game.book.chapter }
        if p == .modes && game.mode == .campaign { game.mode = .arena }
        game.go(p)
      }
    case "stage": game.select(n)
    case "chapter":
      scenes.chapter = (scenes.chapter + n + 6) % 6
      game.change()
    case "prepare":
      game.mode = .campaign
      game.go(.formation)
    case "slot":
      game.selectedSlot = n
      if game.book.slots[n] >= 0 { game.selectedHero = game.book.slots[n] }
      game.change()
    case "deploy":
      game.selectedHero = n
      game.deploy(n, to: game.selectedSlot)
    case "bench":
      let pages = (game.available.count + 5) / 6
      scenes.benchPage = (scenes.benchPage + n + pages) % pages
      game.change()
    case "fight", "modefight":
      scenes.reportPage = 0
      scenes.reportSide = 0
      _ = game.start()
    case "recruit": _ = game.recruit()
    case "item":
      let count = game.book.inventory.count
      game.relicIndex = (game.relicIndex + n + count) % count
      game.change()
    case "wearer":
      let ids = game.available
      game.selectedHero =
        ids[((ids.firstIndex(of: game.selectedHero) ?? 0) + n + ids.count) % ids.count]
      game.change()
    case "forge": game.forge()
    case "equip": game.equip()
    case "promote": game.promote()
    case "mode":
      game.mode = [.arena, .expedition, .sandbox][n]
      game.change()
    case "doc":
      game.doctrine = (game.doctrine + n + 24) % 24
      game.change()
    case "custom":
      game.sandboxCustom.toggle()
      game.change()
    case "enemy":
      game.opposingDoctrine = (game.opposingDoctrine + 1) % 24
      game.change()
    case "mirror":
      game.sandboxMirror.toggle()
      game.change()
    case "count":
      game.sandboxCount = min(2000, max(100, game.sandboxCount + n))
      game.change()
    case "cast": game.ability(n)
    case "pause":
      if game.page == .battle {
        game.paused.toggle()
        game.change()
      }
    case "speed":
      game.cheats.speed = n == 0 ? (game.cheats.speed % 3) + 1 : n
      game.change()
    case "retreat":
      game.battle?.winner = 1
      game.settle()
    case "reportside":
      scenes.reportSide = 1 - scenes.reportSide
      scenes.reportPage = 0
      game.change()
    case "report":
      let rows = game.battle?.records.filter { $0.team == scenes.reportSide }.count ?? 1
      let pages = max(1, (rows + 7) / 8)
      scenes.reportPage = (scenes.reportPage + n + pages) % pages
      game.change()
    case "codex":
      game.codexPage = (game.codexPage + n + 7) % 7
      game.change()
    case "flag":
      switch n {
      case 0: game.cheats.gold.toggle()
      case 1: game.cheats.crystal.toggle()
      case 2:
        game.cheats.morale.toggle()
        if game.cheats.morale { game.battle?.morale = 100 }
      case 3:
        game.cheats.heroes.toggle()
        scenes.benchPage = 0
        if !game.available.contains(game.selectedHero) { game.selectedHero = game.available[0] }
      case 4: game.cheats.immortal.toggle()
      case 5:
        game.cheats.travel.toggle()
        if !game.cheats.travel && game.book.selected > game.book.frontier {
          game.select(game.book.frontier)
          scenes.chapter = game.book.chapter
        }
      default: break
      }
      game.battle?.liveCheats = game.cheats
      game.change()
    case "jump":
      if game.cheats.travel {
        game.select(min(72, max(1, game.book.selected + n)))
        scenes.chapter = game.book.chapter
      } else {
        game.change("请先开启任意关卡直达")
      }
    case "mute": mute?()
    default: break
    }
  }
  func key(_ ch: String, code: UInt16, page: Page) -> Bool {
    let commands = [
      " ": "pause", "1": "speed.1", "2": "speed.2", "3": "speed.3", "q": "cast.0", "w": "cast.1",
      "e": "cast.2", "?": "help", "h": "help", "c": "cheats", "m": "mute",
    ]
    if let action = commands[ch.lowercased()] {
      run(action)
      return true
    }
    if code == 123 || code == 124, page == .map || page == .codex {
      run((page == .map ? "chapter." : "codex.") + (code == 123 ? "-1" : "1"))
      return true
    }
    return false
  }
}
@MainActor func logical(_ view: NSView, _ event: NSEvent) -> CGPoint {
  let point = view.convert(event.locationInWindow, from: nil)
  let b = view.bounds
  let ratio = min(b.width / 1200, b.height / 760)
  return CGPoint(
    x: (point.x - (b.width - 1200 * ratio) / 2) / ratio,
    y: (b.height - point.y - (b.height - 760 * ratio) / 2) / ratio)
}
@MainActor final class FieldView: MTKView, MTKViewDelegate {
  let driver: LegionRenderer, orders: Orders
  var sound: Score?, last = CACurrentMediaTime(), acc = 0.0, pressed: String?
  init(driver: LegionRenderer, orders: Orders) {
    self.driver = driver
    self.orders = orders
    super.init(frame: NSRect(x: 0, y: 0, width: 1200, height: 760), device: driver.device)
    colorPixelFormat = .bgra8Unorm
    framebufferOnly = true
    preferredFramesPerSecond = 120
    delegate = self
  }
  required init(coder: NSCoder) { fatalError() }
  override var acceptsFirstResponder: Bool { true }
  override func viewDidMoveToWindow() {
    super.viewDidMoveToWindow()
    window?.makeFirstResponder(self)
  }
  func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
  func draw(in view: MTKView) {
    let now = CACurrentMediaTime()
    let g = orders.game
    let desired = g.page == .battle && !g.paused ? 120 : 30
    if preferredFramesPerSecond != desired { preferredFramesPerSecond = desired }
    let elapsed = min(0.2, max(0, now - last))
    last = now
    if g.page == .battle && !g.paused {
      acc += elapsed
      while acc >= 1.0 / 60 {
        g.tick(1.0 / 60)
        acc -= 1.0 / 60
      }
      if let b = g.battle, b.soundBits != 0 {
        sound?.synth.command(b.soundBits, war: true)
        b.soundBits = 0
      }
    } else {
      acc = 0
      sound?.synth.command(0, war: false)
    }
    guard let d = currentDrawable else { return }
    do { try driver.render(to: d.texture, drawable: d) } catch {
      g.change(error.localizedDescription)
    }
  }
  func hit(_ event: NSEvent) -> String? {
    let p = logical(self, event)
    return driver.hits.last { $0.0.contains(p) }?.1
  }
  override func mouseDown(with event: NSEvent) {
    window?.makeFirstResponder(self)
    pressed = hit(event)
  }
  override func mouseUp(with event: NSEvent) {
    defer { pressed = nil }
    guard let a = pressed, let b = hit(event) else { return }
    if a != b, a.hasPrefix("slot."), b.hasPrefix("slot."), let i = Int(a.dropFirst(5)),
      let j = Int(b.dropFirst(5))
    {
      orders.game.swap(i, j)
      orders.game.selectedSlot = j
    } else if a == b {
      orders.run(a)
    }
  }
  override func keyDown(with event: NSEvent) {
    if !orders.key(
      event.charactersIgnoringModifiers ?? "", code: event.keyCode, page: orders.game.page)
    {
      super.keyDown(with: event)
    }
  }
}
@MainActor final class BookView: NSView {
  let page: Page, orders: Orders
  var art: FrameArt?, revision = -1
  init(_ page: Page, _ orders: Orders) {
    self.page = page
    self.orders = orders
    super.init(frame: NSRect(x: 0, y: 0, width: 1000, height: 633))
  }
  required init?(coder: NSCoder) { fatalError() }
  override var acceptsFirstResponder: Bool { true }
  override func draw(_ dirty: NSRect) {
    if art == nil || revision != orders.game.revision {
      art = orders.scenes.frame(page)
      revision = orders.game.revision
    }
    let c = NSGraphicsContext.current!.cgContext
    let ratio = min(bounds.width / 1200, bounds.height / 760)
    c.setFillColor(color(deep))
    c.fill(bounds)
    if let art {
      c.draw(
        art.image,
        in: CGRect(
          x: (bounds.width - 1200 * ratio) / 2, y: (bounds.height - 760 * ratio) / 2,
          width: 1200 * ratio, height: 760 * ratio))
    }
  }
  override func mouseDown(with event: NSEvent) {
    let p = logical(self, event)
    if let key = art?.hits.last(where: { $0.0.contains(p) })?.1 {
      orders.run(key)
      needsDisplay = true
    }
  }
  override func keyDown(with event: NSEvent) {
    if orders.key(event.charactersIgnoringModifiers ?? "", code: event.keyCode, page: page) {
      needsDisplay = true
    } else {
      super.keyDown(with: event)
    }
  }
}
@MainActor final class GameApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
  var window: NSWindow!, field: FieldView!, panels = [String: NSPanel](), orders: Orders!,
    refresh: Timer?
  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      let g = try Campaign(Archive.player())
      let sc = Scenes(g)
      let renderer = try LegionRenderer(sc)
      orders = Orders(g, sc)
      field = FieldView(driver: renderer, orders: orders)
      let title = "Mini Warriors · 阿尔格斯军团志"
      window = NSWindow(
        contentRect: field.bounds, styleMask: [.titled, .closable, .miniaturizable, .resizable],
        backing: .buffered, defer: false)
      window.title = title
      window.contentAspectRatio = NSSize(width: 1200, height: 760)
      window.minSize = NSSize(width: 800, height: 520)
      window.contentView = field
      window.delegate = self
      orders.showPanel = { [weak self] page in self?.panel(page) }
      let noSound = ProcessInfo.processInfo.environment["MINI_WARRIORS_SILENT"] == "1"
      if !noSound {
        let score = Score()
        field.sound = score
        try? score.toggle()
      }
      orders.mute = { [weak self] in
        guard let score = self?.field.sound else { return }
        do {
          try score.toggle()
          g.change(score.audible ? "音乐已开启" : "音乐已关闭")
        } catch { g.change("音频设备不可用") }
      }
      let bar = NSMenu()
      let item = NSMenuItem()
      bar.addItem(item)
      let menu = NSMenu()
      menu.addItem(
        withTitle: "退出 Mini Warriors", action: #selector(NSApplication.terminate(_:)),
        keyEquivalent: "q")
      item.submenu = menu
      NSApp.mainMenu = bar
      window.center()
      window.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
      refresh = Timer.scheduledTimer(withTimeInterval: 0.24, repeats: true) { [weak self] _ in
        MainActor.assumeIsolated {
          guard let self else { return }
          for p in self.panels.values where p.isVisible {
            if let v = p.contentView as? BookView, v.revision != self.orders.game.revision {
              v.needsDisplay = true
            }
          }
        }
      }
    } catch {
      FileHandle.standardError.write(Data("Mini Warriors: \(error)\n".utf8))
      NSApp.terminate(nil)
    }
  }
  func panel(_ page: Page) {
    if let panel = panels[page.rawValue] {
      panel.makeKeyAndOrderFront(nil)
      return
    }
    let v = BookView(page, orders)
    let p = NSPanel(
      contentRect: v.bounds, styleMask: [.titled, .closable, .resizable, .utilityWindow],
      backing: .buffered, defer: false)
    p.title = page == .codex ? "军团图鉴与指挥手册" : "军需官 · 实时秘籍"
    p.isReleasedWhenClosed = false
    p.becomesKeyOnlyIfNeeded = false
    p.hidesOnDeactivate = false
    p.contentAspectRatio = NSSize(width: 1200, height: 760)
    p.contentView = v
    p.center()
    p.makeKeyAndOrderFront(nil)
    p.makeFirstResponder(v)
    panels[page.rawValue] = p
  }
  func windowWillClose(_ n: Notification) {
    if (n.object as? NSWindow) === window { NSApp.terminate(nil) }
  }
  func applicationWillTerminate(_ notification: Notification) {
    refresh?.invalidate()
    if orders?.game.dirty == true { orders.game.save("已保存") }
  }
}
