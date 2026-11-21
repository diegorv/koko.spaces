import CoreGraphics

/// An instruction the core returns for the Engine to carry out. Each window
/// effect names the window key and the live binding to act on. In one batch
/// every restore comes first, then every park, then the focus or the app
/// activation. An announcement stands alone.
package enum Effect: Equatable, Sendable {
    /// Bring the window back on screen at `frame`.
    case restore(window: WindowKey, binding: LiveBinding, frame: Frame)
    /// Move the window's top-left corner to `position`, the park point, without touching its size (ADR-0003).
    case park(window: WindowKey, binding: LiveBinding, position: CGPoint)
    /// Raise the window and activate its app.
    case focus(window: WindowKey, binding: LiveBinding)
    /// Activate the running app with this bundle id, naming no window.
    case activateApp(BundleID)
    /// Show `text` on the HUD.
    case announce(String)
}
