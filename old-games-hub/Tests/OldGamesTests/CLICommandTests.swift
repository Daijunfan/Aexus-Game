import Foundation
import ImageIO
import Testing

private final class TestBundleMarker: NSObject {}

@Suite("CLI entry points")
struct CLICommandTests {
    @Test("List, search, inspect, doctor, verify and snapshot share a local fixture catalog")
    func runCommands() throws {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: work) }
        let catalog = work.appendingPathComponent("catalog")
        let source = catalog.appendingPathComponent("fixture-arcade")
        let scripts = source.appendingPathComponent("scripts")
        try fm.createDirectory(at: scripts, withIntermediateDirectories: true)
        try "// swift-tools-version: 6.0\nimport PackageDescription\nlet package = Package(name: \"FixtureArcade\")"
            .write(to: source.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
        try "#!/bin/zsh\nexit 0".write(to: scripts.appendingPathComponent("package_app.sh"), atomically: true, encoding: .utf8)
        try #"{"id":"fixture-arcade","title":"Fixture Arcade","appBundleName":"Fixture Arcade.app"}"#
            .write(to: source.appendingPathComponent("old-game.json"), atomically: true, encoding: .utf8)

        var directory = Bundle(for: TestBundleMarker.self).bundleURL.deletingLastPathComponent()
        while directory.path != "/", !fm.isExecutableFile(atPath: directory.appendingPathComponent("old-games").path) {
            directory.deleteLastPathComponent()
        }
        let cli = directory.appendingPathComponent("old-games")
        try #require(fm.isExecutableFile(atPath: cli.path))
        func run(_ arguments: [String], status: Int32 = 0) throws -> [String: Any] {
            let process = Process()
            let output = work.appendingPathComponent("output.json")
            fm.createFile(atPath: output.path, contents: nil)
            let sink = try FileHandle(forWritingTo: output)
            defer { try? sink.close() }
            process.executableURL = cli
            process.arguments = arguments + ["--json"]
            var environment = ProcessInfo.processInfo.environment
            environment["OLD_GAMES_ROOT"] = catalog.path
            environment["OLD_GAMES_DB_PATH"] = work.appendingPathComponent("cli.sqlite").path
            process.environment = environment
            process.standardOutput = sink
            try process.run()
            process.waitUntilExit()
            try #require(process.terminationStatus == status, "Exit status for \(arguments)")
            return try #require(JSONSerialization.jsonObject(with: Data(contentsOf: output)) as? [String: Any])
        }
        #expect(try run(["list"])["totalCount"] as? Int == 1)
        #expect(try run(["search", "Fixture"])["totalCount"] as? Int == 1)
        #expect(try run(["search", "unmatched"])["totalCount"] as? Int == 0)
        let inspected = try run(["inspect", "fixture-arcade"])["game"] as? [String: Any]
        #expect(inspected?["id"] as? String == "fixture-arcade")
        #expect(try run(["doctor"])["healthy"] as? Bool == true)
        let reports = try run(["verify"])["validationReports"] as? [[String: Any]]
        #expect(reports?.first?["isValidGameDirectory"] as? Bool == true)
        _ = try run(["verify", "--path", work.appendingPathComponent("missing").path], status: 1)
        let png = work.appendingPathComponent("detail.png")
        #expect(try run(["snapshot", "--scene", "detail", "--game", "fixture-arcade", "--theme", "light",
                         "--width", "1040", "--height", "680", "--scale", "2", "--out", png.path])["count"] as? Int == 1)
        let sourceImage = try #require(CGImageSourceCreateWithURL(png as CFURL, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(sourceImage, 0, nil))
        #expect(image.width == 2080 && image.height == 1360)
    }
}
