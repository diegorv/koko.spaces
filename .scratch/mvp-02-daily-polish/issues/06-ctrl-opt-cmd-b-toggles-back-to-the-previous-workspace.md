# 06: ⌃⌥⌘B toggles back to the previous workspace

**What to build:** ⌃⌥⌘B switches to the previous workspace; pressing it again comes back, like `cd -`. No history beyond one step.

**Blocked by:** none

**Status:** resolved

**Notes:**

- The desk already keeps `previous`, updated on every switch and used by Cancel and Delete. A switch to `previous` makes the old active one the new `previous`, which gives the toggle for free.
- With no `previous` (just launched, or it was deleted) the key does nothing, or shows the existing HUD message pattern ("No workspace n" has a precedent).
- The hotkey layer only knows the keys 0–9, N, M and Esc; add B. Keys are registered by US position, letters sit in the same place on ABNT2.
- The bindings table keeps "no two bindings share a key combination".

- [x] Test first (SW-20): reducer tests for the toggle, for no `previous`, and during show all and build mode (same rules as a numbered switch).
- [x] Bindings table test: ⌃⌥⌘B maps to the new event.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/06-ctrl-opt-cmd-b-toggles-back-to-the-previous-workspace`: ⌃⌥⌘B sends `switchToPrevious`, which the core handles like a numbered switch to `previous` (no-op without one; same rules in show all, build mode and the name prompt). Round-1 fixes: random hotkey sequences include ⌃⌥⌘B; a name-prompt test was added. Tests: full suite (`swift test`) at 856da22 passed (168 tests in 31 suites plus 359 tests in 44 suites); build, lint, SwitchTests (14) and RandomSequenceTests (4) passed. Reviews: round 1 APPROVED, round 2 APPROVED (re-review after the fix round).
