import SwiftUI
import AppKit
import bwallpaperCore

@main
struct bwallpaperApp: App {
    @StateObject private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    var body: some Scene {
        Window("bwallpaper", id: "main") {
            MainWindowView(appState: appState)
        }
        .defaultSize(width: 780, height: 540)

        MenuBarExtra("bwallpaper", systemImage: "circle.dotted") {
            Text("\(appState.pomodoro.phase.displayName): \(appState.pomodoro.formattedTime)")
            Button(appState.pomodoro.isRunning ? "Pause Pomodoro" : "Start Pomodoro") {
                appState.pomodoro.toggleStartPause()
            }
            Button("Reset Pomodoro") {
                appState.pomodoro.reset()
            }
            Divider()
            if appState.wallpaperManager.currentWallpaper?.mediaType == .liveVideo {
                Button(appState.wallpaperManager.settings.liveWallpaperPlaybackEnabled ? "Pause Live Wallpaper" : "Play Live Wallpaper") {
                    appState.wallpaperManager.updateSettings {
                        $0.liveWallpaperPlaybackEnabled.toggle()
                    }
                }
            }
            Button("Next Wallpaper") {
                appState.wallpaperManager.rotateNext()
            }
            Divider()
            Button("Open Settings...") {
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "main")
            }
            Button("Quit bwallpaper") {
                appState.saveAllSettings()
                NSApplication.shared.terminate(nil)
            }
        }
    }
}
