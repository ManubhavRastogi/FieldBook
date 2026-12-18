import SwiftUI

struct VisitRowView: View {
    let visit: Visit

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(visit.shop).font(.headline)
                Spacer()
                Text(visit.date, style: .time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(visit.outcome)
                .foregroundStyle(Color.forest)
                .font(.subheadline.weight(.medium))
            if !visit.note.isEmpty {
                Text(visit.note).font(.subheadline)
            }
            shopPhoto
            Label(
                visit.synced ? "Synced" : "Saved on phone · Pending sync",
                systemImage: visit.synced ? "checkmark.icloud" : "clock"
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private var shopPhoto: some View {
        if let data = visit.photo, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 150)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .accessibilityLabel("Shop front")
        }
    }
}

#Preview("Pending and synced") {
    VStack(spacing: 12) {
        ForEach(Visit.previewVisits) { visit in
            VisitRowView(visit: visit)
        }
    }
    .padding()
    .background(Color.paper)
}

extension Visit {
    static var previewVisits: [Visit] {
        [
            Visit(
                id: "pending", date: .now, shop: "Corner shop", outcome: "Follow-up needed",
                note: "Return Friday with samples.", photo: nil, synced: false, attempts: 1
            ),
            Visit(
                id: "synced", date: .now.addingTimeInterval(-3600), shop: "Market Street", outcome: "Order placed",
                note: "", photo: nil, synced: true, attempts: 2
            )
        ]
    }
}
