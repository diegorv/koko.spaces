import KokoCore

extension Engine {
    /// Save as template…: opens the name prompt for a template of the
    /// active workspace's zones on the main display, in place of an open
    /// rename prompt; does nothing outside build mode or without zones there.
    package func openSaveTemplate() {
        guard state.desk.view == .building, !(state.activeZonesOnMainDisplay ?? []).isEmpty else { return }
        renaming = nil
        renamingTemplate = nil
        isNamingTemplate = true
    }

    /// Saves the active workspace's zones on the main display as a template
    /// named `name`, closes the prompt and writes the settings. A name the
    /// settings refuse (blank or taken) leaves the prompt open and saves
    /// nothing, as does a call while no template prompt is open.
    package func confirmSaveTemplate(named name: String) {
        guard isNamingTemplate, settings.saveTemplate(named: name, zones: state.activeZonesOnMainDisplay ?? [])
        else { return }
        isNamingTemplate = false
        writeSettings()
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
        renaming = nil
        isNamingTemplate = false
        renamingTemplate = settings.templates[index].name
    }

    /// Gives the template being renamed the name `name`, closes the prompt
    /// and writes the settings. A name the settings refuse (blank, or one
    /// another template has) leaves the prompt open and renames nothing, as
    /// does a call while no template is being renamed.
    package func confirmRenameTemplate(to name: String) {
        guard let current = renamingTemplate, settings.renameTemplate(named: current, to: name) else { return }
        renamingTemplate = nil
        writeSettings()
    }

    /// Closes the template's rename prompt without renaming anything.
    package func cancelRenameTemplate() {
        renamingTemplate = nil
    }

    /// Replaces the zones of your template named `name` with the active
    /// workspace's zones on the main display, keeping its name, and writes
    /// the settings. The app asks first, since it cannot be undone. Does
    /// nothing outside build mode, without zones there, or for a name none
    /// of yours has, so a built-in template is never overwritten.
    package func overwriteTemplate(named name: String) {
        guard state.desk.view == .building,
            settings.overwriteTemplate(named: name, with: state.activeZonesOnMainDisplay ?? [])
        else { return }
        writeSettings()
    }

    /// Writes the settings as they are now, after any write still in flight.
    private func writeSettings() {
        let settings = settings
        let previous = settingsWriting
        settingsWriting = Task { [saveSettings] in
            await previous?.value
            await saveSettings(settings)
        }
    }
}
