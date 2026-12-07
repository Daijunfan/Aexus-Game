import Foundation

public enum HubConstants {
    public static let defaultGamesRootPath = "/Users/djf/develop/CS/Aexus-Game"
    public static let hubDirectoryName = "old-games-hub"
    public static let specFilePath = "/Users/djf/develop/CS/Aexus-Game/OLD_GAMES_SPEC.md"
    public static let applicationsPath = "/Applications"
    public static let appBundleName = "Old Games.app"
    public static let bundleIdentifier = "com.oldgames.hub"
    public static let appVersion = "2.1.0"
    public static let buildNumber = "2026.12.06"
}

// MARK: - Curated Franchise & Theme Series

public enum GameSeries: String, Codable, CaseIterable, Sendable, Hashable, Identifiable {
    case marioSeries
    case pvzSeries
    case classicBrawlers
    case coopClassics
    case tankAndStrategy
    case templeAndPlatformer

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .marioSeries: return "马里奥系列"
        case .pvzSeries: return "植物大战僵尸系列"
        case .classicBrawlers: return "经典横版打斗"
        case .coopClassics: return "双人合作"
        case .tankAndStrategy: return "坦克与策略战争"
        case .templeAndPlatformer: return "经典神庙与闯关"
        }
    }

    public var englishSubtitle: String {
        switch self {
        case .marioSeries: return "Mario Classics"
        case .pvzSeries: return "Plants vs. Zombies"
        case .classicBrawlers: return "Classic Beat 'Em Ups"
        case .coopClassics: return "2-Player Local Co-Op"
        case .tankAndStrategy: return "Tanks & Tactical Warfare"
        case .templeAndPlatformer: return "Temple & Stage-Clear Classics"
        }
    }

    public var editorialDescription: String {
        switch self {
        case .marioSeries:
            return "红白机初代 32 关与 Flash 时代马里奥格斗乱斗典藏"
        case .pvzSeries:
            return "原版年度版、杂交版、融合版与续作塔防全系集结"
        case .classicBrawlers:
            return "无敌流浪汉、狂扁小豆丁、双刃战士等硬派街头动作横版闯关"
        case .coopClassics:
            return "支持单机双人同屏键盘或双蓝牙手柄并肩作战的合作精品"
        case .tankAndStrategy:
            return "FC/Flash 坦克大战全集、海盗战术对决与奇幻军团攻防策略"
        case .templeAndPlatformer:
            return "森林冰火人机关神庙、经典横版射击与高精度关卡闯关"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .marioSeries: return "crown.fill"
        case .pvzSeries: return "leaf.fill"
        case .classicBrawlers: return "figure.boxing"
        case .coopClassics: return "person.2.fill"
        case .tankAndStrategy: return "shield.checkered"
        case .templeAndPlatformer: return "flame.fill"
        }
    }

    public var accentHex: String {
        switch self {
        case .marioSeries: return "#E52521"
        case .pvzSeries: return "#30D158"
        case .classicBrawlers: return "#FF6B2C"
        case .coopClassics: return "#00C7BE"
        case .tankAndStrategy: return "#FFB300"
        case .templeAndPlatformer: return "#0A84FF"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = Self.fromFlexibleString(raw) ?? .templeAndPlatformer
    }

    public static func fromFlexibleString(_ raw: String) -> GameSeries? {
        let key = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")
        switch key {
        case "marioseries", "mario", "马里奥", "马里奥系列":
            return .marioSeries
        case "pvzseries", "pvz", "plantsvszombies", "植物大战僵尸", "植物大战僵尸系列":
            return .pvzSeries
        case "classicbrawlers", "brawler", "brawlers", "beatemup", "经典横版打斗", "横版打斗":
            return .classicBrawlers
        case "coopclassics", "coop", "2p", "multiplayer", "双人合作", "双人同屏":
            return .coopClassics
        case "tankandstrategy", "tank", "tanks", "strategy", "坦克与策略战争", "策略战争":
            return .tankAndStrategy
        case "templeandplatformer", "temple", "platformer", "runandgun", "经典神庙与闯关", "神庙与闯关":
            return .templeAndPlatformer
        default:
            return nil
        }
    }
}

// MARK: - Game Genre Category (Resilient Manifest Decoding)

public enum GameCategory: String, Codable, CaseIterable, Sendable, Hashable {
    case arcadeAction
    case platformer
    case cooperativePuzzle
    case strategy
    case fighting
    case shooting
    case retroClassics

    public var displayTitle: String {
        switch self {
        case .arcadeAction: return "动作街机"
        case .platformer: return "横版闯关"
        case .cooperativePuzzle: return "合作解谜"
        case .strategy: return "策略塔防"
        case .fighting: return "横版格斗"
        case .shooting: return "射击闯关"
        case .retroClassics: return "复古典藏"
        }
    }

    public var sfSymbolName: String {
        switch self {
        case .arcadeAction: return "bolt.horizontal.circle.fill"
        case .platformer: return "figure.jumprope"
        case .cooperativePuzzle: return "flame.fill"
        case .strategy: return "shield.lefthalf.filled"
        case .fighting: return "figure.boxing"
        case .shooting: return "scope"
        case .retroClassics: return "arcade.stick.console.fill"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        self = Self.fromFlexibleString(raw)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static func fromFlexibleString(_ raw: String) -> GameCategory {
        let normalized = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: " ", with: "")
        switch normalized {
        case "arcadeaction", "action", "arcade":
            return .arcadeAction
        case "platformer", "jump", "adventure", "横版闯关":
            return .platformer
        case "cooperativepuzzle", "puzzle", "coop", "cooppuzzle", "合作解谜":
            return .cooperativePuzzle
        case "strategy", "towerdefense", "defense", "tactics", "tactical", "wargame", "策略塔防":
            return .strategy
        case "fighting", "brawler", "beatemup", "combat", "横版格斗":
            return .fighting
        case "shooting", "shooter", "runandgun", "shmup", "射击闯关":
            return .shooting
        case "retroclassics", "retro", "nes", "fc", "flash", "复古典藏":
            return .retroClassics
        default:
            return .arcadeAction
        }
    }
}

// MARK: - Installation & Build Lifecycle

public enum GameInstallState: Codable, Sendable, Equatable, Hashable {
    case installed(appPath: String, bundleID: String?, version: String?)
    case sourceOnly(scriptPath: String?)
    case building(stepDescription: String, progress: Double)
    case buildFailed(reason: String)

    public var isInstalled: Bool {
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
        case .building:
            return false
        }
    }

    public var badgeText: String {
        switch self {
        case .installed: return "INSTALLED"
        case .sourceOnly: return "SOURCE READY"
        case .building(let step, _): return step.isEmpty ? "BUILDING…" : step
        case .buildFailed: return "BUILD FAILED"
        }
    }

    public var primaryActionTitle: String {
        switch self {
        case .installed: return "PLAY"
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
    public var series: GameSeries?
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
    public var tags: [String]?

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
        series: GameSeries? = nil,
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
        cliExamples: [String]? = nil,
        tags: [String]? = nil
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
        self.series = series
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
        self.tags = tags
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
    public var primarySeries: GameSeries
    public var matchedSeries: [GameSeries]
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
    public var installedAppSizeBytes: Int64?
    public var sourceDirectorySizeBytes: Int64?
    public var iconImagePath: String?
    public var coverArtworkPath: String?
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
        primarySeries: GameSeries? = nil,
        matchedSeries: [GameSeries] = [],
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
        installedAppSizeBytes: Int64? = nil,
        sourceDirectorySizeBytes: Int64? = nil,
        iconImagePath: String? = nil,
        coverArtworkPath: String? = nil,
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
        let inferred = GameSeriesClassifier.inferSeries(
            id: id,
            title: title,
            subtitle: subtitle,
            category: category,
            playersBadge: playersBadge,
            tags: tags,
            explicitSeries: primarySeries
        )
        let resolvedPrimary = inferred.primary
        var mergedSeries = matchedSeries.isEmpty ? inferred.all : matchedSeries
        if !mergedSeries.contains(resolvedPrimary) {
            mergedSeries.insert(resolvedPrimary, at: 0)
        }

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
        self.primarySeries = resolvedPrimary
        self.matchedSeries = mergedSeries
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
        self.installedAppSizeBytes = installedAppSizeBytes
        self.sourceDirectorySizeBytes = sourceDirectorySizeBytes
        self.iconImagePath = iconImagePath
        self.coverArtworkPath = coverArtworkPath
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

    public func belongsTo(series: GameSeries) -> Bool {
        primarySeries == series || matchedSeries.contains(series)
    }

    public var isLocalMultiplayerOrCoop: Bool {
        belongsTo(series: .coopClassics)
    }

    public var formattedAppSize: String {
        if let bytes = installedAppSizeBytes, bytes > 0 {
            return DiskSpaceInspector.formatByteCount(bytes)
        }
        return installState.isInstalled ? "—" : "未安装"
    }

    public var formattedSourceSize: String? {
        guard let bytes = sourceDirectorySizeBytes, bytes > 0 else { return nil }
        return DiskSpaceInspector.formatByteCount(bytes)
    }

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

// MARK: - Deterministic Series & Co-Op Classifier

public enum GameSeriesClassifier {
    public static func inferSeries(
        id: String,
        title: String,
        subtitle: String,
        category: GameCategory,
        playersBadge: String,
        tags: [String],
        explicitSeries: GameSeries? = nil
    ) -> (primary: GameSeries, all: [GameSeries]) {
        let slug = id.lowercased()
        let combined = ([id, title, subtitle, playersBadge] + tags)
            .joined(separator: " ")
            .lowercased()

        let isMultiplayer = detectMultiplayer(slug: slug, playersBadge: playersBadge, combined: combined, category: category)

        let primary: GameSeries
        if let explicitSeries {
            primary = explicitSeries
        } else if slug.contains("mario") || combined.contains("mario") || combined.contains("马里奥") {
            primary = .marioSeries
        } else if slug.hasPrefix("pvz")
            || slug.contains("plants-vs-zombies")
            || combined.contains("plants vs")
            || combined.contains("植物大战僵尸")
            || combined.contains("植僵")
        {
            primary = .pvzSeries
        } else if slug.contains("hobo")
            || slug.contains("dad-n-me")
            || slug.contains("dadnme")
            || slug.contains("brawler")
            || slug.contains("double-edged")
            || category == .fighting
            || combined.contains("流浪汉")
            || combined.contains("狂扁")
            || combined.contains("双刃")
            || combined.contains("横版打斗")
        {
            primary = .classicBrawlers
        } else if slug.contains("duo-zombie")
            || slug.contains("boxhead")
            || (isMultiplayer && (slug.contains("duo") || slug.contains("coop") || slug.contains("co-op")))
        {
            primary = .coopClassics
        } else if slug.contains("tank")
            || slug.contains("warrior")
            || slug.contains("pirate")
            || slug.contains("mutiny")
            || slug.contains("thor")
            || category == .strategy
            || combined.contains("坦克")
            || combined.contains("军团")
            || combined.contains("海盗")
            || combined.contains("塔防")
        {
            primary = .tankAndStrategy
        } else if slug.contains("fireboy")
            || slug.contains("watergirl")
            || slug.contains("temple")
            || slug.contains("run-and-gun")
            || slug.contains("contra")
            || slug.contains("metal-slug")
            || category == .platformer
            || category == .cooperativePuzzle
            || category == .shooting
        {
            primary = .templeAndPlatformer
        } else {
            primary = isMultiplayer ? .coopClassics : .templeAndPlatformer
        }

        var all: [GameSeries] = [primary]
        func appendUnique(_ s: GameSeries) {
            if !all.contains(s) {
                all.append(s)
            }
        }

        if isMultiplayer {
            appendUnique(.coopClassics)
        }
        if slug == "mario-combat" || combined.contains("smash flash") {
            appendUnique(.classicBrawlers)
        }
        if slug.contains("double-edged") {
            appendUnique(.coopClassics)
        }
        if slug.contains("fireboy") || slug.contains("watergirl") {
            appendUnique(.coopClassics)
        }

        return (primary, all)
    }

    private static func detectMultiplayer(
        slug: String,
        playersBadge: String,
        combined: String,
        category: GameCategory
    ) -> Bool {
        let p = playersBadge.lowercased()
        if p.contains("2") || p.contains("3") || p.contains("4")
            || p.contains("co-op") || p.contains("coop")
            || p.contains("双人") || p.contains("多人") || p.contains("versus")
            || p.contains("tactical")
        {
            return true
        }
        if category == .cooperativePuzzle {
            return true
        }
        let knownCoopSlugs = [
            "fireboy-watergirl",
            "duo-zombie-heroes",
            "double-edged-game",
            "tank-classics",
            "pirate-legion-treasure",
            "mario-combat",
            "flash-brawlers",
            "run-and-gun-classics"
        ]
        if knownCoopSlugs.contains(slug) {
            return true
        }
        if combined.contains("co-op") || combined.contains("双人") || combined.contains("2 players") || combined.contains("1–2") || combined.contains("1-2") {
            return true
        }
        return false
    }
}

// MARK: - Telemetry & Preferences Models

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

// MARK: - Navigation, Layout & Snapshot Scenes

public enum SidebarDestination: Hashable, Sendable, Codable {
    case discover
    case arcadeLibrary
    case installed
    case readyToBuild
    case favorites
    case storageAndSettings
    case series(GameSeries)
    case category(GameCategory)

    public var title: String {
        switch self {
        case .discover: return "精选大厅"
        case .arcadeLibrary: return "全部精品"
        case .installed: return "已安装"
        case .readyToBuild: return "构建队列"
        case .favorites: return "收藏夹"
        case .storageAndSettings: return "空间与设置"
        case .series(let s): return s.displayTitle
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
        case .storageAndSettings: return "internaldrive.fill"
        case .series(let s): return s.sfSymbolName
        case .category(let cat): return cat.sfSymbolName
        }
    }
}

public enum LibraryGroupingMode: String, CaseIterable, Codable, Sendable {
    case bySeries = "按系列聚合"
    case flatGrid = "平铺网格"
}

public enum LibrarySortOrder: String, CaseIterable, Codable, Sendable {
    case featured = "精选排序"
    case recentlyPlayed = "最近游玩"
    case mostPlayed = "游玩时长"
    case appSize = "应用体积"
    case title = "名称 (A–Z)"
    case releaseYear = "发行年代"
}

public enum HubThemeMode: String, CaseIterable, Codable, Sendable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    public var displayTitle: String {
        switch self {
        case .system: return "自动"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

public enum HubSnapshotScene: Sendable, Equatable {
    case discover
    case library
    case series(GameSeries)
    case category(GameCategory)
    case detail(gameID: String)
    case search(query: String)
    case favorites
    case readyToBuild
    case storage
}
