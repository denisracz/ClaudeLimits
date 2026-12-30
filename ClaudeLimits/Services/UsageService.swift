//
//  UsageService.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import Foundation
import os

/// Actor-isolated usage service with retry logic
actor UsageService: UsageServiceProtocol {
    private static let logger = Logger(subsystem: "com.claudelimits", category: "UsageService")
    private let networkService: NetworkServiceProtocol
    private let cacheRepository: CacheRepositoryProtocol
    private let sessionKeyStore: SessionKeyStore

    private let maxRetries = Constants.Network.maxRetries
    private let baseURL = "https://claude.ai/api"

    init(
        networkService: NetworkServiceProtocol,
        cacheRepository: CacheRepositoryProtocol,
        sessionKeyStore: SessionKeyStore
    ) {
        self.networkService = networkService
        self.cacheRepository = cacheRepository
        self.sessionKeyStore = sessionKeyStore
    }

    /// Fetch usage data of an account with cache integration
    func fetchUsage(for account: ClaudeAccount, forceRefresh: Bool = false) async throws -> UsageData {
        let storedKey: String?
        do {
            storedKey = try await sessionKeyStore.sessionKey(for: account.id)
        } catch let error as KeychainError {
            throw AppError.keychainError(error)
        }
        guard let storedKey else {
            throw AppError.noSessionKey
        }
        let sessionKey = try SessionKey(storedKey)

        // Clear cache if force refresh is requested
        if forceRefresh {
            await cacheRepository.invalidate(for: account.id)
        }

        // Check cache first (will be empty if force refresh)
        if let cachedData = await cacheRepository.get(for: account.id) {
            return cachedData
        }

        do {
            let usageData = try await requestUsage(organizationId: account.id, sessionKey: sessionKey)
            await cacheRepository.set(usageData, for: account.id)
            return usageData
        } catch AppError.networkError(let error) where error.isTemporary {
            // All retries failed, so fall back to the last known data
            guard let lastKnown = await cacheRepository.getLastKnown(for: account.id) else {
                Self.logger.error("All retries failed, no cached data available")
                throw AppError.networkError(error)
            }
            Self.logger.warning("All retries failed, using cached data")
            return lastKnown
        }
    }

    /// Fetch usage data before an account is stored.
    /// Returns nil when the organization has no usage limits, such as one for API use only.
    func fetchUsage(organizationId: UUID, sessionKey: SessionKey) async throws -> UsageData? {
        do {
            return try await requestUsage(organizationId: organizationId, sessionKey: sessionKey)
        } catch AppError.networkError(.decodingFailed) {
            return nil
        } catch AppError.networkError(.httpError(let statusCode)) where (400..<500).contains(statusCode) {
            return nil
        }
    }

    /// Forget the cached usage of a removed account
    func removeCachedUsage(for accountId: UUID) async {
        await cacheRepository.remove(for: accountId)
    }

    /// Request usage data with exponential backoff retry
    private func requestUsage(organizationId: UUID, sessionKey: SessionKey) async throws -> UsageData {
        var lastError: Error?

        for attempt in 0..<maxRetries {
            do {
                let response: UsageAPIResponse = try await networkService.request(
                    "\(baseURL)/organizations/\(organizationId)/usage",
                    method: .get,
                    sessionKey: sessionKey.value
                )

                return try response.toDomain()

            } catch NetworkError.networkUnavailable {
                Self.logger.warning("Network unavailable (attempt \(attempt + 1)/\(self.maxRetries))")
                lastError = NetworkError.networkUnavailable
                let delay = pow(Constants.Network.backoffBase, Double(attempt))
                try await Task.sleep(for: .seconds(delay))
            } catch NetworkError.rateLimitExceeded {
                // Rate limit hit - use longer exponential backoff
                Self.logger.warning("Rate limit exceeded (attempt \(attempt + 1)/\(self.maxRetries))")
                lastError = NetworkError.rateLimitExceeded
                let delay = pow(Constants.Network.rateLimitBackoffBase, Double(attempt))
                try await Task.sleep(for: .seconds(delay))
            } catch NetworkError.authenticationFailed {
                Self.logger.error("Authentication failed - session key invalid")
                throw AppError.sessionKeyInvalid
            } catch let error as MappingError {
                Self.logger.error("Unexpected usage response: \(error.localizedDescription)")
                throw AppError.apiResponseInvalid
            } catch let error as URLError where error.code == .timedOut ||
                                               error.code == .cannotConnectToHost ||
                                               error.code == .networkConnectionLost ||
                                               error.code == .notConnectedToInternet {
                // Retry on timeout and connection errors
                Self.logger.warning("URL error: \(error.localizedDescription) (attempt \(attempt + 1)/\(self.maxRetries))")
                lastError = error
                let delay = pow(Constants.Network.backoffBase, Double(attempt))
                try await Task.sleep(for: .seconds(delay))
            } catch {
                Self.logger.error("API request failed: \(error.localizedDescription)")
                throw AppError.networkError(error as? NetworkError ?? .invalidResponse)
            }
        }

        throw AppError.networkError(lastError as? NetworkError ?? .networkUnavailable)
    }

    /// Fetch the email address of the login a session key belongs to
    func fetchEmail(sessionKey: SessionKey) async throws -> String? {
        let account: AccountResponse = try await networkService.request(
            "\(baseURL)/account",
            method: .get,
            sessionKey: sessionKey.value
        )

        return account.emailAddress
    }

    /// Fetch list of organizations for a session key
    func fetchOrganizations(sessionKey: SessionKey) async throws -> [Organization] {
        let organizations: OrganizationListResponse = try await networkService.request(
            "\(baseURL)/organizations",
            method: .get,
            sessionKey: sessionKey.value
        )

        return organizations
    }
}
