import Foundation
import Darwin
import AppKit
import SwiftUI
import GameController
import OldGamesCore
import OldGamesStorage
import OldGamesDiscovery
import OldGamesArt
import OldGamesUI

// MARK: - Headless Self-Test Payload

private struct AppSelfTestSummary: Codable, Sendable {
    let status: String
    let selfTestPassed: Bool
    let appName: String
    let bundleIdentifier: String
    let version: String
    let build: String
    let databaseHealthy: Bool
    let discoveredGameCount: Int
    let installedGameCount: Int
    let readyToBuildCount: Int
    let discoveredGameIDs: [String]
    let seriesCounts: [String: Int]
    let installedGamesTotalBytes: Int64
    let diskAvailableBytes: Int64
    let iconWidth: Int
    let iconHeight: Int
    let artworkWidth: Int
    let artworkHeight: Int
    let hostingLayoutVerified: Bool
    let issues: [String]
}

// MARK: - Native Hub Main Window

@MainActor
private final class HubMainWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Desktop Application Delegate

@MainActor
private final class HubApplicationDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    let store: HubStoreViewModel
    private var mainWindow: HubMainWindow?

    private weak var discoverMenuItem: NSMenuItem?
    private weak var libraryMenuItem: NSMenuItem?
    private weak var installedMenuItem: NSMenuItem?
    private weak var buildQueueMenuItem: NSMenuItem?
    private weak var favoritesMenuItem: NSMenuItem?
    private weak var storageMenuItem: NSMenuItem?

    private weak var themeSystemMenuItem: NSMenuItem?
    private weak var themeLightMenuItem: NSMenuItem?
    private weak var themeDarkMenuItem: NSMenuItem?

    override init() {
        let resolvedDB = Self.makeResilientDatabase()
        let scanner = GameLibraryScanner()
        self.store = HubStoreViewModel(
            database: resolvedDB,
            scanner: scanner,
            enableLiveWatchers: true
        )
        super.init()
    }

    private static func makeResilientDatabase() -> HubDatabase? {
        if let primary = try? HubDatabase() {
            return primary
        }
        let fallbackPath = (NSTemporaryDirectory() as NSString)
            .appendingPathComponent("OldGamesHubFallback/hub.sqlite3")
        if let tempDB = try? HubDatabase(databasePath: fallbackPath) {
            return tempDB
        }
        return try? HubDatabase(databasePath: ":memory:")
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if Bundle.main.path(forResource: "AppIcon", ofType: "icns") == nil {
            NSApplication.shared.applicationIconImage = MasterAppIconRenderer.renderIconNSImage(size: 512)
        }

        applyAppAppearance(for: store.themeMode)
        buildMainMenu()
        createAndShowMainWindow()
        syncMenuState()
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(closeDetailAction(_:)) {
            return store.selectedGameID != nil
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            if let window = mainWindow {
                window.makeKeyAndOrderFront(nil)
            } else {
                createAndShowMainWindow()
            }
        }
        return true
    }

    // MARK: - Window Setup

    private func createAndShowMainWindow() {
        let initialRect = NSRect(x: 0, y: 0, width: 1380, height: 880)
        let styleMask: NSWindow.StyleMask = [
            .titled,
            .closable,
            .miniaturizable,
            .resizable,
            .fullSizeContentView
        ]

        let window = HubMainWindow(
            contentRect: initialRect,
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        window.title = "Old Games"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 1040, height: 680)
        window.contentMinSize = NSSize(width: 1040, height: 680)
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.delegate = self

        let hostingView = NSHostingView(rootView: OldGamesRootView(store: store))
        hostingView.sizingOptions = []
        hostingView.frame = initialRect
        hostingView.autoresizingMask = [.width, .height]
        window.contentView = hostingView
        window.setContentSize(initialRect.size)

        applyWindowAppearance(window, for: store.themeMode)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()

        self.mainWindow = window
    }

    // MARK: - Appearance Sync

    private func applyAppAppearance(for mode: HubThemeMode) {
        let targetAppearance: NSAppearance?
        switch mode {
        case .system:
            targetAppearance = nil
        case .light:
            targetAppearance = NSAppearance(named: .aqua)
        case .dark:
            targetAppearance = NSAppearance(named: .darkAqua)
        }
        NSApplication.shared.appearance = targetAppearance
        if let window = mainWindow {
            window.appearance = targetAppearance
        }
    }

    private func applyWindowAppearance(_ window: NSWindow, for mode: HubThemeMode) {
        switch mode {
        case .system:
            window.appearance = nil
        case .light:
            window.appearance = NSAppearance(named: .aqua)
        case .dark:
            window.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func syncMenuState() {
        let activeDest = store.selectedSidebar
        discoverMenuItem?.state = (activeDest == .discover) ? .on : .off
        libraryMenuItem?.state = (activeDest == .arcadeLibrary) ? .on : .off
        installedMenuItem?.state = (activeDest == .installed) ? .on : .off
        buildQueueMenuItem?.state = (activeDest == .readyToBuild) ? .on : .off
        favoritesMenuItem?.state = (activeDest == .favorites) ? .on : .off
        storageMenuItem?.state = (activeDest == .storageAndSettings) ? .on : .off

        themeSystemMenuItem?.state = (store.themeMode == .system) ? .on : .off
        themeLightMenuItem?.state = (store.themeMode == .light) ? .on : .off
        themeDarkMenuItem?.state = (store.themeMode == .dark) ? .on : .off
    }

    // MARK: - Menu Construction

    private func buildMainMenu() {
        let mainMenu = NSMenu(title: "MainMenu")

        // 1. Old Games Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Old Games")

        let aboutItem = NSMenuItem(
            title: "About Old Games",
            action: #selector(showAboutPanelAction(_:)),
            keyEquivalent: ""
        )
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        appMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Settings & Storage…",
            action: #selector(selectStorageAction(_:)),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        let servicesItem = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
        let servicesMenu = NSMenu(title: "Services")
        servicesItem.submenu = servicesMenu
        NSApplication.shared.servicesMenu = servicesMenu
        appMenu.addItem(servicesItem)
        appMenu.addItem(.separator())

        let hideItem = NSMenuItem(
            title: "Hide Old Games",
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        appMenu.addItem(hideItem)

        let hideOthersItem = NSMenuItem(
            title: "Hide Others",
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)

        let showAllItem = NSMenuItem(
            title: "Show All",
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(showAllItem)
        appMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Old Games",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // 2. File Menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")

        let findItem = NSMenuItem(
            title: "Find Games…",
            action: #selector(focusSearchAction(_:)),
            keyEquivalent: "f"
        )
        findItem.target = self
        fileMenu.addItem(findItem)

        let openDetailItem = NSMenuItem(
            title: "Open Highlighted Game Details",
            action: #selector(openHighlightedGameDetailAction(_:)),
            keyEquivalent: "i"
        )
        openDetailItem.target = self
        fileMenu.addItem(openDetailItem)

        fileMenu.addItem(.separator())

        let revealRootItem = NSMenuItem(
            title: "Reveal Games Directory in Finder",
            action: #selector(revealGamesRootAction(_:)),
            keyEquivalent: "O"
        )
        revealRootItem.keyEquivalentModifierMask = [.command, .shift]
        revealRootItem.target = self
        fileMenu.addItem(revealRootItem)

        let revealSpecItem = NSMenuItem(
            title: "Reveal OLD_GAMES_SPEC.md",
            action: #selector(revealSpecFileAction(_:)),
            keyEquivalent: "S"
        )
        revealSpecItem.keyEquivalentModifierMask = [.command, .shift]
        revealSpecItem.target = self
        fileMenu.addItem(revealSpecItem)

        fileMenu.addItem(.separator())

        let closeWindowItem = NSMenuItem(
            title: "Close Window",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        fileMenu.addItem(closeWindowItem)

        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // 3. Edit Menu
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // 4. View Menu
        let viewMenuItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")

        let nav1 = NSMenuItem(title: "Discover", action: #selector(selectDiscoverAction(_:)), keyEquivalent: "1")
        nav1.target = self
        viewMenu.addItem(nav1)
        self.discoverMenuItem = nav1

        let nav2 = NSMenuItem(title: "All Games", action: #selector(selectAllGamesAction(_:)), keyEquivalent: "2")
        nav2.target = self
        viewMenu.addItem(nav2)
        self.libraryMenuItem = nav2

        let nav3 = NSMenuItem(title: "Installed", action: #selector(selectInstalledAction(_:)), keyEquivalent: "3")
        nav3.target = self
        viewMenu.addItem(nav3)
        self.installedMenuItem = nav3

        let nav4 = NSMenuItem(title: "Build Queue", action: #selector(selectBuildQueueAction(_:)), keyEquivalent: "4")
        nav4.target = self
        viewMenu.addItem(nav4)
        self.buildQueueMenuItem = nav4

        let nav5 = NSMenuItem(title: "Favorites", action: #selector(selectFavoritesAction(_:)), keyEquivalent: "5")
        nav5.target = self
        viewMenu.addItem(nav5)
        self.favoritesMenuItem = nav5

        let nav6 = NSMenuItem(title: "Storage & Settings", action: #selector(selectStorageAction(_:)), keyEquivalent: "6")
        nav6.target = self
        viewMenu.addItem(nav6)
        self.storageMenuItem = nav6

        viewMenu.addItem(.separator())

        let backDetailItem = NSMenuItem(
            title: "Back from Game Detail",
            action: #selector(closeDetailAction(_:)),
            keyEquivalent: "\u{1b}"
        )
        backDetailItem.keyEquivalentModifierMask = []
        backDetailItem.target = self
        viewMenu.addItem(backDetailItem)

        let prevHeroItem = NSMenuItem(
            title: "Previous Featured Spotlight",
            action: #selector(previousHeroAction(_:)),
            keyEquivalent: "["
        )
        prevHeroItem.target = self
        viewMenu.addItem(prevHeroItem)

        let nextHeroItem = NSMenuItem(
            title: "Next Featured Spotlight",
            action: #selector(nextHeroAction(_:)),
            keyEquivalent: "]"
        )
        nextHeroItem.target = self
        viewMenu.addItem(nextHeroItem)

        viewMenu.addItem(.separator())

        let appearanceSubmenuItem = NSMenuItem(title: "Appearance", action: nil, keyEquivalent: "")
        let appearanceMenu = NSMenu(title: "Appearance")

        let sysTheme = NSMenuItem(title: "System", action: #selector(selectSystemThemeAction(_:)), keyEquivalent: "")
        sysTheme.target = self
        appearanceMenu.addItem(sysTheme)
        self.themeSystemMenuItem = sysTheme

        let lightTheme = NSMenuItem(title: "Light", action: #selector(selectLightThemeAction(_:)), keyEquivalent: "")
        lightTheme.target = self
        appearanceMenu.addItem(lightTheme)
        self.themeLightMenuItem = lightTheme

        let darkTheme = NSMenuItem(title: "Dark", action: #selector(selectDarkThemeAction(_:)), keyEquivalent: "")
        darkTheme.target = self
        appearanceMenu.addItem(darkTheme)
        self.themeDarkMenuItem = darkTheme

        appearanceSubmenuItem.submenu = appearanceMenu
        viewMenu.addItem(appearanceSubmenuItem)

        viewMenu.addItem(.separator())

        let fullScreenItem = NSMenuItem(
            title: "Enter Full Screen",
            action: #selector(NSWindow.toggleFullScreen(_:)),
            keyEquivalent: "f"
        )
        fullScreenItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fullScreenItem)

        viewMenuItem.submenu = viewMenu
        mainMenu.addItem(viewMenuItem)

        // 5. Library Menu
        let libraryTopItem = NSMenuItem()
        let libraryMenu = NSMenu(title: "Library")

        let refreshItem = NSMenuItem(
            title: "Refresh Game Library & Disk Sizes",
            action: #selector(refreshLibraryAction(_:)),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        libraryMenu.addItem(refreshItem)

        libraryMenu.addItem(.separator())

        let primaryActionItem = NSMenuItem(
            title: "Play or Build Selected Game",
            action: #selector(playOrBuildSelectedAction(_:)),
            keyEquivalent: "\r"
        )
        primaryActionItem.keyEquivalentModifierMask = [.command]
        primaryActionItem.target = self
        libraryMenu.addItem(primaryActionItem)

        let favItem = NSMenuItem(
            title: "Toggle Favorite",
            action: #selector(toggleFavoriteSelectedAction(_:)),
            keyEquivalent: "d"
        )
        favItem.target = self
        libraryMenu.addItem(favItem)

        let rebuildItem = NSMenuItem(
            title: "Rebuild Selected Game from Source",
            action: #selector(rebuildSelectedAction(_:)),
            keyEquivalent: "B"
        )
        rebuildItem.keyEquivalentModifierMask = [.command, .shift]
        rebuildItem.target = self
        libraryMenu.addItem(rebuildItem)

        libraryTopItem.submenu = libraryMenu
        mainMenu.addItem(libraryTopItem)

        // 6. Window Menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(
            withTitle: "Minimize",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenu.addItem(
            withTitle: "Zoom",
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        )
        windowMenu.addItem(.separator())

        let showHubWindowItem = NSMenuItem(
            title: "Old Games",
            action: #selector(showMainWindowAction(_:)),
            keyEquivalent: "0"
        )
        showHubWindowItem.target = self
        windowMenu.addItem(showHubWindowItem)

        windowMenu.addItem(.separator())
        windowMenu.addItem(
            withTitle: "Bring All to Front",
            action: #selector(NSApplication.arrangeInFront(_:)),
            keyEquivalent: ""
        )
        windowMenuItem.submenu = windowMenu
        NSApplication.shared.windowsMenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        // 7. Help Menu
        let helpMenuItem = NSMenuItem()
        let helpMenu = NSMenu(title: "Help")
        let specHelpItem = NSMenuItem(
            title: "Old Games Plug-and-Play Specification",
            action: #selector(openSpecHelpAction(_:)),
            keyEquivalent: "?"
        )
        specHelpItem.target = self
        helpMenu.addItem(specHelpItem)
        helpMenuItem.submenu = helpMenu
        NSApplication.shared.helpMenu = helpMenu
        mainMenu.addItem(helpMenuItem)

        NSApplication.shared.mainMenu = mainMenu
    }

    // MARK: - Menu Actions

    private var activeTargetGame: DiscoveredGame? {
        if let selected = store.selectedGame {
            return selected
        }
        let candidates = store.filteredGames
        if store.controllerFocusedIndex >= 0, store.controllerFocusedIndex < candidates.count {
            return candidates[store.controllerFocusedIndex]
        }
        return store.currentHeroGame ?? store.games.first
    }

    @objc private func showAboutPanelAction(_ sender: Any?) {
        let icon = MasterAppIconRenderer.renderIconNSImage(size: 256)
        let options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: "Old Games",
            .applicationVersion: HubConstants.appVersion,
            .version: HubConstants.buildNumber,
            .applicationIcon: icon,
            .credits: NSAttributedString(
                string: "Native macOS Swift 6 · Curated Retro Game Launcher\nSeries Aggregation · Disk Space Inspector · Real-Time FSEvents Hot Discovery",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            )
        ]
        NSApplication.shared.orderFrontStandardAboutPanel(options: options)
    }

    @objc private func focusSearchAction(_ sender: Any?) {
        if let window = mainWindow {
            if !window.isVisible {
                window.makeKeyAndOrderFront(nil)
            }
            if let rootView = window.contentView,
               let textField = Self.findEditableSearchTextField(in: rootView) {
                window.makeFirstResponder(textField)
                return
            }
        }
        store.closeGameDetail()
        store.selectedSidebar = .arcadeLibrary
        syncMenuState()
        if let rootView = mainWindow?.contentView,
           let textField = Self.findEditableSearchTextField(in: rootView) {
            mainWindow?.makeFirstResponder(textField)
        }
    }

    private static func findEditableSearchTextField(in view: NSView) -> NSTextField? {
        if let searchField = view as? NSSearchField, searchField.isEditable, !searchField.isHidden {
            return searchField
        }
        if let textField = view as? NSTextField, textField.isEditable, !textField.isHidden {
            return textField
        }
        for subview in view.subviews {
            if let found = findEditableSearchTextField(in: subview) {
                return found
            }
        }
        return nil
    }

    @objc private func openHighlightedGameDetailAction(_ sender: Any?) {
        guard let target = activeTargetGame else { return }
        store.openGameDetail(target.id)
    }

    @objc private func revealGamesRootAction(_ sender: Any?) {
        store.revealInFinder(store.scanner.gamesRootURL.path)
    }

    @objc private func revealSpecFileAction(_ sender: Any?) {
        store.revealInFinder(HubConstants.specFilePath)
    }

    @objc private func selectDiscoverAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .discover
        syncMenuState()
    }

    @objc private func selectAllGamesAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .arcadeLibrary
        syncMenuState()
    }

    @objc private func selectInstalledAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .installed
        syncMenuState()
    }

    @objc private func selectBuildQueueAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .readyToBuild
        syncMenuState()
    }

    @objc private func selectFavoritesAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .favorites
        syncMenuState()
    }

    @objc private func selectStorageAction(_ sender: Any?) {
        store.closeGameDetail()
        store.selectedSidebar = .storageAndSettings
        syncMenuState()
    }

    @objc private func closeDetailAction(_ sender: Any?) {
        if store.selectedGameID != nil {
            store.closeGameDetail()
        }
    }

    @objc private func previousHeroAction(_ sender: Any?) {
        store.cycleHero(delta: -1)
    }

    @objc private func nextHeroAction(_ sender: Any?) {
        store.cycleHero(delta: 1)
    }

    @objc private func selectSystemThemeAction(_ sender: Any?) {
        store.setTheme(.system)
        applyAppAppearance(for: .system)
        syncMenuState()
    }

    @objc private func selectLightThemeAction(_ sender: Any?) {
        store.setTheme(.light)
        applyAppAppearance(for: .light)
        syncMenuState()
    }

    @objc private func selectDarkThemeAction(_ sender: Any?) {
        store.setTheme(.dark)
        applyAppAppearance(for: .dark)
        syncMenuState()
    }

    @objc private func refreshLibraryAction(_ sender: Any?) {
        store.refreshLibrary(forceDiskRecalculate: true, announceToast: true)
    }

    @objc private func playOrBuildSelectedAction(_ sender: Any?) {
        guard let game = activeTargetGame else { return }
        store.performPrimaryAction(for: game, launchAfterBuild: true)
    }

    @objc private func toggleFavoriteSelectedAction(_ sender: Any?) {
        guard let game = activeTargetGame else { return }
        store.toggleFavorite(for: game.id)
    }

    @objc private func rebuildSelectedAction(_ sender: Any?) {
        guard let game = activeTargetGame else { return }
        store.triggerRebuild(for: game)
    }

    @objc private func showMainWindowAction(_ sender: Any?) {
        if let window = mainWindow {
            window.makeKeyAndOrderFront(nil)
            NSApplication.shared.activate()
        } else {
            createAndShowMainWindow()
        }
    }

    @objc private func openSpecHelpAction(_ sender: Any?) {
        let specURL = URL(fileURLWithPath: HubConstants.specFilePath)
        if FileManager.default.fileExists(atPath: specURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([specURL])
        } else {
            store.revealInFinder(HubConstants.defaultGamesRootPath)
        }
    }
}

// MARK: - Application Entry Point

@MainActor
@main
struct OldGamesAppMain {
    private static var retainedDelegate: HubApplicationDelegate?

    static func main() {
        if CommandLine.arguments.contains("--self-test") {
            let exitCode = runHeadlessSelfTest()
            fflush(nil)
            Darwin.exit(exitCode)
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.regular)

        let delegate = HubApplicationDelegate()
        Self.retainedDelegate = delegate
        app.delegate = delegate
        app.run()
    }

    // MARK: - Silent Headless Verification (--self-test)

    private static func runHeadlessSelfTest() -> Int32 {
        NSApplication.shared.setActivationPolicy(.prohibited)

        var issues: [String] = []
        var dbHealthy = false

        let memDB: HubDatabase?
        do {
            let db = try HubDatabase(databasePath: ":memory:")
            let pref = db.setFavorite(true, for: "self-test-game")
            let sid = db.beginPlaySession(gameID: "self-test-game", launchMode: "self-test")
            db.endPlaySession(sessionID: sid)
            let stats = db.playStats(for: "self-test-game")
            db.setSetting("dark", forKey: "themeMode")
            let themeVal = db.setting(forKey: "themeMode")
            if pref.isFavorite && stats.launchCount == 1 && themeVal == "dark" {
                dbHealthy = true
            } else {
                issues.append("In-memory HubDatabase round-trip verification mismatch.")
            }
            _ = db.setFavorite(false, for: "self-test-game")
            memDB = db
        } catch {
            issues.append("HubDatabase(:memory:) initialization failed: \(error.localizedDescription)")
            memDB = nil
        }

        let scanner = GameLibraryScanner()
        let scanResult = scanner.scan(database: memDB)
        let games = scanResult.games
        let installedCount = games.filter { $0.installState.isInstalled }.count
        let readyCount = games.filter { !$0.installState.isInstalled }.count

        if games.contains(where: { $0.id.hasPrefix("pack") }) {
            issues.append("Unexpected legacy embedded pack cartridge detected in scan output.")
        }

        var seriesCounts: [String: Int] = [:]
        for s in GameSeries.allCases {
            seriesCounts[s.rawValue] = games.filter { $0.belongsTo(series: s) }.count
        }

        let diskOverview = DiskSpaceInspector.measureDiskOverview(for: games)

        let iconCG = MasterAppIconRenderer.renderIconCGImage(size: 128)
        let iconOK = (iconCG.width == 128 && iconCG.height == 128)
        if !iconOK {
            issues.append("MasterAppIconRenderer returned invalid dimensions \(iconCG.width)x\(iconCG.height).")
        }

        let sampleGame = games.first ?? DiscoveredGame(
            id: "sample-arcade",
            title: "Sample Arcade",
            subtitle: "Headless Verification Fixture",
            tagline: "Pure Swift 6 procedural verification target.",
            editorialSummary: "Synthetic fallback game used when workspace has zero game directories.",
            sourceDirectoryPath: HubConstants.defaultGamesRootPath,
            appBundleName: "Sample Arcade.app",
            installState: .sourceOnly(scriptPath: nil)
        )
        let coverCG = EditorialArtworkRenderer.renderArtworkCGImage(for: sampleGame, style: .cardCover)
        let resolvedIcon = EditorialArtworkRenderer.resolveGameIcon(for: sampleGame, size: 128)
        let artOK = (coverCG.width > 0 && coverCG.height > 0 && resolvedIcon.size.width > 0)
        if !artOK {
            issues.append("EditorialArtworkRenderer returned empty image dimensions.")
        }

        let store = HubStoreViewModel(
            database: memDB,
            scanner: scanner,
            enableLiveWatchers: false
        )
        let hostingView = NSHostingView(rootView: OldGamesRootView(store: store))
        hostingView.sizingOptions = []
        hostingView.frame = NSRect(x: 0, y: 0, width: 1380, height: 880)
        hostingView.layoutSubtreeIfNeeded()
        let hostingOK = (hostingView.bounds.width == 1380 && hostingView.bounds.height == 880)
        if !hostingOK {
            issues.append("OldGamesRootView hosting layout bounds mismatch.")
        }

        let allPassed = dbHealthy && iconOK && artOK && hostingOK && issues.isEmpty
        let summary = AppSelfTestSummary(
            status: allPassed ? "ok" : "failed",
            selfTestPassed: allPassed,
            appName: "Old Games",
            bundleIdentifier: HubConstants.bundleIdentifier,
            version: HubConstants.appVersion,
            build: HubConstants.buildNumber,
            databaseHealthy: dbHealthy,
            discoveredGameCount: games.count,
            installedGameCount: installedCount,
            readyToBuildCount: readyCount,
            discoveredGameIDs: games.map(\.id),
            seriesCounts: seriesCounts,
            installedGamesTotalBytes: diskOverview.installedGamesTotalBytes,
            diskAvailableBytes: diskOverview.volumeAvailableBytes,
            iconWidth: iconCG.width,
            iconHeight: iconCG.height,
            artworkWidth: coverCG.width,
            artworkHeight: coverCG.height,
            hostingLayoutVerified: hostingOK,
            issues: issues
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let jsonData = try? encoder.encode(summary),
           let jsonText = String(data: jsonData, encoding: .utf8) {
            print(jsonText)
        } else {
            print("{\"status\":\"\(allPassed ? "ok" : "failed")\",\"selfTestPassed\":\(allPassed)}")
        }

        return allPassed ? 0 : 1
    }
}
