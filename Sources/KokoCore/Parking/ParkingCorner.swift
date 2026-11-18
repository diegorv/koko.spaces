/// The bottom corner of a display that parked windows go to (ADR-0003).
/// MVP 01 knows only the bottom-right one [OQ-1].
package enum ParkingCorner: Equatable, Sendable {
    case bottomRight
}
