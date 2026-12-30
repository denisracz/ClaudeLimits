import Foundation

/// Which accounts the menu bar icon shows when there is more than one
enum MenuBarAccountMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case selected
    case fullest
    case all

    var id: String { rawValue }

    /// Display name for settings UI
    var displayName: String {
        switch self {
        case .selected: return "Selected account"
        case .fullest: return "Fullest account"
        case .all: return "All accounts"
        }
    }

    /// Explanation for settings UI
    var explanation: String {
        switch self {
        case .selected: return "Click an account in the popover to select it"
        case .fullest: return "The account closest to its limit"
        case .all: return "All accounts side by side"
        }
    }
}
