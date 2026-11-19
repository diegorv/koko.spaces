import Foundation
import KokoCore
import os

extension Engine {
    /// How long a title-only change waits before it is written. A tuning
    /// value: the spec asks for a few seconds.
    package static let titleWriteDelay = Duration.seconds(3)

    private static let runtimeStateLogger = Logger(subsystem: "dev.diegorv.koko-spaces", category: "runtime-state")

    /// The runtime state at launch, nil when there is none. A file that
    /// cannot be read or decoded (an unknown newer schema version included)
    /// is set aside under the `.bad` name, and koko launches fresh (story 83).
    func readRuntimeState() async -> WorkspaceState? {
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
    /// as soon as the session locks or another write comes first.
    func persist(after event: Event, from before: WorkspaceState) async {
        switch before.runtimeStateChange(to: state) {
        case .other:
            await writeRuntimeState()
        case .titlesOnly:
            guard titleWrite == nil else { break }
            titleWrite = scheduler.schedule(after: Self.titleWriteDelay) { [weak self] in
                self?.startWrite()
            }
        case .none:
            break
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
    /// far, so a pending title write is cancelled.
    private func startWrite() {
        cancelTitleWrite()
        let previous = writing
        let state = state
        writing = Task {
            await previous?.value
            do {
                try await runtimeStateFile.write(Self.encode(state))
            } catch {
                // Writing goes on with the next change; koko keeps running (SW-27).
                Self.log("runtime state not written", error)
            }
        }
    }

    func cancelTitleWrite() {
        titleWrite?.cancel()
        titleWrite = nil
    }

    /// SW-28: a file error's description holds the path, user name included,
    /// so only the error's type and code are public.
    private static func log(_ message: String, _ error: any Error) {
        let type = String(describing: Swift.type(of: error))
        let code = (error as NSError).code
        runtimeStateLogger.error(
            "\(message, privacy: .public): \(type, privacy: .public) \(code, privacy: .public) \(error, privacy: .private)"
        )
    }

    /// JSON coding is CPU work, so it runs off the main actor (SW-45).
    @concurrent private nonisolated static func encode(_ state: WorkspaceState) async throws -> Data {
        try RuntimeStateCodec.encode(state)
    }

    @concurrent private nonisolated static func decode(_ data: Data) async throws -> WorkspaceState {
        try RuntimeStateCodec.decode(data)
    }
}
