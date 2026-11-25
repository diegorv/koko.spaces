# 02: Gather is explicit

**Status:** ready-for-agent

**Blocked by:** 01

**What to build:** See `../spec.md`, owner decision 3 (2026-11-25). Today applying a variant (`koko variant`, the panel, ⌃⌥⌘L, deleting the active variant) ends with `gatherSeatedApps` (`WorkspaceState+Variants.swift:103`, `WorkspaceState+Seats.swift:146-185`), which takes a parked window of each seated app that has no window there out of a hidden workspace. From now on no variant change gathers by itself. `koko variant <v> --gather` gathers; in build mode the panel asks before gathering.

Multi-display: gather never takes from a workspace another display shows (unchanged); core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: `applyVariant`, `chooseVariant`, `cycleVariant` and `deleteVariant`/`removeVariant` of the active variant do not gather; a new flag on `applyVariant` (or a separate `Event.gather(workspace)`, whichever keeps one code path) gathers as today. `GatherTests` cases change to the explicit form because the decision changed: list them in Comments. A relaunch's return to the first variant still gathers nothing.
- [ ] CLI: `koko variant <v> --gather` (with `--workspace` once explicit-cli 07 is in, else `--display`); the reply lists each gathered window in `messages` ("gathered window <key> (<app>) from <workspace name>") and `changed` is true when one moved (CommandParserTests, EngineRequestTests, dry run included).
- [ ] Build mode: after choosing a variant in the panel, when gathering would move at least one window, the panel shows "N windows of seated apps are in hidden workspaces" with a Gather button that sends the gather; choosing the variant alone gathers nothing. A core or model test for the count; the button is checked by hand.
- [ ] Docs: `docs/spec/build-mode-and-templates.md` (A variant change), `docs/spec/cli.md` (`koko variant`, `variant-delete`), help, `skills/koko/SKILL.md` (the seat rule saying applying a variant gathers).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
