import KokoCore

extension Engine {
    /// The live read model: built on the loop between two steps from the
    /// state and the revision the read hands it, with koko's pid, the trust
    /// reading at that moment and the display names. Nil once the loop's
    /// stream has finished.
    package func readModel() async -> ReadModel? {
        await read { state, revision in
            let live = ReadModelLiveInputs(
                revision: revision, pid: self.pid, trust: self.trust, displayNames: self.displayNames())
            return ReadModel(state: state, appName: self.appName, live: live)
        }
    }

    /// The command socket's answer to `request`. `ping`, `state`,
    /// `templates`, `rules`, `profiles`, `displayRules`, `arrangements` and
    /// `arrangementShow` need no trust and no launch; they read through the loop, so readiness and trust always
    /// match the revision, and the settings reads see the settings a request
    /// before them wrote. A command that may change the desk
    /// goes through `perform(_:)` (`commandReply`). Once the loop's stream
    /// has finished the answer is `shutting_down`.
    package func reply(to request: CommandRequest, app: String) async -> CommandReply {
        switch request {
        case .switch(let workspace, let display, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveSwitch(workspace: workspace, display: display, in: state)
            }
        case .moveWorkspace(let workspace, let display, let isDryRun, let ifRevision):
            // A move from another display may mint the workspace that display then shows.
            return await commandReply(
                app: app, ifRevision: ifRevision, isDryRun: isDryRun,
                refine: { resolution, before, after in
                    var resolution = resolution
                    resolution.workspace = .added(before: before, after: after)
                    return resolution
                },
                resolver: { state in
                    CommandResolver.resolveMoveWorkspace(workspace: workspace, display: display, in: state)
                })
        case .swap(let workspace, let display, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveSwap(workspace: workspace, display: display, in: state)
            }
        case .send(let workspace, let window, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                if let window {
                    CommandResolver.resolveSend(window: window, workspace: workspace, in: state)
                } else {
                    CommandResolver.resolveSend(workspace: workspace, in: state)
                }
            }
        case .zone(let number, let window, let seats, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                if let window {
                    CommandResolver.resolveZone(number, window: window, seats: seats, in: state)
                } else {
                    CommandResolver.resolveZone(number, seats: seats, in: state)
                }
            }
        case .focus(let window, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveFocus(window: window, in: state)
            }
        case .focusDisplay(let display, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveFocusDisplay(display: display, in: state)
            }
        case .rename(let workspace, let name, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveRename(workspace: workspace, name: name, in: state)
            }
        case .renumber(let workspace, let number, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveRenumber(workspace: workspace, number: number, in: state)
            }
        case .delete(let workspace, let into, let display, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveDelete(
                    workspace: workspace, into: into, display: display, rules: self.settings.appRules,
                    profiles: self.settings.profiles, in: state)
            }
        case .showAll(let off, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveShowAll(off: off, in: state)
            }
        case .new(let name, let display, let isDryRun, let ifRevision):
            return await commandReply(
                app: app, ifRevision: ifRevision, isDryRun: isDryRun,
                refine: { resolution, before, after in
                    var resolution = resolution
                    resolution.workspace = .added(before: before, after: after)
                    resolution.acted.workspace = resolution.workspace
                    return resolution
                },
                resolver: { state in CommandResolver.resolveNew(name: name, display: display, in: state) })
        case .template(let name, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveTemplate(name: name, workspace: workspace, templates: self.templates, in: state)
            }
        case .variant(let variant, let workspace, let gathers, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveVariant(variant, workspace: workspace, gathers: gathers, in: state)
            }
        case .variantAdd(let name, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveVariantAdd(name: name, workspace: workspace, in: state)
            }
        case .variantRename(let variant, let name, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveVariantRename(variant, to: name, workspace: workspace, in: state)
            }
        case .variantDelete(let variant, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveVariantDelete(variant, workspace: workspace, in: state)
            }
        case .seat(let bundleID, let zone, let variant, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveSeat(
                    app: bundleID, zone: zone, variant: variant, workspace: workspace, in: state)
            }
        case .unseat(let bundleID, let variant, let workspace, let isDryRun, let ifRevision):
            return await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
                CommandResolver.resolveUnseat(app: bundleID, variant: variant, workspace: workspace, in: state)
            }
        case .save(let name, let overwrite, let workspace, let isDryRun, let ifRevision):
            return await saveTemplateReply(
                app: app, name: name, overwrite: overwrite, workspace: workspace, isDryRun: isDryRun,
                ifRevision: ifRevision)
        case .ruleSet(let bundleID, let workspace, let switches, let isDryRun, let ifRevision):
            return await ruleReply(app: app, isDryRun: isDryRun, ifRevision: ifRevision) { state, rules in
                CommandResolver.resolveRuleSet(
                    app: bundleID, workspace: workspace, switch: switches, rules: rules, in: state)
            }
        case .ruleRemove(let bundleID, let isDryRun, let ifRevision):
            return await ruleReply(app: app, isDryRun: isDryRun, ifRevision: ifRevision) { _, rules in
                CommandResolver.resolveRuleRemove(app: bundleID, rules: rules)
            }
        case .prefer(let workspace, let slot, let isDryRun, let ifRevision):
            return await profileReply(app: app, isDryRun: isDryRun, ifRevision: ifRevision) {
                state, profiles, active in
                CommandResolver.resolvePrefer(
                    workspace: workspace, slot: slot, profiles: profiles, active: active, in: state)
            }
        case .profile(let change, let isDryRun, let ifRevision):
            return await profileReply(app: app, isDryRun: isDryRun, ifRevision: ifRevision) { _, profiles, active in
                CommandResolver.resolveProfileChange(change, profiles: profiles, active: active)
            }
        case .arrangement(let action, let isDryRun, let ifRevision):
            return await arrangementReply(app: app, action: action, isDryRun: isDryRun, ifRevision: ifRevision)
        case .arrangements:
            let listing = await read { state, _ in CommandReply.ArrangementsListing(state: state) }
            guard let listing else { return .shuttingDown(app: app) }
            return CommandReply(app: app, outcome: .arrangements(listing))
        case .arrangementShow(let combination):
            let detail = await read { state, _ in
                CommandResolver.resolveArrangementShow(combination: combination, in: state, appName: self.appName)
            }
            switch detail {
            case .success(let detail)?: return CommandReply(app: app, outcome: .arrangement(detail))
            case .failure(let failure)?: return CommandReply(app: app, outcome: .failure(failure))
            case nil: return .shuttingDown(app: app)
            }
        case .rules:
            let rules = await read { state, _ in
                CommandReply.RulesListing(
                    appRules: self.settings.appRules,
                    preferredDisplays: self.settings.profiles.first { $0.name == self.settings.activeProfile }?
                        .preferredDisplays ?? [:],
                    displays: CommandReply.DisplaySlot.all(in: state))
            }
            guard let rules else { return .shuttingDown(app: app) }
            return CommandReply(app: app, outcome: .rules(rules))
        case .profiles:
            let profiles = await read { _, _ in
                CommandReply.ProfilesListing(active: self.settings.activeProfile, profiles: self.settings.profiles)
            }
            guard let profiles else { return .shuttingDown(app: app) }
            return CommandReply(app: app, outcome: .profiles(profiles))
        case .displayRules(let name):
            let listing = await read { _, _ -> Result<CommandReply.ProfilesListing, CommandReply.Failure> in
                ProfileChange.profile(name, in: self.settings.profiles).map {
                    CommandReply.ProfilesListing(
                        active: self.settings.activeProfile, profiles: [self.settings.profiles[$0]])
                }
            }
            switch listing {
            case .success(let listing)?: return CommandReply(app: app, outcome: .profiles(listing))
            case .failure(let failure)?: return CommandReply(app: app, outcome: .failure(failure))
            case nil: return .shuttingDown(app: app)
            }
        case .templates:
            let templates = await read { _, _ in
                BuiltInTemplates.all.map { CommandReply.TemplateEntry($0, isBuiltIn: true) }
                    + self.settings.templates.map { CommandReply.TemplateEntry($0, isBuiltIn: false) }
            }
            guard let templates else { return .shuttingDown(app: app) }
            return CommandReply(app: app, outcome: .templates(templates))
        case .ping:
            let ping = await read { state, revision in
                CommandReply.Ping(pid: self.pid, isReady: state.isLaunched, trust: self.trust, revision: revision)
            }
            guard let ping else { return .shuttingDown(app: app) }
            return CommandReply(app: app, outcome: .ping(ping))
        case .state:
            guard let model = await readModel() else { return .shuttingDown(app: app) }
            do {
                return CommandReply(app: app, outcome: .state(try await Self.text(of: model)))
            } catch {
                let failure = CommandReply.Failure(
                    code: .refused, message: "cannot encode the read model: \(error)", choices: [])
                return CommandReply(app: app, outcome: .failure(failure))
            }
        }
    }

    /// The text `koko state` prints, encoded off the main actor (SW-45).
    @concurrent private nonisolated static func text(of model: ReadModel) async throws -> String {
        String(decoding: try model.encoded(), as: UTF8.self)
    }
}
