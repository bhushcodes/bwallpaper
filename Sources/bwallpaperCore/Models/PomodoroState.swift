import Foundation

public enum PomodoroPhase: String, Codable, CaseIterable, Sendable {
    case focus
    case shortBreak
    case longBreak

    public var displayName: String {
        switch self {
        case .focus: return "Focus"
        case .shortBreak: return "Short Break"
        case .longBreak: return "Long Break"
        }
    }

    public func duration(for settings: PomodoroSettings) -> TimeInterval {
        switch self {
        case .focus: return TimeInterval(settings.focusMinutes * 60)
        case .shortBreak: return TimeInterval(settings.shortBreakMinutes * 60)
        case .longBreak: return TimeInterval(settings.longBreakMinutes * 60)
        }
    }
}

public struct PomodoroPersistedState: Codable, Equatable, Sendable {
    public var phase: PomodoroPhase
    public var isRunning: Bool
    public var endDate: Date?
    public var remainingWhenPaused: TimeInterval
    public var completedFocusSessionsInCycle: Int
    public var totalFocusSessionsToday: Int
    public var lastSessionDay: String

    public init(
        phase: PomodoroPhase = .focus,
        isRunning: Bool = false,
        endDate: Date? = nil,
        remainingWhenPaused: TimeInterval = 25 * 60,
        completedFocusSessionsInCycle: Int = 0,
        totalFocusSessionsToday: Int = 0,
        lastSessionDay: String = PomodoroPersistedState.dayString(for: Date())
    ) {
        self.phase = phase
        self.isRunning = isRunning
        self.endDate = endDate
        self.remainingWhenPaused = remainingWhenPaused
        self.completedFocusSessionsInCycle = completedFocusSessionsInCycle
        self.totalFocusSessionsToday = totalFocusSessionsToday
        self.lastSessionDay = lastSessionDay
    }

    public static func dayString(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
