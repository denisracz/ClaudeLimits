//
//  CacheRepository.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation

/// Actor-isolated two-tier cache repository, with separate entries per account
actor CacheRepository: CacheRepositoryProtocol {
    private var memoryCache: [UUID: (data: UsageData, storedAt: Date)] = [:]
    private lazy var lastKnown: [String: UsageData] = loadFromDisk()
    private let cacheTTL: TimeInterval = Constants.Cache.ttl
    private let diskCacheURL: URL

    init(fileManager: FileManager = .default) {
        let appSupport = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!

        let cacheDir = appSupport.appendingPathComponent("com.claudelimits", isDirectory: true)
        try? fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true)

        self.diskCacheURL = cacheDir.appendingPathComponent("usage_cache.json")
    }

    /// Get cached usage data (respects TTL)
    func get(for accountId: UUID) async -> UsageData? {
        guard let cached = memoryCache[accountId],
              Date().timeIntervalSince(cached.storedAt) < cacheTTL else {
            return nil
        }
        return cached.data
    }

    /// Cache usage data in both memory and disk
    func set(_ data: UsageData, for accountId: UUID) async {
        memoryCache[accountId] = (data, Date())
        lastKnown[accountId.uuidString] = data
        saveToDisk()
    }

    /// Invalidate memory cache
    func invalidate(for accountId: UUID) async {
        memoryCache[accountId] = nil
    }

    /// Get last known data from disk (ignores TTL) for offline display
    func getLastKnown(for accountId: UUID) async -> UsageData? {
        lastKnown[accountId.uuidString]
    }

    /// Forget everything about an account
    func remove(for accountId: UUID) async {
        memoryCache[accountId] = nil
        lastKnown[accountId.uuidString] = nil
        saveToDisk()
    }

    // MARK: - Private Methods

    private func saveToDisk() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        // The cache is optional, so a failed write is not reported
        guard let jsonData = try? encoder.encode(lastKnown) else { return }
        try? jsonData.write(to: diskCacheURL, options: .atomic)
    }

    private func loadFromDisk() -> [String: UsageData] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        guard let jsonData = try? Data(contentsOf: diskCacheURL),
              let entries = try? decoder.decode([String: UsageData].self, from: jsonData) else {
            return [:]
        }
        return entries
    }
}
