//
//  KeychainRepositoryFake.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import Foundation
import Security
@testable import ClaudeLimits

actor KeychainRepositoryFake: KeychainRepositoryProtocol {
    private(set) var items: [String: String]
    private(set) var readCount: Int = 0
    var isSavingBroken: Bool
    /// The user refuses the macOS prompt: the item exists, but reading it fails
    var isReadingRefused: Bool
    /// macOS keeps an updated app from deleting the item of the old version
    var isDeletingRefused: Bool

    init(
        items: [String: String] = [:],
        isSavingBroken: Bool = false,
        isReadingRefused: Bool = false,
        isDeletingRefused: Bool = false
    ) {
        self.items = items
        self.isSavingBroken = isSavingBroken
        self.isReadingRefused = isReadingRefused
        self.isDeletingRefused = isDeletingRefused
    }

    func save(sessionKey: String, account: String) async throws {
        guard !isSavingBroken else {
            throw KeychainError.saveFailed(OSStatus: -1)
        }
        // Like macOS, which ignores an empty value without an error
        guard !sessionKey.isEmpty else { return }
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
        guard !isDeletingRefused else {
            throw KeychainError.deleteFailed(OSStatus: errSecInvalidOwnerEdit)
        }
        items[account] = nil
    }

    func exists(account: String) async -> Bool {
        items[account] != nil
    }
}
