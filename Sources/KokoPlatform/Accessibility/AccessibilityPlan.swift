// Frame-setting order and the animation toggle copied from AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko),
// Sources/AppBundle/tree/MacApp.swift (setFrame, disableAnimations); the focus order from its nativeFocus.
import CoreGraphics
import KokoCore

/// Each window effect as the ordered steps a worker carries out, pure so the
/// order is tested without Accessibility.
package enum AccessibilityPlan {
    /// Size, then position, then size again: a window that does not fit at its
    /// old position gets its size only once it has moved (AeroSpace issues 143
    /// and 335). The flag is off around the move and put back only when it was on.
    package static func restore(to frame: Frame, isEnhancedUserInterfaceOn: Bool) -> [AccessibilityStep] {
        let size = CGSize(width: frame.width, height: frame.height)
        let move: [AccessibilityStep] = [.setSize(size), .setPosition(CGPoint(x: frame.x, y: frame.y)), .setSize(size)]
        guard isEnhancedUserInterfaceOn else { return move }
        return [.setEnhancedUserInterface(false)] + move + [.setEnhancedUserInterface(true)]
    }

    /// Position only: a parked window keeps its size (ADR-0003).
    package static func park(at position: CGPoint) -> [AccessibilityStep] {
        [.setPosition(position)]
    }

    /// The window is raised first, so it is already on top when its app comes forward.
    package static let focus: [AccessibilityStep] = [.raise, .activateApp]
}
