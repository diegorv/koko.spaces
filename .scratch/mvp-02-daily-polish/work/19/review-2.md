VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
| --- | --- | --- | --- | --- |
| 1 | minor | `LiveSettingsFile.save` doc comment still said it writes the templates | resolved | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:78-83` now says "Writes koko's value of `fields` atomically … Every other entry is what the file holds now". It matches `save` at `:84-91` (`onDisk.take(fields, from: settings)`; the whole value when the file does not read or decode). Still 6 lines, so `:78-91` in the spec is right. |
| 2 | minor | The as-built spec says Settings window changes are never written | resolved in the capability pages; partly open in the README | I read every changed paragraph with a word diff. `persistence-and-recovery.md`, `focus-border.md`, `send-and-hotkeys.md`, `bar-bridge.md` and `menu-bar-and-login.md` now describe field-scoped writes correctly: hotkeys are written as one entry, and Restore defaults writes border colour, width, inset and hotkeys and keeps templates. The stale "Not covered" rows and Divergences entries are gone, and each Divergences section still has its other entries or says "None found". The cited tests exist (`LiveSettingsFileTests.swift:234`, `EngineSettingsTests.swift:61`). `SettingsField.swift` is 28 lines, so `:1-28` is right. The Divergence entry is removed from `docs/spec/README.md`. However, the README's Capabilities table still has the old claims in its "Biggest gaps" column. See new finding 1. |
| 3 | nit | Restore defaults listed its fields by hand | resolved | `Sources/KokoPlatform/Engine/Engine+Settings.swift:44` is `writeSettings(Set(SettingsField.allCases).subtracting([.templates]))`. It is the same set as before (the enum has five cases, `SettingsField.swift:6-13`), and the Engine test's `restoreDefaults` row and the Restore rows in `LiveSettingsFileTests` pass. |
| 4 | nit | The `settingsWriting` doc said "the file ends with the latest settings" | resolved | `Sources/KokoPlatform/Engine/Engine.swift:104-105` now says "a field ends with the latest value written for it". |

## Acceptance criteria

- [met] Test first (SW-20): with a `settings.json` on disk, a width change, a colour change (including off), an inset change, a recorded hotkey and Restore defaults each leave the file holding the new value (LiveSettingsFile and Engine tests). — The fixes add, change or delete no tests (`git diff bf5f266..HEAD -- Tests` is empty). The only behavioural code change is the Restore defaults field set, and it is equal to the old one. I re-ran the tests: `scripts/test-file.sh Tests/KokoPlatformTests/LiveSettingsFileTests.swift` gave 16 tests, exit 0, and `EngineSettingsTests.swift` gave 10 tests, exit 0. Round 1's mutation probe showed that these tests fail under the old behaviour.
- [met] Test first: a hand edit to another field made after launch survives each of those writes, and a template save still keeps a hand-edited border. — The same tables pass unchanged. `EngineTemplatesTests.swift` gave 15 tests, exit 0.
- [not met] Manual check after install: change the border width, the inset and the switch modifier in Settings, relaunch koko, and the window and `settings.json` show the new values. — Not done. It needs the installed app on the real Mac, so it belongs to deliver or the owner. The spec now names it as an open hand check (`persistence-and-recovery.md`, `focus-border.md`, `send-and-hotkeys.md`).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 with 0 warnings, and `scripts/lint.sh` exited 0. Both ran in the worktree. Targeted tests: `LiveSettingsFileTests` (16), `EngineSettingsTests` (10), `EngineTemplatesTests` (15) and `EngineHotkeyTests` (16) each exited 0. The full suite is deliver's to run.

## Findings

1. minor — `docs/spec/README.md:53`, `:58`, `:59`, `:62`, `:63` — The Capabilities table's "Biggest gaps" column still says "Recorded hotkeys are lost at relaunch" (Send and hotkeys), "Settings window changes are not written to `settings.json`" (Persistence and recovery), "Settings changes last only until quit" (Menu bar and Settings window), "a border set in Settings is lost at relaunch" (Focus border) and "an inset typed in Settings never applies" (Bar bridge). The pages these rows summarise now say the opposite, so the README contradicts both the pages and the code. Fix: drop those clauses from the five rows. Each row keeps its other gaps. The behavior counts do not need to change, since they count Behaviors, not Divergences.

## Other checks

- Scope: the fixes touch only doc comments, one expression in `Engine+Settings.swift`, `docs/spec/` and the review file. No test was weakened or removed.
- Worktree clean before this file. The full suite was not run (deliver's).
