//
//  SettingsRepositoryFake.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
@testable import ClaudeLimits

actor SettingsRepositoryFake: SettingsRepositoryProtocol {
    private(set) var settings: AppSettings
    private var notificationStates: [UUID: NotificationState] = [:]

    init(settings: AppSettings = .default) {
        self.settings = settings
    }

    func load() async -> AppSettings {
        settings
    }

    func save(_ settings: AppSettings) async throws {
        self.settings = settings
    }

    func loadNotificationState(for accountId: UUID) async -> NotificationState {
        notificationStates[accountId] ?? NotificationState()
    }

    func saveNotificationState(_ state: NotificationState, for accountId: UUID) async throws {
        notificationStates[accountId] = state
    }

    func removeNotificationState(for accountId: UUID) async throws {
        notificationStates[accountId] = nil
    }
}
