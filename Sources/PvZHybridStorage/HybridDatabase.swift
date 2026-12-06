import Foundation
import SQLite3
import PvZHybridCore

public final class HybridDatabase: @unchecked Sendable {
    public let databasePath: String
    private var db: OpaquePointer?
    private let lock = NSLock()

    public static var defaultDatabasePath: String {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("PvZHybrid", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("hybrid_save.sqlite3").path
    }

    public init(path: String? = nil) {
        self.databasePath = path ?? Self.defaultDatabasePath
        openAndMigrate()
    }

    deinit {
        lock.lock()
        if let db {
            _ = sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
            sqlite3_close(db)
        }
        lock.unlock()
    }

    public func checkpointWAL() {
        lock.lock()
        defer { lock.unlock() }
        if let db {
            _ = sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
        }
    }

    private func openAndMigrate() {
        lock.lock()
        defer { lock.unlock() }

        if databasePath != ":memory:" {
            let parent = (databasePath as NSString).deletingLastPathComponent
            if !parent.isEmpty {
                try? FileManager.default.createDirectory(atPath: parent, withIntermediateDirectories: true)
            }
        }

        if sqlite3_open(databasePath, &db) != SQLITE_OK {
            _ = sqlite3_open(":memory:", &db)
        }
        execSQL("PRAGMA journal_mode=WAL;")
        execSQL("PRAGMA synchronous=NORMAL;")
        execSQL("""
        CREATE TABLE IF NOT EXISTS profile_kv (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS unlocked_plants (
            plant_id TEXT PRIMARY KEY,
            unlocked_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS completed_stages (
            stage_id TEXT PRIMARY KEY,
            best_time REAL NOT NULL,
            completed_at REAL NOT NULL
        );
        CREATE TABLE IF NOT EXISTS stage_jump_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            stage_id TEXT NOT NULL,
            mode TEXT NOT NULL,
            jumped_at REAL NOT NULL
        );
        """)

        let now = String(Date().timeIntervalSince1970)
        for starter in HybridCatalog.starterUnlockedPlants {
            execBound("INSERT OR IGNORE INTO unlocked_plants (plant_id, unlocked_at) VALUES (?, ?);", [starter.rawValue, now])
        }
    }

    private func execSQL(_ sql: String) {
        guard let db else { return }
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    private func execBound(_ sql: String, _ params: [String]) {
        guard let db else { return }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (idx, val) in params.enumerated() {
            sqlite3_bind_text(stmt, Int32(idx + 1), (val as NSString).utf8String, -1, transient)
        }
        _ = sqlite3_step(stmt)
    }

    private func queryScalar(_ key: String, default fallback: String) -> String {
        guard let db else { return fallback }
        var stmt: OpaquePointer?
        let sql = "SELECT value FROM profile_kv WHERE key = ? LIMIT 1;"
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return fallback }
        defer { sqlite3_finalize(stmt) }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(stmt, 1, (key as NSString).utf8String, -1, transient)
        if sqlite3_step(stmt) == SQLITE_ROW, let cStr = sqlite3_column_text(stmt, 0) {
            return String(cString: cStr)
        }
        return fallback
    }

    private func setScalar(_ key: String, value: String) {
        execBound("INSERT OR REPLACE INTO profile_kv (key, value) VALUES (?, ?);", [key, value])
    }

    public func loadProfile() -> PlayerProfileSnapshot {
        lock.lock()
        defer { lock.unlock() }

        let coins = Int(queryScalar("coins", default: "1200")) ?? 1200
        let diamonds = Int(queryScalar("diamonds", default: "3")) ?? 3
        let highestAdv = Int(queryScalar("highest_adv_index", default: "0")) ?? 0
        let bestEndless = Int(queryScalar("best_endless_flags", default: "0")) ?? 0
        let totalKills = Int(queryScalar("total_kills", default: "0")) ?? 0
        let totalBoxes = Int(queryScalar("total_boxes", default: "0")) ?? 0
        let lastStage = queryScalar("last_stage_id", default: "adv_1_1")
        var savedCheats = LiveCheatState()
        let cheatJSON = queryScalar("saved_cheats_json", default: "")
        if let d = cheatJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(LiveCheatState.self, from: d) {
            savedCheats = decoded
        }

        var unlocked = HybridCatalog.starterUnlockedPlants
        if let db {
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "SELECT plant_id FROM unlocked_plants;", -1, &stmt, nil) == SQLITE_OK {
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let cStr = sqlite3_column_text(stmt, 0),
                       let pid = HybridPlantID(rawValue: String(cString: cStr)) {
                        unlocked.insert(pid)
                    }
                }
                sqlite3_finalize(stmt)
            }
        }

        var completed = Set<String>()
        if let db {
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, "SELECT stage_id FROM completed_stages;", -1, &stmt, nil) == SQLITE_OK {
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let cStr = sqlite3_column_text(stmt, 0) {
                        completed.insert(String(cString: cStr))
                    }
                }
                sqlite3_finalize(stmt)
            }
        }

        return PlayerProfileSnapshot(
            highestAdventureIndex: highestAdv,
            coins: coins,
            diamonds: diamonds,
            endlessBestFlags: bestEndless,
            totalZombiesDefeated: totalKills,
            totalBlindBoxesOpened: totalBoxes,
            unlockedPlants: unlocked,
            completedStageIDs: completed,
            savedCheats: savedCheats,
            lastStageID: lastStage
        )
    }

    public func saveProfile(_ record: PlayerProfileSnapshot) {
        lock.lock()
        defer { lock.unlock() }

        execSQL("BEGIN IMMEDIATE TRANSACTION;")
        setScalar("coins", value: String(record.coins))
        setScalar("diamonds", value: String(record.diamonds))
        setScalar("highest_adv_index", value: String(record.highestAdventureIndex))
        setScalar("best_endless_flags", value: String(record.endlessBestFlags))
        setScalar("total_kills", value: String(record.totalZombiesDefeated))
        setScalar("total_boxes", value: String(record.totalBlindBoxesOpened))
        setScalar("last_stage_id", value: record.lastStageID)
        if let d = try? JSONEncoder().encode(record.savedCheats),
           let s = String(data: d, encoding: .utf8) {
            setScalar("saved_cheats_json", value: s)
        }

        let now = String(Date().timeIntervalSince1970)
        execSQL("DELETE FROM unlocked_plants;")
        for pid in record.unlockedPlants.union(HybridCatalog.starterUnlockedPlants) {
            execBound("INSERT OR IGNORE INTO unlocked_plants (plant_id, unlocked_at) VALUES (?, ?);", [pid.rawValue, now])
        }
        for sid in record.completedStageIDs {
            execBound("INSERT OR IGNORE INTO completed_stages (stage_id, best_time, completed_at) VALUES (?, ?, ?);", [sid, "0", now])
        }
        execSQL("COMMIT;")
        if let db {
            _ = sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
        }
    }

    public func saveEndlessCheckpoint(_ checkpoint: EndlessRunCheckpoint?) {
        lock.lock()
        defer { lock.unlock() }
        guard let checkpoint,
              let data = try? JSONEncoder().encode(checkpoint),
              let json = String(data: data, encoding: .utf8) else {
            execBound("DELETE FROM profile_kv WHERE key = ?;", ["endless_checkpoint_json"])
            if let db {
                _ = sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
            }
            return
        }
        setScalar("endless_checkpoint_json", value: json)
        if let db {
            _ = sqlite3_wal_checkpoint_v2(db, nil, SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
        }
    }

    public func loadEndlessCheckpoint() -> EndlessRunCheckpoint? {
        lock.lock()
        defer { lock.unlock() }
        let raw = queryScalar("endless_checkpoint_json", default: "")
        guard !raw.isEmpty, let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(EndlessRunCheckpoint.self, from: data)
    }

    public func logStageJump(_ stageID: String) {
        let mode = StageCatalog.stage(byID: stageID)?.mode ?? .adventure
        recordStageJump(stageID: stageID, mode: mode)
    }

    public func recordStageJump(stageID: String, mode: GameModeKind) {
        lock.lock()
        defer { lock.unlock() }
        let now = String(Date().timeIntervalSince1970)
        execBound("INSERT INTO stage_jump_history (stage_id, mode, jumped_at) VALUES (?, ?, ?);", [stageID, mode.rawValue, now])
    }
}
