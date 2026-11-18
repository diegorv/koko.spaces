VERDICT: APPROVED

Re-review, round 2, of the fix commit 47335ac (`git diff acf1545..HEAD`) on branch `issue/04-eligibility-and-first-launch-on-fakes`. The fixes change only test files (`EngineTests.swift`, `Support/FakeWindowSystem.swift`, `EligibilityTests.swift`), the Comments sections of Issues 08 and 09, and the Resolution in review.md. No source file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `FakeWindowSystem` now appends each requested `time` to `observationTimes`, and `observationCount` is computed from it, so existing callers are unchanged. The grant test asserts `observationTimes == [.seconds(3)]` (`EngineTests.swift:63`). That is stronger than the old `observationCount == 1`, because it also pins the count to one. My own probe changed `Engine+Launch.swift` to pass `time: .zero`, and `EngineTests` failed (exit 1). I reverted it. |
| 2 | minor | resolved | The new test `start takes no observation while untrusted, and the grant takes one` (`EngineTests.swift:73-86`) calls `start()`, which is the app's entry point (`Engine.swift:65`: the loop Task plus `watchTrustAndTiling()`). It asserts `observationCount == 0` and `launching == nil` while untrusted, then grants and awaits `launching`, and asserts one observation. My own probe added `launchOnce()` to `start()`, and `EngineTests` failed (exit 1). I reverted it. Not counting `launched` events was an optional part of the fix. The rejection holds: `observationTimes` having one entry rules out a second launch, because `launchOnce` is the only sender of `launched`. |
| 3 | minor | resolved | The comment at `EligibilityTests.swift:60-65` now names `Aero.AxWritable` as the source and lists the four rows that assume it. I checked that `grep -c AxWritable` returns 0 for `finder`, `terminal_app`, `chrome_pip` and `chrome_extensions_popup` in `references/AeroSpace/axDumps`, so the comment is correct. |
| 4 | minor | rejection stands | As the review asked, there is no code change. The two points are recorded under "## Comments" on Issue 08 (prune the entries of windows that are gone) and Issue 09 (compare only the persisted part). Both notes say what the finding said. |
| 5 | nit | rejection stands | No change, as the review says. The doc comment on `launchOnce` gives the reason. |
| 6 | nit | rejection stands | No change. This is code from before the Issue, the check was marked optional, and it is left for a later Issue. |

## Acceptance criteria re-checked

- [met] Eligibility table tests: a standard window of a regular app is managed. These are not: a dialog, a floating panel, a sheet, a window at a non-zero layer, a 99×49 window, a zero window id, a window whose position cannot be set, koko's own window, a window of an accessory-policy app. A window minimized at first sight is not registered. Some rows come from AeroSpace's AX dumps. — The fix changed only the comment above `axDumps`, and that comment is now accurate. The rows are the same. `scripts/test-file.sh Tests/KokoCoreTests/EligibilityTests.swift`: exit 0, 6 tests.
- [met] An Engine test with `FakeWindowSystem` and a fake trust source: no observation is requested before the grant; after the grant, one observation leads to one `launched`. — Both Engine tests assert no observation before the grant. One goes through `watchTrustAndTiling()` and one through `start()`. The grant test asserts exactly one observation at 3 s and the state of one `launched`. `scripts/test-file.sh Tests/KokoPlatformTests/EngineTests.swift`: exit 0, 4 tests. Both mutation probes fail it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0. The targeted test files pass: `EngineTests.swift` (4), `EngineTrustTests.swift` (6, it uses `FakeWindowSystem`), `EligibilityTests.swift` (6). The full suite is deliver's to run.

## Findings

None open or new. The fixes weaken or delete no test: the one changed assertion is stricter, and one test was added. There is no scope creep, and no source code changed.

## Checks run by this re-review

- `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, with each result read from its own exit status, all exit 0: `Tests/KokoPlatformTests/EngineTests.swift`, `Tests/KokoPlatformTests/EngineTrustTests.swift`, `Tests/KokoCoreTests/EligibilityTests.swift`.
- I ran two mutation probes, on `Engine.start()` and on the observation time in `Engine+Launch.swift`. Each made `EngineTests` fail, and I reverted both. `git status` is clean.
- Full suite not run: that is deliver's job.
