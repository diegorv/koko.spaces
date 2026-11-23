VERDICT: APPROVED

# 07 re-review, round 2

Fixes reviewed: `git diff f904ecb..HEAD` (commit 8072e9d). It changes one doc comment in `Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift`, one spec sentence in `docs/spec/displays.md`, and the review's `## Resolution` section. No source code changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | nit | rejection stands | No change asked for. The updated `CrossingDisplaysTests` expectation is unchanged since round 1, and `CrossingDisplaysTests.swift` passes here (exit 0, 22 tests). The owner may still confirm the default (join the workspace shown there). |
| 2 | nit | resolved | `docs/spec/displays.md:211` now says a ⇧ drop or a drop outside every zone leaves the window free in its own workspace, and the re-assert then takes it to that workspace's display. This matches the code: `drop()` (`WorkspaceState+Pointer.swift:107-112`) records `.free(frame:display: own.id)` in the window's own workspace, and `reassertDeskOnNewDisplays` (`WorkspaceState+DisplayChange.swift:183-204`) "restores every member of the workspace it shows, wherever it is". No test covers that path (see finding 1). The sentence documents existing behavior, which is what the nit asked for. |
| 3 | nit | resolved | `DisplayChangeKeepsWorkspacesTests.swift:226-227` reads "Seen in `RandomSequenceTests`, seed 1 with the `workspaceMove` weight at 0.005.", which matches round 1's probe. |

## Acceptance criteria re-checked

- [met] Test first: a fixed-sequence core test reproduces the `seatsInTheLayout` failure of a drop after a display change seen mid-drag, and passes after the fix. — The fixes only changed the test's doc comment. The test body is unchanged since round 1 (red probe recorded there). `scripts/test-file.sh Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift` exit 0, 21 tests.
- [met] With the fix, `RandomSequenceTests` passes for the three seeds at `workspaceMove` weight 0.005 as well as 0.012. — The fixes do not touch code. `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exit 0, 4 tests at the tree's 0.012. Round 1's probe at 0.005 still applies because `WorkspaceState+Pointer.swift` is unchanged since then.

## Findings

1. **nit**: `docs/spec/displays.md:211`. The new sentence about a ⇧ or zoneless drop while a re-assert is pending has no test behind it, and the paragraph's evidence line cites only the zone-drop tests. It matches the code as read, and the fix report says it was not tested. Fix (optional): add a core test (⇧ drop on the MacBook after the mid-drag replug, then a button-up observation, expect Notes restored on the AW2724HF in Workspace 2), or leave it as is.

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`: `DisplayChangeKeepsWorkspacesTests` exit 0 (21), `CrossingDisplaysTests` exit 0 (22), `RandomSequenceTests` exit 0 (4).
- No regression, no weakened or deleted test, no scope creep: the fix diff is one comment line, one spec sentence and the review's resolution notes.
- Not run: the full suite (deliver's). Not hand-checked on multiple displays.
