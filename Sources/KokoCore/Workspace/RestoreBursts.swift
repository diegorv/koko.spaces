/// Each app process's restore burst: the stretch after a process starts in
/// which its windows may fill waiting places (ADR-0015). Transient: process
/// starts and observation times mean nothing to the next Engine run, so it
/// is never written to the runtime state.
package struct RestoreBursts: Equatable, Sendable {
    /// A process, by pid and process start, as the observation's app gives them.
    package struct Key: Hashable, Sendable {
        package var pid: Int32
        package var processStart: Double

        package init(pid: Int32, processStart: Double) {
            self.pid = pid
            self.processStart = processStart
        }
    }

    /// The observation time each process's burst started at.
    package var startedAt: [Key: Duration]
    /// The processes that get no burst: a relaunch re-matched a window of
    /// theirs by live binding, so koko knew them before it.
    package var none: Set<Key>

    package init(startedAt: [Key: Duration] = [:], none: Set<Key> = []) {
        self.startedAt = startedAt
        self.none = none
    }

    /// Whether `process` has a burst. Only its start is kept: the launch
    /// observation, the one that starts the bursts, is the only one that fills.
    func hasStarted(_ process: Key) -> Bool {
        startedAt[process] != nil && !none.contains(process)
    }
}
