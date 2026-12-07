import AppKit
import CryptoKit
import Foundation

struct GameError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
enum GameResources {
    static let version = "1.0.0"
    static let originalHash = "7c53c5df5da6908d402b3b31f361fd6e96ce5ed621f8b9ce13232df3183788d0"
    static let godHash = "5e7d4fe402340d5085c33c9c4006c0bb640f0639af6798b30cdb1e2722c58476"
    static func root() throws -> URL {
        if Bundle.main.bundleURL.pathExtension == "app" {
            guard let resource = Bundle.main.resourceURL,FileManager.default.fileExists(atPath:resource.appendingPathComponent("OriginalPlayer/index.html").path) else {throw GameError("安装包缺少离线游戏资源。")}
            return resource
        }
        var candidates: [URL] = []
        if let resource = Bundle.main.resourceURL { candidates.append(resource) }
        let binary = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.resolvingSymlinksInPath()
        candidates.append(binary.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources"))
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
        candidates.append(URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent())
        guard let result = candidates.first(where: { FileManager.default.fileExists(atPath: $0.appendingPathComponent("OriginalPlayer/index.html").path) }) else {
            throw GameError("无法找到随应用提供的离线游戏资源。")
        }
        return result
    }
    static func verify() throws -> [String: Any] {
        let root = try root()
        let player = root.appendingPathComponent("OriginalPlayer")
        let hashes = ["original": originalHash, "god": godHash]
        for (name, expected) in hashes {
            let bytes = try Data(contentsOf: player.appendingPathComponent(name + ".swf"))
            let actual = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
            guard actual == expected else { throw GameError("\(name).swf 校验失败") }
        }
        for file in ["index.html","host.js","audio-bridge.js","gamepad.js","diagnostic.js","player/ruffle.js",
                     "player/ruffle_web_bg.QDRSAAAZ.wasm","player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"] {
            guard FileManager.default.fileExists(atPath: player.appendingPathComponent(file).path) else { throw GameError("缺少 \(file)") }
        }
        return ["game":"Dad 'n Me","version":version,"offline":true,"originalSHA256":originalHash,"godSHA256":godHash,
                "stage":[640,480],"frameRate":45,"resources":root.path]
    }
}
struct Options {
    let command: String
    var headless = false
    var explicitMode = false
    var god = false
    var muted = false
    var out: URL?
    var scale = 2
    var size = 1024
    var scene = "playground"
    var json = false
    init(_ arguments: [String]) throws {
        var args = Array(arguments.dropFirst())
        let first = args.first ?? "play"
        let aliases = ["--self-test":"self-test","--help":"help","-h":"help","--version":"version"]
        command = aliases[first] ?? (first.hasPrefix("--") ? "play" : first)
        if aliases[first] != nil || !first.hasPrefix("--") { if !args.isEmpty { args.removeFirst() } }
        let commands = ["play","self-test","help","version","status","controls","snapshot","render-icon","render-ui"]
        guard commands.contains(command) else { throw GameError("未知命令：\(command)。使用 dad-n-me help。") }
        var i=0
        while i<args.count {
            let key=args[i]
            func value() throws -> String {
                guard i+1<args.count else { throw GameError("\(key) 缺少参数") }
                i+=1; return args[i]
            }
            switch key {
            case "--mode":
                let v=try value();guard v=="original" || v=="god" else { throw GameError("--mode 必须是 original 或 god") };god=v=="god";explicitMode=true
            case "--god":god=true;explicitMode=true
            case "--headless":headless=true
            case "--mute":muted=true
            case "--json":json=true
            case "--out":out=URL(fileURLWithPath:try value()).standardizedFileURL
            case "--scale":guard let n=Int(try value()),(1...4).contains(n) else { throw GameError("--scale 应为 1–4") };scale=n
            case "--size":guard let n=Int(try value()),(16...2048).contains(n) else { throw GameError("--size 应为 16–2048") };size=n
            case "--scene":scene=try value();guard ["playground","street","title","boss"].contains(scene) else { throw GameError("场景：playground / street / title / boss") }
            default:throw GameError("未知参数：\(key)")
            }
            i+=1
        }
        if ["snapshot","render-icon","render-ui"].contains(command),out==nil { throw GameError("\(command) 需要 --out 文件路径") }
    }
}
