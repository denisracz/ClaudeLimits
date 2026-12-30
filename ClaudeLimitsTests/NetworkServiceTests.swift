import XCTest
@testable import ClaudeLimits

final class NetworkServiceTests: XCTestCase {
    func test_request_withExpiredSession_reportsAuthenticationFailure() async {
        let error = await requestError(
            statusCode: 403,
            body: #"{"error":{"details":{"error_code":"account_session_invalid"}}}"#
        )

        guard case .authenticationFailed = error else {
            return XCTFail("Expected authenticationFailed, got \(String(describing: error))")
        }
    }

    func test_request_whenBlockedForOtherReasons_reportsHttpError() async {
        let error = await requestError(statusCode: 403, body: "<html>Just a moment...</html>")

        guard case .httpError(statusCode: 403) = error else {
            return XCTFail("Expected httpError 403, got \(String(describing: error))")
        }
    }

    private func requestError(statusCode: Int, body: String) async -> NetworkError? {
        StubURLProtocol.statusCode = statusCode
        StubURLProtocol.body = Data(body.utf8)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let service = NetworkService(configuration: configuration)

        do {
            let _: OrganizationListResponse = try await service.request(
                "https://claude.ai/api/organizations",
                method: .get,
                sessionKey: TestConstants.sessionKeyValue
            )
            return nil
        } catch {
            return error as? NetworkError
        }
    }
}

/// Answers every request with a fixed response, so the tests never reach the network
private final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var statusCode = 200
    nonisolated(unsafe) static var body = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(
                url: url,
                statusCode: Self.statusCode,
                httpVersion: nil,
                headerFields: nil
              ) else {
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
