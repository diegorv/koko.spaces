VERDICT: APPROVED

Re-review, round 2, of the fixes in `35f7aee` (`git diff 057d2d6..HEAD`): one test added to `Tests/KokoCoreTests/BarSnapshotTests.swift`, citation and wording changes in 11 `docs/spec/` files, and the `## Resolution` section of review.md. No source file changed.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | Spot-checked the renumbered citations against the branch: `StatusMenuModel.swift:189` (`showsWarning`), `:196-200` (trust switch), `:10-11` + `:203-215` (`isChecked` and the rows), `:191-193` (row shortcuts), `:216-226` / `:218-225` (items, Delete submenu), `:125-129` (`canSwitch` doc), `:201` (tiling row), `:178-181` + `:227` (unavailable hotkey), `:76-77` + `:228` (Settings); `WorkspaceState.swift:45-55` (`init`), `:80-85` (`targetDisplay`/`targetWorkspace`), `:88-95` / `:91-95` (Codable extension and `CodingKeys`, which the "not in the JSON" claims rest on), `:35-39` (`namePrompt`); `BarSnapshot.swift:133` (`appName` fallback) and `:128-134` (workspaces' apps by bundle id). Each one points at the code it names. |
| 2 | minor | still open (deferred to deliver) | No code change, which is the right call: the criterion's rule holds. But the Comment that records the reading and asks the owner to confirm it is not written yet. `## Comments` in the Issue file is empty, although the Resolution says, in the present tense, that the Comments record it. Deliver step 3 writes it. |
| 3 | minor | still open (deferred to deliver) | `## Comments` is still empty. The Build comment that lists the changed goldens and the renamed or replaced tests belongs to deliver step 3. |
| 4 | nit | resolved | `BarSnapshotTests` "past the main display the others go left to right, and at the same x top to bottom" sets `state.displays = [rightBelow, main, rightAbove, left]` and expects `[main, left, rightAbove, rightBelow]`. I traced both mutations by hand. Drop the y key and the stable sort keeps `rightBelow` before `rightAbove`, so the test fails. Drop the x key and `rightAbove` (y -1080) comes before `left`, so it fails. "Top to bottom" matches `Frame`, whose y grows downward (`Frame.swift:3-4`), so y -1080 is above. It passes (9 tests). It lives in `BarSnapshotTests` but exercises `WorkspaceState.displaysInReadingOrder`, which the snapshot, the label and `koko state` all share, so the file is acceptable. |
| 5 | nit | resolved | `menu-bar-and-login.md:11` now reads "it keeps showing the workspaces' names". `bar-bridge.md:192` now reads "posts once (read from the code; no test changes the displays)". |

## Acceptance criteria re-checked

- [met] Test first: StatusMenuModelTests pins the label when a shown workspace is unnumbered and the joined label is past `labelLimit`: numbered parts show their number, the unnumbered part its name shortened with … so the label fits `labelLimit` ("1 | Work…"). — The fix round left the code and tests unchanged (no source or StatusMenuModelTests change in `057d2d6..HEAD`). The round-1 evidence still holds: the test pins "1 | Overflo…", "Overflo… | 1" and "Scratc… | Ab", each `labelLimit` long. The one open item is the owner confirming the reading of "1 | Work…" (finding 2), which goes in Comments during deliver.
- [met] Test first: BarSnapshotTests golden JSON with two displays: `displays` lists both with id, frame, isMain and active in the stable order; on fixture B the AW2724HF comes first; `active` is the main display's workspace; equal desks encode to the same bytes; before launch `displays` is empty and `ready` false. — The round-1 tests are unchanged. The new test pins the x-then-y part of the "stable order" for non-main displays. `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift` exit 0, 9 tests.
- [met] docs/spec/menu-bar-and-login.md, docs/spec/bar-bridge.md and docs/spec/koko-state.md state the new label, the menu-bar click rule, the snapshot and read-model shapes, each with its multi-display status. — The fix only renumbered citations and changed two sentences (finding 5). The label, click-rule, shape and status statements from round 1 are intact. The stale citations are fixed (finding 1).
- [not met] Manual check after install (owner, MacBook plus AW2724HF in arrangement A; recorded in Comments): the label and checkmarks are right in both menu bars; Rename… opened from each menu bar renames that display's workspace; both sketchybar bars still light their pills and switch with the six-key snapshot (if not, see Notes); `command koko state` lists both displays with their workspaces; `scripts/smoke.sh` setup, desk_check, parking, zones, prompts, race and displays pass in A. — Nothing has changed since round 1. The owner's check runs after deliver installs the build, and nothing is in Comments. Only the owner can do it, so it does not hold back the verdict.
- [met] The typecheck check and the full suite pass. — I ran the typecheck in this review: `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. `BarSnapshotTests`, the only test file the fixes touch, exits 0. The fixes changed no source, so the round-1 test files for the changed code still cover the branch. Deliver runs the full suite.

## Findings

1. **minor** (carried over from round 1, finding 2): `.scratch/mvp-03-multi-display/issues/11-menu-bar-and-koko-state-per-display.md` `## Comments`. Fix in deliver: record that the label keeps as much of an unnumbered name as fits ("1 | Overflo…", not the literal "1 | Work…"), and ask the owner to confirm it in the manual check.
2. **minor** (carried over from round 1, finding 3): the same `## Comments` section. Fix in deliver: add the Build comment that lists the changed goldens (`BarSnapshotTests` small-state golden gains `displays`; both `ReadModelTests` goldens move to schema 2) and the renamed or replaced tests (ReadModelTests x2, MainDisplayReadsTests, EngineEveryDisplayTests), as round 1 listed them.
3. **nit**: `.scratch/mvp-03-multi-display/work/11/review.md` `## Resolution` items 2 and 3 say the Comments "record" and "list" these things, in the present tense, but they are not written yet. Fix: none needed if deliver writes them. Otherwise, reword.

No regressions found. No test was weakened or deleted: the only test change is an addition. Nothing outside the Issue's scope changed: docs citations and one test.

## Checks run in this review

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift`: exit 0, 9 tests.
- I did not run the full suite: deliver runs it.
- The worktree was clean before this file was written.
