# 20: The docs read koko's own process, name SW-28's two public exceptions and state the log's multi-display status

**Status:** resolved
**Blocked by:** none

**What to build:** One docs-only change, with no code and no test.
- **The process term.** Add `AND process == "KokoSpaces"` to every unified-log predicate left without it:
  - `docs/swift.md:81`. Also add `--level debug`, and say that `koko log` is how a log is read after the fact.
  - `docs/manual-checks.md:37, :63, :363, :430`. In `:63` and `:430`, also name `koko log --category effects`.
  - both predicates in `docs/spec/persistence-and-recovery.md:242`.
- **Two stale comments.** "Unverified until live run 1" at `e2e/src/oracles/events.ts:78` and `e2e/src/fixtures/events.ts:229`.
- **SW-28** (`docs/swift.md:80`). One clause names the two public exceptions: the bundle id in `effect not carried out` lines (D5) and the screen name in `announce on <screen>` (D11).
- **Multiple displays.** Add a bullet for the event log under "Multiple displays" in `persistence-and-recovery.md` (`:275`). The lines that name displays have been tested only on hand-built states and never read on two displays:
  - `display change`, `display gone` and `display <key> shows`;
  - `focus display`;
  - the per-display stacking order;
  - a drop's `snapped` and `crossed` display;
  - `announce on <screen>`.
- **Nits in the Event log section of `persistence-and-recovery.md`:**
  - name the `app` category's `launched` line apart from the `#<n> launched` events line;
  - complete the list of successful reads kept at .debug, adding `profiles`, `displayRules`, `arrangements` and `arrangementShow` (`CommandLogLine.swift:79-81`);
  - mention the drag's `.error` line where the section says "one of two levels";
  - say that the .debug `pointer moved to x, y` line exists, in the unified log only;
  - correct "about 16 hours" to the 8 to 10 h measured in [validate-05-06-20](../work/mvp-ranking/validate-05-06-20.md).
- **The skill.** In `skills/koko/SKILL.md:139`, `koko log` also exits 1 when no day file can be read (`docs/spec/cli.md`, `cannot_read_event_log`).

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 20, M1 to M6). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issue 20).
Decisions: D5 and D11, recommended and taken at triage: the bundle id in a failure line and the screen name in `announce on` stay public, as named SW-28 exceptions. D2, D3, D6, D9 and D12 no longer apply: Issues 06, 10 and 16 are `wontfix`.

## Problem and evidence

- **Manual check 1 counts the test runner's lines.** Step 14 counts `effect not carried out` lines over the whole subsystem. Issue 03's evidence: 991 of the 1,021 such lines in 6 h of 2026-12-02 came from `swiftpm-testing-helper`. So the count is wrong whenever a relay `swift test` ran in the last 10 minutes. Issue 03 fixed the oracle, the skill and `unplug.py`, and left these docs to this Issue.
- **SW-28 does not say what the code relies on.** The comment at `EffectDispatcher.swift:281-283` cites SW-28 as allowing a public bundle id. SW-28 grants no such thing, and the spec marks the bundle id private in the change and activation lines (`EventChangeLines.swift:6`, `EventLogLine.swift:197`).
- **The event log has no multi-display statement.** `docs/spec/README.md:9` requires one per chapter. The statements exist only in Issue comments (23, 25, 26).
- **Check 12 step 6 works today.** A refused `koko focus` writes `effect not carried out: focus of window <k> (<bundle id>)` to the file (`EffectDispatcher.swift:290`). Only its predicate needs the process term.

## Acceptance criteria

- [x] **The process term:** no unified-log predicate on `subsystem == "dev.diegorv.koko-spaces"` under `docs/` lacks `process == "KokoSpaces"`. Check with `grep -rn 'subsystem == ' docs`.
- [x] **Comments:** the two e2e comments no longer say "unverified until live run 1".
- [x] **SW-28** names the bundle id in `effect not carried out` lines and the screen name in `announce on <screen>` as its two public exceptions.
- [x] **Multiple displays:** `persistence-and-recovery.md` has an event-log bullet under "Multiple displays" listing the display-naming lines as never read on two displays.
- [x] **The nits** above are fixed in the Event log section and in `SKILL.md:139`.
- [x] **Nothing unbuilt is described.** No doc describes a debug tier, a cap, `log gap`, `log capped`, `--debug`, `--since`, `--level`, `--grep`, `cli …` records or the "debug tier" and "decision note" glossary entries.
- [x] **No behavior change:** `swift test` and `cd e2e && bun test` pass unchanged.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: M2 cites line 248 in the report. The sentence is at `persistence-and-recovery.md:252` at this commit.
- 2026-12-02: The first half of M7 (the schema row of "Fixed values") is dropped because bug-audit-2026-12-02 Issue 10 covers it. At this commit the row already reads `6` and "The decoder rejects versions 1 through 5", so that Issue may be partly done. The second half is dropped because it is no longer wrong.
- 2026-12-02: Section 8 lists M3 in Issue 03 as well. Whichever lands second takes the rest.
- 2026-12-02: `docs/manual-checks.md:430` (check 12 step 6) asks the reader to find a refused activation in the log. Until Issue 07 writes `activateKoko refused` (P2-96), no such line exists. That is outside M1 to M7 and is not changed here.
- 2026-12-02: Issue 21 was replaced by Issue 22, so the block moved from 21 to 22. Issue 22 changes these docs itself: SW-28's logging rule, the `koko log` docs and help text, `persistence-and-recovery.md:252` and `SKILL.md`'s log step. The rest stays here.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to a docs pass after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. The blocks on 01, 02 and 22 were met, and 06 is `wontfix`. Dropped: everything about the debug tier, caps, `log gap` and `log capped`, the `--debug`, `--since`, `--level` and `--grep` flags, `cli …` records, the "debug tier" and "decision note" glossary entries (Issues 06, 10 and 16 are `wontfix`), and the criterion that tests log under their own subsystem (Issue 03 was cut to the process term, and a test's `EventLog` still logs under the same subsystem). The SW-28 clause on the bundle id came from Issue 04. Correction from the review: check 12 step 6's refused activation does reach the file, as `effect not carried out: focus of window …`; P2-96 is koko's own `NSApp.activate()`, which stays silent. This corrects the comment above about `docs/manual-checks.md:430`.

- 2026-12-03, branch `issue/20-docs-and-specs`: docs(scratch): issue 20 discovery; docs: name SW-28's two public exceptions and read koko's own process; docs: read koko's own process in the manual checks' log predicates; docs: read koko's own process in the event log spec, fix its nits and state its multi-display status; docs: drop the stale unverified-keys comments and add koko log's unreadable exit to the skill; docs(scratch): issue 20 review; docs: name the printed read lines, UTC log times and log category usage error. Deliver: shipped without a re-review: docs/manual-checks.md, docs/spec/cli.md, docs/spec/persistence-and-recovery.md. Review round 1 (claude): APPROVED with 3 nits. All three were docs-only and are fixed in commit 17980c1c. (1) docs/spec/persistence-and-recovery.md:242: the .debug read list now uses the names the socket line prints (profile-list, display-rule-list, arrangement-list, arrangement-show). I checked these against CommandLogLine.swift:196-229. (2) docs/manual-checks.md:63: added "(the times are UTC)". (3) docs/spec/cli.md exit-2 list: it said a log --category other than events or socket was a usage error. It now says a --category that names no category koko writes, which matches cli.md:80 and CommandParserTests. This line was older than the branch, but it contradicted the new manual checks and the fix was one phrase. No nits were left unfixed. Checks: no code changed. I searched Tests, e2e/src and scripts for the changed text and found no test that checks it. relay after-review exit 0, every listed file kind docs. Not verified: the typecheck was not re-run after this Markdown-only commit; it passed (exit 0) at the review. Tests: exit=0 at 17980c1c (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/20-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/20/review.md, by claude).
