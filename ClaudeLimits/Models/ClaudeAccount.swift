import Foundation

/// A Claude account the app watches. Claude counts usage per organization,
/// so the organization ID identifies the account.
struct ClaudeAccount: Codable, Equatable, Identifiable, Sendable {
    let id: UUID

    /// Short name the user can choose. Starts as the company name for team accounts, empty for personal ones.
    var title: String = ""

    /// Email address of the login. Empty until Claude has returned it.
    var email: String = ""

    /// Title, or the email address when there is none
    var displayName: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return email.isEmpty ? "Claude" : email
    }

    /// Email address to show next to a title
    var subtitle: String? {
        email.isEmpty || email == displayName ? nil : email
    }
}

extension ClaudeAccount {
    /// Nil when the organization has no valid ID
    init?(organization: Organization, email: String?) {
        guard let id = organization.organizationUUID else { return nil }

        // Personal accounts come back as "jo@example.com's Organization", which is no useful title
        let owner = organization.name.replacingOccurrences(
            of: "['’]s Organi[sz]ation$",
            with: "",
            options: .regularExpression
        )
        let isPersonal = owner != organization.name

        if let email, !email.isEmpty {
            self.init(id: id, title: isPersonal ? "" : organization.name, email: email)
        } else if owner.contains("@") {
            self.init(id: id, email: owner)
        } else {
            self.init(id: id, title: owner)
        }
    }
}
