# Cheaper changes on the event path: an incremental refactor in five milestones

**Status:** ready-for-agent

Written on 2026-12-03 from `scripts/health.sh --coupling` and Lizard's cognitive complexity at `d89ec751`, three code analyses and one independent evaluation of the first draft. The evaluation removed about half of that draft; what it removed is listed under Out of Scope with the reason.

## Problem Statement

The owner is the only developer. Most features in koko add or change an Event, and the health numbers show three places where such a change costs more than the behavior it adds:

- **The Engine's step.** Every Event goes through `Engine.process`: 139 lines, cognitive complexity 43, in a file with 55 commits. One body folds landed parks, calls the reducer, writes log lines, closes build-mode prompts, keeps the settings in step with the event, writes the runtime state and dispatches effects with three different endings. The order between these steps matters and is written down nowhere.
- **The plumbing around an Event.** Every commit that touched the `Event` enum also touched the reducer's `apply`, and 84% of them (since the file exists) touched `EventLogLine`. Five switches over `Event` use `default:` or `if case`, so the compiler does not ask about a new case there, against SW-40. A CLI command adds the same 12-line opening to the parser (27 copies) and the same flag decode and encode to the request (25 copies each).
- **The reducer's shared state.** `visibility` is written from 14 reducer files and `windows` from 17. One function of cognitive complexity 117, `invariantViolations`, checks afterwards that they all agreed. Nothing checks that a `restore` or `park` effect and the window's stored visibility say the same thing.

None of this is a bug today. It is the cost the owner pays on each next feature, and the risk that a change in one flow breaks another.

## Solution

Five small milestones, each made of Issues that ship alone and change nothing koko does. After each milestone the owner can stop, and the code is better than before it.

1. **CLI plumbing helpers.** A new command writes its own flags and checks, not the shared opening.
2. **Event traits.** What the rest of the code needs to know about an Event (its log level, whether it is a switch, whether the unlaunched core takes it, and so on) is declared once, next to the enum, in a switch the compiler checks.
3. **Reducer guardrails.** The random tests check that effects and stored visibility agree, the "last frame" of a window has one definition, and the invariants are one function per group.
4. **The Engine's step as named steps.** After the log lines have left it (log-architecture Issue 04), the settings decisions become one pure decision and the three endings become three methods.
5. **`apply` as a table of contents.** One line per Event, each naming the rule in its reducer file.

The milestones are ordered so that work which collides with Issues already filed waits for them.

## User Stories

1. As the owner, I want every Issue of this effort to change no behavior, log line, CLI text, wire format or file format, so that I can merge each one without a desk check.
2. As the owner, I want each Issue to be small enough to review in one sitting, so that the refactor never becomes a branch I am afraid to merge.
3. As the owner, I want to be able to stop after any milestone, so that the effort never blocks feature work.
4. As the owner, I want the milestones ordered around the Issues already filed for the same files, so that no agent run ends in a merge conflict.
5. As the owner, I want the health script's numbers compared before and after each milestone, so that I know whether it paid.
6. As the owner adding a CLI command, I want to write only what is specific to that command in the parser, so that a new command is about three lines of opening, not twelve copied ones.
7. As the owner adding a CLI command, I want its dry-run and if-revision flags decoded and encoded by one shared helper, so that I cannot mix up a required and an optional key.
8. As the owner, I want both existing scopes of `--help` kept exactly (anywhere in the arguments for some commands, only before `--` for others), so that no script or habit breaks.
9. As the owner, I want the wire form of every request pinned by a literal test before its encode or decode changes, so that the app and the `koko` binary keep talking.
10. As the owner adding an Event, I want the compiler to stop me at every place that must decide something about it, so that I cannot forget one silently.
11. As the owner adding an Event, I want its traits declared in one place beside the enum, so that I answer "is it a switch, does it log quietly, does the unlaunched core take it" once.
12. As the owner, I want the list of events the unlaunched core accepts to be a declared trait, so that a new settings event cannot be dropped before launch by accident.
13. As the owner, I want the events after which the Engine re-syncs the numbered rule settings to be an exhaustive Engine-side decision, so that a new event that frees or moves a workspace number is asked about.
14. As the owner, I want the events that may save the chosen display profile to stay an explicit list, never derived from a family, so that the launch's settings events cannot write an empty choice over the saved one again.
15. As the owner, I want the log level of every Event to stay exactly what it is, so that the day file and the unified log read the same.
16. As the owner, I want a test whose expected values are themselves an exhaustive switch, so that a new Event breaks the test build until I state its traits there too.
17. As the owner, I want `Event` to stay one flat enum, so that the thousands of test lines that build events keep compiling.
18. As the owner changing a reducer rule, I want the random sequence tests to fail when a `restore` effect leaves a window stored as parked, or a `park` effect leaves it stored as shown, so that the 14 files that write visibility are held to one rule without rewriting them.
19. As the owner, I want a fixed-seed replay of the reducer recorded before the reducer is refactored and compared after, so that "behavior unchanged" is checked across builds and not only inside one.
20. As the owner, I want that replay fixture deleted when the last reducer Issue lands, so that it does not become a file every feature has to regenerate.
21. As the owner reading reducer code, I want one name for "the frame a window has or last had on screen", so that I do not read the same two-case switch in ten files.
22. As the owner adding an invariant, I want one function per invariant group, so that I find where it goes and can read the group alone.
23. As the owner, I want every invariant's detail string and the order of the violations unchanged, so that the Engine's fault lines and their dedupe stay the same.
24. As the owner changing the Engine's step, I want the settings side of an event (variant definitions, renumbered rules, active profile) decided in one pure place, so that I can test it without an Engine.
25. As the owner, I want the settings writes to stay at the moments they happen today (the renumber before the state write, the variant and profile writes after it), so that a crash between the two files leaves what it leaves today.
26. As the owner, I want a test that records the order of settings writes, state writes and dispatch before that code moves, so that the order becomes a checked fact.
27. As the owner, I want the quit, the observation and every other event to each end in a method with its own name, so that the rule "write the state before the effects, except on quit" (ADR-0005) is readable in one screen.
28. As the owner, I want `Engine.init` to keep its parameters, so that no test setup changes.
29. As the owner reading `apply`, I want one line per Event that names the rule, so that the function is an index of what koko can do.
30. As the owner, I want the steps I decided not to take recorded with their reasons, so that I do not re-open them without new evidence.
31. As an agent building one of these Issues, I want the pinning test written and seen failing on a deliberate change before any source moves, so that the Issue proves its own safety.
32. As an agent, I want each Issue to say which pending Issues it must land after, so that I re-read the code at the right commit.

## Implementation Decisions

### Order and dependencies

| Milestone | Starts | Why then |
|---|---|---|
| M1 CLI plumbing helpers | now | No pending Issue touches the parser or the request |
| M2 Event traits | now | No pending Issue edits `Event` or `EventLogLine`'s `level` and `isSwitch` |
| M3 Reducer guardrails | the effect check now; the rest after `logging-audit-2026-12-02` Issue 11 and `log-architecture-2026-12-03` Issues 02 and 03 | Those edit the reducer's handle, switch, send, pointer and observed files |
| M4 The Engine's step | after `log-architecture-2026-12-03` Issue 04 | Issue 04 moves about 39 of the 139 lines into `StepLog`; this spec does not redo it |
| M5 `apply` one line per Event | after M3 and the same three Issues | Same file |

Before M4 starts, measure `Engine.process` again. If it is under cognitive complexity 15 after Issue 04, do only the ordering test and stop.

### M1: CLI plumbing helpers

- The request type gains helpers that decode and encode the dry-run and if-revision pair, next to the helpers it already has for other shared fields. Each command's coding uses them. The JSON is byte-identical.
- The parser gains one helper for the shared opening of a command (the help check, the value flags, the operand count and the if-revision read). It takes the scope of the help check as a parameter, because the two scopes differ per command today and both stay.
- Checks that belong to one command (digits only, bundle id shape, delete's two workspaces differing, prefer's clear-or-slot) stay written in that command's function. No table and no closures registry: a table cannot hold those checks without a new layer.
- The resolver's repeated `Result` unwraps are left as they are.
- One Issue for the request helpers, one for the parser helper.

### M2: Event traits

- `Event` stays flat. Beside it, the core declares one exhaustive switch from an Event to a small traits value, built from a few presets so that each case appears once. The traits the core and the log need: the log level class, whether it is a switch, whether the unlaunched core handles it, whether it announces that show all ended, and the display it names (for the log).
- `EventLogLine`'s `level` and `isSwitch`, the reducer's pre-launch gate and its show-all announcement, and the log's named-display lookup read the traits instead of holding their own case lists. `EventLogLine`'s `kind` (the text) is not touched.
- The two Engine policies are not core facts and stay in the platform module, each as its own exhaustive switch over `Event`: which events make the Engine re-sync the numbered rule settings, and which events may save the chosen display profile. The second stays an explicit list. It must not be derived from any grouping: a settings event arrives right after launch while the state's chosen profile is still empty, and saving then would erase the saved choice.
- No `family` value is added. Nothing would read it, and the log level does not follow from it.
- Issues: the pinning test; the core traits with their five readers; the two Engine switches.

### M3: Reducer guardrails

- The random sequence test checks, after every step, that each window named by a `restore` effect is stored as shown at that frame and each window named by a `park` effect is stored as parked. First run it against today's code. If it fails, that is a finding: file it as a `needs-triage` Issue with the seed and stop this Issue there. The known exemptions the invariants already allow are written into the check.
- The visibility type gains a computed frame (both of its cases carry one). The copies of that two-case switch across the reducer use it.
- `invariantViolations` becomes a short function that concatenates one function per group, in today's order: desk, membership, placements, visibility, numbers, variants and seats, waiting places. Detail strings do not change.
- Issues: the effect check; the frame accessor together with the invariant split.

### M4: The Engine's step

- A pure function decides how the settings follow an event: given the state before and after and the current settings, it returns the settings to keep, which fields to write and when (before or after the state write), and whether the core must re-handle the rule and profile events. The Engine keeps doing the writes and the re-handle at today's points:
  - a reorder, renumber or delete that moved a numbered rule writes the settings and re-handles before the change lines and before the state write;
  - changed variant definitions and a newly chosen profile are written after the state write;
  - a quit writes no settings.
- The step's three endings become three private methods: quit (dispatch, wait for the effects, then write), observation (write, then re-parks and the park-point and stacking work), and every other event (write, then dispatch). The check for a stopped dispatcher stays after the state write in each.
- The increment of the foreground order stays after the foreground notice is accepted and before the first suspension. This is the ordering trap of the function and gets a comment saying why.
- `Engine.init`, `didHandle` and the package-visible `process` keep their shapes.
- Issues: the ordering test; the settings decision; the three endings.

### M5: `apply` one line per Event

- Each case of the reducer's `apply` is one line that calls a named rule. The few cases that hold logic inline move it into a method in the reducer file of their topic. `apply` stays one exhaustive switch.
- One Issue.

### Across all milestones

- Every Issue is a pure move or a pure extraction. An Issue that finds it must change behavior to proceed stops and reports.
- ADR-0002 holds: one `WorkspaceState`, one `handle`. ADR-0005 holds: the write before the effects, and the quit's reverse order.
- New types are structs or enums (SW-36), switches over own enums have no `default:` (SW-40), one primary type per file (SW-30).
- No multi-display behavior changes. No Issue has an `E2E:` line, because nothing changes on the desk.
- After each milestone, record in this folder's README: from `lizard -l swift -Ecognitive`, the cognitive complexity of `Engine.process`, `apply` and the invariant functions (`scripts/health.sh` prints only the cyclomatic number); from `scripts/health.sh`, the duplicated lines of the parser and the request; and the count of `default:` switches over `Event`.

## Testing Decisions

A good test here states what koko does from outside a module (an Event in, state and effects out; a command line in, a request out; a request in, JSON out) and would fail if the refactor changed it. It does not name the helper that was extracted. Every existing test stays unchanged and green in every Issue. Each pinning test is committed as `test:` before the source change it protects, after being seen to fail on a deliberate wrong edit.

Seams, all existing:

- **The reducer**: `WorkspaceState.handle` with the core test fixtures and `expectInvariantsHold`. Prior art: the per-rule test files and `InvariantTests`.
- **The Engine**: `Engine.init` with the platform fakes, the `saveSettings` closure, `didHandle` and the event log read back from a temp folder. Prior art: `EngineDispatchTests`, `EngineRandomSequenceTests`.
- **The CLI**: parser, request and resolver tests. Prior art: `CommandParserTests` (usage strings), `CommandRequestTests` (literal JSON and round trips), `CommandResolverTests`.

New tests:

- **M1**: a literal wire test for the `arrangement` request, which has none today, before the request helpers land. For the parser, check that both help scopes have a test each (`--help` after `--` for one command of each kind); add the missing one.
- **M2**: one table test over every Event for the log level, `isSwitch`, the pre-launch gate (on an unlaunched state every Event changes nothing except the accepted ones), the show-all announcement, the Engine's renumber list and its profile list. The expected values are written as exhaustive switches in the test. It does not pin `kind`: nothing here touches the text, and a literal would be a fifth copy of each line.
- **M3**: the effect and visibility check inside the random sequence test. A fixed-seed replay that records the final state and the effects at the base and is compared after each reducer Issue of M3 and M5. The random generator covers about 42 of the 53 events; the replay is a net for those, and the per-rule tests cover the rest. Delete the replay fixture in M5's Issue.
- **M4**: an Engine test that records the order of settings writes, state writes and dispatch for: a reorder with a numbered rule, a variant rename, an observation that chooses a profile, the launch's rule event (no profile write) and a quit (no settings write). `StepLog`'s own pinning tests belong to log-architecture Issue 04.

## Out of Scope

Considered and left out, with the reason:

- **Nested family enums for `Event`.** Tests build events in about 2,200 call sites; a split would rewrite them or add 53 factory shims, for a type that nothing reads.
- **`restore` and `park` write helpers across the reducer.** The 23 sites share two lines and differ in the rest (which snapshot the binding comes from, whether the display is written). The reducer's `handle` already does the shared bookkeeping for every restore. The effect check of M3 gives the guarantee without touching 13 files.
- **A `show(_:on:)` helper for the shown, previous and held triple.** One of the three full sites is being rewritten by logging-audit Issue 11, and the partial sites differ on purpose or by a known bug (`bug-audit-2026-12-02` Issue 05). Revisit when that Issue is built.
- **A shared "absorb members" helper.** Two sites that differ in the argument that matters, one of them rewritten by `bug-audit-2026-11-30` Issue 09.
- **A `ParkLedger` type in the Engine.** The state it would own changed in two commits.
- **One shared rule for closing the build-mode prompts.** The Engine's step closes them per event; the command reply reports a transition across several events. They are not the same rule.
- **Removing duplicated facts from the state** (the build display beside the build view, the member's app beside the fingerprint's). Each is a schema change across 25 or more files. A separate spec if it is ever wanted.
- **Making the reducer's fields writable only by helpers.** 372 test lines assign them directly.
- **One pure settings decision in the Engine's step (M4, Issue 10).** Closed by the ticket review: measured, it raises the step's cognitive complexity from 40 to 44, and after Issue 05 the settings part is three named statements. User story 24 is not met.
- **A committed replay fixture (M3).** The reducer never calls the invariants, and every reducer fix would have to regenerate it. Issue 12 records a replay on its own branch and deletes it before merging.
- **Typing `perform` to take only user intents**, the Command and ReadModel folder cycle, the resolver's `Result` unwraps, moving log text out of `EventLogLine`.
- **Any change to log text, CLI grammar, reply keys, exit codes, the wire format, `state.json` or `settings.json`.**

## Further Notes

- The log architecture review advised touching `Engine.process` only when the next change runs into it. M4 goes against that advice on purpose, for the settings part only: it is the part of the step that changed most often after logging (six feature commits). The re-measure gate before M4 is there so the milestone can be skipped.
- The point of M2 is that the compiler asks, not that a new Event touches fewer files. No bug in the history came from the five `default:` lists.
- Baseline at `d89ec751`: `Engine.process` cognitive 43, `apply` 32 (cyclomatic 76), `invariantViolations` 117; five `default:` or `if case` switches over `Event`; 558 of 1,008 parser lines and 164 of 599 request lines flagged as duplicated.
- The Issues are filed in `issues/`, twelve in all, and listed in [README.md](README.md). Their discoveries corrected this spec in a few places; the README lists them, and where the two disagree the Issues are right.
- The analyses read code and git history. Nothing was built or run for this spec, and whether the M3 effect check passes today is unknown.
