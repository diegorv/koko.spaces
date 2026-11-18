/// Where a member goes when its workspace is shown.
package enum Placement: Equatable, Sendable {
    case zone(id: ZoneID, display: DisplayID)
    case free(frame: Frame, display: DisplayID)
}
