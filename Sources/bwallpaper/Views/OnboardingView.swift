import SwiftUI
import bwallpaperCore

public struct OnboardingView: View {
    @ObservedObject var appState: AppState

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text("bwallpaper")
                    .font(.system(size: 26, weight: .semibold))
                Text("A minimal, distraction-free focus environment for your Mac desktop.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("1. Choose a starting wallpaper")
                    .font(.system(size: 13, weight: .semibold))

                HStack(spacing: 10) {
                    ForEach(appState.wallpaperManager.settings.wallpapers.prefix(4)) { item in
                        let isSelected = appState.wallpaperManager.currentWallpaper?.id == item.id
                        Button(action: { appState.wallpaperManager.selectWallpaper(item) }) {
                            VStack(spacing: 6) {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.primary.opacity(isSelected ? 0.22 : 0.08))
                                    .frame(height: 54)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .strokeBorder(isSelected ? Color.primary : Color.primary.opacity(0.15), lineWidth: isSelected ? 2 : 1)
                                    )
                                Text(item.name)
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("2. Desktop widgets")
                    .font(.system(size: 13, weight: .semibold))

                HStack(spacing: 16) {
                    ForEach(appState.settings.widgets) { config in
                        Toggle(config.kind.displayName, isOn: Binding(
                            get: { config.isVisible },
                            set: { val in
                                if let idx = appState.settings.widgets.firstIndex(where: { $0.kind == config.kind }) {
                                    appState.settings.widgets[idx].isVisible = val
                                }
                            }
                        ))
                        .font(.system(size: 12))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("3. Permissions")
                    .font(.system(size: 13, weight: .semibold))
                Text("bwallpaper works without special permissions. Notifications and Screen Time are only requested if you enable them in Focus settings.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack {
                Spacer()
                Button("Open Focus Environment") {
                    appState.completeOnboarding()
                }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
            }
        }
        .padding(28)
        .frame(width: 600, height: 420)
    }
}
