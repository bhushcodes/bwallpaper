import SwiftUI
import AppKit
import bwallpaperCore

public struct WidgetContainer<Content: View>: View {
    let config: WidgetConfig
    let title: String
    let isResizable: Bool
    let minSize: CGSize
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: ((CGSize, CGPoint, UInt32?) -> Void)?
    @ViewBuilder let content: () -> Content

    public init(
        config: WidgetConfig,
        title: String,
        isResizable: Bool = true,
        minSize: CGSize = CGSize(width: 170, height: 84),
        onDragEnded: @escaping (CGPoint, UInt32?) -> Void,
        onResizeEnded: ((CGSize, CGPoint, UInt32?) -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.config = config
        self.title = title
        self.isResizable = isResizable
        self.minSize = minSize
        self.onDragEnded = onDragEnded
        self.onResizeEnded = onResizeEnded
        self.content = content
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(spacing: 0) {
                // Native AppKit drag bar: tracks mouse in global screen coordinates with zero SwiftUI jitter
                ZStack {
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.white.opacity(0.45))
                        Text(title.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(.white.opacity(0.55))
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 9)
                    .padding(.bottom, 6)

                    NativeWindowDragHandle(onDragEnded: onDragEnded)
                }
                .fixedSize(horizontal: false, vertical: true)

                content()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.18))
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.black.opacity(0.72))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            if isResizable, let onResizeEnded {
                ZStack {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.35))
                        .padding(7)
                    NativeWindowResizeHandle(minSize: minSize, onResizeEnded: onResizeEnded)
                        .frame(width: 22, height: 22)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct NativeWindowDragHandle: NSViewRepresentable {
    let onDragEnded: (CGPoint, UInt32?) -> Void

    func makeNSView(context: Context) -> DragHandleNSView {
        let view = DragHandleNSView()
        view.onDragEnded = onDragEnded
        return view
    }

    func updateNSView(_ nsView: DragHandleNSView, context: Context) {
        nsView.onDragEnded = onDragEnded
    }
}

private final class DragHandleNSView: NSView {
    var onDragEnded: ((CGPoint, UInt32?) -> Void)?

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        NSCursor.closedHand.push()
        defer { NSCursor.pop() }

        let startMouse = NSEvent.mouseLocation
        let startOrigin = window.frame.origin
        let size = window.frame.size

        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: .infinity, mode: .eventTracking) { trackedEvent, stop in
            switch trackedEvent?.type {
            case .leftMouseDragged:
                let currentMouse = NSEvent.mouseLocation
                let rawX = startOrigin.x + (currentMouse.x - startMouse.x)
                let rawY = startOrigin.y + (currentMouse.y - startMouse.y)

                let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(currentMouse) })
                    ?? window.screen
                    ?? NSScreen.main
                if let screen = targetScreen {
                    let clamped = WidgetPositionHelper.clampedFrame(
                        x: rawX,
                        y: rawY,
                        width: size.width,
                        height: size.height,
                        within: screen.visibleFrame
                    )
                    window.setFrameOrigin(clamped.origin)
                } else {
                    window.setFrameOrigin(NSPoint(x: rawX, y: rawY))
                }

            case .leftMouseUp:
                stop.pointee = true
                let displayID = (window.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32)
                self.onDragEnded?(window.frame.origin, displayID)

            default:
                break
            }
        }
    }
}

private struct NativeWindowResizeHandle: NSViewRepresentable {
    let minSize: CGSize
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    func makeNSView(context: Context) -> ResizeHandleNSView {
        let view = ResizeHandleNSView()
        view.minSize = minSize
        view.onResizeEnded = onResizeEnded
        return view
    }

    func updateNSView(_ nsView: ResizeHandleNSView, context: Context) {
        nsView.minSize = minSize
        nsView.onResizeEnded = onResizeEnded
    }
}

private final class ResizeHandleNSView: NSView {
    var minSize: CGSize = CGSize(width: 170, height: 84)
    var onResizeEnded: ((CGSize, CGPoint, UInt32?) -> Void)?

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let startMouse = NSEvent.mouseLocation
        let startFrame = window.frame
        let topY = startFrame.maxY

        window.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: .infinity, mode: .eventTracking) { trackedEvent, stop in
            switch trackedEvent?.type {
            case .leftMouseDragged:
                let currentMouse = NSEvent.mouseLocation
                let deltaW = currentMouse.x - startMouse.x
                let deltaH = startMouse.y - currentMouse.y
                let newW = max(self.minSize.width, min(startFrame.width + deltaW, 640))
                let newH = max(self.minSize.height, min(startFrame.height + deltaH, 680))
                let newFrame = NSRect(x: startFrame.minX, y: topY - newH, width: newW, height: newH)
                window.setFrame(newFrame, display: true)

            case .leftMouseUp:
                stop.pointee = true
                let finalFrame = window.frame
                let displayID = (window.screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32)
                self.onResizeEnded?(finalFrame.size, finalFrame.origin, displayID)

            default:
                break
            }
        }
    }
}
