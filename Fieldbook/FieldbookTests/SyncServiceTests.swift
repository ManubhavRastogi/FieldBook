import Foundation
import XCTest
@testable import Fieldbook

final class SyncServiceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_750_000_000)

    private func makeSUT(send: @escaping (Visit) throws -> Void) throws -> (SyncService, Ledger) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        let ledger = try Ledger(url: url)
        return (SyncService(ledger: ledger, send: send), ledger)
    }

    func test_syncOne_offline_keepsVisitPendingWithoutAnAttempt() throws {
        let (sut, ledger) = try makeSUT { _ in XCTFail("Sent while offline") }
        try add("Corner shop", to: ledger, at: now)

        try sut.syncOne(online: false, now: now)

        let visit = try XCTUnwrap(ledger.today(now).first)
        XCTAssertFalse(visit.synced)
        XCTAssertEqual(visit.attempts, 0)
    }

    func test_syncOne_onlineWithEmptyQueue_skipsDelivery() throws {
        let (sut, _) = try makeSUT { _ in XCTFail("Sent from an empty queue") }

        try sut.syncOne(online: true, now: now)
    }

    func test_syncOne_reconnected_sendsPendingVisitOnlyOnce() throws {
        var sentIDs: [String] = []
        let (sut, ledger) = try makeSUT { sentIDs.append($0.id) }
        try add("Corner shop", to: ledger, at: now)
        try sut.syncOne(online: false, now: now)

        try sut.syncOne(online: true, now: now)
        try sut.syncOne(online: true, now: now.addingTimeInterval(60))

        let visit = try XCTUnwrap(ledger.today(now).first)
        XCTAssertEqual(sentIDs, [visit.id])
        XCTAssertTrue(visit.synced)
        XCTAssertEqual(visit.attempts, 1)
    }

    func test_syncOne_failedDelivery_retriesSameVisitOnlyWhenDue() throws {
        var sentIDs: [String] = []
        let (sut, ledger) = try makeSUT { visit in
            sentIDs.append(visit.id)
            if sentIDs.count == 1 { throw LedgerError.unavailable }
        }
        try add("Corner shop", to: ledger, at: now)

        try sut.syncOne(online: true, now: now)
        let pending = try XCTUnwrap(ledger.today(now).first)
        XCTAssertFalse(pending.synced)
        XCTAssertEqual(pending.attempts, 1)

        try sut.syncOne(online: true, now: now.addingTimeInterval(4))
        XCTAssertEqual(sentIDs, [pending.id])

        try sut.syncOne(online: true, now: now.addingTimeInterval(5))
        let delivered = try XCTUnwrap(ledger.today(now).first)
        XCTAssertEqual(sentIDs, [pending.id, pending.id])
        XCTAssertTrue(delivered.synced)
        XCTAssertEqual(delivered.attempts, 2)
    }

    func test_syncOne_olderPendingVisit_deliversOldestFirstAcrossDays() throws {
        var sent: [String] = []
        let (sut, ledger) = try makeSUT { sent.append($0.shop) }
        let midnight = Calendar.current.startOfDay(for: now)
        try add("Today", to: ledger, at: now)
        try add("Yesterday", to: ledger, at: midnight.addingTimeInterval(-1))

        try sut.syncOne(online: true, now: now)

        XCTAssertEqual(sent, ["Yesterday"])
    }

    func test_syncOne_repeatedFailures_doublesDelayUpToFiveMinutes() throws {
        let (sut, ledger) = try makeSUT { _ in throw LedgerError.unavailable }
        try add("Corner shop", to: ledger, at: now)
        var due = now

        for delay: TimeInterval in [5, 10, 20, 40, 80, 160, 300, 300] {
            let attempted = try sut.syncOne(online: true, now: due)
            XCTAssertTrue(attempted, "Expected delivery at \(due)")
            due.addTimeInterval(delay)
            let premature = try sut.syncOne(online: true, now: due.addingTimeInterval(-1))
            XCTAssertFalse(premature, "Retried before the delay elapsed")
        }
        XCTAssertTrue(try sut.syncOne(online: true, now: due))
    }

    func test_syncOne_firstVisitWaitingForRetry_sendsNextEligibleVisit() throws {
        var sent: [String] = []
        let (sut, ledger) = try makeSUT { visit in
            if visit.shop == "Waiting" { throw LedgerError.unavailable }
            sent.append(visit.shop)
        }
        try add("Waiting", to: ledger, at: now)
        try sut.syncOne(online: true, now: now)
        let later = now.addingTimeInterval(1)
        try add("Ready", to: ledger, at: later)

        try sut.syncOne(online: true, now: later)

        XCTAssertEqual(sent, ["Ready"])
    }

    private func add(_ shop: String, to ledger: Ledger, at date: Date) throws {
        try ledger.add(shop: shop, outcome: "No order", note: "", photo: nil, now: date)
    }
}
