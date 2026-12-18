import SwiftUI

struct VisitSummaryView: View {
    let count: Int
    let online: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text("\(count)")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                Text("Visits logged")
            }
            Spacer()
            Label(online ? "Online" : "Offline", systemImage: online ? "wifi" : "wifi.slash")
                .font(.subheadline.weight(.medium))
        }
        .padding(22)
        .foregroundStyle(.white)
        .background(Color.summaryBackground, in: RoundedRectangle(cornerRadius: 18))
    }
}

#Preview("Connectivity") {
    VStack {
        VisitSummaryView(count: 0, online: false)
        VisitSummaryView(count: 12, online: true)
    }
    .padding()
}
