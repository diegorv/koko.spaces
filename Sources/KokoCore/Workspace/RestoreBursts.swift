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

    /// A window as macOS identifies it: its app's pid and its CoreGraphics id.
    package struct Sighting: Hashable, Sendable {
        package var pid: Int32
        package var windowID: UInt32

        package init(pid: Int32, windowID: UInt32) {
            self.pid = pid
            self.windowID = windowID
        }
    }

    /// The observation time each process's burst started at.
    package var startedAt: [Key: Duration]
    /// The observation time of the last window that arrived in each
    /// process's burst while it was open.
    package var lastArrivalAt: [Key: Duration]
    /// The processes that get no burst: a relaunch re-matched a window of
    /// theirs by live binding, so koko knew them before it.
    package var none: Set<Key>
    /// The arrivals already counted: a window that stays untracked over
    /// several observations (the left button is down, or nothing took it)
    /// extends its burst once.
    package var counted: Set<Sighting>

    package init(
        startedAt: [Key: Duration] = [:], lastArrivalAt: [Key: Duration] = [:], none: Set<Key> = [],
        counted: Set<Sighting> = []
    ) {
        self.startedAt = startedAt
        self.lastArrivalAt = lastArrivalAt
        self.none = none
        self.counted = counted
    }

    /// Whether `process`'s burst is open at `time`: it started, and `time`
    /// is before the later of its start plus `burst` and its last arrival
    /// plus `gap`. Once that passes it never reopens, since an arrival
    /// counts only inside an open burst (`arrive`).
    func isOpen(_ process: Key, at time: Duration, burst: Duration, gap: Duration) -> Bool {
        guard !none.contains(process), let start = startedAt[process] else { return false }
        return time < max(start + burst, (lastArrivalAt[process] ?? start) + gap)
    }

    /// Starts `process`'s burst at `time`, unless it has one or gets none.
    mutating func start(_ process: Key, at time: Duration) {
        guard startedAt[process] == nil, !none.contains(process) else { return }
        startedAt[process] = time
    }

    /// Counts `sighting`, a window of `process` that arrived at `time`, once:
    /// inside an open burst it extends the burst.
    mutating func arrive(_ sighting: Sighting, of process: Key, at time: Duration, burst: Duration, gap: Duration) {
        guard !counted.contains(sighting), isOpen(process, at: time, burst: burst, gap: gap) else { return }
        counted.insert(sighting)
        lastArrivalAt[process] = time
    }

    /// Forgets the processes that no longer run and the counted windows no
    /// longer listed: neither comes back under the same pid and start, or id.
    mutating func prune(running: Set<Int32>, listed: Set<UInt32>) {
        startedAt = startedAt.filter { running.contains($0.key.pid) }
        lastArrivalAt = lastArrivalAt.filter { running.contains($0.key.pid) }
        none = none.filter { running.contains($0.pid) }
        counted = counted.filter { listed.contains($0.windowID) }
    }
}
