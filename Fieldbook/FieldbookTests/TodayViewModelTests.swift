import Foundation
import XCTest
@testable import Fieldbook

final class TodayViewModelTests: XCTestCase {
    private let visit = Visit(
        id: "visit-1",
        date: Date(timeIntervalSince1970: 1_750_000_000),
        shop: "Corner shop",
        outcome: "No order",
        note: "",
        photo: nil,
        synced: false,
        attempts: 0
    )

    @MainActor
    private func makeSUT() -> (TodayViewModel, TodayRepositoryStub) {
        let repository = TodayRepositoryStub()
        return (TodayViewModel(repository: repository), repository)
    }

    @MainActor
    func test_init_beforeFirstRefresh_showsEmptyOfflineState() async {
        let (sut, _) = makeSUT()

        XCTAssertTrue(sut.visits.isEmpty)
        XCTAssertFalse(sut.online)
        XCTAssertNil(sut.error)
    }

    @MainActor
    func test_refresh_offline_showsLocalVisits() async {
        let (sut, repository) = makeSUT()
        repository.result = .success([visit])

        sut.refresh()

        XCTAssertEqual(repository.refreshes, [false])
        XCTAssertEqual(sut.visits, [visit])
    }

    @MainActor
    func test_connectivityChanged_connectThenDisconnect_refreshesWithCurrentStatus() async {
        let (sut, repository) = makeSUT()

        sut.connectivityChanged(online: true)
        XCTAssertTrue(sut.online)
        XCTAssertEqual(repository.refreshes, [true])

        sut.connectivityChanged(online: false)
        XCTAssertFalse(sut.online)
        XCTAssertEqual(repository.refreshes, [true, false])
    }

    @MainActor
    func test_refresh_emptyDay_clearsPreviousVisits() async {
        let (sut, repository) = makeSUT()
        repository.result = .success([visit])
        sut.refresh()

        repository.result = .success([])
        sut.refresh()

        XCTAssertTrue(sut.visits.isEmpty)
    }

    @MainActor
    func test_refresh_readFailure_keepsLastVisitsAndReportsError() async {
        let (sut, repository) = makeSUT()
        repository.result = .success([visit])
        sut.refresh()

        repository.result = .failure(LedgerError.storage)
        sut.refresh()

        XCTAssertEqual(sut.visits, [visit])
        XCTAssertEqual(sut.error, LedgerError.storage.localizedDescription)
    }

    @MainActor
    func test_refresh_successfulRetry_clearsErrorAndShowsVisits() async {
        let (sut, repository) = makeSUT()
        repository.result = .failure(LedgerError.storage)
        sut.refresh()
        XCTAssertNotNil(sut.error)

        repository.result = .success([visit])
        sut.refresh()

        XCTAssertNil(sut.error)
        XCTAssertEqual(sut.visits, [visit])
    }
}

private final class TodayRepositoryStub: TodayVisitRepository {
    var result: Result<[Visit], Error> = .success([])
    private(set) var refreshes: [Bool] = []

    func refreshToday(online: Bool) throws -> [Visit] {
        refreshes.append(online)
        return try result.get()
    }
}
