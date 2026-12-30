//
//  CacheRepositoryFake.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
@testable import ClaudeLimits

actor CacheRepositoryFake: CacheRepositoryProtocol {
    private var cachedData: [UUID: UsageData] = [:]
    private var lastKnownData: [UUID: UsageData] = [:]

    func get(for accountId: UUID) async -> UsageData? {
        cachedData[accountId]
    }

    func set(_ data: UsageData, for accountId: UUID) async {
        cachedData[accountId] = data
        lastKnownData[accountId] = data
    }

    func invalidate(for accountId: UUID) async {
        cachedData[accountId] = nil
    }

    func getLastKnown(for accountId: UUID) async -> UsageData? {
        lastKnownData[accountId]
    }

    func remove(for accountId: UUID) async {
        cachedData[accountId] = nil
        lastKnownData[accountId] = nil
    }
}
