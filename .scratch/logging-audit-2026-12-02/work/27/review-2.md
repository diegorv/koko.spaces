VERDICT: APPROVED

Re-review, round 2, of the fixes after `f41e891e` (`git diff f41e891e..HEAD`, HEAD `0a89fcd3`): one test added to `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift`, and two edits in `docs/spec/persistence-and-recovery.md`. No source file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | The test `an unsettled mirror writes its skip once, and again after a write of the file succeeded` (`VariantMirrorRecoveryTests.swift:225-271`) makes the mirror uncertain with a failed variants save. It then writes a disk copy that matches neither side, so `settleUncertainMirror()` fails while `blocked` stays false (the `unsettled` reason). Two skipped saves give one line. The disk is put to the confirmed copy and a save succeeds (`focusBorderWidth=8.0 variants`, at notice). A new failed variants save and a skip after it give a second line. The test asserts the exact texts and the levels `[.error, .notice, .error]`. My own mutation (`writeSucceeded` no longer removes the file from `skipsLogged`, `Engine+VariantRecovery.swift:60`) made this test fail at :264 and :270; I restored the file from a saved copy, and the tree is clean. Both the `unsettled` reason and the re-arm are now exercised. |
| 2 | nit | resolved | `docs/spec/persistence-and-recovery.md:251` now says that display profiles are not saved in `state.json`, so each launch's profiles event writes `profiles 0 -> 2: added 2 removed 0 changed 0`. The Evidence list (:264) names the new test. Nothing else in the spec changed. |

## Acceptance criteria re-checked

- [met] **Skipped:** with the variant mirror blocked, the first skipped write of each file writes its line at `.error` and the next skips write none. — The blocked test from round 1 is unchanged (`VariantMirrorRecoveryTests.swift:191-223`). The new test adds the unsettled case and the re-arm after a successful write. `scripts/test-file.sh Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift` exited 0 at HEAD (16 tests).
- [met] **settings.json written:** a change of border width writes `settings.json written: focusBorderWidth=<w>`; a variant change saved through the mirror names `variants`. A failed save writes no `written` line. — The new test asserts that its successful save writes `settings.json written: focusBorderWidth=8.0 variants`, and that its failed saves (the two failed variants saves) write no `written` line. The existing tests are unchanged.

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0 at HEAD.
- `relay check-records` listed no record of this tree. Test files cited from records: 0. Test files run: 1, `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift` (exit 0). The fixes changed no source file, so no other test file's code changed.
- One mutation probe (above), restored from a saved copy.
- No command reached its bound (no exit 124). The full suite is the ship driver's to run.
- Regressions or weakened tests: none. The diff only adds a test and edits docs. No test was deleted or loosened, and nothing is out of scope.

## Findings

None open, none new.
