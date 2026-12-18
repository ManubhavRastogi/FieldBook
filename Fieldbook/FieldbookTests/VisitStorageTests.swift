import Foundation
import XCTest
@testable import Fieldbook

final class VisitStorageTests: XCTestCase {
    private func makeSUT(at url: URL) throws -> Ledger {
        try Ledger(url: url)
    }

    func test_today_afterReopening_preservesPendingVisitFields() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        let shop = "O'Brien’s दुकान"
        let note = "Friday\nBring samples"
        let photo = Data([0, 255, 1, 0])

        do {
            let writer = try makeSUT(at: url)
            try writer.add(shop: shop, outcome: "No order", note: note, photo: photo, now: date)
        }

        let reader = try makeSUT(at: url)
        let visits = try reader.today(date)

        XCTAssertEqual(visits.count, 1)
        let visit = try XCTUnwrap(visits.first)
        XCTAssertNotNil(UUID(uuidString: visit.id))
        XCTAssertEqual(visit.date, date)
        XCTAssertEqual(visit.shop, shop)
        XCTAssertEqual(visit.outcome, "No order")
        XCTAssertEqual(visit.note, note)
        XCTAssertEqual(visit.photo, photo)
        XCTAssertFalse(visit.synced)
        XCTAssertEqual(visit.attempts, 0)
    }

    /// Closing the database between attempts verifies that the retry schedule survives a relaunch.
    func test_syncOne_afterReopening_retriesPendingVisitOnceWhenDue() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let now = Date(timeIntervalSince1970: 1_750_000_000)
        let photo = Data([1, 2, 3])
        var firstID: String?

        do {
            let writer = try makeSUT(at: url)
            try writer.add(shop: "Corner shop", outcome: "Order placed", note: "Return Friday", photo: photo, now: now)
            let initial = SyncService(ledger: writer) { visit in
                firstID = visit.id
                throw LedgerError.unavailable
            }
            XCTAssertTrue(try initial.syncOne(online: true, now: now))
        }

        let id = try XCTUnwrap(firstID)
        let reader = try makeSUT(at: url)
        let pending = try XCTUnwrap(reader.today(now).first)
        XCTAssertEqual(pending.id, id)
        XCTAssertFalse(pending.synced)
        XCTAssertEqual(pending.attempts, 1)
        XCTAssertEqual(pending.photo, photo)
        XCTAssertEqual(pending.note, "Return Friday")

        var deliveredIDs: [String] = []
        let retry = SyncService(ledger: reader) { deliveredIDs.append($0.id) }
        XCTAssertFalse(try retry.syncOne(online: true, now: now.addingTimeInterval(4)))
        XCTAssertTrue(deliveredIDs.isEmpty)
        XCTAssertTrue(try retry.syncOne(online: true, now: now.addingTimeInterval(5)))
        let acknowledged = try XCTUnwrap(reader.today(now).first)
        XCTAssertTrue(acknowledged.synced)
        XCTAssertEqual(acknowledged.attempts, 2)
        XCTAssertFalse(try retry.syncOne(online: true, now: now.addingTimeInterval(100)))
        XCTAssertEqual(deliveredIDs, [id])

        let nextMidnight = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: now)).end
        XCTAssertTrue(try reader.today(nextMidnight).isEmpty)
    }
}
