//
//  NotificationServiceTests.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import XCTest
@testable import ClaudeLimits

@MainActor
final class NotificationServiceTests: XCTestCase {
    func test_userReceivesWarningNotificationWhenUsageCrossesThreshold() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        let usageData = makeUsageData(percentage: 80)

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 1)
        XCTAssertEqual(notificationCenter.addedRequests.first?.content.userInfo["threshold"] as? String, "warning")
    }

    func test_userWithNotificationsDisabled_doesNotReceiveThresholdNotification() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = false
        settings.notificationThresholds.warningThreshold = 75

        let usageData = makeUsageData(percentage: 80)

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        XCTAssertTrue(notificationCenter.addedRequests.isEmpty)
    }

    func test_userWithoutSystemPermission_doesNotReceiveNotification() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        notificationCenter.authorizationStatus = .denied

        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75

        let usageData = makeUsageData(percentage: 80)

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        XCTAssertTrue(notificationCenter.addedRequests.isEmpty)
    }

    func test_userDoesNotReceiveDuplicateWarningWithoutDroppingBelowThreshold() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        let usageData = makeUsageData(percentage: 80)

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)
        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 1)
    }

    func test_userCrossesCriticalThreshold_receivesCriticalNotification() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        let usageData = makeUsageData(percentage: 95)

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        let sentCritical = notificationCenter.addedRequests.contains { request in
            request.content.userInfo["threshold"] as? String == "critical"
        }
        XCTAssertTrue(sentCritical)
    }

    func test_userReceivesWarningAgainAfterDroppingBelowThreshold() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        await service.evaluateThresholds(usageData: makeUsageData(percentage: 80), account: account, settings: settings)
        await service.evaluateThresholds(usageData: makeUsageData(percentage: 50), account: account, settings: settings)
        await service.evaluateThresholds(usageData: makeUsageData(percentage: 80), account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 2)
    }

    func test_userReceivesResetNotificationWhenUsageResets() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.isNotifiedOnReset = true

        var state = NotificationState()
        state.lastPercentage = 50
        try? await settingsRepository.saveNotificationState(state, for: account.id)

        await service.evaluateThresholds(usageData: makeUsageData(percentage: 0), account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 1)
        XCTAssertEqual(notificationCenter.addedRequests.first?.content.categoryIdentifier, "usage.reset")
    }

    func test_userWithoutFiveHourLimit_receivesWeeklyWarningNotification() async {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        let resetDate = Date().addingTimeInterval(TestConstants.oneHourInterval)
        let usageData = UsageData(
            sessionUsage: nil,
            weeklyUsage: UsageLimit(utilization: 80, resetAt: resetDate),
            sonnetUsage: nil,
            lastUpdated: Date()
        )

        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 1)
        let content = notificationCenter.addedRequests.first?.content
        XCTAssertEqual(content?.userInfo["threshold"] as? String, "warning")
        XCTAssertTrue(content?.body.contains("80% of your weekly limit") == true)
    }

    func test_whenFiveHourLimitDisappears_staleSessionWarningDoesNotSuppressWeeklyWarning() async throws {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )
        // State saved by an older version while tracking the 5-hour session
        try await settingsRepository.saveNotificationState(
            NotificationState(hasWarningBeenNotified: true, hasCriticalBeenNotified: false, lastPercentage: 80),
            for: account.id
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.warningThreshold = 75
        settings.notificationThresholds.criticalThreshold = 90

        await service.evaluateThresholds(usageData: makeWeeklyOnlyUsageData(percentage: 85), account: account, settings: settings)

        XCTAssertEqual(notificationCenter.addedRequests.count, 1)
        XCTAssertEqual(notificationCenter.addedRequests.first?.content.userInfo["threshold"] as? String, "warning")
        let state = await settingsRepository.loadNotificationState(for: account.id)
        XCTAssertEqual(state.trackedLimit, UsageData.weeklyLimitName)
    }

    func test_whenFiveHourLimitDisappears_doesNotSendFalseResetNotification() async throws {
        let settingsRepository = SettingsRepositoryFake()
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: settingsRepository,
            notificationCenter: notificationCenter
        )
        try await settingsRepository.saveNotificationState(
            NotificationState(lastPercentage: 30, trackedLimit: UsageData.sessionLimitName),
            for: account.id
        )

        var settings = AppSettings.default
        settings.hasNotificationsEnabled = true
        settings.notificationThresholds.isNotifiedOnReset = true

        await service.evaluateThresholds(usageData: makeWeeklyOnlyUsageData(percentage: 0), account: account, settings: settings)

        XCTAssertTrue(notificationCenter.addedRequests.isEmpty)
    }

    func test_userWithTwoAccounts_isWarnedPerAccountAndSeesItsName() async {
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: SettingsRepositoryFake(),
            notificationCenter: notificationCenter
        )
        let otherAccount = ClaudeAccount(id: UUID(), title: "Private")
        var settings = AppSettings.default
        settings.accounts = [account, otherAccount]

        let usageData = makeUsageData(percentage: 80)
        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)
        await service.evaluateThresholds(usageData: usageData, account: otherAccount, settings: settings)
        await service.evaluateThresholds(usageData: usageData, account: account, settings: settings)

        let bodies = notificationCenter.addedRequests.map(\.content.body)
        XCTAssertEqual(bodies.count, 2)
        XCTAssertTrue(bodies.first?.hasPrefix("Work: You've used 80%") == true)
        XCTAssertTrue(bodies.last?.hasPrefix("Private: You've used 80%") == true)
    }

    func test_userWithOneAccount_doesNotSeeItsName() async {
        let notificationCenter = NotificationCenterSpy()
        let service = NotificationService(
            settingsRepository: SettingsRepositoryFake(),
            notificationCenter: notificationCenter
        )
        var settings = AppSettings.default
        settings.accounts = [account]

        await service.evaluateThresholds(usageData: makeUsageData(percentage: 80), account: account, settings: settings)

        XCTAssertTrue(notificationCenter.addedRequests.first?.content.body.hasPrefix("You've used 80%") == true)
    }
}

// MARK: - Helpers

private let account = ClaudeAccount(id: UUID(), title: "Work")

@MainActor
private func makeWeeklyOnlyUsageData(percentage: Double) -> UsageData {
    UsageData(
        sessionUsage: nil,
        weeklyUsage: UsageLimit(
            utilization: percentage,
            resetAt: Date().addingTimeInterval(TestConstants.oneHourInterval)
        ),
        sonnetUsage: nil,
        lastUpdated: Date()
    )
}

@MainActor
private func makeUsageData(percentage: Double) -> UsageData {
    let resetDate = Date().addingTimeInterval(TestConstants.oneHourInterval)
    let sessionUsage = UsageLimit(utilization: percentage, resetAt: resetDate)
    let weeklyUsage = UsageLimit(utilization: TestConstants.weeklyPercentage, resetAt: resetDate)

    return UsageData(
        sessionUsage: sessionUsage,
        weeklyUsage: weeklyUsage,
        sonnetUsage: nil,
        lastUpdated: Date()
    )
}
