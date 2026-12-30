//
//  DemoDataFactory.swift
//  ClaudeLimits
//
//  Created by Edd on 2026-02-02.
//

#if DEBUG
import Foundation

/// Factory for creating demo state for App Store screenshots.
@MainActor
enum DemoDataFactory {
    /// Configures the app model for the given demo mode.
    static func configure(_ appModel: AppModel, for mode: DemoMode) {
        var settings = AppSettings.default
        var isRefreshing = false
        let accounts: [(title: String, email: String, state: AccountState)]

        switch mode {
        case .safeUsage:
            accounts = [("Work", "jo@company.example", makeState(sessionPercentage: 42, weeklyPercentage: 10))]

        case .warningUsage:
            accounts = [("Work", "jo@company.example", makeState(sessionPercentage: 72, weeklyPercentage: 45))]

        case .criticalUsage:
            accounts = [("Work", "jo@company.example", makeState(sessionPercentage: 92, weeklyPercentage: 85))]

        case .exceededUsage:
            accounts = [("Work", "jo@company.example", makeState(sessionPercentage: 105, weeklyPercentage: 100))]

        case .withSonnet:
            accounts = [("Work", "jo@company.example", makeState(sessionPercentage: 65, weeklyPercentage: 40, sonnetPercentage: 25))]
            settings.isSonnetUsageShown = true

        case .loading:
            accounts = [("Work", "jo@company.example", AccountState())]
            isRefreshing = true

        case .error:
            var state = makeState(sessionPercentage: 55, weeklyPercentage: 30)
            state.errorMessage = "Unable to connect to Claude.ai. Check your internet connection."
            accounts = [("Work", "jo@company.example", state)]

        case .twoAccounts:
            accounts = [
                ("Work", "jo@company.example", makeState(sessionPercentage: 42, weeklyPercentage: 28)),
                ("Private", "jo.doe@example.org", makeState(sessionPercentage: 72, weeklyPercentage: 45)),
            ]

        case .threeAccounts:
            accounts = [
                ("Work", "jo@company.example", makeState(sessionPercentage: 42, weeklyPercentage: 28)),
                ("Private", "jo.doe@example.org", makeState(sessionPercentage: 92, weeklyPercentage: 65)),
                ("", "jo.doe@example.net", AccountState(
                    errorMessage: AppError.sessionKeyInvalid.localizedDescription,
                    isSessionExpired: true
                )),
            ]

        case .setupWizard:
            accounts = []
        }

        var states: [UUID: AccountState] = [:]
        for (title, email, state) in accounts {
            let account = ClaudeAccount(id: UUID(), title: title, email: email)
            settings.accounts.append(account)
            states[account.id] = state
        }
        appModel.applyDemoState(settings: settings, accountStates: states, isRefreshing: isRefreshing)
    }

    private static func makeState(
        sessionPercentage: Double,
        weeklyPercentage: Double,
        sonnetPercentage: Double? = nil
    ) -> AccountState {
        AccountState(usageData: makeUsageData(
            sessionPercentage: sessionPercentage,
            weeklyPercentage: weeklyPercentage,
            sonnetPercentage: sonnetPercentage
        ))
    }

    /// Creates UsageData with the given percentages.
    private static func makeUsageData(
        sessionPercentage: Double,
        weeklyPercentage: Double,
        sonnetPercentage: Double? = nil
    ) -> UsageData {
        let sessionResetAt = Date().addingTimeInterval(3 * 3600) // 3 hours from now
        let weeklyResetAt = Date().addingTimeInterval(4 * 24 * 3600) // 4 days from now

        let sessionUsage = UsageLimit(utilization: sessionPercentage, resetAt: sessionResetAt)
        let weeklyUsage = UsageLimit(utilization: weeklyPercentage, resetAt: weeklyResetAt)

        let sonnetUsage: UsageLimit?
        if let sonnetPercentage {
            sonnetUsage = UsageLimit(utilization: sonnetPercentage, resetAt: weeklyResetAt)
        } else {
            sonnetUsage = nil
        }

        return UsageData(
            sessionUsage: sessionUsage,
            weeklyUsage: weeklyUsage,
            sonnetUsage: sonnetUsage,
            lastUpdated: Date()
        )
    }
}
#endif
