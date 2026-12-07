import Foundation
import SQLite3
import PvZ2Core

private let SQLITE_TRANSIENT_PVZ2 = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public struct StageClearRecord: Codable, Sendable, Equatable {
    public let stageID: String
    public let clearCount: Int
    public let bestSeconds: Double
    public let updatedAtISO: String
}

public final class ProfileDatabase: @unchecked Sendable {
    public let dbPath: String
    private var db: OpaquePointer?
    private let lock = NSLock()

    public static func defaultDatabasePath() -> String {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = appSupport.appendingPathComponent("PlantsVsZombies2", isDirectory: true)
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("pvz2.sqlite3").path
    }

    public init(path: String? = nil) {
        self.dbPath = path ?? Self.defaultDatabasePath()
        openAndMigrate()
    }

    deinit {
        checkpointAndClose()
    }

    public func checkpointAndClose() {
        lock.lock()
        defer { lock.unlock() }
        guard let handle = db else { return }
        sqlite3_exec(handle, "PRAGMA wal_checkpoint(TRUNCATE);", nil, nil, nil)
        sqlite3_close(handle)
        self.db = nil
    }

    private func openAndMigrate() {
        lock.lock()
        defer { lock.unlock() }

        if sqlite3_open(dbPath, &db) != SQLITE_OK {
            return
        }
        execSQL("PRAGMA journal_mode=WAL;")
        execSQL("PRAGMA synchronous=NORMAL;")
        execSQL("""
        CREATE TABLE IF NOT EXISTS kv_state (
            key TEXT PRIMARY KEY,
            json_value TEXT NOT NULL,
            updated_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS stage_clears (
            stage_id TEXT PRIMARY KEY,
            clear_count INTEGER NOT NULL DEFAULT 1,
            best_seconds REAL NOT NULL,
            updated_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS stage_jump_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            stage_id TEXT NOT NULL,
            cheats_summary TEXT NOT NULL,
            jumped_at TEXT NOT NULL
        );
        """)
    }

    private func execSQL(_ sql: String) {
        guard let db else { return }
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    public func saveProfile(_ profile: PlayerProfileState) {
        guard let data = try? JSONEncoder().encode(profile),
              let json = String(data: data, encoding: .utf8) else { return }
        upsertKV(key: "player_profile_v1", json: json)
    }

    public func loadProfile() -> PlayerProfileState {
        guard let json = readKV(key: "player_profile_v1"),
              let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(PlayerProfileState.self, from: data) else {
            return PlayerProfileState()
        }
        return decoded
    }

    public func recordStageClear(stageID: String, clearSeconds: Double) {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return }

        let now = ISO8601DateFormatter().string(from: Date())
        let sql = """
        INSERT INTO stage_clears (stage_id, clear_count, best_seconds, updated_at)
        VALUES (?1, 1, ?2, ?3)
        ON CONFLICT(stage_id) DO UPDATE SET
            clear_count = clear_count + 1,
            best_seconds = MIN(best_seconds, excluded.best_seconds),
            updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, stageID, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_bind_double(stmt, 2, clearSeconds)
            sqlite3_bind_text(stmt, 3, now, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    public func recordStageJump(stageID: String, trainer: TrainerState) {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return }

        let now = ISO8601DateFormatter().string(from: Date())
        let summary = "sun=\(trainer.infiniteSun),pf=\(trainer.infinitePlantFood),tier5=\(trainer.allPlantsMaxTier),spd=\(trainer.speedMultiplier)x"
        let sql = "INSERT INTO stage_jump_history (stage_id, cheats_summary, jumped_at) VALUES (?1, ?2, ?3);"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, stageID, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_bind_text(stmt, 2, summary, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_bind_text(stmt, 3, now, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    public func listStageClears() -> [StageClearRecord] {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return [] }

        var records: [StageClearRecord] = []
        let sql = "SELECT stage_id, clear_count, best_seconds, updated_at FROM stage_clears ORDER BY stage_id ASC;"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                let sid = String(cString: sqlite3_column_text(stmt, 0))
                let count = Int(sqlite3_column_int(stmt, 1))
                let best = sqlite3_column_double(stmt, 2)
                let ts = String(cString: sqlite3_column_text(stmt, 3))
                records.append(StageClearRecord(stageID: sid, clearCount: count, bestSeconds: best, updatedAtISO: ts))
            }
        }
        sqlite3_finalize(stmt)
        return records
    }

    private func upsertKV(key: String, json: String) {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return }

        let now = ISO8601DateFormatter().string(from: Date())
        let sql = """
        INSERT INTO kv_state (key, json_value, updated_at)
        VALUES (?1, ?2, ?3)
        ON CONFLICT(key) DO UPDATE SET json_value = excluded.json_value, updated_at = excluded.updated_at;
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, key, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_bind_text(stmt, 2, json, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_bind_text(stmt, 3, now, -1, SQLITE_TRANSIENT_PVZ2)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    private func readKV(key: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { return nil }

        let sql = "SELECT json_value FROM kv_state WHERE key = ?1 LIMIT 1;"
        var stmt: OpaquePointer?
        var out: String?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, key, -1, SQLITE_TRANSIENT_PVZ2)
            if sqlite3_step(stmt) == SQLITE_ROW, let ptr = sqlite3_column_text(stmt, 0) {
                out = String(cString: ptr)
            }
        }
        sqlite3_finalize(stmt)
        return out
    }
}
