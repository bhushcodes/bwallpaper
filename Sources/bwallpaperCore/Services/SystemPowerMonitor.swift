import Foundation
import AppKit
import IOKit.ps

/// Observes macOS power source, charging state, and Low Power Mode in real time.
@MainActor
public final class SystemPowerMonitor: ObservableObject {
    @Published public private(set) var percentage: Int?
    @Published public private(set) var isCharging: Bool = false
    @Published public private(set) var isOnAC: Bool = false
    @Published public private(set) var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var runLoopSource: CFRunLoopSource?
    private var observers: [NSObjectProtocol] = []

    public init() {
        refresh()
        startObserving()
    }

    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
        }
        let center = NotificationCenter.default
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in observers {
            center.removeObserver(observer)
            wsCenter.removeObserver(observer)
        }
    }

    public func refresh() {
        let info = Self.readBatteryInfo()
        percentage = info.percentage
        isCharging = info.isCharging
        isOnAC = info.isOnAC
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    private func startObserving() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx else { return }
            let monitor = Unmanaged<SystemPowerMonitor>.fromOpaque(ctx).takeUnretainedValue()
            Task { @MainActor in
                monitor.refresh()
            }
        }, context)?.takeRetainedValue() {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
            runLoopSource = source
        }

        observers.append(
            NotificationCenter.default.addObserver(
                forName: NSNotification.Name.NSProcessInfoPowerStateDidChange,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        )

        observers.append(
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        )
    }

    public static func readBatteryInfo() -> (percentage: Int?, isCharging: Bool, isOnAC: Bool) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, false, false)
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let capacity = desc[kIOPSCurrentCapacityKey] as? Int
            let charging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
            let sourceState = desc[kIOPSPowerSourceStateKey] as? String
            let onAC = sourceState == kIOPSACPowerValue
            return (capacity, charging || onAC, onAC)
        }
        return (nil, true, true)
    }
}
