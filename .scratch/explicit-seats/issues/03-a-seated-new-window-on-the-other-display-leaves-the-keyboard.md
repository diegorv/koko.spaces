# 03: A seated app's new window on the other display leaves the keyboard alone

**Status:** ready-for-agent

**Blocked by:** 02

**What to build:** See `../spec.md`, owner decision 4 (2026-11-25). Today a new window of an app that the other display's workspace seats (and the shown one does not) joins that workspace, goes to the seat's zone and takes the keyboard (daily-workflow-gaps Issue 18; `WorkspaceState+Seats.swift:87-114`, `WorkspaceState+Observed.swift:294-301`). From now on it still goes there, but the keyboard stays where it was, and a HUD says where it went.

Multi-display: only exists with two or more displays; core tests on fixture A. Not hand-checked on two monitors.

- [ ] Core: the seated-newcomer path returns the restore into the seat zone and an `.announce("<app> opened in <workspace name> on <display name>")`, and no focus effect; `focusedDisplay` is unchanged (core tests; the Issue 18 tests that expected the focus change because the decision changed: list them in Comments).
- [ ] An app rule still wins over a seat (unchanged; one test keeps it pinned).
- [ ] Docs: `docs/spec/windows-come-and-go.md` (A seated app's new window goes to its seat on the other display), `docs/spec/build-mode-and-templates.md` (Seating bullet).
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
