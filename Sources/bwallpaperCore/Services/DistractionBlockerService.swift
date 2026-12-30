import Foundation
import AppKit

public enum ScreenTimePermissionState: String, Equatable, Sendable {
    case unavailableOnMacOS
    case unavailableOnBuild
    case notDetermined
    case approved
    case denied

    public var displayName: String {
        switch self {
        case .unavailableOnMacOS: return "Unavailable on macOS (AuthorizationCenter is iOS-only in macOS SDK)"
        case .unavailableOnBuild: return "Unavailable (Requires Signed Apple Developer Entitlement)"
        case .notDetermined: return "Not Requested"
        case .approved: return "Authorized"
        case .denied: return "Denied / Revoked"
        }
    }
}

public enum BlockerEnforcementMode: String, Equatable, Sendable {
    case inactive
    case systemScreenTime
    case bestEffortFocusGuard

    public var statusLabel: String {
        switch self {
        case .inactive:
            return "Inactive"
        case .systemScreenTime:
            return "System-Enforced (Screen Time)"
        case .bestEffortFocusGuard:
            return "Best-Effort (Focus Guard Auto-Hide)"
        }
    }
}

public struct InstalledAppInfo: Identifiable, Hashable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public let name: String

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

@MainActor
public final class DistractionBlockerService: ObservableObject {
    @Published public var settings: BlockerSettings
    @Published public private(set) var permissionState: ScreenTimePermissionState = .unavailableOnMacOS
    @Published public private(set) var enforcementMode: BlockerEnforcementMode = .inactive
    @Published public private(set) var isBlockingActive: Bool = false
    @Published public private(set) var lastInterceptedAppName: String?
    @Published public private(set) var manualBlockEndDate: Date?
    @Published public var lastError: String?

    private var workspaceObserver: NSObjectProtocol?
    private var manualExpiryTimer: DispatchSourceTimer?
    private var pomodoroFocusActive: Bool = false
    private let onSettingsChanged: (BlockerSettings) -> Void

    public init(
        settings: BlockerSettings,
        onSettingsChanged: @escaping (BlockerSettings) -> Void
    ) {
        self.settings = settings
        self.onSettingsChanged = onSettingsChanged
        refreshPermissionState()
        evaluateBlockingState()
    }

    deinit {
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
        }
        manualExpiryTimer?.cancel()
    }

    public func refreshPermissionState() {
        // In the macOS SDK, FamilyControls.AuthorizationCenter is marked unavailable on macOS.
        // We therefore report system-level Screen Time enforcement as unavailable and use Focus Guard.
        permissionState = .unavailableOnMacOS
    }

    public func requestScreenTimePermission() async {
        refreshPermissionState()
        lastError = "Apple's FamilyControls.AuthorizationCenter is unavailable on native macOS in the macOS SDK. Focus Guard (best-effort auto-hide) is used instead."
    }

    public func setManualBlocking(_ enabled: Bool) {
        settings.manualBlockingEnabled = enabled
        if enabled {
            let duration = TimeInterval(settings.blockingDurationMinutes * 60)
            manualBlockEndDate = Date().addingTimeInterval(duration)
            scheduleManualExpiryTimer(duration: duration)
        } else {
            manualBlockEndDate = nil
            manualExpiryTimer?.cancel()
            manualExpiryTimer = nil
        }
        onSettingsChanged(settings)
        evaluateBlockingState()
    }

    public func setPomodoroFocusActive(_ active: Bool) {
        pomodoroFocusActive = active
        evaluateBlockingState()
    }

    public func toggleAppBlocked(bundleID: String, appName: String) {
        if let idx = settings.blockedBundleIDs.firstIndex(of: bundleID) {
            settings.blockedBundleIDs.remove(at: idx)
            settings.blockedAppNames.removeValue(forKey: bundleID)
        } else {
            settings.blockedBundleIDs.append(bundleID)
            settings.blockedAppNames[bundleID] = appName
        }
        onSettingsChanged(settings)
        evaluateBlockingState()
    }

    public func updateSettings(_ transform: (inout BlockerSettings) -> Void) {
        transform(&settings)
        onSettingsChanged(settings)
        evaluateBlockingState()
    }

    public func discoverApplications() -> [InstalledAppInfo] {
        var appsByID: [String: String] = [:]
        let selfID = Bundle.main.bundleIdentifier

        // Include currently running regular apps
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            if let bid = app.bundleIdentifier, bid != selfID, bid != "com.apple.finder" {
                appsByID[bid] = app.localizedName ?? bid
            }
        }

        // Scan /Applications and /System/Applications top-level
        let dirs = ["/Applications", "/System/Applications"]
        for dir in dirs {
            let url = URL(fileURLWithPath: dir)
            guard let contents = try? FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }
            for appURL in contents where appURL.pathExtension == "app" {
                if let bundle = Bundle(url: appURL),
                   let bid = bundle.bundleIdentifier,
                   bid != selfID,
                   bid != "com.apple.finder" {
                    let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                        ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                        ?? appURL.deletingPathExtension().lastPathComponent
                    appsByID[bid] = name
                }
            }
        }

        // Ensure already-selected apps stay visible even if moved
        for (bid, name) in settings.blockedAppNames where appsByID[bid] == nil {
            appsByID[bid] = name
        }

        return appsByID
            .map { InstalledAppInfo(bundleID: $0.key, name: $0.value) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func evaluateBlockingState() {
        let shouldBlock = (settings.manualBlockingEnabled || pomodoroFocusActive) && !settings.blockedBundleIDs.isEmpty
        isBlockingActive = shouldBlock

        guard shouldBlock else {
            enforcementMode = .inactive
            stopBestEffortObserver()
            return
        }

        // Honest reporting: system-level Screen Time is unavailable on native macOS here,
        // so we always label enforcement accurately as Best-Effort Focus Guard.
        enforcementMode = .bestEffortFocusGuard
        startBestEffortObserver()
    }

    private func startBestEffortObserver() {
        guard workspaceObserver == nil else { return }
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            Task { @MainActor [weak self] in
                self?.handleActivatedApplication(app)
            }
        }

        // Also enforce immediately on any already-frontmost blocked app
        if let frontmost = NSWorkspace.shared.frontmostApplication {
            handleActivatedApplication(frontmost)
        }
    }

    private func stopBestEffortObserver() {
        if let workspaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(workspaceObserver)
            self.workspaceObserver = nil
        }
        lastInterceptedAppName = nil
    }

    private func handleActivatedApplication(_ app: NSRunningApplication) {
        guard isBlockingActive,
              let bundleID = app.bundleIdentifier,
              settings.blockedBundleIDs.contains(bundleID) else {
            return
        }
        let appName = app.localizedName ?? bundleID
        lastInterceptedAppName = appName

        switch settings.bestEffortAction {
        case .hideApp:
            app.hide()
        case .warnOnly:
            break
        }
    }

    private func scheduleManualExpiryTimer(duration: TimeInterval) {
        manualExpiryTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + duration, leeway: .seconds(5))
        timer.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.setManualBlocking(false)
            }
        }
        timer.resume()
        manualExpiryTimer = timer
    }
}
