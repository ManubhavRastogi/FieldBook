import SwiftUI

extension Color {
    static let forest = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.48, green: 0.85, blue: 0.67, alpha: 1)
            : UIColor(red: 0.09, green: 0.34, blue: 0.25, alpha: 1)
    })

    static let paper = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? .systemBackground
            : UIColor(red: 0.97, green: 0.967, blue: 0.94, alpha: 1)
    })

    static let summaryBackground = Color(red: 0.10, green: 0.26, blue: 0.20)
}
