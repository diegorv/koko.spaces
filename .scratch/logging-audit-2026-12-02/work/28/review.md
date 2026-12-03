VERDICT: APPROVED

## Acceptance criteria

- [met] **Filled in the same event:** — `windowLines` (`Sources/KokoPlatform/Engine/EventChangeLines.swift:196-201`) writes `window <k> gone -> filled by window <j> ws <w>` when no place is left and the gone window's own workspace (`was[key]`) holds its member with another window after the event, else `gone -> forgotten` (`:202-203`). Tests `a gone window whose place another window filled in the same event names it` (give-back refilled by window 8 moving in from ws 2, and a newcomer joining into member 4) assert the whole line list, so no `forgotten` line can slip in; `a gone window that left no place is forgotten` (`EventChangeLinesTests.swift:149`) still passes unchanged.
- [met] **Place endings:** an ended place with no filler writes: — `placeLines` (`EventChangeLines.swift:302-308`): workspace absent from `after.workspaces` -> `dropped ws <w>: workspace gone`; else provisional -> `dropped ws <w>: window closed`; else `expired ws <w>`. Tests `a waiting place that ended with no window in it expired`, `a provisional place that ended with no window in it was dropped because the window closed`, and `a place whose workspace went with the event was dropped, waiting or provisional` (loops over both kinds, so the workspace check's priority over the provisional one is pinned). Checked against every core drop path: `settlePlaces` (`WorkspaceState+WaitingPlaces.swift:160-170`), `settlePlacesAtLaunch` (`:214`, provisional with its process running, so `window closed` holds), `dropPlaces(ownedBy:)` from delete (`WorkspaceState+Delete.swift:77-78`) and cancel (`WorkspaceState+Switch.swift:273-274`), both of which remove the workspace in the same event.
- [met] **Unchanged:** `settled` and `filled by window` place lines are unchanged. — The `settled` and `filled by window` branches (`EventChangeLines.swift:294-301`) are untouched in the diff; `a provisional place settles into a waiting one` and `a place a window filled names that window` pass unchanged.
- [met] **The spec** paragraph lists the new texts. — `docs/spec/persistence-and-recovery.md:251` now lists `gone -> filled by window 8 ws 1`, `place 4 dropped ws 3: workspace gone` (a delete, a cancelled new workspace), `place 4 dropped ws 1: window closed` (provisional) and `place 4 expired ws 1` (waiting). No other doc in `docs/` or `skills/` names the old texts (grep).
- [met] **Tests, written first and seen failing:** — I put main's `EventChangeLines.swift` back under the branch's tests (saved copy, restored after; tree clean): the run failed with 5 issues in 3 tests (the filled-by test, the window-closed test, the workspace-gone test); the renamed `expired` test passes on both, as it should. e2e: `goneFilled`, `droppedClosed`, `droppedWorkspaceGone` added and `expired` renamed in `e2e/src/fixtures/events.ts:112,124-126`; the loop at `e2e/src/oracles/events.test.ts:113-114` parses every `changed` fixture as `other`, and `fixtures.test.ts` checks each names an existing Swift test that writes its text literally (passed at this tree, relay record).

## Checks

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0 (run here, under the 540 s bound).
- `scripts/test-file.sh Tests/KokoPlatformTests/EventChangeLinesTests.swift`: exit 0, 42 tests pass (run here at HEAD).
- Mutation: the same file against main's `EventChangeLines.swift`: exit 1, the 3 new tests fail (5 issues); source restored from a saved copy, `git status` clean.
- Cited from relay records, not re-run: `e2e/src/fixtures/fixtures.test.ts` and `e2e/src/oracles/events.test.ts` ("passed at this tree, relay record: `bun test src/fixtures/fixtures.test.ts src/oracles/events.test.ts`", cwd `e2e`), and the e2e typecheck (relay record: `bun run typecheck`, cwd `e2e`).
- Test files cited from records: 2. Test files run: 1 (`Tests/KokoPlatformTests/EventChangeLinesTests.swift`, twice: at HEAD and as the mutation). The test verdict rests on those three files.
- No command was stopped by the runner at its bound.
- Full suite not run: the ship driver runs it.
- Scope: the diff touches only `EventChangeLines.swift`, its test file, the e2e fixtures, the spec paragraph and the Issue's discovery record. No core change, as the Issue asks. D4 holds: none of the new lines starts with an oracle prefix.

## Findings

1. minor — `Tests/KokoPlatformTests/EventChangeLinesTests.swift:152` — The criterion's "in the same workspace" condition is not pinned: removing the workspace match from `windowLines` (finding the member in any workspace) leaves every test green. In practice member ids come from a monotonic counter (`IDCounters.swift:17`), and the only path that moves a member id across workspaces (delete) never loses a window in the same event, so this cannot misreport today. Fix (optional): add a case where window 7 is gone and member 4 is held by another window in workspace 2 after the event, expecting `gone -> forgotten`.
2. nit — `Sources/KokoPlatform/Engine/EventChangeLines.swift:168-171` — "so no place outlives the event" reads as a general rule. It only holds for the filled case the sentence describes. Could say "so no place is left after the event".

Not checked: the give-back path live (as the Issue says, it is read from the code), and two displays (the lines are per window and per place).

## Resolution

- Finding 1 (minor): fixed. `a gone window whose place another window filled in the same event names it` now also has a case where member 4 is held by window 8 in ws 2 after the event, expecting `window 8 joined ws 2 member 4 …` and `window 7 gone -> forgotten`. Mutation check: matching the member in any workspace makes that case fail (1 issue); source restored from the commit.
- Finding 2 (nit): fixed. The doc comment in `EventChangeLines.swift` and the matching test comment now say "so no place is left after the event".
