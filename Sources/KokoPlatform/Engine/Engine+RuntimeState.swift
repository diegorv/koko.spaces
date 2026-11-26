import Foundation
import KokoCore
import os

extension Engine {
    /// How long a title-only change waits before it is written. A tuning
    /// value: the spec asks for a few seconds.
    package static let titleWriteDelay = Duration.seconds(3)

    private static let runtimeStateLogger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "runtime-state")
    private static let barSnapshotLogger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "bar-snapshot")

    /// The runtime state at launch, nil when there is none. A file that
    /// cannot be read or decoded (an unknown newer schema version included)
    /// is set aside under the `.bad` name, and koko launches fresh (story 83).
    func readRuntimeState() async -> (WorkspaceState, VariantMirrorIntent?)? {
        do {
            guard let data = try await runtimeStateFile.read() else { return nil }
            return try await Self.decode(data)
        } catch {
            Self.log("runtime state unreadable, set aside", error)
            do {
                try await runtimeStateFile.setAside()
            } catch {
                Self.log("runtime state not set aside", error)
            }
            return nil
        }
    }

    /// Writes the runtime state after `event` changed the state from
    /// `before` (ADR-0005): at once, and waited for, unless only titles
    /// changed. A title-only change is written after `titleWriteDelay`, or
    /// as soon as the session locks or another write comes first. Only a
    /// change other than titles is followed by the bar's snapshot: titles
    /// are not in it. A change state.json does not hold that moves the
    /// focused display's workspace (a click on the other display) writes
    /// the snapshot alone, since the bar lights that workspace.
    func persist(after event: Event, from before: WorkspaceState) async {
        switch before.runtimeStateChange(to: state) {
        case .other:
            startWrite(withSnapshot: true)
            await writing?.value
        case .titlesOnly:
            guard titleWrite == nil else { break }
            titleWrite = scheduler.schedule(after: Self.titleWriteDelay) { [weak self] in
                self?.startWrite()
            }
        case .none:
            if before.targetWorkspace?.id != state.targetWorkspace?.id {
                let previous = writing
                startSnapshotWrite(
                    of: state,
                    after: Task {
                        await previous?.value
                        return true
                    })
            }
        }
        if titleWrite != nil, case .observed(let observation) = event, observation.isSessionLocked {
            await writeRuntimeState()
        }
    }

    /// Writes the current state and waits for it.
    func writeRuntimeState() async {
        startWrite()
        await writing?.value
    }

    /// Starts writing the current state behind every write before it, so an
    /// older state never lands after a newer one. It holds every change so
    /// far, so a pending title write is cancelled. `withSnapshot` queues the
    /// bar's snapshot of that state behind the write.
    private func startWrite(withSnapshot: Bool = false) {
        cancelTitleWrite()
        let previous = writing
        let state = state
        let previousSettings = settingsWriting
        let write = Task { () -> Bool in
            await previous?.value
            await previousSettings?.value
            guard !mirrors.blocked, await settleUncertainMirror() else { return false }
            let desired = VariantMirror(state)
            let id = mirrors.durable == desired ? (mirrors.intentID ?? UUID()) : UUID()
            let base = mirrors.confirmed.definitions == desired.definitions ? desired : mirrors.confirmed
            do {
                try await runtimeStateFile.write(Self.encode(state, intent: VariantMirrorIntent(base: base, id: id)))
                mirrors.durable = desired
                mirrors.intentID = id
                mirrors.confirmed = base
                return true
            } catch {
                // Writing goes on with the next change; koko keeps running (SW-27).
                Self.log("runtime state not written", error)
                return false
            }
        }
        writing = Task { _ = await write.value }
        if withSnapshot { startSnapshotWrite(of: state, after: write) }
    }

    /// Queues the snapshot of `state` behind the state write `stateWrite`
    /// and behind every snapshot write before it, so `snapshot.json` never
    /// holds a desk newer than `state.json`, and an older snapshot never
    /// lands after a newer one. It is skipped when that state write failed
    /// or the desk is the one last written; the post follows a write that
    /// succeeded, as the bar reads the file as soon as the post lands. The
    /// projection is built inside the task, not here: its app-name lookups
    /// would otherwise run before the event's effects are dispatched.
    private func startSnapshotWrite(of state: WorkspaceState, after stateWrite: Task<Bool, Never>) {
        guard let barSnapshotFile else { return }
        let previous = snapshotWriting
        snapshotWriting = Task {
            await previous?.value
            guard await stateWrite.value else { return }
            let snapshot = BarSnapshot(state: state, pid: pid, appName: appName)
            guard snapshot != lastSnapshot else { return }
            do {
                try await barSnapshotFile.write(Self.encode(snapshot))
            } catch {
                // The next change tries again; koko keeps running (SW-27).
                Self.log("bar snapshot not written", error, to: Self.barSnapshotLogger)
                return
            }
            lastSnapshot = snapshot
            deskChangeNotifier?.post()
        }
    }

    func cancelTitleWrite() {
        titleWrite?.cancel()
        titleWrite = nil
    }

    /// SW-28: a file error's description holds the path, user name included,
    /// so only the error's type and code are public.
    private static func log(_ message: String, _ error: any Error, to logger: Logger = runtimeStateLogger) {
        let type = String(describing: Swift.type(of: error))
        let code = (error as NSError).code
        logger.error(
            "\(message, privacy: .public): \(type, privacy: .public) \(code, privacy: .public) \(error, privacy: .private)"
        )
    }

    /// JSON coding is CPU work, so it runs off the main actor (SW-45).
    @concurrent private nonisolated static func encode(_ state: WorkspaceState, intent: VariantMirrorIntent)
        async throws -> Data
    {
        try RuntimeStateCodec.encode(state, variantMirrorIntent: intent)
    }

    @concurrent private nonisolated static func encode(_ snapshot: BarSnapshot) async throws -> Data {
        try snapshot.encoded()
    }

    @concurrent private nonisolated static func decode(_ data: Data) async throws -> (
        WorkspaceState, VariantMirrorIntent?
    ) {
        try (RuntimeStateCodec.decode(data), RuntimeStateCodec.variantMirrorIntent(in: data))
    }
}
