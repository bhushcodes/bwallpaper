import Foundation

public enum WallpaperMediaType: String, Codable, Sendable, Equatable {
    case builtIn
    case staticImage
    case liveVideo
}

public enum BuiltInWallpaperStyle: String, Codable, CaseIterable, Sendable {
    case obsidianDusk
    case slateHorizon
    case monochromeGrid
    case paperGrain

    public var displayName: String {
        switch self {
        case .obsidianDusk: return "Obsidian Dusk"
        case .slateHorizon: return "Slate Horizon"
        case .monochromeGrid: return "Minimal Grid"
        case .paperGrain: return "Soft Charcoal"
        }
    }
}

public struct WallpaperItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var mediaType: WallpaperMediaType
    public var filePath: String?
    public var builtInStyle: BuiltInWallpaperStyle?
    public var addedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        mediaType: WallpaperMediaType,
        filePath: String? = nil,
        builtInStyle: BuiltInWallpaperStyle? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.mediaType = mediaType
        self.filePath = filePath
        self.builtInStyle = builtInStyle
        self.addedAt = addedAt
    }

    public static let builtInDefaults: [WallpaperItem] = [
        WallpaperItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
            name: BuiltInWallpaperStyle.obsidianDusk.displayName,
            mediaType: .builtIn,
            builtInStyle: .obsidianDusk
        ),
        WallpaperItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
            name: BuiltInWallpaperStyle.slateHorizon.displayName,
            mediaType: .builtIn,
            builtInStyle: .slateHorizon
        ),
        WallpaperItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
            name: BuiltInWallpaperStyle.monochromeGrid.displayName,
            mediaType: .builtIn,
            builtInStyle: .monochromeGrid
        ),
        WallpaperItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
            name: BuiltInWallpaperStyle.paperGrain.displayName,
            mediaType: .builtIn,
            builtInStyle: .paperGrain
        )
    ]
}

public enum WallpaperScalingMode: String, Codable, CaseIterable, Sendable {
    case fill
    case fit
    case crop

    public var displayName: String {
        switch self {
        case .fill: return "Fill"
        case .fit: return "Fit"
        case .crop: return "Crop"
        }
    }
}

public enum WallpaperRotationMode: String, Codable, CaseIterable, Sendable {
    case sequential
    case random

    public var displayName: String {
        switch self {
        case .sequential: return "Sequential"
        case .random: return "Random"
        }
    }
}

public struct WallpaperSettings: Codable, Equatable, Sendable {
    public var currentWallpaperID: UUID?
    public var wallpapers: [WallpaperItem]
    public var folderPath: String?
    public var scalingMode: WallpaperScalingMode
    public var brightness: Double
    public var darkOverlay: Double
    public var autoRotateEnabled: Bool
    public var rotationIntervalSeconds: TimeInterval
    public var rotationMode: WallpaperRotationMode
    public var liveWallpaperPlaybackEnabled: Bool
    public var pauseLiveWallpaperWhenOccluded: Bool
    public var pauseLiveWallpaperOnLowPower: Bool

    public init(
        currentWallpaperID: UUID? = WallpaperItem.builtInDefaults.first?.id,
        wallpapers: [WallpaperItem] = WallpaperItem.builtInDefaults,
        folderPath: String? = nil,
        scalingMode: WallpaperScalingMode = .fill,
        brightness: Double = 1.0,
        darkOverlay: Double = 0.2,
        autoRotateEnabled: Bool = false,
        rotationIntervalSeconds: TimeInterval = 900,
        rotationMode: WallpaperRotationMode = .sequential,
        liveWallpaperPlaybackEnabled: Bool = true,
        pauseLiveWallpaperWhenOccluded: Bool = true,
        pauseLiveWallpaperOnLowPower: Bool = true
    ) {
        self.currentWallpaperID = currentWallpaperID
        self.wallpapers = wallpapers
        self.folderPath = folderPath
        self.scalingMode = scalingMode
        self.brightness = min(max(brightness, 0.2), 1.0)
        self.darkOverlay = min(max(darkOverlay, 0.0), 0.85)
        self.autoRotateEnabled = autoRotateEnabled
        self.rotationIntervalSeconds = max(rotationIntervalSeconds, 10)
        self.rotationMode = rotationMode
        self.liveWallpaperPlaybackEnabled = liveWallpaperPlaybackEnabled
        self.pauseLiveWallpaperWhenOccluded = pauseLiveWallpaperWhenOccluded
        self.pauseLiveWallpaperOnLowPower = pauseLiveWallpaperOnLowPower
    }
}

public struct PomodoroSettings: Codable, Equatable, Sendable {
    public var focusMinutes: Int
    public var shortBreakMinutes: Int
    public var longBreakMinutes: Int
    public var sessionsBeforeLongBreak: Int
    public var notificationsEnabled: Bool
    public var soundEnabled: Bool
    public var showCircularProgress: Bool

    public init(
        focusMinutes: Int = 25,
        shortBreakMinutes: Int = 5,
        longBreakMinutes: Int = 15,
        sessionsBeforeLongBreak: Int = 4,
        notificationsEnabled: Bool = true,
        soundEnabled: Bool = true,
        showCircularProgress: Bool = true
    ) {
        self.focusMinutes = max(1, min(focusMinutes, 180))
        self.shortBreakMinutes = max(1, min(shortBreakMinutes, 60))
        self.longBreakMinutes = max(1, min(longBreakMinutes, 90))
        self.sessionsBeforeLongBreak = max(1, min(sessionsBeforeLongBreak, 12))
        self.notificationsEnabled = notificationsEnabled
        self.soundEnabled = soundEnabled
        self.showCircularProgress = showCircularProgress
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.focusMinutes = max(1, min(try container.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25, 180))
        self.shortBreakMinutes = max(1, min(try container.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5, 60))
        self.longBreakMinutes = max(1, min(try container.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15, 90))
        self.sessionsBeforeLongBreak = max(1, min(try container.decodeIfPresent(Int.self, forKey: .sessionsBeforeLongBreak) ?? 4, 12))
        self.notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        self.soundEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        self.showCircularProgress = try container.decodeIfPresent(Bool.self, forKey: .showCircularProgress) ?? true
    }
}

public enum WidgetKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case pomodoro
    case todo
    case clock
    case appUsage
    case intention
    case scratchpad
    case countdown
    case breathing
    case battery

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pomodoro: return "Pomodoro Timer"
        case .todo: return "To-Do List"
        case .clock: return "Digital Clock"
        case .appUsage: return "App Usage"
        case .intention: return "Focus Intention"
        case .scratchpad: return "Quick Scratchpad"
        case .countdown: return "Deadline Countdown"
        case .breathing: return "Breathing Pacer"
        case .battery: return "Battery & Power"
        }
    }

    public var defaultSize: (width: Double, height: Double) {
        switch self {
        case .pomodoro: return (245, 200)
        case .todo: return (260, 290)
        case .clock: return (220, 96)
        case .appUsage: return (250, 195)
        case .intention: return (280, 96)
        case .scratchpad: return (260, 200)
        case .countdown: return (235, 130)
        case .breathing: return (215, 185)
        case .battery: return (210, 92)
        }
    }
}

public struct WidgetConfig: Codable, Equatable, Identifiable, Sendable {
    public var id: WidgetKind { kind }
    public let kind: WidgetKind
    public var isVisible: Bool
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var displayID: UInt32?
    public var opacity: Double
    public var alwaysOnTop: Bool
    public var clickThrough: Bool

    public init(
        kind: WidgetKind,
        isVisible: Bool = true,
        x: Double,
        y: Double,
        width: Double? = nil,
        height: Double? = nil,
        displayID: UInt32? = nil,
        opacity: Double = 0.88,
        alwaysOnTop: Bool = false,
        clickThrough: Bool = false
    ) {
        self.kind = kind
        self.isVisible = isVisible
        self.x = x
        self.y = y
        let def = kind.defaultSize
        self.width = width ?? def.width
        self.height = height ?? def.height
        self.displayID = displayID
        self.opacity = min(max(opacity, 0.25), 1.0)
        self.alwaysOnTop = alwaysOnTop
        self.clickThrough = clickThrough
    }

    public static var defaults: [WidgetConfig] {
        [
            WidgetConfig(kind: .clock, isVisible: true, x: 48, y: 520),
            WidgetConfig(kind: .pomodoro, isVisible: true, x: 48, y: 300),
            WidgetConfig(kind: .todo, isVisible: true, x: 310, y: 300),
            WidgetConfig(kind: .intention, isVisible: false, x: 310, y: 610),
            WidgetConfig(kind: .appUsage, isVisible: false, x: 590, y: 400),
            WidgetConfig(kind: .scratchpad, isVisible: false, x: 590, y: 180),
            WidgetConfig(kind: .countdown, isVisible: false, x: 48, y: 150),
            WidgetConfig(kind: .breathing, isVisible: false, x: 310, y: 100),
            WidgetConfig(kind: .battery, isVisible: false, x: 590, y: 610)
        ]
    }
}

public enum BestEffortBlockAction: String, Codable, CaseIterable, Sendable {
    case hideApp
    case warnOnly

    public var displayName: String {
        switch self {
        case .hideApp: return "Auto-Hide Distracting Apps"
        case .warnOnly: return "Show Focus Reminder"
        }
    }
}

public struct BlockerSettings: Codable, Equatable, Sendable {
    public var blockedBundleIDs: [String]
    public var blockedAppNames: [String: String]
    public var manualBlockingEnabled: Bool
    public var blockingDurationMinutes: Int
    public var preferSystemScreenTime: Bool
    public var bestEffortAction: BestEffortBlockAction

    public init(
        blockedBundleIDs: [String] = [],
        blockedAppNames: [String: String] = [:],
        manualBlockingEnabled: Bool = false,
        blockingDurationMinutes: Int = 25,
        preferSystemScreenTime: Bool = true,
        bestEffortAction: BestEffortBlockAction = .hideApp
    ) {
        self.blockedBundleIDs = blockedBundleIDs
        self.blockedAppNames = blockedAppNames
        self.manualBlockingEnabled = manualBlockingEnabled
        self.blockingDurationMinutes = max(1, min(blockingDurationMinutes, 480))
        self.preferSystemScreenTime = preferSystemScreenTime
        self.bestEffortAction = bestEffortAction
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var wallpaper: WallpaperSettings
    public var pomodoro: PomodoroSettings
    public var widgets: [WidgetConfig]
    public var blocker: BlockerSettings
    public var hasCompletedOnboarding: Bool
    public var launchAtLogin: Bool
    public var trackAppUsage: Bool
    public var dailyIntention: String
    public var scratchpadText: String
    public var countdownTitle: String
    public var countdownTargetDate: Date

    public init(
        wallpaper: WallpaperSettings = WallpaperSettings(),
        pomodoro: PomodoroSettings = PomodoroSettings(),
        widgets: [WidgetConfig] = WidgetConfig.defaults,
        blocker: BlockerSettings = BlockerSettings(),
        hasCompletedOnboarding: Bool = false,
        launchAtLogin: Bool = false,
        trackAppUsage: Bool = true,
        dailyIntention: String = "Deep focus on one priority",
        scratchpadText: String = "",
        countdownTitle: String = "Milestone",
        countdownTargetDate: Date = Date().addingTimeInterval(7 * 86400)
    ) {
        self.wallpaper = wallpaper
        self.pomodoro = pomodoro
        self.widgets = widgets
        self.blocker = blocker
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.launchAtLogin = launchAtLogin
        self.trackAppUsage = trackAppUsage
        self.dailyIntention = dailyIntention
        self.scratchpadText = scratchpadText
        self.countdownTitle = countdownTitle
        self.countdownTargetDate = countdownTargetDate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.wallpaper = try container.decodeIfPresent(WallpaperSettings.self, forKey: .wallpaper) ?? WallpaperSettings()
        self.pomodoro = try container.decodeIfPresent(PomodoroSettings.self, forKey: .pomodoro) ?? PomodoroSettings()
        var decodedWidgets = try container.decodeIfPresent([WidgetConfig].self, forKey: .widgets) ?? WidgetConfig.defaults
        for defaultWidget in WidgetConfig.defaults where !decodedWidgets.contains(where: { $0.kind == defaultWidget.kind }) {
            decodedWidgets.append(defaultWidget)
        }
        self.widgets = decodedWidgets
        self.blocker = try container.decodeIfPresent(BlockerSettings.self, forKey: .blocker) ?? BlockerSettings()
        self.hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        self.launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        self.trackAppUsage = try container.decodeIfPresent(Bool.self, forKey: .trackAppUsage) ?? true
        self.dailyIntention = try container.decodeIfPresent(String.self, forKey: .dailyIntention) ?? "Deep focus on one priority"
        self.scratchpadText = try container.decodeIfPresent(String.self, forKey: .scratchpadText) ?? ""
        self.countdownTitle = try container.decodeIfPresent(String.self, forKey: .countdownTitle) ?? "Milestone"
        self.countdownTargetDate = try container.decodeIfPresent(Date.self, forKey: .countdownTargetDate) ?? Date().addingTimeInterval(7 * 86400)
    }
}
