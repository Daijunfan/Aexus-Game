import AppKit
import QuartzCore
import Testing
import OldGamesCore
import OldGamesDiscovery
import OldGamesStorage
@testable import OldGamesUI
@testable import OldGamesApp

@MainActor
@Suite("Native window interaction", .serialized)
struct WindowInteractionTests {
    private func settle(_ window: NSWindow) {
        for _ in 0..<5 {
            window.contentView?.superview?.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            CATransaction.flush()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.012))
        }
    }

    private func find(_ id: String, in view: NSView) -> NSView? {
        if view.identifier?.rawValue == id { return view }
        for child in view.subviews {
            if let match = find(id, in: child) { return match }
        }
        return nil
    }

    private func point(_ id: String, in window: HubWindow, corner: Bool = false) throws -> NSPoint {
        settle(window)
        let frame = try #require(window.contentView?.superview)
        let marker = try #require(find(id, in: window.host), "Missing control: \(id)")
        let rect = marker.convert(marker.bounds, to: nil)
        let safe = window.contentLayoutRect
        try #require(!rect.isEmpty && safe.insetBy(dx: -0.5, dy: -0.5).contains(rect), "\(id) \(rect) outside \(safe)")
        let point = corner ? NSPoint(x: rect.minX + 4, y: rect.midY) : NSPoint(x: rect.midX, y: rect.midY)
        let hit = try #require(frame.hitTest(frame.convert(point, from: nil)), "\(id) missed at \(point)")
        try #require(hit === window.host || hit.isDescendant(of: window.host), "\(id) intercepted by \(type(of: hit))")
        return point
    }

    private func click(_ id: String, in window: HubWindow, corner: Bool = false) throws {
        let p = try point(id, in: window, corner: corner)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(with: type, location: p, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0))
            window.sendEvent(event)
        }
        settle(window)
    }

    @Test("Dispatch real mouse events through the titled frame, including card children and top controls")
    func hitTargetsAndActions() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let db = try HubDatabase(databasePath: dir.appendingPathComponent("test.sqlite").path)
        let store = HubStoreViewModel(database: db, scanner: GameLibraryScanner(gamesRootURL: dir), enableLiveWatchers: false)
        let script = dir.appendingPathComponent("scripts/package_app.sh")
        try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/zsh\nexit 17".write(to: script, atomically: true, encoding: .utf8)
        var game = DiscoveredGame(id: "super-mario", title: "Mario", subtitle: "Fixture", tagline: "Local",
            editorialSummary: "Interaction fixture", sourceDirectoryPath: dir.path, appBundleName: "Fixture.app",
            installState: .sourceOnly(scriptPath: nil))
        game.packageScriptPath = script.path
        store.games = [game]
        let rect = NSRect(x: -20000, y: -20000, width: 1200, height: 880)
        let window = HubWindow(store: store, rect: rect, offscreen: true)
        window.setFrame(rect, display: false)
        window.orderBack(nil)
        window.makeKey()
        defer { window.close() }

        #expect(window.styleMask.contains([.titled, .fullSizeContentView]))
        let safe = window.contentLayoutRect
        #expect(safe.maxY < rect.height)
        for id in ["sidebar.refresh", "sidebar.search", "discover.storage"] { _ = try point(id, in: window) }
        try click("sidebar.全部精品", in: window)
        try #require(store.selectedSidebar == .arcadeLibrary)
        _ = try point("library.refresh", in: window)
        try click("library.grouping", in: window)
        #expect(store.groupingMode == .flatGrid)
        store.setSortOrder(.title)
        #expect(store.sortOrder == .title)
        store.goBack()
        #expect(store.sortOrder == .featured && store.groupingMode == .flatGrid)
        try click("filter.marioSeries", in: window)
        #expect(store.selectedSeriesFilter == .marioSeries)
        try click("filter.all", in: window)
        try click("card.detail.super-mario", in: window)
        try #require(store.selectedGameID == game.id)
        try click("detail.back", in: window)
        try click("card.favorite.super-mario", in: window)
        #expect(store.selectedGameID == nil)
        #expect(try HubDatabase(databasePath: db.databasePath).preference(for: game.id).isFavorite)
        try click("card.action.super-mario", in: window)
        #expect(store.selectedGameID == nil)
        #expect(store.buildLogsByGameID[game.id] != nil)
    }

    @Test("Detail, breadcrumb, back and forward, global search, themes and minimum-size hit regions")
    func detailAndHistory() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let db = try HubDatabase(databasePath: ":memory:")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = HubStoreViewModel(database: db, scanner: GameLibraryScanner(gamesRootURL: dir), enableLiveWatchers: false)
        let game = DiscoveredGame(id: "super-mario", title: "Mario", subtitle: "Fixture", tagline: "",
            editorialSummary: "Fixture", sourceDirectoryPath: dir.path, appBundleName: "Fixture.app", installState: .sourceOnly(scriptPath: nil))
        store.games = [game]
        let rect = NSRect(x: -20000, y: -20000, width: 1040, height: 680)
        let window = HubWindow(store: store, rect: rect, offscreen: true)
        window.setFrame(rect, display: false)
        window.orderBack(nil)
        window.makeKey()
        defer { window.close() }
        let previousMenu = NSApp.mainMenu
        let previousWindowsMenu = NSApp.windowsMenu
        let previousServicesMenu = NSApp.servicesMenu
        defer {
            NSApp.mainMenu = previousMenu
            NSApp.windowsMenu = previousWindowsMenu
            NSApp.servicesMenu = previousServicesMenu
        }
        let delegate = HubApplicationDelegate(store: store, window: window)
        delegate.buildMainMenu()
        func shortcut(_ character: String, _ keyCode: UInt16, modifiers: NSEvent.ModifierFlags = .command) throws {
            let key = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: character, charactersIgnoringModifiers: character, isARepeat: false, keyCode: keyCode))
            let menu = try #require(NSApp.mainMenu)
            try #require(menu.performKeyEquivalent(with: key), "Unhandled shortcut: \(character)")
            settle(window)
        }
        store.navigate(to: .arcadeLibrary)
        store.openGameDetail(game.id)
        for id in ["detail.back", "detail.series", "detail.refresh", "detail.favorite", "detail.finder"] {
            _ = try point(id, in: window)
        }
        try click("detail.favorite", in: window)
        #expect(db.preference(for: game.id).isFavorite)
        try click("detail.series", in: window)
        try #require(store.selectedSidebar == .series(.marioSeries) && store.selectedGameID == nil)
        try shortcut("[", 33)
        try #require(store.selectedGameID == game.id)
        try click("detail.back", in: window, corner: true)
        #expect(store.selectedSidebar == .arcadeLibrary && store.selectedGameID == nil)
        try shortcut("]", 30)
        #expect(store.selectedGameID == game.id)
        store.goForward()
        #expect(store.selectedSidebar == .series(.marioSeries))
        try click("sidebar.收藏夹", in: window)
        try click("sidebar.search", in: window)
        let editor = try #require(window.firstResponder as? NSTextView)
        editor.insertText("M", replacementRange: editor.selectedRange())
        editor.insertText("ario", replacementRange: editor.selectedRange())
        settle(window)
        try #require(store.searchQuery == "Mario")
        #expect(store.filteredGames.map(\.id) == [game.id])
        try click("sidebar.clear", in: window)
        #expect(store.searchQuery.isEmpty && store.selectedSidebar == .favorites)
        store.goBack()
        #expect(store.searchQuery == "Mario")
        store.goBack()
        #expect(store.selectedSidebar == .favorites && store.searchQuery.isEmpty)
        try click("theme.dark", in: window)
        #expect(db.setting(forKey: "themeMode") == "dark")
        try click("theme.light", in: window)
        try click("theme.system", in: window)
        #expect(db.setting(forKey: "themeMode") == "system")
        let prior = store.selectedSidebar
        store.navigate(to: .installed)
        func swipe(_ delta: Int32) throws {
            for (phase, amount) in [(1, Int32(0)), (2, delta), (4, 0)] {
                let cg = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                             wheel1: 0, wheel2: amount, wheel3: 0))
                cg.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(phase))
                cg.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
                let event = try #require(NSEvent(cgEvent: cg))
                window.sendEvent(event)
            }
        }
        try swipe(90)
        #expect(store.selectedSidebar == prior)
        try swipe(-90)
        #expect(store.selectedSidebar == .installed)
        try shortcut(",", 43)
        try #require(store.selectedSidebar == .storageAndSettings)
        _ = try point("storage.refresh", in: window)
        store.openGameDetail(game.id)
        try shortcut("\u{1b}", 53, modifiers: [])
        #expect(store.selectedGameID == nil)
        try shortcut("f", 3)
        #expect(window.firstResponder is NSTextView)
        let beforeRefresh = store.lastScannedAt
        try shortcut("r", 15)
        let deadline = Date().addingTimeInterval(3)
        while store.isRefreshing, Date() < deadline { try await Task.sleep(for: .milliseconds(15)) }
        #expect(store.lastScannedAt > beforeRefresh)
        try shortcut("w", 13)
        #expect(!window.isVisible)
        #expect(delegate.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false))
        #expect(window.isVisible)
        #expect(NSScreen.screens.allSatisfy { !$0.frame.intersects(window.frame) })
    }

    @Test("Live rescan keeps the open sheet, pinned back button, log disclosure and scroll bookmark")
    func refreshAndScroll() async throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let dir = root.appendingPathComponent("fixture")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let manifest = dir.appendingPathComponent("old-game.json")
        let json = #"{"id":"fixture","title":"Fixture","appBundleName":"Fixture.app"}"#
        try json.write(to: manifest, atomically: true, encoding: .utf8)
        let db = try HubDatabase(databasePath: ":memory:")
        let scanner = GameLibraryScanner(gamesRootURL: root, applicationsDirectories: [])
        let store = HubStoreViewModel(database: db, scanner: scanner, enableLiveWatchers: true)
        let game = try #require(store.games.first)
        store.buildLogsByGameID[game.id] = "Compiling fixture"
        store.openGameDetail(game.id)
        let rect = NSRect(x: -20000, y: -20000, width: 1200, height: 800)
        let window = HubWindow(store: store, rect: rect, offscreen: true)
        window.setFrame(rect, display: false)
        window.orderBack(nil)
        defer { window.close() }
        settle(window)
        let logs = try #require(find("detail.logs", in: window.host))
        _ = logs.scrollToVisible(logs.bounds)
        try click("detail.logs", in: window)
        let plate = try #require(find("detail.plate.0", in: window.host))
        _ = plate.scrollToVisible(plate.bounds)
        settle(window)
        let clip = try #require(plate.enclosingScrollView?.contentView)
        let offset = clip.bounds.minY
        try #require(offset > 0)
        let bookmark = store.bookmark
        #expect(abs(bookmark.offset - offset) < 1)
        try click("detail.plate.0", in: window)
        let sheet = try #require(window.attachedSheet)
        let scanned = store.lastScannedAt
        try json.replacingOccurrences(of: "Fixture.app", with: "Revised.app")
            .write(to: manifest, atomically: true, encoding: .utf8)
        let deadline = Date().addingTimeInterval(8)
        while store.games.first?.appBundleName != "Revised.app", Date() < deadline {
            try await Task.sleep(for: .milliseconds(60))
        }
        #expect(store.lastScannedAt > scanned && store.games.first?.appBundleName == "Revised.app")
        #expect(window.attachedSheet === sheet && store.selectedGameID == game.id)
        #expect(store.bookmark === bookmark)
        sheet.cancelOperation(nil)
        if window.attachedSheet != nil {
            let escape = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: sheet.windowNumber,
                context: nil, characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53))
            _ = sheet.performKeyEquivalent(with: escape)
        }
        for _ in 0..<10 where window.attachedSheet != nil { settle(window) }
        #expect(window.attachedSheet == nil)
        try click("detail.back", in: window)
        #expect(store.selectedGameID == nil)
        try click("history.forward", in: window)
        let restored = try #require(find("detail.plate.0", in: window.host)?.enclosingScrollView?.contentView)
        #expect(abs(restored.bounds.minY - offset) < 2)
    }
}
