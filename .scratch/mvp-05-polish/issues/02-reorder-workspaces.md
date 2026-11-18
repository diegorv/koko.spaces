# 02: Reorder workspaces

**What to build:** the user changes a workspace's number from the menu or the build-mode panel, so the order matches how they think about the workspaces (UX-6) [OQ-10]. Reordering swaps the numbers of two workspaces. Numbers stay unique and between 1 and 9.

**Blocked by:** none
**Also needs (other feature):** MVP 01's release gate passed (mvp-01-one-display released and in daily use)

**Status:** needs-triage

- [ ] Reducer tests: giving workspace 3 the number 1 gives the old workspace 1 the number 3; giving an unnumbered workspace a taken number gives the other one no number; invariant 7 holds.
- [ ] A status menu model test: rows follow the new numbers and their ⌃⌥⌘ digits.
- [ ] The typecheck check and the full suite pass.

## Comments
