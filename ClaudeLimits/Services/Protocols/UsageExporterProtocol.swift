import Foundation

/// Protocol for sharing the current usage with other tools
protocol UsageExporterProtocol: Actor {
    func export(_ data: UsageData) async
}
