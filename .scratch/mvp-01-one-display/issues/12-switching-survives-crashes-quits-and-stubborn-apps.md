# 12: Switching survives rapid presses, crashes, quits, logouts and stubborn apps

**What to build:** switching becomes dependable. Rapid switching always ends on the last workspace chosen, a hung app never delays the others, and a window that escapes its parked position is parked again without an endless loop, but never while the user holds the mouse button. After a crash, a quit, a logout or a reboot, the next launch resumes the desk and pulls back any stray off-screen window, and quitting or logging out brings every window back on screen first.

**Blocked by:** 11

**Status:** resolved

**Notes:**

- **Coalescing** (SW-12): the Engine keeps at most one pending move per window key. A newer effect for the same window key replaces a pending older one, so the latest wins. Events are never dropped.
- **Hung apps** (SW-4, SW-6): each app's effects run on its own worker. A worker that does not answer delays only its own app.
- **Escaped parked windows**: in the `observed` rule, a parked window seen back on screen is parked again, unless the observation says the left mouse button is down. The Engine caps re-parks per window (starting value: 3 per minute, injected clock). Past the cap it logs and leaves the window alone.
- **Crash recovery** (ADR-0005): `launched` with a persisted state from the same boot session now resumes the desk. It returns effects only for windows out of place: active members restored, others parked.
- **Rescue** in every `launched` case (first launch, same boot, other boot): a managed window whose centre is on no display and that koko does not know as parked is centred on the main display. Apps that restore window positions after a reboot (Terminal, Chrome) would otherwise reopen at the park point for good. Windows on screen do not move.
- **Quit** (core): `quit` restores every parked window to its last shown frame and sets the clean-shutdown flag. The desk is kept, so the next launch resumes it and parks the rest again.
- **Quit and logout** (Engine): the restores reach the window system before the clean-shutdown write, then the app terminates. At logout, `applicationShouldTerminate` answers `.terminateLater` and replies once the restores have finished, or after a 3 s timeout when an app hangs.

**User stories:** 54, 55 (no pull while the button is down), 57, 78, 79, 80, 81.
**Glossary:** park / parked, last shown frame, crash recovery, rescue, re-match, runtime state, Engine.
**Rules:** SW-4, SW-6, SW-11, SW-12, SW-22, SW-23, SW-28, SW-34; ADR-0003, ADR-0005.

- [x] An Engine test: switches 1, 2, 1, 2 sent back to back end with the fake window table matching workspace 2's desk, and for each window key only its latest pending move runs.
- [x] An Engine test: with one fake app hung, effects for the other apps complete without waiting for it.
- [x] Reducer tests: a parked window observed back on screen produces exactly one park effect; the same observation with the left mouse button down produces none. An Engine test with an injected clock: after 3 re-parks of one window within a minute, the next one is not dispatched and is logged.
- [x] Reducer tests: `launched` from a non-clean persisted state of the same boot restores only out-of-place active members and parks only out-of-place others.
- [x] Reducer tests for rescue: in a first launch, a same-boot launch and an other-boot launch, a managed window centred on no display that is not known as parked is moved back, centred on the main display, and no window on screen gets an effect.
- [x] A reducer test: `quit` restores every parked window to its last shown frame, sets the clean-shutdown flag and keeps the desk. An Engine test: those restores reach the window system before the clean-shutdown write.
- [x] Engine tests with a fake termination reply and an injected clock: at logout, termination is answered only after the quit restores have completed; with one fake app hung, it is answered at the 3 s timeout.
- [x] A reducer test: `launched` after a clean quit resumes the same active workspace and parks every non-member.
- [x] The random-sequence generator includes escapes, quit-and-relaunch, crash-and-relaunch and reboot-and-relaunch, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/12-switching-survives-crashes-quits-and-stubborn-apps`: the Engine runs effects in per-app lanes with coalescing (a newer move of a window drops its pending effects, a newer focus drops pending focuses in every lane), caps re-parks at 3 per minute with an injectable log sink, restores parked windows before the clean-shutdown write on quit, answers logout termination after the restores or at the 3 s timeout, and the reducer rescues off-display windows and restores only out-of-place windows after a crash. Fix round after review 1: stale cross-lane focus dropped, re-park cap logging tested, spec lane order updated, crash test covers an in-place member; hung-sleep nit rejected. Tests: `swift test` at 8045a62 exit 0 (Swift Testing 100 tests in 22 suites and 191 tests in 25 suites passed). Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED, round 3 APPROVED.
