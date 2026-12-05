import Foundation
import CoreServices
import OldGamesArcade
import OldGamesCore
import OldGamesStorage

// MARK: - Scan Result Model (T03 Contract)

public struct GameScanResult: Codable, Sendable, Equatable {
    public var gamesRootPath: String
    public var scannedAt: Date
    public var games: [DiscoveredGame]
    public var validationReports: [SpecValidationReport]

    public init(
        gamesRootPath: String,
        scannedAt: Date,
        games: [DiscoveredGame],
        validationReports: [SpecValidationReport]
    ) {
        self.gamesRootPath = gamesRootPath
        self.scannedAt = scannedAt
        self.games = games
        self.validationReports = validationReports
    }
}

// MARK: - Deterministic Game Library Scanner

public final class GameLibraryScanner: Sendable {
    public let gamesRootURL: URL
    public let applicationsDirectories: [URL]
    public let cliBinDirectory: URL

    private static let excludedDirectoryNames: Set<String> = [
        HubConstants.hubDirectoryName.lowercased(),
        "build",
        "dist",
        "deriveddata",
        "node_modules",
        "target",
        "tmp",
        "temp",
        "scripts",
        "assets",
        "docs"
    ]

    public init(
        gamesRootURL: URL = URL(fileURLWithPath: HubConstants.defaultGamesRootPath),
        applicationsDirectories: [URL] = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications")
        ],
        cliBinDirectory: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/bin")
    ) {
        self.gamesRootURL = gamesRootURL.standardizedFileURL
        self.applicationsDirectories = applicationsDirectories.map(\.standardizedFileURL)
        self.cliBinDirectory = cliBinDirectory.standardizedFileURL
    }

    /// Scans `gamesRootURL` subdirectories (excluding `old-games-hub`, hidden dirs, `Discussion*`),
    /// merges `HubDatabase` favorites/playStats and `ExternalGameStatsReader` summaries,
    /// and sorts deterministically (featured classics first, then alphabetical).
    public func scan(database: HubDatabase? = nil) -> GameScanResult {
        let now = Date()
        let fm = FileManager.default

        var rootIsDir: ObjCBool = false
        guard fm.fileExists(atPath: gamesRootURL.path, isDirectory: &rootIsDir), rootIsDir.boolValue else {
            return GameScanResult(
                gamesRootPath: gamesRootURL.path,
                scannedAt: now,
                games: gamesRootURL.standardizedFileURL.path == HubConstants.defaultGamesRootPath ? EmbeddedDiscovery.games : [],
                validationReports: []
            )
        }

        let childURLs = (try? fm.contentsOfDirectory(
            at: gamesRootURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let candidateDirs = childURLs
            .map(\.standardizedFileURL)
            .filter { Self.isEligibleCandidateSubdirectory($0, fileManager: fm) }
            .sorted { lhs, rhs in
                let cmp = lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                return lhs.path < rhs.path
            }

        let preferencesByGameID = database?.allPreferences() ?? [:]
        let playStatsByGameID = database?.allPlayStats() ?? [:]

        var discoveredByID: [String: DiscoveredGame] = [:]
        var reportsByGameID: [String: SpecValidationReport] = [:]
        var extraInvalidReports: [SpecValidationReport] = []

        for dirURL in candidateDirs {
            if var game = GameDirectoryInspector.inspectGameDirectory(
                at: dirURL,
                applicationsDirectories: applicationsDirectories,
                cliBinDirectory: cliBinDirectory
            ) {
                if let pref = preferencesByGameID[game.id] {
                    game.isFavorite = pref.isFavorite
                } else if let database {
                    game.isFavorite = database.preference(for: game.id).isFavorite
                }

                if let stats = playStatsByGameID[game.id] {
                    game.totalPlaySeconds = max(0, stats.totalSeconds)
                    game.launchCount = max(0, stats.launchCount)
                    game.lastPlayedAt = stats.lastPlayedAt
                }

                if let externalSummary = ExternalGameStatsReader.readSummary(for: game) {
                    game.externalStats = externalSummary
                }

                let report = GameDirectoryInspector.validateDirectory(at: dirURL)

                if let existing = discoveredByID[game.id] {
                    if Self.shouldPreferCandidate(game, over: existing) {
                        discoveredByID[game.id] = game
                        reportsByGameID[game.id] = report
                    }
                } else {
                    discoveredByID[game.id] = game
                    reportsByGameID[game.id] = report
                }
            } else {
                // Surface validation diagnostics if a folder attempted to provide old-game.json
                let manifestPath = dirURL.appendingPathComponent("old-game.json").path
                if fm.fileExists(atPath: manifestPath) {
                    extraInvalidReports.append(GameDirectoryInspector.validateDirectory(at: dirURL))
                }
            }
        }

        if gamesRootURL.standardizedFileURL.path == HubConstants.defaultGamesRootPath {
            for var game in EmbeddedDiscovery.games {
                game.isFavorite = preferencesByGameID[game.id]?.isFavorite ?? false
                if let stats = playStatsByGameID[game.id] {
                    game.totalPlaySeconds = max(0,stats.totalSeconds); game.launchCount = max(0,stats.launchCount)
                    game.lastPlayedAt = stats.lastPlayedAt
                }
                discoveredByID[game.id] = game
                reportsByGameID[game.id] = SpecValidationReport(gameID:game.id,directoryPath:game.sourceDirectoryPath,tier:"embedded-cartridge",isValidGameDirectory:true,issues:[])
            }
        }

        let sortedGames = discoveredByID.values.sorted { lhs, rhs in
            Self.compareGamesDeterministically(lhs, rhs, preferencesByGameID: preferencesByGameID)
        }

        var orderedReports: [SpecValidationReport] = []
        orderedReports.reserveCapacity(sortedGames.count + extraInvalidReports.count)
        for game in sortedGames {
            if let report = reportsByGameID[game.id] {
                orderedReports.append(report)
            }
        }
        extraInvalidReports.sort { lhs, rhs in
            if lhs.gameID != rhs.gameID {
                return lhs.gameID < rhs.gameID
            }
            return lhs.directoryPath < rhs.directoryPath
        }
        orderedReports.append(contentsOf: extraInvalidReports)

        return GameScanResult(
            gamesRootPath: gamesRootURL.path,
            scannedAt: now,
            games: sortedGames,
            validationReports: orderedReports
        )
    }

    // MARK: - Filtering & Deterministic Ordering Helpers

    private static func isEligibleCandidateSubdirectory(_ url: URL, fileManager: FileManager) -> Bool {
        let name = url.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.hasPrefix(".") else {
            return false
        }

        let lowered = name.lowercased()
        if excludedDirectoryNames.contains(lowered) {
            return false
        }
        if lowered.hasPrefix("discussion") {
            return false
        }

        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        return true
    }

    private static func shouldPreferCandidate(_ candidate: DiscoveredGame, over existing: DiscoveredGame) -> Bool {
        if candidate.installState.isInstalled != existing.installState.isInstalled {
            return candidate.installState.isInstalled && !existing.installState.isInstalled
        }
        return candidate.sourceDirectoryPath < existing.sourceDirectoryPath
    }

    private static func curatedClassicRank(for gameID: String) -> Int {
        switch gameID.lowercased() {
        case "super-mario", "supermariobros":
            return 0
        case "fireboy-watergirl", "fireboyandwatergirl":
            return 1
        default:
            return 100
        }
    }

    private static func compareGamesDeterministically(
        _ lhs: DiscoveredGame,
        _ rhs: DiscoveredGame,
        preferencesByGameID: [String: GameUserPreference]
    ) -> Bool {
        let lhsPin = preferencesByGameID[lhs.id]?.pinnedOrder
        let rhsPin = preferencesByGameID[rhs.id]?.pinnedOrder
        switch (lhsPin, rhsPin) {
        case let (l?, r?) where l != r:
            return l < r
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        default:
            break
        }

        if lhs.isFeaturedHero != rhs.isFeaturedHero {
            return lhs.isFeaturedHero && !rhs.isFeaturedHero
        }

        let lhsClassicRank = curatedClassicRank(for: lhs.id)
        let rhsClassicRank = curatedClassicRank(for: rhs.id)
        if lhsClassicRank != rhsClassicRank {
            return lhsClassicRank < rhsClassicRank
        }

        let titleCmp = lhs.title.localizedStandardCompare(rhs.title)
        if titleCmp != .orderedSame {
            return titleCmp == .orderedAscending
        }

        return lhs.id < rhs.id
    }
}

// MARK: - Native CoreServices FSEvents Directory Watcher

private final class FSEventsCallbackBox: @unchecked Sendable {
    private let lock = NSLock()
    private let debounceInterval: TimeInterval
    private let callbackQueue: DispatchQueue
    private let onChange: @Sendable () -> Void
    private var isCancelled: Bool = false
    private var pendingWorkItem: DispatchWorkItem?

    init(
        debounceInterval: TimeInterval,
        callbackQueue: DispatchQueue,
        onChange: @escaping @Sendable () -> Void
    ) {
        self.debounceInterval = max(0.02, debounceInterval)
        self.callbackQueue = callbackQueue
        self.onChange = onChange
    }

    func scheduleDebouncedTrigger() {
        lock.lock()
        guard !isCancelled else {
            lock.unlock()
            return
        }

        pendingWorkItem?.cancel()
        let handler = onChange
        let item = DispatchWorkItem { [weak self] in
            guard let self, self.isActive() else { return }
            handler()
        }
        pendingWorkItem = item
        let delay = debounceInterval
        let queue = callbackQueue
        lock.unlock()

        queue.asyncAfter(deadline: .now() + delay, execute: item)
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let existing = pendingWorkItem
        pendingWorkItem = nil
        lock.unlock()

        existing?.cancel()
    }

    private func isActive() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return !isCancelled
    }
}

public final class FSEventsDirectoryWatcher: @unchecked Sendable {
    private let watchedPaths: [String]
    private let debounceInterval: TimeInterval
    private let onChange: @Sendable () -> Void

    private let stateLock = NSLock()
    private let streamQueue = DispatchQueue(
        label: "com.oldgames.hub.fsevents.stream",
        qos: .utility
    )
    private let debounceQueue = DispatchQueue(
        label: "com.oldgames.hub.fsevents.debounce",
        qos: .utility
    )

    private var streamRef: FSEventStreamRef?
    private var activeCallbackBox: FSEventsCallbackBox?

    public init(
        paths: [String],
        debounceInterval: TimeInterval = 0.35,
        onChange: @escaping @Sendable () -> Void
    ) {
        var uniquePaths: [String] = []
        var seen = Set<String>()
        for raw in paths {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let expanded = URL(fileURLWithPath: (trimmed as NSString).expandingTildeInPath).standardizedFileURL.path
            if !expanded.isEmpty, seen.insert(expanded).inserted {
                uniquePaths.append(expanded)
            }
        }
        self.watchedPaths = uniquePaths
        self.debounceInterval = max(0.02, debounceInterval)
        self.onChange = onChange
    }

    deinit {
        stop()
    }

    public var isRunning: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return streamRef != nil
    }

    public func start() {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard streamRef == nil else {
            return
        }

        let existingPaths = watchedPaths.filter { path in
            FileManager.default.fileExists(atPath: path)
        }
        let targetPaths = existingPaths.isEmpty ? watchedPaths : existingPaths
        guard !targetPaths.isEmpty else {
            return
        }

        let box = FSEventsCallbackBox(
            debounceInterval: debounceInterval,
            callbackQueue: debounceQueue,
            onChange: onChange
        )

        let cfPaths = targetPaths as CFArray
        let streamLatency: CFTimeInterval = min(0.15, max(0.03, debounceInterval * 0.4))
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagNoDefer
            | kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagWatchRoot
        )

        let createdStream: FSEventStreamRef? = withExtendedLifetime(box) {
            var context = FSEventStreamContext(
                version: 0,
                info: Unmanaged.passUnretained(box).toOpaque(),
                retain: { rawInfo in
                    guard let rawInfo else { return nil }
                    let retained = Unmanaged<FSEventsCallbackBox>.fromOpaque(rawInfo).retain()
                    return UnsafeRawPointer(retained.toOpaque())
                },
                release: { rawInfo in
                    guard let rawInfo else { return }
                    Unmanaged<FSEventsCallbackBox>.fromOpaque(rawInfo).release()
                },
                copyDescription: nil
            )

            return FSEventStreamCreate(
                kCFAllocatorDefault,
                { (_, clientCallBackInfo, numEvents, eventPaths, eventFlags, _) in
                    guard let clientCallBackInfo else { return }
                    let callbackBox = Unmanaged<FSEventsCallbackBox>.fromOpaque(clientCallBackInfo).takeUnretainedValue()

                    if numEvents <= 0 {
                        callbackBox.scheduleDebouncedTrigger()
                        return
                    }

                    let cStringArray = eventPaths.assumingMemoryBound(to: UnsafePointer<CChar>?.self)
                    var hasRelevantEvent = false

                    for index in 0..<numEvents {
                        let eventFlag = eventFlags[index]
                        let rootChangedMask = FSEventStreamEventFlags(
                            kFSEventStreamEventFlagRootChanged
                            | kFSEventStreamEventFlagMustScanSubDirs
                            | kFSEventStreamEventFlagMount
                            | kFSEventStreamEventFlagUnmount
                        )
                        if (eventFlag & rootChangedMask) != 0 {
                            hasRelevantEvent = true
                            break
                        }

                        guard let cStr = cStringArray[index] else {
                            hasRelevantEvent = true
                            break
                        }
                        let path = String(cString: cStr)
                        if FSEventsDirectoryWatcher.isRelevantEventPath(path) {
                            hasRelevantEvent = true
                            break
                        }
                    }

                    if hasRelevantEvent {
                        callbackBox.scheduleDebouncedTrigger()
                    }
                },
                &context,
                cfPaths,
                FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                streamLatency,
                flags
            )
        }

        guard let createdStream else {
            box.cancel()
            return
        }

        FSEventStreamSetDispatchQueue(createdStream, streamQueue)
        guard FSEventStreamStart(createdStream) else {
            box.cancel()
            FSEventStreamInvalidate(createdStream)
            FSEventStreamRelease(createdStream)
            return
        }

        self.activeCallbackBox = box
        self.streamRef = createdStream
    }

    public func stop() {
        stateLock.lock()
        let currentStream = streamRef
        let currentBox = activeCallbackBox
        streamRef = nil
        activeCallbackBox = nil
        stateLock.unlock()

        currentBox?.cancel()

        if let currentStream {
            FSEventStreamStop(currentStream)
            FSEventStreamInvalidate(currentStream)
            FSEventStreamRelease(currentStream)
        }
    }

    fileprivate static func isRelevantEventPath(_ rawPath: String) -> Bool {
        guard !rawPath.isEmpty else { return false }
        let normalized = rawPath.replacingOccurrences(of: "\\", with: "/")
        let lowered = normalized.lowercased()

        // Ignore Finder metadata & Git / SwiftPM scratch churn
        if lowered.hasSuffix("/.ds_store") || lowered.contains("/.git/") || lowered.hasSuffix("/.git") {
            return false
        }
        if lowered.contains("/.build/") || lowered.hasSuffix("/.build") {
            return false
        }

        // Ignore self-noise inside old-games-hub itself or Old Games.app itself
        let hubMarker = "/\(HubConstants.hubDirectoryName.lowercased())/"
        let hubSuffix = "/\(HubConstants.hubDirectoryName.lowercased())"
        if lowered.contains(hubMarker) || lowered.hasSuffix(hubSuffix) {
            return false
        }

        let hubBundleLower = "/\(HubConstants.appBundleName.lowercased())/"
        let hubBundleSuffix = "/\(HubConstants.appBundleName.lowercased())"
        if lowered.contains(hubBundleLower) || lowered.hasSuffix(hubBundleSuffix) {
            return false
        }

        // Ignore multi-agent Discussion coordination folders
        if lowered.contains("/discussion/") || lowered.hasSuffix("/discussion") {
            return false
        }

        return true
    }
}
