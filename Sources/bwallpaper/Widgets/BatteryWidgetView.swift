import SwiftUI
import bwallpaperCore

public struct BatteryWidgetView: View {
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    @StateObject private var powerMonitor = SystemPowerMonitor()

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

                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: batterySymbol(percentage: powerMonitor.percentage, isCharging: powerMonitor.isCharging))
                            .font(.system(size: fontSize * 0.72))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(powerMonitor.percentage.map { "\($0)%" } ?? "AC")
                            .font(.system(size: fontSize, weight: .light, design: .monospaced))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                    }

                    Text(statusSubtitle(isCharging: powerMonitor.isCharging, lowPower: powerMonitor.isLowPowerMode))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        }
    }

    private func batterySymbol(percentage: Int?, isCharging: Bool) -> String {
        if isCharging { return "battery.100.bolt" }
        guard let pct = percentage else { return "powerplug" }
        switch pct {
        case 88...100: return "battery.100"
        case 63..<88: return "battery.75"
        case 38..<63: return "battery.50"
        case 13..<38: return "battery.25"
        default: return "battery.0"
        }
    }

    private func statusSubtitle(isCharging: Bool, lowPower: Bool) -> String {
        if lowPower {
            return isCharging ? "Charging · Low Power" : "Low Power Mode"
        }
        return isCharging ? "Charging" : "On Battery"
    }
}
