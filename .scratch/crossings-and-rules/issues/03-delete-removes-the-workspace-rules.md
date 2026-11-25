# 03: Deleting a workspace removes its rules and preferred display

**Status:** ready-for-agent

**Blocked by:** 02

**What to build:** See `../spec.md`, owner decision 3 (2026-11-25). App rules, preferred displays and the `settings.json` variants are kept by workspace number (`AppRule.workspace`, `UserSettings.preferredDisplays`, `UserSettings.variants`), so after `koko delete 3` a new workspace that takes number 3 inherits them, and a rule for a deleted workspace is invisible. They follow the workspace: workspace-move-swap Issues 03–04 move them when a workspace is renumbered, and from now on deleting a workspace removes its rules, its preferred display and its variants entry, and the reply lists what was removed. Keeping them keyed by number is enough once renumbering and deleting carry them (no re-keying by workspace id).

Multi-display: a preferred display is per display; Engine tests on fixture A. Not hand-checked on two monitors.

- [ ] Engine: a real delete (CLI, menu alert, any path that sends `.delete`) writes `settings.json` in the same step without the deleted number's `appRules`, `preferredDisplays` entry and `variants` entry (`wroteSettings`; the core copy follows through `appRulesChanged`). EngineRequestTests read `settings.json` after a delete; then `koko new` takes number 3 with no rule.
- [ ] Reply `messages`: "removed rule <bundle id> → <n>" per rule and "removed preferred display <display name> for <n>"; a dry run lists them and writes nothing.
- [ ] Docs: `docs/spec/cli.md` (`koko delete`, `rule-set`, `prefer`), `docs/spec/windows-come-and-go.md` (rules by number), ADR-0011 (consequence), `skills/koko/SKILL.md` (the rule-by-number paragraph).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Notes

- Workspace-move-swap Issues 03–04 must be merged first (they make rules follow a renumber); relay cannot see a cross-feature block, so run that feature first.
