import Foundation

/// Shares one serially accessed ledger between the Today screen and the visit form.
final class SQLiteVisitRepository: TodayVisitRepository {
    private var ledger: Ledger?

    /// Read after the delivery attempt so a new acknowledgement appears in this refresh.
    func refreshToday(online: Bool) throws -> [Visit] {
        let store = try open()
        let sync = SyncService(ledger: store, send: SyncService.simulateDelivery)
        try sync.syncOne(online: online)
        return try store.today()
    }

    func save(shop: String, outcome: String, note: String, photo: Data?) throws {
        try open().add(shop: shop, outcome: outcome, note: note, photo: photo)
    }

    /// Cache only a successful open so a temporary storage failure can be retried.
    private func open() throws -> Ledger {
        if let ledger { return ledger }
        let directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let store = try Ledger(url: directory.appendingPathComponent("visits.sqlite"))
        ledger = store
        return store
    }
}
