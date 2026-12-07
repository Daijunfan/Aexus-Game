import AppKit
import GameCore
import ImageIO

enum Page { case menu, battle, store, guide }
enum Action: Hashable {
  case campaign, survival, menu, store, guide, resume, pause, next, swing
  case jump(Int)
  case recruit(Int)
  case cast(Int)
  case pageUnits(Int)
  case pageRunes(Int)
  case tab(Int)
  case page(Int)
  case select(Int)
  case buy(Int)
  case forge(Int)
  case equip(Int)
  case sell(Int)
  case train(Int)
  case promote(Int)
}
struct Hit {
  let rect: CGRect
  let action: Action
}
@MainActor final class Interface {
  let game: GameEngine
  var page = Page.menu, previous = Page.menu, tab = 0, offset = 0, selection = 0, squad = 0,
    spells = 0, armed = 0
  var focus: Int?, hover: CGPoint?, aim = 65.0, drag: CGPoint?, time = 0.0
  var aiming = false
  var hits: [Hit] = [], openGuide: (() -> Void)?, onSound: ((Cue) -> Void)?
  init(_ game: GameEngine) { self.game = game }
  func perform(_ action: Action) {
    let ranks = game.progress.ranks
    let runes = game.progress.runes
    let worn = game.progress.worn
    switch action {
    case .campaign, .survival:
      game.switchMode(endless: action == .survival)
      page = .battle
    case .menu:
      game.save()
      page = .menu
    case .store:
      previous = page
      page = .store
      tab = 0
      offset = 0
      selection = 0
    case .guide: openGuide?()
    case .resume: page = previous
    case .pause: game.togglePause()
    case .next:
      if !game.progress.endless && game.battle.result == .clear && game.battle.level == 50 {
        page = .menu
      } else {
        game.advance()
      }
    case .swing: game.melee()
    case .jump(let n):
      game.jump(n)
      page = .battle
    case .recruit(let id): game.recruit(id)
    case .cast(let id):
      armed = id
      game.cast(id, at: aim)
    case .pageUnits(let d): squad = (squad + d + 7) % 7
    case .pageRunes(let d):
      spells = (spells + d + 4) % 4
      armed = spells * 3
    case .tab(let t):
      tab = t
      offset = 0
      selection = 0
    case .page(let d):
      offset = max(0, offset + d)
      selection = offset * pageSize
    case .select(let i): selection = i
    case .buy(let s): game.purchase(s)
    case .forge(let s): game.forge(s)
    case .equip(let i):
      game.equip(i)
      selection = max(0, min(i, game.progress.bag.count - 1))
      offset = selection / pageSize
    case .sell(let i):
      game.sell(i)
      selection = max(0, min(i, game.progress.bag.count - 1))
      offset = selection / pageSize
    case .train(let i): game.train(i)
    case .promote(let i): game.promote(i)
    }
    if ranks != game.progress.ranks || runes != game.progress.runes || worn != game.progress.worn {
      onSound?(.level)
    }
    focus = nil
  }
  var pageSize: Int { page == .guide ? 7 : 6 }
  func focusMove(_ dx: Double, _ dy: Double) {
    guard !hits.isEmpty else { return }
    guard let f = focus, hits.indices.contains(f) else {
      focus = 0
      return
    }
    let base = hits[f].rect
    let options = hits.indices.filter { i in
      let r = hits[i].rect
      return (r.midX - base.midX) * dx + (r.midY - base.midY) * dy > 1
    }
    focus =
      options.min { i, j in
        func distance(_ r: CGRect) -> Double {
          let x = r.midX - base.midX
          let y = r.midY - base.midY
          return hypot(x, y) + abs(dx * y - dy * x) * 3.2
        }
        return distance(hits[i].rect) < distance(hits[j].rect)
      } ?? f
  }
  func activate() {
    if let f = focus, hits.indices.contains(f) {
      perform(hits[f].action)
    } else if page == .menu {
      perform(.campaign)
    }
  }
}
@MainActor final class Artwork {
  let worlds: [CGImage], skies: [CGImage], ridges: [CGImage], sprites: [[CGImage]],
    relics: [[CGImage]], chieftain: CGImage
  private let scaled = NSCache<NSString, CGImage>()
  func raster(_ image: CGImage, _ width: Int, _ height: Int) -> CGImage {
    guard width > 0, height > 0, width <= 6000, height <= 5000 else { return image }
    let key = "\(ObjectIdentifier(image))-\(width)x\(height)" as NSString
    if let hit = scaled.object(forKey: key) { return hit }
    let opaque =
      image.alphaInfo == .none || image.alphaInfo == .noneSkipLast
      || image.alphaInfo == .noneSkipFirst
    let alpha: CGImageAlphaInfo = opaque ? .noneSkipFirst : .premultipliedFirst
    let info = CGBitmapInfo.byteOrder32Little.rawValue | alpha.rawValue
    guard
      let buf = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)
    else { return image }
    buf.interpolationQuality = .none
    buf.setBlendMode(.copy)
    buf.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let out = buf.makeImage() else { return image }
    scaled.setObject(out, forKey: key, cost: width * height * 4)
    return out
  }
  private var scenery: [Int: CGImage] = [:]
  func landscape(_ realm: Int, _ heroX: Double) -> CGImage {
    // All layers share the original pixel grid. Composite only when the camera crosses a pixel.
    let step = Int(((heroX - 50) / 9).rounded())
    let key = realm * 32 + step + 10
    if let found = scenery[key] { return found }
    guard
      let ctx = CGContext(
        data: nil, width: 576, height: 248, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { return worlds[realm] }
    ctx.interpolationQuality = .none
    ctx.draw(skies[realm], in: CGRect(x: -2 - step / 3, y: 0, width: 580, height: 248))
    ctx.draw(ridges[realm], in: CGRect(x: -6 - step, y: 0, width: 588, height: 248))
    guard let result = ctx.makeImage() else { return worlds[realm] }
    scenery[key] = result
    return result
  }
  init() throws {
    // Bundle resources also work when the executable is invoked from outside its repository.
    let direct = Bundle.main.resourceURL?.appendingPathComponent("Art")
    let dir: URL
    if let direct,
      FileManager.default.fileExists(atPath: direct.appendingPathComponent("army.png").path)
    {
      dir = direct
    } else {
      dir = Bundle.module.resourceURL!.appendingPathComponent("Art")
    }
    func load(_ name: String) throws -> CGImage {
      guard let s = CGImageSourceCreateWithURL(dir.appendingPathComponent(name) as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(
          s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
      else { throw Failure("缺少美术资源 \(name)") }
      return image
    }
    scaled.totalCostLimit = 96 * 1024 * 1024
    worlds = try (0..<6).map { try load("world\($0).png") }
    skies = try (0..<6).map { try load("sky\($0).png") }
    ridges = try (0..<6).map { try load("ridge\($0).png") }
    let items = try load("relics.png")
    relics = (0..<4).map { r in
      (0..<4).map { s in items.cropping(to: CGRect(x: s * 96, y: r * 96, width: 96, height: 96))! }
    }
    chieftain = try load("chieftain.png")
    let sheet = try load("army.png")
    sprites = (0..<57).map { row in
      (0..<5).map { f in sheet.cropping(to: CGRect(x: f * 64, y: row * 64, width: 64, height: 64))!
      }
    }
  }
}
@MainActor final class Canvas {
  static let W = 1152.0, H = 720.0
  let cg: CGContext, art: Artwork, ui: Interface
  let bg = 0x111b23, plate = 0x182730, light = 0xf5e8cf, muted = 0xa6b5b4, gold = 0xf1bf70,
    edge = 0x384950, teal = 0x8bdcd0
  static var colors: [Int: NSColor] = [:], fonts: [String: NSFont] = [:]
  init(_ context: CGContext, _ art: Artwork, _ ui: Interface) {
    cg = context
    self.art = art
    self.ui = ui
  }
  func color(_ c: Int) -> NSColor {
    if let n = Self.colors[c] { return n }
    let n = NSColor(
      srgbRed: CGFloat((c >> 16) & 255) / 255, green: CGFloat((c >> 8) & 255) / 255,
      blue: CGFloat(c & 255) / 255, alpha: 1)
    Self.colors[c] = n
    return n
  }
  func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int, _ a: Double = 1) {
    cg.setFillColor(color(c).cgColor)
    cg.setAlpha(a)
    cg.fill(CGRect(x: x, y: y, width: w, height: h))
    cg.setAlpha(1)
  }
  func border(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int, _ width: Double = 1) {
    cg.setStrokeColor(color(c).cgColor)
    cg.setLineWidth(width)
    cg.stroke(CGRect(x: x + 0.5, y: y + 0.5, width: w - 1, height: h - 1))
  }
  func line(_ points: [CGPoint], _ c: Int, _ w: Double = 1, _ a: Double = 1) {
    guard let first = points.first else { return }
    cg.beginPath()
    cg.move(to: first)
    for p in points.dropFirst() { cg.addLine(to: p) }
    cg.setLineWidth(w)
    cg.setStrokeColor(color(c).cgColor)
    cg.setAlpha(a)
    cg.strokePath()
    cg.setAlpha(1)
  }
  func poly(_ pts: [CGPoint], _ c: Int) {
    guard let first = pts.first else { return }
    cg.beginPath()
    cg.move(to: first)
    for p in pts.dropFirst() { cg.addLine(to: p) }
    cg.closePath()
    cg.setFillColor(color(c).cgColor)
    cg.fillPath()
  }
  func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Int, _ a: Double = 1) {
    cg.setFillColor(color(c).cgColor)
    cg.setAlpha(a)
    cg.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    cg.setAlpha(1)
  }
  func gradient(_ r: CGRect, _ start: NSColor, _ end: NSColor, _ vertical: Bool = false) {
    let gr = CGGradient(
      colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
      colors: [start.cgColor, end.cgColor] as CFArray, locations: [0, 1])!
    cg.saveGState()
    cg.clip(to: r)
    cg.drawLinearGradient(
      gr, start: r.origin,
      end: CGPoint(x: vertical ? r.minX : r.maxX, y: vertical ? r.maxY : r.minY), options: [])
    cg.restoreGState()
  }
  func img(_ image: CGImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
    cg.saveGState()
    cg.translateBy(x: x, y: y + h)
    cg.scaleBy(x: 1, y: -1)
    cg.interpolationQuality = .none
    let target = art.raster(
      image, Int((w * abs(cg.ctm.a)).rounded()), Int((h * abs(cg.ctm.d)).rounded()))
    cg.draw(target, in: CGRect(x: 0, y: 0, width: w, height: h))
    cg.restoreGState()
  }
  func sprite(_ artID: Int, _ frame: Int, _ x: Double, _ foot: Double, _ size: Double) {
    img(art.sprites[artID][frame], round(x - size * 0.5), round(foot - size), size, size)
  }
  func words(
    _ s: String, _ x: Double, _ y: Double, _ size: Double, _ col: Int, _ face: String = "ui",
    _ width: Double = 1100, _ align: NSTextAlignment = .left
  ) {
    let key = "\(face)-\(size)"
    let f: NSFont
    if let cached = Self.fonts[key] {
      f = cached
    } else {
      let family =
        [
          "ui": "PingFangSC-Medium", "bold": "PingFangSC-Semibold", "title": "Baskerville-Bold",
          "mono": "Menlo-Bold", "serif": "SongtiSC-Bold",
        ][face] ?? face
      f = NSFont(name: family, size: size) ?? NSFont.systemFont(ofSize: size, weight: .medium)
      Self.fonts[key] = f
    }
    let attr: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color(col)]
    let str = s as NSString
    let x2 =
      align == .left
      ? x : x + (width - str.size(withAttributes: attr).width) * (align == .center ? 0.5 : 1)
    str.draw(at: CGPoint(x: x2, y: y), withAttributes: attr)
  }
  func hit(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ act: Action) {
    ui.hits.append(Hit(rect: CGRect(x: x, y: y, width: w, height: h), action: act))
  }
  func button(
    _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ label: String, _ act: Action,
    _ primary: Bool = false
  ) {
    hit(x, y, w, h, act)
    let hot = ui.hover.map { ui.hits.last!.rect.contains($0) } ?? false
    rect(x, y, w, h, primary ? (hot ? 0xffd397 : gold) : (hot ? 0x30454b : plate))
    border(x, y, w, h, primary ? 0xffdfaa : edge)
    words(label, x, y + (h - 24) / 2, 15, primary ? bg : light, "bold", w, .center)
  }
  func bar(_ x: Double, _ y: Double, _ w: Double, _ value: Double, _ c: Int, _ h: Double = 5) {
    rect(x, y, w, h, 0x0b151b)
    rect(x, y, w * max(0, min(1, value)), h, c)
  }
  func draw() {
    ui.hits = []
    rect(0, 0, Self.W, Self.H, bg)
    switch ui.page {
    case .menu: menu()
    case .battle: battle()
    case .store: store()
    case .guide: guide()
    }
    if let i = ui.focus, ui.hits.indices.contains(i) {
      let r = ui.hits[i].rect
      border(r.minX - 2, r.minY - 2, r.width + 4, r.height + 4, teal, 3)
    }
    if ui.game.noticeTime > 0 && ui.page != .guide {
      let y = ui.page == .battle ? 484.0 : 661.0
      rect(424, y, 304, 32, 0x10212a, 0.94)
      words(ui.game.notice, 424, y + 4, 15, light, "bold", 304, .center)
    }
    if let error = ui.game.saveIssue {
      rect(0, 693, 1152, 27, 0x673c3e)
      words("存档异常 · " + error, 16, 695, 13, light)
    }
  }
}
func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
