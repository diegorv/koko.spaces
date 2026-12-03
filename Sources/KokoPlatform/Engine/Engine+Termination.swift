import KokoCore

extension Engine {
    /// How long the app waits for the quit restores before it terminates
    /// anyway, when an app hangs. A tuning value: the spec asks for about 3 s.
    package static let terminationTimeout = Duration.seconds(3)
    /// How long the termination reply waits for `flushEventLog` once the quit
    /// has finished or timed out.
    package static let flushTimeout = Duration.seconds(1)

    /// Quits for `applicationShouldTerminate`, which answers `.terminateLater`
    /// for Quit from the menu and for a logout alike: `reply` is called once,
    /// when the quit has finished, or after `terminationTimeout` when a hung
    /// app keeps the restores from finishing. Then the runtime state keeps
    /// its parked windows for the next launch's crash recovery. Either way,
    /// with a `flushEventLog` the reply then waits for it, at most
    /// `flushTimeout`, so the quit's own lines reach the day file. The
    /// timeout's line names the windows whose restore or park was still
    /// queued or in flight, the ones a hung app left at their park point.
    package func terminate(reply: @escaping @MainActor () -> Void) {
        terminationReply = reply
        let terminationLog = eventLog.with(.termination)
        let started = scheduler.now
        terminationTimeout = scheduler.schedule(after: Self.terminationTimeout) { [weak self] in
            guard let self else { return }
            let windows = effectDispatcher.windowsQueuedOrInFlight()
            let milliseconds = Int((scheduler.now - started) / .milliseconds(1))
            terminationLog.log(
                "quit restores unfinished at the timeout after \(milliseconds) ms, windows "
                    + (windows.isEmpty ? "none" : windows.map { String($0.rawValue) }.joined(separator: ","))
                    + " queued or in flight; terminating")
            replyToTermination()
        }
        terminating = Task {
            await quit()
            replyToTermination()
        }
    }

    /// Logs the combination whose saved arrangement the `quit` rule replaced,
    /// when it replaced one. The combination and the profile name are private.
    func logArrangementSavedAtQuit(from before: WorkspaceState) {
        guard before.savedArrangements != state.savedArrangements, let profile = state.activeProfile else { return }
        eventLog.with(.termination).log(
            "quit saved the arrangement", private: "of \(state.combination) in profile \(profile)", separator: " ")
    }

    /// Answers termination, after the flush when there is one. Called when
    /// the quit finishes and at its timeout; only the first call acts.
    private func replyToTermination() {
        terminationTimeout?.cancel()
        terminationTimeout = nil
        guard let flushEventLog else { return answerTermination() }
        guard terminationReply != nil, flushingEventLog == nil else { return }
        let flushLog = self.flushLog
        let started = scheduler.now
        flushTimeoutCall = scheduler.schedule(after: Self.flushTimeout) { [weak self] in
            flushLog.log("quit flush unfinished after 1 s; terminating")
            self?.answerTermination()
        }
        flushingEventLog = Task {
            let records = await flushEventLog()
            // The bound already answered: the process is on its way out.
            guard terminationReply != nil else { return }
            let milliseconds = Int((scheduler.now - started) / .milliseconds(1))
            flushLog.log("quit flushed \(records) records in \(milliseconds) ms")
            answerTermination()
        }
    }

    private func answerTermination() {
        flushTimeoutCall?.cancel()
        flushTimeoutCall = nil
        let reply = terminationReply
        terminationReply = nil
        reply?()
    }
}
