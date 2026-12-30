import SwiftUI
import bwallpaperCore

public struct PomodoroWidgetView: View {
    @ObservedObject var engine: PomodoroEngine
    let config: WidgetConfig
    let onUpdateSettings: ((inout PomodoroSettings) -> Void) -> Void
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    @StateObject private var showSettings = ViewState<Bool>(false)

    public var body: some View {
        WidgetContainer(
            config: config,
            title: engine.phase.displayName,
            isResizable: true,
            minSize: CGSize(width: 210, height: 180),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let ringSize = min(max(min(geo.size.width * 0.42, geo.size.height * 0.46), 58), 160)
                let timerFontSize = engine.settings.showCircularProgress
                    ? min(max(ringSize * 0.25, 16), 38)
                    : min(max(min(geo.size.width * 0.22, geo.size.height * 0.34), 24), 56)

                VStack(spacing: 10) {
                    // Phase selector + Sound + Settings gear
                    HStack(spacing: 4) {
                        ForEach(PomodoroPhase.allCases, id: \.self) { phase in
                            let isSelected = engine.phase == phase
                            Button(action: { engine.selectPhase(phase) }) {
                                Text(shortLabel(for: phase))
                                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? .black : .white.opacity(0.65))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(isSelected ? Color.white : Color.white.opacity(0.08))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer(minLength: 4)

                        Button(action: {
                            onUpdateSettings { $0.soundEnabled.toggle() }
                            if engine.settings.soundEnabled {
                                engine.toggleSound()
                                engine.toggleSound()
                            }
                        }) {
                            Image(systemName: engine.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(engine.settings.soundEnabled ? 0.85 : 0.4))
                                .frame(width: 22, height: 22)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(engine.settings.soundEnabled ? "Mute Sounds" : "Enable Sounds")

                        Button(action: { showSettings.value.toggle() }) {
                            Image(systemName: showSettings.value ? "xmark" : "gearshape")
                                .font(.system(size: 10))
                                .foregroundStyle(.white.opacity(showSettings.value ? 0.95 : 0.65))
                                .frame(width: 22, height: 22)
                                .background(Color.white.opacity(showSettings.value ? 0.2 : 0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Pomodoro Settings")
                    }

                    Spacer(minLength: 0)

                    if showSettings.value {
                        inlineSettingsView
                    } else {
                        ZStack {
                            if engine.settings.showCircularProgress {
                                Circle()
                                    .stroke(Color.white.opacity(0.12), lineWidth: max(2.5, ringSize * 0.04))
                                    .frame(width: ringSize, height: ringSize)
                                Circle()
                                    .trim(from: 0, to: engine.progress)
                                    .stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: max(2.5, ringSize * 0.04), lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: ringSize, height: ringSize)
                            }

                            Text(engine.formattedTime)
                                .font(.system(size: timerFontSize, weight: .light, design: .monospaced))
                                .foregroundStyle(.white)
                                .monospacedDigit()
                                .minimumScaleFactor(0.6)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 10) {
                        Spacer(minLength: 0)

                        Button(action: { engine.toggleStartPause() }) {
                            Image(systemName: engine.isRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.black)
                                .frame(width: 32, height: 26)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help(engine.isRunning ? "Pause" : "Start")

                        Button(action: { engine.reset() }) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 28, height: 26)
                                .background(Color.white.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Reset")

                        Button(action: { engine.skipToNextPhase() }) {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 28, height: 26)
                                .background(Color.white.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Next Phase")

                        Text("\(engine.completedFocusSessionsInCycle)/\(engine.settings.sessionsBeforeLongBreak)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.55))

                        Spacer(minLength: 0)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        }
    }

    private var inlineSettingsView: some View {
        VStack(spacing: 6) {
            durationRow("Focus", value: engine.settings.focusMinutes) { delta in
                onUpdateSettings { $0.focusMinutes = max(1, min($0.focusMinutes + delta, 180)) }
            }
            durationRow("Short", value: engine.settings.shortBreakMinutes) { delta in
                onUpdateSettings { $0.shortBreakMinutes = max(1, min($0.shortBreakMinutes + delta, 60)) }
            }
            durationRow("Long", value: engine.settings.longBreakMinutes) { delta in
                onUpdateSettings { $0.longBreakMinutes = max(1, min($0.longBreakMinutes + delta, 90)) }
            }
            HStack {
                Text("Ring")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                Button(engine.settings.showCircularProgress ? "On" : "Off") {
                    onUpdateSettings { $0.showCircularProgress.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(Color.white.opacity(0.14))
                .clipShape(Capsule())
            }
        }
        .padding(.horizontal, 6)
    }

    @ViewBuilder
    private func durationRow(_ label: String, value: Int, onDelta: @escaping (Int) -> Void) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Button("-") { onDelta(-1) }
                .buttonStyle(.plain)
                .frame(width: 20, height: 18)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
            Text("\(value)m")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white)
                .frame(width: 34, alignment: .center)
            Button("+") { onDelta(1) }
                .buttonStyle(.plain)
                .frame(width: 20, height: 18)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    private func shortLabel(for phase: PomodoroPhase) -> String {
        switch phase {
        case .focus: return "Focus"
        case .shortBreak: return "Short"
        case .longBreak: return "Long"
        }
    }
}
