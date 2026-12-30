//
//  NotificationServiceSpy.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
@testable import ClaudeLimits

@MainActor
final class NotificationServiceSpy: NotificationServiceProtocol {
    private(set) var evaluatedUsageData: [UUID: UsageData] = [:]
    var hasPermission: Bool = true
    private(set) var requestAuthorizationCallCount: Int = 0
    private(set) var sentThresholdPercentage: Double?
    private(set) var sentThresholdType: UsageThresholdType?
    private(set) var sentAccountName: String?

    func setupDelegate() {}

    func requestAuthorization() async throws -> Bool {
        requestAuthorizationCallCount += 1
        return true
    }

    func evaluateThresholds(usageData: UsageData, account: ClaudeAccount, settings: AppSettings) async {
        evaluatedUsageData[account.id] = usageData
    }

    func sendThresholdNotification(
        percentage: Double,
        threshold: UsageThresholdType,
        resetTime: Date,
        limitName: String,
        accountName: String?
    ) async throws {
        sentThresholdPercentage = percentage
        sentThresholdType = threshold
        sentAccountName = accountName
    }

    func sendResetNotification(accountName: String?) async throws {}

    func checkNotificationPermissions() async -> Bool {
        hasPermission
    }
}
