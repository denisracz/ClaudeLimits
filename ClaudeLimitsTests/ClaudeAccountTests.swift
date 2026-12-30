import XCTest
@testable import ClaudeLimits

final class ClaudeAccountTests: XCTestCase {
    func test_nameOfPersonalOrganization_isShortened() {
        XCTAssertEqual(name(of: "jo@example.com's Organization"), "jo@example.com")
        XCTAssertEqual(name(of: "Jo’s Organisation"), "Jo")
        XCTAssertEqual(name(of: "Example GmbH"), "Example GmbH")
    }

    func test_accountWithoutName_hasAFallback() {
        XCTAssertEqual(ClaudeAccount(id: UUID(), name: "  ").displayName, "Claude")
    }

    func test_menuBarLabels_areInitialsAsLongAsTheyDiffer() {
        XCTAssertEqual(ClaudeAccount.menuBarLabels(for: accounts("Work", "private")), ["W", "P"])
        XCTAssertEqual(ClaudeAccount.menuBarLabels(for: accounts("Work", "Other", "work 2")), ["1", "2", "3"])
    }

    private func name(of organizationName: String) -> String {
        ClaudeAccount.name(for: Organization(id: 1, uuid: UUID().uuidString, name: organizationName))
    }

    private func accounts(_ names: String...) -> [ClaudeAccount] {
        names.map { ClaudeAccount(id: UUID(), name: $0) }
    }
}
