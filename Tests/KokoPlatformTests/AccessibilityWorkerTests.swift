import Darwin
import Dispatch
import Foundation
import KokoPlatform
import Synchronization
import Testing

struct AccessibilityWorkerTests {
    /// The test process itself: no body here makes an Accessibility call, so no
    /// call is ever sent to it.
    private let worker = AccessibilityWorker(pid: getpid())

    @Test func `calls run one after another on the app's own thread and return the body's value`() async throws {
        let first = try await worker.run { _ in ObjectIdentifier(Thread.current) }
        let second = try await worker.run { _ in ObjectIdentifier(Thread.current) }
        let isMainThread = try await worker.run { _ in Thread.isMainThread }

        #expect(first == second)
        #expect(!isMainThread)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a cancelled call returns at once while the app's thread is still busy`() async throws {
        let (started, startedContinuation) = AsyncStream.makeStream(of: Void.self)
        // Blocks the worker's thread, never a task's (SW-3), like a hung
        // Accessibility call; released after a while so a call that waits for
        // it fails the test instead of stalling the suite.
        let release = DispatchSemaphore(value: 0)
        let hangTime = Duration.seconds(5)
        let call = Task {
            try await worker.run { _ in
                startedContinuation.yield()
                release.wait()
                return 1
            }
        }
        let releaser = Task {
            try await Task.sleep(for: hangTime)
            release.signal()
        }
        for await _ in started { break }

        let cancelled = ContinuousClock.now
        call.cancel()
        let result = await call.result
        let waited = cancelled.duration(to: .now)
        releaser.cancel()
        release.signal()

        #expect(throws: CancellationError.self) { try result.get() }
        #expect(waited < hangTime / 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a call cancelled before its turn never runs`() async throws {
        let (started, startedContinuation) = AsyncStream.makeStream(of: Void.self)
        let release = DispatchSemaphore(value: 0)
        let busy = Task {
            try await worker.run { _ in
                startedContinuation.yield()
                release.wait()
            }
        }
        for await _ in started { break }
        let ran = Flag()
        let queued = Task { try await worker.run { _ in ran.set() } }
        queued.cancel()
        let queuedResult = await queued.result
        release.signal()
        _ = await busy.result
        // Runs after the queued call's turn on the same thread.
        try await worker.run { _ in }

        #expect(throws: CancellationError.self) { try queuedResult.get() }
        #expect(!ran.isSet)
    }

    @Test func `a worker made again for an app keeps the app's lines, so a later refusal writes none`() {
        let reports = AppAccessibilityReports()
        let first = AccessibilityWorker(pid: getpid(), reports: reports)
        let firstLine = first.reports.update {
            $0.registrationFailed(pid: 502, notification: "create", error: .failure)
        }
        let again = AccessibilityWorker(pid: getpid(), reports: reports)
        let laterLine = again.reports.update {
            $0.registrationFailed(pid: 502, notification: "create", error: .failure)
        }

        #expect(firstLine != nil)
        #expect(laterLine == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `the app's thread stops when the worker is released`() async throws {
        // A running thread keeps its `Thread` alive, and the thread's
        // dictionary goes with it, so the marker ends only once the thread has.
        let ended = Flag()
        var released: AccessibilityWorker? = AccessibilityWorker(pid: getpid())
        try await released!.run { _ in Thread.current.threadDictionary["marker"] = EndMarker(ended) }
        released = nil

        while !ended.isSet {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(ended.isSet)
    }
}

/// Sets its flag when it is deallocated.
private final class EndMarker: Sendable {
    private let ended: Flag

    init(_ ended: Flag) {
        self.ended = ended
    }

    deinit {
        ended.set()
    }
}

private final class Flag: Sendable {
    private let value = Mutex(false)

    var isSet: Bool { value.withLock { $0 } }

    func set() {
        value.withLock { $0 = true }
    }
}
