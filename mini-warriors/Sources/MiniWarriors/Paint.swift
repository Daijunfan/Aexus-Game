import AppKit
import ImageIO
import UniformTypeIdentifiers

enum Images {
  static func url(_ name: String) -> URL {
    if let file = Bundle.main.resourceURL?.appendingPathComponent("Art/" + name),
      FileManager.default.fileExists(atPath: file.path)
    {
      return file
    }
    return Bundle.module.resourceURL!.appendingPathComponent("Art/" + name)
  }
  static func read(_ name: String) -> CGImage {
    let src = CGImageSourceCreateWithURL(url(name) as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(src, 0, nil)!
  }
  static let atlas = read("atlas.png"), realm = read("realm.jpg"), inn = read("inn.jpg"),
    field = read("field.jpg"), crest = read("crest.jpg")
  static let icon: CGImage = {
    let w = 1024
    let c = CGContext(
      data: nil, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let rect = CGRect(x: 24, y: 24, width: 976, height: 976)
    c.addPath(CGPath(roundedRect: rect, cornerWidth: 166, cornerHeight: 166, transform: nil))
    c.clip()
    c.interpolationQuality = .high
    c.draw(crest, in: rect)
    return c.makeImage()!
  }()
  static let provinces: [CGImage] = {
    let sheet = read("provinces.jpg")
    let w = sheet.width / 2
    let h = sheet.height / 3
    return (0..<6).map { i in
      sheet.cropping(to: CGRect(x: i % 2 * w + 2, y: i / 2 * h + 2, width: w - 4, height: h - 4))!
    }
  }()
  static let faces: [CGImage] = (0..<4).flatMap { page -> [CGImage] in
    let sheet = read("portraits\(page).jpg")
    let w = sheet.width
    let h = sheet.height
    return (0..<12).map { i in
      let x = i % 4 * w / 4
      let y = i / 4 * h / 3
      return sheet.cropping(
        to: CGRect(
          x: x + 2, y: y + 2, width: (i % 4 + 1) * w / 4 - x - 4,
          height: (i / 4 + 1) * h / 3 - y - 4))!
    }
  }
  static let tiles: [CGImage] = (0..<198).map { i in
    let s = atlas.width / 16
    return atlas.cropping(to: CGRect(x: (i % 16) * s, y: (i / 16) * s, width: s, height: s))!
  }
  static func export(_ img: CGImage, _ url: URL) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard
      let out = CGImageDestinationCreateWithURL(
        url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { throw GameError.message("无法写入 \(url.path)") }
    CGImageDestinationAddImage(out, img, nil)
    guard CGImageDestinationFinalize(out) else { throw GameError.message("PNG 编码失败") }
  }
}
struct Box {
  let x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat
  init(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
    self.x = x
    self.y = y
    self.w = w
    self.h = h
  }
  var rect: CGRect { CGRect(x: x, y: 760 - y - h, width: w, height: h) }
  func contains(_ p: CGPoint) -> Bool { p.x >= x && p.x < x + w && p.y >= y && p.y < y + h }
}
func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
  CGColor(
    srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
let pine = 0x182e32
let deep = 0x102328
let gold = 0xe8c582
let cream = 0xffedc9
let soft = 0xbacac1
let teal = 0x477c7e
let clay = 0x9c5141
final class Paper {
  let c: CGContext
  var hits = [(Box, String)]()
  init(_ c: CGContext) { self.c = c }
  func fill(_ b: Box, _ col: Int, _ a: CGFloat = 1, _ r: CGFloat = 0) {
    c.setFillColor(color(col, a))
    c.addPath(CGPath(roundedRect: b.rect, cornerWidth: r, cornerHeight: r, transform: nil))
    c.fillPath()
  }
  func line(
    _ x: CGFloat, _ y: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ col: Int, width: CGFloat = 1,
    alpha: CGFloat = 1
  ) {
    c.setStrokeColor(color(col, alpha))
    c.setLineWidth(width)
    c.move(to: CGPoint(x: x, y: 760 - y))
    c.addLine(to: CGPoint(x: x2, y: 760 - y2))
    c.strokePath()
  }
  func edge(_ b: Box, _ col: Int, _ a: CGFloat = 1, _ r: CGFloat = 0) {
    c.setStrokeColor(color(col, a))
    c.setLineWidth(1)
    c.addPath(
      CGPath(
        roundedRect: b.rect.insetBy(dx: 0.5, dy: 0.5), cornerWidth: r, cornerHeight: r,
        transform: nil))
    c.strokePath()
  }
  func panel(_ b: Box, _ col: Int = pine) {
    fill(b, col, 0.97, 9)
    edge(b, gold, 0.62, 9)
    edge(Box(b.x + 4, b.y + 4, b.w - 8, b.h - 8), gold, 0.17, 6)
  }
  func text(
    _ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ col: Int = cream,
    _ width: CGFloat = 1100, _ font: String = "PingFangSC-Medium", align: NSTextAlignment = .left
  ) {
    let f = NSFont(name: font, size: size) ?? .systemFont(ofSize: size, weight: .medium)
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = .byTruncatingTail
    let at: [NSAttributedString.Key: Any] = [
      .font: f, .foregroundColor: NSColor(cgColor: color(col))!, .paragraphStyle: style,
    ]
    (s as NSString).draw(in: Box(x, y, width, size * 1.7).rect, withAttributes: at)
  }
  func image(_ img: CGImage, _ b: Box, cover: Bool = false) {
    var src = img
    if cover {
      let w = CGFloat(img.width)
      let h = CGFloat(img.height)
      let ratio = b.w / b.h
      let crop =
        w / h > ratio
        ? CGRect(x: (w - h * ratio) / 2, y: 0, width: h * ratio, height: h)
        : CGRect(x: 0, y: (h - w / ratio) / 2, width: w, height: w / ratio)
      src = img.cropping(to: crop) ?? img
    }
    c.draw(src, in: b.rect)
  }
  func button(_ title: String, _ b: Box, _ key: String, primary: Bool = false, active: Bool = false)
  {
    fill(b, primary ? 0xe7bc75 : active ? teal : 0x253e42, 1, 5)
    edge(b, primary ? 0xffdf99 : gold, active || primary ? 0.88 : 0.36, 5)
    text(title, b.x + 4, b.y + (b.h - 23) / 2, 15, primary ? deep : cream, b.w - 8, align: .center)
    hits.append((b, key))
  }
  func head(_ english: String, _ cn: String, _ x: CGFloat, _ y: CGFloat) {
    text(english, x, y, 15, gold, 700, "AvenirNext-DemiBold")
    text(cn, x, y + 22, 34, cream, 680, "Songti SC Bold")
  }
  func note(_ s: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat = 460) {
    text(s, x, y, 14, soft, width)
  }
  func divider(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat) { line(x, y, x + w, y, gold, alpha: 0.34) }
  func portrait(_ id: Int, _ b: Box) {
    let size = min(b.w, b.h)
    let inner = Box(b.x + (b.w - size) / 2 + 2, b.y + (b.h - size) / 2 + 2, size - 4, size - 4)
    c.saveGState()
    c.addPath(CGPath(roundedRect: inner.rect, cornerWidth: 6, cornerHeight: 6, transform: nil))
    c.clip()
    image(Images.faces[id], inner, cover: true)
    c.restoreGState()
    edge(inner, gold, 0.55, 6)
  }
}
struct FrameArt {
  let image: CGImage
  let hits: [(Box, String)]
}
func paperFrame(scale: Int = 2, _ body: (Paper) -> Void) -> FrameArt {
  let width = 1200 * scale
  let height = 760 * scale
  let c = CGContext(
    data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
  c.interpolationQuality = .high
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
  let p = Paper(c)
  body(p)
  NSGraphicsContext.restoreGraphicsState()
  return FrameArt(image: c.makeImage()!, hits: p.hits)
}
