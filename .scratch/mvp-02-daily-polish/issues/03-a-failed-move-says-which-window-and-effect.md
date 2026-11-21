# 03: A failed move says which window and effect

**What to build:** Every display change (unplug, plug, lid closed or opened) logs one `effect not carried out: AccessibilityError 0` (seen four times on 2026-11-20) with nothing visibly wrong. The line names only the error type and code, so nobody can tell which window failed or what koko was trying to do. Make the line say the effect kind (park, restore, focus, move…), the app's bundle id and the window key, so the next display change tells whether it matters.

**Blocked by:** none

**Status:** resolved

**Notes:**

- The log line is in the effect dispatcher's error path. Keep the error description private as today; the effect kind, bundle id and window key are not personal data and can be public.
- No behaviour change: no retry, no HUD. Deciding what to do about the failure is the follow-up, once the log shows which effect it is.
- Afterwards the owner unplugs and replugs the external display once and reads `log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --last 5m` (use `/usr/bin/log` in zsh, whose `log` builtin shadows it). Record the finding in this Issue's Comments.

- [x] A test pins the log message's content for a failed effect, if the logging seam allows one; otherwise the review checks the line by reading it.
- [x] The typecheck check and the full suite pass.
- [ ] The finding from a real display change is recorded in Comments.

## Comments

- 2026-11-21, branch `issue/03-a-failed-move-says-which-window-and-effect`: a failed effect's log line now names the effect kind, the window key and the app's bundle id (looked up only for window effects); the error description stays private. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite at 9633963 `swift test` exit 0, all passed. Reviews: round 1 APPROVED (fixes applied: bundle-id lookup only for window effects, parameterised window-effect tests), round 2 APPROVED with no findings. Still open: the owner's real display-change finding.
