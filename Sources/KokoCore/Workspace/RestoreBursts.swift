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

        /// The process `binding`'s window belongs to.
        package init(_ binding: LiveBinding) {
            self.init(pid: binding.pid, processStart: binding.processStart)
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
    /// The observation time koko first saw each process's app answer: its
    /// first window may start its burst only until the start limit after it.
    package var firstSeenAt: [Key: Duration]
    /// The observation time of the last window that arrived in each
    /// process's burst while it was open.
    package var lastArrivalAt: [Key: Duration]
    /// The processes that get no burst: a relaunch re-matched a window of
    /// theirs by live binding, so koko knew them before it, or their first
    /// window came too long after koko first saw them answer (`start`).
    package var none: Set<Key>
    /// The arrivals already counted: a window that stays untracked over
    /// several observations (the left button is down, or nothing took it)
    /// extends its burst once.
    package var counted: Set<Sighting>
    /// The observation time each counted arrival came at: only a window
    /// that came just before a place is given back may move into it without
    /// matching the place's frame or size.
    package var arrivedAt: [Sighting: Duration]
    /// The observation time each process's last window that filled a place
    /// went at, while it still held the burst open
    /// (`WorkspaceState.isRestoreBurstOpen`).
    package var lastDepartureAt: [Key: Duration]
    /// The windows of each process that joined after its burst started
    /// without filling a place (by rule, seat, join or rescue), with the
    /// workspace each joined: the extended give-back may move one into a
    /// place given back, once. Each observation drops the windows no longer
    /// tracked and the processes whose burst closed
    /// (`WorkspaceState.followRestoreBursts`).
    package var joined: [Key: [WindowKey: WorkspaceID]]

    package init(
        startedAt: [Key: Duration] = [:], firstSeenAt: [Key: Duration] = [:], lastArrivalAt: [Key: Duration] = [:],
        none: Set<Key> = [], counted: Set<Sighting> = [], arrivedAt: [Sighting: Duration] = [:],
        lastDepartureAt: [Key: Duration] = [:], joined: [Key: [WindowKey: WorkspaceID]] = [:]
    ) {
        self.startedAt = startedAt
        self.firstSeenAt = firstSeenAt
        self.lastArrivalAt = lastArrivalAt
        self.none = none
        self.counted = counted
        self.arrivedAt = arrivedAt
        self.lastDepartureAt = lastDepartureAt
        self.joined = joined
    }

    /// Whether `process`'s burst is open at `time`: it started, and either
    /// `isHeld` (a window of the process that filled a place still holds
    /// it open) or `time` is before the latest of its start plus `burst`,
    /// its last arrival plus `gap` and its last departure plus `gap`. Once
    /// that passes it never reopens, since an arrival counts and a window
    /// fills only inside an open burst.
    func isOpen(_ process: Key, at time: Duration, burst: Duration, gap: Duration, isHeld: Bool) -> Bool {
        guard !none.contains(process), let start = startedAt[process] else { return false }
        if isHeld { return true }
        let last = max(lastArrivalAt[process] ?? start, lastDepartureAt[process] ?? start)
        return time < max(start + burst, last + gap)
    }

    /// Records that `process`'s app answered at `time`, the first time only,
    /// unless it gets no burst.
    mutating func see(_ process: Key, at time: Duration) {
        guard firstSeenAt[process] == nil, !none.contains(process) else { return }
        firstSeenAt[process] = time
    }

    /// Starts `process`'s burst at `time`, its first window's arrival, unless
    /// it has one or gets none. A first window `limit` or more after koko
    /// first saw the process answer starts none, and the process never gets one.
    mutating func start(_ process: Key, at time: Duration, limit: Duration) {
        guard startedAt[process] == nil, !none.contains(process) else { return }
        if let seen = firstSeenAt[process], time >= seen + limit {
            none.insert(process)
            return
        }
        startedAt[process] = time
    }

    /// Counts `sighting`, a window of `process` that arrived at `time`, once:
    /// inside an open burst it extends the burst.
    mutating func arrive(
        _ sighting: Sighting, of process: Key, at time: Duration, burst: Duration, gap: Duration, isHeld: Bool
    ) {
        guard !counted.contains(sighting), isOpen(process, at: time, burst: burst, gap: gap, isHeld: isHeld)
        else { return }
        counted.insert(sighting)
        arrivedAt[sighting] = time
        lastArrivalAt[process] = time
    }

    /// Records that a window of `process` holding its burst open went at `time`.
    mutating func depart(_ process: Key, at time: Duration) {
        lastDepartureAt[process] = max(lastDepartureAt[process] ?? time, time)
    }

    /// Records `window`, of `process`, joining `workspace` without a place,
    /// when the process's burst has started.
    mutating func join(_ window: WindowKey, of process: Key, to workspace: WorkspaceID) {
        guard startedAt[process] != nil, !none.contains(process) else { return }
        joined[process, default: [:]][window] = workspace
    }

    /// Forgets the processes that no longer run and the counted windows no
    /// longer listed: neither comes back under the same pid and start, or id.
    mutating func prune(running: Set<Int32>, listed: Set<UInt32>) {
        startedAt = startedAt.filter { running.contains($0.key.pid) }
        firstSeenAt = firstSeenAt.filter { running.contains($0.key.pid) }
        lastArrivalAt = lastArrivalAt.filter { running.contains($0.key.pid) }
        none = none.filter { running.contains($0.pid) }
        counted = counted.filter { listed.contains($0.windowID) }
        arrivedAt = arrivedAt.filter { listed.contains($0.key.windowID) }
        lastDepartureAt = lastDepartureAt.filter { running.contains($0.key.pid) }
        joined = joined.filter { running.contains($0.key.pid) }
    }
}
