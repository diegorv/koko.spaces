import KokoPlatform

/// A scheduler whose time moves only when a test calls `advance(by:)`, so no
/// test ever waits.
@MainActor
final class FakeScheduler: Scheduler {
    private final class Call: ScheduledCall {
        let due: Duration
        let action: @MainActor () -> Void
        var isCancelled = false

        init(due: Duration, action: @escaping @MainActor () -> Void) {
            self.due = due
            self.action = action
        }

        func cancel() {
            isCancelled = true
        }
    }

    private(set) var now: Duration = .zero
    private var pending: [Call] = []

    func schedule(after delay: Duration, _ action: @escaping @MainActor () -> Void) -> any ScheduledCall {
        let call = Call(due: now + delay, action: action)
        pending.append(call)
        return call
    }

    /// Moves time forward, running every call that falls due on the way in
    /// order, including calls scheduled by those calls.
    func advance(by duration: Duration) {
        let end = now + duration
        while let next = pending.filter({ !$0.isCancelled && $0.due <= end }).min(by: { $0.due < $1.due }) {
            pending.removeAll { $0 === next }
            now = next.due
            next.action()
        }
        pending.removeAll { $0.isCancelled }
        now = end
    }
}
