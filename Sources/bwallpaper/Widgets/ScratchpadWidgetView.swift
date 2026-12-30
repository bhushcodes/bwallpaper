import SwiftUI
import bwallpaperCore

public struct ScratchpadWidgetView: View {
    @ObservedObject var appState: AppState
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Scratchpad",
            isResizable: true,
            minSize: CGSize(width: 200, height: 140),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            VStack(spacing: 6) {
                TextEditor(text: Binding(
                    get: { appState.settings.scratchpadText },
                    set: { newValue in
                        appState.settings.scratchpadText = newValue
                        appState.saveAllSettings()
                    }
                ))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.92))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                if !appState.settings.scratchpadText.isEmpty {
                    HStack {
                        Text("\(appState.settings.scratchpadText.count) chars")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.45))
                        Spacer()
                        Button("Clear") {
                            appState.settings.scratchpadText = ""
                            appState.saveAllSettings()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }
}
