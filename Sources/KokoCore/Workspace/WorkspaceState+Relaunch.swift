extension WorkspaceState {
    /// How far an observed process start may drift from the recorded one, in
    /// seconds, for the live binding to still match.
    package static let processStartTolerance = 0.5

    /// The `launched(persisted, …)` rows of the spec's "Core rules": the
    /// persisted workspaces, numbers, names, zone layouts and desk are kept.
    ///
    /// In the same boot session a window record is re-matched by live
    /// binding: its pid is running with a process start within
    /// `processStartTolerance`, and CoreGraphics lists its window id for that
    /// pid, so a not-answering app keeps its windows. In another boot session
    /// no binding is valid. Unmatched records are forgotten (MVP 01), and the
    /// `observed` rule then refreshes the matched windows and has the unknown
    /// managed main-display windows join the active workspace. Resuming the
    /// desk and rescuing stray windows are Issue 12's, so nothing is returned.
    mutating func relaunch(
        from persisted: WorkspaceState, observation: Observation, bootSession: BootSessionID
    ) -> [Effect] {
        let isSameBoot = persisted.bootSession == bootSession
        self = persisted
        self.bootSession = bootSession
        cleanShutdown = false
        drag = .idle
        eligibility = Eligibility()

        func isLive(_ binding: LiveBinding) -> Bool {
            guard let app = observation.apps.first(where: { $0.pid == binding.pid }),
                abs(app.processStart - binding.processStart) <= Self.processStartTolerance
            else { return false }
            return observation.windowList.contains { $0.pid == binding.pid && $0.windowID == binding.windowID }
        }
        for window in windows.values.sorted(by: { $0.key.rawValue < $1.key.rawValue })
        where !(isSameBoot && isLive(window.binding)) {
            forgetWindow(window.key)
        }
        return observe(observation)
    }

    /// The `quit` rule, without the restores (Issue 12): sets the
    /// clean-shutdown flag and keeps the desk, so the next launch resumes it.
    /// Before the first launch there is nothing to keep.
    mutating func quit() -> [Effect] {
        guard desk.active != nil else { return [] }
        cleanShutdown = true
        return []
    }
}
