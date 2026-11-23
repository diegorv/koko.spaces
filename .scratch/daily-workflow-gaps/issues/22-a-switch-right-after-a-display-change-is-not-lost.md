# 22: A switch right after a display change is not lost

**What to build:** Found in the hand check of Issues 15–19 on the owner's Mac (2026-11-23, main at c3f9757 installed; see Issue 17's Comments). After the display arrangement changes, a switch of one display is often lost. That covers `koko://switch?number=N&display=<id>` and ⌃⌥⌘ plus a digit with the focus on that display. Nothing moves, no window parks, and `state.json`'s `desk.shown` keeps the old number. A later switch usually works. This makes `scripts/smoke.sh parking` fail in its two "below" arrangements (6 failures: "the second display switched to 3" is false, and the second display's windows are not parked). It will also hit `displays` and `unplug`, which Issues 20 and 21 need. The same parking smoke passed all six arrangements at main 11c065d (2026-11-23 05:19, the full regression recorded in the Comments of Issues 01–13), so this is probably a regression from a commit in `11c065d..c3f9757`.

With this Issue, a switch sent at any time after a display change takes effect on the display it names, as it does with no display change.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift, Tests/KokoPlatformTests/EngineEveryDisplayTests.swift, docs/spec/displays.md

**Blocked by:** none

**Status:** resolved

**Notes:**

What was seen (owner's Mac, MacBook Air 1470×956 and AW2724HF 1920×1080; arrangement A = AW2724HF above at (-242,-1080); "below" = AW2724HF at (0,956), where the Dock moves to the AW2724HF and its visible frame becomes (0,1040,1920,930)):
- With the AW2724HF below, `koko://switch?number=3&display=48BEBDA8-2A72-4FE5-97FA-03C2C311F0BC%230` 3 to 9 s after `displayplacer`: lost in most tries. A 20 s wait did not help (lost 2 of 2). With a 5 s wait: lost 2 of 2. One try in about eight worked: the AW2724HF's windows parked at (1919,1938) and `shown` became 3.
- ⌃⌥⌘3 with the focus on an AW2724HF window (GitHub Desktop, `ax focused` confirmed) in the same state: lost too.
- When lost, nothing moved at all. A 30 ms `probe` trace for 3 s showed every window of the AW2724HF's workspace at its frame, and no park. So either the event is dropped, or its parks are replaced before they land.
- Not specific to "below": back in arrangement A, the first AW2724HF switch right after the change was lost once too.
- Often only the first event after the change is lost. In one run the first event was `koko://switch?number=9` (it should show "No workspace 9"), and no HUD came. The next three switches (the MacBook to 3, the AW2724HF to 3, then to 4) all worked. In another run a first switch was lost and a second one 4 s later worked. In a third run both were lost.
- Side note for the smoke tools: `kk.screens()` maps a probe screen to a koko display key by comparing frames with `state.json`'s `displays`. Right after a change it sometimes found no key, so `state.json` still held the old frames. That suggests koko had not written, and maybe not adopted, the new arrangement yet.

Repro (needs the Mac and `displayplacer`). With koko running in A, the AW2724HF showing a workspace with windows, and a hidden workspace 3:
1. `displayplacer "id:<MacBook> ... origin:(0,0) ..." "id:<AW> ... origin:(0,956) ..."` (take the specs from `displayplacer list`, as `scripts/smoke/displays.py:48-68` does). Wait 5 s.
2. `open 'koko://switch?number=3&display=48BEBDA8-2A72-4FE5-97FA-03C2C311F0BC%230'`, then read `desk.shown` from `state.json` for 4 s (`kk.switch_and_wait`).
3. Put the AW2724HF back to 2, then back in A.

Where to look (hypotheses, none confirmed):
- A display change is noticed through `NSApplication.didChangeScreenParametersNotification`, which asks for a scan (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:59`). If that scan, or the adoption of the new arrangement (`adoptDisplays`, `WorkspaceState+DisplayChange.swift`), lands after the switch, the display change's re-assert may put the desk back. A display configuration seen before uses its stored arrangement (`DisplayChangeTests`). The switch's parks would then be replaced before they land: the dispatcher lets a newer effect replace a pending one (`Engine.swift`, the comment on `process`).
- The core `switchToNumber` path has no settled check (`WorkspaceState+Handle.swift:77-80`, `WorkspaceState+Switch.swift:29-58`). So a loss comes from an observation around it or from the Engine, not from the switch rule.
- The regression window is the code commits of `11c065d..c3f9757`: `aef178a` (Issue 13, a restore clears `barMovedFrom`), `0edbf93` (Issue 14, a free placement follows observed moves except koko's own), `bf62bf2` (Issue 15, the restore plan reads the frame and the displays), `52117b6` (Issue 16, the answer to a restore), `cef145e` (Issue 17), `3cd67d9` (Issue 18), `41216c2` (Issue 19), and the Settings and focus border commits `7038b3c`, `a6bda25`, `700f978`, `412805d`, `897822f`, `d40d8da`, `b2dfd3e`, `78276a7`, `c3f9757`. Issue 14 is the first suspect: macOS moves every window of a display that moves, and those moves are not koko's own. Read each commit's diff for what it does on an observation that also changes the displays.
- The loss is intermittent on the Mac. A single pass at 11c065d could have been lucky, so do not take the window as proven.

Build steps:
1. Discovery: read the window's diffs and the display-change path, and write the most likely sequence in `discovery.md`.
2. Reproduce it in a test before any fix. A core test on fixture A (or an Engine test in `EngineEveryDisplayTests` with `FakeWindowSystem` and `FakeScheduler`) runs a display change to "below" (the AW2724HF at (0,956), its visible frame (0,1040,1920,930)) together with the observation that sees the AW2724HF's windows moved by macOS, in the orders that can happen: the switch before the change's observation, between two observations, and after. Then `.switchToNumber(3, display: AW2724HF)`. It asserts that the AW2724HF shows workspace 3 and that its former windows get parks that are not replaced.
3. If no test reproduces it, do not ship a guess. Stop with `refused: true` and write in Comments what was tried, so the owner can bisect on the Mac: install `11c065d`, then the middle of the window, then the next middle, with the repro above five times at each.

- [x] Test first (SW-20): a core or Engine test reproduces a switch lost after a display change on fixture A ("below" or A), naming the order of events that loses it. It fails before the fix.
- [x] After the fix, a switch of either display sent after a display change, in each order the test covers, takes effect: `desk.shown` names the new workspace, and the display's former windows are parked at its corner and stay parked.
- [x] Guards pass unchanged: `DisplayChangeKeepsWorkspacesTests`, `DisplayChangeTests` (a configuration seen before uses its stored arrangement), `OwnerDisplayChangeTests`, and the `RandomSequenceTests` counters `unplugHides` and `replugRestores` > 0.
- [x] `docs/spec/displays.md` states that a switch right after a display change acts on the display it names, with its evidence (test names) and its multi-display status.
- [x] The typecheck check and the full suite pass.
- [ ] Manual check after install (agent on the owner's Mac, recorded in Comments): the repro above, 5 of 5 in "below" and 5 of 5 in A, and `scripts/smoke.sh parking` passes its six arrangements. This check can run as the first step of Issue 20's session.

## Comments

- 2026-11-23: opened from the hand check of Issues 15–19 (see Issue 17's Comments and Issue 20's Notes).
- 2026-11-23: delivered from branch `issue/22-a-switch-right-after-a-display-change-is-not-lost`. A display change's re-assert parks are no longer capped re-parks, and a scan's activation read before koko parked its window no longer switches the display back; a pending activation keeps when it was first asked for. Engine tests reproduce the lost switch in each order on fixture A to "below"; `docs/spec/displays.md` and `docs/spec/parking-and-rescue.md` updated. Tests: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, full suite at e8bdd13 exit 0 (Swift Testing 309 tests in 40 suites, XCTest 921 tests in 74 suites, nothing failed). Reviews: round 1 CHANGES_REQUESTED (5 findings, all fixed), round 2 APPROVED, round 3 APPROVED. The manual check on the owner's Mac is still open (Issue 20's session).
