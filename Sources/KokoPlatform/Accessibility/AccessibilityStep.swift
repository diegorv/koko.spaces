import CoreGraphics

/// One Accessibility call a worker makes for an effect.
package enum AccessibilityStep: Equatable, Sendable {
    /// Sets the app's enhanced-user-interface flag. While it is on, some apps
    /// animate or refuse frame changes (yabai, Rectangle).
    case setEnhancedUserInterface(Bool)
    case setSize(CGSize)
    /// Moves the window's top-left corner, in the core's coordinate space (SW-41).
    case setPosition(CGPoint)
    case raise
    case activateApp
}
