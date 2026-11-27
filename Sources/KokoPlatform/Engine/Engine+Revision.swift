import KokoCore

extension Engine {
    /// How many revisions `recentRevisionKeys` keeps: an if-revision older
    /// than that is refused even when its desk is the current one.
    static let keptRevisions = 32

    /// The revision token, `"<pid>:<counter>"`: opaque to callers, who pass
    /// it back as they got it. It lives in memory only, so it restarts on
    /// every launch, and the pid keeps an old run's token from matching.
    package var revision: String { "\(pid):\(revisionCounter)" }

    /// Run at the end of every loop step: bumps the counter by one when the
    /// revision key (`ReadModel.revisionKey(of:)`) differs from the last one,
    /// and records the new counter's key.
    func bumpRevisionIfChanged() {
        let key = ReadModel.revisionKey(of: state)
        guard key != lastRevisionKey else { return }
        lastRevisionKey = key
        revisionCounter += 1
        recentRevisionKeys[revisionCounter] = key
        recentRevisionKeys[revisionCounter - Self.keptRevisions] = nil
    }

    /// Nil when `token` is a revision whose desk is the current one, though
    /// the desk may have changed and changed back since: the token then
    /// guards the same desk. Else the refusal, with what changed, or nil
    /// inside for a token of another run, a malformed one, or one older
    /// than the kept revisions. The token is matched against the tokens of
    /// the kept counters, never parsed, so only a token koko gave matches.
    func revisionConflict(for token: String) -> EngineRefusal? {
        guard let seen = recentRevisionKeys.first(where: { "\(pid):\($0.key)" == token })?.value else {
            return .revisionConflict(current: revision, changed: nil)
        }
        guard seen != lastRevisionKey else { return nil }
        return .revisionConflict(current: revision, changed: lastRevisionKey.changedParts(since: seen))
    }
}
