//
//  UsageServiceStub.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
@testable import ClaudeLimits

actor UsageServiceStub: UsageServiceProtocol {
    /// Usage per organization, nil when it has no limits
    private var usage: [UUID: Result<UsageData?, Error>]

    /// Organizations per session key. Claude rejects all other keys.
    private var organizations: [String: Result<[Organization], Error>]

    init(
        usage: [UUID: Result<UsageData?, Error>] = [:],
        organizations: [String: Result<[Organization], Error>] = [:]
    ) {
        self.usage = usage
        self.organizations = organizations
    }

    func setUsage(_ result: Result<UsageData?, Error>, for accountId: UUID) {
        usage[accountId] = result
    }

    func fetchUsage(for account: ClaudeAccount, forceRefresh: Bool) async throws -> UsageData {
        guard let usageData = try usage[account.id]?.get() else {
            throw TestError(message: TestConstants.unexpectedErrorMessage)
        }
        return usageData
    }

    func fetchUsage(organizationId: UUID, sessionKey: SessionKey) async throws -> UsageData? {
        guard let result = usage[organizationId] else { return nil }
        return try result.get()
    }

    func fetchOrganizations(sessionKey: SessionKey) async throws -> [Organization] {
        guard let result = organizations[sessionKey.value] else {
            throw NetworkError.authenticationFailed
        }
        return try result.get()
    }

    func removeCachedUsage(for accountId: UUID) async {}
}
