# 05: koko delete names where the windows go

**Status:** ready-for-agent

**Blocked by:** 04

**What to build:** See `../spec.md`, owner decision 5 (2026-11-25). Today `koko delete <ws> --yes` puts the deleted workspace's windows into a workspace koko picks (rules, then the display's choice; `WorkspaceState+Delete.swift:12-22`, `:49-61`; `CommandResolver.swift:277-297`), and `--yes` skips the alert that would name it. From now on `koko delete <ws> --into <workspace> --yes` is required: the windows go to the named workspace. The menu's alert (which already names its destination) and its rule are unchanged.

Multi-display: the destination may be shown on either display or hidden; when the deleted workspace is shown, what its display shows next follows today's rule (`WorkspaceState+Delete.swift:64-79`); only the windows' destination becomes explicit. Core and Engine tests on fixture A. Not hand-checked on two monitors.

- [ ] Parser: `--into <workspace>` required (usage error, exit 2, before any connection, also with `--dry-run`); `--into` equal to the deleted workspace: usage-level refusal (CommandParserTests / CommandResolverTests).
- [ ] Resolver and core: the delete event carries the destination; the windows join it with today's placement rules; the reply's `acted.workspace` is the deleted one and `messages` say "N windows moved to <destination name>" (EngineRequestTests, dry run included).
- [ ] `--display` on `delete` (made required by explicit-cli 01): if the destination makes it redundant, drop it from `delete` and say why in Comments; otherwise keep it and state its remaining role in help.
- [ ] Help, `docs/spec/cli.md` (`koko delete`), `docs/spec/workspaces.md` (deleting), `skills/koko/SKILL.md`, e2e driver.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
