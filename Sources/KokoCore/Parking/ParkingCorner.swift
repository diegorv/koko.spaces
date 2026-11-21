/// The corner of a display that parked windows go to (ADR-0003). At a
/// right corner the window hangs right of the display's right edge, at a
/// left corner left of its left edge. At a bottom corner its top sits at
/// the bottom of the visible frame; at a top corner its top is the visible
/// frame's top, since a window cannot go above the menu bar.
package enum ParkingCorner: Equatable, Sendable {
    case bottomRight
    case bottomLeft
    case topRight
    case topLeft
}
