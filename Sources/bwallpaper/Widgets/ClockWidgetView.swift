import SwiftUI
import bwallpaperCore

public struct ClockWidgetView: View {
    let config: WidgetConfig
    let onDragEnded: (CGPoint, UInt32?) -> Void
    let onResizeEnded: (CGSize, CGPoint, UInt32?) -> Void

    public var body: some View {
        WidgetContainer(
            config: config,
            title: "Clock",
            isResizable: true,
            minSize: CGSize(width: 170, height: 84),
            onDragEnded: onDragEnded,
            onResizeEnded: onResizeEnded
        ) {
            GeometryReader { geo in
                let timeFontSize = min(max(min(geo.size.width * 0.21, geo.size.height * 0.56), 22), 72)
                let dateFontSize = min(max(timeFontSize * 0.32, 10), 18)

                TimelineView(.periodic(from: .now, by: 1.0)) { context in
                    VStack(alignment: .center, spacing: 3) {
                        Text(context.date, format: .dateTime.hour().minute())
                            .font(.system(size: timeFontSize, weight: .light, design: .monospaced))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)

                        Text(context.date, format: .dateTime.weekday(.abbreviated).month(.abbreviated).day())
                            .font(.system(size: dateFontSize, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
                }
            }
        }
    }
}
