import AppKit
import Foundation

let args = Array(CommandLine.arguments.dropFirst())
func option(_ name: String) -> String? {
  guard let i = args.firstIndex(of: name), args.indices.contains(i + 1) else { return nil }
  return args[i + 1]
}
func integer(_ name: String, _ fallback: Int, _ range: ClosedRange<Int>) throws -> Int {
  guard args.contains(name) else { return fallback }
  guard let s = option(name), let i = Int(s), range.contains(i) else {
    throw GameError.message("\(name) 应在 \(range) 内")
  }
  return i
}
if args.isEmpty || args == ["launch"] {
  let app = NSApplication.shared
  let delegate = GameApp()
  app.setActivationPolicy(.regular)
  app.delegate = delegate
  app.run()
} else {
  NSApplication.shared.setActivationPolicy(.prohibited)
  do {
    switch args.first {
    case "ui-check": print(try auditPanels())
    case "--self-test": print(try checks())
    case "verify-campaign": print(try auditCampaign())
    case "audio-check": print(try Score().offlineAudit())
    case "snapshot", "render-icon":
      guard let out = option("--out") else { throw GameError.message("需要 --out 路径") }
      let scene = args.first == "render-icon" ? "icon" : (option("--scene") ?? "map")
      try demo(scene, integer("--scale", 2, 1...4), URL(fileURLWithPath: out))
    case "simulate":
      let g = try Campaign()
      g.mode = .sandbox
      g.sandboxCount = try integer("--units", 1080, 2...2000)
      _ = g.start(seed: 19)
      let b = g.battle!
      while g.page == .battle { g.tick(1 / 60) }
      print(
        "agents \(b.fighters.count) · \(b.tick) ticks · winner \(b.winner!) · survivors \(b.living) · dealt \(Int(b.records.reduce(0){$0+$1.dealt}))"
      )
    case "bench":
      try benchmark(
        integer("--units", 1280, 100...2000), integer("--frames", 240, 12...5000),
        integer("--scale", 2, 1...3), integer("--hz", 120, 30...240))
    case "--help", "help":
      print(
        "mini-warriors [launch | --self-test | snapshot --scene NAME --scale 2 --out FILE | render-icon --out FILE | verify-campaign | simulate --units N | audio-check | bench --units N --frames N --scale N --hz N]"
      )
    default: throw GameError.message("未知命令，使用 --help")
    }
  } catch {
    FileHandle.standardError.write(Data("Mini Warriors: \(error)\n".utf8))
    exit(1)
  }
}
