# Issue 38 discovery

Live run 2, run 8: step 23's close of Chrome-A timed out with the CG entry off screen; the teardown's
`kh windows close` then said "not found" (AX had no such window). Same shape as Issue 37's item D
(`work/37/discovery.md`), which only changed the message.

## What kh already exposes

- `onscreen` per window: `e2e/native/kh/Windows.swift:17,23,35` (`kCGWindowIsOnscreen`), typed at
  `e2e/src/drivers/kh-types.ts:16`. Nothing to add.
- The app's AX windows with their CG ids: `kh app unsaved --pid` (`e2e/native/kh/Apps.swift:65-86`, reads
  `kAXWindowsAttribute`, ids by `axWindowID`), already in `AppsKh` as `appUnsaved`. No new kh command.

## Files that change

- `e2e/src/drivers/apps.ts:231-253` (`closeWindow`): one `isClosed` probe: gone from the CG list, or not
  `onscreen` and no AX window of its pid with that id. Used for the "already gone" check before the close
  (:237) and for the wait after it (:239). The message after the cap stays as it is.
- `e2e/src/drivers/apps.test.ts`: the fake desk gets `ax?: boolean` on `FWin` (`appUnsaved` lists only AX
  windows) and a `closeDropsAx` set (close orders out and leaves AX, CG entry kept). Two tests, named as the
  Issue asks.

The step-23 close (`day-01-morning-the-coding-desk.scenario.ts:1187`) and the teardown's Chrome close
(`safety/restore.ts:410`, wired to `apps.closeWindow`) both call `apps.closeWindow`, so they get the rule
with no change of their own. `fakes.ts`' FakeRun has no `closeWindow` and needs none.

## Plan

1. Discovery commit.
2. Tests in `apps.test.ts` (red), then `closeWindow` (green). Commit.
3. Targeted checks: typecheck (`swift build --build-tests && scripts/lint.sh`, `bun run typecheck`), `apps.test.ts`.

Prior art: `apps.test.ts:530` (the `closeOrdersOut` case and the 10 s Chrome cap).

## Defaults taken

- c27 is untouched: koko's state stays the oracle (criterion 2).
- An AX window whose id reads null is not counted as the closed window (it cannot be matched).

## Risks

- If Chrome's AX list ever drops a window that is only on another Space, the suite would call it closed.
  koko's c27 would still catch a window koko keeps.
- Verified on fakes only; Issue 09's next live runs are the proof.
