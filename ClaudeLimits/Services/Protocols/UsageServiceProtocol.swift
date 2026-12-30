//
//  UsageServiceProtocol.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Protocol for Claude.ai usage operations
protocol UsageServiceProtocol: Actor {
    /// Fetch usage data of a stored account
    /// - Parameter forceRefresh: If true, clears cache before fetching new data
    func fetchUsage(for account: ClaudeAccount, forceRefresh: Bool) async throws -> UsageData

    /// Fetch usage data before an account is stored, nil when the organization has no usage limits
    func fetchUsage(organizationId: UUID, sessionKey: SessionKey) async throws -> UsageData?

    /// Fetch list of organizations for a session key
    func fetchOrganizations(sessionKey: SessionKey) async throws -> [Organization]

    /// Fetch the email address of the login a session key belongs to
    func fetchEmail(sessionKey: SessionKey) async throws -> String?

    /// Forget the cached usage of a removed account
    func removeCachedUsage(for accountId: UUID) async
}
