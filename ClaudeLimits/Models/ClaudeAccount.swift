import Foundation

/// A Claude account the app watches. Claude counts usage per organization,
/// so the organization ID identifies the account.
struct ClaudeAccount: Codable, Equatable, Identifiable, Sendable {
    let id: UUID

    /// Name shown in the app, editable in settings. Empty until it is known.
    var name: String

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Claude" : trimmed
    }
}

extension ClaudeAccount {
    /// Nil when the organization has no valid ID
    init?(organization: Organization) {
        guard let id = organization.organizationUUID else { return nil }
        self.init(id: id, name: Self.name(for: organization))
    }

    /// Personal accounts come back as "jo@example.com's Organization"
    static func name(for organization: Organization) -> String {
        organization.name.replacingOccurrences(
            of: "['’]s Organi[sz]ation$",
            with: "",
            options: .regularExpression
        )
    }
}
