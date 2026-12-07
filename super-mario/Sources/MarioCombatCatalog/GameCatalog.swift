import CryptoKit
import Foundation

public enum GameCatalogError: LocalizedError, Sendable {
    case resourcesNotFound(String)
    case malformedCatalog(String)
    case integrityFailure(String)

    public var errorDescription: String? {
        switch self {
        case .resourcesNotFound(let message),
             .malformedCatalog(let message),
             .integrityFailure(let message):
            return message
        }
    }
}

private struct CatalogDocument: Decodable {
    let schemaVersion: Int
    let games: [GameEdition]
}

public enum GameCatalog {
    public static func load(from root: URL) throws -> [GameEdition] {
        let catalogURL = root.appendingPathComponent("catalog.json", isDirectory: false)
        let data = try Data(contentsOf: catalogURL, options: [.mappedIfSafe])
        let document = try JSONDecoder().decode(CatalogDocument.self, from: data)
        guard document.schemaVersion == 1, !document.games.isEmpty else {
            throw GameCatalogError.malformedCatalog("Invalid or empty catalog.json")
        }
        return document.games
    }

    public static func validate(root: URL) throws -> [String] {
        let games = try load(from: root)
        var lines: [String] = []
        var issues: [String] = []

        for game in games {
            for invincible in [false, true] {
                let mode = invincible ? "invincible" : "original"
                let relativePath = game.movie(invincible: invincible)
                let expected = game.sha256(invincible: invincible).lowercased()
                let fileURL = root.appendingPathComponent(relativePath).standardizedFileURL
                guard let data = try? Data(contentsOf: fileURL, options: [.mappedIfSafe]), !data.isEmpty else {
                    issues.append("\(game.id) \(mode): missing or empty \(relativePath)")
                    continue
                }
                let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                guard actual == expected else {
                    issues.append("\(game.id) \(mode): SHA-256 mismatch (expected \(expected), got \(actual))")
                    continue
                }
                lines.append("OK  \(game.id)  \(mode)  \(actual)")
            }
        }

        if !issues.isEmpty {
            throw GameCatalogError.integrityFailure(issues.joined(separator: "\n"))
        }
        return lines
    }

    public static func edition(id: String, from root: URL) throws -> GameEdition {
        guard let game = try load(from: root).first(where: { $0.id == id }) else {
            throw GameCatalogError.malformedCatalog("Unknown edition id: \(id)")
        }
        return game
    }
}
