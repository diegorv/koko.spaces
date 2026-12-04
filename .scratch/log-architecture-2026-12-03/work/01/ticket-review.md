# Review: 01 a quit writes the saved arrangement once

**Superseded on 2026-12-03 by README D4.** This reviews the first filing of Issue 01, which deleted the `termination` line. The owner chose to keep both lines; the Issue is now `issues/01-a-quit-s-two-saved-arrangement-lines-have-a-test.md`, test-only. Nothing below is to be built.

Ticket: `.scratch/log-architecture-2026-12-03/issues/01-a-quit-writes-the-saved-arrangement-once.md`
Discovery: `.scratch/log-architecture-2026-12-03/work/01/discovery.md` (notes: `work/01/notes.md`)
Checked against main at 80cca3ff by reading only. Nothing was built or run. The one exception is `swift format lint --help`.

## Verdict: APPROVE

The duplicate is real, and every file:line in the ticket and the discovery matches HEAD. The plan is small, and the test would fail before the change and pass after it. One evidence claim is wrong but harmless, and one plan command can hang. Both are cheap to fix before hand-off. Nothing here would make a build agent build the wrong thing.

Counts: blocker 0, major 0, minor 2, nit 2.

## The quit path, traced

1. `Engine.quit()` sends `.quit(at: wallClock())` and finishes the stream (`Engine.swift:365-367`). The loop's `process` (`:387` → `:451`) sets `before = state` (`:462`) and handles the event (`:466`). That runs `WorkspaceState+Handle.swift:230-231` → `quit(at:)` (`WorkspaceState+Relaunch.swift:279-284`), which calls `saveArrangement(at:)` only when `savedArrangement != nil` and `!windows.isEmpty`. `savedArrangement` already needs an active profile (`WorkspaceState+SavedArrangements.swift:13-15`), so a quit only replaces an entry and never creates one.
2. The renumber re-handle (`Engine.swift:529-536`) does not run for `.quit`. `logChanges` (`:537`, `:629-656`) calls `EventChangeLines.lines`, which reaches `arrangementLines` at `:71` because a quit is not a launch. Its guard (`:166`) is `before.savedArrangements != after.savedArrangements`. It writes `"<n> arrangement replaced profile <i> workspaces <w>"`, private `"<profile>: <combination>"`, in `events` at default/notice (`:655`).
3. `logBrokenInvariants` (`:604-611`) only writes `openViolations`. `didHandle` (`:539`) is set by no file in `Sources`. Then `:541` calls `logArrangementSavedAtQuit(from: before)` (`Engine+Termination.swift:42-46`). It uses the same guard plus `state.activeProfile != nil` and writes `"quit saved the arrangement"`, private `"of <combination> in profile <profile>"`, in `termination` on the same file (`EventLog.with`, `EventLog.swift:49-51`).
4. So whenever the `termination` line is written, the `events` line is written too. The duplicate exists.

The test in the plan would see it. In `EngineQuitSavesArrangementTests`, `saveThenChange` asserts `expected != first`. The CLI save's own `arrangement saved` line comes before `#<n> quit`, so "from the quit record on" leaves it out. After the quit record, nothing else has the combination in its private part: the display-change line (`EventChangeLines.swift:427`) is the only other line with it, and a quit writes none. Before the change, two records match and one is `termination`, so the test fails. After the change it passes. `engine.quit()` (not `terminate`) writes no quit-timeout or flush line, so "no `termination` record" holds. Profile index 0 is right because `profilesEvent` loads `[pessoal]` into the core (`Engine+Settings.swift:196-198`). The Engine init order (`saveSettings:`, `eventLog:`, `flushEventLog:`, `flushLog:`, `wallClock:`, `Engine.swift:225-240`) matches the helper change in the discovery.

Consumers checked, none broken: no test, e2e fixture, oracle, manual check, skill, ADR, glossary or CLI help names `quit saved the arrangement` or `logArrangementSavedAtQuit`. A grep of `Tests e2e skills docs Sources` finds only the source lines. `EngineDispatchTests.swift:1663-1667` filters `.termination` and expects only the quit-timeout line, in a test with no profile. `e2e/src/oracles/events.ts:120` streams `category == "events"` only. `fixtures.test.ts` checks fixtures against Swift, not Swift against fixtures, so the new Engine test needs no fixture. Spec `:45` and `:263` are the only spec text that depends on the line, and the ticket edits both.

Format: title `# 01: ...`, `**Status:** ready-for-agent` and `**Blocked by:** none` in column 0 on lines 3-4, `## Comments` last. There is no `E2E:` line, and Comments says why ("nothing changes on the desk"), which follows `docs/agents/issue-tracker.md` ("Omit the `E2E:` line ... for changes with no live desk effect"). The multi-display status is stated.

Size: two deletions in `Sources`, one test with a one-parameter helper change, and three spec edits. This fits one fresh context with plenty of room.

## Findings

### 1. minor: the git-history evidence is wrong

Location: ticket, "Problem and evidence", second bullet (line 14). The same claim is in `work/01/notes.md:29`.

Evidence: the ticket says `git log -G"quit saved the arrangement" -- Tests` "finds only the commit that added it, d7dcb7e9, with no assertion on it". At HEAD that command prints nothing, with `--all` too, and `git log -S"quit saved the arrangement" -- Tests` prints nothing as well. d7dcb7e9 touched `Tests/` (RelaunchTests and others), but none of its test hunks has the string (`git show d7dcb7e9 -- Tests | grep -c "quit saved"` → `0`), so `-G` does not list it. The conclusion (the line was never tested) holds, and the real evidence makes it stronger. A build agent re-checking the discovery's references would still get a different result from the one the ticket states.

Fix (ticket line 14):

> - **One of them is untested.** No test has ever checked `quit saved the arrangement`: `git log -G"quit saved the arrangement" -- Tests` finds no commit, and no file under `Tests/` names the line or `logArrangementSavedAtQuit`.

Fix (`work/01/notes.md:29`):

> - No test has ever checked the `termination` line. `git log -G"quit saved the arrangement" -- Tests` finds no commit; d7dcb7e9 changed tests, but none of them holds the string.

### 2. minor: plan step 3's lint command lints standard input, not the change

Location: discovery, "Plan", step 3 (line 24): "Run `swift format lint --strict`."

Evidence: `swift format lint --help` says: "When no files are specified, it expects the source from standard input." Run as written, the command checks none of the edited files. In an agent shell whose stdin stays open, it can wait until the command times out. The project's lint entry point is `scripts/lint.sh` (`swift format lint --strict --recursive --parallel Package.swift Sources Tests` plus the import fences), and the relay `typecheck` check runs it (`.agent-relay-lite/config.json`: `swift build --build-tests && scripts/lint.sh`).

Fix (discovery line 24):

> 3. Edit the spec sentences and evidence. Run `scripts/lint.sh`. The full suite runs at delivery.

### 3. nit: the spec criterion leaves the evidence block and the new wording to guess

Location: ticket, acceptance criterion 4 (line 24).

Evidence: the persistence chapter has three evidence lines a reader could take as "the evidence" here: `:47` (Restoring parked windows on quit), `:55` (logout) and `:267` (Event log). The discovery names `:47`, but the ticket does not. The `:45` sentence is described, not written. A builder will probably write something close, but the reviewer then has to judge the wording instead of checking it.

Fix (ticket line 24):

> - [ ] Spec `docs/spec/persistence-and-recovery.md`: at `:45`, "The termination log names the saved combination." becomes "The quit's change line, `<n> arrangement replaced profile <i> workspaces <w>` in category `events` (the profile name and the combination private), names the replacement."; at `:263`, "and the arrangement saved at quit are queued" becomes "and the quit's change lines are queued"; and the new test's name is added to the evidence at `:47`.

### 4. nit: the Risks name sibling Issues without their folder, and one status is wrong

Location: discovery, "Risks", second bullet (line 35). The same text is in `work/01/notes.md:94`.

Evidence: "Issue 30 (todo) ... Issue 20 (todo)". Both are `logging-audit-2026-12-02` Issues. In this folder's discovery, a bare number reads as an Issue of `log-architecture-2026-12-03`, and relay's numbers are per folder (README D3). `logging-audit-2026-12-02/issues/30-...md` is `**Status:** needs-triage`, not todo. Issue 20 is `ready-for-agent`.

Fix (discovery line 35):

> - `logging-audit-2026-12-02` Issue 30 (needs-triage) edits the `handle` sites in `Engine.swift`, and Issue 20 there (ready-for-agent) edits the spec's Event log section. A small rebase conflict is possible.

## Not checked

- Nothing was built or run. That the test fails first and then passes comes from reading the code path, not from a run.
- I did not read `logging-audit-2026-12-02` Issues 11 and 18, which README D3 says run first, closely enough to know how far they shift the line numbers in `Engine.swift`. The relay rule already tells the builder to re-check every file:line.
