import KokoCore

extension Engine {
    /// The reply to a command that may change the desk: one mutation whose
    /// `resolve` runs `resolver` against the state on the loop, so the
    /// trust, ready and if-revision checks stay the Engine's and the
    /// selectors meet the current desk. A refusal carries the revision.
    /// `refine`, when given, sets what the resolution can only learn from
    /// the state after the events (`EngineResolution.refine`).
    func commandReply(
        app: String, ifRevision: String?, isDryRun: Bool,
        refine: (
            @MainActor @Sendable (CommandResolution, _ before: WorkspaceState, _ after: WorkspaceState) ->
                CommandResolution
        )? = nil,
        resolver:
            @escaping @MainActor @Sendable (WorkspaceState) -> Result<
                CommandResolver.Resolved, CommandReply.Failure
            >
    ) async -> CommandReply {
        let mutation = EngineMutation<CommandResolution>(ifRevision: ifRevision, isDryRun: isDryRun) { state in
            switch resolver(state) {
            case .success(let resolved):
                .success(
                    EngineResolution(
                        events: resolved.events, messages: resolved.messages, payload: resolved.resolution,
                        refine: refine))
            case .failure(let failure):
                .failure(.refused(code: failure.code, message: failure.message, choices: failure.choices))
            }
        }
        let reply = await perform(mutation)
        switch reply.result {
        case .success(let outcome):
            let mutation = CommandReply.Mutation(
                changed: outcome.changed || outcome.payload.wroteSettings, revision: reply.revision, isDryRun: isDryRun,
                isFocusOnly: outcome.payload.isFocusOnly, display: outcome.payload.display?.key,
                messages: outcome.messages, workspace: outcome.payload.workspace, acted: outcome.payload.acted)
            return CommandReply(app: app, outcome: .mutation(mutation))
        case .failure(let refusal):
            return CommandReply(app: app, outcome: .failure(Self.failure(for: refusal), revision: reply.revision))
        }
    }

    private static func failure(for refusal: EngineRefusal) -> CommandReply.Failure {
        switch refusal {
        case .notTrusted:
            CommandReply.Failure(
                code: .notTrusted, message: "koko does not have the Accessibility permission", choices: [])
        case .notReady:
            CommandReply.Failure(code: .notReady, message: "koko has not finished launching", choices: [])
        case .revisionConflict(let current):
            CommandReply.Failure(
                code: .revisionConflict, message: "the desk changed: its revision is now \(current)", choices: [])
        case .shuttingDown:
            CommandReply.Failure(code: .shuttingDown, message: "koko is shutting down", choices: [])
        case .refused(let code, let message, let choices):
            CommandReply.Failure(code: code, message: message, choices: choices)
        }
    }
}
