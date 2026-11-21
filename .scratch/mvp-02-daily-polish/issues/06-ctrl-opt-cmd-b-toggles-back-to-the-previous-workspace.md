# 06: ⌃⌥⌘B toggles back to the previous workspace

**What to build:** ⌃⌥⌘B switches to the previous workspace; pressing it again comes back, like `cd -`. No history beyond one step.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

**Notes:**

- The desk already keeps `previous`, updated on every switch and used by Cancel and Delete. A switch to `previous` makes the old active one the new `previous`, which gives the toggle for free.
- With no `previous` (just launched, or it was deleted) the key does nothing, or shows the existing HUD message pattern ("No workspace n" has a precedent).
- The hotkey layer only knows the keys 0–9, N, M and Esc; add B. Keys are registered by US position, letters sit in the same place on ABNT2.
- The bindings table keeps "no two bindings share a key combination".

- [ ] Test first (SW-20): reducer tests for the toggle, for no `previous`, and during show all and build mode (same rules as a numbered switch).
- [ ] Bindings table test: ⌃⌥⌘B maps to the new event.
- [ ] The typecheck check and the full suite pass.
