import XCTest
@testable import ClaudeLimits

final class ClaudeAccountTests: XCTestCase {
    func test_teamAccount_showsCompanyAndEmail() throws {
        let account = try XCTUnwrap(makeAccount(organization: "Example GmbH", email: "jo@example.com"))

        XCTAssertEqual(account.displayName, "Example GmbH")
        XCTAssertEqual(account.subtitle, "jo@example.com")
    }

    func test_personalAccount_showsTheEmailUntilItHasATitle() throws {
        var account = try XCTUnwrap(makeAccount(
            organization: "jo@example.com's Organization",
            email: "jo@example.com"
        ))
        XCTAssertEqual(account.displayName, "jo@example.com")
        XCTAssertNil(account.subtitle)

        account.title = "Private"
        XCTAssertEqual(account.displayName, "Private")
        XCTAssertEqual(account.subtitle, "jo@example.com")

        account.title = "  "
        XCTAssertEqual(account.displayName, "jo@example.com")
    }

    func test_whenClaudeReturnsNoEmail_theOrganizationNameIsUsed() {
        XCTAssertEqual(makeAccount(organization: "jo@example.com's Organization", email: nil)?.email, "jo@example.com")
        XCTAssertEqual(makeAccount(organization: "Jo’s Organisation", email: nil)?.displayName, "Jo")
        XCTAssertEqual(ClaudeAccount(id: UUID()).displayName, "Claude")
    }

    func test_menuBarLabels_areShortTitlesOrInitialsAsLongAsTheyDiffer() {
        XCTAssertEqual(labels("JOB", "private"), ["JOB", "P"])
        XCTAssertEqual(labels("Company", "Other", "company 2"), ["1", "2", "3"])
    }

    private func makeAccount(organization: String, email: String?) -> ClaudeAccount? {
        ClaudeAccount(
            organization: Organization(id: 1, uuid: UUID().uuidString, name: organization),
            email: email
        )
    }

    private func labels(_ titles: String...) -> [String] {
        ClaudeAccount.menuBarLabels(for: titles.map { ClaudeAccount(id: UUID(), title: $0) })
    }
}
