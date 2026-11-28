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
            // Read before the events run: the core state does not hold these prompts.
            let prompts = OpenPrompts(
                isTemplate: self.isNamingTemplate || self.renamingTemplate != nil,
                isNewVariant: self.isNamingVariant, isVariantRename: self.renamingVariant != nil)
            switch resolver(state) {
            case .success(let resolved):
                return .success(
                    EngineResolution(
                        events: resolved.events, messages: resolved.messages, payload: resolved.resolution,
                        refine: { resolution, before, after in
                            var resolution = refine?(resolution, before, after) ?? resolution
                            resolution.ended = Self.ended(before: before, after: after, prompts: prompts)
                            return resolution
                        }))
            case .failure(let failure):
                return .failure(.refused(code: failure.code, message: failure.message, choices: failure.choices))
            }
        }
        let reply = await perform(mutation)
        switch reply.result {
        case .success(let outcome):
            let ended = outcome.payload.ended
            let changed =
                outcome.changed || outcome.payload.wroteSettings || outcome.payload.changedSavedArrangements
                || !ended.isEmpty
            let mutation = CommandReply.Mutation(
                changed: changed, revision: reply.revision, isDryRun: isDryRun,
                isFocusOnly: outcome.payload.isFocusOnly && !changed, display: outcome.payload.display?.key,
                messages: outcome.messages, workspace: outcome.payload.workspace, acted: outcome.payload.acted,
                ended: ended)
            return CommandReply(app: app, outcome: .mutation(mutation))
        case .failure(let refusal):
            var conflict: CommandReply.Conflict?
            if case .revisionConflict(_, let changed) = refusal { conflict = CommandReply.Conflict(changed: changed) }
            return CommandReply(
                app: app,
                outcome: .failure(Self.failure(for: refusal), revision: reply.revision, conflict: conflict))
        }
    }

    /// The reply's `ended` for events that took the state from `before` to
    /// `after` (for a dry run, the copy), `prompts` as they were before
    /// them. The template and variant prompts end as `process` closes them:
    /// with build mode, and a variant's rename also when the variant names
    /// of the build display's workspace change.
    private static func ended(before: WorkspaceState, after: WorkspaceState, prompts: OpenPrompts) -> [String] {
        var ended: [String] = []
        if before.desk.view == .showingAll, after.desk.view != .showingAll { ended.append("showAll") }
        let isBuildModeOver = before.desk.view == .building && after.desk.view != .building
        if isBuildModeOver { ended.append("buildMode") }
        if before.namePrompt != nil, after.namePrompt == nil { ended.append("namePrompt") }
        if prompts.isTemplate, isBuildModeOver { ended.append("templatePrompt") }
        let isRenameOver =
            prompts.isVariantRename && (isBuildModeOver || buildVariantNames(before) != buildVariantNames(after))
        if (prompts.isNewVariant && isBuildModeOver) || isRenameOver { ended.append("variantPrompt") }
        return ended
    }

    private static func failure(for refusal: EngineRefusal) -> CommandReply.Failure {
        switch refusal {
        case .notTrusted:
            CommandReply.Failure(
                code: .notTrusted, message: "koko does not have the Accessibility permission", choices: [])
        case .notReady:
            CommandReply.Failure(code: .notReady, message: "koko has not finished launching", choices: [])
        case .revisionConflict(let current, _):
            CommandReply.Failure(
                code: .revisionConflict, message: "the desk changed: its revision is now \(current)", choices: [])
        case .shuttingDown:
            CommandReply.Failure(code: .shuttingDown, message: "koko is shutting down", choices: [])
        case .refused(let code, let message, let choices):
            CommandReply.Failure(code: code, message: message, choices: choices)
        }
    }
}

/// The Engine's build-mode prompts open when a command was resolved.
private struct OpenPrompts: Sendable {
    /// Save as template… or a template's Rename….
    let isTemplate: Bool
    /// New variant….
    let isNewVariant: Bool
    /// A variant's Rename….
    let isVariantRename: Bool
}
