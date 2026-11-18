import os

extension Engine {
    /// How long the app waits for the quit restores before it terminates
    /// anyway, when an app hangs. A tuning value: the spec asks for about 3 s.
    package static let terminationTimeout = Duration.seconds(3)

    private static let terminationLogger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "termination")

    /// Quits for `applicationShouldTerminate`, which answers `.terminateLater`
    /// for Quit from the menu and for a logout alike: `reply` is called once,
    /// when the quit has finished, or after `terminationTimeout` when a hung
    /// app keeps the restores from finishing. Then the runtime state keeps
    /// its parked windows for the next launch's crash recovery.
    package func terminate(reply: @escaping @MainActor () -> Void) {
        terminationReply = reply
        terminationTimeout = scheduler.schedule(after: Self.terminationTimeout) { [weak self] in
            Self.terminationLogger.notice("quit restores unfinished at the timeout; terminating")
            self?.replyToTermination()
        }
        terminating = Task {
            await quit()
            replyToTermination()
        }
    }

    private func replyToTermination() {
        terminationTimeout?.cancel()
        terminationTimeout = nil
        let reply = terminationReply
        terminationReply = nil
        reply?()
    }
}
