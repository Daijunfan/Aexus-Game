import Foundation
import SQLite3
import OldGamesCore

public enum HubDatabaseError: Error, LocalizedError, Sendable, Equatable {
    case openFailed(path: String, code: Int32, message: String)
    case schemaMigrationFailed(code: Int32, message: String)
    case statementFailed(context: String, code: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case let .openFailed(path, code, message):
            return "Failed to open OldGamesHub SQLite database at '\(path)' (code \(code)): \(message)"
        case let .schemaMigrationFailed(code, message):
            return "Failed to migrate OldGamesHub SQLite schema (code \(code)): \(message)"
        case let .statementFailed(context, code, message):
            return "SQLite statement error in \(context) (code \(code)): \(message)"
        }
    }
}

public final class HubDatabase: @unchecked Sendable {
    public let databasePath: String

    private var db: OpaquePointer?
    private let lock = NSLock()

    private static var sqliteTransient: sqlite3_destructor_type {
        unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }

    public static func defaultDatabasePath() -> String {
        let baseSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        return baseSupport
            .appendingPathComponent("OldGamesHub", isDirectory: true)
            .appendingPathComponent("hub.sqlite3", isDirectory: false)
            .path
    }

    /// Automatically creates parent directory with intermediate directories, opens SQLite3 in WAL mode, and runs idempotent schema migrations.
    /// Pass ":memory:" or a custom temp file path for isolated unit tests / snapshots.
    public init(databasePath: String? = nil) throws {
        let resolvedPath: String
        if let raw = databasePath?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            if raw == ":memory:" || raw.hasPrefix("file::memory:") {
                resolvedPath = raw
            } else {
                let expanded = (raw as NSString).expandingTildeInPath
                resolvedPath = expanded
                let parentURL = URL(fileURLWithPath: expanded).deletingLastPathComponent()
                try FileManager.default.createDirectory(at: parentURL, withIntermediateDirectories: true)
            }
        } else {
            let defPath = Self.defaultDatabasePath()
            resolvedPath = defPath
            let parentURL = URL(fileURLWithPath: defPath).deletingLastPathComponent()
            try FileManager.default.createDirectory(at: parentURL, withIntermediateDirectories: true)
        }

        self.databasePath = resolvedPath

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let openRC = sqlite3_open_v2(resolvedPath, &handle, flags, nil)
        guard openRC == SQLITE_OK, let validHandle = handle else {
            let msg = handle.flatMap { sqlite3_errmsg($0).map { String(cString: $0) } } ?? "Unable to allocate SQLite handle"
            if let handle {
                sqlite3_close_v2(handle)
            }
            throw HubDatabaseError.openFailed(path: resolvedPath, code: openRC, message: msg)
        }

        self.db = validHandle

        do {
            try initializeWALAndSchemaUnlocked(handle: validHandle)
        } catch {
            sqlite3_close_v2(validHandle)
            self.db = nil
            throw error
        }
    }

    deinit {
        lock.lock()
        if let handle = db {
            sqlite3_close_v2(handle)
            db = nil
        }
        lock.unlock()
    }

    // MARK: - Preferences & Favorites

    public func preference(for gameID: String) -> GameUserPreference {
        lock.lock()
        defer { lock.unlock() }
        return preferenceUnlocked(for: gameID)
    }

    public func allPreferences() -> [String: GameUserPreference] {
        lock.lock()
        defer { lock.unlock() }

        guard let db else { return [:] }
        let sql = """
        SELECT game_id, is_favorite, pinned_order, updated_at
        FROM game_preferences;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return [:]
        }
        defer { sqlite3_finalize(stmt) }

        var result: [String: GameUserPreference] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            let pref = parsePreferenceRow(stmt)
            if !pref.gameID.isEmpty {
                result[pref.gameID] = pref
            }
        }
        return result
    }

    @discardableResult
    public func setFavorite(_ isFavorite: Bool, for gameID: String) -> GameUserPreference {
        lock.lock()
        defer { lock.unlock() }
        return setFavoriteUnlocked(isFavorite, for: gameID)
    }

    @discardableResult
    public func toggleFavorite(for gameID: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let id = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !id.isEmpty else { return false }
        let sql = """
        INSERT INTO game_preferences (game_id, is_favorite, updated_at) VALUES (?1, 1, ?2)
        ON CONFLICT(game_id) DO UPDATE SET is_favorite = 1 - is_favorite, updated_at = excluded.updated_at
        RETURNING is_favorite;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return preferenceUnlocked(for: id).isFavorite }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, value: id)
        sqlite3_bind_double(stmt, 2, Date().timeIntervalSince1970)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return preferenceUnlocked(for: id).isFavorite }
        return sqlite3_column_int(stmt, 0) != 0
    }

    @discardableResult
    public func setPinnedOrder(_ pinnedOrder: Int?, for gameID: String) -> GameUserPreference {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()
        guard let db, !cleanID.isEmpty else {
            return GameUserPreference(gameID: cleanID, isFavorite: false, pinnedOrder: pinnedOrder, updatedAt: now)
        }

        let currentFav = preferenceUnlocked(for: cleanID).isFavorite
        let sql = """
        INSERT INTO game_preferences (game_id, is_favorite, pinned_order, updated_at)
        VALUES (?1, ?2, ?3, ?4)
        ON CONFLICT(game_id) DO UPDATE SET
            pinned_order = excluded.pinned_order,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, index: 1, value: cleanID)
            sqlite3_bind_int64(stmt, 2, currentFav ? 1 : 0)
            if let pinnedOrder {
                sqlite3_bind_int64(stmt, 3, Int64(pinnedOrder))
            } else {
                sqlite3_bind_null(stmt, 3)
            }
            sqlite3_bind_double(stmt, 4, now.timeIntervalSince1970)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        return preferenceUnlocked(for: cleanID)
    }

    // MARK: - Playtime & Sessions

    @discardableResult
    public func beginPlaySession(gameID: String, launchMode: String = "gui", startedAt: Date = Date()) -> Int64 {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else { return 0 }

        let cleanMode = launchMode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gui" : launchMode
        let sql = """
        INSERT INTO play_sessions (game_id, started_at, ended_at, duration_seconds, launch_mode)
        VALUES (?1, ?2, NULL, 0, ?3);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return 0
        }
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, index: 1, value: cleanID)
        sqlite3_bind_double(stmt, 2, startedAt.timeIntervalSince1970)
        bindText(stmt, index: 3, value: cleanMode)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            return 0
        }
        return sqlite3_last_insert_rowid(db)
    }

    public func endPlaySession(sessionID: Int64, endedAt: Date = Date()) {
        guard sessionID > 0 else { return }
        lock.lock()
        defer { lock.unlock() }

        guard let db else { return }

        var startedEpoch: Double?
        let selectSQL = "SELECT started_at FROM play_sessions WHERE id = ?1 LIMIT 1;"
        var selectStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, selectSQL, -1, &selectStmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(selectStmt, 1, sessionID)
            if sqlite3_step(selectStmt) == SQLITE_ROW {
                startedEpoch = sqlite3_column_double(selectStmt, 0)
            }
            sqlite3_finalize(selectStmt)
        }

        guard let startedEpoch else { return }
        let endEpoch = max(startedEpoch, endedAt.timeIntervalSince1970)
        let durationSeconds = max(0, Int((endEpoch - startedEpoch).rounded()))

        let updateSQL = """
        UPDATE play_sessions
        SET ended_at = ?1, duration_seconds = ?2
        WHERE id = ?3;
        """
        var updateStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, updateSQL, -1, &updateStmt, nil) == SQLITE_OK {
            sqlite3_bind_double(updateStmt, 1, endEpoch)
            sqlite3_bind_int64(updateStmt, 2, Int64(durationSeconds))
            sqlite3_bind_int64(updateStmt, 3, sessionID)
            _ = sqlite3_step(updateStmt)
            sqlite3_finalize(updateStmt)
        }
    }

    public func recordCompletedPlaySession(
        gameID: String,
        startedAt: Date,
        durationSeconds: Int,
        launchMode: String = "gui"
    ) {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else { return }

        let cleanDuration = max(0, durationSeconds)
        let startEpoch = startedAt.timeIntervalSince1970
        let endEpoch = startEpoch + Double(cleanDuration)
        let cleanMode = launchMode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gui" : launchMode

        let sql = """
        INSERT INTO play_sessions (game_id, started_at, ended_at, duration_seconds, launch_mode)
        VALUES (?1, ?2, ?3, ?4, ?5);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, index: 1, value: cleanID)
        sqlite3_bind_double(stmt, 2, startEpoch)
        sqlite3_bind_double(stmt, 3, endEpoch)
        sqlite3_bind_int64(stmt, 4, Int64(cleanDuration))
        bindText(stmt, index: 5, value: cleanMode)
        _ = sqlite3_step(stmt)
    }

    public func playStats(for gameID: String) -> (totalSeconds: Int, launchCount: Int, lastPlayedAt: Date?) {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else {
            return (0, 0, nil)
        }

        let sql = """
        SELECT
            COALESCE(SUM(CASE WHEN duration_seconds > 0 THEN duration_seconds ELSE 0 END), 0),
            COUNT(*),
            MAX(COALESCE(ended_at, started_at))
        FROM play_sessions
        WHERE game_id = ?1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return (0, 0, nil)
        }
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, index: 1, value: cleanID)
        guard sqlite3_step(stmt) == SQLITE_ROW else {
            return (0, 0, nil)
        }

        let totalSeconds = max(0, Int(sqlite3_column_int64(stmt, 0)))
        let launchCount = max(0, Int(sqlite3_column_int64(stmt, 1)))
        let lastPlayed: Date?
        if launchCount > 0 && sqlite3_column_type(stmt, 2) != SQLITE_NULL {
            lastPlayed = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 2))
        } else {
            lastPlayed = nil
        }
        return (totalSeconds, launchCount, lastPlayed)
    }

    public func allPlayStats() -> [String: (totalSeconds: Int, launchCount: Int, lastPlayedAt: Date?)] {
        lock.lock()
        defer { lock.unlock() }

        guard let db else { return [:] }
        let sql = """
        SELECT
            game_id,
            COALESCE(SUM(CASE WHEN duration_seconds > 0 THEN duration_seconds ELSE 0 END), 0),
            COUNT(*),
            MAX(COALESCE(ended_at, started_at))
        FROM play_sessions
        GROUP BY game_id;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return [:]
        }
        defer { sqlite3_finalize(stmt) }

        var map: [String: (totalSeconds: Int, launchCount: Int, lastPlayedAt: Date?)] = [:]
        while sqlite3_step(stmt) == SQLITE_ROW {
            let gid = columnText(stmt, index: 0)
            guard !gid.isEmpty else { continue }
            let totalSeconds = max(0, Int(sqlite3_column_int64(stmt, 1)))
            let launchCount = max(0, Int(sqlite3_column_int64(stmt, 2)))
            let lastPlayed: Date?
            if launchCount > 0 && sqlite3_column_type(stmt, 3) != SQLITE_NULL {
                lastPlayed = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 3))
            } else {
                lastPlayed = nil
            }
            map[gid] = (totalSeconds, launchCount, lastPlayed)
        }
        return map
    }

    public func recentSessions(limit: Int = 20) -> [PlaySessionRecord] {
        lock.lock()
        defer { lock.unlock() }

        guard let db else { return [] }
        let clampedLimit = max(1, min(500, limit))
        let sql = """
        SELECT id, game_id, started_at, ended_at, duration_seconds, launch_mode
        FROM play_sessions
        ORDER BY started_at DESC, id DESC
        LIMIT ?1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return []
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(clampedLimit))

        var sessions: [PlaySessionRecord] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let id = sqlite3_column_int64(stmt, 0)
            let gameID = columnText(stmt, index: 1)
            let startedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 2))
            let endedAt: Date?
            if sqlite3_column_type(stmt, 3) == SQLITE_NULL {
                endedAt = nil
            } else {
                endedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 3))
            }
            let durationSeconds = max(0, Int(sqlite3_column_int64(stmt, 4)))
            let launchMode = columnText(stmt, index: 5)
            sessions.append(
                PlaySessionRecord(
                    id: id,
                    gameID: gameID,
                    startedAt: startedAt,
                    endedAt: endedAt,
                    durationSeconds: durationSeconds,
                    launchMode: launchMode.isEmpty ? "gui" : launchMode
                )
            )
        }
        return sessions
    }

    // MARK: - Build Logs

    @discardableResult
    public func recordBuildLog(
        gameID: String,
        startedAt: Date,
        finishedAt: Date,
        succeeded: Bool,
        logTail: String
    ) -> Int64 {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else { return 0 }

        let maxTailCharacters = 65_536
        let boundedTail: String
        if logTail.count > maxTailCharacters {
            boundedTail = String(logTail.suffix(maxTailCharacters))
        } else {
            boundedTail = logTail
        }

        let sql = """
        INSERT INTO build_logs (game_id, started_at, finished_at, succeeded, log_tail)
        VALUES (?1, ?2, ?3, ?4, ?5);
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return 0
        }
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, index: 1, value: cleanID)
        sqlite3_bind_double(stmt, 2, startedAt.timeIntervalSince1970)
        sqlite3_bind_double(stmt, 3, max(startedAt.timeIntervalSince1970, finishedAt.timeIntervalSince1970))
        sqlite3_bind_int64(stmt, 4, succeeded ? 1 : 0)
        bindText(stmt, index: 5, value: boundedTail)

        guard sqlite3_step(stmt) == SQLITE_DONE else {
            return 0
        }
        return sqlite3_last_insert_rowid(db)
    }

    public func latestBuildLog(for gameID: String) -> BuildLogRecord? {
        lock.lock()
        defer { lock.unlock() }

        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else { return nil }

        let sql = """
        SELECT id, game_id, started_at, finished_at, succeeded, log_tail
        FROM build_logs
        WHERE game_id = ?1
        ORDER BY started_at DESC, id DESC
        LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, value: cleanID)

        guard sqlite3_step(stmt) == SQLITE_ROW else {
            return nil
        }

        let id = sqlite3_column_int64(stmt, 0)
        let gid = columnText(stmt, index: 1)
        let startedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 2))
        let finishedAt: Date?
        if sqlite3_column_type(stmt, 3) == SQLITE_NULL {
            finishedAt = nil
        } else {
            finishedAt = Date(timeIntervalSince1970: sqlite3_column_double(stmt, 3))
        }
        let succeeded = sqlite3_column_int64(stmt, 4) != 0
        let logTail = columnText(stmt, index: 5)

        return BuildLogRecord(
            id: id,
            gameID: gid,
            startedAt: startedAt,
            finishedAt: finishedAt,
            succeeded: succeeded,
            logTail: logTail
        )
    }

    // MARK: - Hub Settings (e.g. themeMode)

    public func setting(forKey key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }

        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanKey.isEmpty else { return nil }

        let sql = "SELECT value FROM hub_settings WHERE key = ?1 LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, value: cleanKey)

        guard sqlite3_step(stmt) == SQLITE_ROW else {
            return nil
        }
        if sqlite3_column_type(stmt, 0) == SQLITE_NULL {
            return nil
        }
        return columnText(stmt, index: 0)
    }

    public func purgeLegacyCartridgeArtifacts() {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return }
        let cleanupSQL = """
        DELETE FROM play_sessions WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM game_preferences WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM build_logs WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM hub_settings WHERE key LIKE 'arcade.%';
        """
        _ = sqlite3_exec(db, cleanupSQL, nil, nil, nil)
    }

    public func setSetting(_ value: String?, forKey key: String) {
        lock.lock()
        defer { lock.unlock() }

        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanKey.isEmpty else { return }

        if let value {
            let sql = """
            INSERT INTO hub_settings (key, value, updated_at)
            VALUES (?1, ?2, ?3)
            ON CONFLICT(key) DO UPDATE SET
                value = excluded.value,
                updated_at = excluded.updated_at;
            """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, index: 1, value: cleanKey)
                bindText(stmt, index: 2, value: value)
                sqlite3_bind_double(stmt, 3, Date().timeIntervalSince1970)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        } else {
            let sql = "DELETE FROM hub_settings WHERE key = ?1;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, index: 1, value: cleanKey)
                _ = sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    // MARK: - Internal Unlocked Helpers

    private func initializeWALAndSchemaUnlocked(handle: OpaquePointer) throws {
        let statements = """
        PRAGMA journal_mode = WAL;
        PRAGMA synchronous = NORMAL;
        PRAGMA foreign_keys = ON;
        PRAGMA busy_timeout = 5000;

        CREATE TABLE IF NOT EXISTS game_preferences (
            game_id TEXT PRIMARY KEY,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            pinned_order INTEGER,
            updated_at REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS play_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            game_id TEXT NOT NULL,
            started_at REAL NOT NULL,
            ended_at REAL,
            duration_seconds INTEGER NOT NULL DEFAULT 0,
            launch_mode TEXT NOT NULL DEFAULT 'gui'
        );

        CREATE INDEX IF NOT EXISTS idx_play_sessions_game_started
        ON play_sessions(game_id, started_at DESC, id DESC);

        CREATE INDEX IF NOT EXISTS idx_play_sessions_recent
        ON play_sessions(started_at DESC, id DESC);

        CREATE TABLE IF NOT EXISTS build_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            game_id TEXT NOT NULL,
            started_at REAL NOT NULL,
            finished_at REAL,
            succeeded INTEGER NOT NULL DEFAULT 0,
            log_tail TEXT NOT NULL DEFAULT ''
        );

        CREATE INDEX IF NOT EXISTS idx_build_logs_game_latest
        ON build_logs(game_id, started_at DESC, id DESC);

        CREATE TABLE IF NOT EXISTS hub_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at REAL NOT NULL
        );

        DELETE FROM play_sessions WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM game_preferences WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM build_logs WHERE game_id GLOB 'pack[0-9][0-9]-[0-9][0-9]';
        DELETE FROM hub_settings WHERE key LIKE 'arcade.%';
        """

        var errMsgPtr: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(handle, statements, nil, nil, &errMsgPtr)
        if rc != SQLITE_OK {
            let msg = errMsgPtr.map { String(cString: $0) } ?? "Unknown SQLite migration error"
            if let errMsgPtr {
                sqlite3_free(errMsgPtr)
            }
            throw HubDatabaseError.schemaMigrationFailed(code: rc, message: msg)
        }
    }

    private func preferenceUnlocked(for gameID: String) -> GameUserPreference {
        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let db, !cleanID.isEmpty else {
            return GameUserPreference(gameID: cleanID, isFavorite: false, pinnedOrder: nil, updatedAt: Date(timeIntervalSince1970: 0))
        }

        let sql = """
        SELECT game_id, is_favorite, pinned_order, updated_at
        FROM game_preferences
        WHERE game_id = ?1
        LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return GameUserPreference(gameID: cleanID, isFavorite: false, pinnedOrder: nil, updatedAt: Date(timeIntervalSince1970: 0))
        }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, value: cleanID)

        guard sqlite3_step(stmt) == SQLITE_ROW else {
            return GameUserPreference(gameID: cleanID, isFavorite: false, pinnedOrder: nil, updatedAt: Date(timeIntervalSince1970: 0))
        }
        return parsePreferenceRow(stmt)
    }

    private func setFavoriteUnlocked(_ isFavorite: Bool, for gameID: String) -> GameUserPreference {
        let cleanID = gameID.trimmingCharacters(in: .whitespacesAndNewlines)
        let now = Date()
        guard let db, !cleanID.isEmpty else {
            return GameUserPreference(gameID: cleanID, isFavorite: isFavorite, pinnedOrder: nil, updatedAt: now)
        }

        let sql = """
        INSERT INTO game_preferences (game_id, is_favorite, pinned_order, updated_at)
        VALUES (?1, ?2, NULL, ?3)
        ON CONFLICT(game_id) DO UPDATE SET
            is_favorite = excluded.is_favorite,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            bindText(stmt, index: 1, value: cleanID)
            sqlite3_bind_int64(stmt, 2, isFavorite ? 1 : 0)
            sqlite3_bind_double(stmt, 3, now.timeIntervalSince1970)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }
        return preferenceUnlocked(for: cleanID)
    }

    private func parsePreferenceRow(_ stmt: OpaquePointer?) -> GameUserPreference {
        let gid = columnText(stmt, index: 0)
        let isFav = sqlite3_column_int64(stmt, 1) != 0
        let pinnedOrder: Int?
        if sqlite3_column_type(stmt, 2) == SQLITE_NULL {
            pinnedOrder = nil
        } else {
            pinnedOrder = Int(sqlite3_column_int64(stmt, 2))
        }
        let updatedEpoch = sqlite3_column_double(stmt, 3)
        return GameUserPreference(
            gameID: gid,
            isFavorite: isFav,
            pinnedOrder: pinnedOrder,
            updatedAt: Date(timeIntervalSince1970: updatedEpoch)
        )
    }

    private func bindText(_ stmt: OpaquePointer?, index: Int32, value: String) {
        _ = value.withCString { cStr in
            sqlite3_bind_text(stmt, index, cStr, -1, Self.sqliteTransient)
        }
    }

    private func columnText(_ stmt: OpaquePointer?, index: Int32) -> String {
        guard let cPtr = sqlite3_column_text(stmt, index) else {
            return ""
        }
        return String(cString: cPtr)
    }
}

// MARK: - Strict Read-Only External Game SQLite Stats Reader

public enum ExternalGameStatsReader {
    /// Non-destructively opens sibling game SQLite DBs in SQLITE_OPEN_READONLY mode (never creates or mutates files!)
    /// Supports "super-mario" (~/Library/Application Support/SuperMarioBros/mario.sqlite3) and "fireboy-watergirl" (~/Library/Application Support/FireboyWatergirl/temple.sqlite3), returning graceful nil or fallback badges if DB file does not exist yet.
    public static func readSummary(for game: DiscoveredGame) -> ExternalGameAchievementSummary? {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)

        let loweredID = game.id.lowercased()
        let loweredBundle = (game.bundleIdentifier ?? "").lowercased()
        let loweredApp = game.appBundleName.lowercased()

        if loweredID == "super-mario"
            || loweredBundle == "com.oldgames.supermariobros"
            || loweredApp.contains("super mario")
        {
            let marioDir = appSupport.appendingPathComponent("SuperMarioBros", isDirectory: true)
            let primaryPath = marioDir.appendingPathComponent("super_mario.sqlite3", isDirectory: false).path
            let fallbackPath = marioDir.appendingPathComponent("mario.sqlite3", isDirectory: false).path
            let resolvedPath = FileManager.default.fileExists(atPath: primaryPath) ? primaryPath : fallbackPath
            return readSuperMarioSummary(at: resolvedPath)
        }

        if loweredID == "fireboy-watergirl"
            || loweredBundle == "com.oldgames.fireboywatergirl"
            || loweredApp.contains("fireboy")
        {
            let dbPath = appSupport
                .appendingPathComponent("FireboyWatergirl", isDirectory: true)
                .appendingPathComponent("temple.sqlite3", isDirectory: false)
                .path
            return readFireboyWatergirlSummary(at: dbPath, isInstalled: game.installState.isInstalled)
        }

        return readGenericExternalSummaryIfPresent(for: game, appSupport: appSupport)
    }

    // MARK: - Super Mario Bros. Read-Only Reader

    private static func readSuperMarioSummary(at dbPath: String) -> ExternalGameAchievementSummary {
        guard FileManager.default.fileExists(atPath: dbPath),
              let db = openReadOnlyDatabase(at: dbPath) else {
            return ExternalGameAchievementSummary(
                headlineMetricLabel: "CAMPAIGN",
                headlineMetricValue: "World 1-1 – 8-4",
                secondaryMetricLabel: "HARDWARE",
                secondaryMetricValue: "60.1 Hz · 2A03",
                extraBadges: ["32 Authentic Stages", "RLE Ghost Racing", "CRT Scanlines"]
            )
        }
        defer { sqlite3_close_v2(db) }

        var runCount = 0
        var topScore = 0
        var peakCoins = 0
        var clearedAll = false
        var bestWorld = "1-1"

        let summarySQL = """
        SELECT
            COUNT(*),
            COALESCE(MAX(score), 0),
            COALESCE(MAX(coins), 0),
            COALESCE(MAX(cleared_all), 0)
        FROM leaderboard;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, summarySQL, -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                runCount = max(0, Int(sqlite3_column_int64(stmt, 0)))
                topScore = max(0, Int(sqlite3_column_int64(stmt, 1)))
                peakCoins = max(0, Int(sqlite3_column_int64(stmt, 2)))
                clearedAll = sqlite3_column_int64(stmt, 3) != 0
            }
            sqlite3_finalize(stmt)
        }

        let worldSQL = """
        SELECT world_reached
        FROM leaderboard
        ORDER BY cleared_all DESC, score DESC, coins DESC, id ASC
        LIMIT 1;
        """
        var worldStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, worldSQL, -1, &worldStmt, nil) == SQLITE_OK {
            if sqlite3_step(worldStmt) == SQLITE_ROW, let cPtr = sqlite3_column_text(worldStmt, 0) {
                let candidate = String(cString: cPtr).trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty {
                    bestWorld = candidate
                }
            }
            sqlite3_finalize(worldStmt)
        }

        var replayCount = 0
        var clearedReplayCount = 0
        let replaySQL = """
        SELECT COUNT(*), COALESCE(SUM(CASE WHEN cleared != 0 THEN 1 ELSE 0 END), 0)
        FROM replays;
        """
        var replayStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, replaySQL, -1, &replayStmt, nil) == SQLITE_OK {
            if sqlite3_step(replayStmt) == SQLITE_ROW {
                replayCount = max(0, Int(sqlite3_column_int64(replayStmt, 0)))
                clearedReplayCount = max(0, Int(sqlite3_column_int64(replayStmt, 1)))
            }
            sqlite3_finalize(replayStmt)
        }

        var saveSlotCount = 0
        var slotStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM quick_slots;", -1, &slotStmt, nil) == SQLITE_OK {
            if sqlite3_step(slotStmt) == SQLITE_ROW {
                saveSlotCount = max(0, Int(sqlite3_column_int64(slotStmt, 0)))
            }
            sqlite3_finalize(slotStmt)
        }

        var badges: [String] = []
        if clearedAll {
            badges.append("8-4 Cleared")
        } else {
            badges.append("32 Stages")
        }
        if replayCount > 0 {
            badges.append("\(replayCount) Ghost Replay\(replayCount == 1 ? "" : "s") (\(clearedReplayCount) Clear)")
        } else {
            badges.append("Ghost Racing Ready")
        }
        if peakCoins > 0 {
            badges.append("\(peakCoins) Max Coins")
        } else if saveSlotCount > 0 {
            badges.append("\(saveSlotCount) Quick Save\(saveSlotCount == 1 ? "" : "s")")
        } else if runCount > 0 {
            badges.append("\(runCount) Leaderboard Run\(runCount == 1 ? "" : "s")")
        } else {
            badges.append("SQLite WAL Ready")
        }

        let formattedScore = topScore > 0 ? formatDecimal(topScore) : "000,000"
        let worldDisplay = bestWorld.uppercased().hasPrefix("WORLD") ? bestWorld : "World \(bestWorld)"

        return ExternalGameAchievementSummary(
            headlineMetricLabel: "HIGH SCORE",
            headlineMetricValue: formattedScore,
            secondaryMetricLabel: "BEST WORLD",
            secondaryMetricValue: worldDisplay,
            extraBadges: badges
        )
    }

    // MARK: - Fireboy & Watergirl Read-Only Reader

    private static func readFireboyWatergirlSummary(at dbPath: String, isInstalled: Bool) -> ExternalGameAchievementSummary {
        guard FileManager.default.fileExists(atPath: dbPath),
              let db = openReadOnlyDatabase(at: dbPath) else {
            return ExternalGameAchievementSummary(
                headlineMetricLabel: "TEMPLE CHAMBERS",
                headlineMetricValue: "0 / 32 Cleared",
                secondaryMetricLabel: "CO-OP ENGINE",
                secondaryMetricValue: "120 Hz · 2x Retina",
                extraBadges: [
                    "32 Branching Chambers",
                    "Dual Keyboard & Gamepad",
                    isInstalled ? "Installed" : "Ready to Build"
                ]
            )
        }
        defer { sqlite3_close_v2(db) }

        var completedCount = 0
        var rankACount = 0
        var totalGemsBest = 0
        var totalClears = 0

        let progressSQL = """
        SELECT
            COALESCE(SUM(CASE WHEN completed != 0 THEN 1 ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN UPPER(best_rank) IN ('A', 'RANKA') THEN 1 ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN best_gems > 0 THEN best_gems ELSE 0 END), 0),
            COALESCE(SUM(CASE WHEN clears > 0 THEN clears ELSE 0 END), 0)
        FROM level_progress;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, progressSQL, -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                completedCount = max(0, Int(sqlite3_column_int64(stmt, 0)))
                rankACount = max(0, Int(sqlite3_column_int64(stmt, 1)))
                totalGemsBest = max(0, Int(sqlite3_column_int64(stmt, 2)))
                totalClears = max(0, Int(sqlite3_column_int64(stmt, 3)))
            }
            sqlite3_finalize(stmt)
        }

        var ghostCount = 0
        var ghostStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM ghost_replays;", -1, &ghostStmt, nil) == SQLITE_OK {
            if sqlite3_step(ghostStmt) == SQLITE_ROW {
                ghostCount = max(0, Int(sqlite3_column_int64(ghostStmt, 0)))
            }
            sqlite3_finalize(ghostStmt)
        }

        var badges: [String] = [
            "\(totalGemsBest) Gems Collected"
        ]
        if ghostCount > 0 {
            badges.append("\(ghostCount) Ghost Replay\(ghostCount == 1 ? "" : "s")")
        } else {
            badges.append("RLE Ghost Speedrun")
        }
        if totalClears > 0 {
            badges.append("\(totalClears) Total Clear\(totalClears == 1 ? "" : "s")")
        } else {
            badges.append("2P Local Co-Op")
        }

        return ExternalGameAchievementSummary(
            headlineMetricLabel: "CHAMBERS CLEARED",
            headlineMetricValue: "\(completedCount) / 32",
            secondaryMetricLabel: "A-RANK VAULTS",
            secondaryMetricValue: "\(rankACount) A-Rank",
            extraBadges: badges
        )
    }

    // MARK: - Generic Future Game Read-Only Discovery

    private static func readGenericExternalSummaryIfPresent(
        for game: DiscoveredGame,
        appSupport: URL
    ) -> ExternalGameAchievementSummary? {
        let candidateFolderNames: [String] = [
            game.appBundleName.replacingOccurrences(of: ".app", with: ""),
            game.appBundleName.replacingOccurrences(of: ".app", with: "").replacingOccurrences(of: " ", with: ""),
            game.id
        ]

        let fm = FileManager.default
        for folder in candidateFolderNames where !folder.isEmpty {
            let folderURL = appSupport.appendingPathComponent(folder, isDirectory: true)
            guard let items = try? fm.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) else {
                continue
            }
            if let sqliteURL = items.first(where: {
                let ext = $0.pathExtension.lowercased()
                return ext == "sqlite3" || ext == "sqlite" || ext == "db"
            }), let db = openReadOnlyDatabase(at: sqliteURL.path) {
                defer { sqlite3_close_v2(db) }
                var tableCount = 0
                var stmt: OpaquePointer?
                let sql = "SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%';"
                if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                    if sqlite3_step(stmt) == SQLITE_ROW {
                        tableCount = max(0, Int(sqlite3_column_int64(stmt, 0)))
                    }
                    sqlite3_finalize(stmt)
                }
                if tableCount > 0 {
                    return ExternalGameAchievementSummary(
                        headlineMetricLabel: "LOCAL SAVE DATA",
                        headlineMetricValue: "SQLite Active",
                        secondaryMetricLabel: "TABLES",
                        secondaryMetricValue: "\(tableCount) Schema\(tableCount == 1 ? "" : "s")",
                        extraBadges: [sqliteURL.lastPathComponent]
                    )
                }
            }
        }
        return nil
    }

    private static func openReadOnlyDatabase(at path: String) -> OpaquePointer? {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let rc = sqlite3_open_v2(path, &handle, flags, nil)
        guard rc == SQLITE_OK, let validHandle = handle else {
            if let handle {
                sqlite3_close_v2(handle)
            }
            return nil
        }
        sqlite3_busy_timeout(validHandle, 1500)
        _ = sqlite3_exec(validHandle, "PRAGMA query_only = ON;", nil, nil, nil)
        return validHandle
    }

    private static func formatDecimal(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
