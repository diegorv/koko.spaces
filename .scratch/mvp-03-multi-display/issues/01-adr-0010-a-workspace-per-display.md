# 01: ADR-0010 records a workspace per display

**What to build:** Docs only. On 2026-11-21 the owner chose a workspace per display, like AeroSpace (`docs/decisions/mvp-03-scope.md`, "Owner decisions"). That replaces ADR-0007's one desk. The ADR, the glossary and the decision files must say so before any code changes, so that every later Issue can cite them. Line numbers below are from main at 9320820; the scope file is untracked there, so it is cited by heading.

The planning pass drafted some of this in the working tree: `docs/adr/0010-a-workspace-per-display.md`, ADR-0007's Status line and `GLOSSARY.md`. Check each item below against the draft and do only what is still missing.

Precondition: the planning files (`docs/decisions/mvp-03-scope.md`, `docs/adr/0010-a-workspace-per-display.md`, the ADR-0007 Status and `GLOSSARY.md` edits, and `.scratch/mvp-03-multi-display/`) are committed to main before this Issue runs. Relay-lite cuts its worktree from main, so drafts left uncommitted are not there, and the criteria cannot be checked against them.

- `docs/adr/0010-a-workspace-per-display.md`: Status, Context, Decision and Consequences, as in the scope file's "The model". Record the owner's answers to the nine questions (`docs/decisions/mvp-03-scope.md`, "Owner answers, 2026-11-21"): the recommendation for 1 to 8, and for 9 a "move this workspace to the other monitor" command after MVP 03.
- `docs/adr/0007-one-desk-across-displays.md:3`: the Status line reads "Superseded by ADR-0010".
- `docs/adr/0003-park-off-screen-not-native-spaces.md:11` and `:13` say windows park at "the main display". Amend them: a hidden window parks at a corner of the display it was last shown on, or of the main display when that display is gone. The corner rule (the first corner no other display reaches into) applies to that display. Add "Amended by ADR-0010" to the Status line (`:3`).
- `docs/decisions/ux-decisions.md:9` (item 4 of "Model", UX-4): mark the first clause, "One desk across all displays: switching changes every display at once", as superseded by ADR-0010. Mark the second clause, "Each workspace holds a zone layout per display", as superseded from MVP 03 Issue 10 by ADR-0010 (one zone layout per workspace and display configuration). Leave item 5 (`:10`, UX-5) as it is. Add a note to the MVP 03 phasing row (`:39`) pointing to ADR-0010 and the scope file.
- `docs/decisions/future-candidates.md:48` (D3): mark it answered on 2026-11-21: daily dual-display use. Close the per-display bar inset candidate (`:132`): one global `barTopInset` already applies to every display (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:28-30`). Under "Several displays (MVP 03)" (`:130`), add a "move this workspace to the other monitor" command (AeroSpace's move-workspace-to-monitor) as the first candidate after MVP 03, requested by the owner on 2026-11-21 (answer 9), and summon-workspace, workspace-to-monitor force assignment and next/prev monitor as candidates nobody requested.
- `GLOSSARY.md`: Desk, Shown workspace (replaces Active workspace), Focused display (new), Returning workspace (new), Switch, Main display, Tracked window, Send, Zone layout, Parking corner, Park point, Show all, Build mode, Rescue, Missing app, Effect, Invariant and Read model, worded as in the planning draft. Build mode says "the workspace shown on the build display", Effect "leaves the display's shown workspace no shown window", and Read model "the workspace each display shows". "Per-display workspace" leaves Desk's _Avoid_ line. The Missing app sentence starting "Until MVP 03, a window moved to another display" goes.

**Files:** docs/adr/0010-a-workspace-per-display.md, docs/adr/0007-one-desk-across-displays.md, docs/adr/0003-park-off-screen-not-native-spaces.md, docs/decisions/ux-decisions.md, docs/decisions/future-candidates.md, GLOSSARY.md

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- The owner decisions of 2026-11-21 are settled. The ADR records them and does not reopen them.
- Zone layout (glossary): the "one layout per workspace that follows it" wording belongs to Issue 10. Until Issue 10 it depends on owner question 6, so state it as the zones-stage rule, not as today's behaviour.
- Follow `docs/agents/domain.md` for the ADR and glossary format. Plain, short sentences.
- Docs only: no source or test file changes, so there is no test-first step (SW-20 covers application code). The typecheck check and the suite only confirm that nothing else moved.
- Multiple displays: docs only. The ADR records that multi-display behaviour has not been checked by hand beyond the 2026-11-21 checks (MVP 02 Issues 22 and 23, `docs/spec/displays.md:219-229`).

- [ ] `docs/adr/0010-a-workspace-per-display.md` exists with Status, Context, Decision and Consequences, names ADR-0007 as superseded, and records the owner's nine answers of 2026-11-21 under "Owner answers, 2026-11-21".
- [ ] ADR-0007's Status line reads "Superseded by ADR-0010". ADR-0003 no longer says "main display" for the parking corner or the park point's edge, and its Status names ADR-0010.
- [ ] `GLOSSARY.md` defines Desk, Shown workspace, Focused display, Returning workspace, Switch, Main display, Tracked window, Parking corner and Park point as in the planning draft. "Per-display workspace" is no longer under _Avoid_, the Missing app sentence about MVP 03 is gone, and no entry says "the active workspace" without a display.
- [ ] Both clauses of UX-4 in `docs/decisions/ux-decisions.md` are marked superseded by ADR-0010, and UX-5 is unchanged.
- [ ] `docs/decisions/future-candidates.md` marks D3 answered, closes the per-display inset candidate, lists the move-workspace-to-monitor command as requested for after MVP 03, and lists the other AeroSpace monitor commands.
- [ ] No file outside `docs/` and `GLOSSARY.md` changes.
- [ ] The typecheck check and the full suite pass.

## Comments
