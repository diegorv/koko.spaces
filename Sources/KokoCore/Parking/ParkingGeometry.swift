// Park-point offsets copied from AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko),
// Sources/AppBundle/tree/MacWindow.swift (hideInCorner).
import CoreGraphics

/// Pure parking math (ADR-0003): which corner of a display parked windows go
/// to, and where a parked window's top-left corner goes.
package enum ParkingGeometry {
    /// Zoom jumps away from a position one point inside the corner
    /// (AeroSpace issue 527), so it is parked on the corner itself.
    package static let zoom = BundleID(rawValue: "us.zoom.xos")

    /// The corner windows parked from `display` go to, given the frames of
    /// every connected display: the first of bottom-right, bottom-left,
    /// top-right and top-left that no other display reaches into, and
    /// bottom-right when every corner is reached.
    ///
    /// A parked window hangs beside the corner's side edge, so a corner is
    /// reached by any display with area beyond that edge: for a bottom
    /// corner at any height from the display's top down, because macOS can
    /// leave a bottom park tens of points higher than asked (hardening
    /// Issue 07); for a top corner only beside the display, so a window
    /// taller than the display below its visible frame's top still reaches
    /// a display below (ADR-0003).
    package static func corner(for display: Frame, among displays: [Frame]) -> ParkingCorner {
        let main = display.rect
        let others = displays.map(\.rect).filter { $0 != main }
        func isReached(_ corner: ParkingCorner) -> Bool {
            others.contains { other in
                let isBeyondSide =
                    switch corner {
                    case .bottomRight, .topRight: other.maxX > main.maxX
                    case .bottomLeft, .topLeft: other.minX < main.minX
                    }
                let isWithinHeight =
                    switch corner {
                    case .bottomRight, .bottomLeft: other.maxY > main.minY
                    case .topRight, .topLeft: other.maxY > main.minY && other.minY < main.maxY
                    }
                return isBeyondSide && isWithinHeight
            }
        }
        let order: [ParkingCorner] = [.bottomRight, .bottomLeft, .topRight, .topLeft]
        return order.first { !isReached($0) } ?? .bottomRight
    }

    /// The park point of a window `width` wide: its top-left corner when it
    /// hangs off `corner`'s side edge with a one-point sliver left inside
    /// (macOS refuses fully off-screen positions), its top at the bottom of
    /// the visible frame for a bottom corner and at its top for a top corner.
    /// `app`'s windows get no sliver when it is Zoom.
    ///
    /// The side edge is the visible frame's for a bottom corner, as in
    /// AeroSpace, and the display frame's for a top corner: the visible
    /// frame leaves out a Dock on that side, and a window running down the
    /// display's full height from there would show a Dock-wide band.
    package static func parkPoint(
        in visibleFrame: Frame, of displayFrame: Frame, corner: ParkingCorner, app: BundleID, width: Double
    ) -> CGPoint {
        let offset: Double = app == zoom ? 0 : 1
        let visible = visibleFrame.rect
        let display = displayFrame.rect
        let x =
            switch corner {
            case .bottomRight: visible.maxX - offset
            case .topRight: display.maxX - offset
            case .bottomLeft: visible.minX + offset - width
            case .topLeft: display.minX + offset - width
            }
        let y =
            switch corner {
            case .bottomRight, .bottomLeft: visible.maxY - offset
            case .topRight, .topLeft: visible.minY
            }
        return CGPoint(x: x, y: y)
    }
}
