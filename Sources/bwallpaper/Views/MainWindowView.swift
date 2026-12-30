import SwiftUI
import bwallpaperCore

public enum MainSection: String, CaseIterable, Identifiable {
    case wallpaper = "Wallpaper"
    case widgets = "Widgets"
    case usage = "Usage"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .wallpaper: return "photo"
        case .widgets: return "square.grid.2x2"
        case .usage: return "clock.arrow.circlepath"
        }
    }
}

public struct MainWindowView: View {
    @ObservedObject var appState: AppState
    @StateObject private var selectedSection = ViewState<MainSection>(.wallpaper)

    public var body: some View {
        Group {
            if !appState.settings.hasCompletedOnboarding {
                OnboardingView(appState: appState)
            } else {
                VStack(spacing: 0) {
                    if let warning = appState.persistenceWarning {
                        HStack {
                            Image(systemName: "exclamationmark.triangle")
                            Text(warning)
                                .font(.system(size: 11))
                            Spacer()
                            Button("Dismiss") {
                                appState.persistenceWarning = nil
                            }
                            .font(.system(size: 11))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.08))
                    }

                    NavigationSplitView {
                        List(MainSection.allCases, selection: $selectedSection.value) { section in
                            Label(section.rawValue, systemImage: section.icon)
                                .tag(section)
                        }
                        .listStyle(.sidebar)
                        .navigationSplitViewColumnWidth(min: 150, ideal: 165, max: 190)
                    } detail: {
                        switch selectedSection.value {
                        case .wallpaper:
                            WallpaperSectionView(manager: appState.wallpaperManager)
                        case .widgets:
                            WidgetsSectionView(appState: appState)
                        case .usage:
                            UsageSectionView(
                                appState: appState,
                                tracker: appState.appUsage
                            )
                        }
                    }
                }
                .frame(minWidth: 720, minHeight: 500)
            }
        }
    }
}
