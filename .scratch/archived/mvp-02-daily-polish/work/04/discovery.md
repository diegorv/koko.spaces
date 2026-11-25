# Issue 04 discovery

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:18` (`.observed`): after `observe(observation)`, the observation's strays are rescued with `rescue(observation)`, unless the session is locked or the left button is down (story 55, as newcomers wait).
- `Sources/KokoCore/Workspace/WorkspaceState+Relaunch.swift:82` (`rescue(_:)` doc): it now runs for `observed` too. Its rule is unchanged: untracked, managed, not left alone, centre on no observed display; centred on the main display's visible frame, joins the active workspace free, one `.restore`.
- `WorkspaceState+Observed.swift:4` doc of `observe`: names the rescue that follows it.
- New `Tests/KokoCoreTests/RescueTests.swift` (SW-20 tables): off every display gets a rescue move and joins free; on the side display ignored; a parked member at its park point untouched; button down or locked session waits.
- `Tests/KokoCoreTests/RandomSequenceTests.swift:41` (generator guard): counts rescues while running, so the random sequence is shown to make windows appear off-screen. `RandomEvents.randomFrame` already puts some new windows on no display (within 500 pt of the displays).
- `GLOSSARY.md:203` (Rescue) and `:200` (launch) if they say "at launch only": checked, Rescue's entry is not launch-only; no change expected.

## Plan

1. Discovery; commit.
2. Test first: `RescueTests`; see the rescue row fail; commit with the fix in `handle(.observed)`; run RescueTests, ObservedTests, RelaunchTests, FirstLaunchTests.
3. Random-sequence guard counter; run RandomSequenceTests; commit.
4. Targeted checks (typecheck + lint, the touched test files); commit docs.

## Why in `handle`, not inside `observe`

`relaunch` calls `observe` and drops its effects (`_ = observe(observation)`), then runs its own rescue after `takeVisibilities`. A rescue inside `observe` would join strays there with its restore thrown away. Calling `rescue` after `observe` in the `.observed` case leaves the launch rules as they are. After `observe` the windows it tracks (including tab swaps it re-bound) are skipped by `rescue`'s `isTracked`; windows it forgot for another display have their centre on a display and are skipped too.

## Defaults taken

- "Off every display" differs by rule (review round 1). At launch it stays `rescue`'s centre test (the spec's launch rule). While running (`rescue(_:whileRunning: true)`) a window must lie on no display: its frame overlaps each display by at most a `parkPointTolerance`-thick sliver (`liesOnNoDisplay`). A window at koko's park point keeps a 1 pt sliver on main, so it is still rescued; a window pushed partly past a side display's outer edge, or a member dropped there and forgotten, is not.
- The running rescue skips an observation that is not settled: the displays changed (configuration, main display or a frame) or a desk re-assert is pending (`hasSameDisplays(as:)` and `isDeskReassertPending`, read before `observe`). After a display change only the desk re-assert moves windows; a window still off every display is rescued on the next settled observation.
- Multi-display status of the running rescue: covered by core tests only (side window not rescued, pushed side window not rescued, unplug waits one observation); not hand-checked on the Mac, since the owner has not tested several displays.
- Main display only: a window centred on a non-main display is not rescued (centre on a display) and does not join (existing rule).
- Waits while the left button is down or the session is locked, like newcomers; during show all or build mode it is rescued as a newcomer joins.

## Risks

- A parked window whose native tab swaps while parked: the new id sits at the park point, on no display. `decide` pairs an app's single gone parked window with its single stray (when no new window of that app is centred on main) as a tab swap, so the window is re-bound and stays parked in its own workspace instead of being rescued.
- A window AX lists but CoreGraphics does not is rescued and then forgotten next observation (same as newcomers today).
- An app that ignores the restore leaves the window tracked as shown at the centred frame while it sits off-screen; `windowsLeftAtParkPoint` covers it only when it is at its park point. Not checked on the Mac (SW-24).
