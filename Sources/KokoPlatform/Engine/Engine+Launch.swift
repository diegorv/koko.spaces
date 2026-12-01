import KokoCore

extension Engine {
    /// Starts the launch unless it has started already: one observation, then
    /// `launched` with it. Until it is handled, the menu shows the state before
    /// any workspace exists.
    ///
    /// The task is kept in `launching` and never cancelled: it ends on its own,
    /// and a revocation during the scan still yields an observation (with apps
    /// not answering), which the core handles like any other. Revoked before
    /// the scan starts, it reads no window and the next grant launches. While
    /// the window list cannot be read, it sends and writes nothing and reads
    /// again every `windowListCheckInterval`; revoked during that wait, it
    /// ends there and the next grant launches.
    func launchOnce() {
        guard launching == nil else { return }
        launching = Task { await self.launch() }
    }

    /// Reads the runtime state, then sends the accordion padding, the
    /// waiting place times and `pointerFollowsDisplay` of the settings and
    /// `launched` with the state, an observation, the boot
    /// session and the variants of the settings, so the launch lays out
    /// accordion stacks with that padding, then the settings' app rules and
    /// display profiles.
    private func launch() async {
        let launch = await prepareVariantLaunch()
        guard !mirrors.blocked else { return }
        guard trust == .trusted else {
            launching = nil
            return
        }
        guard let observation = await launchObservation() else {
            launching = nil
            return
        }
        willSend(observation)
        send(.setAccordionPadding(settings.accordionPadding))
        send(.setWaitingPlaceSettings(settings.waitingPlaceSettings))
        send(.setPointerFollowsDisplay(settings.pointerFollowsDisplay))
        send(
            .launched(
                persisted: launch.state, observation: observation, bootSession: bootSession, variants: launch.edits))
        // Queued right behind the launch, so no observation comes between
        // them and the launch itself applies no rule.
        sendAppRules()
        send(profilesEvent)
        mirrors.preparation = nil
    }

    /// The launch's observation: a failed read is never a desk with no
    /// windows, which would drop every saved binding, so it reads again
    /// every `windowListCheckInterval` until the window list answers. Nil
    /// when trust is revoked during a wait.
    private func launchObservation() async -> Observation? {
        while true {
            if let observation = await observeNow() { return observation }
            await withCheckedContinuation { continuation in
                // The handle is not kept: cancelling the call would leave the
                // continuation unresumed and the launch stuck, so a revocation
                // ends the wait when the interval fires, at most one interval late.
                _ = scheduler.schedule(after: Self.windowListCheckInterval) { continuation.resume() }
            }
            guard trust == .trusted else { return nil }
        }
    }
}
