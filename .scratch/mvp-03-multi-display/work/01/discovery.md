# Issue 01 discovery: ADR-0010 records a workspace per display

Docs only. No source or test file changes, so no test-first step.

## Already on main (checked, no change needed)

- `GLOSSARY.md`: all 18 entries follow ADR-0010. Intro line `:5`, Build mode `:150`, Effect `:228`, Read model `:240`, Switch collision `:124`. Desk's _Avoid_ (`:107`) has no "per-display workspace". The Missing app MVP 03 sentence is gone. "the active workspace" appears only in an _Avoid_ line (`:111`) and as "Active workspace of display D" (`:110`).
- `docs/adr/0007-one-desk-across-displays.md:3`: "Status: Superseded by ADR-0010".
- `docs/adr/0010-a-workspace-per-display.md`: Status, Context, Decision, Consequences, the multi-display hand-check line (`:37`) and the fourteen answers (`:40-57`).

## Files that change

- `docs/adr/0010-a-workspace-per-display.md:32`: state the rollback path in plain words (an MVP 02 build sets the newer file aside as `state.json.bad` and starts from zero). `:42`: say the answers are nine, then five from the planning review.
- `docs/adr/0003-park-off-screen-not-native-spaces.md:3`, `:11`, `:13`, `:23`: Status gains "Amended by ADR-0010"; the park edge, the corner rule and the top-corner clearance name the display the window was last shown on, with the main display only as the fallback when that display is gone.
- `docs/decisions/ux-decisions.md:9` (UX-4, both clauses), `:13` (UX-8), `:18` (UX-11): superseded notes. `:39` (MVP 03 row): note pointing to ADR-0010 and `mvp-03-scope.md`. `:10` (UX-5) untouched.
- `docs/decisions/future-candidates.md`:
  - `:48` D3 answered 2026-11-21 (daily dual-display use).
  - `:48`, `:72`, `:73`, `:101` (two), `:112`, `:192` (two): "archived MVP 03 Issue NN".
  - `:101`: Tier 3 membership entry marked planned in `.scratch/mvp-03-multi-display/` (Issues 04-06).
  - `:86`: new `### After MVP 03 (owner-requested)` after it, with move-workspace-to-monitor (answer 9). `:86`'s "see the next section" becomes a link to "Where the rankings differ", since the next section is now the new one.
  - `:132`: per-display bar inset closed (`Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:28-30`).
  - `:130` section: add summon-workspace, force assignment and next/prev monitor as unrequested corner cases.

## Plan

1. Commit this discovery.
2. Edit ADR-0010 and ADR-0003, commit.
3. Edit ux-decisions.md and future-candidates.md, commit.
4. Targeted checks: `swift build --build-tests && scripts/lint.sh`. No test asserts these doc files (searched `Tests/` for the doc paths).

## Defaults taken

- ADR-0003 stays a description of the decision, amended in place, not a history; "the window's display" is the display it was last shown on.
- Superseded marks in ux-decisions.md are added as parenthetical notes after each clause; the original text stays readable.
- `docs/decisions/future-candidates/` (the per-unit analyses) is not in the Issue's file list and is left as it is.

## Risks

- None for code. Wording could drift from `mvp-03-scope.md`; the edits reuse its sentences.
