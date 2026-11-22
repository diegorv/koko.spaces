VERDICT: APPROVED

Re-review, round 2, of the fixes after the review (`git diff 3c171dd..HEAD`, HEAD 239c497) on branch issue/07-display-changes-keep-each-displays-workspace.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `WorkspaceState+DisplayChange.swift:67-70` clears `namePrompt` and sets `desk.view = .normal` when `desk.shown[main]` is no longer the prompt's workspace, which matches `switchDesk` (`Switch.swift:31`). The new test "an unplug that hands the MacBook the AW2724HF's workspace while the name prompt is open closes the prompt" passes on HEAD. I removed the four lines in an export of HEAD and the test failed there (`namePrompt == nil` and `desk.view == .normal`, 2 issues), so it is a true test-first test. The doc comment and displays.md (unplugging) state the rule. |
| 2 | minor | resolved | The parameterized test "in arrangement B a drop snaps into a zone of a layout keyed to the AW2724HF, and is free without one" runs the real pointer down/dragged/up path in B. With an AW layout it expects one `.restore` into the AW's left half and a `.zone(id: 90, display: external)` placement. Without one it expects no effect and `.free(frame: dropped, display: external)`. Invariants are checked. It passes. |
| 3 | nit | resolved | The A to B test now hides Terminal's workspace (new workspace, build mode off). It expects exactly one park in A to B, Terminal at the MacBook's park point in B, and Terminal's re-park at its park point in A on the way back. The existing assertions (desk unchanged, memberships, displays, shown frames translated) are kept. The old "no park at all" assertion was replaced by a stricter count plus point, so nothing was weakened. |
| 4 | nit | resolved | `docs/spec/displays.md:262` now says "to be smoke-checked by the owner after install (not yet run)". |
| 5 | nit | rejection stands | No change. The two readings differ only with three or more displays, which is outside MVP 03. The default is stated in displays.md:167 and in the Comments, and it is deferred to Issue 13 or later, as the review recommended. |

## Acceptance criteria re-checked

- [met] Test first: a main-display change A→B switches no workspace. Each window keeps its display, and its frame is translated by its display's origin shift ((-242,-1080)→(0,0) for the AW). B→A gives the original frames back. — The A to B test still asserts `desk == before.desk`, unchanged memberships and displays, and shown frames translated by the shift and restored on B to A. A hidden workspace now pins the re-park at the moved park point (finding 3). `DisplayChangeKeepsWorkspacesTests` exits 0.
- [met] Test first: snap in arrangement B reads only a layout keyed to the AW, and a workspace with no AW layout shows no zones there. A state saved in B with layouts keyed to the AW, after B→A, shows no zones on the MacBook for a workspace with no MacBook layout. — There is now a drop test in B with and without an AW layout (finding 2), next to the existing `ZoneOverlayModel` tests. All pass.
- [met] docs/spec/displays.md and docs/spec/persistence-and-recovery.md state the final display-change rule, the arrangement-B gaps (no zones for a workspace with no AW layout until Issue 12, no snapping on the MacBook in B until Issue 13), that this Issue is installed in arrangement A, and each behaviour's multi-display status. `displays.md:266-267` is replaced. — The fixes add the name-prompt rule to the unplugging bullet and correct the smoke-check status wording (displays.md:167, 262). The rest is unchanged since round 1, which marked it met.
- [not met] Manual check after install (owner, MacBook plus AW2724HF, starting in arrangement A; recorded in Comments): `scripts/smoke.sh unplug` passes, the AW's workspace comes back on replug, and no window changed workspace across it. `scripts/smoke.sh unplug --lid` passes, and it runs once with the AW's windows moved off it first, so the MacBook's work shows on the AW with the lid closed. The Comments record whether macOS reopened in A or B. `scripts/smoke.sh desk_check` passes after each change. — This is still the owner's check after install, and it has not been run. Nothing in the fixes changes `scripts/smoke/unplug.py`.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. The targeted test files listed below each exit 0. The full suite is deliver's to run.

## Findings

1. nit — Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:67: the fix also closes the prompt on a same-displays main-display change (A to B while the prompt is open), and no test on the branch covers that case. I think the behaviour is right: in B, `cancelNewWorkspace`'s guard (`Switch.swift:94`, `created == desk.shown[main]`) could no longer act, so leaving it open would recreate finding 1. My throwaway probe in an export confirms it. After A to B with the prompt open, `namePrompt == nil`, the view is `.normal`, the MacBook keeps the created workspace, the invariants hold, and a new ⌃⌥⌘N opens a prompt again. Fix (optional): add that probe as a test, or leave it as is. The owner should confirm the extra close is wanted, as the fix report asks.

## Checks run by this re-review

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each with exit status 0: DisplayChangeKeepsWorkspacesTests (18 tests, up from 16, none removed), DisplayChangeTests, OwnerDisplayChangeTests, DisplayAssignmentTests, SwitchTests, InvariantTests, RandomSequenceTests, ObservedTests, DropTests, BuildModeTests, NamePromptModelTests.
- Test first for finding 1: in an export of HEAD with the fix's four lines removed, the new prompt test fails (2 issues). Nothing from that export was added to the worktree.
- Scope: the fix commit touches only `WorkspaceState+DisplayChange.swift`, its test file, `docs/spec/displays.md` and the review's Resolution. No scope creep, and `ledger.md` is untouched.
