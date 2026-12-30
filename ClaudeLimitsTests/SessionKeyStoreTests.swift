import XCTest
@testable import ClaudeLimits

final class SessionKeyStoreTests: XCTestCase {
    private let work = UUID()
    private let personal = UUID()

    func test_allKeysAreKeptInOneKeychainItem() async throws {
        let keychain = KeychainRepositoryFake()
        let store = SessionKeyStore(keychainRepository: keychain)

        try await store.save([work: "sk-ant-work"])
        try await store.save([personal: "sk-ant-personal"])

        let reopened = SessionKeyStore(keychainRepository: keychain)
        let workKey = try await reopened.sessionKey(for: work)
        let personalKey = try await reopened.sessionKey(for: personal)
        let items = await keychain.items

        XCTAssertEqual(workKey, "sk-ant-work")
        XCTAssertEqual(personalKey, "sk-ant-personal")
        XCTAssertEqual(Array(items.keys), ["accounts"])
    }

    func test_parallelReads_askTheKeychainOnce() async throws {
        let keychain = KeychainRepositoryFake()
        try await SessionKeyStore(keychainRepository: keychain).save([work: "sk-ant-work", personal: "sk-ant-personal"])
        let readsBefore = await keychain.readCount

        let store = SessionKeyStore(keychainRepository: keychain)
        async let first = store.sessionKey(for: work)
        async let second = store.sessionKey(for: personal)
        _ = try await (first, second)

        let readsAfter = await keychain.readCount
        XCTAssertEqual(readsAfter - readsBefore, 1)
    }

    func test_whenReadingIsRefused_savingDoesNotDropOtherKeys() async throws {
        let keychain = KeychainRepositoryFake(items: ["accounts": "{}"], isReadingRefused: true)
        let store = SessionKeyStore(keychainRepository: keychain)

        do {
            try await store.save([work: "sk-ant-work"])
            XCTFail("Expected accessDenied")
        } catch KeychainError.accessDenied {
            let items = await keychain.items
            XCTAssertEqual(items, ["accounts": "{}"])
        }
    }

    func test_removingKeys_worksWhenMacOSRefusesToDeleteTheItem() async throws {
        let keychain = KeychainRepositoryFake(isDeletingRefused: true)
        let store = SessionKeyStore(keychainRepository: keychain)
        try await store.save([work: "sk-ant-work", personal: "sk-ant-personal"])

        try await store.removeSessionKey(for: work)
        let personalKey = try await store.sessionKey(for: personal)
        XCTAssertEqual(personalKey, "sk-ant-personal")

        try await store.removeSessionKey(for: personal)
        let items = await keychain.items
        XCTAssertEqual(items, ["accounts": "{}"])
    }
}
