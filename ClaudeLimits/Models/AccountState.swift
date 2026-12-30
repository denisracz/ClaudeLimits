import Foundation

/// Latest result of checking one account
struct AccountState: Equatable, Sendable {
    var usageData: UsageData?
    var errorMessage: String?

    /// True only when Claude rejected the stored session key, or there is none
    var isSessionExpired: Bool = false
}
