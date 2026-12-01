import ApplicationServices

/// The HUD texts of the Debug submenu's platform probes, which the platform
/// check reads off the screen.
package enum ProbeText {
    package static let mouseTapNotCreated = "Mouse tap not created"
    package static let noFrontWindow = "No tracked window in front"
    package static let windowListUnavailable = "Window list unavailable"

    /// A registered hotkey was pressed; `name` is its keys, as "⌃⌥⌘1".
    package static func pressed(_ name: String) -> String {
        "\(name) pressed"
    }

    /// Carbon refused to register the hotkey, with the `OSStatus` it returned.
    package static func notRegistered(_ name: String, status: Int32) -> String {
        "\(name) not registered (status \(status))"
    }

    package static func mouse(_ counts: MouseProbeCounts) -> String {
        "Mouse: \(counts.downs) downs, \(counts.drags) drags, \(counts.isShiftSeen ? "⇧ seen" : "⇧ not seen")"
    }

    package static func moved(windowID: UInt32) -> String {
        "Moved window \(windowID) by \(Int(DebugProbes.moveDistance)) pt and back"
    }

    /// A position write failed, with its `AXError` code.
    package static func moveFailed(_ error: AccessibilityError) -> String {
        let code =
            switch error {
            case .cannotComplete: AXError.cannotComplete.rawValue
            case .failed(let code): code
            }
        return "Move failed: AX error \(code)"
    }
}
