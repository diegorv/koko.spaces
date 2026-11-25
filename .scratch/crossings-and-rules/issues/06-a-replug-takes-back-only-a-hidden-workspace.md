# 06: A replug takes back only a hidden workspace

**Status:** ready-for-agent

**Blocked by:** 05

**What to build:** See `../spec.md`, owner decision 6 (2026-11-25). Today when a display comes back it takes back the workspace it showed before it left, even from a display the owner has since switched or moved it to (`WorkspaceState+DisplayAssignment.swift:15-35`; ADR-0010, Decision bullet 8; `docs/spec/displays.md`, Plugging a display back in). From now on it takes it back only when that workspace is hidden; a workspace another display shows stays there, and the returning display gets what `assignWorkspacesToDisplays` gives otherwise (its preferred hidden workspace, else a new empty one, as workspace-move-swap Issue 01's source display does).

Multi-display: only exists with two or more displays; core tests on fixture A and the three-display fixture. Not hand-checked on two monitors (plug and unplug).

- [ ] Core: replug with the old workspace hidden → taken back (unchanged; test); shown on another display → stays, and the returning display shows the first hidden workspace whose preferred display it is, else a new empty one (core tests). `DisplayAssignmentTests` ~:99-114 changes because the decision changed: say so in Comments.
- [ ] `previous` and `returning` bookkeeping stay consistent (InvariantTests); `RandomSequenceTests` counters still fire.
- [ ] Docs: amend ADR-0010 (Decision bullet 8, with the date and the owner's reason: a command does what it says), `docs/spec/displays.md` (Plugging a display back in), GLOSSARY if "returning" is defined there.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.
