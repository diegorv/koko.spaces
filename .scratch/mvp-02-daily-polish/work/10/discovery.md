# Issue 10 discovery

Builds on Issue 09 (`work/09`): your templates are `UserSettings.templates`, names are unique ignoring case (`refusal(forTemplateName:)`), the Engine writes the settings through `settingsWriting`, and the name prompt already has a template kind. What differs here:

## Files that change

- `Sources/KokoCore/Settings/UserSettings+Templates.swift:8-24`: `refusal(forTemplateName:renaming:)` (the template being renamed does not take its own name); `mutating renameTemplate(named:to:) -> Bool` and `overwriteTemplate(named:with:) -> Bool`. Both look only in `templates`, so a built-in name finds nothing and is refused; rename keeps zones and position, overwrite keeps name and position; overwrite refuses no zones.
- `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:21-37`: `isYours(_ index:)`, true past the built-ins; overwrite uses `canSaveTemplate` (zones to write).
- `Sources/KokoCore/NamePrompt/NamePromptModel.swift:8-46`: `Kind.renameTemplate`; `init?(_:renaming:isNamingTemplate:renamingTemplate:)`, text = the template's name, workspace = the active one; precedence after the template save.
- `Sources/KokoPlatform/Engine/Engine.swift:33-39,249`: `renamingTemplate: String?`, cleared when build mode ends.
- `Sources/KokoPlatform/Engine/Engine+Templates.swift`: `openRenameTemplate(named:)`, `confirmRenameTemplate(to:)`, `cancelRenameTemplate()`, `overwriteTemplate(named:)`; the write moved into one private `writeSettings()`. `openSaveTemplate` and `Engine+Rename.swift:7 openRename` close the template rename prompt.
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:57`: passes `renamingTemplate`, so Esc stays off while that prompt is open.
- App: `BuildModePanelView.swift:68-84` a context menu on each of your tiles (Rename…, Overwrite with These Zones…); `TemplateOverwriteConfirmation.swift` (new) an `NSAlert` like `DeleteConfirmation`; `NamePromptView/Controller` the fourth kind.
- `GLOSSARY.md:58,144,148`: rename and overwrite.

## Plan

1. Discovery; commit.
2. Test first: `UserTemplatesTests` (rename, overwrite, built-ins and unknown names refused, blank/taken new names refused, own name in another case allowed, no zones refused), `NamePromptModelTests`, `BuildModePanelModelTests`. Implement core; commit.
3. Test first: `EngineTemplatesTests` (rename writes and closes, refused keeps it open, built-in/outside build mode opens nothing, overwrite writes the active zones, built-in not overwritten, leaving build mode closes it, Rename… / Save as template… close it), `EngineHotkeyTests` (Esc off while renaming a template). Implement platform; commit.
4. App wiring and glossary; targeted checks; commit.

## Prior-art tests

`UserTemplatesTests`, `EngineTemplatesTests`, `NamePromptModelTests`, `BuildModePanelModelTests`, `EngineHotkeyTests` (template prompt and Esc).

## Defaults taken

- Rename and overwrite live in a context menu (right-click or Control-click) on your tiles only; the tile's tooltip says so. No delete (the Issue: only if the owner agrees).
- A template is addressed by its name (unique ignoring case since Issue 09); a hand-edited duplicate addresses the first.
- Renaming keeps the rules of saving: blank or taken is refused in place with Save disabled; the template's own name (another case allowed) is not taken.
- Overwrite asks first ("cannot be undone"), is offered only while the main display has zones, and writes the active workspace's zones on the main display, as saving does.
- Multi-display: main display only, as Issue 09; untested by hand with more displays.

## Risks

- Context menus in a non-activating `NSPanel` and the alert above it are AppKit behaviour, checked only by hand (SW-24): part of the Issue's manual check.
