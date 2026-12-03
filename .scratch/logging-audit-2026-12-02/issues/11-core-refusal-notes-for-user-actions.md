# 11: A switch says what it did, and a send or zone hotkey that did nothing says why

**Status:** resolved
**Blocked by:** none

**What to build:**
- **The switch line.** After each `switchTo`, `switchToNumber`, `switchToOwnDisplay` and `switchToPrevious` event, the Engine writes one line built from the state before and after, beside `EventChangeLines`:
  - `<n> switch ws <id> number <k> switched on <display>`, plus ` via preferred` or ` via other` when `switchToNumber` or `switchToOwnDisplay` opened a hidden workspace;
  - `<n> switch ws <id> number <k> already shown on <display>: re-assert`;
  - `<n> switch ws <id> number <k> shown on <display>: focus only`;
  - `<n> switch refused: <reason>`, at least `no previous`, `previous is the shown workspace`, `no target display` and `display shows nothing`. The reasons come from a pure `package` query in KokoCore that returns why a switch stops, and that the switch rules themselves use for their guards (`switchTo`, `switchToOwnDisplay`, `switchToPrevious` and `switchDesk` in `WorkspaceState+Switch.swift`, and the `switchToNumber` case of the handler), as the front-window line does, so the reason cannot drift from the decision. The Engine and the line builder do not test the core's guards again on the state before and after. A listed reason that no guard of the core gives is an outcome line, not a refusal.
- **The front-window line.** A `sendFrontWindow` or `putFrontWindowInZone` event that returned no effects writes `<n> <send|zone> did nothing: <reason>`. The reasons come from a pure `package` query that returns why `frontWindow(on:)` found no window (its six `nil` cases) or that there is no target display, and that `frontWindow(on:)` itself uses, so the reason cannot drift from the decision. Add `same workspace` for a send to the front window's own workspace and `showing all` for a zone hotkey during show all.
- **Out of scope.** Activations, which also switch (`WorkspaceState+Activated.swift:68`), and cycle zone, which has its own guard (`WorkspaceState+Cycle.swift:12-17, 26-28`), write no such line. The CLI's messages (`CommandResolver.swift:215, :240`) do not change.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issues 10 and 11). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issues 10 and 11).
Decisions: D4, recommended and taken at triage: new lines with no oracle prefix. D6 dropped: the outcomes come from the state before and after, and every refusal reason from a pure `package` query that the core's own guard uses, not from `DecisionNotes`.

## Problem and evidence

- **An `effects 0` switch reads the same whatever happened.** The validation counted 30 effect-free switches in 5 days ([validate-10-11](../work/mvp-ranking/validate-10-11.md)). Real cases: `bug-audit-2026-12-02` Issue 05 (⌃⌥⌘B after a move or swap, found by a static audit, not reproduced live), B1 question 5 (a re-press that did nothing) and B6's "opened on the wrong display".
- **What the file already says.** A switch that showed a workspace shows in the shown list of its `processed` line; focus only shows as Issue 24's `focus display a -> b by switchToNumber`; "No workspace N" is the HUD text, in the private part.
- **What it cannot say.**
  - The workspace's number for a `switchToNumber`. The event carries the number, not the id: `#7560 switchToNumber 6 shown [..:9] -> [..:9] effects 0` (`tmp/unity-park-timeout-2026-12-02/events-tail.log`) is readable only through an earlier line.
  - ⌃⌥⌘B with no previous, told apart from a previous that is already the shown workspace.
  - Whether a hidden workspace opened on its preferred display. The slot-to-display mapping and the preferred slots reach the file only privately, on change. The rule is that a pill or ⌃⌥⌘N opens a hidden workspace on its preferred display.
- **Inputs.** `desk.shown` and `desk.previous` (`Desk.swift:6-21`), `workspaces`, `preferredDisplays` (`WorkspaceState.swift:156-161`) and `targetDisplay` (`:203`) are all `package`.
- **Effect counts do not mark a re-assert on two displays.** There, re-pressing the workspace shown on the target display also returns a `movePointer` while `pointerFollowsDisplay` is on (`WorkspaceState+Switch.swift:59-61, :96-99`).
- **Silent front-window refusals.**
  - A send to the front window's own workspace returns `[]` (`WorkspaceState+Send.swift:44`). It is the likeliest harmless "nothing happened" of the send hotkey.
  - `frontWindow(on:)` has six `nil` cases (`:189-198`).
  - A zone hotkey during show all returns `[]` (`WorkspaceState+Zone.swift:14`).

Lines (category `events`, notice):

```
<n> switch ws <id> number <k> switched on <display>[ via preferred| via other]
<n> switch ws <id> number <k> already shown on <display>: re-assert
<n> switch ws <id> number <k> shown on <display>: focus only
<n> switch refused: <reason>
<n> send did nothing: <reason>
<n> zone did nothing: <reason>
```

Display keys and ids are public, as in Issue 24's lines. None starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, so the e2e oracle reads them as `other`.

Multiple displays:
- One screen checks the re-assert, refused and front-window branches.
- `focus only` and `via preferred` are multi-display behaviors, and the owner has never tested them by hand. The only two-display evidence is manual check 24 of 2026-12-02 (the pill opening a hidden workspace on its preferred display), from before this line existed. Two-display day files from older builds are in `tmp/reboot-test-2026-12-01/events-152739.jsonl` and `tmp/pointer-bug-2026-12-01/live-stream-debug.log`.

## Acceptance criteria

- [x] **One line per switch:** every `switchTo`, `switchToNumber`, `switchToOwnDisplay` and `switchToPrevious` event writes exactly one `switch` line at notice, after its `processed` line, with the same index.
- [x] **The outcome matches the state:**
  - `switched` is written exactly when the target display's shown workspace changed;
  - `re-assert` when the workspace was already shown there;
  - `focus only` when it was shown on another display;
  - `refused: <reason>` otherwise, with the reason of the guard that stopped it, taken from the shared switch query.
- [x] **Preferred display:** a hidden workspace opened by `switchToNumber` or `switchToOwnDisplay` says `via preferred` when it opened on its preferred display and `via other` when it did not.
- [x] **Front window:**
  - a `sendFrontWindow` or `putFrontWindowInZone` with no effects writes one `did nothing` line, with the reason from the shared query;
  - one with effects writes none.
- [x] **Out of scope:** an activation and a cycle zone write no switch or `did nothing` line, and the CLI's replies are unchanged.
- [x] **No oracle prefix:** the lines start with none of the oracle's prefixes.
- [x] **Tests, written first and seen failing:**
  - pure line tests on built before and after states, one per outcome and per refusal reason;
  - a test that `switched` holds exactly when the shown workspace changed;
  - a KokoCore test per case of the switch query, and one that each switch rule returns no effects exactly when the query gives a reason;
  - a test per `nil` case of the front-window query;
  - an Engine wiring test per family through a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`);
  - `e2e/src/oracles/events.test.ts`: fixtures for the lines, parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked against the tree at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8, and every cited range exists. Report rows give no text for P2-61; triage picks it. Reasons listed per row come from the audit's work files (`core-variants-seats-send-zone.md`, `core-arrangements-membership-misc.md`, `core-waiting-displays-invariants.md`, `core-handle-switch.md`) and have not been compared guard by guard with the code.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to the switch line and the front-window reason after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. Issue 10's two cases moved here: ⌃⌥⌘B with no previous told apart from a previous that is already shown, and why a send or zone hotkey did nothing. The block on 10 is gone. Cut, kept in the report (section 8, Issue 11) if a bug asks for one: every other row (variants, seats, gather, delete, move and swap, reorder, accordion, templates, build mode, rename, show all, cycle zone), the `note <n> <slug>` lines and every `.debug` row (Issue 06 is `wontfix`). Corrections from the review: P1-145's `cycleVariant` is a global hotkey (hyper-L), refused silently on a workspace with one variant, which now reads as no `variants` line after it; P1-150's seats live in each workspace's arrangements, so a seat change shows only as `settings.json written: variants`; P1-138's cancel refusal is also `bug-audit-2026-11-30` Issue 09, readable as a `cancelNewWorkspace` with no `view building -> normal` line.
- 2026-12-03: No `E2E:` line: the lines change nothing on the desk, and the oracle fixtures show they parse.
- 2026-12-03: On the owner's choice, the switch refusal reasons come from a shared KokoCore query that the switch rules use, as the front-window reasons already did. A review of the log architecture found that log lines which test the core's guards again can give a stale reason once a rule changes: `DragLines.drop` (`DragLines.swift:65-72`, against `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:86-90`) and `EventChangeLines.Transitions` do. The four listed reasons were not compared with the guards: `switchToPrevious` returns `[]` only with no previous (`WorkspaceState+Switch.swift:170`), and a previous that is already shown runs `switchTo`, which may make `previous is the shown workspace` a re-assert outcome.

- 2026-12-03, branch `issue/11-core-refusal-notes-for-user-actions`: docs(scratch): Issue 11 discovery; feat(core): a switch query that names why a switch stops, used by the switch rules' guards; feat(core): a front-window query that names why a send or zone hotkey did nothing; feat(engine): pure switch and did-nothing lines from the core's queries; feat(engine): write the switch and did-nothing lines after each event's processed line; test(e2e): the switch and did-nothing lines parse as other; docs(spec): the switch and did-nothing lines, and the renamed send guards; style: format the switch and front-window checks; docs(scratch): Issue 11 review; fix(engine): say via preferred or via other for every switch by number; docs(scratch): Issue 11 review resolution; docs(scratch): Issue 11 re-review, round 2. Deliver: no findings to fix. Tests: exit=0 at 9597fa13 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/11-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/logging-audit-2026-12-02/work/11/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/11/review-2.md, by claude).
