import Foundation
@testable import ClaudeLimits

actor UsageExporterSpy: UsageExporterProtocol {
    private(set) var exported: [UsageData] = []

    func export(_ data: UsageData) async {
        exported.append(data)
    }
}
