import SwiftUI

@main
struct FieldbookApp: App {
    private let repository = SQLiteVisitRepository()
    private let monitor = NetworkMonitor()
    @StateObject private var today: TodayViewModel

    init() {
        let model = TodayViewModel(repository: repository)
        _today = StateObject(wrappedValue: model)
        monitor.start { [weak model] online in
            model?.connectivityChanged(online: online)
        }
    }

    var body: some Scene {
        WindowGroup {
            TodayView(model: today, saveVisit: repository.save)
                .tint(.forest)
        }
    }
}
