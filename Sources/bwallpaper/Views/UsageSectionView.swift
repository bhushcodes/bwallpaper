import SwiftUI
import bwallpaperCore

public struct UsageSectionView: View {
    @ObservedObject var appState: AppState
    @ObservedObject var tracker: AppUsageTracker

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 5.0)) { _ in
            let entries = tracker.entriesWithLiveElapsed()
            let totalSeconds = max(tracker.totalTrackedSecondsToday, 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("App Usage")
                                .font(.system(size: 18, weight: .semibold))
                            Text("Event-driven tracking of foreground applications today (zero polling).")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Reset Today") {
                            tracker.resetToday()
                        }
                    }

                    HStack {
                        Toggle("Track app usage", isOn: Binding(
                            get: { tracker.isTrackingEnabled },
                            set: { enabled in
                                tracker.isTrackingEnabled = enabled
                                appState.saveAllSettings()
                            }
                        ))
                        Spacer()
                        Text("Total today: \(AppUsageEntry(bundleID: "", appName: "", totalSeconds: tracker.totalTrackedSecondsToday).formattedDuration)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    if let error = tracker.lastError {
                        Text(error)
                            .font(.system(size: 11))
                            .padding(8)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }

                    Divider()

                    if entries.isEmpty {
                        Text(tracker.isTrackingEnabled ? "Switch between apps to see usage recorded here." : "App usage tracking is paused.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(entries) { entry in
                                usageRow(entry: entry, totalSeconds: totalSeconds)
                            }
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    @ViewBuilder
    private func usageRow(entry: AppUsageEntry, totalSeconds: TimeInterval) -> some View {
        let ratio = min(max(entry.totalSeconds / totalSeconds, 0), 1)
        let isActive = tracker.activeBundleID == entry.bundleID && tracker.isTrackingEnabled

        VStack(alignment: .leading, spacing: 5) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(isActive ? Color.primary : Color.primary.opacity(0.2))
                        .frame(width: 6, height: 6)
                    Text(entry.appName)
                        .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                }
                Spacer()
                Text("\(entry.activationCount)x")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(entry.formattedDuration)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .frame(width: 72, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.primary.opacity(0.08))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.primary.opacity(isActive ? 0.85 : 0.45))
                        .frame(width: max(geo.size.width * ratio, 2))
                }
            }
            .frame(height: 4)
        }
        .padding(10)
        .background(Color.primary.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
