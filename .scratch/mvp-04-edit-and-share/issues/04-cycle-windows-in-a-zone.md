# 04: Cycle the windows that share a zone

**What to build:** a hotkey brings the next window of the zone that holds the front window to the front, so windows stacked in one zone are reachable from the keyboard (UX-7). The binding joins the bindings table.

**Blocked by:** none
**Also needs (other feature):** mvp-01-one-display #13 (bindings table)

**Status:** needs-triage

- [ ] Reducer tests: with three windows in one zone, the cycle event focuses each in turn and wraps around; with one window, it changes nothing.
- [ ] A bindings-table test: the new binding maps to the cycle event and clashes with no other binding.
- [ ] The typecheck check and the full suite pass.

## Comments
