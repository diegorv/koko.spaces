/// Every number that tunes the drag tracker, in one place.
package struct DragTuning: Equatable, Sendable {
    /// How far the window's origin must move, in points on either axis, for
    /// an armed drag to become a move (Plonk's threshold).
    package var moveThreshold: Double
    /// The largest change in width or height, in points, that still counts
    /// as the same size (Plonk's tolerance); beyond it an armed drag is a resize.
    package var sizeTolerance: Double
    /// How far inside another zone, in points, the cursor must be before the
    /// highlight moves there, so it does not flicker along a shared edge.
    package var highlightInset: Double
    /// How close a dropped divider must come to a half, third or quarter, as
    /// a fraction of the visible frame on the moved axis, to snap to it.
    package var magnetDistance: Double
    /// How far outside a window's bounds, in points, a mouse-down may still
    /// be resizing it: macOS gives every window a resize area a few points
    /// past its edges (`windowsNearCursor`).
    package var resizeMargin: Double

    package init(
        moveThreshold: Double, sizeTolerance: Double, highlightInset: Double, magnetDistance: Double = 0.02,
        resizeMargin: Double = 6
    ) {
        self.moveThreshold = moveThreshold
        self.sizeTolerance = sizeTolerance
        self.highlightInset = highlightInset
        self.magnetDistance = magnetDistance
        self.resizeMargin = resizeMargin
    }

    package static let standard = DragTuning(moveThreshold: 4, sizeTolerance: 2, highlightInset: 6)
}
