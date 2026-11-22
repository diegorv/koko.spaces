VERDICT: APPROVED

Re-review, round 2, of the fixes after review.md (8838bef..e2d95ac). The fix commit changes only docs/spec/switching-and-show-all.md, a doc comment in Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift and the review's own Resolution. No code or test changed.

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | Engine+Observing.swift:40, a trigger from one app can act on the frontmost app's parked window | rejection stands | The review offered two fixes, and the second was to record the wider window under the known limitations. docs/spec/switching-and-show-all.md:226 records it in "Not covered": the frontmost app is named even when it sent no trigger, the koko-switch race, and that it is visible and recoverable. `Engine+Observing.swift:38-41` is the `if let pid = activationAfterScan` block that sends it, so the reference is right. The pid-set fix stays with the owner, as the rare-race rule asks. Line 40 is unchanged on the branch. |
| 2 | nit | spec paragraph sat between the behavior and its Evidence line | resolved | :141 behavior, :143 its original Evidence (`WorkspaceState+Activated.swift:39-48`, …), :145 the new paragraph, :147 its Evidence. |
| 3 | nit | Evidence line claimed a hand check recorded in Comments | resolved | :147 now ends "the hand check after install (arrangement A) is still open". The Issue's `## Comments` is still empty, so that is accurate. |
| 4 | nit | 120-character doc-comment line in LiveWindowSystem.swift | resolved | No line in the file is over 120 characters now, and :129-137 wrap near 80. One short line remains, see finding 1 below. |

## Acceptance criteria re-checked

- [met] docs/spec/switching-and-show-all.md states the rule and its evidence. If the cause is a platform event order, the spec says so. — :145 states the rule and the Finder/TextEdit event order seen on the real Mac. :147 cites `Engine+Observing.swift:25-43` (`requestScan`, checked) and `LiveWindowSystem.swift:55-61` (the one `frontmostApplication` read through `frontmostPID:`, checked), plus the `EngineEveryDisplayTests` test, which passes. The behavior's own Evidence line is back next to it at :143.
- [not met] Manual check after install (agent or owner, arrangement A; recorded in Comments): the three steps above show workspace 1 on the AW with TextEdit in front and not parked. `scripts/smoke.sh displays` and `prompts` still pass. — Still not run. The Issue's `## Comments` is empty, and it needs the build installed, which comes after review. Deliver or the owner records it. The spec at :147 now says so.

## Findings

1. nit — Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:136 — The rewrap leaves "CoreGraphics list is not used instead: it is read" as a short line (about 55 characters) before a full one. Comment only, and lint passes. Fix: join :136-137 and wrap near 80, if anyone touches the comment again.

Not findings:
- Bullet :225 ("recorded in Issue 18's comments") was already in that wording on main. The fix only changed its line reference from `:25-42` to `:25-43`, and `requestScan` does end at :43. The "recorded in comments" wording predates the fix round, so it is outside this round's scope.
- No test was added, weakened or removed. The fix commit has no change under Tests/.

## Checks run

- Typecheck: `swift build --build-tests` exited 0 with 0 `warning:` lines, and `scripts/lint.sh` exited 0.
- Test files, each run with `scripts/test-file.sh`, exit status read directly:
  - Tests/KokoPlatformTests/EngineEveryDisplayTests.swift: 6 tests pass (the Issue 18 test with 3 cases).
  - Tests/KokoPlatformTests/EngineObservingTests.swift: 9 pass.
  - Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift: 11 pass.
  - `LiveWindowSystem` has no test file of its own, and its change is comment only.
- Not run: the full suite (deliver runs it), the manual check after install, and `scripts/smoke.sh displays` and `prompts`.
