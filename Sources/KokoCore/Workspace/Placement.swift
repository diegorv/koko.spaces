/// Where a member goes when its workspace is shown.
package enum Placement: Codable, Equatable, Sendable {
    /// `display` is where the zone was set, and nothing keeps it current: a
    /// zone resolves on whichever display shows its workspace, so `display`
    /// is not where the window goes.
    case zone(id: ZoneID, display: DisplayID)
    case free(frame: Frame, display: DisplayID)
}
