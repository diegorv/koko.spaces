VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (SW-20): rename and overwrite as pure functions on the settings value; built-ins are refused. — `UserSettings.renameTemplate(named:to:)` and `overwriteTemplate(named:with:)` are `mutating` functions on the value (`Sources/KokoCore/Settings/UserSettings+Templates.swift:31-47`) and look only in `templates` (`indexOfTemplate`, line 51), so a built-in name finds nothing. `Tests/KokoCoreTests/UserTemplatesTests.swift:110-173` covers rename (zones and place kept, whitespace trimmed, own name in another case allowed, blank/taken refused, table-shaped with `@Test(arguments:)` and raw-identifier sentence names per SW-20), overwrite (name and place kept, no zones refused) and built-ins `Halves`/`full`/`Priority` plus an unknown name refused for both. The suite passes (11 tests, exit 0). The test-first order cannot be confirmed from history (tests and code land in the same commit 576af55); the build report says the tests first failed to compile.
- [not met] Manual check after install: rename a template, overwrite it, apply it. — The owner's hand check after install (SW-24); not done yet, and the build report says so. The context menu inside the non-activating build-mode panel and the alert above it are checked only this way.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings and `scripts/lint.sh` exit 0, both run in this review. The targeted test files listed below all exit 0. The full suite is deliver's to run.

## Findings

1. nit — `Sources/KokoPlatform/Engine/Engine+Templates.swift:35`: `openRenameTemplate(named:)` matches the name exactly (`$0.name == name`), while `UserSettings` finds a template ignoring case (`indexOfTemplate`) and `overwriteTemplate(named:)` follows the settings. Today the panel always passes the exact tile name, so nothing breaks; fix: look it up the same way the settings do (for example, a `package` lookup on `UserSettings`), or say in the doc comment that the name must match exactly.
2. nit — `Sources/KokoCore/Settings/UserSettings+Templates.swift:31-37`: renaming a template to its exact current name returns `true`, so `confirmRenameTemplate` writes an unchanged `settings.json`. Harmless; fix only if a no-op write matters (return early when the trimmed name equals the current one).

## Other checks

- Typecheck: `swift build --build-tests` exit 0, no warnings; `scripts/lint.sh` exit 0.
- Test verdict rests on these files, each run with `scripts/test-file.sh` and its exit status read directly, all exit 0: `Tests/KokoCoreTests/UserTemplatesTests.swift` (11), `Tests/KokoCoreTests/NamePromptModelTests.swift` (8), `Tests/KokoCoreTests/BuildModePanelModelTests.swift` (8), `Tests/KokoPlatformTests/EngineTemplatesTests.swift` (14), `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (10), `Tests/KokoCoreTests/BuildModeTests.swift` (14), `Tests/KokoPlatformTests/EngineTests.swift` (6), `Tests/KokoCoreTests/SettingsCodecTests.swift` (11), `Tests/KokoCoreTests/UserSettingsTests.swift` (3). Full suite not run (deliver's).
- Issue notes: only your tiles get the context menu (`BuildModePanelView.swift:72-82`, `BuildModePanelModel.isYours`, tested at `BuildModePanelModelTests.swift:40-41`); overwrite asks first with "This cannot be undone" (`TemplateOverwriteConfirmation.swift`) and keeps the name; delete was not added. The Engine refuses both actions outside build mode and for built-in or unknown names (`EngineTemplatesTests.swift:184-232`).
- Spec and scope: matches `docs/decisions/mvp-02-scope.md:32` (save, rename, overwrite; zones only; main display only). The rename prompt closes with build mode like the save prompt (`Engine.swift:251-257`), and the prompts close each other (tested). Esc stays off while a template is renamed (`EngineHotkeyTests.swift:238-258`). GLOSSARY entries updated; no scope creep found.
- Multi-display: main display only, as in Issue 09; not tried by hand (stated in discovery.md).
- Worktree clean before this file.

## Resolution

1. Fixed. `indexOfTemplate(named:)` on `UserSettings` is now `package`, and `Engine.openRenameTemplate(named:)` finds the template with it (ignoring case) and keeps the template's own name in `renamingTemplate`, so the prompt shows the stored name. Test: `a template's name in another case opens the rename prompt with its own name` in `Tests/KokoPlatformTests/EngineTemplatesTests.swift` (failed before the change, passes after).
2. Rejected. Renaming a template to its exact current name writes an unchanged `settings.json`, which is harmless, as the finding says. Returning `false` would keep the prompt open on a valid name, and telling a no-op apart from a rename would need a third outcome or an extra comparison in the Engine for no visible gain.
