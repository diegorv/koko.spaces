VERDICT: APPROVED

Re-review, round 2, of the fixes `ba1d6e2..41d1d7a` on branch `issue/03-accessibility-onboarding`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | blocker | resolved | `Sources/KokoPlatform/Trust/LiveSystemNotificationCenter.swift:34-36` registers with `addObserver(_:selector:name:object:suspensionBehavior: .deliverImmediately)`. `LiveTrustSource` keeps the returned relay in `systemObserver`, which matters because the centre does not retain it, and removes it in `deinit`. The relay's handler captures the source `[weak self]`, so there is no cycle. `fire` is `nonisolated` and hops with `DispatchQueue.main.async` before `MainActor.assumeIsolated`, so it cannot trap whichever thread the centre uses. `LiveTrustSourceTests` posts through `FakeSystemNotificationCenter`, and its notification tests still assert one re-read at 250 ms. `LiveSystemNotificationCenterTests` covers the live wiring. The suspension behaviour itself stays a hand check, now spec.md release-gate step 17 (see new finding 1). |
| 2 | minor | resolved | Issue 07 step 8 now checks whether the tiling row stays after tiling is turned off while koko is inactive, and says what follows if it does. That matches the fix the first review offered for an unverified premise. |
| 3 | minor | resolved | `Tests/KokoPlatformTests/EngineTrustTests.swift:49` asserts `[Engine.grantTip]` after the revocation and `:56` asserts `[Engine.grantTip, Engine.grantTip]` after the second grant. Both pass. |
| 4 | nit | resolved | `ScheduledCall` is now alone in `Sources/KokoPlatform/Scheduling/ScheduledCall.swift`, and `Scheduler.swift` holds only `Scheduler`. |
| 5 | nit | resolved | `THIRD_PARTY_NOTICES.md:11` lists `ZoneLayoutTests`. `grep -rl "Ported from Plonk\|Copied from Plonk" Sources Tests` finds 14 files, and each one is in the list. |
| 6 | nit | resolved | `Sources/KokoPlatform/Engine/Engine+Trust.swift:8,18,24`: a `Logger(subsystem: "dev.diegorv.koko-spaces", category: "trust")` with one `.info` line on each edge, after the edge guard. |

## Acceptance criteria re-checked

- [met] Engine tests with a fake trust source and fake services: no service starts while untrusted; services start exactly once on the grant edge; they stop on revocation and start again on a second grant. — `EngineTrustTests` still asserts `[.start, .stop, .start]` for both fakes, and the fixes only added HUD assertions. `scripts/test-file.sh` exit 0, 6 tests.
- [met] Trust source tests with an injected clock: the poll runs every 1 s only while untrusted and stops once trusted; a system notification leads to exactly one re-read 250 ms later. — `LiveTrustSourceTests` over `FakeScheduler` and `FakeSystemNotificationCenter`: no read at 249 ms, one at 250 ms, none after. The poll tests are unchanged. Exit 0, 7 tests.
- [met] An Engine test with a fake HUD shows the grant edge produces exactly one announcement with the tip's exact text. — The literal-text test is unchanged, and the new assertions also cover the revocation and the re-grant. Exit 0.
- [met] The HUD copy starts with its source comment and the notices file is updated. — Line 1 of `LiveHUD.swift` is unchanged. `THIRD_PARTY_NOTICES.md` lists the HUD and now every ported test file.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 `warning:` lines) and `scripts/lint.sh` (exit 0). All five test files of the code the fixes touch pass (below). The full suite is deliver's to run.

## Findings

1. **minor**, `.scratch/mvp-01-one-display/spec.md:409` (release-gate step 17): **the log command given will not show the trust line.** Step 17 tells the human to read `log stream --predicate 'subsystem == "dev.diegorv.koko-spaces"'`, but `Engine+Trust.swift:18,24` logs at `.info`. `man log` says `--level` "Shows messages at specified level and below" and its default is `default`, so info messages are filtered out. A human following step 17 sees nothing and could wrongly decide the background revocation failed. **Fix:** add `--level info` to the command in step 17. The other way is to log the trust edges with `.notice`, which is the default level. The same omission is in `docs/swift.md:81` (SW-28), but that line predates this branch.

## Checks run in this review

- `swift build --build-tests`: exit 0, no warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each exit 0:
  - `Tests/KokoPlatformTests/LiveTrustSourceTests.swift` (7)
  - `Tests/KokoPlatformTests/LiveSystemNotificationCenterTests.swift` (1)
  - `Tests/KokoPlatformTests/EngineTrustTests.swift` (6)
  - `Tests/KokoPlatformTests/EngineTests.swift` (2)
  - `Tests/KokoPlatformTests/LiveNativeTilingDetectorTests.swift` (5)
- Full suite: not run, because that is deliver's job.
- Regressions and scope: no test was deleted or weakened. The two `LiveTrustSourceTests` posts moved to the fake, with the same assertions. `KokoSpacesApp.swift:19` is the only production construction of `LiveTrustSource`, and it gets the live centre by default. The fixes change no other code.
- Not verified: whether `.deliverImmediately` gets past AppKit's suspension while an inactive `LSUIElement` app runs. The live test posts with `deliverImmediately: true`, so it proves only the wiring. That needs a real Mac (release-gate step 17).

## Resolution

1. Fixed: release-gate step 17 in `spec.md` now reads `log stream --level info --predicate 'subsystem == "dev.diegorv.koko-spaces"'`, so the `.info` trust lines show. `docs/swift.md:81` (SW-28) predates this branch and is left as is.
