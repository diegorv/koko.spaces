import KokoCore

extension Engine {
    /// The templates the build panel lists and `koko template` picks from:
    /// the built-ins, then yours in the order you saved them.
    package var templates: [Template] { BuiltInTemplates.all + userTemplates }

    /// Yours that koko offers, in the order you saved them. One with a zone
    /// off the unit square or without a positive size stays in settings.json,
    /// which koko never rewrites for it, but applying it would move windows
    /// off every display.
    package var userTemplates: [Template] {
        settings.templates.filter { $0.zones.allSatisfy(\.isInsideUnitSquare) }
    }

    /// `koko save`: after the trust, ready and if-revision checks, on the
    /// loop, saves the zones and accordion marks of the workspace, shown or
    /// hidden, as a template, or with `overwrite` replaces those of
    /// your template of that name, through the save path of Save as
    /// template… and Overwrite, with no prompt and no build mode. A dry run
    /// checks and saves nothing. No window moves and the revision stays, but
    /// the reply says changed, since the settings were (or would be) written.
    func saveTemplateReply(
        app: String, name: String, overwrite: Bool, workspace: String, isDryRun: Bool, ifRevision: String?
    ) async -> CommandReply {
        await commandReply(app: app, ifRevision: ifRevision, isDryRun: isDryRun) { state in
            let save: CommandResolver.Save
            switch CommandResolver.resolveSave(
                name: name, overwrite: overwrite, workspace: workspace, settings: self.settings, in: state)
            {
            case .success(let resolved): save = resolved
            case .failure(let failure): return .failure(failure)
            }
            if !isDryRun {
                // `resolveSave` checked what these check, so each succeeds.
                if save.overwrites {
                    _ = self.settings.overwriteTemplate(named: save.name, with: save.zones, accordions: save.accordions)
                } else {
                    _ = self.settings.saveTemplate(named: save.name, zones: save.zones, accordions: save.accordions)
                }
                self.writeSettings([.templates])
            }
            return .success(
                CommandResolver.Resolved(
                    events: [],
                    resolution: CommandResolution(
                        display: save.display, isFocusOnly: false, wroteSettings: true,
                        acted: CommandReply.Acted(workspace: save.workspace))))
        }
    }

    /// Save as template…: opens the name prompt for a template of the zones
    /// of the workspace on the build display, in place of an open rename
    /// prompt; does nothing outside build mode or without zones there.
    package func openSaveTemplate() {
        guard state.desk.view == .building, !(state.activeZonesOnBuildDisplay ?? []).isEmpty else { return }
        closePrompts()
        isNamingTemplate = true
    }

    /// Saves the zones of the workspace on the build display, with their
    /// accordion marks, as a template named `name`, closes the prompt and
    /// writes the settings. A name the settings refuse (blank or taken)
    /// leaves the prompt open and saves nothing, as does a call while no
    /// template prompt is open.
    package func confirmSaveTemplate(named name: String) {
        guard isNamingTemplate,
            settings.saveTemplate(
                named: name, zones: state.activeZonesOnBuildDisplay ?? [],
                accordions: state.activeAccordionsOnBuildDisplay)
        else { return }
        isNamingTemplate = false
        writeSettings([.templates])
    }

    /// Closes the template prompt without saving anything.
    package func cancelSaveTemplate() {
        isNamingTemplate = false
    }

    /// Rename… on a template of yours: opens the name prompt for it,
    /// pre-filled with its name, in place of another open prompt. `name`
    /// finds it ignoring case, as the settings do. Does nothing outside
    /// build mode or for a name none of yours has, so a built-in template
    /// is never renamed.
    package func openRenameTemplate(named name: String) {
        guard state.desk.view == .building, let index = settings.indexOfTemplate(named: name) else { return }
        closePrompts()
        renamingTemplate = settings.templates[index].name
    }

    /// Gives the template being renamed the name `name`, closes the prompt
    /// and writes the settings. A name the settings refuse (blank, or one
    /// another template has) leaves the prompt open and renames nothing, as
    /// does a call while no template is being renamed.
    package func confirmRenameTemplate(to name: String) {
        guard let current = renamingTemplate, settings.renameTemplate(named: current, to: name) else { return }
        renamingTemplate = nil
        writeSettings([.templates])
    }

    /// Closes the template's rename prompt without renaming anything.
    package func cancelRenameTemplate() {
        renamingTemplate = nil
    }

    /// Replaces the zones of your template named `name` with the zones and
    /// accordion marks of the workspace on the build display, keeping its
    /// name, and writes the settings. The app asks first, since it cannot be
    /// undone. Does
    /// nothing outside build mode, without zones there, or for a name none
    /// of yours has, so a built-in template is never overwritten.
    package func overwriteTemplate(named name: String) {
        guard state.desk.view == .building,
            settings.overwriteTemplate(
                named: name, with: state.activeZonesOnBuildDisplay ?? [],
                accordions: state.activeAccordionsOnBuildDisplay)
        else { return }
        writeSettings([.templates])
    }
}
