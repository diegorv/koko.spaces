VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `git diff main HEAD -- Sources Tests` is empty, so the code at HEAD is the code on `main`. I read each remapped line there. `WorkspaceState+Switch.swift:163-168` is `frame(of:in:on:)`. `Engine.swift:265-270` is the `.quit` branch. `EffectDispatcher.swift:88-91` is `dispatch`. `WorkspaceState+Relaunch.swift:141-145` is `quit()`. `WorkspaceState+Observed.swift:80` is `isSettled`, `:117-119` is the centre-on-main join check, `:118` is the `contains(center)` line, `:205-208`/`:206-208` is the newcomers `joinActiveWorkspace` loop and `:313-314` is the leaves-for-another-display check. `NamePromptView.swift:51-56` is the focusing `.task`. `NamePromptController.swift:34-45` is the `Observations` loop. I also ran a sweep script (scratchpad, not committed). It took every bare `Name.swift:N` ref on a spec line left unchanged since 2059ad6 and compared the code at those lines between 2059ad6 and HEAD. It found no mismatches. |
| 2 | major | resolved | In `windows-come-and-go.md:67`, the native-tab behavior now includes the parked-member swap at the park point. That matches `WorkspaceState+Observed.swift:139-151` (the `.parked` gone window plus exactly one stray) and agrees with `parking-and-rescue.md`. The evidence at `:69` cites `RescueTests."a parked member whose native tab swaps at its park point is re-bound and stays parked"`, which exists at `Tests/KokoCoreTests/RescueTests.swift:151`. The tab-swap bullet in Multiple displays at `:134` is rewritten. Its claim that a non-main tab is not a swap holds: only `joining` (centre on main) and `strays` (on no display) feed the swap loop, at `:117-122`. That case is marked code only. The running-rescue bullet at `:135` matches the RescueTests rows: "below both displays" with `sideDisplay`, the side-display and outer-edge tests at `:74` and `:89`, and the unplug test at `:104`. It also links to existing headings (`:31`, `:55`) and says no several-monitor hand check exists. |
| 3 | minor | resolved | `grep 'Issue 14'` in `docs/spec/` no longer finds a line that ties Issue 14 to saving or to `settings.json`. README, menu-bar-and-login, persistence-and-recovery and send-and-hotkeys now cite Issue 13, Issue 11 and `.scratch/mvp-02-daily-polish/spec.md:13`. That spec line does list the Settings window's values under `settings.json`. |
| 4 | minor | resolved | The "throwaway" sentences are gone from bar-bridge.md, send-and-hotkeys.md and persistence-and-recovery.md. The cited `LiveSettingsFile.swift:83-89` is the `save` body, with `onDisk.templates = settings.templates` at `:88`. The extra removal in persistence-and-recovery.md is the same kind of narration, and it stays inside `docs/spec/`. |
| 5 | nit | resolved | `windows-come-and-go.md:122` now cites `docs/decisions/mvp-02-scope.md:45-46`. Those lines list missing-app members and reboot/logout re-match as out of MVP 02. |

## Acceptance criteria re-checked

- [met] Every behavior Issues 01–17 added or changed appears in the spec file it belongs to, with its tags and an evidence line whose `file:line` and test names exist on `main`. — The Issue 04 tab-swap change is now in `windows-come-and-go.md:67`, with its RescueTests name (`RescueTests.swift:151`). The 14 bare-filename refs point at the cited code on `main`, read line by line. The sweep found no stale bare ref on a line left unchanged since 2059ad6. The other evidence was verified in the previous review and is unchanged.
- [met] Each touched file's "Multiple displays" section says, for the MVP 02 behaviors, what was and was not checked. — `windows-come-and-go.md:134-135` now covers the tab-swap change and the running rescue. Each bullet names its tests and display counts and says no several-monitor hand check is recorded. The other 17 files were met in the previous review and the fixes did not touch those sections.
- [met] No file outside `docs/spec/` changes. — `git diff --name-only main...HEAD` lists only `docs/spec/*` plus the workflow records `.scratch/mvp-02-daily-polish/work/18/discovery.md` and `review.md`.
- [met] The README no longer says MVP 02 is left out, and states which snapshot the spec reflects. — `README.md:5` is unchanged. Its claim "Evidence lines point at that code" now holds, because finding 1 is resolved. The only README change is the divergence line at `:75` (finding 3).

## Findings

None open or new.

## Checks run

- `swift build --build-tests`: exit 0.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift`: exit 0, 8 tests passed. This is the test file the new evidence cites. The fixes change no source or test file. The full suite is deliver's to run.
