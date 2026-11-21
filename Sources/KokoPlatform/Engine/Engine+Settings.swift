import KokoCore

extension Engine {
    /// The Settings window's colour: nil turns the border off. The border
    /// follows `settings` at once; the settings are written.
    package func setFocusBorderColor(_ color: FocusBorderSettings.Color?) {
        settings.focusBorderColor = color
        writeSettings()
    }

    /// The Settings window's width in points. A width
    /// `FocusBorderSettings.isValidWidth` refuses changes and writes nothing.
    package func setFocusBorderWidth(_ width: Double) {
        guard FocusBorderSettings.isValidWidth(width) else { return }
        settings.focusBorderWidth = width
        writeSettings()
    }

    /// The Settings window's bar top inset in points, written for the next
    /// launch: the displays keep the inset they were read with, since a live
    /// change would recompute every zone and re-fit zoned windows. A negative
    /// or non-finite value changes and writes nothing.
    package func setBarTopInset(_ points: Double) {
        guard points.isFinite, points >= 0 else { return }
        settings.barTopInset = points
        writeSettings()
    }

    /// Writes the settings as they are now, after any write still in flight.
    func writeSettings() {
        let settings = settings
        let previous = settingsWriting
        settingsWriting = Task { [saveSettings] in
            await previous?.value
            await saveSettings(settings)
        }
    }
}
