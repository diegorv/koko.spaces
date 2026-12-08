import CoreGraphics
import KokoCore

/// The seam through which the Engine reads observations and moves windows
/// (SW-15). The live implementation reads and writes Accessibility and reads
/// the CoreGraphics window list; a fake keeps an in-memory window table.
@MainActor
package protocol WindowSystem: AnyObject {
    /// Takes one observation of every window. The Engine passes in the
    /// displays and the observation time, and they come back in the
    /// observation unchanged, so the core reads no clock (SW-43). Nil when
    /// the CoreGraphics window list cannot be read: then no app is asked.
    func observe(displays: [Display], time: Duration) async -> Observation?

    /// The CoreGraphics id of every window, read without asking any app: the
    /// cheap check that tells whether a full observation is worth taking.
    /// Nil when the window list cannot be read.
    func windowIDs() async -> Set<UInt32>?

    /// The windows on screen, front to back, read from the CoreGraphics
    /// window list without asking any app, so a hung app costs nothing: the
    /// window a mouse-down grabs and its frames during a drag.
    func onScreenWindowList() async -> [WindowListEntry]

    /// The pid of the running app whose Dock item is at `point`, in the
    /// core's coordinate space, asked of the Dock alone through
    /// Accessibility; nil over anything else or when the read fails.
    func dockItemApp(at point: CGPoint) async -> Int32?

    /// Moves one window's top-left corner to `position`, in the core's
    /// coordinate space (SW-41), without touching its size. Throws an
    /// `AccessibilityFailure`: where it failed and the error the app answered with.
    func setPosition(of window: LiveBinding, to position: CGPoint) async throws

    /// Brings a window back on screen at `frame`, in the core's coordinate space.
    func restore(_ window: LiveBinding, to frame: Frame) async throws

    /// Moves a window's top-left corner to the park point `position`
    /// without touching its size (ADR-0003), then returns the top-left the
    /// window reports: macOS may have refused the y. Nil when that read fails.
    func park(_ window: LiveBinding, at position: CGPoint) async throws -> CGPoint?

    /// Raises a window and activates its app.
    func focus(_ window: LiveBinding) async throws

    /// Activates koko, which shows no window, so no window holds the
    /// keyboard. macOS may refuse it (cooperative activation) without a
    /// sign, so nothing is reported.
    func activateKoko() async

    /// Where the mouse pointer is, in the core's coordinate space (SW-41);
    /// nil when it cannot be read.
    func pointerLocation() -> CGPoint?

    /// Moves the mouse pointer to `point`, in the core's coordinate space,
    /// without posting a mouse event, so nothing reads it as a move or a
    /// drag.
    func warpPointer(to point: CGPoint)
}
