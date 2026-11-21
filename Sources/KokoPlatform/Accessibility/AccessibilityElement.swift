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

    /// Carries out `steps`, in order, on the window of `app` (whose process is
    /// `pid`) with the CoreGraphics id `windowID`, and returns that window.
    ///
    /// Every step runs even after one fails, so a flag turned off is always put
    /// back; the first failure is thrown after the last step. Throws the
    /// `AXError` of the failed call, or `invalidUIElement`, before any step,
    /// when the app lists no window with that id.
    @discardableResult
    static func perform(
        _ steps: [AccessibilityStep], onWindow windowID: UInt32, inApp app: AXUIElement, pid: Int32
    ) throws -> AXUIElement {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        guard error == .success else { throw AccessibilityError(error) }
        guard let windows = value as? [AXUIElement] else { throw AccessibilityError(.failure) }
        guard let window = windows.first(where: { self.windowID(of: $0) == windowID }) else {
            throw AccessibilityError(.invalidUIElement)
        }
        AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
        var firstFailure: AccessibilityError?
        for step in steps {
            do {
                try perform(step, onWindow: window, inApp: app, pid: pid)
            } catch {
                firstFailure = firstFailure ?? error
            }
        }
        if let firstFailure { throw firstFailure }
        return window
    }

    /// The top-left `window` reports; nil when it cannot be read.
    static func topLeft(of window: AXUIElement) -> CGPoint? {
        guard let position = try? value(window, kAXPositionAttribute, type: .cgPoint) else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(position, .cgPoint, &point) ? point : nil
    }

    /// Whether the app's enhanced-user-interface flag is on; an app without
    /// the attribute reads as off. Throws only when the app did not answer in time.
    static func isEnhancedUserInterfaceOn(ofApp app: AXUIElement) throws -> Bool {
        try bool(app, enhancedUserInterface)
    }

    private static let enhancedUserInterface = "AXEnhancedUserInterface"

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

    /// Makes Finder's desktop the main and focused element of `finder`,
    /// Finder's app element, so the window Finder makes key on its next
    /// activation is the desktop, not one of its own windows, which may be
    /// parked. The desktop is the app's child with the scroll-area role (its
    /// description may be localized); it has no CoreGraphics window id.
    /// Both writes are tried; throws when neither is accepted, or
    /// `invalidUIElement` when Finder shows no desktop. Both attributes read
    /// as not settable while the desktop already has focus, so only the real
    /// Mac tells whether they are accepted otherwise.
    static func focusDesktop(ofFinder finder: AXUIElement) throws {
        guard let children = try attribute(finder, kAXChildrenAttribute) as? [AXUIElement],
            let desktop = try children.first(where: { try string($0, kAXRoleAttribute) == kAXScrollAreaRole })
        else { throw AccessibilityError(.invalidUIElement) }
        AXUIElementSetMessagingTimeout(desktop, AccessibilityWorker.messagingTimeout)
        let main = AXUIElementSetAttributeValue(desktop, kAXMainAttribute as CFString, kCFBooleanTrue)
        let focused = AXUIElementSetAttributeValue(desktop, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        guard main == .success || focused == .success else { throw AccessibilityError(focused) }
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
