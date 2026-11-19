import CoreGraphics

/// A rectangle in the core's one coordinate space (SW-41): global, origin at
/// the main display's top-left, y growing downward.
package struct Frame: Codable, Equatable, Sendable {
    package var x: Double
    package var y: Double
    package var width: Double
    package var height: Double

    package init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    package init(_ rect: CGRect) {
        self.init(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
    }

    package var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    package var center: CGPoint { CGPoint(x: x + width / 2, y: y + height / 2) }

    /// The frame with `inset` points taken off its top, the band the owner's
    /// status bar covers. A negative inset counts as 0, and an inset taller
    /// than the frame leaves a zero-height frame at its bottom.
    package func insetTop(by inset: Double) -> Frame {
        let top = min(max(inset, 0), height)
        return Frame(x: x, y: y + top, width: width, height: height - top)
    }
}
