import Foundation
import XCTest
@testable import Fieldbook

final class LedgerTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_750_000_000)

    private func makeSUT() throws -> Ledger {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        return try Ledger(url: url)
    }

    func test_today_emptyDatabase_returnsNoVisits() throws {
        let sut = try makeSUT()

        XCTAssertTrue(try sut.today(now).isEmpty)
    }

    func test_today_localDayBoundaries_includesOnlyCurrentDayNewestFirst() throws {
        let sut = try makeSUT()
        let day = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: now))
        try add("Yesterday", to: sut, at: day.start.addingTimeInterval(-1))
        try add("First", to: sut, at: day.start)
        try add("Last", to: sut, at: day.end.addingTimeInterval(-1))
        try add("Tomorrow", to: sut, at: day.end)

        let visits = try sut.today(now)

        XCTAssertEqual(visits.map(\.shop), ["Last", "First"])
    }

    private func add(_ shop: String, to ledger: Ledger, at date: Date) throws {
        try ledger.add(shop: shop, outcome: "No order", note: "", photo: nil, now: date)
    }
}
