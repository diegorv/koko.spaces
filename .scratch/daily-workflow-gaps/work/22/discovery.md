# Issue 22 discovery

## What was tried

- Core, fixture A to "below" (AW2724HF at (0,956), visible (0,1040,1920,930)), GitHub Desktop and Notes on the AW2724HF, Chrome in hidden Workspace 3: the switch before the change's observation, between two observations, after it; parked windows moved by macOS or not. All six pass: `shown` becomes 3 and the old windows park at the new corner. The switch rule and the re-assert are not at fault (as the Issue expected for `switchToNumber`).
- The window's diffs (`11c065d..c3f9757`): Issues 13, 14, 16, 17 change only settled observations (`followMove`, `keepBelowBar`, `doesNotFit` all need `isSettled`); a display change's observation is not settled. Issue 15 makes each restore read the frame and the displays first (more AX calls per restore). No diff changes `desk.shown`, the dispatcher or the scan.
- Engine (`EngineEveryDisplayTests`, `FakeWindowSystem`, `FakeScheduler`): two orders lose the switch, both reproduced by failing tests:
  1. **The switch before the change's observation** (the change's scan read the new displays, the switch reaches the core first): the change's re-assert parks the AW2724HF's old windows at the new corner, but `Engine.process` dispatches an `observed` event's parks of windows parked before it through `dispatchReparks`, which drops a park whose window has a move pending or landed after the observation was taken (`EffectDispatcher.swift:118-119`). The switch's park at the old arrangement's corner (1677,-1) wins: in "below" that point is on no display.
  2. **A scan with an activation straddling the switch**: GitHub Desktop has the keyboard on the AW2724HF; a trigger asks for a scan with an activation (`requestScan(thenActivate:)`), the scan reads GitHub Desktop in front with window 31 focused, the switch reaches the core, then the scan's `activated` names 31, now parked: `activate` branch 4 switches the AW2724HF back (`WorkspaceState+Activated.swift:54-56`). `shown` keeps the old number, and the switch-back's restores replace the pending parks: nothing moves. This matches the hand check (no park seen, `shown` unchanged, ⌃⌥⌘3 with GitHub Desktop focused). The spec lists it as a known limitation (`docs/spec/switching-and-show-all.md:230-231`); a display change makes scans slow and triggers many, which widens the window.

## Plan

1. Tests first in `Tests/KokoPlatformTests/EngineEveryDisplayTests.swift`: (a) `@Test(arguments:)` over the three orders × either display; (b) the straddling activation on the AW2724HF. `OwnerDisplays.below` in `Tests/KokoPlatformTests/Support/OwnerDisplays.swift`.
2. `Sources/KokoPlatform/Engine/Engine.swift:282-288` (`process`): an `observed` event that is not settled (displays changed, or a re-assert pending) has no re-parks: its parks are dispatched as `dispatch` does, so the newest park replaces the pending one. `hasSameDisplays(as:)` becomes `package` (`WorkspaceState+Observed.swift:220`).
3. `Engine.swift` and `Engine+Observing.swift:25-43`: the post-scan `activated` carries the number of events handled when its scan was asked for. `process` hands the core no such activation when it names a window koko parked since then by an event other than an observation (a switch, a send...): the scan read it before koko's own move. Every other activation (`send`, focus-change triggers, direct `process`) is unchanged.
4. Specs: `docs/spec/displays.md` (a switch right after a display change acts on the display it names; evidence; multi-display status), `docs/spec/switching-and-show-all.md` known limitations at :230-231.

## Prior-art tests

`EngineEveryDisplayTests` "⌘Tab to a parked window shows its workspace…" (held scans, running loop), `EngineDispatchTests` re-park cap tests (`reparkCapped`).

## Risks

- Neither order is confirmed as the Mac's cause: no trace of activations was taken. The manual check (criterion 6) decides; it is left for Issue 20's session.
- A ⌘Tab to a window a switch parked during that same scan no longer switches back (by design); a second ⌘Tab does.
- Not caught: a scan asked for after the switch (koko's own focus makes the new app post a focus change) that still ends before macOS reports that app in front. Catching it needs the time koko's focus landed, not tested here; it stays a known limitation in `docs/spec/switching-and-show-all.md` and is the next order to look at if the Mac check still fails.
- Display-change re-asserts no longer count toward the re-park cap.

## Defaults taken

- "Either display": the orders test switches the AW2724HF and the MacBook; the activation test only the AW2724HF, the hand check's case.
