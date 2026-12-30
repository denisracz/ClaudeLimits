import Foundation
@testable import ClaudeLimits

actor SessionKeyImportServiceStub: SessionKeyImportServiceProtocol {
    let result: Result<ImportedSessions, Error>

    init(sessionKeys: [String], accessError: SessionKeyImportError? = nil) {
        result = .success(ImportedSessions(
            sessionKeys: sessionKeys.map { ImportedSessionKey(value: $0, sourceDescription: "Chrome Default") },
            accessError: accessError
        ))
    }

    init(error: Error) {
        result = .failure(error)
    }

    func importSessionKeys() async throws -> ImportedSessions {
        try result.get()
    }
}
