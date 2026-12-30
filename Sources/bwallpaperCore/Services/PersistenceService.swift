import Foundation

public struct PersistenceLoadResult<T: Sendable>: Sendable {
    public let value: T
    public let recoveryWarning: String?

    public init(value: T, recoveryWarning: String? = nil) {
        self.value = value
        self.recoveryWarning = recoveryWarning
    }
}

public final class PersistenceService: Sendable {
    public let baseDirectory: URL

    public init(baseDirectory: URL? = nil) {
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.baseDirectory = appSupport.appendingPathComponent("bwallpaper", isDirectory: true)
        }
    }

    public func fileURL(for fileName: String) -> URL {
        baseDirectory.appendingPathComponent(fileName, isDirectory: false)
    }

    public func ensureDirectoryExists() throws {
        try FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    public func load<T: Codable & Sendable>(_ type: T.Type, from fileName: String, defaultValue: () -> T) -> PersistenceLoadResult<T> {
        let url = fileURL(for: fileName)
        guard FileManager.default.fileExists(atPath: url.path) else {
            return PersistenceLoadResult(value: defaultValue(), recoveryWarning: nil)
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let decoded = try decoder.decode(T.self, from: data)
            return PersistenceLoadResult(value: decoded, recoveryWarning: nil)
        } catch {
            let backupName = "\(fileName).corrupted.\(Int(Date().timeIntervalSince1970)).json"
            let backupURL = fileURL(for: backupName)
            try? FileManager.default.moveItem(at: url, to: backupURL)
            let warning = "Saved data in \(fileName) was corrupted and reset to defaults (backup saved as \(backupName))."
            return PersistenceLoadResult(value: defaultValue(), recoveryWarning: warning)
        }
    }

    public func save<T: Codable>(_ value: T, to fileName: String) throws {
        try ensureDirectoryExists()
        let url = fileURL(for: fileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(value)
        try data.write(to: url, options: [.atomic])
    }
}
