import Foundation
import XCTest
@testable import Fieldbook

final class RetryPolicyTests: XCTestCase {
    private func makeSUT() -> RetryPolicy {
        RetryPolicy()
    }

    func test_delay_afterFailures_doublesFromFiveSecondsUntilCapped() {
        let sut = makeSUT()
        let expected: [TimeInterval] = [5, 10, 20, 40, 80, 160, 300, 300]

        for (priorAttempts, seconds) in expected.enumerated() {
            XCTAssertEqual(sut.delay(priorAttempts: priorAttempts), seconds, "Prior attempts: \(priorAttempts)")
        }
    }

    func test_delay_largeAttemptCount_staysAtFiveMinutes() {
        let sut = makeSUT()

        XCTAssertEqual(sut.delay(priorAttempts: Int.max), 300)
    }
}
