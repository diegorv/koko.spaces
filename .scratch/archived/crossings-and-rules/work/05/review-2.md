VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | No core test for deleting the AW2724HF's workspace from the MacBook with an explicit `into` (`shownOn != display` branch) | resolved | Commit 30faf588 adds two fixture-A tests to `Tests/KokoCoreTests/DeleteTests.swift:475-521`. Both set the AW2724HF's `previous` to Later (4), so `shownNext` (4) differs from `into`, and the first one asserts `deleteDestination(of: workspace2, on: macBook) == workspace4`. Into Workspace 1: Notes' window is a member of Workspace 1, its `display` is the MacBook, it is shown at `onTheMacBook(notesOnTheExternal)`, and the desk is `[macBook: 1, external: 4]` with the focus on the MacBook. Into Spare: Notes, Mail and Safari are Spare's and parked, Later stays empty, and the focus stays. These checks fail if `switchDesk` (`WorkspaceState+Delete.swift:83-85`) does not move the joined window or does not keep `focusedDisplay`. The `onTheMacBook` helper is the exact inverse of the existing `onTheExternal`. DeleteTests: 19 passed, exit 0. |
| 2 | nit | `docs/spec/cli.md:356` "after the alert's line" | resolved | The line now reads "after the \"N windows moved to …\" line", which matches the resolver's first message. |
| 3 | nit | `CommandParserTests.swift:1003-1005` doc comment no longer true for the delete row | rejection stands | Wording only. The test result does not change. The fix step recorded it as not fixed. |
| 4 | nit | `e2e/src/core/guard.test.ts:271` fixture argv lacks `--into` | rejection stands | The guard never parses argv, so no result changes. The fix step recorded it as not fixed. |

## Acceptance criteria re-checked

- [met] Resolver and core: the delete event carries the destination; the windows join it with today's placement rules; the reply's `acted.workspace` is the deleted one and `messages` say "N windows moved to <destination name>" (EngineRequestTests, dry run included). — The fix commit changes only tests and one doc line. The core path is unchanged since round 1. The two new DeleteTests cases now cover the `shownOn != display` branch with an explicit `into`, and they pass (`scripts/test-file.sh Tests/KokoCoreTests/DeleteTests.swift`, 19 passed, exit 0).
- [met] Help, `docs/spec/cli.md` (`koko delete`), `docs/spec/workspaces.md` (deleting), `skills/koko/SKILL.md`, e2e driver. — The stale sentence in `docs/spec/cli.md:356` is fixed. The other files are unchanged since round 1, which found them met.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The targeted checks pass: `swift build --build-tests && scripts/lint.sh` exit 0, and DeleteTests exit 0. The fixes touch no e2e file, so round 1's e2e runs still hold at this code. The full suite is deliver's to run.

## Checks run by this re-review

- `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/DeleteTests.swift`: exit 0, 19 tests passed, including both new cases.
- The bounded runner stopped no command (no exit 124).
- Not run: the full suite (deliver's step). Not hand-checked on two monitors.

## Findings

No new findings. The fix diff (`b1154e55..HEAD`) adds two tests, one test helper and one doc wording change. It deletes or weakens no test and touches no source code.
