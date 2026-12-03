// Adapted from AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko), Sources/AppBundle/runLoop.swift and
// Sources/AppBundle/tree/MacApp.swift: one thread with its own run loop per app.
import AppKit
import ApplicationServices
import Foundation
import Synchronization
import os

/// The one thread that talks to one app through Accessibility (SW-4). A hung
/// app then stalls only this thread, never the main thread or another app.
///
/// The app element is made on this thread for each call, with the messaging
/// timeout (SW-6), and never leaves it: only the `Sendable` value a body
/// returns crosses back (SW-5). The thread stops when the worker is released.
package final class AccessibilityWorker: Sendable {
    /// Seconds an Accessibility call into the app may take before it fails
    /// with "cannot complete" (SW-6).
    package static let messagingTimeout: Float = 1

    let pid: Int32
    /// Where the app's refused observer and dropped windows are written.
    let eventLog: EventLog
    /// The lines already written about the app.
    package let reports: AppAccessibilityReports
    // Safety: the thread is configured and started in `init` and never changed
    // after; the only use from other threads is `perform(_:on:with:waitUntilDone:)`,
    // which Foundation allows from any thread.
    private nonisolated(unsafe) let thread: Thread
    /// The app's observer while it is watched.
    let watching = WatcherSlot()

    package init(
        pid: Int32, eventLog: EventLog = EventLog(.observing),
        reports: AppAccessibilityReports = AppAccessibilityReports()
    ) {
        self.pid = pid
        self.eventLog = eventLog
        self.reports = reports
        thread = Thread {
            // A run loop with no source returns at once; the port keeps it
            // running until `deinit` stops it.
            RunLoop.current.add(Port(), forMode: .default)
            CFRunLoopRun()
        }
        thread.name = "koko accessibility \(pid)"
        thread.start()
    }

    deinit {
        perform { [watching] in
            watching.watcher?.stop()
            watching.watcher = nil
            CFRunLoopStop(CFRunLoopGetCurrent())
        }
    }

    /// Starts sending the app's window notifications to `handler`, which is
    /// called on the worker's thread. Does nothing while already watching.
    package func startWatching(_ handler: @escaping @Sendable (AccessibilityNotification) -> Void) {
        perform { [pid, watching, reports, eventLog] in
            guard watching.watcher == nil else { return }
            watching.watcher = AccessibilityWatcher(pid: pid, handler: handler) { name, error in
                guard let line = reports.update({ $0.registrationFailed(pid: pid, notification: name, error: error) })
                else { return }
                Self.write(line, level: .error, pid: pid, to: eventLog)
            }
        }
    }

    /// Stops the notifications; none arrives after the calls queued before this.
    package func stopWatching() {
        perform { [watching] in
            watching.watcher?.stop()
            watching.watcher = nil
        }
    }

    /// Runs `body` on the app's thread with the app's element, after the calls
    /// queued before it.
    ///
    /// Cancelling the calling task ends the call at once with
    /// `CancellationError`, even while the thread is still stuck in an earlier
    /// call or in this one; a call cancelled before its turn never runs.
    package func run<T: Sendable>(_ body: @escaping @Sendable (AXUIElement) throws -> T) async throws -> T {
        let slot = ContinuationSlot<T>()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                slot.wait(with: continuation)
                perform { [pid] in
                    guard slot.isWaiting else { return }
                    let app = AXUIElementCreateApplication(pid)
                    AXUIElementSetMessagingTimeout(app, Self.messagingTimeout)
                    slot.resume(with: Result { try body(app) })
                }
            }
        } onCancel: {
            slot.cancel()
        }
    }

    /// Writes `line` with the app's bundle id private (SW-28).
    static func write(_ line: String, level: OSLogType = .default, pid: Int32, to eventLog: EventLog) {
        eventLog.log(level: level, line, private: NSRunningApplication(processIdentifier: pid)?.bundleIdentifier)
    }

    private func perform(_ work: @escaping @Sendable () -> Void) {
        let call = ThreadCall(work)
        call.perform(#selector(ThreadCall.run), on: thread, with: nil, waitUntilDone: false)
    }
}

/// Where a worker keeps its app's observer.
// Safety: `watcher` is read and written only on the worker's thread, from
// closures the worker runs there, so it is never touched from two threads.
final class WatcherSlot: @unchecked Sendable {
    var watcher: AccessibilityWatcher?
}

/// A closure the worker's thread runs from its run loop.
private final class ThreadCall: NSObject, Sendable {
    private let work: @Sendable () -> Void

    init(_ work: @escaping @Sendable () -> Void) {
        self.work = work
    }

    @objc func run() {
        work()
    }
}

/// The continuation of one call, resumed exactly once: by the thread with the
/// body's result, or by cancellation, whichever comes first.
private final class ContinuationSlot<T: Sendable>: Sendable {
    private enum State {
        case empty
        case waiting(CheckedContinuation<T, any Error>)
        case cancelled
        case done
    }

    private let state = Mutex(State.empty)

    var isWaiting: Bool {
        state.withLock {
            if case .waiting = $0 { true } else { false }
        }
    }

    /// Stores the continuation, or resumes it at once when the call was
    /// cancelled before it got here.
    func wait(with continuation: CheckedContinuation<T, any Error>) {
        let isCancelled = state.withLock { state in
            guard case .cancelled = state else {
                state = .waiting(continuation)
                return false
            }
            state = .done
            return true
        }
        if isCancelled { continuation.resume(throwing: CancellationError()) }
    }

    func resume(with result: Result<T, any Error>) {
        take()?.resume(with: result)
    }

    func cancel() {
        let continuation = state.withLock { state -> CheckedContinuation<T, any Error>? in
            switch state {
            case .empty:
                state = .cancelled
                return nil
            case .waiting(let continuation):
                state = .done
                return continuation
            case .cancelled, .done:
                return nil
            }
        }
        continuation?.resume(throwing: CancellationError())
    }

    private func take() -> CheckedContinuation<T, any Error>? {
        state.withLock { state in
            guard case .waiting(let continuation) = state else { return nil }
            state = .done
            return continuation
        }
    }
}
