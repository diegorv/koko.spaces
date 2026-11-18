/// One window an app's Accessibility answer lists, before the eligibility rule
/// decides whether koko manages it.
package struct WindowCandidate: Equatable, Sendable {
    /// The AX role, `AXWindow` for a window.
    package var role: String?
    /// The AX subrole, `AXStandardWindow` for a standard window.
    package var subrole: String?
    /// The CoreGraphics window id; 0 when it could not be read (ADR-0004).
    package var windowID: UInt32
    /// The CoreGraphics window layer; normal windows are at 0.
    package var layer: Int
    package var frame: Frame
    package var isPositionSettable: Bool
    package var isMinimized: Bool
    package var isAppHidden: Bool
    /// In native fullscreen.
    package var isFullscreen: Bool
    package var title: String?

    package init(
        role: String?, subrole: String?, windowID: UInt32, layer: Int = 0, frame: Frame,
        isPositionSettable: Bool = true, isMinimized: Bool = false, isAppHidden: Bool = false,
        isFullscreen: Bool = false, title: String? = nil
    ) {
        self.role = role
        self.subrole = subrole
        self.windowID = windowID
        self.layer = layer
        self.frame = frame
        self.isPositionSettable = isPositionSettable
        self.isMinimized = isMinimized
        self.isAppHidden = isAppHidden
        self.isFullscreen = isFullscreen
        self.title = title
    }
}

extension WindowCandidate {
    /// Minimized, its app hidden, or in native fullscreen: switching neither parks nor restores it.
    package var isLeftAlone: Bool { isMinimized || isAppHidden || isFullscreen }
}
