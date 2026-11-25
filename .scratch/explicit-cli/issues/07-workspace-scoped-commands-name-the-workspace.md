# 07: Workspace-scoped commands name the workspace

**Status:** ready-for-agent

**Blocked by:** 06

**What to build:** See `../spec.md`, owner decisions 2026-11-25 (default 3; explicit-seats question 6). `template`, `variant`, `variant-add`, `variant-rename`, `variant-delete`, `save`, `seat` and `unseat` act on a workspace, but today they name a display and act on whatever it shows. From now on they take `--workspace <ws>` (required; number, name or `id:<n>`, the `switch` selector) and no longer take `--display`. The workspace may be hidden. `seat`/`unseat` keep `--variant` optional (the active variant by default, named in `acted.variant`).

Multi-display: a shown workspace updates on the display that shows it, whichever that is; core tests with two displays (workspace shown on the other display, and hidden). Not hand-checked on two monitors.

- [ ] Parser: the eight commands require `--workspace <ws>`; without it, a usage error (exit 2) `<command> needs --workspace <workspace>` before any connection, also with `--dry-run`; `--display` on them is a usage error naming `--workspace` (CommandParserTests, one parameterized test). `CommandRequest` cases carry `workspace: String` instead of `display: String?` (CommandRequestTests encoding).
- [ ] Resolver: the workspace is resolved as `switch` resolves it (`no_such_workspace` / `ambiguous` with choices). The events name the workspace (`WorkspaceID`) instead of the display: `applyTemplate`, `applyVariant`, `addVariant`, `renameVariant`, `deleteVariant`, `seatApp`, `unseatApp`. The build panel's own events (`chooseTemplate`, `chooseVariant`, `createVariant`, `nameVariant`, `removeVariant`) are not changed.
- [ ] A shown workspace (on either display): today's result on the display that shows it (restores included). A hidden workspace: its arrangement changes for the current configuration (zones are fractions, so no display is needed) and no `.restore` is returned; the windows take the new zones the next time it is shown. Core tests for each event, shown on the focused display, shown on the other, and hidden.
- [ ] `save` stores the named workspace's zones (current configuration) as a template; a workspace with no zones is refused as today.
- [ ] Reply: `acted.workspace` is the named workspace; `display` is the display that shows it, or absent when hidden (EngineRequestTests, dry run included).
- [ ] Every caller passes it: help (usage lines and paragraphs), `docs/spec/cli.md` (each command, the table, the "--display required" list from Issue 01), `skills/koko/SKILL.md` (command list, the "pass `--display`" rule, the worked example's `template` step), e2e driver and its tests, `scripts/`.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Show all: today `applyTemplate` changes nothing during show all; keep that rule for a shown workspace (modes-and-show-all Issue 01 turns it into a refusal).
- The selector rule for workspaces is in `CommandResolver` (`resolveSwitch`'s workspace lookup); reuse it.
