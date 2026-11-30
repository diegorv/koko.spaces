# Discovery: Issue 01, quitting koko saves the connected combination's arrangement

## Files that change

- `Sources/KokoCore/Events/Event.swift:187`: `case quit` becomes `case quit(at: Date)`; the save needs the wall-clock stamp `saveArrangement(at:)` takes, and the core has no clock.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:203`: passes the time to `quit(at:)`.
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:211`: `quit(at:)` calls `saveArrangement(at:)` before `restoreEveryParkedWindow()` when `savedArrangement != nil` and `!windows.isEmpty`.
- `Sources/KokoPlatform/Engine/Engine.swift:326` (`quit()`): sends `.quit(at: wallClock())`; `:477` (the `.quit` branch of `process`) logs the saved combination on the termination logger when `savedArrangements` changed.
- `Sources/KokoPlatform/Engine/Engine+Termination.swift:8`: the logger loses `private` (or gets a small helper) so the quit branch can use it.
- Call sites of `.quit` as a value in tests (`RelaunchTests`, `ShowAllTests`, `MembersOnEveryDisplayTests`, `DisplayChangeKeepsWorkspacesTests`, `RandomEvents`, `EngineDispatchTests`, `EngineRelaunchResolutionTests`, `EngineRuntimeStateTests`, `EventLogLineTests`): `.quit(at: Fixtures.savedAt)` or a fixed date. Patterns `case .quit` keep compiling.
- Docs: `.scratch/archived/display-profiles/spec.md:17`, `:26`; `docs/spec/displays.md:39` ("only another save replaces it"); `docs/spec/persistence-and-recovery.md:43`, `:51` (quit and logout); `docs/manual-checks.md` gets section 20.

## Plan

1. Core tests first in `Tests/KokoCoreTests/SavedArrangementTests.swift`: a `pessoal` profile with `externo 01` = AW2724HF, save `built-in,externo 01`, switch the AW's workspace, put a window in a zone, `quit(at:)`; the saved arrangement equals a copy's `saveArrangement(at:)` at that moment. Then: an unsaved combination stays unsaved; no active profile changes nothing.
2. Platform tests in a new `Tests/KokoPlatformTests/EngineQuitSavesArrangementTests.swift`, with `LiveRuntimeStateFile(folder:)` in a temp folder (as `VariantMirrorRecoveryTests`): `engine.quit()` (menu Quit's path, `NSApplication.terminate` lands in `terminate`, which calls `quit()`) and `engine.terminate(reply:)` (logout) each leave the updated saved arrangement and `cleanShutdown == true` in the file.
3. Implement, then update docs and the manual check.

## Prior art

- `SavedArrangementTests` fixtures (`state(_:active:profiles:)`, `Fixtures.savedAt`).
- `EngineArrangementTests.launchedEngine` (wall clock, profiles in settings) and `VariantMirrorRecoveryTests` (live `state.json`).

## Risks

- Changing `Event.quit`'s shape touches many test call sites; mechanical only.
- `restore`/`activateVariant` are not run by the save; `saveArrangement` moves nothing, so the quit's restores are unchanged.

## Defaults taken

- The quit save replaces only the saved arrangement; it does not replace the app rules as the CLI's save does. The Notes say it reuses `saveArrangement()` and stores what the CLI's save stores of the arrangement; settings.json is not part of the quit's writes.
- "The desk has no window" is checked in the core (`windows.isEmpty`), as the CLI resolver refuses it.
- Log text: `quit saved the arrangement of <combination> in profile <profile>`, public, `.notice`.
