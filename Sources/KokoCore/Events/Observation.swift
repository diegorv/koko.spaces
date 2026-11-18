/// A snapshot of what macOS shows right now, taken by the platform and handed
/// to the core as part of an event.
package struct Observation: Equatable, Sendable {
    package var displays: [Display]

    package init(displays: [Display]) {
        self.displays = displays
    }
}
