/// Where a member goes when its workspace is shown.
package enum Placement: Codable, Equatable, Sendable {
    /// `display` is where the zone was set, or the main display when a
    /// display change carries the zone into a configuration without that
    /// one. A zone resolves on whichever display shows its workspace, so
    /// `display` is not where the window goes.
    case zone(id: ZoneID, display: DisplayID)
    case free(frame: Frame, display: DisplayID)
}
