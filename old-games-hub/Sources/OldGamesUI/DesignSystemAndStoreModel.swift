import Foundation
import Observation
import SwiftUI
import AppKit
import GameController
import OldGamesCore
import OldGamesStorage
import OldGamesDiscovery
import OldGamesArt

// MARK: - Apple Arcade Adaptive Design System

public enum ArcadeTheme {
    /// Primary window canvas background — crisp warm alabaster in Light (.aqua), deep obsidian-indigo in Dark (.darkAqua).
    public static var canvasBackground: Color {
        dynamicColor(
            light: (0.957, 0.963, 0.980, 1.0),
            dark: (0.055, 0.063, 0.090, 1.0)
        )
    }

    /// Elevated card surface — pure crisp white in Light, rich dark titanium slate in Dark.
    public static var elevatedCardBackground: Color {
        dynamicColor(
            light: (1.000, 1.000, 1.000, 1.0),
            dark: (0.098, 0.114, 0.157, 1.0)
        )
    }

    /// Secondary grouped / inset container background for spec strips, pills, search bars, and consoles.
    public static var secondaryGroupBackground: Color {
        dynamicColor(
            light: (0.918, 0.927, 0.957, 1.0),
            dark: (0.133, 0.153, 0.212, 1.0)
        )
    }

    /// Crisp 1pt hairline rim border that cleanly separates cards in both Light and Dark appearances.
    public static var cardBorder: Color {
        dynamicColor(
            light: (0.075, 0.098, 0.165, 0.10),
            dark: (1.000, 1.000, 1.000, 0.11)
        )
    }

    /// High-contrast primary ink — deep obsidian in Light, luminous starlight white in Dark.
    public static var primaryText: Color {
        dynamicColor(
            light: (0.067, 0.075, 0.106, 1.0),
            dark: (0.961, 0.969, 0.988, 1.0)
        )
    }

    /// Balanced editorial body & subtitle ink with >= 7:1 contrast in both appearances.
    public static var secondaryText: Color {
        dynamicColor(
            light: (0.282, 0.310, 0.380, 1.0),
            dark: (0.667, 0.706, 0.788, 1.0)
        )
    }

    /// Metadata, captions, and subtle section headers with clear legibility in both appearances.
    public static var tertiaryText: Color {
        dynamicColor(
            light: (0.424, 0.455, 0.533, 1.0),
            dark: (0.478, 0.522, 0.620, 1.0)
        )
    }

    /// Signature Apple Arcade electric blue CTA & selection accent.
    public static var accentBlue: Color {
        dynamicColor(
            light: (0.000, 0.420, 0.925, 1.0),
            dark: (0.039, 0.518, 1.000, 1.0)
        )
    }

    /// Parses `#RGB`, `#RRGGBB`, `#RRGGBBAA`, or `0xRRGGBB` safely without force-unwrapping.
    public static func color(fromHex hex: String, fallback: Color = .accentColor) -> Color {
        guard let rgba = parseHexRGBA(hex) else {
            return fallback
        }
        return Color(.sRGB, red: rgba.r, green: rgba.g, blue: rgba.b, opacity: rgba.a)
    }

    private static func dynamicColor(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color {
        let nsColor = NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .vibrantDark, .aqua, .vibrantLight])
            let isDark = (match == .darkAqua || match == .vibrantDark)
            let tuple = isDark ? dark : light
            return NSColor(srgbRed: tuple.0, green: tuple.1, blue: tuple.2, alpha: tuple.3)
        }
        return Color(nsColor: nsColor)
    }

    private static func parseHexRGBA(_ rawHex: String) -> (r: Double, g: Double, b: Double, a: Double)? {
        var cleaned = rawHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        } else if cleaned.lowercased().hasPrefix("0x") {
            cleaned.removeFirst(2)
        }

        let expanded: String
        switch cleaned.count {
        case 3:
            let chars = Array(cleaned)
            expanded = String([chars[0], chars[0], chars[1], chars[1], chars[2], chars[2], "F", "F"])
        case 4:
            let chars = Array(cleaned)
            expanded = String([chars[0], chars[0], chars[1], chars[1], chars[2], chars[2], chars[3], chars[3]])
        case 6:
            expanded = cleaned + "FF"
        case 8:
            expanded = cleaned
        default:
            return nil
        }

        guard let value = UInt64(expanded, radix: 16) else {
            return nil
        }

        let r = Double((value >> 24) & 0xFF) / 255.0
        let g = Double((value >> 16) & 0xFF) / 255.0
        let b = Double((value >> 8) & 0xFF) / 255.0
        let a = Double(value & 0xFF) / 255.0
        return (r, g, b, a)
    }
}

// MARK: - Native macOS Vibrancy Sidebar Background

public struct VisualEffectSidebarBackground: NSViewRepresentable {
    private let material: NSVisualEffectView.Material
    private let blendingMode: NSVisualEffectView.BlendingMode

    public init(
        material: NSVisualEffectView.Material = .sidebar,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    ) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material {
            nsView.material = material
        }
        if nsView.blendingMode != blendingMode {
            nsView.blendingMode = blendingMode
        }
        if nsView.state != .active {
            nsView.state = .active
        }
    }
}

// MARK: - Thread-Safe Nonisolated Lifecycle Box (Swift 6 Safe Deinit)

private final class HubWatcherLifecycleBox: @unchecked Sendable {
    private let lock = NSLock()
    private var directoryWatcher: FSEventsDirectoryWatcher?
    private var notificationTokens: [any NSObjectProtocol] = []

    func install(watcher: FSEventsDirectoryWatcher?, tokens: [any NSObjectProtocol]) {
        lock.lock()
        let oldWatcher = directoryWatcher
        let oldTokens = notificationTokens
        directoryWatcher = watcher
        notificationTokens = tokens
        lock.unlock()

        oldWatcher?.stop()
        for token in oldTokens {
            NotificationCenter.default.removeObserver(token)
        }
    }

    func tearDown() {
        lock.lock()
        let watcher = directoryWatcher
        let tokens = notificationTokens
        directoryWatcher = nil
        notificationTokens = []
        lock.unlock()

        watcher?.stop()
        for token in tokens {
            NotificationCenter.default.removeObserver(token)
        }
    }
}

// MARK: - Series Group Bucket

public struct CuratedSeriesSection: Identifiable, Sendable, Equatable {
    public var id: String { series.rawValue }
    public let series: GameSeries
    public let games: [DiscoveredGame]
    public let installedBytes: Int64

    public init(series: GameSeries, games: [DiscoveredGame]) {
        self.series = series
        self.games = games
        self.installedBytes = games.reduce(Int64(0)) { acc, g in
            guard g.installState.isInstalled else { return acc }
            return acc + max(0, g.installedAppSizeBytes ?? 0)
        }
    }

    public var formattedInstalledFootprint: String {
        guard installedBytes > 0 else { return "待构建" }
        return DiskSpaceInspector.formatByteCount(installedBytes)
    }
}

// MARK: - Central Store & Gamepad Navigation Model

@MainActor
@Observable
public final class HubStoreViewModel {
    public var games: [DiscoveredGame] = []
    public var selectedSidebar: SidebarDestination = .discover
    public var selectedGameID: String? = nil
    public var searchQuery: String = ""
    public var selectedSeriesFilter: GameSeries? = nil {
        didSet {
            if case .series = selectedSidebar {
                if let updatedSeries = selectedSeriesFilter {
                    if selectedSidebar != .series(updatedSeries) {
                        selectedSidebar = .series(updatedSeries)
                    }
                } else {
                    selectedSidebar = .arcadeLibrary
                }
            }
        }
    }
    public var selectedCategoryFilter: GameCategory? = nil {
        didSet {
            if case .category = selectedSidebar {
                if let updatedCat = selectedCategoryFilter {
                    if selectedSidebar != .category(updatedCat) {
                        selectedSidebar = .category(updatedCat)
                    }
                } else {
                    selectedSidebar = .arcadeLibrary
                }
            }
        }
    }
    public var groupingMode: LibraryGroupingMode = .bySeries
    public var sortOrder: LibrarySortOrder = .featured
    private struct Location {
        var sidebar: SidebarDestination
        var game: String?
        var query: String
        var series: GameSeries?
        var category: GameCategory?
        var grouping: LibraryGroupingMode
        var sort: LibrarySortOrder
        var focus: Int
        var bookmark: PageBookmark
    }

    private struct Entry {
        var location: Location
        var searchOrigin: Location?
    }

    private var past: [Entry] = []
    private var future: [Entry] = []
    private var searchOrigin: Location?
    var bookmark = PageBookmark()
    public var canGoBack: Bool { !past.isEmpty }
    public var canGoForward: Bool { !future.isEmpty }
    public var searchFocusRequest = 0

    private var location: Location {
        Location(sidebar: selectedSidebar, game: selectedGameID, query: searchQuery,
                 series: selectedSeriesFilter, category: selectedCategoryFilter,
                 grouping: groupingMode, sort: sortOrder, focus: controllerFocusedIndex, bookmark: bookmark)
    }
    private var entry: Entry { Entry(location: location, searchOrigin: searchOrigin) }

    private func restore(_ item: Location) {
        selectedSidebar = .discover
        selectedCategoryFilter = item.category
        selectedSeriesFilter = item.series
        selectedSidebar = item.sidebar
        selectedGameID = item.game.flatMap { id in games.contains { $0.id == id } ? id : nil }
        searchQuery = item.query
        groupingMode = item.grouping
        sortOrder = item.sort
        controllerFocusedIndex = item.focus
        bookmark = item.bookmark
    }

    private func remember() {
        past.append(entry)
        future.removeAll()
        bookmark = PageBookmark()
        controllerFocusedIndex = 0
    }

    public func goBack() {
        guard let previous = past.popLast() else { return }
        future.append(entry)
        searchOrigin = previous.searchOrigin
        restore(previous.location)
    }

    public func goForward() {
        guard let next = future.popLast() else { return }
        past.append(entry)
        searchOrigin = next.searchOrigin
        restore(next.location)
    }

    public func navigate(to destination: SidebarDestination) {
        var series: GameSeries?
        var category: GameCategory?
        if case .series(let value) = destination { series = value }
        if case .category(let value) = destination { category = value }
        guard selectedSidebar != destination || selectedGameID != nil || !searchQuery.isEmpty
                || selectedSeriesFilter != series || selectedCategoryFilter != category else { return }
        remember()
        searchOrigin = nil
        selectedGameID = nil
        selectedSidebar = .discover
        selectedSeriesFilter = series
        selectedCategoryFilter = category
        selectedSidebar = destination
        searchQuery = ""
    }

    public func editSearch(_ value: String) {
        guard value != searchQuery else { return }
        let blank = value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if blank, let origin = searchOrigin {
            remember()
            searchOrigin = nil
            restore(origin)
        } else if !blank && (searchOrigin == nil || selectedGameID != nil) {
            let origin = searchOrigin ?? location
            remember()
            searchOrigin = origin
            selectedGameID = nil
            selectedSidebar = .arcadeLibrary
            selectedSeriesFilter = nil
            selectedCategoryFilter = nil
            searchQuery = value
        } else {
            future.removeAll()
            searchQuery = blank ? "" : value
        }
    }

    func filter(series: GameSeries?) {
        guard selectedSeriesFilter != series else { return }
        remember()
        selectedSeriesFilter = series
    }

    func filter(category: GameCategory?) {
        guard selectedCategoryFilter != category else { return }
        remember()
        selectedCategoryFilter = category
    }

    func setGroupingMode(_ mode: LibraryGroupingMode) {
        guard mode != groupingMode else { return }
        remember()
        groupingMode = mode
    }

    func setSortOrder(_ order: LibrarySortOrder) {
        guard order != sortOrder else { return }
        remember()
        sortOrder = order
    }

    var controllerFocusedGameID: String? {
        guard isControllerConnected else { return nil }
        let items = filteredGames
        return items.indices.contains(controllerFocusedIndex) ? items[controllerFocusedIndex].id : nil
    }

    func withSnapshotState(_ render: () throws -> Void) rethrows {
        let saved = entry
        let savedPast = past
        let savedFuture = future
        let theme = themeMode
        defer {
            restore(saved.location)
            searchOrigin = saved.searchOrigin
            past = savedPast
            future = savedFuture
            themeMode = theme
        }
        bookmark = PageBookmark()
        try render()
    }

    public var themeMode: HubThemeMode = .system
    public var featuredHeroIndex: Int = 0
    public var recentSessions: [PlaySessionRecord] = []
    public var diskOverview: HubDiskOverview = HubDiskOverview()
    public var buildLogsByGameID: [String: String] = [:]
    public var activeToastMessage: String? = nil
    public var isControllerConnected: Bool = false
    public var controllerFocusedIndex: Int = 0
    public var isWatcherActive: Bool = false
    public var lastScannedAt: Date = Date()

    public let database: HubDatabase
    public let scanner: GameLibraryScanner
    public let buildCoordinator: GameBuildCoordinator
    public let launchCoordinator: GameLaunchCoordinator

    @ObservationIgnored
    private let lifecycleBox = HubWatcherLifecycleBox()
    @ObservationIgnored
    private var inFlightBuildStates: [String: GameInstallState] = [:]
    @ObservationIgnored
    private var recentFailedBuildStates: [String: GameInstallState] = [:]
    @ObservationIgnored
    private var configuredControllerIDs: Set<ObjectIdentifier> = []
    @ObservationIgnored
    private var stickHorizontalLatch: Int = 0
    @ObservationIgnored
    private var stickVerticalLatch: Int = 0
    @ObservationIgnored
    private var toastGeneration: UInt64 = 0

    private static let themeSettingKey = "themeMode"

    public init(
        database: HubDatabase? = nil,
        scanner: GameLibraryScanner = GameLibraryScanner(),
        enableLiveWatchers: Bool = true
    ) {
        let resolvedDatabase = Self.openResilientDatabase(provided: database)
        resolvedDatabase.purgeLegacyCartridgeArtifacts()
        self.database = resolvedDatabase
        self.scanner = scanner
        self.buildCoordinator = GameBuildCoordinator()
        self.launchCoordinator = GameLaunchCoordinator()

        if let savedRaw = resolvedDatabase.setting(forKey: Self.themeSettingKey),
           let savedMode = HubThemeMode(rawValue: savedRaw) {
            self.themeMode = savedMode
        }

        self.launchCoordinator.onSessionEnded = { [weak self] endedGameID in
            guard let self else { return }
            self.refreshLibrary()
            if let game = self.games.first(where: { $0.id == endedGameID }) {
                self.showToast("已保存 \(game.title) 的游玩记录")
            }
        }

        self.refreshLibrary()
        self.applySystemAppearanceIfInteractive(self.themeMode)

        if enableLiveWatchers {
            self.startLiveWatchersAndControllers()
        }
    }

    deinit {
        lifecycleBox.tearDown()
    }

    // MARK: - Computed Selectors

    public var featuredGames: [DiscoveredGame] {
        let installedFeatured = games.filter { $0.isFeaturedHero && $0.installState.isInstalled }
        if !installedFeatured.isEmpty { return installedFeatured }
        let flagged = games.filter(\.isFeaturedHero)
        return flagged.isEmpty ? games : flagged
    }

    public var currentHeroGame: DiscoveredGame? {
        let pool = featuredGames
        guard !pool.isEmpty else { return nil }
        let safeIndex = ((featuredHeroIndex % pool.count) + pool.count) % pool.count
        return pool[safeIndex]
    }

    public func count(for series: GameSeries) -> Int {
        games.filter { $0.belongsTo(series: series) }.count
    }

    public func count(for category: GameCategory) -> Int {
        games.filter { $0.category == category }.count
    }

    public var activeCategories: [GameCategory] {
        GameCategory.allCases.filter { count(for: $0) > 0 }
    }

    public var populatedDiscoverSeriesSections: [CuratedSeriesSection] {
        GameSeries.allCases.compactMap { series in
            let matches = games.filter {
                series == .coopClassics ? $0.belongsTo(series: .coopClassics) : $0.primarySeries == series
            }
            guard !matches.isEmpty else { return nil }
            return CuratedSeriesSection(series: series, games: matches)
        }
    }

    public var groupedFilteredSeriesSections: [CuratedSeriesSection] {
        let items = filteredGames
        if case .series(let activeSeries) = selectedSidebar {
            return items.isEmpty ? [] : [CuratedSeriesSection(series: activeSeries, games: items)]
        }
        if let explicitSeries = selectedSeriesFilter {
            return items.isEmpty ? [] : [CuratedSeriesSection(series: explicitSeries, games: items)]
        }
        return GameSeries.allCases.compactMap { series in
            let groupItems = items.filter { $0.primarySeries == series }
            guard !groupItems.isEmpty else { return nil }
            return CuratedSeriesSection(series: series, games: groupItems)
        }
    }

    public var filteredGames: [DiscoveredGame] {
        var list = games

        // 1. Sidebar scoping & explicit series/category filter
        switch selectedSidebar {
        case .discover, .arcadeLibrary, .storageAndSettings:
            if let seriesFilter = selectedSeriesFilter {
                list = list.filter { $0.belongsTo(series: seriesFilter) }
            }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .installed:
            list = list.filter { $0.installState.isInstalled }
            if let seriesFilter = selectedSeriesFilter {
                list = list.filter { $0.belongsTo(series: seriesFilter) }
            }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .readyToBuild:
            list = list.filter { !$0.installState.isInstalled }
            if let seriesFilter = selectedSeriesFilter {
                list = list.filter { $0.belongsTo(series: seriesFilter) }
            }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .favorites:
            list = list.filter(\.isFavorite)
            if let seriesFilter = selectedSeriesFilter {
                list = list.filter { $0.belongsTo(series: seriesFilter) }
            }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .series(let sidebarSeries):
            let effectiveSeries = selectedSeriesFilter ?? sidebarSeries
            list = list.filter { $0.belongsTo(series: effectiveSeries) }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .category(let sidebarCategory):
            let effectiveCategory = selectedCategoryFilter ?? sidebarCategory
            list = list.filter { $0.category == effectiveCategory }
            if let seriesFilter = selectedSeriesFilter {
                list = list.filter { $0.belongsTo(series: seriesFilter) }
            }
        }

        // 2. Search query filter across title, subtitle, tagline, id, tags, series, aliases
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            list = list.filter { $0.matchesLibraryQuery(trimmedQuery) }
        }

        // 3. Deterministic sorting
        let baseOrderIndex = Dictionary(uniqueKeysWithValues: games.enumerated().map { ($1.id, $0) })
        switch sortOrder {
        case .featured:
            list.sort { lhs, rhs in
                if lhs.installState.isInstalled != rhs.installState.isInstalled {
                    return lhs.installState.isInstalled && !rhs.installState.isInstalled
                }
                if lhs.isFeaturedHero != rhs.isFeaturedHero {
                    return lhs.isFeaturedHero && !rhs.isFeaturedHero
                }
                let lhsIdx = baseOrderIndex[lhs.id] ?? Int.max
                let rhsIdx = baseOrderIndex[rhs.id] ?? Int.max
                if lhsIdx != rhsIdx {
                    return lhsIdx < rhsIdx
                }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }

        case .recentlyPlayed:
            list.sort { lhs, rhs in
                switch (lhs.lastPlayedAt, rhs.lastPlayedAt) {
                case let (lDate?, rDate?) where lDate != rDate:
                    return lDate > rDate
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    if lhs.totalPlaySeconds != rhs.totalPlaySeconds {
                        return lhs.totalPlaySeconds > rhs.totalPlaySeconds
                    }
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
            }

        case .mostPlayed:
            list.sort { lhs, rhs in
                if lhs.totalPlaySeconds != rhs.totalPlaySeconds {
                    return lhs.totalPlaySeconds > rhs.totalPlaySeconds
                }
                if lhs.launchCount != rhs.launchCount {
                    return lhs.launchCount > rhs.launchCount
                }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }

        case .appSize:
            list.sort { lhs, rhs in
                let lSize = lhs.installedAppSizeBytes ?? -1
                let rSize = rhs.installedAppSizeBytes ?? -1
                if lSize != rSize {
                    return lSize > rSize
                }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }

        case .title:
            list.sort { lhs, rhs in
                let cmp = lhs.title.localizedStandardCompare(rhs.title)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                return lhs.id < rhs.id
            }

        case .releaseYear:
            list.sort { lhs, rhs in
                if lhs.releaseYear != rhs.releaseYear {
                    return lhs.releaseYear < rhs.releaseYear
                }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
        }

        return list
    }

    public var installedCount: Int {
        games.filter { $0.installState.isInstalled }.count
    }

    public var readyToBuildCount: Int {
        games.filter { !$0.installState.isInstalled }.count
    }

    public var favoritesCount: Int {
        games.filter(\.isFavorite).count
    }

    public var totalLibraryPlaySeconds: Int {
        games.reduce(0) { $0 + max(0, $1.totalPlaySeconds) }
    }

    public var selectedGame: DiscoveredGame? {
        guard let selectedGameID else { return nil }
        return games.first(where: { $0.id == selectedGameID })
    }

    // MARK: - Actions

    private var refreshTask: Task<Void, Never>?
    private var refreshPending = false
    private var recalculatePending = false
    private var announcePending = false
    public private(set) var isRefreshing = false

    public func requestRefresh(forceDiskRecalculate: Bool = false, announceToast: Bool = false) {
        refreshPending = true
        recalculatePending = recalculatePending || forceDiskRecalculate
        announcePending = announcePending || announceToast
        guard refreshTask == nil else { return }
        isRefreshing = true
        refreshTask = Task {
            while refreshPending {
                refreshPending = false
                let recalculate = recalculatePending
                recalculatePending = false
                let (scan, overview) = await Task.detached(priority: .utility) { [scanner, database] in
                    if recalculate { DiskSpaceInspector.invalidateCache() }
                    let scan = scanner.scan(database: database)
                    return (scan, DiskSpaceInspector.measureDiskOverview(for: scan.games))
                }.value
                if scan.scannedAt >= lastScannedAt {
                    applyScan(scan, overview: overview, announceToast: announcePending && !refreshPending)
                }
                if !refreshPending { announcePending = false }
            }
            isRefreshing = false
            refreshTask = nil
        }
    }

    public func refreshLibrary(forceDiskRecalculate: Bool = false, announceToast: Bool = false) {
        if forceDiskRecalculate {
            DiskSpaceInspector.invalidateCache()
        }

        let scanResult = scanner.scan(database: database)
        applyScan(scanResult, overview: DiskSpaceInspector.measureDiskOverview(for: scanResult.games), announceToast: announceToast)
    }

    private func applyScan(_ scanResult: GameScanResult, overview: HubDiskOverview, announceToast: Bool) {
        let preferences = database.allPreferences()
        var mergedGames = scanResult.games

        for idx in mergedGames.indices {
            let gid = mergedGames[idx].id
            mergedGames[idx].isFavorite = preferences[gid]?.isFavorite ?? false
            if let liveBuilding = inFlightBuildStates[gid] {
                mergedGames[idx].installState = liveBuilding
            } else if mergedGames[idx].installState.isInstalled {
                recentFailedBuildStates.removeValue(forKey: gid)
            } else if let failedState = recentFailedBuildStates[gid] {
                mergedGames[idx].installState = failedState
            }

            if buildLogsByGameID[gid] == nil,
               let persistedLog = database.latestBuildLog(for: gid),
               !persistedLog.logTail.isEmpty {
                buildLogsByGameID[gid] = persistedLog.logTail
            }
        }

        let validIDs = Set(mergedGames.map(\.id))
        if games != mergedGames { games = mergedGames }
        diskOverview = overview
        recentSessions = database.recentSessions(limit: 20).filter { validIDs.contains($0.gameID) }
        lastScannedAt = scanResult.scannedAt

        let heroCount = featuredGames.count
        if heroCount == 0 {
            featuredHeroIndex = 0
        } else if featuredHeroIndex >= heroCount || featuredHeroIndex < 0 {
            featuredHeroIndex = ((featuredHeroIndex % heroCount) + heroCount) % heroCount
        }

        let visibleCount = filteredGames.count
        if visibleCount == 0 {
            controllerFocusedIndex = 0
        } else if controllerFocusedIndex >= visibleCount {
            controllerFocusedIndex = visibleCount - 1
        } else if controllerFocusedIndex < 0 {
            controllerFocusedIndex = 0
        }

        if let currentSelected = selectedGameID,
           !games.contains(where: { $0.id == currentSelected }) {
            selectedGameID = nil
        }

        if announceToast {
            showToast("目录与磁盘体积已刷新 · 共发现 \(mergedGames.count) 款精品（可用空间 \(diskOverview.formattedAvailableSpace)）")
        }
    }

    public func openGameDetail(_ gameID: String) {
        guard selectedGameID != gameID, games.contains(where: { $0.id == gameID }) else { return }
        remember()
        selectedGameID = gameID
        if let idx = filteredGames.firstIndex(where: { $0.id == gameID }) {
            controllerFocusedIndex = idx
        }
    }

    public func closeGameDetail() {
        guard selectedGameID != nil else { return }
        if past.last?.location.game == nil, canGoBack {
            goBack()
        } else {
            remember()
            selectedGameID = nil
        }
    }

    public func navigateToSeries(_ series: GameSeries) { navigate(to: .series(series)) }

    public func toggleFavorite(for gameID: String) {
        let updatedFavorite = database.toggleFavorite(for: gameID)
        if let index = games.firstIndex(where: { $0.id == gameID }) {
            games[index].isFavorite = updatedFavorite
            let title = games[index].title
            showToast(updatedFavorite ? "已将 \(title) 加入收藏" : "已将 \(title) 移出收藏")
        }
    }

    public func performPrimaryAction(for game: DiscoveredGame, launchAfterBuild: Bool = true) {
        let resolved = games.first(where: { $0.id == game.id }) ?? game
        switch resolved.installState {
        case .building:
            showToast("\(resolved.title) 正在后台编译打包…")
        case .installed:
            launchInstalledGame(resolved)
        case .sourceOnly, .buildFailed:
            guard resolved.packageScriptPath != nil else {
                showToast("未找到打包脚本，可在详情页定位源码目录")
                return
            }
            runBuildPipeline(for: resolved, launchAfterBuild: launchAfterBuild)
        }
    }

    public func triggerRebuild(for game: DiscoveredGame) {
        let resolved = games.first(where: { $0.id == game.id }) ?? game
        if resolved.installState.isBuilding {
            showToast("\(resolved.title) 正在后台编译中…")
            return
        }
        runBuildPipeline(for: resolved, launchAfterBuild: false)
    }

    public func revealInFinder(_ path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let fm = FileManager.default
        let targetURL = URL(fileURLWithPath: trimmed)
        if fm.fileExists(atPath: targetURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([targetURL])
        } else {
            let parentURL = targetURL.deletingLastPathComponent()
            showToast("路径已移动或不存在：\(targetURL.lastPathComponent)")
            if fm.fileExists(atPath: parentURL.path) {
                NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: parentURL.path)
            }
        }
    }

    public func cycleHero(delta: Int) {
        let count = featuredGames.count
        guard count > 0 else {
            featuredHeroIndex = 0
            return
        }
        featuredHeroIndex = ((featuredHeroIndex + delta) % count + count) % count
    }

    public func setTheme(_ mode: HubThemeMode) {
        themeMode = mode
        database.setSetting(mode.rawValue, forKey: Self.themeSettingKey)
        applySystemAppearanceIfInteractive(mode)
    }

    // MARK: - Build & Launch Execution Helpers

    private func launchInstalledGame(_ game: DiscoveredGame) {
        showToast("正在启动 \(game.title)…")
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let launched = try await self.launchCoordinator.launch(
                    game: game,
                    database: self.database,
                    selfTestOnly: false
                )
                self.refreshLibrary()
                if launched {
                    self.showToast("正在运行 \(game.title)")
                } else {
                    self.showToast("无法启动 \(game.title)")
                }
            } catch {
                self.showToast("启动失败：\(error.localizedDescription)")
            }
        }
    }

    private func runBuildPipeline(for game: DiscoveredGame, launchAfterBuild: Bool) {
        let gameID = game.id
        let initialState = GameInstallState.building(stepDescription: "Preparing release build…", progress: 0.04)
        inFlightBuildStates[gameID] = initialState
        recentFailedBuildStates.removeValue(forKey: gameID)
        updateGameInstallStateInMemory(gameID: gameID, state: initialState)
        buildLogsByGameID[gameID] = "[\(Self.shortClockString())] Starting package build for \(game.title)…\n"
        showToast("正在后台构建 \(game.title)…")

        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.buildCoordinator.buildAndInstall(
                game: game,
                database: self.database
            ) { [weak self] update in
                Task { @MainActor [weak self] in
                    guard let self, self.inFlightBuildStates[update.gameID] != nil else { return }
                    let clampedProgress = min(0.99, max(0.02, update.progress))
                    let liveState = GameInstallState.building(
                        stepDescription: update.stepDescription,
                        progress: clampedProgress
                    )
                    self.inFlightBuildStates[update.gameID] = liveState
                    self.updateGameInstallStateInMemory(gameID: update.gameID, state: liveState)
                    if !update.latestLine.isEmpty {
                        let existing = self.buildLogsByGameID[update.gameID] ?? ""
                        let combined = existing + update.latestLine + "\n"
                        self.buildLogsByGameID[update.gameID] = Self.trimLogTail(combined, maxChars: 16_000)
                    }
                }
            }

            self.inFlightBuildStates.removeValue(forKey: gameID)
            if !outcome.logOutput.isEmpty {
                self.buildLogsByGameID[gameID] = Self.trimLogTail(outcome.logOutput, maxChars: 24_000)
            }

            if outcome.succeeded {
                self.recentFailedBuildStates.removeValue(forKey: gameID)
                self.refreshLibrary(forceDiskRecalculate: true)
                self.showToast("\(game.title) 已安装至 /Applications")
                if launchAfterBuild,
                   let updatedGame = self.games.first(where: { $0.id == gameID }),
                   updatedGame.installState.isInstalled {
                    self.launchInstalledGame(updatedGame)
                }
            } else {
                let reason = Self.extractConciseFailureReason(from: outcome.logOutput, exitCode: outcome.exitCode)
                let failedState = GameInstallState.buildFailed(reason: reason)
                self.recentFailedBuildStates[gameID] = failedState
                self.refreshLibrary()
                self.showToast("\(game.title) 构建失败")
            }
        }
    }

    private func updateGameInstallStateInMemory(gameID: String, state: GameInstallState) {
        guard let idx = games.firstIndex(where: { $0.id == gameID }) else { return }
        games[idx].installState = state
    }

    private func showToast(_ message: String) {
        activeToastMessage = message
        toastGeneration &+= 1
        let currentGen = toastGeneration
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(2600))
            guard let self, self.toastGeneration == currentGen else { return }
            self.activeToastMessage = nil
        }
    }

    private func applySystemAppearanceIfInteractive(_ mode: HubThemeMode) {
        guard NSApplication.shared.activationPolicy() != .prohibited else { return }
        switch mode {
        case .system:
            NSApplication.shared.appearance = nil
        case .light:
            NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: - Live FSEvents & GCController Wiring

    private func startLiveWatchersAndControllers() {
        var watchedPaths: [String] = [scanner.gamesRootURL.path]
        for appDir in scanner.applicationsDirectories {
            if FileManager.default.fileExists(atPath: appDir.path) {
                watchedPaths.append(appDir.path)
            }
        }

        let watcher = FSEventsDirectoryWatcher(paths: watchedPaths, debounceInterval: 0.35) { [weak self] in
            Task { @MainActor [weak self] in
                self?.requestRefresh(forceDiskRecalculate: true)
            }
        }
        watcher.start()
        isWatcherActive = watcher.isRunning

        let connectToken = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncConnectedControllers(announceNewConnection: true)
            }
        }

        let disconnectToken = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncConnectedControllers(announceNewConnection: false)
            }
        }

        lifecycleBox.install(watcher: watcher, tokens: [connectToken, disconnectToken])
        syncConnectedControllers(announceNewConnection: false)
    }

    private func syncConnectedControllers(announceNewConnection: Bool) {
        let controllers = GCController.controllers()
        isControllerConnected = !controllers.isEmpty

        let liveIDs = Set(controllers.map(ObjectIdentifier.init))
        configuredControllerIDs = configuredControllerIDs.intersection(liveIDs)

        var newlyBoundVendor: String? = nil
        for controller in controllers {
            let cid = ObjectIdentifier(controller)
            guard !configuredControllerIDs.contains(cid) else { continue }
            configuredControllerIDs.insert(cid)
            bindGamepadHandlers(for: controller)
            if newlyBoundVendor == nil {
                newlyBoundVendor = controller.vendorName ?? "Controller"
            }
        }

        if announceNewConnection, let vendor = newlyBoundVendor {
            showToast("手柄已连接：\(vendor)")
        }
    }

    private func bindGamepadHandlers(for controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            Task { @MainActor [weak self] in
                self?.handleDirectionalInput(x: xValue, y: yValue, isDPad: true)
            }
        }

        pad.leftThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            Task { @MainActor [weak self] in
                self?.handleDirectionalInput(x: xValue, y: yValue, isDPad: false)
            }
        }

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.handleGamepadPrimaryConfirm()
            }
        }

        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.handleGamepadBack()
            }
        }

        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.handleGamepadToggleFavorite()
            }
        }

        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.cycleHero(delta: -1)
            }
        }

        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            guard pressed else { return }
            Task { @MainActor [weak self] in
                self?.cycleHero(delta: 1)
            }
        }
    }

    private func handleDirectionalInput(x: Float, y: Float, isDPad: Bool) {
        let highThreshold: Float = isDPad ? 0.5 : 0.62
        let lowThreshold: Float = 0.28

        if x > highThreshold {
            if stickHorizontalLatch != 1 {
                stickHorizontalLatch = 1
                stepControllerFocus(by: 1)
            }
        } else if x < -highThreshold {
            if stickHorizontalLatch != -1 {
                stickHorizontalLatch = -1
                stepControllerFocus(by: -1)
            }
        } else if abs(x) < lowThreshold {
            stickHorizontalLatch = 0
        }

        if y > highThreshold {
            if stickVerticalLatch != 1 {
                stickVerticalLatch = 1
                stepControllerFocus(by: -2)
            }
        } else if y < -highThreshold {
            if stickVerticalLatch != -1 {
                stickVerticalLatch = -1
                stepControllerFocus(by: 2)
            }
        } else if abs(y) < lowThreshold {
            stickVerticalLatch = 0
        }
    }

    private func stepControllerFocus(by delta: Int) {
        if selectedGameID == nil, selectedSidebar == .discover, abs(delta) == 1, searchQuery.isEmpty {
            let list = filteredGames
            guard !list.isEmpty else {
                cycleHero(delta: delta)
                return
            }
            let next = min(list.count - 1, max(0, controllerFocusedIndex + delta))
            controllerFocusedIndex = next
            return
        }

        let list = filteredGames
        guard !list.isEmpty else {
            controllerFocusedIndex = 0
            return
        }
        let next = min(list.count - 1, max(0, controllerFocusedIndex + delta))
        controllerFocusedIndex = next
    }

    private func handleGamepadPrimaryConfirm() {
        if let detailGame = selectedGame {
            performPrimaryAction(for: detailGame)
            return
        }
        let list = filteredGames
        guard !list.isEmpty else {
            if let hero = currentHeroGame {
                openGameDetail(hero.id)
            }
            return
        }
        let clamped = min(list.count - 1, max(0, controllerFocusedIndex))
        openGameDetail(list[clamped].id)
    }

    private func handleGamepadBack() {
        goBack()
    }

    private func handleGamepadToggleFavorite() {
        if let detailGame = selectedGame {
            toggleFavorite(for: detailGame.id)
            return
        }
        let list = filteredGames
        guard !list.isEmpty else { return }
        let clamped = min(list.count - 1, max(0, controllerFocusedIndex))
        toggleFavorite(for: list[clamped].id)
    }

    // MARK: - Resilient Database & Log Formatting Utilities

    private static func openResilientDatabase(provided: HubDatabase?) -> HubDatabase {
        if let provided {
            return provided
        }
        if let standardDB = try? HubDatabase(databasePath: nil) {
            return standardDB
        }
        let tempFallbackPath = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("OldGamesHub-Fallback-\(UUID().uuidString).sqlite3")
            .path
        if let tempDB = try? HubDatabase(databasePath: tempFallbackPath) {
            return tempDB
        }
        while true {
            if let memoryDB = try? HubDatabase(databasePath: ":memory:") {
                return memoryDB
            }
            Thread.sleep(forTimeInterval: 0.01)
        }
    }

    private static func trimLogTail(_ text: String, maxChars: Int) -> String {
        guard text.count > maxChars else { return text }
        let startIdx = text.index(text.endIndex, offsetBy: -maxChars)
        return String(text[startIdx...])
    }

    private static func extractConciseFailureReason(from logOutput: String, exitCode: Int32) -> String {
        let lines = logOutput
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if let errorLine = lines.last(where: { $0.lowercased().contains("error:") }) {
            return String(errorLine.prefix(160))
        }
        if let lastLine = lines.last {
            return String(lastLine.prefix(160))
        }
        return "Build script exited with code \(exitCode)"
    }

    private static func shortClockString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: Date())
    }
}
