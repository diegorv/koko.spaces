VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `WaitingPlaceTests.with a 0 s validity a place outlives the observation of its quit and is deleted at the next` (`Tests/KokoCoreTests/WaitingPlaceTests.swift:336-353`) sets `waitingPlaceSeconds` 0, quits Terminal at 10 s, expects places 1 and 2 and member 1 still known, then expects no places and member 1 unknown at 10.001 s. Expiry is `end <= time` (`WorkspaceState+WaitingPlaces.swift:107`), so a swapped order would delete the place at 10 s. I moved `settlePlaces(at:)` after the gone loop in `WorkspaceState+Observed.swift:286` myself: the new test failed with 2 issues (lines 345 and 346). I restored the file from a saved copy, and the worktree was clean afterwards. With the code as it is, the suite passes. |
| 2 | nit | resolved | `docs/spec/windows-come-and-go.md:103` now marks `ClosedAppPolicy.swift:1-7` and `Workspace.swift:10`, `:15` with "(these two back only the closed-app-policy sentence)". That is one of the two fixes the review offered. |
| 3 | nit | rejection stands | `Tests/KokoCoreTests/VariantTests.swift:409` keeps its old name. The finding was naming only and changes nothing the test checks, so leaving it is acceptable. It is not tracked further. |

## Acceptance criteria re-checked

- [met] Test first: a place captured while koko runs is kept by an observation 9 min 59 s after its quit and deleted by the first observation at least 10 min after it. Its member id then leaves every `remembered`. A place loaded by `relaunch` is valid until 10 min after the launch observation's `time`, whatever its validity before the relaunch. — The tests round 1 cited are unchanged. The new 0 s validity test also pins that a place is not expired by the observation that captured it. `WaitingPlaceTests` passes (15 tests).
- [met] The doc comments are updated: `remembered`, invariant 11, `forgetWindow`, `observe`, `apply`, the Codable transient list, `relaunch` and `persistedPart`. So is windows-come-and-go: W:4's quit half, W:89-95, the renamed W:97 section, W:165, W:171's sentence, W:209 and the 10 min and 30 s Fixed values. persistence-and-recovery :11 and :135 and workspaces.md (:53, :129) are updated too. — The only doc change in this round is the Evidence line at `windows-come-and-go.md:103`, and it is accurate. Nothing else in the docs changed since round 1.
- [met] The typecheck check and the full suite pass. — At HEAD e1b77dbd, `swift build --build-tests` exits 0 (bound 540 s) and `scripts/lint.sh` exits 0. `scripts/test-file.sh Tests/KokoCoreTests/WaitingPlaceTests.swift` exits 0 (15 tests). The fixes change no `Sources/` file. The full suite is the ship driver's to run, once before delivery.

## Checks

- `relay check-records` listed no record of this tree. I cited 0 test files from records and ran 1: `Tests/KokoCoreTests/WaitingPlaceTests.swift`, which passes. Under the order mutation it exits 1, and the restored code passes as above.
- The typecheck passes: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0.
- The runner stopped no command at its bound (no exit 124).
- Scope: the fixes touch `Tests/KokoCoreTests/WaitingPlaceTests.swift` (one test added), `docs/spec/windows-come-and-go.md` (one line) and the workflow's own `review.md`. No test was deleted or weakened, and no source code changed.

## Findings

None open or new.

Not checked: the full suite, and the other test files round 1 ran. The fixes change no source code, so they cannot affect those files.
