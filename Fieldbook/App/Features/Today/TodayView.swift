import SwiftUI

struct TodayView: View {
    @ObservedObject var model: TodayViewModel
    let saveVisit: (String, String, String, Data?) throws -> Void
    @Environment(\.scenePhase) private var phase
    @State private var showingForm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    VisitSummaryView(count: model.visits.count, online: model.online)
                    visitLog
                }
                .padding(20)
            }
            .background(Color.paper)
            .safeAreaInset(edge: .bottom) { logVisitButton }
            .sheet(isPresented: $showingForm) {
                VisitFormView { shop, outcome, note, photo in
                    try saveVisit(shop, outcome, note, photo)
                    // A refresh error belongs to Today. The visit has already been saved.
                    model.refresh()
                }
            }
            .alert("Visit log unavailable", isPresented: showingError) {
                Button("Retry") { model.refresh() }
            } message: {
                Text(model.error ?? "")
            }
            .task(id: phase) { await refreshWhileActive() }
        }
    }

    @ViewBuilder
    private var header: some View {
        Label("FIELDBOOK", systemImage: "book.closed.fill")
            .font(.caption.bold())
            .tracking(2)
            .foregroundStyle(Color.forest)
        VStack(alignment: .leading, spacing: 4) {
            Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                .foregroundStyle(.secondary)
            Text("Today’s visits")
                .font(.system(.largeTitle, design: .serif, weight: .bold))
        }
    }

    @ViewBuilder
    private var visitLog: some View {
        if model.visits.isEmpty {
            EmptyVisitsView()
        } else {
            Text("Visit log").font(.title3.bold())
            LazyVStack(spacing: 12) {
                ForEach(model.visits) { visit in
                    VisitRowView(visit: visit)
                }
            }
        }
    }

    private var logVisitButton: some View {
        Button { showingForm = true } label: {
            Label("Log a visit", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(Color.paper)
    }

    private var showingError: Binding<Bool> {
        Binding(
            get: { model.error != nil && !showingForm },
            set: { if !$0 { model.dismissError() } }
        )
    }

    private func refreshWhileActive() async {
        guard phase == .active else { return }
        while !Task.isCancelled {
            model.refresh()
            try? await Task.sleep(for: .seconds(2))
        }
    }
}

// MARK: - Previews

private struct PreviewRepository: TodayVisitRepository {
    let visits: [Visit]

    func refreshToday(online: Bool) -> [Visit] { visits }
}

#Preview("Empty and offline") {
    TodayView(model: TodayViewModel(repository: PreviewRepository(visits: []))) { _, _, _, _ in }
        .tint(.forest)
}

#Preview("Today’s visits") {
    let model = TodayViewModel(repository: PreviewRepository(visits: Visit.previewVisits))
    TodayView(model: model) { _, _, _, _ in }
        .tint(.forest)
        .onAppear { model.connectivityChanged(online: true) }
}
