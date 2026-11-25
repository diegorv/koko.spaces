# 01: A window another app moves across displays is put back

**Status:** ready-for-agent

**Blocked by:** none

**What to build:** See `../spec.md`, owner decision 1 (2026-11-25). Today a shown window that another app or macOS moves onto another display (Rectangle, Raycast, the app itself, a script) is observed as a crossing (`WorkspaceState+Observed.swift`, `.crosses(destination, frame:)` at ~:520-524) and joins that display's workspace (`cross`, `moveMember`). Your own drag goes through the pointer path (`WorkspaceState+Pointer.swift:88-102`) and joins too. From now on only your own drag joins; an observed crossing with no koko grab is put back where its placement says (its zone, or its free frame on its own display), and a HUD says "<app> moved back to <display name>".

Multi-display: only exists with two or more displays; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: the observed `.crosses` outcome becomes a put-back: the window keeps its workspace, member and placements; the effect is a `.restore` to its placement's frame on its own display plus the `.announce` above (core tests: a free window and a zoned window moved by "another app" onto the other display).
- [ ] Unchanged, with a test each that pins it: a drag (pointer grab) across displays joins the destination's workspace; during show all an observed crossing of a hidden workspace's window keeps today's rule (it takes the display, not the workspace); a display unplug or replug is not a crossing.
- [ ] A window that keeps being moved back by its app does not loop forever: the put-back is attempted once per observed crossing and not re-sent while its restore is in flight (the existing restore-in-flight guard; a test that two observations in a row give one restore).
- [ ] `RandomSequenceTests`: counters for crossings still fire (drag crossings remain); tune only new draws, without shifting seeds.
- [ ] Docs: `docs/spec/displays.md` (a window moved to another display), `docs/spec/windows-come-and-go.md` if it describes it, ADR-0010's crossing line (amend: only a drag joins), GLOSSARY ("Crossing").
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
