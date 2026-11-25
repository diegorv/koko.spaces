# 06: A replug takes back only a hidden workspace

**Status:** ready-for-agent

**Blocked by:** 05

**What to build:** See `../spec.md`, owner decision 6 (2026-11-25, narrowed the same day). Today when a display comes back it takes back the workspace it showed before it left, even from a display the owner has since switched or moved it to (`WorkspaceState+DisplayAssignment.swift:15-35`; ADR-0010, Decision bullet 8; `docs/spec/displays.md`, Plugging a display back in). From now on:

- Hidden → taken back (unchanged).
- Shown on a survivor that took it by itself at unplug (ADR-0010 bullet 7's takeover), and the owner has not switched that display since → taken back, as today: the survivor shows its `previous` when hidden, else one by the assignment rule. ADR-0010 bullet 7 and the owner's 2026-11-21 answer ("until the lost display comes back") stand.
- Shown on a display because the owner put it there (a switch on that display, or a workspace move) → stays there, and the returning display gets what `assignWorkspacesToDisplays` gives otherwise (the first hidden workspace whose preferred display it is, else a new empty one, as workspace-move-swap Issue 01's source display does).

Telling the two shown cases apart needs new desk state: mark the takeover at unplug (`adoptDisplays`), and clear the mark when the owner switches or moves a workspace onto that display. Name it in the domain's words; `state.json` needs no migration (owner: koko's files reset freely).

Multi-display: only exists with two or more displays; core tests on fixture A and the three-display fixture. Not hand-checked on two monitors (plug and unplug).

- [ ] Core: replug with the old workspace hidden → taken back (unchanged; test). Taken by a survivor at unplug and not switched since → taken back (unchanged): the flap test (`DisplayChangeKeepsWorkspacesTests` ~:206), the lid close/open test (~:477) and the mid-drag replug test (~:230) pass unchanged. Owner switched or moved it to another display during the absence → stays, and the returning display shows the first hidden workspace whose preferred display it is, else a new empty one (core tests, including a takeover followed by a switch away and back on the survivor, which counts as the owner's). `DisplayAssignmentTests` ~:99-114 changes because the decision changed: say so in Comments.
- [ ] `previous`, `returning` and the takeover mark stay consistent (InvariantTests: the mark names a connected display that shows the marked workspace, and that workspace is a gone display's `returning` one); `RandomSequenceTests` counters still fire.
- [ ] Docs: amend ADR-0010 (Decision bullet 8, with the date and the owner's reason: a command does what it says; bullet 7 is unchanged), `docs/spec/displays.md` (Plugging a display back in), GLOSSARY if "returning" is defined there.
- [ ] `swift test`, `cd e2e && bun test && bun run typecheck` pass.

## Comments

- 2026-11-25, first run blocked: the literal rule "shown on another display → stays" also covered the unplug takeover, which would reverse ADR-0010 bullet 7 and the owner's 2026-11-21 answer, and break the flap and lid-open tests. The owner chose the narrow reading above: only a workspace the owner put on another display stays.
