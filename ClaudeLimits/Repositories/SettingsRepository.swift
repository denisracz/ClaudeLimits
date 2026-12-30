//
//  SettingsRepository.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Actor-isolated repository for app settings persistence using UserDefaults
actor SettingsRepository: SettingsRepositoryProtocol {
    private let userDefaults: UserDefaults
    private let settingsKey = "app_settings"
    private let notificationStateKey = "notification_state"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    /// Load app settings from UserDefaults
    func load() async -> AppSettings {
        guard let data = userDefaults.data(forKey: settingsKey) else {
            return .default
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        do {
            return try decoder.decode(AppSettings.self, from: data)
        } catch {
            // If decoding fails, return default settings
            return .default
        }
    }

    /// Save app settings to UserDefaults
    func save(_ settings: AppSettings) async throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let data = try encoder.encode(settings)
        userDefaults.set(data, forKey: settingsKey)
    }

    /// Load notification state of an account from UserDefaults
    func loadNotificationState(for accountId: UUID) async -> NotificationState {
        loadNotificationStates()[accountId.uuidString] ?? NotificationState()
    }

    /// Save notification state of an account to UserDefaults
    func saveNotificationState(_ state: NotificationState, for accountId: UUID) async throws {
        try updateNotificationState(state, for: accountId)
    }

    /// Forget the notification state of an account
    func removeNotificationState(for accountId: UUID) async throws {
        try updateNotificationState(nil, for: accountId)
    }

    // MARK: - Private

    private func loadNotificationStates() -> [String: NotificationState] {
        guard let data = userDefaults.data(forKey: notificationStateKey),
              let states = try? JSONDecoder().decode([String: NotificationState].self, from: data) else {
            return [:]
        }
        return states
    }

    private func updateNotificationState(_ state: NotificationState?, for accountId: UUID) throws {
        var states = loadNotificationStates()
        states[accountId.uuidString] = state
        userDefaults.set(try JSONEncoder().encode(states), forKey: notificationStateKey)
    }
}
