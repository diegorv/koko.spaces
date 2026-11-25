# 02: Build mode ends only when asked

**Status:** ready-for-agent

**Blocked by:** 01

**What to build:** See `../spec.md`, owner decision 2 (2026-11-25). Today any switch, `koko new`, show all or delete on any display ends build mode on the build display and closes its name prompt and the Engine's template/variant prompts (`switchDesk`, `WorkspaceState+Switch.swift:36-53`; `showAll`; `WorkspaceState+Delete.swift:64-71`; `Engine.swift:387-395`). From now on build mode ends only by ⌃⌥⌘M, Esc, the panel's Done, or a switch on the build display itself (which includes deleting the workspace being built). Actions on another display leave it, and its prompts, alone.

Claude's reading of the cases the decision does not name, to confirm with the owner: show all while building is refused (hotkey: HUD "Finish build mode first (⌃⌥⌘M)"; CLI: `refused`), because ending build mode for it is the side effect the decision removes; `koko new` / ⌃⌥⌘N on another display while build mode's name prompt is open is refused the same way, since there is one name prompt.

Multi-display: the whole rule is about two displays; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: `switchDesk` ends build mode and the name prompt only when `display == desk.buildDisplay`; a switch, move, swap or delete on another display leaves `desk.view`, `buildDisplay` and `namePrompt` as they were (core tests per event). The tests that pinned the old ending change because the decision changed: list them in Comments.
- [ ] Show all and the second name prompt while building: refused as above (core tests for the hotkey events, CommandResolverTests for the CLI).
- [ ] Engine: the template/variant prompts close only when build mode ends (Engine test).
- [ ] `RandomSequenceTests`/`RandomEngineRun`: guard counters still above 0 on the same seeds; tune only the new draws if needed and say so in Comments.
- [ ] Docs: `docs/spec/build-mode-and-templates.md` (how build mode ends), `docs/spec/switching-and-show-all.md`, `docs/spec/cli.md` (the "ends show all, build mode and the name prompt" phrases), `skills/koko/SKILL.md`.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
