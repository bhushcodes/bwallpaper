import Foundation

public struct AppUsageEntry: Identifiable, Codable, Equatable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public var appName: String
    public var totalSeconds: TimeInterval
    public var activationCount: Int
    public var lastActiveAt: Date

    public init(
        bundleID: String,
        appName: String,
        totalSeconds: TimeInterval = 0,
        activationCount: Int = 0,
        lastActiveAt: Date = Date()
    ) {
        self.bundleID = bundleID
        self.appName = appName
        self.totalSeconds = totalSeconds
        self.activationCount = activationCount
        self.lastActiveAt = lastActiveAt
    }

    public var formattedDuration: String {
        let total = max(Int(totalSeconds), 0)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%dh %02dm", hours, minutes)
        } else if minutes > 0 {
            return String(format: "%dm %02ds", minutes, seconds)
        } else {
            return "\(seconds)s"
        }
    }
}

public struct AppUsageStoreData: Codable, Equatable, Sendable {
    /// Keyed by yyyy-MM-dd
    public var dailyEntries: [String: [String: AppUsageEntry]]

    public init(dailyEntries: [String: [String: AppUsageEntry]] = [:]) {
        self.dailyEntries = dailyEntries
    }
}
