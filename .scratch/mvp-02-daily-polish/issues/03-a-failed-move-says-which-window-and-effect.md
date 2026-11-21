# 03: A failed move says which window and effect

**What to build:** Every display change (unplug, plug, lid closed or opened) logs one `effect not carried out: AccessibilityError 0` (seen four times on 2026-11-20) with nothing visibly wrong. The line names only the error type and code, so nobody can tell which window failed or what koko was trying to do. Make the line say the effect kind (park, restore, focus, move…), the app's bundle id and the window key, so the next display change tells whether it matters.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- The log line is in the effect dispatcher's error path. Keep the error description private as today; the effect kind, bundle id and window key are not personal data and can be public.
- No behaviour change: no retry, no HUD. Deciding what to do about the failure is the follow-up, once the log shows which effect it is.
- Afterwards the owner unplugs and replugs the external display once and reads `log show --predicate 'subsystem == "dev.diegorv.koko-spaces"' --last 5m` (use `/usr/bin/log` in zsh, whose `log` builtin shadows it). Record the finding in this Issue's Comments.

- [ ] A test pins the log message's content for a failed effect, if the logging seam allows one; otherwise the review checks the line by reading it.
- [ ] The typecheck check and the full suite pass.
- [ ] The finding from a real display change is recorded in Comments.
