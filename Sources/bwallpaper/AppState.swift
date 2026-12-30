import Foundation
import AppKit
import SwiftUI
import Combine
import bwallpaperCore

@MainActor
public final class AppState: ObservableObject {
    @Published public var settings: AppSettings
    @Published public var persistenceWarning: String?

    public let persistence: PersistenceService
    public let wallpaperManager: WallpaperManager
    public let pomodoro: PomodoroEngine
    public let todoStore: TodoStore
    public let appUsage: AppUsageTracker
    public let wallpaperCoordinator: DesktopWallpaperCoordinator
    public let widgetCoordinator: FloatingWidgetCoordinator

    private var cancellables: Set<AnyCancellable> = []
    private var observers: [NSObjectProtocol] = []

    public init(persistence: PersistenceService = PersistenceService()) {
        self.persistence = persistence
        let loaded = persistence.load(AppSettings.self, from: "settings.json") { AppSettings() }
        let initialSettings = loaded.value
        self.settings = initialSettings
        self.persistenceWarning = loaded.recoveryWarning

        var saveSettingsClosure: ((AppSettings) -> Void)?

        self.wallpaperManager = WallpaperManager(settings: initialSettings.wallpaper) { newWallpaperSettings in
            saveSettingsClosure?(AppSettings(
                wallpaper: newWallpaperSettings,
                pomodoro: initialSettings.pomodoro,
                widgets: initialSettings.widgets,
                blocker: initialSettings.blocker,
                hasCompletedOnboarding: initialSettings.hasCompletedOnboarding,
                launchAtLogin: initialSettings.launchAtLogin
            ))
        }

        self.pomodoro = PomodoroEngine(settings: initialSettings.pomodoro, persistence: persistence)
        self.todoStore = TodoStore(persistence: persistence)
        self.appUsage = AppUsageTracker(isTrackingEnabled: initialSettings.trackAppUsage, persistence: persistence)
        self.wallpaperCoordinator = DesktopWallpaperCoordinator(
            settings: initialSettings.wallpaper,
            item: self.wallpaperManager.currentWallpaper
        )

        var widgetConfigUpdated: ((WidgetConfig) -> Void)?
        self.widgetCoordinator = FloatingWidgetCoordinator { updated in
            widgetConfigUpdated?(updated)
        }

        // Now wire closures cleanly with [weak self]
        saveSettingsClosure = { [weak self] _ in
            guard let self else { return }
            self.settings.wallpaper = self.wallpaperManager.settings
            self.saveAllSettings()
        }

        widgetConfigUpdated = { [weak self] updated in
            guard let self else { return }
            if let idx = self.settings.widgets.firstIndex(where: { $0.kind == updated.kind }) {
                self.settings.widgets[idx] = updated
                self.saveAllSettings()
            }
        }

        self.wireCallbacks()
        setupSystemObservers()

        if initialSettings.hasCompletedOnboarding {
            syncDesktopEnvironment()
        }
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    public func completeOnboarding() {
        settings.hasCompletedOnboarding = true
        saveAllSettings()
        syncDesktopEnvironment()
    }

    public func syncDesktopEnvironment() {
        wallpaperCoordinator.apply(
            settings: wallpaperManager.settings,
            item: wallpaperManager.currentWallpaper
        )
        syncWidgets()
    }

    public func syncWidgets() {
        widgetCoordinator.syncWidgets(configs: settings.widgets) { [weak self] config in
            guard let self else { return AnyView(EmptyView()) }
            return self.makeWidgetView(for: config)
        }
    }

    public func updateWidgetConfig(_ kind: WidgetKind, _ transform: (inout WidgetConfig) -> Void) {
        guard let idx = settings.widgets.firstIndex(where: { $0.kind == kind }) else { return }
        transform(&settings.widgets[idx])
        saveAllSettings()
        syncWidgets()
    }

    public func updatePomodoroSettings(_ transform: (inout PomodoroSettings) -> Void) {
        transform(&settings.pomodoro)
        pomodoro.settings = settings.pomodoro
        saveAllSettings()
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        settings.launchAtLogin = enabled
        if let err = LaunchAtLoginService.setEnabled(enabled) {
            persistenceWarning = err
        }
        saveAllSettings()
    }

    public func saveAllSettings() {
        settings.wallpaper = wallpaperManager.settings
        settings.trackAppUsage = appUsage.isTrackingEnabled
        appUsage.flushAndSave()
        do {
            try persistence.save(settings, to: "settings.json")
        } catch {
            persistenceWarning = "Failed to save settings: \(error.localizedDescription)"
        }
    }

    private func makeWidgetView(for config: WidgetConfig) -> AnyView {
        let onDragEnded: (CGPoint, UInt32?) -> Void = { [weak self] origin, displayID in
            guard let self else { return }
            if let idx = self.settings.widgets.firstIndex(where: { $0.kind == config.kind }) {
                self.settings.widgets[idx].x = origin.x
                self.settings.widgets[idx].y = origin.y
                self.settings.widgets[idx].displayID = displayID
                self.saveAllSettings()
            }
        }

        let onResizeEnded: (WidgetKind) -> (CGSize, CGPoint, UInt32?) -> Void = { [weak self] kind in
            return { newSize, newOrigin, displayID in
                guard let self else { return }
                if let idx = self.settings.widgets.firstIndex(where: { $0.kind == kind }) {
                    self.settings.widgets[idx].width = newSize.width
                    self.settings.widgets[idx].height = newSize.height
                    self.settings.widgets[idx].x = newOrigin.x
                    self.settings.widgets[idx].y = newOrigin.y
                    self.settings.widgets[idx].displayID = displayID
                    self.saveAllSettings()
                }
            }
        }

        switch config.kind {
        case .pomodoro:
            return AnyView(PomodoroWidgetView(
                engine: pomodoro,
                config: config,
                onUpdateSettings: { [weak self] transform in
                    self?.updatePomodoroSettings(transform)
                },
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.pomodoro)
            ))
        case .todo:
            return AnyView(TodoWidgetView(
                store: todoStore,
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.todo)
            ))
        case .clock:
            return AnyView(ClockWidgetView(
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.clock)
            ))
        case .appUsage:
            return AnyView(AppUsageWidgetView(
                tracker: appUsage,
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.appUsage)
            ))
        case .intention:
            return AnyView(IntentionWidgetView(
                appState: self,
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.intention)
            ))
        case .scratchpad:
            return AnyView(ScratchpadWidgetView(
                appState: self,
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.scratchpad)
            ))
        case .countdown:
            return AnyView(CountdownWidgetView(
                appState: self,
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.countdown)
            ))
        case .breathing:
            return AnyView(BreathingWidgetView(
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.breathing)
            ))
        case .battery:
            return AnyView(BatteryWidgetView(
                config: config,
                onDragEnded: onDragEnded,
                onResizeEnded: onResizeEnded(.battery)
            ))
        }
    }

    private func wireCallbacks() {
        wallpaperManager.$settings
            .dropFirst()
            .sink { [weak self] newWallpaperSettings in
                guard let self else { return }
                self.settings.wallpaper = newWallpaperSettings
                self.saveAllSettings()
                if self.settings.hasCompletedOnboarding {
                    self.wallpaperCoordinator.apply(
                        settings: newWallpaperSettings,
                        item: self.wallpaperManager.currentWallpaper
                    )
                }
            }
            .store(in: &cancellables)
    }

    private func setupSystemObservers() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.wallpaperCoordinator.handleSleep()
                    self?.appUsage.handleSystemSleep()
                }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.pomodoro.handleSystemWake()
                    self?.wallpaperCoordinator.handleWake()
                    self?.appUsage.handleSystemWake()
                }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.wallpaperCoordinator.handleSleep()
                }
            }
        )
        observers.append(
            wsCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.wallpaperCoordinator.handleWake()
                }
            }
        )
        observers.append(
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.settings.hasCompletedOnboarding else { return }
                    self.wallpaperCoordinator.rebuildWindows()
                    self.widgetCoordinator.reclampWidgetsToScreens(configs: self.settings.widgets)
                }
            }
        )
    }
}
