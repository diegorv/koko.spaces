# 03: A window brought in while building is announced

**Status:** ready-for-agent

**Blocked by:** 02

**What to build:** See `../spec.md`, owner decision 3 (2026-11-25). In build mode ⌘Tab or a Dock click on a parked window brings it into the workspace being built (`WorkspaceState+Activated.swift:45-58`, `:125-147`); outside build mode the same gesture switches workspace. That stays; from now on the HUD names the window and the panel says it happens.

Multi-display: the window can come from a workspace hidden or shown on the other display (the bring-in rule decides; unchanged); core test on fixture A. Not hand-checked on two monitors.

- [ ] Core: the bring-in returns `.announce("<app> brought into <workspace name>")` (core test); no announce outside build mode.
- [ ] Build panel: one line "⌘Tab or a Dock click on a window from another workspace brings it here."
- [ ] Docs: `docs/spec/build-mode-and-templates.md` (Bringing a window from another workspace).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
