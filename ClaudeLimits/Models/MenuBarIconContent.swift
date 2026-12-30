import Foundation

/// Everything the menu bar icon shows, also used as the key for rendered icons
struct MenuBarIconContent: Hashable {
    /// Usage of one account
    struct Entry: Hashable {
        /// Set when several accounts are side by side
        var label: String?
        var percentage: Double = 0
        var weeklyPercentage: Double = 0
        var status: UsageStatus = .safe
        var hasSessionLimit: Bool = true
        var isLoading: Bool = false
        var isStale: Bool = false
    }

    var entries: [Entry]
    var iconStyle: IconStyle
    var isColored: Bool = true
}

extension MenuBarIconContent.Entry {
    init(state: AccountState?, isRefreshing: Bool, label: String? = nil) {
        self.label = label
        guard let usageData = state?.usageData else {
            isLoading = isRefreshing
            isStale = state?.errorMessage != nil
            return
        }
        percentage = Self.clamped(usageData.primaryUsage.percentage)
        weeklyPercentage = Self.clamped(usageData.weeklyUsage.percentage)
        status = usageData.primaryStatus
        hasSessionLimit = usageData.sessionUsage != nil
        isStale = usageData.isStale || state?.isSessionExpired == true
    }

    private static func clamped(_ value: Double) -> Double {
        max(0, min(value, 100))
    }
}

extension ClaudeAccount {
    /// Labels to tell accounts apart in the menu bar: a title of up to four characters as it is,
    /// otherwise the initial. When two would be the same, all accounts get their position.
    static func menuBarLabels(for accounts: [ClaudeAccount]) -> [String] {
        let labels = accounts.map { account in
            let name = account.displayName
            return name.count <= 4 ? name : name.prefix(1).uppercased()
        }
        guard Set(labels).count < labels.count else { return labels }
        return accounts.indices.map { "\($0 + 1)" }
    }
}
