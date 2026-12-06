import Foundation
import SQLite3
import MarioCore

// MARK: - Storage Data Models

public struct LeaderboardEntry: Sendable, Codable, Equatable {
    public let id: Int64
    public let playerName: String
    public let score: Int
    public let coins: Int
    public let worldReached: String
    public let clearedAll: Bool
    public let createdAt: String

    public init(
        id: Int64,
        playerName: String,
        score: Int,
        coins: Int,
        worldReached: String,
        clearedAll: Bool,
        createdAt: String
    ) {
        self.id = id
        self.playerName = playerName
        self.score = score
        self.coins = coins
        self.worldReached = worldReached
        self.clearedAll = clearedAll
        self.createdAt = createdAt
    }
}

public struct ReplayRecord: Sendable, Codable, Equatable {
    public let id: Int64
    public let levelCode: String
    public let finalScore: Int
    public let framesCount: Int
    public let cleared: Bool
    public let inputsRLE: String
    public let createdAt: String

    public init(
        id: Int64,
        levelCode: String,
        finalScore: Int,
        framesCount: Int,
        cleared: Bool,
        inputsRLE: String,
        createdAt: String
    ) {
        self.id = id
        self.levelCode = levelCode
        self.finalScore = finalScore
        self.framesCount = framesCount
        self.cleared = cleared
        self.inputsRLE = inputsRLE
        self.createdAt = createdAt
    }
}

public struct TrainerPreferencesRecord: Sendable, Codable, Equatable {
    public var lastSelectedStageCode: String
    public var lastTrainerConfig: TrainerConfig
    public var showHUDIndicator: Bool
    public var updatedAt: String

    public init(
        lastSelectedStageCode: String = "1-1",
        lastTrainerConfig: TrainerConfig = TrainerConfig(),
        showHUDIndicator: Bool = true,
        updatedAt: String = ""
    ) {
        self.lastSelectedStageCode = lastSelectedStageCode
        self.lastTrainerConfig = lastTrainerConfig
        self.showHUDIndicator = showHUDIndicator
        self.updatedAt = updatedAt
    }

    public var lastSelectedLevelID: LevelID {
        LevelID(code: lastSelectedStageCode) ?? .w1_1
    }
}

public struct StageJumpHistoryEntry: Sendable, Codable, Equatable {
    public let id: Int64
    public let levelCode: String
    public let source: String
    public let createdAt: String

    public init(
        id: Int64,
        levelCode: String,
        source: String = "app",
        createdAt: String
    ) {
        self.id = id
        self.levelCode = levelCode
        self.source = source
        self.createdAt = createdAt
    }

    public var levelID: LevelID {
        LevelID(code: levelCode) ?? .w1_1
    }
}

public enum MarioDatabaseError: Error, LocalizedError, Sendable {
    case openFailed(path: String, code: Int32, message: String)
    case sqlFailed(context: String, code: Int32, message: String)
    case encodingFailed(context: String)
    case decodingFailed(context: String)

    public var errorDescription: String? {
        switch self {
        case let .openFailed(path, code, message):
            return "SQLite open failed at '\(path)' (code \(code)): \(message)"
        case let .sqlFailed(context, code, message):
            return "SQLite error in \(context) (code \(code)): \(message)"
        case let .encodingFailed(context):
            return "Failed to encode payload in \(context)"
        case let .decodingFailed(context):
            return "Failed to decode payload in \(context)"
        }
    }
}

// MARK: - SQLite3 WAL Persistence Engine

public final class MarioDatabase: @unchecked Sendable {
    public let path: String
    private var db: OpaquePointer?
    private let lock = NSLock()

    @inline(__always)
    private static var sqliteTransient: sqlite3_destructor_type {
        unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }

    public init(databasePath: String? = nil) throws {
        let resolvedPath = try Self.resolveDatabasePath(databasePath)
        self.path = resolvedPath

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let openRC = sqlite3_open_v2(resolvedPath, &handle, flags, nil)
        guard openRC == SQLITE_OK, let validHandle = handle else {
            let msg = handle.flatMap { sqlite3_errmsg($0).map { String(cString: $0) } } ?? "Unable to allocate handle"
            if let h = handle {
                sqlite3_close_v2(h)
            }
            throw MarioDatabaseError.openFailed(path: resolvedPath, code: openRC, message: msg)
        }
        self.db = validHandle

        try configurePragmasAndSchema()
    }

    deinit {
        lock.lock()
        if let handle = db {
            sqlite3_close_v2(handle)
            db = nil
        }
        lock.unlock()
    }

    // MARK: - Leaderboard API

    public func topScore() -> Int {
        lock.lock()
        defer { lock.unlock() }

        let sql = "SELECT COALESCE(MAX(score), 0) FROM leaderboard;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return 0
        }
        defer { sqlite3_finalize(stmt) }

        if sqlite3_step(stmt) == SQLITE_ROW {
            return max(0, Int(sqlite3_column_int64(stmt, 0)))
        }
        return 0
    }

    public func recordScore(
        playerName: String,
        score: Int,
        coins: Int,
        worldReached: String,
        clearedAll: Bool
    ) throws {
        lock.lock()
        defer { lock.unlock() }

        let trimmedName = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanName = trimmedName.isEmpty ? "MARIO" : trimmedName
        let cleanWorld = worldReached.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "1-1" : worldReached
        let timestamp = Self.isoTimestampNow()

        let sql = """
        INSERT INTO leaderboard (player_name, score, coins, world_reached, cleared_all, created_at)
        VALUES (?1, ?2, ?3, ?4, ?5, ?6);
        """
        var stmt: OpaquePointer?
        try prepare(sql, into: &stmt, context: "recordScore.prepare")
        defer { sqlite3_finalize(stmt) }

        try bindText(stmt, index: 1, value: cleanName)
        try bindInt64(stmt, index: 2, value: Int64(max(0, score)))
        try bindInt64(stmt, index: 3, value: Int64(max(0, coins)))
        try bindText(stmt, index: 4, value: cleanWorld)
        try bindInt64(stmt, index: 5, value: clearedAll ? 1 : 0)
        try bindText(stmt, index: 6, value: timestamp)

        let stepRC = sqlite3_step(stmt)
        guard stepRC == SQLITE_DONE else {
            throw makeError(code: stepRC, context: "recordScore.step")
        }
    }

    public func topScores(limit: Int = 10) -> [LeaderboardEntry] {
        lock.lock()
        defer { lock.unlock() }

        let clampedLimit = max(1, min(500, limit))
        let sql = """
        SELECT id, player_name, score, coins, world_reached, cleared_all, created_at
        FROM leaderboard
        ORDER BY score DESC, cleared_all DESC, coins DESC, id ASC
        LIMIT ?1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return []
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(clampedLimit))

        var entries: [LeaderboardEntry] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let entry = LeaderboardEntry(
                id: sqlite3_column_int64(stmt, 0),
                playerName: columnText(stmt, index: 1),
                score: Int(sqlite3_column_int64(stmt, 2)),
                coins: Int(sqlite3_column_int64(stmt, 3)),
                worldReached: columnText(stmt, index: 4),
                clearedAll: sqlite3_column_int64(stmt, 5) != 0,
                createdAt: columnText(stmt, index: 6)
            )
            entries.append(entry)
        }
        return entries
    }

    // MARK: - Quick Save / Quick Load Slots API

    public func saveQuickSlot(slot: Int, state: SavedGameState) throws {
        let encoder = JSONEncoder()
        let encoded: Data
        do {
            encoded = try encoder.encode(state)
        } catch {
            throw MarioDatabaseError.encodingFailed(context: "saveQuickSlot(\(slot)): \(error.localizedDescription)")
        }

        lock.lock()
        defer { lock.unlock() }

        let timestamp = Self.isoTimestampNow()
        let sql = """
        INSERT INTO quick_slots (slot, level_code, score, state_json, updated_at)
        VALUES (?1, ?2, ?3, ?4, ?5)
        ON CONFLICT(slot) DO UPDATE SET
            level_code = excluded.level_code,
            score = excluded.score,
            state_json = excluded.state_json,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        try prepare(sql, into: &stmt, context: "saveQuickSlot.prepare")
        defer { sqlite3_finalize(stmt) }

        try bindInt64(stmt, index: 1, value: Int64(slot))
        try bindText(stmt, index: 2, value: state.levelID.code)
        try bindInt64(stmt, index: 3, value: Int64(state.score))
        try bindBlob(stmt, index: 4, data: encoded)
        try bindText(stmt, index: 5, value: timestamp)

        let stepRC = sqlite3_step(stmt)
        guard stepRC == SQLITE_DONE else {
            throw makeError(code: stepRC, context: "saveQuickSlot.step")
        }
    }

    public func loadQuickSlot(slot: Int) throws -> SavedGameState? {
        lock.lock()
        let payload: Data? = try {
            let sql = "SELECT state_json FROM quick_slots WHERE slot = ?1 LIMIT 1;"
            var stmt: OpaquePointer?
            try prepare(sql, into: &stmt, context: "loadQuickSlot.prepare")
            defer { sqlite3_finalize(stmt) }

            try bindInt64(stmt, index: 1, value: Int64(slot))
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_ROW {
                return columnBlob(stmt, index: 0)
            } else if rc == SQLITE_DONE {
                return nil
            } else {
                throw makeError(code: rc, context: "loadQuickSlot.step")
            }
        }()
        lock.unlock()

        guard let data = payload, !data.isEmpty else {
            return nil
        }
        do {
            return try JSONDecoder().decode(SavedGameState.self, from: data)
        } catch {
            throw MarioDatabaseError.decodingFailed(context: "loadQuickSlot(\(slot)): \(error.localizedDescription)")
        }
    }

    // MARK: - Deterministic Replay & Ghost Storage API

    public func saveReplay(
        levelCode: String,
        finalScore: Int,
        cleared: Bool,
        inputs: [InputButtons],
        ghost: [GhostSample]
    ) throws {
        let rle = ReplayCodec.encodeInputsRLE(inputs)
        let ghostData: Data
        do {
            ghostData = try JSONEncoder().encode(ghost)
        } catch {
            throw MarioDatabaseError.encodingFailed(context: "saveReplay(\(levelCode)): \(error.localizedDescription)")
        }

        lock.lock()
        defer { lock.unlock() }

        let cleanCode = levelCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "1-1" : levelCode
        let timestamp = Self.isoTimestampNow()
        let sql = """
        INSERT INTO replays (level_code, final_score, frames_count, cleared, inputs_rle, ghost_json, created_at)
        VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7);
        """
        var stmt: OpaquePointer?
        try prepare(sql, into: &stmt, context: "saveReplay.prepare")
        defer { sqlite3_finalize(stmt) }

        try bindText(stmt, index: 1, value: cleanCode)
        try bindInt64(stmt, index: 2, value: Int64(max(0, finalScore)))
        try bindInt64(stmt, index: 3, value: Int64(inputs.count))
        try bindInt64(stmt, index: 4, value: cleared ? 1 : 0)
        try bindText(stmt, index: 5, value: rle)
        try bindBlob(stmt, index: 6, data: ghostData)
        try bindText(stmt, index: 7, value: timestamp)

        let stepRC = sqlite3_step(stmt)
        guard stepRC == SQLITE_DONE else {
            throw makeError(code: stepRC, context: "saveReplay.step")
        }
    }

    public func bestGhost(for levelCode: String) -> [GhostSample]? {
        lock.lock()
        let ghostBlob: Data? = {
            let sql = """
            SELECT ghost_json
            FROM replays
            WHERE level_code = ?1 AND OCTET_LENGTH(ghost_json) > 2
            ORDER BY
                cleared DESC,
                CASE WHEN cleared = 1 AND frames_count > 0 THEN frames_count ELSE 999999999 END ASC,
                final_score DESC,
                id DESC
            LIMIT 1;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_finalize(stmt) }
            _ = levelCode.withCString { cStr in
                sqlite3_bind_text(stmt, 1, cStr, -1, Self.sqliteTransient)
            }
            guard sqlite3_step(stmt) == SQLITE_ROW else {
                return nil
            }
            return columnBlob(stmt, index: 0)
        }()
        lock.unlock()

        guard let data = ghostBlob, !data.isEmpty,
              let samples = try? JSONDecoder().decode([GhostSample].self, from: data),
              !samples.isEmpty else {
            return nil
        }
        return samples
    }

    public func listReplays(limit: Int = 20) -> [ReplayRecord] {
        lock.lock()
        defer { lock.unlock() }

        let clampedLimit = max(1, min(500, limit))
        let sql = """
        SELECT id, level_code, final_score, frames_count, cleared, inputs_rle, created_at
        FROM replays
        ORDER BY id DESC
        LIMIT ?1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return []
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(clampedLimit))

        var records: [ReplayRecord] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let record = ReplayRecord(
                id: sqlite3_column_int64(stmt, 0),
                levelCode: columnText(stmt, index: 1),
                finalScore: Int(sqlite3_column_int64(stmt, 2)),
                framesCount: Int(sqlite3_column_int64(stmt, 3)),
                cleared: sqlite3_column_int64(stmt, 4) != 0,
                inputsRLE: columnText(stmt, index: 5),
                createdAt: columnText(stmt, index: 6)
            )
            records.append(record)
        }
        return records
    }

    public func loadReplayInputs(id: Int64) -> [InputButtons]? {
        lock.lock()
        let rle: String? = {
            let sql = "SELECT inputs_rle FROM replays WHERE id = ?1 LIMIT 1;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            guard sqlite3_step(stmt) == SQLITE_ROW else {
                return nil
            }
            return columnText(stmt, index: 0)
        }()
        lock.unlock()

        guard let encoded = rle else { return nil }
        return ReplayCodec.decodeInputsRLE(encoded)
    }

    public func journalMode() -> String {
        lock.lock()
        defer { lock.unlock() }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, "PRAGMA journal_mode;", -1, &stmt, nil) == SQLITE_OK else {
            return ""
        }
        defer { sqlite3_finalize(stmt) }
        if sqlite3_step(stmt) == SQLITE_ROW {
            return columnText(stmt, index: 0)
        }
        return ""
    }

    // MARK: - Trainer Preferences & Stage Jump History API

    public func saveTrainerPreferences(_ record: TrainerPreferencesRecord) throws {
        let normalizedStage = LevelID(code: record.lastSelectedStageCode)?.code ?? LevelID.w1_1.code
        let encodedTrainer: Data
        do {
            encodedTrainer = try JSONEncoder().encode(record.lastTrainerConfig)
        } catch {
            throw MarioDatabaseError.encodingFailed(
                context: "saveTrainerPreferences: \(error.localizedDescription)"
            )
        }

        let trimmedUpdatedAt = record.updatedAt.trimmingCharacters(in: .whitespacesAndNewlines)
        let timestamp = trimmedUpdatedAt.isEmpty ? Self.isoTimestampNow() : trimmedUpdatedAt

        lock.lock()
        defer { lock.unlock() }

        let sql = """
        INSERT INTO trainer_preferences (
            singleton_id,
            last_selected_stage,
            last_trainer_json,
            show_hud_indicator,
            updated_at
        )
        VALUES (1, ?1, ?2, ?3, ?4)
        ON CONFLICT(singleton_id) DO UPDATE SET
            last_selected_stage = excluded.last_selected_stage,
            last_trainer_json = excluded.last_trainer_json,
            show_hud_indicator = excluded.show_hud_indicator,
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        try prepare(sql, into: &stmt, context: "saveTrainerPreferences.prepare")
        defer { sqlite3_finalize(stmt) }

        try bindText(stmt, index: 1, value: normalizedStage)
        try bindBlob(stmt, index: 2, data: encodedTrainer)
        try bindInt64(stmt, index: 3, value: record.showHUDIndicator ? 1 : 0)
        try bindText(stmt, index: 4, value: timestamp)

        let stepRC = sqlite3_step(stmt)
        guard stepRC == SQLITE_DONE else {
            throw makeError(code: stepRC, context: "saveTrainerPreferences.step")
        }
    }

    public func loadTrainerPreferences() -> TrainerPreferencesRecord? {
        let rawRow: (stageCode: String, trainerBlob: Data, showHUD: Bool, updatedAt: String)? = {
            lock.lock()
            defer { lock.unlock() }

            let sql = """
            SELECT last_selected_stage, last_trainer_json, show_hud_indicator, updated_at
            FROM trainer_preferences
            WHERE singleton_id = 1
            LIMIT 1;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
                return nil
            }
            defer { sqlite3_finalize(stmt) }

            guard sqlite3_step(stmt) == SQLITE_ROW else {
                return nil
            }
            return (
                stageCode: columnText(stmt, index: 0),
                trainerBlob: columnBlob(stmt, index: 1),
                showHUD: sqlite3_column_int64(stmt, 2) != 0,
                updatedAt: columnText(stmt, index: 3)
            )
        }()

        guard let row = rawRow else {
            return nil
        }

        let decodedTrainer: TrainerConfig
        if !row.trainerBlob.isEmpty,
           let parsed = try? JSONDecoder().decode(TrainerConfig.self, from: row.trainerBlob) {
            decodedTrainer = parsed
        } else {
            decodedTrainer = TrainerConfig()
        }

        let normalizedStage = LevelID(code: row.stageCode)?.code ?? LevelID.w1_1.code
        return TrainerPreferencesRecord(
            lastSelectedStageCode: normalizedStage,
            lastTrainerConfig: decodedTrainer,
            showHUDIndicator: row.showHUD,
            updatedAt: row.updatedAt
        )
    }

    public func recordStageJump(levelCode: String, source: String = "app") throws {
        let trimmedCode = levelCode.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedCode = LevelID(code: trimmedCode)?.code ?? (trimmedCode.isEmpty ? LevelID.w1_1.code : trimmedCode)
        let trimmedSource = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSource = trimmedSource.isEmpty ? "app" : trimmedSource
        let timestamp = Self.isoTimestampNow()

        lock.lock()
        defer { lock.unlock() }

        let sql = """
        INSERT INTO stage_jump_history (level_code, source, created_at)
        VALUES (?1, ?2, ?3);
        """
        var stmt: OpaquePointer?
        try prepare(sql, into: &stmt, context: "recordStageJump.prepare")
        defer { sqlite3_finalize(stmt) }

        try bindText(stmt, index: 1, value: normalizedCode)
        try bindText(stmt, index: 2, value: cleanSource)
        try bindText(stmt, index: 3, value: timestamp)

        let stepRC = sqlite3_step(stmt)
        guard stepRC == SQLITE_DONE else {
            throw makeError(code: stepRC, context: "recordStageJump.step")
        }
    }

    public func recordStageJump(levelID: LevelID, source: String = "app") throws {
        try recordStageJump(levelCode: levelID.code, source: source)
    }

    public func recentStageJumps(limit: Int = 20) -> [StageJumpHistoryEntry] {
        lock.lock()
        defer { lock.unlock() }

        let clampedLimit = max(1, min(500, limit))
        let sql = """
        SELECT id, level_code, source, created_at
        FROM stage_jump_history
        ORDER BY id DESC
        LIMIT ?1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            return []
        }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(clampedLimit))

        var entries: [StageJumpHistoryEntry] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let entry = StageJumpHistoryEntry(
                id: sqlite3_column_int64(stmt, 0),
                levelCode: columnText(stmt, index: 1),
                source: columnText(stmt, index: 2),
                createdAt: columnText(stmt, index: 3)
            )
            entries.append(entry)
        }
        return entries
    }

    // MARK: - Internal SQLite Helpers

    private func configurePragmasAndSchema() throws {
        try exec("PRAGMA journal_mode = WAL;", context: "pragma.journal_mode")
        try exec("PRAGMA synchronous = NORMAL;", context: "pragma.synchronous")
        try exec("PRAGMA foreign_keys = ON;", context: "pragma.foreign_keys")
        try exec("PRAGMA busy_timeout = 5000;", context: "pragma.busy_timeout")

        let ddl = """
        CREATE TABLE IF NOT EXISTS leaderboard (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            player_name TEXT NOT NULL,
            score INTEGER NOT NULL,
            coins INTEGER NOT NULL,
            world_reached TEXT NOT NULL,
            cleared_all INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_leaderboard_ranking
        ON leaderboard(score DESC, cleared_all DESC, coins DESC, id ASC);

        CREATE TABLE IF NOT EXISTS quick_slots (
            slot INTEGER PRIMARY KEY,
            level_code TEXT NOT NULL,
            score INTEGER NOT NULL,
            state_json BLOB NOT NULL,
            updated_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS replays (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            level_code TEXT NOT NULL,
            final_score INTEGER NOT NULL,
            frames_count INTEGER NOT NULL,
            cleared INTEGER NOT NULL DEFAULT 0,
            inputs_rle TEXT NOT NULL,
            ghost_json BLOB NOT NULL,
            created_at TEXT NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_replays_level_best
        ON replays(level_code, cleared DESC, frames_count ASC, final_score DESC);

        CREATE TABLE IF NOT EXISTS trainer_preferences (
            singleton_id INTEGER PRIMARY KEY CHECK (singleton_id = 1),
            last_selected_stage TEXT NOT NULL DEFAULT '1-1',
            last_trainer_json BLOB NOT NULL,
            show_hud_indicator INTEGER NOT NULL DEFAULT 1,
            updated_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS stage_jump_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            level_code TEXT NOT NULL,
            source TEXT NOT NULL DEFAULT 'app',
            created_at TEXT NOT NULL
        );

        CREATE INDEX IF NOT EXISTS idx_stage_jump_history_recent
        ON stage_jump_history(id DESC);
        """
        try exec(ddl, context: "schema.migration")
    }

    private func exec(_ sql: String, context: String) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            let msg = errMsg.map { String(cString: $0) } ?? currentErrorMessage()
            if let errPtr = errMsg {
                sqlite3_free(errPtr)
            }
            throw MarioDatabaseError.sqlFailed(context: context, code: rc, message: msg)
        }
    }

    private func prepare(_ sql: String, into stmt: inout OpaquePointer?, context: String) throws {
        let rc = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard rc == SQLITE_OK else {
            throw makeError(code: rc, context: context)
        }
    }

    private func bindText(_ stmt: OpaquePointer?, index: Int32, value: String) throws {
        let rc = value.withCString { ptr in
            sqlite3_bind_text(stmt, index, ptr, -1, Self.sqliteTransient)
        }
        guard rc == SQLITE_OK else {
            throw makeError(code: rc, context: "bindText(\(index))")
        }
    }

    private func bindInt64(_ stmt: OpaquePointer?, index: Int32, value: Int64) throws {
        let rc = sqlite3_bind_int64(stmt, index, value)
        guard rc == SQLITE_OK else {
            throw makeError(code: rc, context: "bindInt64(\(index))")
        }
    }

    private func bindBlob(_ stmt: OpaquePointer?, index: Int32, data: Data) throws {
        let rc: Int32
        if data.isEmpty {
            var emptyByte: UInt8 = 0
            rc = withUnsafePointer(to: &emptyByte) { ptr in
                sqlite3_bind_blob(stmt, index, ptr, 0, Self.sqliteTransient)
            }
        } else {
            rc = data.withUnsafeBytes { rawBuf in
                sqlite3_bind_blob(stmt, index, rawBuf.baseAddress, Int32(data.count), Self.sqliteTransient)
            }
        }
        guard rc == SQLITE_OK else {
            throw makeError(code: rc, context: "bindBlob(\(index))")
        }
    }

    private func columnText(_ stmt: OpaquePointer?, index: Int32) -> String {
        guard let cStr = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: cStr)
    }

    private func columnBlob(_ stmt: OpaquePointer?, index: Int32) -> Data {
        let byteCount = Int(sqlite3_column_bytes(stmt, index))
        guard byteCount > 0, let ptr = sqlite3_column_blob(stmt, index) else {
            return Data()
        }
        return Data(bytes: ptr, count: byteCount)
    }

    private func currentErrorMessage() -> String {
        guard let handle = db, let cStr = sqlite3_errmsg(handle) else {
            return "Unknown SQLite error"
        }
        return String(cString: cStr)
    }

    private func makeError(code: Int32, context: String) -> MarioDatabaseError {
        MarioDatabaseError.sqlFailed(context: context, code: code, message: currentErrorMessage())
    }

    private static func resolveDatabasePath(_ customPath: String?) throws -> String {
        if let explicit = customPath?.trimmingCharacters(in: .whitespacesAndNewlines), !explicit.isEmpty {
            if explicit == ":memory:" {
                return explicit
            }
            let url = URL(fileURLWithPath: (explicit as NSString).expandingTildeInPath)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            return url.path
        }

        if let envPath = ProcessInfo.processInfo.environment["SUPER_MARIO_DB_PATH"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !envPath.isEmpty {
            if envPath == ":memory:" {
                return envPath
            }
            let url = URL(fileURLWithPath: (envPath as NSString).expandingTildeInPath)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            return url.path
        }

        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        let dir = appSupport.appendingPathComponent("SuperMarioBros", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("super_mario.sqlite3", isDirectory: false).path
    }

    private static func isoTimestampNow() -> String {
        Date().ISO8601Format()
    }
}
