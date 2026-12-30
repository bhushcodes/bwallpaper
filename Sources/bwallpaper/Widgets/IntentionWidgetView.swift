import SwiftUI
import bwallpaperCore

public struct IntentionWidgetView: View {
    @ObservedObject var appState: AppState
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    @StateObject private var isEditing = ViewState<Bool>(false)
    @StateObject private var draft = ViewState<String>("")

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Focus Intention",
            isResizable: true,
            minSize: CGSize(width: 210, height: 84),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let fontSize = min(max(min(geo.size.width * 0.065, geo.size.height * 0.34), 13), 24)

                VStack(spacing: 6) {
                    if isEditing.value {
                        TextField("Today's one priority...", text: $draft.value)
                            .textFieldStyle(.plain)
                            .font(.system(size: fontSize, weight: .medium))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .onSubmit {
                                appState.settings.dailyIntention = draft.value.trimmingCharacters(in: .whitespacesAndNewlines)
                                appState.saveAllSettings()
                                isEditing.value = false
                            }
                    } else {
                        Text(appState.settings.dailyIntention.isEmpty ? "Click to set today's intention" : appState.settings.dailyIntention)
                            .font(.system(size: fontSize, weight: .medium))
                            .foregroundStyle(appState.settings.dailyIntention.isEmpty ? .white.opacity(0.45) : .white.opacity(0.95))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                draft.value = appState.settings.dailyIntention
                                isEditing.value = true
                            }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        }
    }
}
