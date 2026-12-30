import Foundation

/// Outcome of adding accounts from a browser or a pasted session key
struct AccountImportSummary {
    /// Accounts the app did not know before
    var added: [ClaudeAccount] = []

    /// Known accounts that got a new session key
    var renewed: [ClaudeAccount] = []

    /// Something that may have kept an account from being found
    var problem: Error?

    var message: String {
        guard !added.isEmpty else { return "No new accounts found" }
        return "Added \(added.map(\.displayName).joined(separator: ", "))"
    }
}
