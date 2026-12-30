//
//  CacheRepositoryProtocol.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Protocol for two-tier usage data caching per account
protocol CacheRepositoryProtocol: Actor {
    /// Get cached usage data (respects the cache time-to-live)
    func get(for accountId: UUID) async -> UsageData?

    /// Cache usage data
    func set(_ data: UsageData, for accountId: UUID) async

    /// Invalidate cache
    func invalidate(for accountId: UUID) async

    /// Get last known data (ignores TTL) for offline display
    func getLastKnown(for accountId: UUID) async -> UsageData?

    /// Forget everything about an account
    func remove(for accountId: UUID) async
}
