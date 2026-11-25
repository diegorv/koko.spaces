# 02: A crossing keeps the window's other placements

**Status:** ready-for-agent

**Blocked by:** 01

**What to build:** See `../spec.md`, owner decision 2 (2026-11-25). Today a member leaving a workspace (`moveMember`, `WorkspaceState+Membership.swift:44-56`) loses its placements in every variant and every display configuration (`Workspace.forgetPlacements`, `Workspace.swift:54-62`). From now on a crossing (your drag, after Issue 01) changes only the active placement: the source workspace keeps the member's placements in its other variants and configurations, so a window dragged or sent back to it finds them.

Multi-display: a crossing is a two-display case; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: on a crossing the source forgets only the member's placement in the active variant for the current configuration; the others stay, keyed by the member id (which `moveMember` keeps). When the member comes back (drag, send), switching to another variant or configuration puts it where that variant remembers it (core tests: drag A→B, drag back, apply variant 2 → its variant-2 zone).
- [ ] `InvariantTests`/the invariant checker: placements of a member that is not (or no longer) in the workspace are allowed, or kept apart (e.g. a `remembered` map on the workspace), whichever keeps the checker strict for current members; say which in Comments.
- [ ] A closed window's member still drops all its placements (unchanged; test).
- [ ] Send: decide in discovery whether `send` uses the same rule (it calls `moveMember` too); the owner's decision names crossings only, so a send keeps today's rule unless the shared code makes that impossible: say so in Comments.
- [ ] Docs: `docs/spec/build-mode-and-templates.md` (The memory), `docs/spec/displays.md`.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
