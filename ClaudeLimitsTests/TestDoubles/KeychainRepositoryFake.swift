//
//  KeychainRepositoryFake.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
@testable import ClaudeLimits

actor KeychainRepositoryFake: KeychainRepositoryProtocol {
    private(set) var items: [String: String]
    private(set) var readCount: Int = 0
    var isSavingBroken: Bool
    /// The user refuses the macOS prompt: the item exists, but reading it fails
    var isReadingRefused: Bool

    init(items: [String: String] = [:], isSavingBroken: Bool = false, isReadingRefused: Bool = false) {
        self.items = items
        self.isSavingBroken = isSavingBroken
        self.isReadingRefused = isReadingRefused
    }

    func save(sessionKey: String, account: String) async throws {
        guard !isSavingBroken else {
            throw KeychainError.saveFailed(OSStatus: -1)
        }
        items[account] = sessionKey
    }

    func retrieve(account: String) async throws -> String {
        readCount += 1
        guard !isReadingRefused, let sessionKey = items[account] else {
            throw KeychainError.notFound
        }
        return sessionKey
    }

    func update(sessionKey: String, account: String) async throws {
        try await save(sessionKey: sessionKey, account: account)
    }

    func delete(account: String) async throws {
        items[account] = nil
    }

    func exists(account: String) async -> Bool {
        items[account] != nil
    }
}
