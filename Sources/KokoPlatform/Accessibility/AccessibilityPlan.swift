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
    ///
    /// When `current`, the window's frame now, is on another of `displays`
    /// than `frame`, the position comes first: macOS cuts a size set on the old
    /// display to that display's edges, and on the owner's Mac it went on
    /// cutting the size set right after the move there too (daily-workflow-gaps
    /// Issue 15). The second position and size cover a position macOS changes
    /// for the old size. Without `current`, or with either frame on no
    /// display, the order is size, position, size.
    package static func restore(
        to frame: Frame, from current: Frame? = nil, displays: [Frame] = [], isEnhancedUserInterfaceOn: Bool
    ) -> [AccessibilityStep] {
        let size = CGSize(width: frame.width, height: frame.height)
        let position = CGPoint(x: frame.x, y: frame.y)
        let source = current.flatMap { display(holding: $0, among: displays) }
        let target = display(holding: frame, among: displays)
        let move: [AccessibilityStep] =
            if let source, let target, source != target {
                [.setPosition(position), .setSize(size), .setPosition(position), .setSize(size)]
            } else {
                [.setSize(size), .setPosition(position), .setSize(size)]
            }
        guard isEnhancedUserInterfaceOn else { return move }
        return [.setEnhancedUserInterface(false)] + move + [.setEnhancedUserInterface(true)]
    }

    /// The display that holds the largest part of `frame`, as macOS picks a
    /// window's screen; nil when no display holds any of it.
    private static func display(holding frame: Frame, among displays: [Frame]) -> Frame? {
        let areas = displays.map { display in
            let overlap = display.rect.intersection(frame.rect)
            return (display, overlap.isNull ? 0 : overlap.width * overlap.height)
        }
        guard let best = areas.max(by: { $0.1 < $1.1 }), best.1 > 0 else { return nil }
        return best.0
    }

    /// Position only: a parked window keeps its size (ADR-0003). The flag is
    /// off around the move as in a restore, else an app such as Claude's
    /// Electron shell animates the window sliding into the corner.
    package static func park(at position: CGPoint, isEnhancedUserInterfaceOn: Bool) -> [AccessibilityStep] {
        let move: [AccessibilityStep] = [.setPosition(position)]
        guard isEnhancedUserInterfaceOn else { return move }
        return [.setEnhancedUserInterface(false)] + move + [.setEnhancedUserInterface(true)]
    }

    /// The window is raised first, so it is already on top when its app comes forward.
    /// A minimized window gets no step: a raise takes it out of the Dock, and a
    /// focus the core asked for before it saw the minimize would undo it.
    package static func focus(isMinimized: Bool) -> [AccessibilityStep] {
        isMinimized ? [] : [.raise, .activateApp]
    }
}
