# 04: One arrangement per display configuration, switched on plug and unplug

**What to build:** each workspace remembers one arrangement per display configuration ("MacBook + ultrawide", "MacBook alone"). The first time a configuration is seen, koko starts from the last arrangement and shows a HUD with "Arrange" that enters build mode. After that, plugging in or unplugging switches arrangements by itself (UX-5).

- Display changes settle in steps: react once the reconfiguration ends, re-check about 1.5 s later, and ignore placeholder displays and empty display lists reported during wake.
- Two identical monitors stay apart through the MVP 01 display id (UUID plus an index among displays with the same UUID, ordered by position), so no key migration is needed.
- Unplugging never shows parked windows and never strands a window on a display that is gone.

**Blocked by:** 01, 02

**Status:** needs-triage

- [ ] Reducer tests: a configuration seen before uses its stored arrangement; a new one is seeded and returns one HUD effect with an Arrange action.
- [ ] Engine tests with a fake display provider and an injected clock: the second check about 1.5 s later, and placeholder or empty display lists ignored.
- [ ] A reducer test: two identical monitors that report the same UUID keep their own zone layouts and placements after both are unplugged and plugged back in the same positions.
- [ ] The typecheck check and the full suite pass.

## Comments
