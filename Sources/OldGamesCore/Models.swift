import Foundation

public enum HubConstants {
    public static let defaultGamesRootPath = "/Users/djf/develop/CS/old-games"
    public static let hubDirectoryName = "old-games-hub"
    public static let specFilePath = "/Users/djf/develop/CS/old-games/OLD_GAMES_SPEC.md"
    public static let applicationsPath = "/Applications"
    public static let appBundleName = "Old Games.app"
    public static let bundleIdentifier = "com.oldgames.hub"
    public static let appVersion = "2.0.0"
    public static let buildNumber = "2026.12"
}

public enum GameCategory: String, Codable, CaseIterable, Sendable, Hashable {
    case arcadeAction
    case cooperativePuzzle
    case platformer
    case retroClassics
    case shooting
    case fighting
    case towerDefense
    case puzzle
    case board
    case sports
    case racing
    case dungeon
    case simulation
    case rhythm
    case reaction

    public var displayTitle: String {
        switch self {
        case .arcadeAction: return "Arcade Action"
        case .cooperativePuzzle: return "Co-Op & Puzzle"
        case .platformer: return "横版闯关"
        case .retroClassics: return "红白机 / 街机"
        case .shooting: return "射击弹幕"
        case .fighting: return "动作格斗"
        case .towerDefense: return "塔防策略"
        case .puzzle: return "解谜益智"
        case .board: return "棋牌桌游"
        case .sports: return "体育竞技"
        case .racing: return "竞速跑酷"
        case .dungeon: return "地牢冒险"
        case .simulation: return "经营模拟"
        case .rhythm: return "节奏与休闲"
        case .reaction: return "休闲敏捷"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .arcadeAction: return "bolt.horizontal.circle.fill"
        case .cooperativePuzzle: return "flame.fill"
        case .platformer: return "figure.jumprope"
        case .retroClassics: return "arcade.stick.console.fill"
        case .shooting: return "scope"
        case .fighting: return "figure.boxing"
        case .towerDefense: return "shield.lefthalf.filled"
        case .puzzle: return "puzzlepiece.fill"
        case .board: return "checkerboard.rectangle"
        case .sports: return "sportscourt.fill"
        case .racing: return "flag.checkered"
        case .dungeon: return "map.fill"
        case .simulation: return "building.2.fill"
        case .rhythm: return "music.note.list"
        case .reaction: return "timelapse"
        }
    }
}

public enum GameInstallState: Codable, Sendable, Equatable, Hashable {
    case embedded
    case installed(appPath: String, bundleID: String?, version: String?)
    case sourceOnly(scriptPath: String?)
    case building(stepDescription: String, progress: Double)
    case buildFailed(reason: String)

    public var isInstalled: Bool {
        if case .embedded = self { return true }
        if case .installed = self { return true }
        return false
    }

    public var isBuilding: Bool {
        if case .building = self { return true }
        return false
    }

    public var canBuild: Bool {
        switch self {
        case .sourceOnly, .buildFailed, .installed:
            return true
        case .building, .embedded:
            return false
        }
    }

    public var badgeText: String {
        switch self {
        case .embedded: return "内嵌卡带"
        case .installed: return "INSTALLED"
        case .sourceOnly: return "SOURCE READY"
        case .building(let step, _): return step.isEmpty ? "BUILDING…" : step
        case .buildFailed: return "BUILD FAILED"
        }
    }

    public var primaryActionTitle: String {
        switch self {
        case .embedded, .installed: return "PLAY"
        case .sourceOnly: return "BUILD & PLAY"
        case .building: return "BUILDING…"
        case .buildFailed: return "RETRY BUILD"
        }
    }
}

public struct GameControlBinding: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: String { "\(action)|\(keyboard)|\(controller)" }
    public var action: String
    public var keyboard: String
    public var controller: String

    public init(action: String, keyboard: String, controller: String) {
        self.action = action
        self.keyboard = keyboard
        self.controller = controller
    }
}

public struct ExternalGameAchievementSummary: Codable, Sendable, Equatable, Hashable {
    public var headlineMetricLabel: String
    public var headlineMetricValue: String
    public var secondaryMetricLabel: String
    public var secondaryMetricValue: String
    public var extraBadges: [String]

    public init(
        headlineMetricLabel: String,
        headlineMetricValue: String,
        secondaryMetricLabel: String,
        secondaryMetricValue: String,
        extraBadges: [String] = []
    ) {
        self.headlineMetricLabel = headlineMetricLabel
        self.headlineMetricValue = headlineMetricValue
        self.secondaryMetricLabel = secondaryMetricLabel
        self.secondaryMetricValue = secondaryMetricValue
        self.extraBadges = extraBadges
    }
}

public struct GameManifest: Codable, Sendable, Equatable {
    public var id: String?
    public var title: String?
    public var subtitle: String?
    public var tagline: String?
    public var editorialSummary: String?
    public var releaseYear: Int?
    public var version: String?
    public var developer: String?
    public var category: GameCategory?
    public var playersBadge: String?
    public var frameRateBadge: String?
    public var engineBadge: String?
    public var controllerSupport: Bool?
    public var accentHex: String?
    public var secondaryAccentHex: String?
    public var heroPaletteHexes: [String]?
    public var appBundleName: String?
    public var bundleIdentifier: String?
    public var cliExecutableName: String?
    public var packageScript: String?
    public var coverImage: String?
    public var heroImage: String?
    public var screenshots: [String]?
    public var architectureHighlights: [String]?
    public var controls: [GameControlBinding]?
    public var cliExamples: [String]?

    public init(
        id: String? = nil,
        title: String? = nil,
        subtitle: String? = nil,
        tagline: String? = nil,
        editorialSummary: String? = nil,
        releaseYear: Int? = nil,
        version: String? = nil,
        developer: String? = nil,
        category: GameCategory? = nil,
        playersBadge: String? = nil,
        frameRateBadge: String? = nil,
        engineBadge: String? = nil,
        controllerSupport: Bool? = nil,
        accentHex: String? = nil,
        secondaryAccentHex: String? = nil,
        heroPaletteHexes: [String]? = nil,
        appBundleName: String? = nil,
        bundleIdentifier: String? = nil,
        cliExecutableName: String? = nil,
        packageScript: String? = nil,
        coverImage: String? = nil,
        heroImage: String? = nil,
        screenshots: [String]? = nil,
        architectureHighlights: [String]? = nil,
        controls: [GameControlBinding]? = nil,
        cliExamples: [String]? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.tagline = tagline
        self.editorialSummary = editorialSummary
        self.releaseYear = releaseYear
        self.version = version
        self.developer = developer
        self.category = category
        self.playersBadge = playersBadge
        self.frameRateBadge = frameRateBadge
        self.engineBadge = engineBadge
        self.controllerSupport = controllerSupport
        self.accentHex = accentHex
        self.secondaryAccentHex = secondaryAccentHex
        self.heroPaletteHexes = heroPaletteHexes
        self.appBundleName = appBundleName
        self.bundleIdentifier = bundleIdentifier
        self.cliExecutableName = cliExecutableName
        self.packageScript = packageScript
        self.coverImage = coverImage
        self.heroImage = heroImage
        self.screenshots = screenshots
        self.architectureHighlights = architectureHighlights
        self.controls = controls
        self.cliExamples = cliExamples
    }
}

public struct DiscoveredGame: Identifiable, Codable, Sendable, Equatable, Hashable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var tagline: String
    public var editorialSummary: String
    public var architectureHighlights: [String]
    public var releaseYear: Int
    public var version: String
    public var developer: String
    public var engineBadge: String
    public var category: GameCategory
    public var tags: [String]
    public var playersBadge: String
    public var controllerSupport: Bool
    public var frameRateBadge: String
    public var accentHex: String
    public var secondaryAccentHex: String
    public var heroPaletteHexes: [String]
    public var sourceDirectoryPath: String
    public var packageScriptPath: String?
    public var readmePath: String?
    public var cliExecutableName: String?
    public var installedCLIBinaryPath: String?
    public var appBundleName: String
    public var installedAppPath: String?
    public var bundleIdentifier: String?
    public var installState: GameInstallState
    public var iconImagePath: String?
    public var heroArtworkPath: String?
    public var screenshotPaths: [String]
    public var controls: [GameControlBinding]
    public var cliExamples: [String]
    public var isFavorite: Bool
    public var totalPlaySeconds: Int
    public var launchCount: Int
    public var lastPlayedAt: Date?
    public var externalStats: ExternalGameAchievementSummary?
    public var isFeaturedHero: Bool

    public init(
        id: String,
        title: String,
        subtitle: String,
        tagline: String,
        editorialSummary: String,
        architectureHighlights: [String] = [],
        releaseYear: Int = 1985,
        version: String = "1.0.0",
        developer: String = "Old Games Studio",
        engineBadge: String = "Swift 6 · Metal",
        category: GameCategory = .retroClassics,
        tags: [String] = [],
        playersBadge: String = "1 Player",
        controllerSupport: Bool = true,
        frameRateBadge: String = "60 Hz",
        accentHex: String = "#FF3B30",
        secondaryAccentHex: String = "#0A84FF",
        heroPaletteHexes: [String] = ["#141829", "#252B48", "#FF3B30"],
        sourceDirectoryPath: String,
        packageScriptPath: String? = nil,
        readmePath: String? = nil,
        cliExecutableName: String? = nil,
        installedCLIBinaryPath: String? = nil,
        appBundleName: String,
        installedAppPath: String? = nil,
        bundleIdentifier: String? = nil,
        installState: GameInstallState,
        iconImagePath: String? = nil,
        heroArtworkPath: String? = nil,
        screenshotPaths: [String] = [],
        controls: [GameControlBinding] = [],
        cliExamples: [String] = [],
        isFavorite: Bool = false,
        totalPlaySeconds: Int = 0,
        launchCount: Int = 0,
        lastPlayedAt: Date? = nil,
        externalStats: ExternalGameAchievementSummary? = nil,
        isFeaturedHero: Bool = true
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.tagline = tagline
        self.editorialSummary = editorialSummary
        self.architectureHighlights = architectureHighlights
        self.releaseYear = releaseYear
        self.version = version
        self.developer = developer
        self.engineBadge = engineBadge
        self.category = category
        self.tags = tags
        self.playersBadge = playersBadge
        self.controllerSupport = controllerSupport
        self.frameRateBadge = frameRateBadge
        self.accentHex = accentHex
        self.secondaryAccentHex = secondaryAccentHex
        self.heroPaletteHexes = heroPaletteHexes
        self.sourceDirectoryPath = sourceDirectoryPath
        self.packageScriptPath = packageScriptPath
        self.readmePath = readmePath
        self.cliExecutableName = cliExecutableName
        self.installedCLIBinaryPath = installedCLIBinaryPath
        self.appBundleName = appBundleName
        self.installedAppPath = installedAppPath
        self.bundleIdentifier = bundleIdentifier
        self.installState = installState
        self.iconImagePath = iconImagePath
        self.heroArtworkPath = heroArtworkPath
        self.screenshotPaths = screenshotPaths
        self.controls = controls
        self.cliExamples = cliExamples
        self.isFavorite = isFavorite
        self.totalPlaySeconds = totalPlaySeconds
        self.launchCount = launchCount
        self.lastPlayedAt = lastPlayedAt
        self.externalStats = externalStats
        self.isFeaturedHero = isFeaturedHero
    }

    public var isEmbedded: Bool { installState == .embedded }

    public var formattedPlaytime: String {
        if totalPlaySeconds <= 0 { return "Never Played" }
        if totalPlaySeconds < 60 { return "\(totalPlaySeconds)s" }
        let hours = totalPlaySeconds / 3600
        let minutes = (totalPlaySeconds % 3600) / 60
        if hours > 0 {
            return minutes > 0 ? "\(hours)h \(minutes)m" : "\(hours)h"
        }
        return "\(minutes)m"
    }
}

public struct PlaySessionRecord: Identifiable, Codable, Sendable, Equatable {
    public var id: Int64
    public var gameID: String
    public var startedAt: Date
    public var endedAt: Date?
    public var durationSeconds: Int
    public var launchMode: String

    public init(
        id: Int64 = 0,
        gameID: String,
        startedAt: Date,
        endedAt: Date? = nil,
        durationSeconds: Int = 0,
        launchMode: String = "gui"
    ) {
        self.id = id
        self.gameID = gameID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.launchMode = launchMode
    }
}

public struct BuildLogRecord: Identifiable, Codable, Sendable, Equatable {
    public var id: Int64
    public var gameID: String
    public var startedAt: Date
    public var finishedAt: Date?
    public var succeeded: Bool
    public var logTail: String

    public init(
        id: Int64 = 0,
        gameID: String,
        startedAt: Date,
        finishedAt: Date? = nil,
        succeeded: Bool = false,
        logTail: String = ""
    ) {
        self.id = id
        self.gameID = gameID
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.succeeded = succeeded
        self.logTail = logTail
    }
}

public struct GameUserPreference: Codable, Sendable, Equatable {
    public var gameID: String
    public var isFavorite: Bool
    public var pinnedOrder: Int?
    public var updatedAt: Date

    public init(gameID: String, isFavorite: Bool = false, pinnedOrder: Int? = nil, updatedAt: Date = Date()) {
        self.gameID = gameID
        self.isFavorite = isFavorite
        self.pinnedOrder = pinnedOrder
        self.updatedAt = updatedAt
    }
}

public enum SidebarDestination: Hashable, Sendable, Codable {
    case discover
    case arcadeLibrary
    case installed
    case readyToBuild
    case favorites
    case category(GameCategory)

    public var title: String {
        switch self {
        case .discover: return "Discover"
        case .arcadeLibrary: return "All Games"
        case .installed: return "Installed"
        case .readyToBuild: return "Build Queue"
        case .favorites: return "Favorites"
        case .category(let cat): return cat.displayTitle
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .discover: return "sparkles"
        case .arcadeLibrary: return "square.grid.2x2.fill"
        case .installed: return "checkmark.seal.fill"
        case .readyToBuild: return "hammer.circle.fill"
        case .favorites: return "heart.fill"
        case .category(let cat): return cat.sfSymbolName
        }
    }
}

public enum LibrarySortOrder: String, CaseIterable, Codable, Sendable {
    case featured = "Featured"
    case recentlyPlayed = "Recently Played"
    case mostPlayed = "Most Played"
    case title = "Title (A–Z)"
    case releaseYear = "Release Year"
}

public enum HubThemeMode: String, CaseIterable, Codable, Sendable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    public var displayTitle: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public enum HubSnapshotScene: Sendable, Equatable {
    case category(GameCategory)
    case discover
    case library
    case detail(gameID: String)
    case search(query: String)
    case favorites
    case readyToBuild
}
