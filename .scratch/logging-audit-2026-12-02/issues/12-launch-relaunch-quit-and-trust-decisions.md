# 12: A launch says whether it resumed the saved state, and what became of each saved window

**Status:** resolved
**Blocked by:** 28

**What to build:**
- **The launch line.** For the `launched` event, the Engine writes:
  - one line: `<n> launch <resumed | fresh: no state | fresh: damaged> boot <same | other | unknown> previous run <quit | crashed> displays <p> -> <m> windows rematched <r> places <q> forgotten <f>`;
  - ` observation locked` or ` observation no displays` at its end when the launch observation was so;
  - `boot unknown` when either boot id is 0;
  - `previous run` from the persisted `cleanShutdown`, left out when there was no state;
  - `places` counts the persisted windows that left a place, whether a window filled it during the launch or not.

  Resumed or fresh comes from one `package` predicate in KokoCore that the launch guard (`WorkspaceState+Handle.swift:56-57`) also uses.
- **Each saved window's fate.**
  - A resumed launch runs Issue 24's window, place and returning lines with the persisted state as `before`, instead of the unlaunched state.
  - Each persisted window that did not re-match writes `gone -> place <m> ws <id> waiting|provisional`, `gone -> filled by window <j> ws <id>` (Issue 28) or `gone -> forgotten`.
  - Each window that joined in the launch writes `joined ws <id> member <m>`.
  - Each persisted provisional place dropped at launch writes its place line, and each display that went away while koko was stopped writes its `display gone` line.
  - A fresh launch keeps today's skip and writes only the launch line.
- **The quit timeout.** The quit-timeout line adds the window keys still queued or in flight when the time ran out, and the elapsed ms, through a small dispatcher accessor.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issues 08 and 12). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issue 12).
Decisions: D4, recommended and taken at triage: new lines with no oracle prefix. D6 dropped: the fates come from the persisted and after states, with no core note. D11 taken: window keys public, names private.

## Problem and evidence

- **A launch says what it loaded, not what it did with it.** Today a launch writes:
  - `#<n> launched … effects <k>`;
  - Issue 22's launch record (the build and the boot);
  - Issue 27's `state.json loaded: schema, workspaces, windows, places, saved arrangements`.

  Nothing says whether the saved state was resumed, or which saved windows were matched again, became waiting places or were forgotten. Nothing says which new windows filled a place or joined a workspace during the launch either. `EventChangeLines.lines` skips the window, zone and display lines for `launched` (`Sources/KokoPlatform/Engine/EventChangeLines.swift:24-45`), because the launch is compared with the unlaunched state.
- **The launch fills and joins inside one event.**
  - `relaunch` calls `leavePlaceAtLaunch` for every record that did not re-match (`WorkspaceState+Relaunch.swift:106-108`), then `settlePlacesAtLaunch` (`:110`) and `observeFilling` (`:114`).
  - A fill reuses the place's member id (`WorkspaceState+Fill.swift:168-171`). So a place filled in the launch never gets a later `place filled` line, and the only trace is the HUD's fill text, in the private part.
- **This is the reboot class.** It covers:
  - B3, B4 and B5;
  - the four reboot hand tests of 2026-12-01 (`tmp/reboot-test-2026-12-01/`);
  - the P5 simulation where both parked windows joined ws2 (`tmp/apps-come-back/decisions.md`).

  A reboot cannot be replayed, so the lines have to be in the file before the next one.
- **An incomplete launch inventory is silent.** `bug-audit-2026-12-01` Issue 07 is open: `relaunch` turns live windows into places, or forgets them, when the launch observation was locked or had no displays. The Engine's `observation ignored` transition runs only for `.observed` events (`Engine.swift:638-640`). The launch line's `observation` field covers this.
- **A crash shows only by omission.** `cleanShutdown` is in state.json (`WorkspaceState.swift:8`) and quit sets it (`WorkspaceState+Relaunch.swift:274`). Today a crash shows only as a launch record with no quit lines before it.
- **The quit timeout names no window.** An effect that fails within the 3 s already writes `effect not carried out` with its window and bundle id (`EffectDispatcher.swift:290`), so a hung app usually names itself. The keys add the windows still queued or in flight, which are the ones left at their park point. `windowsBeingMoved(observedAt:)` (`EffectDispatcher.swift:156-160`) also returns landings, so a dedicated accessor is cleaner.

Lines (category `events`, notice, except the quit-timeout line, which keeps its category and level):

```
<n> launch resumed boot same previous run quit displays 2 -> 2 windows rematched 9 places 2 forgotten 1
<n> launch fresh: no state boot unknown displays 0 -> 1 windows rematched 0 places 0 forgotten 0
<n> window 7 gone -> place 4 ws 1 waiting
<n> window 8 gone -> filled by window 12 ws 2
<n> window 12 joined ws 2 member 5 display <key> pid 502 cg 41
```

None starts with an oracle prefix (`#<digits> `, `hotkey `, `url `, `announce on`, `dropped park of window`).

Multiple displays:
- Resumed or fresh, the boot, the counts and the fates do not depend on the display count.
- The `displays <p> -> <m>` field, and a relaunch after a display change made while koko was stopped (`adoptDisplays`), are untested on two displays. No two-display reboot trace exists.

## Acceptance criteria

- [x] **The launch line:** every `launched` event writes one launch line at notice, after its `processed` line. It carries:
  - resumed or fresh, as the core decided, through the shared predicate;
  - the boot field;
  - the previous run, when there was a state;
  - the displays;
  - the counts;
  - the observation field, when the launch observation was locked or had no displays.
- [x] **The counts add up:** rematched + places + forgotten equals the number of windows in the persisted state.
- [x] **The fates:**
  - on a resumed launch, a persisted window that re-matched writes no window line, unless it changed workspace;
  - one that did not re-match writes `gone -> place …`, `gone -> filled by window …` or `gone -> forgotten`;
  - a window new in the launch writes `joined`;
  - a persisted provisional place dropped at launch writes its place line;
  - a display that went away while koko was stopped writes `display gone`.
- [x] **Fresh:** a fresh or damaged launch writes the launch line and no window, place or returning line.
- [x] **The quit timeout:** the quit-timeout line names the window keys still queued or in flight, and the elapsed ms.
- [x] **No oracle prefix:** the lines start with none of the oracle's prefixes.
- [x] **Tests, written first and seen failing:**
  - pure line tests on built persisted and after states: a resumed launch with each fate, fresh, damaged, `boot unknown`, `previous run crashed`, a locked observation;
  - one Engine launch test read back from a temp-folder `EventLogFile` (`Tests/KokoPlatformTests/EventLogTests.swift:8-20`);
  - one quit-timeout test;
  - `e2e/src/oracles/events.test.ts`: fixtures for the lines, parsed as `other`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. The report gives no level for the quit timeout line; the audit's work note proposes `.error` for it.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to the launch line, the saved windows' fates and the quit-timeout keys after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. P2-81 (the windows forgotten at launch) came from Issue 08. Blocked by 28: its `gone -> filled by window` line is the fate of a saved window whose place was filled in the launch. The blocks on 05 and 10 are gone. Cut, kept in the report (section 8, Issue 12): P1-18's separate line, P1-19's untrusted half, P1-22's separate .error line (a failed boot read already shows as `boot 0` in the launch record), P1-23's repairs and per-window visibility, P1-24, P1-27, P1-28 and P2-92. Not taken, 2 to 3 lines each if a launch ever hangs: `launch waiting: window list unreadable` on the first failed read in `launchObservation` (`Engine+Launch.swift:55-66`), and a line for a first untrusted reading. Corrections from the review: the flush lines stay in the unified log on purpose (`flushLog` has no file), and the first trusted reading also writes `Accessibility granted; services start`.
- 2026-12-03: No `E2E:` line: no scenario reboots, and the lines change nothing on the desk.
- 2026-12-03: Reading of "a re-matched window writes no window line, unless it changed workspace": it writes no `joined`, and still writes `left alone` or `back` when the launch's observation changed that flag while koko was stopped, as any observation does (EventChangeLinesTests pins it). Taken at deliver after review finding 1.

- 2026-12-03, branch `issue/12-launch-relaunch-quit-and-trust-decisions`: docs(scratch): discovery for the launch line and saved-window fates; feat: write the launch line and each saved window's fate at launch; feat: name the windows still moving and the wait in the quit-timeout line; docs: the launch line, the saved windows' fates and the quit-timeout keys; docs(scratch): review of the launch line and saved-window fates; test: pin a re-matched window's left-alone line and a relaunch in another boot; docs(scratch): re-review of the launch line fixes. Deliver: Review round 1 (claude): APPROVED with 2 minor findings and 1 nit. All three are fixed in commit 240ad3d5. 1. minor, fixed: a re-matched window on a resumed launch writes `left alone`/`back` when its flag changed while koko was stopped. I kept the reading discovery and the spec take: the window writes no `joined`, and it still writes the left-alone change, as any observation does. The new EventChangeLinesTests test `a resumed launch writes a re-matched window left alone or back while koko was stopped` covers both directions. The reading is also recorded in the Issue's comments. 2. minor, fixed: the new EngineDispatchTests test `a relaunch in another boot after a crash turns each saved window into a waiting place` keeps the reviewer's probe and goes through the core's own relaunch. It checks for `launch resumed boot other previous run crashed displays 1 -> 1 windows rematched 0 places 2 forgotten 0`, windows 3 and 4 `joined`, and windows 1 and 2 `gone -> place … waiting`. 3. nit, fixed (docs only): docs/spec/persistence-and-recovery.md now says `m` in `displays p -> m` is the state's display count after the launch. That is the connected displays, unless the launch's observation was ignored (locked or no displays); then it stays the saved count. Checks: the typecheck (`swift build --build-tests && scripts/lint.sh`) passed. EngineDispatchTests passed (56 tests) and EventChangeLinesTests passed (52 tests). Not checked: a relaunch on two displays and a live reboot. The pure tests use two displays, but the Engine-level tests use one, and no two-display reboot has been run. Tests: exit=0 at 0707adac (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/12-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/12/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/12/review-2.md, by claude).
