# 03: A window brought in while building is announced

**Status:** resolved

**Blocked by:** 02

**What to build:** See `../spec.md`, owner decision 3 (2026-11-25). In build mode ⌘Tab or a Dock click on a parked window brings it into the workspace being built (`WorkspaceState+Activated.swift:45-58`, `:125-147`); outside build mode the same gesture switches workspace. That stays; from now on the HUD names the window and the panel says it happens.

Multi-display: the window can come from a workspace hidden or shown on the other display (the bring-in rule decides; unchanged); core test on fixture A. Not hand-checked on two monitors.

- [x] Core: the bring-in returns `.announce("<app> brought into <workspace name>")` (core test); no announce outside build mode.
- [x] Build panel: one line "⌘Tab or a Dock click on a window from another workspace brings it here."
- [x] Docs: `docs/spec/build-mode-and-templates.md` (Bringing a window from another workspace).
- [x] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Comments

- 2026-11-25, branch `issue/03-a-window-brought-in-while-building-is-announced`: a window brought in while building now returns `.announce("<app> brought into <workspace name>")` (none outside build mode); the build panel has the line "⌘Tab or a Dock click on a window from another workspace brings it here."; `docs/spec/build-mode-and-templates.md` describes both, and after review says only a hidden workspace's window is brought in, with its multi-display status in the "Multiple displays" section. Review round 1: APPROVED (two minor doc findings, both fixed). Full suite at 3ac99f8a: swift test 431 + 1264 tests passed, bun test 305 pass / 1 skip / 0 fail, typecheck passed (exit=0).
