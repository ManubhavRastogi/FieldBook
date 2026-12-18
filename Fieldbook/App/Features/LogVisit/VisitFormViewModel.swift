import Combine
import Foundation

/// Owns one draft for the lifetime of the presented visit form.
@MainActor
final class VisitFormViewModel: ObservableObject {
    @Published var shop = ""
    @Published var outcome = ""
    @Published var note = ""
    @Published var photo: Data?
    @Published var isLoadingPhoto = false
    @Published private(set) var error: String?

    private let saveVisit: (String, String, String, Data?) throws -> Void

    init(saveVisit: @escaping (String, String, String, Data?) throws -> Void) {
        self.saveVisit = saveVisit
    }

    private var trimmedShop: String {
        shop.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSave: Bool {
        !trimmedShop.isEmpty && !outcome.isEmpty && !isLoadingPhoto
    }

    /// Protect partial input and in-flight photo selections, even before the draft is valid.
    var hasUnsavedChanges: Bool {
        !shop.isEmpty || !outcome.isEmpty || !note.isEmpty || photo != nil || isLoadingPhoto
    }

    /// Only a successful write allows dismissal. A failed save leaves the draft available for retry.
    func save() -> Bool {
        guard canSave else { return false }
        do {
            try saveVisit(trimmedShop, outcome, note, photo)
            error = nil
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    func photoLoadingFailed() {
        error = "Couldn’t load that photo. Choose another or save without it."
    }

    func dismissError() {
        error = nil
    }
}
