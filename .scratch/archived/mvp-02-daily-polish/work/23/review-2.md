VERDICT: APPROVED

Re-review round 2 of the fixes 9a22d0c..b4e7bff (after the review record 902a14f) on branch `issue/23-the-spec-records-the-multi-display-hand-checks`, read with `git diff --word-diff 902a14f..HEAD -- docs/spec`.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `zones-drag-and-snap.md` "Visible parked windows" bullet no longer carries "This is the only hand check with multiple displays that names a drag."; `grep -rn -i 'only hand check' docs/spec` finds nothing. |
| 2 | minor | resolved | The drag-back sentence is gone from "Afterwards, by the code path" (`zones-drag-and-snap.md:202`, which still ends "No test covers this sequence.") and now ends the "Windows on another display" bullet (`:205`), the sequence it describes. |
| 3 | minor | resolved | `switching-and-show-all.md` "Where parked windows go" now reads "⌘-Tab with two displays is not recorded; focusing a window on another display was checked on 2026-11-21 (see `[Displays](displays.md)`)", matching the Notes (⌘Tab not checked; focus without border checked in A). |
| 4 | minor | resolved | Each named tag now ends with a not-checked clause: Settings (`menu-bar-and-login.md`), koko takes the keyboard (`send-and-hotkeys.md`), the HUD (`switching-and-show-all.md`), no border for untracked windows (`focus-border.md`), `windows-come-and-go.md`, `displays.md` "Moving a window to another display". Each clause names only things absent from the Notes (the Notes list arrangement A only for these checks, and ⌘Tab under "Not checked"), so none contradicts a recorded check. |
| 5 | nit | resolved | `send-and-hotkeys.md` now says "the run after install is recorded in Issue 20's Comments"; Issue 20's file has the installed `prompts` / `race` run on 2026-11-21 at line 31, under `## Comments` (line 28). |
| 6 | nit | resolved | `parking-and-rescue.md` reads "No `effect not carried out` line was logged for the main display changes or the six `parking` arrangements", as the Notes say. |
| 7 | nit | resolved | `displays.md:117` Evidence line points to `#changing-the-main-display` (heading at `displays.md:148`) and says the frame mapping itself was not checked by hand; the behavior stays untagged. |

## Acceptance criteria

- [met] Every behavior in the Notes appears in the spec file it belongs to, with the arrangement and date, and is `hand-checked` only where the Notes say it was checked. — The fixes only add not-checked clauses, move one hand-check sentence to the bullet it belongs to and delete one false sentence; no tag was added or removed (no changed line in `git diff 902a14f..HEAD -- docs/spec` contains `hand-checked`: count 0). The moved drag-back check keeps its date and arrangement ("2026-11-21 (MacBook main, AW2724HF above)").
- [met] `docs/spec/README.md` and `displays.md` no longer say that no hand check with several displays is recorded, and say which ones are. — The fixes do not touch README.md; `displays.md` changes only the two Evidence lines above; `grep -n -iE 'no hand check|nothing checked by hand'` over both files finds no general claim.
- [met] No file outside `docs/spec/` changes. — `git diff --name-only main...HEAD` lists `docs/spec/*.md` (12 files) plus `.scratch/mvp-02-daily-polish/work/23/discovery.md` and `review.md`, the workflow's own records.

## Findings

None open or new.

## Checks

- Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, run in the worktree.
- Tests: the fixes change only Markdown. `grep -rln -E 'docs/spec|hand-checked|effect not carried out|run after install' Tests scripts` exit 1 (no test asserts changed text), so no test file was run. The full suite is deliver's to run.
- Scope: no source, test or script change; `ledger.md` untouched; worktree clean before this file.
