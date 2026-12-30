import Foundation
import AppKit
@preconcurrency import UserNotifications

@MainActor
public final class PomodoroEngine: ObservableObject {
    @Published public private(set) var phase: PomodoroPhase = .focus
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var remainingSeconds: TimeInterval = 25 * 60
    @Published public private(set) var completedFocusSessionsInCycle: Int = 0
    @Published public private(set) var totalFocusSessionsToday: Int = 0
    @Published public var lastError: String?

    public var settings: PomodoroSettings {
        didSet {
            if !isRunning && remainingSeconds == phase.duration(for: oldValue) {
                remainingSeconds = phase.duration(for: settings)
                persistState()
            }
        }
    }

    public var onFocusStateChanged: ((Bool) -> Void)?

    private var endDate: Date?
    private var lastSessionDay: String
    private var tickTimer: DispatchSourceTimer?
    private let persistence: PersistenceService
    private let stateFileName = "pomodoro_state.json"
    private let nowProvider: () -> Date
    private let enableSystemNotifications: Bool
    private let enableSystemSounds: Bool

    public init(
        settings: PomodoroSettings,
        persistence: PersistenceService = PersistenceService(),
        nowProvider: @escaping () -> Date = { Date() },
        enableSystemNotifications: Bool = true,
        enableSystemSounds: Bool = true
    ) {
        self.settings = settings
        self.persistence = persistence
        self.nowProvider = nowProvider
        self.enableSystemNotifications = enableSystemNotifications
        self.enableSystemSounds = enableSystemSounds
        self.lastSessionDay = PomodoroPersistedState.dayString(for: nowProvider())
        recoverState()
    }

    deinit {
        tickTimer?.cancel()
    }

    public var progress: Double {
        let total = max(phase.duration(for: settings), 1)
        let elapsed = max(0, total - remainingSeconds)
        return min(max(elapsed / total, 0), 1)
    }

    public var formattedTime: String {
        let totalSeconds = max(Int(ceil(remainingSeconds)), 0)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    public func start() {
        guard !isRunning else { return }
        refreshDailyCounterIfNeeded()
        let now = nowProvider()
        if remainingSeconds <= 0 {
            remainingSeconds = phase.duration(for: settings)
        }
        endDate = now.addingTimeInterval(remainingSeconds)
        isRunning = true
        startTickTimer()
        persistState()
        playSound("Tink")
        if phase == .focus {
            onFocusStateChanged?(true)
        }
    }

    public func pause() {
        guard isRunning else { return }
        syncRemainingTime()
        isRunning = false
        endDate = nil
        stopTickTimer()
        persistState()
        playSound("Pop")
        onFocusStateChanged?(false)
    }

    public func toggleStartPause() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    public func reset() {
        isRunning = false
        endDate = nil
        stopTickTimer()
        remainingSeconds = phase.duration(for: settings)
        persistState()
        onFocusStateChanged?(false)
    }

    public func skipToNextPhase() {
        isRunning = false
        endDate = nil
        stopTickTimer()
        advancePhase(countFocusCompletion: false)
        persistState()
        onFocusStateChanged?(false)
    }

    public func selectPhase(_ newPhase: PomodoroPhase) {
        isRunning = false
        endDate = nil
        stopTickTimer()
        phase = newPhase
        remainingSeconds = newPhase.duration(for: settings)
        persistState()
        onFocusStateChanged?(false)
    }

    public func handleSystemWake() {
        guard isRunning else { return }
        syncRemainingTime()
    }

    public func syncRemainingTime() {
        refreshDailyCounterIfNeeded()
        guard isRunning, let endDate else { return }
        let remaining = endDate.timeIntervalSince(nowProvider())
        if remaining <= 0 {
            completeCurrentPhase()
        } else {
            remainingSeconds = remaining
        }
    }

    private func completeCurrentPhase() {
        let finishedPhase = phase
        isRunning = false
        self.endDate = nil
        stopTickTimer()

        advancePhase(countFocusCompletion: finishedPhase == .focus)
        persistState()
        onFocusStateChanged?(false)
        playSound("Glass")

        if enableSystemNotifications && settings.notificationsEnabled {
            sendCompletionNotification(for: finishedPhase)
        }
    }

    public func toggleSound() {
        settings.soundEnabled.toggle()
        if settings.soundEnabled {
            playSound("Tink")
        }
    }

    private func playSound(_ name: String) {
        guard enableSystemSounds && settings.soundEnabled else { return }
        if let sound = NSSound(named: NSSound.Name(name)) {
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    private func advancePhase(countFocusCompletion: Bool) {
        refreshDailyCounterIfNeeded()
        switch phase {
        case .focus:
            if countFocusCompletion {
                completedFocusSessionsInCycle += 1
                totalFocusSessionsToday += 1
            }
            if completedFocusSessionsInCycle >= settings.sessionsBeforeLongBreak {
                phase = .longBreak
                completedFocusSessionsInCycle = 0
            } else {
                phase = .shortBreak
            }
        case .shortBreak, .longBreak:
            phase = .focus
        }
        remainingSeconds = phase.duration(for: settings)
    }

    private func refreshDailyCounterIfNeeded() {
        let today = PomodoroPersistedState.dayString(for: nowProvider())
        if today != lastSessionDay {
            lastSessionDay = today
            totalFocusSessionsToday = 0
        }
    }

    private func startTickTimer() {
        stopTickTimer()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 1.0, repeating: 1.0, leeway: .milliseconds(150))
        timer.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.syncRemainingTime()
            }
        }
        timer.resume()
        tickTimer = timer
    }

    private func stopTickTimer() {
        tickTimer?.cancel()
        tickTimer = nil
    }

    private func recoverState() {
        let result = persistence.load(PomodoroPersistedState.self, from: stateFileName) {
            PomodoroPersistedState(remainingWhenPaused: settings.focusMinutes > 0 ? TimeInterval(settings.focusMinutes * 60) : 25 * 60)
        }
        if let warning = result.recoveryWarning {
            lastError = warning
        }

        let state = result.value
        phase = state.phase
        completedFocusSessionsInCycle = state.completedFocusSessionsInCycle
        lastSessionDay = state.lastSessionDay
        totalFocusSessionsToday = state.totalFocusSessionsToday
        refreshDailyCounterIfNeeded()

        if state.isRunning, let savedEnd = state.endDate {
            let remaining = savedEnd.timeIntervalSince(nowProvider())
            if remaining > 0 {
                endDate = savedEnd
                remainingSeconds = remaining
                isRunning = true
                startTickTimer()
                if phase == .focus {
                    onFocusStateChanged?(true)
                }
            } else {
                // Session finished while app was closed.
                isRunning = false
                endDate = nil
                advancePhase(countFocusCompletion: phase == .focus)
                persistState()
            }
        } else {
            isRunning = false
            endDate = nil
            remainingSeconds = state.remainingWhenPaused > 0
                ? state.remainingWhenPaused
                : phase.duration(for: settings)
        }
    }

    private func persistState() {
        let state = PomodoroPersistedState(
            phase: phase,
            isRunning: isRunning,
            endDate: endDate,
            remainingWhenPaused: remainingSeconds,
            completedFocusSessionsInCycle: completedFocusSessionsInCycle,
            totalFocusSessionsToday: totalFocusSessionsToday,
            lastSessionDay: lastSessionDay
        )
        do {
            try persistence.save(state, to: stateFileName)
        } catch {
            lastError = "Failed to save timer state: \(error.localizedDescription)"
        }
    }

    private func sendCompletionNotification(for finishedPhase: PomodoroPhase) {
        // UNUserNotificationCenter crashes if called from an unbundled CLI/test process without a bundle identifier.
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            switch finishedPhase {
            case .focus:
                content.title = "Focus Session Complete"
                content.body = "Time for a break."
            case .shortBreak, .longBreak:
                content.title = "Break Complete"
                content.body = "Ready for your next focus session."
            }
            content.sound = .default
            let request = UNNotificationRequest(
                identifier: "bwallpaper.pomodoro.\(UUID().uuidString)",
                content: content,
                trigger: nil
            )
            center.add(request)
        }
    }
}
