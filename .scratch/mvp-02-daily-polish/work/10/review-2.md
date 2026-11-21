VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | nit | resolved | Commit 38f3c81: `indexOfTemplate(named:)` is `package` (`Sources/KokoCore/Settings/UserSettings+Templates.swift:51`), and `Engine.openRenameTemplate(named:)` guards on it and stores `settings.templates[index].name` (`Sources/KokoPlatform/Engine/Engine+Templates.swift:35-40`), so the lookup ignores case like rename and overwrite, and the prompt shows the stored name. Test `a template's name in another case opens the rename prompt with its own name` (`Tests/KokoPlatformTests/EngineTemplatesTests.swift:184-192`) asserts both `renamingTemplate == "Mine"` and the prompt text for input `"mine"`; it would fail against the old exact-match guard. Doc comment updated to match. |
| 2 | nit | rejection stands | Renaming to the exact current name returns `true` and writes an unchanged `settings.json`: harmless, as the original finding said. Returning `false` would leave the prompt open on a valid name; a separate no-op path adds code for no visible effect. The reasoning holds. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): rename and overwrite as pure functions on the settings value; built-ins are refused. — The fix only widens `indexOfTemplate` from `private` to `package`; `renameTemplate`/`overwriteTemplate` are unchanged and still look only in `templates`, so built-ins find nothing. `Tests/KokoCoreTests/UserTemplatesTests.swift` passes (11 tests, exit 0), and the Engine test for built-in/unknown names (`EngineTemplatesTests.swift:194`) still passes.
- [not met] Manual check after install: rename a template, overwrite it, apply it. — The owner's hand check after install (SW-24); still not done. Not something a review can run.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0, both run in this review. Targeted test files all exit 0 (listed below). The full suite is deliver's to run.

## Findings

None new. The fix is three source lines plus one test; no test was weakened or deleted (the diff only adds a test), and there is no scope creep. Other readers of `renamingTemplate` (`NamePromptModel`, `NamePromptView`, `NamePromptController`, `HotkeyService`) only check it for nil or show its text, so storing the stored-case name changes nothing for them.

## Other checks

- Fix diff: `git diff c5621e0..HEAD` covers `UserSettings+Templates.swift`, `Engine+Templates.swift`, `EngineTemplatesTests.swift` and the review's Resolution.
- Typecheck: `swift build --build-tests` exit 0, no warnings; `scripts/lint.sh` exit 0.
- Test files, each run with `scripts/test-file.sh` and the exit status read directly: `Tests/KokoPlatformTests/EngineTemplatesTests.swift` (15, exit 0), `Tests/KokoCoreTests/UserTemplatesTests.swift` (11, exit 0), `Tests/KokoPlatformTests/EngineHotkeyTests.swift` (10, exit 0; it asserts `renamingTemplate`). Full suite not run (deliver's).
- Multi-display: not tried by hand; main display only, as before.
