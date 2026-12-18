import Foundation
import SQLite3

/// Owns one prepared statement. Parameters start at 1 and result columns start at 0.
final class SQLiteStatement {
    private let handle: OpaquePointer

    // SQLITE_TRANSIENT tells SQLite to copy Swift buffers before their lifetime ends.
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(_ database: OpaquePointer, _ sql: String) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw LedgerError.storage
        }
        handle = statement
    }

    deinit {
        sqlite3_finalize(handle)
    }

    func bind(_ value: String, at index: Int32) throws {
        guard let length = Int32(exactly: value.utf8.count),
              sqlite3_bind_text(handle, index, value, length, Self.transient) == SQLITE_OK else {
            throw LedgerError.storage
        }
    }

    func bind(_ value: Data, at index: Int32) throws {
        guard let length = Int32(exactly: value.count) else { throw LedgerError.storage }
        let result = value.withUnsafeBytes { bytes in
            sqlite3_bind_blob(handle, index, bytes.baseAddress, length, Self.transient)
        }
        guard result == SQLITE_OK else { throw LedgerError.storage }
    }

    func bind(_ date: Date, at index: Int32) throws {
        guard sqlite3_bind_double(handle, index, date.timeIntervalSince1970) == SQLITE_OK else {
            throw LedgerError.storage
        }
    }

    func bind(_ value: Bool, at index: Int32) throws {
        guard sqlite3_bind_int(handle, index, value ? 1 : 0) == SQLITE_OK else { throw LedgerError.storage }
    }

    func execute() throws {
        guard sqlite3_step(handle) == SQLITE_DONE else { throw LedgerError.storage }
    }

    func nextRow() throws -> Bool {
        switch sqlite3_step(handle) {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default: throw LedgerError.storage
        }
    }

    func text(_ column: Int32) -> String {
        // Explicit lengths preserve embedded null characters in notes.
        let start = sqlite3_column_text(handle, column)
        let count = Int(sqlite3_column_bytes(handle, column))
        return String(decoding: UnsafeBufferPointer(start: start, count: count), as: UTF8.self)
    }

    func data(_ column: Int32) -> Data? {
        guard let bytes = sqlite3_column_blob(handle, column) else { return nil }
        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(handle, column)))
    }

    func integer(_ column: Int32) -> Int {
        Int(sqlite3_column_int(handle, column))
    }

    func date(_ column: Int32) -> Date {
        Date(timeIntervalSince1970: sqlite3_column_double(handle, column))
    }
}
