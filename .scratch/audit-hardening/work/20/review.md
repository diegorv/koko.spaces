VERDICT: APPROVED

## Acceptance criteria

- [met] A regression gates A before its pending focus starts, accepts a qualifying newer foreground B, drains and proves obsolete focus A is never invoked while required moves still complete. — The integration test holds Terminal's restore, receives a corroborated Notes activation and confirms no queued Terminal focus was issued after drain. The restore reaches its expected frame.
- [met] Handle observation-before-activation with no state delta, cross-app lanes and pending activation of Koko itself. — The confirm-and-save fixture already has Notes in core state before focus could execute. A separate fixture keeps the issued Koko activation and drops a second activation queued on Koko's lane.
- [met] Invalidate pending focus before a persistence suspension can allow it to execute. — Engine.process handles the foreground receipt and discards pending keyboard effects before awaiting persistence. The test releases the restore while the fake state write is held.
- [met] Preserve intended explicit focus/switch behavior across incidental observations, rejected stale activations, background notifications and Koko-generated feedback as defined in Issue 19. — The workspace notification captures order, originating PID and possible feedback before queuing its scan. Coalesced AX scans preserve the candidate. Tests cover older, mismatched and AX-only notices and same-PID feedback with another window.
- [met] Retain latest-focus coalescing and restore-before-focus ordering. An unrelated window move does not incorrectly cancel legitimate focus. — The dispatcher removes queued keyboard effects across lanes. Existing switch coalescing, the unrelated-move case, and required restore assertions passed.
- [met] Exercise Engine and dispatcher integration with deterministic fake services; keep already-issued focus behavior explicitly outside the pending-cancellation guarantee. — Tests use the Engine event loop, dispatcher, fake windows and a held persistence file. The issued-native-call control records exactly one existing focus and allows it to finish.

## Findings

None.

## Verification

Reviewed `09046762` against `ece31bec`. Relay had no receipts for the rebased source tree. I ran eleven targeted suites covering relaunch, workspace switching, display changes, accordion layout, Engine display handling, observation and dispatch. All 177 tests passed (60 platform and 117 core). The targeted command log is `/tmp/koko-16-18-20-review-tests.log`. Configured Swift build with tests and lint passed, recorded in `/tmp/koko-16-18-20-review-build.log`. `git diff --check` passed. Full-suite verification belongs to delivery. The owner still needs to verify day-02, day-03 and actual Command-Tab notification ordering.
