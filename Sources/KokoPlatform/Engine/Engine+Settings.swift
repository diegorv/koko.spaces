import KokoCore

extension Engine {
    /// The Settings window's colour: nil turns the border off. The border
    /// follows `settings` at once; the settings are written.
    package func setFocusBorderColor(_ color: FocusBorderSettings.Color?) {
        settings.focusBorderColor = color
        writeSettings([.focusBorderColor])
    }

    /// The Settings window's width in points. A width
    /// `FocusBorderSettings.isValidWidth` refuses changes and writes nothing.
    package func setFocusBorderWidth(_ width: Double) {
        guard FocusBorderSettings.isValidWidth(width) else { return }
        settings.focusBorderWidth = width
        writeSettings([.focusBorderWidth])
    }

    /// The Settings window's bar top inset in points, written for the next
    /// launch: the displays keep the inset they were read with, since a live
    /// change would recompute every zone and re-fit zoned windows. A negative
    /// or non-finite value changes and writes nothing.
    package func setBarTopInset(_ points: Double) {
        guard points.isFinite, points >= 0 else { return }
        settings.barTopInset = points
        writeSettings([.barTopInset])
    }

    /// The Settings window's accordion padding in points, applied at once:
    /// the core lays out every shown accordion stack again. A value
    /// `AccordionPadding.isValid` refuses changes and writes nothing.
    package func setAccordionPadding(_ points: Double) {
        guard AccordionPadding.isValid(points) else { return }
        settings.accordionPadding = points
        writeSettings([.accordionPadding])
        send(.setAccordionPadding(points))
    }

    /// The Settings window's recorded hotkeys. The hotkey service registers
    /// them at once; the settings are written. A set with a
    /// `HotkeySettings.problem` changes and writes nothing.
    package func setHotkeys(_ hotkeys: HotkeySettings) {
        guard hotkeys.problem == nil else { return }
        settings.hotkeys = hotkeys
        writeSettings([.hotkeys])
    }

    /// An app rule set without the resolver, which tests use as setup (the
    /// Settings window sends `rule-set` and `rule-remove`): a new window of
    /// `app` joins the workspace numbered `workspace`, switching to it with
    /// `switch`; nil removes the app's rule. A rule for a new app goes last,
    /// a ruled app's changes in place, a nil `switch` keeps its flag, and a
    /// number outside `AppRule.numbers` changes and writes nothing. The rules are written, and the core uses them from the
    /// next observation on.
    package func setAppRule(for app: BundleID, workspace: Int?, switch: Bool? = nil) {
        if let workspace, !AppRule.numbers.contains(workspace) { return }
        settings.appRules = AppRule.rules(settings.appRules, setting: app, to: workspace, switch: `switch`)
        writeSettings([.appRules])
        sendAppRules()
    }

    /// `koko rule-set` and `rule-remove`: `resolver` runs on the loop
    /// against the state and the settings' app rules, after the trust, ready
    /// and if-revision checks. A real run takes the list its
    /// `appRulesChanged` carries into the settings and writes it before the
    /// event is handled, so the core and the settings agree when the reply
    /// returns; the reply does not wait for the file. A dry run writes nothing.
    func ruleReply(
        app: String, isDryRun: Bool, ifRevision: String?,
        resolver:
            @escaping @MainActor @Sendable (WorkspaceState, [AppRule]) -> Result<
                CommandResolver.Resolved, CommandReply.Failure
            >
    ) async -> CommandReply {
        await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
            let result = resolver(state, self.settings.appRules)
            // Once `resolve` succeeds nothing refuses the request, so the write cannot outrun a refusal.
            if !isDryRun, case .success(let resolved) = result,
                case .appRulesChanged(let rules)? = resolved.events.first
            {
                self.takeRuleSettings(rules: rules)
            }
            return result
        }
    }

    /// `koko profile`, `koko display-rule` and `koko prefer`, as `ruleReply`
    /// runs `rule-set`: `resolver` runs against the state and the settings'
    /// profiles and active profile, and a real run takes the profiles and the
    /// active profile its `displayProfilesChanged` carries into the settings
    /// and writes the ones that differ before the event is handled. A dry run
    /// writes nothing.
    func profileReply(
        app: String, isDryRun: Bool, ifRevision: String?,
        resolver:
            @escaping @MainActor @Sendable (WorkspaceState, [DisplayProfile], String?) -> Result<
                CommandResolver.Resolved, CommandReply.Failure
            >
    ) async -> CommandReply {
        await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
            let result = resolver(state, self.settings.profiles, self.settings.activeProfile)
            if !isDryRun, case .success(let resolved) = result,
                case .displayProfilesChanged(let profiles, let active)? = resolved.events.first
            {
                var fields: Set<SettingsField> = []
                if profiles != self.settings.profiles { fields.insert(.profiles) }
                if active != self.settings.activeProfile { fields.insert(.activeProfile) }
                self.settings.profiles = profiles
                self.settings.activeProfile = active
                self.writeSettings(fields)
            }
            return result
        }
    }

    /// The Settings window's Displays page: `change` takes the path `koko
    /// profile` and `koko display-rule` take (`profileReply` with
    /// `resolveProfileChange`), so the settings and the core change exactly
    /// as with the CLI. Returns the refusal's message, the text the CLI
    /// prints after `koko: `; nil when the change was made.
    package func changeProfile(_ change: ProfileChange) async -> String? {
        // The reply is not sent anywhere, so the version it carries is unused.
        let reply = await profileReply(app: "", isDryRun: false, ifRevision: nil) { _, profiles, active in
            CommandResolver.resolveProfileChange(change, profiles: profiles, active: active)
        }
        guard case .failure(let failure, _, _) = reply.outcome else { return nil }
        return failure.message
    }

    /// The Settings window's preferred-slot picker for the workspace
    /// numbered `number`: `koko prefer <number> <slot>`, or `--clear` for a
    /// nil `slot`, on the path the CLI takes (`profileReply` with
    /// `resolvePrefer`). Returns the refusal's message, as `changeProfile` does.
    package func setPreferredSlot(_ slot: String?, for number: Int) async -> String? {
        let reply = await profileReply(app: "", isDryRun: false, ifRevision: nil) { state, profiles, active in
            CommandResolver.resolvePrefer(
                workspace: String(number), slot: slot, profiles: profiles, active: active, in: state)
        }
        guard case .failure(let failure, _, _) = reply.outcome else { return nil }
        return failure.message
    }

    /// `koko arrangement save`, `apply` and `remove`: `resolveArrangement`
    /// through `commandReply`, against the settings' app rules. A real save
    /// takes the rules its `appRulesChanged` carries into the settings and
    /// writes them before the event is handled, as `ruleReply` does; a dry
    /// run writes nothing. With `profile`, refused unless it is still the
    /// active profile when the request runs.
    func arrangementReply(
        app: String, action: ArrangementAction, isDryRun: Bool, ifRevision: String?, inProfile profile: String? = nil
    ) async -> CommandReply {
        // The revision does not hold the saved arrangements.
        await commandReply(
            app: app, ifRevision: ifRevision, isDryRun: isDryRun,
            refine: { resolution, before, after in
                var resolution = resolution
                resolution.changedSavedArrangements = before.savedArrangements != after.savedArrangements
                return resolution
            },
            resolver: { state in
                if let profile, state.activeProfile != profile {
                    return .failure(
                        CommandReply.Failure(
                            code: .refused,
                            message: "the active profile is now \(state.activeProfile ?? "none"), not \(profile); "
                                + "nothing changed",
                            choices: []))
                }
                let result = CommandResolver.resolveArrangement(
                    action, in: state, rules: self.settings.appRules, at: self.wallClock())
                // Once `resolve` succeeds nothing refuses the request. The save's first event is
                // `saveArrangement`, so the rules event is looked for among all of them.
                if !isDryRun, case .success(let resolved) = result,
                    let rules = resolved.events.lazy.compactMap({ event -> [AppRule]? in
                        if case .appRulesChanged(let rules) = event { rules } else { nil }
                    }).first
                {
                    self.takeRuleSettings(rules: rules)
                }
                return result
            })
    }

    /// The Settings window's saved arrangements buttons: `action` on the
    /// path `koko arrangement` takes (`arrangementReply`), so the state, and
    /// the windows for an apply, change exactly as with the CLI. Returns the
    /// refusal's message, as `changeProfile` does. `profile` is the one a
    /// confirmation named: a switch while it was open refuses the change.
    package func changeArrangement(_ action: ArrangementAction, inProfile profile: String? = nil) async -> String? {
        let reply = await arrangementReply(
            app: "", action: action, isDryRun: false, ifRevision: nil, inProfile: profile)
        guard case .failure(let failure, _, _) = reply.outcome else { return nil }
        return failure.message
    }

    var profilesEvent: Event {
        .displayProfilesChanged(profiles: settings.profiles, active: settings.activeProfile)
    }

    /// Sets the settings' app rules and profiles and writes the ones that
    /// differ; none differing writes nothing.
    func takeRuleSettings(rules: [AppRule], profiles: [DisplayProfile]? = nil) {
        var fields: Set<SettingsField> = []
        if rules != settings.appRules {
            settings.appRules = rules
            fields.insert(.appRules)
        }
        if let profiles, profiles != settings.profiles {
            settings.profiles = profiles
            fields.insert(.profiles)
        }
        guard !fields.isEmpty else { return }
        writeSettings(fields)
    }

    /// After a `reorderWorkspace`, a `renumberWorkspace` or a `delete`: the
    /// settings' app rules and every profile's preferred displays follow the
    /// number change, as the core's copies do for a renumber
    /// (`AppRule.renumbered`, `DisplayProfile.renumbered`), and are written
    /// and handed to the core. Any workspace whose number changed names the
    /// change, since the rule is the same from either side; a deleted
    /// workspace's number goes to nil, which drops its entries. One that
    /// renumbered or deleted nothing touches neither.
    func renumberRuleSettings(before: WorkspaceState) -> Bool {
        let moved = before.workspaces.lazy.compactMap { workspace -> (old: Int?, new: Int?)? in
            let after = self.state.workspaces.first { $0.id == workspace.id }?.number
            guard after != workspace.number else { return nil }
            return (workspace.number, after)
        }.first
        guard let (old, new) = moved else { return false }
        takeRuleSettings(
            rules: AppRule.renumbered(settings.appRules, from: old, to: new),
            profiles: DisplayProfile.renumbered(settings.profiles, from: old, to: new))
        return true
    }

    var ruleSettingsEvent: Event {
        .appRulesChanged(rules: settings.appRules)
    }

    /// The Hotkeys page's Restore Default Hotkeys: the built-in hotkeys,
    /// applied as `setHotkeys` applies them. Only they are written; the
    /// file keeps the others.
    package func restoreDefaultHotkeys() {
        settings = settings.withDefaultHotkeys
        writeSettings([.hotkeys])
    }

    /// The Appearance page's Restore Defaults: the built-in focus border
    /// width and accordion padding, applied as each setter applies its own;
    /// the border colour is kept. Only they are written; the file keeps the
    /// others.
    package func restoreDefaultAppearance() {
        settings = settings.withDefaultAppearance
        writeSettings([.focusBorderWidth, .accordionPadding])
        send(.setAccordionPadding(settings.accordionPadding))
    }

    /// A Settings window row starts recording: the hotkey service
    /// unregisters every hotkey until `endHotkeyRecording()`. Each change is
    /// written, so hotkeys a missed end left off show in the file; neither
    /// line starts with `hotkey `, the press line the e2e oracle reads.
    package func beginHotkeyRecording() {
        guard !isRecordingHotkey else { return }
        isRecordingHotkey = true
        eventLog.with(.hotkeys).log("hotkeys off: recording")
    }

    package func endHotkeyRecording() {
        guard isRecordingHotkey else { return }
        isRecordingHotkey = false
        eventLog.with(.hotkeys).log("hotkeys on: recording ended")
    }

    /// Writes the `fields` of the settings as they are now, after any write
    /// still in flight; the file keeps its own value of the other fields.
    func writeSettings(_ fields: Set<SettingsField>, schedulesRetry: Bool = true) {
        let value = settings
        let afterLaunch = state.isLaunched
        let previous = settingsWriting
        let runtime = writing
        settingsWriting = Task {
            await previous?.value
            await runtime?.value
            // Settings may be edited before Accessibility is granted. Protect any startup conflict first.
            if mirrors.files != nil, !mirrors.prepared { _ = await prepareVariantLaunch() }
            guard !mirrors.blocked, await settleUncertainMirror() else {
                logSkippedWrite(of: .settings)
                return
            }
            var output = value
            let durable = mirrors.durable
            // The preceding runtime write may have made a rename durable after its original
            // write failed. This save can publish that intent even if no mirror write was attempted.
            let currentIntent = afterLaunch ? VariantMirror(state) : nil
            var fields = fields.subtracting([.variants])
            // An uncertain B write can hold runtime intent C back. A later Settings save retries
            // through the event loop so C reaches runtime before its mirror can be published.
            let newerIntent = afterLaunch && mirrors.needsRetry && currentIntent != durable
            if newerIntent && schedulesRetry { enqueueMirrorRetry() }
            if let durable, currentIntent == durable, durable != mirrors.confirmed {
                fields.insert(.variants)
                output.variants = durable.definitions
                output.variantMirrorReceipt = mirrors.intentID
            } else {
                output.variants = mirrors.confirmed.definitions
                output.variantMirrorReceipt = mirrors.confirmedReceipt
            }
            guard !fields.isEmpty else { return }
            do {
                try await saveSettings(output, fields)
                writeSucceeded(.settings)
                eventLog.with(.settings).log(Self.settingsWrittenLine(fields, output))
                if fields.contains(.variants), let durable {
                    confirmVariantMirror(durable, receipt: output.variantMirrorReceipt)
                    mirrors.needsRetry = false
                }
            } catch {
                let preparationFailure = error as? SettingsWritePreparationFailure
                // The stage matters: a failure in the write itself may have
                // replaced the file, which leaves the mirror uncertain.
                let stage = preparationFailure == nil ? "while writing" : "before writing"
                reportMirrorProblem(
                    "Settings write failed \(stage). Check settings.json access and retry.",
                    preparationFailure?.cause ?? error)
                if fields.contains(.variants) {
                    mirrors.needsRetry = true
                    mirrors.uncertain = preparationFailure == nil
                    if schedulesRetry { scheduleMirrorRetry() }
                }
            }
        }
    }

    /// The line of a save that wrote `fields` of `settings`, in the order
    /// `SettingsField` lists them: a number carries its value, the rest,
    /// which may hold names, are named only.
    static func settingsWrittenLine(_ fields: Set<SettingsField>, _ settings: UserSettings) -> String {
        let written = SettingsField.allCases.filter(fields.contains).map { field in
            switch field {
            case .focusBorderWidth: "focusBorderWidth=\(settings.focusBorderWidth)"
            case .barTopInset: "barTopInset=\(settings.barTopInset)"
            case .accordionPadding: "accordionPadding=\(settings.accordionPadding)"
            case .focusBorderColor, .templates, .hotkeys, .variants, .appRules, .profiles, .activeProfile: "\(field)"
            }
        }
        return "settings.json written: \(written.joined(separator: " "))"
    }
}
