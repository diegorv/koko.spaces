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

    package init(moveThreshold: Double, sizeTolerance: Double, highlightInset: Double) {
        self.moveThreshold = moveThreshold
        self.sizeTolerance = sizeTolerance
        self.highlightInset = highlightInset
    }

    package static let standard = DragTuning(moveThreshold: 4, sizeTolerance: 2, highlightInset: 6)
}
