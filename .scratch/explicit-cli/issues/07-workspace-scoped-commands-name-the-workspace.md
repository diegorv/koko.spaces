# 07: Workspace-scoped commands name the workspace

**Status:** resolved

**Blocked by:** 06

**What to build:** See `../spec.md`, owner decisions 2026-11-25 (default 3; explicit-seats question 6). `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat` and `unseat` act on a workspace, but today they name a display and act on whatever it shows. From now on they take `--workspace <ws>` (required; number, name or `id:<n>`, the `switch` selector) and no longer take `--display`. The workspace may be hidden. `seat`/`unseat` keep `--variant` optional (the active variant by default, named in `acted.variant`).

Multi-display: a shown workspace updates on the display that shows it, whichever that is; core tests with two displays (workspace shown on the other display, and hidden). Not hand-checked on two monitors.

- [x] Parser: the eight commands require `--workspace <ws>`; without it, a usage error (exit 2) `<command> needs --workspace <workspace>` before any connection, also with `--dry-run`; `--display` on them is a usage error naming `--workspace` (CommandParserTests, one parameterized test). `CommandRequest` cases carry `workspace: String` instead of `display: String?` (CommandRequestTests encoding).
- [x] Resolver: the workspace is resolved as `switch` resolves it (`no_such_workspace` / `ambiguous` with choices). The events name the workspace (`WorkspaceID`) instead of the display: `applyTemplate`, `applyVariant`, `addVariant`, `renameVariant`, `deleteVariant`, `seatApp`, `unseatApp`. The build panel's own events (`chooseTemplate`, `chooseVariant`, `createVariant`, `nameVariant`, `removeVariant`) are not changed.
- [x] A shown workspace (on either display): today's result on the display that shows it (restores included). A hidden workspace: its arrangement changes for the current configuration (zones are fractions, so no display is needed) and no `.restore` is returned; the windows take the new zones the next time it is shown. Core tests for each event, shown on the focused display, shown on the other, and hidden.
- [x] `save` stores the named workspace's zones (current configuration) as a template; a workspace with no zones is refused as today.
- [x] Reply: `acted.workspace` is the named workspace; `display` is the display that shows it, or absent when hidden (EngineRequestTests, dry run included).
- [x] Every caller passes it: help (usage lines and paragraphs), `docs/spec/cli.md` (each command, the table, the "--display required" list from Issue 01), `skills/koko/SKILL.md` (command list, the "pass `--display`" rule, the worked example's `template` step), e2e driver and its tests, `scripts/`.
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Show all: today `applyTemplate` changes nothing during show all; keep that rule for a shown workspace (modes-and-show-all Issue 01 turns it into a refusal).
- The selector rule for workspaces is in `CommandResolver` (`resolveSwitch`'s workspace lookup); reuse it.

## Comments

- 2026-11-25, branch `issue/07-workspace-scoped-commands-name-the-workspace`: `template`, `variant`, `save`, `variant-add`, `variant-rename`, `variant-delete`, `seat` and `unseat` take `--workspace <workspace>` (required) instead of `--display`; the workspace may be shown on either display or hidden, and the reply's `display` is the display that shows it, `null` when hidden. Help, `docs/spec/cli.md`, `skills/koko/SKILL.md`, the e2e driver and `scripts/smoke/cli.py` updated. Name correction for the Resolver criterion: the criterion has the two variant-event sets swapped. `createVariant`/`nameVariant`/`removeVariant` are the CLI's events and now take `in: WorkspaceID`; `addVariant`/`renameVariant`/`deleteVariant`, `chooseTemplate` and `chooseVariant` are the build panel's and keep `on: DisplayID`. The code is right; do not change it to match the criterion text. Deliver fix: the koko skill summary in `docs/spec/cli.md` names the `--workspace` rule. Tests: full suite passed at 94092b02 (`swift test` 428 + 1245 tests passed, `bun test` 305 pass / 1 skip / 0 fail, `bun run typecheck` exit 0). Review round 1: APPROVED (claude). Owner to check on two monitors: a workspace shown on the other monitor, a hidden one, and `scripts/smoke/cli.py` against the installed app.
