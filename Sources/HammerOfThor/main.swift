import AppKit
import GameCore
import ImageIO

let args = Array(CommandLine.arguments.dropFirst())
let headless = args.first.map { $0.hasPrefix("--") && !$0.hasPrefix("-psn") } ?? false
if headless {
  NSApplication.shared.setActivationPolicy(.prohibited)
  do {
    func value(_ flag: String) -> String? {
      guard let i = args.firstIndex(of: flag), args.indices.contains(i + 1) else { return nil }
      return args[i + 1]
    }
    switch args.first {
    case "--self-test":
      print(try Trials.verifyLevels())
      print(try Offscreen.smoke())
      print(try Sound.check())
    case "--verify-levels": print(try Trials.verifyLevels())
    case "--simulate": print(try Trials.simulate())
    case "--audio-check": print(try Sound.check())
    case "--bench":
      guard let scale = Int(value("--scale") ?? "1") else { throw Failure("invalid scale") }
      print(try Offscreen.bench(scale))
    case "--snapshot":
      guard let out = value("--snapshot"), let scale = Int(value("--scale") ?? "2") else {
        throw Failure("snapshot requires output and integer scale")
      }
      try Offscreen.snapshot(value("--scene") ?? "battle", out, scale)
    case "--render-icon":
      guard let out = value("--render-icon"), let size = Int(value("--size") ?? "1024"),
        (16...2048).contains(size)
      else { throw Failure("icon size 16…2048") }
      let direct = Bundle.main.resourceURL?.appendingPathComponent("Art/icon.png")
      let file: URL
      if let direct, FileManager.default.fileExists(atPath: direct.path) {
        file = direct
      } else {
        file = Bundle.module.resourceURL!.appendingPathComponent("Art/icon.png")
      }
      guard let src = CGImageSourceCreateWithURL(file as CFURL, nil),
        let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
        let cg = CGContext(
          data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
          space: CGColorSpace(name: CGColorSpace.sRGB)!,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { throw Failure("图标资源不可读") }
      cg.interpolationQuality = .high
      cg.draw(img, in: CGRect(x: 0, y: 0, width: size, height: size))
      try Offscreen.png(cg.makeImage()!, out)
    default: throw Failure("unknown command \(args.first ?? "")")
    }
  } catch {
    FileHandle.standardError.write(Data("FAIL · \(error)\n".utf8))
    exit(1)
  }
} else {
  let app = NSApplication.shared
  let delegate = GameApplication()
  app.setActivationPolicy(.regular)
  app.delegate = delegate
  app.run()
}
