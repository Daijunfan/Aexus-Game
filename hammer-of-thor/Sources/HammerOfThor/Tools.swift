import AppKit
import GameCore
import ImageIO
import UniformTypeIdentifiers

@MainActor enum Offscreen {
  static func fixture(_ scene: String, _ art: Artwork) throws -> (Interface, NSPanel?) {
    let g = GameEngine(path: ":memory:")
    let ui = Interface(g)
    ui.time = 3.25
    if scene == "menu" { return (ui, nil) }
    if scene == "guide" || scene == "controls" {
      let p = GameApplication.makeGuide(game: g, art: art)
      let manual = (p.contentView as! ArenaView).ui
      manual.tab = scene == "guide" ? 1 : 0
      manual.selection = scene == "guide" ? 1 : 0
      guard !p.isVisible else { throw Failure("图鉴意外显示") }
      return (manual, p)
    }
    ui.page = .battle
    if ["shop", "equipment", "result"].contains(scene) {
      Trials.fight(g)
      guard g.battle.result == .clear, !g.progress.bag.isEmpty else { throw Failure("关卡未产出战利品") }
      if scene != "result" {
        g.equip(0)
        g.forge(0)
        g.cheat("gold", true)
        g.purchase(1)
        g.purchase(2)
        g.cheat("gold", false)
        ui.page = .store
        ui.tab = scene == "equipment" ? 1 : 0
      }
      return (ui, nil)
    }
    let realm: Int
    if scene.hasPrefix("realm"), let i = Int(scene.dropFirst(5)), (1...6).contains(i) {
      realm = i - 1
    } else if ["battle", "thunder", "boss"].contains(scene) {
      realm = scene == "boss" ? 5 : (scene == "thunder" ? 3 : 0)
    } else {
      throw Failure("未知场景 \(scene)")
    }
    g.jump(scene == "boss" ? Realm.all[realm].end : Realm.all[realm].start + 2)
    for id in [6, 8, 3] { g.recruit(id) }
    if scene == "boss" {
      g.cheat("gem", true)
      g.cheat("gold", true)
    }
    let total = scene == "boss" ? 4800 : 720
    for t in 0..<total {
      g.tick(1 / 60)
      if t < 130 { g.movement = 1 } else { g.movement = 0 }
      if scene != "boss" && g.battle.heroHP < g.maxHero * 0.6 && g.battle.cooldowns[6] <= 0 {
        g.cast(6, at: g.battle.heroX)
      }
      if scene == "boss" {
        if t % 210 == 0 { g.recruit([9, 12, 5, 7][(t / 210) % 4]) }
        if let boss = g.battle.foes.first(where: { $0.art >= 51 }), boss.x < 82 { break }
      }
    }
    if scene == "boss" {
      guard g.battle.foes.contains(where: { $0.art >= 51 }) else { throw Failure("Boss 未实际生成") }
      g.cheat("gold", false)
      g.cheat("gem", false)
    }
    if scene == "thunder" {
      while g.battle.down > 0 && g.battle.result == .active { g.tick(1 / 120) }
      ui.armed = 1
      g.cast(1, at: 65)
      guard g.effects.contains(where: { $0.kind == "storm" }) else { throw Failure("闪电未实际施放") }
    }
    ui.time = g.battle.time
    return (ui, nil)
  }
  static func context(_ scale: Int) throws -> CGContext {
    guard (1...4).contains(scale),
      let cg = CGContext(
        data: nil, width: 1152 * scale, height: 720 * scale, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue
          | CGImageAlphaInfo.premultipliedFirst.rawValue)
    else { throw Failure("无效离屏尺寸") }
    cg.translateBy(x: 0, y: Double(720 * scale))
    cg.scaleBy(x: Double(scale), y: -Double(scale))
    return cg
  }
  static func paint(_ cg: CGContext, _ ui: Interface, _ art: Artwork) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    Canvas(cg, art, ui).draw()
    NSGraphicsContext.restoreGraphicsState()
  }
  static func png(_ img: CGImage, _ path: String) throws {
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard
      let dest = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw Failure("无法写入 \(path)") }
    CGImageDestinationAddImage(dest, img, nil)
    guard CGImageDestinationFinalize(dest) else { throw Failure("PNG 导出失败") }
  }
  static func snapshot(_ scene: String, _ path: String, _ scale: Int) throws {
    let art = try Artwork()
    let (ui, panel) = try fixture(scene, art)
    let cg = try context(scale)
    if let panel, let frame = panel.contentView?.superview {
      panel.setContentSize(NSSize(width: 1152, height: 720))
      frame.layoutSubtreeIfNeeded()
      let size = frame.bounds.size
      guard
        let bitmap = NSBitmapImageRep(
          bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale,
          pixelsHigh: Int(size.height) * scale, bitsPerSample: 8, samplesPerPixel: 4,
          hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
          bitsPerPixel: 0)
      else { throw Failure("无法创建图鉴窗位图") }
      bitmap.size = size
      frame.cacheDisplay(in: frame.bounds, to: bitmap)
      guard let img = bitmap.cgImage, !panel.isVisible else { throw Failure("图鉴窗离屏捕获失败") }
      try png(img, path)
      print("NSPanel · \(img.width)×\(img.height) · \(path)")
      return
    }
    paint(cg, ui, art)
    guard let img = cg.makeImage() else { throw Failure("位图为空") }
    try png(img, path)
    print("\(scene) · \(img.width)×\(img.height) · \(path)")
  }
  static func bench(_ scale: Int = 1) throws -> String {
    let art = try Artwork()
    let (ui, _) = try fixture("realm6", art)
    let cg = try context(scale)
    let g = ui.game
    g.cheat("gold", true)
    g.cheat("gem", true)
    for id in 0..<24 { g.recruit(id) }
    var frames: [Double] = []
    var ticks: [Double] = []
    var maxArmy = 0
    var maxFoes = 0
    for i in 0..<1320 {
      let a = DispatchTime.now().uptimeNanoseconds
      g.tick(1.0 / 120)
      ui.time += 1.0 / 120
      let b = DispatchTime.now().uptimeNanoseconds
      autoreleasepool {
        paint(cg, ui, art)
        cg.flush()
      }
      let c = DispatchTime.now().uptimeNanoseconds
      if i >= 120 {
        frames.append(Double(c - a) / 1e6)
        ticks.append(Double(b - a) / 1e6)
      }
      maxArmy = max(maxArmy, g.holding)
      maxFoes = max(maxFoes, g.battle.foes.count)
    }
    frames.sort()
    ticks.sort()
    let p95 = frames[1140]
    let p99 = frames[1188]
    guard maxArmy >= 24, maxFoes > 0, p95 < 8.333 else {
      throw Failure(
        String(format: "120Hz budget missed: p95 %.3f ms; army %d, foes %d", p95, maxArmy, maxFoes))
    }
    return String(
      format:
        "1200 offscreen \(1152*scale)×\(720*scale) frames @ 120 Hz · logic p95 %.3f ms · frame p95 %.3f / p99 %.3f / max %.3f ms · max %d allies, %d enemies",
      ticks[1140], p95, p99, frames.last!, maxArmy, maxFoes)
  }
  static func smoke() throws -> String {
    let art = try Artwork()
    let g = GameEngine(path: ":memory:")
    let ui = Interface(g)
    let cg = try context(1)
    let v = ArenaView(ui, art)
    v.testing = true
    paint(cg, ui, art)
    v.padKey("a")
    guard ui.page == .battle else { throw Failure("手柄营地导航") }
    paint(cg, ui, art)
    let n = g.holding
    v.padKey("x")
    guard g.holding == n + 1 else { throw Failure("手柄招募") }
    if let key = NSEvent.keyEvent(
      with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
      context: nil, characters: "2", charactersIgnoringModifiers: "2", isARepeat: false, keyCode: 19
    ) {
      v.keyDown(with: key)
    }
    guard g.holding == n + 2 else { throw Failure("键盘招募") }
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
      guard
        let e = NSEvent.mouseEvent(
          with: type, location: pt(700, 720 - 350), modifierFlags: [], timestamp: 0,
          windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)
      else { throw Failure("鼠标事件") }
      if type == .leftMouseDown { v.mouseDown(with: e) } else { v.mouseUp(with: e) }
    }
    guard g.battle.cooldowns[0] > 0 else { throw Failure("鼠标战地落点") }
    v.padKey("rb")
    v.padKey("y")
    guard g.battle.cooldowns[1] > 0 else { throw Failure("手柄符文") }
    let hidden = NSWindow(
      contentRect: v.bounds, styleMask: [.borderless], backing: .buffered, defer: true)
    hidden.contentView = v
    paint(cg, ui, art)
    for (type, point) in [
      (NSEvent.EventType.leftMouseDown, pt(1043, 620)), (.leftMouseDragged, pt(790, 375)),
      (.leftMouseUp, pt(790, 375)),
    ] {
      let pos = v.convert(point, to: nil)
      let event = NSEvent.mouseEvent(
        with: type, location: pos, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
        eventNumber: 2, clickCount: 1, pressure: 1)!
      switch type {
      case .leftMouseDown: v.mouseDown(with: event)
      case .leftMouseDragged: v.mouseDragged(with: event)
      default: v.mouseUp(with: event)
      }
    }
    guard ui.armed == 2, g.battle.frenzy > 0, !hidden.isVisible else { throw Failure("拖放符文") }
    ui.perform(.store)
    ui.perform(.tab(2))
    ui.perform(.page(1))
    ui.perform(.select(8))
    guard ui.page == .store, ui.selection == 8 else { throw Failure("兵种工坊分页") }
    ui.perform(.resume)
    let guide = GameApplication.makeGuide(game: g, art: art)
    let t = g.battle.time
    g.tick(0.01)
    guard g.battle.time > t && !guide.isVisible else { throw Failure("非模态图鉴") }
    let (boss, _) = try fixture("boss", art)
    guard boss.game.battle.foes.contains(where: { $0.art >= 51 }) else { throw Failure("Boss") }
    return
      "background UI · keyboard, mouse, spell drag & controller mappings · nonmodal NSPanel · armory paging · boss spawn"
  }
}
