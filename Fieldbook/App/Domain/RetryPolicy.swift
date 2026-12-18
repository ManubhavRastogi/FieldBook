import Foundation

/// Retry delays in seconds double from five seconds until they reach five minutes.
struct RetryPolicy {
    private let delays: [TimeInterval] = [5, 10, 20, 40, 80, 160, 300]

    /// The first failed delivery has zero prior attempts. Later retries reuse the last delay.
    func delay(priorAttempts: Int) -> TimeInterval {
        let index = min(max(0, priorAttempts), delays.count - 1)
        return delays[index]
    }
}
