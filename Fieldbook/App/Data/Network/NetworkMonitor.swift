import Foundation
import Network

/// Reports whether the system has a usable network path. Delivery can still fail while online.
@MainActor
final class NetworkMonitor {
    typealias PathHandler = @MainActor @Sendable (NWPath.Status) -> Void
    typealias Cancel = @Sendable () -> Void

    private let subscribe: (@escaping PathHandler) -> Cancel
    private var cancel: Cancel?
    private var subscriptionID: UUID?

    init(subscribe: @escaping (@escaping PathHandler) -> Cancel) {
        self.subscribe = subscribe
    }

    convenience init() {
        self.init { report in
            let monitor = NWPathMonitor()
            monitor.pathUpdateHandler = { path in
                DispatchQueue.main.async { report(path.status) }
            }
            monitor.start(queue: DispatchQueue(label: "fieldbook.network"))
            return { monitor.cancel() }
        }
    }

    /// Replaces any previous subscription. A cancelled path monitor cannot be reused.
    func start(onChange: @escaping @MainActor (Bool) -> Void) {
        stop()
        let id = UUID()
        subscriptionID = id
        cancel = subscribe { [weak self] status in
            // An old callback may already be queued when monitoring stops or restarts.
            guard self?.subscriptionID == id else { return }
            onChange(status == .satisfied)
        }
    }

    func stop() {
        subscriptionID = nil
        cancel?()
        cancel = nil
    }

    deinit {
        cancel?()
    }
}
