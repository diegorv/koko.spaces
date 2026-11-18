# 03: Re-match windows by fingerprint after an app or the Mac restarts

**What to build:** after an app or the Mac restarts, windows are matched back to their workspaces by app and title rather than all landing in the active workspace.

- The fingerprint grows: AX document, normalized title, subrole, creation order among the app's windows, and the frame as fractions of its display. It is updated debounced, never from an empty title and never while the session is locked.
- Title normalization (browser suffixes and counters removed) is a tested pure function.
- Re-matching is a scored one-to-one assignment per bundle id: live binding, then document, exact title, normalized title, nearest frame within about 3 %, then creation order. Matches from the last two steps are marked guessed.
- Unmatched members stay missing and are never deleted by a failed match.

**Blocked by:** 01

**Status:** needs-triage

- [ ] Table tests for title normalization, including browser suffixes and unread counters.
- [ ] Reducer tests for `launched` from another boot session: each matching step pairs the expected window; two untitled windows of one app are paired by frame and age and marked guessed; an unmatched member stays missing.
- [ ] The typecheck check and the full suite pass.

## Comments
