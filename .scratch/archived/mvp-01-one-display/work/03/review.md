VERDICT: CHANGES_REQUESTED

Review of `git diff main...HEAD` (2538b03..85ff517) on branch `issue/03-accessibility-onboarding`.

## Acceptance criteria

- [met] Engine tests with a fake trust source and fake services: no service starts while untrusted; services start exactly once on the grant edge; they stop on revocation and start again on a second grant. — `Tests/KokoPlatformTests/EngineTrustTests.swift`: `no service starts while untrusted`, `services start exactly once on the grant edge` (two `true` readings give `[.start]`), `services stop on revocation and start again on a second grant` (`[.start, .stop, .start]` for both fakes). `Engine+Trust.swift:9-22` guards on the edge. `scripts/test-file.sh` exit 0, 6 tests.
- [met] Trust source tests with an injected clock: the poll runs every 1 s only while untrusted and stops once trusted; a system notification leads to exactly one re-read 250 ms later. — `LiveTrustSourceTests.swift` over `FakeScheduler`: `the poll reads every second while untrusted and stops once trusted` (no read at 999 ms, one at 1 s, none for 10 s once trusted), `no poll runs while trusted`, `a system notification leads to exactly one re-read 250 ms later` (none at 249 ms, one at 250 ms, none after). Exit 0, 7 tests. See finding 1 for the live notification itself.
- [met] Status menu model tests: untrusted shows the warning glyph and the "Accessibility permission needed" row first; after a revocation that row also says windows stay parked until it is granted; trusted shows neither; the tiling row shows only while the fake detector reports tiling on. — `StatusMenuModelTests.swift`: `untrusted shows the warning glyph and the Accessibility row first`, `after a revocation the Accessibility row also says windows stay parked until it is granted`, `trusted shows neither the warning glyph nor the Accessibility row`, `the tiling row shows only while native tiling is on` (all three trust values). The tiling input is the model's `isNativeTilingOn` Bool; the Engine side, `the native-tiling state follows the detector` in EngineTrustTests, drives it from `FakeNativeTilingDetector`. Exit 0, 11 tests.
- [met] Setup window model tests: the tiling section is present only while tiling is on, and the Accessibility section only while untrusted. — `SetupWindowModelTests.swift`, a 6-row table over {untrusted, revoked, trusted} × tiling {off, on}. Exit 0.
- [met] Native-tiling detector tests over a fake defaults reader: all three options off reads as off; any one on, or an absent key, reads as on. — `LiveNativeTilingDetectorTests.swift` over `FakeDefaultsReader`: `all three options off reads as off`, `any one option on reads as on` (one row per key), `an absent key reads as on` (one row per key), `an empty domain reads as on`. Exit 0, 5 tests.
- [met] A test with a fake resetter: the reset runs only after the confirmation is answered yes, and cancelling calls nothing. A search of the sources finds exactly one call site of the resetter, behind that confirmation. — `AccessibilityEntryResetterTests.swift` (the reset count is still 0 inside the confirm closure, then 1; `{ false }` leaves 0). Exit 0. `grep -rn "resetEntry()" Sources` finds one call, `Sources/KokoPlatform/Setup/AccessibilityEntryResetter.swift:15`, after `guard confirm()`. The only `resetEntryAfterConfirming` caller is `Sources/KokoSpaces/SetupWindowView.swift:63`, behind an `NSAlert`.
- [met] An Engine test with a fake HUD shows the grant edge produces exactly one announcement with the tip's exact text. — `EngineTrustTests.swift` `the grant edge produces exactly one announcement with the tip's exact text`: two `true` readings, and `hud.announcements` equals the literal `["Drag a window to see zones. Hold ⇧ to place it freely."]`.
- [met] The HUD copy starts with its source comment and the notices file is updated. — Line 1 of `Sources/KokoPlatform/HUD/LiveHUD.swift`: `// Copied from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/HUD.swift;`. The source file exists at that path under references/Plonk. `THIRD_PARTY_NOTICES.md:14` lists the HUD under Plonk.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings in the log) and `scripts/lint.sh` (exit 0) myself. All seven test files the branch touches pass (listed below). The full suite is deliver's to run.

## Findings

1. **blocker**, `Sources/KokoPlatform/Trust/LiveTrustSource.swift:61` (the `observe` call for `systemNotification` at :49): **revocation is not seen while koko is inactive.** The system accessibility notification is observed with the block form of `addObserver(forName:object:queue:using:)`. That form takes the default `coalesce` suspension behavior. Apple's docs say: "The NSApplication class automatically suspends distributed notification delivery when the application is not active" (DistributedNotificationCenter `suspended`). They also say: "In cover methods for which suspension behavior is not an explicit argument, NSNotificationSuspensionBehaviorCoalesce is the default."

   koko is an `LSUIElement` agent, so it is almost never active, and the user revokes the permission from System Settings. When that happens, the notification is held until koko next becomes active, and no poll runs while trusted. Services keep running and the menu shows no revoked row. That defeats the Issue's "If the permission is revoked while koko runs, the services stop and the menu says so" (story 10) in the live app. The grant is not affected, because the 1 s poll catches it.

   **Fix:** register the system observer with `.deliverImmediately`. One way: `DistributedNotificationCenter.addObserver(_:selector:name:object:suspensionBehavior: .deliverImmediately)`. Another: a tiny `systemNotifications` seam whose live implementation passes `.deliverImmediately` and whose fake keeps today's private `NotificationCenter`. The current tests can stay as they are. Add a line to the release-gate hand check: revoke while koko is in the background, and the menu shows the revoked row within about a second.

   I checked this against the documentation only. Reproducing it needs a real revocation (SW-24, and agents never touch TCC).
2. **minor**, `Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift:35`: **the tiling row can go stale.** Tiling is re-read only on `didBecomeActiveNotification`. Opening a `.menu`-style `MenuBarExtra` does not, as far as I know, activate an agent app (from memory, unverified). After the user turns tiling off in System Settings, the "macOS window tiling is on…" row likely stays until something activates koko, such as opening the setup window. This follows the Issue's letter ("at launch and when koko becomes active"). **Fix:** add the staleness to the Issue 07 platform check. If it holds, also re-read when the menu opens, or when System Settings deactivates.
3. **minor**, `Tests/KokoPlatformTests/EngineTrustTests.swift:42`: **two HUD behaviours have no test.** The revocation and re-grant test never asserts `hud.announcements`. A revocation showing no tip is untested. A re-grant showing the tip a second time is also untested, and discovery.md chose that on purpose. **Fix:** add `#expect(hud.announcements == [Engine.grantTip, Engine.grantTip])` (or the literal) at the end of that test, and `== [tip]` after the revocation step.
4. **nit**, `Sources/KokoPlatform/Scheduling/Scheduler.swift:4,12`: **two protocols in one file.** The file declares two primary protocols, `Scheduler` and `ScheduledCall` (SW-30: one primary type per file). **Fix:** move `ScheduledCall` to `Scheduling/ScheduledCall.swift`.
5. **nit**, `THIRD_PARTY_NOTICES.md:11`: **the per-file list is incomplete and slightly out of scope.** The new list of copied files reaches beyond this Issue, which only asked for the HUD to be added. It also already misses `Tests/KokoCoreTests/ZoneLayoutTests.swift`, which starts with `// Ported from Plonk …`. A hand-kept file list goes stale silently. **Fix:** add `ZoneLayoutTests` to the list, or drop the list. The notices header already says each copied file names its source.
6. **nit**, `Sources/KokoPlatform/Engine/Engine+Trust.swift:9`: **no log line on a trust edge.** Nothing logs a grant or a revocation. That makes the release-gate check of finding 1 harder with `log stream` (SW-28, story 98). **Fix:** add a `Logger(subsystem: "dev.diegorv.koko-spaces", category: "trust")` info line on each edge.

## Notes (not findings)

- One risk the build report names is not real: with `queue: .main`, the observer blocks always run on the main thread, so `MainActor.assumeIsolated` cannot trap there.
- No scope creep in the sources: the scheduler, defaults reader and service seams are what the Issue's notes ask for. The notices list is covered in finding 5.
- The status menu model and the setup window model are the only callers of the changed initializers. `grep` finds no other `StatusMenuModel(` or `Engine(` calls outside the updated tests and the app.

## Checks run in this review

- `swift build --build-tests`: exit 0, no `warning:` lines.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each exit 0. The test verdict rests on these files:
  - `Tests/KokoCoreTests/StatusMenuModelTests.swift` (11)
  - `Tests/KokoCoreTests/SetupWindowModelTests.swift` (1, 6 cases)
  - `Tests/KokoPlatformTests/LiveTrustSourceTests.swift` (7)
  - `Tests/KokoPlatformTests/LiveNativeTilingDetectorTests.swift` (5)
  - `Tests/KokoPlatformTests/EngineTests.swift` (2)
  - `Tests/KokoPlatformTests/EngineTrustTests.swift` (6)
  - `Tests/KokoPlatformTests/AccessibilityEntryResetterTests.swift` (2)
- Full suite: not run; that is deliver's job.
- Not verified, all SW-24 hand checks: the setup window (showing, closing on the grant, sizing, closing it leaves koko running), the warning glyph, the HUD, the deep link, `tccutil`, and finding 1 on a real Mac.

## Resolution

All six findings are fixed; none is rejected.

1. **blocker, fixed in `a43488f`.** The system centre is now a seam, `SystemNotificationCenter`. `LiveSystemNotificationCenter` observes `DistributedNotificationCenter.default()` through `addObserver(_:selector:name:object:suspensionBehavior: .deliverImmediately)`. The tests use `FakeSystemNotificationCenter`, so no real notification reaches them. A scratch program showed that the centre calls the observer off the main thread when the main thread runs no run loop, as under `swift test` (in a plain run-loop program it was the main thread). So the relay hops with `DispatchQueue.main.async` before `MainActor.assumeIsolated`. Calling `assumeIsolated` directly could trap. `LiveSystemNotificationCenterTests` posts a uniquely named distributed notification and checks that it reaches the handler. The release gate's step 17 (`spec.md`, committed in `8d15760`) now revokes while koko is in the background and reads the trust log line. The suspension behaviour itself still needs a real Mac.
2. **minor, fixed in `11c3e92`.** Issue 07's step 8 now checks whether the tiling row stays after tiling is turned off and the menu is opened without activating koko. If it stays, the menu must re-read tiling when it opens. I did not change the code, because the reviewer's premise is unverified.
3. **minor, fixed in `21e2c5a`.** The revocation and re-grant test now checks `hud.announcements == [Engine.grantTip]` after the revocation and `[Engine.grantTip, Engine.grantTip]` after the second grant.
4. **nit, fixed in `39e8f38`.** `ScheduledCall` now lives in `Sources/KokoPlatform/Scheduling/ScheduledCall.swift`.
5. **nit, fixed in `57ced3e`.** `ZoneLayoutTests` is added to the Plonk list. I kept the list because the Issue's criterion "the notices file is updated" (`issues/03-accessibility-onboarding.md:43`) needs something in the file to update.
6. **nit, fixed in `8d15760`.** `Engine+Trust.swift` logs an info line on each edge under the `trust` category.

Checks after the fixes: `swift build --build-tests` exit 0 with no warnings, and `scripts/lint.sh` exit 0. `scripts/test-file.sh` exited 0 for each of these files: `LiveTrustSourceTests` (7), `LiveSystemNotificationCenterTests` (1, also run 3 more times), `EngineTrustTests` (6), `EngineTests` (2) and `LiveNativeTilingDetectorTests` (5).
