import Foundation
import SQLite3

/// Stores visits and their delivery state in one SQLite table. Use from one serial context.
final class Ledger {
    private let database: OpaquePointer
    private let retryPolicy = RetryPolicy()

    init(url: URL) throws {
        var connection: OpaquePointer?
        guard sqlite3_open(url.path, &connection) == SQLITE_OK, let connection else {
            sqlite3_close(connection)
            throw LedgerError.storage
        }
        database = connection

        let schema = try SQLiteStatement(database, """
            CREATE TABLE IF NOT EXISTS visits (
                id TEXT PRIMARY KEY,
                time REAL,
                shop TEXT,
                outcome TEXT,
                note TEXT,
                photo BLOB,
                synced INTEGER DEFAULT 0,
                attempts INTEGER DEFAULT 0,
                due REAL DEFAULT 0
            )
            """)
        try schema.execute()
    }

    deinit {
        sqlite3_close(database)
    }

    // MARK: - Visit log

    /// The column defaults queue the visit for delivery in the same write as the photo.
    func add(shop: String, outcome: String, note: String, photo: Data?, now: Date = Date()) throws {
        let insert = try SQLiteStatement(database, """
            INSERT INTO visits (id, time, shop, outcome, note, photo)
            VALUES (?, ?, ?, ?, ?, ?)
            """)
        try insert.bind(UUID().uuidString, at: 1)
        try insert.bind(now, at: 2)
        try insert.bind(shop, at: 3)
        try insert.bind(outcome, at: 4)
        try insert.bind(note, at: 5)
        if let photo {
            try insert.bind(photo, at: 6)
        }
        try insert.execute()
    }

    /// Use local midnights because a calendar day can be shorter or longer than 24 hours.
    func today(_ now: Date = Date()) throws -> [Visit] {
        guard let day = Calendar.current.dateInterval(of: .day, for: now) else {
            throw LedgerError.storage
        }

        let query = try SQLiteStatement(database, """
            \(Self.selectVisits)
            WHERE time >= ? AND time < ?
            ORDER BY time DESC
            """)
        try query.bind(day.start, at: 1)
        try query.bind(day.end, at: 2)

        var visits: [Visit] = []
        while try query.nextRow() {
            visits.append(visit(from: query))
        }
        return visits
    }

    // MARK: - Delivery

    /// Pending visits remain eligible after they disappear from today's log.
    func nextPendingVisit(at now: Date) throws -> Visit? {
        let query = try SQLiteStatement(database, """
            \(Self.selectVisits)
            WHERE synced = 0 AND due <= ?
            ORDER BY time
            LIMIT 1
            """)
        try query.bind(now, at: 1)
        guard try query.nextRow() else { return nil }
        return visit(from: query)
    }

    /// Store the outcome and next due time together. Synced rows are excluded regardless of their due time.
    func recordAttempt(for visit: Visit, delivered: Bool, at now: Date) throws {
        let update = try SQLiteStatement(database, """
            UPDATE visits
            SET synced = ?, attempts = attempts + 1, due = ?
            WHERE id = ?
            """)

        let delay = retryPolicy.delay(priorAttempts: visit.attempts)
        try update.bind(delivered, at: 1)
        try update.bind(now.addingTimeInterval(delay), at: 2)
        try update.bind(visit.id, at: 3)
        try update.execute()
    }

    // MARK: - Shared column order for the log and delivery queue

    private static let selectVisits = """
        SELECT id, time, shop, outcome, note, photo, synced, attempts
        FROM visits
        """

    private func visit(from row: SQLiteStatement) -> Visit {
        Visit(
            id: row.text(0),
            date: row.date(1),
            shop: row.text(2),
            outcome: row.text(3),
            note: row.text(4),
            photo: row.data(5),
            synced: row.integer(6) == 1,
            attempts: row.integer(7)
        )
    }
}
