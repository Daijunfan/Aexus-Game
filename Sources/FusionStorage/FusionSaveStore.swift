import Foundation
import SQLite3
import FusionCore

private let SQLITE_TRANSIENT_DESTRUCTOR = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public struct FusionProfileSnapshot: Codable, Sendable {
    public var coins: Int
    public var diamonds: Int
    public var highestEndlessFlags: Int
    public var lastStageId: String
    public var completedStageIds: Set<String>
    public var discoveredPlantIds: Set<String>

    public init(
        coins: Int = 3000,
        diamonds: Int = 25,
        highestEndlessFlags: Int = 0,
        lastStageId: String = "adv_1_1",
        completedStageIds: Set<String> = [],
        discoveredPlantIds: Set<String> = []
    ) {
        self.coins = coins
        self.diamonds = diamonds
        self.highestEndlessFlags = highestEndlessFlags
        self.lastStageId = lastStageId
        self.completedStageIds = completedStageIds
        self.discoveredPlantIds = discoveredPlantIds
    }
}

public final class FusionSaveStore: @unchecked Sendable {
    private var db: OpaquePointer?
    public let databasePath: String

    public init(inMemory: Bool = false, customPath: String? = nil) {
        if inMemory {
            self.databasePath = ":memory:"
        } else if let customPath {
            self.databasePath = customPath
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let dir = appSupport.appendingPathComponent("PvZFusion", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.databasePath = dir.appendingPathComponent("pvz_fusion.sqlite3").path
        }

        if sqlite3_open(self.databasePath, &db) == SQLITE_OK {
            exec("PRAGMA journal_mode=WAL;")
            exec("PRAGMA synchronous=NORMAL;")
            createTables()
        }
    }

    deinit {
        if let db {
            sqlite3_close(db)
        }
    }

    private func createTables() {
        exec("""
        CREATE TABLE IF NOT EXISTS profile_state (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            coins INTEGER NOT NULL DEFAULT 3000,
            diamonds INTEGER NOT NULL DEFAULT 25,
            highest_endless_flags INTEGER NOT NULL DEFAULT 0,
            last_stage_id TEXT NOT NULL DEFAULT 'adv_1_1'
        );
        INSERT OR IGNORE INTO profile_state (id, coins, diamonds, highest_endless_flags, last_stage_id)
        VALUES (1, 3000, 25, 0, 'adv_1_1');

        CREATE TABLE IF NOT EXISTS completed_stages (
            stage_id TEXT PRIMARY KEY,
            best_flags INTEGER NOT NULL DEFAULT 1,
            completed_at REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS discovered_recipes (
            plant_id TEXT PRIMARY KEY,
            fusion_count INTEGER NOT NULL DEFAULT 1,
            discovered_at REAL NOT NULL
        );

        CREATE TABLE IF NOT EXISTS stage_jump_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            stage_id TEXT NOT NULL,
            jumped_at REAL NOT NULL
        );
        """)
    }

    private func exec(_ sql: String) {
        guard let db else { return }
        sqlite3_exec(db, sql, nil, nil, nil)
    }

    public func loadSnapshot() -> FusionProfileSnapshot {
        var snap = FusionProfileSnapshot()
        guard let db else { return snap }

        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT coins, diamonds, highest_endless_flags, last_stage_id FROM profile_state WHERE id = 1;", -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                snap.coins = Int(sqlite3_column_int64(stmt, 0))
                snap.diamonds = Int(sqlite3_column_int64(stmt, 1))
                snap.highestEndlessFlags = Int(sqlite3_column_int64(stmt, 2))
                if let cStr = sqlite3_column_text(stmt, 3) {
                    snap.lastStageId = String(cString: cStr)
                }
            }
        }
        sqlite3_finalize(stmt)

        if sqlite3_prepare_v2(db, "SELECT stage_id FROM completed_stages;", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cStr = sqlite3_column_text(stmt, 0) {
                    snap.completedStageIds.insert(String(cString: cStr))
                }
            }
        }
        sqlite3_finalize(stmt)

        if sqlite3_prepare_v2(db, "SELECT plant_id FROM discovered_recipes;", -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cStr = sqlite3_column_text(stmt, 0) {
                    snap.discoveredPlantIds.insert(String(cString: cStr))
                }
            }
        }
        sqlite3_finalize(stmt)

        // Seed starter discovered fusions so Almanac immediately showcases rich examples alongside undiscovered ones
        for base in PlantCatalog.basePlants { snap.discoveredPlantIds.insert(base.id) }
        for cat in PlantCatalog.catalystItems { snap.discoveredPlantIds.insert(cat.id) }
        return snap
    }

    public func saveCurrencyAndStage(coins: Int, diamonds: Int, lastStageId: String, endlessFlags: Int = 0) {
        guard let db else { return }
        var stmt: OpaquePointer?
        let sql = """
        UPDATE profile_state
        SET coins = ?, diamonds = ?, last_stage_id = ?, highest_endless_flags = MAX(highest_endless_flags, ?)
        WHERE id = 1;
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int64(stmt, 1, Int64(coins))
            sqlite3_bind_int64(stmt, 2, Int64(diamonds))
            sqlite3_bind_text(stmt, 3, lastStageId, -1, SQLITE_TRANSIENT_DESTRUCTOR)
            sqlite3_bind_int64(stmt, 4, Int64(endlessFlags))
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    public func recordDiscoveredPlant(_ plantId: String) {
        guard let db else { return }
        var stmt: OpaquePointer?
        let sql = """
        INSERT INTO discovered_recipes (plant_id, fusion_count, discovered_at)
        VALUES (?, 1, ?)
        ON CONFLICT(plant_id) DO UPDATE SET fusion_count = fusion_count + 1;
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, plantId, -1, SQLITE_TRANSIENT_DESTRUCTOR)
            sqlite3_bind_double(stmt, 2, Date().timeIntervalSince1970)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    public func recordStageCompleted(_ stageId: String, flags: Int) {
        guard let db else { return }
        var stmt: OpaquePointer?
        let sql = """
        INSERT INTO completed_stages (stage_id, best_flags, completed_at)
        VALUES (?, ?, ?)
        ON CONFLICT(stage_id) DO UPDATE SET best_flags = MAX(best_flags, excluded.best_flags), completed_at = excluded.completed_at;
        """
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, stageId, -1, SQLITE_TRANSIENT_DESTRUCTOR)
            sqlite3_bind_int64(stmt, 2, Int64(flags))
            sqlite3_bind_double(stmt, 3, Date().timeIntervalSince1970)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    public func recordStageJump(_ stageId: String) {
        guard let db else { return }
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "INSERT INTO stage_jump_history (stage_id, jumped_at) VALUES (?, ?);", -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, stageId, -1, SQLITE_TRANSIENT_DESTRUCTOR)
            sqlite3_bind_double(stmt, 2, Date().timeIntervalSince1970)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }
}
