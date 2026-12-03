// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/EventTap.swift;
// made main-actor, listen-only and mouse-only, with its port invalidated on stop.
import CoreGraphics

/// A listen-only event tap on the main run loop for the left mouse button's
/// down, dragged and up events. It never asks for keyboard events, so it needs
/// only Accessibility: a keyboard tap may trigger the Input Monitoring prompt.
/// The system disables a tap that ever takes too long; this one turns itself
/// back on (SW-8).
@MainActor
package final class LiveMouseTap: MouseTap {
    /// The event types the tap receives: mouse types only, never key-down,
    /// key-up or flags-changed.
    package nonisolated static let eventMask: CGEventMask = [
        CGEventType.leftMouseDown, .leftMouseDragged, .leftMouseUp,
    ].reduce(0) { $0 | 1 << CGEventMask($1.rawValue) }

    /// Whether ⇧ is down now, read from the combined session state instead of
    /// a keyboard tap.
    package static func isShiftDown() -> Bool {
        CGEventSource.flagsState(.combinedSessionState).contains(.maskShift)
    }

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onEvent: (@MainActor (MouseEvent) -> Void)?
    /// Where the `mouse-tap` lines go; the default writes the unified log only.
    private let eventLog: EventLog

    package init(eventLog: EventLog = EventLog(.mouseTap)) {
        self.eventLog = eventLog
    }

    isolated deinit {
        stop()
    }

    package func start(onEvent: @escaping @MainActor (MouseEvent) -> Void) throws(MouseTapError) {
        guard tap == nil else { return }
        // SW-37: the tap holds `self` unretained; `stop()`, at the latest in
        // `deinit`, removes the tap before `self` goes away.
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
                eventsOfInterest: Self.eventMask,
                callback: { _, type, event, context in
                    if let context {
                        // SW-8: the tap's source is on the main run loop, so this runs on the main thread.
                        MainActor.assumeIsolated {
                            Unmanaged<LiveMouseTap>.fromOpaque(context).takeUnretainedValue().handle(
                                type, at: event.location)
                        }
                    }
                    return Unmanaged.passUnretained(event)
                },
                userInfo: context)
        else {
            eventLog.log(level: .error, "The mouse tap could not be created")
            throw .cannotCreate
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.tap = tap
        runLoopSource = source
        self.onEvent = onEvent
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    package func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes) }
        tap = nil
        runLoopSource = nil
        onEvent = nil
    }

    /// Decides in O(1) (SW-8): a listen-only tap's return value is ignored, so
    /// nothing here can hold an event back. `location` is in CoreGraphics'
    /// global space, origin at the main display's top-left (SW-41). `package`
    /// so a test can hand it a disable: drags while the tap is off are lost
    /// and show no zones, so each disable is written.
    package func handle(_ type: CGEventType, at location: CGPoint) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            let cause = type == .tapDisabledByTimeout ? "timeout" : "user input"
            eventLog.log(level: .error, "mouse tap disabled by \(cause); re-enabled")
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .leftMouseDown: onEvent?(.down(at: location))
        case .leftMouseDragged: onEvent?(.dragged(to: location))
        case .leftMouseUp: onEvent?(.up(at: location))
        default: break
        }
    }
}
