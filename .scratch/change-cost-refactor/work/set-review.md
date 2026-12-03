# Set review: change-cost-refactor, the twelve Issues as a set

**Verdict:** the plan and the in-folder edges are sound, but `needs-triage` will not keep relay off Issues 08, 11 and 12, so they can be built before the outside Issues they wait for. Since the other reviews were applied, the README no longer matches the Issues, and Issue 12 depends on a replay that Issue 07 dropped. Fix these three before the first relay run.

**What this covers.** This review covers the set as it stands now: 5e9bd80e plus the other reviews' uncommitted edits. Those edits changed Issues 03 to 11, renamed Issue 07, and left the README, the spec and Issue 12 untouched. Statuses now: 01 to 07 and 09 `ready-for-agent`; 08, 11 and 12 `needs-triage`; 10 `wontfix`. If the tree moves again, re-check the line numbers below.

**What I read:** `README.md`, `spec.md`, the twelve Issues and the head of every discovery; `.agent-relay-lite/config.json`, `docs/agents/issue-tracker.md` and `triage-labels.md`; the `log-architecture-2026-12-03` README and Issues and `logging-audit-2026-12-02` Issues 24 to 30; the `relay-ledger` branch and `scripts/health.sh`. I did not read the relay-lite plugin, which lives outside this worktree, so its picking rule below is inferred. I built and ran nothing.

## Blocker

**1. `needs-triage` does not hold relay back.**

The evidence:
- The ledger relay writes says: "An Issue can start when its status is `todo` and every Issue in its "Blocked by" is `done`. Among those, take the lowest number" (`relay-ledger:.scratch/logging-audit-2026-12-02/ledger.md`, section Next up).
- That ledger lists `logging-audit` Issue 30 as `todo`, while its file says `needs-triage` (`issues/30-…md:3`).
- An older Issue states it outright: "relay-lite turns any Status other than resolved or wontfix into a todo row" (`.scratch/outdated/mvp-03-multi-display-17-…md:17`).

So a run here would start 08 (Blocked by none) right after 07, before `bug-audit-2026-11-30` 09; 11 once 05 and 09 are done, before `log-architecture` 04; and 12 before `log-architecture` 02 and 03. README:24 promises the opposite. Three fixes, all on patterns the repo already uses:
- **README:24.** Write: "Relay's `Blocked by` takes numbers from this folder only, and relay-lite treats every status except `resolved` and `wontfix` as to do. Start what can start by number: `/relay-lite:run change-cost-refactor 01 02 03 04 05 06 07 09`. Do not use `--all` here until the Issues in the **Order** lines of 08, 11 and 12 are resolved." `log-architecture` README D3 does the same for a whole folder.
- **The Order lines of 08, 11 and 12.** End each with the gate sentence used before (`.scratch/outdated/daily-workflow-gaps-20-…md:15`): "A relay-lite build that picks this Issue before they are resolved must refuse it (`refused: true`) and change nothing."
- **The label.** `needs-triage` means "The maintainer needs to evaluate the issue" (`triage-labels.md`), and these three are fully specified. Set them `ready-for-agent` and let the Order line and the gate hold them. Or keep the label as a note to the owner, but drop the README's claim that it holds relay.

## Major

**2. The README is stale against the Issues.**
- README:15 links Issue 07's old filename, which no longer exists. Point it at `issues/07-the-invariants-are-one-function-per-group.md`, titled "The invariants are one function per group".
- Rows to update: 05 and 09 can start now; 08 is Blocked by none and can start after `bug-audit-2026-11-30` 09; 10 is `wontfix`; 11 is Blocked by 05, 09 and can start after `log-architecture-2026-12-03` 04.
- README:24 lists six waiting Issues; only 08, 11 and 12 still wait.
- Under "departs from the spec":
  - README:34 ("Issues 05, 09 and 10 wait for it") is now false: 05 and 09 build first, and 10 is closed.
  - README:36 still says 07 carries the replay.
  - README:38 describes Issue 10's patch.
  - Add two lines instead: "Issue 07 builds no replay: the reducer never calls the invariants, and every reducer fix would have to regenerate it (07:13)." and "Issue 10 is `wontfix`: measured, the settings decision would raise the step's cognitive complexity (10:8)."

**3. Issue 12 relies on a replay no Issue builds.** Issue 07 dropped it and says "Issue 12 carries its own comparison" (07:13). Issue 12 is unchanged and still names "the replay fixture of Issue 07" (12:6) and "Issue 07's replay" (12:27-28). The text for either fix is in `work/12/ticket-review.md`, finding 1: Issue 12 records its own replay at its base and deletes it on its branch, or the replay goes and story 19 is recorded as out of scope.

**4. Three user stories lost their Issue.**
- **Story 19 (the fixed-seed replay):** only if Issue 12 takes fix (a) of finding 3.
- **Story 24 (the settings side decided in one pure place):** Issue 10 is `wontfix`. Story 30 asks for decisions not taken to be recorded, so add to the spec's Out of Scope: "One pure settings decision (Issue 10): measured, it raises the step's cognitive complexity from 40 to 44; the settings part is three named statements after Issue 05."
- **Story 5 (numbers per milestone):** M1, M3, M4 and M5 now record theirs (02:34, 07:28, 11:30, 12:29), but nothing records M2's count of `default:` switches over `Event`. Add to Issue 05's Comments: "Whichever of Issues 04 and 05 merges second fills the README's `default:` row, using `grep -n 'default:'` on the switches over `Event`." The count ends at 3, not 0: `ActionLines.swift:55`, `WorkspaceState+SwitchCheck.swift:86` and `WorkspaceState+FrontWindowCheck.swift:43` keep their `default:` by Issue 04's decision (04:17). So story 10 is partial; say so in the README.

## Minor

5. **`scripts/health.sh` prints no cognitive complexity.** It runs `lizard -l swift --csv` (`:139`) and lists only cyclomatic complexity over 10. Issues 07 and 11 now name `lizard -Ecognitive`. spec:123, README:42 and Issue 12's "Measured" (12:29) still name the script. In README:42, write "from `scripts/health.sh` (cyclomatic, duplicated lines) and `lizard -l swift -Ecognitive` (cognitive)".
6. **The multi-display line is missing from 01, 02 and 12.** The repo puts it as the last paragraph of Problem and evidence, as 03 to 09 and 11 now do.
   - 01: "Multiple displays: nothing here depends on the display count; the requests' display fields are coded as today."
   - 02: "Multiple displays: the refusal of `--display` is a parse rule; nothing here depends on the display count."
   - 12: see `work/12/ticket-review.md`, finding 9.
7. **Running two folders at the same time.** Issue 05 now starts first and edits `Engine.swift:530-537`, next to the log calls at `:538-539` that `log-architecture` 04 moves. Relay rebases at delivery, and a rebase conflict blocks the Issue. Add to the README: "Do not run this folder and `log-architecture-2026-12-03` at the same time." Issue 04 already says how to merge with `log-architecture` 02 (04:23).

## Nit

8. **Issue 10 has no `## Comments` heading.** Line 6 ends in an unclosed backtick ("under `## Comments"); the heading seems to have been joined into that sentence. Put `## Comments` on its own line.
9. **The README's "Can start" column mixes kinds of wait.** It says "now" for 04, which is blocked by 03, but "after 10" for 11. Write "after 03" for 04.
10. **The spec contradicts itself on Issue 04's readers.** spec:92 says "the three core and log readers"; spec:89 and Issue 04 name five.

## Checked and fine

- **Format:** every Issue has `**Status:**` on line 3 and `**Blocked by:**` on line 4, in column 0. The values "none", "03", "05, 09" and "04, 08" match the `01, 03` form in `issue-tracker.md`.
- **Links:** every Source, Discovery and Review link in the Issues resolves. The only broken link is the README's, in finding 2.
- **Edges:** every blocker is needed and has a lower number.
  - 03 to 04: 03's tables are 04's pin.
  - 05 and 09 to 11: they edit and guard the same lines of `Engine.swift`.
  - 04 and 08 to 12: they edit `Handle.swift`.
- **No missing edges:** 04 and 08 touch distant lines of `Handle.swift`; 06 and 07 share no file now that 07 has no replay; 01 and 02 share no file; 09 adds a new file only; 08 says that dropping it means removing its number from 12's Blocked by (08:18).
- **E2E line and Comments:** every Issue omits `E2E:` and says why, as `issue-tracker.md` asks for changes with no live desk effect. All but 10 have a dated `## Comments`.
- **Agreement:** apart from findings 2 and 3, the Issues agree with each other and with the spec's corrections. The other stories (1 to 4, 6 to 18, 20 to 23, 25 to 32) each have an Issue or are met by the spec itself.
