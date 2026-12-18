import Foundation

/// Attempts one eligible visit per refresh, using the same serial context as the ledger.
struct SyncService {
    let ledger: Ledger
    let send: (Visit) throws -> Void

    /// The local demo fails the first attempt, even when the network path is available.
    static func simulateDelivery(_ visit: Visit) throws {
        if visit.attempts == 0 { throw LedgerError.unavailable }
    }

    /// Returns whether a delivery was attempted. Delivery failures are queued for retry.
    /// Database errors propagate so the UI can report a storage problem.
    @discardableResult
    func syncOne(online: Bool, now: Date = Date()) throws -> Bool {
        guard online, let visit = try ledger.nextPendingVisit(at: now) else { return false }

        let delivered: Bool
        do {
            try send(visit)
            delivered = true
        } catch {
            delivered = false
        }

        try ledger.recordAttempt(for: visit, delivered: delivered, at: now)
        return true
    }
}
