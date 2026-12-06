import CryptoKit
import Foundation

public enum TankCoreError: LocalizedError, Sendable {
    case resourcesDirectoryNotFound([String])
    case catalogNotFound(URL)
    case invalidCatalogFormat(String)
    case unknownGame(String)
    case invalidArgument(String)

    public var errorDescription: String? {
        switch self {
        case .resourcesDirectoryNotFound(let searched):
            return "Could not locate OriginalPlayer resources directory. Searched: \(searched.joined(separator: ", "))"
        case .catalogNotFound(let url):
            return "Catalog file not found at \(url.path)"
        case .invalidCatalogFormat(let detail):
            return "Invalid catalog.json format: \(detail)"
        case .unknownGame(let id):
            return "Unknown game id: \(id)"
        case .invalidArgument(let message):
            return message
        }
    }
}

public enum TankCategory: String, Codable, CaseIterable, Hashable, Sendable {
    case fc
    case campaign
    case maze
    case ballistics

    public var displayName: String {
        switch self {
        case .fc: return "红白机 FC 经典"
        case .campaign: return "闯关升级坦克"
        case .maze: return "双人迷宫对战"
        case .ballistics: return "弹道进化与爆破"
        }
    }

    public var shortName: String {
        switch self {
        case .fc: return "FC 经典"
        case .campaign: return "闯关升级"
        case .maze: return "迷宫对战"
        case .ballistics: return "弹道爆破"
        }
    }

    public var englishName: String {
        switch self {
        case .fc: return "FC Classics"
        case .campaign: return "Campaign & Upgrades"
        case .maze: return "Multiplayer Maze"
        case .ballistics: return "Ballistics & Arena"
        }
    }

    public var accentHex: String {
        switch self {
        case .fc: return "#D94826"
        case .campaign: return "#2E8B57"
        case .maze: return "#2B7DE9"
        case .ballistics: return "#E59A1A"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .fc: return 0
        case .campaign: return 1
        case .maze: return 2
        case .ballistics: return 3
        }
    }
}

public enum TankRuntime: String, Codable, Hashable, Sendable {
    case swf
    case nes

    public var displayName: String {
        switch self {
        case .swf: return "Flash SWF · Ruffle"
        case .nes: return "NES ROM · JSNES"
        }
    }

    public var badgeText: String {
        switch self {
        case .swf: return "FLASH"
        case .nes: return "NES"
        }
    }
}

public enum TankPlayMode: String, Codable, Hashable, Sendable {
    case original
    case god

    public var displayName: String {
        switch self {
        case .original: return "原版模式"
        case .god: return "无敌模式"
        }
    }

    public var shortLabel: String {
        switch self {
        case .original: return "原版"
        case .god: return "无敌"
        }
    }
}

public struct TankNESCheat: Codable, Equatable, Hashable, Sendable {
    public let address: String
    public let value: Int
    public let label: String

    public init(address: String, value: Int, label: String) {
        self.address = address
        self.value = value
        self.label = label
    }

    public var numericAddress: UInt16? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("0x") || trimmed.hasPrefix("0X") {
            return UInt16(trimmed.dropFirst(2), radix: 16)
        }
        return UInt16(trimmed, radix: 10)
    }
}

public struct TankControlBinding: Codable, Equatable, Hashable, Sendable {
    public let player: String
    public let move: String
    public let fire: String
    public let extra: String

    public init(player: String, move: String, fire: String, extra: String = "") {
        self.player = player
        self.move = move
        self.fire = fire
        self.extra = extra
    }

    private enum CodingKeys: String, CodingKey {
        case player, move, fire, extra
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        player = try container.decodeIfPresent(String.self, forKey: .player) ?? "1P"
        move = try container.decodeIfPresent(String.self, forKey: .move) ?? "WASD / 方向键"
        fire = try container.decodeIfPresent(String.self, forKey: .fire) ?? "空格 / 鼠标左键"
        extra = try container.decodeIfPresent(String.self, forKey: .extra) ?? ""
    }
}

public struct TankLiveOption: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
}

public struct TankGame: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let englishTitle: String
    public let category: TankCategory
    public let runtime: TankRuntime
    public let year: Int
    public let developer: String
    public let playersBadge: String
    public let summary: String
    public let aspectRatio: [Int]
    public let stageSize: [Int]
    public let originalFile: String
    public let godFile: String?
    public let originalSHA256: String
    public let godSHA256: String?
    public let sourceNote: String
    public let godModeDescription: String
    public let liveOptions: [TankLiveOption]
    public let stageLimit: Int
    public let nesCheats: [TankNESCheat]
    public let controls: [TankControlBinding]
    public let tips: String

    public init(
        id: String,
        title: String,
        englishTitle: String,
        category: TankCategory,
        runtime: TankRuntime,
        year: Int,
        developer: String,
        playersBadge: String,
        summary: String,
        aspectRatio: [Int] = [4, 3],
        stageSize: [Int] = [640, 480],
        originalFile: String,
        godFile: String? = nil,
        originalSHA256: String,
        godSHA256: String? = nil,
        sourceNote: String = "",
        godModeDescription: String = "无限生命 / 无敌护盾",
        nesCheats: [TankNESCheat] = [],
        controls: [TankControlBinding] = [],
        tips: String = ""
    ) {
        self.id = id
        self.title = title
        self.englishTitle = englishTitle
        self.category = category
        self.runtime = runtime
        self.year = year
        self.developer = developer
        self.playersBadge = playersBadge
        self.summary = summary
        self.aspectRatio = aspectRatio
        self.stageSize = stageSize
        self.originalFile = originalFile
        self.godFile = godFile
        self.originalSHA256 = originalSHA256
        self.godSHA256 = godSHA256
        self.sourceNote = sourceNote
        self.godModeDescription = godModeDescription
        self.liveOptions = []
        self.stageLimit = 0
        self.nesCheats = nesCheats
        self.controls = controls
        self.tips = tips
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, englishTitle, category, runtime, year, developer, playersBadge, summary
        case aspectRatio, stageSize, originalFile, godFile, originalSHA256, godSHA256
        case sourceNote, godModeDescription, nesCheats, controls, tips, liveOptions, stageLimit
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        englishTitle = try container.decodeIfPresent(String.self, forKey: .englishTitle) ?? title
        category = try container.decode(TankCategory.self, forKey: .category)
        runtime = try container.decode(TankRuntime.self, forKey: .runtime)
        year = try container.decodeIfPresent(Int.self, forKey: .year) ?? 2008
        developer = try container.decodeIfPresent(String.self, forKey: .developer) ?? "Classic Studio"
        playersBadge = try container.decodeIfPresent(String.self, forKey: .playersBadge) ?? "1P"
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        aspectRatio = try container.decodeIfPresent([Int].self, forKey: .aspectRatio) ?? [4, 3]
        stageSize = try container.decodeIfPresent([Int].self, forKey: .stageSize) ?? (runtime == .nes ? [256, 240] : [640, 480])
        originalFile = try container.decode(String.self, forKey: .originalFile)
        godFile = try container.decodeIfPresent(String.self, forKey: .godFile)
        originalSHA256 = try container.decodeIfPresent(String.self, forKey: .originalSHA256) ?? ""
        godSHA256 = try container.decodeIfPresent(String.self, forKey: .godSHA256)
        sourceNote = try container.decodeIfPresent(String.self, forKey: .sourceNote) ?? ""
        godModeDescription = try container.decodeIfPresent(String.self, forKey: .godModeDescription) ?? "无限生命 / 受击不掉血"
        liveOptions = try container.decodeIfPresent([TankLiveOption].self, forKey: .liveOptions) ?? []
        stageLimit = try container.decodeIfPresent(Int.self, forKey: .stageLimit) ?? 0
        nesCheats = try container.decodeIfPresent([TankNESCheat].self, forKey: .nesCheats) ?? []
        controls = try container.decodeIfPresent([TankControlBinding].self, forKey: .controls) ?? []
        tips = try container.decodeIfPresent(String.self, forKey: .tips) ?? ""
    }

    public var fullName: String {
        englishTitle.isEmpty || englishTitle == title ? title : "\(title) · \(englishTitle)"
    }

    public var stageWidth: Int {
        stageSize.count >= 2 && stageSize[0] > 0 ? stageSize[0] : (runtime == .nes ? 256 : 640)
    }

    public var stageHeight: Int {
        stageSize.count >= 2 && stageSize[1] > 0 ? stageSize[1] : (runtime == .nes ? 240 : 480)
    }

    public var normalizedAspectRatio: Double {
        if aspectRatio.count >= 2, aspectRatio[0] > 0, aspectRatio[1] > 0 {
            return Double(aspectRatio[0]) / Double(aspectRatio[1])
        }
        return Double(stageWidth) / Double(max(1, stageHeight))
    }

    public func mediaFile(for mode: TankPlayMode) -> String {
        switch runtime {
        case .swf:
            if (mode == .god || !liveOptions.isEmpty), let godFile, !godFile.isEmpty {
                return godFile
            }
            return originalFile
        case .nes:
            return originalFile
        }
    }

    public func expectedSHA256(for mode: TankPlayMode) -> String? {
        switch runtime {
        case .swf:
            return mode == .god || !liveOptions.isEmpty ? godSHA256 : originalSHA256
        case .nes:
            return originalSHA256
        }
    }

    public func imageURL(_ name: String, in resourcesRoot: URL) -> URL {
        resourcesRoot.appendingPathComponent("editions/\(id)/\(name).png")
    }

    public var formattedControls: String {
        var lines: [String] = []
        if controls.isEmpty {
            lines.append("1P：WASD 或 方向键移动，空格 / J / 鼠标左键开火。")
        } else {
            for binding in controls {
                var row = "\(binding.player)　移动：\(binding.move)　开火：\(binding.fire)"
                if !binding.extra.isEmpty {
                    row += "　辅助：\(binding.extra)"
                }
                lines.append(row)
            }
        }
        lines.append("")
        lines.append("无敌模式说明")
        lines.append(godModeDescription)
        if runtime == .nes && !nesCheats.isEmpty {
            let cheatSummary = nesCheats.map { "\($0.label) (\($0.address)=\($0.value))" }.joined(separator: "  ·  ")
            lines.append("RAM 金手指：\(cheatSummary)")
        }
        if !tips.isEmpty {
            lines.append("")
            lines.append("玩法与秘籍提示")
            lines.append(tips)
        }
        lines.append("")
        lines.append("快捷键：⌘L 返回合集大厅　⌘G 切换原版/无敌模式　⌘R 重新开始　⌘⌥M 静音/恢复　⌘/ 键位速查")
        return lines.joined(separator: "\n")
    }
}

public struct TankGameVerification: Codable, Equatable, Sendable {
    public let id: String
    public let runtime: TankRuntime
    public let ok: Bool
    public let originalExists: Bool
    public let originalSHA256Actual: String?
    public let originalSHA256Matches: Bool
    public let godExists: Bool
    public let godSHA256Actual: String?
    public let godSHA256Matches: Bool
    public let godDiffersFromOriginal: Bool
    public let validNESHeader: Bool?
    public let nesCheatCount: Int
    public let issues: [String]
}

public struct TankCatalogVerificationReport: Codable, Equatable, Sendable {
    public let ok: Bool
    public let totalGames: Int
    public let passedGames: Int
    public let failedGames: Int
    public let results: [TankGameVerification]
}

public struct TankCatalog: Codable, Equatable, Sendable {
    public let games: [TankGame]

    public init(games: [TankGame]) {
        self.games = games
    }

    private struct WrappedCatalog: Codable {
        let games: [TankGame]
    }

    public static func load(from resourcesRoot: URL) throws -> TankCatalog {
        let catalogURL = resourcesRoot.appendingPathComponent("catalog.json")
        return try load(fromFile: catalogURL)
    }

    public static func load(fromFile url: URL) throws -> TankCatalog {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw TankCoreError.catalogNotFound(url)
        }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        if let array = try? decoder.decode([TankGame].self, from: data) {
            return TankCatalog(games: array)
        }
        if let wrapped = try? decoder.decode(WrappedCatalog.self, from: data) {
            return TankCatalog(games: wrapped.games)
        }
        do {
            let array = try decoder.decode([TankGame].self, from: data)
            return TankCatalog(games: array)
        } catch {
            throw TankCoreError.invalidCatalogFormat(error.localizedDescription)
        }
    }

    public func game(id: String) -> TankGame? {
        games.first { $0.id == id }
    }

    public func games(in category: TankCategory) -> [TankGame] {
        games.filter { $0.category == category }
    }

    public var categoriesPresent: [TankCategory] {
        let present = Set(games.map(\.category))
        return TankCategory.allCases.filter { present.contains($0) }
    }

    public static func sha256Hex(of url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    public func verifyFiles(in resourcesRoot: URL) -> TankCatalogVerificationReport {
        let fm = FileManager.default
        var results: [TankGameVerification] = []
        results.reserveCapacity(games.count)

        for game in games {
            var issues: [String] = []
            let origURL = resourcesRoot.appendingPathComponent(game.originalFile)
            let origExists = fm.fileExists(atPath: origURL.path)
            var origActual: String?
            var origMatches = false

            if origExists {
                if let hash = try? Self.sha256Hex(of: origURL) {
                    origActual = hash
                    origMatches = !game.originalSHA256.isEmpty && hash.lowercased() == game.originalSHA256.lowercased()
                    if !origMatches {
                        issues.append("originalSHA256 mismatch (expected \(game.originalSHA256), actual \(hash))")
                    }
                } else {
                    issues.append("failed to read originalFile \(game.originalFile)")
                }
            } else {
                issues.append("missing originalFile \(game.originalFile)")
            }

            var godExists = false
            var godActual: String?
            var godMatches = false
            var godDiffers = false
            var validNESHeader: Bool?

            switch game.runtime {
            case .swf:
                if let godRel = game.godFile, !godRel.isEmpty {
                    let godURL = resourcesRoot.appendingPathComponent(godRel)
                    godExists = fm.fileExists(atPath: godURL.path)
                    if godExists {
                        if let hash = try? Self.sha256Hex(of: godURL) {
                            godActual = hash
                            if let expected = game.godSHA256, !expected.isEmpty {
                                godMatches = hash.lowercased() == expected.lowercased()
                                if !godMatches {
                                    issues.append("godSHA256 mismatch (expected \(expected), actual \(hash))")
                                }
                            } else {
                                issues.append("missing godSHA256 in catalog")
                            }
                            if let origActual {
                                godDiffers = hash.lowercased() != origActual.lowercased()
                                if !godDiffers {
                                    issues.append("god.swf is byte-identical to original.swf")
                                }
                            }
                        } else {
                            issues.append("failed to read godFile \(godRel)")
                        }
                    } else {
                        issues.append("missing godFile \(godRel)")
                    }
                } else {
                    issues.append("SWF game missing godFile entry")
                }

            case .nes:
                godExists = origExists
                godMatches = true
                godDiffers = !game.nesCheats.isEmpty
                if origExists, let handle = try? FileHandle(forReadingFrom: origURL) {
                    defer { try? handle.close() }
                    let header = (try? handle.read(upToCount: 4)) ?? Data()
                    let isINES = header == Data([0x4E, 0x45, 0x53, 0x1A])
                    validNESHeader = isINES
                    if !isINES {
                        issues.append("invalid iNES header (expected NES\\x1a)")
                    }
                } else {
                    validNESHeader = false
                }
                if game.nesCheats.isEmpty {
                    issues.append("NES game has no nesCheats configured for god mode")
                }
            }

            let ok = issues.isEmpty
            results.append(TankGameVerification(
                id: game.id,
                runtime: game.runtime,
                ok: ok,
                originalExists: origExists,
                originalSHA256Actual: origActual,
                originalSHA256Matches: origMatches,
                godExists: godExists,
                godSHA256Actual: godActual,
                godSHA256Matches: godMatches,
                godDiffersFromOriginal: godDiffers,
                validNESHeader: validNESHeader,
                nesCheatCount: game.nesCheats.count,
                issues: issues
            ))
        }

        let passed = results.filter(\.ok).count
        return TankCatalogVerificationReport(
            ok: passed == results.count && !results.isEmpty,
            totalGames: results.count,
            passedGames: passed,
            failedGames: results.count - passed,
            results: results
        )
    }
}

public enum TankResources {
    public static func isValidResourcesDirectory(_ url: URL) -> Bool {
        let fm = FileManager.default
        let index = url.appendingPathComponent("index.html").path
        let catalog = url.appendingPathComponent("catalog.json").path
        return fm.fileExists(atPath: index) && fm.fileExists(atPath: catalog)
    }

    public static func directory(explicit: URL? = nil) throws -> URL {
        var candidates: [URL] = []

        if let explicit {
            candidates.append(explicit)
        }
        if let env = ProcessInfo.processInfo.environment["TANK_CLASSICS_RESOURCES"], !env.isEmpty {
            candidates.append(URL(fileURLWithPath: env, isDirectory: true))
        }
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("OriginalPlayer", isDirectory: true))
        }
        candidates.append(
            Bundle.main.bundleURL
                .appendingPathComponent("Contents/Resources/OriginalPlayer", isDirectory: true)
        )

        let anchors: [URL] = [
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true),
            URL(fileURLWithPath: CommandLine.arguments.first ?? "", isDirectory: false).deletingLastPathComponent()
        ]
        for anchor in anchors {
            var current = anchor.standardizedFileURL
            for _ in 0..<6 {
                candidates.append(current.appendingPathComponent("OriginalPlayer", isDirectory: true))
                let parent = current.deletingLastPathComponent()
                if parent.path == current.path { break }
                current = parent
            }
        }

        var seen = Set<String>()
        var searchedPaths: [String] = []
        for candidate in candidates {
            let resolved = candidate.standardizedFileURL.resolvingSymlinksInPath()
            if seen.insert(resolved.path).inserted {
                searchedPaths.append(resolved.path)
                if isValidResourcesDirectory(resolved) {
                    return resolved
                }
            }
        }

        // Fallback: if index.html exists even before catalog.json is assembled
        for candidate in candidates {
            let resolved = candidate.standardizedFileURL.resolvingSymlinksInPath()
            if FileManager.default.fileExists(atPath: resolved.appendingPathComponent("index.html").path) {
                return resolved
            }
        }

        throw TankCoreError.resourcesDirectoryNotFound(searchedPaths)
    }
}
