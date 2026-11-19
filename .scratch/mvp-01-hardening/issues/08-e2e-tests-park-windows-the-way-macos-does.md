# 08: End-to-end tests park windows the way macOS does

**What to build:** Issue 07 records the park point macOS reports, but only from a settled observation. A switch away and back before any such observation still compares the window against the computed park point, so on a real Mac a failed restore goes unreported. The end-to-end tests do not show it: `FakeWindowSystem.parkLandsAbove` defaults to 0, so fake windows park exactly at the computed point. Make the e2e tests park the way macOS does and make koko work that way: once a park effect lands, read the window's position back and record it as its park point, so it is known before any observation. Then default `parkLandsAbove` to a macOS-like offset (for example 40) and fix the exact-frame asserts that the new default breaks.

**Blocked by:** 07

**Status:** resolved

**Notes:**

- Found in Issue 07's review (work/07/review.md, finding 1, and review-2.md). Round 1's probe: with a macOS-like default, "a window whose restore failed is reported at the next scan, once" fails.
- Issue 05's measurement: macOS put parked windows 27 to 51 points above the requested y.

**Rules:** SW-20, SW-24.

- [x] With `parkLandsAbove` at a macOS-like default, a fast switch-away-and-back whose restore failed is reported at the next scan.
- [x] Exact-frame asserts updated to the new default; no test weakened.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch issue/08-e2e-tests-park-windows-the-way-macos-does, for the human check (Issue 05 or the release gate): not verified on a real Mac (SW-24) is that reading `kAXPositionAttribute` right after the park's set returns where macOS put the window. If macOS moves it later, the read-back is the requested point and the result is the same as before this Issue; a read-back that centres the window on the main display records nothing.
- 2026-11-19, branch issue/08-e2e-tests-park-windows-the-way-macos-does: end-to-end tests now park windows with `parkLandsAbove` at a macOS-like default, exact-frame asserts follow it, and a park landing centred on the main display records no park point. Review round 1 (claude): CHANGES_REQUESTED, fixed; round 2 (claude): APPROVED, no findings. Full suite: 291 tests in 34 suites passed, exit 0.
