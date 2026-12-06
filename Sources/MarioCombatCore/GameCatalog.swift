import CryptoKit
import Foundation

public enum GameCatalogError: LocalizedError, Sendable {
    case resourcesNotFound(String)
    case invalidResourceRoot(String)
    case malformedCatalog(String)
    case integrityFailure(String)

    public var errorDescription: String? {
        switch self {
        case .resourcesNotFound(let message),
             .invalidResourceRoot(let message),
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
        let data: Data
        do {
            data = try Data(contentsOf: catalogURL, options: [.mappedIfSafe])
        } catch {
            throw GameCatalogError.malformedCatalog("Cannot read catalog.json: \(error.localizedDescription)")
        }

        let document: CatalogDocument
        do {
            document = try JSONDecoder().decode(CatalogDocument.self, from: data)
        } catch {
            throw GameCatalogError.malformedCatalog("catalog.json does not match schemaVersion 1: \(error.localizedDescription)")
        }
        guard document.schemaVersion == 1 else {
            throw GameCatalogError.malformedCatalog("Unsupported catalog schemaVersion \(document.schemaVersion).")
        }
        guard !document.games.isEmpty else {
            throw GameCatalogError.malformedCatalog("The game catalog is empty.")
        }

        var seen = Set<String>()
        for game in document.games {
            guard !game.id.isEmpty, seen.insert(game.id).inserted else {
                throw GameCatalogError.malformedCatalog("Game ids must be non-empty and unique: \(game.id)")
            }
            guard !game.title.isEmpty, !game.creator.isEmpty,
                  (1...4).contains(game.players),
                  game.width > 0, game.height > 0,
                  game.fps.isFinite, game.fps > 0,
                  game.accent.range(of: #"^#[0-9A-Fa-f]{6}$"#, options: .regularExpression) != nil else {
                throw GameCatalogError.malformedCatalog("Invalid descriptive or display metadata for \(game.id).")
            }
            guard isSafeRelativePath(game.original), isSafeRelativePath(game.invincible),
                  isSafeRelativePath(game.cover) else {
                throw GameCatalogError.malformedCatalog("Unsafe resource path in catalog entry \(game.id).")
            }
        }
        return document.games
    }

    /// Verifies every original and invincible SWF against its catalog SHA-256.
    /// Returns one success line per game and mode; any missing, empty, unsafe,
    /// or mismatched resource is reported as an integrity failure.
    public static func validate(root: URL) throws -> [String] {
        let games = try load(from: root)
        var lines: [String] = []
        var issues: [String] = []

        for game in games {
            for invincible in [false, true] {
                let mode = invincible ? "invincible" : "original"
                let relativePath = game.movie(invincible: invincible)
                let expected = game.sha256(invincible: invincible).lowercased()
                guard expected.range(of: #"^[0-9a-f]{64}$"#, options: .regularExpression) != nil else {
                    issues.append("\(game.id) \(mode): catalog SHA-256 is missing or malformed.")
                    continue
                }

                let fileURL: URL
                do {
                    fileURL = try containedResource(root: root, relativePath: relativePath)
                } catch {
                    issues.append("\(game.id) \(mode): \(error.localizedDescription)")
                    continue
                }

                let data: Data
                do {
                    data = try Data(contentsOf: fileURL, options: [.mappedIfSafe])
                } catch {
                    issues.append("\(game.id) \(mode): cannot read \(relativePath): \(error.localizedDescription)")
                    continue
                }
                guard !data.isEmpty else {
                    issues.append("\(game.id) \(mode): \(relativePath) is empty.")
                    continue
                }

                let actual = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
                guard actual == expected else {
                    issues.append("\(game.id) \(mode): SHA-256 mismatch (expected \(expected), got \(actual)).")
                    continue
                }
                lines.append("OK  \(game.id)  \(mode)  \(actual)")
            }
        }

        guard issues.isEmpty else {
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

    private static func isSafeRelativePath(_ value: String) -> Bool {
        guard !value.isEmpty, !value.hasPrefix("/") else { return false }
        let components = value.split(separator: "/", omittingEmptySubsequences: false)
        return !components.isEmpty && components.allSatisfy { $0 != "." && $0 != ".." && !$0.isEmpty }
    }

    private static func containedResource(root: URL, relativePath: String) throws -> URL {
        guard isSafeRelativePath(relativePath) else {
            throw GameCatalogError.integrityFailure("Unsafe resource path: \(relativePath)")
        }
        let rootURL = root.standardizedFileURL.resolvingSymlinksInPath()
        let candidate = rootURL.appendingPathComponent(relativePath).standardizedFileURL
        let resolved = candidate.resolvingSymlinksInPath()
        let rootPrefix = rootURL.path.hasSuffix("/") ? rootURL.path : rootURL.path + "/"
        guard resolved.path.hasPrefix(rootPrefix) else {
            throw GameCatalogError.integrityFailure("Resource escapes OriginalPlayer: \(relativePath)")
        }
        return resolved
    }
}
