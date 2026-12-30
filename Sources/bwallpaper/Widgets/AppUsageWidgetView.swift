import SwiftUI
import bwallpaperCore

public struct AppUsageWidgetView: View {
    @ObservedObject var tracker: AppUsageTracker
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "App Usage",
            isResizable: true,
            minSize: CGSize(width: 210, height: 140),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            TimelineView(.periodic(from: .now, by: 10.0)) { _ in
                let entries = Array(tracker.entriesWithLiveElapsed().prefix(5))
                let total = max(tracker.totalTrackedSecondsToday, 1)

                VStack(spacing: 8) {
                    HStack {
                        Text("Today")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
                        Spacer()
                        Text(AppUsageEntry(bundleID: "", appName: "", totalSeconds: tracker.totalTrackedSecondsToday).formattedDuration)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.9))
                    }

                    if entries.isEmpty {
                        Spacer(minLength: 0)
                        Text(tracker.isTrackingEnabled ? "Switch apps to track usage" : "Tracking paused")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.45))
                            .multilineTextAlignment(.center)
                        Spacer(minLength: 0)
                    } else {
                        ScrollView {
                            VStack(spacing: 7) {
                                ForEach(entries) { entry in
                                    let ratio = min(max(entry.totalSeconds / total, 0), 1)
                                    let isActive = tracker.activeBundleID == entry.bundleID && tracker.isTrackingEnabled
                                    VStack(spacing: 3) {
                                        HStack {
                                            Text(entry.appName)
                                                .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                                                .foregroundStyle(.white.opacity(isActive ? 0.95 : 0.8))
                                                .lineLimit(1)
                                            Spacer()
                                            Text(entry.formattedDuration)
                                                .font(.system(size: 10, design: .monospaced))
                                                .foregroundStyle(.white.opacity(0.65))
                                        }
                                        GeometryReader { barGeo in
                                            ZStack(alignment: .leading) {
                                                RoundedRectangle(cornerRadius: 1.5)
                                                    .fill(Color.white.opacity(0.1))
                                                RoundedRectangle(cornerRadius: 1.5)
                                                    .fill(Color.white.opacity(isActive ? 0.9 : 0.5))
                                                    .frame(width: max(barGeo.size.width * ratio, 2))
                                            }
                                        }
                                        .frame(height: 3)
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }
}
