/// An input to `WorkspaceState.handle(_:)`. Each case is handled by an
/// exhaustive switch (SW-40), so a new case lists every place it must be handled.
package enum Event: Equatable, Sendable {
    /// koko started. `persisted` is the runtime state read from disk, nil when there is none.
    case launched(persisted: WorkspaceState?, observation: Observation, bootSession: BootSessionID)
}
