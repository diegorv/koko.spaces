# 01: Remove a saved arrangement only while its confirmed profile is active

**Status:** ready-for-agent
Priority: High (possible deletion of another profile's saved arrangement)
**Blocked by:** none

## Problem

At discovery, confirming Remove for profile A after switching to B could delete B's copy of the same combination. Commit `edcf8d74` fixed both Remove buttons and the Engine guard. The remaining agent work is to complete the regression assertions and extend manual check 16.

## Expected behavior

Refuse a confirmation whose named profile differs from the profile active at the time of mutation. Preserve both saved records and the current desk. A fresh confirmation in the same active profile may remove a connected or disconnected combination.

## Files

The remaining edits are in `Tests/KokoPlatformTests/EngineArrangementTests.swift` and `docs/manual-checks.md`. The [discovery](../work/01/discovery.md), [source trace](../work/01/evidence.md) and [validation plan](../work/01/validation.md) describe the original defect and the two-profile fixture.

## Acceptance criteria

- [x] Both Remove buttons capture the profile and raw combination and submit them together. See `Sources/KokoSpaces/DisplaysPageView.swift:259`, `:307` and the shared confirmation at `:287`.
- [x] The Engine checks the expected profile inside the queued mutation. A different or absent active profile returns a refusal before any event is applied. See `Sources/KokoPlatform/Engine/Engine+Settings.swift:161` and `Sources/KokoPlatform/Engine/Engine+Command.swift:21`.
- [x] The two-profile regression asserts the refusal, equality of both full saved maps in memory and successful removal of only the active profile's connected record. The CLI round-trip exercises ordinary active-profile removal. See `Tests/KokoPlatformTests/EngineArrangementTests.swift:223` and `:156`.
- [ ] Extend the stale-refusal regression to compare both persisted maps and `desk.shown` before and after the refusal. Use the existing `written(by:)` helper at `Tests/KokoPlatformTests/EngineArrangementTests.swift:194`.
- [ ] Add a same-profile Settings test that removes a disconnected combination and verifies every other entry survives.
- [ ] Extend [manual check 16](../../../docs/manual-checks.md#16-saved-arrangements-on-the-displays-page). Step 9 covers ordinary removal from both controls. Add a switch to a second profile with the same saved combination while each Remove alert is open.
- [ ] At owner sign-off, record whether each alert dismisses or confirmation is refused. Verify both profiles retain their records and the displayed workspaces match the state immediately after the switch. Record the E2E report for broader display coverage (`displays-01`).

E2E: quick, displays-01

## Comments

- 2026-11-30: Static discovery at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. The wrong-profile mutation is traceable. The visible lifetime of the native alert across the profile change remains unverified.
- 2026-12-02: Source review confirmed that `edcf8d74` shipped the profile guard and the two-profile in-memory regression. The remaining test assertions and manual-check edit keep this issue ready for an agent. The owner's live report and alert observations are pending.
