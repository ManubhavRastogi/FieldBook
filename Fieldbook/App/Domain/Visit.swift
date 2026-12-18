import Foundation

/// A saved shop visit. Its ID stays the same across delivery attempts.
struct Visit: Identifiable, Equatable {
    let id: String
    let date: Date
    let shop: String
    let outcome: String
    let note: String
    let photo: Data?
    let synced: Bool
    /// Counts every recorded delivery attempt, including the successful one.
    let attempts: Int
}
