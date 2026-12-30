import SwiftUI
import IOKit.ps
import bwallpaperCore

public struct BatteryWidgetView: View {
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Power",
            isResizable: true,
            minSize: CGSize(width: 170, height: 80),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let fontSize = min(max(min(geo.size.width * 0.16, geo.size.height * 0.45), 18), 44)

                TimelineView(.periodic(from: .now, by: 30.0)) { _ in
                    let info = readBatteryInfo()
                    let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

                    VStack(spacing: 4) {
                        HStack(spacing: 8) {
                            Image(systemName: info.isCharging ? "battery.100.bolt" : "battery.75")
                                .font(.system(size: fontSize * 0.72))
                                .foregroundStyle(.white.opacity(0.85))
                            Text(info.percentage.map { "\($0)%" } ?? "AC")
                                .font(.system(size: fontSize, weight: .light, design: .monospaced))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                        }

                        Text(statusSubtitle(isCharging: info.isCharging, lowPower: lowPower))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
                }
            }
        }
    }

    private func statusSubtitle(isCharging: Bool, lowPower: Bool) -> String {
        if lowPower {
            return isCharging ? "Charging · Low Power" : "Low Power Mode"
        }
        return isCharging ? "Charging" : "On Battery"
    }

    private func readBatteryInfo() -> (percentage: Int?, isCharging: Bool) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, false)
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let capacity = desc[kIOPSCurrentCapacityKey] as? Int
            let charging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
            let sourceState = desc[kIOPSPowerSourceStateKey] as? String
            let onAC = sourceState == kIOPSACPowerValue
            return (capacity, charging || onAC)
        }
        return (nil, true)
    }
}
