import Network
import os
import XCTest
@testable import Fieldbook

final class NetworkMonitorTests: XCTestCase {
    @MainActor
    private func makeSUT(source: PathSource) -> NetworkMonitor {
        NetworkMonitor(subscribe: source.subscribe)
    }

    @MainActor
    func test_start_pathChanges_reportsConnectivityInOrder() async throws {
        let source = PathSource()
        let sut = makeSUT(source: source)
        var updates: [Bool] = []
        sut.start { updates.append($0) }

        let report = try XCTUnwrap(source.report)
        report(.unsatisfied)
        report(.satisfied)
        report(.requiresConnection)
        report(.satisfied)

        XCTAssertEqual(updates, [false, true, false, true])
    }

    @MainActor
    func test_stop_queuedPathUpdate_doesNotReachObserver() async throws {
        let source = PathSource()
        let sut = makeSUT(source: source)
        sut.start { _ in XCTFail("Received an update after stopping") }
        let queuedUpdate = try XCTUnwrap(source.report)

        sut.stop()
        queuedUpdate(.satisfied)

        XCTAssertEqual(source.cancellations, 1)
    }

    @MainActor
    func test_deinit_activeSubscription_cancelsMonitoring() async {
        let source = PathSource()
        var sut: NetworkMonitor? = makeSUT(source: source)
        sut?.start { _ in }

        sut = nil

        XCTAssertEqual(source.cancellations, 1)
    }
}

/// Supplies deterministic path events without changing the Mac's network settings.
private final class PathSource {
    var report: NetworkMonitor.PathHandler?
    private let count = OSAllocatedUnfairLock(initialState: 0)
    var cancellations: Int { count.withLock { $0 } }

    func subscribe(_ handler: @escaping NetworkMonitor.PathHandler) -> NetworkMonitor.Cancel {
        report = handler
        return { [count] in count.withLock { $0 += 1 } }
    }
}
