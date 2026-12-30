//
//  SettingsRepositoryProtocol.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Protocol for app settings persistence
protocol SettingsRepositoryProtocol: Actor {
    /// Load app settings from persistent storage
    func load() async -> AppSettings

    /// Save app settings to persistent storage
    func save(_ settings: AppSettings) async throws

    /// Load notification state of an account
    func loadNotificationState(for accountId: UUID) async -> NotificationState

    /// Save notification state of an account
    func saveNotificationState(_ state: NotificationState, for accountId: UUID) async throws

    /// Forget the notification state of an account
    func removeNotificationState(for accountId: UUID) async throws
}
