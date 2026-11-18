import KokoCore

extension Engine {
    /// Starts the launch unless it has started already: one observation, then
    /// `launched` with it. Until it is handled, the menu shows the state before
    /// any workspace exists.
    ///
    /// The task is kept in `launching` and never cancelled: it ends on its own,
    /// and a revocation during the scan still yields an observation (with apps
    /// not answering), which the core handles like any other.
    func launchOnce() {
        guard launching == nil else { return }
        launching = Task { await self.launch() }
    }

    /// Sends `launched` with an observation and the boot session. No runtime
    /// state is read yet, so there is no persisted state.
    private func launch() async {
        let observation = await windowSystem.observe(displays: displayProvider.currentDisplays(), time: scheduler.now)
        send(.launched(persisted: nil, observation: observation, bootSession: bootSession))
    }
}
