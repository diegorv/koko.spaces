/// The seam through which a launching koko finds an instance already running
/// (SW-15, SW-46). The live implementation asks NSWorkspace and posts a
/// distributed notification; a fake plays either case.
@MainActor
package protocol InstanceDetector: AnyObject {
    /// Whether another process with koko's bundle id is running.
    func isAnotherInstanceRunning() -> Bool

    /// Asks the running instance to show itself.
    func askRunningInstanceToShow()
}
