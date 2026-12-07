import AppKit
import CryptoKit
import Foundation
import HoboRenderer

extension HoboCLIMain {
    private struct Edition {
        static let titles = [
            "Hobo", "Hobo Prison Brawl", "Hobo 3 Wanted", "Hobo 4 Total War",
            "Hobo 5 Space Brawls", "Hobo 6 Hell", "Hobo 7 Heaven"
        ]

        let number: Int
        var id: String { "hobo\(number)" }
        var title: String { Self.titles[number - 1] }
        var directory: String { "editions/\(id)" }

        init(number: Int) { self.number = number }

        init(args: [String: String]) throws {
            guard let raw = args["--edition"],
                  let n = (1...Self.titles.count).first(where: { raw == "hobo\($0)" || raw == String($0) })
            else { throw HoboCLIMain.argumentError("--edition requires hobo1 through hobo7") }
            self.init(number: n)
        }

        func movie(_ mode: String) -> String {
            if number == 1 && mode == "original" { return "original.swf" }
            return "\(directory)/\(mode).swf"
        }
    }

    private static func selectedMode(_ args: [String: String]) throws -> String {
        let options = ["--mode", "--god-mode", "--original"].filter { args[$0] != nil }
        guard options.count <= 1 else { throw argumentError("Choose a single mode option") }
        let mode = args["--mode"] ?? (args["--god-mode"] == nil ? "original" : "god")
        guard mode == "original" || mode == "god" else {
            throw argumentError("--mode requires original or god")
        }
        return mode
    }

    private static func available(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        return values?.isRegularFile == true && (values?.fileSize ?? 0) > 0
            && FileManager.default.isReadableFile(atPath: url.path)
    }

    static func listEditions(_ args: [String: String]) throws {
        let root = try OriginalResources.directory()
        var entries: [[String: Any]] = []
        for number in 1...Edition.titles.count {
            let edition = Edition(number: number)
            let modes = ["original", "god"].filter { available(root.appendingPathComponent(edition.movie($0))) }
            entries.append(["id": edition.id, "number": number, "title": edition.title, "modes": modes])
            if args["--json"] == nil {
                let summary = modes.isEmpty ? "movies missing" : modes.joined(separator: ", ")
                print("\(edition.id)\t\(edition.title)\t\(summary)")
            }
        }
        if args["--json"] != nil { try printJSON(["editions": entries]) }
    }

    static func editionInfo(_ args: [String: String]) throws {
        let edition = try Edition(args: args)
        let mode = try selectedMode(args)
        let path = edition.movie(mode)
        let root = try OriginalResources.directory()
        let url = root.appendingPathComponent(path)
        guard available(url) else { throw argumentError("Missing or unreadable SWF at \(url.path)") }
        let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
        let hash = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
        if args["--json"] != nil {
            try printJSON(["edition": edition.id, "title": edition.title, "mode": mode,
                           "path": path, "bytes": bytes.count, "sha256": hash])
        } else {
            print("\(edition.title) (\(mode))\n\(url.path)\n\(bytes.count) bytes\nSHA-256 \(hash)")
        }
    }

    static func exportEditionFrame(_ args: [String: String]) throws {
        let edition = try Edition(args: args)
        let scene = args["--scene"] ?? "cover"
        guard ["cover", "gameplay"].contains(scene) else {
            throw argumentError("Edition capture --scene requires cover or gameplay")
        }
        let scale: Double?
        if let raw = args["--scale"] {
            guard let value = Double(raw), value.isFinite, value > 0 else {
                throw argumentError("--scale must be a finite positive number")
            }
            scale = value
        } else {
            scale = nil
        }
        let root = try OriginalResources.directory()
        let source = root.appendingPathComponent("\(edition.directory)/\(scene).png")
        let output = URL(fileURLWithPath: args["--out"] ?? "/tmp/\(edition.id)-\(scene).png")
        try EditionCapture.export(from: source, to: output, scale: scale)
        if args["--json"] != nil {
            try printJSON(["edition": edition.id, "scene": scene, "out": output.path,
                           "source": "edition-capture", "status": "ok"])
        } else {
            print("Exported \(edition.title) \(scene) to \(output.path)")
        }
    }

    @MainActor
    static func playEdition(_ args: [String: String]) async throws {
        let edition = try Edition(args: args)
        let mode = try selectedMode(args)
        let root = try OriginalResources.directory()
        let swf = root.appendingPathComponent(edition.movie(mode))
        guard available(swf) else { throw argumentError("Missing or unreadable SWF at \(swf.path)") }
        let muted = args["--mute"] != nil
        var launchArgs = ["--edition", edition.id, mode == "god" ? "--god-mode" : "--original"]
        if muted { launchArgs.append("--mute") }
        let bundle = root.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        if bundle.pathExtension == "app" {
            var route = URLComponents()
            route.scheme = "hobo-brawl"
            route.host = "play"
            route.path = "/\(edition.id)"
            route.queryItems = [URLQueryItem(name: "mode", value: mode)]
            if muted { route.queryItems?.append(URLQueryItem(name: "mute", value: "1")) }
            guard let url = route.url else { throw argumentError("Invalid game URL") }
            let configuration = NSWorkspace.OpenConfiguration()
            _ = try await NSWorkspace.shared.open([url], withApplicationAt: bundle, configuration: configuration)
        } else {
            guard let cli = Bundle.main.executableURL else { throw argumentError("Cannot locate CLI executable") }
            let app = cli.resolvingSymlinksInPath().deletingLastPathComponent().appendingPathComponent("HoboBrawlApp")
            guard FileManager.default.isExecutableFile(atPath: app.path) else {
                throw argumentError("Cannot find built HoboBrawlApp next to the CLI at \(app.path)")
            }
            let player = Process()
            player.executableURL = app
            player.arguments = launchArgs
            player.standardInput = FileHandle.nullDevice
            player.standardOutput = FileHandle.nullDevice
            player.standardError = FileHandle.nullDevice
            try player.run()
        }
        if args["--json"] != nil {
            try printJSON(["edition": edition.id, "mode": mode, "status": "requested"])
        } else {
            print("Requested \(edition.title) (\(mode))")
        }
    }
}
