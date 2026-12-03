// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/WindowAccess.swift.
import AppKit
import ApplicationServices
import CKokoPrivate
import KokoCore

/// The Accessibility calls koko makes to read an app's windows and to move,
/// raise and focus one, and nothing else: no state, no policy. Each call is synchronous IPC into the app, so
/// they run only on that app's worker thread (SW-4, SW-5), and every element
/// carries the messaging timeout (SW-6).
enum AccessibilityElement {
    /// The window candidates of `app`, the app element of an app, and the
    /// listed windows left out.
    ///
    /// Throws when the app's window list cannot be read, or when any window
    /// attribute cannot complete, so a slow app is never read as one with fewer
    /// windows. A window CoreGraphics does not list (`layers`, keyed by window
    /// id) is closing and is left out, as is one without a readable frame.
    static func windowCandidates(
        ofApp app: AXUIElement, isAppHidden: Bool, layers: [UInt32: Int]
    ) throws -> (candidates: [WindowCandidate], dropped: DroppedWindows) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard error == .success else { throw AccessibilityError(error) }
        guard let windows = value as? [AXUIElement] else { throw AccessibilityError(.failure) }
        var dropped = DroppedWindows()
        let candidates = try windows.compactMap { window -> WindowCandidate? in
            AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
            let windowID = windowID(of: window)
            guard let layer = layers[windowID] else {
                dropped.unlisted += 1
                return nil
            }
            guard let frame = try frame(of: window) else {
                dropped.noFrame += 1
                return nil
            }
            return WindowCandidate(
                role: try string(window, kAXRoleAttribute), subrole: try string(window, kAXSubroleAttribute),
                windowID: windowID, layer: layer, frame: frame,
                isPositionSettable: try isSettable(window, kAXPositionAttribute),
                isMinimized: try bool(window, kAXMinimizedAttribute), isAppHidden: isAppHidden,
                isFullscreen: try bool(window, "AXFullScreen"), title: try string(window, kAXTitleAttribute))
        }
        return (candidates, dropped)
    }

    /// Carries out `steps`, in order, on the window of `app` (whose process is
    /// `pid`) with the CoreGraphics id `windowID`, and returns that window.
    /// Throws as `window(_:inApp:)`, before any step, and then as the other
    /// `perform`.
    @discardableResult
    static func perform(
        _ steps: [AccessibilityStep], onWindow windowID: UInt32, inApp app: AXUIElement, pid: Int32
    ) throws(AccessibilityFailure) -> AXUIElement {
        let window = try window(windowID, inApp: app)
        try perform(steps, onWindow: window, inApp: app, pid: pid)
        return window
    }

    /// The window of `app` with the CoreGraphics id `windowID`, carrying the
    /// messaging timeout. Throws the `AXError` of reading the app's windows at
    /// the window lookup, or `invalidUIElement` as not listed when the app
    /// lists no window with that id.
    static func window(_ windowID: UInt32, inApp app: AXUIElement) throws(AccessibilityFailure) -> AXUIElement {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard error == .success else {
            throw AccessibilityFailure(point: .windowLookup, error: AccessibilityError(error))
        }
        guard let windows = value as? [AXUIElement] else {
            throw AccessibilityFailure(point: .windowLookup, error: AccessibilityError(.failure))
        }
        guard let window = windows.first(where: { self.windowID(of: $0) == windowID }) else {
            throw AccessibilityFailure(
                point: .notListed(windowCount: windows.count), error: AccessibilityError(.invalidUIElement))
        }
        AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
        return window
    }

    /// Carries out `steps`, in order, on `window` of `app` (whose process is
    /// `pid`), as `AccessibilityFailure.perform(_:with:)`: the first failure is
    /// thrown after the last step, at its step, as the `AXError` of the failed call.
    static func perform(
        _ steps: [AccessibilityStep], onWindow window: AXUIElement, inApp app: AXUIElement, pid: Int32
    ) throws(AccessibilityFailure) {
        try AccessibilityFailure.perform(steps) { step throws(AccessibilityError) in
            try perform(step, onWindow: window, inApp: app, pid: pid)
        }
    }

    /// The top-left `window` reports; nil when it cannot be read.
    static func topLeft(of window: AXUIElement) -> CGPoint? {
        guard let position = try? value(window, kAXPositionAttribute, type: .cgPoint) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(position, .cgPoint, &point) ? point : nil
    }

    /// Whether the app's enhanced-user-interface flag is on; an app without
    /// the attribute reads as off. Throws only when the app did not answer in time.
    static func isEnhancedUserInterfaceOn(ofApp app: AXUIElement) throws(AccessibilityError) -> Bool {
        try bool(app, enhancedUserInterface)
    }

    private static let enhancedUserInterface = "AXEnhancedUserInterface"

    /// Whether the window is in the Dock. Throws only when the app did not answer in time.
    static func isMinimized(_ window: AXUIElement) throws(AccessibilityError) -> Bool {
        try bool(window, kAXMinimizedAttribute)
    }

    private static func perform(
        _ step: AccessibilityStep, onWindow window: AXUIElement, inApp app: AXUIElement, pid: Int32
    ) throws(AccessibilityError) {
        let result: AXError
        switch step {
        case .setEnhancedUserInterface(let isOn):
            result = AXUIElementSetAttributeValue(app, enhancedUserInterface as CFString, isOn as CFBoolean)
        case .setSize(var size):
            guard let sizeValue = AXValueCreate(.cgSize, &size) else { throw AccessibilityError(.failure) }
            result = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
        case .setPosition(var point):
            guard let positionValue = AXValueCreate(.cgPoint, &point) else { throw AccessibilityError(.failure) }
            result = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
        case .raise:
            result = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        case .activateApp:
            // Called on the app's worker thread, as AeroSpace does.
            guard let running = NSRunningApplication(processIdentifier: pid), running.activate() else {
                throw AccessibilityError(.failure)
            }
            result = .success
        }
        guard result == .success else { throw AccessibilityError(result) }
    }

    /// The CoreGraphics id of the app's focused window, nil when it has none.
    static func focusedWindowID(ofApp app: AXUIElement) throws -> UInt32? {
        guard let value = try attribute(app, kAXFocusedWindowAttribute),
            CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        let id = windowID(of: unsafeDowncast(value, to: AXUIElement.self))
        return id == 0 ? nil : id
    }

    /// The CoreGraphics window id behind a window element (ADR-0004); 0 when
    /// it cannot be read.
    private static func windowID(of window: AXUIElement) -> UInt32 {
        var id: UInt32 = 0
        return _AXUIElementGetWindow(window, &id) == .success ? id : 0
    }

    /// The attribute's value, or nil when the element has none. Throws only
    /// when the app did not answer in time.
    private static func attribute(_ element: AXUIElement, _ name: String) throws(AccessibilityError) -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        if error == .cannotComplete { throw AccessibilityError.cannotComplete }
        return error == .success ? value : nil
    }

    private static func string(_ element: AXUIElement, _ name: String) throws -> String? {
        try attribute(element, name) as? String
    }

    private static func bool(_ element: AXUIElement, _ name: String) throws(AccessibilityError) -> Bool {
        (try attribute(element, name) as? Bool) ?? false
    }

    private static func isSettable(_ element: AXUIElement, _ name: String) throws -> Bool {
        var isSettable: DarwinBoolean = false
        let error = AXUIElementIsAttributeSettable(element, name as CFString, &isSettable)
        if error == .cannotComplete { throw AccessibilityError.cannotComplete }
        return error == .success && isSettable.boolValue
    }

    private static func value(_ element: AXUIElement, _ name: String, type: AXValueType) throws -> AXValue? {
        guard let value = try attribute(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        let typed = unsafeDowncast(value, to: AXValue.self)
        return AXValueGetType(typed) == type ? typed : nil
    }

    /// The frame `window` reports; nil when it has none. Throws only when the
    /// app did not answer in time.
    static func frame(of window: AXUIElement) throws -> Frame? {
        guard let position = try value(window, kAXPositionAttribute, type: .cgPoint),
            let size = try value(window, kAXSizeAttribute, type: .cgSize)
        else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(size, .cgSize, &extent) else { return nil }
        return Frame(CGRect(origin: origin, size: extent))
    }
}
