/// The clock the platform's timers run on (SW-15): the live one waits real
/// time, a fake moves only when a test advances it, so no test waits.
@MainActor
package protocol Scheduler {
    /// Monotonic time since the scheduler was made: the observation time the
    /// Engine hands the core (SW-43).
    var now: Duration { get }

    /// Calls `action` on the main actor once `delay` has passed, unless the
    /// returned call is cancelled first.
    func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> any ScheduledCall
}
