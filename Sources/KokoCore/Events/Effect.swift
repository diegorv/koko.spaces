import CoreGraphics

/// An instruction the core returns for the Engine to carry out. Each window
/// effect names the window key and the live binding to act on. In one batch
/// every restore comes first, then every park, then the focus or koko's
/// activation. An announcement stands alone, except that an observation's
/// batch can end with the report of zoned windows that do not fit their
/// zone, the saved arrangement's line and the change of the active profile,
/// joined into one text, and `applyArrangement`'s with the saved workspaces
/// it skipped; the Engine shows an announcement at once wherever it sits.
package enum Effect: Equatable, Sendable {
    /// Bring the window back on screen at `frame`.
    case restore(window: WindowKey, binding: LiveBinding, frame: Frame)
    /// Move the window's top-left corner to `position`, the park point, without touching its size (ADR-0003).
    case park(window: WindowKey, binding: LiveBinding, position: CGPoint)
    /// Raise the window and activate its app.
    case focus(window: WindowKey, binding: LiveBinding)
    /// Give the keyboard to koko, which shows no window, so no window holds
    /// the keyboard and none comes forward. macOS may refuse the activation
    /// (cooperative activation) without telling: the keyboard then stays
    /// where it was, which is accepted.
    case activateKoko
    /// Show `text` on the HUD.
    case announce(String)
}
