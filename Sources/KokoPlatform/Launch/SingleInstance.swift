import OSLog

/// The very first step at launch (SW-46, story 89): two copies of koko never
/// fight over the windows, and the one already running wins.
package enum SingleInstance {
    private static let logger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "launch")

    /// Runs `start` unless another koko is running. Then it asks that one to
    /// show itself and returns false without running `start`, so this copy
    /// ends before it reads the runtime state or touches any UI.
    @MainActor
    @discardableResult
    package static func launch(detector: any InstanceDetector, start: () -> Void) -> Bool {
        guard !detector.isAnotherInstanceRunning() else {
            logger.notice("another instance is running; asked it to show itself")
            detector.askRunningInstanceToShow()
            return false
        }
        start()
        return true
    }
}
