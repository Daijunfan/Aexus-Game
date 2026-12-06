import Foundation
import MarioCombatCore
import Testing

private let originalHash = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
private let invincibleHash = "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"

/// A separate directory per test case allows Swift Testing to run them in parallel.
private func withFixture(
    schemaVersion: Int = 1,
    editEntry: (inout [String: Any]) -> Void = { _ in },
    body: (URL) throws -> Void
) throws {
    let files = FileManager.default
    let sandbox = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    let root = sandbox.appendingPathComponent("OriginalPlayer", isDirectory: true)
    try files.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? files.removeItem(at: sandbox) }

    var entry: [String: Any] = [
        "id": "fixture", "title": "Fixture", "titleZh": "测试", "year": 2008,
        "creator": "Test", "description": "Catalog fixture", "tags": ["action"],
        "controls": [["action": "attack", "key": "A"]], "players": 1,
        "width": 640, "height": 480, "fps": 30, "accent": "#123456",
        "sourceURL": "https://example.invalid/game", "combos": [], "gamepad": [], "gamepadP2": [],
        "original": "original.swf", "invincible": "invincible.swf", "cover": "cover.png",
        "originalSHA256": originalHash, "invincibleSHA256": invincibleHash
    ]
    editEntry(&entry)
    let document: [String: Any] = ["schemaVersion": schemaVersion, "games": [entry]]
    try JSONSerialization.data(withJSONObject: document).write(to: root.appendingPathComponent("catalog.json"))
    try Data("abc".utf8).write(to: root.appendingPathComponent("original.swf"))
    try Data("hello".utf8).write(to: root.appendingPathComponent("invincible.swf"))
    try body(root)
}

private func expectMalformedCatalog(_ root: URL) throws {
    do {
        _ = try GameCatalog.load(from: root)
        Issue.record("GameCatalog.load accepted an invalid catalog")
    } catch GameCatalogError.malformedCatalog {
        return
    }
}

private func integrityFailure(at root: URL) throws -> String {
    do {
        _ = try GameCatalog.validate(root: root)
        Issue.record("GameCatalog.validate accepted an invalid collection")
        return ""
    } catch GameCatalogError.integrityFailure(let message) {
        return message
    }
}

@Suite("Offline game catalog")
struct GameCatalogTests {
    @Test func resolvesAndValidatesBothModeRoutes() throws {
        try withFixture { root in
            let game = try GameCatalog.edition(id: "fixture", from: root)
            #expect(game.movie(invincible: false) == "original.swf")
            #expect(game.movie(invincible: true) == "invincible.swf")
            #expect(game.sha256(invincible: false) == originalHash)
            #expect(game.sha256(invincible: true) == invincibleHash)
            let results = try GameCatalog.validate(root: root)
            #expect(results == [
                "OK  fixture  original  \(originalHash)",
                "OK  fixture  invincible  \(invincibleHash)"
            ])
        }
    }

    @Test func rejectsCorruptionAndReportsEachAffectedMode() throws {
        try withFixture { root in
            try Data("changed".utf8).write(to: root.appendingPathComponent("original.swf"))
            try FileManager.default.removeItem(at: root.appendingPathComponent("invincible.swf"))
            let failure = try integrityFailure(at: root)
            #expect(failure.contains("fixture original: SHA-256 mismatch"))
            #expect(failure.contains("fixture invincible: cannot read invincible.swf"))
        }
    }

    @Test(arguments: ["original", "invincible"])
    func aSingleMissingMovieInvalidatesTheCollection(_ mode: String) throws {
        try withFixture { root in
            try FileManager.default.removeItem(at: root.appendingPathComponent("\(mode).swf"))
            let failure = try integrityFailure(at: root)
            #expect(failure.contains("fixture \(mode): cannot read"))
        }
    }

    @Test(arguments: ["original", "invincible"])
    func theCatalogRequiresBothModeRoutes(_ mode: String) throws {
        try withFixture(editEntry: { _ = $0.removeValue(forKey: mode) }, body: expectMalformedCatalog)
    }

    @Test func rejectsUnsupportedSchema() throws {
        try withFixture(schemaVersion: 2, body: expectMalformedCatalog)
    }

    @Test(arguments: ["../outside.swf", "/absolute.swf", "games/./movie.swf", "games//movie.swf"])
    func rejectsUnsafeRelativePaths(_ path: String) throws {
        try withFixture(editEntry: { $0["original"] = path }, body: expectMalformedCatalog)
    }

    @Test func rejectsSymlinkEscapeEvenWithMatchingBytes() throws {
        try withFixture { root in
            let files = FileManager.default
            let movie = root.appendingPathComponent("invincible.swf")
            let outside = root.deletingLastPathComponent().appendingPathComponent("outside.swf")
            try files.moveItem(at: movie, to: outside)
            try files.createSymbolicLink(at: movie, withDestinationURL: outside)
            let failure = try integrityFailure(at: root)
            #expect(failure.contains("fixture invincible: Resource escapes OriginalPlayer"))
        }
    }
}
