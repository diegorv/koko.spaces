# Discovery: Issue 02, useful event lines persist and noise stays in debug

Read: the Issue, `spec.md`, `docs/swift.md` (SW-28, SW-40, SW-43), `docs/decisions/open-questions.md`, `docs/decisions/ux-decisions.md`. No GLOSSARY entry or ADR is touched. No Issue of this feature has a work folder yet to copy from.

## Files that change

- `Sources/KokoPlatform/Engine/EventLogLine.swift`: add `level(for:shownChanged:displaysChanged:) -> OSLogType`. Pure, next to `processed`.
- `Sources/KokoPlatform/Engine/Engine.swift:413`: `logger.log(level:)` with `level(for:)`; `shownChanged` is `before.desk.shown != state.desk.shown`.
- `Sources/KokoSpaces/AppDelegate.swift:43`: url line, `.notice`.
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:137`: hotkey line, `.notice`.
- `Sources/KokoPlatform/HUD/LiveHUD.swift:50`: announce line, `.notice`, text stays private.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:128` and `:133`: dropped park, `.notice`.
- Lifecycle, `.info` to `.notice`: `KokoSpacesApp.swift:82, 97, 108`; `Engine+Trust.swift:20, 28`; `LiveCommandSocketServer.swift:99, 120`; `SingleInstance.swift:15`; `TCCAccessibilityEntryResetter.swift:19`.
- `Tests/KokoPlatformTests/EventLogLineTests.swift`: new `level` tests only; existing expectations untouched.
- `docs/spec/persistence-and-recovery.md:232-245`: the "Event log" passage, plus its Evidence line (`EventLogLine.swift` and `Engine.swift` line numbers).

## Plan (smallest change that meets the criteria)

1. Red: add the `level` tests from the Issue checklist; `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift` fails to compile (`no member 'level'`).
2. Green: `level` is `.notice` when `shownChanged || displaysChanged`; otherwise `.debug` for `launched`, `observed`, `parkLanded`, `activated`, `pointer`; otherwise `.notice`. The switch lists every `Event` case, no `default:` (SW-40).
3. Call sites and lifecycle lines as listed above; `logger.info` becomes `logger.notice`.
4. Doc passage: persisted (`.notice`) versus streamed (`.debug`), `log show` for kept lines, `log stream --level debug` for all.
5. Targeted checks: `swift build --build-tests && scripts/lint.sh`, then the test file.

## Prior art

`EventLogLineTests` already builds `processed` cases with the shared `laptop`, `above`, `one`, `two`, `three` values. The new tests copy that shape and use `#expect`.

## Risks

- `docs/manual-checks.md:337` says `log stream --level info` for the events check. After this change its noise lines (`activated`, `pointer`, unchanged `observed`) are `.debug` and will not show at that level. The file is outside this Issue's list, so it is flagged, not edited.
- No test reads the unified log (SW-24). The levels are checked by the pure function and by reading each call site.
- The e2e lockfile (`e2e/bun.lock`, version 2) is rejected by the local bun 1.3.14. This Issue touches no e2e code and e2e runs only in the ship driver's full suite.

## Defaults taken for open questions

None open in the Issue. Two readings settled by the Issue text: `KokoSpacesApp.swift:82` ("another copy asked koko to show itself") counts as a lifecycle line, since the Issue lists that line; and `move` in the workspace list covers both `moveShownWorkspace` and `moveWorkspaceToDisplay`, both `.notice`.
