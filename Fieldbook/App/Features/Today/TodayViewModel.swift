import Combine
import Foundation

/// Presentation state shared by the visit log, connectivity indicator and retry alert.
@MainActor
final class TodayViewModel: ObservableObject {
    @Published private(set) var visits: [Visit] = []
    @Published private(set) var online = false
    @Published private(set) var error: String?

    private let repository: any TodayVisitRepository

    init(repository: any TodayVisitRepository) {
        self.repository = repository
    }

    func connectivityChanged(online: Bool) {
        self.online = online
        refresh()
    }

    /// Keep the last successful snapshot on failure. An empty result is a valid new day.
    func refresh() {
        do {
            let rows = try repository.refreshToday(online: online)
            if rows != visits { visits = rows }
            dismissError()
        } catch {
            self.error = error.localizedDescription
        }
    }

    func dismissError() {
        if error != nil { error = nil }
    }
}
