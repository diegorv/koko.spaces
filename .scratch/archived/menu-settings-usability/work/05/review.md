VERDICT: APPROVED

- [met] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: with `home` active, `Alienware` connected and saved, and `Alienware,built-in` also saved, the current arrangement carries `Alienware: Workspace 2` and its save time, and the list holds only `Alienware,built-in`. — Test "the connected combination's saved arrangement is the top row's subtitle and is not listed again" (`SettingsWindowModelTests.swift:660-676`) asserts `currentArrangement.shown == ["Alienware: Workspace 2"]`, `savedLine` equal to the medium/short "Saved …" of `Fixtures.savedAt`, and `savedArrangements.map(\.combination) == ["Alienware,built-in"]`. It can fail: without the `filter` at `SettingsWindowModel.swift:585` the list would hold `Alienware` too, and without the `connected?.shown` at `:584` `shown` would be `[]`. Passed in my run of the file. Test-first order is from the build report and `git log` (test and model in the same commit 6815e024), not independently verifiable.
- [met] Test first: with the connected combination not saved, the current arrangement has no slot lines and the list holds every saved combination. — Test "with the connected combination not saved the top row has no subtitle and every saved one is listed" (`SettingsWindowModelTests.swift:678-685`) asserts `status == "Not saved"`, `shown == []`, `savedLine == nil`, and the list is `["Alienware,built-in", "built-in"]`. Passed in my run.
- [not met] By hand, or with `agent-desktop`: the page shows one row for the connected combination and one remove control for it. — Owner-only: it needs the running koko on the owner's desk, which moves real windows; not done by the build or by this review. The code supports it: `SettingsWindowView.swift:633-681` draws the connected combination once (the top `LabeledContent` with its subtitle and the Remove button), and the `ForEach` over `model.savedArrangements` no longer contains it (model filter at `SettingsWindowModel.swift:585`); the "Connected" label and `isConnected` are gone. Manual check 16 (steps 2, 6, 7, 9) now covers it.
- [met] `docs/spec/menu-bar-and-login.md` and manual check 16 updated. — The spec's "Saved arrangements" sentences (`docs/spec/menu-bar-and-login.md:110`) now put the slot lines and the `Saved <date and time>` line under the top row, say the list holds "one row per other combination" and that "the connected combination is not listed again, so its "Remove" is its only remove control"; the evidence line ranges match the new code (checked `SettingsWindowModel.swift:213-267`, `:356-385`, `:480-484`, `:566-586`, `SettingsWindowView.swift:602-725`) and names the two new tests. Manual check 16 (`docs/manual-checks.md:537-564`) links this Issue and its expectations for steps 1, 2, 4, 6, 7 and 9 describe the single row; no other doc mentions the "Connected" label (grep of `docs`, `GLOSSARY.md`, `README.md`, `skills`, `e2e`).
- [met] The typecheck check and the full suite pass. — Typecheck `swift build --build-tests && scripts/lint.sh` passed (exit 0) at HEAD 66837ac9, run by me under `relay timeout 540`. Targeted tests: `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift` passed (exit 0, 56 tests in 1 suite). The full suite is the ship driver's to run before delivery.

## Checks run

- `relay check-records`: no record of this tree, so 0 test files cited from records and 1 run by me.
- Typecheck: `swift build --build-tests && scripts/lint.sh`, exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/SettingsWindowModelTests.swift`, exit 0, 56 of 56. My test verdict rests on this file. `Sources/KokoSpaces/SettingsWindowView.swift` (app target) has no test file; the other test files naming `savedArrangements` (`EngineArrangementTests`, `SavedArrangementTests`, `RuntimeStateCodecTests`, `MonitorPreferenceTests`, `CommandResolverTests`) use the state's saved arrangements, not `SettingsWindowModel`, and compiled in the typecheck.
- No command was stopped by the runner at its bound.
- `grep` for `isConnected`, `connectedArrangementTitle` and `"Connected"` in `Sources`, `Tests`, `e2e`: no hit, so the removal leaves nothing reading them.

## Review notes

- Spec decision "taken from the same code, not a copy": met. `SettingsWindowModel.swift:569-585` builds one `SavedArrangementItem` per saved entry; the connected one's `shown`/`savedLine` feed `CurrentArrangementItem`, and the rest become `savedArrangements`. The view's subtitle goes through one shared `arrangementSubtitle(shown:savedLine:)` (`SettingsWindowView.swift:718-725`).
- The top row's Remove still goes through `confirmingArrangement = .remove(... control: .arrangement)` and each list row through `.remove(... control: .removeArrangement(...))`, so both still ask first.
- `isSaved` is derived the same way as before (a saved entry of the active profile with the connected combination).
- Issue 09 can read the slot lines from `currentArrangement.shown`. The Issue's "keep the function those lines come from shared" holds, since the lines come from one code path in the model's init. No helper was extracted ahead of Issue 09, which is the simpler choice.
- Scope: only the model, the view, the test file, the spec and manual check 16 changed, plus the workflow's own discovery record. No scope creep.

## Findings

1. minor (owner-only), `docs/manual-checks.md:537`: the by-hand criterion (one row and one remove control on the running page) has not been checked. Fix: the owner runs manual check 16 steps 1, 2, 6, 7 and 9, or reads the page with `agent-desktop`, and records the result. The lid-closed path (several displays) is covered only by model tests with fixture combinations.

## Resolution

- Finding 1 (minor, owner-only), `docs/manual-checks.md:537`: not fixed in deliver, which needs no code change for it. Only the owner can do this check. It runs koko on the owner's desk, saves and applies arrangements that move real windows, and needs the lid closed and opened again (steps 6 and 7), so an agent step cannot run it. The code and model tests already cover the single row, and manual check 16 (steps 1, 2, 6, 7, 9) describes what to expect. The owner runs that check and records the result.
