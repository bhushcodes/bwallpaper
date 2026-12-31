import SwiftUI
import bwallpaperCore

public struct CountdownWidgetView: View {
    @ObservedObject var appState: AppState
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    @StateObject private var showSettings = ViewState<Bool>(false)

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Countdown",
            isResizable: true,
            minSize: CGSize(width: 200, height: 110),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let valueSize = min(max(min(geo.size.width * 0.14, geo.size.height * 0.34), 18), 44)

                VStack(spacing: 6) {
                    HStack {
                        Text(appState.settings.countdownTitle)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                        Spacer()
                        Button(action: { showSettings.value.toggle() }) {
                            Image(systemName: showSettings.value ? "xmark" : "gearshape")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 20, height: 20)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer(minLength: 0)

                    if showSettings.value {
                        VStack(spacing: 6) {
                            TextField("Milestone title", text: Binding(
                                get: { appState.settings.countdownTitle },
                                set: { val in
                                    appState.settings.countdownTitle = val
                                    appState.saveAllSettings()
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 5))

                            DatePicker("", selection: Binding(
                                get: { appState.settings.countdownTargetDate },
                                set: { date in
                                    appState.settings.countdownTargetDate = date
                                    appState.saveAllSettings()
                                }
                            ), displayedComponents: [.date])
                            .labelsHidden()
                            .colorScheme(.dark)
                        }
                    } else {
                        TimelineView(.periodic(from: .now, by: 1.0)) { context in
                            Text(formattedRemaining(from: context.date, to: appState.settings.countdownTargetDate))
                                .font(.system(size: valueSize, weight: .light, design: .monospaced))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                                .minimumScaleFactor(0.6)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        }
    }

    private func formattedRemaining(from now: Date, to target: Date) -> String {
        let diff = Int(target.timeIntervalSince(now))
        if diff <= 0 {
            return "Reached"
        }
        let days = diff / 86400
        let hours = (diff % 86400) / 3600
        let minutes = (diff % 3600) / 60
        let seconds = diff % 60
        if days > 0 {
            return "\(days)d \(hours)h"
        } else if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m \(seconds)s"
        }
    }
}
