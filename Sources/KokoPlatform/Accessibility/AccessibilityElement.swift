// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/WindowAccess.swift.
import ApplicationServices
import CKokoPrivate
import KokoCore

/// The Accessibility calls koko makes to read an app's windows and to move
/// one, and nothing else: no state, no policy. Each call is synchronous IPC into the app, so
/// they run only on that app's worker thread (SW-4, SW-5), and every element
/// carries the messaging timeout (SW-6).
enum AccessibilityElement {
    /// The window candidates of `app`, the app element of an app.
    ///
    /// Throws when the app's window list cannot be read, or when any window
    /// attribute cannot complete, so a slow app is never read as one with fewer
    /// windows. A window CoreGraphics does not list (`layers`, keyed by window
    /// id) is closing and is left out, as is one without a readable frame.
    static func windowCandidates(
        ofApp app: AXUIElement, isAppHidden: Bool, layers: [UInt32: Int]
    ) throws -> [WindowCandidate] {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard error == .success else { throw AccessibilityError(error) }
        guard let windows = value as? [AXUIElement] else { throw AccessibilityError(.failure) }
        return try windows.compactMap { window in
            AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
            let windowID = windowID(of: window)
            guard let layer = layers[windowID], let frame = try frame(of: window) else { return nil }
            return WindowCandidate(
                role: try string(window, kAXRoleAttribute), subrole: try string(window, kAXSubroleAttribute),
                windowID: windowID, layer: layer, frame: frame,
                isPositionSettable: try isSettable(window, kAXPositionAttribute),
                isMinimized: try bool(window, kAXMinimizedAttribute), isAppHidden: isAppHidden,
                isFullscreen: try bool(window, "AXFullScreen"), title: try string(window, kAXTitleAttribute))
        }
    }

    /// Moves the window of `app` whose CoreGraphics id is `windowID` so its
    /// top-left corner is at `position`; its size is left alone.
    ///
    /// Throws the `AXError` of the failed call, or `invalidUIElement` when the
    /// app lists no window with that id.
    static func setPosition(_ position: CGPoint, ofWindow windowID: UInt32, inApp app: AXUIElement) throws {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard error == .success else { throw AccessibilityError(error) }
        guard let windows = value as? [AXUIElement] else { throw AccessibilityError(.failure) }
        guard let window = windows.first(where: { self.windowID(of: $0) == windowID }) else {
            throw AccessibilityError(.invalidUIElement)
        }
        AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
        var point = position
        guard let positionValue = AXValueCreate(.cgPoint, &point) else { throw AccessibilityError(.failure) }
        let result = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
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
    private static func attribute(_ element: AXUIElement, _ name: String) throws -> CFTypeRef? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        if error == .cannotComplete { throw AccessibilityError.cannotComplete }
        return error == .success ? value : nil
    }

    private static func string(_ element: AXUIElement, _ name: String) throws -> String? {
        try attribute(element, name) as? String
    }

    private static func bool(_ element: AXUIElement, _ name: String) throws -> Bool {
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

    private static func frame(of window: AXUIElement) throws -> Frame? {
        guard let position = try value(window, kAXPositionAttribute, type: .cgPoint),
            let size = try value(window, kAXSizeAttribute, type: .cgSize)
        else { return nil }
        var origin = CGPoint.zero
        var extent = CGSize.zero
        guard AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(size, .cgSize, &extent) else { return nil }
        return Frame(CGRect(origin: origin, size: extent))
    }
}
