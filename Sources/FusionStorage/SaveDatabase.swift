import Foundation
import SQLite3
import FusionCore

// MARK: - SQLite3 WAL Persistent Save Database

public struct PlayerProfileRecord: Codable, Sendable {
    public var coins: Int
    public var diamonds: Int
    public var lastLevelId: String
    public var endlessBestFlags: Int
    public var totalFusionsCount: Int
    public var totalZombiesSlain: Int
    public var completedLevels: Set<String>
    public var discoveredRecipes: Set<String>
    public var savedTrainer: TrainerState

    public init(
        coins: Int = 2500,
        diamonds: Int = 50,
        lastLevelId: String = "adv_1-1",
        endlessBestFlags: Int = 0,
        totalFusionsCount: Int = 0,
        totalZombiesSlain: Int = 0,
        completedLevels: Set<String> = [],
        discoveredRecipes: Set<String> = ["pea_sunflower", "cherry_shooter", "sun_nut"],
        savedTrainer: TrainerState = TrainerState()
    ) {
        self.coins = coins
        self.diamonds = diamonds
        self.lastLevelId = lastLevelId
        self.endlessBestFlags = endlessBestFlags
        self.totalFusionsCount = totalFusionsCount
        self.totalZombiesSlain = totalZombiesSlain
        self.completedLevels = completedLevels
        self.discoveredRecipes = discoveredRecipes
        self.savedTrainer = savedTrainer
    }
}

public final class SaveDatabase: @unchecked Sendable {
    public let databasePath: String
    private var db: OpaquePointer?
    private let lock = NSLock()

    public static func defaultDatabaseURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("PvZFusion", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("pvz_fusion.sqlite3")
    }

    public init(path: String? = nil) throws {
        let resolved = path ?? Self.defaultDatabaseURL().path
        self.databasePath = resolved
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(resolved, &handle, flags, nil) != SQLITE_OK {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "sqlite3_open_v2 failed"
            if let h = handle { sqlite3_close(h) }
            throw NSError(domain: "FusionStorage", code: 1, userInfo: [NSLocalizedDescriptionKey: msg])
        }
        self.db = handle
        try configureSchema()
    }

    deinit {
        if let db {
            sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
            sqlite3_close(db)
        }
    }

    private func configureSchema() throws {
        let sql = """
        PRAGMA journal_mode = WAL;
        PRAGMA synchronous = NORMAL;

        CREATE TABLE IF NOT EXISTS profile_kv (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS discovered_fusions (
            plant_id TEXT PRIMARY KEY,
            discovered_at REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS completed_levels (
            level_id TEXT PRIMARY KEY,
            best_flags INTEGER NOT NULL DEFAULT 1,
            completed_at REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS stage_jump_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            level_id TEXT NOT NULL,
            jumped_at REAL NOT NULL
        );
        """
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, sql, nil, nil, &errMsg) != SQLITE_OK {
            let str = errMsg.map { String(cString: $0) } ?? "Schema error"
            if let errMsg { sqlite3_free(errMsg) }
            throw NSError(domain: "FusionStorage", code: 2, userInfo: [NSLocalizedDescriptionKey: str])
        }
    }

    public func loadProfile() -> PlayerProfileRecord {
        lock.lock()
        defer { lock.unlock() }
        var record = PlayerProfileRecord()
        if let raw = queryKV("profile_json"),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(PlayerProfileRecord.self, from: data) {
            record = decoded
        }
        for fid in queryStringColumn("SELECT plant_id FROM discovered_fusions;") {
            record.discoveredRecipes.insert(fid)
        }
        for lid in queryStringColumn("SELECT level_id FROM completed_levels;") {
            record.completedLevels.insert(lid)
        }
        return record
    }

    public func saveProfile(_ record: PlayerProfileRecord) {
        lock.lock()
        defer { lock.unlock() }
        if let data = try? JSONEncoder().encode(record),
           let json = String(data: data, encoding: .utf8) {
            upsertKV(key: "profile_json", value: json)
        }
        let now = Date().timeIntervalSince1970
        for fid in record.discoveredRecipes {
            execPrepared("INSERT OR IGNORE INTO discovered_fusions (plant_id, discovered_at) VALUES (?, ?);", text: fid, doubleVal: now)
        }
        for lid in record.completedLevels {
            execPrepared("INSERT OR REPLACE INTO completed_levels (level_id, best_flags, completed_at) VALUES (?, 1, ?);", text: lid, doubleVal: now)
        }
    }

    public func logStageJump(_ levelId: String) {
        lock.lock()
        defer { lock.unlock() }
        execPrepared("INSERT INTO stage_jump_history (level_id, jumped_at) VALUES (?, ?);", text: levelId, doubleVal: Date().timeIntervalSince1970)
    }

    public func recentStageJumps(limit: Int = 10) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return queryStringColumn("SELECT level_id FROM stage_jump_history ORDER BY id DESC LIMIT \(max(1, limit));")
    }

    private var sqliteTransient: sqlite3_destructor_type {
        unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    }

    private func queryKV(_ key: String) -> String? {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, "SELECT value FROM profile_kv WHERE key = ? LIMIT 1;", -1, &stmt, nil) == SQLITE_OK else {
            return nil
        }
        _ = key.withCString { cKey in
            sqlite3_bind_text(stmt, 1, cKey, -1, sqliteTransient)
        }
        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            return String(cString: cStr)
        }
        return nil
    }

    private func upsertKV(key: String, value: String) {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO profile_kv (key, value) VALUES (?, ?);", -1, &stmt, nil) == SQLITE_OK else {
            return
        }
        _ = key.withCString { cKey in
            sqlite3_bind_text(stmt, 1, cKey, -1, sqliteTransient)
        }
        _ = value.withCString { cVal in
            sqlite3_bind_text(stmt, 2, cVal, -1, sqliteTransient)
        }
        _ = sqlite3_step(stmt)
    }

    private func execPrepared(_ sql: String, text: String, doubleVal: Double) {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        _ = text.withCString { cTxt in
            sqlite3_bind_text(stmt, 1, cTxt, -1, sqliteTransient)
        }
        sqlite3_bind_double(stmt, 2, doubleVal)
        _ = sqlite3_step(stmt)
    }

    private func queryStringColumn(_ sql: String) -> [String] {
        var stmt: OpaquePointer?
        defer { sqlite3_finalize(stmt) }
        var out: [String] = []
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return out }
        while sqlite3_step(stmt) == SQLITE_ROW {
            if let cStr = sqlite3_column_text(stmt, 0) {
                out.append(String(cString: cStr))
            }
        }
        return out
    }
}
