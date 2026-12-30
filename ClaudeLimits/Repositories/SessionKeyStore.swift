import Foundation

/// Keeps the session keys of all accounts in one Keychain item,
/// so macOS asks for access once and not once per account.
actor SessionKeyStore {
    private static let itemName = "accounts"

    /// Item used up to 2.0.x, when the app knew a single account
    private static let legacyItemName = "default"

    private let keychainRepository: KeychainRepositoryProtocol
    private var keys: [String: String]?
    private var loadTask: Task<[String: String], Error>?

    init(keychainRepository: KeychainRepositoryProtocol = KeychainRepository()) {
        self.keychainRepository = keychainRepository
    }

    /// Nil when no key is stored for the account
    func sessionKey(for accountId: UUID) async throws -> String? {
        try await loadKeys()[accountId.uuidString]
    }

    func save(_ newKeys: [UUID: String]) async throws {
        var keys = try await loadKeys()
        for (accountId, sessionKey) in newKeys {
            keys[accountId.uuidString] = sessionKey
        }
        try await store(keys)
    }

    func removeSessionKey(for accountId: UUID) async throws {
        var keys = try await loadKeys()
        guard keys.removeValue(forKey: accountId.uuidString) != nil else { return }
        try await store(keys)
    }

    // MARK: - Single account of 2.0.x

    func legacySessionKey() async -> String? {
        guard await keychainRepository.exists(account: Self.legacyItemName) else { return nil }
        return try? await keychainRepository.retrieve(account: Self.legacyItemName)
    }

    /// macOS lets an updated app overwrite the item of the old version, but deleting it
    /// can fail. Overwriting the item first makes sure the session key is gone either way.
    /// An empty value would not do, macOS ignores it without an error.
    func removeLegacySessionKey() async throws {
        guard await keychainRepository.exists(account: Self.legacyItemName) else { return }
        try await keychainRepository.update(sessionKey: "removed", account: Self.legacyItemName)
        try? await keychainRepository.delete(account: Self.legacyItemName)
    }

    // MARK: - Private

    /// Accounts are fetched in parallel. They share one read, so macOS does not ask twice.
    private func loadKeys() async throws -> [String: String] {
        if let keys { return keys }

        let task = loadTask ?? Task { [keychainRepository] in
            try await Self.readKeys(from: keychainRepository)
        }
        loadTask = task
        defer { loadTask = nil }

        let loaded = try await task.value
        if keys == nil {
            keys = loaded
        }
        return keys ?? loaded
    }

    private static func readKeys(from repository: KeychainRepositoryProtocol) async throws -> [String: String] {
        do {
            let json = try await repository.retrieve(account: itemName)
            return (try? JSONDecoder().decode([String: String].self, from: Data(json.utf8))) ?? [:]
        } catch KeychainError.notFound {
            // The repository also reports a refused read as "not found". Treating that as
            // empty would drop the keys of all other accounts on the next save.
            if await repository.exists(account: itemName) {
                throw KeychainError.accessDenied
            }
            return [:]
        }
    }

    private func store(_ newKeys: [String: String]) async throws {
        let json = String(decoding: try JSONEncoder().encode(newKeys), as: UTF8.self)
        try await keychainRepository.save(sessionKey: json, account: Self.itemName)
        keys = newKeys
    }
}
