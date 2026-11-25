# 07: ⌃⌥⌘C cycles the windows stacked in a zone

**What to build:** Several windows can share a zone; the front one shows and the others hide behind it. ⌃⌥⌘C brings forward the next window of the zone the front window is in, wrapping around.

**Blocked by:** none

**Status:** resolved

**Notes:**

- The owner chose a fixed order over most-recently-used. Members are a dictionary with no entry order, so the fixed order is ascending window key, the tie-break the code already uses elsewhere; it roughly follows the order the windows were opened. Storing the order windows entered the zone would need a new persisted field; not done.
- Nothing happens when the front window is free, not tracked, or alone in its zone.
- "Next" means the member after the front one in that order; focusing it raises it (the existing focus effect).
- Add C to the hotkey layer's known keys.

- [x] Test first (SW-20): reducer tests for a zone of three (cycles and wraps), a zone of one, a free front window.
- [x] Bindings table test: ⌃⌥⌘C maps to the new event.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/07-ctrl-opt-cmd-c-cycles-the-windows-stacked-in-a-zone`: the core cycles the windows stacked in the front window's zone (wraps; no-op for a zone of one or a free front window) and ⌃⌥⌘C is bound to it. Fix round: the cycleZone no-op test table got its own `leftAlone` column. Tests: `swift build --build-tests`, `scripts/lint.sh` and CycleZoneTests exit 0; full suite `swift test` at 944e8e4 exit 0 (168 + 365 tests, no failures). Reviews: round 1 APPROVED, round 2 APPROVED. Not hand-tested: a real key press and multiple displays.
