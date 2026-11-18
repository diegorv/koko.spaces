/// A pending call from a `Scheduler`, kept by its owner so it can be cancelled (SW-11).
@MainActor
package protocol ScheduledCall: AnyObject {
    func cancel()
}
