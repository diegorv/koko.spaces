VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | 66c9edf reorders the fixture in `Tests/KokoCoreTests/DebugWindowListTests.swift:23`: the unnumbered "Scratch" (Terminal 12) is appended before workspace 2 "Code" (Finder 21). Array order gives 11, 12, 21; app-only order gives 11, 12, 21 by Terminal-then-finder; the expected number-first order is 11, 21, 12, so the test now tells them apart. I re-ran the first review's own mutation in a `git archive HEAD` scratch copy (sort changed to `($0.1.app, $0.1.windowID) < ($1.1.app, $1.1.windowID)`): `swift test --filter DebugWindowListTests` exit 1, failing at `DebugWindowListTests.swift:55`. Unmodified worktree: 4 passed. The expected rows were changed only to the new fixture; no assertion was removed, and `rows.count == state.windows.count` and `expectInvariantsHold` stay. The fixture comment was updated to match. |
| 2 | minor | resolved | 32e8a96 takes the review's third option: the doc comment on `frontmostWindow(answers:)` in `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:65-72` now says the read runs after the scan, outside its deadline, and can add up to the messaging timeout (SW-6). Comment only, no behavior change. |
| 3 | nit | resolved | aca460b moves `HotkeyRegistration` unchanged to `Sources/KokoPlatform/Hotkeys/HotkeyRegistration.swift`; `HotkeyRegistry.swift` now declares only `HotkeyRegistry`. Same module, same `package` access, so no import changes; the build passes. |
| 4 | nit | rejection stands | The finding itself asked for no change; the trust-edge stop belongs to the services in later Issues. |

## Acceptance criteria re-checked

- [met] Debug window list model tests: one row per tracked window with app, title, CoreGraphics window id and workspace name, ordered by workspace number, then app. — `DebugWindowListTests.swift` checks the four fields per row and one row per tracked window. The number-first order is now pinned: an app-only sort fails the test at line 55 (mutation run in this re-review), and app-then-id order inside one workspace is checked by `[41, 31, 32]`. 4 passed.

## Findings

None open or new.

## Checks run in this re-review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each read from its own exit status, all exit 0:
  - `Tests/KokoCoreTests/DebugWindowListTests.swift`: 4 passed
  - `Tests/KokoPlatformTests/DebugProbesTests.swift`: 10 passed (uses `HotkeyRegistration`)
  - `Tests/KokoPlatformTests/ProbeTextTests.swift`: 4 passed
  - `Tests/KokoPlatformTests/EngineTests.swift`: 5 passed
  - `Tests/KokoPlatformTests/EngineTrustTests.swift`: 6 passed
- Mutation: app-only sort in a scratch copy fails `DebugWindowListTests` (exit 1).
- Scope: the fix diff (`7117422..HEAD`) touches only the test fixture, one doc comment, the protocol move and the review record. No source behavior changed, no test weakened.
- The full suite was not run; that is deliver's job. Nothing live was checked (LiveWindowSystem change is a comment).
