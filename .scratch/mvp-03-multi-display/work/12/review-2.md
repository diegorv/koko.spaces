VERDICT: APPROVED

Re-review, round 2, of the fixes after .scratch/mvp-03-multi-display/work/12/review.md (964e988..8b94c42). The only code change is 8b94c42, doc comments in Sources/KokoCore/BuildMode/BuildModePanelModel.swift. The other changed file is review.md's "## Resolution".

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | nit | resolved | `BuildModePanelModel.swift:14-17` now says "the zone layout of the workspace `display` shows equals", and `:22-23` says "while the workspace `display` shows has zones to save". This matches the code: `init?` reads `state.shownWorkspace(on: main.id)` and `state.activeZonesOnMainDisplay`. A grep of Sources/KokoCore/BuildMode for "on `display`" and "`display` has" finds nothing left. Only comments changed, so no test is needed. |
| 2 | nit | rejection stands | The round-1 finding itself asked for no change. `Arrangement.zoneLayout: ZoneLayout?` makes a per-display lookup impossible, and the chooseTemplate, resize, cycle, read-model and seeding tests tell the old behaviour from the new one. |

## Acceptance criteria re-checked

- [not met] Manual check after install over the Issue 11 state (owner, docked in arrangement A; recorded in Comments): first copy `state.json` aside by hand (a step of this check, not a product backup). Existing snapped windows stay in their zones after a switch and after arrangement A→B→A; `scripts/smoke.sh zones` passes in A and B; `command koko state` succeeds. — This is the owner's hand check on the real Mac, and the Comments do not record it yet. The fixes do not touch it, and a reviewer cannot run it, so it does not block the verdict.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 with 0 warnings and `scripts/lint.sh` exits 0, both at 8b94c42. `scripts/test-file.sh Tests/KokoCoreTests/BuildModePanelModelTests.swift` exits 0 (9/9), and that is the test file of the only source file the fixes change. Deliver runs the full suite.

## Findings

None open or new. The fix touches only doc comments. No test was weakened or deleted, and nothing is out of scope: the diff is BuildModePanelModel.swift comments and review.md.

## Other checks

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0.
- Tests: BuildModePanelModelTests, exit 0.
- Not checked: the full suite (deliver's) and the owner's manual check.
