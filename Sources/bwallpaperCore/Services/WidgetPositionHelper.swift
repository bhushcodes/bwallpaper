import Foundation
import CoreGraphics

public enum WidgetPositionHelper {
    /// Clamps a widget's origin and size so it remains visible within the target screen frame.
    public static func clampedFrame(
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        within screenFrame: CGRect,
        margin: Double = 12
    ) -> CGRect {
        let clampedW = min(max(width, 140), max(screenFrame.width - margin * 2, 140))
        let clampedH = min(max(height, 60), max(screenFrame.height - margin * 2, 60))

        let minX = screenFrame.minX + margin
        let maxX = max(minX, screenFrame.maxX - clampedW - margin)
        let minY = screenFrame.minY + margin
        let maxY = max(minY, screenFrame.maxY - clampedH - margin)

        let clampedX = min(max(x, minX), maxX)
        let clampedY = min(max(y, minY), maxY)

        return CGRect(x: clampedX, y: clampedY, width: clampedW, height: clampedH)
    }
}
