import AppKit
import Foundation
import Observation
import os

/// Main application model for SwiftUI-first architecture.
@MainActor
@Observable
final class AppModel {
    private static let logger = Logger(subsystem: "com.claudelimits", category: "AppModel")

    // MARK: - Published State

    var settings: AppSettings = .default {
        didSet {
            guard hasLoadedSettings else { return }
            scheduleSettingsSave(previous: oldValue)
        }
    }

    private(set) var accountStates: [UUID: AccountState] = [:]
    private(set) var isRefreshing: Bool = false
    /// True while the app looks for sessions, so the user cannot start this twice
    private(set) var isAddingAccounts: Bool = false
    private(set) var isReady: Bool = false

    var isSetupComplete: Bool {
        !settings.accounts.isEmpty
    }

    /// Account chosen for the menu bar and the usage file
    var selectedAccount: ClaudeAccount? {
        settings.accounts.first { $0.id == settings.selectedAccountId } ?? settings.accounts.first
    }

    func state(of account: ClaudeAccount) -> AccountState {
        accountStates[account.id] ?? AccountState()
    }

    // MARK: - Dependencies

    @ObservationIgnored private let settingsRepository: SettingsRepositoryProtocol
    @ObservationIgnored private let sessionKeyStore: SessionKeyStore
    @ObservationIgnored private let usageService: UsageServiceProtocol
    @ObservationIgnored private let notificationService: NotificationServiceProtocol
    @ObservationIgnored private let sessionKeyImportService: SessionKeyImportServiceProtocol
    @ObservationIgnored private let usageExporter: UsageExporterProtocol

    // MARK: - Private

    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var settingsSaveTask: Task<Void, Never>?
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored private var hasLoadedSettings: Bool = false
    @ObservationIgnored private let refreshClock = ContinuousClock()

    // MARK: - Initialization

    init(
        settingsRepository: SettingsRepositoryProtocol = SettingsRepository(),
        sessionKeyStore: SessionKeyStore = SessionKeyStore(),
        usageService: UsageServiceProtocol? = nil,
        notificationService: NotificationServiceProtocol? = nil,
        sessionKeyImportService: SessionKeyImportServiceProtocol = SessionKeyImportService(),
        usageExporter: UsageExporterProtocol = UsageExporter()
    ) {
        self.settingsRepository = settingsRepository
        self.sessionKeyStore = sessionKeyStore
        self.sessionKeyImportService = sessionKeyImportService
        self.usageExporter = usageExporter

        self.usageService = usageService ?? UsageService(
            networkService: NetworkService(),
            cacheRepository: CacheRepository(),
            sessionKeyStore: sessionKeyStore
        )
        self.notificationService = notificationService ?? NotificationService(
            settingsRepository: settingsRepository
        )

        self.notificationService.setupDelegate()
    }

    // MARK: - Lifecycle

    func bootstrap() async {
        guard !isReady else { return }
        settings = await settingsRepository.load()
        hasLoadedSettings = true

        await takeOverSingleAccount()
        isReady = true
        startWakeObserver()

        if isSetupComplete {
            await refreshUsage(forceRefresh: true)
            startRefreshLoop()
            await lookUpMissingEmails()
        }
    }

    // MARK: - Usage

    func refreshUsage(forceRefresh: Bool = false) async {
        guard isSetupComplete, !isRefreshing else { return }

        isRefreshing = true
        defer { isRefreshing = false }

        await withTaskGroup(of: Void.self) { group in
            for account in settings.accounts {
                group.addTask {
                    await self.refreshUsage(of: account, forceRefresh: forceRefresh)
                }
            }
        }
    }

    private func refreshUsage(of account: ClaudeAccount, forceRefresh: Bool) async {
        do {
            let usageData = try await usageService.fetchUsage(for: account, forceRefresh: forceRefresh)
            await show(usageData, for: account)
        } catch {
            guard isKnown(account.id) else { return }
            var state = state(of: account)
            state.errorMessage = error.localizedDescription
            switch error {
            case AppError.sessionKeyInvalid, AppError.noSessionKey:
                state.isSessionExpired = true
            default:
                state.isSessionExpired = false
            }
            accountStates[account.id] = state
        }
    }

    private func show(_ usageData: UsageData, for account: ClaudeAccount) async {
        // The account can be removed while its request is running
        guard isKnown(account.id) else { return }

        accountStates[account.id] = AccountState(usageData: usageData)
        if account.id == selectedAccount?.id {
            await usageExporter.export(usageData)
        }
        await notificationService.evaluateThresholds(
            usageData: usageData,
            account: account,
            settings: settings
        )
    }

    private func isKnown(_ accountId: UUID) -> Bool {
        settings.accounts.contains { $0.id == accountId }
    }

    // MARK: - Accounts

    /// Add every account with usage limits that is signed in to one of the browsers.
    /// Accounts the app already knows get the new session key.
    func addAccountsFromBrowser() async throws -> AccountImportSummary {
        isAddingAccounts = true
        defer { isAddingAccounts = false }

        let sessions = try await sessionKeyImportService.importSessionKeys()
        var summary = try await addAccounts(of: sessions.sessionKeys.compactMap { try? SessionKey($0.value) })
        if summary.added.isEmpty {
            // The missing account may be in a browser that could not be read
            summary.problem = summary.problem ?? sessions.accessError
        }
        return summary
    }

    /// Add the accounts of a pasted session key or Cookie header
    func addAccounts(fromPasted rawValue: String) async throws -> AccountImportSummary {
        isAddingAccounts = true
        defer { isAddingAccounts = false }

        return try await addAccounts(of: [SessionKey(rawValue)])
    }

    /// Replace the rejected session key of one account with the one from the browser
    func signInAgain(to account: ClaudeAccount) async {
        isAddingAccounts = true
        defer { isAddingAccounts = false }

        do {
            guard let sessionKey = try await findSession(of: account) else {
                throw SessionKeyImportError.accountNotSignedIn(account.email.isEmpty ? account.displayName : account.email)
            }
            try await sessionKeyStore.save([account.id: sessionKey.value])
            await refreshUsage(of: account, forceRefresh: true)
        } catch {
            accountStates[account.id, default: AccountState()].errorMessage = error.localizedDescription
        }
    }

    func selectAccount(_ account: ClaudeAccount) {
        settings.selectedAccountId = account.id
        if let usageData = state(of: account).usageData {
            Task { await usageExporter.export(usageData) }
        }
    }

    func setTitle(_ title: String, of account: ClaudeAccount) {
        guard let index = settings.accounts.firstIndex(where: { $0.id == account.id }) else { return }
        settings.accounts[index].title = title
    }

    func removeAccount(_ account: ClaudeAccount) async throws {
        try await sessionKeyStore.removeSessionKey(for: account.id)

        var newSettings = settings
        newSettings.accounts.removeAll { $0.id == account.id }
        if newSettings.selectedAccountId == account.id {
            newSettings.selectedAccountId = nil
        }
        newSettings.isFirstLaunch = newSettings.accounts.isEmpty
        settings = newSettings
        accountStates[account.id] = nil

        if !isSetupComplete {
            refreshTask?.cancel()
        }
        await usageService.removeCachedUsage(for: account.id)
        try await settingsRepository.removeNotificationState(for: account.id)
    }

    private struct FoundAccount {
        let account: ClaudeAccount
        let sessionKey: SessionKey
        let usageData: UsageData
    }

    private func addAccounts(of sessionKeys: [SessionKey]) async throws -> AccountImportSummary {
        var found: [FoundAccount] = []
        var problem: Error?
        var rejection = SessionKeyImportError.invalidImportedSessionKey

        for sessionKey in sessionKeys {
            do {
                let organizations = try await usageService.fetchOrganizations(sessionKey: sessionKey)
                // The email address only labels the account, so the import works without it
                let email = try? await usageService.fetchEmail(sessionKey: sessionKey)
                for organization in organizations {
                    rejection = .noUsageLimits
                    guard let account = ClaudeAccount(organization: organization, email: email),
                          !found.contains(where: { $0.account.id == account.id }),
                          let usageData = try await usageService.fetchUsage(
                              organizationId: account.id,
                              sessionKey: sessionKey
                          ) else { continue }
                    found.append(FoundAccount(account: account, sessionKey: sessionKey, usageData: usageData))
                }
            } catch NetworkError.authenticationFailed {
                // An old session in one browser says nothing about the others
            } catch {
                problem = problem ?? error
            }
        }

        guard !found.isEmpty else { throw problem ?? rejection }

        var summary = try await save(found)
        summary.problem = problem
        return summary
    }

    private func save(_ found: [FoundAccount]) async throws -> AccountImportSummary {
        try await sessionKeyStore.save(
            Dictionary(uniqueKeysWithValues: found.map { ($0.account.id, $0.sessionKey.value) })
        )

        var summary = AccountImportSummary()
        var newSettings = settings
        for account in found.map(\.account) {
            if let index = newSettings.accounts.firstIndex(where: { $0.id == account.id }) {
                if !account.email.isEmpty {
                    newSettings.accounts[index].email = account.email
                }
                summary.renewed.append(newSettings.accounts[index])
            } else {
                newSettings.accounts.append(account)
                summary.added.append(account)
            }
        }
        newSettings.isFirstLaunch = false
        settings = newSettings

        for entry in found {
            await show(entry.usageData, for: entry.account)
        }
        startRefreshLoop()
        return summary
    }

    private func findSession(of account: ClaudeAccount) async throws -> SessionKey? {
        var problem: Error?
        for imported in try await sessionKeyImportService.importSessionKeys().sessionKeys {
            do {
                let sessionKey = try SessionKey(imported.value)
                let organizations = try await usageService.fetchOrganizations(sessionKey: sessionKey)
                if organizations.contains(where: { $0.organizationUUID == account.id }) {
                    return sessionKey
                }
            } catch NetworkError.authenticationFailed {
                // An old session in one browser says nothing about the others
            } catch {
                problem = problem ?? error
            }
        }
        if let problem { throw problem }
        return nil
    }

    // MARK: - Update from 2.0.x

    /// 2.0.x stored one session key in its own Keychain item. That item is cleared only after
    /// the key is safe in the new place, so a failed attempt is repeated at the next start.
    private func takeOverSingleAccount() async {
        guard let accountId = settings.cachedOrganizationId else { return }
        var newSettings = settings
        newSettings.cachedOrganizationId = nil

        do {
            // There are accounts already when the user refused the Keychain prompt and set up the app again
            if settings.accounts.isEmpty {
                guard let storedKey = await sessionKeyStore.legacySessionKey(),
                      let sessionKey = try? SessionKey(storedKey) else { return }
                try await sessionKeyStore.save([accountId: sessionKey.value])
                newSettings.accounts = [ClaudeAccount(id: accountId)]
                newSettings.isFirstLaunch = false
            }
            try await settingsRepository.save(newSettings)
            settings = newSettings
            try await sessionKeyStore.removeLegacySessionKey()
        } catch {
            Self.logger.error("Could not take over the account of 2.0.x: \(error.localizedDescription)")
        }
    }

    /// An account taken over from 2.0.x has no email address and no title yet
    private func lookUpMissingEmails() async {
        for account in settings.accounts where account.email.isEmpty {
            guard let storedKey = try? await sessionKeyStore.sessionKey(for: account.id),
                  let sessionKey = try? SessionKey(storedKey),
                  let organizations = try? await usageService.fetchOrganizations(sessionKey: sessionKey),
                  let organization = organizations.first(where: { $0.organizationUUID == account.id }) else { continue }
            let email = try? await usageService.fetchEmail(sessionKey: sessionKey)

            guard let found = ClaudeAccount(organization: organization, email: email),
                  let index = settings.accounts.firstIndex(where: { $0.id == account.id }) else { continue }
            settings.accounts[index].email = found.email
            if settings.accounts[index].title.isEmpty {
                settings.accounts[index].title = found.title
            }
        }
    }

    // MARK: - Menu Bar

    var menuBarIcon: MenuBarIconContent {
        let accounts = menuBarAccounts
        let labels = accounts.count > 1 ? ClaudeAccount.menuBarLabels(for: accounts) : []
        let entries = accounts.enumerated().map { index, account in
            MenuBarIconContent.Entry(
                state: accountStates[account.id],
                isRefreshing: isRefreshing,
                label: labels.isEmpty ? nil : labels[index]
            )
        }

        return MenuBarIconContent(
            entries: entries.isEmpty ? [MenuBarIconContent.Entry()] : entries,
            iconStyle: settings.iconStyle,
            isColored: settings.isColoredIcon
        )
    }

    private var menuBarAccounts: [ClaudeAccount] {
        switch settings.menuBarAccountMode {
        case .selected:
            break
        case .fullest:
            // An expired session keeps its last value forever, so it must not win
            let candidates = settings.accounts.compactMap { account in
                let state = state(of: account)
                return state.isSessionExpired ? nil : state.usageData.map { (account, $0.primaryUsage.percentage) }
            }
            if let fullest = candidates.max(by: { $0.1 < $1.1 }) {
                return [fullest.0]
            }
        case .all:
            return settings.accounts
        }
        return selectedAccount.map { [$0] } ?? []
    }

    // MARK: - Notifications

    func requestNotificationPermissionIfNeeded() async {
        let hasPermission = await notificationService.checkNotificationPermissions()
        if !hasPermission {
            _ = try? await notificationService.requestAuthorization()
        }
    }

    func checkNotificationPermissions() async -> Bool {
        await notificationService.checkNotificationPermissions()
    }

    func sendTestNotification() async throws {
        let account = selectedAccount
        try await notificationService.sendThresholdNotification(
            percentage: 85.0,
            threshold: .warning,
            resetTime: Date().addingTimeInterval(3600),
            limitName: account.flatMap { state(of: $0).usageData?.primaryLimitName } ?? UsageData.sessionLimitName,
            accountName: settings.accounts.count > 1 ? account?.displayName : nil
        )
    }

    // MARK: - Private

    private func scheduleSettingsSave(previous: AppSettings) {
        settingsSaveTask?.cancel()
        settingsSaveTask = Task {
            try? await settingsRepository.save(settings)
        }

        if previous.refreshInterval != settings.refreshInterval {
            startRefreshLoop()
        }
    }

    private func startRefreshLoop() {
        refreshTask?.cancel()
        guard isSetupComplete else { return }

        let interval = Duration.seconds(Int(settings.refreshInterval))
        refreshTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                do {
                    try await self.refreshClock.sleep(for: interval)
                } catch {
                    return
                }
                await self.refreshUsage()
            }
        }
    }

    private func startWakeObserver() {
        wakeTask?.cancel()
        wakeTask = Task { [weak self] in
            guard let self else { return }
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) {
                await self.refreshUsage(forceRefresh: true)
            }
        }
    }

    // MARK: - Demo Mode

    #if DEBUG
    /// Applies demo state for screenshots.
    /// Skips normal bootstrap and sets state directly.
    /// Settings count as not loaded, so demo accounts never replace the saved ones.
    func applyDemoState(
        settings: AppSettings,
        accountStates: [UUID: AccountState],
        isRefreshing: Bool
    ) {
        self.settings = settings
        self.accountStates = accountStates
        self.isRefreshing = isRefreshing
        self.isReady = true
        // Don't start refresh loop or wake observer in demo mode
    }
    #endif

}
