import SwiftUI
import AppKit
import UniformTypeIdentifiers
import bwallpaperCore

public struct WallpaperSectionView: View {
    @ObservedObject var manager: WallpaperManager

    private let columns = [
        GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 12)
    ]

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                headerActions

                if let error = manager.lastError {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                previewAndLibrary
                Divider()
                displayControls
                Divider()
                rotationAndLiveControls
            }
            .padding(20)
        }
    }

    private var headerActions: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Wallpaper")
                    .font(.system(size: 18, weight: .semibold))
                Text("Static 4K images and hardware-decoded live loops.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Import File...") {
                importWallpaperFile()
            }
            Button("Select Folder...") {
                selectWallpaperFolder()
            }
            if manager.settings.wallpapers.count > 1 {
                Button("Next") {
                    manager.rotateNext()
                }
            }
        }
    }

    private var previewAndLibrary: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(manager.settings.wallpapers) { item in
                WallpaperThumbnailCard(
                    item: item,
                    isSelected: manager.currentWallpaper?.id == item.id,
                    onSelect: { manager.selectWallpaper(item) },
                    onRemove: item.mediaType == .builtIn ? nil : { manager.removeWallpaper(item) }
                )
            }
        }
    }

    private var displayControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Display & Readability")
                .font(.system(size: 13, weight: .semibold))

            Picker("Scaling", selection: Binding(
                get: { manager.settings.scalingMode },
                set: { mode in manager.updateSettings { $0.scalingMode = mode } }
            )) {
                ForEach(WallpaperScalingMode.allCases, id: \.self) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)

            HStack {
                Text("Brightness")
                    .font(.system(size: 12))
                    .frame(width: 90, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { manager.settings.brightness },
                        set: { val in manager.updateSettings { $0.brightness = val } }
                    ),
                    in: 0.2...1.0
                )
                Text("\(Int(manager.settings.brightness * 100))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }

            HStack {
                Text("Dark Overlay")
                    .font(.system(size: 12))
                    .frame(width: 90, alignment: .leading)
                Slider(
                    value: Binding(
                        get: { manager.settings.darkOverlay },
                        set: { val in manager.updateSettings { $0.darkOverlay = val } }
                    ),
                    in: 0.0...0.85
                )
                Text("\(Int(manager.settings.darkOverlay * 100))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 40, alignment: .trailing)
            }
        }
    }

    private var rotationAndLiveControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rotation & Live Playback")
                .font(.system(size: 13, weight: .semibold))

            Toggle("Automatically rotate wallpapers", isOn: Binding(
                get: { manager.settings.autoRotateEnabled },
                set: { val in manager.updateSettings { $0.autoRotateEnabled = val } }
            ))

            if manager.settings.autoRotateEnabled {
                HStack(spacing: 16) {
                    Picker("Order", selection: Binding(
                        get: { manager.settings.rotationMode },
                        set: { val in manager.updateSettings { $0.rotationMode = val } }
                    )) {
                        ForEach(WallpaperRotationMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .frame(maxWidth: 200)

                    Picker("Interval", selection: Binding(
                        get: { Int(manager.settings.rotationIntervalSeconds) },
                        set: { val in manager.updateSettings { $0.rotationIntervalSeconds = TimeInterval(val) } }
                    )) {
                        Text("1 min").tag(60)
                        Text("5 min").tag(300)
                        Text("15 min").tag(900)
                        Text("30 min").tag(1800)
                        Text("1 hour").tag(3600)
                    }
                    .frame(maxWidth: 180)
                }
            }

            if manager.currentWallpaper?.mediaType == .liveVideo {
                HStack(spacing: 12) {
                    Toggle("Play live wallpaper", isOn: Binding(
                        get: { manager.settings.liveWallpaperPlaybackEnabled },
                        set: { val in manager.updateSettings { $0.liveWallpaperPlaybackEnabled = val } }
                    ))

                    Button("Stop Video") {
                        manager.updateSettings { $0.liveWallpaperPlaybackEnabled = false }
                    }
                }
            }

            Toggle("Pause live video when desktop is occluded", isOn: Binding(
                get: { manager.settings.pauseLiveWallpaperWhenOccluded },
                set: { val in manager.updateSettings { $0.pauseLiveWallpaperWhenOccluded = val } }
            ))

            Toggle("Pause live video in Low Power Mode", isOn: Binding(
                get: { manager.settings.pauseLiveWallpaperOnLowPower },
                set: { val in manager.updateSettings { $0.pauseLiveWallpaperOnLowPower = val } }
            ))
        }
    }

    private func importWallpaperFile() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [
            .jpeg, .png, .heic, .webP, .mpeg4Movie, .quickTimeMovie
        ]
        if panel.runModal() == .OK {
            for url in panel.urls {
                manager.importWallpaper(from: url)
            }
        }
    }

    private func selectWallpaperFolder() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            manager.loadFolder(url)
        }
    }
}

private struct WallpaperThumbnailCard: View {
    let item: WallpaperItem
    let isSelected: Bool
    let onSelect: () -> Void
    let onRemove: (() -> Void)?

    @StateObject private var thumbnail = ViewState<NSImage?>(nil)

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let img = thumbnail.value {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(16/9, contentMode: .fill)
                    } else {
                        Rectangle()
                            .fill(Color.primary.opacity(0.07))
                            .aspectRatio(16/9, contentMode: .fit)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(isSelected ? Color.primary : Color.primary.opacity(0.15), lineWidth: isSelected ? 2 : 1)
                )

                HStack(spacing: 4) {
                    if item.mediaType == .liveVideo {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                            .padding(4)
                    }
                    if let onRemove {
                        Button(action: onRemove) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .padding(4)
                    }
                }
            }

            Text(item.name)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .task(id: item.id) {
            thumbnail.value = await WallpaperThumbnailCache.shared.thumbnail(for: item, maxPixelSize: 320)
        }
    }
}
