# 01: Remove a saved arrangement only while its confirmed profile is active

**Status:** ready-for-agent
Priority: High (possible deletion of another profile's saved arrangement)
**Blocked by:** none

## Problem

Open Remove for profile A's saved combination. If profile B becomes active before the Engine resolves the confirmation, and B has the same combination, the Settings action can delete B's copy. Both the current arrangement row and Other Saved Arrangements pass through the branch that drops the profile in `Sources/KokoSpaces/DisplaysPageView.swift:287`. The action reaches `arrangementReply`, where the Engine looks up the combination under B.

## Expected behavior

Refuse a confirmation whose named profile differs from the profile active at the time of mutation. Preserve both saved records and the current desk. A fresh confirmation in the same active profile may remove a connected or disconnected combination.

## Files

`Sources/KokoSpaces/DisplaysPageView.swift`, `Sources/KokoPlatform/Engine/Engine+Settings.swift`, `Tests/KokoPlatformTests/EngineArrangementTests.swift`, and `docs/manual-checks.md`. The [discovery](../work/01/discovery.md) contains the implementation order, backed by the [source trace](../work/01/evidence.md) and [validation plan](../work/01/validation.md).

## Acceptance criteria

- [ ] Both remove buttons pass the profile and raw combination captured when their confirmation opened.
- [ ] The Engine compares the expected profile with current state on the serial mutation loop. A stale or missing active profile refuses deletion before any event is applied.
- [ ] A two-profile Engine regression asserts a stale refusal and equality of both full saved maps in memory and after persistence, plus unchanged displayed workspaces.
- [ ] With the confirmed profile still active, removing its connected or disconnected record deletes only the named entry. Ordinary CLI removal still uses the active profile.
- [ ] Manual check 16 describes both removal controls and a profile switch while the alert is pending. This specific timing needs the Engine regression and future owner sign-off. The display scenario supplies broader regression coverage.

E2E: quick, displays-01

## Comments

- 2026-11-30: Static discovery at `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`. The wrong-profile mutation is traceable. The visible lifetime of the native alert across the profile change remains unverified.
