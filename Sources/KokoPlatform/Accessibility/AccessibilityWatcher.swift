// Adapted from AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko), Sources/AppBundle/util/AxSubscription.swift and
// Sources/AppBundle/tree/MacApp.swift: which notifications go on the app element and which on each window.
import ApplicationServices
import CKokoPrivate

/// A window notification of one app, as a `Sendable` value that may leave
/// the app's thread (SW-5).
package enum AccessibilityNotification: Equatable, Sendable {
    /// A window opened, moved, was resized, minimized or restored, or closed
    /// with no CoreGraphics id known for it.
    case windowsChanged
    /// A watched window was destroyed: its CoreGraphics id.
    case windowDestroyed(windowID: UInt32)
    /// The app's focused or main window changed: its CoreGraphics id, nil
    /// when it cannot be read.
    case focusChanged(windowID: UInt32?)
}

/// The Accessibility observer of one app. It is made, fed and stopped on the
/// app's worker thread only, and its callbacks arrive on that thread's run
/// loop (SW-4, SW-5), so it is never shared across threads.
final class AccessibilityWatcher {
    /// Registered on the app element.
    private static let appNotifications = [
        kAXWindowCreatedNotification, kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification,
    ]
    /// Registered on each window element, as AeroSpace does.
    private static let windowNotifications = [
        kAXUIElementDestroyedNotification, kAXMovedNotification, kAXResizedNotification,
        kAXWindowMiniaturizedNotification, kAXWindowDeminiaturizedNotification,
    ]

    private let observer: AXObserver
    private let app: AXUIElement
    private let handler: @Sendable (AccessibilityNotification) -> Void
    /// Called with the notification, or `create` for the observer itself, and the error of
    /// each registration macOS refused.
    private let registrationFailed: (String, AXError) -> Void
    /// The window elements watched so far, by CoreGraphics id.
    private var windows: [UInt32: AXUIElement] = [:]

    /// Starts watching the app on the current thread's run loop; nil when
    /// macOS refuses an observer for it.
    init?(
        pid: Int32, handler: @escaping @Sendable (AccessibilityNotification) -> Void,
        registrationFailed: @escaping (String, AXError) -> Void
    ) {
        var created: AXObserver?
        let result = AXObserverCreate(pid, Self.callback, &created)
        guard result == .success, let created else {
            registrationFailed("create", result)
            return nil
        }
        observer = created
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, AccessibilityWorker.messagingTimeout)
        self.handler = handler
        self.registrationFailed = registrationFailed
        for name in Self.appNotifications {
            register(name, on: app)
        }
        CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer), .defaultMode)
        watchWindows()
    }

    /// Registers the window notifications on every window the app lists that
    /// is not watched yet, and forgets the windows it no longer lists.
    func watchWindows() {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
            let listed = value as? [AXUIElement]
        else { return }
        var current: [UInt32: AXUIElement] = [:]
        for window in listed {
            let windowID = Self.windowID(of: window)
            guard windowID != 0 else { continue }
            current[windowID] = windows[windowID] ?? window
            if windows[windowID] == nil { watch(window) }
        }
        for (windowID, window) in windows where current[windowID] == nil {
            unwatch(window)
        }
        windows = current
    }

    /// Removes every registration; the watcher sends nothing after this.
    func stop() {
        for window in windows.values { unwatch(window) }
        windows = [:]
        for name in Self.appNotifications {
            AXObserverRemoveNotification(observer, app, name as CFString)
        }
        CFRunLoopRemoveSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer), .defaultMode)
    }

    private func watch(_ window: AXUIElement) {
        AXUIElementSetMessagingTimeout(window, AccessibilityWorker.messagingTimeout)
        for name in Self.windowNotifications {
            register(name, on: window)
        }
    }

    /// Registers `name` on `element`, reporting a refusal; a refused window
    /// stays watched, and nothing tries again.
    private func register(_ name: String, on element: AXUIElement) {
        // SW-37: the observer holds `self` unretained; `stop()` removes every
        // registration before the slot that owns `self` lets it go.
        let result = AXObserverAddNotification(
            observer, element, name as CFString, Unmanaged.passUnretained(self).toOpaque())
        if result != .success { registrationFailed(name, result) }
    }

    private func unwatch(_ window: AXUIElement) {
        for name in Self.windowNotifications {
            AXObserverRemoveNotification(observer, window, name as CFString)
        }
    }

    private func received(_ name: String, from element: AXUIElement) {
        switch name {
        case kAXFocusedWindowChangedNotification, kAXMainWindowChangedNotification:
            let windowID = Self.windowID(of: element)
            handler(.focusChanged(windowID: windowID == 0 ? nil : windowID))
        case kAXWindowCreatedNotification:
            let windowID = Self.windowID(of: element)
            if windowID != 0, windows[windowID] == nil {
                windows[windowID] = element
                watch(element)
            }
            handler(.windowsChanged)
        case kAXUIElementDestroyedNotification:
            // A destroyed element no longer gives its id (measured with
            // TextEdit: kAXErrorIllegalArgument), so it is looked up among
            // the watched ones, which it still equals.
            if let windowID = windows.first(where: { CFEqual($0.value, element) })?.key {
                handler(.windowDestroyed(windowID: windowID))
            } else {
                handler(.windowsChanged)
            }
        default:
            handler(.windowsChanged)
        }
    }

    private static func windowID(of window: AXUIElement) -> UInt32 {
        var id: UInt32 = 0
        return _AXUIElementGetWindow(window, &id) == .success ? id : 0
    }

    /// Called on the worker's run loop with the watcher as `refcon`.
    private static let callback: AXObserverCallback = { _, element, notification, refcon in
        guard let refcon else { return }
        let watcher = Unmanaged<AccessibilityWatcher>.fromOpaque(refcon).takeUnretainedValue()
        watcher.received(notification as String, from: element)
    }
}
