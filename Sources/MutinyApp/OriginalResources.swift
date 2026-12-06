import Foundation

enum MutinyMode: String, Sendable {
    case original
    case god

    var displayName: String {
        switch self {
        case .original: return "经典原版"
        case .god: return "无敌爽玩版"
        }
    }

    var swfFilename: String {
        switch self {
        case .original: return "original.swf"
        case .god: return "god.swf"
        }
    }
}

struct MutinyLaunchOptions: Sendable {
    var mode: MutinyMode = .original
    var explicitMode = false
    var muted = false

    init(_ arguments: [String]) throws {
        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            switch arg {
            case "--original":
                mode = .original
                explicitMode = true
            case "--god-mode", "--god":
                mode = .god
                explicitMode = true
            case "--mute":
                muted = true
            case "--self-test":
                break
            case "--player-snapshot":
                i += 1
            default:
                if arg.hasPrefix("-psn_") || arg == "-NSDocumentRevisionsDebugMode" {
                    break
                }
            }
            i += 1
        }
    }
}

enum OriginalResources {
    static let originalSHA256 = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
    static let godSHA256 = "c2da90fff761f7b4f75a32cdc03f502bbe743b91bf65bd3b9bc9e2a942d8d70b"

    static let requiredFiles = [
        "index.html",
        "host.js",
        "audio-bridge.js",
        "gamepad.js",
        "NOTICE.txt",
        "original.swf",
        "god.swf",
        "player/ruffle.js",
        "player/LICENSE_MIT",
        "player/LICENSE_APACHE",
        "player/ruffle_web_bg.QDRSAAAZ.wasm",
        "player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"
    ]

    struct ResourceError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func directory() throws -> URL {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("OriginalPlayer", isDirectory: true))
        }
        let execDir = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.deletingLastPathComponent()
        candidates.append(execDir.appendingPathComponent("../Resources/OriginalPlayer", isDirectory: true).standardizedFileURL)
        candidates.append(URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("OriginalPlayer", isDirectory: true))
        candidates.append(URL(fileURLWithPath: "/Users/djf/develop/CS/old-games/pirate-legion-treasure/OriginalPlayer", isDirectory: true))

        for dir in candidates {
            let check = dir.appendingPathComponent("original.swf")
            if fm.fileExists(atPath: check.path) {
                for rel in requiredFiles {
                    let f = dir.appendingPathComponent(rel)
                    guard fm.fileExists(atPath: f.path) else {
                        throw ResourceError(message: "缺少离线运行资源: \(rel)")
                    }
                }
                return dir
            }
        }
        throw ResourceError(message: "未找到 OriginalPlayer 离线资源目录，请重新打包安装。")
    }
}
