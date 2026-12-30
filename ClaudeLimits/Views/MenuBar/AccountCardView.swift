import SwiftUI

/// Compact card with all limits of one account, used when there is more than one
struct AccountCardView: View {
    let account: ClaudeAccount
    let state: AccountState
    let isSonnetUsageShown: Bool
    /// Nil when clicking a card has no effect on the menu bar
    let isSelected: Bool?
    let isSignInDisabled: Bool
    let onSelect: () -> Void
    let onSignInAgain: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if state.isSessionExpired {
                expiredSession
            } else {
                if let usageData = state.usageData {
                    limits(of: usageData)
                } else if state.errorMessage == nil {
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                }

                if let errorMessage = state.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onTapGesture {
            guard isSelected != nil else { return }
            onSelect()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(account.displayName)
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
        .accessibilityAction(named: "Show in menu bar", onSelect)
        .help(isSelected == false ? "Show this account in the menu bar" : "")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(account.displayName)
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.middle)
                .layoutPriority(1)

            if let subtitle = account.subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(subtitle)
            }

            Spacer()

            if isSelected == true {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.accentColor)
                    .help("Shown in the menu bar")
                    .accessibilityLabel("Shown in the menu bar")
            }
        }
    }

    private var expiredSession: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(state.errorMessage ?? "Session expired", systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundColor(.orange)
                .fixedSize(horizontal: false, vertical: true)

            Button("Sign in again", action: onSignInAgain)
                .controlSize(.small)
                .disabled(isSignInDisabled)
        }
    }

    @ViewBuilder
    private func limits(of usageData: UsageData) -> some View {
        if let sessionUsage = usageData.sessionUsage {
            LimitRow(title: "5-Hour", usageLimit: sessionUsage, windowDuration: Constants.Pacing.sessionWindow)
        }
        LimitRow(title: "Weekly", usageLimit: usageData.weeklyUsage, windowDuration: Constants.Pacing.weeklyWindow)
        if isSonnetUsageShown, let sonnetUsage = usageData.sonnetUsage {
            LimitRow(title: "Sonnet", usageLimit: sonnetUsage, windowDuration: Constants.Pacing.weeklyWindow)
        }
    }
}

/// One limit in two lines: name, reset time and percentage above a bar
private struct LimitRow: View {
    let title: String
    let usageLimit: UsageLimit
    let windowDuration: TimeInterval

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(.callout)

                Text("resets \(usageLimit.resetDescription)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .help(usageLimit.resetTimeFormatted)

                Spacer()

                if usageLimit.isAtRisk(windowDuration: windowDuration) {
                    Image(systemName: "flame.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .help("You may hit your limit before it resets")
                        .accessibilityLabel("At risk of hitting limit")
                }

                Text("\(Int(usageLimit.percentage))%")
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .foregroundColor(usageLimit.status.color)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.gray.opacity(0.2))

                    RoundedRectangle(cornerRadius: 3)
                        .fill(usageLimit.status.color)
                        .frame(width: geometry.size.width * min(usageLimit.percentage / 100, 1.0))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(Int(usageLimit.percentage))% used, \(usageLimit.status.accessibilityDescription)")
        .accessibilityValue("Resets \(usageLimit.resetDescription)")
    }
}

#Preview {
    AccountCardView(
        account: ClaudeAccount(id: UUID(), title: "Work", email: "jo@example.com"),
        state: AccountState(usageData: UsageData(
            sessionUsage: UsageLimit(utilization: 42, resetAt: Date().addingTimeInterval(7200)),
            weeklyUsage: UsageLimit(utilization: 72, resetAt: Date().addingTimeInterval(86400 * 3)),
            sonnetUsage: nil,
            lastUpdated: Date()
        )),
        isSonnetUsageShown: false,
        isSelected: true,
        isSignInDisabled: false,
        onSelect: {},
        onSignInAgain: {}
    )
    .padding()
    .frame(width: 320)
}
