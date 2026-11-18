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
    /// every connected display.
    ///
    /// MVP 01 always answers bottom-right [OQ-1]. Known limitation: a display
    /// to the right of or below `display` can show parked windows. MVP 03
    /// replaces the body with AeroSpace's six-probe rule; callers stay as they are.
    package static func corner(for display: Frame, among displays: [Frame]) -> ParkingCorner {
        .bottomRight
    }

    /// The park point: one point inside `corner` of the visible frame, so a
    /// one-point sliver stays on screen (macOS refuses fully off-screen
    /// positions). `app`'s windows are parked on the corner itself when it is Zoom.
    package static func parkPoint(in visibleFrame: Frame, corner: ParkingCorner, app: BundleID) -> CGPoint {
        let offset: Double = app == zoom ? 0 : 1
        switch corner {
        case .bottomRight:
            return CGPoint(
                x: visibleFrame.x + visibleFrame.width - offset, y: visibleFrame.y + visibleFrame.height - offset)
        }
    }
}
