# 02: A new window fills its waiting zone

**What to build:** when a window of a missing app opens and matches the missing member by exact title (one pure matcher function, which Issue 03 extends with the document and the other fingerprint steps), it fills that member's placement instead of staying where macOS put it. Any other new window joins the active workspace as in MVP 01. koko still never rearranges what the user arranged (UX-16).

**Blocked by:** 01

**Status:** needs-triage

- [ ] A reducer test: a new window whose title matches a missing member of the active workspace takes that member's place, and is restored to its placement.
- [ ] A reducer test: a new window that matches no missing member joins the active workspace at its own frame, with no effect.
- [ ] A reducer test: a match for a missing member of a non-active workspace makes the window that member's and parks it.
- [ ] The typecheck check and the full suite pass.

## Comments
