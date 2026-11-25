# 04: koko renumber names the workspace and its new number

**Status:** ready-for-agent

**Blocked by:** 03

**What to build:** See `../spec.md` and Issue 03 (owner decision 6, 2026-11-25). The CLI form of the reorder, with every target named: `koko renumber <workspace> <n> [--dry-run] [--if-rev <revision>] [--json]` gives `<workspace>` number `n` (1–9). The workspace that holds `n` takes `<workspace>`'s old number; a workspace with no number that takes a held `n` leaves the other with none (the MVP 05 rule). Same default-name, settings and HUD rules as Issue 03. No `--display`: the rule acts on a workspace, not a display.

Multi-display: no display involved; core and Engine tests only.

- [ ] Parser: `CommandRequest.renumber(workspace:number:)` + `Command.renumber = "renumber"` with encoding; `n` outside 1–9 or not an integer is a usage error (exit 2) before any connection (CommandParserTests).
- [ ] Resolver and Engine: an unknown workspace is `no_such_workspace` with choices; `n` equal to the current number is `changed: false`; otherwise the same core rule as Issue 03, so a new `Event` case (or Issue 03's event generalized to a target number) is shared, not duplicated. Reply `acted.workspace` names the workspace renumbered (CommandResolverTests, EngineRequestTests, dry run included, which writes no settings).
- [ ] `settings.json` after a real run: `appRules`, `preferredDisplays` and `variants` moved with each workspace (EngineRequestTests).
- [ ] Help line and paragraph in `KokoCommand.help`; `docs/spec/cli.md` (command section, table); `skills/koko/SKILL.md` command list; e2e driver (`contractCommands`, a `renumber` method) and one driver test.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
