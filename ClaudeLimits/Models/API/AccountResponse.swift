import Foundation

/// The login a session key belongs to
struct AccountResponse: Codable {
    let emailAddress: String?

    enum CodingKeys: String, CodingKey {
        case emailAddress = "email_address"
    }
}
