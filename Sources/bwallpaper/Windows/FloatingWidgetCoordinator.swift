import Foundation
import AppKit
import SwiftUI
import bwallpaperCore

@MainActor
public final class FloatingWidgetCoordinator {
    private var panels: [WidgetKind: NSPanel] = [:]
    private let onConfigChanged: (WidgetConfig) -> Void

    public init(onConfigChanged: @escaping (WidgetConfig) -> Void) {
        self.onConfigChanged = onConfigChanged
    }

    public func syncWidgets(configs: [WidgetConfig], makeView: (WidgetConfig) -> AnyView) {
        for config in configs {
            if !config.isVisible {
                if let panel = panels.removeValue(forKey: config.kind) {
                    panel.close()
                }
                continue
            }

            let targetFrame = clampedFrame(for: config)
            if let existing = panels[config.kind] {
                existing.level = windowLevel(for: config)
                existing.ignoresMouseEvents = config.clickThrough
                existing.alphaValue = config.opacity
                if existing.frame.size != targetFrame.size {
                    existing.setFrame(targetFrame, display: true)
                }
                if let hosting = existing.contentView as? NSHostingView<AnyView> {
                    hosting.rootView = makeView(config)
                }
            } else {
                let panel = createPanel(for: config, frame: targetFrame, rootView: makeView(config))
                panels[config.kind] = panel
                panel.orderFront(nil)
            }
        }
    }

    public func moveWidget(_ kind: WidgetKind, deltaX: CGFloat, deltaY: CGFloat, commit: Bool, currentConfig: WidgetConfig) {
        guard let panel = panels[kind] else { return }
        var frame = panel.frame
        frame.origin.x += deltaX
        frame.origin.y -= deltaY // SwiftUI DragGesture y is top-down; AppKit y is bottom-up

        let screen = screenFor(rect: frame) ?? NSScreen.main
        if let screen {
            frame = WidgetPositionHelper.clampedFrame(
                x: frame.origin.x,
                y: frame.origin.y,
                width: frame.width,
                height: frame.height,
                within: screen.visibleFrame
            )
        }
        panel.setFrameOrigin(frame.origin)

        if commit {
            var updated = currentConfig
            updated.x = frame.origin.x
            updated.y = frame.origin.y
            updated.displayID = screen?.displayID
            onConfigChanged(updated)
        }
    }

    public func resizeWidget(_ kind: WidgetKind, width: CGFloat, height: CGFloat, currentConfig: WidgetConfig) {
        guard let panel = panels[kind] else { return }
        var frame = panel.frame
        let oldTop = frame.maxY
        let newW = max(180, min(width, 520))
        let newH = max(80, min(height, 600))
        frame.size = NSSize(width: newW, height: newH)
        frame.origin.y = oldTop - newH

        if let screen = screenFor(rect: frame) ?? NSScreen.main {
            frame = WidgetPositionHelper.clampedFrame(
                x: frame.origin.x,
                y: frame.origin.y,
                width: frame.width,
                height: frame.height,
                within: screen.visibleFrame
            )
        }
        panel.setFrame(frame, display: true)

        var updated = currentConfig
        updated.x = frame.origin.x
        updated.y = frame.origin.y
        updated.width = frame.width
        updated.height = frame.height
        onConfigChanged(updated)
    }

    public func reclampWidgetsToScreens(configs: [WidgetConfig]) {
        for config in configs {
            guard let panel = panels[config.kind] else { continue }
            let clamped = clampedFrame(for: config)
            panel.setFrame(clamped, display: true)
            if clamped.origin.x != config.x || clamped.origin.y != config.y {
                var updated = config
                updated.x = clamped.origin.x
                updated.y = clamped.origin.y
                onConfigChanged(updated)
            }
        }
    }

    public func closeAll() {
        for (_, panel) in panels {
            panel.close()
        }
        panels.removeAll()
    }

    private func createPanel(for config: WidgetConfig, frame: NSRect, rootView: AnyView) -> NSPanel {
        let panel = InteractiveWidgetPanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isFloatingPanel = config.alwaysOnTop
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.acceptsMouseMovedEvents = true
        panel.level = windowLevel(for: config)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.ignoresMouseEvents = config.clickThrough
        panel.alphaValue = config.opacity
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: frame.size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        return panel
    }

    private func windowLevel(for config: WidgetConfig) -> NSWindow.Level {
        if config.alwaysOnTop {
            return .floating
        }
        return NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    private func clampedFrame(for config: WidgetConfig) -> NSRect {
        let targetScreen = NSScreen.screens.first(where: { $0.displayID == config.displayID })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen = targetScreen else {
            return NSRect(x: config.x, y: config.y, width: config.width, height: config.height)
        }
        return WidgetPositionHelper.clampedFrame(
            x: config.x,
            y: config.y,
            width: config.width,
            height: config.height,
            within: screen.visibleFrame
        )
    }

    private func screenFor(rect: NSRect) -> NSScreen? {
        NSScreen.screens.first { $0.frame.intersects(rect) }
    }
}

private final class InteractiveWidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private extension NSScreen {
    var displayID: UInt32? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32
    }
}
