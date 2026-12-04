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

// MARK: - Central Store & Gamepad Navigation Model

@MainActor
@Observable
public final class HubStoreViewModel {
    public var games: [DiscoveredGame] = []
    public var selectedSidebar: SidebarDestination = .discover
    public var selectedGameID: String? = nil
    public var searchQuery: String = ""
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
    public var sortOrder: LibrarySortOrder = .featured
    public var themeMode: HubThemeMode = .system
    public var featuredHeroIndex: Int = 0
    public var recentSessions: [PlaySessionRecord] = []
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
                self.showToast("Session saved for \(game.title)")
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
        let flagged = games.filter(\.isFeaturedHero)
        return flagged.isEmpty ? games : flagged
    }

    public var currentHeroGame: DiscoveredGame? {
        let pool = featuredGames
        guard !pool.isEmpty else { return nil }
        let safeIndex = ((featuredHeroIndex % pool.count) + pool.count) % pool.count
        return pool[safeIndex]
    }

    public var filteredGames: [DiscoveredGame] {
        var list = games

        // 1. Sidebar scoping & explicit category chip filter
        switch selectedSidebar {
        case .discover, .arcadeLibrary:
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .installed:
            list = list.filter { $0.installState.isInstalled }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .readyToBuild:
            list = list.filter { !$0.installState.isInstalled }
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .favorites:
            list = list.filter(\.isFavorite)
            if let categoryFilter = selectedCategoryFilter {
                list = list.filter { $0.category == categoryFilter }
            }
        case .category(let sidebarCategory):
            let effectiveCategory = selectedCategoryFilter ?? sidebarCategory
            list = list.filter { $0.category == effectiveCategory }
        }

        // 3. Search query filter across title, subtitle, tagline, id, tags, developer, engine
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            let needle = trimmedQuery.lowercased()
            list = list.filter { game in
                if game.title.lowercased().contains(needle) { return true }
                if game.subtitle.lowercased().contains(needle) { return true }
                if game.tagline.lowercased().contains(needle) { return true }
                if game.id.lowercased().contains(needle) { return true }
                if game.developer.lowercased().contains(needle) { return true }
                if game.engineBadge.lowercased().contains(needle) { return true }
                if game.category.displayTitle.lowercased().contains(needle) { return true }
                if game.tags.contains(where: { $0.lowercased().contains(needle) }) { return true }
                return false
            }
        }

        // 4. Deterministic sorting
        let baseOrderIndex = Dictionary(uniqueKeysWithValues: games.enumerated().map { ($1.id, $0) })
        switch sortOrder {
        case .featured:
            list.sort { lhs, rhs in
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

    public func refreshLibrary() {
        let scanResult = scanner.scan(database: database)
        var mergedGames = scanResult.games

        for idx in mergedGames.indices {
            let gid = mergedGames[idx].id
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

        games = mergedGames
        recentSessions = database.recentSessions(limit: 20)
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
    }

    public func openGameDetail(_ gameID: String) {
        guard games.contains(where: { $0.id == gameID }) else { return }
        selectedGameID = gameID
        if let idx = filteredGames.firstIndex(where: { $0.id == gameID }) {
            controllerFocusedIndex = idx
        }
    }

    public func closeGameDetail() {
        selectedGameID = nil
    }

    public func toggleFavorite(for gameID: String) {
        let updatedFavorite = database.toggleFavorite(for: gameID)
        if let index = games.firstIndex(where: { $0.id == gameID }) {
            games[index].isFavorite = updatedFavorite
            let title = games[index].title
            showToast(updatedFavorite ? "Added \(title) to Favorites" : "Removed \(title) from Favorites")
        }
    }

    public func performPrimaryAction(for game: DiscoveredGame, launchAfterBuild: Bool = true) {
        let resolved = games.first(where: { $0.id == game.id }) ?? game
        switch resolved.installState {
        case .building:
            showToast("\(resolved.title) is currently building…")
        case .installed:
            launchInstalledGame(resolved)
        case .sourceOnly, .buildFailed:
            runBuildPipeline(for: resolved, launchAfterBuild: launchAfterBuild)
        }
    }

    public func triggerRebuild(for game: DiscoveredGame) {
        let resolved = games.first(where: { $0.id == game.id }) ?? game
        if resolved.installState.isBuilding {
            showToast("\(resolved.title) is already building…")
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
        showToast("Launching \(game.title)…")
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
                    self.showToast("Playing \(game.title)")
                } else {
                    self.showToast("Could not launch \(game.title)")
                }
            } catch {
                self.showToast("Launch failed: \(error.localizedDescription)")
            }
        }
    }

    private func runBuildPipeline(for game: DiscoveredGame, launchAfterBuild: Bool) {
        let gameID = game.id
        let initialState = GameInstallState.building(stepDescription: "Preparing Swift 6 build…", progress: 0.04)
        inFlightBuildStates[gameID] = initialState
        recentFailedBuildStates.removeValue(forKey: gameID)
        updateGameInstallStateInMemory(gameID: gameID, state: initialState)
        buildLogsByGameID[gameID] = "[\(Self.shortClockString())] Starting package build for \(game.title)…\n"
        showToast("Building \(game.title)…")

        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.buildCoordinator.buildAndInstall(
                game: game,
                database: self.database
            ) { [weak self] update in
                Task { @MainActor [weak self] in
                    guard let self else { return }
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
                self.refreshLibrary()
                self.showToast("\(game.title) installed to /Applications")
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
                self.showToast("Build failed for \(game.title)")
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
        // Never override window-specific appearance when running headless CLI / snapshot commands.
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
                self?.refreshLibrary()
            }
        }
        watcher.start()
        isWatcherActive = true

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
            showToast("\(vendor) connected")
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
            // Also keep hero banner responsive alongside grid focus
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
        if selectedGameID != nil {
            closeGameDetail()
        } else if !searchQuery.isEmpty {
            searchQuery = ""
        } else if selectedCategoryFilter != nil {
            selectedCategoryFilter = nil
        }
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
