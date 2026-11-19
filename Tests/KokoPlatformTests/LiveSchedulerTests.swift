import Foundation
import KokoPlatform
import Testing

/// Runs in real time: the live scheduler is a thin adapter over `Task.sleep`,
/// so only a short real wait can show what it does.
@MainActor
struct LiveSchedulerTests {
    /// Holds the main thread without suspending, so main-actor jobs that fall
    /// due meanwhile wait in the queue. A deliberate exception to SW-3 (never
    /// block inside an `async` function): the wake-up must queue behind a busy
    /// main actor. Synchronous because `Thread.sleep` is unavailable from
    /// async code.
    private func blockMainActor(for seconds: TimeInterval) {
        Thread.sleep(forTimeInterval: seconds)
    }

    @Test func `a call cancelled after its wake-up is queued never runs`() async throws {
        let scheduler = LiveScheduler()
        var ran = false
        var controlRan = false
        let call = scheduler.schedule(after: .milliseconds(5)) { ran = true }
        // Same delay, never cancelled: its run shows the wake-ups really
        // were queued and the scheduler still runs calls left alone.
        _ = scheduler.schedule(after: .milliseconds(5)) { controlRan = true }
        // Lets the call's main-actor task start its sleep; a cancel before
        // that makes the sleep throw at once and shows nothing.
        await Task.yield()

        // Past the delay, so the sleep has ended and its wake-up is queued
        // behind this test when the call is cancelled.
        blockMainActor(for: 0.05)
        call.cancel()
        try await Task.sleep(for: .milliseconds(50))

        #expect(!ran)
        #expect(controlRan)
    }
}
