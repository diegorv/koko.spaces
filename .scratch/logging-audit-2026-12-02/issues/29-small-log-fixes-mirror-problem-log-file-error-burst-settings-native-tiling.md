# 29: Small log fixes: the variant mirror's problem line, the day file's own error, the burst settings and native tiling

**Status:** resolved
**Blocked by:** none

**What to build:** Four small changes.
- **The mirror problem line.** `reportMirrorProblem` (`Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:43-46`) writes through `eventLog.with(.variantRecovery).logError(action, error)` instead of `<action> (error <code>)`. The type and code become public and the error's description (path, underlying errno) private. Its caller for a failed settings write (`Engine+Settings.swift:313-315`) passes a different action text when the save failed before writing (`SettingsWritePreparationFailure`) and when it failed in the write itself. The Engine treats those two cases differently (`mirrors.uncertain = preparationFailure == nil`, `:318`), and the unwrap of `cause` hides which one happened.
- **The day file's own error.** `EventLogFile`'s append failure (`Sources/KokoPlatform/EventLogFile/EventLogFile.swift:150`) logs the type and code public and the error private. It goes to the unified log only, since the day file is what failed.
- **The burst settings.** The `settings.json loaded:` line (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:91-95`) adds `fillFrameTolerance`, `restoreBurstSeconds`, `restoreBurstGapSeconds` and `restoreBurstStartSeconds`. `WaitingPlaceSettings.logText` (`Sources/KokoCore/Settings/WaitingPlaceSettings.swift:79-81`) leaves these four out. The `processed` line of `setWaitingPlaceSettings` stays byte-identical.
- **Native tiling.** The detector closure in `Engine.watchTrustAndTiling` (`Sources/KokoPlatform/Engine/Engine.swift:286`) writes `native tiling on` or `native tiling off` in category `app`, at notice. The detector calls it only on its first reading and on a change (`LiveNativeTilingDetector.swift:45-50`), so the closure needs no gate.

Source: what the review of the remaining logging-audit Issues on 2026-12-03 kept from Issues 04, 14 and 19 ([review](../work/review-2026-12-03/review.md)). Report rows: SW-28's `EventLogFile` site and P1-41 (Issues 04 and 14), P2-93 (Issue 14) and P2-05 (Issue 19).
Decisions: D4: no new line starts with an oracle prefix.

## Problem and evidence

- **A failed settings save leaves only a number.** `LiveSettingsFile.save` logs nothing, and the Engine shows no HUD on a failed save. So `reportMirrorProblem` is the only trace of:
  - a failed settings.json save of any setting: hotkeys, border, profiles, app rules or variants;
  - a failed variant archive. That failure sets `mirrors.blocked` (`Engine+VariantRecovery.swift:92`), and `launch()` then returns early (`Engine+Launch.swift:28`), so koko manages no window for the whole run.
  - a mirror that cannot be verified (`:135`). That is also the cause behind Issue 27's `settings.json write skipped: variant mirror unsettled`.

  Today the line says `<action> (error <code>)`: no type, nothing private.
- **The append error leaks the home path.** The error is a `CocoaError` built with `NSFilePathErrorKey` (`EventLogFile.swift:146`), and it is logged with `privacy: .public`. So the public unified log gets the day file's path, which holds the account name.
- **The burst settings behind B4 and B5 are invisible.** `fillFrameTolerance` (default 8) was the 8 pt size gate behind B4. `restoreBurstStartSeconds` was added by a1682097, the fix for B5. The four values are set only by hand-editing settings.json (`UserSettings+Codable.swift:53-74`), so today the file cannot tell a tuned value from the default.
- **Native tiling can disturb a drop.** macOS's edge tiling can interfere with one. The value is weak evidence: the defaults keys are written from memory (`LiveNativeTilingDetector.swift:10-12`), and an absent key counts as on, so `on` may be macOS's default rather than a confirmed reading. It rides along because it costs about 5 lines.

Multiple displays: none of the four depends on the display count. Native tiling is one machine-wide setting.

## Acceptance criteria

- [x] **The mirror problem:**
  - each caller of `reportMirrorProblem` (the archive failure, the unverifiable mirror, the failed settings write) writes `<action>: <Type> <code>` at .error in `variant-recovery`, with the error's description private;
  - a settings write that failed before writing and one that failed in the write give different action texts.
- [x] **The day file's error:** the unified-log line for a failed append holds no path in its public part. This is checked by reading the code, since a test cannot read the unified log.
- [x] **The burst settings:**
  - the `settings.json loaded:` line carries the four values;
  - the `setWaitingPlaceSettings` `processed` line is unchanged (`Tests/KokoPlatformTests/EventLogLineTests.swift` still passes as it is).
- [x] **Native tiling:** the first reading and each change write one `native tiling on|off` line, and an unchanged reading writes none.
- [x] **Tests, written first and seen failing:**
  - an archive-failure test through a temp-folder `EventLogFile`, checking the type in the text and the description in the private part;
  - the two settings-write action texts;
  - a `LiveSettingsFile` load test with a non-default tolerance;
  - an Engine test with `FakeNativeTilingDetector`.

## Comments

- 2026-12-03: Filed on the owner's choice from the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. It gathers what was left of Issues 04, 14 and 19, all three closed `wontfix`.
- 2026-12-03: Issue 14's P1-41 asked for `<action> failed: <Type> <domain> <code> errno <e> stage <s>`. `logError` gives the type and code, the description carries the domain and errno in the private part, and the stage is in the action text.

- 2026-12-03, branch `issue/29-small-log-fixes-mirror-problem-log-file-error-burst-settings-native-tiling`: docs: discovery for the small log fixes; feat: the variant mirror's problem line names the error and the save's stage; feat: the settings.json loaded line carries the fill tolerance and burst times; feat: write native tiling's first reading and each change to the log; feat: the day file's own append error keeps its path private; document the new lines; docs: discovery names the bridged NSError type; docs: review of the small log fixes; fix: mirror problem lines drop the HUD sentence's final period; docs: re-review of the small log fixes. Deliver: Review round 1 (claude): APPROVED, with 1 minor finding and 2 nits; a fix round ran. - Finding 1 (minor), fixed: Engine+VariantRecovery.swift `reportMirrorProblem` now drops the final period of the HUD sentence before `logError`, so a mirror line reads `...and retry: NSError 513` like the other logError lines. The three expected texts in VariantMirrorRecoveryTests and the example in docs/spec/persistence-and-recovery.md were updated to match. The test file failed with the new texts before the code change and passed after it (commit ea4b49a0). - Finding 2 (nit, docs), fixed: the evidence in docs/spec/permissions-and-setup.md now names the `native tiling` log line and points to persistence-and-recovery.md. - not fixed (nit): `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift:280-281`. The before-writing case checks only the prefix `…: NSError `, so the code that the directory-for-a-file failure reads with is unpinned. That is acceptable, since the code comes from Foundation. No change needed unless the owner wants the code pinned. These nits are not tracked further. Checks: typecheck (swift build --build-tests && scripts/lint.sh) exit 0; scripts/test-file.sh Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift exit 0, 18 tests passing. No other test file asserts the variant-recovery text. Tests: exit=0 at cb38e3b2 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/29-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/29/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/29/review-2.md, by claude). not fixed (nit): nit, docs/spec/persistence-and-recovery.md:253: two parentheticals now sit side by side, '(the HUD sentence without its final period) (`before writing` when ...)'. Fix: merge them into one parenthetical or move the first one before the example (optional).. These nits are not tracked further.
