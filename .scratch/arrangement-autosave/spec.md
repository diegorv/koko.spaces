# Saving the arrangement when koko quits

The display-profiles spec (`.scratch/archived/display-profiles/spec.md`) added saved arrangements per profile and monitor combination, written only when the owner saves (`koko arrangement save`, the Settings window, the status menu). Setting up the `home` profile, the owner found that a change made after the last save is lost when koko quits: the next lid change applies the older save.

This spec makes quitting koko save the connected combination's arrangement, when that combination already has one.

## Decisions

Settled with the owner on 2026-11-28.

- **Only an existing saved arrangement is replaced.** A combination the owner never saved by hand stays unsaved, so quitting with an unusual combination connected creates nothing.
- **Both termination paths save:** Quit from the menu and the quit macOS asks for at logout or restart (`applicationShouldTerminate`), which also covers `scripts/install.sh`'s relaunch. A crash saves nothing.
- **This amends display-profiles**: its decision that a saved arrangement "is written only when the owner runs `koko arrangement save`", and its Out of scope line "Automatic memory of the last state of a combination".

## Out of scope

- Saving at any moment other than a quit (a timer, a lid change, every desk change).
- Creating arrangements for combinations never saved by hand.

## Testing

The save is part of the core's `quit` rule, tested in `Tests/KokoCoreTests/SavedArrangementTests.swift`; the two termination paths are tested against the real `state.json` in `Tests/KokoPlatformTests`. The lid round trip after a relaunch needs hands: a check in `docs/manual-checks.md`.

## Issues

| # | Issue | Blocked by |
|---|---|---|
| 01 | Quitting koko saves the connected combination's arrangement, when it already has one | none |
