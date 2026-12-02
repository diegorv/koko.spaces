# 20: The spec, SW-28, the CLI docs, the skill and the glossary describe the log the code writes

**Status:** needs-triage
**Blocked by:** 01, 02, 06, 22

**What to build:** Rewrite the event-log documentation to match the code once the day-file Issues have landed: the two tiers, the record fields (including the separate `private` field), retention and caps, what reaches the file, and `koko log` with its new flags. Amend SW-28 for the private field and its two named exceptions, fix the doc claims that no longer match the code (M1 to M6), and add the glossary entries for "debug tier" and "decision note". Documentation and comments only, no behavior change.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 20)
Decisions: D1 (the private part reaches the day file in a separate `private` field, printed only with `koko log --private`; SW-28 gets an amendment) and D2 (two always-on tiers, `events-*.jsonl` for notice and above, `debug-*.jsonl` for `.info`/`.debug` of every category) are decided by the owner. D3 (events tier 30 d / 100 MB plus an in-day cap, debug tier 7 d / 250 MB / 50 MB per day, with one `log capped` marker line at the day cap), D5 (bundle ids are public in failure lines, a named SW-28 exception), D6 (`DecisionNotes`), D9 (the CLI appends `cli ...` records to the same file), D11 (indexes public and names private in the quit line, the `announce on <screen>` display name public because the oracle parses it, a named SW-28 exception) and D12 (`.info` goes to the debug tier) are recommended, open at triage. A statement that depends on one of them is written with the answer triage gives.

## Problem and evidence

The doc claims below no longer match the code, or will not once Issues 01, 02, 03, 05, 06 and 07 land. Line numbers are at 62443f28.

| ID | Where | What is wrong |
|---|---|---|
| M1 | `docs/spec/persistence-and-recovery.md:242`; the comment at `Sources/KokoPlatform/Engine/EventLogLine.swift:52-53` | Both say `.debug` is noise and is not kept for "the launch, an activation, a pointer event, an observation or a landed park that changed nothing". A launch goes from `shown []` to the desk, so `shownChanged` is true and the line is notice. All 11 launch lines of the reboot run are notice. The claim is also rewritten by Issue 07, which changes the level rule |
| M2 | `persistence-and-recovery.md:252` | Says the lifecycle line `launched` stays in the unified log. There are two lines called `launched`: the `app` category line at `Sources/KokoSpaces/KokoSpacesApp.swift:111`, and the `events` line `#n launched ...`, which is in the file. After Issues 01 and 05 the first is replaced by `launch pid ...` and is in the file |
| M3 | `docs/swift.md:81`; `docs/manual-checks.md:37, 63, 430`; `skills/koko/SKILL.md:124`; `persistence-and-recovery.md:242` | Four different incantations to read the log. `log stream` without `--level debug` hides every `.debug` line. `--info` adds nothing while no code logs at `.info`. None has `process == "KokoSpaces"`. Issue 03 lists M3 too, so this Issue does what 03 left |
| M4 | `e2e/src/oracles/events.ts:78`; `e2e/src/fixtures/events.ts:105` | Comments say the Apple keys are "unverified until live run 1 (Issue 07)". Live runs of 2026-12-02 parse real lines with them |
| M5 | `persistence-and-recovery.md:252`; `docs/spec/cli.md:80` | The time is "UTC to the second". Issue 01 changes it to milliseconds with a per-run `seq`. The ordering a reader can rely on is not stated, and the section has no "Not covered" entry for it |
| M6 | `persistence-and-recovery.md:242`; `docs/manual-checks.md:37` | Treat the `events` category as koko's own. Any process logging under the subsystem writes into it, which is why a `swift test` run polluted the store (Issue 03) |
| M7 | not in this Issue | The schema-version row of "Fixed values" belongs to bug-audit-2026-12-02 Issue 10 (`.scratch/bug-audit-2026-12-02/issues/10-spec-drift-from-the-audit.md`). The other half, `docs/manual-checks.md` saying `koko state` is schema 11, is correct at HEAD: `ReadModel.swift:331` and `docs/spec/koko-state.md:13` say 11 |

Sections to rewrite, once the code they describe is in the tree:

- `docs/spec/persistence-and-recovery.md` "Event log" (`:238-256`), and its Evidence list. It says a `.debug` line never reaches the file (`:252`), that a queued line is lost at quit, that the files are pruned only when a new day file is created, and that only `events` and `socket` at notice or above are written. Issues 02, 05 and 06 change each of those. It lacks the debug tier, the `seq` and millisecond time, the `private` field, `log gap` and `log capped`, the launch record, the quit flush, and the process filter.
- `docs/swift.md` SW-28 (`:80-81`). Today it says to mark only non-sensitive ids `.public`, and the day file holds the public part only. D1 puts the private part in the file in a separate field, in a 0600 file that `koko log` prints only with `--private`. The amendment states that, and names the two exceptions: bundle ids public in failure lines (D5, which the parking spec already allows) and the `announce on <screen>` display name (D11).
- `docs/spec/cli.md` "koko log" (`:76-86`), its row in the command table (`:13`), the exit-code table (`:811`) and its Evidence list. The paragraph says "to the second", lists only `--last`, `--category events|socket` and `--json`, and says an undecodable line is skipped without a word. After Issues 01, 06 and 16 and D1 it has `--debug` (both tiers merged by `seq`), `--private`, `--since`, `--level`, `--grep`, an open `--category`, the stderr count `skipped <n> unreadable lines`, and no exit 1 for one unreadable file.
- `skills/koko/SKILL.md:120-135`. It says the `effect not carried out` lines are not in the day files, which is false after Issue 05, and it names only `--last` and `--category`.
- `GLOSSARY.md`: "Debug tier" and "Decision note", in the file's `**Term**:` / `_Avoid_:` form. The "decision note" entry is written only if D6 keeps `DecisionNotes`.

The code that writes the `private` field and prints it with `koko log --private` is Issue 21 (section 8 of the report gave D1 no Issue; Issue 06 takes it only if 21 has not landed). Issue 21 also writes the private-field sentence of SW-28 and the field description in "Event log" and "koko log". This Issue checks those sentences and adds what 21 leaves: the named exceptions D5 and D11 and everything else listed here. The docs cannot land before that code does.

## Acceptance criteria

- [ ] "Event log" states the two tiers by file name and the levels each takes, the record's fields (time to the millisecond, `seq`, category, level, text, `private`), the retention and caps of each tier (D3 as triage decides it), `log gap`, `log capped`, the quit flush, the launch record, and which categories reach the file. `grep -n "to the second" docs/spec skills docs/manual-checks.md` finds nothing.
- [ ] The sentence that `.debug` is noise and is not kept, with `the launch` in its list, is gone. The sentence about levels matches `EventLogLine.level` as it stands when this Issue lands, and the comment at `EventLogLine.swift:52-53` says the same. No doc says the launch line is debug.
- [ ] The two `launched` lines are named apart, and a reader looking for the launch in `koko log` is told which record it is.
- [ ] The docs say the `events` category is shared with any process logging under the subsystem, that tests log under their own subsystem (Issue 03), and every predicate in `docs/swift.md`, `docs/manual-checks.md`, `skills/koko/SKILL.md` and "Event log" has `process == "KokoSpaces"`. The stream form uses `--level debug`. The five places give the same predicate text, apart from `--last` and `--start`.
- [ ] The "Event log" section or "Not covered" states the ordering the file gives (by `seq` within a run, by time across runs and between the app and the CLI), that days are UTC, and what a bounded flush at quit can still lose.
- [ ] SW-28 states the private field, the 0600 file and `--private` (Issue 21 may have written this sentence already), and records the D5 and D11 exceptions by name. No doc says the private part never reaches the file.
- [ ] `docs/spec/cli.md` "koko log" matches `koko log --help` and `CommandParser.parseLog`, flag by flag, for the flags of the Issues that have landed. `--json` leaves `private` out unless `--private` is given, as Issue 21 settles.
- [ ] `skills/koko/SKILL.md` no longer says the failure lines are missing from the file when Issue 05 has landed, and names `--debug`, `--private` and the filters that exist.
- [ ] `GLOSSARY.md` has "Debug tier" and, if D6 keeps it, "Decision note".
- [ ] The two e2e comments no longer say "unverified until live run 1". `grep -rn "unverified until live run" e2e/src` finds nothing on those two lines.
- [ ] Each Evidence list names the tests of the Issues that landed. A statement whose code is not yet merged (03, 05, 07, 16 are not blockers of this Issue) is left out and added by the Issue that lands it.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: M2 cites line 248 in the report. The sentence is at `persistence-and-recovery.md:252` at this commit.
- 2026-12-02: The first half of M7 (the schema row of "Fixed values") is dropped because bug-audit-2026-12-02 Issue 10 covers it. At this commit the row already reads `6` and "The decoder rejects versions 1 through 5", so that Issue may be partly done. The second half is dropped because it is no longer wrong.
- 2026-12-02: Section 8 lists M3 in Issue 03 as well. Whichever lands second takes the rest.
- 2026-12-02: `docs/manual-checks.md:430` (check 12 step 6) asks the reader to find a refused activation in the log. Until Issue 07 writes `activateKoko refused` (P2-96), no such line exists. That is outside M1 to M7 and is not changed here.
- 2026-12-02: Issue 21 was replaced by Issue 22, so the block moved from 21 to 22. Issue 22 changes these docs itself: SW-28's logging rule, the `koko log` docs and help text, `persistence-and-recovery.md:252` and `SKILL.md`'s log step. The rest stays here.
