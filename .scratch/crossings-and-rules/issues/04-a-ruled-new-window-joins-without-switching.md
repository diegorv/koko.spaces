# 04: A ruled app's new window joins without switching

**Status:** ready-for-agent

**Blocked by:** 03

**What to build:** See `../spec.md`, owner decision 4 (2026-11-25). Today a ruled app's new window switches a display to the rule's workspace (the display showing it, else the preferred one, else the focused one) and takes the keyboard (`followAppRules`, `WorkspaceState+AppRules.swift:44-79`). From now on it joins the rule's workspace without switching any display or taking the keyboard: shown on a display, it goes there (into its seat, if any); hidden, it is parked with the workspace. A HUD says "<app> opened in <workspace name>" (and "(hidden)" when hidden). A rule can opt into today's behavior with a `switch` flag.

Multi-display: the joined workspace may be on either display or hidden; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: `followAppRules` without `switch` returns no `switchDesk` and no focus effect; a window of a hidden workspace is parked; a window of a workspace shown on the other display is restored there; `focusedDisplay` and `desk.shown` are unchanged; the HUD `.announce` above (core tests per case). Tests that pinned the switch (`AppRulesTests` ~:215, :237) change because the decision changed: list them in Comments.
- [ ] `AppRule` gains `switch: Bool` (default false; `settings.json` `{"app": …, "workspace": 2, "switch": true}`, the key left out when false); with `switch: true` the rule does exactly today's switch and focus (core test). `koko rule-set <bundle-id> <workspace> [--switch]`; `koko rules` prints it (CommandParserTests, EngineRequestTests). Settings › Apps: a "Switch to its workspace" toggle per rule.
- [ ] A preferred display matters only to `switch` rules now (and replug, Issue 06): state it in help and docs.
- [ ] Docs: `docs/spec/windows-come-and-go.md` (rules, and the torn-out tab case: a tab torn out of a ruled browser now joins the rule's workspace and, when that is hidden, is parked; say so as a known limit), ADR-0011 (consequences), `docs/spec/cli.md` (`rule-set`, `rules`), help, `skills/koko/SKILL.md` (rule paragraphs).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
