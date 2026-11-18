/// Whether a tracked window is on screen. A parked window always knows where
/// it was (ADR-0003).
package enum Visibility: Codable, Equatable, Sendable {
    case shown(frame: Frame)
    case parked(lastShown: Frame)
}
