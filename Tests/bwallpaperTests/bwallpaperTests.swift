import Testing
import Foundation
@testable import bwallpaperCore

@MainActor
@Suite("bwallpaper Core Tests")
struct bwallpaperTests {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("bwallpaperTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test("Pomodoro timestamp accuracy and sleep/wake recovery")
    func pomodoroTimestampAccuracyAndSleepRecovery() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var currentDate = Date(timeIntervalSince1970: 1_700_000_000)
        let persistence = PersistenceService(baseDirectory: tempDir)
        let settings = PomodoroSettings(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15, sessionsBeforeLongBreak: 4)
        let engine = PomodoroEngine(
            settings: settings,
            persistence: persistence,
            nowProvider: { currentDate },
            enableSystemNotifications: false,
            enableSystemSounds: false
        )

        #expect(engine.phase == .focus)
        #expect(abs(engine.remainingSeconds - 25 * 60) < 0.1)

        engine.start()
        #expect(engine.isRunning)

        // Simulate 10 minutes passing (e.g. Mac minimized or asleep)
        currentDate = currentDate.addingTimeInterval(10 * 60)
        engine.handleSystemWake()
        #expect(abs(engine.remainingSeconds - 15 * 60) < 0.1)

        // Simulate sleeping past the end of the focus session
        currentDate = currentDate.addingTimeInterval(16 * 60)
        engine.handleSystemWake()
        #expect(!engine.isRunning)
        #expect(engine.phase == .shortBreak)
        #expect(engine.completedFocusSessionsInCycle == 1)
        #expect(engine.totalFocusSessionsToday == 1)
        #expect(abs(engine.remainingSeconds - 5 * 60) < 0.1)
    }

    @Test("Pomodoro restart recovery from persisted state")
    func pomodoroRestartRecovery() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var currentDate = Date(timeIntervalSince1970: 1_700_000_000)
        let persistence = PersistenceService(baseDirectory: tempDir)
        let settings = PomodoroSettings(focusMinutes: 25, shortBreakMinutes: 5, longBreakMinutes: 15)

        let engine1 = PomodoroEngine(
            settings: settings,
            persistence: persistence,
            nowProvider: { currentDate },
            enableSystemNotifications: false,
            enableSystemSounds: false
        )
        engine1.start()

        // Advance 5 minutes and simulate app restart
        currentDate = currentDate.addingTimeInterval(5 * 60)
        let engine2 = PomodoroEngine(
            settings: settings,
            persistence: persistence,
            nowProvider: { currentDate },
            enableSystemNotifications: false,
            enableSystemSounds: false
        )
        #expect(engine2.isRunning)
        #expect(abs(engine2.remainingSeconds - 20 * 60) < 0.1)
    }

    @Test("To-Do CRUD and automatic JSON persistence")
    func todoPersistenceAndCrud() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let persistence = PersistenceService(baseDirectory: tempDir)
        let store1 = TodoStore(persistence: persistence)
        store1.add(title: "Write unit tests")
        store1.add(title: "Review performance")
        #expect(store1.items.count == 2)
        #expect(store1.pendingCount == 2)

        let first = store1.items[0]
        store1.toggle(first)
        #expect(store1.pendingCount == 1)

        store1.update(store1.items[1], title: "Write comprehensive unit tests")
        #expect(store1.items[1].title == "Write comprehensive unit tests")

        // Reload in a fresh store instance
        let store2 = TodoStore(persistence: persistence)
        #expect(store2.items.count == 2)
        #expect(store2.pendingCount == 1)

        store2.delete(store2.items[0])
        #expect(store2.items.count == 1)
    }

    @Test("Wallpaper import, folder scanning, and missing file recovery")
    func wallpaperImportFolderAndMissingFileRecovery() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let img1 = tempDir.appendingPathComponent("desk1.png")
        let vid1 = tempDir.appendingPathComponent("loop1.mp4")
        let badFile = tempDir.appendingPathComponent("notes.txt")
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: img1)
        try Data([0x00, 0x00, 0x00, 0x18]).write(to: vid1)
        try Data("hello".utf8).write(to: badFile)

        let manager = WallpaperManager(settings: WallpaperSettings()) { _ in }

        // Unsupported format should fail with meaningful error
        let badResult = manager.importWallpaper(from: badFile)
        if case .success = badResult {
            Issue.record("Expected unsupported format failure")
        }
        #expect(manager.lastError != nil)

        // Load folder
        let folderResult = manager.loadFolder(tempDir)
        if case .failure(let err) = folderResult {
            Issue.record("Folder load failed: \(err)")
        }
        #expect(manager.settings.wallpapers.contains(where: { ($0.filePath ?? "").hasSuffix("/desk1.png") && $0.mediaType == .staticImage }))
        #expect(manager.settings.wallpapers.contains(where: { ($0.filePath ?? "").hasSuffix("/loop1.mp4") && $0.mediaType == .liveVideo }))

        // Select vid1, then delete it from disk and validate recovery
        let videoItem = manager.settings.wallpapers.first(where: { ($0.filePath ?? "").hasSuffix("/loop1.mp4") })!
        manager.selectWallpaper(videoItem)
        #expect(manager.currentWallpaper?.id == videoItem.id)

        try FileManager.default.removeItem(at: vid1)
        manager.validateCurrentWallpaper()
        #expect(manager.lastError != nil)
        #expect(manager.currentWallpaper?.mediaType == .builtIn)
    }

    @Test("Wallpaper sequential rotation")
    func wallpaperSequentialRotation() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let img1 = tempDir.appendingPathComponent("a.jpg")
        let img2 = tempDir.appendingPathComponent("b.webp")
        try Data([0xFF, 0xD8]).write(to: img1)
        try Data([0x52, 0x49]).write(to: img2)

        let manager = WallpaperManager(settings: WallpaperSettings()) { _ in }
        manager.importWallpaper(from: img1)
        manager.importWallpaper(from: img2)

        let firstID = manager.settings.wallpapers[0].id
        manager.selectWallpaper(manager.settings.wallpapers[0])
        manager.rotateNext()
        #expect(manager.currentWallpaper?.id != firstID)
    }

    @Test("Corrupted settings JSON recovery")
    func corruptedSettingsRecovery() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let persistence = PersistenceService(baseDirectory: tempDir)
        try persistence.ensureDirectoryExists()
        let settingsURL = persistence.fileURL(for: "settings.json")
        try Data("{ invalid json !!!".utf8).write(to: settingsURL)

        let loaded = persistence.load(AppSettings.self, from: "settings.json") { AppSettings() }
        #expect(loaded.recoveryWarning != nil)
        #expect(loaded.value.pomodoro.focusMinutes == 25)
    }

    @Test("Widget position clamping when external monitor disconnects")
    func widgetPositionClampingOnDisconnectedMonitor() {
        let smallScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let clamped = WidgetPositionHelper.clampedFrame(x: 3000, y: 1500, width: 260, height: 290, within: smallScreen)
        #expect(clamped.maxX <= smallScreen.maxX)
        #expect(clamped.maxY <= smallScreen.maxY)
        #expect(clamped.minX >= smallScreen.minX)
        #expect(clamped.minY >= smallScreen.minY)
    }

    @Test("Distraction blocker reports honest enforcement status")
    func distractionBlockerHonestStatus() {
        var latest = BlockerSettings(blockedBundleIDs: ["com.apple.Safari"], blockedAppNames: ["com.apple.Safari": "Safari"])
        let blocker = DistractionBlockerService(settings: latest) { latest = $0 }
        #expect(!blocker.isBlockingActive)
        #expect(blocker.enforcementMode == .inactive)

        blocker.setManualBlocking(true)
        #expect(blocker.isBlockingActive)
        #expect(blocker.enforcementMode == .bestEffortFocusGuard)
    }

    @Test("App usage tracker records foreground switches, sleep flush, and persistence")
    func appUsageTrackingAndPersistence() throws {
        let tempDir = try makeTempDir().resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var currentDate = Date(timeIntervalSince1970: 1_700_000_000)
        let persistence = PersistenceService(baseDirectory: tempDir)

        let tracker1 = AppUsageTracker(
            isTrackingEnabled: true,
            persistence: persistence,
            nowProvider: { currentDate },
            observeWorkspace: false
        )

        tracker1.recordActivation(bundleID: "com.apple.Safari", appName: "Safari")
        currentDate = currentDate.addingTimeInterval(120)

        tracker1.recordActivation(bundleID: "com.apple.dt.Xcode", appName: "Xcode")
        currentDate = currentDate.addingTimeInterval(300)

        let liveEntries = tracker1.entriesWithLiveElapsed()
        #expect(liveEntries.count == 2)
        #expect(liveEntries[0].bundleID == "com.apple.dt.Xcode")
        #expect(abs(liveEntries[0].totalSeconds - 300) < 0.1)
        #expect(liveEntries[1].bundleID == "com.apple.Safari")
        #expect(abs(liveEntries[1].totalSeconds - 120) < 0.1)

        tracker1.handleSystemSleep()
        #expect(tracker1.activeBundleID == nil)

        // Reload in fresh tracker instance
        let tracker2 = AppUsageTracker(
            isTrackingEnabled: true,
            persistence: persistence,
            nowProvider: { currentDate },
            observeWorkspace: false
        )
        #expect(tracker2.todayEntries.count == 2)
        #expect(abs(tracker2.totalTrackedSecondsToday - 420) < 0.1)

        tracker2.resetToday()
        #expect(tracker2.todayEntries.isEmpty)
    }
}
