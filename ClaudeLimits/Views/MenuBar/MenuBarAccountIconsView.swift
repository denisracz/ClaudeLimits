import SwiftUI

/// The menu bar icon: one account, or several side by side with a label each
struct MenuBarAccountIconsView: View {
    let content: MenuBarIconContent

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(content.entries.enumerated()), id: \.offset) { _, entry in
                HStack(spacing: 0) {
                    if let label = entry.label {
                        Text(label)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.gray)
                    }

                    MenuBarIconView(
                        percentage: entry.percentage,
                        status: entry.status,
                        isLoading: entry.isLoading,
                        isStale: entry.isStale,
                        iconStyle: content.iconStyle,
                        weeklyPercentage: entry.weeklyPercentage,
                        hasSessionLimit: entry.hasSessionLimit
                    )
                }
            }
        }
        // Keeps a longer label from squeezing the percentage
        .fixedSize()
    }
}

#Preview {
    MenuBarAccountIconsView(content: MenuBarIconContent(
        entries: [
            MenuBarIconContent.Entry(label: "W", percentage: 13, weeklyPercentage: 3),
            MenuBarIconContent.Entry(label: "P", percentage: 72, weeklyPercentage: 45, status: .warning),
        ],
        iconStyle: .battery
    ))
    .padding()
}
