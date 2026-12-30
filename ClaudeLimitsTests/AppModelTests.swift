//
//  AppModelTests.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import XCTest
@testable import ClaudeLimits

@MainActor
final class AppModelTests: XCTestCase {
    private let work = ClaudeAccount(id: UUID(), title: "Work")
    private let personal = ClaudeAccount(id: UUID(), title: "Private")
    private let workUsage = makeUsageData(percentage: TestConstants.sessionPercentage)
    private let personalUsage = makeUsageData(percentage: TestConstants.cachedPercentage)

    // MARK: - Launch and refresh

    func test_bootstrap_withoutAccounts_showsSetupState() async {
        let context = makeContext()

        await context.appModel.bootstrap()

        XCTAssertTrue(context.appModel.isReady)
        XCTAssertFalse(context.appModel.isSetupComplete)
        XCTAssertNil(context.appModel.selectedAccount)
        XCTAssertEqual(context.appModel.menuBarIcon.entries.count, 1)
    }

    func test_userWithTwoAccounts_seesUsageOfBothAfterLaunch() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage)]
        )

        await context.appModel.bootstrap()

        XCTAssertTrue(context.appModel.isSetupComplete)
        XCTAssertFalse(context.appModel.isRefreshing)
        XCTAssertEqual(context.appModel.state(of: work), AccountState(usageData: workUsage))
        XCTAssertEqual(context.appModel.state(of: personal), AccountState(usageData: personalUsage))
        XCTAssertEqual(context.notifications.evaluatedUsageData, [work.id: workUsage, personal.id: personalUsage])
    }

    func test_whenOneAccountFails_theOtherIsStillUpdated() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .failure(AppError.sessionKeyInvalid), personal.id: .success(personalUsage)]
        )

        await context.appModel.bootstrap()

        XCTAssertTrue(context.appModel.state(of: work).isSessionExpired)
        XCTAssertNotNil(context.appModel.state(of: work).errorMessage)
        XCTAssertNil(context.notifications.evaluatedUsageData[work.id])
        XCTAssertEqual(context.appModel.state(of: personal), AccountState(usageData: personalUsage))
    }

    func test_failedRefresh_keepsLastUsageAndNextOneClearsTheError() async {
        let failure = TestError(message: TestConstants.fetchFailureMessage)
        let context = makeContext(accounts: [work], usage: [work.id: .success(workUsage)])
        await context.appModel.bootstrap()

        await context.usageService.setUsage(.failure(failure), for: work.id)
        await context.appModel.refreshUsage()

        XCTAssertEqual(context.appModel.state(of: work).usageData, workUsage)
        XCTAssertEqual(context.appModel.state(of: work).errorMessage, failure.localizedDescription)

        await context.usageService.setUsage(.success(personalUsage), for: work.id)
        await context.appModel.refreshUsage()

        XCTAssertEqual(context.appModel.state(of: work), AccountState(usageData: personalUsage))
    }

    func test_onlyARejectedSessionKey_asksToSignInAgain() async {
        let otherErrors: [Error] = [
            AppError.apiResponseInvalid,
            AppError.networkError(.invalidResponse),
            AppError.keychainError(.accessDenied),
        ]
        for error in otherErrors {
            let context = makeContext(accounts: [work], usage: [work.id: .failure(error)])
            await context.appModel.bootstrap()

            XCTAssertNotNil(context.appModel.state(of: work).errorMessage)
            XCTAssertFalse(context.appModel.state(of: work).isSessionExpired)
        }

        let context = makeContext(accounts: [work], usage: [work.id: .failure(AppError.sessionKeyInvalid)])
        await context.appModel.bootstrap()

        XCTAssertTrue(context.appModel.state(of: work).isSessionExpired)
    }

    // MARK: - Update from 2.0.x

    func test_accountOfOlderVersion_isTakenOverWithTitleAndEmail() async {
        let keychain = KeychainRepositoryFake(items: ["default": TestConstants.sessionKeyValue])
        let context = makeContext(
            keychain: keychain,
            legacyOrganizationId: work.id,
            usage: [work.id: .success(workUsage)],
            organizations: [TestConstants.sessionKeyValue: [work]],
            emails: [TestConstants.sessionKeyValue: "jo@example.com"]
        )

        await context.appModel.bootstrap()

        let storedKey = try? await context.sessionKeyStore.sessionKey(for: work.id)
        let items = await keychain.items
        let savedAccounts = await context.settingsRepository.settings.accounts
        XCTAssertEqual(storedKey, TestConstants.sessionKeyValue)
        XCTAssertNil(items["default"])
        XCTAssertEqual(savedAccounts.map(\.id), [work.id])
        XCTAssertEqual(
            context.appModel.settings.accounts,
            [ClaudeAccount(id: work.id, title: "Work", email: "jo@example.com")]
        )
        XCTAssertNil(context.appModel.settings.cachedOrganizationId)
        XCTAssertEqual(context.appModel.state(of: work).usageData, workUsage)
    }

    func test_accountOfOlderVersion_isTakenOverOffline() async {
        let context = makeContext(
            keychain: KeychainRepositoryFake(items: ["default": TestConstants.sessionKeyValue]),
            legacyOrganizationId: work.id,
            organizations: [:]
        )

        await context.appModel.bootstrap()

        XCTAssertEqual(context.appModel.settings.accounts.map(\.id), [work.id])
        XCTAssertEqual(context.appModel.selectedAccount?.displayName, "Claude")
    }

    func test_whenTheKeychainCannotBeWritten_theOldSessionKeyIsKept() async {
        let keychain = KeychainRepositoryFake(items: ["default": TestConstants.sessionKeyValue], isSavingBroken: true)
        let context = makeContext(keychain: keychain, legacyOrganizationId: work.id)

        await context.appModel.bootstrap()

        let items = await keychain.items
        XCTAssertEqual(items, ["default": TestConstants.sessionKeyValue])
        XCTAssertEqual(context.appModel.settings.cachedOrganizationId, work.id)
        XCTAssertFalse(context.appModel.isSetupComplete)
    }

    func test_removedAccountOfOlderVersion_doesNotComeBackWhenTheOldItemCannotBeDeleted() async throws {
        let keychain = KeychainRepositoryFake(
            items: ["default": TestConstants.sessionKeyValue],
            isDeletingRefused: true
        )
        let context = makeContext(keychain: keychain, legacyOrganizationId: work.id)
        await context.appModel.bootstrap()
        let oldItem = await keychain.items["default"]
        XCTAssertEqual(oldItem, "removed")

        let account = try XCTUnwrap(context.appModel.selectedAccount)
        try await context.appModel.removeAccount(account)

        let nextStart = makeContext(keychain: keychain, savedSettings: context.appModel.settings)
        await nextStart.appModel.bootstrap()
        XCTAssertFalse(nextStart.appModel.isSetupComplete)
    }

    func test_refusedAccountOfOlderVersion_isClearedOnceTheAppIsSetUpAgain() async {
        let keychain = KeychainRepositoryFake(items: ["default": TestConstants.sessionKeyValue])
        let context = makeContext(accounts: [personal], keychain: keychain, legacyOrganizationId: work.id)

        await context.appModel.bootstrap()

        let items = await keychain.items
        XCTAssertNil(items["default"])
        XCTAssertNil(context.appModel.settings.cachedOrganizationId)
        XCTAssertEqual(context.appModel.settings.accounts, [personal])
    }

    // MARK: - Adding accounts

    func test_addingFromBrowser_addsAccountsOfAllSessionsOnce() async throws {
        let withoutLimits = ClaudeAccount(id: UUID(), title: "API")
        let context = makeContext(
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage), withoutLimits.id: .success(nil)],
            organizations: ["sk-ant-chrome": [withoutLimits, work], "sk-ant-edge": [work, personal]],
            importService: SessionKeyImportServiceStub(
                sessionKeys: ["sk-ant-expired", "sk-ant-chrome", "sk-ant-edge"],
                accessError: .safariAccessDenied
            )
        )
        await context.appModel.bootstrap()

        let summary = try await context.appModel.addAccountsFromBrowser()

        XCTAssertEqual(summary.added, [work, personal])
        XCTAssertEqual(summary.message, "Added Work, Private")
        XCTAssertNil(summary.problem)
        XCTAssertEqual(context.appModel.settings.accounts, [work, personal])
        XCTAssertEqual(context.appModel.selectedAccount, work)
        XCTAssertEqual(context.appModel.state(of: personal).usageData, personalUsage)
        XCTAssertFalse(context.appModel.isAddingAccounts)
    }

    func test_titleChosenByTheUser_staysWhenTheEmailIsFoundLater() async throws {
        let titled = ClaudeAccount(id: work.id, title: "Office")
        let context = makeContext(
            accounts: [titled],
            usage: [work.id: .success(workUsage)],
            organizations: ["sk-ant-Office": [work]],
            emails: ["sk-ant-Office": "jo@example.com"]
        )

        await context.appModel.bootstrap()

        XCTAssertEqual(
            context.appModel.settings.accounts,
            [ClaudeAccount(id: work.id, title: "Office", email: "jo@example.com")]
        )
    }

    func test_addingAKnownAccount_onlyRenewsItsKeyAndKeepsItsTitle() async throws {
        let renamed = ClaudeAccount(id: work.id, title: "My job")
        let context = makeContext(
            accounts: [renamed],
            usage: [work.id: .success(workUsage)],
            organizations: ["sk-ant-renewed": [work]],
            importService: SessionKeyImportServiceStub(
                sessionKeys: ["sk-ant-renewed"],
                accessError: .safariAccessDenied
            )
        )
        await context.appModel.bootstrap()

        let summary = try await context.appModel.addAccountsFromBrowser()

        let storedKey = try await context.sessionKeyStore.sessionKey(for: work.id)
        XCTAssertTrue(summary.added.isEmpty)
        XCTAssertEqual(summary.renewed, [renamed])
        XCTAssertNotNil(summary.problem, "The missing account may be in the browser that could not be read")
        XCTAssertEqual(context.appModel.settings.accounts, [renamed])
        XCTAssertEqual(storedKey, "sk-ant-renewed")
    }

    func test_whenOneAccountCannotBeChecked_theOthersAreAddedAndTheProblemIsReported() async throws {
        let context = makeContext(
            usage: [work.id: .failure(AppError.networkError(.networkUnavailable)), personal.id: .success(personalUsage)],
            organizations: ["sk-ant-chrome": [work], "sk-ant-edge": [personal]],
            importService: SessionKeyImportServiceStub(sessionKeys: ["sk-ant-chrome", "sk-ant-edge"])
        )
        await context.appModel.bootstrap()

        let summary = try await context.appModel.addAccountsFromBrowser()

        XCTAssertEqual(summary.added, [personal])
        XCTAssertNotNil(summary.problem)
    }

    func test_addingFromBrowser_withRejectedSession_staysInSetup() async {
        let context = makeContext(importService: SessionKeyImportServiceStub(sessionKeys: ["sk-ant-expired"]))
        await context.appModel.bootstrap()

        do {
            _ = try await context.appModel.addAccountsFromBrowser()
            XCTFail("Expected invalidImportedSessionKey to be thrown")
        } catch SessionKeyImportError.invalidImportedSessionKey {
            XCTAssertFalse(context.appModel.isSetupComplete)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_pastingASessionKey_addsItsAccount() async throws {
        let context = makeContext(
            usage: [work.id: .success(workUsage)],
            organizations: [TestConstants.sessionKeyValue: [work]]
        )
        await context.appModel.bootstrap()

        let summary = try await context.appModel.addAccounts(fromPasted: "sessionKey=\(TestConstants.sessionKeyValue)")

        XCTAssertEqual(summary.added, [work])
        XCTAssertTrue(context.appModel.isSetupComplete)
        XCTAssertFalse(context.appModel.settings.isFirstLaunch)
    }

    func test_pastingASessionKeyOfAnAccountWithoutLimits_staysInSetup() async {
        let context = makeContext(
            usage: [work.id: .success(nil)],
            organizations: [TestConstants.sessionKeyValue: [work]]
        )
        await context.appModel.bootstrap()

        do {
            _ = try await context.appModel.addAccounts(fromPasted: TestConstants.sessionKeyValue)
            XCTFail("Expected noUsageLimits to be thrown")
        } catch SessionKeyImportError.noUsageLimits {
            XCTAssertFalse(context.appModel.isSetupComplete)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    // MARK: - Signing in again

    func test_signingInAgain_renewsOnlyThatAccount() async throws {
        let context = makeContext(
            accounts: [work],
            usage: [work.id: .failure(AppError.sessionKeyInvalid), personal.id: .success(personalUsage)],
            organizations: ["sk-ant-private": [personal], "sk-ant-renewed": [work]],
            importService: SessionKeyImportServiceStub(sessionKeys: ["sk-ant-private", "sk-ant-renewed"])
        )
        await context.appModel.bootstrap()
        await context.usageService.setUsage(.success(workUsage), for: work.id)

        await context.appModel.signInAgain(to: work)

        let storedKey = try await context.sessionKeyStore.sessionKey(for: work.id)
        XCTAssertEqual(storedKey, "sk-ant-renewed")
        XCTAssertEqual(context.appModel.state(of: work), AccountState(usageData: workUsage))
        XCTAssertEqual(context.appModel.settings.accounts, [work])
    }

    func test_signingInAgain_withoutBrowserSessionOfThatAccount_saysSo() async {
        let context = makeContext(
            accounts: [work],
            usage: [work.id: .failure(AppError.sessionKeyInvalid)],
            organizations: ["sk-ant-private": [personal]],
            importService: SessionKeyImportServiceStub(sessionKeys: ["sk-ant-private"])
        )
        await context.appModel.bootstrap()

        await context.appModel.signInAgain(to: work)

        let state = context.appModel.state(of: work)
        XCTAssertTrue(state.isSessionExpired)
        XCTAssertTrue(state.errorMessage?.contains("No browser is signed in to Work") == true)
    }

    // MARK: - Selecting and removing

    func test_usageFile_followsTheSelectedAccount() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage)]
        )
        await context.appModel.bootstrap()
        let afterLaunch = await context.exporter.exported

        context.appModel.selectAccount(personal)
        await context.appModel.refreshUsage()
        let afterSelecting = await context.exporter.exported.last

        XCTAssertEqual(afterLaunch, [workUsage])
        XCTAssertEqual(afterSelecting, personalUsage)
    }

    func test_removingTheSelectedAccount_selectsTheOther() async throws {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage)]
        )
        await context.appModel.bootstrap()
        context.appModel.selectAccount(work)

        try await context.appModel.removeAccount(work)

        let removedKey = try await context.sessionKeyStore.sessionKey(for: work.id)
        let keptKey = try await context.sessionKeyStore.sessionKey(for: personal.id)
        XCTAssertNil(removedKey)
        XCTAssertNotNil(keptKey)
        XCTAssertEqual(context.appModel.settings.accounts, [personal])
        XCTAssertEqual(context.appModel.selectedAccount, personal)
        XCTAssertNil(context.appModel.accountStates[work.id])
    }

    func test_removingTheLastAccount_returnsToSetupState() async throws {
        let context = makeContext(accounts: [work], usage: [work.id: .success(workUsage)])
        await context.appModel.bootstrap()

        try await context.appModel.removeAccount(work)

        XCTAssertFalse(context.appModel.isSetupComplete)
        XCTAssertTrue(context.appModel.settings.isFirstLaunch)
    }

    // MARK: - Menu bar

    func test_menuBar_showsTheAccountsOfTheChosenMode() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage)]
        )
        await context.appModel.bootstrap()

        XCTAssertEqual(context.menuBarPercentages, [TestConstants.sessionPercentage])
        XCTAssertNil(context.appModel.menuBarIcon.entries.first?.label)

        context.appModel.settings.menuBarAccountMode = .fullest
        XCTAssertEqual(context.menuBarPercentages, [TestConstants.cachedPercentage])

        context.appModel.settings.menuBarAccountMode = .all
        XCTAssertEqual(context.menuBarPercentages, [TestConstants.sessionPercentage, TestConstants.cachedPercentage])
        XCTAssertEqual(context.appModel.menuBarIcon.entries.map(\.label), ["Work", "P"])
    }

    func test_fullestAccount_isTheFirstOneWhenUsageIsEqual() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [
                work.id: .success(makeUsageData(percentage: 50, weeklyPercentage: 1)),
                personal.id: .success(makeUsageData(percentage: 50, weeklyPercentage: 2)),
            ]
        )
        await context.appModel.bootstrap()
        context.appModel.settings.menuBarAccountMode = .fullest

        XCTAssertEqual(context.appModel.menuBarIcon.entries.map(\.weeklyPercentage), [1])
    }

    func test_fullestAccount_ignoresAnExpiredSession() async {
        let context = makeContext(
            accounts: [work, personal],
            usage: [work.id: .success(workUsage), personal.id: .success(personalUsage)]
        )
        await context.appModel.bootstrap()
        context.appModel.settings.menuBarAccountMode = .fullest

        await context.usageService.setUsage(.failure(AppError.sessionKeyInvalid), for: personal.id)
        await context.appModel.refreshUsage()

        XCTAssertEqual(context.menuBarPercentages, [TestConstants.sessionPercentage])
    }

    // MARK: - Notifications

    func test_userWithNotificationPermission_doesNotSeePermissionPrompt() async {
        let context = makeContext()
        context.notifications.hasPermission = true

        await context.appModel.requestNotificationPermissionIfNeeded()

        XCTAssertEqual(context.notifications.requestAuthorizationCallCount, 0)
    }

    func test_userWithoutNotificationPermission_isPromptedForPermission() async {
        let context = makeContext()
        context.notifications.hasPermission = false

        await context.appModel.requestNotificationPermissionIfNeeded()

        XCTAssertEqual(context.notifications.requestAuthorizationCallCount, 1)
    }

    func test_testNotification_namesTheAccountOnlyWhenThereAreSeveral() async throws {
        let single = makeContext(accounts: [work])
        await single.appModel.bootstrap()
        try await single.appModel.sendTestNotification()

        XCTAssertEqual(single.notifications.sentThresholdType, .warning)
        XCTAssertEqual(single.notifications.sentThresholdPercentage, 85.0)
        XCTAssertNil(single.notifications.sentAccountName)

        let several = makeContext(accounts: [work, personal])
        await several.appModel.bootstrap()
        try await several.appModel.sendTestNotification()

        XCTAssertEqual(several.notifications.sentAccountName, "Work")
    }
}

// MARK: - Helpers

@MainActor
private struct Context {
    let appModel: AppModel
    let sessionKeyStore: SessionKeyStore
    let settingsRepository: SettingsRepositoryFake
    let usageService: UsageServiceStub
    let notifications: NotificationServiceSpy
    let exporter: UsageExporterSpy

    var menuBarPercentages: [Double] {
        appModel.menuBarIcon.entries.map(\.percentage)
    }
}

/// App with the given accounts, each with a session key in the Keychain
@MainActor
private func makeContext(
    accounts: [ClaudeAccount] = [],
    keychain: KeychainRepositoryFake? = nil,
    legacyOrganizationId: UUID? = nil,
    savedSettings: AppSettings? = nil,
    usage: [UUID: Result<UsageData?, Error>] = [:],
    organizations: [String: [ClaudeAccount]] = [:],
    emails: [String: String] = [:],
    importService: SessionKeyImportServiceStub = SessionKeyImportServiceStub(sessionKeys: [])
) -> Context {
    var settings = AppSettings.default
    settings.accounts = accounts
    settings.cachedOrganizationId = legacyOrganizationId

    let keys = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id.uuidString, "sk-ant-\($0.title)") })
    let json = String(decoding: try! JSONEncoder().encode(keys), as: UTF8.self)
    let sessionKeyStore = SessionKeyStore(
        keychainRepository: keychain ?? KeychainRepositoryFake(items: accounts.isEmpty ? [:] : ["accounts": json])
    )

    let settingsRepository = SettingsRepositoryFake(settings: savedSettings ?? settings)
    let usageService = UsageServiceStub(
        usage: usage,
        organizations: organizations.mapValues { accounts in
            .success(accounts.map { Organization(id: 1, uuid: $0.id.uuidString, name: $0.title) })
        },
        emails: emails
    )
    let notifications = NotificationServiceSpy()
    let exporter = UsageExporterSpy()

    return Context(
        appModel: AppModel(
            settingsRepository: settingsRepository,
            sessionKeyStore: sessionKeyStore,
            usageService: usageService,
            notificationService: notifications,
            sessionKeyImportService: importService,
            usageExporter: exporter
        ),
        sessionKeyStore: sessionKeyStore,
        settingsRepository: settingsRepository,
        usageService: usageService,
        notifications: notifications,
        exporter: exporter
    )
}

private func makeUsageData(
    percentage: Double,
    weeklyPercentage: Double = TestConstants.weeklyPercentage
) -> UsageData {
    let resetDate = Date().addingTimeInterval(TestConstants.oneHourInterval)
    return UsageData(
        sessionUsage: UsageLimit(utilization: percentage, resetAt: resetDate),
        weeklyUsage: UsageLimit(utilization: weeklyPercentage, resetAt: resetDate),
        sonnetUsage: nil,
        lastUpdated: Date()
    )
}
