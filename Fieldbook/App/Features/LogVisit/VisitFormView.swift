import SwiftUI
import PhotosUI

struct VisitFormView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model: VisitFormViewModel
    @State private var selection: PhotosPickerItem?
    @State private var showDiscardConfirmation = false

    init(saveVisit: @escaping (String, String, String, Data?) throws -> Void) {
        _model = StateObject(wrappedValue: VisitFormViewModel(saveVisit: saveVisit))
    }

    var body: some View {
        NavigationStack {
            Form {
                visitDetails
                photoSection
                saveSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("Log a visit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if model.hasUnsavedChanges {
                            showDiscardConfirmation = true
                        } else {
                            dismiss()
                        }
                    }
                }
            }
            .interactiveDismissDisabled(model.hasUnsavedChanges)
            .confirmationDialog("Discard this visit?", isPresented: $showDiscardConfirmation) {
                Button("Discard visit", role: .destructive) { dismiss() }
            }
            .alert("Couldn’t finish", isPresented: showingError) {
                Button("OK") {}
            } message: {
                Text(model.error ?? "")
            }
            .task(id: selection) { await loadPhoto() }
        }
    }

    private var showingError: Binding<Bool> {
        Binding(
            get: { model.error != nil },
            set: { if !$0 { model.dismissError() } }
        )
    }

    @ViewBuilder
    private var visitDetails: some View {
        Section("Shop") {
            TextField("Shop name", text: $model.shop)
                .textInputAutocapitalization(.words)
        }
        Section("Visit details") {
            Picker("Outcome", selection: $model.outcome) {
                Text("Select").tag("")
                ForEach(["Order placed", "Follow-up needed", "No order", "Shop closed"], id: \.self) {
                    Text($0).tag($0)
                }
            }
            TextField("Note (optional)", text: $model.note, axis: .vertical)
                .lineLimit(3...8)
        }
    }

    private var photoSection: some View {
        Section("Shop photo (optional)") {
            if let photo = model.photo, let image = UIImage(data: photo) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 180)
                    .accessibilityLabel("Selected shop front")
                Button("Remove photo", role: .destructive) {
                    selection = nil
                    model.photo = nil
                }
            }
            let title = photoPickerTitle
            PhotosPicker(selection: $selection, matching: .images) {
                Label(title, systemImage: "photo")
            }
        }
    }

    private var photoPickerTitle: String {
        if model.isLoadingPhoto { return "Loading photo…" }
        return model.photo == nil ? "Choose photo" : "Replace photo"
    }

    private var saveSection: some View {
        Section {
            Button("Save visit") {
                if model.save() { dismiss() }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .disabled(!model.canSave)
        } footer: {
            Text("Saves on this phone and syncs when connected.")
        }
    }

    private func loadPhoto() async {
        guard let item = selection else {
            model.isLoadingPhoto = false
            return
        }

        model.isLoadingPhoto = true
        // Only the current selection can update the draft or re-enable saving.
        defer {
            if !Task.isCancelled && item == selection { model.isLoadingPhoto = false }
        }
        do {
            let jpeg = try await Self.loadJPEG(from: item)
            guard !Task.isCancelled, item == selection else { return }
            model.photo = jpeg
        } catch {
            guard !Task.isCancelled, item == selection else { return }
            model.photoLoadingFailed()
        }
    }

    private nonisolated static func loadJPEG(from item: PhotosPickerItem) async throws -> Data {
        guard let data = try await item.loadTransferable(type: Data.self) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        try Task.checkCancellation()
        return try PhotoProcessor().process(data)
    }
}

#Preview("Log a visit") {
    VisitFormView { _, _, _, _ in }
        .tint(.forest)
}
