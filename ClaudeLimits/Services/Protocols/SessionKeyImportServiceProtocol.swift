import Foundation

/// Browser import result for a Claude session key.
struct ImportedSessionKey: Equatable, Sendable {
    let value: String
    let sourceDescription: String
}

/// All Claude sessions found in the browsers
struct ImportedSessions {
    let sessionKeys: [ImportedSessionKey]

    /// Set when a browser could not be read
    let accessError: SessionKeyImportError?
}

/// Errors that can occur while importing a session key from browser cookies.
enum SessionKeyImportError: LocalizedError {
    case noSessionKeyFound
    case accessDenied
    case safariAccessDenied
    case browserKeychainAccessDenied(String)
    case invalidImportedSessionKey
    case noUsageLimits
    case accountNotSignedIn(String)

    var errorDescription: String? {
        switch self {
        case .noSessionKeyFound:
            return "No Claude browser session found. Sign in to claude.ai and try again."
        case .accessDenied:
            return "ClaudeLimits could not access browser cookies. Allow the macOS prompt or paste your session."
        case .safariAccessDenied:
            return "Safari needs Full Disk Access to import cookies. Use Chrome/Arc/Brave or paste your session."
        case .browserKeychainAccessDenied(let browserName):
            return "Allow \(browserName) Safe Storage in Keychain, or paste your session."
        case .invalidImportedSessionKey:
            return "Claude rejected this session. Sign in to claude.ai again and retry."
        case .noUsageLimits:
            return "Claude reports no usage limits for this account."
        case .accountNotSignedIn(let accountName):
            return "No browser is signed in to \(accountName). Sign in at claude.ai and try again."
        }
    }

    var offersFullDiskAccessSettings: Bool {
        if case .safariAccessDenied = self {
            return true
        }
        return false
    }
}

/// Protocol for importing Claude session keys from local browser data.
protocol SessionKeyImportServiceProtocol: Actor {
    /// Find every signed-in session in all browsers and profiles.
    /// Throws when there is none.
    func importSessionKeys() async throws -> ImportedSessions
}
