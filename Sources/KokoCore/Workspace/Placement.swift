/// Where a member goes when its workspace is shown.
package enum Placement: Codable, Equatable, Sendable {
    case zone(id: ZoneID, display: DisplayID)
    case free(frame: Frame, display: DisplayID)
}
