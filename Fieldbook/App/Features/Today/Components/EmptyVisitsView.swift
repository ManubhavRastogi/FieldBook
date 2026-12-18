import SwiftUI

struct EmptyVisitsView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "storefront")
                .font(.largeTitle)
                .foregroundStyle(Color.forest)
            Text("No visits yet")
                .font(.headline)
            Text("Log your first shop visit. It saves on this phone, even offline.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

#Preview("No visits") {
    EmptyVisitsView()
        .background(Color.paper)
}
