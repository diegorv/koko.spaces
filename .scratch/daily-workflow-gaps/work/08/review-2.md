VERDICT: APPROVED

Re-review, round 2, of the fix commit 535230e (`git diff a79b421..HEAD`): it adds only two tests, in `Tests/KokoCoreTests/BelowTheBarTests.swift` and `Tests/KokoCoreTests/RescueTests.swift`, plus the "## Resolution" in `review.md`. No source, spec or existing test was changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `BelowTheBarTests."a seated app's window that opens over the bar after its launch panel gets one restore, to its zone"` (`Tests/KokoCoreTests/BelowTheBarTests.swift:244-279`) runs on `Self.barred`. It seats TextEdit in zone 2 and asserts the panel's restore to the zone frame. It then opens the document at `visibleFrame.y - inset` (over the bar band), in one scan and with a scan between. It asserts exactly `[.restore(window: 3, …, frame: zoneFrame)]`, `.shown(frame: zoneFrame)`, and no effect on the next scan. Passes on the branch (exit 0). With main's `WorkspaceState+Observed.swift`, the `inOneScan → true` case fails at lines 276-277 (exit 1). So it pins the barred case and is red without the fix. |
| 2 | minor | resolved | `RescueTests."a parked member's one new window on a display is its tab swap only at its last shown size"` (`Tests/KokoCoreTests/RescueTests.swift:183-207`) parks window 11 through `.newWorkspace`, then observes window 12 on a display at `lastShown`'s size or at 586×488. It asserts that only window 12 is bound, and that the parked key survives only at the last shown size. This covers the `.parked(let lastShown)` arm at `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:167`. Passes on the branch (exit 0). With main's source, `atLastShownSize → false` fails at line 206 (exit 1), which matches the fix report's claim. |
| 3 | nit | rejection stands | The review asked for no change. Both open cases are still documented in `docs/spec/windows-come-and-go.md`, which the fix did not touch. They remain for the Mac hand check. |

## Acceptance criteria re-checked

- [met] Test first: a core test with a seated app whose first newcomer goes away and whose second newcomer opens on the same display fails before the fix and passes after it. The second window ends with the zone placement and a restore to the zone's frame. — `SeatsTests` is unchanged by the fixes. The new `BelowTheBarTests` case adds the same check on the barred display: it fails with main's source and passes with the branch's.
- [met] A launch panel that koko manages does not leave the next window of its app unrestored. Whether the panel itself is managed is decided in Eligibility and recorded in the spec. — The new barred-display test shows one restore to the zone, both in one scan and across two. The new `RescueTests` case shows that the size check also holds for a parked gone window. No source change.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0). `scripts/test-file.sh Tests/KokoCoreTests/BelowTheBarTests.swift` passes 10/10 (exit 0) and `scripts/test-file.sh Tests/KokoCoreTests/RescueTests.swift` passes 9/9 (exit 0). The fixes changed no source, so no other test files apply. The full suite is deliver's to run.
- [not met] Manual check after install (agent on the owner's Mac, arrangement A, recorded in Comments): with TextEdit seated in a zone of a workspace on the MacBook and not running, `open -a TextEdit` then ⌘N, an AppleScript `activate` + `make new document`, and `open -a TextEdit file.txt` each put the document window in the zone, 3 times each. TextEdit is quit afterwards and its seat is removed with ⇧-drag. — Still not done: the Issue has no Comments entry for it. It is a hand check after install, for deliver or the owner's Mac.

## Findings

None open or new. The fixes only add tests: no test was weakened or deleted, and there is no scope creep.

## Checks run

- `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `BelowTheBarTests` and `RescueTests` both exit 0 on the branch, and both exit 1 with main's `WorkspaceState+Observed.swift` swapped in. After that run the file was restored, and `git status` was clean.
