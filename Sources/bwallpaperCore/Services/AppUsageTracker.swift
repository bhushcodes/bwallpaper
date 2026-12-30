import Foundation
import AppKit

@MainActor
public final class AppUsageTracker: ObservableObject {
    @Published public private(set) var todayEntries: [AppUsageEntry] = []
    @Published public private(set) var activeBundleID: String?
    @Published public private(set) var activeAppName: String?
    @Published public var isTrackingEnabled: Bool {
        didSet {
            if isTrackingEnabled {
                beginTrackingCurrentFrontmost()
            } else {
                flushCurrentSession()
                clearActiveSession()
            }
        }
    }
    @Published public var lastError: String?

    private var storeData: AppUsageStoreData
    private var sessionStartDate: Date?
    private var observers: [NSObjectProtocol] = []
    private let persistence: PersistenceService
    private let fileName = "app_usage.json"
    private let nowProvider: () -> Date
    private let observeWorkspace: Bool

    public init(
        isTrackingEnabled: Bool = true,
        persistence: PersistenceService = PersistenceService(),
        nowProvider: @escaping () -> Date = { Date() },
        observeWorkspace: Bool = true
    ) {
        self.isTrackingEnabled = isTrackingEnabled
        self.persistence = persistence
        self.nowProvider = nowProvider
        self.observeWorkspace = observeWorkspace

        let loaded = persistence.load(AppUsageStoreData.self, from: fileName) { AppUsageStoreData() }
        self.storeData = loaded.value
        if let warning = loaded.recoveryWarning {
            self.lastError = warning
        }

        refreshTodayEntries()
        if observeWorkspace {
            setupObservers()
            if isTrackingEnabled {
                beginTrackingCurrentFrontmost()
            }
        }
    }

    deinit {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in observers {
            wsCenter.removeObserver(observer)
        }
    }

    public var totalTrackedSecondsToday: TimeInterval {
        entriesWithLiveElapsed().reduce(0) { $0 + $1.totalSeconds }
    }

    public func entriesWithLiveElapsed() -> [AppUsageEntry] {
        var map = storeData.dailyEntries[currentDayKey()] ?? [:]
        if isTrackingEnabled,
           let activeID = activeBundleID,
           let start = sessionStartDate {
            let liveElapsed = max(0, nowProvider().timeIntervalSince(start))
            if var existing = map[activeID] {
                existing.totalSeconds += liveElapsed
                map[activeID] = existing
            } else {
                map[activeID] = AppUsageEntry(
                    bundleID: activeID,
                    appName: activeAppName ?? activeID,
                    totalSeconds: liveElapsed,
                    activationCount: 1,
                    lastActiveAt: nowProvider()
                )
            }
        }
        return map.values.sorted { $0.totalSeconds > $1.totalSeconds }
    }

    public func recordActivation(bundleID: String, appName: String) {
        guard isTrackingEnabled else { return }
        let now = nowProvider()

        if activeBundleID == bundleID, sessionStartDate != nil {
            return
        }

        flushCurrentSession(at: now)

        activeBundleID = bundleID
        activeAppName = appName
        sessionStartDate = now

        let dayKey = dayKey(for: now)
        var dayMap = storeData.dailyEntries[dayKey] ?? [:]
        var entry = dayMap[bundleID] ?? AppUsageEntry(bundleID: bundleID, appName: appName, lastActiveAt: now)
        entry.appName = appName
        entry.activationCount += 1
        entry.lastActiveAt = now
        dayMap[bundleID] = entry
        storeData.dailyEntries[dayKey] = dayMap

        refreshTodayEntries()
        save()
    }

    public func handleSystemSleep() {
        flushCurrentSession()
        clearActiveSession()
        save()
    }

    public func handleSystemWake() {
        guard isTrackingEnabled else { return }
        if observeWorkspace {
            beginTrackingCurrentFrontmost()
        }
    }

    public func flushAndSave() {
        flushCurrentSession()
        if isTrackingEnabled, let activeBundleID, let activeAppName {
            sessionStartDate = nowProvider()
            self.activeBundleID = activeBundleID
            self.activeAppName = activeAppName
        }
        save()
    }

    public func resetToday() {
        let dayKey = currentDayKey()
        storeData.dailyEntries.removeValue(forKey: dayKey)
        if isTrackingEnabled, activeBundleID != nil {
            sessionStartDate = nowProvider()
        }
        refreshTodayEntries()
        save()
    }

    private func beginTrackingCurrentFrontmost() {
        if let frontmost = NSWorkspace.shared.frontmostApplication,
           let bundleID = frontmost.bundleIdentifier {
            recordActivation(bundleID: bundleID, appName: frontmost.localizedName ?? bundleID)
        }
    }

    private func flushCurrentSession(at endTime: Date? = nil) {
        guard let bundleID = activeBundleID,
              let start = sessionStartDate else {
            return
        }
        let end = endTime ?? nowProvider()
        let elapsed = max(0, end.timeIntervalSince(start))
        guard elapsed > 0 else { return }

        let dayKey = dayKey(for: start)
        var dayMap = storeData.dailyEntries[dayKey] ?? [:]
        var entry = dayMap[bundleID] ?? AppUsageEntry(
            bundleID: bundleID,
            appName: activeAppName ?? bundleID,
            lastActiveAt: end
        )
        entry.totalSeconds += elapsed
        entry.lastActiveAt = end
        dayMap[bundleID] = entry
        storeData.dailyEntries[dayKey] = dayMap
        sessionStartDate = end
        refreshTodayEntries()
    }

    private func clearActiveSession() {
        activeBundleID = nil
        activeAppName = nil
        sessionStartDate = nil
    }

    private func refreshTodayEntries() {
        let dayMap = storeData.dailyEntries[currentDayKey()] ?? [:]
        todayEntries = dayMap.values.sorted { $0.totalSeconds > $1.totalSeconds }
    }

    private func currentDayKey() -> String {
        dayKey(for: nowProvider())
    }

    private func dayKey(for date: Date) -> String {
        PomodoroPersistedState.dayString(for: date)
    }

    private func pruneOldDays() {
        let sortedKeys = storeData.dailyEntries.keys.sorted()
        if sortedKeys.count > 14 {
            for key in sortedKeys.prefix(sortedKeys.count - 14) {
                storeData.dailyEntries.removeValue(forKey: key)
            }
        }
    }

    private func save() {
        pruneOldDays()
        do {
            try persistence.save(storeData, to: fileName)
            lastError = nil
        } catch {
            lastError = "Failed to save app usage: \(error.localizedDescription)"
        }
    }

    private func setupObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] notification in
                guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      let bundleID = app.bundleIdentifier else {
                    return
                }
                let name = app.localizedName ?? bundleID
                Task { @MainActor [weak self] in
                    self?.recordActivation(bundleID: bundleID, appName: name)
                }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleSystemSleep()
                }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleSystemWake()
                }
            }
        )
    }
}
