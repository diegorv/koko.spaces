import KokoCore

extension Engine {
    /// Save as template…: opens the name prompt for a template of the
    /// active workspace's zones on the main display, in place of an open
    /// rename prompt; does nothing outside build mode or without zones there.
    package func openSaveTemplate() {
        guard state.desk.view == .building, !(state.activeZonesOnMainDisplay ?? []).isEmpty else { return }
        renaming = nil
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
        let settings = settings
        let previous = settingsWriting
        settingsWriting = Task { [saveSettings] in
            await previous?.value
            await saveSettings(settings)
        }
    }

    /// Closes the template prompt without saving anything.
    package func cancelSaveTemplate() {
        isNamingTemplate = false
    }
}
