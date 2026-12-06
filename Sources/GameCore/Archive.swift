import Foundation
import SQLite3

final class Archive {
  private var db: OpaquePointer?
  private(set) var issue: String?
  init(path: String) {
    if path != ":memory:" {
      do {
        try FileManager.default.createDirectory(
          at: URL(fileURLWithPath: path).deletingLastPathComponent(),
          withIntermediateDirectories: true)
      } catch {
        issue = error.localizedDescription
        return
      }
    }
    guard sqlite3_open(path, &db) == SQLITE_OK else {
      issue = "无法打开本地存档"
      return
    }
    sqlite3_busy_timeout(db, 2000)
    if sqlite3_exec(
      db,
      "PRAGMA journal_mode=WAL; CREATE TABLE IF NOT EXISTS save(id INTEGER PRIMARY KEY CHECK(id=1),payload BLOB NOT NULL);",
      nil, nil, nil) != SQLITE_OK
    {
      issue = String(cString: sqlite3_errmsg(db))
    }
  }
  deinit { sqlite3_close(db) }
  func load() -> Data? {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, "SELECT payload FROM save WHERE id=1", -1, &stmt, nil) == SQLITE_OK
    else { return nil }
    defer { sqlite3_finalize(stmt) }
    guard sqlite3_step(stmt) == SQLITE_ROW, let bytes = sqlite3_column_blob(stmt, 0) else {
      return nil
    }
    return Data(bytes: bytes, count: Int(sqlite3_column_bytes(stmt, 0)))
  }
  func save(_ data: Data) {
    guard let db else { return }
    var stmt: OpaquePointer?
    guard
      sqlite3_prepare_v2(db, "INSERT OR REPLACE INTO save VALUES(1,?)", -1, &stmt, nil) == SQLITE_OK
    else {
      issue = String(cString: sqlite3_errmsg(db))
      return
    }
    defer { sqlite3_finalize(stmt) }
    let result = data.withUnsafeBytes { bytes in
      guard sqlite3_bind_blob(stmt, 1, bytes.baseAddress, Int32(bytes.count), nil) == SQLITE_OK
      else { return SQLITE_ERROR }
      return sqlite3_step(stmt)
    }
    issue = result == SQLITE_DONE ? nil : String(cString: sqlite3_errmsg(db))
  }
}
