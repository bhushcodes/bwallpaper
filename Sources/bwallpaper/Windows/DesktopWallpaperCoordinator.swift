import Foundation
import AppKit
import AVFoundation
import QuartzCore
import bwallpaperCore

@MainActor
public final class DesktopWallpaperCoordinator {
    @MainActor
    private final class ScreenWallpaperWindow {
        let screen: NSScreen
        let window: NSWindow
        let rootLayer: CALayer
        let imageLayer: CALayer
        var playerLayer: AVPlayerLayer?
        var player: AVQueuePlayer?
        var looper: AVPlayerLooper?
        let brightnessLayer: CALayer
        let overlayLayer: CALayer
        var occlusionObserver: NSObjectProtocol?

        init(screen: NSScreen) {
            self.screen = screen
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.isOpaque = true
            window.backgroundColor = .black
            window.hasShadow = false
            window.isReleasedWhenClosed = false

            let contentView = NSView(frame: NSRect(origin: .zero, size: screen.frame.size))
            contentView.wantsLayer = true
            let root = CALayer()
            root.frame = contentView.bounds
            root.backgroundColor = NSColor.black.cgColor
            contentView.layer = root

            let imgLayer = CALayer()
            imgLayer.frame = root.bounds
            imgLayer.masksToBounds = true
            imgLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            root.addSublayer(imgLayer)

            let brightLayer = CALayer()
            brightLayer.frame = root.bounds
            brightLayer.backgroundColor = NSColor.black.cgColor
            brightLayer.opacity = 0
            brightLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            root.addSublayer(brightLayer)

            let darkLayer = CALayer()
            darkLayer.frame = root.bounds
            darkLayer.backgroundColor = NSColor.black.cgColor
            darkLayer.opacity = 0.2
            darkLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            root.addSublayer(darkLayer)

            window.contentView = contentView
            window.orderBack(nil)

            self.window = window
            self.rootLayer = root
            self.imageLayer = imgLayer
            self.brightnessLayer = brightLayer
            self.overlayLayer = darkLayer
        }

        func teardownVideo() {
            player?.pause()
            looper?.disableLooping()
            player?.removeAllItems()
            playerLayer?.removeFromSuperlayer()
            playerLayer = nil
            looper = nil
            player = nil
        }

        func close() {
            if let occlusionObserver {
                NotificationCenter.default.removeObserver(occlusionObserver)
                self.occlusionObserver = nil
            }
            teardownVideo()
            imageLayer.contents = nil
            window.close()
        }
    }

    private var screenWindows: [ScreenWallpaperWindow] = []
    private var currentSettings: WallpaperSettings
    private var currentItem: WallpaperItem?
    private var isSystemAsleep: Bool = false
    private var powerObserver: NSObjectProtocol?

    public init(settings: WallpaperSettings, item: WallpaperItem?) {
        self.currentSettings = settings
        self.currentItem = item
        self.powerObserver = NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateVideoPlaybackState()
            }
        }
        rebuildWindows()
    }

    deinit {
        if let powerObserver {
            NotificationCenter.default.removeObserver(powerObserver)
        }
    }

    public func apply(settings: WallpaperSettings, item: WallpaperItem?) {
        let itemChanged = currentItem?.id != item?.id || currentItem?.filePath != item?.filePath
        self.currentSettings = settings
        self.currentItem = item

        if screenWindows.count != NSScreen.screens.count {
            rebuildWindows()
            return
        }

        for sw in screenWindows {
            if itemChanged {
                configureMedia(for: sw, item: item)
            }
            applyVisualAdjustments(for: sw)
        }
        evaluateVideoPlaybackState()
    }

    public func rebuildWindows() {
        for sw in screenWindows {
            sw.close()
        }
        screenWindows.removeAll()

        for screen in NSScreen.screens {
            let sw = ScreenWallpaperWindow(screen: screen)
            sw.occlusionObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: sw.window,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.evaluateVideoPlaybackState()
                }
            }
            configureMedia(for: sw, item: currentItem)
            applyVisualAdjustments(for: sw)
            screenWindows.append(sw)
        }
        evaluateVideoPlaybackState()
    }

    public func handleSleep() {
        isSystemAsleep = true
        evaluateVideoPlaybackState()
    }

    public func handleWake() {
        isSystemAsleep = false
        evaluateVideoPlaybackState()
    }

    private func configureMedia(for sw: ScreenWallpaperWindow, item: WallpaperItem?) {
        sw.teardownVideo()
        sw.imageLayer.contents = nil

        guard let item else { return }

        switch item.mediaType {
        case .builtIn:
            let size = CGSize(
                width: sw.screen.frame.width * sw.screen.backingScaleFactor,
                height: sw.screen.frame.height * sw.screen.backingScaleFactor
            )
            let image = BuiltInWallpaperRenderer.render(style: item.builtInStyle ?? .obsidianDusk, size: size)
            sw.imageLayer.contents = image.cgImage(forProposedRect: nil, context: nil, hints: nil)

        case .staticImage:
            guard let path = item.filePath, FileManager.default.fileExists(atPath: path) else { return }
            let url = URL(fileURLWithPath: path)
            let maxPx = Int(max(sw.screen.frame.width, sw.screen.frame.height) * sw.screen.backingScaleFactor)
            if let image = WallpaperThumbnailCache.downsampledImage(at: url, maxPixelSize: max(maxPx, 1920)) {
                sw.imageLayer.contents = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
            }

        case .liveVideo:
            guard let path = item.filePath, FileManager.default.fileExists(atPath: path) else { return }
            let url = URL(fileURLWithPath: path)
            let asset = AVURLAsset(url: url)
            let templateItem = AVPlayerItem(asset: asset)
            let queuePlayer = AVQueuePlayer()
            queuePlayer.isMuted = true
            queuePlayer.preventsDisplaySleepDuringVideoPlayback = false
            queuePlayer.actionAtItemEnd = .none

            let looper = AVPlayerLooper(player: queuePlayer, templateItem: templateItem)
            let playerLayer = AVPlayerLayer(player: queuePlayer)
            playerLayer.frame = sw.rootLayer.bounds
            playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            playerLayer.masksToBounds = true

            sw.rootLayer.insertSublayer(playerLayer, above: sw.imageLayer)
            sw.player = queuePlayer
            sw.looper = looper
            sw.playerLayer = playerLayer
        }
    }

    private func applyVisualAdjustments(for sw: ScreenWallpaperWindow) {
        let gravity: CALayerContentsGravity
        let videoGravity: AVLayerVideoGravity
        switch currentSettings.scalingMode {
        case .fill, .crop:
            gravity = .resizeAspectFill
            videoGravity = .resizeAspectFill
        case .fit:
            gravity = .resizeAspect
            videoGravity = .resizeAspect
        }
        sw.imageLayer.contentsGravity = gravity
        sw.playerLayer?.videoGravity = videoGravity

        // Brightness 1.0 -> 0 dimming; 0.2 -> 0.8 dimming
        let dimming = Float(max(0, min(0.8, 1.0 - currentSettings.brightness)))
        sw.brightnessLayer.opacity = dimming
        sw.overlayLayer.opacity = Float(max(0, min(0.85, currentSettings.darkOverlay)))
    }

    private func evaluateVideoPlaybackState() {
        let lowPowerPaused = currentSettings.pauseLiveWallpaperOnLowPower && ProcessInfo.processInfo.isLowPowerModeEnabled
        for sw in screenWindows {
            guard let player = sw.player else { continue }
            let occluded = currentSettings.pauseLiveWallpaperWhenOccluded && !sw.window.occlusionState.contains(.visible)
            let shouldPlay = currentSettings.liveWallpaperPlaybackEnabled && !isSystemAsleep && !lowPowerPaused && !occluded

            if shouldPlay {
                if player.rate == 0 {
                    player.play()
                }
            } else {
                if player.rate != 0 {
                    player.pause()
                }
            }
        }
    }
}
