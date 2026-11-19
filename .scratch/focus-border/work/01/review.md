VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [not met] The tests fail first, then pass; every other existing test passes unchanged. — The new tests pass (ActivatedTests, FocusBorderModelTests, FocusBorderSettingsTests and RuntimeStateCodecTests all exit 0 when I ran them). But an existing test now fails: `scripts/test-file.sh Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` exits 1 on the branch and exits 0 on main a65a506. The failures say "seed 42, step 4, appActivated: the last runtime state written is not the Engine's state" (seeds 1 and 20261117 fail the same way, at focusChanged and appActivated steps). The build report ran only KokoCore suites, so it missed this. See finding 1. I could not check the red-first claim myself: the commits put the tests and the code together.
- [not met] With `focusBorderColor` set, the focused zoned window has a border in that colour, `focusBorderWidth` points wide (4 when unset); a free window, Spotlight and an untracked window have none. — The code supports it. `FocusBorder.swift:35-41` sets `borderWidth = width` and the parsed sRGB `borderColor`. `FocusBorderSettings.width` falls back to 4, and FocusBorderSettingsTests covers this. `FocusBorderModel` gives nil for a free window, an untracked window and no window (FocusBorderModelTests, "a focused free window, an untracked window and no window have no border"). The panel sits at `.floating`, below Spotlight. Nobody has checked the result on screen yet; that is the owner's hand check on the Mac (SW-24), which deliver reports.
- [met] With no key set, nothing is drawn. — `KokoSpacesApp.swift:44-52` builds `FocusBorder` only when `FocusBorderSettings.color(fromDefaultsValue:)` returns a colour. With no key, it returns nil (FocusBorderSettingsTests, the `nil` row of "no value, garbage or a non-string value is no colour"). So no panel is created and no service is added. The owner can still confirm this on the Mac.
- [not met] The typecheck check and the full suite pass. — The typecheck passes: `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The full suite is deliver's to run, but the targeted tests already fail: EngineRandomSequenceTests exits 1 (finding 1). That file tests the Engine's write-before-effects contract over the `WorkspaceState` this branch changes.

## Findings

1. **blocker**: `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:22`. `focusedWindow` is kept out of `state.json` (CodingKeys) but not out of `runtimeStateChange`. The Issue asks for it to be runtime only "like `drag`". `drag` is kept out in two places, `CodingKeys` and `persistedPart`, and the branch did only the first.
   - Effect: every `activated` that changes only `focusedWindow` counts as `.other`. Before, such an event (focus moving to an untracked window, or to a window that was already its workspace's `lastFocused`) counted as `.none`. Now the Engine writes `state.json` and the bar snapshot, and waits for the write before dispatching effects (`Engine+RuntimeState.swift:37-40`), on every such focus change.
   - The same mismatch breaks EngineRandomSequenceTests. The written state decodes with `focusedWindow == nil` while the Engine's state has one, so `RandomEngineRun.check` reports "the last runtime state written is not the Engine's state".
   - Fix: add `state.focusedWindow = nil` to `persistedPart`. Add a KokoCore test that two states differing only in `focusedWindow` give `.none`, and see it fail first. Then re-run EngineRandomSequenceTests, which should pass without a change to the test. Do not change `RandomEngineRun.persisted` instead: that would hide the extra writes.
2. **minor**: `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:41`. Activating a parked, left-alone member of the active workspace (the `guard ... else { return [] }`) leaves `focusedWindow` on the window focused before.
   - Effect: if that window is a shown zoned member, its border stays while another window has focus.
   - How likely: in practice the scan usually restores the window before the `activated` that follows it (`Engine+Observing.swift:27-33`), so this needs the observation to still see the app hidden.
   - The Issue's rule is the "tracked window that ends up focused". The builder kept the old behaviour so that the "changes nothing" test (ActivatedTests:223) stays as it is, and wrote that default down in discovery.md.
   - Fix: ask the owner whether this branch should set `focusedWindow = window.key`. The model already gives nil for a parked or left-alone window. That test's `expected` would then need the same kind of approved update as the other two pinned tests.
3. **nit**: `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:31`. `relaunch` resets each transient field explicitly (`drag`, `eligibility`, `focusHistory`, `namePrompt`) but not `focusedWindow`. A decoded persisted state already has nil, so this is only about consistency and a non-decoded `persisted` passed in a test. Fix: add `focusedWindow = nil` next to `focusHistory = []`.

## Checks run

- Typecheck: `swift build --build-tests` exit 0 with 0 warnings; `scripts/lint.sh` exit 0.
- Test files my test verdict rests on, each through `scripts/test-file.sh`:
  - pass: Tests/KokoCoreTests/ActivatedTests.swift, Tests/KokoCoreTests/FocusBorderModelTests.swift, Tests/KokoCoreTests/FocusBorderSettingsTests.swift, Tests/KokoCoreTests/RuntimeStateCodecTests.swift, Tests/KokoPlatformTests/EngineRuntimeStateTests.swift, Tests/KokoPlatformTests/EngineBarSnapshotTests.swift, Tests/KokoPlatformTests/EngineObservingTests.swift, Tests/KokoPlatformTests/EngineEffectsTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EngineMenuTests.swift.
  - fail: Tests/KokoPlatformTests/EngineRandomSequenceTests.swift exits 1. The same file on main exits 0.
- I did not run the full suite; deliver runs it.

## Scope and spec

- Every changed source file is in the Issue's Files list. `FocusBorder` follows the prototype: `.floating` level, click-through, non-activating, corner radius 12, grown by half the width, no fade. It has no polling and no per-zone colour. Nothing is out of scope.

## Resolution

1. **blocker, fixed** in a8a8159. `persistedPart` now sets `focusedWindow = nil` (`Sources/KokoCore/RuntimeState/RuntimeStateChange.swift`). New test `a change to the focused window alone is no runtime state change` in `Tests/KokoCoreTests/RuntimeStateCodecTests.swift` failed first (2 issues) and passes now. `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` passes unchanged (3 tests, exit 0); `RandomEngineRun` was not touched.
2. **minor, not changed: left for the owner.** The finding itself asks for the owner's call. Setting `focusedWindow = window.key` in the parked, left-alone branch of `WorkspaceState+Activated.swift` changes the `expected` of the pinned "changes nothing" test in `Tests/KokoCoreTests/ActivatedTests.swift`, and a pinned test changes only with the owner's approval. The current behaviour is the default recorded in `discovery.md:28`; the model gives nil for a parked window, so no border is drawn around the activated window itself. Owner question: should activating a parked, left-alone member of the active workspace make it the focused window (clearing the earlier window's border)?
3. **nit, fixed** in df02f65. `relaunch` sets `focusedWindow = nil` next to `focusHistory = []`. New test `a relaunch starts with no focused window` in `Tests/KokoCoreTests/RelaunchTests.swift` failed first and passes now.
