import Foundation
import os
import SweetCookieKit

/// Imports Claude session keys from local browser cookies.
actor SessionKeyImportService: SessionKeyImportServiceProtocol {
    private static let logger = Logger(subsystem: "com.claudelimits", category: "SessionKeyImportService")

    private let cookieClient: BrowserCookieClient
    private let browserImportOrder: [Browser]

    init(
        cookieClient: BrowserCookieClient = BrowserCookieClient(),
        browserImportOrder: [Browser] = Browser.defaultImportOrder
    ) {
        self.cookieClient = cookieClient
        self.browserImportOrder = browserImportOrder
    }

    func importSessionKeys() async throws -> ImportedSessions {
        let query = BrowserCookieQuery(domains: ["claude.ai"], domainMatch: .suffix)
        var found: [ImportedSessionKey] = []
        var sawAccessDenied = false
        var sawSafariAccessDenied = false
        var deniedKeychainBrowserName: String?

        for browser in browserImportOrder {
            do {
                let sources = try cookieClient.records(matching: query, in: browser)
                for source in sources {
                    if let imported = importedSessionKey(from: source),
                       !found.contains(where: { $0.value == imported.value }) {
                        found.append(imported)
                    }
                }
            } catch let error as BrowserCookieError {
                switch error {
                case .accessDenied:
                    sawAccessDenied = true
                    if browser == .safari {
                        sawSafariAccessDenied = true
                    } else if browser.usesKeychainForCookieDecryption {
                        deniedKeychainBrowserName = browser.displayName
                    }
                case .notFound, .loadFailed:
                    break
                }
                Self.logger.debug("Browser cookie import failed for \(browser.displayName): \(error.localizedDescription)")
            } catch {
                Self.logger.debug("Browser cookie import failed for \(browser.displayName): \(error.localizedDescription)")
            }
        }

        let accessError: SessionKeyImportError?
        if let deniedKeychainBrowserName {
            accessError = .browserKeychainAccessDenied(deniedKeychainBrowserName)
        } else if sawSafariAccessDenied {
            accessError = .safariAccessDenied
        } else if sawAccessDenied {
            accessError = .accessDenied
        } else {
            accessError = nil
        }

        guard !found.isEmpty else {
            throw accessError ?? .noSessionKeyFound
        }
        return ImportedSessions(sessionKeys: found, accessError: accessError)
    }

    private func importedSessionKey(from source: BrowserCookieStoreRecords) -> ImportedSessionKey? {
        guard let cookie = source.records.first(where: { $0.name == "sessionKey" }),
              let sessionKey = try? SessionKey(cookie.value) else {
            return nil
        }

        return ImportedSessionKey(
            value: sessionKey.value,
            sourceDescription: source.label
        )
    }
}

private extension Browser {
    var usesKeychainForCookieDecryption: Bool {
        switch self {
        case .safari, .firefox, .zen:
            return false
        case .chrome, .chromeBeta, .chromeCanary,
             .arc, .arcBeta, .arcCanary,
             .chatgptAtlas,
             .chromium,
             .yandex,
             .brave, .braveBeta, .braveNightly,
             .edge, .edgeBeta, .edgeCanary,
             .helium,
             .vivaldi,
             .dia,
             .comet:
            return true
        @unknown default:
            return true
        }
    }
}
