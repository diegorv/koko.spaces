import KokoCore

extension Engine {
    /// Starts the launch unless it has started already: one observation, then
    /// `launched` with it. Until it is handled, the menu shows the state before
    /// any workspace exists.
    ///
    /// The task is kept in `launching` and never cancelled: it ends on its own,
    /// and a revocation during the scan still yields an observation (with apps
    /// not answering), which the core handles like any other. Revoked before
    /// the scan starts, it reads no window and the next grant launches.
    func launchOnce() {
        guard launching == nil else { return }
        launching = Task { await self.launch() }
    }

    /// Reads the runtime state, then sends the accordion padding of the
    /// settings and `launched` with the state, an observation, the boot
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
        let observation = await observeNow()
        willSend(observation)
        send(.setAccordionPadding(settings.accordionPadding))
        send(
            .launched(
                persisted: launch.state, observation: observation, bootSession: bootSession, variants: launch.edits))
        // Queued right behind the launch, so no observation comes between
        // them and the launch itself applies no rule.
        sendAppRules()
        send(profilesEvent)
        mirrors.preparation = nil
    }
}
