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
- [x] The finding from a real display change is recorded in Comments.

## Comments

- 2026-11-21, branch `issue/03-a-failed-move-says-which-window-and-effect`: a failed effect's log line now names the effect kind, the window key and the app's bundle id (looked up only for window effects); the error description stays private. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0; full suite at 9633963 `swift test` exit 0, all passed. Reviews: round 1 APPROVED (fixes applied: bundle-id lookup only for window effects, parameterised window-effect tests), round 2 APPROVED with no findings. Still open: the owner's real display-change finding.
- 2026-11-21, real display change on the owner's Mac (MacBook Air main, AW2724HF above), main at f8e1447 installed, koko's log streamed throughout. First unplug and replug of the AW2724HF: one line each time, `effect not carried out: restore of window 152 (com.apple.calculator): AccessibilityError 0`, the same line every switch logs when it restores Calculator, whose window has a fixed size; nothing visibly wrong. Second unplug and replug, from a known desk (workspace 2 active with Finder and Herdr shown; TextEdit and Calculator parked in workspace 1): no line at all; afterwards the displays came back at their origins, both parked windows still showed on no display, and every workspace kept its windows (`desk_check`). Finding: the `AccessibilityError 0` seen on display changes before MVP 02 names a restore of a fixed-size window (Calculator here), not a failure of the display change itself; no fix needed. Not checked: an unplug with a zoned window on the external display, the lid.
