//
//  SettingsRepositoryTests.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import XCTest
@testable import ClaudeLimits

final class SettingsRepositoryTests: XCTestCase {
    func test_settingsPersistAcrossLaunches() async throws {
        let suiteName = "SettingsRepositoryTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: suiteName)
        defer { userDefaults?.removePersistentDomain(forName: suiteName) }

        let repository = SettingsRepository(userDefaults: userDefaults ?? .standard)
        var settings = AppSettings.default
        settings.refreshInterval = 300
        settings.hasNotificationsEnabled = false
        settings.isFirstLaunch = false
        settings.accounts = [
            ClaudeAccount(id: UUID(), title: "Work", email: "jo@example.com"),
            ClaudeAccount(id: UUID(), title: "Private"),
        ]
        settings.selectedAccountId = settings.accounts.last?.id
        settings.menuBarAccountMode = .all
        settings.iconStyle = .segments
        settings.isColoredIcon = false

        try await repository.save(settings)
        let loaded = await repository.load()

        XCTAssertEqual(loaded, settings)
    }

    func test_settingsOfAnOlderVersion_keepValuesAndUseDefaultsForNewOnes() throws {
        let data = """
        {
          "refresh_interval": 300,
          "notifications_enabled": false,
          "notification_thresholds": {
            "warning_threshold": 70,
            "critical_threshold": 90,
            "notify_on_reset": false
          },
          "is_first_launch": false,
          "cached_organization_id": "\(TestConstants.organizationUUIDString)",
          "show_sonnet_usage": true,
          "icon_style": "segments"
        }
        """.data(using: .utf8)!

        let settings = try JSONDecoder().decode(AppSettings.self, from: data)

        XCTAssertEqual(settings.refreshInterval, 300)
        XCTAssertEqual(settings.cachedOrganizationId, UUID(uuidString: TestConstants.organizationUUIDString))
        XCTAssertTrue(settings.isColoredIcon)
        XCTAssertTrue(settings.accounts.isEmpty)
        XCTAssertNil(settings.selectedAccountId)
        XCTAssertEqual(settings.menuBarAccountMode, .selected)
    }

    func test_notificationStatePersistsAcrossLaunches() async throws {
        let suiteName = "SettingsRepositoryTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: suiteName)
        defer { userDefaults?.removePersistentDomain(forName: suiteName) }

        let repository = SettingsRepository(userDefaults: userDefaults ?? .standard)
        var state = NotificationState()
        state.hasWarningBeenNotified = true
        state.hasCriticalBeenNotified = true
        state.lastPercentage = 85

        let accountId = UUID()
        try await repository.saveNotificationState(state, for: accountId)
        let loaded = await repository.loadNotificationState(for: accountId)
        let other = await repository.loadNotificationState(for: UUID())

        XCTAssertEqual(loaded, state)
        XCTAssertEqual(other, NotificationState())

        try await repository.removeNotificationState(for: accountId)
        let removed = await repository.loadNotificationState(for: accountId)

        XCTAssertEqual(removed, NotificationState())
    }
}
