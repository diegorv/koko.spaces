import KokoCore

extension Engine {
    /// The revision token, `"<pid>:<counter>"`: opaque to callers, who pass
    /// it back as they got it. It lives in memory only, so it restarts on
    /// every launch, and the pid keeps an old run's token from matching.
    package var revision: String { "\(pid):\(revisionCounter)" }

    /// Run at the end of every loop step: bumps the counter by one when the
    /// revision key (`ReadModel.revisionKey(of:)`) differs from the last one.
    func bumpRevisionIfChanged() {
        let key = ReadModel.revisionKey(of: state)
        guard key != lastRevisionKey else { return }
        lastRevisionKey = key
        revisionCounter += 1
    }
}
