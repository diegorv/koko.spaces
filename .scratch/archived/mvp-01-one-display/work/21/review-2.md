VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | bbc8c46. The "coming back" test (Tests/KokoCoreTests/DisplayChangeTests.swift:138) now moves member 3's lid-closed placement to `(1000, 500, 400, 300)` before coming back. I re-ran the mutation myself in a scratch copy (`} else if false, let stored = arrangements[configuration] {` at WorkspaceState+DisplayChange.swift:85): the test fails with 2 issues (:154 stored arrangement, :155 effects). Unmutated, it passes. |
| 2 | minor | resolved | f6abe59. With the configuration unchanged, `swapped(_:)` (WorkspaceState+DisplayChange.swift:72-75) exchanges the old and new main display ids in `zoneLayouts` keys and zone placements. It is a bijection, so `uniqueKeysWithValues` cannot trap. Test "another display made main with the same displays connected…" (DisplayChangeTests.swift:241). Mutation `guard let oldMain, false else { return display }` makes it fail (:260 layout keys, :264 zone placement). |
| 3 | minor | resolved | 3a25fba. `isDeskReassertPending` is set when an unsettled observation arrives with the button down (WorkspaceState+Observed.swift:113), and the re-assert runs on the first observation with the button up (:114). `isSettled` (:40) keeps windows from leaving or escaping while the flag is set. `relaunch` clears it (WorkspaceState+Relaunch.swift:50). Test "a display change while the left button is down…" (DisplayChangeTests.swift:218). Mutation `isDeskReassertPending = false` makes it fail (:229, :232). The flag is not in the codec: RuntimeStateCodecTests 11/11. |
| 4 | nit | resolved | 485a330. The spec's `showAll` row names a display configuration change. |
| 5 | nit | resolved | 485a330 records "most recently used = the outgoing configuration, no counter" next to the spec's seeding rule. de30fd7 adds the two-step seeding test (DisplayChangeTests.swift:121), which passes. |
| 6 | nit | resolved | 485a330 adds the relaunch limitation to the spec's "Main display only" section. The previous review required no code change. |

## Acceptance criteria re-checked

- [met] A reducer test: the first observation of a new display configuration seeds each workspace's arrangement from its most recently used one: the same zone layout on the new main display, zone placements with the same zone ids, and a free frame of 800×600 at (100, 100) on a 1440×900 visible frame mapped proportionally onto a 2560×1440 one. — The seeding test is unchanged and passes. The new two-step test (DisplayChangeTests.swift:121) shows that seeding comes from the configuration used last. The seeding branch (WorkspaceState+DisplayChange.swift:86-100) is untouched by the fixes.
- [met] A reducer test: coming back to a configuration seen before uses its stored arrangement unchanged. — DisplayChangeTests.swift:138 passes on the branch and fails under the stored-branch mutation, which I re-ran myself (finding 1 above).
- [met] A reducer test: the lid closes and the external display becomes the main display. Every membership is kept, every parked window gets exactly one park effect at the new main display's park point, the active members are restored to their placements on it, and no other window moves. — The lid-close test with its exact effects list still passes. With the button up, `isSettled` is false after a change, so escape re-parks stay suppressed (Observed.swift:192), as before.
- [met] A reducer test: a member whose free placement was centred on the display that went away is restored at its proportionally remapped frame on the new main display, and a parked window's last shown frame on that display is remapped the same way, so invariant 6 holds. — The test is unchanged and passes, with `expectInvariantsHold`.
- [met] The random-sequence generator includes display plugs, unplugs, lid closes and main-display changes, and the invariants hold. — RandomSequenceTests 4/4 pass. The generator sets the button down on about 10% of observations (Support/RandomEvents.swift:596) and switches display setups, so the pending path is exercised under the invariants.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me. Every targeted test file below passes. The full suite is deliver's to run.

## Findings

None open, none new.

## Checks I ran

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, each exit 0: DisplayChangeTests 8/8, ObservedTests 29/29, RandomSequenceTests 4/4, RelaunchTests 15/15, SwitchTests 7/7, ShowAllTests 11/11, LeftAloneComebackTests 4/4, RuntimeStateCodecTests 11/11, DragTrackerTests 9/9.
- Mutations, run in a scratch copy of the package and never in the worktree: the stored-arrangement branch disabled, the zone swap disabled, and the pending flag forced to false. Each one makes exactly the test for its fix fail.
- Scope: the fixes touch the display-change reducer, `observe`/`refresh` (a parameter rename plus the flag), `relaunch` (one line), one transient state field, DisplayChangeTests and the spec rows the previous review asked for. No test was weakened or deleted: the "coming back" test only gained a setup step.
- Observed, not a finding: an event that moves windows itself (a switch, say) while a re-assert is pending already uses the adopted displays. The re-assert that follows on button-up repeats park effects for windows that are already parked. This is idempotent and invisible.
- Stale record: discovery.md still says "The re-assert runs even while the left button is down". The Resolution notes this, and the file is a workflow record.
- Not checked: how a real display change behaves during a drag, which only the release gate can check. The full suite is deliver's to run.
