# 03: Shared windows

**What to build:** one window can live in several workspaces, each with its own placement (UX-3).

- Holding a modifier when dropping a window from another workspace, or choosing "Share" in a zone's "+" menu, shares the window instead of moving it. Open item for triage [OQ-14]: which modifier. UX-13 chose ⌥, but ⌥-drag is macOS's own tiling accelerator; another modifier, or sharing only through "+", are the options.
- Switching takes a shared window along and fits it into the target workspace's placement.
- ✕ on a shared window removes it from this workspace only.
- ⌘Tab to a parked shared window prefers the most recently active of its workspaces.

The MVP 01 invariant "every tracked window is a member of exactly one workspace" becomes "of at least one".

**Blocked by:** none
**Also needs (other feature):** mvp-02-apps-come-back #05 ("+" and ✕), mvp-01-one-display #15 (zones on every drag)

**Status:** needs-triage

- [ ] Reducer tests: a share drop (with the modifier chosen at triage) from another workspace adds a member here and keeps the one there; a switch restores the shared window to the target's placement instead of parking it.
- [ ] Reducer tests: ✕ on a shared window removes only this membership; ⌘Tab to it while parked switches to its most recently active workspace.
- [ ] The random-sequence generator includes sharing, and the updated invariants hold.
- [ ] The typecheck check and the full suite pass.

## Comments
