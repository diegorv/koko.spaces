# Issue 09 discovery

Builds on Issue 08 (`work/08`): the templates are one more `UserSettings` field. Zone rects are already fractions of the visible frame (`ZoneRect`), so a saved template is the layout's rects as they are, and `chooseTemplate` already applies any `Template` proportionally.

## Files that change

- `Sources/KokoCore/Zones/Template.swift:3`: `Template` becomes `Codable` (name, zones).
- `Sources/KokoCore/Settings/UserSettings.swift:6-22`, `UserSettings+Codable.swift:7-31`: `templates: [Template]`, `decodeIfPresent` with `[]` (SW-35), always encoded.
- `Sources/KokoCore/Settings/UserSettings+Templates.swift`, `TemplateNameRefusal.swift` (new): `refusal(forTemplateName:) -> TemplateNameRefusal?` (`.blank`, `.taken`) and `mutating saveTemplate(named:zones:) -> Bool` (trims, refuses blank, taken, no zones; appends).
- `Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift`: `activeZonesOnMainDisplay: [ZoneRect]?`, the rects the panel model already reads (`BuildModePanelModel.swift:24`).
- `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:12-31`: `init?(_:userTemplates:)`, templates = built-ins then yours; `canSaveTemplate`.
- `Sources/KokoCore/NamePrompt/NamePromptModel.swift`: a `Kind` (new workspace, rename, save template), `isNewWorkspace` kept as a computed property; `init?(_:renaming:isNamingTemplate:)`; the template prompt is pre-filled with the active workspace's name.
- `Sources/KokoPlatform/Engine/Engine.swift`: `settings` (observable), `saveSettings` closure (default no-op), `isNamingTemplate`, `settingsWriting` task. `Engine+Templates.swift` (new): open, confirm, cancel. `Engine+Rename.swift:7`: Rename… closes the template prompt.
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:55`: Esc stays off while the template prompt is open.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:72`: `@concurrent save(_:)` (SW-45) around the existing atomic write.
- App: `KokoSpacesApp.swift:41-58` passes settings and the save closure; `BuildModePanelView.swift:33-54` a wrapping 7-column grid and "Save as template…"; `NamePromptView/Controller` the third kind.

## Plan

1. Discovery; commit.
2. Test first: `SettingsCodecTests` (round trip with templates, missing key = none), new `UserTemplatesTests` (zones from the layout, save, refusals, applying on another display size), `BuildModePanelModelTests`, `NamePromptModelTests`. Implement core; commit.
3. Test first: `LiveSettingsFileTests` (save then load), new `EngineTemplatesTests` (save writes the settings and closes the prompt, refused name keeps it open, outside build mode nothing opens), `EngineHotkeyTests` (Esc off while naming). Implement platform; commit.
4. App wiring; targeted checks; commit.

## Prior-art tests

`BuildModeTests` (chooseTemplate frames), `BuildModePanelModelTests`, `NamePromptModelTests`, `SettingsCodecTests`, `LiveSettingsFileTests`, `EngineHotkeyTests` (rename prompt and Esc).

## Defaults taken

- Duplicate names are **refused**, ignoring case and surrounding whitespace, against built-ins and your templates: Issue 10 then names a template unambiguously. The prompt says so under the field and disables Save.
- A blank or taken name keeps the prompt open with Save disabled (the workspace prompt closes on blank; here closing would lose nothing either way, but refusing in place shows why).
- The prompt is pre-filled with the workspace's name, selected, as Rename… is.
- The panel wraps the tiles seven per row, so built-ins fill the first row and yours start on the next; names truncate to the tile width with the full name as a tooltip.
- The file is written on each save; the rest of `settings.json` is still read only at launch.
- Multi-display: main display only, as the Issue says; untested by hand with more displays.

## Risks

- The panel resizing when a row is added is AppKit behaviour (NSHostingController sizing), checked only by hand (SW-24).
- A malformed `templates` value in a hand-edited file sends the whole file to `.bad`, as any wrongly typed field does today.
