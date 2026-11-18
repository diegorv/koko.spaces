import KokoCore

/// The window system of the running Mac. It reads no window yet: the
/// Accessibility and CoreGraphics scan comes with Issue 05, so until then every
/// observation lists no app and Workspace 1 starts empty.
@MainActor
package final class LiveWindowSystem: WindowSystem {
    package init() {}

    package func observe(displays: [Display], time: Duration) async -> Observation {
        Observation(displays: displays, time: time)
    }
}
