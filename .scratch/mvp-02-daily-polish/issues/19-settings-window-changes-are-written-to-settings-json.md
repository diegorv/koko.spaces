# 19: Settings window changes are written to settings.json

**What to build:** The Settings window's changes to the focus border, the bar top inset and the hotkeys, and Restore defaults, apply live but are never written: `LiveSettingsFile.save` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:83`) writes only the templates of the settings it is given and keeps everything else as it is on disk, so after a relaunch koko is back on the file's old values (smoke on the real Mac, Issues 13 and 14 Comments). Write each change the Settings window makes, and keep a hand edit made since launch to every field the change does not touch, the rule Issue 09 set for templates.

**Files:** Sources/KokoPlatform/Settings/, Sources/KokoPlatform/Engine/, Tests/KokoPlatformTests/

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The setters are in `Sources/KokoPlatform/Engine/Engine+Settings.swift` (`setFocusBorderColor`, `setFocusBorderWidth`, `setBarTopInset`, the hotkey setters and restore) and `Engine+Templates.swift`; every one calls `writeSettings()`, which hands the whole value to `save`. One way: `save` takes the change to apply to the value read from disk (a closure or the fields changed) instead of a whole value, so a template change writes only templates and a border change only the border. Discovery picks the shape.
- Restore defaults writes the default hotkeys, border and inset; the templates stay.
- A file that cannot be read or decoded still gets the whole in-memory value, as today.
- Multiple displays: not involved.

- [ ] Test first (SW-20): with a `settings.json` on disk, a width change, a colour change (including off), an inset change, a recorded hotkey and Restore defaults each leave the file holding the new value (LiveSettingsFile and Engine tests).
- [ ] Test first: a hand edit to another field made after launch survives each of those writes, and a template save still keeps a hand-edited border.
- [ ] Manual check after install: change the border width, the inset and the switch modifier in Settings, relaunch koko, and the window and `settings.json` show the new values.
- [ ] The typecheck check and the full suite pass.

## Comments
