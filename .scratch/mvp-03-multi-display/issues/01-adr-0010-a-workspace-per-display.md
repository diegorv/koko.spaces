# 01: ADR-0010 records a workspace per display

**What to build:** Docs only. On 2026-11-21 the owner chose a workspace per display, like AeroSpace (`docs/decisions/mvp-03-scope.md`, "Owner decisions"). That replaces ADR-0007's one desk. The ADR, the glossary and the decision files must say so before any code changes, so that every later Issue can cite them.

Main at f63ce5a already has `docs/adr/0010-a-workspace-per-display.md`, ADR-0007's Status line and the glossary edits, and the planning review added to the ADR and the glossary after that. Check each of them against the items below, and change them only where an item asks. ADR-0003, `docs/decisions/ux-decisions.md` and `docs/decisions/future-candidates.md` are unchanged since 9320820, so the line numbers below are the same at f63ce5a.

- `docs/adr/0010-a-workspace-per-display.md`: Status, Context, Decision and Consequences, as in the scope file's "The model". It records the owner's answers to the fourteen questions (`docs/decisions/mvp-03-scope.md`, "Owner answers, 2026-11-21"): the recommendation for 1 to 8, and for 9 a "move this workspace to the other monitor" command after MVP 03. Its Consequences say that multi-display behaviour has been hand-checked only in the 2026-11-21 checks (MVP 02 Issues 22 and 23) and that unplug, replug and the lid have not been checked by hand, and they give the rollback path through `state.json.bad`.
- `docs/adr/0007-one-desk-across-displays.md:3`: the Status line reads "Superseded by ADR-0010".
- `docs/adr/0003-park-off-screen-not-native-spaces.md:11`, `:13` and `:23` tie the parking corner, the park point's edge and the top-corner clearance to "the main display". Amend all three: a hidden window parks at a corner of the display it was last shown on, or of the main display when that display is gone. The corner rule (the first corner no other display reaches into) and the top-corner clearance apply to that display. Add "Amended by ADR-0010" to the Status line (`:3`).
- `docs/decisions/ux-decisions.md:9` (item 4 of "Model", UX-4): mark the first clause, "One desk across all displays: switching changes every display at once", as superseded by ADR-0010. Mark the second clause, "Each workspace holds a zone layout per display", as superseded from MVP 03 Issue 12 by ADR-0010 (one zone layout per workspace and display configuration). UX-8 (`:13`, "copies it into that workspace/display") and UX-11 (`:18`, "the layout picker per display") also give a per-display layout: mark both as superseded from MVP 03 Issue 12 by ADR-0010. Leave item 5 (`:10`, UX-5) as it is. Add a note to the MVP 03 phasing row (`:39`) pointing to ADR-0010 and the scope file.
- `docs/decisions/future-candidates.md`:
  - D3 (`:48`): mark it answered on 2026-11-21: daily dual-display use.
  - Close the per-display bar inset candidate (`:132`): one global `barTopInset` already applies to every display (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:28-30`).
  - Add a section `### After MVP 03 (owner-requested)` after the `### Tier 2: after that` section (before `## Where the rankings differ`), with the "move this workspace to the other monitor" command (AeroSpace's move-workspace-to-monitor), requested by the owner on 2026-11-21 (answer 9). The file header says "Nothing here is decided", and "**Several displays (MVP 03)**" (`:130`) sits under `## Corner cases`, so the requested command does not go there.
  - Under "**Several displays (MVP 03)**" (`:130`), add summon-workspace, workspace-to-monitor force assignment and next/prev monitor as corner cases nobody requested.
  - Every "MVP 03 Issue NN" that names the archived plan (`.scratch/archive/mvp-03-several-displays`, for example at `:48`, `:72-73`, `:101`, `:112` and `:192`) says "archived MVP 03 Issue NN", because "MVP 03 Issue 01" now names this Issue.
  - The Tier 3 membership entry (`:101`, "Moves to Tier 2 only if D3 says daily") is marked as planned in `.scratch/mvp-03-multi-display/` (Issues 04-06).
- `GLOSSARY.md`: the 18 entries Desk, Shown workspace (replaces Active workspace), Focused display (new), Returning workspace (new), Switch, Main display, Tracked window, Send, Zone layout, Parking corner, Park point, Show all, Build mode, Rescue, Missing app, Effect, Invariant and Read model follow ADR-0010, as on main at f63ce5a plus the planning review's edits. Build mode says "the workspace shown on the build display", Effect "leaves the display's shown workspace no shown window", and Read model "the workspace each display shows". Switch says that switching to a workspace another display already shows only moves focus there and moves no window (ADR-0010). The line under the intro says that entries citing ADR-0010 describe MVP 03's model and that `docs/spec/` is the as-built behaviour until its Issues land. "Per-display workspace" is not under Desk's _Avoid_ line. The Missing app sentence starting "Until MVP 03, a window moved to another display" is gone.

**Files:** docs/adr/0010-a-workspace-per-display.md, docs/adr/0007-one-desk-across-displays.md, docs/adr/0003-park-off-screen-not-native-spaces.md, docs/decisions/ux-decisions.md, docs/decisions/future-candidates.md, GLOSSARY.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- The owner decisions of 2026-11-21 are settled. The ADR records them and does not reopen them.
- Zone layout (glossary): the "one layout per workspace that follows it" wording belongs to Issue 12. Until Issue 12 it is the zones-stage rule, not today's behaviour.
- Follow `docs/agents/domain.md` for the ADR and glossary format. Plain, short sentences.
- Docs only: no source or test file changes, so there is no test-first step (SW-20 covers application code). The typecheck check and the suite only confirm that nothing else moved.
- Multiple displays: docs only. The ADR records that multi-display behaviour has not been checked by hand beyond the 2026-11-21 checks (MVP 02 Issues 22 and 23, `docs/spec/displays.md:219-229`).

- [x] `docs/adr/0010-a-workspace-per-display.md` exists with Status, Context, Decision and Consequences, names ADR-0007 as superseded, and records the owner's fourteen answers of 2026-11-21 (nine, then five from the planning review) under "Owner answers, 2026-11-21". Its Consequences say that multi-display behaviour has been hand-checked only in the 2026-11-21 checks (MVP 02 Issues 22 and 23) and that unplug, replug and the lid have not been checked by hand, and they give the rollback path through `state.json.bad`.
- [x] ADR-0007's Status line reads "Superseded by ADR-0010". In ADR-0003 (`:11`, `:13`, `:23`), the parking corner, the park point's edge and the top-corner clearance are on the display the window was last shown on, with the main display named only as the fallback, and its Status names ADR-0010.
- [x] `GLOSSARY.md`: all 18 entries listed above follow ADR-0010, as on main at f63ce5a plus the planning review's edits and this Issue's changes. Build mode says "the workspace shown on the build display", Effect "leaves the display's shown workspace no shown window", and Read model "the workspace each display shows". Switch states the collision rule. The intro line says entries citing ADR-0010 describe MVP 03's model and `docs/spec/` is the as-built behaviour until its Issues land. "Per-display workspace" is not under _Avoid_, the Missing app sentence about MVP 03 is gone, and no entry says "the active workspace" without a display.
- [x] In `docs/decisions/ux-decisions.md`, both clauses of UX-4 are marked superseded by ADR-0010 (the second from MVP 03 Issue 12), UX-8 and UX-11 are marked superseded from MVP 03 Issue 12 by ADR-0010, and UX-5 is unchanged.
- [x] `docs/decisions/future-candidates.md` marks D3 answered and closes the per-display inset candidate. A section `### After MVP 03 (owner-requested)` after Tier 2 lists the move-workspace-to-monitor command (answer 9, 2026-11-21). Summon-workspace, force assignment and next/prev monitor are corner cases under "**Several displays (MVP 03)**". Every reference to the archived plan says "archived MVP 03 Issue NN", and the Tier 3 membership entry is marked as planned in `.scratch/mvp-03-multi-display/`.
- [x] No file outside `docs/` and `GLOSSARY.md` changes.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-22, branch `issue/01-adr-0010-a-workspace-per-display`: ADR-0010 added (supersedes ADR-0007, amends ADR-0003), GLOSSARY, ux-decisions and future-candidates follow it. Fix round after review 1: Tier 3 membership entry drops the per-display inset, ADR-0003 names the window's display, future-candidates points to Issues 04-06. Typecheck passed; full suite at db41f1c: 454 tests in 54 suites passed. Reviews: round 1 APPROVED, round 2 APPROVED.
