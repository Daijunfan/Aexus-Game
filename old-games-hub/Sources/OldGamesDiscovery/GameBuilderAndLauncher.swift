import Observation
import Foundation
import AppKit
import OldGamesCore
import OldGamesStorage

// MARK: - Build Progress & Outcome Models

public struct GameBuildUpdate: Sendable, Equatable {
    public var gameID: String
    public var stepDescription: String
    public var progress: Double
    public var latestLine: String

    public init(gameID: String, stepDescription: String, progress: Double, latestLine: String) {
        self.gameID = gameID
        self.stepDescription = stepDescription
        self.progress = progress
        self.latestLine = latestLine
    }
}

public struct GameBuildOutcome: Codable, Sendable, Equatable {
    public var gameID: String
    public var succeeded: Bool
    public var exitCode: Int32
    public var durationSeconds: Double
    public var installedAppPath: String?
    public var logOutput: String

    public init(
        gameID: String,
        succeeded: Bool,
        exitCode: Int32,
        durationSeconds: Double,
        installedAppPath: String?,
        logOutput: String
    ) {
        self.gameID = gameID
        self.succeeded = succeeded
        self.exitCode = exitCode
        self.durationSeconds = durationSeconds
        self.installedAppPath = installedAppPath
        self.logOutput = logOutput
    }
}

// MARK: - Launch Errors

public enum GameLaunchError: Error, LocalizedError, Sendable, Equatable {
    case appNotInstalled(gameID: String, expectedBundleName: String)
    case executableNotFound(appBundlePath: String)
    case workspaceLaunchFailed(gameID: String, underlyingMessage: String)

    public var errorDescription: String? {
        switch self {
        case let .appNotInstalled(gameID, expectedBundleName):
            return "Game '\(gameID)' is not installed yet (expected \(expectedBundleName) in /Applications)."
        case let .executableNotFound(appBundlePath):
            return "Could not locate native executable inside '\(appBundlePath)/Contents/MacOS'."
        case let .workspaceLaunchFailed(gameID, underlyingMessage):
            return "Failed to launch '\(gameID)': \(underlyingMessage)"
        }
    }
}

// MARK: - Background Build Coordinator

public actor GameBuildCoordinator {
    private var activeGameIDs: Set<String> = []

    public init() {}

    public func isBuilding(gameID: String) -> Bool {
        activeGameIDs.contains(gameID)
    }

    /// Executes `<game>/scripts/package_app.sh` asynchronously via `/bin/zsh` without mutating any game source files.
    /// Parses `[k/N]` step markers for smooth progress updates and cleans up temporary `<game>/.build` after successful package install if created during build so game repos stay clean.
    public func buildAndInstall(
        game: DiscoveredGame,
        database: HubDatabase? = nil,
        onProgress: (@Sendable (GameBuildUpdate) -> Void)? = nil
    ) async -> GameBuildOutcome {
        if activeGameIDs.contains(game.id) {
            return GameBuildOutcome(
                gameID: game.id,
                succeeded: false,
                exitCode: -1,
                durationSeconds: 0,
                installedAppPath: game.installedAppPath,
                logOutput: "A build is already running for \(game.title)."
            )
        }

        activeGameIDs.insert(game.id)
        defer { activeGameIDs.remove(game.id) }

        let startedAt = Date()
        let fileManager = FileManager.default
        let sourceDirURL = URL(fileURLWithPath: game.sourceDirectoryPath, isDirectory: true)

        guard let scriptURL = Self.resolvePackageScriptURL(for: game, sourceDirURL: sourceDirURL, fileManager: fileManager) else {
            let finishedAt = Date()
            let message = "No package script found for '\(game.title)' at '\(sourceDirURL.appendingPathComponent("scripts/package_app.sh").path)'."
            database?.recordBuildLog(
                gameID: game.id,
                startedAt: startedAt,
                finishedAt: finishedAt,
                succeeded: false,
                logTail: message
            )
            return GameBuildOutcome(
                gameID: game.id,
                succeeded: false,
                exitCode: 127,
                durationSeconds: max(0, finishedAt.timeIntervalSince(startedAt)),
                installedAppPath: nil,
                logOutput: message
            )
        }

        let dotBuildURL = sourceDirURL.appendingPathComponent(".build", isDirectory: true)
        let distURL = sourceDirURL.appendingPathComponent("dist", isDirectory: true)
        let hadDotBuildBefore = fileManager.fileExists(atPath: dotBuildURL.path)
        let hadDistBefore = fileManager.fileExists(atPath: distURL.path)

        onProgress?(
            GameBuildUpdate(
                gameID: game.id,
                stepDescription: "Starting package build…",
                progress: 0.04,
                latestLine: "/bin/zsh \(scriptURL.path)"
            )
        )

        let execution = await Self.executeZshScript(
            scriptURL: scriptURL,
            workingDirectoryURL: sourceDirURL,
            gameID: game.id,
            onProgress: onProgress
        )

        let finishedAt = Date()
        let elapsed = max(0, finishedAt.timeIntervalSince(startedAt))
        let resolvedInstalledApp = Self.locateInstalledAppPath(
            for: game,
            sourceDirURL: sourceDirURL,
            scriptURL: scriptURL,
            buildOutput: execution.output,
            fileManager: fileManager
        )
        let succeeded = (execution.exitCode == 0)

        if succeeded {
            // Keep sibling game repositories clean if .build or dist was created transiently during packaging
            if !hadDotBuildBefore, fileManager.fileExists(atPath: dotBuildURL.path) {
                try? fileManager.removeItem(at: dotBuildURL)
            }
            if !hadDistBefore, fileManager.fileExists(atPath: distURL.path) {
                try? fileManager.removeItem(at: distURL)
            }
        }

        onProgress?(
            GameBuildUpdate(
                gameID: game.id,
                stepDescription: succeeded ? "Installed & Ready" : "Build Failed (exit \(execution.exitCode))",
                progress: succeeded ? 1.0 : execution.finalProgress,
                latestLine: execution.lastLine.isEmpty
                    ? (succeeded ? "Build succeeded." : "Build failed with exit code \(execution.exitCode).")
                    : execution.lastLine
            )
        )

        if let database {
            let logTail = Self.tailCharacters(of: execution.output, limit: 16_384)
            database.recordBuildLog(
                gameID: game.id,
                startedAt: startedAt,
                finishedAt: finishedAt,
                succeeded: succeeded,
                logTail: logTail
            )
        }

        return GameBuildOutcome(
            gameID: game.id,
            succeeded: succeeded,
            exitCode: execution.exitCode,
            durationSeconds: elapsed,
            installedAppPath: succeeded ? (resolvedInstalledApp ?? game.installedAppPath) : resolvedInstalledApp,
            logOutput: execution.output
        )
    }

    // MARK: - Private Build Helpers

    private static func resolvePackageScriptURL(
        for game: DiscoveredGame,
        sourceDirURL: URL,
        fileManager: FileManager
    ) -> URL? {
        var candidates: [URL] = []
        if let explicit = game.packageScriptPath?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            if explicit.hasPrefix("/") {
                candidates.append(URL(fileURLWithPath: explicit))
            } else {
                candidates.append(sourceDirURL.appendingPathComponent(explicit))
            }
        }
        if case let .sourceOnly(scriptPath) = game.installState,
           let raw = scriptPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !raw.isEmpty {
            if raw.hasPrefix("/") {
                candidates.append(URL(fileURLWithPath: raw))
            } else {
                candidates.append(sourceDirURL.appendingPathComponent(raw))
            }
        }
        candidates.append(sourceDirURL.appendingPathComponent("scripts/package_app.sh"))
        candidates.append(sourceDirURL.appendingPathComponent("package_app.sh"))

        for candidate in candidates {
            let standardized = candidate.standardizedFileURL
            var isDir: ObjCBool = false
            if fileManager.fileExists(atPath: standardized.path, isDirectory: &isDir), !isDir.boolValue {
                return standardized
            }
        }
        return nil
    }

    private static func locateInstalledAppPath(
        for game: DiscoveredGame,
        sourceDirURL: URL,
        scriptURL: URL,
        buildOutput: String,
        fileManager: FileManager
    ) -> String? {
        let bundleName: String
        if game.appBundleName.lowercased().hasSuffix(".app") {
            bundleName = game.appBundleName
        } else if !game.appBundleName.isEmpty {
            bundleName = "\(game.appBundleName).app"
        } else {
            return game.installedAppPath
        }

        let parentDirURL = sourceDirURL.deletingLastPathComponent()
        let grandParentDirURL = parentDirURL.deletingLastPathComponent()
        var candidateURLs: [URL] = [
            URL(fileURLWithPath: HubConstants.applicationsPath, isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
                .appendingPathComponent("Applications", isDirectory: true)
                .appendingPathComponent(bundleName, isDirectory: true)
        ]
        if let existingPath = game.installedAppPath, !existingPath.isEmpty {
            candidateURLs.append(URL(fileURLWithPath: existingPath, isDirectory: true))
        }
        // Support isolated unit/integration test roots where mock package_app.sh installs into temp subdirectories
        candidateURLs.append(contentsOf: [
            sourceDirURL.appendingPathComponent(bundleName, isDirectory: true),
            sourceDirURL.appendingPathComponent("dist", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            sourceDirURL.appendingPathComponent("build", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            sourceDirURL.appendingPathComponent("Applications", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            parentDirURL.appendingPathComponent("Applications", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            parentDirURL.appendingPathComponent("apps", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            parentDirURL.appendingPathComponent(bundleName, isDirectory: true),
            grandParentDirURL.appendingPathComponent("Applications", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true),
            grandParentDirURL.appendingPathComponent("apps", isDirectory: true).appendingPathComponent(bundleName, isDirectory: true)
        ])

        // Also inspect any explicit .app path (including names with spaces) mentioned in the script or build output
        for rawSource in [(try? String(contentsOf: scriptURL, encoding: .utf8)) ?? "", buildOutput] {
            for line in rawSource.split(whereSeparator: \.isNewline) {
                if let range = line.range(of: "/[^\"'\\r\\n]*?\\.app", options: .regularExpression) {
                    let matchedPath = String(line[range])
                    candidateURLs.append(URL(fileURLWithPath: matchedPath, isDirectory: true))
                }
            }
        }

        for url in candidateURLs {
            let standardized = url.standardizedFileURL
            let macOSDir = standardized.appendingPathComponent("Contents/MacOS", isDirectory: true)
            let infoPlist = standardized.appendingPathComponent("Contents/Info.plist")
            var isDir: ObjCBool = false
            if (fileManager.fileExists(atPath: macOSDir.path, isDirectory: &isDir) && isDir.boolValue)
                || fileManager.fileExists(atPath: infoPlist.path) {
                return standardized.path
            }
        }
        return nil
    }

    private static func tailCharacters(of text: String, limit: Int) -> String {
        guard text.count > limit, limit > 0 else { return text }
        let startIndex = text.index(text.endIndex, offsetBy: -limit)
        return String(text[startIndex...])
    }

    fileprivate struct ScriptExecutionSnapshot: Sendable {
        let exitCode: Int32
        let output: String
        let lastLine: String
        let finalProgress: Double
    }

    private static func executeZshScript(
        scriptURL: URL,
        workingDirectoryURL: URL,
        gameID: String,
        onProgress: (@Sendable (GameBuildUpdate) -> Void)?
    ) async -> ScriptExecutionSnapshot {
        await withCheckedContinuation { (continuation: CheckedContinuation<ScriptExecutionSnapshot, Never>) in
            let pipe = Pipe()
            let readHandle = pipe.fileHandleForReading
            let streamState = LockedBuildStreamState(
                gameID: gameID,
                readHandle: readHandle,
                onProgress: onProgress,
                continuation: continuation
            )

            readHandle.readabilityHandler = { [streamState] handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                } else {
                    streamState.appendChunk(chunk)
                }
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = [scriptURL.path]
            process.currentDirectoryURL = workingDirectoryURL
            process.standardOutput = pipe
            process.standardError = pipe
            process.standardInput = FileHandle.nullDevice

            var env = ProcessInfo.processInfo.environment
            let existingPath = env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
            let extraPaths = [
                "\(NSHomeDirectory())/.local/bin",
                "/opt/homebrew/bin",
                "/usr/local/bin",
                "/usr/bin",
                "/bin",
                "/usr/sbin",
                "/sbin"
            ]
            var mergedPathParts: [String] = []
            for p in extraPaths + existingPath.split(separator: ":").map(String.init) where !p.isEmpty {
                if !mergedPathParts.contains(p) {
                    mergedPathParts.append(p)
                }
            }
            env["PATH"] = mergedPathParts.joined(separator: ":")
            env["HOME"] = env["HOME"] ?? NSHomeDirectory()
            env["LANG"] = env["LANG"] ?? "en_US.UTF-8"
            process.environment = env

            process.terminationHandler = { [streamState] proc in
                streamState.finish(exitCode: proc.terminationStatus)
            }

            do {
                try process.run()
            } catch {
                readHandle.readabilityHandler = nil
                streamState.failToLaunch(message: "Failed to execute /bin/zsh \(scriptURL.path): \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - Thread-Safe Build Stream State

private final class LockedBuildStreamState: @unchecked Sendable {
    private let lock = NSLock()
    private let gameID: String
    private let readHandle: FileHandle
    private let onProgress: (@Sendable (GameBuildUpdate) -> Void)?
    private var continuation: CheckedContinuation<GameBuildCoordinator.ScriptExecutionSnapshot, Never>?

    private var collectedData = Data()
    private var partialLine = ""
    private var currentStepDescription = "Starting package build…"
    private var currentProgress: Double = 0.05
    private var outerStepCurrent: Int = 0
    private var outerStepTotal: Int = 6
    private var latestNonEmptyLine = ""

    init(
        gameID: String,
        readHandle: FileHandle,
        onProgress: (@Sendable (GameBuildUpdate) -> Void)?,
        continuation: CheckedContinuation<GameBuildCoordinator.ScriptExecutionSnapshot, Never>
    ) {
        self.gameID = gameID
        self.readHandle = readHandle
        self.onProgress = onProgress
        self.continuation = continuation
    }

    func appendChunk(_ chunk: Data) {
        var updatesToEmit: [GameBuildUpdate] = []

        lock.lock()
        collectedData.append(chunk)
        let text = String(decoding: chunk, as: UTF8.self)
        let combined = partialLine + text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let segments = combined.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if let last = segments.last {
            partialLine = last
            for line in segments.dropLast() {
                if let update = processSingleLineLocked(line) {
                    updatesToEmit.append(update)
                }
            }
        }
        lock.unlock()

        if let onProgress {
            for update in updatesToEmit {
                onProgress(update)
            }
        }
    }

    func finish(exitCode: Int32) {
        readHandle.readabilityHandler = nil
        let remaining = (try? readHandle.readToEnd()) ?? Data()

        var trailingUpdates: [GameBuildUpdate] = []
        let snapshot: GameBuildCoordinator.ScriptExecutionSnapshot
        let cont: CheckedContinuation<GameBuildCoordinator.ScriptExecutionSnapshot, Never>?

        lock.lock()
        if !remaining.isEmpty {
            collectedData.append(remaining)
            let tailText = String(decoding: remaining, as: UTF8.self)
            partialLine += tailText.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        }
        if !partialLine.isEmpty {
            let finalLines = partialLine.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
            partialLine = ""
            for line in finalLines {
                if let update = processSingleLineLocked(line) {
                    trailingUpdates.append(update)
                }
            }
        }
        let fullOutput = String(decoding: collectedData, as: UTF8.self)
        snapshot = GameBuildCoordinator.ScriptExecutionSnapshot(
            exitCode: exitCode,
            output: fullOutput,
            lastLine: latestNonEmptyLine,
            finalProgress: currentProgress
        )
        cont = continuation
        continuation = nil
        lock.unlock()

        if let onProgress {
            for update in trailingUpdates {
                onProgress(update)
            }
        }
        cont?.resume(returning: snapshot)
    }

    func failToLaunch(message: String) {
        let cont: CheckedContinuation<GameBuildCoordinator.ScriptExecutionSnapshot, Never>?
        let snapshot: GameBuildCoordinator.ScriptExecutionSnapshot

        lock.lock()
        snapshot = GameBuildCoordinator.ScriptExecutionSnapshot(
            exitCode: 126,
            output: message,
            lastLine: message,
            finalProgress: currentProgress
        )
        cont = continuation
        continuation = nil
        lock.unlock()

        cont?.resume(returning: snapshot)
    }

    private func processSingleLineLocked(_ rawLine: String) -> GameBuildUpdate? {
        let cleaned = Self.stripANSIEscapes(rawLine).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return nil }
        latestNonEmptyLine = cleaned

        if let marker = Self.parseBracketMarker(cleaned) {
            let isSwiftCompilerSubstep = marker.rest.hasPrefix("Compiling ")
                || marker.rest.hasPrefix("Linking ")
                || marker.rest.hasPrefix("Emitting module ")
                || marker.rest.hasPrefix("Wrapping AST ")

            if isSwiftCompilerSubstep {
                let subRatio = min(1.0, max(0.0, Double(marker.step) / Double(max(1, marker.total))))
                let windowStart: Double
                let windowSpan: Double
                if outerStepCurrent > 0, outerStepTotal > 0 {
                    windowStart = Double(max(0, outerStepCurrent - 1)) / Double(outerStepTotal) + 0.04
                    windowSpan = max(0.08, (1.0 / Double(outerStepTotal)) * 0.92)
                } else {
                    windowStart = 0.25
                    windowSpan = 0.45
                }
                let candidate = min(0.95, windowStart + windowSpan * subRatio)
                currentProgress = max(currentProgress, candidate)
                currentStepDescription = "Compiling Swift 6 (\(marker.step)/\(marker.total))…"
            } else {
                outerStepCurrent = marker.step
                outerStepTotal = max(1, marker.total)
                let baseRatio = (Double(marker.step) - 0.35) / Double(outerStepTotal)
                let candidate = min(0.96, max(0.06, baseRatio))
                currentProgress = max(currentProgress, candidate)
                let label = marker.rest.isEmpty ? "Step \(marker.step) of \(marker.total)" : marker.rest
                currentStepDescription = "[\(marker.step)/\(marker.total)] \(label)"
            }
        } else if cleaned.hasPrefix("Build complete!") {
            currentProgress = max(currentProgress, 0.68)
            currentStepDescription = "Swift release build complete…"
        } else {
            currentProgress = min(0.96, currentProgress + 0.004)
        }

        return GameBuildUpdate(
            gameID: gameID,
            stepDescription: currentStepDescription,
            progress: currentProgress,
            latestLine: cleaned
        )
    }

    private static func parseBracketMarker(_ line: String) -> (step: Int, total: Int, rest: String)? {
        guard line.first == "[",
              let closeBracket = line.firstIndex(of: "]") else {
            return nil
        }
        let inside = line[line.index(after: line.startIndex)..<closeBracket]
        let parts = inside.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2,
              let step = Int(parts[0].trimmingCharacters(in: .whitespaces)),
              let total = Int(parts[1].trimmingCharacters(in: .whitespaces)),
              step >= 0,
              total > 0 else {
            return nil
        }
        let afterClose = line[line.index(after: closeBracket)...]
            .trimmingCharacters(in: .whitespaces)
        return (step, total, afterClose)
    }

    private static func stripANSIEscapes(_ input: String) -> String {
        guard input.contains("\u{001B}") else { return input }
        var output = ""
        output.reserveCapacity(input.count)
        var inEscape = false
        for ch in input {
            if ch == "\u{001B}" {
                inEscape = true
                continue
            }
            if inEscape {
                if ch.isLetter || ch == "~" {
                    inEscape = false
                }
                continue
            }
            output.append(ch)
        }
        return output
    }
}

// MARK: - Game Launch & Live Playtime Coordinator

@MainActor
@Observable
public final class GameLaunchCoordinator {
    public private(set) var runningGameIDs: Set<String> = []
    @ObservationIgnored public var onSessionEnded: ((String) -> Void)?

    private struct ActiveTrackedSession {
        let gameID: String
        let pid: pid_t
        let sessionID: Int64?
        weak var database: HubDatabase?
        let observerToken: NSObjectProtocol
        let watchdogTask: Task<Void, Never>
    }

    @ObservationIgnored private var activeSessionsByGameID: [String: ActiveTrackedSession] = [:]

    @ObservationIgnored private var pendingLaunches: [String: Task<Bool, Error>] = [:]

    public init() {}

    /// Launches an installed game `.app` via `NSWorkspace.shared.openApplication` (or runs `Contents/MacOS/<exec> --self-test` silently when `selfTestOnly == true`).
    /// Tracks `NSRunningApplication` termination to automatically close the play session in `HubDatabase` and fire `onSessionEnded`.
    public func launch(
        game: DiscoveredGame,
        database: HubDatabase? = nil,
        selfTestOnly: Bool = false
    ) async throws -> Bool {
        let fileManager = FileManager.default
        guard let appBundleURL = Self.resolveInstalledAppBundleURL(for: game, fileManager: fileManager) else {
            throw GameLaunchError.appNotInstalled(gameID: game.id, expectedBundleName: game.appBundleName)
        }

        if selfTestOnly {
            guard let executableURL = Self.resolveBundleExecutableURL(appBundleURL: appBundleURL, fileManager: fileManager) else {
                throw GameLaunchError.executableNotFound(appBundlePath: appBundleURL.path)
            }
            let result = await Self.runSilentSelfTestProcess(
                executableURL: executableURL,
                workingDirectoryURL: appBundleURL.deletingLastPathComponent()
            )
            return result.exitCode == 0
        }

        if let pending = pendingLaunches[game.id] { return try await pending.value }
        let task = Task { try await launchTracked(game: game, database: database, appBundleURL: appBundleURL) }
        pendingLaunches[game.id] = task
        defer { pendingLaunches[game.id] = nil }
        return try await task.value
    }

    private func launchTracked(game: DiscoveredGame, database: HubDatabase?, appBundleURL: URL) async throws -> Bool {
        // If we are already tracking a live session for this game and its process is still alive, just bring it forward
        if let existing = activeSessionsByGameID[game.id] {
            if let runningApp = NSRunningApplication(processIdentifier: existing.pid), !runningApp.isTerminated {
                _ = try await Self.openAppReturningPID(at: appBundleURL)
                return true
            } else {
                finalizeSession(forGameID: game.id)
            }
        }

        let launchedPID: pid_t
        do {
            launchedPID = try await Self.openAppReturningPID(at: appBundleURL)
        } catch {
            throw GameLaunchError.workspaceLaunchFailed(
                gameID: game.id,
                underlyingMessage: error.localizedDescription
            )
        }

        let startedAt = Date()
        let sessionID = database?.beginPlaySession(gameID: game.id, launchMode: "gui", startedAt: startedAt)
        runningGameIDs.insert(game.id)

        let gameID = game.id
        let observerToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let terminatedPID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            guard let terminatedPID, terminatedPID == launchedPID else { return }
            Task { @MainActor [weak self] in
                self?.finalizeSession(forGameID: gameID)
            }
        }

        let watchdogTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(1200))
                if Task.isCancelled { break }
                guard let self else { break }
                guard let current = self.activeSessionsByGameID[gameID], current.pid == launchedPID else {
                    break
                }
                if let appRef = NSRunningApplication(processIdentifier: launchedPID), !appRef.isTerminated {
                    continue
                } else {
                    self.finalizeSession(forGameID: gameID)
                    break
                }
            }
        }

        activeSessionsByGameID[game.id] = ActiveTrackedSession(
            gameID: game.id,
            pid: launchedPID,
            sessionID: sessionID,
            database: database,
            observerToken: observerToken,
            watchdogTask: watchdogTask
        )

        // Immediate post-registration check in case a short-lived app exited before observer registration completed
        if let appRef = NSRunningApplication(processIdentifier: launchedPID) {
            if appRef.isTerminated {
                finalizeSession(forGameID: game.id)
            }
        } else if launchedPID <= 0 {
            finalizeSession(forGameID: game.id)
        }

        return true
    }

    // MARK: - Private Session Lifecycle & Bundle Helpers

    private func finalizeSession(forGameID gameID: String) {
        guard let session = activeSessionsByGameID.removeValue(forKey: gameID) else {
            runningGameIDs.remove(gameID)
            return
        }

        NSWorkspace.shared.notificationCenter.removeObserver(session.observerToken)
        session.watchdogTask.cancel()
        runningGameIDs.remove(gameID)

        if let sessionID = session.sessionID {
            session.database?.endPlaySession(sessionID: sessionID, endedAt: Date())
        }
        onSessionEnded?(gameID)
    }

    nonisolated private static func resolveInstalledAppBundleURL(
        for game: DiscoveredGame,
        fileManager: FileManager
    ) -> URL? {
        var candidates: [URL] = []

        if let explicit = game.installedAppPath?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            candidates.append(URL(fileURLWithPath: explicit, isDirectory: true))
        }
        if case let .installed(appPath, _, _) = game.installState, !appPath.isEmpty {
            candidates.append(URL(fileURLWithPath: appPath, isDirectory: true))
        }
        if !game.appBundleName.isEmpty {
            let normalized = game.appBundleName.lowercased().hasSuffix(".app")
                ? game.appBundleName
                : "\(game.appBundleName).app"
            candidates.append(
                URL(fileURLWithPath: HubConstants.applicationsPath, isDirectory: true)
                    .appendingPathComponent(normalized, isDirectory: true)
            )
            candidates.append(
                URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
                    .appendingPathComponent("Applications", isDirectory: true)
                    .appendingPathComponent(normalized, isDirectory: true)
            )
        }

        for candidate in candidates {
            let standardized = candidate.standardizedFileURL
            var isDir: ObjCBool = false
            if fileManager.fileExists(atPath: standardized.path, isDirectory: &isDir), isDir.boolValue {
                return standardized
            }
        }
        return nil
    }

    nonisolated private static func resolveBundleExecutableURL(
        appBundleURL: URL,
        fileManager: FileManager
    ) -> URL? {
        if let bundle = Bundle(url: appBundleURL),
           let execURL = bundle.executableURL,
           fileManager.isExecutableFile(atPath: execURL.path) {
            return execURL
        }

        let plistURL = appBundleURL.appendingPathComponent("Contents/Info.plist")
        if let plistData = try? Data(contentsOf: plistURL),
           let dict = (try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil)) as? [String: Any],
           let execName = dict["CFBundleExecutable"] as? String,
           !execName.isEmpty {
            let candidate = appBundleURL
                .appendingPathComponent("Contents/MacOS", isDirectory: true)
                .appendingPathComponent(execName)
            if fileManager.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }

        let macOSDir = appBundleURL.appendingPathComponent("Contents/MacOS", isDirectory: true)
        if let items = try? fileManager.contentsOfDirectory(at: macOSDir, includingPropertiesForKeys: nil) {
            for item in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                if fileManager.isExecutableFile(atPath: item.path) {
                    return item
                }
            }
        }
        return nil
    }

    nonisolated private static func openAppReturningPID(at appBundleURL: URL) async throws -> pid_t {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<pid_t, Error>) in
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            config.addsToRecentItems = false

            NSWorkspace.shared.openApplication(at: appBundleURL, configuration: config) { runningApp, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let runningApp {
                    continuation.resume(returning: runningApp.processIdentifier)
                } else {
                    continuation.resume(
                        throwing: GameLaunchError.workspaceLaunchFailed(
                            gameID: appBundleURL.deletingPathExtension().lastPathComponent,
                            underlyingMessage: "NSWorkspace returned no running application handle."
                        )
                    )
                }
            }
        }
    }

    nonisolated private static func runSilentSelfTestProcess(
        executableURL: URL,
        workingDirectoryURL: URL
    ) async -> (exitCode: Int32, output: String) {
        await withCheckedContinuation { (continuation: CheckedContinuation<(exitCode: Int32, output: String), Never>) in
            let pipe = Pipe()
            let readHandle = pipe.fileHandleForReading
            let process = Process()
            let box = LockedSelfTestBox(
                process: process,
                readHandle: readHandle,
                continuation: continuation
            )

            readHandle.readabilityHandler = { [box] handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                } else {
                    box.append(chunk)
                }
            }

            process.executableURL = executableURL
            process.arguments = ["--self-test"]
            process.currentDirectoryURL = workingDirectoryURL
            process.standardOutput = pipe
            process.standardError = pipe
            process.standardInput = FileHandle.nullDevice

            process.terminationHandler = { [box] proc in
                box.finish(exitCode: proc.terminationStatus)
            }

            do {
                try process.run()
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 20.0) { [box] in
                    box.terminateIfStillRunning()
                }
            } catch {
                readHandle.readabilityHandler = nil
                box.failToStart(message: error.localizedDescription)
            }
        }
    }
}

// MARK: - Thread-Safe Self-Test Runner Box

private final class LockedSelfTestBox: @unchecked Sendable {
    private let lock = NSLock()
    private let process: Process
    private let readHandle: FileHandle
    private var continuation: CheckedContinuation<(exitCode: Int32, output: String), Never>?
    private var data = Data()

    init(
        process: Process,
        readHandle: FileHandle,
        continuation: CheckedContinuation<(exitCode: Int32, output: String), Never>
    ) {
        self.process = process
        self.readHandle = readHandle
        self.continuation = continuation
    }

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    func finish(exitCode: Int32) {
        readHandle.readabilityHandler = nil
        let remaining = (try? readHandle.readToEnd()) ?? Data()
        let cont: CheckedContinuation<(exitCode: Int32, output: String), Never>?
        let text: String

        lock.lock()
        if !remaining.isEmpty {
            data.append(remaining)
        }
        text = String(decoding: data, as: UTF8.self)
        cont = continuation
        continuation = nil
        lock.unlock()

        cont?.resume(returning: (exitCode, text))
    }

    func terminateIfStillRunning() {
        lock.lock()
        let isPending = (continuation != nil)
        lock.unlock()
        if isPending, process.isRunning {
            process.terminate()
        }
    }

    func failToStart(message: String) {
        let cont: CheckedContinuation<(exitCode: Int32, output: String), Never>?
        lock.lock()
        cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume(returning: (126, message))
    }
}
