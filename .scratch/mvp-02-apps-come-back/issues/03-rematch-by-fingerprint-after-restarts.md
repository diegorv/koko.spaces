# 03: Re-match windows by fingerprint after an app or the Mac restarts

**What to build:** after an app or the Mac restarts, windows are matched back to their workspaces by app and title rather than all landing in the active workspace.

- The fingerprint grows: AX document, normalized title, subrole, creation order among the app's windows, and the frame as fractions of its display. It is updated debounced, never from an empty title and never while the session is locked.
- Title normalization (browser suffixes and counters removed) is a tested pure function.
- Re-matching is a scored one-to-one assignment per bundle id: live binding, then document, exact title, normalized title, nearest frame within about 3 %, then creation order. Matches from the last two steps are marked guessed. The one-to-one assignment gives way to MVP 04's sharing (E16): MVP 04 Issue 03 restates the re-match for a window that is a member of several workspaces.
- Unmatched members stay missing and are never deleted by a failed match.
- Relaunch from another boot session runs the matcher instead of forgetting every record (`WorkspaceState+Relaunch.swift`); the MVP 01 spec rows for `launched(persisted, …)` (`.scratch/mvp-01-one-display/spec.md`) are rewritten.
- `RandomSequenceTests` asserts `kept == 0` after a reboot ("a window record survived a reboot"), which pins the forget-on-reboot this Issue replaces. Its `leaves > 0` and `dropsOnAnotherDisplay > 0` counts may be touched too. Changing any of them needs the owner's approval, recorded under Comments.

**Blocked by:** 01

**Status:** needs-triage

- [ ] Table tests for title normalization, including browser suffixes and unread counters.
- [ ] Reducer tests for `launched` from another boot session: each matching step pairs the expected window; two untitled windows of one app are paired by frame and age and marked guessed; an unmatched member stays missing.
- [ ] A codec test: a runtime-state file from Issue 01 decodes with the larger fingerprint (new fields optional, or a tested migration step, SW-35).
- [ ] A Platform test with fake accessibility types: the AX document read and the source of creation order.
- [ ] The typecheck check and the full suite pass.

## Comments
