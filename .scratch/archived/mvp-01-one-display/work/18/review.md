VERDICT: APPROVED

## Acceptance criteria

- [met] A reducer test: activating an app whose reported window is parked, while the active workspace has a shown member window of that app, focuses the shown one and returns no restore or park. — `Tests/KokoCoreTests/ActivatedTests.swift:105`, run in both views, expects `effects == [.focus(window: key(3), binding: terminal12)]`, membership unchanged and window 11 still parked; passes.
- [met] A reducer test: activating a parked window when the app has no shown window here returns the same effects as switching to its workspace, followed by focus on that window. — `ActivatedTests.swift:126` compares `effects.dropLast()` with a real `switchTo(workspace1)` minus its focus, and the last effect is `.focus(key(2), mail31)`, the activated window and not workspace 1's previous most recently focused member; passes.
- [met] A reducer test: in the building view, activating a parked window of another workspace makes it a member of the active workspace with a free placement at its last shown frame, restores it, and removes it from the other workspace. — `ActivatedTests.swift:149` checks the single restore, the membership of both workspaces, `.free(frame: mailFrame, display: main)`, that no placement is left in any of workspace 1's arrangements, and that the view stays building. `:171` covers the old workspace's `lastFocused`; passes.
- [met] Reducer tests: a minimized member of a non-active workspace observed restored switches the desk to its workspace (the same effects as switching there, then focus on it) and is not parked; a minimized member of the active workspace observed restored clears its left-alone state and, when it is shown, returns no effect; a parked member of the active workspace whose app is unhidden is restored to its placement, so invariant 4 holds. — `Tests/KokoCoreTests/LeftAloneComebackTests.swift:73` covers normal and building views, with the button up and down, compared against a real `switchTo`. `:99` covers the active member: no effect, left-alone cleared. `:121` restores to a zone placement (`rightHalf`), not to the last shown frame, and checks the invariants; all pass.
- [met] The random-sequence generator no longer filters out switches that leave a left-alone window out of place (`keepsLeftAloneWindowsInPlace` in `Tests/KokoCoreTests/Support/RandomEvents.swift`, Issue 10). — The function and all four of its call sites (switchTo, newWorkspace, switchToNumber, cancelNewWorkspace) are removed in the diff; `grep -rn keepsLeftAloneWindowsInPlace` over `Tests` and `Sources` finds nothing.
- [met] Reducer tests: activating an untracked window changes nothing; activating a shown member only updates the most recently focused member. — `ActivatedTests.swift:90` covers three untracked cases (nil window, unknown id, unknown pid) with `state == before`. `:67` compares the whole state against the expected `lastFocused` and `focusHistory`; passes.
- [met] An Engine test: after a switch, the activation caused by koko's own focus effect produces no further switch. — `Tests/KokoPlatformTests/EngineDispatchTests.swift:242` replays the post-scan activation and the focus-change activation after `switchTo(1)`, then checks that no new window-system call was made and that the desk stays on workspace 1; passes.
- [met] The random-sequence generator includes activations of shown, parked and untracked windows in both views, and left-alone windows coming back, and the invariants hold. — `RandomEvents.activated(_:)` aims part of its activations at parked windows (some of an app shown here), and `bringBackOneLeftAloneWindow` brings windows back. The guard at `Tests/KokoCoreTests/RandomSequenceTests.swift:203` runs 3 seeds × 8,000 events and requires every view × kind and every branch outcome, plus both comeback kinds, with `invariantViolations()` checked after each event; passes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me. Every targeted test file passes (list below). The full `swift test` is deliver's to run.

## Findings

1. **minor**, `Sources/KokoPlatform/Engine/EffectDispatcher.swift:108-113`: a comeback switch's parks still go through the re-park skip rules, so one can be dropped and the window stays on screen while the state says it is parked.
   - The fix treats only restores as non-re-parks. But a comeback switch also returns first-time parks of the workspace being left, and those still go through the "pending move" and "landed at or after the observation" skips and count against the re-park cap.
   - Reproduced with a temporary probe in `EngineDispatchTests`, since reverted:
     1. Workspace 1 holds windows 11 (minimized) and 12. Workspace 2 holds Notes window 21.
     2. Switch to 1, then back to 2.
     3. Un-minimize 11 and observe.
   - Result: the desk goes to workspace 1 and the state has 21 parked, but the window system never parks 21. `frame(of: 21)` stays at `notesFrame`, and the calls end with `restore(12), focus(11)`, with no `park(21)`.
   - In practice this needs a recent or pending move of the window: a slow app's lane, or a switch that landed during the scan. The next observation re-parks the window as escaped, so it recovers, but it uses up re-park budget.
   - The doc comment at `:94-97` says the desk always follows, which is not quite true.
   - Fix: apply the skip rules only to the observation's escaped re-parks. For example, have `observe` return the comeback effects apart (or have the Engine dispatch them through `dispatch`), and add an Engine test like the probe.
2. **minor**, `Sources/KokoPlatform/Engine/Engine+Observing.swift:29` together with `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:33-39`: stale activations, which the build report and discovery already list as a risk.
   - Now that branches 3 and 4 act, a post-scan `activated` whose observation was taken before a switch can name a window the switch just parked. It then switches back (normal view) or pulls the window into the build (building view).
   - Example: ⌘Tab to Mail, then ⌃⌥2 before the scan returns.
   - No test covers it, and it was not checked live.
   - Fix, if it shows up in use: have the Engine drop the post-scan activation when a switch was processed after its scan started. Otherwise record it as a known limitation in the ledger or the Issue's comments.
3. **minor**, `Tests/KokoCoreTests/RandomSequenceTests.swift:250`: `switch event { … default: break }` over `Event`, an enum with associated values, breaks SW-40 (`docs/swift.md:110`: switch exhaustively, without `default:`). A new event case would be skipped by the counter without anyone noticing. Fix: use `if case .activated(let pid, let focusedWindow) = event { … } else if case .observed = event { … }`, or list the remaining cases explicitly.
4. **nit**, `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:97-100,135`: a comeback switch also runs while the left mouse button is down, so it can park a window being dragged in the old workspace. The drop is harmless: `drop()` requires a shown member of the active workspace. The builder already noted this. This is a reasoned trade-off against invariant 4, but it should be in the Issue's comments or the ledger, so the Story 55 exception ("nothing is pulled from the user's hand") is on record.
5. **nit**, `.scratch/mvp-01-one-display/work/18/discovery.md` ("Files" and "Plan" steps 2 and 4): says the comeback tests go in `ObservedTests.swift`, but they are in the new `LeftAloneComebackTests.swift`. A record-only mismatch.

## Checks run (by me, each exit status read on its own)

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, all exit 0:
  - Core: ActivatedTests (7), LeftAloneComebackTests (4), RandomSequenceTests (4), ObservedTests (29), SwitchTests (7), InvariantTests (14), BuildModeTests (14), NewWorkspaceTests (13), SendTests (8), DropTests (8), RelaunchTests (15).
  - Platform: EngineDispatchTests (10), EngineEffectsTests (4), EngineObservingTests (6), EngineTests (5).
- The test verdict rests on these files: the ones the diff adds or changes, plus the suites of `WorkspaceState+Activated/Observed/Switch` and of the Engine dispatcher.
- Probe for finding 1: a temporary test in `EngineDispatchTests.swift`. It failed as described, and the file was restored with `git checkout`.
- Full suite not run: deliver runs it.

## Scope and spec

- No scope creep. The `Engine.swift` change is a comment only. `switchDesk(to:)` and the dispatcher change are needed for the comeback ordering.
- Defaults that narrow the spec's `observed` wording are reasonable and documented in discovery.md:
  - A comeback switches the desk only when the window is out of place.
  - A comeback switch ends build mode, per the Issue's "as branch 4 would".
- Branch order matches the spec's "Core rules" table and OQ-2.

## Resolution

1. Fixed. `EffectDispatcher.dispatchReparks` now takes `wereParked`, the windows parked before the observation (the Engine reads them from the state before the event). Only parks of those windows are re-parks and go through the pending-move, landing and cap rules; a comeback switch's first-time parks of shown windows are queued like `dispatch` queues them. New Engine test in `EngineDispatchTests`: "a window restored from the Dock parks the workspace it leaves even when that workspace's moves landed late" (the reviewer's probe); it failed before the fix and passes after. Doc comments in `EffectDispatcher.swift` and `Engine.swift` updated.
2. Not fixed in code; a known limitation, to go in the Issue's comments at delivery. A stale post-scan activation needs a ⌘Tab and a workspace switch within one scan, nothing shows it in use yet, and dropping it would add switch tracking to the Engine's scan path.
3. Fixed. The `switch event` in `RandomSequenceTests.swift` lists the remaining `Event` cases instead of `default:`.
4. An exception to Story 55, to go in the Issue's comments at delivery.
5. Fixed. `discovery.md` names `LeftAloneComebackTests.swift`.
