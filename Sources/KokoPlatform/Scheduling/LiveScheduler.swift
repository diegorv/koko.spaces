/// Waits real time with `Task.sleep` on the main actor.
package struct LiveScheduler: Scheduler {
    private final class SleepingCall: ScheduledCall {
        var task: Task<Void, Never>?

        func cancel() {
            task?.cancel()
        }
    }

    private let origin = ContinuousClock.now

    package init() {}

    package var now: Duration { origin.duration(to: .now) }

    package func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> any ScheduledCall {
        let call = SleepingCall()
        // SW-11: the task is stored in the call its owner keeps and cancels.
        call.task = Task { @MainActor in
            do {
                try await Task.sleep(for: delay)
            } catch {
                return
            }
            // `Task.sleep` throws only when cancelled before its time ends; a
            // cancel that lands while its wake-up waits for the main actor is
            // seen here. Cancel runs on the main actor too, so none slips past.
            guard !Task.isCancelled else { return }
            action()
        }
        return call
    }
}
