import Foundation

/// Writes the usage of the selected account to ~/.claudelimits/usage.json
/// for external tools (statusline scripts, etc.)
actor UsageExporter: UsageExporterProtocol {
    private let fileURL: URL

    init(fileManager: FileManager = .default) {
        let directory = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".claudelimits", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.fileURL = directory.appendingPathComponent("usage.json")
    }

    func export(_ data: UsageData) async {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        // The file is optional, so a failed write is not reported
        guard let jsonData = try? encoder.encode(data) else { return }
        try? jsonData.write(to: fileURL, options: .atomic)
    }
}
