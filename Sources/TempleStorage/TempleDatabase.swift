import Foundation
import SQLite3
import TempleCore

// TRACK 10A EXCLUSIVE FILE: TempleDatabase.swift
// SQLite3 WAL local persistence at ~/Library/Application Support/FireboyWatergirl/temple.sqlite3
// Stores 32-level progress, best clear time, collected gems, A/B/C rank, settings, and Ghost replays.

public enum TempleDatabaseError: Error, LocalizedError, Sendable {
    case openFailed(path: String, code: Int32, message: String)
    case schemaFailed(code: Int32, message: String)

    public var errorDescription: String? {
        switch self {
        case let .openFailed(path, code, message):
            return "Failed to open Temple SQLite database at '\(path)' (code \(code)): \(message)"
        case let .schemaFailed(code, message):
            return "Failed to initialize Temple SQLite schema (code \(code)): \(message)"
        }
    }
}

public struct TempleAggregateStats: Sendable, Codable, Equatable {
    public var totalLevels: Int
    public var completedLevels: Int
    public var rankACount: Int
    public var rankBCount: Int
    public var rankCCount: Int
    public var totalGemsBest: Int
    public var totalAttempts: Int
    public var totalClears: Int
    public var sumBestClearSeconds: Double
    public var storedGhostCount: Int
    public var databasePath: String

    public init(
        totalLevels: Int,
        completedLevels: Int,
        rankACount: Int,
        rankBCount: Int,
        rankCCount: Int,
        totalGemsBest: Int,
        totalAttempts: Int,
        totalClears: Int,
        sumBestClearSeconds: Double,
        storedGhostCount: Int,
        databasePath: String
    ) {
        self.totalLevels = totalLevels
        self.completedLevels = completedLevels
        self.rankACount = rankACount
        self.rankBCount = rankBCount
        self.rankCCount = rankCCount
        self.totalGemsBest = totalGemsBest
        self.totalAttempts = totalAttempts
        self.totalClears = totalClears
        self.sumBestClearSeconds = sumBestClearSeconds
        self.storedGhostCount = storedGhostCount
        self.databasePath = databasePath
    }
}

public final class TempleDatabase: @unchecked Sendable {
    public let databasePath: String
    private var db: OpaquePointer?
    private let lock = NSLock()

    @inline(__always)
    private static var sqliteTransient: sqlite3_destructor_type {
        unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }

    public init(customPath: String? = nil) throws {
        let resolvedPath: String
        if let customPath, !customPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            resolvedPath = customPath
            if customPath != ":memory:" {
                let parentDir = URL(fileURLWithPath: customPath).deletingLastPathComponent()
                try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
            }
        } else {
            let baseSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
            let dir = baseSupport.appendingPathComponent("FireboyWatergirl", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            resolvedPath = dir.appendingPathComponent("temple.sqlite3").path
        }
        self.databasePath = resolvedPath

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let rc = sqlite3_open_v2(resolvedPath, &handle, flags, nil)
        guard rc == SQLITE_OK, let validHandle = handle else {
            let msg = handle.flatMap { sqlite3_errmsg($0).map { String(cString: $0) } } ?? "Unknown SQLite open error"
            if let handle {
                sqlite3_close_v2(handle)
            }
            throw TempleDatabaseError.openFailed(path: resolvedPath, code: rc, message: msg)
        }
        self.db = validHandle

        do {
            try initializeWALAndSchema()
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

    // MARK: - Progress Persistence

    public func loadAllProgress() -> [Int: LevelProgressRecord] {
        lock.lock()
        defer { lock.unlock() }
        return loadAllProgressUnlocked()
    }

    public func loadProgress(levelID: Int) -> LevelProgressRecord? {
        lock.lock()
        defer { lock.unlock() }
        return loadProgressUnlocked(levelID: levelID)
    }

    public func recordAttempt(levelID: Int, totalGems: Int) {
        guard levelID >= 1 else { return }
        lock.lock()
        defer { lock.unlock() }

        let existing = loadProgressUnlocked(levelID: levelID)
        let newAttempts = (existing?.attempts ?? 0) + 1
        let resolvedTotalGems = max(existing?.totalGems ?? 0, max(0, totalGems))
        let completedInt: Int64 = (existing?.completed == true) ? 1 : 0
        let bestGems = existing?.bestGemsCollected ?? 0
        let bestRankRaw = (existing?.bestRank ?? .none).rawValue
        let clears = existing?.clears ?? 0
        let nowStr = Self.isoTimestampNow()

        let sql = """
        INSERT INTO level_progress (
            level_id, completed, best_time, best_gems, total_gems, best_rank, attempts, clears, updated_at
        ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9)
        ON CONFLICT(level_id) DO UPDATE SET
            total_gems = excluded.total_gems,
            attempts = excluded.attempts,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, Int64(levelID))
        sqlite3_bind_int64(stmt, 2, completedInt)
        if let bt = existing?.bestTimeSeconds {
            sqlite3_bind_double(stmt, 3, bt)
        } else {
            sqlite3_bind_null(stmt, 3)
        }
        sqlite3_bind_int64(stmt, 4, Int64(bestGems))
        sqlite3_bind_int64(stmt, 5, Int64(resolvedTotalGems))
        bindText(stmt, index: 6, value: bestRankRaw)
        sqlite3_bind_int64(stmt, 7, Int64(newAttempts))
        sqlite3_bind_int64(stmt, 8, Int64(clears))
        bindText(stmt, index: 9, value: nowStr)

        _ = sqlite3_step(stmt)
    }

    public func recordVictory(
        levelID: Int,
        clearTimeSeconds: Double,
        gemsCollected: Int,
        totalGems: Int,
        rank: LevelGradeRank,
        replaySegments: [ReplaySegment]
    ) {
        guard levelID >= 1 else { return }
        let cleanTime = max(0.01, clearTimeSeconds)
        let cleanGems = max(0, gemsCollected)
        let cleanTotalGems = max(cleanGems, max(0, totalGems))

        lock.lock()
        defer { lock.unlock() }

        let existing = loadProgressUnlocked(levelID: levelID)
        let newClears = (existing?.clears ?? 0) + 1
        let newAttempts = max(existing?.attempts ?? 0, newClears)
        let bestTime: Double
        if let prevBest = existing?.bestTimeSeconds, prevBest > 0 {
            bestTime = min(prevBest, cleanTime)
        } else {
            bestTime = cleanTime
        }
        let bestGems = max(existing?.bestGemsCollected ?? 0, cleanGems)
        let resolvedTotalGems = max(existing?.totalGems ?? 0, cleanTotalGems)
        let bestRank = max(existing?.bestRank ?? .none, rank)
        let nowStr = Self.isoTimestampNow()

        let sql = """
        INSERT INTO level_progress (
            level_id, completed, best_time, best_gems, total_gems, best_rank, attempts, clears, updated_at
        ) VALUES (?1, 1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)
        ON CONFLICT(level_id) DO UPDATE SET
            completed = 1,
            best_time = excluded.best_time,
            best_gems = excluded.best_gems,
            total_gems = excluded.total_gems,
            best_rank = excluded.best_rank,
            attempts = excluded.attempts,
            clears = excluded.clears,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, Int64(levelID))
            sqlite3_bind_double(stmt, 2, bestTime)
            sqlite3_bind_int64(stmt, 3, Int64(bestGems))
            sqlite3_bind_int64(stmt, 4, Int64(resolvedTotalGems))
            bindText(stmt, index: 5, value: bestRank.rawValue)
            sqlite3_bind_int64(stmt, 6, Int64(newAttempts))
            sqlite3_bind_int64(stmt, 7, Int64(newClears))
            bindText(stmt, index: 8, value: nowStr)
            _ = sqlite3_step(stmt)
            sqlite3_finalize(stmt)
        }

        if !replaySegments.isEmpty {
            saveGhostIfBetterUnlocked(
                levelID: levelID,
                clearTimeSeconds: cleanTime,
                rank: rank,
                segments: replaySegments,
                timestamp: nowStr
            )
        }
    }

    // MARK: - Ghost Replays

    public func loadBestGhostReplay(levelID: Int) -> StoredGhostReplay? {
        lock.lock()
        defer { lock.unlock() }
        return loadBestGhostReplayUnlocked(levelID: levelID)
    }

    public func loadAllGhostReplays() -> [StoredGhostReplay] {
        lock.lock()
        defer { lock.unlock() }

        let sql = """
        SELECT level_id, clear_time, rank, segments
        FROM ghost_replays
        ORDER BY level_id ASC;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(stmt) }

        let decoder = JSONDecoder()
        var results: [StoredGhostReplay] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let lvl = Int(sqlite3_column_int64(stmt, 0))
            let clearTime = sqlite3_column_double(stmt, 1)
            let rankStr = columnText(stmt, index: 2)
            let rank = LevelGradeRank(rawValue: rankStr) ?? .rankC
            if let blobData = columnBlob(stmt, index: 3),
               let segments = try? decoder.decode([ReplaySegment].self, from: blobData) {
                results.append(
                    StoredGhostReplay(
                        levelID: lvl,
                        clearTimeSeconds: clearTime,
                        rank: rank,
                        segments: segments
                    )
                )
            }
        }
        return results
    }

    // MARK: - Settings

    public func loadSettingBool(key: String, defaultValue: Bool) -> Bool {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { return defaultValue }

        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT bool_value FROM app_settings WHERE key = ?1 LIMIT 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return defaultValue
        }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, index: 1, value: cleanKey)

        if sqlite3_step(stmt) == SQLITE_ROW {
            return sqlite3_column_int64(stmt, 0) != 0
        }
        return defaultValue
    }

    public func saveSettingBool(key: String, value: Bool) {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }

        let sql = """
        INSERT INTO app_settings (key, bool_value)
        VALUES (?1, ?2)
        ON CONFLICT(key) DO UPDATE SET bool_value = excluded.bool_value;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        bindText(stmt, index: 1, value: cleanKey)
        sqlite3_bind_int64(stmt, 2, value ? 1 : 0)
        _ = sqlite3_step(stmt)
    }

    // MARK: - Aggregate Diagnostics & Maintenance

    public func computeAggregateStats(totalLevelCount: Int = 32) -> TempleAggregateStats {
        lock.lock()
        defer { lock.unlock() }

        let all = loadAllProgressUnlocked()
        var completed = 0
        var rankA = 0
        var rankB = 0
        var rankC = 0
        var gems = 0
        var attempts = 0
        var clears = 0
        var totalTime = 0.0

        for record in all.values {
            attempts += record.attempts
            clears += record.clears
            gems += record.bestGemsCollected
            if record.completed {
                completed += 1
                if let bt = record.bestTimeSeconds {
                    totalTime += bt
                }
                switch record.bestRank {
                case .rankA: rankA += 1
                case .rankB: rankB += 1
                case .rankC: rankC += 1
                case .none: break
                }
            }
        }

        var ghostCount = 0
        var countStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT COUNT(*) FROM ghost_replays;", -1, &countStmt, nil) == SQLITE_OK {
            if sqlite3_step(countStmt) == SQLITE_ROW {
                ghostCount = Int(sqlite3_column_int64(countStmt, 0))
            }
            sqlite3_finalize(countStmt)
        }

        return TempleAggregateStats(
            totalLevels: totalLevelCount,
            completedLevels: completed,
            rankACount: rankA,
            rankBCount: rankB,
            rankCCount: rankC,
            totalGemsBest: gems,
            totalAttempts: attempts,
            totalClears: clears,
            sumBestClearSeconds: totalTime,
            storedGhostCount: ghostCount,
            databasePath: databasePath
        )
    }

    public func resetAllProgress() {
        lock.lock()
        defer { lock.unlock() }
        _ = sqlite3_exec(db, "DELETE FROM level_progress; DELETE FROM ghost_replays;", nil, nil, nil)
    }

    // MARK: - Private SQLite Helpers

    private func initializeWALAndSchema() throws {
        let statements = """
        PRAGMA journal_mode=WAL;
        PRAGMA synchronous=NORMAL;
        PRAGMA foreign_keys=ON;
        PRAGMA busy_timeout=5000;

        CREATE TABLE IF NOT EXISTS level_progress (
            level_id INTEGER PRIMARY KEY,
            completed INTEGER NOT NULL DEFAULT 0,
            best_time REAL,
            best_gems INTEGER NOT NULL DEFAULT 0,
            total_gems INTEGER NOT NULL DEFAULT 0,
            best_rank TEXT NOT NULL DEFAULT '-',
            attempts INTEGER NOT NULL DEFAULT 0,
            clears INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT NOT NULL DEFAULT ''
        );

        CREATE TABLE IF NOT EXISTS ghost_replays (
            level_id INTEGER PRIMARY KEY,
            clear_time REAL NOT NULL,
            rank TEXT NOT NULL,
            segments BLOB NOT NULL,
            updated_at TEXT NOT NULL DEFAULT ''
        );

        CREATE TABLE IF NOT EXISTS app_settings (
            key TEXT PRIMARY KEY,
            bool_value INTEGER NOT NULL DEFAULT 0
        );
        """

        var errMsgPtr: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, statements, nil, nil, &errMsgPtr)
        if rc != SQLITE_OK {
            let msg = errMsgPtr.map { String(cString: $0) } ?? "SQLite schema exec failed"
            if let errMsgPtr {
                sqlite3_free(errMsgPtr)
            }
            throw TempleDatabaseError.schemaFailed(code: rc, message: msg)
        }
    }

    private func loadAllProgressUnlocked() -> [Int: LevelProgressRecord] {
        let sql = """
        SELECT level_id, completed, best_time, best_gems, total_gems, best_rank, attempts, clears
        FROM level_progress;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [:] }
        defer { sqlite3_finalize(stmt) }

        var map: [Int: LevelProgressRecord] = [:]
        map.reserveCapacity(32)
        while sqlite3_step(stmt) == SQLITE_ROW {
            let record = parseProgressRow(stmt)
            map[record.levelID] = record
        }
        return map
    }

    private func loadProgressUnlocked(levelID: Int) -> LevelProgressRecord? {
        let sql = """
        SELECT level_id, completed, best_time, best_gems, total_gems, best_rank, attempts, clears
        FROM level_progress
        WHERE level_id = ?1
        LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(levelID))

        if sqlite3_step(stmt) == SQLITE_ROW {
            return parseProgressRow(stmt)
        }
        return nil
    }

    private func parseProgressRow(_ stmt: OpaquePointer?) -> LevelProgressRecord {
        let lvl = Int(sqlite3_column_int64(stmt, 0))
        let completed = sqlite3_column_int64(stmt, 1) != 0
        let bestTime: Double?
        if sqlite3_column_type(stmt, 2) == SQLITE_NULL {
            bestTime = nil
        } else {
            bestTime = sqlite3_column_double(stmt, 2)
        }
        let bestGems = Int(sqlite3_column_int64(stmt, 3))
        let totalGems = Int(sqlite3_column_int64(stmt, 4))
        let rankStr = columnText(stmt, index: 5)
        let rank = LevelGradeRank(rawValue: rankStr) ?? .none
        let attempts = Int(sqlite3_column_int64(stmt, 6))
        let clears = Int(sqlite3_column_int64(stmt, 7))

        return LevelProgressRecord(
            levelID: lvl,
            completed: completed,
            bestTimeSeconds: bestTime,
            bestGemsCollected: bestGems,
            totalGems: totalGems,
            bestRank: rank,
            attempts: attempts,
            clears: clears
        )
    }

    private func loadBestGhostReplayUnlocked(levelID: Int) -> StoredGhostReplay? {
        let sql = """
        SELECT clear_time, rank, segments
        FROM ghost_replays
        WHERE level_id = ?1
        LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(levelID))

        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        let clearTime = sqlite3_column_double(stmt, 0)
        let rankStr = columnText(stmt, index: 1)
        let rank = LevelGradeRank(rawValue: rankStr) ?? .rankC
        guard let blobData = columnBlob(stmt, index: 2),
              let segments = try? JSONDecoder().decode([ReplaySegment].self, from: blobData),
              !segments.isEmpty else {
            return nil
        }
        return StoredGhostReplay(
            levelID: levelID,
            clearTimeSeconds: clearTime,
            rank: rank,
            segments: segments
        )
    }

    private func saveGhostIfBetterUnlocked(
        levelID: Int,
        clearTimeSeconds: Double,
        rank: LevelGradeRank,
        segments: [ReplaySegment],
        timestamp: String
    ) {
        if let existing = loadBestGhostReplayUnlocked(levelID: levelID) {
            let improvesRank = rank > existing.rank
            let improvesTimeAtSameOrHigherRank = (rank >= existing.rank) && (clearTimeSeconds <= existing.clearTimeSeconds)
            let strictlyFasterWhenNoA = (existing.rank == .none) && (clearTimeSeconds < existing.clearTimeSeconds)
            if !improvesRank && !improvesTimeAtSameOrHigherRank && !strictlyFasterWhenNoA {
                return
            }
        }

        guard let encoded = try? JSONEncoder().encode(segments), !encoded.isEmpty else { return }

        let sql = """
        INSERT INTO ghost_replays (level_id, clear_time, rank, segments, updated_at)
        VALUES (?1, ?2, ?3, ?4, ?5)
        ON CONFLICT(level_id) DO UPDATE SET
            clear_time = excluded.clear_time,
            rank = excluded.rank,
            segments = excluded.segments,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }

        sqlite3_bind_int64(stmt, 1, Int64(levelID))
        sqlite3_bind_double(stmt, 2, clearTimeSeconds)
        bindText(stmt, index: 3, value: rank.rawValue)
        bindBlob(stmt, index: 4, data: encoded)
        bindText(stmt, index: 5, value: timestamp)
        _ = sqlite3_step(stmt)
    }

    private func bindText(_ stmt: OpaquePointer?, index: Int32, value: String) {
        value.withCString { cStr in
            _ = sqlite3_bind_text(stmt, index, cStr, -1, Self.sqliteTransient)
        }
    }

    private func bindBlob(_ stmt: OpaquePointer?, index: Int32, data: Data) {
        data.withUnsafeBytes { rawBuf in
            _ = sqlite3_bind_blob(stmt, index, rawBuf.baseAddress, Int32(data.count), Self.sqliteTransient)
        }
    }

    private func columnText(_ stmt: OpaquePointer?, index: Int32) -> String {
        guard let ptr = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: ptr)
    }

    private func columnBlob(_ stmt: OpaquePointer?, index: Int32) -> Data? {
        let count = Int(sqlite3_column_bytes(stmt, index))
        guard count > 0, let ptr = sqlite3_column_blob(stmt, index) else { return nil }
        return Data(bytes: ptr, count: count)
    }

    private static func isoTimestampNow() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
