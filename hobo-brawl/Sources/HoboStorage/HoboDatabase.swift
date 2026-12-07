import Foundation
import HoboCore
import SQLite3

public enum HoboDatabaseError: Error, LocalizedError, Sendable, Equatable {
    case openFailed(path: String, code: Int32, message: String)
    case directoryCreationFailed(path: String, reason: String)
    case prepareFailed(sql: String, code: Int32, message: String)
    case bindFailed(index: Int32, code: Int32, message: String)
    case executionFailed(sql: String, code: Int32, message: String)
    case stepFailed(code: Int32, message: String)
    case databaseClosed

    public var errorDescription: String? {
        switch self {
        case let .openFailed(path, code, message):
            return "Failed to open Hobo SQLite database at '\(path)' (code \(code)): \(message)"
        case let .directoryCreationFailed(path, reason):
            return "Failed to create database directory '\(path)': \(reason)"
        case let .prepareFailed(sql, code, message):
            return "Failed to prepare SQL '\(sql)' (code \(code)): \(message)"
        case let .bindFailed(index, code, message):
            return "Failed to bind parameter #\(index) (code \(code)): \(message)"
        case let .executionFailed(sql, code, message):
            return "Failed to execute SQL '\(sql)' (code \(code)): \(message)"
        case let .stepFailed(code, message):
            return "Failed to step SQLite statement (code \(code)): \(message)"
        case .databaseClosed:
            return "Hobo SQLite database connection is already closed."
        }
    }
}

public final class HoboDatabase: @unchecked Sendable {
    public let databasePath: String

    private let lock = NSLock()
    private var db: OpaquePointer?

    private static var sqliteTransient: sqlite3_destructor_type {
        unsafeBitCast(Int(-1), to: sqlite3_destructor_type.self)
    }

    /// 默认路径：~/Library/Application Support/HoboBrawl/hobo.sqlite3（自动开启 WAL 模式并建表）
    public init(customPath: String? = nil) throws {
        let resolvedPath = try Self.resolveDatabasePath(customPath: customPath)
        self.databasePath = resolvedPath

        var rawHandle: OpaquePointer?
        let openFlags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let openCode = sqlite3_open_v2(resolvedPath, &rawHandle, openFlags, nil)
        guard openCode == SQLITE_OK, let handle = rawHandle else {
            let message = Self.lastErrorMessage(rawHandle)
            if let rawHandle {
                _ = sqlite3_close_v2(rawHandle)
            }
            throw HoboDatabaseError.openFailed(path: resolvedPath, code: openCode, message: message)
        }

        self.db = handle

        do {
            _ = sqlite3_busy_timeout(handle, 5_000)
            try Self.configurePragmasAndSchema(on: handle)
        } catch {
            _ = sqlite3_close_v2(handle)
            self.db = nil
            throw error
        }
    }

    deinit {
        if let handle = db {
            _ = sqlite3_close_v2(handle)
            db = nil
        }
    }

    public func close() {
        lock.lock()
        defer { lock.unlock() }
        if let handle = db {
            _ = sqlite3_close_v2(handle)
            db = nil
        }
    }

    public func journalMode() throws -> String {
        try withConnection { handle in
            let sql = "PRAGMA journal_mode;"
            var stmt: OpaquePointer?
            let prepCode = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
            guard prepCode == SQLITE_OK, let statement = stmt else {
                throw HoboDatabaseError.prepareFailed(
                    sql: sql,
                    code: prepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
            defer { _ = sqlite3_finalize(statement) }

            let stepCode = sqlite3_step(statement)
            if stepCode == SQLITE_ROW {
                return Self.columnString(statement, index: 0).lowercased()
            } else if stepCode == SQLITE_DONE {
                return ""
            } else {
                throw HoboDatabaseError.stepFailed(
                    code: stepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
        }
    }

    public func loadProgress() throws -> HoboSavedProgress {
        try withConnection { handle in
            let sql = """
            SELECT
                unlocked_combos_json,
                unlocked_passwords_json,
                highest_section_reached,
                superhobo_unlocked,
                preferred_difficulty,
                total_kills,
                total_campaign_clears
            FROM hobo_saved_progress
            WHERE id = 1
            LIMIT 1;
            """

            var stmt: OpaquePointer?
            let prepCode = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
            guard prepCode == SQLITE_OK, let statement = stmt else {
                throw HoboDatabaseError.prepareFailed(
                    sql: sql,
                    code: prepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
            defer { _ = sqlite3_finalize(statement) }

            let stepCode = sqlite3_step(statement)
            if stepCode == SQLITE_ROW {
                let combosRaw = Self.columnString(statement, index: 0)
                let passwordsRaw = Self.columnString(statement, index: 1)
                let highestSection = max(0, Int(sqlite3_column_int64(statement, 2)))
                let superhoboUnlocked = sqlite3_column_int64(statement, 3) != 0
                let difficultyRaw = Self.columnString(statement, index: 4)
                let totalKills = max(0, Int(sqlite3_column_int64(statement, 5)))
                let totalClears = max(0, Int(sqlite3_column_int64(statement, 6)))

                let decodedCombos = Self.decodeCombos(from: combosRaw)
                let decodedPasswords = Self.decodeStringSet(from: passwordsRaw)
                let difficulty = HoboDifficulty(rawValue: difficultyRaw.lowercased()) ?? .normal

                return HoboSavedProgress(
                    unlockedCombos: decodedCombos,
                    unlockedPasswords: decodedPasswords,
                    highestSectionReached: highestSection,
                    superhoboUnlocked: superhoboUnlocked,
                    preferredDifficulty: difficulty,
                    totalKills: totalKills,
                    totalCampaignClears: totalClears
                )
            } else if stepCode == SQLITE_DONE {
                return HoboSavedProgress()
            } else {
                throw HoboDatabaseError.stepFailed(
                    code: stepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
        }
    }

    public func saveProgress(_ progress: HoboSavedProgress) throws {
        try withConnection { handle in
            let sql = """
            INSERT INTO hobo_saved_progress (
                id,
                unlocked_combos_json,
                unlocked_passwords_json,
                highest_section_reached,
                superhobo_unlocked,
                preferred_difficulty,
                total_kills,
                total_campaign_clears,
                updated_at_iso
            ) VALUES (1, ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8)
            ON CONFLICT(id) DO UPDATE SET
                unlocked_combos_json = excluded.unlocked_combos_json,
                unlocked_passwords_json = excluded.unlocked_passwords_json,
                highest_section_reached = excluded.highest_section_reached,
                superhobo_unlocked = excluded.superhobo_unlocked,
                preferred_difficulty = excluded.preferred_difficulty,
                total_kills = excluded.total_kills,
                total_campaign_clears = excluded.total_campaign_clears,
                updated_at_iso = excluded.updated_at_iso;
            """

            var stmt: OpaquePointer?
            let prepCode = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
            guard prepCode == SQLITE_OK, let statement = stmt else {
                throw HoboDatabaseError.prepareFailed(
                    sql: sql,
                    code: prepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
            defer { _ = sqlite3_finalize(statement) }

            let combosJSON = Self.encodeStringArray(progress.unlockedCombos.map(\.rawValue).sorted())
            let passwordsJSON = Self.encodeStringArray(progress.unlockedPasswords.sorted())
            let clampedSection = max(0, progress.highestSectionReached)
            let superhoboFlag: Int64 = progress.superhoboUnlocked ? 1 : 0
            let difficultyRaw = progress.preferredDifficulty.rawValue
            let clampedKills = max(0, progress.totalKills)
            let clampedClears = max(0, progress.totalCampaignClears)
            let nowISO = Self.currentISOTimestamp()

            try Self.bindText(combosJSON, at: 1, in: statement, handle: handle)
            try Self.bindText(passwordsJSON, at: 2, in: statement, handle: handle)
            try Self.bindInt64(Int64(clampedSection), at: 3, in: statement, handle: handle)
            try Self.bindInt64(superhoboFlag, at: 4, in: statement, handle: handle)
            try Self.bindText(difficultyRaw, at: 5, in: statement, handle: handle)
            try Self.bindInt64(Int64(clampedKills), at: 6, in: statement, handle: handle)
            try Self.bindInt64(Int64(clampedClears), at: 7, in: statement, handle: handle)
            try Self.bindText(nowISO, at: 8, in: statement, handle: handle)

            let stepCode = sqlite3_step(statement)
            guard stepCode == SQLITE_DONE else {
                throw HoboDatabaseError.stepFailed(
                    code: stepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
        }
    }

    public func recordHighScore(
        score: Int,
        difficulty: HoboDifficulty,
        sectionsCleared: Int,
        kills: Int
    ) throws {
        try withConnection { handle in
            let sql = """
            INSERT INTO hobo_high_scores (
                score,
                difficulty,
                sections_cleared,
                kills,
                recorded_at_iso
            ) VALUES (?1, ?2, ?3, ?4, ?5);
            """

            var stmt: OpaquePointer?
            let prepCode = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
            guard prepCode == SQLITE_OK, let statement = stmt else {
                throw HoboDatabaseError.prepareFailed(
                    sql: sql,
                    code: prepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
            defer { _ = sqlite3_finalize(statement) }

            let clampedScore = max(0, score)
            let clampedSections = max(0, sectionsCleared)
            let clampedKills = max(0, kills)
            let recordedAtISO = Self.currentISOTimestamp()

            try Self.bindInt64(Int64(clampedScore), at: 1, in: statement, handle: handle)
            try Self.bindText(difficulty.rawValue, at: 2, in: statement, handle: handle)
            try Self.bindInt64(Int64(clampedSections), at: 3, in: statement, handle: handle)
            try Self.bindInt64(Int64(clampedKills), at: 4, in: statement, handle: handle)
            try Self.bindText(recordedAtISO, at: 5, in: statement, handle: handle)

            let stepCode = sqlite3_step(statement)
            guard stepCode == SQLITE_DONE else {
                throw HoboDatabaseError.stepFailed(
                    code: stepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
        }
    }

    public func topHighScores(limit: Int = 10) throws -> [HoboHighScoreEntry] {
        guard limit > 0 else {
            return []
        }

        return try withConnection { handle in
            let sql = """
            SELECT
                id,
                score,
                difficulty,
                sections_cleared,
                kills,
                recorded_at_iso
            FROM hobo_high_scores
            ORDER BY
                score DESC,
                sections_cleared DESC,
                kills DESC,
                id ASC
            LIMIT ?1;
            """

            var stmt: OpaquePointer?
            let prepCode = sqlite3_prepare_v2(handle, sql, -1, &stmt, nil)
            guard prepCode == SQLITE_OK, let statement = stmt else {
                throw HoboDatabaseError.prepareFailed(
                    sql: sql,
                    code: prepCode,
                    message: Self.lastErrorMessage(handle)
                )
            }
            defer { _ = sqlite3_finalize(statement) }

            try Self.bindInt64(Int64(limit), at: 1, in: statement, handle: handle)

            var entries: [HoboHighScoreEntry] = []
            while true {
                let stepCode = sqlite3_step(statement)
                if stepCode == SQLITE_ROW {
                    let rowID = Int(sqlite3_column_int64(statement, 0))
                    let score = Int(sqlite3_column_int64(statement, 1))
                    let diffRaw = Self.columnString(statement, index: 2)
                    let sectionsCleared = Int(sqlite3_column_int64(statement, 3))
                    let kills = Int(sqlite3_column_int64(statement, 4))
                    let recordedAtISO = Self.columnString(statement, index: 5)
                    let difficulty = HoboDifficulty(rawValue: diffRaw.lowercased()) ?? .normal

                    entries.append(
                        HoboHighScoreEntry(
                            id: rowID,
                            score: score,
                            difficulty: difficulty,
                            sectionsCleared: sectionsCleared,
                            kills: kills,
                            recordedAtISO: recordedAtISO
                        )
                    )
                } else if stepCode == SQLITE_DONE {
                    break
                } else {
                    throw HoboDatabaseError.stepFailed(
                        code: stepCode,
                        message: Self.lastErrorMessage(handle)
                    )
                }
            }

            return entries
        }
    }

    // MARK: - Internal Helpers

    private func withConnection<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }
        guard let handle = db else {
            throw HoboDatabaseError.databaseClosed
        }
        return try body(handle)
    }

    private static func resolveDatabasePath(customPath: String?) throws -> String {
        if let rawCustom = customPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawCustom.isEmpty {
            if rawCustom == ":memory:" || rawCustom.hasPrefix("file:") {
                return rawCustom
            }
            let expanded = (rawCustom as NSString).expandingTildeInPath
            let fileURL = URL(fileURLWithPath: expanded)
            let parentURL = fileURL.deletingLastPathComponent()
            if !parentURL.path.isEmpty {
                do {
                    try FileManager.default.createDirectory(
                        at: parentURL,
                        withIntermediateDirectories: true
                    )
                } catch {
                    throw HoboDatabaseError.directoryCreationFailed(
                        path: parentURL.path,
                        reason: error.localizedDescription
                    )
                }
            }
            return fileURL.path
        }

        let baseAppSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/Application Support", isDirectory: true)

        let hoboDirectory = baseAppSupport.appendingPathComponent("HoboBrawl", isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: hoboDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            throw HoboDatabaseError.directoryCreationFailed(
                path: hoboDirectory.path,
                reason: error.localizedDescription
            )
        }

        return hoboDirectory.appendingPathComponent("hobo.sqlite3", isDirectory: false).path
    }

    private static func configurePragmasAndSchema(on handle: OpaquePointer) throws {
        try executeRawSQL("PRAGMA journal_mode=WAL;", on: handle)
        try executeRawSQL("PRAGMA synchronous=NORMAL;", on: handle)
        try executeRawSQL("PRAGMA foreign_keys=ON;", on: handle)
        try executeRawSQL("PRAGMA busy_timeout=5000;", on: handle)

        let createProgressTableSQL = """
        CREATE TABLE IF NOT EXISTS hobo_saved_progress (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            unlocked_combos_json TEXT NOT NULL DEFAULT '[]',
            unlocked_passwords_json TEXT NOT NULL DEFAULT '[]',
            highest_section_reached INTEGER NOT NULL DEFAULT 0,
            superhobo_unlocked INTEGER NOT NULL DEFAULT 0,
            preferred_difficulty TEXT NOT NULL DEFAULT 'normal',
            total_kills INTEGER NOT NULL DEFAULT 0,
            total_campaign_clears INTEGER NOT NULL DEFAULT 0,
            updated_at_iso TEXT NOT NULL DEFAULT ''
        );
        """
        try executeRawSQL(createProgressTableSQL, on: handle)

        let seedProgressSQL = """
        INSERT OR IGNORE INTO hobo_saved_progress (
            id,
            unlocked_combos_json,
            unlocked_passwords_json,
            highest_section_reached,
            superhobo_unlocked,
            preferred_difficulty,
            total_kills,
            total_campaign_clears,
            updated_at_iso
        ) VALUES (
            1,
            '[]',
            '[]',
            0,
            0,
            'normal',
            0,
            0,
            '\(currentISOTimestamp())'
        );
        """
        try executeRawSQL(seedProgressSQL, on: handle)

        let createHighScoresTableSQL = """
        CREATE TABLE IF NOT EXISTS hobo_high_scores (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            score INTEGER NOT NULL DEFAULT 0,
            difficulty TEXT NOT NULL DEFAULT 'normal',
            sections_cleared INTEGER NOT NULL DEFAULT 0,
            kills INTEGER NOT NULL DEFAULT 0,
            recorded_at_iso TEXT NOT NULL
        );
        """
        try executeRawSQL(createHighScoresTableSQL, on: handle)

        let createIndexSQL = """
        CREATE INDEX IF NOT EXISTS idx_hobo_high_scores_leaderboard
        ON hobo_high_scores (score DESC, sections_cleared DESC, kills DESC, id ASC);
        """
        try executeRawSQL(createIndexSQL, on: handle)
    }

    private static func executeRawSQL(_ sql: String, on handle: OpaquePointer) throws {
        var errMsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(handle, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            let message: String
            if let errMsg {
                message = String(cString: errMsg)
                sqlite3_free(errMsg)
            } else {
                message = lastErrorMessage(handle)
            }
            throw HoboDatabaseError.executionFailed(sql: sql, code: rc, message: message)
        }
        if let errMsg {
            sqlite3_free(errMsg)
        }
    }

    private static func bindText(
        _ value: String,
        at index: Int32,
        in statement: OpaquePointer,
        handle: OpaquePointer
    ) throws {
        let rc = value.withCString { cStr in
            sqlite3_bind_text(statement, index, cStr, -1, sqliteTransient)
        }
        guard rc == SQLITE_OK else {
            throw HoboDatabaseError.bindFailed(
                index: index,
                code: rc,
                message: lastErrorMessage(handle)
            )
        }
    }

    private static func bindInt64(
        _ value: Int64,
        at index: Int32,
        in statement: OpaquePointer,
        handle: OpaquePointer
    ) throws {
        let rc = sqlite3_bind_int64(statement, index, sqlite3_int64(value))
        guard rc == SQLITE_OK else {
            throw HoboDatabaseError.bindFailed(
                index: index,
                code: rc,
                message: lastErrorMessage(handle)
            )
        }
    }

    private static func columnString(_ statement: OpaquePointer, index: Int32) -> String {
        guard let rawPtr = sqlite3_column_text(statement, index) else {
            return ""
        }
        return String(cString: rawPtr)
    }

    private static func lastErrorMessage(_ handle: OpaquePointer?) -> String {
        guard let handle, let rawMsg = sqlite3_errmsg(handle) else {
            return "Unknown SQLite3 error"
        }
        return String(cString: rawMsg)
    }

    private static func encodeStringArray(_ values: [String]) -> String {
        guard let data = try? JSONEncoder().encode(values),
              let json = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return json
    }

    private static func decodeStringSet(from raw: String) -> Set<String> {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return []
        }
        if let data = trimmed.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            return Set(decoded)
        }
        let fallback = trimmed
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return Set(fallback)
    }

    private static func decodeCombos(from raw: String) -> Set<HoboComboID> {
        let rawStrings = decodeStringSet(from: raw)
        var combos: Set<HoboComboID> = []
        for token in rawStrings {
            if let combo = HoboComboID(rawValue: token.uppercased()) ?? HoboComboID(rawValue: token) {
                combos.insert(combo)
            }
        }
        return combos
    }

    private static func currentISOTimestamp() -> String {
        Date().ISO8601Format()
    }
}
