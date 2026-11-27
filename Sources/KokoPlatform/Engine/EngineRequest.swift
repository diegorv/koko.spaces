import KokoCore

/// What a mutation's `resolve` turns a request into against the current
/// state: the events the Engine handles, and what the caller wants back in
/// the reply.
package struct EngineResolution<Payload: Sendable>: Sendable {
    /// Handled one after the other, as a hotkey's are.
    package var events: [Event]
    /// The command layer's texts; the reply puts them before the `announce`
    /// texts of the events.
    package var messages: [String]
    /// Comes back in the reply, refined by `refine` when it is set.
    package var payload: Payload
    /// Run once the events are handled, with the state before and after
    /// them (for a dry run, the copy they were handled on); its result is
    /// the reply's payload.
    package var refine: (@MainActor @Sendable (Payload, _ before: WorkspaceState, _ after: WorkspaceState) -> Payload)?

    package init(
        events: [Event], messages: [String] = [], payload: Payload,
        refine: (@MainActor @Sendable (Payload, _ before: WorkspaceState, _ after: WorkspaceState) -> Payload)? = nil
    ) {
        self.events = events
        self.messages = messages
        self.payload = payload
        self.refine = refine
    }
}

/// A request that may change the desk, answered by `Engine.perform(_:)`.
package struct EngineMutation<Payload: Sendable>: Sendable {
    /// The revision the caller last saw; when set, a different current
    /// revision refuses the request before `resolve` runs.
    package var ifRevision: String?
    /// True handles the events on a copy of the state: nothing is written
    /// or dispatched, and the revision does not move.
    package var isDryRun: Bool
    /// Runs on the loop against the current state, right before the events
    /// would be handled.
    package var resolve: @MainActor @Sendable (WorkspaceState) -> Result<EngineResolution<Payload>, EngineRefusal>

    package init(
        ifRevision: String?, isDryRun: Bool,
        resolve: @escaping @MainActor @Sendable (WorkspaceState) -> Result<EngineResolution<Payload>, EngineRefusal>
    ) {
        self.ifRevision = ifRevision
        self.isDryRun = isDryRun
        self.resolve = resolve
    }
}

/// Why the Engine handled no event for a request.
package enum EngineRefusal: Error, Equatable, Sendable {
    /// Accessibility is not granted, or was revoked.
    case notTrusted
    /// The first `launched` has not been handled, so there is no workspace yet.
    case notReady
    /// The request's if-revision names a desk other than the current one.
    /// `changed` is what differs (`ReadModel.changedParts(since:)`), nil
    /// when the if-revision is not one the Engine keeps.
    case revisionConflict(current: String, changed: [String]?)
    /// The Engine's stream has finished.
    case shuttingDown
    /// What a resolver returns for a request it cannot carry out, with the
    /// valid choices.
    case refused(code: CommandErrorCode, message: String, choices: [String])
}

/// What a mutation that was not refused did, or would do for a dry run.
package struct EngineOutcome<Payload: Sendable>: Sendable {
    /// For a real run, whether the revision moved; for a dry run, whether it would.
    package var changed: Bool
    /// The resolution's messages, then the `announce` texts of the events.
    package var messages: [String]
    package var payload: Payload

    package init(changed: Bool, messages: [String] = [], payload: Payload) {
        self.changed = changed
        self.messages = messages
        self.payload = payload
    }
}

extension EngineOutcome: Equatable where Payload: Equatable {}

/// The Engine's answer to a mutation, given after the state write of its
/// last event (ADR-0005).
package struct EngineReply<Payload: Sendable>: Sendable {
    /// The revision once the request was handled; a refusal carries it too.
    package var revision: String
    package var result: Result<EngineOutcome<Payload>, EngineRefusal>

    package init(revision: String, result: Result<EngineOutcome<Payload>, EngineRefusal>) {
        self.revision = revision
        self.result = result
    }
}

extension EngineReply: Equatable where Payload: Equatable {}
