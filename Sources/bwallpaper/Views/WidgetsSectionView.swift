import SwiftUI
import bwallpaperCore

public struct WidgetsSectionView: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Widgets")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Drag widgets by their top bar on the desktop. Positions persist across restarts.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                ForEach(appState.settings.widgets) { config in
                    widgetRow(config)
                }

                Divider()

                pomodoroQuickSettings

                Divider()

                HStack {
                    Toggle("Launch bwallpaper at login", isOn: Binding(
                        get: { appState.settings.launchAtLogin },
                        set: { appState.setLaunchAtLogin($0) }
                    ))
                    Spacer()
                    Button("Reset Positions") {
                        appState.settings.widgets = WidgetConfig.defaults
                        appState.saveAllSettings()
                        appState.syncWidgets()
                    }
                }
            }
            .padding(20)
        }
    }

    @ViewBuilder
    private func widgetRow(_ config: WidgetConfig) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle(config.kind.displayName, isOn: Binding(
                    get: { config.isVisible },
                    set: { val in
                        appState.updateWidgetConfig(config.kind) { $0.isVisible = val }
                    }
                ))
                .font(.system(size: 13, weight: .semibold))

                Spacer()

                Toggle("Always on Top", isOn: Binding(
                    get: { config.alwaysOnTop },
                    set: { val in
                        appState.updateWidgetConfig(config.kind) { $0.alwaysOnTop = val }
                    }
                ))
                .font(.system(size: 12))

                Toggle("Click-Through", isOn: Binding(
                    get: { config.clickThrough },
                    set: { val in
                        appState.updateWidgetConfig(config.kind) { $0.clickThrough = val }
                    }
                ))
                .font(.system(size: 12))
            }

            HStack {
                Text("Opacity")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 60, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { config.opacity },
                        set: { val in
                            appState.updateWidgetConfig(config.kind) { $0.opacity = val }
                        }
                    ),
                    in: 0.25...1.0
                )
                Text("\(Int(config.opacity * 100))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    private var pomodoroQuickSettings: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Pomodoro Timer & Sounds")
                .font(.system(size: 13, weight: .semibold))

            HStack(spacing: 16) {
                Stepper("Focus: \(appState.settings.pomodoro.focusMinutes)m", value: Binding(
                    get: { appState.settings.pomodoro.focusMinutes },
                    set: { val in appState.updatePomodoroSettings { $0.focusMinutes = val } }
                ), in: 1...180)

                Stepper("Short: \(appState.settings.pomodoro.shortBreakMinutes)m", value: Binding(
                    get: { appState.settings.pomodoro.shortBreakMinutes },
                    set: { val in appState.updatePomodoroSettings { $0.shortBreakMinutes = val } }
                ), in: 1...60)

                Stepper("Long: \(appState.settings.pomodoro.longBreakMinutes)m", value: Binding(
                    get: { appState.settings.pomodoro.longBreakMinutes },
                    set: { val in appState.updatePomodoroSettings { $0.longBreakMinutes = val } }
                ), in: 1...90)
            }
            .font(.system(size: 12))

            HStack(spacing: 20) {
                Toggle("Play Pomodoro sounds", isOn: Binding(
                    get: { appState.settings.pomodoro.soundEnabled },
                    set: { val in appState.updatePomodoroSettings { $0.soundEnabled = val } }
                ))

                Toggle("Show circular progress", isOn: Binding(
                    get: { appState.settings.pomodoro.showCircularProgress },
                    set: { val in appState.updatePomodoroSettings { $0.showCircularProgress = val } }
                ))

                Toggle("Completion notifications", isOn: Binding(
                    get: { appState.settings.pomodoro.notificationsEnabled },
                    set: { val in appState.updatePomodoroSettings { $0.notificationsEnabled = val } }
                ))
            }
            .font(.system(size: 12))
        }
    }
}
