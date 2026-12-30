import SwiftUI
import bwallpaperCore

public struct BreathingWidgetView: View {
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    private struct BreathingState {
        var isActive: Bool = false
        var startDate: Date?
    }

    @StateObject private var state = ViewState(BreathingState())

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Breathing Pacer",
            isResizable: true,
            minSize: CGSize(width: 190, height: 165),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let maxCircle = min(max(min(geo.size.width * 0.45, geo.size.height * 0.48), 54), 140)

                VStack(spacing: 10) {
                    Spacer(minLength: 0)

                    if state.value.isActive, let start = state.value.startDate {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                            let elapsed = context.date.timeIntervalSince(start)
                            let cycleDuration = 16.0 // 4s inhale, 4s hold, 4s exhale, 4s hold
                            let phaseTime = elapsed.truncatingRemainder(dividingBy: cycleDuration)
                            let (label, scale): (String, CGFloat) = {
                                if phaseTime < 4 {
                                    return ("Inhale", 0.55 + 0.45 * CGFloat(phaseTime / 4.0))
                                } else if phaseTime < 8 {
                                    return ("Hold", 1.0)
                                } else if phaseTime < 12 {
                                    return ("Exhale", 1.0 - 0.45 * CGFloat((phaseTime - 8.0) / 4.0))
                                } else {
                                    return ("Hold", 0.55)
                                }
                            }()

                            ZStack {
                                Circle()
                                    .stroke(Color.white.opacity(0.15), lineWidth: 2)
                                    .frame(width: maxCircle, height: maxCircle)
                                Circle()
                                    .fill(Color.white.opacity(0.22))
                                    .frame(width: maxCircle * scale, height: maxCircle * scale)
                                Text(label)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white)
                            }
                        }
                    } else {
                        ZStack {
                            Circle()
                                .stroke(Color.white.opacity(0.18), lineWidth: 2)
                                .frame(width: maxCircle, height: maxCircle)
                            Text("4·4·4·4")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }

                    Spacer(minLength: 0)

                    Button(state.value.isActive ? "Stop" : "Start Break") {
                        if state.value.isActive {
                            state.value.isActive = false
                            state.value.startDate = nil
                        } else {
                            state.value.startDate = Date()
                            state.value.isActive = true
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(state.value.isActive ? .white : .black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(state.value.isActive ? Color.white.opacity(0.16) : Color.white)
                    .clipShape(Capsule())
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        }
    }
}
