import Foundation

enum LedgerError: LocalizedError {
    case storage
    case unavailable

    var errorDescription: String? {
        switch self {
        case .storage: "Couldn’t access the visit log. Check available storage and try again."
        case .unavailable: "Sync temporarily unavailable."
        }
    }
}
