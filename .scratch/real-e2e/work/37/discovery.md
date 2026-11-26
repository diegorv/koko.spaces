# Issue 37 discovery

Run 7 (`runs/20261126-012204-831c5b3`). No item is a koko bug; all four are on the harness side.

- **A, c8: harness bug.** The owner's GitHub Desktop sat in the MacBook's zone 2 before the run
  (`done/…/backup/rehome.json`: window 425183, Workspace 1, MacBook), so the fresh start made it a member of
  Workspace 1, not 2. `apps.activate` reached koko (`#39 activated … effects 0`, 0.1 s after `kh app activate --pid 67719`).
  koko did what `docs/spec/build-mode-and-templates.md:162` says: a window of the workspace the other display shows
  is focused there, and nothing moves. The step took for granted where the owner had left the window.
- **B, c18/c19: drift.** Step 15 pressed Done before ⌃⌥⌘F1 (`#156 setBuildMode false`, then `#158 putFrontWindowInZone 1`).
  The spec (`build-mode-and-templates.md:133-135`): "build mode is the seat editor"; outside it a zone key only places.
  c17 is right: Claude is free and has no seat in step 14.
- **C, c21: harness bug.** `kh windows list` lists every window (`Windows.swift:239` → `.optionAll`). koko's overlay and
  HUD panels are layer 1000 (`ZoneOverlay.swift:35`, `LiveHUD.swift:74`) and stay in that list after `orderOut`
  (`ZoneOverlay.swift:112,122`): those are the "2 overlay window(s)". **c22, c27, c28: drift.** The drop came
  after `#163 setBuildMode false`, and a drop outside build mode places without seating (same spec lines).
- **D, leftover: harness side, cause not found.** `kh windows close` presses the AX close button by CG id, not by
  index (`Windows.swift:212-216`). Step 23 closed Chrome-A the same way while VS Code was in front, in under 0.4 s.
  At teardown, A2 (430760) and run 6's A2 (430636) were still in the `.optionAll` list after the cap, and both were
  gone later. Nothing in the logs says whether the window was still on screen.

## Files that change

- `e2e/scenarios/day/day-01-morning-the-coding-desk.scenario.ts`
  - step 2 `run` (:279): when GitHub Desktop is not in Workspace 2, `koko send 2 --window` first (setup, noted).
    Then the step reads its frame once it holds still, then ws2Ids and mbBefore.
  - step 15 `run` (:863): ⌃⌥⌘F1 before Done.
  - step 18 `run` (:985): re-assert the MacBook, ⌃⌥⌘M, wait for the panel. If the panel covers Chrome-A's top band,
    AX-move Chrome below it. Then the drag (or the fallback zone key), then Done.
  - c21 (:1010): counts only on-screen layer-1000 windows, 300 ms after Done (the zones stay drawn while building,
    `build-mode-and-templates.md:150`).
- `e2e/src/drivers/apps.ts:243`: the close-timeout message says whether the CG entry is still on screen.
- Tests: `e2e/src/scenarios-test/fixtures.test.ts` (steps 2, 15, 18 and c21, on `FakeRun`), `fakes.ts` (a desktop
  press fake, kh controls/drag fakes, one ordered gesture log), `e2e/src/drivers/apps.test.ts:532,537`.

## Plan

1. Discovery commit.
2. A: fixtures test, then step 2. Commit.
3. B: test for the order of panel presses and keys in step 15, then the fix. Commit.
4. C: tests for step 18's order and c21's on-screen filter, then the fix. Commit.
5. D: apps.test.ts message (red), then apps.ts. Commit. Targeted checks; the Issue's Comments.

Prior art: the `day-01 brings a window …` describe in `fixtures.test.ts:192` (step runs on `FakeRun`), and the
`closeLagMs` case in `apps.test.ts:523`.

## Defaults taken

- Step 2 sends GitHub Desktop only when it is not already in Workspace 2. A setup send is what the spec allows
  ("by koko CLI commands when it is only setup").
- c21's "gone after the drop" becomes "gone after Done", because the drop now happens in build mode.
- D: the fix is only a better message. The cap and the poll stay as they are until a live run shows the cause.

## Risks

- The build panel on the MacBook may still cover every grab candidate. The step then takes its zone-key
  fallback, which also seats in build mode, and c21/c22 come out CHECK, not PASS.
- The fixes are verified on fakes only; Issue 09's next live run is the proof.
