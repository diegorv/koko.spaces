/// Where a window move or focus failed, and the error the app answered there.
/// An `AXError` code alone can mean several things (-25200, -25202), and most
/// failures happen in the reads before any step.
package struct AccessibilityFailure: Error, Equatable {
    package enum Point: Equatable, Sendable {
        /// The read of the app's enhanced-user-interface flag.
        case enhancedUserInterfaceRead
        /// The read of the app's window list.
        case windowLookup
        /// The app's window list was read and has no window with the id: the
        /// app may leave a window on another Space, or a background native
        /// tab, out of it, so this is not always a closed window.
        case notListed(windowCount: Int)
        /// The read of whether the window is in the Dock.
        case minimizedRead
        case step(AccessibilityStep)
    }

    package let point: Point
    package let error: AccessibilityError

    package init(point: Point, error: AccessibilityError) {
        self.point = point
        self.error = error
    }

    /// Carries out `steps` with `call`, in order.
    ///
    /// Every step runs even after one fails, so a flag turned off is always put
    /// back; the first failure is thrown after the last step, at its step.
    /// A failed enhanced-user-interface step is not one: the flag only makes
    /// the move animate, and the window moves either way. Chrome reads the
    /// flag as on but answers -25208 (not implemented) to setting it.
    package static func perform(
        _ steps: [AccessibilityStep], with call: (AccessibilityStep) throws(AccessibilityError) -> Void
    ) throws(AccessibilityFailure) {
        var firstFailure: AccessibilityFailure?
        for step in steps {
            do {
                try call(step)
            } catch {
                if case .setEnhancedUserInterface = step { continue }
                firstFailure = firstFailure ?? AccessibilityFailure(point: .step(step), error: error)
            }
        }
        if let firstFailure { throw firstFailure }
    }

    /// The value of `read`; its failure is thrown at `point`.
    package static func at<T>(_ point: Point, _ read: () throws(AccessibilityError) -> T) throws(AccessibilityFailure)
        -> T
    {
        do {
            return try read()
        } catch {
            throw AccessibilityFailure(point: point, error: error)
        }
    }
}

extension AccessibilityFailure.Point {
    /// The point as the `effect not carried out` line names it, after the effect.
    package var text: String {
        switch self {
        case .enhancedUserInterfaceRead: "at enhanced UI read"
        case .windowLookup: "at window lookup"
        case .notListed(let windowCount): "not listed by pid, \(windowCount) windows"
        case .minimizedRead: "at minimized read"
        case .step(let step): "at step \(step.name)"
        }
    }
}

extension AccessibilityStep {
    fileprivate var name: String {
        switch self {
        case .setEnhancedUserInterface(let isOn): "set enhanced UI \(isOn ? "on" : "off")"
        case .setSize: "set size"
        case .setPosition: "set position"
        case .raise: "raise"
        case .activateApp: "activate app"
        }
    }
}
