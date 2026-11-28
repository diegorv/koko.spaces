VERDICT: APPROVED

Independently re-reviewed the changes since `060435ac` through `0b68d102`.

## Previous findings

| Prior finding | Disposition | Evidence |
| --- | --- | --- |
| None | Approved | The dispatcher, pointer acceptance and invalidation-before-persistence sequence are unchanged in this round. Pointer and dispatch regressions passed. |

## Acceptance criteria

- [met] Start with a regression proving the target's old move is pending, not executing, behind a gated call; accept a free drop through Engine pointer handling, drain and assert the old target move never reaches the window system. — 01819509 precedes the fix. EngineDispatchTests holds the first Terminal operation, queues another for the second window and releases the lane while the drop state write is held. The fake never receives the obsolete target restore.
- [met] Supersede obsolete pending work before the accepted intent's persistence await can let that work escape. Keep physical replacement effects ordered after required persistence. — The reducer identifies the accepted key at the free-placement branches. Engine discards only its queued move before awaiting persistence. The over-bar case checks that its corrective restore is dispatched after persistence.
- [met] Preserve the dropped physical frame, recorded shown frame and free placement; subsequent observations and an away/back switch retain the accepted placement. — The Engine integration checks the fake physical frame, a stale observation, a later fresh observation, the recorded placement and visibility, and the frame after switching away and back.
- [met] Cover effect-free free resize and cross-display free placement where they use the same acceptance contract; unaccepted gestures do not invalidate work. — The tests cover a Shift move, free resize and cross-display move. An ordinary click keeps the queued restore. The admission decision is attached to the actual accepted branch.
- [met] Preserve unrelated windows' effects, current-operation completion, snap/bar-correction replacement effects and pending/current/landed-move observation protections. — Filtering applies to the moved window only and retains other moves and focuses. The timestamp prevents a scan begun before the free drop from overwriting the accepted placement. Existing snap and dispatcher controls passed.
- [met] Document and test the distinction for an already-started move. Do not silently expand this ticket into corrective convergence for in-flight native operations. — The integration control deliberately starts a native move in the fake first and verifies it completes. The documented guarantee concerns moves still pending.

## Findings

No open or new findings.

## Verification

I independently ran 380 Swift tests in 12 suites at this tree. The selection covered Gather, seat and command resolution, pointer/dispatch, Engine requests/settings/runtime/variants, relaunch, mirror recovery and live settings files. All passed. No Swift files were cited from relay records. Configured Swift build with tests, repository lint, TypeScript and diff checks passed.

Owner live E2E sign-off is pending for the scenarios listed in the issue.
